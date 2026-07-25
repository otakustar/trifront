--!strict

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local SquadDeployService = {}
SquadDeployService.__index = SquadDeployService

function SquadDeployService.new(config, gameState, teamService, remotes)
	local self = setmetatable({}, SquadDeployService)
	self.Config = config
	self.Spec = config.Squad
	self.GameState = gameState
	self.TeamService = teamService
	self.Remotes = remotes
	self.LastRequestAt = {}
	self.RemoteGuard = nil
	self.MovementIntegrityService = nil
	return self
end

function SquadDeployService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function SquadDeployService:SetMovementIntegrityService(movementIntegrityService)
	self.MovementIntegrityService = movementIntegrityService
end

function SquadDeployService:_setResult(player, status, targetUserId)
	player:SetAttribute("SquadDeployStatus", status)
	player:SetAttribute("SquadDeployTargetUserId", targetUserId or 0)
	player:SetAttribute("SquadDeployRevision", (player:GetAttribute("SquadDeployRevision") or 0) + 1)
end

function SquadDeployService:_enemyNearby(player, targetRoot)
	local teamId = self.TeamService:GetTeamId(player)
	if not teamId then return true end
	for _, other in Players:GetPlayers() do
		if other ~= player and self.TeamService:GetTeamId(other) ~= teamId then
			local character = other.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local movementEligible = other:GetAttribute("MovementIntegrityVehicleEntryAuthorized") == true
				or (self.MovementIntegrityService ~= nil
					and self.MovementIntegrityService:ValidateGameplayPose(other))
			if movementEligible and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart")
				and (root.Position - targetRoot.Position).Magnitude <= self.Spec.Deploy.EnemyRadius
			then
				return true
			end
		end
	end
	return false
end

function SquadDeployService:_validateTarget(player, target)
	if self.GameState:GetAttribute("RoundPhase") ~= "Active" then return nil, "ROUND_LOCKED" end
	if not target or target == player or target.Parent ~= Players then return nil, "INVALID_TARGET" end
	local playerTeamId = self.TeamService:GetTeamId(player)
	if not playerTeamId or self.TeamService:GetTeamId(target) ~= playerTeamId then
		return nil, "NOT_SQUADMATE"
	end
	local squadKey = player:GetAttribute("SquadKey")
	if typeof(squadKey) ~= "string" or squadKey == "" or target:GetAttribute("SquadKey") ~= squadKey then
		return nil, "NOT_SQUADMATE"
	end
	if target:GetAttribute("Downed") == true then return nil, "TARGET_DOWNED" end
	if not self.MovementIntegrityService
		or not self.MovementIntegrityService:ValidateGameplayPose(target)
	then
		return nil, "TARGET_MOVEMENT_LOCKED"
	end
	local character = target.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then return nil, "TARGET_DEAD" end
	if humanoid.SeatPart then return nil, "TARGET_IN_VEHICLE" end
	if self.Spec.IsUnderFire(tonumber(target:GetAttribute("LastDamageAt")) or 0, os.clock()) then return nil, "TARGET_UNDER_FIRE" end
	if self:_enemyNearby(player, root) then return nil, "ENEMY_NEARBY" end
	return root, "ELIGIBLE"
end

function SquadDeployService:_spawnCFrame(player, target, targetRoot)
	local targetCharacter = target.Character
	local playerCharacter = player.Character
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { targetCharacter, playerCharacter }
	rayParams.IgnoreWater = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { targetCharacter, playerCharacter }
	for _, pair in self.Spec.Deploy.SpawnOffsets do
		local worldOffset = targetRoot.CFrame.RightVector * pair[1] + targetRoot.CFrame.LookVector * pair[2]
		local probe = targetRoot.Position + worldOffset + Vector3.new(0, 10, 0)
		local ground = Workspace:Raycast(probe, Vector3.new(0, -30, 0), rayParams)
		if ground then
			local position = ground.Position + Vector3.new(0, 3.2, 0)
			local blocked = false
			for _, part in Workspace:GetPartBoundsInBox(CFrame.new(position), Vector3.new(4, 5, 4), overlap) do
				if part.CanCollide then blocked = true break end
			end
			if not blocked then
				local look = Vector3.new(targetRoot.CFrame.LookVector.X, 0, targetRoot.CFrame.LookVector.Z)
				if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
				return CFrame.lookAt(position, position + look.Unit)
			end
		end
	end
	return nil
end

function SquadDeployService:_deployCharacter(player, character)
	local targetUserId = player:GetAttribute("SquadDeployTargetUserId")
	if targetUserId == 0 then return end
	if not self.Spec.IsValidUserId(targetUserId) then
		self:_setResult(player, "FALLBACK_INVALID_TARGET", 0)
		return
	end
	task.wait(0.15)
	if player.Character ~= character then return end
	local target = Players:GetPlayerByUserId(targetUserId)
	local targetRoot, code = self:_validateTarget(player, target)
	if not targetRoot or not target then
		self:_setResult(player, "FALLBACK_" .. code, 0)
		return
	end
	local spawnCFrame = self:_spawnCFrame(player, target, targetRoot)
	if not spawnCFrame then
		self:_setResult(player, "FALLBACK_BLOCKED", 0)
		return
	end
	if not self.MovementIntegrityService
		or not self.MovementIntegrityService:AuthorizeRelocation(
			player,
			"SQUAD_DEPLOY",
			spawnCFrame,
			self.Config.MovementIntegrity.AuthorizedRelocationRadiusStuds,
			self.Config.MovementIntegrity.AuthorizedRelocationSeconds
		)
	then
		self:_setResult(player, "FALLBACK_INTEGRITY", 0)
		return
	end
	character:PivotTo(spawnCFrame)
	self:_setResult(player, "DEPLOYED", target.UserId)
end

function SquadDeployService:_request(player, payload)
	if typeof(payload) ~= "table" or typeof(payload.TargetUserId) ~= "number" then return end
	if payload.TargetUserId == 0 then
		self:_setResult(player, "BASE", 0)
		return
	end
	if not self.Spec.IsValidUserId(payload.TargetUserId) then return end
	local target = Players:GetPlayerByUserId(payload.TargetUserId)
	local _, code = self:_validateTarget(player, target)
	if code ~= "ELIGIBLE" then
		self:_setResult(player, code, 0)
		return
	end
	self:_setResult(player, "SELECTED", target.UserId)
end

function SquadDeployService:_setupPlayer(player)
	player:SetAttribute("SquadDeployTargetUserId", 0)
	player:SetAttribute("SquadDeployStatus", "BASE")
	player:SetAttribute("SquadDeployRevision", 0)
	player.CharacterAdded:Connect(function(character)
		task.spawn(function() self:_deployCharacter(player, character) end)
	end)
end

function SquadDeployService:Start()
	assert(self.MovementIntegrityService, "SquadDeployService requires MovementIntegrityService")
	self.GameState:SetAttribute("SquadDeployServiceReady", true)
	self.GameState:SetAttribute("SquadDeployVersion", self.Spec.Version)
	local remoteGuard = assert(self.RemoteGuard, "SquadDeployService requires RemoteGuard")
	self.Remotes.SquadDeployRequest.OnServerEvent:Connect(function(player, payload)
		if not remoteGuard:Allow(player, "SquadDeployRequest") then return end
		local now = os.clock()
		if now - (self.LastRequestAt[player] or 0) < self.Spec.Deploy.RequestCooldownSeconds then return end
		self.LastRequestAt[player] = now
		self:_request(player, payload)
	end)
	Players.PlayerAdded:Connect(function(player) self:_setupPlayer(player) end)
	Players.PlayerRemoving:Connect(function(player) self.LastRequestAt[player] = nil end)
	for _, player in Players:GetPlayers() do self:_setupPlayer(player) end
end

return SquadDeployService
