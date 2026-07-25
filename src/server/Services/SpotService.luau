--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

local SpotService = {}
SpotService.__index = SpotService

local activeStudioTestInstance = nil

local function isMultiplayerSmokeTest()
	if not RunService:IsStudio() then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok
		and typeof(args) == "table"
		and args.Protocol == "TriFrontMultiplayerSmoke"
		and typeof(args.Nonce) == "string"
		and args.Nonce ~= ""
end

function SpotService.GetStudioTestInstance()
	return if isMultiplayerSmokeTest() then activeStudioTestInstance else nil
end

local function isFiniteNumber(value)
	return typeof(value) == "number" and value == value and math.abs(value) < 1e7
end

local function isValidDirection(spec, direction)
	return typeof(direction) == "Vector3"
		and spec.IsValidUnitComponents(direction.X, direction.Y, direction.Z)
end

function SpotService.new(config, gameState, teamService, economyService, remotes)
	local self = setmetatable({}, SpotService)
	self.Config = config
	self.Spec = config.Spotting
	self.GameState = gameState
	self.TeamService = teamService
	self.EconomyService = economyService
	self.Remotes = remotes
	self.SpotsByTeam = {}
	self.LastRequestAt = {}
	self.LastRejectedResponseAt = {}
	self.RequestSerials = {}
	self.LastSyncAt = {}
	self.SetupPlayers = {}
	self.NextSpotSerial = 0
	self.Revision = 0
	self.Running = false
	self.LastRoundNumber = gameState:GetAttribute("RoundNumber")
	self.RemoteGuard = nil
	self.MovementIntegrityService = nil
	if isMultiplayerSmokeTest() then
		activeStudioTestInstance = self
	end
	return self
end

function SpotService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function SpotService:SetMovementIntegrityService(movementIntegrityService)
	self.MovementIntegrityService = movementIntegrityService
end

function SpotService:_teamSpots(teamId)
	local spots = self.SpotsByTeam[teamId]
	if not spots then
		spots = {}
		self.SpotsByTeam[teamId] = spots
	end
	return spots
end

function SpotService:_activeCount()
	local count = 0
	for _, spots in self.SpotsByTeam do
		for _ in spots do
			count += 1
		end
	end
	return count
end

function SpotService:_commitRevision()
	self.Revision += 1
	self.GameState:SetAttribute("ActiveSpotCount", self:_activeCount())
	self.GameState:SetAttribute("SpotRevision", self.Revision)
end

function SpotService:_fireTeam(teamId, payload)
	for _, player in Players:GetPlayers() do
		if self.TeamService:GetTeamId(player) == teamId then
			self.Remotes.SpotUpdate:FireClient(player, payload)
		end
	end
end

function SpotService:_payload(action, spot)
	return {
		Action = action,
		SpotSerial = spot.Serial,
		TargetKey = spot.TargetKey,
		TargetType = spot.TargetType,
		Target = spot.Anchor,
		DurationSeconds = math.max(0, spot.ExpiresAt - os.clock()),
		Revision = self.Revision,
	}
end

function SpotService:_removeSpot(teamId, targetKey, expectedSerial)
	local spots = self.SpotsByTeam[teamId]
	local spot = spots and spots[targetKey]
	if not spot or (expectedSerial and spot.Serial ~= expectedSerial) then
		return nil
	end
	spots[targetKey] = nil
	self:_commitRevision()
	self:_fireTeam(teamId, self:_payload("REMOVE", spot))
	return spot
end

function SpotService:_clearAll()
	if self:_activeCount() == 0 then
		return
	end
	self.SpotsByTeam = {}
	self:_commitRevision()
	self.Remotes.SpotUpdate:FireAllClients({
		Action = "CLEAR",
		Revision = self.Revision,
	})
end

function SpotService:_syncPlayer(player)
	self.Remotes.SpotUpdate:FireClient(player, {
		Action = "CLEAR",
		Revision = self.Revision,
	})
	local teamId = self.TeamService:GetTeamId(player)
	local spots = teamId and self.SpotsByTeam[teamId]
	if not spots then
		return
	end
	local now = os.clock()
	for _, spot in spots do
		if spot.ExpiresAt > now and spot.Anchor and spot.Anchor.Parent then
			self.Remotes.SpotUpdate:FireClient(player, self:_payload("UPSERT", spot))
		end
	end
end

function SpotService:_setupPlayer(player)
	if self.SetupPlayers[player.UserId] then
		return
	end
	self.SetupPlayers[player.UserId] = true
	player:SetAttribute("SpotReady", true)
	self.RequestSerials[player.UserId] = 0
	self.LastSyncAt[player.UserId] = -math.huge
	player:GetAttributeChangedSignal("FactionId"):Connect(function()
		task.defer(function()
			if player.Parent == Players then
				self:_syncPlayer(player)
			end
		end)
	end)
	task.defer(function()
		if player.Parent == Players then
			self:_syncPlayer(player)
		end
	end)
end

function SpotService:_writeResult(player, code, target, cooldownRemaining)
	local requestSerial = (self.RequestSerials[player.UserId] or 0) + 1
	self.RequestSerials[player.UserId] = requestSerial
	self.Remotes.SpotUpdate:FireClient(player, {
		Action = "RESULT",
		RequestSerial = requestSerial,
		Code = code,
		TargetKey = if target then target.TargetKey else "",
		TargetType = if target then target.TargetType else "",
		CooldownRemaining = math.max(0, cooldownRemaining or 0),
	})
end

function SpotService:_writeRejectedResult(player, code, cooldownRemaining)
	local now = os.clock()
	local lastResponseAt = self.LastRejectedResponseAt[player.UserId] or -math.huge
	if now - lastResponseAt < self.Spec.RejectedResponseFloorSeconds then
		return false
	end
	self.LastRejectedResponseAt[player.UserId] = now
	self:_writeResult(player, code, nil, cooldownRemaining)
	return true
end

function SpotService:_vehicleModelFromHit(hit)
	local current = hit
	while current and current ~= Workspace do
		if current:IsA("Model") and typeof(current:GetAttribute("VehicleId")) == "string" then
			return current
		end
		current = current.Parent
	end
	return nil
end

function SpotService:_resolveHit(hit, spotter, spotterTeamId)
	local current = hit
	while current and current ~= Workspace do
		if current:IsA("Model") then
			local targetPlayer = Players:GetPlayerFromCharacter(current)
			if targetPlayer then
				local targetTeamId = self.TeamService:GetTeamId(targetPlayer)
				local humanoid = current:FindFirstChildOfClass("Humanoid")
				local anchor = current:FindFirstChild("HumanoidRootPart") or current:FindFirstChild("Head")
				if targetPlayer ~= spotter
					and targetTeamId
					and targetTeamId ~= spotterTeamId
					and humanoid
					and self.Config.CombatIntegrity.CanAct(
						self.GameState:GetAttribute("RoundPhase"),
						humanoid.Health,
						targetPlayer:GetAttribute("Downed")
					)
					and anchor
					and anchor:IsA("BasePart")
				then
					local key = self.Spec.TargetKey(self.Spec.TargetTypes.PLAYER, targetPlayer.UserId)
					if key then
						return {
							TargetKey = key,
							TargetType = self.Spec.TargetTypes.PLAYER,
							TargetId = targetPlayer.UserId,
							Model = current,
							Anchor = anchor,
						}
					end
				end
				return nil
			end
		end
		current = current.Parent
	end

	local model = self:_vehicleModelFromHit(hit)
	if not model then
		return nil
	end
	local vehicleId = model:GetAttribute("VehicleId")
	local targetTeamId = model:GetAttribute("TeamId")
	local health = model:GetAttribute("Health")
	local anchor = model.PrimaryPart
	if typeof(vehicleId) ~= "string"
		or typeof(targetTeamId) ~= "number"
		or targetTeamId == spotterTeamId
		or not isFiniteNumber(health)
		or health <= 0
		or not anchor
	then
		return nil
	end
	local key = self.Spec.TargetKey(self.Spec.TargetTypes.VEHICLE, vehicleId)
	if not key then
		return nil
	end
	return {
		TargetKey = key,
		TargetType = self.Spec.TargetTypes.VEHICLE,
		TargetId = vehicleId,
		Model = model,
		Anchor = anchor,
	}
end

function SpotService:_request(player, payload)
	if player:GetAttribute("MovementIntegrityVehicleEntryAuthorized") ~= true
		and (not self.MovementIntegrityService
			or not self.MovementIntegrityService:ValidateGameplayAction(player, "SPOT"))
	then
		self:_writeRejectedResult(player, "MOVEMENT_INTEGRITY_LOCKED", 0)
		return
	end
	local direction = if typeof(payload) == "table" then payload.Direction else nil
	if not isValidDirection(self.Spec, direction) then
		self:_writeRejectedResult(player, "INVALID_DIRECTION", 0)
		return
	end
	if self.GameState:GetAttribute("RoundPhase") ~= "Active" then
		self:_writeRejectedResult(player, "ROUND_INACTIVE", 0)
		return
	end
	local teamId = self.TeamService:GetTeamId(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if not teamId
		or not character
		or not humanoid
		or not self.Config.CombatIntegrity.CanAct(
			self.GameState:GetAttribute("RoundPhase"),
			humanoid.Health,
			player:GetAttribute("Downed")
		)
		or not head
		or not head:IsA("BasePart")
	then
		self:_writeRejectedResult(player, "NOT_ALIVE", 0)
		return
	end

	local now = os.clock()
	local elapsed = now - (self.LastRequestAt[player.UserId] or -math.huge)
	if elapsed < self.Spec.CooldownSeconds then
		self:_writeRejectedResult(player, "COOLDOWN", self.Spec.CooldownSeconds - elapsed)
		return
	end
	self.LastRequestAt[player.UserId] = now

	local excluded = { character }
	local seat = humanoid.SeatPart
	local range = self.Spec.InfantryRange
	if seat and typeof(seat:GetAttribute("VehicleId")) == "string" then
		range = self.Spec.VehicleRange
		local occupiedVehicle = self:_vehicleModelFromHit(seat)
		if occupiedVehicle then
			table.insert(excluded, occupiedVehicle)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excluded
	params.IgnoreWater = true
	local result = Workspace:Raycast(head.Position, direction.Unit * range, params)
	local target = if result then self:_resolveHit(result.Instance, player, teamId) else nil
	if not target then
		self:_writeResult(player, "NO_TARGET", nil, 0)
		return
	end

	self.NextSpotSerial += 1
	local spot = {
		Serial = self.NextSpotSerial,
		TeamId = teamId,
		TargetKey = target.TargetKey,
		TargetType = target.TargetType,
		TargetId = target.TargetId,
		Model = target.Model,
		Anchor = target.Anchor,
		SpotterUserId = player.UserId,
		ExpiresAt = now + self.Spec.DurationSeconds,
	}
	self:_teamSpots(teamId)[target.TargetKey] = spot
	self:_commitRevision()
	self:_fireTeam(teamId, self:_payload("UPSERT", spot))
	self:_writeResult(player, "SPOTTED", target, 0)
end

function SpotService:_spotValid(spot, now)
	if spot.ExpiresAt <= now or not spot.Model or not spot.Model.Parent or not spot.Anchor or not spot.Anchor.Parent then
		return false
	end
	if spot.TargetType == self.Spec.TargetTypes.PLAYER then
		local player = Players:GetPlayerByUserId(spot.TargetId)
		local humanoid = player and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local targetTeamId = player and self.TeamService:GetTeamId(player)
		-- Preserve an existing spot through the downed window so the eventual finish can resolve it.
		-- New requests still pass through _resolveHit, which rejects downed targets with CanAct.
		return player ~= nil
			and player.Character == spot.Model
			and humanoid ~= nil
			and self.Config.CombatIntegrity.IsActiveRound(self.GameState:GetAttribute("RoundPhase"))
			and humanoid.Health > 0
			and targetTeamId ~= nil
			and targetTeamId ~= spot.TeamId
	end
	local targetTeamId = spot.Model:GetAttribute("TeamId")
	return spot.Model:GetAttribute("VehicleId") == spot.TargetId
		and typeof(targetTeamId) == "number"
		and targetTeamId ~= spot.TeamId
		and (spot.Model:GetAttribute("Health") or 0) > 0
end

function SpotService:_resolveTarget(killer, targetKey, rewardEligible)
	local killerTeamId = killer and self.TeamService:GetTeamId(killer)
	local now = os.clock()
	local removals = {}
	for teamId, spots in self.SpotsByTeam do
		local spot = spots[targetKey]
		if spot then
			table.insert(removals, { TeamId = teamId, Serial = spot.Serial })
			if rewardEligible ~= false
				and killer
				and killerTeamId == teamId
				and self.Spec.CanAwardAssist(spot.SpotterUserId, killer.UserId, true, spot.ExpiresAt, now)
			then
				local spotter = Players:GetPlayerByUserId(spot.SpotterUserId)
				if spotter then
					self.EconomyService:RecordSpotAssist(spotter, spot.Serial, targetKey, killer)
				end
			end
		end
	end
	for _, removal in removals do
		self:_removeSpot(removal.TeamId, targetKey, removal.Serial)
	end
end

function SpotService:RecordPlayerEliminated(killer, targetPlayer, rewardEligible)
	if not targetPlayer then
		return
	end
	local targetKey = self.Spec.TargetKey(self.Spec.TargetTypes.PLAYER, targetPlayer.UserId)
	if targetKey then
		self:_resolveTarget(killer, targetKey, rewardEligible ~= false)
	end
end

function SpotService:RecordVehicleDestroyed(killer, vehicleId, rewardEligible)
	local targetKey = self.Spec.TargetKey(self.Spec.TargetTypes.VEHICLE, vehicleId)
	if targetKey then
		self:_resolveTarget(killer, targetKey, rewardEligible == true)
	end
end

function SpotService:ClearStudioTestTarget(targetType, targetId)
	if not isMultiplayerSmokeTest() then
		return false
	end
	local targetKey = self.Spec.TargetKey(targetType, targetId)
	if not targetKey then
		return false
	end
	self:_resolveTarget(nil, targetKey, false)
	return true
end

function SpotService:Start()
	if self.Running then
		return
	end
	self.Running = true
	assert(self.MovementIntegrityService, "SpotService requires MovementIntegrityService")
	self.GameState:SetAttribute("SpotVersion", self.Spec.Version)
	self.GameState:SetAttribute("SpotRevision", 0)
	self.GameState:SetAttribute("ActiveSpotCount", 0)
	self.GameState:SetAttribute("SpotServiceReady", true)
	local remoteGuard = assert(self.RemoteGuard, "SpotService requires RemoteGuard")
	self.Remotes.SpotRequest.OnServerEvent:Connect(function(player, payload)
		if not remoteGuard:Allow(player, "SpotRequest") then
			return
		end
		if typeof(payload) == "table" and payload.Action == "SYNC" then
			local now = os.clock()
			local lastSyncAt = self.LastSyncAt[player.UserId] or -math.huge
			if now - lastSyncAt >= self.Spec.SyncCooldownSeconds then
				self.LastSyncAt[player.UserId] = now
				self:_syncPlayer(player)
			end
		else
			self:_request(player, payload)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.LastRequestAt[player.UserId] = nil
		self.LastRejectedResponseAt[player.UserId] = nil
		self.RequestSerials[player.UserId] = nil
		self.LastSyncAt[player.UserId] = nil
		self.SetupPlayers[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end

	task.spawn(function()
		while self.Running do
			task.wait(0.2)
			local roundNumber = self.GameState:GetAttribute("RoundNumber")
			if roundNumber ~= self.LastRoundNumber or self.GameState:GetAttribute("RoundPhase") ~= "Active" then
				self.LastRoundNumber = roundNumber
				self:_clearAll()
			else
				local now = os.clock()
				local removals = {}
				for teamId, spots in self.SpotsByTeam do
					for targetKey, spot in spots do
						if not self:_spotValid(spot, now) then
							table.insert(removals, { TeamId = teamId, TargetKey = targetKey, Serial = spot.Serial })
						end
					end
				end
				for _, removal in removals do
					self:_removeSpot(removal.TeamId, removal.TargetKey, removal.Serial)
				end
			end
		end
	end)
end

return SpotService
