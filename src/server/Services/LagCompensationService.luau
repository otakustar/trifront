--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LagCompensationSpec = require(ReplicatedStorage.Shared.LagCompensationSpec)

local LagCompensationService = {}
LagCompensationService.__index = LagCompensationService

local activeStudioTestInstance = nil

local function vectorTable(vector)
	return { X = vector.X, Y = vector.Y, Z = vector.Z }
end

local function isFiniteNumber(value)
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function isFiniteVector3(value)
	return typeof(value) == "Vector3"
		and isFiniteNumber(value.X)
		and isFiniteNumber(value.Y)
		and isFiniteNumber(value.Z)
end

local function roundDistance(value)
	return if isFiniteNumber(value) and value >= 0 then math.round(value * 100) / 100 else -1
end

local function studioSafeUserId(userId)
	if userId == 0 then
		return 0
	end
	if RunService:IsStudio() then
		return math.max(1, math.abs(userId))
	end
	return userId
end

function LagCompensationService.GetStudioTestInstance()
	return if RunService:IsStudio() then activeStudioTestInstance else nil
end

function LagCompensationService.new(config, gameState, teamService, loadoutService)
	local self = setmetatable({}, LagCompensationService)
	self.Config = config
	self.Spec = config.LagCompensation
	self.GameState = gameState
	self.TeamService = teamService
	self.LoadoutService = loadoutService
	self.Histories = {}
	self.Telemetry = {}
	self.SetupPlayers = {}
	self.Accumulator = 0
	self.EvaluationTotal = 0
	self.ShadowCandidateTotal = 0
	self.MatchTotal = 0
	self.ErrorTotal = 0
	self.Started = false
	if RunService:IsStudio() then
		activeStudioTestInstance = self
	end
	return self
end

function LagCompensationService:_telemetry(player)
	local state = self.Telemetry[player.UserId]
	if state then
		return state
	end
	state = {
		EvaluationCount = 0,
		ShadowCandidateCount = 0,
		MatchCount = 0,
		Revision = 0,
		Code = self.Spec.Codes.INITIAL,
		ShotAgeSeconds = 0,
		CandidateUserId = 0,
		CandidatePart = "",
		CurrentUserId = 0,
		CandidateDistance = -1,
		ObstructionDistance = -1,
		OriginOffset = -1,
		Applied = false,
	}
	self.Telemetry[player.UserId] = state
	return state
end

function LagCompensationService:_publishPlayer(player, state)
	player:SetAttribute("LagCompensationReady", true)
	player:SetAttribute("LagCompensationVersion", self.Spec.Version)
	player:SetAttribute("LagCompensationMode", self.Spec.Mode)
	player:SetAttribute("LagCompensationEvaluationCount", state.EvaluationCount)
	player:SetAttribute("LagCompensationShadowCandidateCount", state.ShadowCandidateCount)
	player:SetAttribute("LagCompensationMatchCount", state.MatchCount)
	player:SetAttribute("LagCompensationRevision", state.Revision)
	player:SetAttribute("LagCompensationCode", state.Code)
	player:SetAttribute("LagCompensationShotAgeMs", math.round(state.ShotAgeSeconds * 1000))
	player:SetAttribute("LagCompensationCandidateUserId", state.CandidateUserId)
	player:SetAttribute("LagCompensationCandidatePart", state.CandidatePart)
	player:SetAttribute("LagCompensationCurrentUserId", state.CurrentUserId)
	player:SetAttribute("LagCompensationCandidateDistance", state.CandidateDistance)
	player:SetAttribute("LagCompensationObstructionDistance", state.ObstructionDistance)
	player:SetAttribute("LagCompensationOriginOffset", state.OriginOffset)
	player:SetAttribute("LagCompensationApplied", false)
end

function LagCompensationService:_record(player, ageSeconds, result)
	local state = self:_telemetry(player)
	state.EvaluationCount += 1
	state.Revision += 1
	state.Code = result.Code
	state.ShotAgeSeconds = if isFiniteNumber(ageSeconds) then ageSeconds else 0
	state.CandidateUserId = result.CandidateUserId or 0
	state.CandidatePart = result.CandidatePart or ""
	state.CurrentUserId = result.CurrentUserId or 0
	state.CandidateDistance = roundDistance(result.CandidateDistance)
	state.ObstructionDistance = roundDistance(result.ObstructionDistance)
	state.OriginOffset = roundDistance(result.OriginOffset)
	state.Applied = false

	self.EvaluationTotal += 1
	if result.ShadowCandidate == true then
		state.ShadowCandidateCount += 1
		self.ShadowCandidateTotal += 1
	end
	if result.Code == self.Spec.Codes.MATCH then
		state.MatchCount += 1
		self.MatchTotal += 1
	end
	if result.Code == self.Spec.Codes.ERROR then
		self.ErrorTotal += 1
	end
	self:_publishPlayer(player, state)

	self.GameState:SetAttribute("LagCompensationEvaluationTotal", self.EvaluationTotal)
	self.GameState:SetAttribute("LagCompensationShadowCandidateTotal", self.ShadowCandidateTotal)
	self.GameState:SetAttribute("LagCompensationMatchTotal", self.MatchTotal)
	self.GameState:SetAttribute("LagCompensationErrorTotal", self.ErrorTotal)
	self.GameState:SetAttribute("LagCompensationLastUserId", player.UserId)
	self.GameState:SetAttribute("LagCompensationLastCandidateUserId", state.CandidateUserId)
	self.GameState:SetAttribute("LagCompensationLastCode", state.Code)
	self.GameState:SetAttribute("LagCompensationRevision", (tonumber(self.GameState:GetAttribute("LagCompensationRevision")) or 0) + 1)
	self.GameState:SetAttribute("LagCompensationApplied", false)
end

function LagCompensationService:_clearHistory(player)
	self.Histories[player.UserId] = nil
end

function LagCompensationService:_samplePlayer(player, now)
	if not self.Config.CombatIntegrity.IsActiveRound(self.GameState:GetAttribute("RoundPhase")) then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	if not character
		or not humanoid
		or humanoid.Health <= 0
		or humanoid.SeatPart ~= nil
		or not root
		or not root:IsA("BasePart")
		or not head
		or not head:IsA("BasePart")
	then
		self:_clearHistory(player)
		return
	end
	local spawnSerial = self.LoadoutService:GetSpawnSerial(player)
	if not self.LoadoutService:IsCurrentCharacter(player, character, spawnSerial) then
		self:_clearHistory(player)
		return
	end

	local history = self.Histories[player.UserId]
	if not history or history.Character ~= character or history.SpawnSerial ~= spawnSerial then
		history = {
			Character = character,
			SpawnSerial = spawnSerial,
			Samples = {},
		}
		self.Histories[player.UserId] = history
	end
	local samples = history.Samples
	table.insert(samples, {
		ServerTime = now,
		Character = character,
		SpawnSerial = spawnSerial,
		RootCFrame = root.CFrame,
		HeadPosition = head.Position,
	})
	local earliest = now - self.Spec.HistorySeconds
	while #samples > 0 and (samples[1].ServerTime < earliest or #samples > self.Spec.MaximumSnapshots) do
		table.remove(samples, 1)
	end
end

function LagCompensationService:_resolveHistoricalSample(player, shotTime)
	local history = self.Histories[player.UserId]
	if not history
		or player.Character ~= history.Character
		or not self.LoadoutService:IsCurrentCharacter(player, history.Character, history.SpawnSerial)
	then
		return nil, self.Spec.Codes.NO_HISTORY
	end
	local selection = self.Spec.ResolveHistoryWindow(history.Samples, shotTime)
	if not selection.Eligible then
		return nil, selection.Code
	end
	local lower = history.Samples[selection.LowerIndex]
	local upper = history.Samples[selection.UpperIndex]
	if not lower
		or not upper
		or lower.Character ~= history.Character
		or upper.Character ~= history.Character
		or lower.SpawnSerial ~= history.SpawnSerial
		or upper.SpawnSerial ~= history.SpawnSerial
	then
		return nil, self.Spec.Codes.INVALID_HISTORY
	end
	if lower == upper then
		return {
			ServerTime = lower.ServerTime,
			Character = history.Character,
			SpawnSerial = history.SpawnSerial,
			RootCFrame = lower.RootCFrame,
			HeadPosition = lower.HeadPosition,
			SelectionCode = selection.Code,
		}, selection.Code
	end
	return {
		ServerTime = shotTime,
		Character = history.Character,
		SpawnSerial = history.SpawnSerial,
		RootCFrame = lower.RootCFrame:Lerp(upper.RootCFrame, selection.Alpha),
		HeadPosition = lower.HeadPosition:Lerp(upper.HeadPosition, selection.Alpha),
		SelectionCode = selection.Code,
	}, selection.Code
end

function LagCompensationService:_isCurrentTargetEligible(player, historicalSample)
	local character = player.Character
	if not character
		or character ~= historicalSample.Character
		or not self.LoadoutService:IsCurrentCharacter(player, character, historicalSample.SpawnSerial)
	then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and humanoid.SeatPart == nil
end

function LagCompensationService:_staticObstructionDistance(origin, direction, maximumDistance)
	local exclusions = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclusions, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclusions
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local result = Workspace:Raycast(origin, direction * maximumDistance, params)
	return if result then (result.Position - origin).Magnitude else nil
end

function LagCompensationService:_candidateDistance(origin, direction, maximumDistance, sample)
	local headDistance = self.Spec.RaySphereDistance(
		vectorTable(origin),
		vectorTable(direction),
		vectorTable(sample.HeadPosition),
		self.Spec.HeadRadius,
		maximumDistance
	)
	local localOrigin = sample.RootCFrame:PointToObjectSpace(origin)
	local localDirection = sample.RootCFrame:VectorToObjectSpace(direction)
	local bodyDistance = self.Spec.RayAabbDistance(
		vectorTable(localOrigin),
		vectorTable(localDirection),
		{ X = 0, Y = 0, Z = 0 },
		self.Spec.BodyHalfSize,
		maximumDistance
	)
	if headDistance and (not bodyDistance or headDistance <= bodyDistance + self.Spec.HeadPriorityPaddingStuds) then
		return headDistance, "Head"
	end
	if bodyDistance then
		return bodyDistance, "Body"
	end
	return nil, ""
end

function LagCompensationService:_observe(shooter, currentOrigin, direction, maximumDistance, requestContext, currentHitUserId)
	local age = requestContext and requestContext.AgeSeconds
	local ageResult = self.Spec.ResolveAge(age)
	if not ageResult.Eligible then
		return {
			Code = ageResult.Code,
			CurrentUserId = currentHitUserId or 0,
			CandidateUserId = 0,
			ShadowCandidate = false,
			CandidatePart = "",
			CandidateDistance = -1,
			ObstructionDistance = -1,
			OriginOffset = -1,
		}
	end
	if not self.Config.CombatIntegrity.IsActiveRound(self.GameState:GetAttribute("RoundPhase")) then
		return {
			Code = self.Spec.Codes.ROUND_INACTIVE,
			CurrentUserId = currentHitUserId or 0,
			CandidateUserId = 0,
			ShadowCandidate = false,
		}
	end
	if not isFiniteVector3(currentOrigin)
		or not isFiniteVector3(direction)
		or direction.Magnitude <= 1e-8
		or not isFiniteNumber(maximumDistance)
		or maximumDistance <= 0
	then
		return {
			Code = self.Spec.Codes.ERROR,
			CurrentUserId = currentHitUserId or 0,
			CandidateUserId = 0,
			ShadowCandidate = false,
		}
	end

	local receivedAt = Workspace:GetServerTimeNow()
	local shotTime = receivedAt - ageResult.AgeSeconds
	local shooterSample = self:_resolveHistoricalSample(shooter, shotTime)
	if not shooterSample then
		return {
			Code = self.Spec.Codes.NO_SHOOTER_HISTORY,
			CurrentUserId = currentHitUserId or 0,
			CandidateUserId = 0,
			ShadowCandidate = false,
			OriginOffset = -1,
		}
	end

	local unitDirection = direction.Unit
	local rayDistance = math.min(maximumDistance, self.Spec.MaximumRayDistanceStuds)
	local historicalOrigin = shooterSample.HeadPosition
	local obstructionDistance = self:_staticObstructionDistance(historicalOrigin, unitDirection, rayDistance)
	local nearestPlayer = nil
	local nearestDistance = nil
	local nearestPart = ""
	for _, target in Players:GetPlayers() do
		if target ~= shooter then
			local targetSample = self:_resolveHistoricalSample(target, shotTime)
			if targetSample and self:_isCurrentTargetEligible(target, targetSample) then
				local distance, partName = self:_candidateDistance(historicalOrigin, unitDirection, rayDistance, targetSample)
				if distance and (not nearestDistance or distance < nearestDistance or (distance == nearestDistance and target.UserId < nearestPlayer.UserId)) then
					nearestPlayer = target
					nearestDistance = distance
					nearestPart = partName
				end
			end
		end
	end

	local candidateUserId = if nearestPlayer then studioSafeUserId(nearestPlayer.UserId) else 0
	local shooterTeamId = self.TeamService:GetTeamId(shooter)
	local candidateTeamId = if nearestPlayer then self.TeamService:GetTeamId(nearestPlayer) else nil
	local friendly = nearestPlayer ~= nil and shooterTeamId ~= nil and shooterTeamId == candidateTeamId
	local occluded = nearestDistance ~= nil
		and obstructionDistance ~= nil
		and nearestDistance > obstructionDistance + self.Spec.StaticSurfacePaddingStuds
	local observation = self.Spec.ResolveObservation(
		studioSafeUserId(currentHitUserId or 0),
		candidateUserId,
		friendly,
		occluded
	)
	return {
		Code = observation.Code,
		CurrentUserId = observation.CurrentUserId,
		CandidateUserId = observation.CandidateUserId,
		ShadowCandidate = observation.ShadowCandidate,
		CandidatePart = nearestPart,
		CandidateDistance = nearestDistance or -1,
		ObstructionDistance = obstructionDistance or -1,
		OriginOffset = (currentOrigin - historicalOrigin).Magnitude,
	}
end

function LagCompensationService:ObserveInfantryShot(shooter, currentOrigin, direction, maximumDistance, requestContext, currentHitUserId)
	local ageSeconds = if requestContext then requestContext.AgeSeconds else 0
	local ok, result = xpcall(function()
		return self:_observe(shooter, currentOrigin, direction, maximumDistance, requestContext, currentHitUserId)
	end, debug.traceback)
	if not ok then
		warn(string.format("[LagCompensationService] shadow observation failed: %s", tostring(result)))
		result = {
			Code = self.Spec.Codes.ERROR,
			CurrentUserId = currentHitUserId or 0,
			CandidateUserId = 0,
			ShadowCandidate = false,
		}
	end
	local recordOk, recordFailure = xpcall(function()
		self:_record(shooter, ageSeconds, result)
	end, debug.traceback)
	if not recordOk then
		pcall(warn, string.format("[LagCompensationService] shadow telemetry failed: %s", tostring(recordFailure)))
	end
end

function LagCompensationService:GetSnapshot(player)
	local state = player and self.Telemetry[player.UserId]
	if not state then
		return nil
	end
	return {
		Version = self.Spec.Version,
		Mode = self.Spec.Mode,
		EvaluationCount = state.EvaluationCount,
		ShadowCandidateCount = state.ShadowCandidateCount,
		MatchCount = state.MatchCount,
		Revision = state.Revision,
		Code = state.Code,
		ShotAgeSeconds = state.ShotAgeSeconds,
		CandidateUserId = state.CandidateUserId,
		CandidatePart = state.CandidatePart,
		CurrentUserId = state.CurrentUserId,
		CandidateDistance = state.CandidateDistance,
		ObstructionDistance = state.ObstructionDistance,
		OriginOffset = state.OriginOffset,
		Applied = false,
	}
end

function LagCompensationService:GetHistorySnapshot(player)
	local history = player and self.Histories[player.UserId]
	if not history then
		return nil
	end
	local samples = {}
	for _, sample in history.Samples do
		table.insert(samples, {
			ServerTime = sample.ServerTime,
			Character = sample.Character,
			SpawnSerial = sample.SpawnSerial,
			RootCFrame = sample.RootCFrame,
			HeadPosition = sample.HeadPosition,
		})
	end
	return {
		Character = history.Character,
		SpawnSerial = history.SpawnSerial,
		Samples = samples,
	}
end

function LagCompensationService:ResetRound()
	table.clear(self.Histories)
end

function LagCompensationService:_setupPlayer(player)
	if self.SetupPlayers[player.UserId] then
		return
	end
	self.SetupPlayers[player.UserId] = true
	self:_publishPlayer(player, self:_telemetry(player))
end

function LagCompensationService:Start()
	if self.Started then
		return
	end
	self.Started = true
	assert(self.Spec == LagCompensationSpec, "LagCompensationService config mismatch")
	self.GameState:SetAttribute("LagCompensationServiceReady", true)
	self.GameState:SetAttribute("LagCompensationVersion", self.Spec.Version)
	self.GameState:SetAttribute("LagCompensationMode", self.Spec.Mode)
	self.GameState:SetAttribute("LagCompensationSampleIntervalMs", self.Spec.SampleIntervalSeconds * 1000)
	self.GameState:SetAttribute("LagCompensationHistoryMs", self.Spec.HistorySeconds * 1000)
	self.GameState:SetAttribute("LagCompensationMaximumRewindMs", self.Spec.MaximumRewindSeconds * 1000)
	self.GameState:SetAttribute("LagCompensationMaximumSnapshots", self.Spec.MaximumSnapshots)
	self.GameState:SetAttribute("LagCompensationEvaluationTotal", 0)
	self.GameState:SetAttribute("LagCompensationShadowCandidateTotal", 0)
	self.GameState:SetAttribute("LagCompensationMatchTotal", 0)
	self.GameState:SetAttribute("LagCompensationErrorTotal", 0)
	self.GameState:SetAttribute("LagCompensationLastUserId", 0)
	self.GameState:SetAttribute("LagCompensationLastCandidateUserId", 0)
	self.GameState:SetAttribute("LagCompensationLastCode", self.Spec.Codes.INITIAL)
	self.GameState:SetAttribute("LagCompensationRevision", 0)
	self.GameState:SetAttribute("LagCompensationApplied", false)

	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.Histories[player.UserId] = nil
		self.Telemetry[player.UserId] = nil
		self.SetupPlayers[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end
	self.GameState:GetAttributeChangedSignal("RoundPhase"):Connect(function()
		self:ResetRound()
	end)
	RunService.Heartbeat:Connect(function(deltaTime)
		self.Accumulator += math.min(deltaTime, 0.5)
		if self.Accumulator < self.Spec.SampleIntervalSeconds then
			return
		end
		self.Accumulator %= self.Spec.SampleIntervalSeconds
		local now = Workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			self:_samplePlayer(player, now)
		end
	end)
end

return LagCompensationService
