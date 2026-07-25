--!strict

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StudioTestService = game:GetService("StudioTestService")
local Teams = game:GetService("Teams")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local BattlefieldLayout = require(ReplicatedStorage.Shared.BattlefieldLayout)
local BaseSectorLayout = require(ReplicatedStorage.Shared.BaseSectorLayout)
local AudioSpec = require(ReplicatedStorage.Shared.AudioSpec)
local CombatIntegritySpec = require(ReplicatedStorage.Shared.CombatIntegritySpec)
local Config = require(ReplicatedStorage.Shared.GameConfig)
local FactionVisualSpec = require(ReplicatedStorage.Shared.FactionVisualSpec)
local FrontlineDirectiveSpec = require(ReplicatedStorage.Shared.FrontlineDirectiveSpec)
local InputActionSpec = require(ReplicatedStorage.Shared.InputActionSpec)
local CombatInputAcceptanceSpec = require(ReplicatedStorage.Shared.CombatInputAcceptanceSpec)
local InfantryAimSpec = require(ReplicatedStorage.Shared.InfantryAimSpec)
local InfantryDamageFeedbackSpec = require(ReplicatedStorage.Shared.InfantryDamageFeedbackSpec)
local InfantryDamageFalloffSpec = require(ReplicatedStorage.Shared.InfantryDamageFalloffSpec)
local InfantryMovementSpec = require(ReplicatedStorage.Shared.InfantryMovementSpec)
local InfantryShotRequestSpec = require(ReplicatedStorage.Shared.InfantryShotRequestSpec)
local LagCompensationSpec = require(ReplicatedStorage.Shared.LagCompensationSpec)
local NetworkAcceptanceSpec = require(ReplicatedStorage.Shared.NetworkAcceptanceSpec)
local MovementIntegritySpec = require(ReplicatedStorage.Shared.MovementIntegritySpec)
local PerformanceQualitySpec = require(ReplicatedStorage.Shared.PerformanceQualitySpec)
local VehicleVisualLodSpec = require(ReplicatedStorage.Shared.VehicleVisualLodSpec)
local TacticalCompassSpec = require(ReplicatedStorage.Shared.TacticalCompassSpec)
local VehicleAbilitySpec = require(ReplicatedStorage.Shared.VehicleAbilitySpec)
local VehicleDamageStateSpec = require(ReplicatedStorage.Shared.VehicleDamageStateSpec)
local RoundLimitSpec = require(ReplicatedStorage.Shared.RoundLimitSpec)
local RoundDebriefSpec = require(ReplicatedStorage.Shared.RoundDebriefSpec)
local KillFeedSpec = require(ReplicatedStorage.Shared.KillFeedSpec)
local MonetizationSpec = require(ReplicatedStorage.Shared.MonetizationSpec)
local ProductionConfig = require(ReplicatedStorage.Shared.ProductionConfig)
local PersistenceHealthSpec = require(ReplicatedStorage.Shared.PersistenceHealthSpec)
local PersistenceSchema = require(ReplicatedStorage.Shared.PersistenceSchema)
local ReleaseBalanceSpec = require(ReplicatedStorage.Shared.ReleaseBalanceSpec)
local RemoteGuardSpec = require(ReplicatedStorage.Shared.RemoteGuardSpec)
local RifleViewmodelSpec = require(ReplicatedStorage.Shared.RifleViewmodelSpec)
local SessionLease = require(ReplicatedStorage.Shared.SessionLease)
local WeatherSpec = require(ReplicatedStorage.Shared.WeatherSpec)
local JetVisualSpec = require(ReplicatedStorage.Shared.JetVisualSpec)
local TankVisualSpec = require(ReplicatedStorage.Shared.TankVisualSpec)
local WorldGeometrySpec = require(ReplicatedStorage.Shared.WorldGeometrySpec)

local BOOT_TIMEOUT_SECONDS = 45

local function productionEnvironmentContractReady(): boolean
	local environment = Config.ProductionEnvironment
	if typeof(environment) ~= "table"
		or typeof(environment.Validate) ~= "function"
		or typeof(environment.Resolve) ~= "function"
	then
		return false
	end
	local valid = select(1, environment.Validate(environment.ExpectedUniverseId, environment.AllowedPlaceIds))
	local resolution = environment.Resolve(
		game.GameId,
		game.PlaceId,
		environment.ExpectedUniverseId,
		environment.AllowedPlaceIds
	)
	return valid == true
		and resolution.UniverseId == game.GameId
		and resolution.PlaceId == game.PlaceId
		and typeof(resolution.Code) == "string"
		and resolution.Code ~= ""
		and resolution.Ready == (environment.ExpectedUniverseId ~= 0
			and table.find(environment.AllowedPlaceIds, game.PlaceId) ~= nil)
end

local resultFolder = ReplicatedStorage:FindFirstChild("RuntimeSelfTest")
if resultFolder then
	resultFolder:Destroy()
end

resultFolder = Instance.new("Folder")
resultFolder.Name = "RuntimeSelfTest"
resultFolder:SetAttribute("Status", "RUNNING")
resultFolder:SetAttribute("Failures", "")
resultFolder.Parent = ReplicatedStorage

local failures = {}

local function fail(message)
	table.insert(failures, message)
end

local function expect(condition, message)
	if not condition then
		fail(message)
	end
end

local function findVehicleModels(runtime)
	local vehicles = {}
	if not runtime then
		return vehicles
	end
	for _, descendant in runtime:GetDescendants() do
		if descendant:IsA("Model") and typeof(descendant:GetAttribute("VehicleId")) == "string" then
			table.insert(vehicles, descendant)
		end
	end
	return vehicles
end

local function buildInfantryVehicleTtkSnapshot()
	local function resolve(loadout, maxHealth)
		if not loadout or not loadout.Weapon then
			return nil, nil
		end
		local weapon = loadout.Weapon
		local shots = math.ceil(maxHealth / (weapon.Damage * weapon.VehicleDamageMultiplier))
		return ReleaseBalanceSpec.ResolveSustainedTime(
			shots,
			weapon.FireInterval,
			weapon.MagazineSize,
			weapon.ReloadSeconds
		), shots
	end

	local assaultTankTime, assaultTankShots =
		resolve(Config.LoadoutById.ASSAULT, Config.Vehicles.Tank.MaxHealth)
	local assaultJetTime, assaultJetShots =
		resolve(Config.LoadoutById.ASSAULT, Config.Vehicles.Jet.MaxHealth)
	local supportTankTime, supportTankShots =
		resolve(Config.LoadoutById.SUPPORT, Config.Vehicles.Tank.MaxHealth)
	local supportJetTime, supportJetShots =
		resolve(Config.LoadoutById.SUPPORT, Config.Vehicles.Jet.MaxHealth)
	local marksmanTankTime, marksmanTankShots =
		resolve(Config.LoadoutById.MARKSMAN, Config.Vehicles.Tank.MaxHealth)
	local marksmanJetTime, marksmanJetShots =
		resolve(Config.LoadoutById.MARKSMAN, Config.Vehicles.Jet.MaxHealth)

	return {
		Ready = assaultTankShots == 93 and math.abs((assaultTankTime or 0) - 16.42) < 0.000001
			and assaultJetShots == 60 and math.abs((assaultJetTime or 0) - 8.59) < 0.000001
			and supportTankShots == 124 and math.abs((supportTankTime or 0) - 17.87) < 0.000001
			and supportJetShots == 80 and math.abs((supportJetTime or 0) - 10.51) < 0.000001
			and marksmanTankShots == 50 and math.abs((marksmanTankTime or 0) - 40.6) < 0.000001
			and marksmanJetShots == 32 and math.abs((marksmanJetTime or 0) - 27) < 0.000001,
		AssaultTankTime = assaultTankTime,
		AssaultJetTime = assaultJetTime,
		SupportTankTime = supportTankTime,
		SupportJetTime = supportJetTime,
		MarksmanTankTime = marksmanTankTime,
		MarksmanJetTime = marksmanJetTime,
	}
end

local function worldWeaponMotionContractReady()
	local assaultRecoil = Config.WorldWeaponVisual.ResolveMotion("ASSAULT", 1, 0)
	local supportReload = Config.WorldWeaponVisual.ResolveMotion("SUPPORT", 0, 1)
	local recoilHalfStep = Config.WorldWeaponVisual.StepMotion("ASSAULT", 1, 0, false, 0.08)
	local reloadHalfStep = Config.WorldWeaponVisual.StepMotion("SUPPORT", 0, 0, true, 0.09)
	return Config.WorldWeaponVisual.Motion.Version == 1
		and Config.WorldWeaponVisual.MagazineMotorName == "TriFrontWorldWeaponMagazine"
		and Config.WorldWeaponVisual.Motion.RecoilReturnSeconds == 0.16
		and Config.WorldWeaponVisual.Motion.ReloadBlendSeconds == 0.18
		and assaultRecoil ~= nil
		and assaultRecoil.Active == true
		and assaultRecoil.Weapon.Position[3] == 0.08
		and assaultRecoil.Weapon.Rotation[1] == -3.5
		and supportReload ~= nil
		and supportReload.Active == true
		and supportReload.Weapon.Position[2] == -0.26
		and supportReload.Weapon.Rotation[1] == 32
		and supportReload.Magazine.Position[2] == -0.52
		and supportReload.Magazine.Rotation[3] == 18
		and recoilHalfStep ~= nil
		and recoilHalfStep.RecoilAlpha == 0.5
		and recoilHalfStep.ReloadAlpha == 0
		and reloadHalfStep ~= nil
		and reloadHalfStep.RecoilAlpha == 0
		and reloadHalfStep.ReloadAlpha == 0.5
		and Config.WorldWeaponVisual.ResolveMotion("Tank", 1, 1) == nil
		and Config.WorldWeaponVisual.StepMotion("ASSAULT", 0, 0, false, -0.1) == nil
end

local function worldWeaponSupportPoseContractReady()
	local assaultR15 = Config.WorldWeaponVisual.ResolveSupportPose("ASSAULT", "R15", 0)
	local supportR6 = Config.WorldWeaponVisual.ResolveSupportPose("SUPPORT", "R6", 0)
	local marksmanReleased = Config.WorldWeaponVisual.ResolveSupportPose("MARKSMAN", "R15", 1)
	local invalidRig = Config.WorldWeaponVisual.ResolveSupportPose("ASSAULT", "CUSTOM", 0)
	return Config.WorldWeaponVisual.SupportPose.Version == 1
		and Config.WorldWeaponVisual.SupportPose.ControlName == "TriFrontWorldWeaponSupportIK"
		and Config.WorldWeaponVisual.SupportPose.TargetAttachmentName == "SupportGripAttachment"
		and Config.WorldWeaponVisual.SupportPose.Type == "Transform"
		and Config.WorldWeaponVisual.SupportPose.ReloadReleaseStartAlpha == 0.08
		and Config.WorldWeaponVisual.SupportPose.ReloadReleaseEndAlpha == 0.72
		and assaultR15 ~= nil
		and assaultR15.ChainRootName == "LeftUpperArm"
		and assaultR15.EndEffectorName == "LeftHand"
		and assaultR15.Weight == 0.82
		and assaultR15.Active == true
		and supportR6 ~= nil
		and supportR6.ChainRootName == "Torso"
		and supportR6.EndEffectorName == "Left Arm"
		and supportR6.Weight == 0.72
		and supportR6.Active == true
		and marksmanReleased ~= nil
		and marksmanReleased.Weight == 0
		and marksmanReleased.ReleaseAlpha == 1
		and marksmanReleased.Active == false
		and invalidRig == nil
end

local function movementBurstLockContractReady()
	local hard = MovementIntegritySpec.ResolveHardCorrectionWindow(
		true,
		MovementIntegritySpec.HardLockCorrectionCount - 1,
		1
	)
	local soft = MovementIntegritySpec.ResolveHardCorrectionWindow(
		false,
		MovementIntegritySpec.HardLockCorrectionCount - 1,
		1
	)
	return hard.Eligible == true
		and hard.ShouldHardLock == true
		and hard.Code == "HARD_LOCK_CORRECT"
		and hard.NextWindowCount == MovementIntegritySpec.HardLockCorrectionCount
		and soft.Eligible == true
		and soft.ShouldHardLock == false
		and soft.Code == "SOFT_IGNORED"
		and soft.NextWindowCount == MovementIntegritySpec.HardLockCorrectionCount - 1
		and soft.CommitWindow == false
end

local function movementCorrectionLifecycleContractReady()
	local characterReset = MovementIntegritySpec.ResolveCorrectionLifecycle(
		"CHARACTER_RESET",
		4,
		12,
		MovementIntegritySpec.HardLockCorrectionCount - 1,
		10
	)
	local roundChanged = MovementIntegritySpec.ResolveCorrectionLifecycle(
		"ROUND_CHANGED",
		4,
		12,
		MovementIntegritySpec.HardLockCorrectionCount,
		10
	)
	local invalid = MovementIntegritySpec.ResolveCorrectionLifecycle(
		"CLIENT_RESET",
		4,
		12,
		MovementIntegritySpec.HardLockCorrectionCount - 1,
		10
	)
	return MovementIntegritySpec.CorrectionLifecyclePolicyVersion == 1
		and table.concat(MovementIntegritySpec.CorrectionLifecycleEventOrder, ",")
			== "CHARACTER_RESET,ROUND_CHANGED"
		and characterReset.Eligible
		and characterReset.Code == "CHARACTER_RESET_HARD_RETAINED"
		and characterReset.CorrectionWindowCount == 0
		and characterReset.HardCorrectionWindowCount
			== MovementIntegritySpec.HardLockCorrectionCount - 1
		and characterReset.HardCorrectionWindowStartedAt == 10
		and characterReset.RetainedHardCorrectionWindow
		and characterReset.ClearBurstLock
		and roundChanged.Eligible
		and roundChanged.Code == "ROUND_CHANGED_RESET"
		and roundChanged.CorrectionWindowCount == 0
		and roundChanged.HardCorrectionWindowCount == 0
		and roundChanged.HardCorrectionWindowStartedAt == 0
		and not roundChanged.RetainedHardCorrectionWindow
		and roundChanged.ClearBurstLock
		and not invalid.Eligible
		and invalid.Code == "INVALID"
		and not invalid.ClearBurstLock
end

local function movementNetworkOwnershipContractReady()
	local automatic = MovementIntegritySpec.ResolveNetworkOwnershipLease(false, false, false)
	local quarantine = MovementIntegritySpec.ResolveNetworkOwnershipLease(true, false, false)
	local hardLock = MovementIntegritySpec.ResolveNetworkOwnershipLease(false, false, true)
	local burst = MovementIntegritySpec.ResolveNetworkOwnershipLease(true, true, true)
	return MovementIntegritySpec.NetworkOwnershipPolicyVersion == 1
		and table.concat(MovementIntegritySpec.NetworkOwnershipModeOrder, ",") == "AUTO,SERVER"
		and automatic.Valid
		and automatic.Code == "CLEAR"
		and automatic.Mode == "AUTO"
		and automatic.ForceServer == false
		and quarantine.Valid
		and quarantine.Code == "CORRECTION_QUARANTINE"
		and quarantine.Mode == "SERVER"
		and quarantine.ForceServer == true
		and hardLock.Valid
		and hardLock.Code == "ENFORCEMENT_HARD_LOCK"
		and hardLock.Mode == "SERVER"
		and hardLock.ForceServer == true
		and burst.Valid
		and burst.Code == "BURST_LOCK"
		and burst.Mode == "SERVER"
		and burst.ForceServer == true
end

local function soldierVisualContractReady()
	local spec = Config.SoldierVisual
	local standard = spec.ResolveProfile("ARMOR_STANDARD")
	local reinforced = spec.ResolveProfile("ARMOR_REINFORCED")
	return spec.Version == 2
		and spec.ModelName == "TriFrontSoldierVisual"
		and #spec.FactionOrder == 3
		and #spec.Parts == 40
		and standard.PartCount == 32
		and not standard.Reinforced
		and reinforced.PartCount == 40
		and reinforced.Reinforced
		and spec.ResolveFactionKey("UNKNOWN") == "Neutral"
		and not spec.ShouldIncludePart(spec.Parts[40], "ARMOR_STANDARD")
		and spec.ShouldIncludePart(spec.Parts[40], "ARMOR_REINFORCED")
end

local function movementRootPhysicsContractReady()
	local clean = MovementIntegritySpec.ResolveRootPhysicsState(false, 18, 2)
	local anchored = MovementIntegritySpec.ResolveRootPhysicsState(true, 0, 0)
	local linearLimit = MovementIntegritySpec.ResolveRootPhysicsState(
		false,
		MovementIntegritySpec.MaximumRootLinearVelocity + 0.01,
		0
	)
	local angularLimit = MovementIntegritySpec.ResolveRootPhysicsState(
		false,
		0,
		MovementIntegritySpec.MaximumRootAngularVelocity + 0.01
	)
	return MovementIntegritySpec.RootPhysicsPolicyVersion == 1
		and clean.Valid
		and clean.Code == "ROOT_OK"
		and not clean.Hard
		and anchored.Valid == false
		and anchored.Hard
		and anchored.RepairAnchored
		and anchored.Code == "ROOT_ANCHORED"
		and linearLimit.Valid == false
		and linearLimit.Code == "ROOT_LINEAR_LIMIT"
		and not linearLimit.RepairAnchored
		and angularLimit.Valid == false
		and angularLimit.Code == "ROOT_ANGULAR_LIMIT"
end

local function movementHorizontalVelocityContractReady()
	local allowedSpeed = 18 * MovementIntegritySpec.HorizontalVelocityMultiplier
		+ MovementIntegritySpec.HorizontalVelocitySlackStudsPerSecond
	local clean = MovementIntegritySpec.ResolveHorizontalVelocitySample(allowedSpeed, 18, 0)
	local excess = MovementIntegritySpec.ResolveHorizontalVelocitySample(allowedSpeed + 0.01, 18, 0)
	local grace = MovementIntegritySpec.ResolveHorizontalVelocitySample(100, 18, 0.1)
	local first = MovementIntegritySpec.UpdateEvidence(0, 0, false, excess)
	local second = MovementIntegritySpec.UpdateEvidence(
		first.Consecutive,
		first.Score,
		first.InIncident,
		excess
	)
	local third = MovementIntegritySpec.UpdateEvidence(
		second.Consecutive,
		second.Score,
		second.InIncident,
		excess
	)
	local correction = MovementIntegritySpec.ResolveEnforcementAction(
		"HORIZONTAL",
		"HORIZONTAL_VELOCITY",
		third.NewIncident,
		false,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	return MovementIntegritySpec.HorizontalVelocityPolicyVersion == 1
		and MovementIntegritySpec.HorizontalVelocityMultiplier
			== MovementIntegritySpec.HorizontalSpeedMultiplier
		and MovementIntegritySpec.HorizontalVelocitySlackStudsPerSecond
			== MovementIntegritySpec.DistanceSlackStuds
		and clean.Eligible
		and clean.Code == "OK"
		and clean.Suspicious == false
		and excess.Eligible
		and excess.Code == "HORIZONTAL_VELOCITY"
		and excess.Suspicious
		and excess.Hard == false
		and grace.Eligible == false
		and grace.Code == "GRACE"
		and first.NewIncident == false
		and second.NewIncident == false
		and third.NewIncident
		and third.Consecutive == MovementIntegritySpec.RequiredConsecutiveSamples
		and correction.Eligible
		and correction.ShouldCorrect
		and correction.Code == "CORRECT"
		and correction.CommitWindow
end

local function movementAirborneHorizontalContractReady()
	local allowedSpeed = 18 * MovementIntegritySpec.AirborneHorizontalSpeedMultiplier
		+ MovementIntegritySpec.AirborneHorizontalSlackStudsPerSecond
	local warmup = MovementIntegritySpec.ResolveAirborneHorizontalSample(
		allowedSpeed + 0.01,
		18,
		MovementIntegritySpec.AirborneHorizontalMinimumSeconds - 0.01,
		false,
		false,
		0
	)
	local clean = MovementIntegritySpec.ResolveAirborneHorizontalSample(
		allowedSpeed,
		18,
		MovementIntegritySpec.AirborneHorizontalMinimumSeconds,
		false,
		false,
		0
	)
	local excess = MovementIntegritySpec.ResolveAirborneHorizontalSample(
		allowedSpeed + 0.01,
		18,
		MovementIntegritySpec.AirborneHorizontalMinimumSeconds,
		false,
		false,
		0
	)
	local hard = MovementIntegritySpec.ResolveAirborneHorizontalSample(
		MovementIntegritySpec.AirborneHorizontalHardSpeedStudsPerSecond,
		18,
		MovementIntegritySpec.AirborneHorizontalMinimumSeconds,
		false,
		false,
		0
	)
	return MovementIntegritySpec.AirborneHorizontalPolicyVersion == 1
		and warmup.Eligible
		and warmup.Code == "AIRBORNE_WARMUP"
		and not warmup.Suspicious
		and clean.Eligible
		and clean.Code == "OK"
		and not clean.Suspicious
		and excess.Eligible
		and excess.Code == "AIRBORNE_HORIZONTAL"
		and excess.Suspicious
		and not excess.Hard
		and hard.Eligible
		and hard.Code == "HARD_AIRBORNE_HORIZONTAL"
		and hard.Suspicious
		and hard.Hard
end

local function movementHorizontalBudgetContractReady()
	local interval = MovementIntegritySpec.SampleIntervalSeconds
	local refillSpeed = 18 * MovementIntegritySpec.HorizontalBudgetMultiplier
		+ MovementIntegritySpec.HorizontalBudgetSlackStudsPerSecond
	local repeatedDistance = (refillSpeed + 6) * interval
	local displacement = MovementIntegritySpec.ResolveSample(repeatedDistance, interval, 18, 0)
	local velocity = MovementIntegritySpec.ResolveHorizontalVelocitySample(0, 18, 0)
	local first = MovementIntegritySpec.ResolveHorizontalBudgetSample(
		MovementIntegritySpec.HorizontalBudgetCapacityStuds,
		repeatedDistance,
		interval,
		18,
		0
	)
	local second = MovementIntegritySpec.ResolveHorizontalBudgetSample(
		first.BalanceAfter,
		repeatedDistance,
		interval,
		18,
		0
	)
	local third = MovementIntegritySpec.ResolveHorizontalBudgetSample(
		second.BalanceAfter,
		repeatedDistance,
		interval,
		18,
		0
	)
	local fourth = MovementIntegritySpec.ResolveHorizontalBudgetSample(
		third.BalanceAfter,
		repeatedDistance,
		interval,
		18,
		0
	)
	local fifth = MovementIntegritySpec.ResolveHorizontalBudgetSample(
		fourth.BalanceAfter,
		repeatedDistance,
		interval,
		18,
		0
	)
	local evidenceFirst = MovementIntegritySpec.UpdateEvidence(0, 0, false, third)
	local evidenceSecond = MovementIntegritySpec.UpdateEvidence(
		evidenceFirst.Consecutive,
		evidenceFirst.Score,
		evidenceFirst.InIncident,
		fourth
	)
	local evidenceThird = MovementIntegritySpec.UpdateEvidence(
		evidenceSecond.Consecutive,
		evidenceSecond.Score,
		evidenceSecond.InIncident,
		fifth
	)
	local correction = MovementIntegritySpec.ResolveEnforcementAction(
		"HORIZONTAL",
		"HORIZONTAL_BUDGET",
		evidenceThird.NewIncident,
		false,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	return MovementIntegritySpec.HorizontalBudgetPolicyVersion == 1
		and MovementIntegritySpec.HorizontalBudgetMode == "TOKEN_BUCKET_SOFT3"
		and MovementIntegritySpec.HorizontalBudgetMultiplier
			== MovementIntegritySpec.HorizontalVelocityMultiplier
		and MovementIntegritySpec.HorizontalBudgetSlackStudsPerSecond
			== MovementIntegritySpec.HorizontalVelocitySlackStudsPerSecond
		and MovementIntegritySpec.HorizontalBudgetCapacityStuds
			== MovementIntegritySpec.DistanceSlackStuds
		and displacement.Eligible
		and displacement.Suspicious == false
		and velocity.Eligible
		and velocity.Suspicious == false
		and first.Suspicious == false
		and second.Suspicious == false
		and third.Code == "HORIZONTAL_BUDGET"
		and third.Suspicious
		and fourth.Suspicious
		and fifth.Suspicious
		and evidenceFirst.NewIncident == false
		and evidenceSecond.NewIncident == false
		and evidenceThird.NewIncident
		and evidenceThird.Consecutive == MovementIntegritySpec.RequiredConsecutiveSamples
		and correction.ShouldCorrect
		and correction.Code == "CORRECT"
		and correction.CommitWindow
end

local function movementDownwardCorrectionContractReady()
	local hardSample = MovementIntegritySpec.ResolveDownwardSample(
		-80,
		0.25,
		0,
		0,
		true,
		true,
		false,
		0
	)
	local hardCorrection = MovementIntegritySpec.ResolveEnforcementAction(
		"VERTICAL",
		hardSample.Code,
		hardSample.Suspicious,
		hardSample.Hard,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	local missingAnchor = MovementIntegritySpec.ResolveEnforcementAction(
		"VERTICAL",
		hardSample.Code,
		hardSample.Suspicious,
		hardSample.Hard,
		false,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	local softDistance = MovementIntegritySpec.ResolveEnforcementAction(
		"VERTICAL",
		"DOWNWARD_DISTANCE",
		true,
		false,
		true,
		2,
		10
	)
	local softVelocity = MovementIntegritySpec.ResolveEnforcementAction(
		"VERTICAL",
		"DOWNWARD_VELOCITY",
		true,
		false,
		true,
		2,
		10
	)
	return MovementIntegritySpec.DownwardCorrectionPolicyVersion == 1
		and hardSample.Eligible
		and hardSample.Suspicious
		and hardSample.Hard
		and hardSample.Code == "HARD_DOWNWARD_TELEPORT"
		and hardCorrection.Eligible
		and hardCorrection.ShouldCorrect
		and hardCorrection.Code == "CORRECT"
		and hardCorrection.NextWindowCount == 1
		and hardCorrection.ResetWindow
		and hardCorrection.CommitWindow
		and missingAnchor.Eligible
		and not missingAnchor.ShouldCorrect
		and missingAnchor.Code == "NO_ANCHOR"
		and not missingAnchor.CommitWindow
		and MovementIntegritySpec.ShouldHardLockWithoutAnchor("VERTICAL")
		and softDistance.Eligible
		and not softDistance.ShouldCorrect
		and softDistance.Code == "OBSERVE_ONLY"
		and not softDistance.CommitWindow
		and softDistance.NextWindowCount == 2
		and softVelocity.Eligible
		and not softVelocity.ShouldCorrect
		and softVelocity.Code == "OBSERVE_ONLY"
		and not softVelocity.CommitWindow
		and softVelocity.NextWindowCount == 2
end

local function movementMixedChannelContractReady()
	local first = MovementIntegritySpec.ResolveMixedEvidence(0, 0, 0, false, 1, true, false)
	local second = MovementIntegritySpec.ResolveMixedEvidence(
		first.Consecutive,
		first.ChannelMask,
		first.WindowStartedAt,
		first.InIncident,
		1.25,
		false,
		true
	)
	local third = MovementIntegritySpec.ResolveMixedEvidence(
		second.Consecutive,
		second.ChannelMask,
		second.WindowStartedAt,
		second.InIncident,
		1.5,
		true,
		false
	)
	local fourth = MovementIntegritySpec.ResolveMixedEvidence(
		third.Consecutive,
		third.ChannelMask,
		third.WindowStartedAt,
		third.InIncident,
		1.75,
		false,
		true
	)
	local clean = MovementIntegritySpec.ResolveMixedEvidence(
		fourth.Consecutive,
		fourth.ChannelMask,
		fourth.WindowStartedAt,
		fourth.InIncident,
		2,
		false,
		false
	)
	local single = MovementIntegritySpec.ResolveMixedEvidence(0, 0, 0, false, 3, true, false)
	for sampleTime = 3.25, 3.75, 0.25 do
		single = MovementIntegritySpec.ResolveMixedEvidence(
			single.Consecutive,
			single.ChannelMask,
			single.WindowStartedAt,
			single.InIncident,
			sampleTime,
			true,
			false
		)
	end
	local expired = MovementIntegritySpec.ResolveMixedEvidence(
		2,
		MovementIntegritySpec.MixedChannelMaskBoth,
		5,
		false,
		5 + MovementIntegritySpec.MixedChannelObservationWindowSeconds + 0.01,
		true,
		false
	)
	local correction = MovementIntegritySpec.ResolveEnforcementAction(
		"MIXED",
		"MIXED_MOVEMENT",
		true,
		false,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	local noAnchor = MovementIntegritySpec.ResolveEnforcementAction(
		"MIXED",
		"MIXED_MOVEMENT",
		true,
		false,
		false,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	return first.Eligible == true
		and first.Consecutive == 1
		and first.ChannelMask == MovementIntegritySpec.MixedChannelMaskHorizontal
		and second.Code == "MIXED_TRACKING"
		and second.Consecutive == 2
		and second.ChannelMask == MovementIntegritySpec.MixedChannelMaskBoth
		and third.Consecutive == 3
		and third.InIncident == false
		and fourth.Code == "MIXED_MOVEMENT"
		and fourth.Consecutive == MovementIntegritySpec.MixedChannelRequiredSamples
		and fourth.ChannelMask == MovementIntegritySpec.MixedChannelMaskBoth
		and fourth.InIncident == true
		and fourth.NewIncident == true
		and clean.Code == "CLEAN"
		and clean.InIncident == false
		and clean.Recovered == true
		and single.Consecutive == MovementIntegritySpec.MixedChannelRequiredSamples
		and single.ChannelMask == MovementIntegritySpec.MixedChannelMaskHorizontal
		and single.InIncident == false
		and expired.Consecutive == 1
		and expired.ChannelMask == MovementIntegritySpec.MixedChannelMaskHorizontal
		and expired.InIncident == false
		and correction.ShouldCorrect == true
		and correction.Code == "CORRECT"
		and noAnchor.ShouldCorrect == false
		and noAnchor.Code == "NO_ANCHOR"
		and MovementIntegritySpec.ShouldHardLockWithoutAnchor("MIXED") == false
end

local function movementIntermittentContractReady()
	local first = MovementIntegritySpec.ResolveIntermittentEvidence(
		0,
		false,
		0,
		false,
		1,
		true
	)
	local firstGap = MovementIntegritySpec.ResolveIntermittentEvidence(
		first.SuspiciousCount,
		first.GapObserved,
		first.WindowStartedAt,
		first.InIncident,
		1.25,
		false
	)
	local second = MovementIntegritySpec.ResolveIntermittentEvidence(
		firstGap.SuspiciousCount,
		firstGap.GapObserved,
		firstGap.WindowStartedAt,
		firstGap.InIncident,
		1.5,
		true
	)
	local secondGap = MovementIntegritySpec.ResolveIntermittentEvidence(
		second.SuspiciousCount,
		second.GapObserved,
		second.WindowStartedAt,
		second.InIncident,
		1.75,
		false
	)
	local third = MovementIntegritySpec.ResolveIntermittentEvidence(
		secondGap.SuspiciousCount,
		secondGap.GapObserved,
		secondGap.WindowStartedAt,
		secondGap.InIncident,
		2,
		true
	)
	local held = MovementIntegritySpec.ResolveIntermittentEvidence(
		third.SuspiciousCount,
		third.GapObserved,
		third.WindowStartedAt,
		third.InIncident,
		2.1,
		false
	)
	local expired = MovementIntegritySpec.ResolveIntermittentEvidence(
		held.SuspiciousCount,
		held.GapObserved,
		held.WindowStartedAt,
		held.InIncident,
		2.25,
		false
	)
	local consecutive = MovementIntegritySpec.ResolveIntermittentEvidence(
		0,
		false,
		0,
		false,
		3,
		true
	)
	for sampleTime = 3.25, 3.5, 0.25 do
		consecutive = MovementIntegritySpec.ResolveIntermittentEvidence(
			consecutive.SuspiciousCount,
			consecutive.GapObserved,
			consecutive.WindowStartedAt,
			consecutive.InIncident,
			sampleTime,
			true
		)
	end
	local correction = MovementIntegritySpec.ResolveEnforcementAction(
		"INTERMITTENT",
		"INTERMITTENT_MOVEMENT",
		true,
		false,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	local noAnchor = MovementIntegritySpec.ResolveEnforcementAction(
		"INTERMITTENT",
		"INTERMITTENT_MOVEMENT",
		true,
		false,
		false,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	return first.Eligible == true
		and first.Code == "INTERMITTENT_TRACKING"
		and first.SuspiciousCount == 1
		and first.GapObserved == false
		and firstGap.Code == "INTERMITTENT_GAP"
		and firstGap.SuspiciousCount == 1
		and firstGap.GapObserved == true
		and second.SuspiciousCount == 2
		and second.InIncident == false
		and third.Code == "INTERMITTENT_MOVEMENT"
		and third.SuspiciousCount
			== MovementIntegritySpec.IntermittentRequiredSuspiciousSamples
		and third.GapObserved == true
		and third.InIncident == true
		and third.NewIncident == true
		and held.Code == "INTERMITTENT_MOVEMENT"
		and held.InIncident == true
		and held.NewIncident == false
		and expired.Code == "EXPIRED"
		and expired.SuspiciousCount == 0
		and expired.InIncident == false
		and expired.Recovered == true
		and consecutive.SuspiciousCount
			== MovementIntegritySpec.IntermittentRequiredSuspiciousSamples
		and consecutive.GapObserved == false
		and consecutive.InIncident == false
		and correction.ShouldCorrect == true
		and correction.Code == "CORRECT"
		and noAnchor.ShouldCorrect == false
		and noAnchor.Code == "NO_ANCHOR"
		and MovementIntegritySpec.ShouldHardLockWithoutAnchor("INTERMITTENT") == false
end

local function movementBurstWallContractReady()
	local eligibility = MovementIntegritySpec.ResolveWallEligibility(
		40,
		0,
		0.25,
		true,
		true,
		false,
		0,
		true
	)
	local crossing = MovementIntegritySpec.ResolveWallSample(
		eligibility,
		3,
		true,
		true,
		8,
		20,
		3,
		0,
		-1,
		1,
		-1
	)
	return eligibility.Eligible == true
		and eligibility.TraceRequested == true
		and eligibility.Code == "WALL_TRACE_BURST"
		and crossing.Suspicious == true
		and crossing.Hard == true
		and crossing.Code == "WALL_CROSSING"
		and MovementIntegritySpec.ShouldEnforceIncident(false, crossing.Hard) == true
end

local function waitForBootstrap()
	local deadline = os.clock() + BOOT_TIMEOUT_SECONDS
	while os.clock() < deadline do
		local runtime = Workspace:FindFirstChild("TriFrontRuntime")
		local gameState = ReplicatedStorage:FindFirstChild("GameState")
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local bases = gameState and gameState:FindFirstChild("Bases")
		if runtime and gameState and remotes and bases and #findVehicleModels(runtime) >= 6
			and gameState:GetAttribute("RoundPhase") == "Active"
			and gameState:GetAttribute("DamageFalloffReady") == true
			and gameState:GetAttribute("DestructionServiceReady") == true
			and gameState:GetAttribute("AudioServiceReady") == true
			and gameState:GetAttribute("MonetizationServiceReady") == true
			and gameState:GetAttribute("RemoteGuardServiceReady") == true
			and gameState:GetAttribute("DamageFeedbackSignalReady") == true
			and gameState:GetAttribute("ShotRequestReady") == true
			and gameState:GetAttribute("NetworkAcceptanceServiceReady") == true
			and gameState:GetAttribute("LagCompensationServiceReady") == true
			and gameState:GetAttribute("MovementServiceReady") == true
			and gameState:GetAttribute("MovementIntegrityServiceReady") == true
			and gameState:GetAttribute("FrontlineDirectiveReady") == true
			and gameState:GetAttribute("VehicleAbilityReady") == true
			and gameState:GetAttribute("VehicleDamageStateReady") == true
			and gameState:GetAttribute("RoundDebriefReady") == true
		then
			return runtime, gameState, remotes, bases
		end
		task.wait(0.2)
	end
	return nil, nil, nil, nil
end

local function baseInteriorDetailsReady(sector: Instance?, baseId: string): boolean
	if not sector or not sector:IsA("Folder") then
		return false
	end
	local liveCount = 0
	local ready = true
	for _, child in sector:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("SectorRole") == "InteriorDetail" then
			liveCount += 1
		end
	end
	if liveCount ~= BaseSectorLayout.PartBudget.InteriorDetailParts then
		ready = false
		expect(false, baseId .. " interior detail count mismatch")
	end
	for _, partName in BaseSectorLayout.InteriorDetailNames do
		local interiorPart = sector:FindFirstChild(partName)
		local partReady = interiorPart ~= nil
			and interiorPart:IsA("BasePart")
			and interiorPart.CanCollide == false
			and interiorPart.CanTouch == false
			and interiorPart.CanQuery == false
			and interiorPart.CastShadow == false
			and interiorPart:GetAttribute("SectorRole") == "InteriorDetail"
			and interiorPart:FindFirstChildWhichIsA("Light") == nil
		if not partReady then
			ready = false
			expect(false, baseId .. " interior detail mismatch: " .. partName)
		end
	end
	return ready
end

local function layoutPartMatchesShape(instance: Instance?, shape: string): boolean
	if not instance then
		return false
	elseif shape == "Wedge" then
		return instance:IsA("WedgePart")
	elseif shape == "CornerWedge" then
		return instance:IsA("CornerWedgePart")
	elseif shape == "Cylinder" then
		return instance:IsA("Part") and instance.Shape == Enum.PartType.Cylinder
	end
	return instance:IsA("Part") and instance.Shape == Enum.PartType.Block
end

local function baseArchitectureDetailsReady(sector: Instance?, baseId: string): boolean
	if not sector or not sector:IsA("Folder") then
		return false
	end
	local liveCount = 0
	local liveWedgeCount = 0
	local ready = true
	for _, child in sector:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("SectorRole") == "ArchitectureDetail" then
			liveCount += 1
			if child:IsA("WedgePart") or child:IsA("CornerWedgePart") then
				liveWedgeCount += 1
			end
		end
	end
	if liveCount ~= BaseSectorLayout.PartBudget.ArchitectureDetailParts then
		ready = false
		expect(false, baseId .. " architecture detail count mismatch")
	end
	if liveWedgeCount ~= BaseSectorLayout.PartBudget.ArchitectureWedgeParts then
		ready = false
		expect(false, baseId .. " architecture wedge count mismatch")
	end
	for _, partName in BaseSectorLayout.ArchitectureDetailNames do
		local architecturePart = sector:FindFirstChild(partName)
		local expectedSpec = nil
		for _, partSpec in BaseSectorLayout.Parts do
			if partSpec.Name == partName then
				expectedSpec = partSpec
				break
			end
		end
		local shapeReady = expectedSpec ~= nil and layoutPartMatchesShape(architecturePart, expectedSpec.Shape)
		local partReady = architecturePart ~= nil
			and architecturePart:IsA("BasePart")
			and shapeReady
			and architecturePart.CanCollide == false
			and architecturePart.CanTouch == false
			and architecturePart.CanQuery == false
			and architecturePart.CastShadow == false
			and architecturePart:GetAttribute("SectorRole") == "ArchitectureDetail"
			and architecturePart:FindFirstChildWhichIsA("Light") == nil
		if not partReady then
			ready = false
			expect(false, baseId .. " architecture detail mismatch: " .. partName)
		end
	end
	return ready
end

local function battlefieldForwardDetailsReady(central: Instance): boolean
	local liveCount = 0
	local ready = true
	for _, baseData in Config.Bases do
		local approach = central:FindFirstChild("Approach_" .. baseData.Id)
		if not approach or not approach:IsA("Folder") then
			ready = false
			expect(false, "Central approach missing for forward detail: " .. baseData.Id)
		else
			for _, sideName in { "Left", "Right" } do
				for _, suffix in BattlefieldLayout.ForwardDetailNames do
					local detailName = sideName .. suffix
					local detail = approach:FindFirstChild(detailName)
					local partReady = detail ~= nil
						and detail:IsA("BasePart")
						and detail.Anchored
						and detail.CanCollide == false
						and detail.CanTouch == false
						and detail.CanQuery == false
						and detail.CastShadow == false
						and detail:GetAttribute("BattlefieldRole") == "ForwardDetail"
						and detail:FindFirstChildWhichIsA("Light") == nil
					if partReady then
						liveCount += 1
					else
						ready = false
						expect(false, "Unsafe or missing battlefield forward detail: " .. baseData.Id .. "/" .. detailName)
					end
				end
			end
		end
	end
	local expectedCount = BattlefieldLayout.SectorCopies * 2 * BattlefieldLayout.PartBudget.ForwardDetailPartsPerSide
	if liveCount ~= expectedCount then
		ready = false
		expect(false, "Central forward detail count mismatch")
	end
	resultFolder:SetAttribute("CentralForwardDetailCount", liveCount)
	return ready
end

local function battlefieldFrontlineSceneryReady(central: Instance): boolean
	local liveCount = 0
	local ready = true
	for _, baseData in Config.Bases do
		local approach = central:FindFirstChild("Approach_" .. baseData.Id)
		if not approach or not approach:IsA("Folder") then
			ready = false
			expect(false, "Central approach missing for frontline scenery: " .. baseData.Id)
		else
			for _, sideName in { "Left", "Right" } do
				for _, suffix in BattlefieldLayout.FrontlineSceneryDetailNames do
					local detailName = sideName .. suffix
					local detail = approach:FindFirstChild(detailName)
					local partReady = detail ~= nil
						and detail:IsA("BasePart")
						and detail.Anchored
						and detail.CanCollide == false
						and detail.CanTouch == false
						and detail.CanQuery == false
						and detail.CastShadow == false
						and detail:GetAttribute("BattlefieldRole") == "FrontlineSceneryDetail"
						and detail:FindFirstChildWhichIsA("Light") == nil
					if partReady then
						liveCount += 1
					else
						ready = false
						expect(false, "Unsafe or missing frontline scenery: " .. baseData.Id .. "/" .. detailName)
					end
				end
			end
		end
	end
	local expectedCount =
		BattlefieldLayout.SectorCopies * 2 * BattlefieldLayout.PartBudget.FrontlineSceneryPartsPerSide
	if liveCount ~= expectedCount then
		ready = false
		expect(false, "Central frontline scenery count mismatch")
	end
	resultFolder:SetAttribute("CentralFrontlineSceneryCount", liveCount)
	return ready
end

local function battlefieldRoadWearDetailsReady(central: Instance): boolean
	local liveCount = 0
	local ready = true
	for _, baseData in Config.Bases do
		local approach = central:FindFirstChild("Approach_" .. baseData.Id)
		if not approach or not approach:IsA("Folder") then
			ready = false
			expect(false, "Central approach missing for road-wear detail: " .. baseData.Id)
		else
			for _, detailName in BattlefieldLayout.RoadWearDetailNames do
				local detail = approach:FindFirstChild(detailName)
				local partReady = detail ~= nil
					and detail:IsA("BasePart")
					and detail.Anchored
					and detail.CanCollide == false
					and detail.CanTouch == false
					and detail.CanQuery == false
					and detail.CastShadow == false
					and detail.Material == Enum.Material.Ground
					and detail.Transparency > 0
					and detail.Transparency < 1
					and detail:GetAttribute("BattlefieldRole") == "RoadWearDetail"
					and detail:GetAttribute("VisualColorKey") == "EarthDark"
					and detail:FindFirstChildWhichIsA("Light") == nil
				if partReady then
					liveCount += 1
				else
					ready = false
					expect(false, "Unsafe or missing battlefield road-wear detail: " .. baseData.Id .. "/" .. detailName)
				end
			end
		end
	end
	local expectedCount = BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RoadWearDetailPartsPerCopy
	if liveCount ~= expectedCount then
		ready = false
		expect(false, "Central road-wear detail count mismatch")
	end
	resultFolder:SetAttribute("CentralRoadWearDetailCount", liveCount)
	return ready
end

local function battlefieldDamageDetailsReady(central: Instance): boolean
	local liveCount = 0
	local liveWedgeCount = 0
	local ready = true
	for _, baseData in Config.Bases do
		local approach = central:FindFirstChild("Approach_" .. baseData.Id)
		if not approach or not approach:IsA("Folder") then
			ready = false
			expect(false, "Central approach missing for battle-damage detail: " .. baseData.Id)
		else
			for _, sideName in { "Left", "Right" } do
				for _, suffix in BattlefieldLayout.BattleDamageDetailNames do
					local detailName = sideName .. suffix
					local detail = approach:FindFirstChild(detailName)
					local expectedSpec = nil
					for _, partSpec in BattlefieldLayout.SectorParts do
						if partSpec.Name == detailName then
							expectedSpec = partSpec
							break
						end
					end
					local partReady = detail ~= nil
						and detail:IsA("BasePart")
						and expectedSpec ~= nil
						and layoutPartMatchesShape(detail, expectedSpec.Shape)
						and detail.Anchored
						and detail.CanCollide == false
						and detail.CanTouch == false
						and detail.CanQuery == false
						and detail.CastShadow == false
						and detail:GetAttribute("BattlefieldRole") == "BattleDamageDetail"
						and detail:FindFirstChildWhichIsA("Light") == nil
					if partReady then
						liveCount += 1
						if detail:IsA("WedgePart") or detail:IsA("CornerWedgePart") then
							liveWedgeCount += 1
						end
					else
						ready = false
						expect(false, "Unsafe or missing battlefield damage detail: " .. baseData.Id .. "/" .. detailName)
					end
				end
			end
		end
	end
	local expectedCount =
		BattlefieldLayout.SectorCopies * 2 * BattlefieldLayout.PartBudget.BattleDamagePartsPerSide
	local expectedWedgeCount =
		BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.BattleDamageWedgePartsPerSector
	if liveCount ~= expectedCount then
		ready = false
		expect(false, "Central battle-damage detail count mismatch")
	end
	if liveWedgeCount ~= expectedWedgeCount then
		ready = false
		expect(false, "Central battle-damage wedge count mismatch")
	end
	resultFolder:SetAttribute("CentralBattleDamageDetailCount", liveCount)
	resultFolder:SetAttribute("CentralBattleDamageWedgeCount", liveWedgeCount)
	return ready
end

local function battlefieldRelayArchitectureReady(central: Instance): boolean
	local core = central:FindFirstChild("Core")
	if not core or not core:IsA("Folder") then
		return false
	end
	local liveCount = 0
	local liveWedgeCount = 0
	local ready = true
	for relayIndex = 1, BattlefieldLayout.SectorCopies do
		local prefix = "Relay" .. tostring(relayIndex)
		local radarDish = core:FindFirstChild(prefix .. "RadarDish")
		local dishReady = radarDish ~= nil
			and radarDish:IsA("Part")
			and radarDish.Shape == Enum.PartType.Cylinder
			and radarDish.CanCollide == false
			and radarDish.CanTouch == false
			and radarDish.CanQuery == false
			and radarDish:GetAttribute("BattlefieldRole") == "LandmarkDetail"
		if not dishReady then
			ready = false
			expect(false, "Relay radar dish is not a safe elliptical cylinder: " .. prefix)
		end
		for _, suffix in BattlefieldLayout.RelayArchitectureDetailNames do
			local detailName = prefix .. suffix
			local detail = core:FindFirstChild(detailName)
			local expectedSpec = nil
			for _, partSpec in BattlefieldLayout.CoreParts do
				if partSpec.Name == detailName then
					expectedSpec = partSpec
					break
				end
			end
			local partReady = detail ~= nil
				and detail:IsA("BasePart")
				and expectedSpec ~= nil
				and layoutPartMatchesShape(detail, expectedSpec.Shape)
				and detail.Anchored
				and detail.CanCollide == false
				and detail.CanTouch == false
				and detail.CanQuery == false
				and detail.CastShadow == false
				and detail:GetAttribute("BattlefieldRole") == "RelayArchitectureDetail"
				and detail:FindFirstChildWhichIsA("Light") == nil
			if partReady then
				liveCount += 1
				if detail:IsA("WedgePart") or detail:IsA("CornerWedgePart") then
					liveWedgeCount += 1
				end
			else
				ready = false
				expect(false, "Unsafe or missing relay architecture detail: " .. detailName)
			end
		end
	end
	local expectedCount =
		BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RelayArchitecturePartsPerCopy
	local expectedWedgeCount =
		BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RelayArchitectureWedgePartsPerCopy
	if liveCount ~= expectedCount then
		ready = false
		expect(false, "Central relay architecture detail count mismatch")
	end
	if liveWedgeCount ~= expectedWedgeCount then
		ready = false
		expect(false, "Central relay architecture wedge count mismatch")
	end
	resultFolder:SetAttribute("CentralRelayArchitectureDetailCount", liveCount)
	resultFolder:SetAttribute("CentralRelayArchitectureWedgeCount", liveWedgeCount)
	return ready
end

local function battlefieldRoadsideSceneryReady(central: Instance): boolean
	local liveCount = 0
	local liveWedgeCount = 0
	local ready = true
	for _, baseData in Config.Bases do
		local approach = central:FindFirstChild("Approach_" .. baseData.Id)
		if not approach or not approach:IsA("Folder") then
			ready = false
			expect(false, "Central approach missing for roadside scenery: " .. baseData.Id)
		else
			for _, sideName in { "Left", "Right" } do
				for _, suffix in BattlefieldLayout.RoadsideSceneryDetailNames do
					local detailName = sideName .. suffix
					local detail = approach:FindFirstChild(detailName)
					local expectedSpec = nil
					for _, partSpec in BattlefieldLayout.SectorParts do
						if partSpec.Name == detailName then
							expectedSpec = partSpec
							break
						end
					end
					local partReady = detail ~= nil
						and detail:IsA("BasePart")
						and expectedSpec ~= nil
						and layoutPartMatchesShape(detail, expectedSpec.Shape)
						and detail.Anchored
						and detail.CanCollide == false
						and detail.CanTouch == false
						and detail.CanQuery == false
						and detail.CastShadow == false
						and detail:GetAttribute("BattlefieldRole") == "RoadsideSceneryDetail"
						and detail:FindFirstChildWhichIsA("Light") == nil
					if partReady then
						liveCount += 1
						if detail:IsA("WedgePart") or detail:IsA("CornerWedgePart") then
							liveWedgeCount += 1
						end
					else
						ready = false
						expect(false, "Unsafe or missing roadside scenery: " .. baseData.Id .. "/" .. detailName)
					end
				end
			end
		end
	end
	local expectedCount =
		BattlefieldLayout.SectorCopies * 2 * BattlefieldLayout.PartBudget.RoadsideSceneryPartsPerSide
	local expectedWedgeCount =
		BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RoadsideSceneryWedgePartsPerSector
	if liveCount ~= expectedCount then
		ready = false
		expect(false, "Central roadside scenery count mismatch")
	end
	if liveWedgeCount ~= expectedWedgeCount then
		ready = false
		expect(false, "Central roadside scenery wedge count mismatch")
	end
	resultFolder:SetAttribute("CentralRoadsideSceneryCount", liveCount)
	resultFolder:SetAttribute("CentralRoadsideSceneryWedgeCount", liveWedgeCount)
	return ready
end

local function inspectVehicleVisualLod(vehicles, result)
	local actual = { CORE = 0, SECONDARY = 0, DETAIL = 0 }
	local expected = { CORE = 0, SECONDARY = 0, DETAIL = 0 }
	for _, vehicle in vehicles do
		local vehicleId = vehicle:GetAttribute("VehicleId")
		local vehicleType = vehicle:GetAttribute("VehicleType")
		local expectedByType = VehicleVisualLodSpec.ExpectedTierCounts[vehicleType]
		expect(expectedByType ~= nil, tostring(vehicleId) .. " vehicle LOD type missing")
		if expectedByType then
			for _, tier in VehicleVisualLodSpec.TierOrder do
				expected[tier] += expectedByType[tier]
			end
		end
		for _, descendant in vehicle:GetDescendants() do
			if descendant:IsA("BasePart")
				and typeof(descendant:GetAttribute("VisualColorKey")) == "string"
			then
				local lodTier = descendant:GetAttribute(VehicleVisualLodSpec.TierAttribute)
				local expectedLodTier = VehicleVisualLodSpec.ResolveTier(
					vehicleType,
					descendant:GetAttribute(VehicleVisualLodSpec.RoleAttribute),
					descendant.CanCollide,
					descendant.CanQuery,
					descendant:GetAttribute("FactionTint") == true
				)
				expect(
					descendant:GetAttribute(VehicleVisualLodSpec.VersionAttribute)
						== VehicleVisualLodSpec.Version,
					tostring(vehicleId) .. " vehicle LOD version mismatch: " .. descendant.Name
				)
				expect(
					VehicleVisualLodSpec.IsTier(lodTier) and lodTier == expectedLodTier,
					tostring(vehicleId) .. " unsafe vehicle LOD tier: " .. descendant.Name
				)
				if typeof(lodTier) == "string" and actual[lodTier] ~= nil then
					actual[lodTier] += 1
				end
			end
		end
	end
	local taggedPartCount = actual.CORE + actual.SECONDARY + actual.DETAIL
	local ready = Config.VehicleVisualLod == VehicleVisualLodSpec
		and actual.CORE == expected.CORE
		and actual.SECONDARY == expected.SECONDARY
		and actual.DETAIL == expected.DETAIL
	result:SetAttribute("VehicleVisualLodVersion", VehicleVisualLodSpec.Version)
	result:SetAttribute("VehicleVisualLodTaggedPartCount", taggedPartCount)
	result:SetAttribute("VehicleVisualLodCorePartCount", actual.CORE)
	result:SetAttribute("VehicleVisualLodSecondaryPartCount", actual.SECONDARY)
	result:SetAttribute("VehicleVisualLodDetailPartCount", actual.DETAIL)
	result:SetAttribute("VehicleVisualLodReady", ready)
	return ready
end

local function inspectJetControlSurfaces(vehicle, vehicleId, result)
	local ready = vehicle:GetAttribute("JetControlSurfacePolicyVersion")
			== JetVisualSpec.ControlSurfacePolicyVersion
		and vehicle:GetAttribute("JetControlSurfaceMode") == JetVisualSpec.ControlSurfaceMode
		and vehicle:GetAttribute("JetControlSurfaceCount") == JetVisualSpec.ControlSurfaceCount
		and vehicle:GetAttribute("JetControlSurfaceReady") == true
		and vehicle:GetAttribute("JetControlSurfaceInputFresh") == false
		and vehicle:GetAttribute("JetControlSurfaceLastCode") == "OK"
		and vehicle:GetAttribute("LeftElevonDegrees") == 0
		and vehicle:GetAttribute("RightElevonDegrees") == 0
		and vehicle:GetAttribute("LeftElevonTargetDegrees") == 0
		and vehicle:GetAttribute("RightElevonTargetDegrees") == 0
	expect(ready, tostring(vehicleId) .. " jet control-surface startup metadata mismatch")

	local partCount = 0
	local names = {}
	for _, descendant in vehicle:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute("VehicleVisualRole") == "ControlSurface" then
			partCount += 1
			names[descendant.Name] = true
			local expectedSide = if descendant.Name == JetVisualSpec.ControlSurfaceNames.Left
				then "LEFT"
				elseif descendant.Name == JetVisualSpec.ControlSurfaceNames.Right then "RIGHT"
				else nil
			local partReady = expectedSide ~= nil
				and descendant:GetAttribute("JetControlSurfaceDynamic") == true
				and descendant:GetAttribute("JetControlSurfaceSide") == expectedSide
				and descendant:GetAttribute("JetControlSurfacePolicyVersion")
					== JetVisualSpec.ControlSurfacePolicyVersion
				and descendant:GetAttribute("JetControlSurfaceHinge") == "FORWARD_EDGE"
				and not descendant.CanCollide
				and not descendant.CanTouch
				and not descendant.CanQuery
				and not descendant.CastShadow
				and descendant:FindFirstChildWhichIsA("Light") == nil
			expect(partReady, tostring(vehicleId) .. " unsafe jet control surface: " .. descendant.Name)
			ready = ready and partReady
		end
	end
	local identityReady = partCount == JetVisualSpec.ControlSurfaceCount
		and names[JetVisualSpec.ControlSurfaceNames.Left] == true
		and names[JetVisualSpec.ControlSurfaceNames.Right] == true
	expect(identityReady, tostring(vehicleId) .. " jet control-surface identity/count mismatch")
	result:SetAttribute(
		"JetControlSurfaceVehicleCount",
		(result:GetAttribute("JetControlSurfaceVehicleCount") or 0) + 1
	)
	result:SetAttribute(
		"JetControlSurfacePartCount",
		(result:GetAttribute("JetControlSurfacePartCount") or 0) + partCount
	)
	result:SetAttribute(
		"JetControlSurfaceReady",
		result:GetAttribute("JetControlSurfaceReady") == true and ready and identityReady
	)
end

local function inspectJetBoarding(vehicle, vehicleId, result)
	local boardingAnchor = vehicle:FindFirstChild(JetVisualSpec.BoardingPromptAnchorName)
	local boardingPrompt = boardingAnchor and boardingAnchor:FindFirstChild("EnterVehicle")
	local boardingMarker = boardingAnchor and boardingAnchor:FindFirstChild("JetBoardingMarker")
	local boardingMarkerLabel = boardingMarker and boardingMarker:FindFirstChild("Label")
	local boardingBeaconLight = boardingAnchor and boardingAnchor:FindFirstChild("JetBoardingBeaconLight")
	local metadataReady =
		vehicle:GetAttribute("JetDetailRevision") == JetVisualSpec.DetailRevision
		and vehicle:GetAttribute("JetCockpitPresentationVersion") == JetVisualSpec.CockpitPresentationVersion
		and vehicle:GetAttribute("JetBoardingPolicyVersion") == JetVisualSpec.BoardingPolicyVersion
		and vehicle:GetAttribute("JetBoardingPromptAnchorName") == JetVisualSpec.BoardingPromptAnchorName
		and vehicle:GetAttribute("JetBoardingPromptMaxDistance") == JetVisualSpec.BoardingPromptMaxDistance
		and vehicle:GetAttribute("JetBoardingMarkerPolicyVersion") == JetVisualSpec.BoardingMarkerPolicyVersion
		and vehicle:GetAttribute("JetBoardingMarkerMaxDistance") == JetVisualSpec.BoardingMarkerMaxDistance
		and vehicle:GetAttribute("JetBoardingMarkerLightRange") == JetVisualSpec.BoardingMarkerLightRange
		and vehicle:GetAttribute("JetBoardingRoutePolicyVersion") == JetVisualSpec.BoardingRoutePolicyVersion
		and vehicle:GetAttribute("JetBoardingRouteCount") == #JetVisualSpec.BoardingRouteOrder
		and vehicle:GetAttribute("JetBoardingApproachX") == JetVisualSpec.BoardingApproachOffset[1]
		and vehicle:GetAttribute("JetBoardingApproachY") == JetVisualSpec.BoardingApproachOffset[2]
		and vehicle:GetAttribute("JetBoardingApproachZ") == JetVisualSpec.BoardingApproachOffset[3]
		and vehicle:GetAttribute("JetParkedCollisionMode") == "FUSELAGE_ONLY"
		and vehicle:GetAttribute("JetFlightSweepMode") == "FULL_SILHOUETTE"
		and vehicle:GetAttribute("JetTakeoffClearancePolicyVersion")
			== JetVisualSpec.TakeoffClearancePolicyVersion
		and vehicle:GetAttribute("JetMinimumTakeoffSweepClearance")
			== JetVisualSpec.MinimumTakeoffSweepClearance
	expect(metadataReady, tostring(vehicleId) .. " jet boarding policy metadata mismatch")

	local anchorReady = boardingAnchor ~= nil
		and boardingAnchor:IsA("BasePart")
		and boardingAnchor:GetAttribute("VehicleVisualRole") == "BoardingStep"
		and not boardingAnchor.CanCollide
		and not boardingAnchor.CanQuery
	local promptObjectReady = boardingPrompt ~= nil
		and boardingPrompt:IsA("ProximityPrompt")
		and boardingPrompt.Parent == boardingAnchor
		and math.abs(boardingPrompt.MaxActivationDistance - JetVisualSpec.BoardingPromptMaxDistance) <= 0.001
		and not boardingPrompt.RequiresLineOfSight
	local markerReady = boardingMarker ~= nil
		and boardingMarker:IsA("BillboardGui")
		and math.abs(boardingMarker.MaxDistance - JetVisualSpec.BoardingMarkerMaxDistance) <= 0.001
		and boardingMarkerLabel ~= nil
		and boardingMarkerLabel:IsA("TextLabel")
		and boardingMarkerLabel.Text == JetVisualSpec.BoardingMarkerText
	local beaconReady = boardingBeaconLight ~= nil
		and boardingBeaconLight:IsA("PointLight")
		and math.abs(boardingBeaconLight.Range - JetVisualSpec.BoardingMarkerLightRange) <= 0.001
		and math.abs(boardingBeaconLight.Brightness - JetVisualSpec.BoardingMarkerLightBrightness) <= 0.001
	expect(anchorReady, tostring(vehicleId) .. " jet external boarding step collision/query contract failed")
	expect(promptObjectReady, tostring(vehicleId) .. " jet external boarding prompt object contract failed")
	expect(markerReady, tostring(vehicleId) .. " jet external boarding marker contract failed")
	expect(beaconReady, tostring(vehicleId) .. " jet external boarding beacon contract failed")
	local promptReady = anchorReady and promptObjectReady and markerReady and beaconReady
	expect(promptReady, tostring(vehicleId) .. " jet boarding prompt is not reachable from the external step")

	local approachReady = false
	if boardingAnchor and boardingAnchor:IsA("BasePart") then
		local approach = JetVisualSpec.BoardingApproachOffset
		local worldApproach = vehicle:GetPivot():PointToWorldSpace(Vector3.new(
			approach[1],
			approach[2],
			approach[3]
		))
		approachReady =
			(worldApproach - boardingAnchor.Position).Magnitude <= JetVisualSpec.BoardingPromptMaxDistance - 1
	end
	expect(approachReady, tostring(vehicleId) .. " jet boarding approach is outside prompt range")

	local routesReady = true
	for _, routeName in JetVisualSpec.BoardingRouteOrder do
		local routeReady, routeCode = JetVisualSpec.validateBoardingRoute(JetVisualSpec.BoardingRoutes[routeName])
		expect(
			routeReady and routeCode == "OK",
			string.format("%s jet boarding route %s blocked: %s", tostring(vehicleId), routeName, routeCode)
		)
		routesReady = routesReady and routeReady and routeCode == "OK"
	end
	local ready = metadataReady and promptReady and approachReady and routesReady
	if ready then
		result:SetAttribute(
			"JetBoardingRouteReadyCount",
			(result:GetAttribute("JetBoardingRouteReadyCount") or 0) + 1
		)
	end
	return ready
end

local function inspectBaseJetAccess(baseData, model, result)
	local staticReady, staticCode = BaseSectorLayout.ValidateJetAccessRoute(BaseSectorLayout.JetAccessRoute)
	expect(staticReady and staticCode == "OK", baseData.Id .. " static jet access route failed: " .. staticCode)

	local guideCount = 0
	local guideNames = {}
	local sector = model:FindFirstChild("BaseSector")
	if sector and sector:IsA("Folder") then
		for _, child in sector:GetChildren() do
			if child:IsA("BasePart") and child:GetAttribute("SectorRole") == "JetAccessGuide" then
				guideCount += 1
				guideNames[child.Name] = true
			end
		end
	end
	local guidesReady = guideCount == BaseSectorLayout.PartBudget.JetAccessGuideParts
	for _, guideName in BaseSectorLayout.JetAccessGuideNames do
		guidesReady = guidesReady and guideNames[guideName] == true
	end
	expect(guidesReady, baseData.Id .. " jet access guides are missing")

	local metadataReady =
		model:GetAttribute("JetAccessRoutePolicyVersion") == BaseSectorLayout.JetAccessRoutePolicyVersion
		and model:GetAttribute("JetAccessRoutePointCount") == #BaseSectorLayout.JetAccessRoute
		and model:GetAttribute("JetAccessGuidePartCount") == #BaseSectorLayout.JetAccessGuideNames
	expect(metadataReady, baseData.Id .. " jet access metadata mismatch")

	local exclusions = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclusions, player.Character)
		end
	end
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = exclusions
	overlapParams.RespectCanCollide = true
	local boxSize = Vector3.new(
		BaseSectorLayout.JetAccessCharacterRadius * 2,
		BaseSectorLayout.JetAccessCharacterHalfHeight * 2,
		BaseSectorLayout.JetAccessCharacterRadius * 2
	)
	local baseCFrame = CFrame.lookAt(baseData.Position, Vector3.zero)
	local routeClear = true
	local sampleCount = 0
	for index = 2, #BaseSectorLayout.JetAccessRoute do
		local startSpec = BaseSectorLayout.JetAccessRoute[index - 1]
		local endSpec = BaseSectorLayout.JetAccessRoute[index]
		local startPoint = Vector3.new(startSpec[1], startSpec[2], startSpec[3])
		local endPoint = Vector3.new(endSpec[1], endSpec[2], endSpec[3])
		local segment = endPoint - startPoint
		local steps = math.max(1, math.ceil(segment.Magnitude / BaseSectorLayout.JetAccessSampleSpacing))
		for stepIndex = 0, steps do
			local alpha = stepIndex / steps
			local worldPoint = baseCFrame:PointToWorldSpace(startPoint:Lerp(endPoint, alpha))
			local blockers = Workspace:GetPartBoundsInBox(CFrame.new(worldPoint), boxSize, overlapParams)
			sampleCount += 1
			if #blockers > 0 then
				routeClear = false
				local blocker = blockers[1]
				expect(
					false,
					string.format(
						"%s jet access blocked at segment %d/%d by %s",
						baseData.Id,
						index - 1,
						stepIndex,
						blocker:GetFullName()
					)
				)
				break
			end
		end
		if not routeClear then
			break
		end
	end
	if routeClear then
		result:SetAttribute(
			"JetAccessWorldRouteBaseCount",
			(result:GetAttribute("JetAccessWorldRouteBaseCount") or 0) + 1
		)
	end
	result:SetAttribute(
		"JetAccessWorldRouteSampleCount",
		(result:GetAttribute("JetAccessWorldRouteSampleCount") or 0) + sampleCount
	)
	return staticReady and guidesReady and metadataReady and routeClear
end

local function infantryDamageFeedbackContractReady()
	local event = InfantryDamageFeedbackSpec.ResolveDamageEvent(100, 78, 100)
	local flash = InfantryDamageFeedbackSpec.ResolveVisualState(
		78,
		100,
		false,
		false,
		0,
		event.FlashIntensity,
		0
	)
	local lowHealth = InfantryDamageFeedbackSpec.ResolveVisualState(
		20,
		100,
		false,
		false,
		InfantryDamageFeedbackSpec.FlashDurationSeconds + 1,
		0,
		0
	)
	local dead = InfantryDamageFeedbackSpec.ResolveVisualState(0, 100, false, true, 0, 1, 0)
	local direction = InfantryDamageFeedbackSpec.ResolveDirection(
		0,
		0,
		0,
		-10,
		0,
		-1,
		1,
		0
	)
	local edges = InfantryDamageFeedbackSpec.ResolveEdgeState(flash, direction)
	return Config.InfantryDamageFeedback == InfantryDamageFeedbackSpec
		and InfantryDamageFeedbackSpec.Version == 2
		and InfantryDamageFeedbackSpec.Mode == "SERVER_DIRECTION_CLIENT_COSMETIC"
		and InfantryDamageFeedbackSpec.EdgeFrameCount == 4
		and InfantryDamageFeedbackSpec.LowHealthThreshold == 0.3
		and InfantryDamageFeedbackSpec.DirectionSignalVersion == 1
		and InfantryDamageFeedbackSpec.DirectionSignalMode == "SERVER_TO_TARGET_ONLY"
		and InfantryDamageFeedbackSpec.DirectionSignalWindowSeconds == 0.75
		and InfantryDamageFeedbackSpec.DirectionLeakScale == 0.12
		and event.Valid
		and event.Damaged
		and event.Damage == 22
		and flash.Valid
		and flash.Active
		and flash.Code == "FLASH"
		and lowHealth.Valid
		and lowHealth.Active
		and lowHealth.Code == "LOW_HEALTH"
		and dead.Valid
		and not dead.Active
		and dead.Code == "DEAD"
		and direction.Valid
		and direction.Directional
		and direction.Code == "FRONT"
		and direction.DominantEdge == "TOP"
		and edges.Valid
		and edges.Directional
		and edges.TopIntensity > edges.BottomIntensity
end

local function inspectDamageFeedbackSignal(gameState, remotes, result)
	local remote = remotes:FindFirstChild("DamageFeedback")
	local ready = remote ~= nil
		and remote:IsA("RemoteEvent")
		and gameState:GetAttribute("DamageFeedbackSignalReady") == true
		and gameState:GetAttribute("DamageFeedbackSignalVersion")
			== InfantryDamageFeedbackSpec.DirectionSignalVersion
		and gameState:GetAttribute("DamageFeedbackSignalMode")
			== InfantryDamageFeedbackSpec.DirectionSignalMode
		and gameState:GetAttribute("DamageFeedbackSignalsSent") == 0
	result:SetAttribute("InfantryDamageFeedbackDirectionReady", ready)
	result:SetAttribute(
		"InfantryDamageFeedbackDirectionSignalVersion",
		InfantryDamageFeedbackSpec.DirectionSignalVersion
	)
	result:SetAttribute(
		"InfantryDamageFeedbackDirectionSignalMode",
		InfantryDamageFeedbackSpec.DirectionSignalMode
	)
	result:SetAttribute(
		"InfantryDamageFeedbackDirectionSignalWindowSeconds",
		InfantryDamageFeedbackSpec.DirectionSignalWindowSeconds
	)
	result:SetAttribute(
		"InfantryDamageFeedbackDirectionLeakScale",
		InfantryDamageFeedbackSpec.DirectionLeakScale
	)
	result:SetAttribute(
		"InfantryDamageFeedbackDirectionSignalsSent",
		gameState:GetAttribute("DamageFeedbackSignalsSent")
	)
	return ready
end

local function runChecks()
	local runtime, gameState, remotes, basesState = waitForBootstrap()
	resultFolder:SetAttribute("ServerStarted", runtime ~= nil and gameState ~= nil and remotes ~= nil)
	expect(runtime ~= nil, "Workspace.TriFrontRuntime missing after " .. tostring(BOOT_TIMEOUT_SECONDS) .. "s")
	expect(gameState ~= nil, "ReplicatedStorage.GameState missing after " .. tostring(BOOT_TIMEOUT_SECONDS) .. "s")
	expect(remotes ~= nil, "ReplicatedStorage.Remotes missing after " .. tostring(BOOT_TIMEOUT_SECONDS) .. "s")
	if not runtime or not gameState or not remotes or not basesState then
		return
	end

	local ground = runtime:FindFirstChild("Ground")
	expect(
		ground ~= nil
			and ground:IsA("BasePart")
			and ground.Size == Vector3.new(Config.Map.HalfSize * 2, Config.Map.GroundThickness, Config.Map.HalfSize * 2)
			and math.abs(ground.Position.Y + Config.Map.GroundThickness * 0.5) <= 0.01,
		"Runtime ground geometry mismatch"
	)
	local roads = {}
	for _, child in runtime:GetChildren() do
		if child:IsA("BasePart") and child.Name == "Road" then
			table.insert(roads, child)
		end
	end
	expect(#roads == #Config.Bases, "Runtime must have one road per base")
	resultFolder:SetAttribute("RoadCount", #roads)
	local matchedRoads = {}
	for _, road in roads do
		expect(
			math.abs(road.Size.X - WorldGeometrySpec.Road.Width) <= 0.01
				and math.abs(road.Size.Y - WorldGeometrySpec.Road.Thickness) <= 0.01
				and math.abs(road.Position.Y - WorldGeometrySpec.Road.CenterY) <= 0.01,
			"Road dimensions or height mismatch"
		)
		local bestBaseId = nil
		local bestBaseData = nil
		local bestDistance = math.huge
		for _, baseData in Config.Bases do
			local expectedMidpoint = Vector3.new(baseData.Position.X * 0.5, WorldGeometrySpec.Road.CenterY, baseData.Position.Z * 0.5)
			local midpointDistance = (road.Position - expectedMidpoint).Magnitude
			if midpointDistance < bestDistance then
				bestDistance = midpointDistance
				bestBaseId = baseData.Id
				bestBaseData = baseData
			end
		end
		expect(bestBaseId ~= nil and bestDistance <= 0.05 and not matchedRoads[bestBaseId], "Road midpoint/base mapping mismatch")
		if bestBaseId then
			matchedRoads[bestBaseId] = true
		end
		if bestBaseData then
			local expectedLength = Vector2.new(bestBaseData.Position.X, bestBaseData.Position.Z).Magnitude
			local expectedLook = (Vector3.new(0, WorldGeometrySpec.Road.CenterY, 0) - road.Position).Unit
			expect(math.abs(road.Size.Z - expectedLength) <= 0.05, "Road length mismatch: " .. bestBaseData.Id)
			expect(road.CFrame.LookVector:Dot(expectedLook) >= 0.9999, "Road orientation mismatch: " .. bestBaseData.Id)
			expect(road.CFrame.UpVector:Dot(Vector3.yAxis) >= 0.9999, "Road roll mismatch: " .. bestBaseData.Id)
			expect(
				(Vector2.new(road.Position.X * 2, road.Position.Z * 2) - Vector2.new(bestBaseData.Position.X, bestBaseData.Position.Z)).Magnitude <= 0.05,
				"Road endpoints mismatch: " .. bestBaseData.Id
			)
		end
	end

	local central = runtime:FindFirstChild("CentralFort")
	expect(central ~= nil and central:IsA("Folder"), "CentralFort missing")
	if central and central:IsA("Folder") then
		local destructibleFolder = central:FindFirstChild("DestructibleCover")
		local expectedParts = #BattlefieldLayout.CoreParts + #BattlefieldLayout.SectorParts * BattlefieldLayout.SectorCopies
		local partCount = 0
		local collidableCount = 0
		local queryableCount = 0
		local shadowCasterCount = 0
		local lightCount = 0
		local relayDetailCount = 0
		local wreckDetailCount = 0
		local approachAccentCount = 0
		local roadWearDetailCount = 0
		local frontlineSceneryCount = 0
		for _, descendant in central:GetDescendants() do
			if descendant:IsA("BasePart") and not (destructibleFolder and descendant:IsDescendantOf(destructibleFolder)) then
				partCount += 1
				if descendant.CanCollide then
					collidableCount += 1
				end
				if descendant.CanQuery then
					queryableCount += 1
				end
				if descendant.CastShadow then
					shadowCasterCount += 1
				end
				expect(descendant.Anchored, "Central battlefield part is not anchored: " .. descendant.Name)
				expect(not descendant.CanTouch, "Central battlefield part can touch: " .. descendant.Name)
				local battlefieldRole = descendant:GetAttribute("BattlefieldRole")
				expect(typeof(battlefieldRole) == "string", "Central battlefield part missing role: " .. descendant.Name)
				if battlefieldRole == "RelayDetail" then
					relayDetailCount += 1
					expect(
						not descendant.CanCollide and not descendant.CanQuery and not descendant.CastShadow,
						"Central relay detail affects gameplay: " .. descendant.Name
					)
				elseif battlefieldRole == "WreckDetail" then
					wreckDetailCount += 1
					expect(
						not descendant.CanCollide
							and not descendant.CanQuery
							and not descendant.CastShadow
							and descendant.Material == Enum.Material.Metal,
						"Central wreck detail affects gameplay or uses wrong material: " .. descendant.Name
					)
				elseif battlefieldRole == "ApproachAccent" then
					approachAccentCount += 1
					expect(
						not descendant.CanCollide
							and not descendant.CanQuery
							and not descendant.CastShadow
							and descendant.Material == Enum.Material.Metal
							and descendant:GetAttribute("FactionAccent") == true
							and descendant:GetAttribute("VisualColorKey") == "Team"
							and descendant:FindFirstChildWhichIsA("Light") == nil,
						"Central approach accent affects gameplay or lost its team presentation: " .. descendant.Name
					)
				elseif battlefieldRole == "RoadWearDetail" then
					roadWearDetailCount += 1
					expect(
						not descendant.CanCollide
							and not descendant.CanQuery
							and not descendant.CastShadow
							and descendant.Material == Enum.Material.Ground
							and descendant.Transparency > 0
							and descendant.Transparency < 1
							and descendant:GetAttribute("VisualColorKey") == "EarthDark"
							and descendant:FindFirstChildWhichIsA("Light") == nil,
						"Central road-wear detail affects gameplay or lost its presentation: " .. descendant.Name
					)
				elseif battlefieldRole == "FrontlineSceneryDetail" then
					frontlineSceneryCount += 1
					expect(
						not descendant.CanCollide
							and not descendant.CanQuery
							and not descendant.CastShadow
							and descendant:FindFirstChildWhichIsA("Light") == nil,
						"Central frontline scenery affects gameplay: " .. descendant.Name
					)
				end
			elseif descendant:IsA("PointLight") and descendant.Name == "BattlefieldLight" then
				lightCount += 1
				expect(not descendant.Shadows, "Central battlefield light must not cast shadows")
			end
		end
		expect(central:GetAttribute("LayoutVersion") == BattlefieldLayout.Version, "Central battlefield layout version mismatch")
		expect(central:GetAttribute("SectorCopies") == BattlefieldLayout.SectorCopies, "Central battlefield sector count mismatch")
		expect(partCount == expectedParts and central:GetAttribute("PartCount") == expectedParts, "Central battlefield part count mismatch")
		expect(collidableCount == central:GetAttribute("CollidablePartCount"), "Central battlefield collidable count mismatch")
		expect(queryableCount == central:GetAttribute("QueryablePartCount"), "Central battlefield query count mismatch")
		expect(shadowCasterCount == central:GetAttribute("ShadowCasterCount"), "Central battlefield shadow count mismatch")
		expect(lightCount == central:GetAttribute("LightCount"), "Central battlefield light count mismatch")
		expect(partCount == BattlefieldLayout.PartBudget.Maximum, "Central battlefield detail budget mismatch")
		expect(collidableCount <= BattlefieldLayout.PartBudget.MaximumCollidable, "Central battlefield exceeds collision budget")
		expect(queryableCount <= BattlefieldLayout.PartBudget.MaximumQueryable, "Central battlefield exceeds query budget")
		expect(shadowCasterCount <= BattlefieldLayout.PartBudget.MaximumShadowCasters, "Central battlefield exceeds shadow budget")
		expect(lightCount <= BattlefieldLayout.PartBudget.MaximumLights, "Central battlefield exceeds light budget")
		local battlefieldBudgetExactReady = collidableCount == BattlefieldLayout.PartBudget.ExpectedCollidable
			and queryableCount == BattlefieldLayout.PartBudget.ExpectedQueryable
			and shadowCasterCount == BattlefieldLayout.PartBudget.ExpectedShadowCasters
			and lightCount == BattlefieldLayout.PartBudget.ExpectedLights
		expect(collidableCount == BattlefieldLayout.PartBudget.ExpectedCollidable, "Central battlefield collidable audit drifted")
		expect(queryableCount == BattlefieldLayout.PartBudget.ExpectedQueryable, "Central battlefield query audit drifted")
		expect(shadowCasterCount == BattlefieldLayout.PartBudget.ExpectedShadowCasters, "Central battlefield shadow audit drifted")
		expect(lightCount == BattlefieldLayout.PartBudget.ExpectedLights, "Central battlefield light audit drifted")
		resultFolder:SetAttribute("CentralPartCount", partCount)
		resultFolder:SetAttribute("BattlefieldLayoutVersion", BattlefieldLayout.Version)
		resultFolder:SetAttribute("CentralRelayDetailCount", relayDetailCount)
		resultFolder:SetAttribute("CentralWreckDetailCount", wreckDetailCount)
		resultFolder:SetAttribute("CentralApproachAccentCount", approachAccentCount)
		resultFolder:SetAttribute("BattlefieldForwardDetailReady", battlefieldForwardDetailsReady(central))
		resultFolder:SetAttribute(
			"BattlefieldFrontlineSceneryReady",
			battlefieldFrontlineSceneryReady(central)
		)
		local roadWearDetailReady = battlefieldRoadWearDetailsReady(central)
		resultFolder:SetAttribute("BattlefieldRoadWearDetailReady", roadWearDetailReady)
		resultFolder:SetAttribute("BattlefieldDamageDetailReady", battlefieldDamageDetailsReady(central))
		resultFolder:SetAttribute("BattlefieldRelayArchitectureReady", battlefieldRelayArchitectureReady(central))
		resultFolder:SetAttribute("BattlefieldRoadsideSceneryReady", battlefieldRoadsideSceneryReady(central))
		local approachAccentReady = true
		local exactApproachAccentCount = 0
		local core = central:FindFirstChild("Core")
		expect(
			relayDetailCount == BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RelayDetailPartsPerCopy,
			"Central relay detail count mismatch"
		)
		expect(
			wreckDetailCount
				== BattlefieldLayout.SectorCopies * 2 * BattlefieldLayout.PartBudget.WreckDetailPartsPerWreck,
			"Central wreck detail count mismatch"
		)
		expect(
			roadWearDetailCount
				== BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RoadWearDetailPartsPerCopy,
			"Central road-wear role count mismatch"
		)
		expect(
			frontlineSceneryCount
				== BattlefieldLayout.SectorCopies
					* 2
					* BattlefieldLayout.PartBudget.FrontlineSceneryPartsPerSide,
			"Central frontline scenery role count mismatch"
		)
		for relayIndex = 1, BattlefieldLayout.SectorCopies do
			for _, suffix in BattlefieldLayout.RelayDetailNames do
				local detailName = "Relay" .. tostring(relayIndex) .. suffix
				local detail = core and core:FindFirstChild(detailName)
				expect(
					detail ~= nil
						and detail:IsA("BasePart")
						and detail:GetAttribute("BattlefieldRole") == "RelayDetail"
						and not detail.CanCollide
						and not detail.CanQuery
						and not detail.CastShadow
						and detail:FindFirstChildWhichIsA("Light") == nil,
					"Unsafe or missing central relay detail: " .. detailName
				)
			end
		end
		for _, baseData in Config.Bases do
			local approach = central:FindFirstChild("Approach_" .. baseData.Id)
			expect(approach ~= nil and approach:IsA("Folder"), "Central approach missing: " .. baseData.Id)
			for _, sideName in { "Left", "Right" } do
				for _, suffix in { "WreckInnerTrack", "WreckOuterTrack", "WreckGunBarrel" } do
					local detailName = sideName .. suffix
					local detail = approach and approach:FindFirstChild(detailName)
					expect(
						detail ~= nil
							and detail:IsA("BasePart")
							and detail:GetAttribute("BattlefieldRole") == "WreckDetail"
							and detail.Material == Enum.Material.Metal
							and not detail.CanCollide
							and not detail.CanQuery
							and not detail.CastShadow,
						"Unsafe or missing battlefield wreck detail: " .. baseData.Id .. "/" .. detailName
					)
				end
			end
			local teamData = Config.TeamById[baseData.InitialTeamId]
			local folderReady = approach ~= nil
				and approach:IsA("Folder")
				and approach:GetAttribute("AccentOwnerTeamId") == baseData.InitialTeamId
				and approach:GetAttribute("AccentPartCount") == BattlefieldLayout.PartBudget.ApproachAccentPartsPerCopy
				and approach:GetAttribute("AccentOwnerMode") == "CURRENT_BASE_OWNER"
			if not folderReady then
				approachAccentReady = false
				expect(false, "Central approach accent folder contract failed: " .. baseData.Id)
			end
			for _, accentName in BattlefieldLayout.ApproachAccentNames do
				local accent = approach and approach:FindFirstChild(accentName)
				local accentReady = accent ~= nil
					and accent:IsA("BasePart")
					and accent.Anchored
					and accent:GetAttribute("BattlefieldRole") == "ApproachAccent"
					and accent:GetAttribute("FactionAccent") == true
					and accent:GetAttribute("VisualColorKey") == "Team"
					and teamData ~= nil
					and accent.Color == teamData.Color
					and accent.Material == Enum.Material.Metal
					and not accent.CanCollide
					and not accent.CanTouch
					and not accent.CanQuery
					and not accent.CastShadow
					and accent:FindFirstChildWhichIsA("Light") == nil
				if accentReady then
					exactApproachAccentCount += 1
				else
					approachAccentReady = false
					expect(false, "Unsafe or missing central approach accent: " .. baseData.Id .. "/" .. accentName)
				end
			end
		end
		local expectedApproachAccentCount =
			BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.ApproachAccentPartsPerCopy
		if approachAccentCount ~= expectedApproachAccentCount
			or exactApproachAccentCount ~= expectedApproachAccentCount
		then
			approachAccentReady = false
			expect(false, "Central approach accent count mismatch")
		end
		resultFolder:SetAttribute("BattlefieldApproachAccentReady", approachAccentReady)
		resultFolder:SetAttribute("CentralReady", partCount == expectedParts
			and collidableCount <= BattlefieldLayout.PartBudget.MaximumCollidable
			and queryableCount <= BattlefieldLayout.PartBudget.MaximumQueryable
			and lightCount <= BattlefieldLayout.PartBudget.MaximumLights
			and battlefieldBudgetExactReady
			and resultFolder:GetAttribute("BattlefieldForwardDetailReady") == true
			and roadWearDetailReady
			and resultFolder:GetAttribute("BattlefieldDamageDetailReady") == true
			and resultFolder:GetAttribute("BattlefieldRelayArchitectureReady") == true
			and resultFolder:GetAttribute("BattlefieldRoadsideSceneryReady") == true
			and approachAccentReady)
		local centerPad = core and core:FindFirstChild("CenterPad")
		expect(
			centerPad ~= nil
				and centerPad:IsA("BasePart")
				and centerPad.Shape == Enum.PartType.Cylinder
				and math.abs(centerPad.Position.Y + centerPad.Size.X * 0.5 - BattlefieldLayout.DrivingSurfaceTop) <= 0.01
				and WorldGeometrySpec.Road.TopY - BattlefieldLayout.DrivingSurfaceTop > 0
				and WorldGeometrySpec.Road.TopY - BattlefieldLayout.DrivingSurfaceTop <= 0.05,
			"Central driving surface is not road-height"
		)
		expect(
			centerPad ~= nil
				and centerPad:IsA("BasePart")
				and math.abs(centerPad.CFrame.RightVector:Dot(Vector3.yAxis)) >= 0.9999,
			"CenterPad cylinder axis mismatch"
		)

		local exclusion = {}
		if ground then
			table.insert(exclusion, ground)
		end
		for _, road in roads do
			table.insert(exclusion, road)
		end
		if centerPad then
			table.insert(exclusion, centerPad)
		end
		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		overlapParams.FilterDescendantsInstances = exclusion
		overlapParams.RespectCanCollide = true
		for _, baseData in Config.Bases do
			local approach = central:FindFirstChild("Approach_" .. baseData.Id)
			expect(approach ~= nil and approach:IsA("Folder") and approach:GetAttribute("BaseId") == baseData.Id, "Central approach missing: " .. baseData.Id)
			local flatTarget = Vector3.new(baseData.Position.X, 0, baseData.Position.Z)
			local sectorCFrame = CFrame.lookAt(Vector3.zero, flatTarget)
			local laneLength = math.abs(BattlefieldLayout.SectorFarZ - BattlefieldLayout.SectorNearZ)
			local laneCenterZ = (BattlefieldLayout.SectorFarZ + BattlefieldLayout.SectorNearZ) * 0.5
			local laneCenterY = WorldGeometrySpec.Road.TopY
				+ TankVisualSpec.GroundClearance
				+ TankVisualSpec.CollisionEnvelopeOffset[2]
			local laneCFrame = sectorCFrame * CFrame.new(0, laneCenterY, laneCenterZ)
			local blockers = Workspace:GetPartBoundsInBox(
				laneCFrame,
				Vector3.new(
					BattlefieldLayout.TankLaneHalfWidth * 2 - 0.5,
					TankVisualSpec.CollisionEnvelope[2],
					laneLength
				),
				overlapParams
			)
			expect(#blockers == 0, "Central tank lane blocked: " .. baseData.Id)
		end
	end

	local destructibles = central and central:FindFirstChild("DestructibleCover")
	local destructionState = gameState:FindFirstChild("Destructibles")
	local expectedCoverCount = #Config.Bases * #Config.Destruction.ApproachOffsets
	local coverCount = 0
	local coverPartCount = 0
	local stateCount = if destructionState then #destructionState:GetChildren() else 0
	if destructibles and destructibles:IsA("Folder") then
		for _, cover in destructibles:GetChildren() do
			if cover:IsA("Model") then
				coverCount += 1
				local id = cover:GetAttribute("DestructibleId")
				local state = typeof(id) == "string" and destructionState and destructionState:FindFirstChild(id) or nil
				expect(cover:GetAttribute("MaxHealth") == Config.Destruction.MaxHealth, "Destructible max health mismatch")
				expect(cover:GetAttribute("Destroyed") == false, "Destructible must start intact")
				expect(state ~= nil and state:GetAttribute("Health") == Config.Destruction.MaxHealth, "Destructible state mismatch")
				expect(state ~= nil and state:GetAttribute("Destroyed") == cover:GetAttribute("Destroyed"), "Destructible destroyed replication mismatch")
				expect(state ~= nil and state:GetAttribute("Revision") == cover:GetAttribute("Revision"), "Destructible revision replication mismatch")
				for _, descendant in cover:GetDescendants() do
					if descendant:IsA("BasePart") then
						coverPartCount += 1
						expect(descendant.Anchored and descendant.CanCollide and descendant.CanQuery and not descendant.CanTouch, "Intact destructible part flags mismatch")
						expect(descendant:GetAttribute("DestructibleId") == id, "Destructible part id mismatch")
					end
				end
			end
		end
	end
	local destructionReady = typeof(Config.Destruction) == "table"
		and Config.Destruction.Version == 1
		and coverCount == expectedCoverCount
		and coverCount <= Config.Destruction.PartBudget.MaximumCovers
		and coverPartCount == Config.Destruction.PartBudget.MaximumParts
		and coverPartCount <= Config.Destruction.PartBudget.MaximumParts
		and stateCount == coverCount
		and gameState:GetAttribute("DestructionCoverCount") == expectedCoverCount
	resultFolder:SetAttribute("DestructionVersion", Config.Destruction.Version)
	resultFolder:SetAttribute("DestructionCoverCount", coverCount)
	resultFolder:SetAttribute("DestructionReady", destructionReady)
	expect(destructionReady, "Destruction runtime config/service failed")
	expect(runtime:FindFirstChild("FieldCover", true) == nil, "Legacy FieldCover geometry still exists")

	local teamCount = 0
	local expectedTeamIds = { [1] = true, [2] = true, [3] = true }
	local seenTeamIds = {}
	for _, teamData in Config.Teams do
		local team = Teams:FindFirstChild(teamData.Key)
		if team and team:IsA("Team") then
			teamCount += 1
			expect(expectedTeamIds[teamData.Id] == true and not seenTeamIds[teamData.Id], "Unexpected or duplicate faction id")
			seenTeamIds[teamData.Id] = true
			expect(team:GetAttribute("FactionId") == teamData.Id, teamData.Key .. " FactionId mismatch")
			expect(team.TeamColor == BrickColor.new(teamData.BrickColor), teamData.Key .. " TeamColor mismatch")
		else
			fail("Team missing: " .. teamData.Key)
		end
	end
	resultFolder:SetAttribute("TeamCount", teamCount)
	resultFolder:SetAttribute("TeamsReady", teamCount == 3 and #Config.Teams == 3)

	local loadoutCount = 0
	local loadoutIds = {}
	local loadoutHotkeys = {}
	local viewmodelProfiles = {}
	local viewmodelPartCount = 0
	local worldWeaponProfiles = {}
	local worldWeaponPartCount = 0
	local freeLoadoutCount = 0
	local lockedLoadoutCount = 0
	local expectedLoadoutIds = { ASSAULT = true, SUPPORT = true, MARKSMAN = true }
	for _, loadout in Config.Loadouts do
		loadoutCount += 1
		expect(expectedLoadoutIds[loadout.Id] == true, "Unexpected release loadout id: " .. tostring(loadout.Id))
		expect(not loadoutIds[loadout.Id], "Duplicate loadout id: " .. tostring(loadout.Id))
		expect(not loadoutHotkeys[loadout.Hotkey], "Duplicate loadout hotkey: " .. tostring(loadout.Hotkey))
		expect(Config.LoadoutById[loadout.Id] == loadout, "LoadoutById identity mismatch: " .. tostring(loadout.Id))
		expect(Config.LoadoutByHotkey[loadout.Hotkey] == loadout, "LoadoutByHotkey identity mismatch: " .. tostring(loadout.Id))
		local unlock = Config.Shop.ResolveLoadoutUnlock(loadout.Id)
		if loadout.Free == true then
			freeLoadoutCount += 1
			expect(loadout.UnlockItemId == nil and unlock == nil, "Free loadout has a shop unlock: " .. tostring(loadout.Id))
		else
			lockedLoadoutCount += 1
			expect(
				unlock ~= nil and unlock.Id == loadout.UnlockItemId and unlock.LoadoutId == loadout.Id,
				"Locked loadout shop mapping mismatch: " .. tostring(loadout.Id)
			)
		end
		expect(loadout.Weapon.FireMode == "Auto" or loadout.Weapon.FireMode == "Semi", "Invalid fire mode: " .. tostring(loadout.Id))
		local viewmodel = RifleViewmodelSpec.ResolveProfile(loadout.ViewmodelProfile)
		expect(viewmodel ~= nil, "Loadout viewmodel profile missing: " .. tostring(loadout.Id))
		if viewmodel then
			expect(viewmodel.WeaponName == loadout.WeaponName, "Loadout/viewmodel weapon name mismatch: " .. tostring(loadout.Id))
			expect(not viewmodelProfiles[viewmodel.Id], "Duplicate loadout viewmodel profile: " .. tostring(viewmodel.Id))
			expect(#viewmodel.Parts <= RifleViewmodelSpec.PartBudget, "Viewmodel part budget exceeded: " .. tostring(viewmodel.Id))
			viewmodelProfiles[viewmodel.Id] = true
			viewmodelPartCount += #viewmodel.Parts
		end
		local worldWeapon = Config.WorldWeaponVisual.ResolveProfile(loadout.Id)
		expect(worldWeapon ~= nil, "Loadout world weapon profile missing: " .. tostring(loadout.Id))
		if worldWeapon then
			expect(worldWeapon.WeaponName == loadout.WeaponName, "Loadout/world weapon name mismatch: " .. tostring(loadout.Id))
			expect(viewmodel ~= nil and worldWeapon.Silhouette == viewmodel.Silhouette, "World weapon/viewmodel silhouette mismatch: " .. tostring(loadout.Id))
			expect(not worldWeaponProfiles[worldWeapon.Id], "Duplicate world weapon profile: " .. tostring(worldWeapon.Id))
			expect(#worldWeapon.Parts <= Config.WorldWeaponVisual.PartBudget, "World weapon part budget exceeded: " .. tostring(worldWeapon.Id))
			worldWeaponProfiles[worldWeapon.Id] = true
			worldWeaponPartCount += #worldWeapon.Parts
		end
		loadoutIds[loadout.Id] = true
		loadoutHotkeys[loadout.Hotkey] = true
	end
	local loadoutsReady = loadoutCount == 3
		and Config.LoadoutById[Config.DefaultLoadoutId] ~= nil
		and Config.LoadoutById.ASSAULT ~= nil
		and Config.LoadoutById.SUPPORT ~= nil
		and Config.LoadoutById.MARKSMAN ~= nil
		and Config.LoadoutById.ASSAULT.Weapon.VehicleDamageMultiplier == 0.25
		and Config.LoadoutById.SUPPORT.Weapon.Damage == 22
		and Config.LoadoutById.SUPPORT.Weapon.HeadshotMultiplier == 1.5
		and Config.LoadoutById.SUPPORT.Weapon.FireInterval == 0.09
		and Config.LoadoutById.SUPPORT.Weapon.VehicleDamageMultiplier == 0.24
		and Config.LoadoutById.MARKSMAN.Weapon.VehicleDamageMultiplier == 0.28
		and Config.LoadoutById.MARKSMAN.Weapon.Damage == 47
		and Config.LoadoutById.MARKSMAN.Weapon.HeadshotMultiplier == 1.6
		and Config.LoadoutById.MARKSMAN.Weapon.FireInterval == 0.6
		and RifleViewmodelSpec.Version == 5
		and #RifleViewmodelSpec.ProfileOrder == 3
		and viewmodelPartCount == 120
	local infantryVehicleTtk = buildInfantryVehicleTtkSnapshot()
	loadoutsReady = loadoutsReady and infantryVehicleTtk.Ready
	local falloffCatalogValid, falloffCatalogCode = InfantryDamageFalloffSpec.ValidateCatalog(Config.Loadouts)
	local assaultFalloff = InfantryDamageFalloffSpec.ResolveMultiplier("ASSAULT", 600)
	local supportFalloff = InfantryDamageFalloffSpec.ResolveMultiplier("SUPPORT", 500)
	local marksmanFalloff = InfantryDamageFalloffSpec.ResolveMultiplier("MARKSMAN", 1000)
	local damageFalloffReady = Config.InfantryDamageFalloff == InfantryDamageFalloffSpec
		and InfantryDamageFalloffSpec.Version == 1
		and InfantryDamageFalloffSpec.Curve == "LINEAR"
		and #InfantryDamageFalloffSpec.ProfileOrder == 3
		and falloffCatalogValid
		and falloffCatalogCode == "OK"
		and assaultFalloff == 0.65
		and supportFalloff == 0.70
		and marksmanFalloff == 0.75
		and gameState:GetAttribute("DamageFalloffReady") == true
		and gameState:GetAttribute("DamageFalloffVersion") == InfantryDamageFalloffSpec.Version
		and gameState:GetAttribute("DamageFalloffCurve") == InfantryDamageFalloffSpec.Curve
		and gameState:GetAttribute("DamageFalloffProfileCount") == #InfantryDamageFalloffSpec.ProfileOrder
	local worldWeaponsReady = Config.WorldWeaponVisual.Version == 7
		and Config.WorldWeaponVisual.SourceViewmodelVersion == RifleViewmodelSpec.Version
		and #Config.WorldWeaponVisual.ProfileOrder == 3
		and worldWeaponPartCount == 108
		and Config.WorldWeaponVisual.PartBudget == 36
		and Config.WorldWeaponVisual.JointBudget == 36
		and Config.WorldWeaponVisual.MaxVisibleRemoteWeapons == 16
		and Config.WorldWeaponVisual.ShotVisual.ProtocolVersion == 1
		and Config.WorldWeaponVisual.ShotVisual.AttachmentName == "MuzzleAttachment"
		and Config.WorldWeaponVisual.ShotVisual.EmitterName == "MuzzleFlash"
		and Config.WorldWeaponVisual.ShotVisual.LightName == "MuzzleLight"
		and Config.WorldWeaponVisual.ShotVisual.ParticleCountByQuality.LOW == 1
		and Config.WorldWeaponVisual.ShotVisual.LightBrightnessByQuality.LOW == 0
		and Config.WorldWeaponVisual.AcceptsShotIdentity(-1, -1, "ASSAULT", "ASSAULT")
		and not Config.WorldWeaponVisual.AcceptsShotIdentity(-1, -2, "ASSAULT", "ASSAULT")
		and Config.WorldWeaponVisual.ShouldUseShotMuzzleOrigin(-1, -1, "ASSAULT", "ASSAULT", 12)
		and not Config.WorldWeaponVisual.ShouldUseShotMuzzleOrigin(-1, -1, "ASSAULT", "ASSAULT", 12.01)
		and worldWeaponMotionContractReady()
		and worldWeaponSupportPoseContractReady()
	local lowQuality = PerformanceQualitySpec.ResolveProfile("LOW")
	local balancedQuality = PerformanceQualitySpec.ResolveProfile("BALANCED")
	local highQuality = PerformanceQualitySpec.ResolveProfile("HIGH")
	local qualityDowngrade = PerformanceQualitySpec.Evaluate("HIGH", 30, 2, 0, 0)
	local performanceQualityReady = Config.PerformanceQuality == PerformanceQualitySpec
		and PerformanceQualitySpec.Version == 3
		and #PerformanceQualitySpec.ProfileOrder == 3
		and PerformanceQualitySpec.AcceptanceWindowSampleCount == 60
		and PerformanceQualitySpec.AcceptanceMaximumFrameDeltaSeconds == 1
		and PerformanceQualitySpec.AcceptanceMinimumAverageFps == 42
		and PerformanceQualitySpec.AcceptanceMinimumP10Fps == 30
		and typeof(PerformanceQualitySpec.EvaluateAcceptance) == "function"
		and lowQuality ~= nil and balancedQuality ~= nil and highQuality ~= nil
		and lowQuality.WorldWeaponMaxVisible == 6
		and balancedQuality.WorldWeaponMaxVisible == 10
		and highQuality.WorldWeaponMaxVisible == Config.WorldWeaponVisual.MaxVisibleRemoteWeapons
		and lowQuality.WorldWeaponMaxDistance < highQuality.WorldWeaponMaxDistance
		and lowQuality.DustRateScale == 0.35
		and highQuality.DustRateScale == 1
		and lowQuality.WorldEffectRateScale == 0.4
		and balancedQuality.WorldEffectRateScale == 0.7
		and highQuality.WorldEffectRateScale == 1
		and PerformanceQualitySpec.ResolveWorldEffectRate(120, "LOW") == 48
		and PerformanceQualitySpec.ResolveWorldEffectRate(120, "BALANCED") == 84
		and PerformanceQualitySpec.ResolveWorldEffectRate(120, "HIGH") == 120
		and PerformanceQualitySpec.ResolveInitialProfile("TOUCH", 640, 360).Id == "BALANCED"
		and qualityDowngrade.Changed == true
		and qualityDowngrade.ProfileId == "BALANCED"
	resultFolder:SetAttribute("LoadoutCount", loadoutCount)
	resultFolder:SetAttribute("FreeLoadoutCount", freeLoadoutCount)
	resultFolder:SetAttribute("LockedLoadoutCount", lockedLoadoutCount)
	expect(freeLoadoutCount == 1 and lockedLoadoutCount == 2, "Weapon unlock progression count mismatch")
	resultFolder:SetAttribute("LoadoutsReady", loadoutsReady)
	resultFolder:SetAttribute("InfantryVehicleTtkReady", infantryVehicleTtk.Ready)
	resultFolder:SetAttribute("AssaultTankTtkSeconds", infantryVehicleTtk.AssaultTankTime or 0)
	resultFolder:SetAttribute("AssaultJetTtkSeconds", infantryVehicleTtk.AssaultJetTime or 0)
	resultFolder:SetAttribute("SupportTankTtkSeconds", infantryVehicleTtk.SupportTankTime or 0)
	resultFolder:SetAttribute("SupportJetTtkSeconds", infantryVehicleTtk.SupportJetTime or 0)
	resultFolder:SetAttribute("MarksmanTankTtkSeconds", infantryVehicleTtk.MarksmanTankTime or 0)
	resultFolder:SetAttribute("MarksmanJetTtkSeconds", infantryVehicleTtk.MarksmanJetTime or 0)
	resultFolder:SetAttribute(
		"DmrSkillRewardReady",
		Config.LoadoutById.MARKSMAN.Weapon.Damage == 47
			and Config.LoadoutById.MARKSMAN.Weapon.HeadshotMultiplier == 1.6
			and Config.LoadoutById.MARKSMAN.Weapon.FireInterval == 0.6
	)
	resultFolder:SetAttribute("DmrFullDamageBodyShots", 3)
	resultFolder:SetAttribute("DmrFullDamageHeadShots", 2)
	resultFolder:SetAttribute("DmrFullDamageBodyTtkSeconds", 1.2)
	resultFolder:SetAttribute("DmrFullDamageHeadTtkSeconds", 0.6)
	resultFolder:SetAttribute("DmrHeadshotDamage", 75.2)
	resultFolder:SetAttribute("DmrMinimumBodyDamage", 35.25)
	resultFolder:SetAttribute("DmrMinimumHeadshotDamage", 56.4)
	resultFolder:SetAttribute("DamageFalloffReady", damageFalloffReady)
	resultFolder:SetAttribute("DamageFalloffVersion", InfantryDamageFalloffSpec.Version)
	resultFolder:SetAttribute("DamageFalloffProfileCount", #InfantryDamageFalloffSpec.ProfileOrder)
	resultFolder:SetAttribute("DamageFalloffAssaultMinimumPercent", math.round((assaultFalloff or 0) * 100))
	resultFolder:SetAttribute("DamageFalloffSupportMinimumPercent", math.round((supportFalloff or 0) * 100))
	resultFolder:SetAttribute("DamageFalloffMarksmanMinimumPercent", math.round((marksmanFalloff or 0) * 100))
	resultFolder:SetAttribute("ViewmodelVersion", RifleViewmodelSpec.Version)
	resultFolder:SetAttribute("ViewmodelProfileCount", #RifleViewmodelSpec.ProfileOrder)
	resultFolder:SetAttribute("ViewmodelPartCount", viewmodelPartCount)
	resultFolder:SetAttribute("WorldWeaponVersion", Config.WorldWeaponVisual.Version)
	resultFolder:SetAttribute("WorldWeaponProfileCount", #Config.WorldWeaponVisual.ProfileOrder)
	resultFolder:SetAttribute("WorldWeaponPartCount", worldWeaponPartCount)
	resultFolder:SetAttribute("WorldWeaponVisibleCap", Config.WorldWeaponVisual.MaxVisibleRemoteWeapons)
	resultFolder:SetAttribute("WorldWeaponShotVisualVersion", Config.WorldWeaponVisual.ShotVisual.ProtocolVersion)
	resultFolder:SetAttribute("WorldWeaponMotionVersion", Config.WorldWeaponVisual.Motion.Version)
	resultFolder:SetAttribute("WorldWeaponMotionReady", worldWeaponsReady)
	resultFolder:SetAttribute("WorldWeaponSupportPoseVersion", Config.WorldWeaponVisual.SupportPose.Version)
	resultFolder:SetAttribute("WorldWeaponSupportPoseReady", worldWeaponSupportPoseContractReady())
	resultFolder:SetAttribute("WorldWeaponsReady", worldWeaponsReady)
	resultFolder:SetAttribute("SoldierVisualReady", soldierVisualContractReady())
	resultFolder:SetAttribute("SoldierVisualVersion", Config.SoldierVisual.Version)
	resultFolder:SetAttribute(
		"SoldierVisualStandardPartCount",
		Config.SoldierVisual.ResolveProfile("ARMOR_STANDARD").PartCount
	)
	resultFolder:SetAttribute(
		"SoldierVisualReinforcedPartCount",
		Config.SoldierVisual.ResolveProfile("ARMOR_REINFORCED").PartCount
	)
	resultFolder:SetAttribute("PerformanceQualityReady", performanceQualityReady)
	resultFolder:SetAttribute("PerformanceQualityVersion", PerformanceQualitySpec.Version)
	resultFolder:SetAttribute("PerformanceQualityProfileCount", #PerformanceQualitySpec.ProfileOrder)
	resultFolder:SetAttribute("PerformanceQualityLowWeaponCap", if lowQuality then lowQuality.WorldWeaponMaxVisible else 0)
	resultFolder:SetAttribute("PerformanceQualityLowDustScale", if lowQuality then lowQuality.DustRateScale else 0)
	expect(loadoutsReady, "Infantry loadout runtime config failed")
	expect(damageFalloffReady, "Infantry damage falloff runtime config failed")
	expect(worldWeaponsReady, "World weapon runtime config failed")
	expect(soldierVisualContractReady(), "Soldier visual runtime config failed")
	expect(performanceQualityReady, "Performance quality runtime config failed")
	local minimumBaseDistance = math.huge
	for firstIndex = 1, #Config.Bases - 1 do
		for secondIndex = firstIndex + 1, #Config.Bases do
			minimumBaseDistance = math.min(
				minimumBaseDistance,
				(Config.Bases[firstIndex].Position - Config.Bases[secondIndex].Position).Magnitude
			)
		end
	end
	local releaseEvaluation = ReleaseBalanceSpec.Evaluate({
		Loadouts = Config.Loadouts,
		Shop = Config.Shop,
		Vehicles = Config.Vehicles,
		VehicleAbilities = Config.VehicleAbilities,
		VehicleDamageStates = Config.VehicleDamageStates,
		Economy = Config.Economy,
		EconomyProgression = Config.EconomyProgression,
		Monetization = Config.Monetization,
		PersistenceHealth = Config.PersistenceHealth,
		MovementIntegrity = Config.MovementIntegrity,
		MinimumBaseDistance = minimumBaseDistance,
		InfantryDamageFalloff = Config.InfantryDamageFalloff,
		VehicleLicenseMaxDeploymentsPerRound = Config.Shop.VehicleLicenseMaxDeploymentsPerRound,
		RoundMaximumSeconds = Config.Round.MaximumSeconds,
	})
	local releaseContractReady = Config.ReleaseBalance == ReleaseBalanceSpec
		and releaseEvaluation.Mode == "SOURCE_CONTRACT_ONLY"
		and releaseEvaluation.Code == "SOURCE_PASS_REVIEW_REQUIRED"
		and releaseEvaluation.HardLimitsPassed == true
		and releaseEvaluation.ProductionReady == false
		and releaseEvaluation.DefenderCount == 6
		and releaseEvaluation.InfantryMatchupCount == 18
		and releaseEvaluation.VehicleMatchupCount == 4
		and #releaseEvaluation.FindingCodes == 9
		and #releaseEvaluation.ViolationCodes == 0
		and releaseEvaluation.MinimumReinforcedHealth == 120
		and Config.EconomyProgression.Version == 1
		and releaseEvaluation.EconomyProgressionRowCount == 8
		and releaseEvaluation.EconomyFirstUpgradeActiveSeconds == 360
		and releaseEvaluation.EconomyMaximumPaidActiveSeconds == 1440
		and releaseEvaluation.EconomyMaximumEliminations == 6
		and releaseEvaluation.EconomyReserveRoundCredits == 6
		and Config.Vehicles.Tank.Damage == 115
		and releaseEvaluation.MinimumReinforcedHealth - Config.Vehicles.Tank.Damage == 5
		and Config.Economy.Events.BASE_CAPTURE.Credits == 25
		and Config.Economy.Events.ROUND_WIN.Credits == 10
		and Config.Shop.Items.WEAPON_MG60.Cost == 35
		and Config.Economy.Events.BASE_CAPTURE.Credits + Config.Economy.Events.ROUND_WIN.Credits
			== Config.Shop.Items.WEAPON_MG60.Cost
	resultFolder:SetAttribute("ReleaseContractMode", releaseEvaluation.Mode)
	resultFolder:SetAttribute("ReleaseHardLimitsPassed", releaseEvaluation.HardLimitsPassed)
	resultFolder:SetAttribute("ReleaseProductionReady", releaseEvaluation.ProductionReady)
	resultFolder:SetAttribute("ReleaseFindingCount", #releaseEvaluation.FindingCodes)
	resultFolder:SetAttribute("ReleaseDefenderCount", releaseEvaluation.DefenderCount)
	resultFolder:SetAttribute("ReleaseInfantryMatchupCount", releaseEvaluation.InfantryMatchupCount)
	resultFolder:SetAttribute("ReleaseVehicleMatchupCount", releaseEvaluation.VehicleMatchupCount)
	resultFolder:SetAttribute("EconomyProgressionReady", releaseEvaluation.EconomyProgressionRowCount == 8)
	resultFolder:SetAttribute("EconomyProgressionRowCount", releaseEvaluation.EconomyProgressionRowCount)
	resultFolder:SetAttribute("EconomyFirstUpgradeActiveSeconds", releaseEvaluation.EconomyFirstUpgradeActiveSeconds)
	resultFolder:SetAttribute("EconomyMaximumPaidActiveSeconds", releaseEvaluation.EconomyMaximumPaidActiveSeconds)
	resultFolder:SetAttribute("EconomyMaximumEliminations", releaseEvaluation.EconomyMaximumEliminations)
	resultFolder:SetAttribute("EconomyReserveRoundCredits", releaseEvaluation.EconomyReserveRoundCredits)
	resultFolder:SetAttribute("FactionLoadoutCatalogCount", teamCount * loadoutCount)
	resultFolder:SetAttribute("ReleaseContractReady", releaseContractReady)
	resultFolder:SetAttribute("ProductionEnvironmentVersion", Config.ProductionEnvironment.Version)
	resultFolder:SetAttribute("ProductionEnvironmentConfigured", Config.ProductionEnvironment.ExpectedUniverseId ~= 0)
	resultFolder:SetAttribute("ProductionEnvironmentReady", productionEnvironmentContractReady())
	resultFolder:SetAttribute("ProductionEnvironmentCode", Config.ProductionEnvironment.Resolve(
		game.GameId,
		game.PlaceId,
		Config.ProductionEnvironment.ExpectedUniverseId,
		Config.ProductionEnvironment.AllowedPlaceIds
	).Code)
	resultFolder:SetAttribute("ArmorVehicleBalanceReady", releaseContractReady)
	resultFolder:SetAttribute("SupportWeaponDamage", Config.LoadoutById.SUPPORT.Weapon.Damage)
	resultFolder:SetAttribute(
		"SupportVehicleDamageMultiplier",
		Config.LoadoutById.SUPPORT.Weapon.VehicleDamageMultiplier
	)
	resultFolder:SetAttribute("SupportStandardBodyShotsMaximum", 5)
	resultFolder:SetAttribute("SupportReinforcedBodyShotsMaximum", 6)
	resultFolder:SetAttribute("TankInfantryDamage", Config.Vehicles.Tank.Damage)
	resultFolder:SetAttribute(
		"TankReinforcedSurvivalHealth",
		releaseEvaluation.MinimumReinforcedHealth - Config.Vehicles.Tank.Damage
	)
	expect(teamCount * loadoutCount == 9, "Three-faction loadout source catalog is not 3x3")
	expect(
		releaseContractReady,
		"Release source contract failed: " .. table.concat(releaseEvaluation.ViolationCodes, ",")
	)
	expect(productionEnvironmentContractReady(), "Production environment contract failed")

	local advantageMultipliers = Config.Capture.AdvantageMultipliers
	local baseAdvantageReady = typeof(advantageMultipliers) == "table"
		and #advantageMultipliers == 3
		and advantageMultipliers[1] == 1
		and advantageMultipliers[2] > advantageMultipliers[1]
		and advantageMultipliers[3] > advantageMultipliers[2]
		and advantageMultipliers[3] <= 1.6
	resultFolder:SetAttribute("BaseAdvantageReady", baseAdvantageReady)
	expect(baseAdvantageReady, "Base capture advantage multiplier contract failed")

	local economyEventCount = 0
	local economyEventIds = {}
	local economyCounters = {}
	local opponentFirst = Config.Economy.ResolveOpponentContribution(-1, 0, 0, 100, "ELIMINATION", 0)
	local opponentSecond = Config.Economy.ResolveOpponentContribution(
		opponentFirst.WindowStartedAt,
		opponentFirst.RewardedEliminations,
		opponentFirst.TrustedDamage,
		101,
		"ELIMINATION",
		0
	)
	local opponentThird = Config.Economy.ResolveOpponentContribution(
		opponentSecond.WindowStartedAt,
		opponentSecond.RewardedEliminations,
		opponentSecond.TrustedDamage,
		102,
		"ELIMINATION",
		0
	)
	local opponentDamageFull = Config.Economy.ResolveOpponentContribution(-1, 0, 0, 100, "DAMAGE", 250)
	local opponentDamageBlocked = Config.Economy.ResolveOpponentContribution(
		opponentDamageFull.WindowStartedAt,
		opponentDamageFull.RewardedEliminations,
		opponentDamageFull.TrustedDamage,
		101,
		"DAMAGE",
		1
	)
	local occupiedTankRewardCredits =
		Config.Economy.Events.ELIMINATION.Credits + Config.Economy.Events.TANK_DESTROY.Credits
	local vehicleRewardShareReady = Config.Economy.Events.ELIMINATION.Credits == 10
		and Config.Economy.Events.TANK_DESTROY.Credits == 10
		and Config.Shop.Items.VEHICLE_TANK_LICENSE.Cost == 40
		and occupiedTankRewardCredits == Config.Shop.Items.VEHICLE_TANK_LICENSE.Cost * 0.5
	local economyReady = typeof(Config.Economy) == "table"
		and typeof(Config.Economy.Events) == "table"
		and typeof(Config.Economy.EventOrder) == "table"
		and typeof(Config.Economy.Salary) == "table"
		and typeof(Config.Economy.StartingCredits) == "number"
		and Config.Economy.StartingCredits >= 0
		and Config.Economy.StartingCredits == math.floor(Config.Economy.StartingCredits)
	if economyReady then
		for _, eventId in Config.Economy.EventOrder do
			local reward = Config.Economy.Events[eventId]
			economyEventCount += 1
			expect(not economyEventIds[eventId], "Duplicate economy event id: " .. tostring(eventId))
			economyEventIds[eventId] = true
			expect(reward ~= nil, "Economy reward missing: " .. tostring(eventId))
			if reward then
				expect(typeof(reward.Score) == "number" and reward.Score >= 0 and reward.Score == math.floor(reward.Score), "Invalid economy score: " .. tostring(eventId))
				expect(typeof(reward.Credits) == "number" and reward.Credits >= 0 and reward.Credits == math.floor(reward.Credits), "Invalid economy Credits: " .. tostring(eventId))
				expect(typeof(reward.CounterAttribute) == "string" and reward.CounterAttribute ~= "", "Invalid economy counter: " .. tostring(eventId))
				expect(not economyCounters[reward.CounterAttribute], "Duplicate economy counter: " .. tostring(reward.CounterAttribute))
				economyCounters[reward.CounterAttribute] = true
			end
		end
		economyReady = economyEventCount == 11
			and Config.Economy.Activity.Version == 1
			and Config.Economy.Activity.MovementEligible == false
			and Config.Economy.Activity.RoundRewardRequiresTrustedActivity == true
			and #Config.Economy.Activity.TrustedSourceOrder == 8
			and Config.Economy.IsTrustedActivitySource("DAMAGE") == true
			and Config.Economy.IsTrustedActivitySource("CAPTURE_COMPLETE") == true
			and Config.Economy.IsTrustedActivitySource("INFANTRY_MOVEMENT") == false
			and Config.Economy.IsTrustedActivitySource("VEHICLE_ENTER") == false
			and Config.Economy.IsTrustedActivitySource("VEHICLE_ABILITY") == false
			and Config.Economy.IsTrustedActivitySource("VEHICLE_TRAVEL") == false
			and Config.Economy.OpponentContribution.Version == 1
			and Config.Economy.OpponentContribution.Scope == "ATTACKER_VICTIM_ROUND"
			and Config.Economy.OpponentContribution.SuppressionMode == "ECONOMY_ONLY"
			and Config.Economy.OpponentContribution.WindowSeconds == 120
			and Config.Economy.OpponentContribution.MaxRewardedEliminations == 2
			and Config.Economy.OpponentContribution.MaxTrustedDamage == 250
			and opponentFirst.Accepted == true
			and opponentFirst.RewardedEliminations == 1
			and opponentSecond.Accepted == true
			and opponentSecond.RewardedEliminations == 2
			and opponentThird.Accepted == false
			and opponentThird.Code == "ELIMINATION_SUPPRESSED"
			and opponentDamageFull.Accepted == true
			and opponentDamageFull.TrustedDamage == 250
			and opponentDamageBlocked.Accepted == false
			and opponentDamageBlocked.Code == "DAMAGE_SUPPRESSED"
			and Config.Economy.ResolveSalaryStatus(true, false, true, "DAMAGE", 0, 20) == "EARNING"
			and Config.Economy.ResolveSalaryStatus(true, false, true, "INFANTRY_MOVEMENT", 0, 20) == "AFK"
			and Config.Economy.VehicleDestroyEventByType.Tank == "TANK_DESTROY"
			and Config.Economy.VehicleDestroyEventByType.Jet == "JET_DESTROY"
			and vehicleRewardShareReady
			and Config.Economy.Events.BASE_CAPTURE.Credits == 25
			and Config.Economy.Events.ROUND_WIN.Credits == 10
			and Config.Shop.Items.WEAPON_MG60.Cost == 35
			and Config.Economy.Events.BASE_CAPTURE.Credits + Config.Economy.Events.ROUND_WIN.Credits
				== Config.Shop.Items.WEAPON_MG60.Cost
			and Config.Economy.Events.SPOT_ASSIST.Score == 40
			and Config.Economy.Events.SPOT_ASSIST.Credits == 4
			and Config.Economy.Events.REVIVE.Score == 75
			and Config.Economy.Events.REVIVE.Credits == 7
			and Config.Economy.Events.FIELD_SUPPLY.Score == 50
			and Config.Economy.Events.FIELD_SUPPLY.Credits == 5
			and Config.Economy.Events.RESERVE_STIPEND.Score == 0
			and Config.Economy.Events.RESERVE_STIPEND.Credits == 2
			and Config.Economy.ReserveStipend.IntervalSeconds == 300
			and Config.Economy.ReserveStipend.MaxPerRound == 3
			and Config.Economy.CanGrantReserveStipend(2) == true
			and Config.Economy.CanGrantReserveStipend(3) == false
			and Config.Economy.FieldSupplyRewardCapPerDeployment == 3
			and Config.Economy.CanGrantFieldSupplyReward(2) == true
			and Config.Economy.CanGrantFieldSupplyReward(3) == false
			and gameState:GetAttribute("ReserveStipendReady") == true
			and gameState:GetAttribute("ReserveStipendIntervalSeconds") == 300
			and gameState:GetAttribute("ReserveStipendRoundCap") == 3
			and gameState:GetAttribute("FieldSupplyRewardCapPerDeployment") == 3
			and gameState:GetAttribute("SalaryActivityVersion") == 1
			and gameState:GetAttribute("SalaryMovementEligible") == false
			and gameState:GetAttribute("SalaryTrustedSourceCount") == 8
			and gameState:GetAttribute("SalaryTrustedRequired") == true
			and gameState:GetAttribute("RoundRewardTrustedRequired") == true
			and gameState:GetAttribute("OpponentContributionReady") == true
			and gameState:GetAttribute("OpponentContributionVersion") == 1
			and gameState:GetAttribute("OpponentContributionWindowSeconds") == 120
			and gameState:GetAttribute("OpponentContributionMaxRewardedEliminations") == 2
			and gameState:GetAttribute("OpponentContributionMaxTrustedDamage") == 250
			and gameState:GetAttribute("OpponentContributionRewardsAdjusted") == true
			and typeof(gameState:GetAttribute("OpponentContributionRound")) == "number"
			and typeof(gameState:GetAttribute("OpponentContributionEvaluationTotal")) == "number"
			and typeof(gameState:GetAttribute("OpponentContributionSuppressedTotal")) == "number"
			and Config.Economy.Salary.IntervalSeconds > 0
			and Config.Economy.Salary.ActivityGraceSeconds > 0
			and Config.Economy.Salary.SampleSeconds > 0
	end
	resultFolder:SetAttribute("EconomyEventCount", economyEventCount)
	resultFolder:SetAttribute("SalaryActivityVersion", Config.Economy.Activity.Version)
	resultFolder:SetAttribute("SalaryMovementEligible", Config.Economy.Activity.MovementEligible)
	resultFolder:SetAttribute("SalaryTrustedSourceCount", #Config.Economy.Activity.TrustedSourceOrder)
	resultFolder:SetAttribute("OpponentContributionVersion", Config.Economy.OpponentContribution.Version)
	resultFolder:SetAttribute("OpponentContributionWindowSeconds", Config.Economy.OpponentContribution.WindowSeconds)
	resultFolder:SetAttribute(
		"OpponentContributionMaxRewardedEliminations",
		Config.Economy.OpponentContribution.MaxRewardedEliminations
	)
	resultFolder:SetAttribute("OpponentContributionMaxTrustedDamage", Config.Economy.OpponentContribution.MaxTrustedDamage)
	resultFolder:SetAttribute("TankDestroyCredits", Config.Economy.Events.TANK_DESTROY.Credits)
	resultFolder:SetAttribute("OccupiedTankRewardCredits", occupiedTankRewardCredits)
	resultFolder:SetAttribute("VehicleRewardShareReady", vehicleRewardShareReady)
	resultFolder:SetAttribute("BaseCaptureCredits", Config.Economy.Events.BASE_CAPTURE.Credits)
	resultFolder:SetAttribute("RoundWinCredits", Config.Economy.Events.ROUND_WIN.Credits)
	resultFolder:SetAttribute(
		"FinalBaseWinPayoutCredits",
		Config.Economy.Events.BASE_CAPTURE.Credits + Config.Economy.Events.ROUND_WIN.Credits
	)
	resultFolder:SetAttribute(
		"FinalBaseWinPayoutReady",
		Config.Economy.Events.BASE_CAPTURE.Credits + Config.Economy.Events.ROUND_WIN.Credits
			== Config.Shop.Items.WEAPON_MG60.Cost
	)
	resultFolder:SetAttribute("EconomyReady", economyReady)
	expect(economyReady, "Economy runtime config failed")

	local directiveCount = 0
	local directiveIds = {}
	local directiveReady = Config.FrontlineDirective == FrontlineDirectiveSpec
		and FrontlineDirectiveSpec.Version == 1
		and #FrontlineDirectiveSpec.Order == 4
		and FrontlineDirectiveSpec.Reward.Score == 100
		and FrontlineDirectiveSpec.Reward.Credits == 0
		and FrontlineDirectiveSpec.Reward.CounterAttribute == "DirectivesCompleted"
		and gameState:GetAttribute("FrontlineDirectiveVersion") == FrontlineDirectiveSpec.Version
		and gameState:GetAttribute("FrontlineDirectiveCount") == #FrontlineDirectiveSpec.Order
		and gameState:GetAttribute("FrontlineDirectiveReady") == true
	if directiveReady then
		for _, directiveId in FrontlineDirectiveSpec.Order do
			local definition = FrontlineDirectiveSpec.Resolve(directiveId)
			directiveCount += 1
			expect(not directiveIds[directiveId], "Duplicate frontline directive: " .. tostring(directiveId))
			directiveIds[directiveId] = true
			expect(definition ~= nil, "Frontline directive missing: " .. tostring(directiveId))
			if definition then
				expect(definition.Target > 0 and definition.Target == math.floor(definition.Target), "Invalid directive target: " .. directiveId)
				expect(#definition.EventOrder > 0, "Directive has no events: " .. directiveId)
			end
		end
		directiveReady = directiveCount == 4
	end
	resultFolder:SetAttribute("FrontlineDirectiveVersion", FrontlineDirectiveSpec.Version)
	resultFolder:SetAttribute("FrontlineDirectiveCount", directiveCount)
	resultFolder:SetAttribute("FrontlineDirectiveReady", directiveReady)
	expect(directiveReady, "Frontline directive runtime config failed")

	local focusInterruption = InputActionSpec.ResolveInterruption("WINDOW_FOCUS_RELEASED", "TOUCH")
	local gamepadInterruption = InputActionSpec.ResolveInterruption("GAMEPAD_DISCONNECTED", "GAMEPAD")
	local passiveGamepadInterruption = InputActionSpec.ResolveInterruption(
		"GAMEPAD_DISCONNECTED",
		"KEYBOARD_MOUSE"
	)
	local inputReady = Config.InputActions == InputActionSpec
		and InputActionSpec.Version == 6
		and #InputActionSpec.ModeOrder == 3
		and #InputActionSpec.InterruptionOrder == 2
		and #InputActionSpec.ContextOrder == 5
		and #InputActionSpec.ActionOrder == 18
		and #InputActionSpec.TouchOrder == 8
		and InputActionSpec.TouchMinimumTarget == 44
		and InputActionSpec.TouchMaximumVisible == 6
		and InputActionSpec.ReleaseOnFocusLoss == true
		and InputActionSpec.ReleaseOnGamepadDisconnect == true
		and focusInterruption.Valid == true
		and focusInterruption.ReleaseScope == "ALL"
		and focusInterruption.ResetGamepad == true
		and focusInterruption.ResetTouch == true
		and focusInterruption.InvalidateAcceptance == true
		and gamepadInterruption.Valid == true
		and gamepadInterruption.Code == "GAMEPAD_DISCONNECT_ACTIVE"
		and gamepadInterruption.ReleaseScope == "GAMEPAD"
		and gamepadInterruption.InvalidateAcceptance == true
		and passiveGamepadInterruption.Code == "GAMEPAD_DISCONNECT_PASSIVE"
		and passiveGamepadInterruption.InvalidateAcceptance == false
		and InputActionSpec.ShouldReleaseHeldSource("ALL", "Touch", "") == true
		and InputActionSpec.ShouldReleaseHeldSource("GAMEPAD", "Gamepad1", "Gamepad1") == true
		and InputActionSpec.ShouldReleaseHeldSource("GAMEPAD", "Gamepad2", "Gamepad1") == false
		and InputActionSpec.ShouldReleaseHeldSource("GAMEPAD", "Touch", "Gamepad1") == false
		and InputActionSpec.Actions.AIM.Trigger == "HOLD"
		and InputActionSpec.Actions.AIM.Contexts.INFANTRY == true
		and InputActionSpec.Actions.SPRINT.Trigger == "HOLD"
		and InputActionSpec.Actions.SPRINT.Contexts.INFANTRY == true
		and InputActionSpec.Actions.SPRINT.Touch == nil
		and InputActionSpec.Actions.CAMERA_MODE.Contexts.INFANTRY == true
		and InputActionSpec.Actions.CAMERA_MODE.Contexts.VEHICLE_JET == true
		and InputActionSpec.Actions.TACTICAL.Contexts.VEHICLE_TANK == true
		and InputActionSpec.Actions.TACTICAL.Contexts.VEHICLE_JET == true
	local inputBindingCount = 0
	local inputIds = {}
	if inputReady then
		for _, actionId in InputActionSpec.ActionOrder do
			local action = InputActionSpec.Resolve(actionId)
			expect(not inputIds[actionId], "Duplicate input action: " .. tostring(actionId))
			inputIds[actionId] = true
			expect(action ~= nil, "Input action missing: " .. tostring(actionId))
			if action then
				expect(action.Trigger == "PRESS" or action.Trigger == "HOLD", "Invalid input trigger: " .. actionId)
				for _, binding in action.Bindings do
					inputBindingCount += 1
					expect(binding.Name ~= "ButtonA" and binding.Name ~= "ButtonStart", "Reserved gamepad binding used: " .. actionId)
				end
			end
		end
		inputReady = inputBindingCount > 0
	end
	resultFolder:SetAttribute("InputActionVersion", InputActionSpec.Version)
	resultFolder:SetAttribute("InputActionCount", #InputActionSpec.ActionOrder)
	resultFolder:SetAttribute("InputTouchActionCount", #InputActionSpec.TouchOrder)
	resultFolder:SetAttribute("InputInterruptionCount", #InputActionSpec.InterruptionOrder)
	resultFolder:SetAttribute("InputInterruptionReady", inputReady)
	resultFolder:SetAttribute("InputBindingCount", inputBindingCount)
	resultFolder:SetAttribute("InputActionsReady", inputReady)
	expect(inputReady, "Cross-platform input runtime config failed")

	local combatInputAcceptanceReady = Config.CombatInputAcceptance == CombatInputAcceptanceSpec
		and CombatInputAcceptanceSpec.Version == 1
		and #CombatInputAcceptanceSpec.ScenarioOrder == 6
		and CombatInputAcceptanceSpec.TouchMinimumTarget == 44
		and CombatInputAcceptanceSpec.TouchMaximumVisible == 6
		and CombatInputAcceptanceSpec.ScenarioFor("TOUCH", "INFANTRY").Id == "TOUCH_INFANTRY"
		and CombatInputAcceptanceSpec.ScenarioFor("GAMEPAD", "VEHICLE_TANK").Id == "GAMEPAD_TANK"
		and CombatInputAcceptanceSpec.ScenarioFor("GAMEPAD", "VEHICLE_JET").Id == "GAMEPAD_JET"
		and CombatInputAcceptanceSpec.ScenarioFor("KEYBOARD_MOUSE", "INFANTRY") == nil
	resultFolder:SetAttribute("CombatInputAcceptanceVersion", CombatInputAcceptanceSpec.Version)
	resultFolder:SetAttribute("CombatInputAcceptanceScenarioCount", #CombatInputAcceptanceSpec.ScenarioOrder)
	resultFolder:SetAttribute("CombatInputAcceptanceReady", combatInputAcceptanceReady)
	expect(combatInputAcceptanceReady, "Combat input acceptance runtime config failed")

	do
		local HapticFeedbackSpec = require(ReplicatedStorage.Shared.HapticFeedbackSpec)
		local catalogReady, catalogCode = HapticFeedbackSpec.ValidateCatalog()
		local accepted = HapticFeedbackSpec.ResolveRequest(
			"LOCAL_RIFLE_SHOT",
			"GAMEPAD",
			10,
			nil,
			0
		)
		local cooldown = HapticFeedbackSpec.ResolveRequest(
			"LOCAL_RIFLE_SHOT",
			"GAMEPAD",
			10.05,
			10,
			0
		)
		local modeDisabled = HapticFeedbackSpec.ResolveRequest(
			"LOCAL_RIFLE_SHOT",
			"TOUCH",
			10,
			nil,
			0
		)
		local activeCapped = HapticFeedbackSpec.ResolveRequest(
			"LOCAL_RIFLE_SHOT",
			"GAMEPAD",
			10,
			nil,
			4
		)
		local hapticFeedbackReady = Config.HapticFeedback == HapticFeedbackSpec
			and HapticFeedbackSpec.Version == 1
			and HapticFeedbackSpec.Mode == "GAMEPAD_HAPTIC_EFFECT_V1"
			and HapticFeedbackSpec.ApiClass == "HapticEffect"
			and HapticFeedbackSpec.MaxActiveEffects == 4
			and #HapticFeedbackSpec.EventOrder == 10
			and catalogReady
			and catalogCode == "READY"
			and HapticFeedbackSpec.ShotEventId("AR27") == "LOCAL_RIFLE_SHOT"
			and HapticFeedbackSpec.ShotEventId("Tank") == "LOCAL_TANK_SHOT"
			and HapticFeedbackSpec.ShotEventId("Jet") == "LOCAL_JET_SHOT"
			and HapticFeedbackSpec.AudioEventId("FRAG_EXPLOSION") == "FRAG_EXPLOSION"
			and accepted.Accepted
			and accepted.Code == "ACCEPTED"
			and accepted.EffectType == "GameplayCollision"
			and not cooldown.Accepted
			and cooldown.Code == "COOLDOWN"
			and not modeDisabled.Accepted
			and modeDisabled.Code == "MODE_DISABLED"
			and not activeCapped.Accepted
			and activeCapped.Code == "ACTIVE_CAP"
		resultFolder:SetAttribute("HapticFeedbackReady", hapticFeedbackReady)
		resultFolder:SetAttribute("HapticFeedbackVersion", HapticFeedbackSpec.Version)
		resultFolder:SetAttribute("HapticFeedbackMode", HapticFeedbackSpec.Mode)
		resultFolder:SetAttribute("HapticFeedbackApiClass", HapticFeedbackSpec.ApiClass)
		resultFolder:SetAttribute("HapticFeedbackEventCount", #HapticFeedbackSpec.EventOrder)
		resultFolder:SetAttribute("HapticFeedbackMaxActiveEffects", HapticFeedbackSpec.MaxActiveEffects)
		expect(hapticFeedbackReady, "Haptic feedback runtime config failed")
	end

	local infantryAimProfileCount = 0
	local infantryAimProfilesReady = true
	for _, profileId in InfantryAimSpec.ProfileOrder do
		infantryAimProfileCount += 1
		local offset = InfantryAimSpec.ProfileOffsets[profileId]
		infantryAimProfilesReady = infantryAimProfilesReady
			and offset ~= nil
			and typeof(offset.X) == "number"
			and typeof(offset.Y) == "number"
			and typeof(offset.Z) == "number"
	end
	local infantryAimStep = InfantryAimSpec.StepAlpha(0, 1, 1 / 60)
	local infantryAimReady = Config.InfantryAim == InfantryAimSpec
		and InfantryAimSpec.Version == 1
		and InfantryAimSpec.HipFieldOfView == 70
		and InfantryAimSpec.AimFieldOfView == 55
		and infantryAimStep > 0
		and infantryAimStep < 1
		and InfantryAimSpec.ResolveFieldOfView(0) == 70
		and InfantryAimSpec.ResolveFieldOfView(1) == 55
		and infantryAimProfileCount == 3
		and infantryAimProfilesReady
	resultFolder:SetAttribute("InfantryAimReady", infantryAimReady)
	resultFolder:SetAttribute("InfantryAimVersion", InfantryAimSpec.Version)
	resultFolder:SetAttribute("InfantryAimProfileCount", infantryAimProfileCount)
	resultFolder:SetAttribute("InfantryAimHipFieldOfView", InfantryAimSpec.HipFieldOfView)
	resultFolder:SetAttribute("InfantryAimFieldOfView", InfantryAimSpec.AimFieldOfView)
	expect(infantryAimReady, "Infantry aim runtime config failed")

	do
		local firstPersonCamera = Config.InfantryCamera.Resolve("FIRST_PERSON")
		local thirdPersonCamera = Config.InfantryCamera.Resolve("THIRD_PERSON")
		local infantryCameraReady = Config.InfantryCamera.Version == 1
			and Config.InfantryCamera.DefaultMode == "FIRST_PERSON"
			and Config.InfantryCamera.NextMode("FIRST_PERSON") == "THIRD_PERSON"
			and Config.InfantryCamera.NextMode("THIRD_PERSON") == "FIRST_PERSON"
			and firstPersonCamera.LockFirstPerson == true
			and firstPersonCamera.ShowViewmodel == true
			and firstPersonCamera.MinZoomDistance == 0.5
			and firstPersonCamera.MaxZoomDistance == 0.5
			and thirdPersonCamera.LockFirstPerson == false
			and thirdPersonCamera.ShowViewmodel == false
			and thirdPersonCamera.MinZoomDistance == 6
			and thirdPersonCamera.MaxZoomDistance == 14
			and Config.InfantryCamera.CanToggle(true, true, true, false, false) == true
			and Config.InfantryCamera.CanToggle(true, false, true, false, false) == false
		resultFolder:SetAttribute("InfantryCameraReady", infantryCameraReady)
		resultFolder:SetAttribute("InfantryCameraVersion", Config.InfantryCamera.Version)
		resultFolder:SetAttribute("InfantryCameraDefaultMode", Config.InfantryCamera.DefaultMode)
		resultFolder:SetAttribute("InfantryCameraThirdPersonMinZoom", thirdPersonCamera.MinZoomDistance)
		resultFolder:SetAttribute("InfantryCameraThirdPersonMaxZoom", thirdPersonCamera.MaxZoomDistance)
		expect(infantryCameraReady, "Infantry camera runtime config failed")
	end

	resultFolder:SetAttribute(
		"InfantryDamageFeedbackReady",
		infantryDamageFeedbackContractReady()
	)
	resultFolder:SetAttribute(
		"InfantryDamageFeedbackVersion",
		InfantryDamageFeedbackSpec.Version
	)
	resultFolder:SetAttribute(
		"InfantryDamageFeedbackEdgeFrameCount",
		InfantryDamageFeedbackSpec.EdgeFrameCount
	)
	resultFolder:SetAttribute(
		"InfantryDamageFeedbackFlashDurationSeconds",
		InfantryDamageFeedbackSpec.FlashDurationSeconds
	)
	resultFolder:SetAttribute(
		"InfantryDamageFeedbackLowHealthThreshold",
		InfantryDamageFeedbackSpec.LowHealthThreshold
	)
	expect(
		inspectDamageFeedbackSignal(gameState, remotes, resultFolder),
		"Infantry damage direction signal runtime config failed"
	)
	expect(
		infantryDamageFeedbackContractReady(),
		"Infantry damage feedback runtime config failed"
	)

	local movementRemote = remotes:FindFirstChild("MovementStateRequest")
	local movementPlayerCount = 0
	local movementPlayersReady = true
	for _, movementPlayer in Players:GetPlayers() do
		movementPlayerCount += 1
		local character = movementPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local baseWalkSpeed = movementPlayer:GetAttribute("BaseWalkSpeed")
		movementPlayersReady = movementPlayersReady
			and movementPlayer:GetAttribute("MovementReady") == true
			and movementPlayer:GetAttribute("MovementVersion") == InfantryMovementSpec.Version
			and movementPlayer:GetAttribute("MovementState") == "WALK"
			and movementPlayer:GetAttribute("MovementDesiredSprint") == false
			and typeof(baseWalkSpeed) == "number"
		if humanoid and typeof(baseWalkSpeed) == "number" then
			movementPlayersReady = movementPlayersReady
				and math.abs(humanoid.WalkSpeed - baseWalkSpeed) <= 0.01
				and math.abs((movementPlayer:GetAttribute("EffectiveWalkSpeed") or 0) - baseWalkSpeed) <= 0.01
		end
	end
	local movementReady = Config.InfantryMovement == InfantryMovementSpec
		and InfantryMovementSpec.Version == 1
		and InfantryMovementSpec.SprintMultiplier == 1.3
		and InfantryMovementSpec.MinimumForwardIntent == 0.55
		and math.abs((InfantryMovementSpec.ResolveEffectiveWalkSpeed(18, "SPRINT") or 0) - 23.4) <= 0.0001
		and InfantryMovementSpec.ResolveState(true, {
			RoundActive = true,
			Infantry = true,
			Alive = true,
			Downed = false,
			Seated = false,
			Reloading = false,
			MovementMagnitude = 1,
			ForwardIntent = 1,
		}) == "SPRINT"
		and movementRemote ~= nil
		and movementRemote:IsA("RemoteEvent")
		and RemoteGuardSpec.ResolvePolicy("MovementStateRequest") ~= nil
		and gameState:GetAttribute("MovementServiceReady") == true
		and gameState:GetAttribute("MovementVersion") == InfantryMovementSpec.Version
		and gameState:GetAttribute("MovementSprintMultiplier") == InfantryMovementSpec.SprintMultiplier
		and movementPlayersReady
	resultFolder:SetAttribute("InfantryMovementReady", movementReady)
	resultFolder:SetAttribute("InfantryMovementVersion", InfantryMovementSpec.Version)
	resultFolder:SetAttribute("InfantryMovementPlayerCount", movementPlayerCount)
	resultFolder:SetAttribute("InfantrySprintMultiplier", InfantryMovementSpec.SprintMultiplier)
	expect(movementReady, "Infantry movement runtime contract failed")

	local movementIntegrityPlayersReady = true
	for _, movementPlayer in Players:GetPlayers() do
		movementIntegrityPlayersReady = movementIntegrityPlayersReady
			and movementPlayer:GetAttribute("MovementIntegrityReady") == true
			and movementPlayer:GetAttribute("MovementIntegrityVersion") == MovementIntegritySpec.Version
			and movementPlayer:GetAttribute("MovementIntegrityMode") == MovementIntegritySpec.Mode
			and movementPlayer:GetAttribute("MovementIntegrityPenaltyMode") == MovementIntegritySpec.PenaltyMode
			and typeof(movementPlayer:GetAttribute("MovementIntegrityStatus")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastChannel")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityRevision")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityIncidentSerial")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityMixedIncidentSerial")) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityIntermittentIncidentSerial")
			) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityIncidentCode")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityIncidentChannel")) == "string"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSamples")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityHorizontalVelocityIncidentSerial")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityObservedHorizontalVelocity")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityAllowedHorizontalVelocity")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityAirborneHorizontalSuspiciousSamples")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityAirborneHorizontalIncidentSerial")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityObservedAirborneHorizontalSpeed")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityAllowedAirborneHorizontalSpeed")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityHorizontalBudgetSuspiciousSamples")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityHorizontalBudgetIncidentSerial")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityHorizontalBudgetBalance")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityHorizontalBudgetDeficit")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityObservedHorizontalBudgetSpeed")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityAllowedHorizontalBudgetSpeed")
			) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityVerticalSuspiciousSamples")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallSuspiciousSamples")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallIncidentSerial")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallEvidenceCount")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallTravelDistance")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallProbeHitCount")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallHitDistance")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallRemainingDistance")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallThickness")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallNormalY")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallObstacleName")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityWallObstacleType")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityObservedVerticalSpeed")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityAllowedVerticalSpeed")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityAirborneSeconds")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityMixedConsecutive")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityMixedChannelMask")) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityMixedWindowStartedAt")
			) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityMixedIncident")) == "boolean"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityIntermittentSuspiciousCount")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityIntermittentGapObserved")
			) == "boolean"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityIntermittentWindowStartedAt")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityIntermittentIncident")
			) == "boolean"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityTraversalMode")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityTraversalCode")) == "string"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityTraversalEnvironmentCorroborated")
			) == "boolean"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityTraversalExempt")) == "boolean"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityTraversalUncorroboratedSamples")
			) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityCorrectionSerial")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityCorrectionWindowCount")) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityCorrectionWindowStartedAt")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityHardCorrectionWindowCount")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityHardCorrectionWindowStartedAt")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityCorrectionLifecycleSerial")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityCorrectionLifecycleCode")
			) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityCorrectionFailures")) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityNetworkOwnershipMode")
			) == "string"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityNetworkOwnershipReason")
			) == "string"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityNetworkOwnershipSerial")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityNetworkOwnershipFailures")
			) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityRootPhysicsCode")) == "string"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityRootAnchoredDetections")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityRootAnchoredRepairs")
			) == "number"
			and typeof(
				movementPlayer:GetAttribute("MovementIntegrityRootAnchoredRepairFailures")
			) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastCorrectionAction")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastCorrectionCode")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastCorrectionChannel")) == "string"
			and movementPlayer:GetAttribute("MovementIntegrityActionGuardReady") == true
			and typeof(movementPlayer:GetAttribute("MovementIntegrityActionRejectSerial")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityActionHardRejectSerial")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastActionId")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastActionCode")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastActionChannel")) == "string"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastActionHard")) == "boolean"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastActionPoseAge")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastActionHorizontalDistance")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityLastActionVerticalDelta")) == "number"
			and typeof(movementPlayer:GetAttribute("MovementIntegritySafeReady")) == "boolean"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityGameplayEligible")) == "boolean"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityVehicleEntryAuthorized")) == "boolean"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityVehicleSeatIdentityValid")) == "boolean"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityHardLocked")) == "boolean"
			and typeof(movementPlayer:GetAttribute("MovementIntegrityBurstLocked")) == "boolean"
	end
	local verticalNormal = MovementIntegritySpec.ResolveVerticalSample(12, 0.25, 48, 0.25, false, false, 0)
	local verticalGrace = MovementIntegritySpec.ResolveVerticalSample(80, 0.25, 0, 2, false, false, 0.1)
	local verticalHard = MovementIntegritySpec.ResolveVerticalSample(80, 0.25, 0, 0.25, false, false, 0)
	local verticalExemptHard = MovementIntegritySpec.ResolveVerticalSample(80, 0.25, 0, 2, false, true, 0)
	local uncorroboratedClimb = MovementIntegritySpec.ResolveTraversalExemption("CLIMBING", false)
	local corroboratedClimb = MovementIntegritySpec.ResolveTraversalExemption("CLIMBING", true)
	local uncorroboratedSwim = MovementIntegritySpec.ResolveTraversalExemption("SWIMMING", false)
	local corroboratedSwim = MovementIntegritySpec.ResolveTraversalExemption("SWIMMING", true)
	local uncorroboratedTraversalRise = MovementIntegritySpec.ResolveVerticalSample(
		30,
		0.25,
		120,
		0.5,
		false,
		uncorroboratedClimb.Exempt,
		0
	)
	local wallEligibility = MovementIntegritySpec.ResolveWallEligibility(4, 0, 0.25, true, true, false, 0, false)
	local wallCrossing = MovementIntegritySpec.ResolveWallSample(
		wallEligibility,
		2,
		true,
		true,
		1.5,
		1.5,
		1,
		0,
		-1,
		1,
		-1
	)
	local firstWallEvidence = MovementIntegritySpec.UpdateWallEvidence(0, 0, false, 1, wallCrossing, false)
	local secondWallEvidence = MovementIntegritySpec.UpdateWallEvidence(
		firstWallEvidence.EvidenceCount,
		firstWallEvidence.LastObservedAt,
		firstWallEvidence.InIncident,
		1 + MovementIntegritySpec.WallObservationWindowSeconds,
		wallCrossing,
		true
	)
	local hardCorrection = MovementIntegritySpec.ResolveEnforcementAction(
		"HORIZONTAL",
		"HARD_SPEED",
		true,
		true,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	local burstLockReady = movementBurstLockContractReady()
	local sustainedSpeedCorrection = MovementIntegritySpec.ResolveEnforcementAction(
		"HORIZONTAL",
		"SPEED",
		true,
		false,
		true,
		2,
		1
	)
	local sustainedRiseCorrection = MovementIntegritySpec.ResolveEnforcementAction(
		"VERTICAL",
		"VERTICAL_RISE",
		true,
		false,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	local sustainedHoverCorrection = MovementIntegritySpec.ResolveEnforcementAction(
		"VERTICAL",
		"HOVER",
		true,
		false,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	local singleSoftObservation = MovementIntegritySpec.ResolveEnforcementAction(
		"HORIZONTAL",
		"SPEED",
		false,
		false,
		true,
		2,
		1
	)
	local wallObservation = MovementIntegritySpec.ResolveEnforcementAction(
		"WALL",
		"WALL_CROSSING",
		true,
		false,
		true,
		2,
		1
	)
	local wallCorrection = MovementIntegritySpec.ResolveEnforcementAction(
		"WALL",
		"WALL_CROSSING_CORROBORATED",
		true,
		true,
		true,
		0,
		MovementIntegritySpec.CorrectionWindowSeconds + 1
	)
	local actionClean = MovementIntegritySpec.ResolveActionPose(
		0.25,
		true,
		2.5,
		0.5,
		4,
		0,
		18,
		0,
		0,
		true,
		false
	)
	local actionHard = MovementIntegritySpec.ResolveActionPose(
		0.25,
		true,
		2.5,
		0.5,
		80,
		0,
		18,
		0,
		0,
		true,
		false
	)
	local movementIntegrityReady = Config.MovementIntegrity == MovementIntegritySpec
		and MovementIntegritySpec.Version == 25
		and MovementIntegritySpec.Mode == "SERVER_CORRECTION"
		and MovementIntegritySpec.PenaltyMode == "NONE"
		and movementRootPhysicsContractReady()
		and movementCorrectionLifecycleContractReady()
		and movementNetworkOwnershipContractReady()
		and movementHorizontalVelocityContractReady()
		and movementAirborneHorizontalContractReady()
		and movementHorizontalBudgetContractReady()
		and MovementIntegritySpec.VerticalDownwardPolicyVersion == 1
		and MovementIntegritySpec.DownwardCorrectionPolicyVersion == 1
		and MovementIntegritySpec.SlowWallProbePolicyVersion == 1
		and MovementIntegritySpec.AccumulatedWallProbePolicyVersion == 1
		and MovementIntegritySpec.BurstWallProbePolicyVersion == 1
		and MovementIntegritySpec.AirborneBurstWallProbePolicyVersion == 1
		and MovementIntegritySpec.WallBurstMaximumDistanceStuds
			== MovementIntegritySpec.HardDistanceStuds
		and MovementIntegritySpec.AirborneWallMinimumDistanceStuds == 6
		and MovementIntegritySpec.AirborneWallMaximumVerticalDeltaStuds == 8
		and movementBurstWallContractReady()
		and MovementIntegritySpec.WallMinimumDistanceStuds == 1.25
		and MovementIntegritySpec.WallAccumulationWindowSeconds == 4
		and MovementIntegritySpec.WallAccumulationMinimumDirectionDot == 0.95
		and typeof(MovementIntegritySpec.ResolveAccumulatedWallEligibility) == "function"
		and MovementIntegritySpec.DownwardGravityStudsPerSecondSquared == 196.2
		and MovementIntegritySpec.DownwardDistanceSlackStuds == 6
		and MovementIntegritySpec.HardDownwardDistanceStuds == 60
		and typeof(MovementIntegritySpec.ResolveDownwardSample) == "function"
		and movementDownwardCorrectionContractReady()
		and MovementIntegritySpec.SampleIntervalSeconds == 0.25
		and MovementIntegritySpec.RequiredConsecutiveSamples == 3
		and MovementIntegritySpec.MixedChannelRequiredSamples == 4
		and MovementIntegritySpec.MixedChannelObservationWindowSeconds == 1.25
		and MovementIntegritySpec.MixedChannelObservationWindowSeconds
			< MovementIntegritySpec.MaximumCorrectionAnchorAgeSeconds
		and MovementIntegritySpec.MixedChannelMaskHorizontal == 1
		and MovementIntegritySpec.MixedChannelMaskVertical == 2
		and MovementIntegritySpec.MixedChannelMaskBoth == 3
		and movementMixedChannelContractReady()
		and MovementIntegritySpec.IntermittentRequiredSuspiciousSamples == 3
		and MovementIntegritySpec.IntermittentObservationWindowSeconds == 1.25
		and MovementIntegritySpec.IntermittentObservationWindowSeconds
			< MovementIntegritySpec.MaximumCorrectionAnchorAgeSeconds
		and movementIntermittentContractReady()
		and MovementIntegritySpec.MaximumRootLinearVelocity == 350
		and MovementIntegritySpec.MaximumRootAngularVelocity == 100
		and MovementIntegritySpec.MaximumActionPoseAgeSeconds == 0.5
		and MovementIntegritySpec.MaximumActionHeadDistanceStuds == 6
		and MovementIntegritySpec.MaximumActionHeadHorizontalOffsetStuds == 2.5
		and MovementIntegritySpec.HardLockCorrectionCount == 5
		and MovementIntegritySpec.HardLockCorrectionCount > MovementIntegritySpec.EscalatedCorrectionCount
		and MovementIntegritySpec.HardCorrectionWindowSeconds == 30
		and table.concat(MovementIntegritySpec.TraversalModeOrder, ",") == "NONE,CLIMBING,SWIMMING"
		and MovementIntegritySpec.TraversalClimbProbeRadiusStuds == 6
		and MovementIntegritySpec.TraversalClimbSurfacePolicyVersion == 1
		and MovementIntegritySpec.TraversalClimbMaximumSurfaceDistanceStuds == 2.5
		and MovementIntegritySpec.TraversalProbeMaxParts == 32
		and MovementIntegritySpec.TraversalWaterProbeHalfExtentStuds == 4
		and MovementIntegritySpec.TraversalWaterVoxelResolution == 4
		and MovementIntegritySpec.TraversalMinimumWaterOccupancy == 0.05
		and MovementIntegritySpec.TraversalClimbableAttribute == "MovementIntegrityClimbable"
		and uncorroboratedClimb.Code == "CLIMBING_UNCORROBORATED"
		and uncorroboratedClimb.Exempt == false
		and corroboratedClimb.Code == "CLIMBING_CORROBORATED"
		and corroboratedClimb.Exempt == true
		and uncorroboratedSwim.Code == "SWIMMING_UNCORROBORATED"
		and uncorroboratedSwim.Exempt == false
		and corroboratedSwim.Code == "SWIMMING_CORROBORATED"
		and corroboratedSwim.Exempt == true
		and uncorroboratedTraversalRise.Code == "VERTICAL_RISE"
		and uncorroboratedTraversalRise.Suspicious == true
		and #MovementIntegritySpec.ActionOrder == 6
		and table.concat(MovementIntegritySpec.VehicleTypeOrder, ",") == "Tank,Jet"
		and MovementIntegritySpec.IsActionId("FIRE_WEAPON")
		and MovementIntegritySpec.IsActionId("RELOAD_WEAPON")
		and MovementIntegritySpec.IsActionId("THROW_TACTICAL")
		and MovementIntegritySpec.IsActionId("SPOT")
		and MovementIntegritySpec.IsActionId("VEHICLE_ENTER")
		and MovementIntegritySpec.IsActionId("REVIVE_BEGIN")
		and not MovementIntegritySpec.IsActionId("CLIENT_TELEPORT")
		and MovementIntegritySpec.IsManagedVehicleSeatIdentity(
			"VEH-1",
			"Tank",
			"VEH-1",
			"Tank",
			true
		)
		and not MovementIntegritySpec.IsManagedVehicleSeatIdentity(
			"VEH-1",
			"Tank",
			"VEH-2",
			"Tank",
			true
		)
		and MovementIntegritySpec.ResolveVehicleExitPolicy(true, true, true, false, false)
			== "AUTHORIZE_RELOCATION"
		and MovementIntegritySpec.ResolveVehicleExitPolicy(false, false, false, true, false)
			== "CORRECT_UNAUTHORIZED"
		and MovementIntegritySpec.ResolveVehicleExitPolicy(false, false, false, false, true)
			== "PRESERVE_SERVER_TRANSITION"
		and MovementIntegritySpec.ResolveVehicleExitPolicy(false, false, false, false, false)
			== "HARD_LOCK_UNAUTHORIZED"
		and actionClean.Eligible == true
		and actionClean.Code == "OK"
		and actionHard.Eligible == false
		and actionHard.Hard == true
		and actionHard.Code == "HARD_SPEED"
		and actionHard.Channel == "HORIZONTAL"
		and MovementIntegritySpec.WallObservationWindowSeconds == 1.5
		and MovementIntegritySpec.WallObservationWindowSeconds
			< MovementIntegritySpec.MaximumCorrectionAnchorAgeSeconds
		and MovementIntegritySpec.ShouldHardLockWithoutAnchor("HORIZONTAL") == true
		and MovementIntegritySpec.ShouldHardLockWithoutAnchor("WALL") == false
		and MovementIntegritySpec.ResolveSample(10, 0.5, 18, 0).Suspicious == false
		and MovementIntegritySpec.ResolveSample(80, 0.25, 18, 0).Hard == true
		and verticalNormal.Code == "AIRBORNE"
		and verticalNormal.Suspicious == false
		and verticalGrace.Code == "GRACE"
		and verticalGrace.Eligible == false
		and verticalHard.Code == "HARD_VERTICAL_RISE"
		and verticalHard.Hard == true
		and verticalExemptHard.Code == "HARD_VERTICAL_RISE"
		and verticalExemptHard.Hard == true
		and MovementIntegritySpec.SelectIncidentChannel(true, true, true, false, true) == "HORIZONTAL"
		and wallEligibility.TraceRequested == true
		and wallCrossing.Code == "WALL_CROSSING"
		and wallCrossing.Suspicious == true
		and wallCrossing.Hard == false
		and firstWallEvidence.EvidenceCount == 1
		and firstWallEvidence.InIncident == false
		and secondWallEvidence.NewIncident == true
		and secondWallEvidence.Corroborated == true
		and hardCorrection.ShouldCorrect == true
		and hardCorrection.Code == "CORRECT"
		and hardCorrection.CommitWindow == true
		and burstLockReady
		and sustainedSpeedCorrection.ShouldCorrect == true
		and sustainedSpeedCorrection.Code == "ESCALATED_CORRECT"
		and sustainedSpeedCorrection.CommitWindow == true
		and sustainedRiseCorrection.ShouldCorrect == true
		and sustainedRiseCorrection.Code == "CORRECT"
		and sustainedHoverCorrection.ShouldCorrect == true
		and sustainedHoverCorrection.Code == "CORRECT"
		and singleSoftObservation.ShouldCorrect == false
		and singleSoftObservation.Code == "NO_NEW_INCIDENT"
		and singleSoftObservation.NextWindowCount == 2
		and wallObservation.ShouldCorrect == false
		and wallObservation.NextWindowCount == 2
		and wallCorrection.ShouldCorrect == true
		and wallCorrection.Code == "CORRECT"
		and wallCorrection.CommitWindow == true
		and MovementIntegritySpec.ResolveEnforcementAction(
			"INTEGRITY",
			"UNAUTHORIZED_VEHICLE_TRANSITION",
			true,
			true,
			true,
			0,
			MovementIntegritySpec.CorrectionWindowSeconds + 1
		).ShouldCorrect == true
		and gameState:GetAttribute("MovementIntegrityServiceReady") == true
		and gameState:GetAttribute("MovementIntegrityVersion") == MovementIntegritySpec.Version
		and gameState:GetAttribute("MovementIntegrityMode") == MovementIntegritySpec.Mode
		and gameState:GetAttribute("MovementIntegrityPenaltyMode") == MovementIntegritySpec.PenaltyMode
		and gameState:GetAttribute("MovementIntegritySampleInterval") == MovementIntegritySpec.SampleIntervalSeconds
		and typeof(gameState:GetAttribute("MovementIntegritySuspiciousSampleTotal")) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityIncidentTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityHorizontalVelocityReady") == true
		and gameState:GetAttribute("MovementIntegrityDownwardReady") == true
		and gameState:GetAttribute("MovementIntegrityDownwardPolicyVersion")
			== MovementIntegritySpec.VerticalDownwardPolicyVersion
		and gameState:GetAttribute("MovementIntegrityDownwardCorrectionReady") == true
		and gameState:GetAttribute("MovementIntegrityDownwardCorrectionPolicyVersion")
			== MovementIntegritySpec.DownwardCorrectionPolicyVersion
		and gameState:GetAttribute("MovementIntegrityDownwardGravity")
			== MovementIntegritySpec.DownwardGravityStudsPerSecondSquared
		and gameState:GetAttribute("MovementIntegrityDownwardDistanceSlack")
			== MovementIntegritySpec.DownwardDistanceSlackStuds
		and gameState:GetAttribute("MovementIntegrityDownwardHardDistance")
			== MovementIntegritySpec.HardDownwardDistanceStuds
		and gameState:GetAttribute("MovementIntegrityBurstWallReady") == true
		and gameState:GetAttribute("MovementIntegrityBurstWallPolicyVersion")
			== MovementIntegritySpec.BurstWallProbePolicyVersion
		and gameState:GetAttribute("MovementIntegrityBurstWallMaximumDistance")
			== MovementIntegritySpec.WallBurstMaximumDistanceStuds
		and gameState:GetAttribute("MovementIntegrityAirborneBurstWallReady") == true
		and gameState:GetAttribute("MovementIntegrityAirborneBurstWallPolicyVersion")
			== MovementIntegritySpec.AirborneBurstWallProbePolicyVersion
		and gameState:GetAttribute("MovementIntegrityAirborneWallMinimumDistance")
			== MovementIntegritySpec.AirborneWallMinimumDistanceStuds
		and gameState:GetAttribute("MovementIntegrityAirborneWallMaximumVerticalDelta")
			== MovementIntegritySpec.AirborneWallMaximumVerticalDeltaStuds
		and gameState:GetAttribute("MovementIntegrityHorizontalVelocityPolicyVersion")
			== MovementIntegritySpec.HorizontalVelocityPolicyVersion
		and gameState:GetAttribute("MovementIntegrityHorizontalVelocityMultiplier")
			== MovementIntegritySpec.HorizontalVelocityMultiplier
		and gameState:GetAttribute("MovementIntegrityHorizontalVelocitySlack")
			== MovementIntegritySpec.HorizontalVelocitySlackStudsPerSecond
		and typeof(
			gameState:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityHorizontalVelocityIncidentTotal")
		) == "number"
		and gameState:GetAttribute("MovementIntegrityAirborneHorizontalReady") == true
		and gameState:GetAttribute("MovementIntegrityAirborneHorizontalPolicyVersion")
			== MovementIntegritySpec.AirborneHorizontalPolicyVersion
		and gameState:GetAttribute("MovementIntegrityAirborneHorizontalMinimumSeconds")
			== MovementIntegritySpec.AirborneHorizontalMinimumSeconds
		and gameState:GetAttribute("MovementIntegrityAirborneHorizontalMultiplier")
			== MovementIntegritySpec.AirborneHorizontalSpeedMultiplier
		and gameState:GetAttribute("MovementIntegrityAirborneHorizontalSlack")
			== MovementIntegritySpec.AirborneHorizontalSlackStudsPerSecond
		and typeof(
			gameState:GetAttribute("MovementIntegrityAirborneHorizontalSuspiciousSampleTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityAirborneHorizontalIncidentTotal")
		) == "number"
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetReady") == true
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetPolicyVersion")
			== MovementIntegritySpec.HorizontalBudgetPolicyVersion
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetMode")
			== MovementIntegritySpec.HorizontalBudgetMode
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetCapacity")
			== MovementIntegritySpec.HorizontalBudgetCapacityStuds
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetMultiplier")
			== MovementIntegritySpec.HorizontalBudgetMultiplier
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetSlack")
			== MovementIntegritySpec.HorizontalBudgetSlackStudsPerSecond
		and typeof(
			gameState:GetAttribute("MovementIntegrityHorizontalBudgetSuspiciousSampleTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityHorizontalBudgetIncidentTotal")
		) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityVerticalSuspiciousSampleTotal")) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityVerticalIncidentTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityMixedChannelReady") == true
		and gameState:GetAttribute("MovementIntegrityMixedChannelRequiredSamples")
			== MovementIntegritySpec.MixedChannelRequiredSamples
		and gameState:GetAttribute("MovementIntegrityMixedChannelWindowSeconds")
			== MovementIntegritySpec.MixedChannelObservationWindowSeconds
		and typeof(gameState:GetAttribute("MovementIntegrityMixedIncidentTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityIntermittentReady") == true
		and gameState:GetAttribute("MovementIntegrityIntermittentRequiredSamples")
			== MovementIntegritySpec.IntermittentRequiredSuspiciousSamples
		and gameState:GetAttribute("MovementIntegrityIntermittentWindowSeconds")
			== MovementIntegritySpec.IntermittentObservationWindowSeconds
		and typeof(
			gameState:GetAttribute("MovementIntegrityIntermittentIncidentTotal")
		) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityWallSuspiciousSampleTotal")) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityWallIncidentTotal")) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityCorrectionLifecycleReady") == true
		and gameState:GetAttribute("MovementIntegrityCorrectionLifecyclePolicyVersion")
			== MovementIntegritySpec.CorrectionLifecyclePolicyVersion
		and gameState:GetAttribute("MovementIntegrityBurstLockThreshold")
			== MovementIntegritySpec.HardLockCorrectionCount
		and gameState:GetAttribute("MovementIntegrityHardCorrectionWindowSeconds")
			== MovementIntegritySpec.HardCorrectionWindowSeconds
		and typeof(gameState:GetAttribute("MovementIntegrityBurstLockTotal")) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityCorrectionFailureTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityNetworkOwnershipReady") == true
		and gameState:GetAttribute("MovementIntegrityNetworkOwnershipPolicyVersion")
			== MovementIntegritySpec.NetworkOwnershipPolicyVersion
		and typeof(
			gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")
		) == "number"
		and gameState:GetAttribute("MovementIntegrityRootPhysicsReady") == true
		and gameState:GetAttribute("MovementIntegrityRootPhysicsPolicyVersion")
			== MovementIntegritySpec.RootPhysicsPolicyVersion
		and typeof(
			gameState:GetAttribute("MovementIntegrityRootAnchoredDetectionTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityRootAnchoredRepairTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityRootAnchoredRepairFailureTotal")
		) == "number"
		and gameState:GetAttribute("MovementIntegrityActionGuardReady") == true
		and gameState:GetAttribute("MovementIntegrityActionCount") == #MovementIntegritySpec.ActionOrder
		and typeof(gameState:GetAttribute("MovementIntegrityActionRejectTotal")) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityTraversalEnvironmentReady") == true
		and gameState:GetAttribute("MovementIntegrityTraversalClimbSurfacePolicyVersion")
			== MovementIntegritySpec.TraversalClimbSurfacePolicyVersion
		and gameState:GetAttribute("MovementIntegrityTraversalClimbMaximumSurfaceDistanceStuds")
			== MovementIntegritySpec.TraversalClimbMaximumSurfaceDistanceStuds
		and gameState:GetAttribute("MovementIntegrityTraversalModeCount") == 2
		and typeof(
			gameState:GetAttribute("MovementIntegrityTraversalUncorroboratedTotal")
		) == "number"
		and movementIntegrityPlayersReady
	resultFolder:SetAttribute("MovementIntegrityReady", movementIntegrityReady)
	resultFolder:SetAttribute("MovementIntegrityVersion", MovementIntegritySpec.Version)
	resultFolder:SetAttribute("MovementIntegrityMode", MovementIntegritySpec.Mode)
	resultFolder:SetAttribute("MovementIntegrityPenaltyMode", MovementIntegritySpec.PenaltyMode)
	resultFolder:SetAttribute("MovementIntegrityActionGuardReady", movementIntegrityReady)
	resultFolder:SetAttribute("MovementIntegrityActionCount", #MovementIntegritySpec.ActionOrder)
	resultFolder:SetAttribute(
		"MovementIntegrityActionRejectTotal",
		gameState:GetAttribute("MovementIntegrityActionRejectTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityActionHardRejectTotal",
		gameState:GetAttribute("MovementIntegrityActionHardRejectTotal") or 0
	)
	resultFolder:SetAttribute("MovementIntegrityTraversalEnvironmentReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityTraversalUncorroboratedTotal",
		gameState:GetAttribute("MovementIntegrityTraversalUncorroboratedTotal") or 0
	)
	resultFolder:SetAttribute("MovementCorrectionReady", hardCorrection.ShouldCorrect)
	resultFolder:SetAttribute("MovementIntegrityBurstLockReady", burstLockReady)
	resultFolder:SetAttribute("MovementIntegrityNetworkOwnershipReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityNetworkOwnershipPolicyVersion",
		MovementIntegritySpec.NetworkOwnershipPolicyVersion
	)
	resultFolder:SetAttribute(
		"MovementIntegrityNetworkOwnershipClaimTotal",
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityNetworkOwnershipReleaseTotal",
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityNetworkOwnershipFailureTotal",
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal") or 0
	)
	resultFolder:SetAttribute("MovementIntegrityRootPhysicsReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityRootPhysicsPolicyVersion",
		MovementIntegritySpec.RootPhysicsPolicyVersion
	)
	resultFolder:SetAttribute(
		"MovementIntegrityRootAnchoredDetectionTotal",
		gameState:GetAttribute("MovementIntegrityRootAnchoredDetectionTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityRootAnchoredRepairTotal",
		gameState:GetAttribute("MovementIntegrityRootAnchoredRepairTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityRootAnchoredRepairFailureTotal",
		gameState:GetAttribute("MovementIntegrityRootAnchoredRepairFailureTotal") or 0
	)
	resultFolder:SetAttribute("MovementIntegrityHorizontalVelocityReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityHorizontalVelocityPolicyVersion",
		MovementIntegritySpec.HorizontalVelocityPolicyVersion
	)
	resultFolder:SetAttribute(
		"MovementIntegrityHorizontalVelocitySuspiciousSampleTotal",
		gameState:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityHorizontalVelocityIncidentTotal",
		gameState:GetAttribute("MovementIntegrityHorizontalVelocityIncidentTotal") or 0
	)
	resultFolder:SetAttribute("MovementIntegrityAirborneHorizontalReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityAirborneHorizontalPolicyVersion",
		MovementIntegritySpec.AirborneHorizontalPolicyVersion
	)
	resultFolder:SetAttribute(
		"MovementIntegrityAirborneHorizontalSuspiciousSampleTotal",
		gameState:GetAttribute("MovementIntegrityAirborneHorizontalSuspiciousSampleTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityAirborneHorizontalIncidentTotal",
		gameState:GetAttribute("MovementIntegrityAirborneHorizontalIncidentTotal") or 0
	)
	resultFolder:SetAttribute("MovementIntegrityHorizontalBudgetReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityHorizontalBudgetPolicyVersion",
		MovementIntegritySpec.HorizontalBudgetPolicyVersion
	)
	resultFolder:SetAttribute(
		"MovementIntegrityHorizontalBudgetMode",
		MovementIntegritySpec.HorizontalBudgetMode
	)
	resultFolder:SetAttribute(
		"MovementIntegrityHorizontalBudgetCapacity",
		MovementIntegritySpec.HorizontalBudgetCapacityStuds
	)
	resultFolder:SetAttribute(
		"MovementIntegrityHorizontalBudgetSuspiciousSampleTotal",
		gameState:GetAttribute("MovementIntegrityHorizontalBudgetSuspiciousSampleTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityHorizontalBudgetIncidentTotal",
		gameState:GetAttribute("MovementIntegrityHorizontalBudgetIncidentTotal") or 0
	)
	resultFolder:SetAttribute("MovementIntegrityDownwardCorrectionReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityDownwardCorrectionPolicyVersion",
		MovementIntegritySpec.DownwardCorrectionPolicyVersion
	)
	resultFolder:SetAttribute("MovementIntegrityMixedChannelReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityMixedChannelRequiredSamples",
		MovementIntegritySpec.MixedChannelRequiredSamples
	)
	resultFolder:SetAttribute(
		"MovementIntegrityMixedChannelWindowSeconds",
		MovementIntegritySpec.MixedChannelObservationWindowSeconds
	)
	resultFolder:SetAttribute("MovementIntegrityIntermittentReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityIntermittentRequiredSamples",
		MovementIntegritySpec.IntermittentRequiredSuspiciousSamples
	)
	resultFolder:SetAttribute(
		"MovementIntegrityIntermittentWindowSeconds",
		MovementIntegritySpec.IntermittentObservationWindowSeconds
	)
	resultFolder:SetAttribute("MovementIntegrityCorrectionLifecycleReady", movementIntegrityReady)
	resultFolder:SetAttribute(
		"MovementIntegrityCorrectionLifecyclePolicyVersion",
		MovementIntegritySpec.CorrectionLifecyclePolicyVersion
	)
	resultFolder:SetAttribute(
		"MovementIntegrityBurstLockThreshold",
		MovementIntegritySpec.HardLockCorrectionCount
	)
	resultFolder:SetAttribute(
		"MovementIntegrityHardCorrectionWindowSeconds",
		MovementIntegritySpec.HardCorrectionWindowSeconds
	)
	resultFolder:SetAttribute(
		"MovementIntegrityBurstLockTotal",
		gameState:GetAttribute("MovementIntegrityBurstLockTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityCorrectionTotal",
		gameState:GetAttribute("MovementIntegrityCorrectionTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityIncidentTotal",
		gameState:GetAttribute("MovementIntegrityIncidentTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityVerticalIncidentTotal",
		gameState:GetAttribute("MovementIntegrityVerticalIncidentTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityMixedIncidentTotal",
		gameState:GetAttribute("MovementIntegrityMixedIncidentTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityIntermittentIncidentTotal",
		gameState:GetAttribute("MovementIntegrityIntermittentIncidentTotal") or 0
	)
	resultFolder:SetAttribute(
		"MovementIntegrityWallIncidentTotal",
		gameState:GetAttribute("MovementIntegrityWallIncidentTotal") or 0
	)
	expect(movementIntegrityReady, "Movement integrity server-correction runtime contract failed")

	local tankAbility = VehicleAbilitySpec.Resolve("Tank")
	local jetAbility = VehicleAbilitySpec.Resolve("Jet")
	local vehicleAbilitiesReady = Config.VehicleAbilities == VehicleAbilitySpec
		and VehicleAbilitySpec.Version == 1
		and #VehicleAbilitySpec.AbilityOrder == 2
		and #VehicleAbilitySpec.SmokeOffsets == VehicleAbilitySpec.SmokePartBudget
		and VehicleAbilitySpec.SmokePartBudget == 5
		and tankAbility ~= nil
		and tankAbility.Id == "TANK_SMOKE"
		and tankAbility.ActiveSeconds == 8
		and tankAbility.CooldownSeconds == 24
		and jetAbility ~= nil
		and jetAbility.Id == "JET_AFTERBURNER"
		and jetAbility.ActiveSeconds == 5
		and jetAbility.CooldownSeconds == 18
		and jetAbility.SpeedMultiplier == 1.28
		and gameState:GetAttribute("VehicleAbilityReady") == true
		and gameState:GetAttribute("VehicleAbilityVersion") == VehicleAbilitySpec.Version
		and gameState:GetAttribute("VehicleAbilityCount") == #VehicleAbilitySpec.AbilityOrder
	resultFolder:SetAttribute("VehicleAbilityVersion", VehicleAbilitySpec.Version)
	resultFolder:SetAttribute("VehicleAbilityCount", #VehicleAbilitySpec.AbilityOrder)
	resultFolder:SetAttribute("VehicleAbilitySmokePartBudget", VehicleAbilitySpec.SmokePartBudget)
	resultFolder:SetAttribute("VehicleAbilitiesReady", vehicleAbilitiesReady)
	expect(vehicleAbilitiesReady, "Vehicle ability runtime contract failed")

	local healthyDamage = VehicleDamageStateSpec.Resolve(100, 100)
	local criticalDamage = VehicleDamageStateSpec.Resolve(30, 100)
	local vehicleDamageReady = Config.VehicleDamageStates == VehicleDamageStateSpec
		and VehicleDamageStateSpec.Version == 1
		and #VehicleDamageStateSpec.Order == 4
		and VehicleDamageStateSpec.EffectEmitterCount == 3
		and healthyDamage ~= nil
		and healthyDamage.Id == "HEALTHY"
		and healthyDamage.SpeedMultiplier == 1
		and criticalDamage ~= nil
		and criticalDamage.Id == "CRITICAL"
		and criticalDamage.SpeedMultiplier == 0.72
		and criticalDamage.TurnMultiplier == 0.78
		and gameState:GetAttribute("VehicleDamageStateReady") == true
		and gameState:GetAttribute("VehicleDamageStateVersion") == VehicleDamageStateSpec.Version
		and gameState:GetAttribute("VehicleDamageStateCount") == #VehicleDamageStateSpec.Order
		and gameState:GetAttribute("VehicleDamageEffectEmitterCount") == VehicleDamageStateSpec.EffectEmitterCount
	resultFolder:SetAttribute("VehicleDamageStateVersion", VehicleDamageStateSpec.Version)
	resultFolder:SetAttribute("VehicleDamageStateCount", #VehicleDamageStateSpec.Order)
	resultFolder:SetAttribute("VehicleDamageEffectEmitterCount", VehicleDamageStateSpec.EffectEmitterCount)
	resultFolder:SetAttribute("VehicleDamageStatesReady", vehicleDamageReady)
	expect(vehicleDamageReady, "Vehicle damage-state runtime contract failed")

	local spottingReady = typeof(Config.Spotting) == "table"
		and Config.Spotting.Version == 1
		and Config.Spotting.DurationSeconds == 6
		and Config.Spotting.CooldownSeconds >= 1
		and Config.Spotting.RejectedResponseFloorSeconds > 0
		and Config.Spotting.RejectedResponseFloorSeconds < Config.Spotting.CooldownSeconds
		and Config.Spotting.SyncCooldownSeconds >= Config.Spotting.RejectedResponseFloorSeconds
		and Config.Spotting.SyncCooldownSeconds < Config.Spotting.CooldownSeconds
		and Config.Spotting.VehicleRange > Config.Spotting.InfantryRange
		and Config.Spotting.MarkerMaxDistance >= Config.Spotting.VehicleRange
		and gameState:GetAttribute("SpotServiceReady") == true
		and gameState:GetAttribute("SpotVersion") == Config.Spotting.Version
		and gameState:GetAttribute("ActiveSpotCount") == 0
		and gameState:GetAttribute("SpotRevision") == 0
	resultFolder:SetAttribute("SpotVersion", Config.Spotting.Version)
	resultFolder:SetAttribute("SpottingReady", spottingReady)
	expect(spottingReady, "Spotting runtime config/service failed")

	local reviveReady = typeof(Config.Revive) == "table"
		and Config.Revive.Version == 1
		and Config.Revive.BleedoutSeconds > Config.Revive.HoldSeconds
		and Config.Revive.AllyEligibilityRadius > Config.Revive.InteractionRange
		and gameState:GetAttribute("ReviveServiceReady") == true
		and gameState:GetAttribute("ReviveVersion") == Config.Revive.Version
	resultFolder:SetAttribute("ReviveVersion", Config.Revive.Version)
	resultFolder:SetAttribute("ReviveReady", reviveReady)
	expect(reviveReady, "Revive runtime config/service failed")

	local squadReady = typeof(Config.Squad) == "table"
		and Config.Squad.Version == 1
		and Config.Squad.MaxMembers == 4
		and Config.Squad.MarkerMaxDistance > Config.Revive.AllyEligibilityRadius
		and gameState:GetAttribute("SquadServiceReady") == true
		and gameState:GetAttribute("SquadVersion") == Config.Squad.Version
		and gameState:GetAttribute("SquadDeployServiceReady") == true
		and gameState:GetAttribute("SquadDeployVersion") == Config.Squad.Version
	resultFolder:SetAttribute("SquadVersion", Config.Squad.Version)
	resultFolder:SetAttribute("SquadReady", squadReady)
	expect(squadReady, "Squad runtime config/service failed")

	local persistenceReady = typeof(Config.Persistence) == "table"
		and Config.PersistenceHealth == PersistenceHealthSpec
		and PersistenceHealthSpec.Version == 1
		and PersistenceHealthSpec.PolicyVersion == 1
		and PersistenceSchema.Version == 2
		and PersistenceSchema.MaxProcessedReceiptIds == 4096
		and PersistenceSchema.MaxReceiptIdLength == 128
		and PersistenceSchema.MaxReceiptCreditGrant == Config.Monetization.MaximumCreditGrant
		and select(1, PersistenceSchema.ResolveReceiptBalance(85, 135, 95, 50)) == 145
		and Config.Persistence.DataStoreName == ProductionConfig.DataStoreName
		and typeof(Config.Persistence.KeyPrefix) == "string"
		and Config.Persistence.KeyPrefix ~= ""
		and Config.Persistence.CloudHealthKeyPrefix == PersistenceHealthSpec.DefaultProbeKeyPrefix
		and select(1, PersistenceHealthSpec.ValidateProbeKeyPrefix(Config.Persistence.CloudHealthKeyPrefix))
		and Config.Persistence.SessionLockMapName == ProductionConfig.SessionLockMapName
		and Config.Persistence.SessionLeaseSeconds == SessionLease.DefaultLeaseSeconds
		and Config.Persistence.SessionRefreshSeconds == SessionLease.DefaultRefreshSeconds
		and Config.Persistence.SessionRefreshSeconds > 0
		and Config.Persistence.SessionRefreshSeconds < Config.Persistence.SessionLeaseSeconds
		and Config.Persistence.LockMaxAttempts >= 2
		and Config.Persistence.LockRetryBaseSeconds > 0
		and Config.Persistence.MaxAttempts >= 2
		and Config.Persistence.RetryBaseSeconds > 0
		and Config.Persistence.AutosaveSeconds >= 30
		and Config.Persistence.ShutdownTimeoutSeconds >= 10
		and gameState:GetAttribute("PersistenceServiceReady") == true
		and gameState:GetAttribute("PersistenceSchemaVersion") == PersistenceSchema.Version
		and gameState:GetAttribute("PersistenceMode") == "Memory"
		and gameState:GetAttribute("PersistenceLockMode") == "Memory"
		and gameState:GetAttribute("PersistenceCloudHealthVersion") == PersistenceHealthSpec.Version
		and gameState:GetAttribute("PersistenceCloudHealthPolicyVersion") == PersistenceHealthSpec.PolicyVersion
		and gameState:GetAttribute("PersistenceCloudHealthReady") == false
		and gameState:GetAttribute("PersistenceCloudHealthCode") == "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
		and (gameState:GetAttribute("PersistenceCloudHealthRevision") or 0) >= 1
		and gameState:GetAttribute("PersistenceCloudLockVerified") == false
		and gameState:GetAttribute("PersistenceCloudReadVerified") == false
		and gameState:GetAttribute("PersistenceCloudWriteVerified") == false
		and gameState:GetAttribute("PersistenceCloudLockSuccessCount") == 0
		and gameState:GetAttribute("PersistenceCloudReadSuccessCount") == 0
		and gameState:GetAttribute("PersistenceCloudWriteSuccessCount") == 0
		and gameState:GetAttribute("PersistenceCloudOperationFailureCount") == 0
		and gameState:GetAttribute("PersistenceCloudProbeAttempted") == false
		and gameState:GetAttribute("PersistenceCloudProbeInProgress") == false
		and gameState:GetAttribute("PersistenceCloudProbeRunCount") == 0
		and gameState:GetAttribute("PersistenceCloudProbeRequestCount") == 0
		and gameState:GetAttribute("PersistenceCloudProbeLastCode") == "NOT_RUN"
		and gameState:GetAttribute("PersistenceSessionLeaseSeconds") == SessionLease.DefaultLeaseSeconds
		and gameState:GetAttribute("PersistenceSessionRefreshSeconds") == SessionLease.DefaultRefreshSeconds
	resultFolder:SetAttribute("PersistenceReady", persistenceReady)
	resultFolder:SetAttribute("PersistenceSchemaVersion", PersistenceSchema.Version)
	resultFolder:SetAttribute("PersistenceReceiptCapacity", PersistenceSchema.MaxProcessedReceiptIds)
	resultFolder:SetAttribute("PersistenceMode", gameState:GetAttribute("PersistenceMode") or "")
	resultFolder:SetAttribute("PersistenceLockMode", gameState:GetAttribute("PersistenceLockMode") or "")
	resultFolder:SetAttribute("PersistenceCloudHealthReady", gameState:GetAttribute("PersistenceCloudHealthReady") == true)
	resultFolder:SetAttribute("PersistenceCloudHealthCode", gameState:GetAttribute("PersistenceCloudHealthCode") or "")
	resultFolder:SetAttribute("PersistenceLeaseSeconds", gameState:GetAttribute("PersistenceSessionLeaseSeconds") or 0)
	expect(persistenceReady, "Persistence runtime contract failed")

	local weatherProfileCount = 0
	local weatherReady = typeof(Config.Weather) == "table"
		and Config.Weather.Version == WeatherSpec.Version
		and Config.Weather.DefaultId == WeatherSpec.DefaultId
		and Config.Weather.TransitionSeconds == WeatherSpec.TransitionSeconds
		and Config.Weather.StudioTransitionSeconds == WeatherSpec.StudioTransitionSeconds
		and typeof(Config.Weather.NextId) == "function"
	if weatherReady then
		for _, weatherId in Config.Weather.Order do
			local profile = Config.Weather.ProfileById[weatherId]
			weatherProfileCount += 1
			expect(profile ~= nil and profile.Id == weatherId, "Weather profile missing: " .. tostring(weatherId))
		end
		weatherReady = weatherProfileCount == 3
			and Config.Weather.ProfileById.CLEAR.Dust.Rate == 0
			and Config.Weather.ProfileById.OVERCAST.Dust.Rate == 0
			and Config.Weather.ProfileById.DUST_FRONT.Dust.Rate > 0
			and Config.Weather.NextId("CLEAR") == "OVERCAST"
			and gameState:GetAttribute("WeatherServiceReady") == true
			and gameState:GetAttribute("WeatherVersion") == WeatherSpec.Version
			and gameState:GetAttribute("WeatherMode") == "Dynamic"
			and gameState:GetAttribute("WeatherId") == WeatherSpec.DefaultId
			and gameState:GetAttribute("WeatherRevision") == 1
			and gameState:GetAttribute("WeatherCycleSerial") == 1
			and gameState:GetAttribute("WeatherEndsAt") > os.time()
	end
	resultFolder:SetAttribute("WeatherReady", weatherReady)
	resultFolder:SetAttribute("WeatherId", gameState:GetAttribute("WeatherId") or "")
	resultFolder:SetAttribute("WeatherProfileCount", weatherProfileCount)
	expect(weatherReady, "Weather runtime contract failed")

	local compassTicks = TacticalCompassSpec.BuildTicks(0)
	local tacticalCompassReady = Config.TacticalCompass == TacticalCompassSpec
		and TacticalCompassSpec.Version == 1
		and TacticalCompassSpec.FieldOfViewDegrees == 120
		and TacticalCompassSpec.TickStepDegrees == 15
		and TacticalCompassSpec.MajorTickDegrees == 45
		and TacticalCompassSpec.UpdateIntervalSeconds == 0.05
		and TacticalCompassSpec.MinWidth == 240
		and TacticalCompassSpec.MaxWidth == 520
		and TacticalCompassSpec.Height == 40
		and #compassTicks == 9
		and TacticalCompassSpec.BearingDegrees(0, 0, 1, 0) == 90
		and TacticalCompassSpec.ProjectBearing(100, 0).OffscreenSide == 1
	resultFolder:SetAttribute("TacticalCompassReady", tacticalCompassReady)
	resultFolder:SetAttribute("TacticalCompassVersion", TacticalCompassSpec.Version)
	resultFolder:SetAttribute("TacticalCompassBaseMarkerCount", #Config.Bases)
	expect(tacticalCompassReady, "Tactical compass runtime config failed")

	local audioTotal, audioValid = AudioSpec.CountAssets()
	local audioSourceMasters = AudioSpec.CountSourceMasters()
	local audioSourceAssets = AudioSpec.CountSourceAssets()
	local expectedAudioStatus = if audioValid == audioTotal then "CONFIGURED_IDS" else if audioValid > 0 then "PARTIAL_IDS" else "MISSING_ASSETS"
	local expectedAudioReleaseStatus = AudioSpec.ResolveReleaseStatus(audioSourceAssets, audioValid, audioTotal)
	local audioReady = Config.Audio == AudioSpec
		and Config.Audio.Version == 2
		and Config.Audio.Style == "CINEMATIC_MILITARY_ELECTRONIC"
		and #Config.Audio.MusicOrder == 3
		and #Config.Audio.AmbienceOrder == 3
		and #Config.Audio.VehicleLoopOrder == 3
		and #Config.Audio.SfxOrder == 7
		and Config.Audio.SourceManifestVersion == 1
		and Config.Audio.BattlefieldSourceManifestVersion == 2
		and Config.Audio.ReleaseQuality.Version == 2
		and Config.Audio.ReleaseQuality.SourceGate == "MASTERING_ACCEPTED"
		and Config.Audio.ReleaseQuality.ReportFile == "artifacts/audio/trifront_audio_release_report.json"
		and Config.Audio.ReleaseQuality.RequiredSourceAssets == 16
		and Config.Audio.ReleaseQuality.MaxBytesExclusive == 20000000
		and Config.Audio.ReleaseQuality.MaxDurationSecondsExclusive == 420
		and Config.Audio.ReleaseQuality.MaxSampleRate == 48000
		and Config.Audio.ReleaseQuality.RequiredBitDepth == 16
		and #Config.Audio.ReleaseQuality.AcceptedSourceChannels == 2
		and audioSourceMasters == 3
		and audioSourceAssets == 16
		and Config.Audio.Ambience.CLEAR ~= nil
		and Config.Audio.Ambience.OVERCAST ~= nil
		and Config.Audio.Ambience.DUST_FRONT ~= nil
		and Config.Audio.VehicleLoops.TANK_ENGINE.Looping == true
		and Config.Audio.VehicleLoops.JET_ENGINE.Looping == true
		and Config.Audio.VehicleLoops.JET_AFTERBURNER.Looping == true
		and Config.Audio.VehicleLoopRuntime.MaxTrackedVehicles == 6
		and Config.Audio.VehicleLoopRuntime.RefreshSeconds == 0.1
		and AudioSpec.ResolveVehicleLoopState("Tank", 0.5, true, false, 1).Valid == true
		and AudioSpec.ResolveVehicleLoopState("Tank", 0.5, true, false, 1).BaseSlotId == "TANK_ENGINE"
		and math.abs(AudioSpec.ResolveVehicleLoopState("Tank", 0.5, true, false, 1).BasePlaybackSpeed - 1.02) < 0.000001
		and AudioSpec.ResolveVehicleLoopState("Jet", 1, true, true, 1).BoostSlotId == "JET_AFTERBURNER"
		and AudioSpec.ResolveVehicleLoopState("Jet", 1, true, true, 1).BoostGain == 1
		and AudioSpec.ResolveVehicleLoopState("Boat", 1, true, true, 1).Valid == false
		and AudioSpec.ResolveVehicleLoopState("Boat", 1, true, true, 1).BaseGain == 0
		and audioTotal == 16
		and gameState:GetAttribute("AudioServiceReady") == true
		and gameState:GetAttribute("AudioVersion") == Config.Audio.Version
		and gameState:GetAttribute("AudioStyle") == Config.Audio.Style
		and gameState:GetAttribute("AudioConfiguredAssetCount") == audioTotal
		and gameState:GetAttribute("AudioValidAssetCount") == audioValid
		and gameState:GetAttribute("AudioStatus") == expectedAudioStatus
		and gameState:GetAttribute("AudioSourceManifestVersion") == 1
		and gameState:GetAttribute("AudioSourceMasterCount") == 3
		and gameState:GetAttribute("AudioBattlefieldSourceManifestVersion") == 2
		and gameState:GetAttribute("AudioSourceAssetCount") == 16
		and gameState:GetAttribute("AudioReleaseQualityVersion") == 2
		and gameState:GetAttribute("AudioReleaseSourceGate") == "MASTERING_ACCEPTED"
		and gameState:GetAttribute("AudioReleaseRequiredSourceAssetCount") == 16
		and gameState:GetAttribute("AudioReleaseStatus") == expectedAudioReleaseStatus
	resultFolder:SetAttribute("AudioReady", audioReady)
	resultFolder:SetAttribute("AudioVersion", Config.Audio.Version)
	resultFolder:SetAttribute("AudioConfiguredAssetCount", audioTotal)
	resultFolder:SetAttribute("AudioValidAssetCount", audioValid)
	resultFolder:SetAttribute("AudioStatus", gameState:GetAttribute("AudioStatus") or "")
	resultFolder:SetAttribute("AudioSourceMasterCount", audioSourceMasters)
	resultFolder:SetAttribute("AudioSourceAssetCount", audioSourceAssets)
	resultFolder:SetAttribute("AudioReleaseQualityVersion", Config.Audio.ReleaseQuality.Version)
	resultFolder:SetAttribute("AudioReleaseStatus", expectedAudioReleaseStatus)
	expect(audioReady, "Audio runtime contract failed")

	local combatIntegrityReady = Config.CombatIntegrity == CombatIntegritySpec
		and Config.CombatIntegrity.Version == 1
		and Config.CombatIntegrity.CanAct("Active", 100, false)
		and not Config.CombatIntegrity.CanAct("Victory", 100, false)
		and not Config.CombatIntegrity.CanAct("Active", 1, true)
		and math.abs(Config.CombatIntegrity.SafeLaunchDistance(2, 0.5) - 0.42) < 0.0001
		and Config.CombatIntegrity.IsValidUserId(42)
		and Config.CombatIntegrity.IsValidUserId(-42)
		and not Config.CombatIntegrity.IsValidUserId(math.huge)
	resultFolder:SetAttribute("CombatIntegrityReady", combatIntegrityReady)
	resultFolder:SetAttribute("CombatIntegrityVersion", Config.CombatIntegrity.Version)
	expect(combatIntegrityReady, "Combat integrity runtime contract failed")

	local acceptedLatency = InfantryShotRequestSpec.Evaluate(
		InfantryShotRequestSpec.Version,
		1,
		100 - InfantryShotRequestSpec.HighLatencyAcceptanceSeconds,
		100,
		0
	)
	local staleRequest = InfantryShotRequestSpec.Evaluate(
		InfantryShotRequestSpec.Version,
		2,
		100 - InfantryShotRequestSpec.MaximumAgeSeconds - 0.01,
		100,
		1
	)
	local futureRequest = InfantryShotRequestSpec.Evaluate(
		InfantryShotRequestSpec.Version,
		2,
		100 + InfantryShotRequestSpec.MaximumFutureLeadSeconds + 0.01,
		100,
		1
	)
	local shotRequestReady = Config.InfantryShotRequest == InfantryShotRequestSpec
		and InfantryShotRequestSpec.Version == 1
		and InfantryShotRequestSpec.MaximumAgeSeconds == 0.5
		and InfantryShotRequestSpec.MaximumFutureLeadSeconds == 0.1
		and InfantryShotRequestSpec.HighLatencyAcceptanceSeconds == 0.35
		and #InfantryShotRequestSpec.CodeOrder == 11
		and acceptedLatency.Accepted
		and acceptedLatency.Code == InfantryShotRequestSpec.Codes.ACCEPTED
		and not staleRequest.Accepted
		and staleRequest.Code == InfantryShotRequestSpec.Codes.STALE
		and not futureRequest.Accepted
		and futureRequest.Code == InfantryShotRequestSpec.Codes.FUTURE
		and gameState:GetAttribute("ShotRequestReady") == true
		and gameState:GetAttribute("ShotRequestVersion") == InfantryShotRequestSpec.Version
		and gameState:GetAttribute("ShotRequestMaximumAgeMs") == 500
		and gameState:GetAttribute("ShotRequestMaximumFutureMs") == 100
		and gameState:GetAttribute("ShotRequestAcceptedTotal") == 0
		and gameState:GetAttribute("ShotRequestRejectedTotal") == 0
		and gameState:GetAttribute("ShotRequestLastCode") == InfantryShotRequestSpec.Codes.INITIAL
		and gameState:GetAttribute("ShotRequestRevision") == 0
	resultFolder:SetAttribute("ShotRequestReady", shotRequestReady)
	resultFolder:SetAttribute("ShotRequestVersion", InfantryShotRequestSpec.Version)
	resultFolder:SetAttribute("ShotRequestMaximumAgeMs", InfantryShotRequestSpec.MaximumAgeSeconds * 1000)
	resultFolder:SetAttribute("ShotRequestMaximumFutureMs", InfantryShotRequestSpec.MaximumFutureLeadSeconds * 1000)
	expect(shotRequestReady, "Infantry shot request runtime contract failed")

	local networkContext = {
		LoadoutId = "ASSAULT",
		StartAmmo = 30,
		MagazineSize = 30,
		FireIntervalSeconds = 0.11,
		RoundPhase = "Active",
		InfantryReady = true,
	}
	local networkCapture = assert(
		NetworkAcceptanceSpec.CreateCapture("LATENCY_350", 0, 20, 0, networkContext)
	)
	for sequence = 1, 20 do
		NetworkAcceptanceSpec.Record(networkCapture, sequence, 0.35, "ACCEPTED", true)
		NetworkAcceptanceSpec.RecordGameplay(networkCapture, sequence, true, "APPLIED")
	end
	local networkScenario = NetworkAcceptanceSpec.FinalizeCapture(networkCapture)
	local incompleteGameplayCapture = assert(
		NetworkAcceptanceSpec.CreateCapture("LATENCY_100", 20, 20, 0, networkContext)
	)
	for sequence = 21, 40 do
		NetworkAcceptanceSpec.Record(
			incompleteGameplayCapture,
			sequence,
			0.1,
			"ACCEPTED",
			true
		)
	end
	local incompleteGameplay = NetworkAcceptanceSpec.FinalizeCapture(
		incompleteGameplayCapture
	)
	local networkSuite = NetworkAcceptanceSpec.CreateSuite()
	local networkApplied = NetworkAcceptanceSpec.ApplyResult(networkSuite, networkScenario)
	local networkSuiteResult = NetworkAcceptanceSpec.EvaluateSuite(networkSuite)
	local networkAcceptanceReady = Config.NetworkAcceptance == NetworkAcceptanceSpec
		and NetworkAcceptanceSpec.Version == 2
		and #NetworkAcceptanceSpec.ScenarioOrder == 4
		and NetworkAcceptanceSpec.MinimumRequestsPerScenario == 20
		and NetworkAcceptanceSpec.MinimumAcceptancePercent == 95
		and NetworkAcceptanceSpec.MinimumInTargetPercent == 80
		and NetworkAcceptanceSpec.MinimumGameplayApplicationPercent == 95
		and NetworkAcceptanceSpec.GameplaySpacingMarginSeconds == 0.03
		and networkScenario.Ready
		and networkScenario.Passed
		and networkScenario.Code == "PASS"
		and networkScenario.ReceivedCount == 20
		and networkScenario.AcceptedCount == 20
		and networkScenario.AverageAgeMs == 350
		and networkScenario.P95AgeMs == 350
		and networkScenario.SequenceGapCount == 0
		and networkScenario.SequenceViolationCount == 0
		and networkScenario.ContextLoadoutId == "ASSAULT"
		and networkScenario.ContextStartAmmo == 30
		and networkScenario.ContextMagazineSize == 30
		and networkScenario.ContextFireIntervalMs == 110
		and networkScenario.GameplayObservedCount == 20
		and networkScenario.GameplayAppliedCount == 20
		and networkScenario.GameplayRejectedCount == 0
		and networkScenario.GameplayMissingCount == 0
		and networkScenario.GameplayViolationCount == 0
		and networkScenario.GameplayApplicationPercent == 100
		and incompleteGameplay.Ready
		and not incompleteGameplay.Passed
		and incompleteGameplay.Code == "GAMEPLAY_OUTCOME_INCOMPLETE"
		and incompleteGameplay.GameplayMissingCount == 20
		and networkApplied
		and not networkSuiteResult.Ready
		and not networkSuiteResult.Passed
		and networkSuiteResult.Code == "SCENARIO_PENDING"
		and networkSuiteResult.PendingScenarioId == "LATENCY_100"
		and gameState:GetAttribute("NetworkAcceptanceServiceReady") == true
		and gameState:GetAttribute("NetworkAcceptanceVersion") == NetworkAcceptanceSpec.Version
		and gameState:GetAttribute("NetworkAcceptanceReady") == false
		and gameState:GetAttribute("NetworkAcceptancePassed") == false
		and gameState:GetAttribute("NetworkAcceptanceCode") == "SCENARIO_PENDING"
		and gameState:GetAttribute("NetworkAcceptanceLastUserId") == 0
		and gameState:GetAttribute("NetworkAcceptanceLastScenario") == ""
		and gameState:GetAttribute("NetworkAcceptanceRevision") == 0
	resultFolder:SetAttribute("NetworkAcceptanceReady", networkAcceptanceReady)
	resultFolder:SetAttribute("NetworkAcceptanceVersion", NetworkAcceptanceSpec.Version)
	resultFolder:SetAttribute("NetworkAcceptanceScenarioCount", #NetworkAcceptanceSpec.ScenarioOrder)
	resultFolder:SetAttribute(
		"NetworkAcceptanceGameplayApplicationPercent",
		NetworkAcceptanceSpec.MinimumGameplayApplicationPercent
	)
	resultFolder:SetAttribute("NetworkAcceptanceGameplayReady", networkAcceptanceReady)
	expect(networkAcceptanceReady, "Network acceptance runtime contract failed")

	local lagAge = LagCompensationSpec.ResolveAge(0.35)
	local lagHistory = LagCompensationSpec.ResolveHistoryWindow({
		{ ServerTime = 10 },
		{ ServerTime = 10.05 },
	}, 10.025)
	local lagSphereDistance = LagCompensationSpec.RaySphereDistance(
		{ X = 0, Y = 0, Z = 0 },
		{ X = 0, Y = 0, Z = -1 },
		{ X = 0, Y = 0, Z = -10 },
		1,
		20
	)
	local lagBodyDistance = LagCompensationSpec.RayAabbDistance(
		{ X = 0, Y = 0, Z = 0 },
		{ X = 0, Y = 0, Z = -1 },
		{ X = 0, Y = 0, Z = -10 },
		LagCompensationSpec.BodyHalfSize,
		20
	)
	local lagShadow = LagCompensationSpec.ResolveObservation(0, 42, false, false)
	local lagMatch = LagCompensationSpec.ResolveObservation(42, 42, false, false)
	local lagCompensationReady = Config.LagCompensation == LagCompensationSpec
		and LagCompensationSpec.Version == 1
		and LagCompensationSpec.Mode == "SHADOW_ONLY"
		and LagCompensationSpec.SampleIntervalSeconds == 0.05
		and LagCompensationSpec.HistorySeconds == 0.75
		and LagCompensationSpec.MaximumSnapshots == 18
		and LagCompensationSpec.MaximumRewindSeconds == 0.5
		and LagCompensationSpec.MaximumInterpolationGapSeconds == 0.125
		and lagAge.Eligible
		and lagHistory.Eligible
		and lagHistory.Code == LagCompensationSpec.Codes.INTERPOLATED
		and math.abs(lagHistory.Alpha - 0.5) < 0.0001
		and lagSphereDistance ~= nil
		and math.abs(lagSphereDistance - 9) < 0.0001
		and lagBodyDistance ~= nil
		and lagBodyDistance > 0
		and lagShadow.Code == LagCompensationSpec.Codes.SHADOW_HIT
		and lagShadow.MayApplyDamage == false
		and lagMatch.Code == LagCompensationSpec.Codes.MATCH
		and lagMatch.MayApplyDamage == false
		and gameState:GetAttribute("LagCompensationServiceReady") == true
		and gameState:GetAttribute("LagCompensationVersion") == LagCompensationSpec.Version
		and gameState:GetAttribute("LagCompensationMode") == LagCompensationSpec.Mode
		and gameState:GetAttribute("LagCompensationSampleIntervalMs") == 50
		and gameState:GetAttribute("LagCompensationHistoryMs") == 750
		and gameState:GetAttribute("LagCompensationMaximumRewindMs") == 500
		and gameState:GetAttribute("LagCompensationMaximumSnapshots") == 18
		and gameState:GetAttribute("LagCompensationEvaluationTotal") == 0
		and gameState:GetAttribute("LagCompensationShadowCandidateTotal") == 0
		and gameState:GetAttribute("LagCompensationMatchTotal") == 0
		and gameState:GetAttribute("LagCompensationErrorTotal") == 0
		and gameState:GetAttribute("LagCompensationLastCode") == LagCompensationSpec.Codes.INITIAL
		and gameState:GetAttribute("LagCompensationRevision") == 0
		and gameState:GetAttribute("LagCompensationApplied") == false
	resultFolder:SetAttribute("LagCompensationReady", lagCompensationReady)
	resultFolder:SetAttribute("LagCompensationVersion", LagCompensationSpec.Version)
	resultFolder:SetAttribute("LagCompensationMode", LagCompensationSpec.Mode)
	resultFolder:SetAttribute("LagCompensationMaximumRewindMs", LagCompensationSpec.MaximumRewindSeconds * 1000)
	expect(lagCompensationReady, "Lag compensation shadow-only runtime contract failed")

	local guardPolicyCount, guardIngressCount = RemoteGuardSpec.CountPolicies()
	local remoteGuardReady = Config.RemoteGuard == RemoteGuardSpec
		and Config.RemoteGuard.Version == 2
		and Config.RemoteGuard.Mode == "THROTTLE_ONLY"
		and guardPolicyCount == 14
		and guardIngressCount == 13
		and Config.RemoteGuard.AggregatePolicy.Rate == 48
		and Config.RemoteGuard.AggregatePolicy.Burst == 32
		and Config.RemoteGuard.AggregatePolicy.ExpectedMaxRate == 24
		and Config.RemoteGuard.Policies.FireWeapon.Rate >= 16
		and Config.RemoteGuard.Policies.VehicleAim.Rate >= 20
		and Config.RemoteGuard.Policies.VehicleAbility.Rate >= 4
		and Config.RemoteGuard.Policies.MovementStateRequest.Rate >= 8
		and Config.RemoteGuard.Policies.ReviveCancel ~= nil
		and gameState:GetAttribute("RemoteGuardServiceReady") == true
		and gameState:GetAttribute("RemoteGuardVersion") == Config.RemoteGuard.Version
		and gameState:GetAttribute("RemoteGuardMode") == Config.RemoteGuard.Mode
		and gameState:GetAttribute("RemoteGuardPolicyCount") == guardPolicyCount
		and gameState:GetAttribute("RemoteGuardIngressCount") == guardIngressCount
		and gameState:GetAttribute("RemoteGuardAggregateRate") == Config.RemoteGuard.AggregatePolicy.Rate
		and gameState:GetAttribute("RemoteGuardAggregateBurst") == Config.RemoteGuard.AggregatePolicy.Burst
		and gameState:GetAttribute("RemoteGuardRejectedTotal") == 0
		and gameState:GetAttribute("RemoteGuardAggregateRejectedTotal") == 0
		and gameState:GetAttribute("RemoteGuardUnknownPolicyCount") == 0
	resultFolder:SetAttribute("RemoteGuardReady", remoteGuardReady)
	resultFolder:SetAttribute("RemoteGuardVersion", Config.RemoteGuard.Version)
	resultFolder:SetAttribute("RemoteGuardPolicyCount", guardPolicyCount)
	resultFolder:SetAttribute("RemoteGuardAggregateRate", Config.RemoteGuard.AggregatePolicy.Rate)
	resultFolder:SetAttribute("RemoteGuardAggregateBurst", Config.RemoteGuard.AggregatePolicy.Burst)
	resultFolder:SetAttribute("RemoteGuardRejectedTotal", gameState:GetAttribute("RemoteGuardRejectedTotal") or 0)
	resultFolder:SetAttribute(
		"RemoteGuardAggregateRejectedTotal",
		gameState:GetAttribute("RemoteGuardAggregateRejectedTotal") or 0
	)
	expect(remoteGuardReady, "Remote guard runtime contract failed")

	do
		local monetizationTotal, monetizationConfigured = Config.Monetization.CountConfigured()
		local productTotal, productConfigured = Config.Monetization.CountConfiguredProducts()
		local monetizationCatalogValid, monetizationCatalogCode = Config.Monetization.ValidateCatalog()
		local productionConfigValid = select(1, ProductionConfig.Validate())
		local passCatalogReady = Config.Monetization.IsCosmeticCatalogReady()
		local productCatalogReady = Config.Monetization.IsProductCatalogReady()
		local expectedPassAuditCode =
			if passCatalogReady then "CATALOG_AUDIT_STUDIO_BLOCKED" else "CATALOG_AUDIT_UNCONFIGURED"
		local expectedProductAuditCode =
			if productCatalogReady then "CATALOG_AUDIT_STUDIO_BLOCKED" else "CATALOG_AUDIT_UNCONFIGURED"
		local expectedCatalogStatus = if monetizationConfigured == 0
			then "MISSING_IDS"
			else if monetizationConfigured < monetizationTotal then "PARTIAL_IDS" else "CONFIGURED_IDS"
		local expectedProductCatalogStatus = if productConfigured == 0
			then "MISSING_IDS"
			else if productConfigured < productTotal then "PARTIAL_IDS" else "CONFIGURED_IDS"
		local seenPassIds = {}
		local seenProductIds = {}
		local studioIngressReady, studioIngressCode = MonetizationSpec.ResolveReceiptIngress(
			true,
			true,
			"DataStore",
			true,
			true
		)
		local environmentIngressReady, environmentIngressCode = MonetizationSpec.ResolveReceiptIngress(
			false,
			false,
			"DataStore",
			true,
			true
		)
		local persistenceIngressReady, persistenceIngressCode = MonetizationSpec.ResolveReceiptIngress(
			false,
			true,
			"Memory",
			true,
			true
		)
		local unavailableIngressReady, unavailableIngressCode = MonetizationSpec.ResolveReceiptIngress(
			false,
			true,
			"DataStore",
			false,
			true
		)
		local cloudIngressReady, cloudIngressCode = MonetizationSpec.ResolveReceiptIngress(
			false,
			true,
			"DataStore",
			true,
			false
		)
		local durableIngressReady, durableIngressCode = MonetizationSpec.ResolveReceiptIngress(
			false,
			true,
			"DataStore",
			true,
			true
		)
		local unconfiguredAuditReady, unconfiguredAuditCode = MonetizationSpec.ResolveMarketplaceCatalogAudit(
			false,
			false,
			true,
			false,
			0,
			2,
			0
		)
		local studioAuditReady, studioAuditCode = MonetizationSpec.ResolveMarketplaceCatalogAudit(
			true,
			true,
			true,
			false,
			0,
			2,
			0
		)
		local pendingAuditReady, pendingAuditCode = MonetizationSpec.ResolveMarketplaceCatalogAudit(
			true,
			false,
			true,
			false,
			0,
			2,
			0
		)
		local verifiedAuditReady, verifiedAuditCode = MonetizationSpec.ResolveMarketplaceCatalogAudit(
			true,
			false,
			true,
			true,
			2,
			2,
			0
		)
		local listingValid, listingCode, listingPrice = MonetizationSpec.ValidateMarketplaceListing({
			Name = "Runtime audit fixture",
			IsForSale = true,
			PriceInRobux = 10,
			Creator = { Id = 42 },
		}, 42)
		local monetizationReady = Config.Monetization == MonetizationSpec
			and Config.Production == ProductionConfig
			and productionConfigValid
			and monetizationCatalogValid
			and Config.Monetization.Version == 8
			and Config.Monetization.ReceiptIngressPolicyVersion == 2
			and Config.Monetization.CatalogAuditPolicyVersion == 1
			and Config.Monetization.OwnerGrantPolicyVersion == 1
			and Config.Monetization.IsOwnerUserId(Config.Monetization.OwnerUserIds[1])
			and Config.Monetization.ResolveMembership({}, true).TierKey == "COMMANDER_INSIGNIA"
			and Config.Monetization.ResolveMembership({}, true).IsHighest == true
			and studioIngressReady == false
			and studioIngressCode == "RECEIPT_STUDIO_BLOCKED"
			and environmentIngressReady == false
			and environmentIngressCode == "RECEIPT_ENVIRONMENT_BLOCKED"
			and persistenceIngressReady == false
			and persistenceIngressCode == "RECEIPT_PERSISTENCE_NOT_DURABLE"
			and unavailableIngressReady == false
			and unavailableIngressCode == "RECEIPT_PERSISTENCE_NOT_DURABLE"
			and cloudIngressReady == false
			and cloudIngressCode == "RECEIPT_CLOUD_UNVERIFIED"
			and durableIngressReady == true
			and durableIngressCode == "RECEIPT_INGRESS_READY"
			and unconfiguredAuditReady == false
			and unconfiguredAuditCode == "CATALOG_AUDIT_UNCONFIGURED"
			and studioAuditReady == false
			and studioAuditCode == "CATALOG_AUDIT_STUDIO_BLOCKED"
			and pendingAuditReady == false
			and pendingAuditCode == "CATALOG_AUDIT_PENDING"
			and verifiedAuditReady == true
			and verifiedAuditCode == "CATALOG_AUDIT_READY"
			and listingValid == true
			and listingCode == "LISTING_VERIFIED"
			and listingPrice == 10
			and MonetizationSpec.ExtractDeveloperProductId({ ProductId = 42 }) == 42
			and Config.Monetization.Enabled == ProductionConfig.GamePassesEnabled
			and Config.Monetization.ProductsEnabled == ProductionConfig.DeveloperProductsEnabled
			and monetizationTotal == 2
			and productTotal == 3
			and Config.Monetization.Passes.FRONTLINE_SUPPORTER.PassId
				== ProductionConfig.PassIds.FRONTLINE_SUPPORTER
			and Config.Monetization.Passes.COMMANDER_INSIGNIA.PassId
				== ProductionConfig.PassIds.COMMANDER_INSIGNIA
			and Config.Monetization.Products.CREDITS_FIELD.ProductId
				== ProductionConfig.ProductIds.CREDITS_FIELD
			and Config.Monetization.Products.CREDITS_STRIKE.ProductId
				== ProductionConfig.ProductIds.CREDITS_STRIKE
			and Config.Monetization.Products.CREDITS_COMMAND.ProductId
				== ProductionConfig.ProductIds.CREDITS_COMMAND
			and Config.Monetization.Products.CREDITS_FIELD.CreditAmount == 50
			and Config.Monetization.Products.CREDITS_STRIKE.CreditAmount == 150
			and Config.Monetization.Products.CREDITS_COMMAND.CreditAmount == 400
			and Config.Monetization.ResolveDisplayPass({
				FRONTLINE_SUPPORTER = true,
				COMMANDER_INSIGNIA = true,
			}) == Config.Monetization.Passes.COMMANDER_INSIGNIA
			and monetizationTotal == #Config.Monetization.PassOrder
			and gameState:GetAttribute("MonetizationServiceReady") == true
			and gameState:GetAttribute("MonetizationVersion") == Config.Monetization.Version
			and gameState:GetAttribute("MonetizationPassCount") == monetizationTotal
			and gameState:GetAttribute("MonetizationConfiguredPassCount") == monetizationConfigured
			and gameState:GetAttribute("MonetizationCatalogStatus") == expectedCatalogStatus
			and gameState:GetAttribute("MonetizationProductCount") == productTotal
			and gameState:GetAttribute("MonetizationConfiguredProductCount") == productConfigured
			and gameState:GetAttribute("MonetizationProductCatalogStatus") == expectedProductCatalogStatus
			and gameState:GetAttribute("MonetizationMode") == "STUDIO_DISABLED"
			and gameState:GetAttribute("MonetizationEnabled") == false
			and gameState:GetAttribute("DeveloperProductsEnabled") == false
			and gameState:GetAttribute("MarketplaceCatalogAuditPolicyVersion") == 1
			and gameState:GetAttribute("MarketplaceCatalogAuditRunCount") == 0
			and gameState:GetAttribute("MarketplaceCatalogAuditRequestCount") == 0
			and gameState:GetAttribute("MarketplaceCatalogAuditInProgress") == false
			and gameState:GetAttribute("MarketplacePassCatalogAuditCompleted") == false
			and gameState:GetAttribute("MarketplacePassCatalogAuditCode") == expectedPassAuditCode
			and gameState:GetAttribute("MarketplacePassCatalogAuditExpectedCount") == monetizationTotal
			and gameState:GetAttribute("MarketplacePassCatalogAuditVerifiedCount") == 0
			and gameState:GetAttribute("MarketplacePassCatalogAuditFailureCount") == 0
			and gameState:GetAttribute("MarketplacePassCatalogAuditLastFailureKey") == ""
			and gameState:GetAttribute("MarketplacePassCatalogAuditLastFailureCode") == "NONE"
			and gameState:GetAttribute("MarketplaceProductCatalogAuditCompleted") == false
			and gameState:GetAttribute("MarketplaceProductCatalogAuditCode") == expectedProductAuditCode
			and gameState:GetAttribute("MarketplaceProductCatalogAuditExpectedCount") == productTotal
			and gameState:GetAttribute("MarketplaceProductCatalogAuditVerifiedCount") == 0
			and gameState:GetAttribute("MarketplaceProductCatalogAuditFailureCount") == 0
			and gameState:GetAttribute("MarketplaceProductCatalogAuditLastFailureKey") == ""
			and gameState:GetAttribute("MarketplaceProductCatalogAuditLastFailureCode") == "NONE"
			and gameState:GetAttribute("MarketplaceDeveloperProductUniverseCatalogVerified") == false
			and gameState:GetAttribute("ExternalOwnershipQueryCount") == 0
			and gameState:GetAttribute("PurchaseFinishedCount") == 0
			and gameState:GetAttribute("ReceiptProcessedCount") == 0
			and gameState:GetAttribute("ReceiptDeferredCount") == 0
			and gameState:GetAttribute("ReceiptIngressBlockedCount") == 0
			and gameState:GetAttribute("LastReceiptCode") == "NONE"
			and gameState:GetAttribute("MarketplaceReceiptIngressPolicyVersion") == 2
			and gameState:GetAttribute("MarketplaceReceiptHandlerInstalled") == true
			and gameState:GetAttribute("MarketplaceReceiptIngressReady") == false
			and gameState:GetAttribute("MarketplaceReceiptIngressCode") == "RECEIPT_STUDIO_BLOCKED"
			and gameState:GetAttribute("MarketplaceReceiptPersistenceMode") == "Memory"
			and gameState:GetAttribute("MarketplaceReceiptPersistenceCloudReady") == false
			and gameState:GetAttribute("MarketplaceReceiptPersistenceCloudCode")
				== "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
		for _, passKey in Config.Monetization.PassOrder do
			local pass = Config.Monetization.Passes[passKey]
			expect(pass ~= nil and pass.Key == passKey, "Monetization pass missing: " .. tostring(passKey))
			if pass then
				expect(pass.BenefitKind == "COSMETIC", "Paid pass is not cosmetic: " .. tostring(passKey))
				expect(pass.GameplayImpact == "NONE", "Paid pass has gameplay impact: " .. tostring(passKey))
				if Config.Monetization.IsValidPassId(pass.PassId) then
					expect(not seenPassIds[pass.PassId], "Duplicate monetization pass id")
					seenPassIds[pass.PassId] = true
				end
			end
		end
		for _, productKey in Config.Monetization.ProductOrder do
			local product = Config.Monetization.Products[productKey]
			expect(product ~= nil and product.Key == productKey, "Developer product missing: " .. tostring(productKey))
			if product then
				expect(product.BenefitKind == "CONSUMABLE", "Developer product is not consumable: " .. tostring(productKey))
				expect(product.GameplayImpact == "CREDITS", "Developer product impact mismatch: " .. tostring(productKey))
				expect(product.CreditAmount > 0, "Developer product Credits missing: " .. tostring(productKey))
				if Config.Monetization.IsValidProductId(product.ProductId) then
					expect(not seenProductIds[product.ProductId], "Duplicate developer product id")
					seenProductIds[product.ProductId] = true
				end
			end
		end
		resultFolder:SetAttribute("MonetizationReady", monetizationReady)
		resultFolder:SetAttribute("MonetizationVersion", Config.Monetization.Version)
		resultFolder:SetAttribute("MonetizationPassCount", monetizationTotal)
		resultFolder:SetAttribute("MonetizationConfiguredPassCount", monetizationConfigured)
		resultFolder:SetAttribute("MonetizationCatalogStatus", expectedCatalogStatus)
		resultFolder:SetAttribute("MonetizationCatalogValidation", monetizationCatalogCode)
		resultFolder:SetAttribute("MonetizationProductCount", productTotal)
		resultFolder:SetAttribute("MonetizationConfiguredProductCount", productConfigured)
		resultFolder:SetAttribute("MonetizationProductCatalogStatus", expectedProductCatalogStatus)
		resultFolder:SetAttribute("MonetizationMode", gameState:GetAttribute("MonetizationMode") or "")
		resultFolder:SetAttribute(
			"MarketplaceCatalogAuditPolicyVersion",
			gameState:GetAttribute("MarketplaceCatalogAuditPolicyVersion") or 0
		)
		resultFolder:SetAttribute(
			"MarketplacePassCatalogAuditCode",
			gameState:GetAttribute("MarketplacePassCatalogAuditCode") or ""
		)
		resultFolder:SetAttribute(
			"MarketplaceProductCatalogAuditCode",
			gameState:GetAttribute("MarketplaceProductCatalogAuditCode") or ""
		)
		resultFolder:SetAttribute(
			"MarketplaceDeveloperProductUniverseCatalogVerified",
			gameState:GetAttribute("MarketplaceDeveloperProductUniverseCatalogVerified") == true
		)
		resultFolder:SetAttribute(
			"MarketplaceReceiptIngressPolicyVersion",
			gameState:GetAttribute("MarketplaceReceiptIngressPolicyVersion") or 0
		)
		resultFolder:SetAttribute(
			"MarketplaceReceiptHandlerInstalled",
			gameState:GetAttribute("MarketplaceReceiptHandlerInstalled") == true
		)
		resultFolder:SetAttribute(
			"MarketplaceReceiptIngressReady",
			gameState:GetAttribute("MarketplaceReceiptIngressReady") == true
		)
		resultFolder:SetAttribute(
			"MarketplaceReceiptIngressCode",
			gameState:GetAttribute("MarketplaceReceiptIngressCode") or ""
		)
		resultFolder:SetAttribute(
			"MarketplaceReceiptPersistenceMode",
			gameState:GetAttribute("MarketplaceReceiptPersistenceMode") or ""
		)
		resultFolder:SetAttribute(
			"MarketplaceReceiptPersistenceCloudReady",
			gameState:GetAttribute("MarketplaceReceiptPersistenceCloudReady") == true
		)
		resultFolder:SetAttribute(
			"MarketplaceReceiptPersistenceCloudCode",
			gameState:GetAttribute("MarketplaceReceiptPersistenceCloudCode") or ""
		)
		expect(monetizationReady, "Monetization runtime contract failed")
	end

	local shopItemCount = 0
	local rawShopItemCount = 0
	local shopIds = {}
	local shopCatalogValid, shopCatalogCode = Config.Shop.ValidateCatalog()
	local shopReady = typeof(Config.Shop) == "table"
		and Config.Shop.Version == 6
		and Config.Shop.VehicleLicenseMaxDeploymentsPerRound == 2
		and typeof(Config.Shop.Items) == "table"
		and typeof(Config.Shop.ItemOrder) == "table"
		and typeof(Config.Shop.ResolvePlayerProfile) == "function"
		and typeof(Config.Shop.ResolveVehicleAccess) == "function"
		and typeof(Config.Shop.ResolveLoadoutUnlock) == "function"
	if shopReady then
		for _, itemId in Config.Shop.ItemOrder do
			local item = Config.Shop.Items[itemId]
			shopItemCount += 1
			expect(not shopIds[itemId], "Duplicate shop item id: " .. tostring(itemId))
			shopIds[itemId] = true
			expect(item ~= nil and item.Id == itemId, "Shop item missing: " .. tostring(itemId))
			if item then
				expect(
					item.Slot == "Armor" or item.Slot == "Weapon" or item.Slot == "Tactical" or item.Slot == "Vehicle",
					"Shop item has invalid slot: " .. tostring(itemId)
				)
				expect(typeof(item.Cost) == "number" and item.Cost >= 0 and item.Cost == math.floor(item.Cost), "Invalid shop cost: " .. tostring(itemId))
				expect(
					item.OwnershipScope == "PERMANENT" or item.OwnershipScope == "ROUND",
					"Invalid shop ownership scope: " .. tostring(itemId)
				)
			end
		end
		for _ in Config.Shop.Items do
			rawShopItemCount += 1
		end
		local reinforced = Config.Shop.Items.ARMOR_REINFORCED
		local supportUnlock = Config.Shop.Items.WEAPON_MG60
		local marksmanUnlock = Config.Shop.Items.WEAPON_DMR52
		local frag = Config.Shop.Items.TACTICAL_FRAG
		local smoke = Config.Shop.Items.TACTICAL_SMOKE
		local fieldSupply = Config.Shop.Items.TACTICAL_FIELD_SUPPLY
		local tankLicense = Config.Shop.Items.VEHICLE_TANK_LICENSE
		local jetLicense = Config.Shop.Items.VEHICLE_JET_LICENSE
		local profile = Config.Shop.ResolvePlayerProfile({ MaxHealth = 100, WalkSpeed = 18, JumpPower = 50 }, "ARMOR_REINFORCED")
		shopReady = shopCatalogValid
			and shopCatalogCode == "OK"
			and shopItemCount == 9
			and rawShopItemCount == shopItemCount
			and Config.Shop.DefaultEquipped.Armor == "ARMOR_STANDARD"
			and reinforced ~= nil
			and reinforced.Cost == 25
			and supportUnlock ~= nil
			and supportUnlock.Cost == 35
			and supportUnlock.Equipable == false
			and supportUnlock.LoadoutId == "SUPPORT"
			and marksmanUnlock ~= nil
			and marksmanUnlock.Cost == 45
			and marksmanUnlock.Equipable == false
			and marksmanUnlock.LoadoutId == "MARKSMAN"
			and Config.Shop.ResolveLoadoutUnlock("SUPPORT") == supportUnlock
			and Config.Shop.ResolveLoadoutUnlock("MARKSMAN") == marksmanUnlock
			and Config.Shop.ResolveLoadoutUnlock("ASSAULT") == nil
			and frag ~= nil
			and frag.Cost == 20
			and frag.Effects.MaxCharges == 1
			and frag.Effects.BlastRadius == 24
			and smoke ~= nil
			and smoke.Cost == 15
			and smoke.Effects.MaxCharges == 2
			and smoke.Effects.DurationSeconds == 14
			and Config.Shop.ResolveTactical("TACTICAL_FRAG") == frag
			and Config.Shop.ResolveTactical("TACTICAL_SMOKE") == smoke
			and fieldSupply ~= nil
			and fieldSupply.Cost == 30
			and fieldSupply.Effects.SupplyRadius == 20
			and fieldSupply.Effects.HealthPerPulse == 8
			and fieldSupply.Effects.AmmoPerPulse == 14
			and Config.Shop.ResolveTactical("TACTICAL_FIELD_SUPPLY") == fieldSupply
			and tankLicense ~= nil
			and tankLicense.Cost == 40
			and tankLicense.OwnershipScope == "ROUND"
			and tankLicense.Equipable == false
			and jetLicense ~= nil
			and jetLicense.Cost == 60
			and jetLicense.OwnershipScope == "ROUND"
			and jetLicense.Equipable == false
			and Config.Shop.ResolveVehicleAccess("Tank") == tankLicense
			and Config.Shop.ResolveVehicleAccess("Jet") == jetLicense
			and profile.MaxHealth == 125
			and math.abs(profile.WalkSpeed - 16.56) <= 0.001
	end
	resultFolder:SetAttribute("ShopItemCount", shopItemCount)
	resultFolder:SetAttribute("ShopRawItemCount", rawShopItemCount)
	resultFolder:SetAttribute("ShopCatalogValidation", shopCatalogCode)
	resultFolder:SetAttribute("ShopReady", shopReady)
	expect(shopReady, "Shop runtime config failed")
	local throwablesFolder = runtime:WaitForChild("Throwables", 10)
	local throwableReady = throwablesFolder ~= nil and throwablesFolder:IsA("Folder")
	resultFolder:SetAttribute("TacticalItemCount", 3)
	resultFolder:SetAttribute("VehicleAccessItemCount", 2)
	resultFolder:SetAttribute("VehicleDeploymentLimit", Config.Shop.VehicleLicenseMaxDeploymentsPerRound)
	resultFolder:SetAttribute("WeaponUnlockItemCount", 2)
	resultFolder:SetAttribute("ThrowableReady", throwableReady)
	expect(throwableReady, "Runtime Throwables folder missing")

	local baseCount = 0
	resultFolder:SetAttribute("BaseInteriorDetailBaseCount", 0)
	resultFolder:SetAttribute("BaseArchitectureDetailBaseCount", 0)
	resultFolder:SetAttribute("JetAccessWorldRouteBaseCount", 0)
	resultFolder:SetAttribute("JetAccessWorldRouteSampleCount", 0)
	local tankServiceGantryNames = {
		"TankServiceGantryLeftPost",
		"TankServiceGantryRightPost",
		"TankServiceGantryBeam",
	}
	for _, baseData in Config.Bases do
		local state = basesState:FindFirstChild(baseData.Id)
		local model = runtime:FindFirstChild(baseData.Id)
		local initialTeam = Config.TeamById[baseData.InitialTeamId]
		local expectedPaletteKey = initialTeam and FactionVisualSpec.ResolvePaletteKey(initialTeam.Key) or "Neutral"
		if state and state:IsA("Folder") then
			baseCount += 1
			expect(state:GetAttribute("OwnerTeamId") == baseData.InitialTeamId, baseData.Id .. " initial owner mismatch")
			expect(state:GetAttribute("CaptureTeamId") == 0, baseData.Id .. " capture team should start at 0")
			expect(state:GetAttribute("CaptureProgress") == 0, baseData.Id .. " capture progress should start at 0")
			expect(state:GetAttribute("Contested") == false, baseData.Id .. " should not start contested")
			expect(state:GetAttribute("LeadingTeamId") == 0, baseData.Id .. " leading team should start at 0")
			expect(state:GetAttribute("LeadAdvantage") == 0, baseData.Id .. " lead advantage should start at 0")
			expect(state:GetAttribute("CaptureMultiplier") == 1, baseData.Id .. " capture multiplier should start at 1")
			expect(typeof(state:GetAttribute("CaptureRevision")) == "number", baseData.Id .. " capture revision missing")
			expect(state:GetAttribute("VisualPaletteKey") == expectedPaletteKey, baseData.Id .. " state palette mismatch")
			expect(state:GetAttribute("VisualPaletteVersion") == FactionVisualSpec.Version, baseData.Id .. " state palette version mismatch")
		else
			fail("Base state missing: " .. baseData.Id)
		end
		expect(model ~= nil and model:IsA("Model") and model:GetAttribute("BaseId") == baseData.Id, "Runtime base missing: " .. baseData.Id)
		if model and model:IsA("Model") then
			expect(model:GetAttribute("VisualPaletteKey") == expectedPaletteKey, baseData.Id .. " model palette mismatch")
			expect(model:GetAttribute("VisualPaletteVersion") == FactionVisualSpec.Version, baseData.Id .. " model palette version mismatch")
			expect(model:GetAttribute("VisualPaletteOwnerMode") == "INITIAL_FACTION", baseData.Id .. " palette ownership mode mismatch")
			expect(model:GetAttribute("SectorLayoutVersion") == BaseSectorLayout.Version, baseData.Id .. " sector layout version mismatch")
			local ownedSpawn = model:FindFirstChild("OwnedSpawn")
			local expectedSpawnLook = (
				CFrame.lookAt(baseData.Position, Vector3.zero)
				* CFrame.Angles(0, math.rad(BaseSectorLayout.OwnedSpawnYawDegrees), 0)
			).LookVector
			expect(
				ownedSpawn ~= nil
					and ownedSpawn:IsA("SpawnLocation")
					and ownedSpawn.CFrame.LookVector:Dot(expectedSpawnLook) >= 0.999,
				baseData.Id .. " owned spawn does not face the jet-access route"
			)
			expect(
				ownedSpawn ~= nil
					and ownedSpawn:GetAttribute("SpawnFacingPolicyVersion")
						== BaseSectorLayout.OwnedSpawnFacingPolicyVersion
					and ownedSpawn:GetAttribute("SpawnFacingYawDegrees")
						== BaseSectorLayout.OwnedSpawnYawDegrees,
				baseData.Id .. " owned spawn facing policy is not published"
			)
			local reinforcementSpawn = model:FindFirstChild("ReinforcementSpawn")
			for spawnName, logicalSpawn in {
				OwnedSpawn = ownedSpawn,
				ReinforcementSpawn = reinforcementSpawn,
			} do
				expect(
					logicalSpawn ~= nil
						and logicalSpawn:IsA("SpawnLocation")
						and logicalSpawn:GetAttribute("SpawnVisualPolicyVersion")
							== BaseSectorLayout.SpawnVisualPolicyVersion
						and logicalSpawn.Transparency == BaseSectorLayout.SpawnLocationTransparency
						and not logicalSpawn.CanCollide
						and not logicalSpawn.CanTouch
						and not logicalSpawn.CanQuery
						and not logicalSpawn.CastShadow,
					string.format("%s %s logical spawn is visibly covering the base", baseData.Id, spawnName)
				)
			end
			local expectedVariant = if initialTeam then BaseSectorLayout.Variants[initialTeam.Key] else nil
			local sector = model:FindFirstChild("BaseSector")
			expect(model:GetAttribute("SectorTheme") == (initialTeam and initialTeam.Key or ""), baseData.Id .. " sector theme mismatch")
			expect(expectedVariant ~= nil and #expectedVariant == BaseSectorLayout.VariantPartCount, baseData.Id .. " variant spec mismatch")
			local expectedSectorPartCount = #BaseSectorLayout.Parts + BaseSectorLayout.VariantPartCount
			expect(
				model:GetAttribute("SectorPartCount") == expectedSectorPartCount
					and expectedSectorPartCount == BaseSectorLayout.PartBudget.Maximum,
				baseData.Id .. " sector part count mismatch"
			)
			expect(sector ~= nil and sector:IsA("Folder"), baseData.Id .. " sector folder missing")
			if sector and sector:IsA("Folder") and expectedVariant then
				local liveGantryCount = 0
				for _, child in sector:GetChildren() do
					if child:IsA("BasePart") and child:GetAttribute("SectorRole") == "TankServiceGantry" then
						liveGantryCount += 1
					end
				end
				expect(
					liveGantryCount == BaseSectorLayout.PartBudget.TankServiceGantryParts,
					baseData.Id .. " tank service gantry count mismatch"
				)
				for _, partName in tankServiceGantryNames do
					local gantryPart = sector:FindFirstChild(partName)
					expect(
						gantryPart ~= nil
							and gantryPart:IsA("BasePart")
							and gantryPart.CanCollide == false
							and gantryPart.CanQuery == false
							and gantryPart.CastShadow == false
							and gantryPart:GetAttribute("SectorRole") == "TankServiceGantry",
						baseData.Id .. " tank service gantry mismatch: " .. partName
					)
				end
				if baseInteriorDetailsReady(sector, baseData.Id) then
					resultFolder:SetAttribute(
						"BaseInteriorDetailBaseCount",
						(resultFolder:GetAttribute("BaseInteriorDetailBaseCount") :: number) + 1
					)
				end
				if baseArchitectureDetailsReady(sector, baseData.Id) then
					resultFolder:SetAttribute(
						"BaseArchitectureDetailBaseCount",
						(resultFolder:GetAttribute("BaseArchitectureDetailBaseCount") :: number) + 1
					)
				end
				inspectBaseJetAccess(baseData, model, resultFolder)
				for _, variantSpec in expectedVariant do
					local variantPart = sector:FindFirstChild(variantSpec.Name)
					expect(
						variantPart ~= nil
							and variantPart:IsA("BasePart")
							and variantPart.CanCollide == false
							and variantPart.CanQuery == false
							and variantPart:GetAttribute("SectorRole") == variantSpec.Role,
						baseData.Id .. " skyline part mismatch: " .. variantSpec.Name
					)
				end
			end
		end
	end
	resultFolder:SetAttribute("BaseCount", baseCount)
	resultFolder:SetAttribute("BasesReady", baseCount == #Config.Bases)
	resultFolder:SetAttribute("BaseSectorLayoutVersion", BaseSectorLayout.Version)
	resultFolder:SetAttribute("BaseSectorPartCount", BaseSectorLayout.PartBudget.Maximum)
	resultFolder:SetAttribute("BaseVariantPartCount", BaseSectorLayout.VariantPartCount)
	resultFolder:SetAttribute("BaseTankServiceGantryPartCount", BaseSectorLayout.PartBudget.TankServiceGantryParts)
	resultFolder:SetAttribute("BaseInteriorDetailPartCount", BaseSectorLayout.PartBudget.InteriorDetailParts)
	resultFolder:SetAttribute("BaseArchitectureDetailPartCount", BaseSectorLayout.PartBudget.ArchitectureDetailParts)
	resultFolder:SetAttribute("BaseArchitectureWedgePartCount", BaseSectorLayout.PartBudget.ArchitectureWedgeParts)
	resultFolder:SetAttribute("BaseJetAccessGuidePartCount", BaseSectorLayout.PartBudget.JetAccessGuideParts)
	resultFolder:SetAttribute("BaseJetAccessRoutePointCount", #BaseSectorLayout.JetAccessRoute)
	resultFolder:SetAttribute("BaseJetAccessRoutePolicyVersion", BaseSectorLayout.JetAccessRoutePolicyVersion)
	resultFolder:SetAttribute(
		"BaseOwnedSpawnFacingPolicyVersion",
		BaseSectorLayout.OwnedSpawnFacingPolicyVersion
	)
	resultFolder:SetAttribute(
		"JetAccessWorldRouteReady",
		resultFolder:GetAttribute("JetAccessWorldRouteBaseCount") == #Config.Bases
			and (resultFolder:GetAttribute("JetAccessWorldRouteSampleCount") :: number) >= #Config.Bases * 50
	)
	expect(resultFolder:GetAttribute("JetAccessWorldRouteReady") == true, "all-base world jet access route failed")
	resultFolder:SetAttribute(
		"BaseInteriorDetailReady",
		resultFolder:GetAttribute("BaseInteriorDetailBaseCount") == #Config.Bases
	)
	expect(
		resultFolder:GetAttribute("BaseInteriorDetailBaseCount") == #Config.Bases,
		"Base interior detail runtime contract failed"
	)
	resultFolder:SetAttribute(
		"BaseArchitectureDetailReady",
		resultFolder:GetAttribute("BaseArchitectureDetailBaseCount") == #Config.Bases
	)
	expect(
		resultFolder:GetAttribute("BaseArchitectureDetailBaseCount") == #Config.Bases,
		"Base architecture detail runtime contract failed"
	)

	local objectivesState = gameState:FindFirstChild("Objectives")
	local objectiveCount = 0
	local objectiveReady = false
	if objectivesState and objectivesState:IsA("Folder") then
		for _, child in objectivesState:GetChildren() do
			if child:IsA("Folder") then
				objectiveCount += 1
			end
		end
		local state = objectivesState:FindFirstChild(Config.CentralObjective.Id)
		local zone = runtime:FindFirstChild("CentralSupplyZone", true)
		local supplyPerimeter = runtime:FindFirstChild("CentralSupplyPerimeter", true)
		if state and state:IsA("Folder") then
			expect(state:GetAttribute("DisplayName") == Config.CentralObjective.DisplayName, "Central objective display name mismatch")
			expect(state:GetAttribute("ObjectiveType") == Config.CentralObjective.ObjectiveType, "Central objective type mismatch")
			expect(state:GetAttribute("OwnerTeamId") == Config.CentralObjective.InitialOwnerTeamId, "Central objective initial owner mismatch")
			expect(state:GetAttribute("CaptureTeamId") == 0, "Central objective capture team should start at 0")
			expect(state:GetAttribute("CaptureProgress") == 0, "Central objective capture progress should start at 0")
			expect(state:GetAttribute("Contested") == false, "Central objective should not start contested")
			expect(state:GetAttribute("Active") == false, "Central objective supply should not start active")
		else
			fail("Central objective state missing")
		end
		if zone and zone:IsA("BasePart") then
			expect(zone:GetAttribute("ObjectiveId") == Config.CentralObjective.Id, "Central objective zone id mismatch")
			expect(zone:GetAttribute("BattlefieldRole") == "ObjectiveZone", "Central objective zone role mismatch")
			expect(zone.Shape == Enum.PartType.Cylinder, "Central objective zone must be circular")
			expect(math.abs(zone.Size.Y - Config.CentralObjective.CaptureRadius * 2) <= 0.01, "Central objective radius mismatch")
			expect((Vector2.new(zone.Position.X, zone.Position.Z) - Vector2.new(Config.CentralObjective.Position.X, Config.CentralObjective.Position.Z)).Magnitude <= 0.01, "Central objective position mismatch")
			expect(math.abs(zone.CFrame.RightVector:Dot(Vector3.yAxis)) >= 0.9999, "Central objective cylinder axis mismatch")
			expect(zone.Anchored and not zone.CanCollide and not zone.CanTouch and not zone.CanQuery and not zone.CastShadow, "Central objective zone affects movement or combat")
		else
			fail("Central objective world zone missing")
		end
		if supplyPerimeter and supplyPerimeter:IsA("BasePart") then
			expect(supplyPerimeter:GetAttribute("ObjectiveId") == Config.CentralObjective.Id, "Central supply perimeter id mismatch")
			expect(supplyPerimeter:GetAttribute("BattlefieldRole") == "SupplyPerimeter", "Central supply perimeter role mismatch")
			expect(supplyPerimeter.Shape == Enum.PartType.Cylinder, "Central supply perimeter must be circular")
			expect(math.abs(supplyPerimeter.Size.Y - Config.CentralObjective.SupplyRadius * 2) <= 0.01, "Central supply perimeter radius mismatch")
			expect(supplyPerimeter.Anchored and not supplyPerimeter.CanCollide and not supplyPerimeter.CanTouch and not supplyPerimeter.CanQuery and not supplyPerimeter.CastShadow, "Central supply perimeter affects movement or combat")
		else
			fail("Central supply perimeter missing")
		end
		objectiveReady = objectiveCount == 1 and state ~= nil and zone ~= nil and supplyPerimeter ~= nil
		expect(objectiveReady, "Central objective runtime contract failed")
	else
		fail("GameState.Objectives missing")
	end
	resultFolder:SetAttribute("ObjectiveCount", objectiveCount)
	resultFolder:SetAttribute("ObjectivesReady", objectiveReady)

	local vehicles = findVehicleModels(runtime)
	local vehicleIds = {}
	local tankCount = 0
	local jetCount = 0
	resultFolder:SetAttribute("JetBoardingRouteReadyCount", 0)
	resultFolder:SetAttribute("JetControlSurfacePolicyVersion", JetVisualSpec.ControlSurfacePolicyVersion)
	resultFolder:SetAttribute("JetControlSurfaceVehicleCount", 0)
	resultFolder:SetAttribute("JetControlSurfacePartCount", 0)
	resultFolder:SetAttribute(
		"JetControlSurfaceReady",
		gameState:GetAttribute("JetControlSurfaceReady") == true
			and gameState:GetAttribute("JetControlSurfacePolicyVersion") == JetVisualSpec.ControlSurfacePolicyVersion
			and gameState:GetAttribute("JetControlSurfaceMode") == JetVisualSpec.ControlSurfaceMode
			and gameState:GetAttribute("JetControlSurfaceCount") == JetVisualSpec.ControlSurfaceCount
	)
	local perBase = {}
	local perTeam = {}
	for _, vehicle in vehicles do
		local vehicleId = vehicle:GetAttribute("VehicleId")
		local vehicleType = vehicle:GetAttribute("VehicleType")
		local baseId = vehicle:GetAttribute("BaseId")
		local teamId = vehicle:GetAttribute("TeamId")
		local teamData = Config.TeamById[teamId]
		local health = vehicle:GetAttribute("Health")
		local maxHealth = vehicle:GetAttribute("MaxHealth")
		local accessItem = Config.Shop.ResolveVehicleAccess(vehicleType)
		expect(vehicleIds[vehicleId] == nil, "Duplicate VehicleId: " .. tostring(vehicleId))
		vehicleIds[vehicleId] = true
		expect(teamData ~= nil, "Vehicle has invalid TeamId: " .. tostring(teamId))
		if teamData then
			expect(
				vehicle:GetAttribute("VisualPaletteKey") == FactionVisualSpec.ResolvePaletteKey(teamData.Key),
				tostring(vehicleId) .. " vehicle palette mismatch"
			)
			expect(vehicle:GetAttribute("VisualPaletteVersion") == FactionVisualSpec.Version, tostring(vehicleId) .. " vehicle palette version mismatch")
		end
		expect(vehicle.PrimaryPart ~= nil, tostring(vehicleId) .. " missing PrimaryPart")
		expect(accessItem ~= nil, tostring(vehicleId) .. " missing requisition item")
		expect(vehicle:GetAttribute("AccessRequired") == true, tostring(vehicleId) .. " access flag missing")
		expect(vehicle:GetAttribute("RequisitionItemId") == (accessItem and accessItem.Id or ""), tostring(vehicleId) .. " requisition id mismatch")
		expect(vehicle:GetAttribute("RequisitionCost") == (accessItem and accessItem.Cost or 0), tostring(vehicleId) .. " requisition cost mismatch")
		expect(vehicle:GetAttribute("RequisitionDeploymentLimit") == Config.Shop.VehicleLicenseMaxDeploymentsPerRound, tostring(vehicleId) .. " deployment limit mismatch")
		expect(vehicle:GetAttribute("DeploymentClaimCount") == 0, tostring(vehicleId) .. " deployment claims must start empty")
		expect(vehicle:GetAttribute("DriverUserId") == 0, tostring(vehicleId) .. " must start unoccupied")
		local ability = VehicleAbilitySpec.Resolve(vehicleType)
		expect(ability ~= nil, tostring(vehicleId) .. " ability definition missing")
		expect(vehicle:GetAttribute("AbilityVersion") == VehicleAbilitySpec.Version, tostring(vehicleId) .. " ability version mismatch")
		expect(vehicle:GetAttribute("AbilityId") == (ability and ability.Id or ""), tostring(vehicleId) .. " ability id mismatch")
		expect(vehicle:GetAttribute("AbilityActive") == false, tostring(vehicleId) .. " ability started active")
		expect(vehicle:GetAttribute("AbilityActivationSerial") == 0, tostring(vehicleId) .. " ability activation serial mismatch")
		expect(vehicle:GetAttribute("AbilityEffectPartCount") == 0, tostring(vehicleId) .. " ability effect started populated")
		expect(vehicle:GetAttribute("AbilitySpeedMultiplier") == 1, tostring(vehicleId) .. " ability speed multiplier started boosted")
		local seat = vehicle:FindFirstChild("DriverSeat")
		expect(seat ~= nil and seat:IsA("VehicleSeat"), tostring(vehicleId) .. " missing DriverSeat")
		if seat and seat:IsA("VehicleSeat") then
			expect(seat:GetAttribute("VehicleId") == vehicleId, tostring(vehicleId) .. " seat VehicleId mismatch")
			expect(seat:GetAttribute("VehicleType") == vehicleType, tostring(vehicleId) .. " seat VehicleType mismatch")
			expect(seat:GetAttribute("TeamId") == teamId, tostring(vehicleId) .. " seat TeamId mismatch")
			expect(seat:GetAttribute("AccessRequired") == true, tostring(vehicleId) .. " seat access flag missing")
			expect(seat:GetAttribute("RequisitionItemId") == (accessItem and accessItem.Id or ""), tostring(vehicleId) .. " seat requisition id mismatch")
			expect(seat:GetAttribute("RequisitionCost") == (accessItem and accessItem.Cost or 0), tostring(vehicleId) .. " seat requisition cost mismatch")
			expect(seat:GetAttribute("RequisitionDeploymentLimit") == Config.Shop.VehicleLicenseMaxDeploymentsPerRound, tostring(vehicleId) .. " seat deployment limit mismatch")
		end
		local vehiclePartCount = 0
		local muzzleCount = 0
		local collidableCount = 0
		local queryableCount = 0
		local factionTintCount = 0
		local visualColorCount = 0
		local damageAttachmentCount = 0
		local damageEmitterCount = 0
		local scalableDamageEmitterCount = 0
		local enabledDamageEmitterCount = 0
		local damageEffectRate = 0
		for _, descendant in vehicle:GetDescendants() do
			if descendant:IsA("BasePart") then
				vehiclePartCount += 1
				expect(descendant:GetAttribute("VehicleId") == vehicleId, tostring(vehicleId) .. " untagged part: " .. descendant.Name)
				if descendant.Name == "Muzzle" then
					muzzleCount += 1
				end
				if descendant.CanCollide then
					collidableCount += 1
				end
				if descendant.CanQuery then
					queryableCount += 1
				end
				if descendant:GetAttribute("FactionTint") == true then
					factionTintCount += 1
				end
				if typeof(descendant:GetAttribute("VisualColorKey")) == "string" then
					visualColorCount += 1
					expect(descendant:GetAttribute("VisualPaletteDomain") == vehicleType, tostring(vehicleId) .. " visual domain mismatch: " .. descendant.Name)
				end
			elseif descendant:IsA("Attachment") and descendant.Name == "DamageFX" then
				damageAttachmentCount += 1
			elseif descendant:IsA("ParticleEmitter")
				and table.find(VehicleDamageStateSpec.EffectNames, descendant.Name) ~= nil
			then
				damageEmitterCount += 1
				damageEffectRate += descendant.Rate
				if descendant:GetAttribute(PerformanceQualitySpec.WorldEffectScalableAttribute) == true
					and descendant:GetAttribute(PerformanceQualitySpec.WorldEffectBaseRateAttribute) == 0
				then
					scalableDamageEmitterCount += 1
				end
				if descendant.Enabled then enabledDamageEmitterCount += 1 end
			end
		end
		expect(muzzleCount == 1, tostring(vehicleId) .. " must have exactly one Muzzle")
		expect(typeof(health) == "number" and typeof(maxHealth) == "number" and health == maxHealth and health > 0, tostring(vehicleId) .. " invalid initial health")
		expect(vehicle:GetAttribute("DamageVersion") == VehicleDamageStateSpec.Version, tostring(vehicleId) .. " damage version mismatch")
		expect(vehicle:GetAttribute("DamageState") == "HEALTHY", tostring(vehicleId) .. " did not start healthy")
		expect(vehicle:GetAttribute("DamageHealthRatio") == 1, tostring(vehicleId) .. " initial damage ratio mismatch")
		expect(vehicle:GetAttribute("DamageSpeedMultiplier") == 1, tostring(vehicleId) .. " initial damage speed mismatch")
		expect(vehicle:GetAttribute("DamageTurnMultiplier") == 1, tostring(vehicleId) .. " initial damage turn mismatch")
		expect(vehicle:GetAttribute("DamageRevision") == 1, tostring(vehicleId) .. " initial damage revision mismatch")
		expect(vehicle:GetAttribute("DamageEffectEmitterCount") == VehicleDamageStateSpec.EffectEmitterCount, tostring(vehicleId) .. " damage emitter metadata mismatch")
		expect(damageAttachmentCount == 1, tostring(vehicleId) .. " damage attachment count mismatch")
		expect(damageEmitterCount == VehicleDamageStateSpec.EffectEmitterCount, tostring(vehicleId) .. " damage emitter count mismatch")
		expect(scalableDamageEmitterCount == VehicleDamageStateSpec.EffectEmitterCount, tostring(vehicleId) .. " damage emitter quality tag mismatch")
		expect(enabledDamageEmitterCount == 0 and damageEffectRate == 0, tostring(vehicleId) .. " healthy damage VFX started active")

		perBase[baseId] = perBase[baseId] or { Tank = 0, Jet = 0 }
		perTeam[teamId] = (perTeam[teamId] or 0) + 1
		if vehicleType == "Tank" then
			tankCount += 1
			perBase[baseId].Tank += 1
			local expectedParts = #TankVisualSpec.BodyParts + #TankVisualSpec.TurretParts + #TankVisualSpec.GunParts + 2
			expect(expectedParts == TankVisualSpec.PartBudget.Maximum, tostring(vehicleId) .. " tank detail budget mismatch")
			expect(vehiclePartCount == expectedParts, tostring(vehicleId) .. " tank part count mismatch")
			expect(visualColorCount == expectedParts - 2, tostring(vehicleId) .. " tank visual color coverage mismatch")
			expect(vehicle:GetAttribute("VisualPartCount") == expectedParts, tostring(vehicleId) .. " VisualPartCount mismatch")
			expect(vehicle:GetAttribute("TankDetailRevision") == TankVisualSpec.DetailRevision, tostring(vehicleId) .. " tank detail revision mismatch")
			expect(collidableCount == TankVisualSpec.PartBudget.MaximumCollidable, tostring(vehicleId) .. " tank collision proxy count mismatch")
			expect(factionTintCount == TankVisualSpec.PartBudget.FactionTintParts, tostring(vehicleId) .. " tank faction tint coverage mismatch")
			local collisionProxy = vehicle:FindFirstChild("CollisionProxy")
			expect(
				collisionProxy ~= nil
					and collisionProxy:IsA("BasePart")
					and collisionProxy.CanCollide
					and not collisionProxy.CanQuery
					and collisionProxy.Transparency == 1,
				tostring(vehicleId) .. " invalid tank collision proxy"
			)
			local turret = vehicle:FindFirstChild("Turret")
			local gun = turret and turret:FindFirstChild("GunAssembly")
			expect(turret ~= nil and turret:IsA("Model") and turret.PrimaryPart ~= nil, tostring(vehicleId) .. " invalid Turret")
			expect(gun ~= nil and gun:IsA("Model") and gun.PrimaryPart ~= nil, tostring(vehicleId) .. " invalid GunAssembly")
			for _, detailName in { "CoaxialHousing", "CoaxialBarrel" } do
				local detail = gun and gun:FindFirstChild(detailName)
				expect(
					detail ~= nil
						and detail:IsA("BasePart")
						and detail:GetAttribute("VehicleVisualRole") == "CoaxialWeapon"
						and not detail.CanCollide
						and not detail.CanQuery,
					tostring(vehicleId) .. " unsafe or missing tank detail: " .. detailName
				)
			end
			for _, detailName in { "RemoteWeaponReceiver", "RemoteWeaponBarrel", "RemoteWeaponOptic" } do
				local detail = turret and turret:FindFirstChild(detailName)
				expect(
					detail ~= nil
						and detail:IsA("BasePart")
						and detail:GetAttribute("VehicleVisualRole") == "RemoteWeapon"
						and not detail.CanCollide
						and not detail.CanQuery,
					tostring(vehicleId) .. " unsafe or missing tank remote weapon detail: " .. detailName
				)
			end
			local tankMuzzle = vehicle:FindFirstChild("Muzzle", true)
			local muzzleFX = tankMuzzle and tankMuzzle:FindFirstChild("MuzzleFX")
			expect(
				muzzleFX ~= nil
					and muzzleFX:IsA("Attachment")
					and muzzleFX:FindFirstChild("MuzzleFlash") ~= nil
					and muzzleFX:FindFirstChild("MuzzleLight") ~= nil,
				tostring(vehicleId) .. " missing tank muzzle effects"
			)
			local trackBottom = math.huge
			for _, trackName in { "LeftTrack", "RightTrack" } do
				local track = vehicle:FindFirstChild(trackName)
				if track and track:IsA("BasePart") then
					trackBottom = math.min(trackBottom, track.Position.Y - track.Size.Y * 0.5)
				end
			end
			local groundParams = RaycastParams.new()
			groundParams.FilterType = Enum.RaycastFilterType.Exclude
			groundParams.FilterDescendantsInstances = { vehicle }
			groundParams.RespectCanCollide = true
			local pivotPosition = vehicle:GetPivot().Position
			local groundResult = Workspace:Raycast(pivotPosition + Vector3.new(0, 20, 0), Vector3.new(0, -50, 0), groundParams)
			expect(groundResult ~= nil and math.abs(trackBottom - groundResult.Position.Y) <= 0.25, tostring(vehicleId) .. " tank tracks are not grounded")
		elseif vehicleType == "Jet" then
			jetCount += 1
			perBase[baseId].Jet += 1
			local expectedParts = #JetVisualSpec.Parts + 2
			expect(expectedParts == JetVisualSpec.PartBudget.Maximum, tostring(vehicleId) .. " jet detail budget mismatch")
			expect(vehiclePartCount == expectedParts, tostring(vehicleId) .. " jet part count mismatch")
			expect(visualColorCount == expectedParts - 2, tostring(vehicleId) .. " jet visual color coverage mismatch")
			expect(vehicle:GetAttribute("VisualPartCount") == expectedParts, tostring(vehicleId) .. " jet VisualPartCount mismatch")
			expect(collidableCount == JetVisualSpec.PartBudget.MaximumCollidable, tostring(vehicleId) .. " jet collision proxy count mismatch")
			expect(queryableCount > 0, tostring(vehicleId) .. " jet has no queryable damage surface")
			expect(
				factionTintCount >= JetVisualSpec.PartBudget.FactionTintMinimum + 1
					and factionTintCount <= JetVisualSpec.PartBudget.FactionTintMaximum + 1,
				tostring(vehicleId) .. " jet faction tint coverage mismatch"
			)
			local collisionProxy = vehicle:FindFirstChild("ParkedCollisionProxy")
			expect(
				collisionProxy ~= nil
					and collisionProxy:IsA("BasePart")
					and collisionProxy.CanCollide
					and not collisionProxy.CanQuery
					and collisionProxy.Transparency == 1
					and collisionProxy.Size == Vector3.new(
						JetVisualSpec.ParkedCollisionEnvelope[1],
						JetVisualSpec.ParkedCollisionEnvelope[2],
						JetVisualSpec.ParkedCollisionEnvelope[3]
					),
				tostring(vehicleId) .. " invalid parked jet collision proxy"
			)
			if collisionProxy and collisionProxy:IsA("BasePart") then
				local localProxy = vehicle:GetPivot():PointToObjectSpace(collisionProxy.Position)
				local expectedOffset = Vector3.new(
					JetVisualSpec.ParkedCollisionEnvelopeOffset[1],
					JetVisualSpec.ParkedCollisionEnvelopeOffset[2],
					JetVisualSpec.ParkedCollisionEnvelopeOffset[3]
				)
				expect((localProxy - expectedOffset).Magnitude <= 0.01, tostring(vehicleId) .. " parked jet collision proxy offset mismatch")
			end
			expect(vehicle.PrimaryPart ~= nil and vehicle.PrimaryPart.Name == "Fuselage", tostring(vehicleId) .. " invalid jet Fuselage root")
			expect(
				seat ~= nil
					and seat:IsA("VehicleSeat")
					and seat.Transparency == JetVisualSpec.SeatTransparency
					and seat.CanCollide == JetVisualSpec.SeatCanCollide
					and not seat.CanQuery,
				tostring(vehicleId) .. " invalid jet seat presentation"
			)
			expect(inspectJetBoarding(vehicle, vehicleId, resultFolder), tostring(vehicleId) .. " jet boarding contract failed")
			inspectJetControlSurfaces(vehicle, vehicleId, resultFolder)
			local jetMuzzle = vehicle:FindFirstChild("Muzzle")
			local muzzleFX = jetMuzzle and jetMuzzle:FindFirstChild("MuzzleFX")
			expect(
				muzzleFX ~= nil
					and muzzleFX:IsA("Attachment")
					and muzzleFX:FindFirstChild("MuzzleFlash") ~= nil
					and muzzleFX:FindFirstChild("MuzzleLight") ~= nil,
				tostring(vehicleId) .. " missing jet muzzle effects"
			)
			if jetMuzzle and jetMuzzle:IsA("BasePart") then
				local localMuzzle = vehicle:GetPivot():PointToObjectSpace(jetMuzzle.Position)
				expect(localMuzzle.Z < -21, tostring(vehicleId) .. " jet muzzle is not ahead of the fuselage")
			end
			local nozzleCount = 0
			local landingGearCount = 0
			local jetDetailCounts = {
				WingFence = 0,
				TailActuator = 0,
				EngineHeatShield = 0,
				EngineDetail = 0,
				ExternalStore = 0,
				SurfaceDetail = 0,
				CockpitDetail = 0,
				Boarding = 0,
				Wedge = 0,
			}
			local gearBottom = math.huge
			for _, descendant in vehicle:GetDescendants() do
				local visualRole = if descendant:IsA("BasePart") then descendant:GetAttribute("VehicleVisualRole") else nil
				if descendant:IsA("WedgePart") or descendant:IsA("CornerWedgePart") then
					jetDetailCounts.Wedge += 1
				end
				if descendant:IsA("BasePart") and (visualRole == "BoardingStep" or visualRole == "BoardingGuide") then
					jetDetailCounts.Boarding += 1
					expect(
						not descendant.CanCollide and not descendant.CanQuery,
						tostring(vehicleId) .. " jet boarding detail blocks or damages players"
					)
				end
				if descendant:IsA("BasePart") and visualRole == "EngineNozzle" then
					nozzleCount += 1
					local exhaust = descendant:FindFirstChild("EngineExhaust")
					expect(
						exhaust ~= nil and exhaust:IsA("Attachment") and exhaust:FindFirstChild("ExhaustFlame") ~= nil,
						tostring(vehicleId) .. " missing engine exhaust effects"
					)
				elseif descendant:IsA("BasePart") and visualRole == "LandingGear" then
					landingGearCount += 1
					gearBottom = math.min(gearBottom, descendant.Position.Y - descendant.Size.Y * 0.5)
				end
				if descendant:IsA("BasePart") and typeof(visualRole) == "string" and jetDetailCounts[visualRole] ~= nil then
					jetDetailCounts[visualRole] += 1
					expect(
						not descendant.CanCollide and not descendant.CanQuery,
						tostring(vehicleId) .. " jet detail affects gameplay: " .. descendant.Name
					)
				end
			end
			expect(nozzleCount == JetVisualSpec.PartBudget.EngineNozzles, tostring(vehicleId) .. " jet engine nozzle count mismatch")
			expect(landingGearCount == JetVisualSpec.PartBudget.LandingGearParts, tostring(vehicleId) .. " jet landing gear count mismatch")
			expect(jetDetailCounts.Boarding == JetVisualSpec.PartBudget.BoardingParts, tostring(vehicleId) .. " jet boarding part count mismatch")
			expect(jetDetailCounts.Wedge == JetVisualSpec.PartBudget.WedgeParts, tostring(vehicleId) .. " jet wedge detail count mismatch")
			expect(jetDetailCounts.WingFence == JetVisualSpec.PartBudget.WingFenceParts, tostring(vehicleId) .. " jet wing fence count mismatch")
			expect(jetDetailCounts.TailActuator == JetVisualSpec.PartBudget.TailActuatorParts, tostring(vehicleId) .. " jet tail actuator count mismatch")
			expect(jetDetailCounts.EngineHeatShield == JetVisualSpec.PartBudget.EngineHeatShieldParts, tostring(vehicleId) .. " jet heat shield count mismatch")
			expect(jetDetailCounts.EngineDetail == JetVisualSpec.PartBudget.EngineDetailParts, tostring(vehicleId) .. " jet engine detail count mismatch")
			expect(jetDetailCounts.ExternalStore == JetVisualSpec.PartBudget.ExternalStoreParts, tostring(vehicleId) .. " jet external-store count mismatch")
			expect(jetDetailCounts.SurfaceDetail == JetVisualSpec.PartBudget.SurfaceDetailParts, tostring(vehicleId) .. " jet surface-detail count mismatch")
			expect(jetDetailCounts.CockpitDetail == JetVisualSpec.PartBudget.CockpitDetailParts, tostring(vehicleId) .. " jet cockpit detail count mismatch")
			local groundParams = RaycastParams.new()
			groundParams.FilterType = Enum.RaycastFilterType.Exclude
			groundParams.FilterDescendantsInstances = { vehicle }
			groundParams.RespectCanCollide = true
			local pivotPosition = vehicle:GetPivot().Position
			local groundResult = Workspace:Raycast(pivotPosition + Vector3.new(0, 20, 0), Vector3.new(0, -50, 0), groundParams)
			expect(groundResult ~= nil and math.abs(gearBottom - groundResult.Position.Y) <= 0.25, tostring(vehicleId) .. " jet landing gear is not grounded")
			expect(vehicle:GetAttribute("Speed") == 0, tostring(vehicleId) .. " jet must start stationary")
			expect(vehicle:GetAttribute("FlightState") == "Grounded", tostring(vehicleId) .. " jet must start grounded")
		else
			fail("Unknown vehicle type: " .. tostring(vehicleType))
		end
	end

	for _, baseData in Config.Bases do
		local counts = perBase[baseData.Id]
		expect(counts ~= nil and counts.Tank == 1 and counts.Jet == 1, baseData.Id .. " must start with one Tank and one Jet")
	end
	for _, teamData in Config.Teams do
		expect(perTeam[teamData.Id] == 2, teamData.Key .. " must start with two vehicles")
	end
	expect(inspectVehicleVisualLod(vehicles, resultFolder), "Vehicle visual LOD runtime contract failed")
	resultFolder:SetAttribute("VehicleCount", #vehicles)
	resultFolder:SetAttribute("TankCount", tankCount)
	resultFolder:SetAttribute("JetCount", jetCount)
	resultFolder:SetAttribute("VehiclesReady", #vehicles == 6 and tankCount == 3 and jetCount == 3)
	resultFolder:SetAttribute("JetBoardingRoutePolicyVersion", JetVisualSpec.BoardingRoutePolicyVersion)
	resultFolder:SetAttribute("JetBoardingRouteCount", #JetVisualSpec.BoardingRouteOrder)
	resultFolder:SetAttribute(
		"JetBoardingRouteReady",
		resultFolder:GetAttribute("JetBoardingRouteReadyCount") == jetCount and jetCount == 3
	)
	resultFolder:SetAttribute(
		"JetControlSurfaceReady",
		resultFolder:GetAttribute("JetControlSurfaceReady") == true
			and resultFolder:GetAttribute("JetControlSurfaceVehicleCount") == jetCount
			and resultFolder:GetAttribute("JetControlSurfacePartCount")
				== jetCount * JetVisualSpec.ControlSurfaceCount
	)
	resultFolder:SetAttribute("FactionVisualVersion", FactionVisualSpec.Version)
	resultFolder:SetAttribute("FactionVisualReady", Config.FactionVisual == FactionVisualSpec)

	local remoteCount = 0
	local actualRemoteEventCount = 0
	local actualRemoteFunctionCount = 0
	for _, child in remotes:GetChildren() do
		if child:IsA("RemoteEvent") then
			actualRemoteEventCount += 1
		elseif child:IsA("RemoteFunction") then
			actualRemoteFunctionCount += 1
		end
	end
	for _, remoteName in Config.RemoteNames do
		local remote = remotes:FindFirstChild(remoteName)
		if remote and remote:IsA("RemoteEvent") then
			remoteCount += 1
		else
			fail("RemoteEvent missing: " .. remoteName)
		end
		local lowered = string.lower(remoteName)
		expect(
			string.find(lowered, "credit", 1, true) == nil
				and string.find(lowered, "economy", 1, true) == nil
				and string.find(lowered, "score", 1, true) == nil
				and string.find(lowered, "reward", 1, true) == nil
				and string.find(lowered, "purchase", 1, true) == nil,
			"Client-writable economy remote exposed: " .. remoteName
		)
	end
	for _, remoteName in Config.RemoteFunctionNames do
		local remote = remotes:FindFirstChild(remoteName)
		if remote and remote:IsA("RemoteFunction") then
			remoteCount += 1
		else
			fail("RemoteFunction missing: " .. remoteName)
		end
		local lowered = string.lower(remoteName)
		expect(remoteName == "ShopRequest", "Unexpected client request function: " .. remoteName)
		expect(
			string.find(lowered, "credit", 1, true) == nil
				and string.find(lowered, "economy", 1, true) == nil
				and string.find(lowered, "score", 1, true) == nil
				and string.find(lowered, "reward", 1, true) == nil,
			"Unsafe economy function exposed: " .. remoteName
		)
	end
	expect(actualRemoteEventCount == #Config.RemoteNames, "Unexpected RemoteEvent count")
	expect(actualRemoteFunctionCount == #Config.RemoteFunctionNames, "Unexpected RemoteFunction count")
	resultFolder:SetAttribute("RemoteCount", remoteCount)
	resultFolder:SetAttribute("RemotesReady", remoteCount == #Config.RemoteNames + #Config.RemoteFunctionNames)
	local killFeedRemote = remotes:FindFirstChild(KillFeedSpec.RemoteName)
	local killFeedReady = Config.KillFeed == KillFeedSpec
		and killFeedRemote ~= nil
		and killFeedRemote:IsA("RemoteEvent")
		and gameState:GetAttribute("KillFeedReady") == true
		and gameState:GetAttribute("KillFeedVersion") == KillFeedSpec.Version
		and gameState:GetAttribute("KillFeedSourceCount") == #KillFeedSpec.SourceOrder
		and gameState:GetAttribute("KillFeedLastSerial") == 0
	resultFolder:SetAttribute("KillFeedVersion", KillFeedSpec.Version)
	resultFolder:SetAttribute("KillFeedSourceCount", #KillFeedSpec.SourceOrder)
	resultFolder:SetAttribute("KillFeedMaxVisible", KillFeedSpec.MaxVisible)
	resultFolder:SetAttribute("KillFeedReady", killFeedReady)
	expect(killFeedReady, "Kill feed should start ready with one server-to-client RemoteEvent")

	local roundLimitValid, roundLimitCode = RoundLimitSpec.Validate(Config.Round.MaximumSeconds)
	local roundStartedAt = gameState:GetAttribute("RoundStartedAt")
	local roundEndsAt = gameState:GetAttribute("RoundEndsAt")
	local roundReady = gameState:GetAttribute("RoundNumber") == 1
		and gameState:GetAttribute("WinnerTeamId") == 0
		and gameState:GetAttribute("RoundPhase") == "Active"
		and Config.RoundLimit == RoundLimitSpec
		and roundLimitValid
		and roundLimitCode == "OK"
		and gameState:GetAttribute("RoundLimitVersion") == RoundLimitSpec.Version
		and gameState:GetAttribute("RoundMaximumSeconds") == Config.Round.MaximumSeconds
		and typeof(roundStartedAt) == "number"
		and typeof(roundEndsAt) == "number"
		and roundEndsAt > roundStartedAt
		and math.abs((roundEndsAt - roundStartedAt) - Config.Round.MaximumSeconds) < 0.01
		and gameState:GetAttribute("RoundResolution") == "ACTIVE"
	resultFolder:SetAttribute("RoundReady", roundReady)
	resultFolder:SetAttribute("RoundLimitVersion", RoundLimitSpec.Version)
	resultFolder:SetAttribute("RoundMaximumSeconds", Config.Round.MaximumSeconds)
	expect(roundReady, "Round should start Active with a valid hard deadline")
	local debriefState = gameState:FindFirstChild(RoundDebriefSpec.FolderName)
	local debriefReady = debriefState ~= nil
		and debriefState:IsA("Folder")
		and gameState:GetAttribute("RoundDebriefVersion") == RoundDebriefSpec.Version
		and debriefState:GetAttribute("Version") == RoundDebriefSpec.Version
		and debriefState:GetAttribute("Active") == false
		and debriefState:GetAttribute("RoundNumber") == 1
		and debriefState:GetAttribute("WinnerTeamId") == 0
		and debriefState:GetAttribute("PlayerCount") == 0
		and debriefState:GetAttribute("TopCount") == 0
		and debriefState:GetAttribute("VictoryEndsAt") == 0
		and debriefState:GetAttribute("ResolutionCode") == "ACTIVE"
		and typeof(debriefState:GetAttribute("Revision")) == "number"
		and #debriefState:GetChildren() == 0
	resultFolder:SetAttribute("RoundDebriefVersion", RoundDebriefSpec.Version)
	resultFolder:SetAttribute("RoundDebriefLeaderCount", RoundDebriefSpec.MaxLeaders)
	resultFolder:SetAttribute("RoundDebriefReady", debriefReady)
	expect(debriefReady, "Round debrief should start ready, inactive, and empty")
end

local ok, unexpected = xpcall(runChecks, debug.traceback)
if not ok then
	fail("Unexpected smoke-test error: " .. tostring(unexpected))
end

local status = if #failures == 0 then "PASS" else "FAIL"
local releaseContractMarker = if status == "PASS" and resultFolder:GetAttribute("ReleaseContractReady") == true
	then "source_only"
	else "failed"
local summary = string.format(
	"release_contract=%s teams=%d battlefield=v%d/%d/%d approach_accents=%d loadouts=%d viewmodels=v%d/%d/%d world_weapons=v%d/%d/%d/%d vehicle_abilities=v%d/%d/%d vehicle_damage=v%d/%d/%d debrief=v%d/%d integrity=v%d shot_request=v%d/%d/%d lag_comp=v%d:%s/%d movement_integrity=v%d:%s/%d guard=v%d/%d/%d economy=%d directive=v%d/%d input=v%d/%d/%d spot=v%d revive=v%d squad=v%d destruction=v%d/%d persistence=%s/v%d lock=%s/%ds weather=%s/%d audio=v%d/%d:%s/q%d:%s monetization=v%d/%d:%s:%s shop=%d tactical=%d vehicle_access=%d vehicle_budget=%d base_advantage=%s bases=%d objectives=%d vehicles=%d tanks=%d jets=%d jet_surfaces=v%d/%d remotes=%d round=%s",
	releaseContractMarker,
	resultFolder:GetAttribute("TeamCount") or 0,
	resultFolder:GetAttribute("BattlefieldLayoutVersion") or 0,
	resultFolder:GetAttribute("CentralPartCount") or 0,
	resultFolder:GetAttribute("CentralWreckDetailCount") or 0,
	resultFolder:GetAttribute("CentralApproachAccentCount") or 0,
	resultFolder:GetAttribute("LoadoutCount") or 0,
	resultFolder:GetAttribute("ViewmodelVersion") or 0,
	resultFolder:GetAttribute("ViewmodelProfileCount") or 0,
	resultFolder:GetAttribute("ViewmodelPartCount") or 0,
	resultFolder:GetAttribute("WorldWeaponVersion") or 0,
	resultFolder:GetAttribute("WorldWeaponProfileCount") or 0,
	resultFolder:GetAttribute("WorldWeaponPartCount") or 0,
	resultFolder:GetAttribute("WorldWeaponVisibleCap") or 0,
	resultFolder:GetAttribute("VehicleAbilityVersion") or 0,
	resultFolder:GetAttribute("VehicleAbilityCount") or 0,
	resultFolder:GetAttribute("VehicleAbilitySmokePartBudget") or 0,
	resultFolder:GetAttribute("VehicleDamageStateVersion") or 0,
	resultFolder:GetAttribute("VehicleDamageStateCount") or 0,
	resultFolder:GetAttribute("VehicleDamageEffectEmitterCount") or 0,
	resultFolder:GetAttribute("RoundDebriefVersion") or 0,
	resultFolder:GetAttribute("RoundDebriefLeaderCount") or 0,
	resultFolder:GetAttribute("CombatIntegrityVersion") or 0,
	resultFolder:GetAttribute("ShotRequestVersion") or 0,
	resultFolder:GetAttribute("ShotRequestMaximumAgeMs") or 0,
	resultFolder:GetAttribute("ShotRequestMaximumFutureMs") or 0,
	resultFolder:GetAttribute("LagCompensationVersion") or 0,
	resultFolder:GetAttribute("LagCompensationMode") or "missing",
	resultFolder:GetAttribute("LagCompensationMaximumRewindMs") or 0,
	resultFolder:GetAttribute("MovementIntegrityVersion") or 0,
	resultFolder:GetAttribute("MovementIntegrityMode") or "missing",
	resultFolder:GetAttribute("MovementIntegrityIncidentTotal") or 0,
	resultFolder:GetAttribute("RemoteGuardVersion") or 0,
	resultFolder:GetAttribute("RemoteGuardPolicyCount") or 0,
	resultFolder:GetAttribute("RemoteGuardRejectedTotal") or 0,
	resultFolder:GetAttribute("EconomyEventCount") or 0,
	resultFolder:GetAttribute("FrontlineDirectiveVersion") or 0,
	resultFolder:GetAttribute("FrontlineDirectiveCount") or 0,
	resultFolder:GetAttribute("InputActionVersion") or 0,
	resultFolder:GetAttribute("InputActionCount") or 0,
	resultFolder:GetAttribute("InputTouchActionCount") or 0,
	resultFolder:GetAttribute("SpotVersion") or 0,
	resultFolder:GetAttribute("ReviveVersion") or 0,
	resultFolder:GetAttribute("SquadVersion") or 0,
	resultFolder:GetAttribute("DestructionVersion") or 0,
	resultFolder:GetAttribute("DestructionCoverCount") or 0,
	resultFolder:GetAttribute("PersistenceMode") or "missing",
	resultFolder:GetAttribute("PersistenceSchemaVersion") or 0,
	resultFolder:GetAttribute("PersistenceLockMode") or "missing",
	resultFolder:GetAttribute("PersistenceLeaseSeconds") or 0,
	resultFolder:GetAttribute("WeatherId") or "missing",
	resultFolder:GetAttribute("WeatherProfileCount") or 0,
	resultFolder:GetAttribute("AudioVersion") or 0,
	resultFolder:GetAttribute("AudioValidAssetCount") or 0,
	resultFolder:GetAttribute("AudioStatus") or "missing",
	resultFolder:GetAttribute("AudioReleaseQualityVersion") or 0,
	resultFolder:GetAttribute("AudioReleaseStatus") or "missing",
	resultFolder:GetAttribute("MonetizationVersion") or 0,
	resultFolder:GetAttribute("MonetizationConfiguredPassCount") or 0,
	resultFolder:GetAttribute("MonetizationCatalogStatus") or "missing",
	resultFolder:GetAttribute("MonetizationMode") or "missing",
	resultFolder:GetAttribute("ShopItemCount") or 0,
	resultFolder:GetAttribute("TacticalItemCount") or 0,
	resultFolder:GetAttribute("VehicleAccessItemCount") or 0,
	resultFolder:GetAttribute("VehicleDeploymentLimit") or 0,
	tostring(resultFolder:GetAttribute("BaseAdvantageReady") == true),
	resultFolder:GetAttribute("BaseCount") or 0,
	resultFolder:GetAttribute("ObjectiveCount") or 0,
	resultFolder:GetAttribute("VehicleCount") or 0,
	resultFolder:GetAttribute("TankCount") or 0,
	resultFolder:GetAttribute("JetCount") or 0,
	resultFolder:GetAttribute("JetControlSurfacePolicyVersion") or 0,
	resultFolder:GetAttribute("JetControlSurfacePartCount") or 0,
	resultFolder:GetAttribute("RemoteCount") or 0,
	tostring((ReplicatedStorage:FindFirstChild("GameState") and ReplicatedStorage.GameState:GetAttribute("RoundPhase")) or "missing")
)
resultFolder:SetAttribute("Failures", table.concat(failures, " | "))
resultFolder:SetAttribute("Status", status)
resultFolder:SetAttribute("Summary", summary)

if status == "PASS" then
	print("[TRI-FRONT][SMOKE][PASS] " .. summary)
else
	warn("[TRI-FRONT][SMOKE][FAIL] " .. summary .. " failures=" .. table.concat(failures, " | "))
end

if StudioTestService:GetTestArgs() == "TriFrontRuntimeSmoke" then
	StudioTestService:EndTest({
		Status = status,
		Summary = summary,
		Failures = table.concat(failures, " | "),
	})
end
