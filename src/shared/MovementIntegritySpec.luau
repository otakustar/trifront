--!strict

export type SampleResult = {
	Code: string,
	Eligible: boolean,
	Suspicious: boolean,
	Hard: boolean,
	HorizontalDistance: number,
	DeltaTime: number,
	ObservedSpeed: number,
	AllowedDistance: number,
	AllowedSpeed: number,
	ExcessRatio: number,
}

export type VerticalSampleResult = {
	Code: string,
	Eligible: boolean,
	Suspicious: boolean,
	Hard: boolean,
	VerticalDelta: number,
	DeltaTime: number,
	ObservedVerticalSpeed: number,
	VerticalVelocity: number,
	AllowedRise: number,
	AllowedSpeed: number,
	AirborneSeconds: number,
	ExcessRatio: number,
}

export type HorizontalVelocitySampleResult = {
	Code: string,
	Eligible: boolean,
	Suspicious: boolean,
	Hard: boolean,
	ObservedSpeed: number,
	AllowedSpeed: number,
	ExcessRatio: number,
}

export type HorizontalBudgetSampleResult = {
	Code: string,
	Eligible: boolean,
	Suspicious: boolean,
	Hard: boolean,
	HorizontalDistance: number,
	DeltaTime: number,
	ObservedSpeed: number,
	AllowedSpeed: number,
	RefillDistance: number,
	AvailableDistance: number,
	BalanceBefore: number,
	BalanceAfter: number,
	Deficit: number,
	ExcessRatio: number,
}

export type TraversalExemptionResult = {
	Code: string,
	Mode: string,
	Candidate: boolean,
	EnvironmentCorroborated: boolean,
	Exempt: boolean,
}

export type WallEligibilityResult = {
	Code: string,
	Eligible: boolean,
	TraceRequested: boolean,
	HorizontalDistance: number,
	VerticalDelta: number,
	DeltaTime: number,
}

export type WallSampleResult = {
	Code: string,
	Eligible: boolean,
	TraceRequested: boolean,
	Suspicious: boolean,
	Hard: boolean,
	HorizontalDistance: number,
	VerticalDelta: number,
	DeltaTime: number,
	ConfirmedProbeCount: number,
	RequiredProbeCount: number,
	HitDistance: number,
	RemainingDistance: number,
	Thickness: number,
	NormalY: number,
	ForwardDot: number,
	ReverseDot: number,
	OpposingNormalDot: number,
	ExcessRatio: number,
}

export type WallEvidenceResult = {
	EvidenceCount: number,
	LastObservedAt: number,
	InIncident: boolean,
	NewIncident: boolean,
	Recovered: boolean,
	Corroborated: boolean,
}

export type EvidenceSample = {
	Eligible: boolean,
	Suspicious: boolean,
	Hard: boolean,
	ExcessRatio: number,
}

export type EvidenceResult = {
	Consecutive: number,
	Score: number,
	InIncident: boolean,
	NewIncident: boolean,
	Recovered: boolean,
}

export type MixedEvidenceResult = {
	Code: string,
	Eligible: boolean,
	Consecutive: number,
	ChannelMask: number,
	WindowStartedAt: number,
	InIncident: boolean,
	NewIncident: boolean,
	Recovered: boolean,
}

export type IntermittentEvidenceResult = {
	Code: string,
	Eligible: boolean,
	SuspiciousCount: number,
	GapObserved: boolean,
	WindowStartedAt: number,
	InIncident: boolean,
	NewIncident: boolean,
	Recovered: boolean,
}

export type EnforcementResult = {
	Code: string,
	Eligible: boolean,
	ShouldCorrect: boolean,
	Escalated: boolean,
	NextWindowCount: number,
	ResetWindow: boolean,
	CommitWindow: boolean,
}

export type HardCorrectionWindowResult = {
	Code: string,
	Eligible: boolean,
	ShouldHardLock: boolean,
	NextWindowCount: number,
	ResetWindow: boolean,
	CommitWindow: boolean,
}

export type CorrectionLifecycleResult = {
	Code: string,
	Eligible: boolean,
	CorrectionWindowCount: number,
	CorrectionWindowStartedAt: number,
	HardCorrectionWindowCount: number,
	HardCorrectionWindowStartedAt: number,
	RetainedHardCorrectionWindow: boolean,
	ClearBurstLock: boolean,
}

export type NetworkOwnershipLeaseResult = {
	Code: string,
	Valid: boolean,
	Mode: string,
	ForceServer: boolean,
}

export type RootPhysicsResult = {
	Code: string,
	Valid: boolean,
	Hard: boolean,
	RepairAnchored: boolean,
	LinearSpeed: number,
	AngularSpeed: number,
}

export type ActionPoseResult = {
	Code: string,
	Eligible: boolean,
	Hard: boolean,
	Channel: string,
	PoseAgeSeconds: number,
	HeadDistance: number,
	HeadHorizontalOffset: number,
	HorizontalDistance: number,
	VerticalDelta: number,
	ObservedSpeed: number,
	AllowedSpeed: number,
	ObservedVerticalSpeed: number,
	AllowedVerticalSpeed: number,
}

local MovementIntegritySpec = {
	Version = 25,
	Mode = "SERVER_CORRECTION",
	PenaltyMode = "NONE",
	RootPhysicsPolicyVersion = 1,
	CorrectionLifecyclePolicyVersion = 1,
	CorrectionLifecycleEventOrder = { "CHARACTER_RESET", "ROUND_CHANGED" },
	NetworkOwnershipPolicyVersion = 1,
	NetworkOwnershipModeOrder = { "AUTO", "SERVER" },
	HorizontalVelocityPolicyVersion = 1,
	AirborneHorizontalPolicyVersion = 1,
	HorizontalBudgetPolicyVersion = 1,
	HorizontalBudgetMode = "TOKEN_BUCKET_SOFT3",
	VerticalDownwardPolicyVersion = 1,
	DownwardCorrectionPolicyVersion = 1,
	SlowWallProbePolicyVersion = 1,
	AccumulatedWallProbePolicyVersion = 1,
	BurstWallProbePolicyVersion = 1,
	AirborneBurstWallProbePolicyVersion = 1,
	TraversalClimbSurfacePolicyVersion = 1,
	SampleIntervalSeconds = 0.25,
	MaximumSampleGapSeconds = 1.5,
	CharacterGraceSeconds = 2,
	TransitionGraceSeconds = 1.25,
	MaximumExplicitGraceSeconds = 5,
	HorizontalSpeedMultiplier = 1.75,
	DistanceSlackStuds = 4,
	HorizontalVelocityMultiplier = 1.75,
	HorizontalVelocitySlackStudsPerSecond = 4,
	AirborneHorizontalMinimumSeconds = 1.25,
	AirborneHorizontalSpeedMultiplier = 1.35,
	AirborneHorizontalSlackStudsPerSecond = 3,
	AirborneHorizontalHardSpeedStudsPerSecond = 120,
	AirborneHorizontalHardExcessRatio = 3,
	HorizontalBudgetMultiplier = 1.75,
	HorizontalBudgetSlackStudsPerSecond = 4,
	HorizontalBudgetCapacityStuds = 4,
	HorizontalBudgetEpsilonStuds = 0.05,
	MinimumEffectiveWalkSpeed = 1,
	MaximumEffectiveWalkSpeed = 60,
	MaximumRootLinearVelocity = 350,
	MaximumRootAngularVelocity = 100,
	MaximumActionPoseAgeSeconds = 0.5,
	MaximumActionHeadDistanceStuds = 6,
	MaximumActionHeadHorizontalOffsetStuds = 2.5,
	ActionOrder = {
		"FIRE_WEAPON",
		"RELOAD_WEAPON",
		"THROW_TACTICAL",
		"SPOT",
		"VEHICLE_ENTER",
		"REVIVE_BEGIN",
	},
	VehicleTypeOrder = { "Tank", "Jet" },
	RequiredConsecutiveSamples = 3,
	MixedChannelObservationWindowSeconds = 1.25,
	MixedChannelRequiredSamples = 4,
	MixedChannelMaskHorizontal = 1,
	MixedChannelMaskVertical = 2,
	MixedChannelMaskBoth = 3,
	IntermittentObservationWindowSeconds = 1.25,
	IntermittentRequiredSuspiciousSamples = 3,
	IncidentScore = 6,
	RecoveryScore = 1,
	MaximumScore = 12,
	ScoreRecoveryPerSample = 1,
	HardDistanceStuds = 60,
	HardExcessRatio = 4,
	MaximumUpwardSpeed = 90,
	VerticalSlackStuds = 5,
	HardVerticalRiseStuds = 40,
	HardVerticalExcessRatio = 2,
	DownwardGravityStudsPerSecondSquared = 196.2,
	DownwardDistanceSlackStuds = 6,
	DownwardVelocitySlackStudsPerSecond = 24,
	HardDownwardDistanceStuds = 60,
	HardDownwardExcessRatio = 4,
	TraversalModeOrder = { "NONE", "CLIMBING", "SWIMMING" },
	TraversalClimbProbeRadiusStuds = 6,
	TraversalClimbMaximumSurfaceDistanceStuds = 2.5,
	TraversalProbeMaxParts = 32,
	TraversalWaterProbeHalfExtentStuds = 4,
	TraversalWaterVoxelResolution = 4,
	TraversalMinimumWaterOccupancy = 0.05,
	TraversalClimbableAttribute = "MovementIntegrityClimbable",
	HoverMinimumAirborneSeconds = 1.5,
	HoverMaximumVerticalSpeed = 4,
	HoverExcessRatio = 2,
	WallMinimumDistanceStuds = 1.25,
	WallAccumulationWindowSeconds = 4,
	WallAccumulationMinimumDirectionDot = 0.95,
	WallMaximumDistanceStuds = 32,
	WallBurstMaximumDistanceStuds = 60,
	AirborneWallMinimumDistanceStuds = 6,
	AirborneWallMaximumVerticalDeltaStuds = 8,
	WallMaximumVerticalDeltaStuds = 3.5,
	WallProbeOffsets = { -1.5, 0, 1.5 },
	WallRequiredProbeCount = 2,
	WallEndpointMarginStuds = 1.25,
	WallMinimumThicknessStuds = 0.4,
	WallMaximumNormalY = 0.3,
	WallMaximumForwardDot = -0.5,
	WallMinimumReverseDot = 0.5,
	WallMaximumOpposingNormalDot = -0.5,
	WallRequiredObservations = 2,
	WallObservationWindowSeconds = 1.5,
	CorrectionQuarantineSeconds = 1,
	CorrectionQuarantineRadiusStuds = 12,
	MaximumCorrectionAnchorAgeSeconds = 2,
	AuthorizedRelocationSeconds = 2,
	AuthorizedRelocationRadiusStuds = 8,
	MaximumAuthorizedRelocationRadiusStuds = 32,
	CorrectionWindowSeconds = 30,
	EscalatedCorrectionCount = 3,
	HardLockCorrectionCount = 5,
	HardCorrectionWindowSeconds = 30,
	MaximumCorrectionsPerWindow = 12,
	GraceReasonOrder = {
		"CHARACTER",
		"ROUND_TRANSITION",
		"SQUAD_DEPLOY",
		"VEHICLE_ENTER",
		"VEHICLE_EXIT",
		"REVIVE",
		"STUDIO_TEST",
	},
}

local graceReasonById = {}
for _, reasonId in MovementIntegritySpec.GraceReasonOrder do
	graceReasonById[reasonId] = true
end

local correctionLifecycleEventById = {}
for _, eventId in MovementIntegritySpec.CorrectionLifecycleEventOrder do
	correctionLifecycleEventById[eventId] = true
end

local actionById = {}
for _, actionId in MovementIntegritySpec.ActionOrder do
	actionById[actionId] = true
end

local vehicleTypeById = {}
for _, vehicleType in MovementIntegritySpec.VehicleTypeOrder do
	vehicleTypeById[vehicleType] = true
end

local traversalModeById = {}
for _, modeId in MovementIntegritySpec.TraversalModeOrder do
	traversalModeById[modeId] = true
end

function MovementIntegritySpec.IsFiniteNumber(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function rootPhysicsResult(
	code: string,
	valid: boolean,
	repairAnchored: boolean,
	linearSpeed: number,
	angularSpeed: number
): RootPhysicsResult
	return {
		Code = code,
		Valid = valid,
		Hard = not valid,
		RepairAnchored = repairAnchored,
		LinearSpeed = linearSpeed,
		AngularSpeed = angularSpeed,
	}
end

function MovementIntegritySpec.ResolveRootPhysicsState(
	anchored: unknown,
	linearSpeed: unknown,
	angularSpeed: unknown
): RootPhysicsResult
	if type(anchored) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(linearSpeed)
		or not MovementIntegritySpec.IsFiniteNumber(angularSpeed)
	then
		return rootPhysicsResult("ROOT_PHYSICS_INVALID", false, false, 0, 0)
	end
	local linear = linearSpeed :: number
	local angular = angularSpeed :: number
	if linear < 0 or angular < 0 then
		return rootPhysicsResult("ROOT_PHYSICS_INVALID", false, false, 0, 0)
	end
	if anchored then
		return rootPhysicsResult("ROOT_ANCHORED", false, true, linear, angular)
	end
	if linear > MovementIntegritySpec.MaximumRootLinearVelocity then
		return rootPhysicsResult("ROOT_LINEAR_LIMIT", false, false, linear, angular)
	end
	if angular > MovementIntegritySpec.MaximumRootAngularVelocity then
		return rootPhysicsResult("ROOT_ANGULAR_LIMIT", false, false, linear, angular)
	end
	return rootPhysicsResult("ROOT_OK", true, false, linear, angular)
end

function MovementIntegritySpec.IsGraceReason(reasonId: unknown): boolean
	return type(reasonId) == "string" and graceReasonById[reasonId] == true
end

function MovementIntegritySpec.IsCorrectionLifecycleEvent(eventId: unknown): boolean
	return type(eventId) == "string" and correctionLifecycleEventById[eventId] == true
end

function MovementIntegritySpec.IsActionId(actionId: unknown): boolean
	return type(actionId) == "string" and actionById[actionId] == true
end

function MovementIntegritySpec.IsManagedVehicleSeatIdentity(
	seatVehicleId: unknown,
	seatVehicleType: unknown,
	modelVehicleId: unknown,
	modelVehicleType: unknown,
	runtimeDescendant: unknown
): boolean
	if type(seatVehicleId) ~= "string"
		or type(seatVehicleType) ~= "string"
		or type(modelVehicleId) ~= "string"
		or type(modelVehicleType) ~= "string"
		or type(runtimeDescendant) ~= "boolean"
	then
		return false
	end
	return runtimeDescendant == true
		and seatVehicleId ~= ""
		and seatVehicleId == modelVehicleId
		and seatVehicleType == modelVehicleType
		and vehicleTypeById[seatVehicleType] == true
end

function MovementIntegritySpec.ResolveVehicleExitPolicy(
	entryAuthorized: unknown,
	seatIdentityValid: unknown,
	hasExitTarget: unknown,
	hasFreshAnchor: unknown,
	serverTransitionActive: unknown
): string
	if type(entryAuthorized) ~= "boolean"
		or type(seatIdentityValid) ~= "boolean"
		or type(hasExitTarget) ~= "boolean"
		or type(hasFreshAnchor) ~= "boolean"
		or type(serverTransitionActive) ~= "boolean"
	then
		return "INVALID"
	end
	if entryAuthorized and seatIdentityValid and hasExitTarget then
		return "AUTHORIZE_RELOCATION"
	end
	if serverTransitionActive then
		return "PRESERVE_SERVER_TRANSITION"
	end
	if hasFreshAnchor then
		return "CORRECT_UNAUTHORIZED"
	end
	return "HARD_LOCK_UNAUTHORIZED"
end

function MovementIntegritySpec.ResolveNetworkOwnershipLease(
	quarantineActive: unknown,
	burstLocked: unknown,
	enforcementHardLocked: unknown
): NetworkOwnershipLeaseResult
	if type(quarantineActive) ~= "boolean"
		or type(burstLocked) ~= "boolean"
		or type(enforcementHardLocked) ~= "boolean"
	then
		return {
			Code = "INVALID",
			Valid = false,
			Mode = "AUTO",
			ForceServer = false,
		}
	end
	if burstLocked == true then
		return {
			Code = "BURST_LOCK",
			Valid = true,
			Mode = "SERVER",
			ForceServer = true,
		}
	end
	if enforcementHardLocked == true then
		return {
			Code = "ENFORCEMENT_HARD_LOCK",
			Valid = true,
			Mode = "SERVER",
			ForceServer = true,
		}
	end
	if quarantineActive == true then
		return {
			Code = "CORRECTION_QUARANTINE",
			Valid = true,
			Mode = "SERVER",
			ForceServer = true,
		}
	end
	return {
		Code = "CLEAR",
		Valid = true,
		Mode = "AUTO",
		ForceServer = false,
	}
end

function MovementIntegritySpec.IsTraversalMode(modeId: unknown): boolean
	return type(modeId) == "string" and traversalModeById[modeId] == true
end

function MovementIntegritySpec.IsClimbEnvironmentCandidate(
	canQuery: unknown,
	isTruss: unknown,
	hasClimbableAttribute: unknown,
	surfaceDistance: unknown
): boolean
	if type(canQuery) ~= "boolean"
		or type(isTruss) ~= "boolean"
		or type(hasClimbableAttribute) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(surfaceDistance)
	then
		return false
	end
	local distance = surfaceDistance :: number
	return canQuery == true
		and (isTruss == true or hasClimbableAttribute == true)
		and distance >= 0
		and distance <= MovementIntegritySpec.TraversalClimbMaximumSurfaceDistanceStuds
end

function MovementIntegritySpec.ResolveTraversalExemption(
	modeId: unknown,
	environmentCorroborated: unknown
): TraversalExemptionResult
	if not MovementIntegritySpec.IsTraversalMode(modeId)
		or type(environmentCorroborated) ~= "boolean"
	then
		return {
			Code = "INVALID",
			Mode = "NONE",
			Candidate = false,
			EnvironmentCorroborated = false,
			Exempt = false,
		}
	end

	local mode = modeId :: string
	if mode == "NONE" then
		return {
			Code = "NONE",
			Mode = mode,
			Candidate = false,
			EnvironmentCorroborated = false,
			Exempt = false,
		}
	end
	local corroborated = environmentCorroborated :: boolean
	return {
		Code = mode .. (if corroborated then "_CORROBORATED" else "_UNCORROBORATED"),
		Mode = mode,
		Candidate = true,
		EnvironmentCorroborated = corroborated,
		Exempt = corroborated,
	}
end

local function emptySample(code: string): SampleResult
	return {
		Code = code,
		Eligible = false,
		Suspicious = false,
		Hard = false,
		HorizontalDistance = 0,
		DeltaTime = 0,
		ObservedSpeed = 0,
		AllowedDistance = 0,
		AllowedSpeed = 0,
		ExcessRatio = 0,
	}
end

local function emptyVerticalSample(code: string): VerticalSampleResult
	return {
		Code = code,
		Eligible = false,
		Suspicious = false,
		Hard = false,
		VerticalDelta = 0,
		DeltaTime = 0,
		ObservedVerticalSpeed = 0,
		VerticalVelocity = 0,
		AllowedRise = 0,
		AllowedSpeed = 0,
		AirborneSeconds = 0,
		ExcessRatio = 0,
	}
end

local function emptyHorizontalVelocitySample(code: string): HorizontalVelocitySampleResult
	return {
		Code = code,
		Eligible = false,
		Suspicious = false,
		Hard = false,
		ObservedSpeed = 0,
		AllowedSpeed = 0,
		ExcessRatio = 0,
	}
end

local function emptyHorizontalBudgetSample(
	code: string,
	balance: unknown
): HorizontalBudgetSampleResult
	local safeBalance = MovementIntegritySpec.HorizontalBudgetCapacityStuds
	if MovementIntegritySpec.IsFiniteNumber(balance) then
		safeBalance = math.clamp(
			balance :: number,
			0,
			MovementIntegritySpec.HorizontalBudgetCapacityStuds
		)
	end
	return {
		Code = code,
		Eligible = false,
		Suspicious = false,
		Hard = false,
		HorizontalDistance = 0,
		DeltaTime = 0,
		ObservedSpeed = 0,
		AllowedSpeed = 0,
		RefillDistance = 0,
		AvailableDistance = 0,
		BalanceBefore = safeBalance,
		BalanceAfter = safeBalance,
		Deficit = 0,
		ExcessRatio = 0,
	}
end

local function wallEligibility(
	code: string,
	eligible: boolean,
	traceRequested: boolean,
	horizontalDistance: number?,
	verticalDelta: number?,
	deltaTime: number?
): WallEligibilityResult
	return {
		Code = code,
		Eligible = eligible,
		TraceRequested = traceRequested,
		HorizontalDistance = horizontalDistance or 0,
		VerticalDelta = verticalDelta or 0,
		DeltaTime = deltaTime or 0,
	}
end

local function wallSampleFromEligibility(
	eligibility: WallEligibilityResult,
	code: string,
	confirmedProbeCount: number?,
	hitDistance: number?,
	remainingDistance: number?,
	thickness: number?,
	normalY: number?,
	forwardDot: number?,
	reverseDot: number?,
	opposingNormalDot: number?,
	suspicious: boolean?,
	hard: boolean?
): WallSampleResult
	return {
		Code = code,
		Eligible = eligibility.Eligible,
		TraceRequested = eligibility.TraceRequested,
		Suspicious = suspicious == true,
		Hard = hard == true,
		HorizontalDistance = eligibility.HorizontalDistance,
		VerticalDelta = eligibility.VerticalDelta,
		DeltaTime = eligibility.DeltaTime,
		ConfirmedProbeCount = confirmedProbeCount or 0,
		RequiredProbeCount = MovementIntegritySpec.WallRequiredProbeCount,
		HitDistance = hitDistance or 0,
		RemainingDistance = remainingDistance or 0,
		Thickness = thickness or 0,
		NormalY = normalY or 0,
		ForwardDot = forwardDot or 0,
		ReverseDot = reverseDot or 0,
		OpposingNormalDot = opposingNormalDot or 0,
		ExcessRatio = if suspicious == true then 2 else 0,
	}
end

function MovementIntegritySpec.ResolveSample(
	horizontalDistance: unknown,
	deltaTime: unknown,
	effectiveWalkSpeed: unknown,
	graceRemaining: unknown
): SampleResult
	if not MovementIntegritySpec.IsFiniteNumber(horizontalDistance)
		or not MovementIntegritySpec.IsFiniteNumber(deltaTime)
		or not MovementIntegritySpec.IsFiniteNumber(effectiveWalkSpeed)
		or not MovementIntegritySpec.IsFiniteNumber(graceRemaining)
	then
		return emptySample("INVALID")
	end

	local distance = horizontalDistance :: number
	local elapsed = deltaTime :: number
	local speed = effectiveWalkSpeed :: number
	local grace = graceRemaining :: number
	if distance < 0
		or elapsed <= 0
		or speed < MovementIntegritySpec.MinimumEffectiveWalkSpeed
		or speed > MovementIntegritySpec.MaximumEffectiveWalkSpeed
		or grace < 0
	then
		return emptySample("INVALID")
	end
	if grace > 0 then
		return emptySample("GRACE")
	end
	if elapsed > MovementIntegritySpec.MaximumSampleGapSeconds then
		return emptySample("RESET_GAP")
	end

	local allowedDistance = speed * MovementIntegritySpec.HorizontalSpeedMultiplier * elapsed
		+ MovementIntegritySpec.DistanceSlackStuds
	local observedSpeed = distance / elapsed
	local allowedSpeed = allowedDistance / elapsed
	local excessRatio = if allowedDistance > 0 then distance / allowedDistance else math.huge
	local suspicious = excessRatio > 1
	local hard = suspicious
		and distance >= MovementIntegritySpec.HardDistanceStuds
		and excessRatio >= MovementIntegritySpec.HardExcessRatio
	return {
		Code = if hard then "HARD_SPEED" else if suspicious then "SPEED" else "OK",
		Eligible = true,
		Suspicious = suspicious,
		Hard = hard,
		HorizontalDistance = distance,
		DeltaTime = elapsed,
		ObservedSpeed = observedSpeed,
		AllowedDistance = allowedDistance,
		AllowedSpeed = allowedSpeed,
		ExcessRatio = excessRatio,
	}
end

function MovementIntegritySpec.ResolveHorizontalVelocitySample(
	horizontalVelocity: unknown,
	effectiveWalkSpeed: unknown,
	graceRemaining: unknown
): HorizontalVelocitySampleResult
	if not MovementIntegritySpec.IsFiniteNumber(horizontalVelocity)
		or not MovementIntegritySpec.IsFiniteNumber(effectiveWalkSpeed)
		or not MovementIntegritySpec.IsFiniteNumber(graceRemaining)
	then
		return emptyHorizontalVelocitySample("INVALID")
	end

	local observedSpeed = horizontalVelocity :: number
	local walkSpeed = effectiveWalkSpeed :: number
	local grace = graceRemaining :: number
	if observedSpeed < 0
		or observedSpeed > MovementIntegritySpec.MaximumRootLinearVelocity
		or walkSpeed < MovementIntegritySpec.MinimumEffectiveWalkSpeed
		or walkSpeed > MovementIntegritySpec.MaximumEffectiveWalkSpeed
		or grace < 0
	then
		return emptyHorizontalVelocitySample("INVALID")
	end
	if grace > 0 then
		return emptyHorizontalVelocitySample("GRACE")
	end

	local allowedSpeed = walkSpeed * MovementIntegritySpec.HorizontalVelocityMultiplier
		+ MovementIntegritySpec.HorizontalVelocitySlackStudsPerSecond
	local excessRatio = if allowedSpeed > 0 then observedSpeed / allowedSpeed else math.huge
	local suspicious = excessRatio > 1
	return {
		Code = if suspicious then "HORIZONTAL_VELOCITY" else "OK",
		Eligible = true,
		Suspicious = suspicious,
		Hard = false,
		ObservedSpeed = observedSpeed,
		AllowedSpeed = allowedSpeed,
		ExcessRatio = excessRatio,
	}
end

function MovementIntegritySpec.ResolveAirborneHorizontalSample(
	horizontalVelocity: unknown,
	effectiveWalkSpeed: unknown,
	airborneSeconds: unknown,
	grounded: unknown,
	exempt: unknown,
	graceRemaining: unknown
): HorizontalVelocitySampleResult
	if not MovementIntegritySpec.IsFiniteNumber(horizontalVelocity)
		or not MovementIntegritySpec.IsFiniteNumber(effectiveWalkSpeed)
		or not MovementIntegritySpec.IsFiniteNumber(airborneSeconds)
		or type(grounded) ~= "boolean"
		or type(exempt) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(graceRemaining)
	then
		return emptyHorizontalVelocitySample("INVALID")
	end

	local observedSpeed = horizontalVelocity :: number
	local walkSpeed = effectiveWalkSpeed :: number
	local airborne = airborneSeconds :: number
	local isGrounded = grounded :: boolean
	local isExempt = exempt :: boolean
	local grace = graceRemaining :: number
	if observedSpeed < 0
		or observedSpeed > MovementIntegritySpec.MaximumRootLinearVelocity
		or walkSpeed < MovementIntegritySpec.MinimumEffectiveWalkSpeed
		or walkSpeed > MovementIntegritySpec.MaximumEffectiveWalkSpeed
		or airborne < 0
		or grace < 0
	then
		return emptyHorizontalVelocitySample("INVALID")
	end
	if grace > 0 then
		return emptyHorizontalVelocitySample("GRACE")
	end

	local allowedSpeed = walkSpeed * MovementIntegritySpec.AirborneHorizontalSpeedMultiplier
		+ MovementIntegritySpec.AirborneHorizontalSlackStudsPerSecond
	local excessRatio = if allowedSpeed > 0 then observedSpeed / allowedSpeed else math.huge
	if isGrounded then
		return {
			Code = "GROUNDED",
			Eligible = true,
			Suspicious = false,
			Hard = false,
			ObservedSpeed = observedSpeed,
			AllowedSpeed = allowedSpeed,
			ExcessRatio = excessRatio,
		}
	end
	if isExempt then
		return {
			Code = "EXEMPT",
			Eligible = true,
			Suspicious = false,
			Hard = false,
			ObservedSpeed = observedSpeed,
			AllowedSpeed = allowedSpeed,
			ExcessRatio = excessRatio,
		}
	end
	if airborne < MovementIntegritySpec.AirborneHorizontalMinimumSeconds then
		return {
			Code = "AIRBORNE_WARMUP",
			Eligible = true,
			Suspicious = false,
			Hard = false,
			ObservedSpeed = observedSpeed,
			AllowedSpeed = allowedSpeed,
			ExcessRatio = excessRatio,
		}
	end

	local suspicious = excessRatio > 1
	local hard = suspicious
		and observedSpeed >= MovementIntegritySpec.AirborneHorizontalHardSpeedStudsPerSecond
		and excessRatio >= MovementIntegritySpec.AirborneHorizontalHardExcessRatio
	return {
		Code = if hard
			then "HARD_AIRBORNE_HORIZONTAL"
			else if suspicious then "AIRBORNE_HORIZONTAL" else "OK",
		Eligible = true,
		Suspicious = suspicious,
		Hard = hard,
		ObservedSpeed = observedSpeed,
		AllowedSpeed = allowedSpeed,
		ExcessRatio = excessRatio,
	}
end

function MovementIntegritySpec.ResolveHorizontalBudgetSample(
	previousBalance: unknown,
	horizontalDistance: unknown,
	deltaTime: unknown,
	effectiveWalkSpeed: unknown,
	graceRemaining: unknown
): HorizontalBudgetSampleResult
	if not MovementIntegritySpec.IsFiniteNumber(previousBalance)
		or not MovementIntegritySpec.IsFiniteNumber(horizontalDistance)
		or not MovementIntegritySpec.IsFiniteNumber(deltaTime)
		or not MovementIntegritySpec.IsFiniteNumber(effectiveWalkSpeed)
		or not MovementIntegritySpec.IsFiniteNumber(graceRemaining)
	then
		return emptyHorizontalBudgetSample("INVALID", previousBalance)
	end

	local balance = previousBalance :: number
	local distance = horizontalDistance :: number
	local elapsed = deltaTime :: number
	local speed = effectiveWalkSpeed :: number
	local grace = graceRemaining :: number
	if balance < 0
		or balance > MovementIntegritySpec.HorizontalBudgetCapacityStuds
		or distance < 0
		or elapsed <= 0
		or speed < MovementIntegritySpec.MinimumEffectiveWalkSpeed
		or speed > MovementIntegritySpec.MaximumEffectiveWalkSpeed
		or grace < 0
	then
		return emptyHorizontalBudgetSample("INVALID", balance)
	end
	if grace > 0 then
		return emptyHorizontalBudgetSample("GRACE", balance)
	end
	if elapsed > MovementIntegritySpec.MaximumSampleGapSeconds then
		return emptyHorizontalBudgetSample("RESET_GAP", balance)
	end

	local refillSpeed = speed * MovementIntegritySpec.HorizontalBudgetMultiplier
		+ MovementIntegritySpec.HorizontalBudgetSlackStudsPerSecond
	local refillDistance = refillSpeed * elapsed
	local availableDistance = balance + refillDistance
	local deficit = math.max(0, distance - availableDistance)
	local suspicious = deficit > MovementIntegritySpec.HorizontalBudgetEpsilonStuds
	local balanceAfter = math.clamp(
		availableDistance - distance,
		0,
		MovementIntegritySpec.HorizontalBudgetCapacityStuds
	)
	local excessRatio = if availableDistance > 0
		then distance / availableDistance
		else if distance > 0 then math.huge else 0
	return {
		Code = if suspicious then "HORIZONTAL_BUDGET" else "OK",
		Eligible = true,
		Suspicious = suspicious,
		Hard = false,
		HorizontalDistance = distance,
		DeltaTime = elapsed,
		ObservedSpeed = distance / elapsed,
		AllowedSpeed = availableDistance / elapsed,
		RefillDistance = refillDistance,
		AvailableDistance = availableDistance,
		BalanceBefore = balance,
		BalanceAfter = balanceAfter,
		Deficit = deficit,
		ExcessRatio = excessRatio,
	}
end

function MovementIntegritySpec.ResolveVerticalSample(
	verticalDelta: unknown,
	deltaTime: unknown,
	verticalVelocity: unknown,
	airborneSeconds: unknown,
	grounded: unknown,
	exempt: unknown,
	graceRemaining: unknown
): VerticalSampleResult
	if not MovementIntegritySpec.IsFiniteNumber(verticalDelta)
		or not MovementIntegritySpec.IsFiniteNumber(deltaTime)
		or not MovementIntegritySpec.IsFiniteNumber(verticalVelocity)
		or not MovementIntegritySpec.IsFiniteNumber(airborneSeconds)
		or type(grounded) ~= "boolean"
		or type(exempt) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(graceRemaining)
	then
		return emptyVerticalSample("INVALID")
	end

	local rise = verticalDelta :: number
	local elapsed = deltaTime :: number
	local velocity = verticalVelocity :: number
	local airborne = airborneSeconds :: number
	local isGrounded = grounded :: boolean
	local isExempt = exempt :: boolean
	local grace = graceRemaining :: number
	if elapsed <= 0 or airborne < 0 or grace < 0 then
		return emptyVerticalSample("INVALID")
	end
	if grace > 0 then
		return emptyVerticalSample("GRACE")
	end
	if elapsed > MovementIntegritySpec.MaximumSampleGapSeconds then
		return emptyVerticalSample("RESET_GAP")
	end
	local observedSpeed = rise / elapsed
	local allowedRise = MovementIntegritySpec.MaximumUpwardSpeed * elapsed
		+ MovementIntegritySpec.VerticalSlackStuds
	local allowedSpeed = allowedRise / elapsed
	local upwardExcessRatio = if rise > 0 and allowedRise > 0 then rise / allowedRise else 0
	local hard = rise >= MovementIntegritySpec.HardVerticalRiseStuds
		and upwardExcessRatio >= MovementIntegritySpec.HardVerticalExcessRatio
	if isExempt and not hard then
		return emptyVerticalSample("EXEMPT")
	end
	local rising = not isGrounded and rise > allowedRise
	local hovering = not isGrounded
		and airborne >= MovementIntegritySpec.HoverMinimumAirborneSeconds
		and math.abs(observedSpeed) <= MovementIntegritySpec.HoverMaximumVerticalSpeed
		and math.abs(velocity) <= MovementIntegritySpec.HoverMaximumVerticalSpeed
	local suspicious = hard or rising or hovering
	local code = if hard
		then "HARD_VERTICAL_RISE"
		else if isGrounded
		then "GROUNDED"
		else if rising
		then "VERTICAL_RISE"
		else if hovering
		then "HOVER"
		else "AIRBORNE"
	local excessRatio = if hard or rising
		then math.max(1, upwardExcessRatio)
		else if hovering
		then MovementIntegritySpec.HoverExcessRatio
		else 0
	return {
		Code = code,
		Eligible = true,
		Suspicious = suspicious,
		Hard = hard,
		VerticalDelta = rise,
		DeltaTime = elapsed,
		ObservedVerticalSpeed = observedSpeed,
		VerticalVelocity = velocity,
		AllowedRise = allowedRise,
		AllowedSpeed = allowedSpeed,
		AirborneSeconds = airborne,
		ExcessRatio = excessRatio,
	}
end

function MovementIntegritySpec.ResolveDownwardSample(
	verticalDelta: unknown,
	deltaTime: unknown,
	previousVerticalVelocity: unknown,
	currentVerticalVelocity: unknown,
	previousGrounded: unknown,
	grounded: unknown,
	exempt: unknown,
	graceRemaining: unknown
): VerticalSampleResult
	if not MovementIntegritySpec.IsFiniteNumber(verticalDelta)
		or not MovementIntegritySpec.IsFiniteNumber(deltaTime)
		or not MovementIntegritySpec.IsFiniteNumber(previousVerticalVelocity)
		or not MovementIntegritySpec.IsFiniteNumber(currentVerticalVelocity)
		or type(previousGrounded) ~= "boolean"
		or type(grounded) ~= "boolean"
		or type(exempt) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(graceRemaining)
	then
		return emptyVerticalSample("INVALID")
	end

	local rise = verticalDelta :: number
	local elapsed = deltaTime :: number
	local previousVelocity = previousVerticalVelocity :: number
	local currentVelocity = currentVerticalVelocity :: number
	local wasGrounded = previousGrounded :: boolean
	local isGrounded = grounded :: boolean
	local isExempt = exempt :: boolean
	local grace = graceRemaining :: number
	if elapsed <= 0 or grace < 0 then
		return emptyVerticalSample("INVALID")
	end
	if grace > 0 then
		return emptyVerticalSample("GRACE")
	end
	if elapsed > MovementIntegritySpec.MaximumSampleGapSeconds then
		return emptyVerticalSample("RESET_GAP")
	end

	local downwardDistance = math.max(0, -rise)
	local previousDownwardSpeed = if wasGrounded then 0 else math.max(0, -previousVelocity)
	local currentDownwardSpeed = math.max(0, -currentVelocity)
	local allowedDistance = previousDownwardSpeed * elapsed
		+ 0.5 * MovementIntegritySpec.DownwardGravityStudsPerSecondSquared * elapsed * elapsed
		+ MovementIntegritySpec.DownwardDistanceSlackStuds
	local allowedSpeed = previousDownwardSpeed
		+ MovementIntegritySpec.DownwardGravityStudsPerSecondSquared * elapsed
		+ MovementIntegritySpec.DownwardVelocitySlackStudsPerSecond
	local distanceRatio = if allowedDistance > 0 then downwardDistance / allowedDistance else 0
	local distanceSuspicious = downwardDistance > allowedDistance
	local velocitySuspicious = if isGrounded
		then currentDownwardSpeed > MovementIntegritySpec.DownwardVelocitySlackStudsPerSecond
		else currentDownwardSpeed > allowedSpeed
	local hard = distanceSuspicious
		and downwardDistance >= MovementIntegritySpec.HardDownwardDistanceStuds
		and distanceRatio >= MovementIntegritySpec.HardDownwardExcessRatio
	local suspicious = distanceSuspicious or velocitySuspicious
	if isExempt and not hard then
		return emptyVerticalSample("EXEMPT")
	end
	return {
		Code = if hard
			then "HARD_DOWNWARD_TELEPORT"
			else if distanceSuspicious
			then "DOWNWARD_DISTANCE"
			else if velocitySuspicious
			then "DOWNWARD_VELOCITY"
			else "OK",
		Eligible = true,
		Suspicious = suspicious,
		Hard = hard,
		VerticalDelta = rise,
		DeltaTime = elapsed,
		ObservedVerticalSpeed = rise / elapsed,
		VerticalVelocity = currentVelocity,
		AllowedRise = allowedDistance,
		AllowedSpeed = allowedSpeed,
		AirborneSeconds = 0,
		ExcessRatio = if suspicious then math.max(distanceRatio, currentDownwardSpeed / math.max(allowedSpeed, 1)) else 0,
	}
end

function MovementIntegritySpec.ResolveWallEligibility(
	horizontalDistance: unknown,
	verticalDelta: unknown,
	deltaTime: unknown,
	previousGrounded: unknown,
	grounded: unknown,
	exempt: unknown,
	graceRemaining: unknown,
	horizontalSuspicious: unknown
): WallEligibilityResult
	if not MovementIntegritySpec.IsFiniteNumber(horizontalDistance)
		or not MovementIntegritySpec.IsFiniteNumber(verticalDelta)
		or not MovementIntegritySpec.IsFiniteNumber(deltaTime)
		or type(previousGrounded) ~= "boolean"
		or type(grounded) ~= "boolean"
		or type(exempt) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(graceRemaining)
		or type(horizontalSuspicious) ~= "boolean"
	then
		return wallEligibility("INVALID", false, false)
	end

	local distance = horizontalDistance :: number
	local vertical = verticalDelta :: number
	local elapsed = deltaTime :: number
	local grace = graceRemaining :: number
	if distance < 0 or elapsed <= 0 or grace < 0 then
		return wallEligibility("INVALID", false, false)
	end
	if grace > 0 then
		return wallEligibility("GRACE", false, false, distance, vertical, elapsed)
	end
	if elapsed > MovementIntegritySpec.MaximumSampleGapSeconds then
		return wallEligibility("RESET_GAP", false, false, distance, vertical, elapsed)
	end
	if exempt == true then
		return wallEligibility("EXEMPT", false, false, distance, vertical, elapsed)
	end
	if previousGrounded ~= true or grounded ~= true then
		if horizontalSuspicious ~= true then
			return wallEligibility("AIRBORNE", false, false, distance, vertical, elapsed)
		end
		if distance < MovementIntegritySpec.AirborneWallMinimumDistanceStuds then
			return wallEligibility("AIRBORNE_DISTANCE", false, false, distance, vertical, elapsed)
		end
		if distance > MovementIntegritySpec.WallBurstMaximumDistanceStuds then
			return wallEligibility("HORIZONTAL_ANOMALY", false, false, distance, vertical, elapsed)
		end
		if math.abs(vertical) > MovementIntegritySpec.AirborneWallMaximumVerticalDeltaStuds then
			return wallEligibility("AIRBORNE_VERTICAL_CHANGE", false, false, distance, vertical, elapsed)
		end
		return wallEligibility("AIRBORNE_WALL_TRACE_BURST", true, true, distance, vertical, elapsed)
	end
	if math.abs(vertical) > MovementIntegritySpec.WallMaximumVerticalDeltaStuds then
		return wallEligibility("VERTICAL_CHANGE", false, false, distance, vertical, elapsed)
	end
	if horizontalSuspicious == true then
		if distance <= MovementIntegritySpec.WallBurstMaximumDistanceStuds then
			return wallEligibility("WALL_TRACE_BURST", true, true, distance, vertical, elapsed)
		end
		return wallEligibility("HORIZONTAL_ANOMALY", false, false, distance, vertical, elapsed)
	end
	if distance > MovementIntegritySpec.WallMaximumDistanceStuds then
		return wallEligibility("WALL_DISTANCE", false, false, distance, vertical, elapsed)
	end
	if distance < MovementIntegritySpec.WallMinimumDistanceStuds then
		return wallEligibility("WALL_IDLE", true, false, distance, vertical, elapsed)
	end
	return wallEligibility("WALL_TRACE", true, true, distance, vertical, elapsed)
end

function MovementIntegritySpec.ResolveAccumulatedWallEligibility(
	horizontalDistance: unknown,
	verticalDelta: unknown,
	accumulationSeconds: unknown,
	previousGrounded: unknown,
	grounded: unknown,
	exempt: unknown,
	graceRemaining: unknown,
	horizontalSuspicious: unknown,
	directionDot: unknown
): WallEligibilityResult
	if not MovementIntegritySpec.IsFiniteNumber(horizontalDistance)
		or not MovementIntegritySpec.IsFiniteNumber(verticalDelta)
		or not MovementIntegritySpec.IsFiniteNumber(accumulationSeconds)
		or type(previousGrounded) ~= "boolean"
		or type(grounded) ~= "boolean"
		or type(exempt) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(graceRemaining)
		or type(horizontalSuspicious) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(directionDot)
	then
		return wallEligibility("INVALID", false, false)
	end

	local distance = horizontalDistance :: number
	local vertical = verticalDelta :: number
	local elapsed = accumulationSeconds :: number
	local grace = graceRemaining :: number
	local coherence = directionDot :: number
	if distance < 0 or elapsed <= 0 or grace < 0 or coherence < -1 or coherence > 1 then
		return wallEligibility("INVALID", false, false)
	end
	if grace > 0 then
		return wallEligibility("GRACE", false, false, distance, vertical, elapsed)
	end
	if elapsed > MovementIntegritySpec.WallAccumulationWindowSeconds then
		return wallEligibility("RESET_WALL_WINDOW", false, false, distance, vertical, elapsed)
	end
	if exempt == true then
		return wallEligibility("EXEMPT", false, false, distance, vertical, elapsed)
	end
	if previousGrounded ~= true or grounded ~= true then
		return wallEligibility("AIRBORNE", false, false, distance, vertical, elapsed)
	end
	if math.abs(vertical) > MovementIntegritySpec.WallMaximumVerticalDeltaStuds then
		return wallEligibility("VERTICAL_CHANGE", false, false, distance, vertical, elapsed)
	end
	if horizontalSuspicious == true then
		return wallEligibility("HORIZONTAL_ANOMALY", false, false, distance, vertical, elapsed)
	end
	if coherence < MovementIntegritySpec.WallAccumulationMinimumDirectionDot then
		return wallEligibility("WALL_DIRECTION_CHANGE", false, false, distance, vertical, elapsed)
	end
	if distance > MovementIntegritySpec.WallMaximumDistanceStuds then
		return wallEligibility("WALL_DISTANCE", false, false, distance, vertical, elapsed)
	end
	if distance < MovementIntegritySpec.WallMinimumDistanceStuds then
		return wallEligibility("WALL_ACCUMULATING", true, false, distance, vertical, elapsed)
	end
	return wallEligibility("WALL_TRACE_ACCUMULATED", true, true, distance, vertical, elapsed)
end

function MovementIntegritySpec.ResolveWallSample(
	eligibility: WallEligibilityResult,
	confirmedProbeCount: unknown,
	sameObstacle: unknown,
	staticObstacle: unknown,
	hitDistance: unknown,
	remainingDistance: unknown,
	thickness: unknown,
	normalY: unknown,
	forwardDot: unknown,
	reverseDot: unknown,
	opposingNormalDot: unknown
): WallSampleResult
	if not eligibility.Eligible or not eligibility.TraceRequested then
		return wallSampleFromEligibility(eligibility, eligibility.Code)
	end
	if not MovementIntegritySpec.IsFiniteNumber(confirmedProbeCount)
		or type(sameObstacle) ~= "boolean"
		or type(staticObstacle) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(hitDistance)
		or not MovementIntegritySpec.IsFiniteNumber(remainingDistance)
		or not MovementIntegritySpec.IsFiniteNumber(thickness)
		or not MovementIntegritySpec.IsFiniteNumber(normalY)
		or not MovementIntegritySpec.IsFiniteNumber(forwardDot)
		or not MovementIntegritySpec.IsFiniteNumber(reverseDot)
		or not MovementIntegritySpec.IsFiniteNumber(opposingNormalDot)
	then
		return wallSampleFromEligibility(wallEligibility(
			"INVALID",
			false,
			false,
			eligibility.HorizontalDistance,
			eligibility.VerticalDelta,
			eligibility.DeltaTime
		), "INVALID")
	end

	local probeCount = confirmedProbeCount :: number
	local forwardDistance = hitDistance :: number
	local reverseDistance = remainingDistance :: number
	local wallThickness = thickness :: number
	local wallNormalY = normalY :: number
	local forwardFacing = forwardDot :: number
	local reverseFacing = reverseDot :: number
	local normalsFacing = opposingNormalDot :: number
	if probeCount < 0
		or probeCount > #MovementIntegritySpec.WallProbeOffsets
		or probeCount ~= math.floor(probeCount)
		or forwardDistance < 0
		or reverseDistance < 0
		or wallThickness < 0
	then
		return wallSampleFromEligibility(wallEligibility(
			"INVALID",
			false,
			false,
			eligibility.HorizontalDistance,
			eligibility.VerticalDelta,
			eligibility.DeltaTime
		), "INVALID")
	end

	local confirmed = probeCount >= MovementIntegritySpec.WallRequiredProbeCount
		and sameObstacle == true
		and staticObstacle == true
		and forwardDistance >= MovementIntegritySpec.WallEndpointMarginStuds
		and reverseDistance >= MovementIntegritySpec.WallEndpointMarginStuds
		and wallThickness >= MovementIntegritySpec.WallMinimumThicknessStuds
		and math.abs(wallNormalY) <= MovementIntegritySpec.WallMaximumNormalY
		and forwardFacing <= MovementIntegritySpec.WallMaximumForwardDot
		and reverseFacing >= MovementIntegritySpec.WallMinimumReverseDot
		and normalsFacing <= MovementIntegritySpec.WallMaximumOpposingNormalDot
	return wallSampleFromEligibility(
		eligibility,
		if confirmed then "WALL_CROSSING" else "WALL_CLEAR",
		probeCount,
		forwardDistance,
		reverseDistance,
		wallThickness,
		wallNormalY,
		forwardFacing,
		reverseFacing,
		normalsFacing,
		confirmed,
		confirmed
			and (
				eligibility.Code == "WALL_TRACE_BURST"
				or eligibility.Code == "AIRBORNE_WALL_TRACE_BURST"
			)
	)
end

function MovementIntegritySpec.UpdateWallEvidence(
	previousEvidenceCount: unknown,
	previousObservedAt: unknown,
	previousIncident: unknown,
	now: unknown,
	sample: WallSampleResult,
	sameAsPreviousObstacle: unknown
): WallEvidenceResult
	if not MovementIntegritySpec.IsFiniteNumber(previousEvidenceCount)
		or not MovementIntegritySpec.IsFiniteNumber(previousObservedAt)
		or type(previousIncident) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(now)
		or type(sameAsPreviousObstacle) ~= "boolean"
	then
		return {
			EvidenceCount = 0,
			LastObservedAt = 0,
			InIncident = false,
			NewIncident = false,
			Recovered = previousIncident == true,
			Corroborated = false,
		}
	end

	local count = math.clamp(
		math.floor(previousEvidenceCount :: number),
		0,
		MovementIntegritySpec.WallRequiredObservations
	)
	local observedAt = math.max(0, previousObservedAt :: number)
	local currentTime = now :: number
	local wasIncident = previousIncident == true
	local recoveredByExpiry = false
	if currentTime < 0 or currentTime < observedAt or not sample.Eligible then
		return {
			EvidenceCount = 0,
			LastObservedAt = 0,
			InIncident = false,
			NewIncident = false,
			Recovered = wasIncident,
			Corroborated = false,
		}
	end
	if observedAt > 0 and currentTime - observedAt > MovementIntegritySpec.WallObservationWindowSeconds then
		count = 0
		observedAt = 0
		recoveredByExpiry = wasIncident
		wasIncident = false
	end
	if wasIncident then
		if sample.Suspicious and sameAsPreviousObstacle == true then
			return {
				EvidenceCount = MovementIntegritySpec.WallRequiredObservations,
				LastObservedAt = currentTime,
				InIncident = true,
				NewIncident = false,
				Recovered = false,
				Corroborated = true,
			}
		elseif sample.Suspicious then
			return {
				EvidenceCount = 1,
				LastObservedAt = currentTime,
				InIncident = false,
				NewIncident = false,
				Recovered = true,
				Corroborated = false,
			}
		end
		return {
			EvidenceCount = 0,
			LastObservedAt = 0,
			InIncident = false,
			NewIncident = false,
			Recovered = true,
			Corroborated = false,
		}
	end
	if sample.Suspicious then
		if count > 0 and sameAsPreviousObstacle ~= true then
			count = 0
		end
		local nextCount = math.min(MovementIntegritySpec.WallRequiredObservations, count + 1)
		local newIncident = nextCount >= MovementIntegritySpec.WallRequiredObservations
		return {
			EvidenceCount = nextCount,
			LastObservedAt = currentTime,
			InIncident = newIncident,
			NewIncident = newIncident,
			Recovered = recoveredByExpiry,
			Corroborated = newIncident and sameAsPreviousObstacle == true,
		}
	end
	return {
		EvidenceCount = count,
		LastObservedAt = observedAt,
		InIncident = false,
		NewIncident = false,
		Recovered = recoveredByExpiry,
		Corroborated = false,
	}
end

function MovementIntegritySpec.UpdateEvidence(
	previousConsecutive: unknown,
	previousScore: unknown,
	previousIncident: unknown,
	sample: EvidenceSample
): EvidenceResult
	local consecutive = if MovementIntegritySpec.IsFiniteNumber(previousConsecutive)
		then math.clamp(math.floor(previousConsecutive :: number), 0, MovementIntegritySpec.RequiredConsecutiveSamples)
		else 0
	local score = if MovementIntegritySpec.IsFiniteNumber(previousScore)
		then math.clamp(previousScore :: number, 0, MovementIntegritySpec.MaximumScore)
		else 0
	local wasIncident = previousIncident == true

	if not sample.Eligible then
		return {
			Consecutive = 0,
			Score = 0,
			InIncident = false,
			NewIncident = false,
			Recovered = wasIncident,
		}
	end

	local nextConsecutive = 0
	local nextScore = math.max(0, score - MovementIntegritySpec.ScoreRecoveryPerSample)
	if sample.Suspicious then
		nextConsecutive = math.min(MovementIntegritySpec.RequiredConsecutiveSamples, consecutive + 1)
		local increment = math.clamp(sample.ExcessRatio - 1, 1, 4)
		nextScore = math.min(MovementIntegritySpec.MaximumScore, score + increment)
	end
	local thresholdReached = sample.Hard
		or nextConsecutive >= MovementIntegritySpec.RequiredConsecutiveSamples
		or nextScore >= MovementIntegritySpec.IncidentScore
	local inIncident = thresholdReached or (wasIncident and nextScore > MovementIntegritySpec.RecoveryScore)
	return {
		Consecutive = nextConsecutive,
		Score = nextScore,
		InIncident = inIncident,
		NewIncident = inIncident and not wasIncident,
		Recovered = wasIncident and not inIncident,
	}
end

local function emptyMixedEvidence(
	code: string,
	eligible: boolean,
	recovered: boolean
): MixedEvidenceResult
	return {
		Code = code,
		Eligible = eligible,
		Consecutive = 0,
		ChannelMask = 0,
		WindowStartedAt = 0,
		InIncident = false,
		NewIncident = false,
		Recovered = recovered,
	}
end

function MovementIntegritySpec.ResolveMixedEvidence(
	previousConsecutive: unknown,
	previousChannelMask: unknown,
	previousWindowStartedAt: unknown,
	previousIncident: unknown,
	currentTime: unknown,
	horizontalSuspicious: unknown,
	verticalSuspicious: unknown
): MixedEvidenceResult
	if not MovementIntegritySpec.IsFiniteNumber(previousConsecutive)
		or not MovementIntegritySpec.IsFiniteNumber(previousChannelMask)
		or not MovementIntegritySpec.IsFiniteNumber(previousWindowStartedAt)
		or type(previousIncident) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(currentTime)
		or type(horizontalSuspicious) ~= "boolean"
		or type(verticalSuspicious) ~= "boolean"
	then
		return emptyMixedEvidence("INVALID", false, false)
	end

	local count = previousConsecutive :: number
	local channelMask = previousChannelMask :: number
	local windowStartedAt = previousWindowStartedAt :: number
	local now = currentTime :: number
	if count < 0
		or count ~= math.floor(count)
		or count > MovementIntegritySpec.MixedChannelRequiredSamples
		or channelMask < 0
		or channelMask ~= math.floor(channelMask)
		or channelMask > MovementIntegritySpec.MixedChannelMaskBoth
		or (count == 0 and channelMask ~= 0)
		or (count > 0 and channelMask == 0)
		or windowStartedAt < 0
		or now < 0
	then
		return emptyMixedEvidence("INVALID", false, false)
	end

	local wasIncident = previousIncident == true
	if horizontalSuspicious ~= true and verticalSuspicious ~= true then
		return emptyMixedEvidence("CLEAN", true, wasIncident)
	end

	local currentMask = (if horizontalSuspicious then MovementIntegritySpec.MixedChannelMaskHorizontal else 0)
		+ (if verticalSuspicious then MovementIntegritySpec.MixedChannelMaskVertical else 0)
	local resetWindow = count == 0
		or now < windowStartedAt
		or now - windowStartedAt > MovementIntegritySpec.MixedChannelObservationWindowSeconds
	local nextCount = if resetWindow
		then 1
		else math.min(MovementIntegritySpec.MixedChannelRequiredSamples, count + 1)
	local nextMask = currentMask
	if not resetWindow then
		local sawHorizontal = channelMask == MovementIntegritySpec.MixedChannelMaskHorizontal
			or channelMask == MovementIntegritySpec.MixedChannelMaskBoth
			or horizontalSuspicious == true
		local sawVertical = channelMask == MovementIntegritySpec.MixedChannelMaskVertical
			or channelMask == MovementIntegritySpec.MixedChannelMaskBoth
			or verticalSuspicious == true
		nextMask = (if sawHorizontal then MovementIntegritySpec.MixedChannelMaskHorizontal else 0)
			+ (if sawVertical then MovementIntegritySpec.MixedChannelMaskVertical else 0)
	end
	local inIncident = nextCount >= MovementIntegritySpec.MixedChannelRequiredSamples
		and nextMask == MovementIntegritySpec.MixedChannelMaskBoth
	local code = if inIncident
		then "MIXED_MOVEMENT"
		else if nextMask == MovementIntegritySpec.MixedChannelMaskBoth
		then "MIXED_TRACKING"
		else "SINGLE_CHANNEL_TRACKING"
	return {
		Code = code,
		Eligible = true,
		Consecutive = nextCount,
		ChannelMask = nextMask,
		WindowStartedAt = if resetWindow then now else windowStartedAt,
		InIncident = inIncident,
		NewIncident = inIncident and not wasIncident,
		Recovered = wasIncident and not inIncident,
	}
end

local function emptyIntermittentEvidence(
	code: string,
	eligible: boolean,
	recovered: boolean
): IntermittentEvidenceResult
	return {
		Code = code,
		Eligible = eligible,
		SuspiciousCount = 0,
		GapObserved = false,
		WindowStartedAt = 0,
		InIncident = false,
		NewIncident = false,
		Recovered = recovered,
	}
end

function MovementIntegritySpec.ResolveIntermittentEvidence(
	previousSuspiciousCount: unknown,
	previousGapObserved: unknown,
	previousWindowStartedAt: unknown,
	previousIncident: unknown,
	currentTime: unknown,
	suspicious: unknown
): IntermittentEvidenceResult
	if not MovementIntegritySpec.IsFiniteNumber(previousSuspiciousCount)
		or type(previousGapObserved) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(previousWindowStartedAt)
		or type(previousIncident) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(currentTime)
		or type(suspicious) ~= "boolean"
	then
		return emptyIntermittentEvidence("INVALID", false, false)
	end

	local count = previousSuspiciousCount :: number
	local gapObserved = previousGapObserved == true
	local windowStartedAt = previousWindowStartedAt :: number
	local wasIncident = previousIncident == true
	local now = currentTime :: number
	if count < 0
		or count ~= math.floor(count)
		or count > MovementIntegritySpec.IntermittentRequiredSuspiciousSamples
		or (count == 0 and gapObserved)
		or (wasIncident and (
			count < MovementIntegritySpec.IntermittentRequiredSuspiciousSamples
				or not gapObserved
		))
		or windowStartedAt < 0
		or now < 0
	then
		return emptyIntermittentEvidence("INVALID", false, false)
	end

	local expired = count > 0
		and (
			now < windowStartedAt
			or now - windowStartedAt >= MovementIntegritySpec.IntermittentObservationWindowSeconds
		)
	if expired then
		if suspicious then
			return {
				Code = "INTERMITTENT_TRACKING",
				Eligible = true,
				SuspiciousCount = 1,
				GapObserved = false,
				WindowStartedAt = now,
				InIncident = false,
				NewIncident = false,
				Recovered = wasIncident,
			}
		end
		return emptyIntermittentEvidence("EXPIRED", true, wasIncident)
	end

	if count == 0 then
		if suspicious then
			return {
				Code = "INTERMITTENT_TRACKING",
				Eligible = true,
				SuspiciousCount = 1,
				GapObserved = false,
				WindowStartedAt = now,
				InIncident = false,
				NewIncident = false,
				Recovered = false,
			}
		end
		return emptyIntermittentEvidence("CLEAN", true, false)
	end

	local nextCount = if suspicious
		then math.min(
			MovementIntegritySpec.IntermittentRequiredSuspiciousSamples,
			count + 1
		)
		else count
	local nextGapObserved = gapObserved or suspicious ~= true
	local inIncident = nextCount >= MovementIntegritySpec.IntermittentRequiredSuspiciousSamples
		and nextGapObserved
	return {
		Code = if inIncident
			then "INTERMITTENT_MOVEMENT"
			else if suspicious then "INTERMITTENT_TRACKING" else "INTERMITTENT_GAP",
		Eligible = true,
		SuspiciousCount = nextCount,
		GapObserved = nextGapObserved,
		WindowStartedAt = windowStartedAt,
		InIncident = inIncident,
		NewIncident = inIncident and not wasIncident,
		Recovered = wasIncident and not inIncident,
	}
end

local function actionPoseResult(
	code: string,
	eligible: boolean,
	hard: boolean,
	channel: string,
	poseAgeSeconds: number,
	headDistance: number,
	headHorizontalOffset: number,
	horizontalDistance: number,
	verticalDelta: number,
	horizontalSample: SampleResult?,
	verticalSample: VerticalSampleResult?
): ActionPoseResult
	return {
		Code = code,
		Eligible = eligible,
		Hard = hard,
		Channel = channel,
		PoseAgeSeconds = poseAgeSeconds,
		HeadDistance = headDistance,
		HeadHorizontalOffset = headHorizontalOffset,
		HorizontalDistance = horizontalDistance,
		VerticalDelta = verticalDelta,
		ObservedSpeed = if horizontalSample then horizontalSample.ObservedSpeed else 0,
		AllowedSpeed = if horizontalSample then horizontalSample.AllowedSpeed else 0,
		ObservedVerticalSpeed = if verticalSample then verticalSample.ObservedVerticalSpeed else 0,
		AllowedVerticalSpeed = if verticalSample then verticalSample.AllowedSpeed else 0,
	}
end

function MovementIntegritySpec.ResolveActionPose(
	poseAgeSeconds: unknown,
	sameAssembly: unknown,
	headDistance: unknown,
	headHorizontalOffset: unknown,
	horizontalTravel: unknown,
	verticalDelta: unknown,
	effectiveWalkSpeed: unknown,
	verticalVelocity: unknown,
	airborneSeconds: unknown,
	grounded: unknown,
	verticalExempt: unknown
): ActionPoseResult
	if not MovementIntegritySpec.IsFiniteNumber(poseAgeSeconds)
		or type(sameAssembly) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(headDistance)
		or not MovementIntegritySpec.IsFiniteNumber(headHorizontalOffset)
		or not MovementIntegritySpec.IsFiniteNumber(horizontalTravel)
		or not MovementIntegritySpec.IsFiniteNumber(verticalDelta)
		or not MovementIntegritySpec.IsFiniteNumber(effectiveWalkSpeed)
		or not MovementIntegritySpec.IsFiniteNumber(verticalVelocity)
		or not MovementIntegritySpec.IsFiniteNumber(airborneSeconds)
		or type(grounded) ~= "boolean"
		or type(verticalExempt) ~= "boolean"
	then
		return actionPoseResult("INVALID", false, false, "INTEGRITY", 0, 0, 0, 0, 0, nil, nil)
	end

	local age = poseAgeSeconds :: number
	local resolvedHeadDistance = headDistance :: number
	local resolvedHeadHorizontalOffset = headHorizontalOffset :: number
	local distance = horizontalTravel :: number
	local rise = verticalDelta :: number
	local walkSpeed = effectiveWalkSpeed :: number
	local velocity = verticalVelocity :: number
	local airborne = airborneSeconds :: number
	if age < 0
		or resolvedHeadDistance < 0
		or resolvedHeadHorizontalOffset < 0
		or distance < 0
		or airborne < 0
		or walkSpeed < MovementIntegritySpec.MinimumEffectiveWalkSpeed
		or walkSpeed > MovementIntegritySpec.MaximumEffectiveWalkSpeed
	then
		return actionPoseResult("INVALID", false, false, "INTEGRITY", 0, 0, 0, 0, 0, nil, nil)
	end
	if age > MovementIntegritySpec.MaximumActionPoseAgeSeconds then
		return actionPoseResult(
			"STALE_POSE",
			false,
			false,
			"INTEGRITY",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			nil,
			nil
		)
	end
	if sameAssembly ~= true then
		return actionPoseResult(
			"HEAD_ASSEMBLY",
			false,
			false,
			"INTEGRITY",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			nil,
			nil
		)
	end
	if resolvedHeadDistance > MovementIntegritySpec.MaximumActionHeadDistanceStuds then
		return actionPoseResult(
			"HEAD_DISTANCE",
			false,
			false,
			"INTEGRITY",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			nil,
			nil
		)
	end
	if resolvedHeadHorizontalOffset > MovementIntegritySpec.MaximumActionHeadHorizontalOffsetStuds then
		return actionPoseResult(
			"HEAD_HORIZONTAL",
			false,
			false,
			"INTEGRITY",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			nil,
			nil
		)
	end

	local elapsed = math.max(1 / 240, age)
	local horizontalSample = MovementIntegritySpec.ResolveSample(distance, elapsed, walkSpeed, 0)
	local verticalSample = MovementIntegritySpec.ResolveVerticalSample(
		rise,
		elapsed,
		velocity,
		airborne,
		grounded,
		verticalExempt,
		0
	)
	if not horizontalSample.Eligible
		or (not verticalSample.Eligible and verticalSample.Code ~= "EXEMPT")
	then
		return actionPoseResult(
			"INVALID",
			false,
			false,
			"INTEGRITY",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			horizontalSample,
			verticalSample
		)
	end
	if horizontalSample.Hard then
		return actionPoseResult(
			horizontalSample.Code,
			false,
			true,
			"HORIZONTAL",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			horizontalSample,
			verticalSample
		)
	end
	if verticalSample.Hard then
		return actionPoseResult(
			verticalSample.Code,
			false,
			true,
			"VERTICAL",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			horizontalSample,
			verticalSample
		)
	end
	if horizontalSample.Suspicious then
		return actionPoseResult(
			horizontalSample.Code,
			false,
			false,
			"HORIZONTAL",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			horizontalSample,
			verticalSample
		)
	end
	if verticalSample.Suspicious then
		return actionPoseResult(
			verticalSample.Code,
			false,
			false,
			"VERTICAL",
			age,
			resolvedHeadDistance,
			resolvedHeadHorizontalOffset,
			distance,
			rise,
			horizontalSample,
			verticalSample
		)
	end
	return actionPoseResult(
		"OK",
		true,
		false,
		"NONE",
		age,
		resolvedHeadDistance,
		resolvedHeadHorizontalOffset,
		distance,
		rise,
		horizontalSample,
		verticalSample
	)
end

local function emptyEnforcement(code: string, eligible: boolean, nextWindowCount: number?): EnforcementResult
	return {
		Code = code,
		Eligible = eligible,
		ShouldCorrect = false,
		Escalated = false,
		NextWindowCount = nextWindowCount or 0,
		ResetWindow = false,
		CommitWindow = false,
	}
end

function MovementIntegritySpec.ShouldHardLockWithoutAnchor(channel: unknown): boolean
	return channel == "HORIZONTAL" or channel == "VERTICAL" or channel == "INTEGRITY"
end

function MovementIntegritySpec.ResolveEnforcementAction(
	channel: unknown,
	incidentCode: unknown,
	newIncident: unknown,
	hard: unknown,
	hasAnchor: unknown,
	previousWindowCount: unknown,
	windowElapsed: unknown
): EnforcementResult
	if type(channel) ~= "string"
		or type(incidentCode) ~= "string"
		or type(newIncident) ~= "boolean"
		or type(hard) ~= "boolean"
		or type(hasAnchor) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(previousWindowCount)
		or not MovementIntegritySpec.IsFiniteNumber(windowElapsed)
	then
		return emptyEnforcement("INVALID", false)
	end

	local count = previousWindowCount :: number
	local elapsed = windowElapsed :: number
	if count < 0
		or count ~= math.floor(count)
		or count > MovementIntegritySpec.MaximumCorrectionsPerWindow
		or elapsed < 0
	then
		return emptyEnforcement("INVALID", false)
	end
	if newIncident ~= true then
		return emptyEnforcement("NO_NEW_INCIDENT", true, count)
	end

	local sustainedSoftCorrectable = hard == false
		and (
			(channel == "HORIZONTAL" and (
				incidentCode == "SPEED"
					or incidentCode == "HORIZONTAL_VELOCITY"
					or incidentCode == "HORIZONTAL_BUDGET"
			))
			or (channel == "VERTICAL" and (
				incidentCode == "VERTICAL_RISE"
					or incidentCode == "HOVER"
			))
			or (channel == "MIXED" and incidentCode == "MIXED_MOVEMENT")
			or (
				channel == "INTERMITTENT"
				and incidentCode == "INTERMITTENT_MOVEMENT"
			)
		)
	local correctable = sustainedSoftCorrectable
		or (channel == "HORIZONTAL" and incidentCode == "HARD_SPEED" and hard == true)
		or (channel == "VERTICAL" and incidentCode == "HARD_VERTICAL_RISE" and hard == true)
		or (
			channel == "VERTICAL"
			and incidentCode == "HARD_DOWNWARD_TELEPORT"
			and hard == true
		)
		or (channel == "INTEGRITY" and incidentCode == "INVALID_ROOT_STATE" and hard == true)
		or (
			channel == "INTEGRITY"
			and incidentCode == "UNAUTHORIZED_VEHICLE_TRANSITION"
			and hard == true
		)
		or (channel == "WALL" and incidentCode == "WALL_CROSSING_CORROBORATED" and hard == true)
	if not correctable then
		return emptyEnforcement("OBSERVE_ONLY", true, count)
	end
	if hasAnchor ~= true then
		return emptyEnforcement("NO_ANCHOR", true, count)
	end

	local resetWindow = count == 0 or elapsed > MovementIntegritySpec.CorrectionWindowSeconds
	local nextCount = if resetWindow
		then 1
		else math.min(MovementIntegritySpec.MaximumCorrectionsPerWindow, count + 1)
	local escalated = nextCount >= MovementIntegritySpec.EscalatedCorrectionCount
	return {
		Code = if escalated then "ESCALATED_CORRECT" else "CORRECT",
		Eligible = true,
		ShouldCorrect = true,
		Escalated = escalated,
		NextWindowCount = nextCount,
		ResetWindow = resetWindow,
		CommitWindow = true,
	}
end

local function emptyHardCorrectionWindow(
	code: string,
	eligible: boolean,
	nextWindowCount: number?
): HardCorrectionWindowResult
	return {
		Code = code,
		Eligible = eligible,
		ShouldHardLock = false,
		NextWindowCount = nextWindowCount or 0,
		ResetWindow = false,
		CommitWindow = false,
	}
end

function MovementIntegritySpec.ResolveHardCorrectionWindow(
	hard: unknown,
	previousWindowCount: unknown,
	windowElapsed: unknown
): HardCorrectionWindowResult
	if type(hard) ~= "boolean"
		or not MovementIntegritySpec.IsFiniteNumber(previousWindowCount)
		or not MovementIntegritySpec.IsFiniteNumber(windowElapsed)
	then
		return emptyHardCorrectionWindow("INVALID", false)
	end

	local count = previousWindowCount :: number
	local elapsed = windowElapsed :: number
	if count < 0
		or count ~= math.floor(count)
		or count > MovementIntegritySpec.HardLockCorrectionCount
		or elapsed < 0
	then
		return emptyHardCorrectionWindow("INVALID", false)
	end
	if hard ~= true then
		return emptyHardCorrectionWindow("SOFT_IGNORED", true, count)
	end

	local resetWindow = count == 0 or elapsed > MovementIntegritySpec.HardCorrectionWindowSeconds
	local nextCount = if resetWindow
		then 1
		else math.min(MovementIntegritySpec.HardLockCorrectionCount, count + 1)
	local shouldHardLock = nextCount >= MovementIntegritySpec.HardLockCorrectionCount
	return {
		Code = if shouldHardLock then "HARD_LOCK_CORRECT" else "HARD_CORRECTION_TRACKED",
		Eligible = true,
		ShouldHardLock = shouldHardLock,
		NextWindowCount = nextCount,
		ResetWindow = resetWindow,
		CommitWindow = true,
	}
end

local function emptyCorrectionLifecycle(code: string): CorrectionLifecycleResult
	return {
		Code = code,
		Eligible = false,
		CorrectionWindowCount = 0,
		CorrectionWindowStartedAt = 0,
		HardCorrectionWindowCount = 0,
		HardCorrectionWindowStartedAt = 0,
		RetainedHardCorrectionWindow = false,
		ClearBurstLock = false,
	}
end

function MovementIntegritySpec.ResolveCorrectionLifecycle(
	eventId: unknown,
	previousCorrectionWindowCount: unknown,
	previousCorrectionWindowStartedAt: unknown,
	previousHardCorrectionWindowCount: unknown,
	previousHardCorrectionWindowStartedAt: unknown
): CorrectionLifecycleResult
	if not MovementIntegritySpec.IsCorrectionLifecycleEvent(eventId)
		or not MovementIntegritySpec.IsFiniteNumber(previousCorrectionWindowCount)
		or not MovementIntegritySpec.IsFiniteNumber(previousCorrectionWindowStartedAt)
		or not MovementIntegritySpec.IsFiniteNumber(previousHardCorrectionWindowCount)
		or not MovementIntegritySpec.IsFiniteNumber(previousHardCorrectionWindowStartedAt)
	then
		return emptyCorrectionLifecycle("INVALID")
	end

	local correctionCount = previousCorrectionWindowCount :: number
	local correctionStartedAt = previousCorrectionWindowStartedAt :: number
	local hardCount = previousHardCorrectionWindowCount :: number
	local hardStartedAt = previousHardCorrectionWindowStartedAt :: number
	if correctionCount < 0
		or correctionCount ~= math.floor(correctionCount)
		or correctionCount > MovementIntegritySpec.MaximumCorrectionsPerWindow
		or correctionStartedAt < 0
		or hardCount < 0
		or hardCount ~= math.floor(hardCount)
		or hardCount > MovementIntegritySpec.HardLockCorrectionCount
		or hardStartedAt < 0
	then
		return emptyCorrectionLifecycle("INVALID")
	end

	if eventId == "ROUND_CHANGED" then
		return {
			Code = "ROUND_CHANGED_RESET",
			Eligible = true,
			CorrectionWindowCount = 0,
			CorrectionWindowStartedAt = 0,
			HardCorrectionWindowCount = 0,
			HardCorrectionWindowStartedAt = 0,
			RetainedHardCorrectionWindow = false,
			ClearBurstLock = true,
		}
	end

	return {
		Code = if hardCount > 0 then "CHARACTER_RESET_HARD_RETAINED" else "CHARACTER_RESET",
		Eligible = true,
		CorrectionWindowCount = 0,
		CorrectionWindowStartedAt = 0,
		HardCorrectionWindowCount = hardCount,
		HardCorrectionWindowStartedAt = hardStartedAt,
		RetainedHardCorrectionWindow = hardCount > 0,
		ClearBurstLock = true,
	}
end

function MovementIntegritySpec.SelectIncidentChannel(
	horizontalNew: unknown,
	horizontalHard: unknown,
	verticalNew: unknown,
	verticalHard: unknown,
	wallNew: unknown
): string
	if type(horizontalNew) ~= "boolean"
		or type(horizontalHard) ~= "boolean"
		or type(verticalNew) ~= "boolean"
		or type(verticalHard) ~= "boolean"
		or type(wallNew) ~= "boolean"
	then
		return "INVALID"
	end
	if horizontalNew and horizontalHard then
		return "HORIZONTAL"
	end
	if verticalNew and verticalHard then
		return "VERTICAL"
	end
	if wallNew then
		return "WALL"
	end
	if verticalNew then
		return "VERTICAL"
	end
	if horizontalNew then
		return "HORIZONTAL"
	end
	return "NONE"
end

function MovementIntegritySpec.ShouldEnforceIncident(evidenceNew: unknown, sampleHard: unknown): boolean
	if type(evidenceNew) ~= "boolean" or type(sampleHard) ~= "boolean" then
		return false
	end
	return evidenceNew or sampleHard
end

return MovementIntegritySpec
