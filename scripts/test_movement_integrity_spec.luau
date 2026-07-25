local Spec = require("../src/shared/MovementIntegritySpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function close(actual, expected)
	return math.abs(actual - expected) <= 0.0001
end

check(Spec.Version == 25, "movement integrity version mismatch")
check(Spec.Mode == "SERVER_CORRECTION", "movement integrity correction mode mismatch")
check(Spec.PenaltyMode == "NONE", "movement integrity penalty mode mismatch")
check(
	Spec.RootPhysicsPolicyVersion == 1
		and typeof(Spec.ResolveRootPhysicsState) == "function",
	"root physics policy mismatch"
)
local cleanRootPhysics = Spec.ResolveRootPhysicsState(false, 18, 2)
check(
	cleanRootPhysics.Valid
		and not cleanRootPhysics.Hard
		and not cleanRootPhysics.RepairAnchored
		and cleanRootPhysics.Code == "ROOT_OK",
	"clean root physics rejected"
)
local anchoredRootPhysics = Spec.ResolveRootPhysicsState(true, 0, 0)
check(
	not anchoredRootPhysics.Valid
		and anchoredRootPhysics.Hard
		and anchoredRootPhysics.RepairAnchored
		and anchoredRootPhysics.Code == "ROOT_ANCHORED",
	"anchored root did not fail closed"
)
local linearLimitRootPhysics = Spec.ResolveRootPhysicsState(
	false,
	Spec.MaximumRootLinearVelocity + 0.01,
	0
)
check(
	not linearLimitRootPhysics.Valid
		and linearLimitRootPhysics.Hard
		and not linearLimitRootPhysics.RepairAnchored
		and linearLimitRootPhysics.Code == "ROOT_LINEAR_LIMIT",
	"root linear limit did not fail closed"
)
local angularLimitRootPhysics = Spec.ResolveRootPhysicsState(
	false,
	0,
	Spec.MaximumRootAngularVelocity + 0.01
)
check(
	not angularLimitRootPhysics.Valid
		and angularLimitRootPhysics.Hard
		and not angularLimitRootPhysics.RepairAnchored
		and angularLimitRootPhysics.Code == "ROOT_ANGULAR_LIMIT",
	"root angular limit did not fail closed"
)
for _, invalidRootPhysics in {
	{ nil, 0, 0 },
	{ false, nil, 0 },
	{ false, 0, -1 },
	{ false, math.huge, 0 },
} do
	local result = Spec.ResolveRootPhysicsState(
		invalidRootPhysics[1],
		invalidRootPhysics[2],
		invalidRootPhysics[3]
	)
	check(
		not result.Valid
			and result.Hard
			and not result.RepairAnchored
			and result.Code == "ROOT_PHYSICS_INVALID",
		"invalid root physics input accepted"
	)
end
check(
	Spec.CorrectionLifecyclePolicyVersion == 1
		and table.concat(Spec.CorrectionLifecycleEventOrder, ",")
			== "CHARACTER_RESET,ROUND_CHANGED"
		and Spec.IsCorrectionLifecycleEvent("CHARACTER_RESET")
		and Spec.IsCorrectionLifecycleEvent("ROUND_CHANGED")
		and not Spec.IsCorrectionLifecycleEvent("CLIENT_RESET"),
	"correction lifecycle policy catalog mismatch"
)
check(
	Spec.NetworkOwnershipPolicyVersion == 1
		and table.concat(Spec.NetworkOwnershipModeOrder, ",") == "AUTO,SERVER",
	"network ownership policy catalog mismatch"
)
check(
	Spec.HorizontalVelocityPolicyVersion == 1
		and Spec.HorizontalVelocityMultiplier == Spec.HorizontalSpeedMultiplier
		and Spec.HorizontalVelocitySlackStudsPerSecond == Spec.DistanceSlackStuds,
	"horizontal assembly-velocity policy mismatch"
)
check(
	Spec.AirborneHorizontalPolicyVersion == 1
		and Spec.AirborneHorizontalMinimumSeconds == 1.25
		and Spec.AirborneHorizontalSpeedMultiplier < Spec.HorizontalVelocityMultiplier
		and Spec.AirborneHorizontalSlackStudsPerSecond < Spec.HorizontalVelocitySlackStudsPerSecond
		and typeof(Spec.ResolveAirborneHorizontalSample) == "function",
	"airborne horizontal glide policy mismatch"
)
check(
	Spec.HorizontalBudgetPolicyVersion == 1
		and Spec.HorizontalBudgetMode == "TOKEN_BUCKET_SOFT3"
		and Spec.HorizontalBudgetMultiplier == Spec.HorizontalVelocityMultiplier
		and Spec.HorizontalBudgetSlackStudsPerSecond
			== Spec.HorizontalVelocitySlackStudsPerSecond
		and Spec.HorizontalBudgetCapacityStuds == Spec.DistanceSlackStuds
		and Spec.HorizontalBudgetEpsilonStuds == 0.05,
	"horizontal token-budget policy mismatch"
)
check(
	Spec.VerticalDownwardPolicyVersion == 1
		and Spec.DownwardCorrectionPolicyVersion == 1
		and Spec.DownwardGravityStudsPerSecondSquared == 196.2
		and Spec.DownwardDistanceSlackStuds == 6
		and Spec.HardDownwardDistanceStuds == 60
		and typeof(Spec.ResolveDownwardSample) == "function",
	"downward fall-coherence policy mismatch"
)

local downwardTeleport = Spec.ResolveDownwardSample(-80, 0.25, 0, 0, true, true, false, 0)
check(
	downwardTeleport.Eligible
		and downwardTeleport.Suspicious
		and downwardTeleport.Hard
		and downwardTeleport.Code == "HARD_DOWNWARD_TELEPORT"
		and downwardTeleport.ExcessRatio >= Spec.HardDownwardExcessRatio,
	"grounded downward teleport was accepted"
)
local downwardCorrection = Spec.ResolveEnforcementAction(
	"VERTICAL",
	downwardTeleport.Code,
	true,
	downwardTeleport.Hard,
	true,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	downwardCorrection.Eligible
		and downwardCorrection.ShouldCorrect
		and downwardCorrection.Code == "CORRECT"
		and downwardCorrection.NextWindowCount == 1
		and downwardCorrection.ResetWindow
		and downwardCorrection.CommitWindow,
	"hard downward teleport did not enter server correction"
)
local downwardWithoutAnchor = Spec.ResolveEnforcementAction(
	"VERTICAL",
	downwardTeleport.Code,
	true,
	downwardTeleport.Hard,
	false,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	downwardWithoutAnchor.Eligible
		and not downwardWithoutAnchor.ShouldCorrect
		and downwardWithoutAnchor.Code == "NO_ANCHOR"
		and not downwardWithoutAnchor.CommitWindow
		and Spec.ShouldHardLockWithoutAnchor("VERTICAL"),
	"hard downward teleport missing-anchor policy mismatch"
)
for _, softCode in { "DOWNWARD_DISTANCE", "DOWNWARD_VELOCITY" } do
	local softDecision = Spec.ResolveEnforcementAction("VERTICAL", softCode, true, false, true, 2, 10)
	check(
		softDecision.Eligible
			and not softDecision.ShouldCorrect
			and softDecision.Code == "OBSERVE_ONLY"
			and not softDecision.CommitWindow
			and softDecision.NextWindowCount == 2,
		"soft downward evidence became a correction: " .. softCode
	)
end
local legitimateFall = Spec.ResolveDownwardSample(-8, 0.25, 0, -49, true, false, false, 0)
check(
	legitimateFall.Eligible
		and not legitimateFall.Suspicious
		and not legitimateFall.Hard,
	"legitimate short fall was rejected"
)
local softDownward = Spec.ResolveDownwardSample(-20, 0.25, 0, 0, true, true, false, 0)
check(
	softDownward.Suspicious
		and not softDownward.Hard
		and softDownward.Code == "DOWNWARD_DISTANCE",
	"soft downward displacement did not remain observable"
)
local exemptDownward = Spec.ResolveDownwardSample(-20, 0.25, 0, 0, true, false, true, 0)
check(exemptDownward.Code == "EXEMPT" and not exemptDownward.Suspicious, "traversal downward exemption changed")
check(
	Spec.ResolveDownwardSample(-80, 0.25, 0, 0, true, true, false, 0.1).Code == "GRACE"
		and Spec.ResolveDownwardSample(-80, 2, 0, 0, true, true, false, 0).Code == "RESET_GAP",
	"downward lifecycle gates mismatch"
)
check(Spec.SampleIntervalSeconds == 0.25, "sample interval mismatch")
check(Spec.RequiredConsecutiveSamples == 3, "consecutive threshold mismatch")
check(
	Spec.MixedChannelObservationWindowSeconds == 1.25
		and Spec.MixedChannelObservationWindowSeconds < Spec.MaximumCorrectionAnchorAgeSeconds
		and Spec.MixedChannelRequiredSamples == 4
		and Spec.MixedChannelMaskHorizontal == 1
		and Spec.MixedChannelMaskVertical == 2
		and Spec.MixedChannelMaskBoth == 3,
	"mixed-channel evidence contract mismatch"
)
check(
	Spec.IntermittentObservationWindowSeconds == 1.25
		and Spec.IntermittentObservationWindowSeconds
			< Spec.MaximumCorrectionAnchorAgeSeconds
		and Spec.IntermittentRequiredSuspiciousSamples == 3,
	"intermittent evidence contract mismatch"
)
check(Spec.MaximumCorrectionAnchorAgeSeconds == 2, "safe anchor age mismatch")
check(Spec.CorrectionQuarantineSeconds == 1, "correction quarantine mismatch")
check(
	Spec.WallObservationWindowSeconds == 1.5
		and Spec.WallObservationWindowSeconds < Spec.MaximumCorrectionAnchorAgeSeconds,
	"wall observation window must preserve a fresh correction anchor"
)
check(Spec.EscalatedCorrectionCount == 3 and Spec.CorrectionWindowSeconds == 30, "escalation window mismatch")
check(
	Spec.HardLockCorrectionCount == 5
		and Spec.HardLockCorrectionCount > Spec.EscalatedCorrectionCount
		and Spec.HardLockCorrectionCount <= Spec.MaximumCorrectionsPerWindow
		and Spec.HardCorrectionWindowSeconds == 30,
	"hard-lock correction boundary mismatch"
)
check(
	Spec.MaximumRootLinearVelocity == 350
		and Spec.MaximumRootAngularVelocity == 100
		and Spec.MaximumActionPoseAgeSeconds == 0.5
		and Spec.MaximumActionHeadDistanceStuds == 6
		and Spec.MaximumActionHeadHorizontalOffsetStuds == 2.5,
	"synchronous pose limits mismatch"
)
check(Spec.IsGraceReason("SQUAD_DEPLOY"), "squad deploy grace missing")
check(Spec.IsGraceReason("VEHICLE_EXIT"), "vehicle exit grace missing")
check(not Spec.IsGraceReason("CLIENT_TELEPORT"), "client-defined grace accepted")
check(not Spec.IsGraceReason("SERVER_CORRECTION"), "correction quarantine exposed as generic grace")
check(#Spec.ActionOrder == 6, "sensitive action catalog size mismatch")
for _, actionId in {
	"FIRE_WEAPON",
	"RELOAD_WEAPON",
	"THROW_TACTICAL",
	"SPOT",
	"VEHICLE_ENTER",
	"REVIVE_BEGIN",
} do
	check(Spec.IsActionId(actionId), "sensitive action missing: " .. actionId)
end
check(not Spec.IsActionId("CLIENT_TELEPORT"), "client-defined sensitive action accepted")
check(not Spec.IsActionId("FIRE_WEAPON "), "non-canonical sensitive action accepted")
check(table.concat(Spec.VehicleTypeOrder, ",") == "Tank,Jet", "managed vehicle type catalog mismatch")
check(
	Spec.IsManagedVehicleSeatIdentity("VEH-1", "Tank", "VEH-1", "Tank", true)
		and Spec.IsManagedVehicleSeatIdentity("VEH-2", "Jet", "VEH-2", "Jet", true),
	"managed server vehicle seat identity rejected"
)
for _, invalidSeatIdentity in {
	Spec.IsManagedVehicleSeatIdentity("", "Tank", "", "Tank", true),
	Spec.IsManagedVehicleSeatIdentity("VEH-1", "APC", "VEH-1", "APC", true),
	Spec.IsManagedVehicleSeatIdentity("VEH-1", "Tank", "VEH-2", "Tank", true),
	Spec.IsManagedVehicleSeatIdentity("VEH-1", "Tank", "VEH-1", "Jet", true),
	Spec.IsManagedVehicleSeatIdentity("VEH-1", "Tank", "VEH-1", "Tank", false),
	Spec.IsManagedVehicleSeatIdentity(1, "Tank", "VEH-1", "Tank", true),
} do
	check(not invalidSeatIdentity, "untrusted vehicle seat identity accepted")
end
check(
	Spec.ResolveVehicleExitPolicy(true, true, true, false, false) == "AUTHORIZE_RELOCATION",
	"authorized vehicle exit lost trusted relocation"
)
check(
	Spec.ResolveVehicleExitPolicy(false, true, true, true, false) == "CORRECT_UNAUTHORIZED",
	"unauthorized vehicle exit with anchor was not corrected"
)
check(
	Spec.ResolveVehicleExitPolicy(false, false, false, false, true) == "PRESERVE_SERVER_TRANSITION",
	"active server transition was cleared by an untrusted seat"
)
check(
	Spec.ResolveVehicleExitPolicy(false, false, false, false, false) == "HARD_LOCK_UNAUTHORIZED",
	"anchorless unauthorized vehicle exit did not fail closed"
)
check(
	Spec.ResolveVehicleExitPolicy(true, true, false, false, false) == "HARD_LOCK_UNAUTHORIZED",
	"authorized entry with no server exit target was trusted"
)
check(
	Spec.ResolveVehicleExitPolicy(true, true, true, true, "false") == "INVALID",
	"invalid vehicle exit policy input accepted"
)
local automaticOwnership = Spec.ResolveNetworkOwnershipLease(false, false, false)
check(
	automaticOwnership.Valid
		and automaticOwnership.Code == "CLEAR"
		and automaticOwnership.Mode == "AUTO"
		and not automaticOwnership.ForceServer,
	"clean movement did not preserve automatic network ownership"
)
local quarantineOwnership = Spec.ResolveNetworkOwnershipLease(true, false, false)
check(
	quarantineOwnership.Valid
		and quarantineOwnership.Code == "CORRECTION_QUARANTINE"
		and quarantineOwnership.Mode == "SERVER"
		and quarantineOwnership.ForceServer,
	"correction quarantine did not force server network ownership"
)
local hardLockOwnership = Spec.ResolveNetworkOwnershipLease(false, false, true)
check(
	hardLockOwnership.Valid
		and hardLockOwnership.Code == "ENFORCEMENT_HARD_LOCK"
		and hardLockOwnership.Mode == "SERVER"
		and hardLockOwnership.ForceServer,
	"enforcement hard lock did not force server network ownership"
)
local burstOwnership = Spec.ResolveNetworkOwnershipLease(true, true, true)
check(
	burstOwnership.Valid
		and burstOwnership.Code == "BURST_LOCK"
		and burstOwnership.Mode == "SERVER"
		and burstOwnership.ForceServer,
	"burst lock did not take network ownership precedence"
)
for _, invalidOwnership in {
	Spec.ResolveNetworkOwnershipLease("true", false, false),
	Spec.ResolveNetworkOwnershipLease(false, 1, false),
	Spec.ResolveNetworkOwnershipLease(false, false, nil),
} do
	check(
		not invalidOwnership.Valid
			and invalidOwnership.Code == "INVALID"
			and invalidOwnership.Mode == "AUTO"
			and not invalidOwnership.ForceServer,
		"invalid network ownership policy input accepted"
	)
end
local walkVelocityBoundary = 18 * Spec.HorizontalVelocityMultiplier
	+ Spec.HorizontalVelocitySlackStudsPerSecond
local cleanHorizontalVelocity = Spec.ResolveHorizontalVelocitySample(walkVelocityBoundary, 18, 0)
check(
	cleanHorizontalVelocity.Eligible
		and cleanHorizontalVelocity.Code == "OK"
		and not cleanHorizontalVelocity.Suspicious
		and not cleanHorizontalVelocity.Hard
		and close(cleanHorizontalVelocity.AllowedSpeed, walkVelocityBoundary),
	"horizontal assembly-velocity boundary was rejected"
)
local suspiciousHorizontalVelocity = Spec.ResolveHorizontalVelocitySample(walkVelocityBoundary + 0.01, 18, 0)
check(
	suspiciousHorizontalVelocity.Eligible
		and suspiciousHorizontalVelocity.Code == "HORIZONTAL_VELOCITY"
		and suspiciousHorizontalVelocity.Suspicious
		and not suspiciousHorizontalVelocity.Hard
		and suspiciousHorizontalVelocity.ObservedSpeed > suspiciousHorizontalVelocity.AllowedSpeed
		and suspiciousHorizontalVelocity.ExcessRatio > 1,
	"horizontal assembly-velocity excess was not observed"
)
local sprintSpeed = 18 * 1.3
local sprintVelocityBoundary = sprintSpeed * Spec.HorizontalVelocityMultiplier
	+ Spec.HorizontalVelocitySlackStudsPerSecond
local cleanSprintVelocity = Spec.ResolveHorizontalVelocitySample(sprintVelocityBoundary, sprintSpeed, 0)
check(
	cleanSprintVelocity.Eligible
		and not cleanSprintVelocity.Suspicious
		and close(cleanSprintVelocity.AllowedSpeed, 44.95),
	"sprint assembly-velocity boundary mismatch"
)
local velocityGrace = Spec.ResolveHorizontalVelocitySample(100, 18, 0.1)
check(
	not velocityGrace.Eligible and velocityGrace.Code == "GRACE" and not velocityGrace.Suspicious,
	"grace did not suppress horizontal assembly-velocity evidence"
)
for _, invalidVelocity in {
	Spec.ResolveHorizontalVelocitySample(-1, 18, 0),
	Spec.ResolveHorizontalVelocitySample(0 / 0, 18, 0),
	Spec.ResolveHorizontalVelocitySample(Spec.MaximumRootLinearVelocity + 1, 18, 0),
	Spec.ResolveHorizontalVelocitySample(10, 0, 0),
	Spec.ResolveHorizontalVelocitySample(10, 18, -1),
} do
	check(
		not invalidVelocity.Eligible
			and invalidVelocity.Code == "INVALID"
			and not invalidVelocity.Suspicious,
		"invalid horizontal assembly velocity was accepted"
	)
end

local airborneHorizontalBoundary = 18 * Spec.AirborneHorizontalSpeedMultiplier
	+ Spec.AirborneHorizontalSlackStudsPerSecond
local normalJumpHorizontal = Spec.ResolveAirborneHorizontalSample(
	airborneHorizontalBoundary,
	18,
	0.5,
	false,
	false,
	0
)
check(
	normalJumpHorizontal.Eligible
		and normalJumpHorizontal.Code == "AIRBORNE_WARMUP"
		and not normalJumpHorizontal.Suspicious,
	"normal jump was observed before airborne glide warmup"
)
local sustainedAirborneBoundary = Spec.ResolveAirborneHorizontalSample(
	airborneHorizontalBoundary,
	18,
	Spec.AirborneHorizontalMinimumSeconds,
	false,
	false,
	0
)
check(
	sustainedAirborneBoundary.Eligible
		and sustainedAirborneBoundary.Code == "OK"
		and not sustainedAirborneBoundary.Suspicious,
	"legal sustained airborne boundary was rejected"
)
local suspiciousAirborneHorizontal = Spec.ResolveAirborneHorizontalSample(
	airborneHorizontalBoundary + 0.01,
	18,
	Spec.AirborneHorizontalMinimumSeconds,
	false,
	false,
	0
)
check(
	suspiciousAirborneHorizontal.Eligible
		and suspiciousAirborneHorizontal.Code == "AIRBORNE_HORIZONTAL"
		and suspiciousAirborneHorizontal.Suspicious
		and not suspiciousAirborneHorizontal.Hard,
	"low-speed airborne glide was not observed"
)
local hardAirborneHorizontal = Spec.ResolveAirborneHorizontalSample(
	Spec.AirborneHorizontalHardSpeedStudsPerSecond,
	18,
	Spec.AirborneHorizontalMinimumSeconds,
	false,
	false,
	0
)
check(
	hardAirborneHorizontal.Suspicious
		and hardAirborneHorizontal.Hard
		and hardAirborneHorizontal.Code == "HARD_AIRBORNE_HORIZONTAL",
	"hard airborne flight was not classified"
)
local groundedAirborneHorizontal = Spec.ResolveAirborneHorizontalSample(100, 18, 0, true, false, 0)
local exemptAirborneHorizontal = Spec.ResolveAirborneHorizontalSample(100, 18, 3, false, true, 0)
local graceAirborneHorizontal = Spec.ResolveAirborneHorizontalSample(100, 18, 3, false, false, 0.1)
check(
	groundedAirborneHorizontal.Eligible
		and groundedAirborneHorizontal.Code == "GROUNDED"
		and not groundedAirborneHorizontal.Suspicious
		and exemptAirborneHorizontal.Eligible
		and exemptAirborneHorizontal.Code == "EXEMPT"
		and not exemptAirborneHorizontal.Suspicious
		and not graceAirborneHorizontal.Eligible
		and graceAirborneHorizontal.Code == "GRACE",
	"airborne horizontal lifecycle gates mismatch"
)
for _, invalidAirborneHorizontal in {
	Spec.ResolveAirborneHorizontalSample(-1, 18, 2, false, false, 0),
	Spec.ResolveAirborneHorizontalSample(10, 0, 2, false, false, 0),
	Spec.ResolveAirborneHorizontalSample(10, 18, -1, false, false, 0),
	Spec.ResolveAirborneHorizontalSample(10, 18, 2, "false", false, 0),
	Spec.ResolveAirborneHorizontalSample(10, 18, 2, false, "false", 0),
} do
	check(
		not invalidAirborneHorizontal.Eligible
			and invalidAirborneHorizontal.Code == "INVALID"
			and not invalidAirborneHorizontal.Suspicious,
		"invalid airborne horizontal input was accepted"
	)
end

local budgetRefillSpeed = 18 * Spec.HorizontalBudgetMultiplier
	+ Spec.HorizontalBudgetSlackStudsPerSecond
local budgetInterval = Spec.SampleIntervalSeconds
local cleanBudgetDistance = budgetRefillSpeed * budgetInterval
local cleanBudget = Spec.ResolveHorizontalBudgetSample(
	Spec.HorizontalBudgetCapacityStuds,
	cleanBudgetDistance,
	budgetInterval,
	18,
	0
)
check(
	cleanBudget.Eligible
		and cleanBudget.Code == "OK"
		and not cleanBudget.Suspicious
		and not cleanBudget.Hard
		and close(cleanBudget.BalanceBefore, Spec.HorizontalBudgetCapacityStuds)
		and close(cleanBudget.BalanceAfter, Spec.HorizontalBudgetCapacityStuds)
		and close(cleanBudget.RefillDistance, cleanBudgetDistance),
	"steady legal movement drained the horizontal token budget"
)

local repeatedSlackDistance = (budgetRefillSpeed + 6) * budgetInterval
local repeatedSlackPerSample = Spec.ResolveSample(repeatedSlackDistance, budgetInterval, 18, 0)
local repeatedSlackVelocity = Spec.ResolveHorizontalVelocitySample(0, 18, 0)
check(
	repeatedSlackPerSample.Eligible
		and not repeatedSlackPerSample.Suspicious
		and repeatedSlackVelocity.Eligible
		and not repeatedSlackVelocity.Suspicious,
	"horizontal budget fixture was already owned by an existing detector"
)
local budgetFirst = Spec.ResolveHorizontalBudgetSample(
	Spec.HorizontalBudgetCapacityStuds,
	repeatedSlackDistance,
	budgetInterval,
	18,
	0
)
local budgetSecond = Spec.ResolveHorizontalBudgetSample(
	budgetFirst.BalanceAfter,
	repeatedSlackDistance,
	budgetInterval,
	18,
	0
)
local budgetThird = Spec.ResolveHorizontalBudgetSample(
	budgetSecond.BalanceAfter,
	repeatedSlackDistance,
	budgetInterval,
	18,
	0
)
local budgetFourth = Spec.ResolveHorizontalBudgetSample(
	budgetThird.BalanceAfter,
	repeatedSlackDistance,
	budgetInterval,
	18,
	0
)
local budgetFifth = Spec.ResolveHorizontalBudgetSample(
	budgetFourth.BalanceAfter,
	repeatedSlackDistance,
	budgetInterval,
	18,
	0
)
check(
	not budgetFirst.Suspicious
		and not budgetSecond.Suspicious
		and budgetThird.Suspicious
		and budgetThird.Code == "HORIZONTAL_BUDGET"
		and budgetThird.Deficit > Spec.HorizontalBudgetEpsilonStuds
		and budgetThird.BalanceAfter == 0
		and budgetFourth.Suspicious
		and budgetFifth.Suspicious,
	"repeated per-sample slack did not exhaust the shared horizontal budget"
)
local budgetEvidenceFirst = Spec.UpdateEvidence(0, 0, false, budgetThird)
local budgetEvidenceSecond = Spec.UpdateEvidence(
	budgetEvidenceFirst.Consecutive,
	budgetEvidenceFirst.Score,
	budgetEvidenceFirst.InIncident,
	budgetFourth
)
local budgetEvidenceThird = Spec.UpdateEvidence(
	budgetEvidenceSecond.Consecutive,
	budgetEvidenceSecond.Score,
	budgetEvidenceSecond.InIncident,
	budgetFifth
)
local budgetCorrection = Spec.ResolveEnforcementAction(
	"HORIZONTAL",
	"HORIZONTAL_BUDGET",
	budgetEvidenceThird.NewIncident,
	false,
	true,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	not budgetEvidenceFirst.NewIncident
		and not budgetEvidenceSecond.NewIncident
		and budgetEvidenceThird.NewIncident
		and budgetEvidenceThird.Consecutive == Spec.RequiredConsecutiveSamples
		and budgetCorrection.ShouldCorrect
		and budgetCorrection.Code == "CORRECT"
		and budgetCorrection.CommitWindow,
	"horizontal token-budget excess did not use soft-three correction"
)
local budgetRecovered = Spec.ResolveHorizontalBudgetSample(0, 0, budgetInterval, 18, 0)
check(
	budgetRecovered.Eligible
		and not budgetRecovered.Suspicious
		and close(budgetRecovered.BalanceAfter, Spec.HorizontalBudgetCapacityStuds),
	"idle recovery did not refill the bounded horizontal budget"
)
local budgetGrace = Spec.ResolveHorizontalBudgetSample(
	Spec.HorizontalBudgetCapacityStuds,
	100,
	budgetInterval,
	18,
	0.1
)
local budgetGap = Spec.ResolveHorizontalBudgetSample(
	Spec.HorizontalBudgetCapacityStuds,
	100,
	Spec.MaximumSampleGapSeconds + 0.01,
	18,
	0
)
check(
	not budgetGrace.Eligible
		and budgetGrace.Code == "GRACE"
		and not budgetGap.Eligible
		and budgetGap.Code == "RESET_GAP",
	"horizontal budget lifecycle gates mismatch"
)
for _, invalidBudget in {
	Spec.ResolveHorizontalBudgetSample(-0.01, 1, budgetInterval, 18, 0),
	Spec.ResolveHorizontalBudgetSample(
		Spec.HorizontalBudgetCapacityStuds + 0.01,
		1,
		budgetInterval,
		18,
		0
	),
	Spec.ResolveHorizontalBudgetSample(0 / 0, 1, budgetInterval, 18, 0),
	Spec.ResolveHorizontalBudgetSample(1, -1, budgetInterval, 18, 0),
	Spec.ResolveHorizontalBudgetSample(1, 1, 0, 18, 0),
	Spec.ResolveHorizontalBudgetSample(1, 1, budgetInterval, 0, 0),
	Spec.ResolveHorizontalBudgetSample(1, 1, budgetInterval, 18, -1),
} do
	check(
		not invalidBudget.Eligible
			and invalidBudget.Code == "INVALID"
			and not invalidBudget.Suspicious,
		"invalid horizontal token-budget input was accepted"
	)
end
local velocityEvidence = {
	Consecutive = 0,
	Score = 0,
	InIncident = false,
	NewIncident = false,
}
for sampleIndex = 1, Spec.RequiredConsecutiveSamples do
	velocityEvidence = Spec.UpdateEvidence(
		velocityEvidence.Consecutive,
		velocityEvidence.Score,
		velocityEvidence.InIncident,
		suspiciousHorizontalVelocity
	)
	if sampleIndex < Spec.RequiredConsecutiveSamples then
		check(
			velocityEvidence.Consecutive == sampleIndex
				and not velocityEvidence.InIncident
				and not velocityEvidence.NewIncident,
			"horizontal assembly-velocity evidence corrected before the consecutive threshold"
		)
	end
end
check(
	velocityEvidence.Consecutive == Spec.RequiredConsecutiveSamples
		and velocityEvidence.InIncident
		and velocityEvidence.NewIncident,
	"consecutive horizontal assembly-velocity evidence did not create an incident"
)
local velocityCorrection = Spec.ResolveEnforcementAction(
	"HORIZONTAL",
	"HORIZONTAL_VELOCITY",
	velocityEvidence.NewIncident,
	false,
	true,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	velocityCorrection.Eligible
		and velocityCorrection.ShouldCorrect
		and velocityCorrection.Code == "CORRECT"
		and velocityCorrection.CommitWindow,
	"horizontal assembly-velocity incident did not enter soft correction"
)
check(table.concat(Spec.TraversalModeOrder, ",") == "NONE,CLIMBING,SWIMMING", "traversal mode catalog mismatch")
check(
	Spec.TraversalClimbProbeRadiusStuds == 6
		and Spec.TraversalClimbSurfacePolicyVersion == 1
		and Spec.TraversalClimbMaximumSurfaceDistanceStuds == 2.5
		and Spec.TraversalProbeMaxParts == 32
		and Spec.TraversalWaterProbeHalfExtentStuds == 4
		and Spec.TraversalWaterVoxelResolution == 4
		and Spec.TraversalMinimumWaterOccupancy == 0.05
		and Spec.TraversalClimbableAttribute == "MovementIntegrityClimbable",
	"traversal environment limits mismatch"
)
check(
	Spec.IsClimbEnvironmentCandidate(true, true, false, 0)
		and Spec.IsClimbEnvironmentCandidate(true, false, true, 2.5)
		and not Spec.IsClimbEnvironmentCandidate(true, true, false, 2.51)
		and not Spec.IsClimbEnvironmentCandidate(false, true, true, 0)
		and not Spec.IsClimbEnvironmentCandidate(true, false, false, 0)
		and not Spec.IsClimbEnvironmentCandidate(true, true, false, -0.01)
		and not Spec.IsClimbEnvironmentCandidate(true, true, false, 0 / 0)
		and not Spec.IsClimbEnvironmentCandidate("true", true, false, 0),
	"climb surface-distance corroboration policy failed"
)
check(Spec.IsTraversalMode("CLIMBING") and Spec.IsTraversalMode("SWIMMING"), "traversal modes missing")
check(not Spec.IsTraversalMode("FLYING") and not Spec.IsTraversalMode("climbing"), "unknown traversal mode accepted")
local noTraversal = Spec.ResolveTraversalExemption("NONE", true)
check(
	noTraversal.Code == "NONE"
		and not noTraversal.Candidate
		and not noTraversal.EnvironmentCorroborated
		and not noTraversal.Exempt,
	"non-traversal state received an exemption"
)
local uncorroboratedClimb = Spec.ResolveTraversalExemption("CLIMBING", false)
check(
	uncorroboratedClimb.Code == "CLIMBING_UNCORROBORATED"
		and uncorroboratedClimb.Candidate
		and not uncorroboratedClimb.EnvironmentCorroborated
		and not uncorroboratedClimb.Exempt,
	"uncorroborated climbing state received an exemption"
)
local corroboratedClimb = Spec.ResolveTraversalExemption("CLIMBING", true)
check(
	corroboratedClimb.Code == "CLIMBING_CORROBORATED"
		and corroboratedClimb.Candidate
		and corroboratedClimb.EnvironmentCorroborated
		and corroboratedClimb.Exempt,
	"server-corroborated climbing state lost its exemption"
)
local uncorroboratedSwim = Spec.ResolveTraversalExemption("SWIMMING", false)
check(
	uncorroboratedSwim.Code == "SWIMMING_UNCORROBORATED" and not uncorroboratedSwim.Exempt,
	"uncorroborated swimming state received an exemption"
)
local corroboratedSwim = Spec.ResolveTraversalExemption("SWIMMING", true)
check(
	corroboratedSwim.Code == "SWIMMING_CORROBORATED" and corroboratedSwim.Exempt,
	"Terrain-corroborated swimming state lost its exemption"
)
for _, invalidTraversal in {
	Spec.ResolveTraversalExemption("FLYING", false),
	Spec.ResolveTraversalExemption("CLIMBING", "true"),
	Spec.ResolveTraversalExemption(nil, false),
} do
	check(invalidTraversal.Code == "INVALID" and not invalidTraversal.Exempt, "invalid traversal input accepted")
end
check(
	Spec.ShouldHardLockWithoutAnchor("HORIZONTAL")
		and Spec.ShouldHardLockWithoutAnchor("VERTICAL")
		and Spec.ShouldHardLockWithoutAnchor("INTEGRITY")
		and not Spec.ShouldHardLockWithoutAnchor("WALL")
		and not Spec.ShouldHardLockWithoutAnchor("UNKNOWN"),
	"missing-anchor hard-lock policy mismatch"
)

local normal = Spec.ResolveSample(10, 0.5, 18, 0)
check(normal.Eligible and not normal.Suspicious and normal.Code == "OK", "normal infantry motion rejected")
check(close(normal.AllowedDistance, 19.75), "normal allowed distance mismatch")
check(close(normal.AllowedSpeed, 39.5), "normal allowed speed mismatch")

local highLatency = Spec.ResolveSample(22, 1, 18, 0)
check(highLatency.Eligible and not highLatency.Suspicious, "bounded high-latency correction rejected")
local gap = Spec.ResolveSample(0, Spec.MaximumSampleGapSeconds + 0.01, 18, 0)
check(not gap.Eligible and gap.Code == "RESET_GAP", "long sample gap was not reset")
local grace = Spec.ResolveSample(500, 0.25, 18, 0.1)
check(not grace.Eligible and grace.Code == "GRACE", "authorized transition was observed")

local suspicious = Spec.ResolveSample(24, 0.25, 18, 0)
check(suspicious.Eligible and suspicious.Suspicious and not suspicious.Hard, "speed anomaly not classified")
check(suspicious.ObservedSpeed == 96, "observed speed mismatch")
local hard = Spec.ResolveSample(80, 0.25, 18, 0)
check(hard.Suspicious and hard.Hard and hard.Code == "HARD_SPEED", "hard teleport not classified")

local grounded = Spec.ResolveVerticalSample(0, 0.25, 0, 0, true, false, 0)
check(grounded.Eligible and not grounded.Suspicious and grounded.Code == "GROUNDED", "grounded vertical sample rejected")
local jump = Spec.ResolveVerticalSample(12, 0.25, 48, 0.25, false, false, 0)
check(jump.Eligible and not jump.Suspicious and jump.Code == "AIRBORNE", "normal jump rejected")
local fall = Spec.ResolveVerticalSample(-30, 0.25, -120, 1, false, false, 0)
check(fall.Eligible and not fall.Suspicious and fall.Code == "AIRBORNE", "normal fall rejected")
local verticalGap = Spec.ResolveVerticalSample(80, Spec.MaximumSampleGapSeconds + 0.01, 0, 2, false, false, 0)
check(not verticalGap.Eligible and verticalGap.Code == "RESET_GAP", "vertical long gap was not reset")
local verticalGrace = Spec.ResolveVerticalSample(80, 0.25, 0, 2, false, false, 0.1)
check(not verticalGrace.Eligible and verticalGrace.Code == "GRACE", "vertical transition grace was ignored")
local verticalExempt = Spec.ResolveVerticalSample(10, 0.25, 40, 2, false, true, 0)
check(not verticalExempt.Eligible and verticalExempt.Code == "EXEMPT", "normal climb/swim exemption was ignored")
local verticalExemptHard = Spec.ResolveVerticalSample(80, 0.25, 0, 2, false, true, 0)
check(
	verticalExemptHard.Eligible and verticalExemptHard.Hard and verticalExemptHard.Code == "HARD_VERTICAL_RISE",
	"climb/swim state hid a hard vertical discontinuity"
)
local verticalHard = Spec.ResolveVerticalSample(80, 0.25, 0, 0.25, false, false, 0)
check(
	verticalHard.Suspicious and verticalHard.Hard and verticalHard.Code == "HARD_VERTICAL_RISE",
	"hard vertical discontinuity not classified"
)
check(
	close(verticalHard.ObservedVerticalSpeed, 320) and verticalHard.AllowedSpeed < verticalHard.ObservedVerticalSpeed,
	"hard vertical telemetry mismatch"
)
local groundedHard = Spec.ResolveVerticalSample(80, 0.25, 0, 0, true, false, 0)
check(groundedHard.Hard and groundedHard.Code == "HARD_VERTICAL_RISE", "grounded hard discontinuity was hidden")
local verticalRise = Spec.ResolveVerticalSample(30, 0.25, 120, 0.5, false, false, 0)
check(
	verticalRise.Suspicious and not verticalRise.Hard and verticalRise.Code == "VERTICAL_RISE",
	"soft vertical rise not classified"
)
local uncorroboratedTraversalRise = Spec.ResolveVerticalSample(
	30,
	0.25,
	120,
	0.5,
	false,
	uncorroboratedClimb.Exempt,
	0
)
check(
	uncorroboratedTraversalRise.Suspicious
		and uncorroboratedTraversalRise.Code == "VERTICAL_RISE",
	"uncorroborated climbing state hid a soft vertical rise"
)
local corroboratedTraversalRise = Spec.ResolveVerticalSample(
	30,
	0.25,
	120,
	0.5,
	false,
	corroboratedClimb.Exempt,
	0
)
check(
	not corroboratedTraversalRise.Eligible and corroboratedTraversalRise.Code == "EXEMPT",
	"corroborated climbing motion was not exempt"
)
local hover = Spec.ResolveVerticalSample(0.5, 0.25, 1, 1.75, false, false, 0)
check(hover.Suspicious and not hover.Hard and hover.Code == "HOVER", "sustained hover not classified")
local earlyApex = Spec.ResolveVerticalSample(0.5, 0.25, 1, 1, false, false, 0)
check(not earlyApex.Suspicious and earlyApex.Code == "AIRBORNE", "normal jump apex classified as hover")

local actionAllowed = Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 4, 0, 18, 0, 0, true, false)
check(actionAllowed.Eligible and actionAllowed.Code == "OK" and actionAllowed.Channel == "NONE", "clean action pose rejected")
check(
	close(actionAllowed.HorizontalDistance, 4)
		and close(actionAllowed.AllowedSpeed, 47.5)
		and close(actionAllowed.PoseAgeSeconds, 0.25),
	"clean action telemetry mismatch"
)
local actionHorizontalHard = Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 80, 0, 18, 0, 0, true, false)
check(
	not actionHorizontalHard.Eligible
		and actionHorizontalHard.Hard
		and actionHorizontalHard.Code == "HARD_SPEED"
		and actionHorizontalHard.Channel == "HORIZONTAL",
	"hard action teleport not classified"
)
local actionVerticalHard = Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 80, 18, 0, 0.25, false, false)
check(
	not actionVerticalHard.Eligible
		and actionVerticalHard.Hard
		and actionVerticalHard.Code == "HARD_VERTICAL_RISE"
		and actionVerticalHard.Channel == "VERTICAL",
	"hard action vertical teleport not classified"
)
local actionHorizontalSoft = Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 24, 0, 18, 0, 0, true, false)
check(
	not actionHorizontalSoft.Eligible
		and not actionHorizontalSoft.Hard
		and actionHorizontalSoft.Code == "SPEED"
		and actionHorizontalSoft.Channel == "HORIZONTAL",
	"soft action speed anomaly not rejected"
)
local actionVerticalSoft = Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 30, 18, 120, 0.5, false, false)
check(
	not actionVerticalSoft.Eligible
		and not actionVerticalSoft.Hard
		and actionVerticalSoft.Code == "VERTICAL_RISE"
		and actionVerticalSoft.Channel == "VERTICAL",
	"soft action vertical anomaly not rejected"
)
local actionHover = Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 0.5, 18, 1, 1.75, false, false)
check(not actionHover.Eligible and actionHover.Code == "HOVER" and not actionHover.Hard, "action hover not rejected")
local actionExempt = Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 10, 18, 40, 2, false, true)
check(actionExempt.Eligible and actionExempt.Code == "OK", "normal climb/swim action pose rejected")
local actionExemptHard = Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 80, 18, 0, 2, false, true)
check(
	not actionExemptHard.Eligible and actionExemptHard.Hard and actionExemptHard.Code == "HARD_VERTICAL_RISE",
	"climb/swim hid hard action displacement"
)
local staleAction = Spec.ResolveActionPose(
	Spec.MaximumActionPoseAgeSeconds + 0.01,
	true,
	2.5,
	0.5,
	0,
	0,
	18,
	0,
	0,
	true,
	false
)
check(not staleAction.Eligible and staleAction.Code == "STALE_POSE" and not staleAction.Hard, "stale action pose accepted")
local detachedHeadAction = Spec.ResolveActionPose(0.25, false, 2.5, 0.5, 0, 0, 18, 0, 0, true, false)
check(
	not detachedHeadAction.Eligible and detachedHeadAction.Code == "HEAD_ASSEMBLY" and not detachedHeadAction.Hard,
	"detached action head accepted"
)
local distantHeadAction = Spec.ResolveActionPose(
	0.25,
	true,
	Spec.MaximumActionHeadDistanceStuds + 0.01,
	0.5,
	0,
	0,
	18,
	0,
	0,
	true,
	false
)
check(not distantHeadAction.Eligible and distantHeadAction.Code == "HEAD_DISTANCE", "distant action head accepted")
local offsetHeadAction = Spec.ResolveActionPose(
	0.25,
	true,
	2.5,
	Spec.MaximumActionHeadHorizontalOffsetStuds + 0.01,
	0,
	0,
	18,
	0,
	0,
	true,
	false
)
check(not offsetHeadAction.Eligible and offsetHeadAction.Code == "HEAD_HORIZONTAL", "offset action head accepted")
for _, invalidAction in {
	Spec.ResolveActionPose(0 / 0, true, 2.5, 0.5, 0, 0, 18, 0, 0, true, false),
	Spec.ResolveActionPose(-0.01, true, 2.5, 0.5, 0, 0, 18, 0, 0, true, false),
	Spec.ResolveActionPose(0.25, "true", 2.5, 0.5, 0, 0, 18, 0, 0, true, false),
	Spec.ResolveActionPose(0.25, true, -1, 0.5, 0, 0, 18, 0, 0, true, false),
	Spec.ResolveActionPose(0.25, true, 2.5, -1, 0, 0, 18, 0, 0, true, false),
	Spec.ResolveActionPose(0.25, true, 2.5, 0.5, -1, 0, 18, 0, 0, true, false),
	Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 0, 0, 0, 0, true, false),
	Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 0, 18, 0, -1, true, false),
	Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 0, 18, 0, 0, "true", false),
	Spec.ResolveActionPose(0.25, true, 2.5, 0.5, 0, 0, 18, 0, 0, true, "false"),
} do
	check(not invalidAction.Eligible and invalidAction.Code == "INVALID", "invalid action pose accepted")
end

local wallEligibility = Spec.ResolveWallEligibility(4, 0, 0.25, true, true, false, 0, false)
check(
	wallEligibility.Eligible and wallEligibility.TraceRequested and wallEligibility.Code == "WALL_TRACE",
	"grounded bounded wall trace was not requested"
)
local burstWallEligibility = Spec.ResolveWallEligibility(40, 0, 0.25, true, true, false, 0, true)
check(
	Spec.BurstWallProbePolicyVersion == 1
		and Spec.WallBurstMaximumDistanceStuds == Spec.HardDistanceStuds
		and burstWallEligibility.Eligible
		and burstWallEligibility.TraceRequested
		and burstWallEligibility.Code == "WALL_TRACE_BURST",
	"suspicious medium-distance wall pulse did not request a burst trace"
)
local airborneBurstWallEligibility =
	Spec.ResolveWallEligibility(12, 2, 0.25, true, false, false, 0, true)
check(
	Spec.AirborneBurstWallProbePolicyVersion == 1
		and Spec.AirborneWallMinimumDistanceStuds == 6
		and Spec.AirborneWallMaximumVerticalDeltaStuds == 8
		and airborneBurstWallEligibility.Eligible
		and airborneBurstWallEligibility.TraceRequested
		and airborneBurstWallEligibility.Code == "AIRBORNE_WALL_TRACE_BURST",
	"suspicious airborne wall burst did not request a trace"
)
for _, airborneGate in {
	Spec.ResolveWallEligibility(12, 2, 0.25, true, false, false, 0, false),
	Spec.ResolveWallEligibility(Spec.AirborneWallMinimumDistanceStuds - 0.01, 2, 0.25, true, false, false, 0, true),
	Spec.ResolveWallEligibility(12, Spec.AirborneWallMaximumVerticalDeltaStuds + 0.01, 0.25, true, false, false, 0, true),
	Spec.ResolveWallEligibility(12, 2, 0.25, true, false, true, 0, true),
	Spec.ResolveWallEligibility(Spec.WallBurstMaximumDistanceStuds + 0.01, 2, 0.25, true, false, false, 0, true),
} do
	check(
		not airborneGate.TraceRequested,
		"bounded airborne wall gate requested a trace: " .. airborneGate.Code
	)
end
local wallIdle = Spec.ResolveWallEligibility(1, 0, 0.25, true, true, false, 0, false)
check(wallIdle.Eligible and not wallIdle.TraceRequested and wallIdle.Code == "WALL_IDLE", "wall idle gate mismatch")
local slowWallEligibility =
	Spec.ResolveWallEligibility(Spec.WallMinimumDistanceStuds, 0, 0.25, true, true, false, 0, false)
check(
	Spec.SlowWallProbePolicyVersion == 1
		and close(Spec.WallMinimumDistanceStuds, 1.25)
		and slowWallEligibility.Eligible
		and slowWallEligibility.TraceRequested
		and slowWallEligibility.Code == "WALL_TRACE",
	"slow wall-crawl movement did not request a trace"
)
local accumulatingWall = Spec.ResolveAccumulatedWallEligibility(
	0.75,
	0,
	0.75,
	true,
	true,
	false,
	0,
	false,
	1
)
check(
	Spec.AccumulatedWallProbePolicyVersion == 1
		and Spec.WallAccumulationWindowSeconds == 4
		and close(Spec.WallAccumulationMinimumDirectionDot, 0.95)
		and accumulatingWall.Eligible
		and not accumulatingWall.TraceRequested
		and accumulatingWall.Code == "WALL_ACCUMULATING",
	"sub-threshold wall movement did not accumulate"
)
local accumulatedWallTrace = Spec.ResolveAccumulatedWallEligibility(
	3,
	0,
	3,
	true,
	true,
	false,
	0,
	false,
	0.99
)
check(
	accumulatedWallTrace.Eligible
		and accumulatedWallTrace.TraceRequested
		and accumulatedWallTrace.Code == "WALL_TRACE_ACCUMULATED",
	"coherent slow wall movement did not request an accumulated trace"
)
local accumulatedDirectionReset = Spec.ResolveAccumulatedWallEligibility(
	3,
	0,
	3,
	true,
	true,
	false,
	0,
	false,
	Spec.WallAccumulationMinimumDirectionDot - 0.01
)
check(
	not accumulatedDirectionReset.Eligible
		and accumulatedDirectionReset.Code == "WALL_DIRECTION_CHANGE",
	"curved wall path did not reset accumulated tracing"
)
local accumulatedWindowReset = Spec.ResolveAccumulatedWallEligibility(
	3,
	0,
	Spec.WallAccumulationWindowSeconds + 0.01,
	true,
	true,
	false,
	0,
	false,
	1
)
check(
	not accumulatedWindowReset.Eligible
		and accumulatedWindowReset.Code == "RESET_WALL_WINDOW",
	"expired wall accumulation window remained eligible"
)
for _, wallGate in {
	Spec.ResolveWallEligibility(4, 0, 0.25, true, true, false, 0.1, false),
	Spec.ResolveWallEligibility(4, 0, Spec.MaximumSampleGapSeconds + 0.01, true, true, false, 0, false),
	Spec.ResolveWallEligibility(4, 0, 0.25, false, true, false, 0, false),
	Spec.ResolveWallEligibility(4, 0, 0.25, true, true, true, 0, false),
	Spec.ResolveWallEligibility(4, Spec.WallMaximumVerticalDeltaStuds + 0.01, 0.25, true, true, false, 0, false),
	Spec.ResolveWallEligibility(Spec.WallBurstMaximumDistanceStuds + 0.01, 0, 0.25, true, true, false, 0, true),
	Spec.ResolveWallEligibility(Spec.WallMaximumDistanceStuds + 0.01, 0, 0.25, true, true, false, 0, false),
} do
	check(not wallGate.TraceRequested, "ineligible wall motion requested a trace: " .. wallGate.Code)
end

local wallClear = Spec.ResolveWallSample(wallEligibility, 0, false, false, 0, 0, 0, 0, 0, 0, 0)
check(wallClear.Eligible and not wallClear.Suspicious and wallClear.Code == "WALL_CLEAR", "clear wall path rejected")
local wallSingleProbe = Spec.ResolveWallSample(wallEligibility, 1, true, true, 1.5, 1.5, 1, 0, -1, 1, -1)
check(not wallSingleProbe.Suspicious and wallSingleProbe.Code == "WALL_CLEAR", "single wall probe was trusted")
local wallEndpoint = Spec.ResolveWallSample(wallEligibility, 2, true, true, 0.5, 2, 1, 0, -1, 1, -1)
check(not wallEndpoint.Suspicious, "wall endpoint contact classified as crossing")
local wallSlope = Spec.ResolveWallSample(wallEligibility, 2, true, true, 1.5, 1.5, 1, 0.5, -1, 1, -1)
check(not wallSlope.Suspicious, "slope-like normal classified as wall crossing")
local wallDynamic = Spec.ResolveWallSample(wallEligibility, 2, true, false, 1.5, 1.5, 1, 0, -1, 1, -1)
check(not wallDynamic.Suspicious, "dynamic obstacle classified as wall crossing")
local wallCrossing = Spec.ResolveWallSample(wallEligibility, 2, true, true, 1.5, 1.5, 1, 0, -1, 1, -1)
check(
	wallCrossing.Suspicious and not wallCrossing.Hard and wallCrossing.Code == "WALL_CROSSING",
	"confirmed wall crossing not classified"
)
check(
	wallCrossing.ConfirmedProbeCount == 2 and close(wallCrossing.Thickness, 1),
	"wall crossing telemetry mismatch"
)
local burstWallCrossing =
	Spec.ResolveWallSample(burstWallEligibility, 3, true, true, 8, 20, 3, 0, -1, 1, -1)
check(
	burstWallCrossing.Suspicious
		and burstWallCrossing.Hard
		and burstWallCrossing.Code == "WALL_CROSSING"
		and Spec.ShouldEnforceIncident(false, burstWallCrossing.Hard),
	"confirmed medium-distance wall pulse did not trigger immediate hard enforcement"
)
local airborneBurstWallCrossing =
	Spec.ResolveWallSample(airborneBurstWallEligibility, 3, true, true, 4, 6, 2, 0, -1, 1, -1)
check(
	airborneBurstWallCrossing.Suspicious
		and airborneBurstWallCrossing.Hard
		and airborneBurstWallCrossing.Code == "WALL_CROSSING"
		and Spec.ShouldEnforceIncident(false, airborneBurstWallCrossing.Hard),
	"confirmed airborne wall burst did not trigger immediate hard enforcement"
)
local invalidWallTrace = Spec.ResolveWallSample(wallEligibility, 0 / 0, true, true, 1.5, 1.5, 1, 0, -1, 1, -1)
check(not invalidWallTrace.Eligible and invalidWallTrace.Code == "INVALID", "invalid wall trace telemetry accepted")

local wallEvidence = Spec.UpdateWallEvidence(0, 0, false, 1, wallCrossing, false)
check(wallEvidence.EvidenceCount == 1 and not wallEvidence.InIncident, "first wall observation created incident")
wallEvidence = Spec.UpdateWallEvidence(
	wallEvidence.EvidenceCount,
	wallEvidence.LastObservedAt,
	wallEvidence.InIncident,
	2,
	wallClear,
	false
)
check(wallEvidence.EvidenceCount == 1 and not wallEvidence.InIncident, "clear sample discarded bounded wall evidence")
local differentWallEvidence = Spec.UpdateWallEvidence(
	wallEvidence.EvidenceCount,
	wallEvidence.LastObservedAt,
	wallEvidence.InIncident,
	2.25,
	wallCrossing,
	false
)
check(
	differentWallEvidence.EvidenceCount == 1
		and not differentWallEvidence.InIncident
		and not differentWallEvidence.Corroborated,
	"different wall instances combined into one incident"
)
wallEvidence = Spec.UpdateWallEvidence(
	wallEvidence.EvidenceCount,
	wallEvidence.LastObservedAt,
	wallEvidence.InIncident,
	2.5,
	wallCrossing,
	true
)
check(
	wallEvidence.InIncident and wallEvidence.NewIncident and wallEvidence.Corroborated,
	"same-wall temporal corroboration incident missing"
)
wallEvidence = Spec.UpdateWallEvidence(
	wallEvidence.EvidenceCount,
	wallEvidence.LastObservedAt,
	wallEvidence.InIncident,
	2.75,
	wallClear,
	false
)
check(not wallEvidence.InIncident and wallEvidence.Recovered, "wall incident did not recover on clear sample")
local expiredWallEvidence = Spec.UpdateWallEvidence(
	1,
	1,
	false,
	1 + Spec.WallObservationWindowSeconds + 0.01,
	wallCrossing,
	true
)
check(
	expiredWallEvidence.EvidenceCount == 1 and not expiredWallEvidence.InIncident,
	"expired wall observation was combined with a new sample"
)
local expiredIncidentEvidence = Spec.UpdateWallEvidence(
	Spec.WallRequiredObservations,
	1,
	true,
	1 + Spec.WallObservationWindowSeconds + 0.01,
	wallCrossing,
	true
)
check(
	expiredIncidentEvidence.EvidenceCount == 1
		and not expiredIncidentEvidence.InIncident
		and expiredIncidentEvidence.Recovered
		and not expiredIncidentEvidence.Corroborated,
	"expired wall incident remained corroborated"
)
local resetWallEvidence = Spec.UpdateWallEvidence(1, 1, false, 2, Spec.ResolveWallSample(
	Spec.ResolveWallEligibility(4, 0, 0.25, true, true, false, 0.1, false),
	0,
	false,
	false,
	0,
	0,
	0,
	0,
	0,
	0,
	0
), false)
check(resetWallEvidence.EvidenceCount == 0, "wall grace did not reset the observation window")
local invalidIdentityEvidence = Spec.UpdateWallEvidence(1, 1, false, 1.25, wallCrossing, "true")
check(
	invalidIdentityEvidence.EvidenceCount == 0 and not invalidIdentityEvidence.InIncident,
	"invalid wall identity evidence accepted"
)

for _, sample in {
	Spec.ResolveSample(0 / 0, 0.25, 18, 0),
	Spec.ResolveSample(1, math.huge, 18, 0),
	Spec.ResolveSample(1, 0.25, 0, 0),
	Spec.ResolveSample(-1, 0.25, 18, 0),
} do
	check(not sample.Eligible and sample.Code == "INVALID", "invalid movement sample accepted")
end

for _, wallGate in {
	Spec.ResolveWallEligibility(0 / 0, 0, 0.25, true, true, false, 0, false),
	Spec.ResolveWallEligibility(4, 0, math.huge, true, true, false, 0, false),
	Spec.ResolveWallEligibility(4, 0, 0.25, "true", true, false, 0, false),
	Spec.ResolveAccumulatedWallEligibility(3, 0, 3, true, true, false, 0, false, 0 / 0),
	Spec.ResolveAccumulatedWallEligibility(3, 0, 3, true, true, false, 0, false, 2),
} do
	check(not wallGate.Eligible and wallGate.Code == "INVALID", "invalid wall eligibility accepted")
end

for _, sample in {
	Spec.ResolveVerticalSample(0 / 0, 0.25, 0, 0, false, false, 0),
	Spec.ResolveVerticalSample(1, math.huge, 0, 0, false, false, 0),
	Spec.ResolveVerticalSample(1, 0.25, math.huge, 0, false, false, 0),
	Spec.ResolveVerticalSample(1, 0.25, 0, -1, false, false, 0),
	Spec.ResolveVerticalSample(1, 0.25, 0, 0, "false", false, 0),
} do
	check(not sample.Eligible and sample.Code == "INVALID", "invalid vertical sample accepted")
end

local evidence = Spec.UpdateEvidence(0, 0, false, suspicious)
check(evidence.Consecutive == 1 and not evidence.InIncident, "first soft anomaly punished")
evidence = Spec.UpdateEvidence(evidence.Consecutive, evidence.Score, evidence.InIncident, suspicious)
check(evidence.Consecutive == 2 and not evidence.InIncident, "second soft anomaly punished")
evidence = Spec.UpdateEvidence(evidence.Consecutive, evidence.Score, evidence.InIncident, suspicious)
check(evidence.Consecutive == 3 and evidence.InIncident and evidence.NewIncident, "repeated anomaly incident missing")

local hardEvidence = Spec.UpdateEvidence(0, 0, false, hard)
check(hardEvidence.InIncident and hardEvidence.NewIncident, "hard anomaly was not immediate evidence")
local verticalHardEvidence = Spec.UpdateEvidence(0, 0, false, verticalHard)
check(verticalHardEvidence.InIncident and verticalHardEvidence.NewIncident, "hard vertical anomaly was not immediate evidence")
local hoverEvidence = Spec.UpdateEvidence(0, 0, false, hover)
hoverEvidence = Spec.UpdateEvidence(hoverEvidence.Consecutive, hoverEvidence.Score, hoverEvidence.InIncident, hover)
hoverEvidence = Spec.UpdateEvidence(hoverEvidence.Consecutive, hoverEvidence.Score, hoverEvidence.InIncident, hover)
check(hoverEvidence.InIncident and hoverEvidence.NewIncident, "repeated hover evidence did not create an incident")
local recovered = hardEvidence
local sawRecovery = false
for _ = 1, 5 do
	recovered = Spec.UpdateEvidence(recovered.Consecutive, recovered.Score, recovered.InIncident, normal)
	sawRecovery = sawRecovery or recovered.Recovered
end
check(not recovered.InIncident and sawRecovery, "normal samples did not recover observation state")

local reset = Spec.UpdateEvidence(3, 10, true, grace)
check(reset.Consecutive == 0 and reset.Score == 0 and not reset.InIncident, "grace did not reset evidence")

local mixedEvidence = Spec.ResolveMixedEvidence(0, 0, 0, false, 1, true, false)
check(
	mixedEvidence.Eligible
		and mixedEvidence.Code == "SINGLE_CHANNEL_TRACKING"
		and mixedEvidence.Consecutive == 1
		and mixedEvidence.ChannelMask == Spec.MixedChannelMaskHorizontal
		and not mixedEvidence.InIncident,
	"first horizontal mixed-channel observation mismatch"
)
mixedEvidence = Spec.ResolveMixedEvidence(
	mixedEvidence.Consecutive,
	mixedEvidence.ChannelMask,
	mixedEvidence.WindowStartedAt,
	mixedEvidence.InIncident,
	1.25,
	false,
	true
)
check(
	mixedEvidence.Code == "MIXED_TRACKING"
		and mixedEvidence.Consecutive == 2
		and mixedEvidence.ChannelMask == Spec.MixedChannelMaskBoth
		and not mixedEvidence.InIncident,
	"second alternating observation did not retain both channels"
)
mixedEvidence = Spec.ResolveMixedEvidence(
	mixedEvidence.Consecutive,
	mixedEvidence.ChannelMask,
	mixedEvidence.WindowStartedAt,
	mixedEvidence.InIncident,
	1.5,
	true,
	false
)
check(mixedEvidence.Consecutive == 3 and not mixedEvidence.InIncident, "third alternating observation punished early")
mixedEvidence = Spec.ResolveMixedEvidence(
	mixedEvidence.Consecutive,
	mixedEvidence.ChannelMask,
	mixedEvidence.WindowStartedAt,
	mixedEvidence.InIncident,
	1.75,
	false,
	true
)
check(
	mixedEvidence.Code == "MIXED_MOVEMENT"
		and mixedEvidence.Consecutive == Spec.MixedChannelRequiredSamples
		and mixedEvidence.ChannelMask == Spec.MixedChannelMaskBoth
		and mixedEvidence.InIncident
		and mixedEvidence.NewIncident,
	"fourth alternating observation did not create a mixed incident"
)
local mixedRecovery = Spec.ResolveMixedEvidence(
	mixedEvidence.Consecutive,
	mixedEvidence.ChannelMask,
	mixedEvidence.WindowStartedAt,
	mixedEvidence.InIncident,
	2,
	false,
	false
)
check(
	mixedRecovery.Eligible
		and mixedRecovery.Code == "CLEAN"
		and mixedRecovery.Consecutive == 0
		and mixedRecovery.ChannelMask == 0
		and not mixedRecovery.InIncident
		and mixedRecovery.Recovered,
	"clean sample did not recover mixed-channel evidence"
)
local singleChannelEvidence = Spec.ResolveMixedEvidence(0, 0, 0, false, 3, true, false)
for sampleTime = 3.25, 3.75, 0.25 do
	singleChannelEvidence = Spec.ResolveMixedEvidence(
		singleChannelEvidence.Consecutive,
		singleChannelEvidence.ChannelMask,
		singleChannelEvidence.WindowStartedAt,
		singleChannelEvidence.InIncident,
		sampleTime,
		true,
		false
	)
end
check(
	singleChannelEvidence.Consecutive == Spec.MixedChannelRequiredSamples
		and singleChannelEvidence.ChannelMask == Spec.MixedChannelMaskHorizontal
		and not singleChannelEvidence.InIncident,
	"single-channel evidence incorrectly created a mixed incident"
)
local expiredMixedEvidence = Spec.ResolveMixedEvidence(
	2,
	Spec.MixedChannelMaskBoth,
	5,
	false,
	5 + Spec.MixedChannelObservationWindowSeconds + 0.01,
	true,
	false
)
check(
	expiredMixedEvidence.Consecutive == 1
		and expiredMixedEvidence.ChannelMask == Spec.MixedChannelMaskHorizontal
		and not expiredMixedEvidence.InIncident,
	"expired mixed-channel window was not reset"
)
for _, invalidMixedEvidence in {
	Spec.ResolveMixedEvidence(-1, 0, 0, false, 1, true, false),
	Spec.ResolveMixedEvidence(1, 0, 0, false, 1, true, false),
	Spec.ResolveMixedEvidence(1, 4, 0, false, 1, true, false),
	Spec.ResolveMixedEvidence(1, 1, 0, "false", 1, true, false),
	Spec.ResolveMixedEvidence(1, 1, 0, false, 0 / 0, true, false),
	Spec.ResolveMixedEvidence(1, 1, 0, false, 1, "true", false),
} do
	check(
		not invalidMixedEvidence.Eligible
			and invalidMixedEvidence.Code == "INVALID"
			and not invalidMixedEvidence.InIncident,
		"invalid mixed-channel evidence input accepted"
	)
end

local intermittentEvidence = Spec.ResolveIntermittentEvidence(0, false, 0, false, 1, true)
check(
	intermittentEvidence.Eligible
		and intermittentEvidence.Code == "INTERMITTENT_TRACKING"
		and intermittentEvidence.SuspiciousCount == 1
		and not intermittentEvidence.GapObserved
		and not intermittentEvidence.InIncident,
	"first intermittent anomaly observation mismatch"
)
intermittentEvidence = Spec.ResolveIntermittentEvidence(
	intermittentEvidence.SuspiciousCount,
	intermittentEvidence.GapObserved,
	intermittentEvidence.WindowStartedAt,
	intermittentEvidence.InIncident,
	1.25,
	false
)
check(
	intermittentEvidence.Code == "INTERMITTENT_GAP"
		and intermittentEvidence.SuspiciousCount == 1
		and intermittentEvidence.GapObserved
		and not intermittentEvidence.InIncident,
	"clean gap erased pending intermittent evidence"
)
intermittentEvidence = Spec.ResolveIntermittentEvidence(
	intermittentEvidence.SuspiciousCount,
	intermittentEvidence.GapObserved,
	intermittentEvidence.WindowStartedAt,
	intermittentEvidence.InIncident,
	1.5,
	true
)
check(
	intermittentEvidence.SuspiciousCount == 2
		and intermittentEvidence.GapObserved
		and not intermittentEvidence.InIncident,
	"second intermittent anomaly punished early"
)
intermittentEvidence = Spec.ResolveIntermittentEvidence(
	intermittentEvidence.SuspiciousCount,
	intermittentEvidence.GapObserved,
	intermittentEvidence.WindowStartedAt,
	intermittentEvidence.InIncident,
	1.75,
	false
)
intermittentEvidence = Spec.ResolveIntermittentEvidence(
	intermittentEvidence.SuspiciousCount,
	intermittentEvidence.GapObserved,
	intermittentEvidence.WindowStartedAt,
	intermittentEvidence.InIncident,
	2,
	true
)
check(
	intermittentEvidence.Code == "INTERMITTENT_MOVEMENT"
		and intermittentEvidence.SuspiciousCount
			== Spec.IntermittentRequiredSuspiciousSamples
		and intermittentEvidence.GapObserved
		and intermittentEvidence.InIncident
		and intermittentEvidence.NewIncident,
	"third intermittent anomaly did not create an incident"
)
local heldIntermittentIncident = Spec.ResolveIntermittentEvidence(
	intermittentEvidence.SuspiciousCount,
	intermittentEvidence.GapObserved,
	intermittentEvidence.WindowStartedAt,
	intermittentEvidence.InIncident,
	2.1,
	false
)
check(
	heldIntermittentIncident.Code == "INTERMITTENT_MOVEMENT"
		and heldIntermittentIncident.InIncident
		and not heldIntermittentIncident.NewIncident,
	"clean sample laundered an active intermittent incident"
)
local expiredIntermittentEvidence = Spec.ResolveIntermittentEvidence(
	heldIntermittentIncident.SuspiciousCount,
	heldIntermittentIncident.GapObserved,
	heldIntermittentIncident.WindowStartedAt,
	heldIntermittentIncident.InIncident,
	2.25,
	false
)
check(
	expiredIntermittentEvidence.Code == "EXPIRED"
		and expiredIntermittentEvidence.SuspiciousCount == 0
		and not expiredIntermittentEvidence.GapObserved
		and not expiredIntermittentEvidence.InIncident
		and expiredIntermittentEvidence.Recovered,
	"expired intermittent window did not recover"
)
local consecutiveEvidence = Spec.ResolveIntermittentEvidence(0, false, 0, false, 3, true)
for sampleTime = 3.25, 3.5, 0.25 do
	consecutiveEvidence = Spec.ResolveIntermittentEvidence(
		consecutiveEvidence.SuspiciousCount,
		consecutiveEvidence.GapObserved,
		consecutiveEvidence.WindowStartedAt,
		consecutiveEvidence.InIncident,
		sampleTime,
		true
	)
end
check(
	consecutiveEvidence.SuspiciousCount == Spec.IntermittentRequiredSuspiciousSamples
		and not consecutiveEvidence.GapObserved
		and not consecutiveEvidence.InIncident,
	"consecutive anomalies incorrectly entered the intermittent path"
)
local restartedIntermittentEvidence = Spec.ResolveIntermittentEvidence(
	2,
	true,
	5,
	false,
	5 + Spec.IntermittentObservationWindowSeconds,
	true
)
check(
	restartedIntermittentEvidence.Code == "INTERMITTENT_TRACKING"
		and restartedIntermittentEvidence.SuspiciousCount == 1
		and not restartedIntermittentEvidence.GapObserved
		and restartedIntermittentEvidence.WindowStartedAt
			== 5 + Spec.IntermittentObservationWindowSeconds,
	"expired intermittent evidence did not restart on a new anomaly"
)
for _, invalidIntermittentEvidence in {
	Spec.ResolveIntermittentEvidence(-1, false, 0, false, 1, true),
	Spec.ResolveIntermittentEvidence(0, true, 0, false, 1, true),
	Spec.ResolveIntermittentEvidence(1, false, 0, true, 1, true),
	Spec.ResolveIntermittentEvidence(4, true, 0, false, 1, true),
	Spec.ResolveIntermittentEvidence(1, "false", 0, false, 1, true),
	Spec.ResolveIntermittentEvidence(1, false, 0 / 0, false, 1, true),
	Spec.ResolveIntermittentEvidence(1, false, 0, false, 1, "true"),
} do
	check(
		not invalidIntermittentEvidence.Eligible
			and invalidIntermittentEvidence.Code == "INVALID"
			and not invalidIntermittentEvidence.InIncident,
		"invalid intermittent evidence input accepted"
	)
end

local horizontalCorrection = Spec.ResolveEnforcementAction("HORIZONTAL", "HARD_SPEED", true, true, true, 0, 31)
check(
	horizontalCorrection.Eligible
		and horizontalCorrection.ShouldCorrect
		and horizontalCorrection.Code == "CORRECT"
		and horizontalCorrection.NextWindowCount == 1
		and horizontalCorrection.ResetWindow
		and horizontalCorrection.CommitWindow,
	"hard horizontal correction decision mismatch"
)
local verticalCorrection = Spec.ResolveEnforcementAction("VERTICAL", "HARD_VERTICAL_RISE", true, true, true, 1, 5)
check(
	verticalCorrection.ShouldCorrect
		and not verticalCorrection.Escalated
		and verticalCorrection.NextWindowCount == 2,
	"hard vertical correction decision mismatch"
)
local escalatedCorrection = Spec.ResolveEnforcementAction("HORIZONTAL", "HARD_SPEED", true, true, true, 2, 10)
check(
	escalatedCorrection.ShouldCorrect
		and escalatedCorrection.Escalated
		and escalatedCorrection.Code == "ESCALATED_CORRECT"
		and escalatedCorrection.NextWindowCount == 3,
	"third correction escalation mismatch"
)
local invalidRootCorrection = Spec.ResolveEnforcementAction(
	"INTEGRITY",
	"INVALID_ROOT_STATE",
	true,
	true,
	true,
	2,
	10
)
check(invalidRootCorrection.ShouldCorrect and invalidRootCorrection.Escalated, "invalid root fail-closed correction missing")
local unauthorizedVehicleCorrection = Spec.ResolveEnforcementAction(
	"INTEGRITY",
	"UNAUTHORIZED_VEHICLE_TRANSITION",
	true,
	true,
	true,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	unauthorizedVehicleCorrection.ShouldCorrect
		and unauthorizedVehicleCorrection.Code == "CORRECT"
		and unauthorizedVehicleCorrection.CommitWindow,
	"unauthorized vehicle transition correction missing"
)
local wallCorrection = Spec.ResolveEnforcementAction(
	"WALL",
	"WALL_CROSSING_CORROBORATED",
	true,
	true,
	true,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	wallCorrection.ShouldCorrect
		and wallCorrection.Code == "CORRECT"
		and wallCorrection.NextWindowCount == 1
		and wallCorrection.CommitWindow,
	"same-wall corroborated correction decision mismatch"
)
local sustainedSpeedCorrection = Spec.ResolveEnforcementAction(
	"HORIZONTAL",
	"SPEED",
	true,
	false,
	true,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	sustainedSpeedCorrection.ShouldCorrect
		and sustainedSpeedCorrection.Code == "CORRECT"
		and sustainedSpeedCorrection.NextWindowCount == 1
		and sustainedSpeedCorrection.CommitWindow,
	"sustained soft speed incident was not corrected"
)
local sustainedRiseCorrection = Spec.ResolveEnforcementAction(
	"VERTICAL",
	"VERTICAL_RISE",
	true,
	false,
	true,
	1,
	5
)
check(
	sustainedRiseCorrection.ShouldCorrect
		and sustainedRiseCorrection.Code == "CORRECT"
		and sustainedRiseCorrection.NextWindowCount == 2,
	"sustained soft vertical rise incident was not corrected"
)
local sustainedHoverCorrection = Spec.ResolveEnforcementAction(
	"VERTICAL",
	"HOVER",
	true,
	false,
	true,
	2,
	10
)
check(
	sustainedHoverCorrection.ShouldCorrect
		and sustainedHoverCorrection.Escalated
		and sustainedHoverCorrection.Code == "ESCALATED_CORRECT",
	"sustained hover incident was not corrected"
)
local mixedCorrection = Spec.ResolveEnforcementAction(
	"MIXED",
	"MIXED_MOVEMENT",
	true,
	false,
	true,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	mixedCorrection.ShouldCorrect
		and mixedCorrection.Code == "CORRECT"
		and mixedCorrection.NextWindowCount == 1
		and mixedCorrection.CommitWindow,
	"mixed-channel soft incident was not corrected"
)
local mixedWithoutAnchor = Spec.ResolveEnforcementAction(
	"MIXED",
	"MIXED_MOVEMENT",
	true,
	false,
	false,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	not mixedWithoutAnchor.ShouldCorrect
		and mixedWithoutAnchor.Code == "NO_ANCHOR"
		and not mixedWithoutAnchor.CommitWindow
		and not Spec.ShouldHardLockWithoutAnchor("MIXED"),
	"mixed-channel missing-anchor policy mismatch"
)
local intermittentCorrection = Spec.ResolveEnforcementAction(
	"INTERMITTENT",
	"INTERMITTENT_MOVEMENT",
	true,
	false,
	true,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	intermittentCorrection.ShouldCorrect
		and intermittentCorrection.Code == "CORRECT"
		and intermittentCorrection.NextWindowCount == 1
		and intermittentCorrection.CommitWindow,
	"intermittent soft incident was not corrected"
)
local intermittentWithoutAnchor = Spec.ResolveEnforcementAction(
	"INTERMITTENT",
	"INTERMITTENT_MOVEMENT",
	true,
	false,
	false,
	0,
	Spec.CorrectionWindowSeconds + 1
)
check(
	not intermittentWithoutAnchor.ShouldCorrect
		and intermittentWithoutAnchor.Code == "NO_ANCHOR"
		and not intermittentWithoutAnchor.CommitWindow
		and not Spec.ShouldHardLockWithoutAnchor("INTERMITTENT"),
	"intermittent missing-anchor policy mismatch"
)
local burstHardLock = Spec.ResolveHardCorrectionWindow(
	true,
	Spec.HardLockCorrectionCount - 1,
	10
)
check(
	burstHardLock.Eligible
		and burstHardLock.ShouldHardLock
		and burstHardLock.Code == "HARD_LOCK_CORRECT"
		and burstHardLock.NextWindowCount == Spec.HardLockCorrectionCount
		and burstHardLock.CommitWindow,
	"fifth hard correction did not fail closed"
)
local burstSoftCorrection = Spec.ResolveHardCorrectionWindow(
	false,
	Spec.HardLockCorrectionCount - 1,
	10
)
check(
	burstSoftCorrection.Eligible
		and not burstSoftCorrection.ShouldHardLock
		and burstSoftCorrection.Code == "SOFT_IGNORED"
		and burstSoftCorrection.NextWindowCount == Spec.HardLockCorrectionCount - 1
		and not burstSoftCorrection.CommitWindow,
	"soft correction polluted the hard-correction window"
)
local characterResetLifecycle = Spec.ResolveCorrectionLifecycle(
	"CHARACTER_RESET",
	4,
	12,
	Spec.HardLockCorrectionCount - 1,
	10
)
check(
	characterResetLifecycle.Eligible
		and characterResetLifecycle.Code == "CHARACTER_RESET_HARD_RETAINED"
		and characterResetLifecycle.CorrectionWindowCount == 0
		and characterResetLifecycle.CorrectionWindowStartedAt == 0
		and characterResetLifecycle.HardCorrectionWindowCount
			== Spec.HardLockCorrectionCount - 1
		and characterResetLifecycle.HardCorrectionWindowStartedAt == 10
		and characterResetLifecycle.RetainedHardCorrectionWindow
		and characterResetLifecycle.ClearBurstLock,
	"character reset laundered hard corrections or retained soft escalation"
)
local cleanCharacterResetLifecycle = Spec.ResolveCorrectionLifecycle(
	"CHARACTER_RESET",
	1,
	12,
	0,
	0
)
check(
	cleanCharacterResetLifecycle.Eligible
		and cleanCharacterResetLifecycle.Code == "CHARACTER_RESET"
		and cleanCharacterResetLifecycle.HardCorrectionWindowCount == 0
		and not cleanCharacterResetLifecycle.RetainedHardCorrectionWindow
		and cleanCharacterResetLifecycle.ClearBurstLock,
	"clean character reset lifecycle mismatch"
)
local roundChangedLifecycle = Spec.ResolveCorrectionLifecycle(
	"ROUND_CHANGED",
	4,
	12,
	Spec.HardLockCorrectionCount,
	10
)
check(
	roundChangedLifecycle.Eligible
		and roundChangedLifecycle.Code == "ROUND_CHANGED_RESET"
		and roundChangedLifecycle.CorrectionWindowCount == 0
		and roundChangedLifecycle.CorrectionWindowStartedAt == 0
		and roundChangedLifecycle.HardCorrectionWindowCount == 0
		and roundChangedLifecycle.HardCorrectionWindowStartedAt == 0
		and not roundChangedLifecycle.RetainedHardCorrectionWindow
		and roundChangedLifecycle.ClearBurstLock,
	"round change did not clear correction lifecycle"
)
local invalidCorrectionLifecycle = Spec.ResolveCorrectionLifecycle(
	"CLIENT_RESET",
	4,
	12,
	Spec.HardLockCorrectionCount - 1,
	10
)
check(
	not invalidCorrectionLifecycle.Eligible
		and invalidCorrectionLifecycle.Code == "INVALID"
		and not invalidCorrectionLifecycle.ClearBurstLock,
	"untrusted correction lifecycle event accepted"
)
local invalidCorrectionLifecycleCount = Spec.ResolveCorrectionLifecycle(
	"CHARACTER_RESET",
	4,
	12,
	Spec.HardLockCorrectionCount + 1,
	10
)
check(
	not invalidCorrectionLifecycleCount.Eligible
		and invalidCorrectionLifecycleCount.Code == "INVALID"
		and not invalidCorrectionLifecycleCount.ClearBurstLock,
	"invalid correction lifecycle count accepted"
)
local sustainedWithoutAnchor = Spec.ResolveEnforcementAction(
	"HORIZONTAL",
	"SPEED",
	true,
	false,
	false,
	2,
	10
)
check(
	not sustainedWithoutAnchor.ShouldCorrect
		and sustainedWithoutAnchor.Code == "NO_ANCHOR"
		and not sustainedWithoutAnchor.CommitWindow,
	"soft incident without a safe anchor committed a correction"
)
local expiredWindow = Spec.ResolveEnforcementAction("HORIZONTAL", "HARD_SPEED", true, true, true, 2, 30.01)
check(
	expiredWindow.ShouldCorrect
		and expiredWindow.ResetWindow
		and expiredWindow.NextWindowCount == 1
		and not expiredWindow.Escalated,
	"expired correction window was not reset"
)

for _, observed in {
	Spec.ResolveEnforcementAction("WALL", "WALL_CROSSING", true, false, true, 2, 10),
	Spec.ResolveEnforcementAction("WALL", "WALL_CROSSING_CORROBORATED", true, false, true, 2, 10),
	Spec.ResolveEnforcementAction("VERTICAL", "AIRBORNE", true, false, true, 2, 10),
	Spec.ResolveEnforcementAction("HORIZONTAL", "SPEED", false, false, true, 2, 10),
	Spec.ResolveEnforcementAction("HORIZONTAL", "HARD_SPEED", false, true, true, 2, 10),
	Spec.ResolveEnforcementAction("HORIZONTAL", "HARD_SPEED", true, true, false, 2, 10),
} do
	check(
		observed.Eligible
			and not observed.ShouldCorrect
			and not observed.CommitWindow
			and observed.NextWindowCount == 2,
		"non-correction decision cleared the existing window: " .. observed.Code
	)
end
local invalidEnforcement = Spec.ResolveEnforcementAction("HORIZONTAL", "HARD_SPEED", true, true, true, 1.5, 1)
check(not invalidEnforcement.Eligible and not invalidEnforcement.ShouldCorrect, "invalid enforcement input accepted")

check(Spec.SelectIncidentChannel(true, true, true, false, false) == "HORIZONTAL", "soft vertical swallowed hard horizontal")
check(Spec.SelectIncidentChannel(true, true, false, false, true) == "HORIZONTAL", "wall swallowed hard horizontal")
check(Spec.SelectIncidentChannel(false, false, true, true, true) == "VERTICAL", "wall swallowed hard vertical")
check(Spec.SelectIncidentChannel(false, false, false, false, true) == "WALL", "wall incident selection mismatch")
check(Spec.SelectIncidentChannel(false, false, true, false, false) == "VERTICAL", "soft vertical selection mismatch")
check(Spec.SelectIncidentChannel(true, false, false, false, false) == "HORIZONTAL", "soft horizontal selection mismatch")
check(Spec.SelectIncidentChannel(false, false, false, false, false) == "NONE", "empty incident selection mismatch")
check(Spec.SelectIncidentChannel(true, "true", false, false, false) == "INVALID", "invalid incident selection accepted")
check(Spec.ShouldEnforceIncident(false, true), "hard sample inside an active incident was ignored")
check(Spec.ShouldEnforceIncident(true, false), "new soft incident was ignored")
check(not Spec.ShouldEnforceIncident(false, false), "clean active-incident sample retriggered enforcement")
check(not Spec.ShouldEnforceIncident(false, "true"), "invalid enforcement trigger accepted")

print(string.format(
	"MOVEMENT_INTEGRITY_SPEC_OK cases=%d version=%d mode=%s penalty=%s root=v%d/anchored_repair lifecycle=v%d/respawn_hard_retain_round_reset ownership=v%d/server_lease velocity=v%d/soft%d budget=v%d/token%.0f/soft%d downward=v%d/fall_coherence+correction_v%d interval=%.2f horizontal=%.2f vertical=%.0f hover=%.1f traversal=environment wall=v%d+accv%d+burstv%d/%.0fstud/%.2fstud/%.1fs/%dof%d/%.1fs mixed=%d/%.2fs intermittent=%d/%.2fs+gap action=%d/immediate_hard correction=hard_plus_sustained_soft_plus_same_wall_plus_burst_wall_plus_mixed_plus_intermittent_plus_velocity_plus_budget_plus_downward vehicle=server_identity+unauthorized_exit_correct anchor=%.2f quarantine=%.2f escalation=%d/%.0f burst_lock=hard%d/%.0fs",
	cases,
	Spec.Version,
	Spec.Mode,
	Spec.PenaltyMode,
	Spec.RootPhysicsPolicyVersion,
	Spec.CorrectionLifecyclePolicyVersion,
	Spec.NetworkOwnershipPolicyVersion,
	Spec.HorizontalVelocityPolicyVersion,
	Spec.RequiredConsecutiveSamples,
	Spec.HorizontalBudgetPolicyVersion,
	Spec.HorizontalBudgetCapacityStuds,
	Spec.RequiredConsecutiveSamples,
	Spec.VerticalDownwardPolicyVersion,
	Spec.DownwardCorrectionPolicyVersion,
	Spec.SampleIntervalSeconds,
	Spec.HorizontalSpeedMultiplier,
	Spec.MaximumUpwardSpeed,
	Spec.HoverMinimumAirborneSeconds,
	Spec.SlowWallProbePolicyVersion,
	Spec.AccumulatedWallProbePolicyVersion,
	Spec.BurstWallProbePolicyVersion,
	Spec.WallBurstMaximumDistanceStuds,
	Spec.WallMinimumDistanceStuds,
	Spec.WallAccumulationWindowSeconds,
	Spec.WallRequiredProbeCount,
	#Spec.WallProbeOffsets,
	Spec.WallObservationWindowSeconds,
	Spec.MixedChannelRequiredSamples,
	Spec.MixedChannelObservationWindowSeconds,
	Spec.IntermittentRequiredSuspiciousSamples,
	Spec.IntermittentObservationWindowSeconds,
	#Spec.ActionOrder,
	Spec.MaximumCorrectionAnchorAgeSeconds,
	Spec.CorrectionQuarantineSeconds,
	Spec.EscalatedCorrectionCount,
	Spec.CorrectionWindowSeconds,
	Spec.HardLockCorrectionCount,
	Spec.HardCorrectionWindowSeconds
))
