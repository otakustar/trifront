--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ReviveService = {}
ReviveService.__index = ReviveService

function ReviveService.new(config, gameState, teamService, economyService, remotes)
	local self = setmetatable({}, ReviveService)
	self.Config = config
	self.Spec = config.Revive
	self.TeamService = teamService
	self.GameState = gameState
	self.EconomyService = economyService
	self.Remotes = remotes
	self.Downed = {}
	self.Holds = {}
	self.LastRequestAt = {}
	self.ReviveSerial = 0
	self.InfantryMovementService = nil
	self.MovementIntegrityService = nil
	self.SpotService = nil
	self.RemoteGuard = nil
	return self
end

function ReviveService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function ReviveService:SetInfantryMovementService(infantryMovementService)
	self.InfantryMovementService = infantryMovementService
end

function ReviveService:SetMovementIntegrityService(movementIntegrityService)
	self.MovementIntegrityService = movementIntegrityService
end

function ReviveService:SetSpotService(spotService)
	self.SpotService = spotService
end

local function characterParts(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") then
		return nil, nil, nil
	end
	return character, humanoid, root
end

function ReviveService:IsDowned(player)
	local state = self.Downed[player]
	return state ~= nil and player.Character == state.Character and state.Humanoid.Health > 0
end

function ReviveService:_studioTestAllowsDowning()
	if not RunService:IsStudio() then
		return true
	end
	local testFolder = game:GetService("ReplicatedStorage"):FindFirstChild("MultiplayerTest")
	if not testFolder then
		return true
	end
	if testFolder:GetAttribute("Protocol") ~= "TriFrontMultiplayerSmoke" then
		return true
	end
	return testFolder:GetAttribute("Stage") == "REVIVE"
end

function ReviveService:_clearHold(reviver)
	local hold = self.Holds[reviver]
	self.Holds[reviver] = nil
	reviver:SetAttribute("ReviveTargetUserId", 0)
	reviver:SetAttribute("ReviveProgress", 0)
	if hold and hold.Target and hold.Target.Parent == Players then
		hold.Target:SetAttribute("BeingRevivedBy", 0)
		hold.Target:SetAttribute("ReviveProgress", 0)
	end
end

function ReviveService:_eligibleAllyNearby(targetPlayer, targetRoot)
	local targetTeamId = self.TeamService:GetTeamId(targetPlayer)
	if not targetTeamId then
		return false
	end
	for _, player in Players:GetPlayers() do
		if player ~= targetPlayer and self.TeamService:GetTeamId(player) == targetTeamId and not self:IsDowned(player) then
			local _, humanoid, root = characterParts(player)
			if self.MovementIntegrityService
				and self.MovementIntegrityService:ValidateGameplayPose(player)
				and humanoid and humanoid.Health > 0 and not humanoid.SeatPart and root
				and (root.Position - targetRoot.Position).Magnitude <= self.Spec.AllyEligibilityRadius
			then
				return true
			end
		end
	end
	return false
end

function ReviveService:TryInterceptLethal(attacker, targetPlayer, targetHumanoid, damage, sourceId)
	if not self.Config.CombatIntegrity.IsActiveRound(self.GameState:GetAttribute("RoundPhase"))
		or self:IsDowned(targetPlayer)
		or not self:_studioTestAllowsDowning()
	then
		return false
	end
	local character, humanoid, root = characterParts(targetPlayer)
	if character ~= targetHumanoid.Parent or humanoid ~= targetHumanoid or not root or humanoid.SeatPart then
		return false
	end
	local movementIntegrityService = self.MovementIntegrityService
	local downedCFrame = movementIntegrityService
		and movementIntegrityService:GetValidatedGameplayCFrame(targetPlayer)
	if not downedCFrame then
		return false
	end
	if damage < humanoid.Health or not self:_eligibleAllyNearby(targetPlayer, root) then
		return false
	end
	local now = os.clock()
	local movementService = assert(self.InfantryMovementService, "ReviveService requires InfantryMovementService")
	movementService:CancelSprint(targetPlayer, "DOWNED")
	self.Downed[targetPlayer] = {
		Character = character,
		Humanoid = humanoid,
		Root = root,
		DownedCFrame = downedCFrame,
		Attacker = attacker,
		SourceId = sourceId,
		ExpiresAt = now + self.Spec.BleedoutSeconds,
	}
	humanoid.Health = 1
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	targetPlayer:SetAttribute("Downed", true)
	targetPlayer:SetAttribute("DownedUntil", Workspace:GetServerTimeNow() + self.Spec.BleedoutSeconds)
	targetPlayer:SetAttribute("BeingRevivedBy", 0)
	targetPlayer:SetAttribute("Reloading", false)
	return true
end

function ReviveService:_finishDowned(targetPlayer, finisher, sourceId)
	local state = self.Downed[targetPlayer]
	if not state then
		return false
	end
	self.Downed[targetPlayer] = nil
	for reviver, hold in self.Holds do
		if hold.Target == targetPlayer then
			self:_clearHold(reviver)
		end
	end
	targetPlayer:SetAttribute("Downed", false)
	targetPlayer:SetAttribute("DownedUntil", 0)
	targetPlayer:SetAttribute("BeingRevivedBy", 0)
	local attacker = finisher or state.Attacker
	if attacker then
		local rewardEligible = true
		if self.EconomyService then
			local _, granted = self.EconomyService:RecordElimination(
				attacker,
				targetPlayer,
				state.Character,
				sourceId or state.SourceId
			)
			rewardEligible = granted == true
		end
		if self.SpotService then
			self.SpotService:RecordPlayerEliminated(attacker, targetPlayer, rewardEligible)
		end
	end
	if state.Humanoid.Parent and state.Humanoid.Health > 0 then
		state.Humanoid.Health = 0
	end
	return true
end

function ReviveService:FinishDowned(targetPlayer, finisher, sourceId)
	return self:_finishDowned(targetPlayer, finisher, sourceId)
end

function ReviveService:_validInteraction(reviver, target)
	if not self.MovementIntegrityService
		or not self.MovementIntegrityService:ValidateGameplayPose(reviver)
	then
		return false
	end
	if reviver == target or not self:IsDowned(target) or self:IsDowned(reviver) then
		return false
	end
	local _, reviverHumanoid, reviverRoot = characterParts(reviver)
	local _, _, targetRoot = characterParts(target)
	local sameTeam = self.TeamService:GetTeamId(reviver) == self.TeamService:GetTeamId(target)
	if not reviverHumanoid
		or not self.Config.CombatIntegrity.CanAct(
			self.GameState:GetAttribute("RoundPhase"),
			reviverHumanoid.Health,
			reviver:GetAttribute("Downed")
		)
		or reviverHumanoid.SeatPart
		or not reviverRoot
		or not targetRoot
	then
		return false
	end
	local distance = (reviverRoot.Position - targetRoot.Position).Magnitude
	if not self.Spec.CanInteract(distance, sameTeam, true, true) then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { reviver.Character, target.Character }
	params.IgnoreWater = true
	return Workspace:Raycast(reviverRoot.Position, targetRoot.Position - reviverRoot.Position, params) == nil
end

function ReviveService:_begin(reviver, targetUserId)
	if not self.Spec.IsValidUserId(targetUserId) then
		return
	end
	if not self.MovementIntegrityService
		or not self.MovementIntegrityService:ValidateGameplayAction(reviver, "REVIVE_BEGIN")
	then
		self:_clearHold(reviver)
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target or not self:_validInteraction(reviver, target) then
		self:_clearHold(reviver)
		return
	end
	self:_clearHold(reviver)
	local movementService = assert(self.InfantryMovementService, "ReviveService requires InfantryMovementService")
	movementService:CancelSprint(reviver, "REVIVE")
	self.Holds[reviver] = { Target = target, StartedAt = os.clock() }
	reviver:SetAttribute("ReviveTargetUserId", target.UserId)
	reviver:SetAttribute("ReviveProgress", 0)
	target:SetAttribute("BeingRevivedBy", reviver.UserId)
end

function ReviveService:_complete(reviver, target)
	local state = self.Downed[target]
	if not state or not self:_validInteraction(reviver, target) then
		self:_clearHold(reviver)
		return
	end
	local movementIntegrityService = assert(
		self.MovementIntegrityService,
		"ReviveService requires MovementIntegrityService"
	)
	if not movementIntegrityService:AuthorizeRelocation(
		target,
		"REVIVE",
		state.DownedCFrame,
		self.Config.MovementIntegrity.AuthorizedRelocationRadiusStuds,
		self.Config.MovementIntegrity.AuthorizedRelocationSeconds
	) then
		self:_clearHold(reviver)
		return
	end
	self.Downed[target] = nil
	state.Humanoid.PlatformStand = false
	state.Humanoid.AutoRotate = true
	state.Humanoid.Health = math.min(state.Humanoid.MaxHealth, self.Spec.RevivedHealth)
	target:SetAttribute("Downed", false)
	target:SetAttribute("DownedUntil", 0)
	target:SetAttribute("BeingRevivedBy", 0)
	local movementService = assert(self.InfantryMovementService, "ReviveService requires InfantryMovementService")
	movementService:RestoreCanonicalWalk(target, "REVIVE")
	if self.EconomyService then
		self.ReviveSerial += 1
		self.EconomyService:RecordRevive(reviver, target, state.Character, self.ReviveSerial)
	end
	self.Remotes.AudioEvent:FireClient(reviver, "REVIVE_COMPLETE", state.Root.Position)
	self.Remotes.AudioEvent:FireClient(target, "REVIVE_COMPLETE", state.Root.Position)
	self:_clearHold(reviver)
end

function ReviveService:_step()
	if not self.Config.CombatIntegrity.IsActiveRound(self.GameState:GetAttribute("RoundPhase")) then
		for reviver in self.Holds do
			self:_clearHold(reviver)
		end
		return
	end
	local now = os.clock()
	for target, state in self.Downed do
		if target.Parent ~= Players or target.Character ~= state.Character or state.Humanoid.Health <= 0 then
			self.Downed[target] = nil
		elseif now >= state.ExpiresAt then
			self:_finishDowned(target, nil)
		end
	end
	for reviver, hold in self.Holds do
		if not self:_validInteraction(reviver, hold.Target) then
			self:_clearHold(reviver)
		else
			local progress = self.Spec.Progress(hold.StartedAt, now)
			reviver:SetAttribute("ReviveProgress", progress)
			hold.Target:SetAttribute("ReviveProgress", progress)
			if progress >= 1 then
				self:_complete(reviver, hold.Target)
			end
		end
	end
end

function ReviveService:ResetPlayers()
	for reviver in self.Holds do
		self:_clearHold(reviver)
	end
	for target in self.Downed do
		self:_finishDowned(target, nil)
	end
end

function ReviveService:Start()
	assert(self.InfantryMovementService, "ReviveService requires InfantryMovementService")
	assert(self.MovementIntegrityService, "ReviveService requires MovementIntegrityService")
	self.GameState:SetAttribute("ReviveVersion", self.Spec.Version)
	self.GameState:SetAttribute("ReviveServiceReady", true)
	local function setupPlayer(player)
		player:SetAttribute("Downed", false)
		player:SetAttribute("DownedUntil", 0)
		player:SetAttribute("BeingRevivedBy", 0)
		player:SetAttribute("ReviveTargetUserId", 0)
		player:SetAttribute("ReviveProgress", 0)
		player.CharacterAdded:Connect(function()
			self.Downed[player] = nil
			self:_clearHold(player)
			player:SetAttribute("Downed", false)
			player:SetAttribute("DownedUntil", 0)
			player:SetAttribute("BeingRevivedBy", 0)
		end)
	end
	local remoteGuard = assert(self.RemoteGuard, "ReviveService requires RemoteGuard")
	self.Remotes.ReviveRequest.OnServerEvent:Connect(function(player, payload)
		local action = if typeof(payload) == "table" then payload.Action else nil
		local policyId = if action == "Cancel" then "ReviveCancel" else "ReviveRequest"
		if not remoteGuard:Allow(player, policyId) then
			return
		end
		if action == "Cancel" then
			self:_clearHold(player)
			return
		end
		local now = os.clock()
		local last = self.LastRequestAt[player] or 0
		if now - last < self.Spec.RequestCooldownSeconds or typeof(payload) ~= "table" then
			return
		end
		self.LastRequestAt[player] = now
		if action == "Begin" then
			self:_begin(player, payload.TargetUserId)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.LastRequestAt[player] = nil
		self:_clearHold(player)
		if self.Downed[player] then
			self.Downed[player] = nil
		end
	end)
	Players.PlayerAdded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
	RunService.Heartbeat:Connect(function()
		self:_step()
	end)
end

return ReviveService
