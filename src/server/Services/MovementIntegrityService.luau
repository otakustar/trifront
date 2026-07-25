--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MovementIntegritySpec = require(ReplicatedStorage.Shared.MovementIntegritySpec)

local MovementIntegrityService = {}
MovementIntegrityService.__index = MovementIntegrityService

local activeStudioTestInstance = nil

local function studioSmokeBypassActive()
	if not RunService:IsStudio() then
		return false
	end
	local testFolder = ReplicatedStorage:FindFirstChild("MultiplayerTest")
	return testFolder ~= nil
		and testFolder:GetAttribute("Protocol") == "TriFrontMultiplayerSmoke"
		and testFolder:GetAttribute("Stage") ~= "MOVEMENT_INTEGRITY"
end

local function disconnectAll(connections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function horizontalDistance(left, right)
	local deltaX = left.X - right.X
	local deltaZ = left.Z - right.Z
	return math.sqrt(deltaX * deltaX + deltaZ * deltaZ)
end

local function isFiniteVector3(value)
	return typeof(value) == "Vector3"
		and MovementIntegritySpec.IsFiniteNumber(value.X)
		and MovementIntegritySpec.IsFiniteNumber(value.Y)
		and MovementIntegritySpec.IsFiniteNumber(value.Z)
end

local function normalizedCFrame(value)
	if typeof(value) ~= "CFrame" then
		return nil
	end
	for _, component in { value:GetComponents() } do
		if not MovementIntegritySpec.IsFiniteNumber(component) then
			return nil
		end
	end
	local position = value.Position
	local look = Vector3.new(value.LookVector.X, 0, value.LookVector.Z)
	if not isFiniteVector3(position) or not isFiniteVector3(look) then
		return nil
	end
	if look.Magnitude < 0.001 then
		look = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(position, position + look.Unit)
end

local function isManagedVehicleSeat(seatPart)
	if not seatPart or not seatPart:IsA("VehicleSeat") then
		return false
	end
	local model = seatPart:FindFirstAncestorOfClass("Model")
	local runtime = Workspace:FindFirstChild("TriFrontRuntime")
	if not model or not runtime then
		return false
	end
	return MovementIntegritySpec.IsManagedVehicleSeatIdentity(
		seatPart:GetAttribute("VehicleId"),
		seatPart:GetAttribute("VehicleType"),
		model:GetAttribute("VehicleId"),
		model:GetAttribute("VehicleType"),
		model:IsDescendantOf(runtime)
	)
end

local function rootState(root)
	local rootCFrame = normalizedCFrame(root.CFrame)
	local linearVelocity = root.AssemblyLinearVelocity
	local angularVelocity = root.AssemblyAngularVelocity
	local linearValid = isFiniteVector3(linearVelocity)
	local angularValid = isFiniteVector3(angularVelocity)
	local rootPhysics = MovementIntegritySpec.ResolveRootPhysicsState(
		root.Anchored,
		if linearValid then linearVelocity.Magnitude else nil,
		if angularValid then angularVelocity.Magnitude else nil
	)
	local kinematicsValid = rootPhysics.Valid or rootPhysics.Code == "ROOT_ANCHORED"
	return rootCFrame, kinematicsValid, linearVelocity, rootPhysics
end

local function expectedRootFromPart(part, root, allowedRadius)
	if not part or not part:IsA("BasePart") then
		return nil
	end
	local partCFrame = normalizedCFrame(part.CFrame)
	if not partCFrame then
		return nil
	end
	local expected = normalizedCFrame(partCFrame * CFrame.new(0, part.Size.Y * 0.5 + 3.5, 0))
	local current = root and root:IsA("BasePart") and normalizedCFrame(root.CFrame) or nil
	if expected and current and (current.Position - expected.Position).Magnitude <= allowedRadius then
		return current
	end
	return expected
end

local function hasTrueAttributeInAncestors(instance, attributeName)
	local current = instance
	while current and current ~= Workspace do
		if current:GetAttribute(attributeName) == true then
			return true
		end
		current = current.Parent
	end
	return false
end

local function pointToPartSurfaceDistance(part, worldPosition)
	local ok, distance = pcall(function()
		local localPosition = part.CFrame:PointToObjectSpace(worldPosition)
		local halfSize = part.Size * 0.5
		local closest = Vector3.new(
			math.clamp(localPosition.X, -halfSize.X, halfSize.X),
			math.clamp(localPosition.Y, -halfSize.Y, halfSize.Y),
			math.clamp(localPosition.Z, -halfSize.Z, halfSize.Z)
		)
		return (localPosition - closest).Magnitude
	end)
	return if ok and MovementIntegritySpec.IsFiniteNumber(distance) then distance else math.huge
end

local function hasClimbableEnvironment(character, root)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.MaxParts = MovementIntegritySpec.TraversalProbeMaxParts
	local ok, nearbyParts = pcall(function()
		return Workspace:GetPartBoundsInRadius(
			root.Position,
			MovementIntegritySpec.TraversalClimbProbeRadiusStuds,
			params
		)
	end)
	if not ok or type(nearbyParts) ~= "table" then
		return false
	end
	for _, part in nearbyParts do
		if part:IsA("BasePart") and MovementIntegritySpec.IsClimbEnvironmentCandidate(
			part.CanQuery,
			part:IsA("TrussPart"),
			hasTrueAttributeInAncestors(part, MovementIntegritySpec.TraversalClimbableAttribute),
			pointToPartSurfaceDistance(part, root.Position)
		) then
			return true
		end
	end
	return false
end

local function hasWaterEnvironment(root)
	local halfExtent = MovementIntegritySpec.TraversalWaterProbeHalfExtentStuds
	local extent = Vector3.new(halfExtent, halfExtent, halfExtent)
	local region = Region3.new(root.Position - extent, root.Position + extent):ExpandToGrid(
		MovementIntegritySpec.TraversalWaterVoxelResolution
	)
	local ok, materials, occupancies = pcall(function()
		return Workspace.Terrain:ReadVoxels(region, MovementIntegritySpec.TraversalWaterVoxelResolution)
	end)
	if not ok or type(materials) ~= "table" or type(occupancies) ~= "table" then
		return false
	end
	for x = 1, #materials do
		local materialColumn = materials[x]
		local occupancyColumn = occupancies[x]
		for y = 1, #materialColumn do
			local materialRow = materialColumn[y]
			local occupancyRow = occupancyColumn[y]
			for z = 1, #materialRow do
				if materialRow[z] == Enum.Material.Water
					and occupancyRow[z] >= MovementIntegritySpec.TraversalMinimumWaterOccupancy
				then
					return true
				end
			end
		end
	end
	return false
end

local function resolveTraversalExemption(character, humanoid, root)
	local humanoidState = humanoid:GetState()
	local mode = if humanoidState == Enum.HumanoidStateType.Climbing
		then "CLIMBING"
		else if humanoidState == Enum.HumanoidStateType.Swimming
		then "SWIMMING"
		else "NONE"
	local environmentCorroborated = if mode == "CLIMBING"
		then hasClimbableEnvironment(character, root)
		else if mode == "SWIMMING"
		then hasWaterEnvironment(root)
		else false
	return MovementIntegritySpec.ResolveTraversalExemption(mode, environmentCorroborated)
end

local function resolveVerticalContext(character, humanoid, root, state, now)
	local traversal = resolveTraversalExemption(character, humanoid, root)
	local exempt = traversal.Exempt
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	if grounded or exempt then
		state.AirborneSince = nil
	elseif not state.AirborneSince then
		state.AirborneSince = now
	end
	local airborneSeconds = if state.AirborneSince then math.max(0, now - state.AirborneSince) else 0
	return root.AssemblyLinearVelocity.Y, airborneSeconds, grounded, exempt, traversal
end

local function isStaticWallObstacle(instance)
	if instance == Workspace.Terrain then
		return true
	end
	if not instance:IsA("BasePart") or not instance.Anchored or not instance.CanCollide then
		return false
	end
	local current = instance
	while current and current ~= Workspace do
		if current:GetAttribute("DestructibleId") ~= nil
			or current:GetAttribute("MovementIntegrityDynamicObstacle") == true
		then
			return false
		end
		current = current.Parent
	end
	return true
end

local function createWallRaycastParams(character)
	local excluded = { character }
	for _, player in Players:GetPlayers() do
		local otherCharacter = player.Character
		if otherCharacter and otherCharacter ~= character then
			table.insert(excluded, otherCharacter)
		end
	end
	local runtime = Workspace:FindFirstChild("TriFrontRuntime")
	if runtime then
		for _, child in runtime:GetChildren() do
			if child:IsA("Model")
				and (child:GetAttribute("VehicleId") ~= nil or child:GetAttribute("VehicleType") ~= nil)
			then
				table.insert(excluded, child)
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excluded
	params.IgnoreWater = true
	params.RespectCanCollide = true
	return params
end

local function emptyWallTrace()
	return {
		ConfirmedProbeCount = 0,
		SameObstacle = false,
		StaticObstacle = false,
		HitDistance = 0,
		RemainingDistance = 0,
		Thickness = 0,
		NormalY = 0,
		ForwardDot = 0,
		ReverseDot = 0,
		OpposingNormalDot = 0,
		ObstacleName = "",
		ObstacleType = "",
		Obstacle = nil,
	}
end

local function resolveWallTrace(character, previousPosition, position)
	local direction = position - previousPosition
	local travelDistance = direction.Magnitude
	if travelDistance <= 0.001 then
		return emptyWallTrace()
	end
	local moveDirection = direction.Unit
	local params = createWallRaycastParams(character)
	local candidates = {}
	for _, offsetY in MovementIntegritySpec.WallProbeOffsets do
		local offset = Vector3.new(0, offsetY, 0)
		local forward = Workspace:Raycast(previousPosition + offset, direction, params)
		local reverse = Workspace:Raycast(position + offset, -direction, params)
		if forward
			and reverse
			and forward.Instance == reverse.Instance
			and isStaticWallObstacle(forward.Instance)
		then
			local instance = forward.Instance
			local candidate = candidates[instance]
			if not candidate then
				candidate = {
					Count = 0,
					HitDistance = math.huge,
					RemainingDistance = math.huge,
					Thickness = math.huge,
					NormalY = 0,
					ForwardDot = -math.huge,
					ReverseDot = math.huge,
					OpposingNormalDot = -math.huge,
					Instance = instance,
				}
				candidates[instance] = candidate
			end
			candidate.Count += 1
			candidate.HitDistance = math.min(candidate.HitDistance, forward.Distance)
			candidate.RemainingDistance = math.min(candidate.RemainingDistance, reverse.Distance)
			candidate.Thickness = math.min(
				candidate.Thickness,
				math.max(0, travelDistance - forward.Distance - reverse.Distance)
			)
			candidate.NormalY = math.max(
				candidate.NormalY,
				math.abs(forward.Normal.Y),
				math.abs(reverse.Normal.Y)
			)
			candidate.ForwardDot = math.max(candidate.ForwardDot, forward.Normal:Dot(moveDirection))
			candidate.ReverseDot = math.min(candidate.ReverseDot, reverse.Normal:Dot(moveDirection))
			candidate.OpposingNormalDot = math.max(
				candidate.OpposingNormalDot,
				forward.Normal:Dot(reverse.Normal)
			)
		end
	end

	local selected = nil
	for _, candidate in candidates do
		if not selected or candidate.Count > selected.Count then
			selected = candidate
		end
	end
	if not selected then
		return emptyWallTrace()
	end
	return {
		ConfirmedProbeCount = selected.Count,
		SameObstacle = true,
		StaticObstacle = true,
		HitDistance = selected.HitDistance,
		RemainingDistance = selected.RemainingDistance,
		Thickness = selected.Thickness,
		NormalY = selected.NormalY,
		ForwardDot = selected.ForwardDot,
		ReverseDot = selected.ReverseDot,
		OpposingNormalDot = selected.OpposingNormalDot,
		ObstacleName = selected.Instance.Name,
		ObstacleType = selected.Instance.ClassName,
		Obstacle = selected.Instance,
	}
end

function MovementIntegrityService.GetStudioTestInstance()
	return if RunService:IsStudio() then activeStudioTestInstance else nil
end

function MovementIntegrityService.new(config, gameState)
	local self = setmetatable({}, MovementIntegrityService)
	self.Spec = config.MovementIntegrity
	self.GameState = gameState
	self.States = {}
	self.Accumulator = 0
	self.SuspiciousSampleTotal = 0
	self.IncidentTotal = 0
	self.HorizontalVelocitySuspiciousSampleTotal = 0
	self.HorizontalVelocityIncidentTotal = 0
	self.AirborneHorizontalSuspiciousSampleTotal = 0
	self.AirborneHorizontalIncidentTotal = 0
	self.HorizontalBudgetSuspiciousSampleTotal = 0
	self.HorizontalBudgetIncidentTotal = 0
	self.VerticalSuspiciousSampleTotal = 0
	self.VerticalIncidentTotal = 0
	self.MixedIncidentTotal = 0
	self.IntermittentIncidentTotal = 0
	self.WallSuspiciousSampleTotal = 0
	self.WallIncidentTotal = 0
	self.CorrectionTotal = 0
	self.EscalatedCorrectionTotal = 0
	self.BurstLockTotal = 0
	self.CorrectionFailureTotal = 0
	self.NetworkOwnershipClaimTotal = 0
	self.NetworkOwnershipReleaseTotal = 0
	self.NetworkOwnershipFailureTotal = 0
	self.RootAnchoredDetectionTotal = 0
	self.RootAnchoredRepairTotal = 0
	self.RootAnchoredRepairFailureTotal = 0
	self.ActionRejectTotal = 0
	self.ActionHardRejectTotal = 0
	self.TraversalUncorroboratedTotal = 0
	self.Started = false
	if RunService:IsStudio() then
		activeStudioTestInstance = self
	end
	return self
end

function MovementIntegrityService:_state(player)
	local state = self.States[player.UserId]
	if state then
		return state
	end
	state = {
		Character = nil,
		Humanoid = nil,
		LastPosition = nil,
		LastRootCFrame = nil,
		LastSampleAt = nil,
		LastGrounded = nil,
		AirborneSince = nil,
		SafeCFrame = nil,
		SafeAt = 0,
		SafeCharacter = nil,
		SafeRoundNumber = 0,
		HardLocked = true,
		BurstLocked = false,
		SpawnCFrame = nil,
		SpawnCharacter = nil,
		RelocationCFrame = nil,
		RelocationRadius = 0,
		RelocationExpiresAt = 0,
		RelocationReason = "NONE",
		RelocationCharacter = nil,
		QuarantineCFrame = nil,
		QuarantineUntil = 0,
		QuarantineReassertions = 0,
		NetworkOwnershipMode = "AUTO",
		NetworkOwnershipReason = "INITIAL",
		NetworkOwnershipSerial = 0,
		NetworkOwnershipFailures = 0,
		NetworkOwnershipRoot = nil,
		RootPhysicsCode = "INITIAL",
		RootAnchoredDetections = 0,
		RootAnchoredRepairs = 0,
		RootAnchoredRepairFailures = 0,
		GameplayEligible = false,
		VehicleEntryAuthorized = false,
		VehicleSeatIdentityValid = false,
		VehicleSeatPart = nil,
		GraceUntil = 0,
		GraceReason = "CHARACTER",
		Status = "INITIAL",
		LastCode = "INITIAL",
		Consecutive = 0,
		Score = 0,
		InIncident = false,
		HorizontalConsecutive = 0,
		HorizontalScore = 0,
		HorizontalInIncident = false,
		VerticalConsecutive = 0,
		VerticalScore = 0,
		VerticalInIncident = false,
		MixedConsecutive = 0,
		MixedChannelMask = 0,
		MixedWindowStartedAt = 0,
		MixedInIncident = false,
		IntermittentSuspiciousCount = 0,
		IntermittentGapObserved = false,
		IntermittentWindowStartedAt = 0,
		IntermittentInIncident = false,
		WallEvidenceCount = 0,
		WallLastObservedAt = 0,
		WallInIncident = false,
		WallEvidenceObstacle = nil,
		WallTraceAnchorPosition = nil,
		WallTraceAnchorAt = 0,
		WallAccumulationCode = "INITIAL",
		WallAccumulatedDistance = 0,
		WallAccumulationSeconds = 0,
		SuspiciousSamples = 0,
		HorizontalVelocitySuspiciousSamples = 0,
		AirborneHorizontalSuspiciousSamples = 0,
		HorizontalBudgetSuspiciousSamples = 0,
		VerticalSuspiciousSamples = 0,
		WallSuspiciousSamples = 0,
		IncidentSerial = 0,
		HorizontalVelocityIncidentSerial = 0,
		AirborneHorizontalIncidentSerial = 0,
		HorizontalBudgetIncidentSerial = 0,
		MixedIncidentSerial = 0,
		IntermittentIncidentSerial = 0,
		WallIncidentSerial = 0,
		IncidentCode = "NONE",
		IncidentChannel = "NONE",
		IncidentObservedSpeed = 0,
		IncidentAllowedSpeed = 0,
		CorrectionSerial = 0,
		CorrectionWindowCount = 0,
		CorrectionWindowStartedAt = 0,
		HardCorrectionWindowCount = 0,
		HardCorrectionWindowStartedAt = 0,
		CorrectionLifecycleSerial = 0,
		CorrectionLifecycleCode = "INITIAL",
		CorrectionFailures = 0,
		LastCorrectionAction = "NONE",
		LastCorrectionCode = "NONE",
		LastCorrectionChannel = "NONE",
		LastCorrectionAt = 0,
		ActionRejectSerial = 0,
		ActionHardRejectSerial = 0,
		LastActionId = "NONE",
		LastActionCode = "NONE",
		LastActionChannel = "NONE",
		LastActionAt = 0,
		LastActionHard = false,
		LastActionPoseAge = 0,
		LastActionHorizontalDistance = 0,
		LastActionVerticalDelta = 0,
		LastActionObservedSpeed = 0,
		LastActionAllowedSpeed = 0,
		Revision = 0,
		LastChannel = "NONE",
		ObservedSpeed = 0,
		AllowedSpeed = 0,
		ObservedHorizontalVelocity = 0,
		AllowedHorizontalVelocity = 0,
		ObservedAirborneHorizontalSpeed = 0,
		AllowedAirborneHorizontalSpeed = 0,
		HorizontalBudgetBalance = self.Spec.HorizontalBudgetCapacityStuds,
		HorizontalBudgetDeficit = 0,
		ObservedHorizontalBudgetSpeed = 0,
		AllowedHorizontalBudgetSpeed = 0,
		ObservedVerticalSpeed = 0,
		AllowedVerticalSpeed = 0,
		VerticalVelocity = 0,
		AirborneSeconds = 0,
		TraversalMode = "NONE",
		TraversalCode = "NONE",
		TraversalEnvironmentCorroborated = false,
		TraversalExempt = false,
		TraversalUncorroboratedSamples = 0,
		WallTravelDistance = 0,
		WallProbeHitCount = 0,
		WallHitDistance = 0,
		WallRemainingDistance = 0,
		WallThickness = 0,
		WallNormalY = 0,
		WallObstacleName = "",
		WallObstacleType = "",
		Connections = {},
		CharacterConnections = {},
		Setup = false,
		Published = false,
	}
	self.States[player.UserId] = state
	return state
end

function MovementIntegrityService:_resetEvidence(state)
	state.Consecutive = 0
	state.Score = 0
	state.InIncident = false
	state.HorizontalConsecutive = 0
	state.HorizontalScore = 0
	state.HorizontalInIncident = false
	state.VerticalConsecutive = 0
	state.VerticalScore = 0
	state.VerticalInIncident = false
	state.MixedConsecutive = 0
	state.MixedChannelMask = 0
	state.MixedWindowStartedAt = 0
	state.MixedInIncident = false
	state.IntermittentSuspiciousCount = 0
	state.IntermittentGapObserved = false
	state.IntermittentWindowStartedAt = 0
	state.IntermittentInIncident = false
	state.WallEvidenceCount = 0
	state.WallLastObservedAt = 0
	state.WallInIncident = false
	state.WallEvidenceObstacle = nil
	state.WallTraceAnchorPosition = nil
	state.WallTraceAnchorAt = 0
	state.WallAccumulationCode = "RESET"
	state.WallAccumulatedDistance = 0
	state.WallAccumulationSeconds = 0
	state.LastChannel = "NONE"
	state.ObservedSpeed = 0
	state.AllowedSpeed = 0
	state.ObservedHorizontalVelocity = 0
	state.AllowedHorizontalVelocity = 0
	state.ObservedAirborneHorizontalSpeed = 0
	state.AllowedAirborneHorizontalSpeed = 0
	state.HorizontalBudgetBalance = self.Spec.HorizontalBudgetCapacityStuds
	state.HorizontalBudgetDeficit = 0
	state.ObservedHorizontalBudgetSpeed = 0
	state.AllowedHorizontalBudgetSpeed = 0
	state.ObservedVerticalSpeed = 0
	state.AllowedVerticalSpeed = 0
	state.VerticalVelocity = 0
	state.AirborneSeconds = 0
end

function MovementIntegrityService:_clearObserved(state)
	state.LastPosition = nil
	state.LastRootCFrame = nil
	state.LastSampleAt = nil
	state.LastGrounded = nil
	state.AirborneSince = nil
	state.TraversalMode = "NONE"
	state.TraversalCode = "NONE"
	state.TraversalEnvironmentCorroborated = false
	state.TraversalExempt = false
	self:_resetEvidence(state)
end

function MovementIntegrityService:_clearSafe(state)
	state.SafeCFrame = nil
	state.SafeAt = 0
	state.SafeCharacter = nil
	state.SafeRoundNumber = 0
	state.GameplayEligible = false
end

function MovementIntegrityService:_applyCorrectionLifecycle(state, eventId)
	local lifecycle = self.Spec.ResolveCorrectionLifecycle(
		eventId,
		state.CorrectionWindowCount,
		state.CorrectionWindowStartedAt,
		state.HardCorrectionWindowCount,
		state.HardCorrectionWindowStartedAt
	)
	state.CorrectionLifecycleSerial += 1
	state.CorrectionLifecycleCode = lifecycle.Code
	if not lifecycle.Eligible then
		state.HardLocked = true
		state.BurstLocked = true
		state.GameplayEligible = false
		return false
	end
	state.CorrectionWindowCount = lifecycle.CorrectionWindowCount
	state.CorrectionWindowStartedAt = lifecycle.CorrectionWindowStartedAt
	state.HardCorrectionWindowCount = lifecycle.HardCorrectionWindowCount
	state.HardCorrectionWindowStartedAt = lifecycle.HardCorrectionWindowStartedAt
	if lifecycle.ClearBurstLock then
		state.BurstLocked = false
	end
	return true
end

function MovementIntegrityService:_setSafe(state, character, rootCFrame, now, trusted)
	local safeCFrame = normalizedCFrame(rootCFrame)
	local roundNumber = tonumber(self.GameState:GetAttribute("RoundNumber")) or 0
	if not safeCFrame
		or not character
		or state.Character ~= character
		or roundNumber <= 0
	then
		return false
	end
	if state.HardLocked and trusted ~= true then
		state.GameplayEligible = false
		return false
	end
	state.SafeCFrame = safeCFrame
	state.SafeAt = now
	state.SafeCharacter = character
	state.SafeRoundNumber = roundNumber
	if trusted == true then
		state.HardLocked = false
		state.BurstLocked = false
	end
	state.GameplayEligible = true
	return true
end

function MovementIntegrityService:_setObservedBaseline(
	state,
	rootCFrame,
	now,
	grounded,
	verticalVelocity,
	airborneSeconds
)
	state.LastPosition = rootCFrame.Position
	state.LastRootCFrame = rootCFrame
	state.LastSampleAt = now
	state.LastGrounded = grounded
	state.WallTraceAnchorPosition = rootCFrame.Position
	state.WallTraceAnchorAt = now
	state.WallAccumulationCode = "BASELINE"
	state.WallAccumulatedDistance = 0
	state.WallAccumulationSeconds = 0
	state.VerticalVelocity = verticalVelocity
	state.AirborneSeconds = airborneSeconds
	state.HorizontalBudgetBalance = self.Spec.HorizontalBudgetCapacityStuds
	state.HorizontalBudgetDeficit = 0
	state.ObservedHorizontalBudgetSpeed = 0
	state.AllowedHorizontalBudgetSpeed = 0
end

function MovementIntegrityService:_freshSafeCFrame(state, character, now)
	local roundNumber = tonumber(self.GameState:GetAttribute("RoundNumber")) or 0
	if not state.SafeCFrame
		or state.SafeCharacter ~= character
		or state.SafeRoundNumber ~= roundNumber
		or now < state.SafeAt
		or now - state.SafeAt > self.Spec.MaximumCorrectionAnchorAgeSeconds
	then
		return nil
	end
	return state.SafeCFrame
end

function MovementIntegrityService:_clearRelocation(state)
	state.RelocationCFrame = nil
	state.RelocationRadius = 0
	state.RelocationExpiresAt = 0
	state.RelocationReason = "NONE"
	state.RelocationCharacter = nil
end

function MovementIntegrityService:_moveRoot(root, targetCFrame)
	local safeCFrame = normalizedCFrame(targetCFrame)
	if not safeCFrame then
		return false
	end
	return pcall(function()
		root.CFrame = safeCFrame
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
end

function MovementIntegrityService:_recordNetworkOwnershipFailure(state, reason)
	state.NetworkOwnershipFailures += 1
	state.NetworkOwnershipReason = "FAILED_" .. reason
	self.NetworkOwnershipFailureTotal += 1
	self.GameState:SetAttribute(
		"MovementIntegrityNetworkOwnershipFailureTotal",
		self.NetworkOwnershipFailureTotal
	)
end

function MovementIntegrityService:_syncNetworkOwnership(
	state,
	root,
	quarantineActive,
	burstLocked,
	enforcementHardLocked
)
	local decision = self.Spec.ResolveNetworkOwnershipLease(
		quarantineActive,
		burstLocked,
		enforcementHardLocked
	)
	if not decision.Valid or not root or not root:IsA("BasePart") or not root.Parent then
		self:_recordNetworkOwnershipFailure(state, "INVALID")
		return false
	end

	local rootChanged = state.NetworkOwnershipRoot ~= nil and state.NetworkOwnershipRoot ~= root
	if rootChanged then
		local oldRoot = state.NetworkOwnershipRoot
		if state.NetworkOwnershipMode == "SERVER"
			and oldRoot
			and oldRoot:IsA("BasePart")
			and oldRoot.Parent
			and not oldRoot.Anchored
		then
			pcall(function()
				oldRoot:SetNetworkOwnershipAuto()
			end)
		end
		state.NetworkOwnershipRoot = nil
		state.NetworkOwnershipMode = "AUTO"
		state.NetworkOwnershipReason = "ROOT_CHANGED"
	end

	local modeChanged = state.NetworkOwnershipMode ~= decision.Mode
	local stateMatches = state.NetworkOwnershipRoot == root
		and not modeChanged
		and state.NetworkOwnershipReason == decision.Code
	if stateMatches then
		if root.Anchored then
			return true
		end
		local verified, matches = pcall(function()
			if decision.ForceServer then
				return root:GetNetworkOwnershipAuto() == false and root:GetNetworkOwner() == nil
			end
			return root:GetNetworkOwnershipAuto() == true
		end)
		if verified and matches == true then
			return true
		end
	end

	if not root.Anchored then
		local canRead, canSet = pcall(function()
			local allowed = root:CanSetNetworkOwnership()
			return allowed
		end)
		if not canRead or canSet ~= true then
			self:_recordNetworkOwnershipFailure(state, decision.Code)
			return false
		end
		local applied = pcall(function()
			if decision.ForceServer then
				root:SetNetworkOwner(nil)
			else
				root:SetNetworkOwnershipAuto()
			end
		end)
		if not applied then
			self:_recordNetworkOwnershipFailure(state, decision.Code)
			return false
		end
		local verified, matches = pcall(function()
			if decision.ForceServer then
				return root:GetNetworkOwnershipAuto() == false and root:GetNetworkOwner() == nil
			end
			return root:GetNetworkOwnershipAuto() == true
		end)
		if not verified or matches ~= true then
			self:_recordNetworkOwnershipFailure(state, decision.Code)
			return false
		end
	end

	if modeChanged then
		if decision.ForceServer then
			self.NetworkOwnershipClaimTotal += 1
			self.GameState:SetAttribute(
				"MovementIntegrityNetworkOwnershipClaimTotal",
				self.NetworkOwnershipClaimTotal
			)
		else
			self.NetworkOwnershipReleaseTotal += 1
			self.GameState:SetAttribute(
				"MovementIntegrityNetworkOwnershipReleaseTotal",
				self.NetworkOwnershipReleaseTotal
			)
		end
	end
	state.NetworkOwnershipRoot = root
	state.NetworkOwnershipMode = decision.Mode
	state.NetworkOwnershipReason = decision.Code
	state.NetworkOwnershipSerial += 1
	return true
end

function MovementIntegrityService:_forgetNetworkOwnership(state, reason)
	local root = state.NetworkOwnershipRoot
	if root and root:IsA("BasePart") and root.Parent then
		self:_syncNetworkOwnership(state, root, false, false, false)
	end
	state.NetworkOwnershipRoot = nil
	state.NetworkOwnershipMode = "AUTO"
	state.NetworkOwnershipReason = reason
end

function MovementIntegrityService:AuthorizeRelocation(player, reason, expectedCFrame, radius, seconds)
	if not self.Started
		or not player
		or player.Parent ~= Players
		or not self.Spec.IsGraceReason(reason)
		or reason == "STUDIO_TEST"
	then
		return false
	end
	local targetCFrame = normalizedCFrame(expectedCFrame)
	local allowedRadius = if radius == nil then self.Spec.AuthorizedRelocationRadiusStuds else radius
	local duration = if seconds == nil then self.Spec.AuthorizedRelocationSeconds else seconds
	if not targetCFrame
		or not self.Spec.IsFiniteNumber(allowedRadius)
		or allowedRadius < 0
		or allowedRadius > self.Spec.MaximumAuthorizedRelocationRadiusStuds
		or not self.Spec.IsFiniteNumber(duration)
		or duration <= 0
		or duration > self.Spec.MaximumExplicitGraceSeconds
	then
		return false
	end
	local state = self:_state(player)
	local character = player.Character
	if not character or state.Character ~= character then
		return false
	end
	state.GraceUntil = 0
	state.GraceReason = reason
	state.BurstLocked = false
	state.RelocationCFrame = targetCFrame
	state.RelocationRadius = allowedRadius
	state.RelocationExpiresAt = os.clock() + duration
	state.RelocationReason = reason
	state.RelocationCharacter = character
	state.QuarantineCFrame = nil
	state.QuarantineUntil = 0
	state.GameplayEligible = false
	self:_clearObserved(state)
	self:_publish(player, state, "RELOCATION", "PENDING_" .. reason, true)
	return true
end

function MovementIntegrityService:_publish(player, state, status, code, force)
	local changed = not state.Published
		or state.Status ~= status
		or state.LastCode ~= code
		or force == true
	state.Status = status
	state.LastCode = code
	if not changed or player.Parent ~= Players then
		return
	end
	state.Published = true
	state.Revision += 1
	local safeReady = state.SafeCFrame ~= nil
		and state.SafeCharacter == state.Character
		and state.SafeRoundNumber == (tonumber(self.GameState:GetAttribute("RoundNumber")) or 0)
	player:SetAttribute("MovementIntegrityReady", true)
	player:SetAttribute("MovementIntegrityVersion", self.Spec.Version)
	player:SetAttribute("MovementIntegrityMode", self.Spec.Mode)
	player:SetAttribute("MovementIntegrityPenaltyMode", self.Spec.PenaltyMode)
	player:SetAttribute("MovementIntegrityStatus", state.Status)
	player:SetAttribute("MovementIntegrityLastCode", state.LastCode)
	player:SetAttribute("MovementIntegrityIncident", state.InIncident)
	player:SetAttribute("MovementIntegrityScore", state.Score)
	player:SetAttribute("MovementIntegrityConsecutive", state.Consecutive)
	player:SetAttribute("MovementIntegritySuspiciousSamples", state.SuspiciousSamples)
	player:SetAttribute("MovementIntegrityVerticalSuspiciousSamples", state.VerticalSuspiciousSamples)
	player:SetAttribute("MovementIntegrityWallSuspiciousSamples", state.WallSuspiciousSamples)
	player:SetAttribute("MovementIntegrityIncidentSerial", state.IncidentSerial)
	player:SetAttribute(
		"MovementIntegrityHorizontalVelocityIncidentSerial",
		state.HorizontalVelocityIncidentSerial
	)
	player:SetAttribute(
		"MovementIntegrityAirborneHorizontalIncidentSerial",
		state.AirborneHorizontalIncidentSerial
	)
	player:SetAttribute(
		"MovementIntegrityHorizontalBudgetIncidentSerial",
		state.HorizontalBudgetIncidentSerial
	)
	player:SetAttribute("MovementIntegrityMixedIncidentSerial", state.MixedIncidentSerial)
	player:SetAttribute(
		"MovementIntegrityIntermittentIncidentSerial",
		state.IntermittentIncidentSerial
	)
	player:SetAttribute("MovementIntegrityWallIncidentSerial", state.WallIncidentSerial)
	player:SetAttribute("MovementIntegrityIncidentCode", state.IncidentCode)
	player:SetAttribute("MovementIntegrityIncidentChannel", state.IncidentChannel)
	player:SetAttribute("MovementIntegrityIncidentObservedSpeed", state.IncidentObservedSpeed)
	player:SetAttribute("MovementIntegrityIncidentAllowedSpeed", state.IncidentAllowedSpeed)
	player:SetAttribute("MovementIntegrityCorrectionSerial", state.CorrectionSerial)
	player:SetAttribute("MovementIntegrityCorrectionWindowCount", state.CorrectionWindowCount)
	player:SetAttribute("MovementIntegrityCorrectionWindowStartedAt", state.CorrectionWindowStartedAt)
	player:SetAttribute("MovementIntegrityHardCorrectionWindowCount", state.HardCorrectionWindowCount)
	player:SetAttribute(
		"MovementIntegrityHardCorrectionWindowStartedAt",
		state.HardCorrectionWindowStartedAt
	)
	player:SetAttribute("MovementIntegrityCorrectionLifecycleSerial", state.CorrectionLifecycleSerial)
	player:SetAttribute("MovementIntegrityCorrectionLifecycleCode", state.CorrectionLifecycleCode)
	player:SetAttribute("MovementIntegrityCorrectionFailures", state.CorrectionFailures)
	player:SetAttribute("MovementIntegrityLastCorrectionAction", state.LastCorrectionAction)
	player:SetAttribute("MovementIntegrityLastCorrectionCode", state.LastCorrectionCode)
	player:SetAttribute("MovementIntegrityLastCorrectionChannel", state.LastCorrectionChannel)
	player:SetAttribute("MovementIntegrityLastCorrectionAt", state.LastCorrectionAt)
	player:SetAttribute("MovementIntegrityActionGuardReady", true)
	player:SetAttribute("MovementIntegrityActionRejectSerial", state.ActionRejectSerial)
	player:SetAttribute("MovementIntegrityActionHardRejectSerial", state.ActionHardRejectSerial)
	player:SetAttribute("MovementIntegrityLastActionId", state.LastActionId)
	player:SetAttribute("MovementIntegrityLastActionCode", state.LastActionCode)
	player:SetAttribute("MovementIntegrityLastActionChannel", state.LastActionChannel)
	player:SetAttribute("MovementIntegrityLastActionAt", state.LastActionAt)
	player:SetAttribute("MovementIntegrityLastActionHard", state.LastActionHard)
	player:SetAttribute("MovementIntegrityLastActionPoseAge", state.LastActionPoseAge)
	player:SetAttribute("MovementIntegrityLastActionHorizontalDistance", state.LastActionHorizontalDistance)
	player:SetAttribute("MovementIntegrityLastActionVerticalDelta", state.LastActionVerticalDelta)
	player:SetAttribute("MovementIntegrityLastActionObservedSpeed", state.LastActionObservedSpeed)
	player:SetAttribute("MovementIntegrityLastActionAllowedSpeed", state.LastActionAllowedSpeed)
	player:SetAttribute("MovementIntegritySafeReady", safeReady)
	player:SetAttribute("MovementIntegritySafeAt", state.SafeAt)
	player:SetAttribute("MovementIntegritySafeRoundNumber", state.SafeRoundNumber)
	player:SetAttribute("MovementIntegrityRelocationReason", state.RelocationReason)
	player:SetAttribute("MovementIntegrityQuarantineUntil", state.QuarantineUntil)
	player:SetAttribute("MovementIntegrityQuarantineReassertions", state.QuarantineReassertions)
	player:SetAttribute("MovementIntegrityNetworkOwnershipMode", state.NetworkOwnershipMode)
	player:SetAttribute("MovementIntegrityNetworkOwnershipReason", state.NetworkOwnershipReason)
	player:SetAttribute("MovementIntegrityNetworkOwnershipSerial", state.NetworkOwnershipSerial)
	player:SetAttribute("MovementIntegrityNetworkOwnershipFailures", state.NetworkOwnershipFailures)
	player:SetAttribute("MovementIntegrityRootPhysicsCode", state.RootPhysicsCode)
	player:SetAttribute("MovementIntegrityRootAnchoredDetections", state.RootAnchoredDetections)
	player:SetAttribute("MovementIntegrityRootAnchoredRepairs", state.RootAnchoredRepairs)
	player:SetAttribute(
		"MovementIntegrityRootAnchoredRepairFailures",
		state.RootAnchoredRepairFailures
	)
	player:SetAttribute("MovementIntegrityGameplayEligible", state.GameplayEligible)
	player:SetAttribute("MovementIntegrityVehicleEntryAuthorized", state.VehicleEntryAuthorized)
	player:SetAttribute("MovementIntegrityVehicleSeatIdentityValid", state.VehicleSeatIdentityValid)
	player:SetAttribute("MovementIntegrityHardLocked", state.HardLocked)
	player:SetAttribute("MovementIntegrityBurstLocked", state.BurstLocked)
	player:SetAttribute("MovementIntegrityLastChannel", state.LastChannel)
	player:SetAttribute("MovementIntegrityObservedSpeed", state.ObservedSpeed)
	player:SetAttribute("MovementIntegrityAllowedSpeed", state.AllowedSpeed)
	player:SetAttribute(
		"MovementIntegrityHorizontalVelocitySuspiciousSamples",
		state.HorizontalVelocitySuspiciousSamples
	)
	player:SetAttribute(
		"MovementIntegrityObservedHorizontalVelocity",
		state.ObservedHorizontalVelocity
	)
	player:SetAttribute(
		"MovementIntegrityAllowedHorizontalVelocity",
		state.AllowedHorizontalVelocity
	)
	player:SetAttribute(
		"MovementIntegrityAirborneHorizontalSuspiciousSamples",
		state.AirborneHorizontalSuspiciousSamples
	)
	player:SetAttribute(
		"MovementIntegrityObservedAirborneHorizontalSpeed",
		state.ObservedAirborneHorizontalSpeed
	)
	player:SetAttribute(
		"MovementIntegrityAllowedAirborneHorizontalSpeed",
		state.AllowedAirborneHorizontalSpeed
	)
	player:SetAttribute(
		"MovementIntegrityHorizontalBudgetSuspiciousSamples",
		state.HorizontalBudgetSuspiciousSamples
	)
	player:SetAttribute(
		"MovementIntegrityHorizontalBudgetBalance",
		state.HorizontalBudgetBalance
	)
	player:SetAttribute(
		"MovementIntegrityHorizontalBudgetDeficit",
		state.HorizontalBudgetDeficit
	)
	player:SetAttribute(
		"MovementIntegrityObservedHorizontalBudgetSpeed",
		state.ObservedHorizontalBudgetSpeed
	)
	player:SetAttribute(
		"MovementIntegrityAllowedHorizontalBudgetSpeed",
		state.AllowedHorizontalBudgetSpeed
	)
	player:SetAttribute("MovementIntegrityObservedVerticalSpeed", state.ObservedVerticalSpeed)
	player:SetAttribute("MovementIntegrityAllowedVerticalSpeed", state.AllowedVerticalSpeed)
	player:SetAttribute("MovementIntegrityVerticalVelocity", state.VerticalVelocity)
	player:SetAttribute("MovementIntegrityAirborneSeconds", state.AirborneSeconds)
	player:SetAttribute("MovementIntegrityMixedConsecutive", state.MixedConsecutive)
	player:SetAttribute("MovementIntegrityMixedChannelMask", state.MixedChannelMask)
	player:SetAttribute("MovementIntegrityMixedWindowStartedAt", state.MixedWindowStartedAt)
	player:SetAttribute("MovementIntegrityMixedIncident", state.MixedInIncident)
	player:SetAttribute(
		"MovementIntegrityIntermittentSuspiciousCount",
		state.IntermittentSuspiciousCount
	)
	player:SetAttribute(
		"MovementIntegrityIntermittentGapObserved",
		state.IntermittentGapObserved
	)
	player:SetAttribute(
		"MovementIntegrityIntermittentWindowStartedAt",
		state.IntermittentWindowStartedAt
	)
	player:SetAttribute(
		"MovementIntegrityIntermittentIncident",
		state.IntermittentInIncident
	)
	player:SetAttribute("MovementIntegrityTraversalMode", state.TraversalMode)
	player:SetAttribute("MovementIntegrityTraversalCode", state.TraversalCode)
	player:SetAttribute(
		"MovementIntegrityTraversalEnvironmentCorroborated",
		state.TraversalEnvironmentCorroborated
	)
	player:SetAttribute("MovementIntegrityTraversalExempt", state.TraversalExempt)
	player:SetAttribute(
		"MovementIntegrityTraversalUncorroboratedSamples",
		state.TraversalUncorroboratedSamples
	)
	player:SetAttribute("MovementIntegrityWallEvidenceCount", state.WallEvidenceCount)
	player:SetAttribute("MovementIntegrityWallTravelDistance", state.WallTravelDistance)
	player:SetAttribute("MovementIntegrityWallProbeHitCount", state.WallProbeHitCount)
	player:SetAttribute("MovementIntegrityWallHitDistance", state.WallHitDistance)
	player:SetAttribute("MovementIntegrityWallRemainingDistance", state.WallRemainingDistance)
	player:SetAttribute("MovementIntegrityWallThickness", state.WallThickness)
	player:SetAttribute("MovementIntegrityWallNormalY", state.WallNormalY)
	player:SetAttribute("MovementIntegrityWallObstacleName", state.WallObstacleName)
	player:SetAttribute("MovementIntegrityWallObstacleType", state.WallObstacleType)
	player:SetAttribute("MovementIntegrityWallAccumulationCode", state.WallAccumulationCode)
	player:SetAttribute("MovementIntegrityWallAccumulatedDistance", state.WallAccumulatedDistance)
	player:SetAttribute("MovementIntegrityWallAccumulationSeconds", state.WallAccumulationSeconds)
	player:SetAttribute("MovementIntegrityGraceReason", state.GraceReason)
	player:SetAttribute("MovementIntegrityRevision", state.Revision)
end

function MovementIntegrityService:GrantGrace(player, reason, seconds)
	if not RunService:IsStudio()
		or reason ~= "STUDIO_TEST"
		or not self.Started
		or not player
		or player.Parent ~= Players
	then
		return false
	end
	local duration = if seconds == nil then self.Spec.TransitionGraceSeconds else seconds
	if not self.Spec.IsFiniteNumber(duration)
		or duration < 0
		or duration > self.Spec.MaximumExplicitGraceSeconds
	then
		return false
	end
	local state = self:_state(player)
	state.GraceUntil = math.max(state.GraceUntil, os.clock() + duration)
	state.GraceReason = reason
	state.HardLocked = false
	state.BurstLocked = false
	self:_clearRelocation(state)
	state.QuarantineCFrame = nil
	state.QuarantineUntil = 0
	self:_clearSafe(state)
	self:_clearObserved(state)
	local character = state.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		self:_syncNetworkOwnership(state, root, false, false, false)
	end
	self:_publish(player, state, "GRACE", reason, true)
	return true
end

function MovementIntegrityService:_bindHumanoid(player, state, humanoid)
	if state.Humanoid == humanoid then
		return
	end
	disconnectAll(state.CharacterConnections)
	state.Humanoid = humanoid
	table.insert(state.CharacterConnections, humanoid.Seated:Connect(function(active, seatPart)
		if state.Humanoid == humanoid then
			if active then
				local seatIdentityValid = isManagedVehicleSeat(seatPart)
				state.VehicleEntryAuthorized = false
				state.VehicleSeatIdentityValid = seatIdentityValid
				state.VehicleSeatPart = if seatPart and seatPart:IsA("BasePart") then seatPart else nil
				local poseAuthorized = self:ValidateGameplayAction(player, "VEHICLE_ENTER", true)
				state.VehicleEntryAuthorized = seatIdentityValid
					and poseAuthorized
					and humanoid.SeatPart == seatPart
				if state.VehicleEntryAuthorized then
					self:_clearRelocation(state)
					state.QuarantineCFrame = nil
					state.QuarantineUntil = 0
					local root = state.Character and state.Character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						self:_syncNetworkOwnership(state, root, false, false, false)
					end
					self:_clearSafe(state)
					self:_clearObserved(state)
					self:_publish(player, state, "INELIGIBLE", "SEATED", true)
				else
					state.GameplayEligible = false
					self:_clearObserved(state)
					self:_publish(
						player,
						state,
						"INELIGIBLE",
						if seatIdentityValid then "VEHICLE_ENTRY_POSE_REJECTED" else "VEHICLE_SEAT_UNTRUSTED",
						true
					)
				end
			else
				local entryAuthorized = state.VehicleEntryAuthorized
				local seatIdentityValid = state.VehicleSeatIdentityValid
				local previousSeatPart = state.VehicleSeatPart
				state.VehicleEntryAuthorized = false
				state.VehicleSeatIdentityValid = false
				local character = state.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local exitCFrame = expectedRootFromPart(
					previousSeatPart,
					root,
					self.Spec.CorrectionQuarantineRadiusStuds
				)
				state.VehicleSeatPart = nil
				local freshAnchor = self:_freshSafeCFrame(state, character, os.clock())
				local exitPolicy = self.Spec.ResolveVehicleExitPolicy(
					entryAuthorized,
					seatIdentityValid,
					exitCFrame ~= nil,
					freshAnchor ~= nil,
					state.RelocationCFrame ~= nil or state.QuarantineCFrame ~= nil
				)
				if exitPolicy == "AUTHORIZE_RELOCATION"
					and self:AuthorizeRelocation(
						player,
						"VEHICLE_EXIT",
						exitCFrame,
						self.Spec.CorrectionQuarantineRadiusStuds,
						self.Spec.TransitionGraceSeconds
					)
				then
					return
				end
				if exitPolicy == "PRESERVE_SERVER_TRANSITION" then
					self:_clearObserved(state)
					state.GameplayEligible = false
					self:_publish(player, state, "INELIGIBLE", "SERVER_TRANSITION", true)
					return
				end
				self:_recordUnauthorizedVehicleTransition(player, state, root)
			end
		end
	end))
	table.insert(state.CharacterConnections, humanoid.Died:Connect(function()
		if state.Humanoid == humanoid then
			self:_forgetNetworkOwnership(state, "DEAD")
			self:_clearRelocation(state)
			state.VehicleEntryAuthorized = false
			state.VehicleSeatIdentityValid = false
			state.VehicleSeatPart = nil
			state.QuarantineCFrame = nil
			state.QuarantineUntil = 0
			self:_clearSafe(state)
			self:_clearObserved(state)
			self:_publish(player, state, "INELIGIBLE", "DEAD", true)
		end
	end))
end

function MovementIntegrityService:_bindCharacter(player, character)
	local state = self:_state(player)
	if state.Character == character then
		return
	end
	disconnectAll(state.CharacterConnections)
	self:_forgetNetworkOwnership(state, "CHARACTER_CHANGED")
	state.Character = character
	state.Humanoid = nil
	state.VehicleEntryAuthorized = false
	state.VehicleSeatIdentityValid = false
	state.VehicleSeatPart = nil
	state.HardLocked = true
	self:_applyCorrectionLifecycle(state, "CHARACTER_RESET")
	state.SpawnCFrame = nil
	state.SpawnCharacter = character
	self:_clearRelocation(state)
	state.QuarantineCFrame = nil
	state.QuarantineUntil = 0
	self:_clearSafe(state)
	self:_clearObserved(state)
	local function authorizeCharacterRoot(root)
		if state.Character ~= character
			or player.Character ~= character
			or not root
			or not root:IsA("BasePart")
		then
			return
		end
		local spawnCFrame = expectedRootFromPart(
			player.RespawnLocation,
			root,
			self.Spec.CorrectionQuarantineRadiusStuds
		)
		state.SpawnCFrame = spawnCFrame
		state.SpawnCharacter = character
		if spawnCFrame then
			self:AuthorizeRelocation(
				player,
				"CHARACTER",
				spawnCFrame,
				self.Spec.CorrectionQuarantineRadiusStuds,
				self.Spec.CharacterGraceSeconds
			)
		else
			self:_publish(player, state, "INELIGIBLE", "SPAWN_ANCHOR_MISSING", true)
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		authorizeCharacterRoot(root)
	else
		task.spawn(function()
			authorizeCharacterRoot(character:WaitForChild("HumanoidRootPart", self.Spec.CharacterGraceSeconds))
		end)
	end
end

function MovementIntegrityService:_resolveEligible(player, state)
	if self.GameState:GetAttribute("RoundPhase") ~= "Active" then
		return nil, nil, "ROUND"
	end
	local character = player.Character
	if not character or state.Character ~= character then
		return nil, nil, "CHARACTER"
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil, nil, "CHARACTER"
	end
	self:_bindHumanoid(player, state, humanoid)
	if humanoid.Health <= 0 then
		return nil, nil, "DEAD"
	end
	if player:GetAttribute("Downed") == true then
		return nil, nil, "DOWNED"
	end
	if humanoid.PlatformStand then
		return nil, nil, "PLATFORM_STAND"
	end
	if humanoid.SeatPart ~= nil then
		return nil, nil, "SEATED"
	end
	local effectiveWalkSpeed = player:GetAttribute("EffectiveWalkSpeed")
	if not self.Spec.IsFiniteNumber(effectiveWalkSpeed)
		or effectiveWalkSpeed < self.Spec.MinimumEffectiveWalkSpeed
		or effectiveWalkSpeed > self.Spec.MaximumEffectiveWalkSpeed
	then
		return nil, nil, "SPEED_PROFILE"
	end
	return root, effectiveWalkSpeed, "ELIGIBLE"
end

function MovementIntegrityService:_markIneligible(player, state, code)
	state.GameplayEligible = false
	if code == "PLATFORM_STAND" then
		state.HardLocked = true
		local root = state.Character and state.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			self:_syncNetworkOwnership(state, root, false, false, true)
		end
	end
	self:_clearObserved(state)
	local trustedSeatTransition = code == "SEATED" and state.VehicleEntryAuthorized == true
	if code == "ROUND" or code == "CHARACTER" or code == "DEAD" or trustedSeatTransition then
		self:_clearRelocation(state)
		state.QuarantineCFrame = nil
		state.QuarantineUntil = 0
		self:_clearSafe(state)
	end
	self:_publish(player, state, "INELIGIBLE", code, false)
end

function MovementIntegrityService:_applyCorrection(player, state, root, anchorCFrame, now, channel, incidentCode, hard)
	local windowElapsed = if state.CorrectionWindowCount > 0 and state.CorrectionWindowStartedAt > 0
		then math.max(0, now - state.CorrectionWindowStartedAt)
		else self.Spec.CorrectionWindowSeconds + 1
	local decision = self.Spec.ResolveEnforcementAction(
		channel,
		incidentCode,
		true,
		hard,
		anchorCFrame ~= nil,
		state.CorrectionWindowCount,
		windowElapsed
	)
	if not decision.ShouldCorrect or not anchorCFrame then
		local hardLockWithoutAnchor = decision.Code == "NO_ANCHOR"
			and hard == true
			and self.Spec.ShouldHardLockWithoutAnchor(channel)
		if decision.Code == "NO_ANCHOR"
			and not hardLockWithoutAnchor
		then
			state.LastCorrectionAction = "OBSERVE_ONLY_NO_ANCHOR"
		else
			if hardLockWithoutAnchor then
				state.HardLocked = true
			end
			state.LastCorrectionAction = decision.Code
		end
		state.LastCorrectionCode = incidentCode
		state.LastCorrectionChannel = channel
		state.GameplayEligible = false
		if hardLockWithoutAnchor then
			self:_syncNetworkOwnership(state, root, false, false, true)
		end
		return false
	end
	local hardWindowElapsed = if state.HardCorrectionWindowCount > 0
			and state.HardCorrectionWindowStartedAt > 0
		then math.max(0, now - state.HardCorrectionWindowStartedAt)
		else self.Spec.HardCorrectionWindowSeconds + 1
	local hardWindow = self.Spec.ResolveHardCorrectionWindow(
		hard,
		state.HardCorrectionWindowCount,
		hardWindowElapsed
	)
	if not hardWindow.Eligible then
		state.HardLocked = true
		state.GameplayEligible = false
		state.LastCorrectionAction = "HARD_WINDOW_INVALID"
		state.LastCorrectionCode = incidentCode
		state.LastCorrectionChannel = channel
		self:_syncNetworkOwnership(state, root, false, false, true)
		return false
	end
	if not self:_moveRoot(root, anchorCFrame) then
		state.HardLocked = true
		state.CorrectionFailures += 1
		self.CorrectionFailureTotal += 1
		state.LastCorrectionAction = "CORRECTION_FAILED"
		state.LastCorrectionCode = incidentCode
		state.LastCorrectionChannel = channel
		state.GameplayEligible = false
		self.GameState:SetAttribute("MovementIntegrityCorrectionFailureTotal", self.CorrectionFailureTotal)
		self:_syncNetworkOwnership(state, root, false, false, true)
		return false
	end

	if decision.CommitWindow then
		if decision.ResetWindow then
			state.CorrectionWindowStartedAt = now
		end
		state.CorrectionWindowCount = decision.NextWindowCount
	end
	if hardWindow.CommitWindow then
		if hardWindow.ResetWindow then
			state.HardCorrectionWindowStartedAt = now
		end
		state.HardCorrectionWindowCount = hardWindow.NextWindowCount
	end
	state.CorrectionSerial += 1
	state.LastCorrectionAction = if hardWindow.ShouldHardLock then hardWindow.Code else decision.Code
	state.LastCorrectionCode = incidentCode
	state.LastCorrectionChannel = channel
	state.LastCorrectionAt = now
	self.CorrectionTotal += 1
	self.GameState:SetAttribute("MovementIntegrityCorrectionTotal", self.CorrectionTotal)
	if decision.Escalated then
		self.EscalatedCorrectionTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityEscalatedCorrectionTotal",
			self.EscalatedCorrectionTotal
		)
	end
	state.QuarantineCFrame = anchorCFrame
	state.QuarantineUntil = now + self.Spec.CorrectionQuarantineSeconds
	state.GameplayEligible = false
	self:_clearObserved(state)
	self:_setSafe(state, state.Character, anchorCFrame, now, true)
	state.GameplayEligible = false
	if hardWindow.ShouldHardLock then
		state.HardLocked = true
		state.BurstLocked = true
		self.BurstLockTotal += 1
		self.GameState:SetAttribute("MovementIntegrityBurstLockTotal", self.BurstLockTotal)
	end
	self:_syncNetworkOwnership(
		state,
		root,
		true,
		hardWindow.ShouldHardLock,
		false
	)
	self:_publish(
		player,
		state,
		if hardWindow.ShouldHardLock then "HARD_LOCKED" else "CORRECTED",
		if hardWindow.ShouldHardLock then hardWindow.Code else decision.Code,
		true
	)
	return true
end

function MovementIntegrityService:_recordUnauthorizedVehicleTransition(player, state, root)
	local now = os.clock()
	state.IncidentSerial += 1
	state.IncidentCode = "UNAUTHORIZED_VEHICLE_TRANSITION"
	state.IncidentChannel = "INTEGRITY"
	state.IncidentObservedSpeed = 0
	state.IncidentAllowedSpeed = 0
	state.LastChannel = "INTEGRITY"
	state.InIncident = true
	self.IncidentTotal += 1
	self.GameState:SetAttribute("MovementIntegrityIncidentTotal", self.IncidentTotal)
	local anchorCFrame = self:_freshSafeCFrame(state, state.Character, now)
	if root
		and root:IsA("BasePart")
		and self:_applyCorrection(
			player,
			state,
			root,
			anchorCFrame,
			now,
			"INTEGRITY",
			"UNAUTHORIZED_VEHICLE_TRANSITION",
			true
		)
	then
		return true
	end
	state.HardLocked = true
	state.GameplayEligible = false
	self:_clearObserved(state)
	self:_publish(player, state, "INELIGIBLE", "UNAUTHORIZED_VEHICLE_TRANSITION", true)
	return false
end

function MovementIntegrityService:_repairAnchoredRoot(state, root)
	state.RootAnchoredDetections += 1
	self.RootAnchoredDetectionTotal += 1
	self.GameState:SetAttribute(
		"MovementIntegrityRootAnchoredDetectionTotal",
		self.RootAnchoredDetectionTotal
	)
	local repaired = pcall(function()
		root.Anchored = false
	end) and root.Anchored == false
	if repaired then
		state.RootAnchoredRepairs += 1
		self.RootAnchoredRepairTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityRootAnchoredRepairTotal",
			self.RootAnchoredRepairTotal
		)
	else
		state.RootAnchoredRepairFailures += 1
		self.RootAnchoredRepairFailureTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityRootAnchoredRepairFailureTotal",
			self.RootAnchoredRepairFailureTotal
		)
	end
	return repaired
end

function MovementIntegrityService:_recordInvalidRootState(player, state, root, now, rootPhysics)
	local incidentCode = if rootPhysics and type(rootPhysics.Code) == "string"
		then rootPhysics.Code
		else "INVALID_ROOT_STATE"
	state.RootPhysicsCode = incidentCode
	if rootPhysics and rootPhysics.RepairAnchored == true then
		self:_repairAnchoredRoot(state, root)
	end
	state.IncidentSerial += 1
	state.IncidentCode = incidentCode
	state.IncidentChannel = "INTEGRITY"
	state.IncidentObservedSpeed = 0
	state.IncidentAllowedSpeed = 0
	state.LastChannel = "INTEGRITY"
	state.InIncident = true
	self.IncidentTotal += 1
	self.GameState:SetAttribute("MovementIntegrityIncidentTotal", self.IncidentTotal)
	local anchorCFrame = self:_freshSafeCFrame(state, state.Character, now)
	if self:_applyCorrection(
		player,
		state,
		root,
		anchorCFrame,
		now,
		"INTEGRITY",
		incidentCode,
		true
	) then
		return
	end
	state.GameplayEligible = false
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
	self:_publish(player, state, "INCIDENT", incidentCode, true)
end

function MovementIntegrityService:_handleTransition(
	player,
	state,
	root,
	rootCFrame,
	now,
	grounded,
	verticalVelocity,
	airborneSeconds
)
	if state.RelocationCFrame then
		if state.RelocationCharacter ~= state.Character then
			self:_clearRelocation(state)
			self:_clearSafe(state)
			self:_clearObserved(state)
			self:_publish(player, state, "INELIGIBLE", "RELOCATION_CHARACTER", true)
			return true
		end
		local expectedCFrame = state.RelocationCFrame
		local distance = (rootCFrame.Position - expectedCFrame.Position).Magnitude
		if distance <= state.RelocationRadius then
			local reason = state.RelocationReason
			self:_clearRelocation(state)
			self:_clearObserved(state)
			self:_setObservedBaseline(state, rootCFrame, now, grounded, verticalVelocity, airborneSeconds)
			self:_setSafe(state, state.Character, rootCFrame, now, true)
			self:_syncNetworkOwnership(state, root, false, false, false)
			self:_publish(player, state, "AUTHORIZED", reason, true)
			return true
		end
		if now <= state.RelocationExpiresAt then
			state.GameplayEligible = false
			self:_clearObserved(state)
			self:_publish(player, state, "RELOCATION", "PENDING_" .. state.RelocationReason, false)
			return true
		end
		local reason = state.RelocationReason
		if not self:_moveRoot(root, expectedCFrame) then
			state.GameplayEligible = false
			self:_publish(player, state, "INELIGIBLE", "RELOCATION_FAILED", true)
			return true
		end
		self:_clearRelocation(state)
		self:_clearObserved(state)
		self:_setSafe(state, state.Character, expectedCFrame, now, true)
		state.QuarantineCFrame = expectedCFrame
		state.QuarantineUntil = now + self.Spec.CorrectionQuarantineSeconds
		state.GameplayEligible = false
		self:_syncNetworkOwnership(state, root, true, false, false)
		self:_publish(player, state, "RELOCATION_CORRECTED", reason, true)
		return true
	end

	if state.QuarantineCFrame then
		local quarantineCFrame = state.QuarantineCFrame
		if now < state.QuarantineUntil then
			self:_syncNetworkOwnership(state, root, true, state.BurstLocked, false)
			local distance = (rootCFrame.Position - quarantineCFrame.Position).Magnitude
			if distance > self.Spec.CorrectionQuarantineRadiusStuds then
				if self:_moveRoot(root, quarantineCFrame) then
					state.QuarantineReassertions += 1
				else
					state.CorrectionFailures += 1
					self.CorrectionFailureTotal += 1
					self.GameState:SetAttribute(
						"MovementIntegrityCorrectionFailureTotal",
						self.CorrectionFailureTotal
					)
				end
			end
			state.GameplayEligible = false
			self:_clearObserved(state)
			self:_publish(player, state, "QUARANTINE", "SERVER_CORRECTION", true)
			return true
		end
		state.QuarantineCFrame = nil
		state.QuarantineUntil = 0
		state.GameplayEligible = false
		self:_clearObserved(state)
		self:_syncNetworkOwnership(state, root, false, false, false)
	end
	return false
end

function MovementIntegrityService:_samplePlayer(player, now)
	local state = self:_state(player)
	local root, effectiveWalkSpeed, eligibilityCode = self:_resolveEligible(player, state)
	if not root or not effectiveWalkSpeed then
		self:_markIneligible(player, state, eligibilityCode)
		return
	end
	local humanoid = state.Humanoid
	if not humanoid then
		self:_markIneligible(player, state, "CHARACTER")
		return
	end
	if state.BurstLocked then
		local currentRoundNumber = tonumber(self.GameState:GetAttribute("RoundNumber")) or 0
		local lockAnchor = if state.SafeCharacter == state.Character
				and state.SafeRoundNumber == currentRoundNumber
			then state.SafeCFrame
			else nil
		state.HardLocked = true
		state.GameplayEligible = false
		self:_syncNetworkOwnership(state, root, false, true, false)
		if lockAnchor and self:_moveRoot(root, lockAnchor) then
			self:_publish(player, state, "HARD_LOCKED", "BURST_LOCKED", false)
		else
			self:_publish(player, state, "INELIGIBLE", "BURST_LOCK_NO_ANCHOR", false)
		end
		return
	end
	local rootCFrame, velocitiesValid, linearVelocity, rootPhysics = rootState(root)
	if not rootCFrame or not velocitiesValid then
		self:_recordInvalidRootState(player, state, root, now, rootPhysics)
		return
	end
	assert(linearVelocity)
	local position = rootCFrame.Position
	local verticalVelocity, airborneSeconds, grounded, verticalExempt, traversal = resolveVerticalContext(
		state.Character,
		humanoid,
		root,
		state,
		now
	)
	state.TraversalMode = traversal.Mode
	state.TraversalCode = traversal.Code
	state.TraversalEnvironmentCorroborated = traversal.EnvironmentCorroborated
	state.TraversalExempt = traversal.Exempt
	if not self.Spec.IsFiniteNumber(verticalVelocity) then
		self:_recordInvalidRootState(player, state, root, now, nil)
		return
	end
	if studioSmokeBypassActive() then
		self:_clearRelocation(state)
		state.QuarantineCFrame = nil
		state.QuarantineUntil = 0
		self:_clearObserved(state)
		self:_setObservedBaseline(state, rootCFrame, now, grounded, verticalVelocity, airborneSeconds)
		self:_setSafe(state, state.Character, rootCFrame, now, true)
		self:_syncNetworkOwnership(state, root, false, false, false)
		self:_publish(player, state, "STUDIO_BYPASS", "MULTIPLAYER_SMOKE", true)
		return
	end
	if now < state.GraceUntil then
		state.GameplayEligible = false
		self:_clearObserved(state)
		self:_publish(player, state, "GRACE", state.GraceReason, false)
		return
	end
	if self:_handleTransition(
		player,
		state,
		root,
		rootCFrame,
		now,
		grounded,
		verticalVelocity,
		airborneSeconds
	) then
		return
	end
	if not rootPhysics.Valid then
		self:_recordInvalidRootState(player, state, root, now, rootPhysics)
		return
	end
	state.RootPhysicsCode = rootPhysics.Code
	if traversal.Candidate and not traversal.Exempt then
		state.TraversalUncorroboratedSamples += 1
		self.TraversalUncorroboratedTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityTraversalUncorroboratedTotal",
			self.TraversalUncorroboratedTotal
		)
	end
	local currentRoundNumber = tonumber(self.GameState:GetAttribute("RoundNumber")) or 0
	if state.SafeRoundNumber ~= 0 and state.SafeRoundNumber ~= currentRoundNumber then
		self:_clearSafe(state)
	end
	if not state.LastPosition or not state.LastSampleAt or not state.LastRootCFrame then
		self:_setObservedBaseline(state, rootCFrame, now, grounded, verticalVelocity, airborneSeconds)
		if RunService:IsStudio()
			and state.GraceReason == "STUDIO_TEST"
			and state.GraceUntil > 0
		then
			self:_setSafe(state, state.Character, rootCFrame, now, true)
		end
		self:_publish(
			player,
			state,
			"BASELINE",
			if state.GameplayEligible then "SAFE_BASELINE" else "UNTRUSTED_BASELINE",
			true
		)
		return
	end

	local elapsed = now - state.LastSampleAt
	local previousPosition = state.LastPosition
	local previousSampleAt = state.LastSampleAt
	local previousGrounded = state.LastGrounded
	local distance = horizontalDistance(position, previousPosition)
	local verticalDelta = position.Y - previousPosition.Y
	state.LastPosition = position
	state.LastRootCFrame = rootCFrame
	state.LastSampleAt = now
	state.LastGrounded = grounded
	local graceRemaining = 0
	local horizontalSample = self.Spec.ResolveSample(
		distance,
		elapsed,
		effectiveWalkSpeed,
		graceRemaining
	)
	local horizontalVelocity = Vector3.new(linearVelocity.X, 0, linearVelocity.Z).Magnitude
	local horizontalVelocitySample = self.Spec.ResolveHorizontalVelocitySample(
		horizontalVelocity,
		effectiveWalkSpeed,
		graceRemaining
	)
	local airborneHorizontalSample = self.Spec.ResolveAirborneHorizontalSample(
		horizontalVelocity,
		effectiveWalkSpeed,
		airborneSeconds,
		grounded,
		verticalExempt,
		graceRemaining
	)
	local horizontalBudgetSample = self.Spec.ResolveHorizontalBudgetSample(
		state.HorizontalBudgetBalance,
		distance,
		elapsed,
		effectiveWalkSpeed,
		graceRemaining
	)
	local verticalSample = self.Spec.ResolveVerticalSample(
		verticalDelta,
		elapsed,
		verticalVelocity,
		airborneSeconds,
		grounded,
		verticalExempt,
		graceRemaining
	)
	local downwardSample = self.Spec.ResolveDownwardSample(
		verticalDelta,
		elapsed,
		state.VerticalVelocity,
		verticalVelocity,
		previousGrounded,
		grounded,
		verticalExempt,
		graceRemaining
	)
	if downwardSample.Hard
		or (downwardSample.Suspicious and not verticalSample.Hard
			and downwardSample.ExcessRatio > verticalSample.ExcessRatio)
	then
		verticalSample = downwardSample
	end
	if not horizontalSample.Eligible
		or not horizontalVelocitySample.Eligible
		or not airborneHorizontalSample.Eligible
		or not horizontalBudgetSample.Eligible
		or (not verticalSample.Eligible and verticalSample.Code ~= "EXEMPT")
	then
		self:_resetEvidence(state)
		state.GameplayEligible = false
		local code = if horizontalSample.Code == "RESET_GAP"
				or horizontalBudgetSample.Code == "RESET_GAP"
				or verticalSample.Code == "RESET_GAP"
			then "RESET_GAP"
			else if horizontalSample.Code == "INVALID"
				or horizontalVelocitySample.Code == "INVALID"
				or airborneHorizontalSample.Code == "INVALID"
				or horizontalBudgetSample.Code == "INVALID"
				or verticalSample.Code == "INVALID"
			then "INVALID"
			else verticalSample.Code
		self:_publish(
			player,
			state,
			"BASELINE",
			code,
			true
		)
		return
	end
	state.HorizontalBudgetBalance = horizontalBudgetSample.BalanceAfter
	state.HorizontalBudgetDeficit = horizontalBudgetSample.Deficit
	local horizontalMotionSample = {
		Code = horizontalSample.Code,
		Eligible = horizontalSample.Eligible,
		Suspicious = horizontalSample.Suspicious,
		Hard = horizontalSample.Hard,
		ObservedSpeed = horizontalSample.ObservedSpeed,
		AllowedSpeed = horizontalSample.AllowedSpeed,
		ExcessRatio = horizontalSample.ExcessRatio,
	}
	if not horizontalSample.Hard
		and horizontalVelocitySample.Suspicious
		and (
			not horizontalSample.Suspicious
			or horizontalVelocitySample.ExcessRatio > horizontalSample.ExcessRatio
		)
	then
		horizontalMotionSample.Code = horizontalVelocitySample.Code
		horizontalMotionSample.Eligible = horizontalVelocitySample.Eligible
		horizontalMotionSample.Suspicious = horizontalVelocitySample.Suspicious
		horizontalMotionSample.Hard = horizontalVelocitySample.Hard
		horizontalMotionSample.ObservedSpeed = horizontalVelocitySample.ObservedSpeed
		horizontalMotionSample.AllowedSpeed = horizontalVelocitySample.AllowedSpeed
		horizontalMotionSample.ExcessRatio = horizontalVelocitySample.ExcessRatio
	end
	if not horizontalMotionSample.Hard
		and airborneHorizontalSample.Suspicious
		and (
			airborneHorizontalSample.Hard
			or not horizontalMotionSample.Suspicious
			or airborneHorizontalSample.ExcessRatio > horizontalMotionSample.ExcessRatio
		)
	then
		horizontalMotionSample.Code = airborneHorizontalSample.Code
		horizontalMotionSample.Eligible = airborneHorizontalSample.Eligible
		horizontalMotionSample.Suspicious = airborneHorizontalSample.Suspicious
		horizontalMotionSample.Hard = airborneHorizontalSample.Hard
		horizontalMotionSample.ObservedSpeed = airborneHorizontalSample.ObservedSpeed
		horizontalMotionSample.AllowedSpeed = airborneHorizontalSample.AllowedSpeed
		horizontalMotionSample.ExcessRatio = airborneHorizontalSample.ExcessRatio
	end
	if not horizontalMotionSample.Hard
		and horizontalBudgetSample.Suspicious
		and (
			not horizontalMotionSample.Suspicious
			or horizontalBudgetSample.ExcessRatio > horizontalMotionSample.ExcessRatio
		)
	then
		horizontalMotionSample.Code = horizontalBudgetSample.Code
		horizontalMotionSample.Eligible = horizontalBudgetSample.Eligible
		horizontalMotionSample.Suspicious = horizontalBudgetSample.Suspicious
		horizontalMotionSample.Hard = horizontalBudgetSample.Hard
		horizontalMotionSample.ObservedSpeed = horizontalBudgetSample.ObservedSpeed
		horizontalMotionSample.AllowedSpeed = horizontalBudgetSample.AllowedSpeed
		horizontalMotionSample.ExcessRatio = horizontalBudgetSample.ExcessRatio
	end
	local wallEligibility = self.Spec.ResolveWallEligibility(
		distance,
		verticalDelta,
		elapsed,
		previousGrounded,
		grounded,
		verticalExempt,
		graceRemaining,
		horizontalSample.Suspicious
	)
	local wallTraceStartPosition = previousPosition
	if not wallEligibility.TraceRequested and wallEligibility.Code == "WALL_IDLE" then
		local anchorPosition = state.WallTraceAnchorPosition
		local anchorAt = state.WallTraceAnchorAt
		if typeof(anchorPosition) ~= "Vector3"
			or anchorAt <= 0
			or anchorAt > previousSampleAt
		then
			anchorPosition = previousPosition
			anchorAt = previousSampleAt
		end

		local function resolveAccumulatedEligibility(startPosition, startedAt)
			local accumulatedDelta = position - startPosition
			local accumulatedHorizontal = Vector3.new(accumulatedDelta.X, 0, accumulatedDelta.Z)
			local stepDelta = position - previousPosition
			local stepHorizontal = Vector3.new(stepDelta.X, 0, stepDelta.Z)
			local directionDot = 1
			if accumulatedHorizontal.Magnitude > 0.05 and stepHorizontal.Magnitude > 0.05 then
				directionDot = accumulatedHorizontal.Unit:Dot(stepHorizontal.Unit)
			end
			return self.Spec.ResolveAccumulatedWallEligibility(
				accumulatedHorizontal.Magnitude,
				accumulatedDelta.Y,
				now - startedAt,
				previousGrounded,
				grounded,
				verticalExempt,
				graceRemaining,
				horizontalSample.Suspicious,
				directionDot
			)
		end

		local accumulatedEligibility = resolveAccumulatedEligibility(anchorPosition, anchorAt)
		if accumulatedEligibility.Code == "RESET_WALL_WINDOW"
			or accumulatedEligibility.Code == "WALL_DIRECTION_CHANGE"
		then
			anchorPosition = previousPosition
			anchorAt = previousSampleAt
			accumulatedEligibility = resolveAccumulatedEligibility(anchorPosition, anchorAt)
		end
		state.WallTraceAnchorPosition = anchorPosition
		state.WallTraceAnchorAt = anchorAt
		state.WallAccumulationCode = accumulatedEligibility.Code
		state.WallAccumulatedDistance = accumulatedEligibility.HorizontalDistance
		state.WallAccumulationSeconds = accumulatedEligibility.DeltaTime
		if accumulatedEligibility.Eligible then
			wallEligibility = accumulatedEligibility
			wallTraceStartPosition = anchorPosition
		end
	else
		state.WallTraceAnchorPosition = position
		state.WallTraceAnchorAt = now
		state.WallAccumulationCode = wallEligibility.Code
		state.WallAccumulatedDistance = 0
		state.WallAccumulationSeconds = 0
	end
	local wallTrace = if wallEligibility.TraceRequested
		then resolveWallTrace(state.Character, wallTraceStartPosition, position)
		else emptyWallTrace()
	local wallSample = self.Spec.ResolveWallSample(
		wallEligibility,
		wallTrace.ConfirmedProbeCount,
		wallTrace.SameObstacle,
		wallTrace.StaticObstacle,
		wallTrace.HitDistance,
		wallTrace.RemainingDistance,
		wallTrace.Thickness,
		wallTrace.NormalY,
		wallTrace.ForwardDot,
		wallTrace.ReverseDot,
		wallTrace.OpposingNormalDot
	)
	local previousConsecutive = state.Consecutive
	local previousScore = state.Score
	local previousIncident = state.InIncident
	local previousMixedConsecutive = state.MixedConsecutive
	local previousMixedChannelMask = state.MixedChannelMask
	local previousMixedWindowStartedAt = state.MixedWindowStartedAt
	local previousMixedIncident = state.MixedInIncident
	local previousIntermittentSuspiciousCount = state.IntermittentSuspiciousCount
	local previousIntermittentGapObserved = state.IntermittentGapObserved
	local previousIntermittentWindowStartedAt = state.IntermittentWindowStartedAt
	local previousIntermittentIncident = state.IntermittentInIncident
	local horizontalEvidence = self.Spec.UpdateEvidence(
		state.HorizontalConsecutive,
		state.HorizontalScore,
		state.HorizontalInIncident,
		horizontalMotionSample
	)
	local verticalEvidence = self.Spec.UpdateEvidence(
		state.VerticalConsecutive,
		state.VerticalScore,
		state.VerticalInIncident,
		verticalSample
	)
	local mixedEvidence = self.Spec.ResolveMixedEvidence(
		state.MixedConsecutive,
		state.MixedChannelMask,
		state.MixedWindowStartedAt,
		state.MixedInIncident,
		now,
		horizontalMotionSample.Suspicious,
		verticalSample.Suspicious
	)
	local intermittentEvidence = self.Spec.ResolveIntermittentEvidence(
		state.IntermittentSuspiciousCount,
		state.IntermittentGapObserved,
		state.IntermittentWindowStartedAt,
		state.IntermittentInIncident,
		now,
		horizontalMotionSample.Suspicious or verticalSample.Suspicious
	)
	local wallEvidence = if verticalSample.Code == "EXEMPT"
		then {
			EvidenceCount = state.WallEvidenceCount,
			LastObservedAt = state.WallLastObservedAt,
			InIncident = state.WallInIncident,
			NewIncident = false,
			Recovered = false,
			Corroborated = false,
		}
		else self.Spec.UpdateWallEvidence(
			state.WallEvidenceCount,
			state.WallLastObservedAt,
			state.WallInIncident,
			now,
			wallSample,
			wallSample.Suspicious
				and state.WallEvidenceCount > 0
				and state.WallEvidenceObstacle ~= nil
				and wallTrace.Obstacle == state.WallEvidenceObstacle
		)
	state.HorizontalConsecutive = horizontalEvidence.Consecutive
	state.HorizontalScore = horizontalEvidence.Score
	state.HorizontalInIncident = horizontalEvidence.InIncident
	state.VerticalConsecutive = verticalEvidence.Consecutive
	state.VerticalScore = verticalEvidence.Score
	state.VerticalInIncident = verticalEvidence.InIncident
	state.MixedConsecutive = mixedEvidence.Consecutive
	state.MixedChannelMask = mixedEvidence.ChannelMask
	state.MixedWindowStartedAt = mixedEvidence.WindowStartedAt
	state.MixedInIncident = mixedEvidence.InIncident
	state.IntermittentSuspiciousCount = intermittentEvidence.SuspiciousCount
	state.IntermittentGapObserved = intermittentEvidence.GapObserved
	state.IntermittentWindowStartedAt = intermittentEvidence.WindowStartedAt
	state.IntermittentInIncident = intermittentEvidence.InIncident
	state.WallEvidenceCount = wallEvidence.EvidenceCount
	state.WallLastObservedAt = wallEvidence.LastObservedAt
	state.WallInIncident = wallEvidence.InIncident
	if wallEvidence.EvidenceCount == 0 then
		state.WallEvidenceObstacle = nil
	elseif wallSample.Suspicious then
		state.WallEvidenceObstacle = wallTrace.Obstacle
	end
	local wallScore = wallEvidence.EvidenceCount
		* (self.Spec.IncidentScore / self.Spec.WallRequiredObservations)
	state.Consecutive = math.max(
		horizontalEvidence.Consecutive,
		verticalEvidence.Consecutive,
		mixedEvidence.Consecutive,
		intermittentEvidence.SuspiciousCount,
		wallEvidence.EvidenceCount
	)
	state.Score = math.max(horizontalEvidence.Score, verticalEvidence.Score, wallScore)
	state.InIncident = horizontalEvidence.InIncident
		or verticalEvidence.InIncident
		or mixedEvidence.InIncident
		or intermittentEvidence.InIncident
		or wallEvidence.InIncident
	state.ObservedSpeed = horizontalMotionSample.ObservedSpeed
	state.AllowedSpeed = horizontalMotionSample.AllowedSpeed
	state.ObservedHorizontalVelocity = horizontalVelocitySample.ObservedSpeed
	state.AllowedHorizontalVelocity = horizontalVelocitySample.AllowedSpeed
	state.ObservedAirborneHorizontalSpeed = airborneHorizontalSample.ObservedSpeed
	state.AllowedAirborneHorizontalSpeed = airborneHorizontalSample.AllowedSpeed
	state.ObservedHorizontalBudgetSpeed = horizontalBudgetSample.ObservedSpeed
	state.AllowedHorizontalBudgetSpeed = horizontalBudgetSample.AllowedSpeed
	state.ObservedVerticalSpeed = verticalSample.ObservedVerticalSpeed
	state.AllowedVerticalSpeed = verticalSample.AllowedSpeed
	state.VerticalVelocity = verticalSample.VerticalVelocity
	state.AirborneSeconds = verticalSample.AirborneSeconds
	if wallSample.Suspicious then
		state.WallTravelDistance = wallSample.HorizontalDistance
		state.WallProbeHitCount = wallSample.ConfirmedProbeCount
		state.WallHitDistance = wallSample.HitDistance
		state.WallRemainingDistance = wallSample.RemainingDistance
		state.WallThickness = wallSample.Thickness
		state.WallNormalY = wallSample.NormalY
		state.WallObstacleName = wallTrace.ObstacleName
		state.WallObstacleType = wallTrace.ObstacleType
	end
	local wallSelected = wallSample.Suspicious
		or wallEvidence.NewIncident
		or wallEvidence.InIncident
		or wallEvidence.EvidenceCount > 0
	local verticalSelected = verticalSample.Hard
		or verticalEvidence.NewIncident
		or verticalEvidence.InIncident
		or verticalSample.Suspicious
	local horizontalSelected = horizontalMotionSample.Hard
		or horizontalEvidence.NewIncident
		or horizontalEvidence.InIncident
		or horizontalMotionSample.Suspicious
	local intermittentSelected = intermittentEvidence.SuspiciousCount > 0
	state.LastChannel = if wallSelected
		then "WALL"
		else if verticalSelected
		then "VERTICAL"
		else if horizontalSelected
		then "HORIZONTAL"
		else if intermittentSelected
		then "INTERMITTENT"
		else "NONE"
	local sampleCode = if wallSelected
		then if wallSample.Suspicious then wallSample.Code else "WALL_EVIDENCE"
		else if verticalSelected
		then verticalSample.Code
		else if horizontalSelected
		then horizontalMotionSample.Code
		else if intermittentSelected
		then intermittentEvidence.Code
		else horizontalMotionSample.Code
	local suspicious = horizontalMotionSample.Suspicious
		or verticalSample.Suspicious
		or wallSample.Suspicious
	if suspicious then
		state.SuspiciousSamples += 1
		self.SuspiciousSampleTotal += 1
		self.GameState:SetAttribute("MovementIntegritySuspiciousSampleTotal", self.SuspiciousSampleTotal)
	end
	if horizontalVelocitySample.Suspicious then
		state.HorizontalVelocitySuspiciousSamples += 1
		self.HorizontalVelocitySuspiciousSampleTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityHorizontalVelocitySuspiciousSampleTotal",
			self.HorizontalVelocitySuspiciousSampleTotal
		)
	end
	if airborneHorizontalSample.Suspicious then
		state.AirborneHorizontalSuspiciousSamples += 1
		self.AirborneHorizontalSuspiciousSampleTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityAirborneHorizontalSuspiciousSampleTotal",
			self.AirborneHorizontalSuspiciousSampleTotal
		)
	end
	if horizontalBudgetSample.Suspicious then
		state.HorizontalBudgetSuspiciousSamples += 1
		self.HorizontalBudgetSuspiciousSampleTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityHorizontalBudgetSuspiciousSampleTotal",
			self.HorizontalBudgetSuspiciousSampleTotal
		)
	end
	if verticalSample.Suspicious then
		state.VerticalSuspiciousSamples += 1
		self.VerticalSuspiciousSampleTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityVerticalSuspiciousSampleTotal",
			self.VerticalSuspiciousSampleTotal
		)
	end
	if wallSample.Suspicious then
		state.WallSuspiciousSamples += 1
		self.WallSuspiciousSampleTotal += 1
		self.GameState:SetAttribute(
			"MovementIntegrityWallSuspiciousSampleTotal",
			self.WallSuspiciousSampleTotal
		)
	end
	local horizontalTrigger = self.Spec.ShouldEnforceIncident(
		horizontalEvidence.NewIncident,
		horizontalMotionSample.Hard
	)
	local verticalTrigger = self.Spec.ShouldEnforceIncident(verticalEvidence.NewIncident, verticalSample.Hard)
	local wallTrigger = self.Spec.ShouldEnforceIncident(wallEvidence.NewIncident, wallSample.Hard)
	local newIncident = horizontalTrigger
		or verticalTrigger
		or mixedEvidence.NewIncident
		or intermittentEvidence.NewIncident
		or wallTrigger
	if newIncident then
		local selectedChannel = if horizontalTrigger
				or verticalTrigger
				or wallTrigger
			then self.Spec.SelectIncidentChannel(
				horizontalTrigger,
				horizontalMotionSample.Hard,
				verticalTrigger,
				verticalSample.Hard,
				wallTrigger
			)
			else if mixedEvidence.NewIncident
			then "MIXED"
			else if intermittentEvidence.NewIncident then "INTERMITTENT" else "NONE"
		state.IncidentSerial += 1
		self.IncidentTotal += 1
		self.GameState:SetAttribute("MovementIntegrityIncidentTotal", self.IncidentTotal)
		if mixedEvidence.NewIncident then
			state.MixedIncidentSerial += 1
			self.MixedIncidentTotal += 1
			self.GameState:SetAttribute(
				"MovementIntegrityMixedIncidentTotal",
				self.MixedIncidentTotal
			)
		end
		if intermittentEvidence.NewIncident then
			state.IntermittentIncidentSerial += 1
			self.IntermittentIncidentTotal += 1
			self.GameState:SetAttribute(
				"MovementIntegrityIntermittentIncidentTotal",
				self.IntermittentIncidentTotal
			)
		end
		if wallTrigger then
			state.WallIncidentSerial += 1
			self.WallIncidentTotal += 1
			self.GameState:SetAttribute("MovementIntegrityWallIncidentTotal", self.WallIncidentTotal)
		end
		if verticalEvidence.NewIncident
			or (selectedChannel == "VERTICAL" and verticalSample.Hard)
		then
			self.VerticalIncidentTotal += 1
			self.GameState:SetAttribute("MovementIntegrityVerticalIncidentTotal", self.VerticalIncidentTotal)
		end
		if selectedChannel == "HORIZONTAL" then
			state.IncidentChannel = "HORIZONTAL"
			state.IncidentCode = horizontalMotionSample.Code
			state.IncidentObservedSpeed = horizontalMotionSample.ObservedSpeed
			state.IncidentAllowedSpeed = horizontalMotionSample.AllowedSpeed
		elseif selectedChannel == "VERTICAL" then
			state.IncidentChannel = "VERTICAL"
			state.IncidentCode = verticalSample.Code
			state.IncidentObservedSpeed = verticalSample.ObservedVerticalSpeed
			state.IncidentAllowedSpeed = verticalSample.AllowedSpeed
		elseif selectedChannel == "WALL" then
			state.IncidentChannel = "WALL"
			state.IncidentCode = if wallEvidence.Corroborated
				then "WALL_CROSSING_CORROBORATED"
				else wallSample.Code
			state.IncidentObservedSpeed = wallSample.HorizontalDistance / wallSample.DeltaTime
			state.IncidentAllowedSpeed = horizontalSample.AllowedSpeed
		elseif selectedChannel == "MIXED" then
			state.IncidentChannel = "MIXED"
			state.IncidentCode = mixedEvidence.Code
			if verticalSample.Suspicious then
				state.IncidentObservedSpeed = verticalSample.ObservedVerticalSpeed
				state.IncidentAllowedSpeed = verticalSample.AllowedSpeed
			else
				state.IncidentObservedSpeed = horizontalMotionSample.ObservedSpeed
				state.IncidentAllowedSpeed = horizontalMotionSample.AllowedSpeed
			end
		elseif selectedChannel == "INTERMITTENT" then
			state.IncidentChannel = "INTERMITTENT"
			state.IncidentCode = intermittentEvidence.Code
			if verticalSample.Suspicious then
				state.IncidentObservedSpeed = verticalSample.ObservedVerticalSpeed
				state.IncidentAllowedSpeed = verticalSample.AllowedSpeed
			else
				state.IncidentObservedSpeed = horizontalMotionSample.ObservedSpeed
				state.IncidentAllowedSpeed = horizontalMotionSample.AllowedSpeed
			end
		else
			state.HardLocked = true
			state.GameplayEligible = false
			self:_syncNetworkOwnership(state, root, false, false, true)
			self:_publish(player, state, "INELIGIBLE", "INCIDENT_SELECTION_INVALID", true)
			return
		end
		if state.IncidentCode == "HORIZONTAL_VELOCITY" then
			state.HorizontalVelocityIncidentSerial += 1
			self.HorizontalVelocityIncidentTotal += 1
			self.GameState:SetAttribute(
				"MovementIntegrityHorizontalVelocityIncidentTotal",
				self.HorizontalVelocityIncidentTotal
			)
		end
		if state.IncidentCode == "AIRBORNE_HORIZONTAL"
			or state.IncidentCode == "HARD_AIRBORNE_HORIZONTAL"
		then
			state.AirborneHorizontalIncidentSerial += 1
			self.AirborneHorizontalIncidentTotal += 1
			self.GameState:SetAttribute(
				"MovementIntegrityAirborneHorizontalIncidentTotal",
				self.AirborneHorizontalIncidentTotal
			)
		end
		if state.IncidentCode == "HORIZONTAL_BUDGET" then
			state.HorizontalBudgetIncidentSerial += 1
			self.HorizontalBudgetIncidentTotal += 1
			self.GameState:SetAttribute(
				"MovementIntegrityHorizontalBudgetIncidentTotal",
				self.HorizontalBudgetIncidentTotal
			)
		end
		local hard = if state.IncidentChannel == "HORIZONTAL"
			then horizontalMotionSample.Hard
			else if state.IncidentChannel == "VERTICAL"
			then verticalSample.Hard
			else if state.IncidentChannel == "WALL"
			then wallSample.Hard or wallEvidence.Corroborated
			else false
		local anchorCFrame = self:_freshSafeCFrame(state, state.Character, now)
		if self:_applyCorrection(
			player,
			state,
			root,
			anchorCFrame,
			now,
			state.IncidentChannel,
			state.IncidentCode,
			hard
		) then
			return
		end
	end
	local cleanForSafe = not state.HardLocked
		and grounded
		and horizontalMotionSample.Eligible
		and not horizontalMotionSample.Suspicious
		and verticalSample.Eligible
		and not verticalSample.Suspicious
		and not wallSample.Suspicious
		and wallEvidence.EvidenceCount == 0
		and state.IntermittentSuspiciousCount == 0
		and not state.InIncident
	if cleanForSafe then
		self:_setSafe(state, state.Character, rootCFrame, now)
	elseif suspicious or state.InIncident or state.IntermittentSuspiciousCount > 0 then
		state.GameplayEligible = false
	else
		state.GameplayEligible = not state.HardLocked
			and state.SafeCFrame ~= nil
			and state.SafeCharacter == state.Character
			and state.SafeRoundNumber == currentRoundNumber
	end
	local status = if state.InIncident
		then "INCIDENT"
		else if suspicious
			or wallEvidence.EvidenceCount > 0
			or state.IntermittentSuspiciousCount > 0
		then "SUSPECT"
		else "OK"
	local evidenceChanged = state.Consecutive ~= previousConsecutive
		or state.Score ~= previousScore
		or state.InIncident ~= previousIncident
		or state.MixedConsecutive ~= previousMixedConsecutive
		or state.MixedChannelMask ~= previousMixedChannelMask
		or state.MixedWindowStartedAt ~= previousMixedWindowStartedAt
		or state.MixedInIncident ~= previousMixedIncident
		or state.IntermittentSuspiciousCount ~= previousIntermittentSuspiciousCount
		or state.IntermittentGapObserved ~= previousIntermittentGapObserved
		or state.IntermittentWindowStartedAt ~= previousIntermittentWindowStartedAt
		or state.IntermittentInIncident ~= previousIntermittentIncident
	local recovered = previousIncident and not state.InIncident
	self:_publish(player, state, status, sampleCode, suspicious or recovered or evidenceChanged)
end

function MovementIntegrityService:_evaluateGameplayPose(player, allowSeated)
	local now = os.clock()
	if not self.Started or not player or player.Parent ~= Players then
		return false, {
			Code = "SERVICE",
			Hard = false,
			Channel = "INTEGRITY",
			State = nil,
			Root = nil,
			Now = now,
			Decision = nil,
		}
	end
	local state = self.States[player.UserId]
	if not state then
		return false, {
			Code = "STATE_MISSING",
			Hard = false,
			Channel = "INTEGRITY",
			State = nil,
			Root = nil,
			Now = now,
			Decision = nil,
		}
	end
	local stateCode = if state.HardLocked
		then "HARD_LOCKED"
		else if not state.GameplayEligible
		then "GAMEPLAY_INELIGIBLE"
		else if state.RelocationCFrame ~= nil
		then "RELOCATION"
		else if state.QuarantineCFrame ~= nil
		then "QUARANTINE"
		else if now < state.GraceUntil
		then "GRACE"
		else nil
	if stateCode then
		return false, {
			Code = stateCode,
			Hard = false,
			Channel = "INTEGRITY",
			State = state,
			Root = nil,
			Now = now,
			Decision = nil,
		}
	end
	if studioSmokeBypassActive() then
		return true, {
			Code = "STUDIO_BYPASS",
			Hard = false,
			Channel = "NONE",
			State = state,
			Root = nil,
			Now = now,
			Decision = nil,
		}
	end
	if self.GameState:GetAttribute("RoundPhase") ~= "Active" then
		return false, {
			Code = "ROUND",
			Hard = false,
			Channel = "INTEGRITY",
			State = state,
			Root = nil,
			Now = now,
			Decision = nil,
		}
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	local effectiveWalkSpeed = player:GetAttribute("EffectiveWalkSpeed")
	if not character
		or state.Character ~= character
		or state.Humanoid ~= humanoid
		or not humanoid
		or humanoid.Health <= 0
		or humanoid.PlatformStand
		or player:GetAttribute("Downed") == true
		or (humanoid.SeatPart ~= nil and allowSeated ~= true)
		or not root
		or not root:IsA("BasePart")
		or not head
		or not head:IsA("BasePart")
	then
		return false, {
			Code = "CHARACTER",
			Hard = false,
			Channel = "INTEGRITY",
			State = state,
			Root = if root and root:IsA("BasePart") then root else nil,
			Now = now,
			Decision = nil,
		}
	end
	local rootCFrame, velocitiesValid, linearVelocity, rootPhysics = rootState(root)
	if not rootCFrame or not velocitiesValid or not rootPhysics.Valid then
		return false, {
			Code = if rootCFrame and rootPhysics then rootPhysics.Code else "INVALID_ROOT_STATE",
			Hard = true,
			Channel = "INTEGRITY",
			State = state,
			Root = root,
			Now = now,
			Decision = nil,
			RepairAnchored = rootPhysics and rootPhysics.RepairAnchored == true,
		}
	end
	state.RootPhysicsCode = rootPhysics.Code
	assert(linearVelocity)
	local headCFrame = normalizedCFrame(head.CFrame)
	if not headCFrame then
		return false, {
			Code = "HEAD_STATE",
			Hard = false,
			Channel = "INTEGRITY",
			State = state,
			Root = root,
			Now = now,
			Decision = nil,
		}
	end
	if not state.LastPosition or not state.LastSampleAt or now < state.LastSampleAt then
		return false, {
			Code = "NO_BASELINE",
			Hard = false,
			Channel = "INTEGRITY",
			State = state,
			Root = root,
			Now = now,
			Decision = nil,
		}
	end
	local poseAgeSeconds = now - state.LastSampleAt
	local horizontalVelocity = Vector3.new(linearVelocity.X, 0, linearVelocity.Z).Magnitude
	local horizontalVelocitySample = self.Spec.ResolveHorizontalVelocitySample(
		horizontalVelocity,
		effectiveWalkSpeed,
		0
	)
	if not horizontalVelocitySample.Eligible or horizontalVelocitySample.Suspicious then
		return false, {
			Code = if horizontalVelocitySample.Suspicious
				then horizontalVelocitySample.Code
				else "INVALID",
			Hard = false,
			Channel = if horizontalVelocitySample.Suspicious then "HORIZONTAL" else "INTEGRITY",
			State = state,
			Root = root,
			Now = now,
			Decision = {
				PoseAgeSeconds = poseAgeSeconds,
				HorizontalDistance = horizontalDistance(rootCFrame.Position, state.LastPosition),
				VerticalDelta = rootCFrame.Position.Y - state.LastPosition.Y,
				ObservedSpeed = horizontalVelocitySample.ObservedSpeed,
				AllowedSpeed = horizontalVelocitySample.AllowedSpeed,
				ObservedVerticalSpeed = linearVelocity.Y,
				AllowedVerticalSpeed = self.Spec.MaximumUpwardSpeed,
			},
		}
	end
	local horizontalBudgetSample = self.Spec.ResolveHorizontalBudgetSample(
		state.HorizontalBudgetBalance,
		horizontalDistance(rootCFrame.Position, state.LastPosition),
		poseAgeSeconds,
		effectiveWalkSpeed,
		0
	)
	if not horizontalBudgetSample.Eligible or horizontalBudgetSample.Suspicious then
		return false, {
			Code = if horizontalBudgetSample.Suspicious
				then horizontalBudgetSample.Code
				else "INVALID",
			Hard = false,
			Channel = if horizontalBudgetSample.Suspicious then "HORIZONTAL" else "INTEGRITY",
			State = state,
			Root = root,
			Now = now,
			Decision = {
				PoseAgeSeconds = poseAgeSeconds,
				HorizontalDistance = horizontalBudgetSample.HorizontalDistance,
				VerticalDelta = rootCFrame.Position.Y - state.LastPosition.Y,
				ObservedSpeed = horizontalBudgetSample.ObservedSpeed,
				AllowedSpeed = horizontalBudgetSample.AllowedSpeed,
				ObservedVerticalSpeed = linearVelocity.Y,
				AllowedVerticalSpeed = self.Spec.MaximumUpwardSpeed,
			},
		}
	end
	local traversal = resolveTraversalExemption(character, humanoid, root)
	local verticalExempt = traversal.Exempt
	state.TraversalMode = traversal.Mode
	state.TraversalCode = traversal.Code
	state.TraversalEnvironmentCorroborated = traversal.EnvironmentCorroborated
	state.TraversalExempt = traversal.Exempt
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local airborneSeconds = if state.AirborneSince then math.max(0, now - state.AirborneSince) else 0
	local downwardSample = self.Spec.ResolveDownwardSample(
		rootCFrame.Position.Y - state.LastPosition.Y,
		poseAgeSeconds,
		state.VerticalVelocity,
		linearVelocity.Y,
		state.LastGrounded,
		grounded,
		verticalExempt,
		0
	)
	if downwardSample.Suspicious then
		return false, {
			Code = downwardSample.Code,
			Hard = downwardSample.Hard,
			Channel = "VERTICAL",
			State = state,
			Root = root,
			Now = now,
			Decision = {
				PoseAgeSeconds = poseAgeSeconds,
				HorizontalDistance = horizontalDistance(rootCFrame.Position, state.LastPosition),
				VerticalDelta = downwardSample.VerticalDelta,
				ObservedSpeed = downwardSample.ObservedVerticalSpeed,
				AllowedSpeed = downwardSample.AllowedSpeed,
				ObservedVerticalSpeed = downwardSample.ObservedVerticalSpeed,
				AllowedVerticalSpeed = downwardSample.AllowedSpeed,
			},
		}
	end
	local actionPose = self.Spec.ResolveActionPose(
		poseAgeSeconds,
		head.AssemblyRootPart ~= nil and head.AssemblyRootPart == root.AssemblyRootPart,
		(headCFrame.Position - rootCFrame.Position).Magnitude,
		horizontalDistance(headCFrame.Position, rootCFrame.Position),
		horizontalDistance(rootCFrame.Position, state.LastPosition),
		rootCFrame.Position.Y - state.LastPosition.Y,
		effectiveWalkSpeed,
		root.AssemblyLinearVelocity.Y,
		airborneSeconds,
		grounded,
		verticalExempt
	)
	return actionPose.Eligible, {
		Code = actionPose.Code,
		Hard = actionPose.Hard,
		Channel = actionPose.Channel,
		State = state,
		Root = root,
		Now = now,
		Decision = actionPose,
	}
end

function MovementIntegrityService:ValidateGameplayPose(player, allowSeated)
	local allowed = self:_evaluateGameplayPose(player, allowSeated)
	return allowed
end

function MovementIntegrityService:_recordActionRejection(player, actionId, context)
	local state = context.State
	if not state or not player or player.Parent ~= Players then
		return
	end
	local code = context.Code
	local channel = context.Channel
	local hard = context.Hard == true
	local now = context.Now
	local decision = context.Decision
	state.ActionRejectSerial += 1
	state.LastActionId = actionId
	state.LastActionCode = code
	state.LastActionChannel = channel
	state.LastActionAt = now
	state.LastActionHard = hard
	state.LastActionPoseAge = if decision then decision.PoseAgeSeconds else 0
	state.LastActionHorizontalDistance = if decision then decision.HorizontalDistance else 0
	state.LastActionVerticalDelta = if decision then decision.VerticalDelta else 0
	state.LastActionObservedSpeed = if decision
		then if channel == "VERTICAL" then decision.ObservedVerticalSpeed else decision.ObservedSpeed
		else 0
	state.LastActionAllowedSpeed = if decision
		then if channel == "VERTICAL" then decision.AllowedVerticalSpeed else decision.AllowedSpeed
		else 0
	if actionId == "VEHICLE_ENTER" then
		state.VehicleEntryAuthorized = false
	end
	self.ActionRejectTotal += 1
	self.GameState:SetAttribute("MovementIntegrityActionRejectTotal", self.ActionRejectTotal)
	local root = context.Root
	if context.RepairAnchored == true and root then
		state.RootPhysicsCode = code
		self:_repairAnchoredRoot(state, root)
	end

	if hard then
		state.ActionHardRejectSerial += 1
		self.ActionHardRejectTotal += 1
		self.GameState:SetAttribute("MovementIntegrityActionHardRejectTotal", self.ActionHardRejectTotal)
		state.IncidentSerial += 1
		state.IncidentCode = code
		state.IncidentChannel = channel
		state.IncidentObservedSpeed = state.LastActionObservedSpeed
		state.IncidentAllowedSpeed = state.LastActionAllowedSpeed
		state.LastChannel = channel
		state.InIncident = true
		self.IncidentTotal += 1
		self.GameState:SetAttribute("MovementIntegrityIncidentTotal", self.IncidentTotal)
		if channel == "VERTICAL" then
			self.VerticalIncidentTotal += 1
			self.GameState:SetAttribute("MovementIntegrityVerticalIncidentTotal", self.VerticalIncidentTotal)
		end
		local anchorCFrame = self:_freshSafeCFrame(state, state.Character, now)
		if root and self:_applyCorrection(player, state, root, anchorCFrame, now, channel, code, true) then
			return
		end
	end
	self:_publish(player, state, "ACTION_REJECTED", code, true)
end

function MovementIntegrityService:ValidateGameplayAction(player, actionId, allowSeated)
	if not self.Spec.IsActionId(actionId) then
		return false
	end
	local allowed, context = self:_evaluateGameplayPose(player, allowSeated)
	if allowed then
		return true
	end
	self:_recordActionRejection(player, actionId, context)
	return false
end

function MovementIntegrityService:GetValidatedGameplayCFrame(player)
	if not self:ValidateGameplayPose(player) then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local rootCFrame, velocitiesValid, _, rootPhysics = rootState(root)
	return if velocitiesValid and rootPhysics.Valid then rootCFrame else nil
end

function MovementIntegrityService:GetSnapshot(player)
	local state = player and self.States[player.UserId]
	if not state then
		return nil
	end
	return {
		Mode = self.Spec.Mode,
		PenaltyMode = self.Spec.PenaltyMode,
		Status = state.Status,
		LastCode = state.LastCode,
		Consecutive = state.Consecutive,
		Score = state.Score,
		InIncident = state.InIncident,
		SuspiciousSamples = state.SuspiciousSamples,
		HorizontalVelocitySuspiciousSamples = state.HorizontalVelocitySuspiciousSamples,
		AirborneHorizontalSuspiciousSamples = state.AirborneHorizontalSuspiciousSamples,
		HorizontalBudgetSuspiciousSamples = state.HorizontalBudgetSuspiciousSamples,
		VerticalSuspiciousSamples = state.VerticalSuspiciousSamples,
		WallSuspiciousSamples = state.WallSuspiciousSamples,
		IncidentSerial = state.IncidentSerial,
		HorizontalVelocityIncidentSerial = state.HorizontalVelocityIncidentSerial,
		AirborneHorizontalIncidentSerial = state.AirborneHorizontalIncidentSerial,
		HorizontalBudgetIncidentSerial = state.HorizontalBudgetIncidentSerial,
		MixedConsecutive = state.MixedConsecutive,
		MixedChannelMask = state.MixedChannelMask,
		MixedWindowStartedAt = state.MixedWindowStartedAt,
		MixedInIncident = state.MixedInIncident,
		MixedIncidentSerial = state.MixedIncidentSerial,
		IntermittentSuspiciousCount = state.IntermittentSuspiciousCount,
		IntermittentGapObserved = state.IntermittentGapObserved,
		IntermittentWindowStartedAt = state.IntermittentWindowStartedAt,
		IntermittentInIncident = state.IntermittentInIncident,
		IntermittentIncidentSerial = state.IntermittentIncidentSerial,
		WallIncidentSerial = state.WallIncidentSerial,
		IncidentCode = state.IncidentCode,
		IncidentChannel = state.IncidentChannel,
		IncidentObservedSpeed = state.IncidentObservedSpeed,
		IncidentAllowedSpeed = state.IncidentAllowedSpeed,
		CorrectionSerial = state.CorrectionSerial,
		CorrectionWindowCount = state.CorrectionWindowCount,
		CorrectionWindowStartedAt = state.CorrectionWindowStartedAt,
		HardCorrectionWindowCount = state.HardCorrectionWindowCount,
		HardCorrectionWindowStartedAt = state.HardCorrectionWindowStartedAt,
		CorrectionLifecycleSerial = state.CorrectionLifecycleSerial,
		CorrectionLifecycleCode = state.CorrectionLifecycleCode,
		CorrectionFailures = state.CorrectionFailures,
		LastCorrectionAction = state.LastCorrectionAction,
		LastCorrectionCode = state.LastCorrectionCode,
		LastCorrectionChannel = state.LastCorrectionChannel,
		LastCorrectionAt = state.LastCorrectionAt,
		ActionRejectSerial = state.ActionRejectSerial,
		ActionHardRejectSerial = state.ActionHardRejectSerial,
		LastActionId = state.LastActionId,
		LastActionCode = state.LastActionCode,
		LastActionChannel = state.LastActionChannel,
		LastActionAt = state.LastActionAt,
		LastActionHard = state.LastActionHard,
		LastActionPoseAge = state.LastActionPoseAge,
		LastActionHorizontalDistance = state.LastActionHorizontalDistance,
		LastActionVerticalDelta = state.LastActionVerticalDelta,
		LastActionObservedSpeed = state.LastActionObservedSpeed,
		LastActionAllowedSpeed = state.LastActionAllowedSpeed,
		SafeReady = state.SafeCFrame ~= nil
			and state.SafeCharacter == state.Character
			and state.SafeRoundNumber == (tonumber(self.GameState:GetAttribute("RoundNumber")) or 0),
		SafeAt = state.SafeAt,
		SafeRoundNumber = state.SafeRoundNumber,
		RelocationReason = state.RelocationReason,
		QuarantineUntil = state.QuarantineUntil,
		QuarantineReassertions = state.QuarantineReassertions,
		NetworkOwnershipMode = state.NetworkOwnershipMode,
		NetworkOwnershipReason = state.NetworkOwnershipReason,
		NetworkOwnershipSerial = state.NetworkOwnershipSerial,
		NetworkOwnershipFailures = state.NetworkOwnershipFailures,
		RootPhysicsCode = state.RootPhysicsCode,
		RootAnchoredDetections = state.RootAnchoredDetections,
		RootAnchoredRepairs = state.RootAnchoredRepairs,
		RootAnchoredRepairFailures = state.RootAnchoredRepairFailures,
		GameplayEligible = state.GameplayEligible,
		VehicleEntryAuthorized = state.VehicleEntryAuthorized,
		VehicleSeatIdentityValid = state.VehicleSeatIdentityValid,
		HardLocked = state.HardLocked,
		BurstLocked = state.BurstLocked,
		Revision = state.Revision,
		LastChannel = state.LastChannel,
		ObservedSpeed = state.ObservedSpeed,
		AllowedSpeed = state.AllowedSpeed,
		ObservedHorizontalVelocity = state.ObservedHorizontalVelocity,
		AllowedHorizontalVelocity = state.AllowedHorizontalVelocity,
		ObservedAirborneHorizontalSpeed = state.ObservedAirborneHorizontalSpeed,
		AllowedAirborneHorizontalSpeed = state.AllowedAirborneHorizontalSpeed,
		HorizontalBudgetBalance = state.HorizontalBudgetBalance,
		HorizontalBudgetDeficit = state.HorizontalBudgetDeficit,
		ObservedHorizontalBudgetSpeed = state.ObservedHorizontalBudgetSpeed,
		AllowedHorizontalBudgetSpeed = state.AllowedHorizontalBudgetSpeed,
		ObservedVerticalSpeed = state.ObservedVerticalSpeed,
		AllowedVerticalSpeed = state.AllowedVerticalSpeed,
		VerticalVelocity = state.VerticalVelocity,
		AirborneSeconds = state.AirborneSeconds,
		TraversalMode = state.TraversalMode,
		TraversalCode = state.TraversalCode,
		TraversalEnvironmentCorroborated = state.TraversalEnvironmentCorroborated,
		TraversalExempt = state.TraversalExempt,
		TraversalUncorroboratedSamples = state.TraversalUncorroboratedSamples,
		WallEvidenceCount = state.WallEvidenceCount,
		WallTravelDistance = state.WallTravelDistance,
		WallProbeHitCount = state.WallProbeHitCount,
		WallHitDistance = state.WallHitDistance,
		WallRemainingDistance = state.WallRemainingDistance,
		WallThickness = state.WallThickness,
		WallNormalY = state.WallNormalY,
		WallObstacleName = state.WallObstacleName,
		WallObstacleType = state.WallObstacleType,
		WallAccumulationCode = state.WallAccumulationCode,
		WallAccumulatedDistance = state.WallAccumulatedDistance,
		WallAccumulationSeconds = state.WallAccumulationSeconds,
		GraceReason = state.GraceReason,
		HasBaseline = state.LastPosition ~= nil and state.LastSampleAt ~= nil,
		HasGroundedBaseline = state.LastGrounded == true,
	}
end

function MovementIntegrityService:_setupPlayer(player)
	local state = self:_state(player)
	if state.Setup then
		return
	end
	state.Setup = true
	self:_publish(player, state, "INITIAL", "INITIAL", true)
	table.insert(state.Connections, player.CharacterAdded:Connect(function(character)
		self:_bindCharacter(player, character)
	end))
	table.insert(state.Connections, player.CharacterRemoving:Connect(function(character)
		if state.Character == character then
			disconnectAll(state.CharacterConnections)
			self:_forgetNetworkOwnership(state, "CHARACTER_REMOVING")
			state.Character = nil
			state.Humanoid = nil
			state.VehicleEntryAuthorized = false
			state.VehicleSeatIdentityValid = false
			state.VehicleSeatPart = nil
			state.HardLocked = true
			self:_applyCorrectionLifecycle(state, "CHARACTER_RESET")
			state.SpawnCFrame = nil
			state.SpawnCharacter = nil
			self:_clearRelocation(state)
			state.QuarantineCFrame = nil
			state.QuarantineUntil = 0
			self:_clearSafe(state)
			self:_clearObserved(state)
			self:_publish(player, state, "INELIGIBLE", "CHARACTER", true)
		end
	end))
	if player.Character then
		self:_bindCharacter(player, player.Character)
	end
end

function MovementIntegrityService:Start()
	if self.Started then
		return
	end
	self.Started = true
	assert(self.Spec == MovementIntegritySpec, "MovementIntegrityService config mismatch")
	self.GameState:SetAttribute("MovementIntegrityServiceReady", true)
	self.GameState:SetAttribute("MovementIntegrityVersion", self.Spec.Version)
	self.GameState:SetAttribute("MovementIntegrityMode", self.Spec.Mode)
	self.GameState:SetAttribute("MovementIntegrityPenaltyMode", self.Spec.PenaltyMode)
	self.GameState:SetAttribute("MovementIntegritySampleInterval", self.Spec.SampleIntervalSeconds)
	self.GameState:SetAttribute("MovementIntegritySuspiciousSampleTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityIncidentTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityHorizontalVelocityReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityHorizontalVelocityPolicyVersion",
		self.Spec.HorizontalVelocityPolicyVersion
	)
	self.GameState:SetAttribute(
		"MovementIntegrityHorizontalVelocityMultiplier",
		self.Spec.HorizontalVelocityMultiplier
	)
	self.GameState:SetAttribute(
		"MovementIntegrityHorizontalVelocitySlack",
		self.Spec.HorizontalVelocitySlackStudsPerSecond
	)
	self.GameState:SetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityHorizontalVelocityIncidentTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityAirborneHorizontalReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityAirborneHorizontalPolicyVersion",
		self.Spec.AirborneHorizontalPolicyVersion
	)
	self.GameState:SetAttribute(
		"MovementIntegrityAirborneHorizontalMinimumSeconds",
		self.Spec.AirborneHorizontalMinimumSeconds
	)
	self.GameState:SetAttribute(
		"MovementIntegrityAirborneHorizontalMultiplier",
		self.Spec.AirborneHorizontalSpeedMultiplier
	)
	self.GameState:SetAttribute(
		"MovementIntegrityAirborneHorizontalSlack",
		self.Spec.AirborneHorizontalSlackStudsPerSecond
	)
	self.GameState:SetAttribute("MovementIntegrityAirborneHorizontalSuspiciousSampleTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityAirborneHorizontalIncidentTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityHorizontalBudgetReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityHorizontalBudgetPolicyVersion",
		self.Spec.HorizontalBudgetPolicyVersion
	)
	self.GameState:SetAttribute(
		"MovementIntegrityHorizontalBudgetMode",
		self.Spec.HorizontalBudgetMode
	)
	self.GameState:SetAttribute(
		"MovementIntegrityHorizontalBudgetCapacity",
		self.Spec.HorizontalBudgetCapacityStuds
	)
	self.GameState:SetAttribute(
		"MovementIntegrityHorizontalBudgetMultiplier",
		self.Spec.HorizontalBudgetMultiplier
	)
	self.GameState:SetAttribute(
		"MovementIntegrityHorizontalBudgetSlack",
		self.Spec.HorizontalBudgetSlackStudsPerSecond
	)
	self.GameState:SetAttribute("MovementIntegrityHorizontalBudgetSuspiciousSampleTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityHorizontalBudgetIncidentTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityDownwardReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityDownwardPolicyVersion",
		self.Spec.VerticalDownwardPolicyVersion
	)
	self.GameState:SetAttribute("MovementIntegrityDownwardCorrectionReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityDownwardCorrectionPolicyVersion",
		self.Spec.DownwardCorrectionPolicyVersion
	)
	self.GameState:SetAttribute(
		"MovementIntegrityDownwardGravity",
		self.Spec.DownwardGravityStudsPerSecondSquared
	)
	self.GameState:SetAttribute(
		"MovementIntegrityDownwardDistanceSlack",
		self.Spec.DownwardDistanceSlackStuds
	)
	self.GameState:SetAttribute(
		"MovementIntegrityDownwardHardDistance",
		self.Spec.HardDownwardDistanceStuds
	)
	self.GameState:SetAttribute("MovementIntegrityVerticalSuspiciousSampleTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityVerticalIncidentTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityMixedChannelReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityMixedChannelRequiredSamples",
		self.Spec.MixedChannelRequiredSamples
	)
	self.GameState:SetAttribute(
		"MovementIntegrityMixedChannelWindowSeconds",
		self.Spec.MixedChannelObservationWindowSeconds
	)
	self.GameState:SetAttribute("MovementIntegrityMixedIncidentTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityIntermittentReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityIntermittentRequiredSamples",
		self.Spec.IntermittentRequiredSuspiciousSamples
	)
	self.GameState:SetAttribute(
		"MovementIntegrityIntermittentWindowSeconds",
		self.Spec.IntermittentObservationWindowSeconds
	)
	self.GameState:SetAttribute("MovementIntegrityIntermittentIncidentTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityBurstWallReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityBurstWallPolicyVersion",
		self.Spec.BurstWallProbePolicyVersion
	)
	self.GameState:SetAttribute(
		"MovementIntegrityBurstWallMaximumDistance",
		self.Spec.WallBurstMaximumDistanceStuds
	)
	self.GameState:SetAttribute("MovementIntegrityAirborneBurstWallReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityAirborneBurstWallPolicyVersion",
		self.Spec.AirborneBurstWallProbePolicyVersion
	)
	self.GameState:SetAttribute(
		"MovementIntegrityAirborneWallMinimumDistance",
		self.Spec.AirborneWallMinimumDistanceStuds
	)
	self.GameState:SetAttribute(
		"MovementIntegrityAirborneWallMaximumVerticalDelta",
		self.Spec.AirborneWallMaximumVerticalDeltaStuds
	)
	self.GameState:SetAttribute("MovementIntegrityWallSuspiciousSampleTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityWallIncidentTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityCorrectionTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityEscalatedCorrectionTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityCorrectionLifecycleReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityCorrectionLifecyclePolicyVersion",
		self.Spec.CorrectionLifecyclePolicyVersion
	)
	self.GameState:SetAttribute("MovementIntegrityBurstLockThreshold", self.Spec.HardLockCorrectionCount)
	self.GameState:SetAttribute(
		"MovementIntegrityHardCorrectionWindowSeconds",
		self.Spec.HardCorrectionWindowSeconds
	)
	self.GameState:SetAttribute("MovementIntegrityBurstLockTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityCorrectionFailureTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityNetworkOwnershipReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityNetworkOwnershipPolicyVersion",
		self.Spec.NetworkOwnershipPolicyVersion
	)
	self.GameState:SetAttribute("MovementIntegrityNetworkOwnershipClaimTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityNetworkOwnershipFailureTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityRootPhysicsReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityRootPhysicsPolicyVersion",
		self.Spec.RootPhysicsPolicyVersion
	)
	self.GameState:SetAttribute("MovementIntegrityRootAnchoredDetectionTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityRootAnchoredRepairTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityRootAnchoredRepairFailureTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityActionGuardReady", true)
	self.GameState:SetAttribute("MovementIntegrityActionCount", #self.Spec.ActionOrder)
	self.GameState:SetAttribute("MovementIntegrityActionRejectTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityActionHardRejectTotal", 0)
	self.GameState:SetAttribute("MovementIntegrityTraversalEnvironmentReady", true)
	self.GameState:SetAttribute(
		"MovementIntegrityTraversalClimbSurfacePolicyVersion",
		self.Spec.TraversalClimbSurfacePolicyVersion
	)
	self.GameState:SetAttribute(
		"MovementIntegrityTraversalClimbMaximumSurfaceDistanceStuds",
		self.Spec.TraversalClimbMaximumSurfaceDistanceStuds
	)
	self.GameState:SetAttribute(
		"MovementIntegrityTraversalModeCount",
		#self.Spec.TraversalModeOrder - 1
	)
	self.GameState:SetAttribute("MovementIntegrityTraversalUncorroboratedTotal", 0)
	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local state = self.States[player.UserId]
		if state then
			self:_forgetNetworkOwnership(state, "PLAYER_REMOVING")
			disconnectAll(state.CharacterConnections)
			disconnectAll(state.Connections)
			self.States[player.UserId] = nil
		end
	end)
	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end
	self.GameState:GetAttributeChangedSignal("RoundNumber"):Connect(function()
		for _, player in Players:GetPlayers() do
			local state = self:_state(player)
			self:_applyCorrectionLifecycle(state, "ROUND_CHANGED")
			state.HardLocked = true
			state.VehicleEntryAuthorized = false
			state.VehicleSeatIdentityValid = false
			state.VehicleSeatPart = nil
			self:_clearRelocation(state)
			state.QuarantineCFrame = nil
			state.QuarantineUntil = 0
			self:_clearSafe(state)
			self:_clearObserved(state)
			local character = player.Character
			local roundCFrame = if state.SpawnCharacter == character then state.SpawnCFrame else nil
			if roundCFrame and state.Character == character then
				self:AuthorizeRelocation(
					player,
					"ROUND_TRANSITION",
					roundCFrame,
					self.Spec.CorrectionQuarantineRadiusStuds,
					self.Spec.CharacterGraceSeconds
				)
			end
			self:_publish(player, state, "INELIGIBLE", "ROUND_NUMBER", true)
		end
	end)
	self.GameState:GetAttributeChangedSignal("RoundPhase"):Connect(function()
		for _, player in Players:GetPlayers() do
			local state = self:_state(player)
			state.GameplayEligible = false
			self:_clearObserved(state)
			if self.GameState:GetAttribute("RoundPhase") ~= "Active" then
				state.HardLocked = true
				state.VehicleEntryAuthorized = false
				state.VehicleSeatIdentityValid = false
				state.VehicleSeatPart = nil
				self:_clearRelocation(state)
				state.QuarantineCFrame = nil
				state.QuarantineUntil = 0
				self:_clearSafe(state)
			end
			self:_publish(player, state, "INELIGIBLE", "ROUND_TRANSITION", true)
		end
	end)
	RunService.Heartbeat:Connect(function(deltaTime)
		self.Accumulator += math.min(deltaTime, 0.5)
		if self.Accumulator < self.Spec.SampleIntervalSeconds then
			return
		end
		self.Accumulator %= self.Spec.SampleIntervalSeconds
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			self:_samplePlayer(player, now)
		end
	end)
end

return MovementIntegrityService
