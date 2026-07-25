--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local CaptureMath = require(ReplicatedStorage.Shared.CaptureMath)

local CaptureService = {}
CaptureService.__index = CaptureService

local function isMultiplayerSmokeTest()
	if not RunService:IsStudio() then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok and (
		args == "TriFrontMultiplayerSmoke"
		or (typeof(args) == "table" and args.Protocol == "TriFrontMultiplayerSmoke")
	)
end

function CaptureService.new(config, mapService, teamService, combatService, vehicleService)
	local self = setmetatable({}, CaptureService)
	self.Config = config
	self.MapService = mapService
	self.TeamService = teamService
	self.CombatService = combatService
	self.VehicleService = vehicleService
	self.Enabled = false
	self.Running = false
	self.States = {}
	self.ObjectiveStates = {}
	self.TeamIds = {}
	for _, teamData in config.Teams do
		table.insert(self.TeamIds, teamData.Id)
	end
	self.CapturedCallback = nil
	self.ObjectiveCapturedCallback = nil
	self.EconomyService = nil
	self.MovementIntegrityService = nil
	self.CaptureSerial = 0
	self.SupplyAccumulator = 0
	self.AmmoAccumulator = 0
	self.ObjectiveActivatedThisTick = false
	local accelerated = isMultiplayerSmokeTest()
	self.MultiplayerSmokeTest = accelerated
	self.Timing = {
		TickSeconds = if accelerated then 0.1 else config.Capture.TickSeconds,
		CaptureSeconds = if accelerated then 1.0 else config.Capture.CaptureSeconds,
		RecoverySeconds = if accelerated then 0.4 else config.Capture.RecoverySeconds,
		EmptyDecaySeconds = if accelerated then 0.8 else config.Capture.EmptyDecaySeconds,
		ObjectiveCaptureSeconds = if accelerated then 0.8 else config.CentralObjective.CaptureSeconds,
		ObjectiveNeutralizeSeconds = if accelerated then 0.6 else config.CentralObjective.NeutralizeSeconds,
		ObjectiveRecoverySeconds = if accelerated then 0.4 else config.CentralObjective.RecoverySeconds,
		ObjectiveEmptyGraceSeconds = if accelerated then 0.2 else config.CentralObjective.EmptyGraceSeconds,
		ObjectiveEmptyDecaySeconds = if accelerated then 0.8 else config.CentralObjective.EmptyDecaySeconds,
		ObjectiveStabilizeSeconds = if accelerated then 0.3 else config.CentralObjective.StabilizeSeconds,
		SupplyTickSeconds = if accelerated then 0.2 else config.CentralObjective.SupplyTickSeconds,
		AmmoPulseSeconds = if accelerated then 0.4 else config.CentralObjective.AmmoPulseSeconds,
		HealthDamageDelaySeconds = if accelerated then 0.2 else config.CentralObjective.HealthDamageDelaySeconds,
		VehicleDamageDelaySeconds = if accelerated then 0.2 else config.CentralObjective.VehicleDamageDelaySeconds,
		VehicleFireDelaySeconds = if accelerated then 0.2 else config.CentralObjective.VehicleFireDelaySeconds,
	}
	return self
end

function CaptureService:SetEconomyService(economyService)
	self.EconomyService = economyService
end

function CaptureService:SetMovementIntegrityService(movementIntegrityService)
	self.MovementIntegrityService = movementIntegrityService
end

function CaptureService:_movementEligible(player, allowVehicle)
	if allowVehicle and player:GetAttribute("MovementIntegrityVehicleEntryAuthorized") == true then
		return true
	end
	return self.MovementIntegrityService ~= nil
		and self.MovementIntegrityService:ValidateGameplayPose(player)
end

function CaptureService:_markCaptureParticipants(teamId, participants)
	if not self.EconomyService then
		return
	end
	local ok, failure = pcall(function()
		self.EconomyService:RecordCaptureActivity(teamId, participants)
	end)
	if not ok then
		warn("[TRI-FRONT] capture activity accounting failed: " .. tostring(failure))
	end
end

function CaptureService:_baseCapturePausedForStudioTest()
	if not self.MultiplayerSmokeTest then
		return false
	end
	local testFolder = ReplicatedStorage:FindFirstChild("MultiplayerTest")
	return testFolder ~= nil
		and testFolder:GetAttribute("Protocol") == "TriFrontMultiplayerSmoke"
		and testFolder:GetAttribute("PauseBaseCapture") == true
end

function CaptureService:SetCapturedCallback(callback)
	self.CapturedCallback = callback
end

function CaptureService:SetObjectiveCapturedCallback(callback)
	self.ObjectiveCapturedCallback = callback
end

function CaptureService:SetEnabled(enabled)
	self.Enabled = enabled
	if not enabled then
		for baseId, state in self.States do
			state.CaptureTeamId = 0
			state.Progress = 0
			state.Contested = false
			state.LeadingTeamId = 0
			state.LeadAdvantage = 0
			state.CaptureMultiplier = 1
			self.MapService:SetCaptureState(baseId, 0, 0, false, 0, 0, 1)
		end
		for objectiveId, state in self.ObjectiveStates do
			state.Active = false
			state.StableSeconds = 0
			self.MapService:SetObjectiveCaptureState(
				objectiveId,
				state.CaptureTeamId,
				state.Progress,
				state.Contested,
				false
			)
		end
	end
end

function CaptureService:_getBaseTeamCounts(baseRecord)
	local counts = {}
	local participantsByTeam = {}
	for _, teamId in self.TeamIds do
		counts[teamId] = 0
		participantsByTeam[teamId] = {}
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local spawnProtected = character and character:FindFirstChildOfClass("ForceField") ~= nil
		if self:_movementEligible(player, true)
			and humanoid and root and root:IsA("BasePart") and humanoid.Health > 0 and not spawnProtected
		then
			local seat = humanoid.SeatPart
			local isJet = seat and seat:GetAttribute("VehicleType") == "Jet"
			local offset = root.Position - baseRecord.Position
			local horizontalDistance = Vector2.new(offset.X, offset.Z).Magnitude
			if not isJet and math.abs(offset.Y) <= 24 and horizontalDistance <= self.Config.Map.CaptureRadius then
				local teamId = self.TeamService:GetTeamId(player)
				if teamId and counts[teamId] ~= nil then
					counts[teamId] += 1
					table.insert(participantsByTeam[teamId], player)
				end
			end
		end
	end
	return counts, participantsByTeam
end

function CaptureService:_getObjectiveTeamCounts(record)
	local counts = {}
	local participantsByTeam = {}
	for _, teamData in self.Config.Teams do
		counts[teamData.Id] = 0
		participantsByTeam[teamData.Id] = {}
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local spawnProtected = character and character:FindFirstChildOfClass("ForceField") ~= nil
		-- The central objective is captured on foot; enemy ground vehicles suppress its wider supply perimeter below.
		if humanoid
			and self:_movementEligible(player, false)
			and root
			and root:IsA("BasePart")
			and humanoid.Health > 0
			and humanoid.SeatPart == nil
			and not spawnProtected
		then
			local offset = root.Position - record.Position
			local horizontalDistance = Vector2.new(offset.X, offset.Z).Magnitude
			if math.abs(offset.Y) <= self.Config.CentralObjective.VerticalTolerance
				and horizontalDistance <= record.CaptureRadius
			then
				local teamId = self.TeamService:GetTeamId(player)
				if teamId and counts[teamId] ~= nil then
					counts[teamId] += 1
					table.insert(participantsByTeam[teamId], player)
				end
			end
		end
	end
	return counts, participantsByTeam
end

function CaptureService:_objectiveLeader(counts)
	local highest = 0
	local secondHighest = 0
	local leaderId = nil
	local leadersAtHighest = 0
	for _, teamData in self.Config.Teams do
		local count = counts[teamData.Id] or 0
		if count > highest then
			secondHighest = highest
			highest = count
			leaderId = teamData.Id
			leadersAtHighest = 1
		elseif count == highest and count > 0 then
			leadersAtHighest += 1
		elseif count > secondHighest then
			secondHighest = count
		end
	end
	if highest <= 0 then
		return nil, 0, false
	end
	if leadersAtHighest >= 2 then
		return nil, 0, true
	end
	return leaderId, math.max(1, highest - secondHighest), false
end

function CaptureService:_hasObjectiveSupplyThreat(record, ownerTeamId)
	if ownerTeamId == 0 then
		return false
	end
	for _, player in Players:GetPlayers() do
		local teamId = self.TeamService:GetTeamId(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local spawnProtected = character and character:FindFirstChildOfClass("ForceField") ~= nil
		local seat = humanoid and humanoid.SeatPart
		local isJet = seat and seat:GetAttribute("VehicleType") == "Jet"
		if teamId ~= nil
			and teamId ~= ownerTeamId
			and self:_movementEligible(player, true)
			and humanoid
			and humanoid.Health > 0
			and root
			and root:IsA("BasePart")
			and not spawnProtected
			and not isJet
		then
			local offset = root.Position - record.Position
			if math.abs(offset.Y) <= self.Config.CentralObjective.VerticalTolerance
				and Vector2.new(offset.X, offset.Z).Magnitude <= self.Config.CentralObjective.SupplyRadius
			then
				return true
			end
		end
	end
	return false
end

function CaptureService:_tickBase(baseRecord, state, deltaTime)
	local counts, participantsByTeam = self:_getBaseTeamCounts(baseRecord)
	local oldProgress = state.Progress
	local result = CaptureMath.Step({
		TeamIds = self.TeamIds,
		Counts = counts,
		OwnerTeamId = baseRecord.OwnerTeamId,
		CaptureTeamId = state.CaptureTeamId,
		Progress = state.Progress,
		DeltaTime = deltaTime,
		CaptureSeconds = self.Timing.CaptureSeconds,
		RecoverySeconds = self.Timing.RecoverySeconds,
		EmptyDecaySeconds = self.Timing.EmptyDecaySeconds,
		AdvantageMultipliers = self.Config.Capture.AdvantageMultipliers,
	})

	state.CaptureTeamId = result.CaptureTeamId
	state.Progress = result.Progress
	state.Contested = result.Contested
	state.LeadingTeamId = result.LeadingTeamId
	state.LeadAdvantage = result.LeadAdvantage
	state.CaptureMultiplier = result.Multiplier
	local activeParticipants = participantsByTeam[result.LeadingTeamId] or {}
	if result.LeadingTeamId ~= 0 and (result.Progress > oldProgress or result.CapturedTeamId ~= 0) then
		self:_markCaptureParticipants(result.LeadingTeamId, activeParticipants)
	end

	if result.CapturedTeamId ~= 0 then
		local newOwnerId = result.CapturedTeamId
		self.CaptureSerial += 1
		self.MapService:SetBaseOwner(baseRecord.Id, newOwnerId)
		if self.CapturedCallback then
			self.CapturedCallback(baseRecord.Id, newOwnerId, participantsByTeam[newOwnerId] or {}, self.CaptureSerial)
		end
	end

	self.MapService:SetCaptureState(
		baseRecord.Id,
		state.CaptureTeamId,
		state.Progress,
		state.Contested,
		state.LeadingTeamId,
		state.LeadAdvantage,
		state.CaptureMultiplier
	)
end

function CaptureService:_tickObjective(record, state, deltaTime)
	local counts, participantsByTeam = self:_getObjectiveTeamCounts(record)
	local leaderId, advantage, tied = self:_objectiveLeader(counts)
	local oldProgress = state.Progress
	local previousOwnerTeamId = state.OwnerTeamId
	state.Contested = tied

	if tied then
		state.EmptySeconds = 0
	elseif leaderId then
		state.EmptySeconds = 0
		if leaderId == state.OwnerTeamId then
			state.Progress = math.max(0, state.Progress - deltaTime / self.Timing.ObjectiveRecoverySeconds)
			if state.Progress <= 0 then
				state.CaptureTeamId = 0
			end
		elseif state.CaptureTeamId == 0 or state.CaptureTeamId == leaderId then
			state.CaptureTeamId = leaderId
			local multiplierIndex = math.clamp(advantage, 1, #self.Config.CentralObjective.AdvantageMultipliers)
			local multiplier = self.Config.CentralObjective.AdvantageMultipliers[multiplierIndex]
			local duration = if state.OwnerTeamId == 0
				then self.Timing.ObjectiveCaptureSeconds
				else self.Timing.ObjectiveNeutralizeSeconds
			state.Progress = math.min(1, state.Progress + deltaTime * multiplier / duration)
		else
			state.Progress = math.max(0, state.Progress - deltaTime / self.Timing.ObjectiveRecoverySeconds)
			if state.Progress <= 0 then
				state.CaptureTeamId = leaderId
			end
		end
	else
		state.EmptySeconds += deltaTime
		if state.EmptySeconds > self.Timing.ObjectiveEmptyGraceSeconds then
			state.Progress = math.max(0, state.Progress - deltaTime / self.Timing.ObjectiveEmptyDecaySeconds)
			if state.Progress <= 0 then
				state.CaptureTeamId = 0
			end
		end
	end

	if state.Progress >= 1 and state.CaptureTeamId ~= 0 then
		if state.OwnerTeamId ~= 0 then
			state.OwnerTeamId = 0
			self.MapService:SetObjectiveOwner(record.Id, 0)
			state.Progress = 0
		else
			local newOwnerId = state.CaptureTeamId
			state.OwnerTeamId = newOwnerId
			state.Progress = 0
			state.CaptureTeamId = 0
			self.MapService:SetObjectiveOwner(record.Id, newOwnerId)
			self.CaptureSerial += 1
			if self.ObjectiveCapturedCallback then
				self.ObjectiveCapturedCallback(
					record.Id,
					newOwnerId,
					participantsByTeam[newOwnerId] or {},
					self.CaptureSerial
				)
			end
		end
		state.StableSeconds = 0
	end
	if leaderId and (state.Progress > oldProgress or state.OwnerTeamId ~= previousOwnerTeamId) then
		self:_markCaptureParticipants(leaderId, participantsByTeam[leaderId] or {})
	end

	local supplyThreat = self:_hasObjectiveSupplyThreat(record, state.OwnerTeamId)
	local stable = state.OwnerTeamId ~= 0
		and state.CaptureTeamId == 0
		and state.Progress <= 0
		and not state.Contested
		and not supplyThreat
	if stable then
		state.StableSeconds += deltaTime
	else
		state.StableSeconds = 0
	end
	local wasActive = state.Active
	state.Active = self.Enabled and stable and state.StableSeconds >= self.Timing.ObjectiveStabilizeSeconds
	if state.Active and not wasActive then
		self.SupplyAccumulator = 0
		self.AmmoAccumulator = 0
		self.ObjectiveActivatedThisTick = true
	end
	self.MapService:SetObjectiveCaptureState(
		record.Id,
		state.CaptureTeamId,
		state.Progress,
		state.Contested,
		state.Active
	)
end

function CaptureService:_playerInsideSupply(player, record, teamId)
	if self.TeamService:GetTeamId(player) ~= teamId then
		return nil
	end
	if not self:_movementEligible(player, true) then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	local offset = root.Position - record.Position
	if math.abs(offset.Y) > self.Config.CentralObjective.VerticalTolerance
		or Vector2.new(offset.X, offset.Z).Magnitude > self.Config.CentralObjective.SupplyRadius
	then
		return nil
	end
	return humanoid
end

function CaptureService:_applyHealthAndRepairs()
	local now = os.clock()
	for objectiveId, state in self.ObjectiveStates do
		local record = self.MapService:GetObjectives()[objectiveId]
		if record and state.Active and state.OwnerTeamId ~= 0 then
			for _, player in Players:GetPlayers() do
				local humanoid = self:_playerInsideSupply(player, record, state.OwnerTeamId)
				local lastDamageAttribute = player:GetAttribute("LastDamageAt")
				local lastDamageAt = if typeof(lastDamageAttribute) == "number" then lastDamageAttribute else 0
				if humanoid and now - lastDamageAt >= self.Timing.HealthDamageDelaySeconds then
					humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + self.Config.CentralObjective.HealthPerTick)
				end
			end
			self.VehicleService:RepairTeamVehiclesInRadius(
				state.OwnerTeamId,
				record.Position,
				self.Config.CentralObjective.SupplyRadius,
				self.Config.CentralObjective.VerticalTolerance,
				self.Config.CentralObjective.VehicleRepairFractionPerTick,
				self.Config.CentralObjective.VehicleRepairCapFraction,
				self.Timing.VehicleDamageDelaySeconds,
				self.Timing.VehicleFireDelaySeconds
			)
		end
	end
end

function CaptureService:_applyAmmoSupply()
	for objectiveId, state in self.ObjectiveStates do
		local record = self.MapService:GetObjectives()[objectiveId]
		if record and state.Active and state.OwnerTeamId ~= 0 then
			for _, player in Players:GetPlayers() do
				if self:_playerInsideSupply(player, record, state.OwnerTeamId) then
					self.CombatService:ResupplyPlayer(player)
				end
			end
		end
	end
end

function CaptureService:ResetBases()
	for _, baseData in self.Config.Bases do
		local state = self.States[baseData.Id]
		if not state then
			state = {
				CaptureTeamId = 0,
				Progress = 0,
				Contested = false,
				LeadingTeamId = 0,
				LeadAdvantage = 0,
				CaptureMultiplier = 1,
			}
			self.States[baseData.Id] = state
		else
			state.CaptureTeamId = 0
			state.Progress = 0
			state.Contested = false
			state.LeadingTeamId = 0
			state.LeadAdvantage = 0
			state.CaptureMultiplier = 1
		end

		self.MapService:SetBaseOwner(baseData.Id, baseData.InitialTeamId)
		self.MapService:SetCaptureState(baseData.Id, 0, 0, false, 0, 0, 1)
	end
end

function CaptureService:ResetObjectives()
	for objectiveId, record in self.MapService:GetObjectives() do
		local state = self.ObjectiveStates[objectiveId]
		if not state then
			state = {}
			self.ObjectiveStates[objectiveId] = state
		end
		state.OwnerTeamId = record.InitialOwnerTeamId
		state.CaptureTeamId = 0
		state.Progress = 0
		state.Contested = false
		state.Active = false
		state.EmptySeconds = 0
		state.StableSeconds = 0
		self.MapService:SetObjectiveOwner(objectiveId, record.InitialOwnerTeamId)
		self.MapService:SetObjectiveCaptureState(objectiveId, 0, 0, false, false)
	end
	self.SupplyAccumulator = 0
	self.AmmoAccumulator = 0
end

function CaptureService:ResetRoundState()
	self:ResetBases()
	self:ResetObjectives()
end

function CaptureService:Start()
	if self.Running then
		return
	end
	assert(self.MovementIntegrityService, "CaptureService requires MovementIntegrityService")

	self.Running = true
	self:ResetRoundState()
	self.Enabled = true

	task.spawn(function()
		while self.Running do
			task.wait(self.Timing.TickSeconds)
			if self.Enabled then
				self.ObjectiveActivatedThisTick = false
				if not self:_baseCapturePausedForStudioTest() then
					for baseId, baseRecord in self.MapService:GetBases() do
						if not self.Enabled then
							break
						end
						local state = self.States[baseId]
						if state then
							self:_tickBase(baseRecord, state, self.Timing.TickSeconds)
						end
					end
				end
				if self.Enabled then
					for objectiveId, record in self.MapService:GetObjectives() do
						local state = self.ObjectiveStates[objectiveId]
						if state then
							self:_tickObjective(record, state, self.Timing.TickSeconds)
						end
					end
					if not self.ObjectiveActivatedThisTick then
						self.SupplyAccumulator += self.Timing.TickSeconds
						self.AmmoAccumulator += self.Timing.TickSeconds
						if self.SupplyAccumulator >= self.Timing.SupplyTickSeconds then
							self.SupplyAccumulator %= self.Timing.SupplyTickSeconds
							self:_applyHealthAndRepairs()
						end
						if self.AmmoAccumulator >= self.Timing.AmmoPulseSeconds then
							self.AmmoAccumulator %= self.Timing.AmmoPulseSeconds
							self:_applyAmmoSupply()
						end
					end
				end
			end
		end
	end)
end

return CaptureService
