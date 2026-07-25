--!strict

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() then
	return
end

local argsOk, testArgs = pcall(function()
	return StudioTestService:GetTestArgs()
end)
if not argsOk
	or typeof(testArgs) ~= "table"
	or testArgs.Protocol ~= "TriFrontMultiplayerSmoke"
	or typeof(testArgs.Nonce) ~= "string"
	or testArgs.Nonce == ""
then
	return
end
local nonce = testArgs.Nonce
local testScope = if testArgs.Scope == "AudioOnly"
	or testArgs.Scope == "MonetizationOnly"
	or testArgs.Scope == "ViewmodelOnly"
	then testArgs.Scope
	else "Full"

local Config = require(ReplicatedStorage.Shared.GameConfig)
local BattlefieldLayout = require(ReplicatedStorage.Shared.BattlefieldLayout)
local JetVisualSpec = require(ReplicatedStorage.Shared.JetVisualSpec)
local ReleaseBalanceSpec = require(ReplicatedStorage.Shared.ReleaseBalanceSpec)
local RifleViewmodelSpec = require(ReplicatedStorage.Shared.RifleViewmodelSpec)
local VehicleServiceModule = require(script.Parent.Services.VehicleService)
local EconomyServiceModule = require(script.Parent.Services.EconomyService)
local ShopServiceModule = require(script.Parent.Services.ShopService)
local PersistenceServiceModule = require(script.Parent.Services.PersistenceService)
local SpotServiceModule = require(script.Parent.Services.SpotService)
local DestructionServiceModule = require(script.Parent.Services.DestructionService)
local MonetizationServiceModule = require(script.Parent.Services.MonetizationService)
local RemoteGuardServiceModule = require(script.Parent.Services.RemoteGuardService)
local MovementIntegrityServiceModule = require(script.Parent.Services.MovementIntegrityService)
local LagCompensationServiceModule = require(script.Parent.Services.LagCompensationService)
local WeatherServiceModule = require(script.Parent.Services.WeatherService)
local ThrowableMath = require(ReplicatedStorage.Shared.ThrowableMath)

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

local oldFolder = ReplicatedStorage:FindFirstChild("MultiplayerTest")
if oldFolder then
	oldFolder:Destroy()
end

local testFolder = Instance.new("Folder")
testFolder.Name = "MultiplayerTest"
testFolder:SetAttribute("Status", "RUNNING")
testFolder:SetAttribute("Stage", "BOOT")
testFolder:SetAttribute("Failures", "")
testFolder:SetAttribute("Protocol", "TriFrontMultiplayerSmoke")
testFolder:SetAttribute("Nonce", nonce)
testFolder:SetAttribute("Scope", testScope)
testFolder:SetAttribute("PauseBaseCapture", false)
testFolder:SetAttribute("HoldVictoryReset", false)
testFolder:SetAttribute("PauseSalary", true)
testFolder:SetAttribute("PauseReserveStipend", true)
testFolder.Parent = ReplicatedStorage

local commandRemote = Instance.new("RemoteEvent")
commandRemote.Name = "Command"
commandRemote.Parent = testFolder

local reportRemote = Instance.new("RemoteEvent")
reportRemote.Name = "Report"
reportRemote.Parent = testFolder

local readyReports = {}
local commandReports = {}
local commandOwners = {}
local nextCommandId = 0
local finished = false

reportRemote.OnServerEvent:Connect(function(player, payload)
	if typeof(payload) ~= "table" or payload.Nonce ~= nonce then
		return
	end
	if payload.Kind == "Ready" then
		readyReports[player.UserId] = payload
	elseif payload.Kind == "CommandComplete"
		and typeof(payload.CommandId) == "number"
		and commandOwners[payload.CommandId] == player
	then
		commandReports[payload.CommandId] = {
			Player = player,
			Success = payload.Success == true,
			Error = tostring(payload.Error or ""),
			Data = if typeof(payload.Data) == "table" then payload.Data else {},
		}
	end
end)

local function waitUntil(description, timeoutSeconds, predicate)
	local deadline = os.clock() + timeoutSeconds
	local lastError = nil
	while os.clock() < deadline do
		local ok, result = pcall(predicate)
		if ok and result then
			return result
		elseif not ok then
			lastError = result
		end
		task.wait(0.05)
	end
	error("Timed out waiting for " .. description .. if lastError then ": " .. tostring(lastError) else "")
end

local function sendCommand(player, action, data)
	nextCommandId += 1
	local commandId = nextCommandId
	commandOwners[commandId] = player
	commandRemote:FireClient(player, {
		Id = commandId,
		Nonce = nonce,
		Action = action,
		Data = data or {},
	})
	return commandId
end

local function waitForCommand(commandId, timeoutSeconds)
	local report = waitUntil("client command " .. tostring(commandId), timeoutSeconds, function()
		return commandReports[commandId]
	end)
	commandOwners[commandId] = nil
	if not report.Success then
		error("Client command " .. tostring(commandId) .. " failed: " .. report.Error)
	end
	return report
end

local function getCharacter(player)
	return waitUntil("character for " .. player.Name, 20, function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return if character and humanoid and root and root:IsA("BasePart") and humanoid.Health > 0 then character else nil
	end)
end

local function positionPlayer(player, position, lookTarget, anchored)
	local character = getCharacter(player)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		error("Character components missing for " .. player.Name)
	end
	humanoid.Sit = false
	for _, child in character:GetChildren() do
		if child:IsA("ForceField") then
			child:Destroy()
		end
	end
	root.Anchored = anchored
	character:PivotTo(CFrame.lookAt(position, lookTarget))
	return character, humanoid, root
end

local function inspectWorldWeapon(viewer, target, loadout, expectedVisible)
	local profile = Config.WorldWeaponVisual.ResolveProfile(loadout.Id)
	if not profile then error("Focused world weapon profile missing") end
	local data = waitForCommand(sendCommand(viewer, "ReadWorldWeaponVisual", {
		TargetUserId = target.UserId,
		Absent = false,
		ProfileId = profile.Id,
		WeaponName = profile.WeaponName,
		ModelCount = 1,
		Visible = expectedVisible,
		SupportPoseActive = true,
	}), 7).Data
	local validGrip = (data.RigType == "R15" and data.GripPartName == "RightHand")
		or (data.RigType == "R6" and data.GripPartName == "Right Arm")
	local supportRig = Config.WorldWeaponVisual.SupportPose.Rigs[data.RigType]
	local validSupportRig = supportRig ~= nil
		and data.SupportPoseRigType == data.RigType
		and data.SupportChainRootName == supportRig.ChainRootName
		and data.SupportEndEffectorName == supportRig.EndEffectorName
	if data.LocalTarget ~= false
		or data.ControllerReady ~= true
		or data.ControllerSpecVersion ~= Config.WorldWeaponVisual.Version
		or data.ControllerProfileCount ~= #Config.WorldWeaponVisual.ProfileOrder
		or data.ControllerPartBudget ~= Config.WorldWeaponVisual.PartBudget
		or data.ControllerShotVisualVersion ~= Config.WorldWeaponVisual.ShotVisual.ProtocolVersion
		or data.ControllerMotionVersion ~= Config.WorldWeaponVisual.Motion.Version
		or data.ControllerSupportPoseVersion ~= Config.WorldWeaponVisual.SupportPose.Version
		or typeof(data.ControllerRecoilAnimationCount) ~= "number"
		or data.ControllerRecoilAnimationCount < 0
		or typeof(data.ControllerActiveMotionCount) ~= "number"
		or data.ControllerActiveMotionCount < 0
		or data.ControllerActiveMotionCount > Config.WorldWeaponVisual.MaxVisibleRemoteWeapons
		or typeof(data.ControllerActiveReloadCount) ~= "number"
		or data.ControllerActiveReloadCount < 0
		or data.ControllerActiveReloadCount > Config.WorldWeaponVisual.MaxVisibleRemoteWeapons
		or typeof(data.ControllerActiveSupportPoseCount) ~= "number"
		or data.ControllerActiveSupportPoseCount < 0
		or data.ControllerActiveSupportPoseCount > Config.WorldWeaponVisual.MaxVisibleRemoteWeapons
		or (tonumber(data.ControllerActiveModelCount) or 0) > Config.WorldWeaponVisual.MaxVisibleRemoteWeapons
		or (tonumber(data.ControllerActivePartCount) or 0) > Config.WorldWeaponVisual.MaxVisibleRemoteWeapons * Config.WorldWeaponVisual.PartBudget
		or data.SpecVersion ~= Config.WorldWeaponVisual.Version
		or data.SourceViewmodelVersion ~= RifleViewmodelSpec.Version
		or data.PartCount ~= #profile.Parts
		or data.BasePartCount ~= #profile.Parts
		or data.ExpectedPartCount ~= #profile.Parts
		or data.PartBudget ~= Config.WorldWeaponVisual.PartBudget
		or data.JointCount ~= #profile.Parts
		or data.JointBudget ~= Config.WorldWeaponVisual.JointBudget
		or data.SafePartCount ~= #profile.Parts
		or data.AnchoredPartCount ~= 0
		or data.WeldCount ~= #profile.Parts - 2
		or data.GripMotorCount ~= 1
		or data.MagazineMotorCount ~= 1
		or data.MuzzleAttachmentCount ~= 1
		or data.SupportAttachmentCount ~= 1
		or data.MuzzleEmitterCount ~= 1
		or data.MuzzleLightCount ~= 1
		or data.SupportControlCount ~= 1
		or data.SupportControlParentIsHumanoid ~= true
		or data.SupportControlTargetMatches ~= true
		or data.SupportControlEnabled ~= true
		or data.SupportPoseVersion ~= Config.WorldWeaponVisual.SupportPose.Version
		or data.SupportPoseReady ~= true
		or data.SupportPoseActive ~= true
		or typeof(data.SupportPoseWeight) ~= "number"
		or typeof(data.SupportPoseBaseWeight) ~= "number"
		or math.abs(data.SupportPoseWeight - data.SupportPoseBaseWeight) > 0.001
		or math.abs(data.SupportControlWeight - data.SupportPoseWeight) > 0.001
		or data.RootCount ~= 1
		or data.MuzzleCount ~= 1
		or data.MagazineCount ~= 1
		or data.Ready ~= true
		or data.ShotVisualVersion ~= Config.WorldWeaponVisual.ShotVisual.ProtocolVersion
		or typeof(data.ShotSerial) ~= "number"
		or data.ShotSerial < 0
		or data.MotionVersion ~= Config.WorldWeaponVisual.Motion.Version
		or typeof(data.RecoilSerial) ~= "number"
		or data.RecoilSerial < 0
		or typeof(data.Reloading) ~= "boolean"
		or typeof(data.MotionActive) ~= "boolean"
		or typeof(data.RecoilAlpha) ~= "number"
		or data.RecoilAlpha < 0
		or data.RecoilAlpha > 1
		or typeof(data.ReloadAlpha) ~= "number"
		or data.ReloadAlpha < 0
		or data.ReloadAlpha > 1
		or typeof(data.MagazineAlpha) ~= "number"
		or data.MagazineAlpha ~= data.ReloadAlpha
		or data.ParentIsCharacter ~= true
		or data.TargetLoadoutId ~= loadout.Id
		or data.LoadoutSpawnSerial ~= data.TargetLoadoutSpawnSerial
		or not validGrip
		or not validSupportRig
	then
		error("Focused world weapon contract mismatch for " .. loadout.Id)
	end
	return data
end

local function inspectLocalWorldWeaponAbsent(target)
	local data = waitForCommand(sendCommand(target, "ReadWorldWeaponVisual", {
		TargetUserId = target.UserId,
		Absent = true,
		ModelCount = 0,
	}), 5).Data
	if data.LocalTarget ~= true or data.ControllerReady ~= true or data.ModelCount ~= 0 then
		error("Local player world weapon was not suppressed")
	end
end

local function movementMixedChannelBootContractReady(spec)
	local first = spec.ResolveMixedEvidence(0, 0, 0, false, 1, true, false)
	local second = spec.ResolveMixedEvidence(
		first.Consecutive,
		first.ChannelMask,
		first.WindowStartedAt,
		first.InIncident,
		1.25,
		false,
		true
	)
	local third = spec.ResolveMixedEvidence(
		second.Consecutive,
		second.ChannelMask,
		second.WindowStartedAt,
		second.InIncident,
		1.5,
		true,
		false
	)
	local fourth = spec.ResolveMixedEvidence(
		third.Consecutive,
		third.ChannelMask,
		third.WindowStartedAt,
		third.InIncident,
		1.75,
		false,
		true
	)
	return first.Eligible == true
		and first.Consecutive == 1
		and first.ChannelMask == spec.MixedChannelMaskHorizontal
		and second.Code == "MIXED_TRACKING"
		and second.Consecutive == 2
		and second.ChannelMask == spec.MixedChannelMaskBoth
		and third.Consecutive == 3
		and third.InIncident == false
		and fourth.Code == "MIXED_MOVEMENT"
		and fourth.Consecutive == spec.MixedChannelRequiredSamples
		and fourth.ChannelMask == spec.MixedChannelMaskBoth
		and fourth.InIncident == true
		and fourth.NewIncident == true
		and spec.ResolveEnforcementAction(
			"MIXED",
			"MIXED_MOVEMENT",
			true,
			false,
			true,
			0,
			spec.CorrectionWindowSeconds + 1
		).ShouldCorrect == true
end

local function movementIntermittentBootContractReady(spec)
	local first = spec.ResolveIntermittentEvidence(0, false, 0, false, 1, true)
	local firstGap = spec.ResolveIntermittentEvidence(
		first.SuspiciousCount,
		first.GapObserved,
		first.WindowStartedAt,
		first.InIncident,
		1.25,
		false
	)
	local second = spec.ResolveIntermittentEvidence(
		firstGap.SuspiciousCount,
		firstGap.GapObserved,
		firstGap.WindowStartedAt,
		firstGap.InIncident,
		1.5,
		true
	)
	local secondGap = spec.ResolveIntermittentEvidence(
		second.SuspiciousCount,
		second.GapObserved,
		second.WindowStartedAt,
		second.InIncident,
		1.75,
		false
	)
	local third = spec.ResolveIntermittentEvidence(
		secondGap.SuspiciousCount,
		secondGap.GapObserved,
		secondGap.WindowStartedAt,
		secondGap.InIncident,
		2,
		true
	)
	return first.Eligible == true
		and first.SuspiciousCount == 1
		and first.GapObserved == false
		and firstGap.Code == "INTERMITTENT_GAP"
		and firstGap.SuspiciousCount == 1
		and firstGap.GapObserved == true
		and second.SuspiciousCount == 2
		and second.InIncident == false
		and third.Code == "INTERMITTENT_MOVEMENT"
		and third.SuspiciousCount == spec.IntermittentRequiredSuspiciousSamples
		and third.GapObserved == true
		and third.InIncident == true
		and third.NewIncident == true
		and spec.ResolveEnforcementAction(
			"INTERMITTENT",
			"INTERMITTENT_MOVEMENT",
			true,
			false,
			true,
			0,
			spec.CorrectionWindowSeconds + 1
		).ShouldCorrect == true
end

local function movementHorizontalVelocityBootContractReady(spec)
	local allowedSpeed = 18 * spec.HorizontalVelocityMultiplier
		+ spec.HorizontalVelocitySlackStudsPerSecond
	local clean = spec.ResolveHorizontalVelocitySample(allowedSpeed, 18, 0)
	local excess = spec.ResolveHorizontalVelocitySample(allowedSpeed + 0.01, 18, 0)
	local grace = spec.ResolveHorizontalVelocitySample(100, 18, 0.1)
	local first = spec.UpdateEvidence(0, 0, false, excess)
	local second = spec.UpdateEvidence(
		first.Consecutive,
		first.Score,
		first.InIncident,
		excess
	)
	local third = spec.UpdateEvidence(
		second.Consecutive,
		second.Score,
		second.InIncident,
		excess
	)
	local correction = spec.ResolveEnforcementAction(
		"HORIZONTAL",
		"HORIZONTAL_VELOCITY",
		third.NewIncident,
		false,
		true,
		0,
		spec.CorrectionWindowSeconds + 1
	)
	return spec.HorizontalVelocityPolicyVersion == 1
		and spec.HorizontalVelocityMultiplier == 1.75
		and spec.HorizontalVelocityMultiplier == spec.HorizontalSpeedMultiplier
		and spec.HorizontalVelocitySlackStudsPerSecond == 4
		and spec.HorizontalVelocitySlackStudsPerSecond == spec.DistanceSlackStuds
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
		and third.Consecutive == spec.RequiredConsecutiveSamples
		and correction.Eligible
		and correction.ShouldCorrect
		and correction.Code == "CORRECT"
		and correction.CommitWindow
end

local function movementHorizontalBudgetBootContractReady(spec)
	local interval = spec.SampleIntervalSeconds
	local refillSpeed = 18 * spec.HorizontalBudgetMultiplier
		+ spec.HorizontalBudgetSlackStudsPerSecond
	local repeatedDistance = (refillSpeed + 6) * interval
	local displacement = spec.ResolveSample(repeatedDistance, interval, 18, 0)
	local velocity = spec.ResolveHorizontalVelocitySample(0, 18, 0)
	local first = spec.ResolveHorizontalBudgetSample(
		spec.HorizontalBudgetCapacityStuds,
		repeatedDistance,
		interval,
		18,
		0
	)
	local second = spec.ResolveHorizontalBudgetSample(
		first.BalanceAfter,
		repeatedDistance,
		interval,
		18,
		0
	)
	local third = spec.ResolveHorizontalBudgetSample(
		second.BalanceAfter,
		repeatedDistance,
		interval,
		18,
		0
	)
	local fourth = spec.ResolveHorizontalBudgetSample(
		third.BalanceAfter,
		repeatedDistance,
		interval,
		18,
		0
	)
	local fifth = spec.ResolveHorizontalBudgetSample(
		fourth.BalanceAfter,
		repeatedDistance,
		interval,
		18,
		0
	)
	local evidenceFirst = spec.UpdateEvidence(0, 0, false, third)
	local evidenceSecond = spec.UpdateEvidence(
		evidenceFirst.Consecutive,
		evidenceFirst.Score,
		evidenceFirst.InIncident,
		fourth
	)
	local evidenceThird = spec.UpdateEvidence(
		evidenceSecond.Consecutive,
		evidenceSecond.Score,
		evidenceSecond.InIncident,
		fifth
	)
	return spec.HorizontalBudgetPolicyVersion == 1
		and spec.HorizontalBudgetMode == "TOKEN_BUCKET_SOFT3"
		and spec.HorizontalBudgetMultiplier == spec.HorizontalVelocityMultiplier
		and spec.HorizontalBudgetSlackStudsPerSecond
			== spec.HorizontalVelocitySlackStudsPerSecond
		and spec.HorizontalBudgetCapacityStuds == spec.DistanceSlackStuds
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
		and evidenceThird.Consecutive == spec.RequiredConsecutiveSamples
		and spec.ResolveEnforcementAction(
			"HORIZONTAL",
			"HORIZONTAL_BUDGET",
			evidenceThird.NewIncident,
			false,
			true,
			0,
			spec.CorrectionWindowSeconds + 1
		).ShouldCorrect == true
end

local function movementCorrectionLifecycleBootContractReady(spec)
	local characterReset = spec.ResolveCorrectionLifecycle(
		"CHARACTER_RESET",
		4,
		12,
		spec.HardLockCorrectionCount - 1,
		10
	)
	local roundChanged = spec.ResolveCorrectionLifecycle(
		"ROUND_CHANGED",
		4,
		12,
		spec.HardLockCorrectionCount,
		10
	)
	local invalid = spec.ResolveCorrectionLifecycle(
		"CLIENT_RESET",
		4,
		12,
		spec.HardLockCorrectionCount - 1,
		10
	)
	return spec.CorrectionLifecyclePolicyVersion == 1
		and table.concat(spec.CorrectionLifecycleEventOrder, ",")
			== "CHARACTER_RESET,ROUND_CHANGED"
		and characterReset.Eligible
		and characterReset.Code == "CHARACTER_RESET_HARD_RETAINED"
		and characterReset.CorrectionWindowCount == 0
		and characterReset.HardCorrectionWindowCount == spec.HardLockCorrectionCount - 1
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

local function movementDownwardCorrectionBootContractReady(spec)
	local hardSample = spec.ResolveDownwardSample(-80, 0.25, 0, 0, true, true, false, 0)
	local hardCorrection = spec.ResolveEnforcementAction(
		"VERTICAL",
		hardSample.Code,
		hardSample.Suspicious,
		hardSample.Hard,
		true,
		0,
		spec.CorrectionWindowSeconds + 1
	)
	local missingAnchor = spec.ResolveEnforcementAction(
		"VERTICAL",
		hardSample.Code,
		hardSample.Suspicious,
		hardSample.Hard,
		false,
		0,
		spec.CorrectionWindowSeconds + 1
	)
	local softDistance = spec.ResolveEnforcementAction(
		"VERTICAL",
		"DOWNWARD_DISTANCE",
		true,
		false,
		true,
		2,
		10
	)
	local softVelocity = spec.ResolveEnforcementAction(
		"VERTICAL",
		"DOWNWARD_VELOCITY",
		true,
		false,
		true,
		2,
		10
	)
	return spec.DownwardCorrectionPolicyVersion == 1
		and hardSample.Eligible
		and hardSample.Suspicious
		and hardSample.Hard
		and hardSample.Code == "HARD_DOWNWARD_TELEPORT"
		and hardCorrection.Eligible
		and hardCorrection.ShouldCorrect
		and hardCorrection.Code == "CORRECT"
		and hardCorrection.CommitWindow
		and missingAnchor.Eligible
		and not missingAnchor.ShouldCorrect
		and missingAnchor.Code == "NO_ANCHOR"
		and not missingAnchor.CommitWindow
		and spec.ShouldHardLockWithoutAnchor("VERTICAL")
		and softDistance.Eligible
		and not softDistance.ShouldCorrect
		and softDistance.Code == "OBSERVE_ONLY"
		and not softDistance.CommitWindow
		and softVelocity.Eligible
		and not softVelocity.ShouldCorrect
		and softVelocity.Code == "OBSERVE_ONLY"
		and not softVelocity.CommitWindow
end

local function movementIntegrityBootContractReady(gameState)
	local spec = Config.MovementIntegrity
	local rootClean = spec.ResolveRootPhysicsState(false, 18, 2)
	local rootAnchored = spec.ResolveRootPhysicsState(true, 0, 0)
	local rootLinearLimit = spec.ResolveRootPhysicsState(
		false,
		spec.MaximumRootLinearVelocity + 0.01,
		0
	)
	local rootAngularLimit = spec.ResolveRootPhysicsState(
		false,
		0,
		spec.MaximumRootAngularVelocity + 0.01
	)
	local automaticOwnership = spec.ResolveNetworkOwnershipLease(false, false, false)
	local quarantineOwnership = spec.ResolveNetworkOwnershipLease(true, false, false)
	local hardLockOwnership = spec.ResolveNetworkOwnershipLease(false, false, true)
	local burstOwnership = spec.ResolveNetworkOwnershipLease(true, true, true)
	local hardAction = spec.ResolveActionPose(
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
	local fifthHardCorrection = spec.ResolveHardCorrectionWindow(
		true,
		spec.HardLockCorrectionCount - 1,
		0
	)
	local fifthSoftCorrection = spec.ResolveHardCorrectionWindow(
		false,
		spec.HardLockCorrectionCount - 1,
		0
	)
	return typeof(spec.Version) == "number"
		and spec.Version == math.floor(spec.Version)
		and spec.Version == 24
		and spec.Mode == "SERVER_CORRECTION"
		and spec.PenaltyMode == "NONE"
		and spec.RootPhysicsPolicyVersion == 1
		and spec.SlowWallProbePolicyVersion == 1
		and spec.AccumulatedWallProbePolicyVersion == 1
		and spec.BurstWallProbePolicyVersion == 1
		and spec.AirborneBurstWallProbePolicyVersion == 1
		and spec.WallBurstMaximumDistanceStuds == spec.HardDistanceStuds
		and spec.AirborneWallMinimumDistanceStuds == 6
		and spec.AirborneWallMaximumVerticalDeltaStuds == 8
		and spec.WallMinimumDistanceStuds == 1.25
		and spec.WallAccumulationWindowSeconds == 4
		and spec.WallAccumulationMinimumDirectionDot == 0.95
		and typeof(spec.ResolveWallEligibility) == "function"
		and typeof(spec.ResolveWallSample) == "function"
		and typeof(spec.ResolveAccumulatedWallEligibility) == "function"
		and rootClean.Valid
		and rootClean.Code == "ROOT_OK"
		and rootAnchored.Valid == false
		and rootAnchored.Hard
		and rootAnchored.RepairAnchored
		and rootAnchored.Code == "ROOT_ANCHORED"
		and rootLinearLimit.Valid == false
		and rootLinearLimit.Code == "ROOT_LINEAR_LIMIT"
		and rootAngularLimit.Valid == false
		and rootAngularLimit.Code == "ROOT_ANGULAR_LIMIT"
		and movementCorrectionLifecycleBootContractReady(spec)
		and movementHorizontalVelocityBootContractReady(spec)
		and movementHorizontalBudgetBootContractReady(spec)
		and movementDownwardCorrectionBootContractReady(spec)
		and spec.NetworkOwnershipPolicyVersion == 1
		and table.concat(spec.NetworkOwnershipModeOrder, ",") == "AUTO,SERVER"
		and automaticOwnership.Valid
		and automaticOwnership.Code == "CLEAR"
		and automaticOwnership.Mode == "AUTO"
		and automaticOwnership.ForceServer == false
		and quarantineOwnership.Valid
		and quarantineOwnership.Code == "CORRECTION_QUARANTINE"
		and quarantineOwnership.Mode == "SERVER"
		and quarantineOwnership.ForceServer == true
		and hardLockOwnership.Valid
		and hardLockOwnership.Code == "ENFORCEMENT_HARD_LOCK"
		and hardLockOwnership.Mode == "SERVER"
		and hardLockOwnership.ForceServer == true
		and burstOwnership.Valid
		and burstOwnership.Code == "BURST_LOCK"
		and burstOwnership.Mode == "SERVER"
		and burstOwnership.ForceServer == true
		and spec.MixedChannelRequiredSamples == 4
		and spec.MixedChannelObservationWindowSeconds == 1.25
		and spec.MixedChannelObservationWindowSeconds < spec.MaximumCorrectionAnchorAgeSeconds
		and spec.MixedChannelMaskHorizontal == 1
		and spec.MixedChannelMaskVertical == 2
		and spec.MixedChannelMaskBoth == 3
		and movementMixedChannelBootContractReady(spec)
		and spec.IntermittentRequiredSuspiciousSamples == 3
		and spec.IntermittentObservationWindowSeconds == 1.25
		and spec.IntermittentObservationWindowSeconds < spec.MaximumCorrectionAnchorAgeSeconds
		and movementIntermittentBootContractReady(spec)
		and spec.HardLockCorrectionCount == 5
		and spec.HardCorrectionWindowSeconds == 30
		and #spec.ActionOrder == 6
		and table.concat(spec.VehicleTypeOrder, ",") == "Tank,Jet"
		and spec.IsActionId("FIRE_WEAPON")
		and spec.IsActionId("VEHICLE_ENTER")
		and not spec.IsActionId("CLIENT_TELEPORT")
		and spec.IsManagedVehicleSeatIdentity("VEH-1", "Tank", "VEH-1", "Tank", true)
		and not spec.IsManagedVehicleSeatIdentity("VEH-1", "Tank", "VEH-2", "Tank", true)
		and spec.ResolveVehicleExitPolicy(true, true, true, false, false) == "AUTHORIZE_RELOCATION"
		and spec.ResolveVehicleExitPolicy(false, false, false, true, false) == "CORRECT_UNAUTHORIZED"
		and hardAction.Eligible == false
		and hardAction.Hard == true
		and hardAction.Code == "HARD_SPEED"
		and spec.ResolveEnforcementAction(
			"HORIZONTAL",
			"SPEED",
			true,
			false,
			true,
			0,
			spec.CorrectionWindowSeconds + 1
		).ShouldCorrect == true
		and spec.ResolveEnforcementAction(
			"INTEGRITY",
			"UNAUTHORIZED_VEHICLE_TRANSITION",
			true,
			true,
			true,
			0,
			spec.CorrectionWindowSeconds + 1
		).ShouldCorrect == true
		and fifthHardCorrection.Eligible == true
		and fifthHardCorrection.ShouldHardLock == true
		and fifthHardCorrection.Code == "HARD_LOCK_CORRECT"
		and fifthHardCorrection.NextWindowCount == spec.HardLockCorrectionCount
		and fifthHardCorrection.CommitWindow == true
		and fifthSoftCorrection.Eligible == true
		and fifthSoftCorrection.ShouldHardLock == false
		and fifthSoftCorrection.Code == "SOFT_IGNORED"
		and fifthSoftCorrection.NextWindowCount == spec.HardLockCorrectionCount - 1
		and fifthSoftCorrection.CommitWindow == false
		and gameState:GetAttribute("MovementIntegrityServiceReady") == true
		and gameState:GetAttribute("MovementIntegrityVersion") == spec.Version
		and gameState:GetAttribute("MovementIntegrityActionGuardReady") == true
		and gameState:GetAttribute("MovementIntegrityActionCount") == #spec.ActionOrder
		and typeof(gameState:GetAttribute("MovementIntegrityActionRejectTotal")) == "number"
		and typeof(gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityMixedChannelReady") == true
		and gameState:GetAttribute("MovementIntegrityMixedChannelRequiredSamples")
			== spec.MixedChannelRequiredSamples
		and gameState:GetAttribute("MovementIntegrityMixedChannelWindowSeconds")
			== spec.MixedChannelObservationWindowSeconds
		and typeof(gameState:GetAttribute("MovementIntegrityMixedIncidentTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityIntermittentReady") == true
		and gameState:GetAttribute("MovementIntegrityIntermittentRequiredSamples")
			== spec.IntermittentRequiredSuspiciousSamples
		and gameState:GetAttribute("MovementIntegrityIntermittentWindowSeconds")
			== spec.IntermittentObservationWindowSeconds
		and typeof(
			gameState:GetAttribute("MovementIntegrityIntermittentIncidentTotal")
		) == "number"
		and gameState:GetAttribute("MovementIntegrityCorrectionLifecycleReady") == true
		and gameState:GetAttribute("MovementIntegrityCorrectionLifecyclePolicyVersion")
			== spec.CorrectionLifecyclePolicyVersion
		and gameState:GetAttribute("MovementIntegrityBurstLockThreshold") == spec.HardLockCorrectionCount
		and gameState:GetAttribute("MovementIntegrityHardCorrectionWindowSeconds")
			== spec.HardCorrectionWindowSeconds
		and typeof(gameState:GetAttribute("MovementIntegrityBurstLockTotal")) == "number"
		and gameState:GetAttribute("MovementIntegrityNetworkOwnershipReady") == true
		and gameState:GetAttribute("MovementIntegrityNetworkOwnershipPolicyVersion")
			== spec.NetworkOwnershipPolicyVersion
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
			== spec.RootPhysicsPolicyVersion
		and typeof(
			gameState:GetAttribute("MovementIntegrityRootAnchoredDetectionTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityRootAnchoredRepairTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityRootAnchoredRepairFailureTotal")
		) == "number"
		and gameState:GetAttribute("MovementIntegrityHorizontalVelocityReady") == true
		and gameState:GetAttribute("MovementIntegrityHorizontalVelocityPolicyVersion")
			== spec.HorizontalVelocityPolicyVersion
		and gameState:GetAttribute("MovementIntegrityHorizontalVelocityMultiplier")
			== spec.HorizontalVelocityMultiplier
		and gameState:GetAttribute("MovementIntegrityHorizontalVelocitySlack")
			== spec.HorizontalVelocitySlackStudsPerSecond
		and typeof(
			gameState:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityHorizontalVelocityIncidentTotal")
		) == "number"
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetReady") == true
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetPolicyVersion")
			== spec.HorizontalBudgetPolicyVersion
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetMode")
			== spec.HorizontalBudgetMode
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetCapacity")
			== spec.HorizontalBudgetCapacityStuds
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetMultiplier")
			== spec.HorizontalBudgetMultiplier
		and gameState:GetAttribute("MovementIntegrityHorizontalBudgetSlack")
			== spec.HorizontalBudgetSlackStudsPerSecond
		and typeof(
			gameState:GetAttribute("MovementIntegrityHorizontalBudgetSuspiciousSampleTotal")
		) == "number"
		and typeof(
			gameState:GetAttribute("MovementIntegrityHorizontalBudgetIncidentTotal")
		) == "number"
end

local function movementCorrectionWindowTransitionReady(spec, before, after)
	local beforeCount = tonumber(before and before.CorrectionWindowCount)
	local afterCount = tonumber(after and after.CorrectionWindowCount)
	local beforeStartedAt = tonumber(before and before.CorrectionWindowStartedAt)
	local afterStartedAt = tonumber(after and after.CorrectionWindowStartedAt)
	if not beforeCount or not afterCount or not beforeStartedAt or not afterStartedAt then
		return false
	end
	local resetWindow = beforeCount == 0 or afterStartedAt ~= beforeStartedAt
	local expectedCount
	if resetWindow then
		if afterStartedAt <= beforeStartedAt then
			return false
		end
		if beforeCount > 0
			and afterStartedAt - beforeStartedAt <= spec.CorrectionWindowSeconds
		then
			return false
		end
		expectedCount = 1
	else
		expectedCount = math.min(spec.MaximumCorrectionsPerWindow, beforeCount + 1)
	end
	local expectedAction = if expectedCount >= spec.EscalatedCorrectionCount
		then "ESCALATED_CORRECT"
		else "CORRECT"
	return afterCount == expectedCount
		and after.LastCorrectionAction == expectedAction
end

local function runMovementMixedChannelStage(
	service: any,
	gameState: Instance,
	targetPlayer: Player,
	gracePlayer: Player,
	isolatedPlayer: Player,
	isolatedCharacter: Model,
	isolatedRoot: BasePart
)
	local baselines = waitUntil("movement integrity mixed-channel baseline", 3, function()
		local target = service:GetSnapshot(targetPlayer)
		local grace = service:GetSnapshot(gracePlayer)
		local isolated = service:GetSnapshot(isolatedPlayer)
		return if target and grace and isolated
			and isolated.HasBaseline
			and isolated.SafeReady
			and isolated.GameplayEligible
			and not isolated.HardLocked
			and not isolated.InIncident
			and isolated.Consecutive == 0
			and isolated.MixedConsecutive == 0
			and isolated.MixedChannelMask == 0
			and isolated.MixedInIncident == false
		then { Target = target, Grace = grace, Isolated = isolated } else nil
	end)
	local mixedPivot = isolatedCharacter:GetPivot()
	local mixedOrigin = isolatedRoot.Position
	local mixedCredits = isolatedPlayer:GetAttribute("Credits")
	local mixedKills = isolatedPlayer:GetAttribute("Kills")
	local mixedDeaths = isolatedPlayer:GetAttribute("Deaths")
	local mixedHumanoid = isolatedCharacter:FindFirstChildOfClass("Humanoid")
	local mixedHealth = mixedHumanoid and mixedHumanoid.Health or 0
	local incidentTotalBefore = tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0
	local correctionTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityCorrectionTotal")
	) or 0
	local mixedIncidentTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityMixedIncidentTotal")
	) or 0
	local wasAnchored = isolatedRoot.Anchored
	local stabilizationConnection: RBXScriptConnection? = nil
	local stageOk, stageFailure = xpcall(function()
		isolatedRoot.Anchored = false
		local canSetOwnership, ownershipReason = isolatedRoot:CanSetNetworkOwnership()
		if not canSetOwnership then
			error(
				"Movement mixed-channel fixture cannot set network ownership: "
					.. tostring(ownershipReason)
			)
		end
		isolatedRoot:SetNetworkOwner(nil)
		stabilizationConnection = RunService.Heartbeat:Connect(function()
			if isolatedRoot.Parent then
				isolatedRoot.AssemblyLinearVelocity = Vector3.zero
				isolatedRoot.AssemblyAngularVelocity = Vector3.zero
			end
		end)
		local offsets = {
			Vector3.new(24, 0, 0),
			Vector3.new(24, 30, 0),
			Vector3.new(48, 30, 0),
			Vector3.new(48, 60, 0),
		}
		for sampleIndex, offset in offsets do
			isolatedCharacter:PivotTo(mixedPivot + offset)
			if sampleIndex < Config.MovementIntegrity.MixedChannelRequiredSamples then
				local expectedChannel = if sampleIndex % 2 == 1 then "HORIZONTAL" else "VERTICAL"
				local expectedCode = if sampleIndex % 2 == 1 then "SPEED" else "VERTICAL_RISE"
				waitUntil("movement integrity mixed-channel sample " .. sampleIndex, 2, function()
					local snapshot = service:GetSnapshot(isolatedPlayer)
					return snapshot
						and snapshot.IncidentSerial == baselines.Isolated.IncidentSerial
						and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial
						and snapshot.MixedIncidentSerial == baselines.Isolated.MixedIncidentSerial
						and snapshot.MixedConsecutive == sampleIndex
						and snapshot.MixedChannelMask
							== if sampleIndex == 1
								then Config.MovementIntegrity.MixedChannelMaskHorizontal
								else Config.MovementIntegrity.MixedChannelMaskBoth
						and snapshot.MixedInIncident == false
						and snapshot.LastChannel == expectedChannel
						and snapshot.LastCode == expectedCode
				end)
			end
		end
		local correction = waitUntil("movement integrity mixed-channel correction", 3, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			return if snapshot
				and snapshot.IncidentSerial == baselines.Isolated.IncidentSerial + 1
				and snapshot.MixedIncidentSerial == baselines.Isolated.MixedIncidentSerial + 1
				and snapshot.IncidentCode == "MIXED_MOVEMENT"
				and snapshot.IncidentChannel == "MIXED"
				and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount
					== baselines.Isolated.CorrectionWindowCount + 1
				and snapshot.HardCorrectionWindowCount
					== baselines.Isolated.HardCorrectionWindowCount
				and snapshot.LastCorrectionAction == "CORRECT"
				and snapshot.LastCorrectionCode == "MIXED_MOVEMENT"
				and snapshot.LastCorrectionChannel == "MIXED"
				and snapshot.MixedConsecutive == 0
				and snapshot.MixedChannelMask == 0
				and snapshot.MixedInIncident == false
			then snapshot else nil
		end)
		local targetAfter = service:GetSnapshot(targetPlayer)
		local graceAfter = service:GetSnapshot(gracePlayer)
		if (isolatedRoot.Position - mixedOrigin).Magnitude > 3
			or correction.IncidentObservedSpeed <= correction.IncidentAllowedSpeed
			or not targetAfter
			or not graceAfter
			or targetAfter.IncidentSerial ~= baselines.Target.IncidentSerial
			or graceAfter.IncidentSerial ~= baselines.Grace.IncidentSerial
			or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= incidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= correctionTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityMixedIncidentTotal")) or 0)
				~= mixedIncidentTotalBefore + 1
			or isolatedPlayer:GetAttribute("Credits") ~= mixedCredits
			or isolatedPlayer:GetAttribute("Kills") ~= mixedKills
			or isolatedPlayer:GetAttribute("Deaths") ~= mixedDeaths
			or (mixedHumanoid and mixedHumanoid.Health or 0) ~= mixedHealth
			or correction.PenaltyMode ~= "NONE"
		then
			error("Alternating movement channels were not corrected in isolation")
		end
	end, debug.traceback)
	if stabilizationConnection then
		stabilizationConnection:Disconnect()
	end
	pcall(function()
		isolatedRoot.AssemblyLinearVelocity = Vector3.zero
		isolatedRoot.AssemblyAngularVelocity = Vector3.zero
		isolatedRoot:SetNetworkOwnershipAuto()
	end)
	isolatedRoot.Anchored = wasAnchored
	if not stageOk then
		error(stageFailure, 0)
	end
	local recovered = waitUntil("movement integrity mixed-channel recovery", 3, function()
		local snapshot = service:GetSnapshot(isolatedPlayer)
		return if snapshot
			and snapshot.HasBaseline
			and snapshot.SafeReady
			and snapshot.GameplayEligible
			and not snapshot.HardLocked
			and not snapshot.InIncident
			and snapshot.MixedConsecutive == 0
			and snapshot.MixedChannelMask == 0
			and snapshot.MixedInIncident == false
			and snapshot.MixedIncidentSerial == baselines.Isolated.MixedIncidentSerial + 1
			and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial + 1
		then snapshot else nil
	end)
	local replication = waitForCommand(sendCommand(isolatedPlayer, "ReadMovementIntegrity", {
		CorrectionSerial = recovered.CorrectionSerial,
		MixedIncidentSerial = recovered.MixedIncidentSerial,
		MixedConsecutive = 0,
		MixedChannelMask = 0,
		MixedIncident = false,
		LastCorrectionAction = "CORRECT",
		GameplayEligible = true,
		HardLocked = false,
	}), 5).Data
	if replication.LastCorrectionCode ~= "MIXED_MOVEMENT"
		or replication.LastCorrectionChannel ~= "MIXED"
	then
		error("Mixed-channel correction telemetry did not replicate")
	end
end

local function runMovementIntermittentStage(
	service: any,
	gameState: Instance,
	targetPlayer: Player,
	gracePlayer: Player,
	isolatedPlayer: Player,
	isolatedCharacter: Model,
	isolatedRoot: BasePart
)
	local baselines = waitUntil("movement integrity intermittent baseline", 3, function()
		local target = service:GetSnapshot(targetPlayer)
		local grace = service:GetSnapshot(gracePlayer)
		local isolated = service:GetSnapshot(isolatedPlayer)
		return if target and grace and isolated
			and isolated.HasBaseline
			and isolated.SafeReady
			and isolated.GameplayEligible
			and not isolated.HardLocked
			and not isolated.InIncident
			and isolated.CorrectionWindowCount
				== Config.MovementIntegrity.EscalatedCorrectionCount - 1
			and isolated.IntermittentSuspiciousCount == 0
			and isolated.IntermittentGapObserved == false
			and isolated.IntermittentInIncident == false
		then { Target = target, Grace = grace, Isolated = isolated } else nil
	end)
	local intermittentPivot = isolatedCharacter:GetPivot()
	local intermittentOrigin = isolatedRoot.Position
	local intermittentCredits = isolatedPlayer:GetAttribute("Credits")
	local intermittentKills = isolatedPlayer:GetAttribute("Kills")
	local intermittentDeaths = isolatedPlayer:GetAttribute("Deaths")
	local intermittentHumanoid = isolatedCharacter:FindFirstChildOfClass("Humanoid")
	local intermittentHealth = intermittentHumanoid and intermittentHumanoid.Health or 0
	local incidentTotalBefore = tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0
	local correctionTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityCorrectionTotal")
	) or 0
	local escalatedCorrectionTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
	) or 0
	local intermittentIncidentTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityIntermittentIncidentTotal")
	) or 0
	local wasAnchored = isolatedRoot.Anchored
	local pendingSafeAt: number? = nil
	local stabilizationConnection: RBXScriptConnection? = nil
	local stageOk, stageFailure = xpcall(function()
		isolatedRoot.Anchored = false
		local canSetOwnership, ownershipReason = isolatedRoot:CanSetNetworkOwnership()
		if not canSetOwnership then
			error(
				"Movement intermittent fixture cannot set network ownership: "
					.. tostring(ownershipReason)
			)
		end
		isolatedRoot:SetNetworkOwner(nil)
		stabilizationConnection = RunService.Heartbeat:Connect(function()
			if isolatedRoot.Parent then
				isolatedRoot.AssemblyLinearVelocity = Vector3.zero
				isolatedRoot.AssemblyAngularVelocity = Vector3.zero
			end
		end)
		local offsets = {
			Vector3.new(24, 0, 0),
			Vector3.new(24, 0, 0),
			Vector3.new(48, 0, 0),
			Vector3.new(48, 0, 0),
			Vector3.new(72, 0, 0),
		}
		for sampleIndex, offset in offsets do
			isolatedCharacter:PivotTo(intermittentPivot + offset)
			if sampleIndex < #offsets then
				local expectedCount = math.ceil(sampleIndex / 2)
				local cleanGapSample = sampleIndex % 2 == 0
				local expectedGapObserved = sampleIndex >= 2
				local expectedChannel = if cleanGapSample then "INTERMITTENT" else "HORIZONTAL"
				local expectedCode = if cleanGapSample then "INTERMITTENT_GAP" else "SPEED"
				local pending = waitUntil(
					"movement integrity intermittent sample " .. sampleIndex,
					2,
					function()
						local snapshot = service:GetSnapshot(isolatedPlayer)
						return if snapshot
							and snapshot.IncidentSerial == baselines.Isolated.IncidentSerial
							and snapshot.CorrectionSerial
								== baselines.Isolated.CorrectionSerial
							and snapshot.IntermittentIncidentSerial
								== baselines.Isolated.IntermittentIncidentSerial
							and snapshot.IntermittentSuspiciousCount == expectedCount
							and snapshot.IntermittentGapObserved == expectedGapObserved
							and snapshot.IntermittentInIncident == false
							and snapshot.LastChannel == expectedChannel
							and snapshot.LastCode == expectedCode
							and snapshot.GameplayEligible == false
						then snapshot else nil
					end
				)
				if sampleIndex == 1 then
					pendingSafeAt = pending.SafeAt
				elseif pending.SafeAt ~= pendingSafeAt then
					error("Intermittent clean gap laundered the safe anchor")
				end
			end
		end
		local correction = waitUntil("movement integrity intermittent correction", 3, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			return if snapshot
				and snapshot.IncidentSerial == baselines.Isolated.IncidentSerial + 1
				and snapshot.IntermittentIncidentSerial
					== baselines.Isolated.IntermittentIncidentSerial + 1
				and snapshot.IncidentCode == "INTERMITTENT_MOVEMENT"
				and snapshot.IncidentChannel == "INTERMITTENT"
				and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount
					== Config.MovementIntegrity.EscalatedCorrectionCount
				and snapshot.HardCorrectionWindowCount
					== baselines.Isolated.HardCorrectionWindowCount
				and snapshot.LastCorrectionAction == "ESCALATED_CORRECT"
				and snapshot.LastCorrectionCode == "INTERMITTENT_MOVEMENT"
				and snapshot.LastCorrectionChannel == "INTERMITTENT"
				and snapshot.IntermittentSuspiciousCount == 0
				and snapshot.IntermittentGapObserved == false
				and snapshot.IntermittentInIncident == false
			then snapshot else nil
		end)
		local targetAfter = service:GetSnapshot(targetPlayer)
		local graceAfter = service:GetSnapshot(gracePlayer)
		if (isolatedRoot.Position - intermittentOrigin).Magnitude > 3
			or correction.IncidentObservedSpeed <= correction.IncidentAllowedSpeed
			or not targetAfter
			or not graceAfter
			or targetAfter.IncidentSerial ~= baselines.Target.IncidentSerial
			or graceAfter.IncidentSerial ~= baselines.Grace.IncidentSerial
			or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= incidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= correctionTotalBefore + 1
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
			) or 0) ~= escalatedCorrectionTotalBefore + 1
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityIntermittentIncidentTotal")
			) or 0) ~= intermittentIncidentTotalBefore + 1
			or isolatedPlayer:GetAttribute("Credits") ~= intermittentCredits
			or isolatedPlayer:GetAttribute("Kills") ~= intermittentKills
			or isolatedPlayer:GetAttribute("Deaths") ~= intermittentDeaths
			or (intermittentHumanoid and intermittentHumanoid.Health or 0)
				~= intermittentHealth
			or correction.PenaltyMode ~= "NONE"
		then
			error("Intermittent movement evidence was not corrected in isolation")
		end
	end, debug.traceback)
	if stabilizationConnection then
		stabilizationConnection:Disconnect()
	end
	pcall(function()
		isolatedRoot.AssemblyLinearVelocity = Vector3.zero
		isolatedRoot.AssemblyAngularVelocity = Vector3.zero
		isolatedRoot:SetNetworkOwnershipAuto()
	end)
	isolatedRoot.Anchored = wasAnchored
	if not stageOk then
		error(stageFailure, 0)
	end
	local recovered = waitUntil("movement integrity intermittent recovery", 3, function()
		local snapshot = service:GetSnapshot(isolatedPlayer)
		return if snapshot
			and snapshot.HasBaseline
			and snapshot.SafeReady
			and snapshot.GameplayEligible
			and not snapshot.HardLocked
			and not snapshot.InIncident
			and snapshot.IntermittentSuspiciousCount == 0
			and snapshot.IntermittentGapObserved == false
			and snapshot.IntermittentInIncident == false
			and snapshot.IntermittentIncidentSerial
				== baselines.Isolated.IntermittentIncidentSerial + 1
			and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial + 1
			and snapshot.CorrectionWindowCount
				== Config.MovementIntegrity.EscalatedCorrectionCount
		then snapshot else nil
	end)
	local replication = waitForCommand(sendCommand(isolatedPlayer, "ReadMovementIntegrity", {
		CorrectionSerial = recovered.CorrectionSerial,
		IntermittentIncidentSerial = recovered.IntermittentIncidentSerial,
		IntermittentSuspiciousCount = 0,
		IntermittentGapObserved = false,
		IntermittentIncident = false,
		LastCorrectionAction = "ESCALATED_CORRECT",
		GameplayEligible = true,
		HardLocked = false,
	}), 5).Data
	if replication.LastCorrectionCode ~= "INTERMITTENT_MOVEMENT"
		or replication.LastCorrectionChannel ~= "INTERMITTENT"
	then
		error("Intermittent correction telemetry did not replicate")
	end
end

local function runMovementHorizontalVelocityStage(
	service: any,
	gameState: Instance,
	targetPlayer: Player,
	gracePlayer: Player,
	isolatedPlayer: Player
)
	local baselines = waitUntil("movement horizontal velocity baseline", 4, function()
		local target = service:GetSnapshot(targetPlayer)
		local grace = service:GetSnapshot(gracePlayer)
		local isolated = service:GetSnapshot(isolatedPlayer)
		return if target and grace and isolated
			and isolated.HasBaseline
			and isolated.SafeReady
			and isolated.GameplayEligible
			and not isolated.HardLocked
			and not isolated.InIncident
			and isolated.Consecutive == 0
			and isolated.Status ~= "GRACE"
			and isolated.NetworkOwnershipMode == "AUTO"
		then { Target = target, Grace = grace, Isolated = isolated } else nil
	end)
	local character = isolatedPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") then
		error("Movement horizontal velocity character missing")
	end

	local origin = root.Position
	local credits = isolatedPlayer:GetAttribute("Credits")
	local kills = isolatedPlayer:GetAttribute("Kills")
	local deaths = isolatedPlayer:GetAttribute("Deaths")
	local ammo = isolatedPlayer:GetAttribute("Ammo")
	local health = humanoid.Health
	local effectiveWalkSpeed = tonumber(isolatedPlayer:GetAttribute("EffectiveWalkSpeed"))
	if not effectiveWalkSpeed then
		error("Movement horizontal velocity effective walk speed missing")
	end
	local allowedVelocity = effectiveWalkSpeed
			* Config.MovementIntegrity.HorizontalVelocityMultiplier
		+ Config.MovementIntegrity.HorizontalVelocitySlackStudsPerSecond
	local forcedVelocity = allowedVelocity + 6
	local sampleDistance = forcedVelocity * Config.MovementIntegrity.SampleIntervalSeconds
	local displacementAllowance = effectiveWalkSpeed
			* Config.MovementIntegrity.HorizontalSpeedMultiplier
			* Config.MovementIntegrity.SampleIntervalSeconds
		+ Config.MovementIntegrity.DistanceSlackStuds
	if sampleDistance >= displacementAllowance then
		error("Movement horizontal velocity fixture exceeds displacement allowance")
	end

	local actionRejectTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityActionRejectTotal")
	) or 0
	local actionHardRejectTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")
	) or 0
	local suspiciousTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegritySuspiciousSampleTotal")
	) or 0
	local velocitySuspiciousTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal")
	) or 0
	local incidentTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityIncidentTotal")
	) or 0
	local velocityIncidentTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityHorizontalVelocityIncidentTotal")
	) or 0
	local correctionTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityCorrectionTotal")
	) or 0
	local escalatedCorrectionTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
	) or 0
	local ownershipClaimTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal")
	) or 0
	local ownershipReleaseTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal")
	) or 0
	local ownershipFailureTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")
	) or 0
	local wasAnchored = root.Anchored
	local velocityConnection: RBXScriptConnection? = nil
	local forcedVector = Vector3.new(-forcedVelocity, 0, 0)

	local stageOk, stageFailure = xpcall(function()
		root.Anchored = false
		local canSetOwnership, ownershipReason = root:CanSetNetworkOwnership()
		if not canSetOwnership then
			error(
				"Movement horizontal velocity fixture cannot set network ownership: "
					.. tostring(ownershipReason)
			)
		end
		root:SetNetworkOwner(nil)
		if root:GetNetworkOwnershipAuto() ~= false or root:GetNetworkOwner() ~= nil then
			error("Movement horizontal velocity fixture did not obtain server ownership")
		end

		root.AssemblyLinearVelocity = forcedVector
		velocityConnection = RunService.Heartbeat:Connect(function()
			if root.Parent and not root.Anchored then
				root.AssemblyLinearVelocity = forcedVector
			end
		end)
		if service:ValidateGameplayAction(isolatedPlayer, "FIRE_WEAPON") ~= false then
			error("Excess horizontal assembly velocity accepted a sensitive action")
		end
		local actionRejected = service:GetSnapshot(isolatedPlayer)
		if not actionRejected
			or actionRejected.ActionRejectSerial ~= baselines.Isolated.ActionRejectSerial + 1
			or actionRejected.ActionHardRejectSerial
				~= baselines.Isolated.ActionHardRejectSerial
			or actionRejected.LastActionId ~= "FIRE_WEAPON"
			or actionRejected.LastActionCode ~= "HORIZONTAL_VELOCITY"
			or actionRejected.LastActionChannel ~= "HORIZONTAL"
			or actionRejected.LastActionHard ~= false
			or actionRejected.LastActionObservedSpeed <= actionRejected.LastActionAllowedSpeed
			or actionRejected.CorrectionSerial ~= baselines.Isolated.CorrectionSerial
			or actionRejected.IncidentSerial ~= baselines.Isolated.IncidentSerial
			or (tonumber(gameState:GetAttribute("MovementIntegrityActionRejectTotal")) or 0)
				~= actionRejectTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")) or 0)
				~= actionHardRejectTotalBefore
		then
			error("Movement horizontal velocity action rejection mismatch")
		end

		for expectedCount = 1, 2 do
			waitUntil(
				"movement horizontal velocity observation " .. tostring(expectedCount),
				2,
				function()
					local snapshot = service:GetSnapshot(isolatedPlayer)
					return snapshot
						and snapshot.HorizontalVelocitySuspiciousSamples
							== baselines.Isolated.HorizontalVelocitySuspiciousSamples + expectedCount
						and snapshot.HorizontalVelocityIncidentSerial
							== baselines.Isolated.HorizontalVelocityIncidentSerial
						and snapshot.IncidentSerial == baselines.Isolated.IncidentSerial
						and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial
						and snapshot.Consecutive == expectedCount
						and snapshot.LastChannel == "HORIZONTAL"
						and snapshot.LastCode == "HORIZONTAL_VELOCITY"
						and snapshot.ObservedHorizontalVelocity
							> snapshot.AllowedHorizontalVelocity
						and snapshot.ObservedSpeed > snapshot.AllowedSpeed
						and snapshot.GameplayEligible == false
				end
			)
		end

		local correction = waitUntil("movement horizontal velocity correction", 3, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			return if snapshot
				and snapshot.HorizontalVelocitySuspiciousSamples
					== baselines.Isolated.HorizontalVelocitySuspiciousSamples + 3
				and snapshot.HorizontalVelocityIncidentSerial
					== baselines.Isolated.HorizontalVelocityIncidentSerial + 1
				and snapshot.IncidentSerial == baselines.Isolated.IncidentSerial + 1
				and snapshot.IncidentCode == "HORIZONTAL_VELOCITY"
				and snapshot.IncidentChannel == "HORIZONTAL"
				and snapshot.IncidentObservedSpeed > snapshot.IncidentAllowedSpeed
				and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial + 1
				and movementCorrectionWindowTransitionReady(
					Config.MovementIntegrity,
					baselines.Isolated,
					snapshot
				)
				and snapshot.HardCorrectionWindowCount
					== baselines.Isolated.HardCorrectionWindowCount
				and snapshot.LastCorrectionCode == "HORIZONTAL_VELOCITY"
				and snapshot.LastCorrectionChannel == "HORIZONTAL"
				and snapshot.HardLocked == false
				and snapshot.BurstLocked == false
			then snapshot else nil
		end)
		if velocityConnection then
			velocityConnection:Disconnect()
			velocityConnection = nil
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero

		local targetAfter = service:GetSnapshot(targetPlayer)
		local graceAfter = service:GetSnapshot(gracePlayer)
		if (root.Position - origin).Magnitude > 3
			or not targetAfter
			or not graceAfter
			or targetAfter.IncidentSerial ~= baselines.Target.IncidentSerial
			or graceAfter.IncidentSerial ~= baselines.Grace.IncidentSerial
			or targetAfter.CorrectionSerial ~= baselines.Target.CorrectionSerial
			or graceAfter.CorrectionSerial ~= baselines.Grace.CorrectionSerial
			or targetAfter.HorizontalVelocitySuspiciousSamples
				~= baselines.Target.HorizontalVelocitySuspiciousSamples
			or graceAfter.HorizontalVelocitySuspiciousSamples
				~= baselines.Grace.HorizontalVelocitySuspiciousSamples
			or (tonumber(gameState:GetAttribute("MovementIntegritySuspiciousSampleTotal")) or 0)
				~= suspiciousTotalBefore + 3
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal")
			) or 0) ~= velocitySuspiciousTotalBefore + 3
			or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= incidentTotalBefore + 1
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityHorizontalVelocityIncidentTotal")
			) or 0) ~= velocityIncidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= correctionTotalBefore + 1
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
			) or 0) ~= escalatedCorrectionTotalBefore
				+ if correction.LastCorrectionAction == "ESCALATED_CORRECT" then 1 else 0
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal")) or 0)
				~= ownershipClaimTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")) or 0)
				~= ownershipFailureTotalBefore
			or isolatedPlayer:GetAttribute("Credits") ~= credits
			or isolatedPlayer:GetAttribute("Kills") ~= kills
			or isolatedPlayer:GetAttribute("Deaths") ~= deaths
			or isolatedPlayer:GetAttribute("Ammo") ~= ammo
			or humanoid.Health ~= health
			or correction.PenaltyMode ~= "NONE"
		then
			error("Movement horizontal velocity correction or isolation mismatch")
		end

		local recovered = waitUntil("movement horizontal velocity recovery", 4, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			local ownershipRead, automaticOwnership = pcall(function()
				return root:GetNetworkOwnershipAuto()
			end)
			return if snapshot
				and snapshot.HasBaseline
				and snapshot.SafeReady
				and snapshot.GameplayEligible
				and not snapshot.HardLocked
				and not snapshot.BurstLocked
				and not snapshot.InIncident
				and snapshot.Consecutive == 0
				and snapshot.HorizontalVelocityIncidentSerial
					== baselines.Isolated.HorizontalVelocityIncidentSerial + 1
				and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount == correction.CorrectionWindowCount
				and snapshot.CorrectionWindowStartedAt
					== correction.CorrectionWindowStartedAt
				and snapshot.LastCorrectionAction == correction.LastCorrectionAction
				and snapshot.NetworkOwnershipMode == "AUTO"
				and snapshot.NetworkOwnershipReason == "CLEAR"
				and ownershipRead
				and automaticOwnership == true
			then snapshot else nil
		end)
		if (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal")) or 0)
				~= ownershipReleaseTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")) or 0)
				~= ownershipFailureTotalBefore
		then
			error("Movement horizontal velocity ownership recovery mismatch")
		end

		local replication = waitForCommand(sendCommand(isolatedPlayer, "ReadMovementIntegrity", {
			CorrectionSerial = recovered.CorrectionSerial,
			CorrectionWindowCount = recovered.CorrectionWindowCount,
			CorrectionWindowStartedAt = recovered.CorrectionWindowStartedAt,
			HorizontalVelocitySuspiciousSamples = recovered.HorizontalVelocitySuspiciousSamples,
			HorizontalVelocityIncidentSerial = recovered.HorizontalVelocityIncidentSerial,
			LastCorrectionAction = recovered.LastCorrectionAction,
			GameplayEligible = true,
			HardLocked = false,
			NetworkOwnershipMode = "AUTO",
			NetworkOwnershipReason = "CLEAR",
		}), 5).Data
		if replication.LastCorrectionCode ~= "HORIZONTAL_VELOCITY"
			or replication.LastCorrectionChannel ~= "HORIZONTAL"
			or replication.LastActionCode ~= "HORIZONTAL_VELOCITY"
			or replication.LastActionChannel ~= "HORIZONTAL"
			or replication.LastActionHard ~= false
		then
			error("Movement horizontal velocity telemetry did not replicate")
		end
	end, debug.traceback)

	if velocityConnection then
		velocityConnection:Disconnect()
	end
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root:SetNetworkOwnershipAuto()
	end)
	root.Anchored = wasAnchored
	if not stageOk then
		error(stageFailure, 0)
	end
end

local function runMovementHorizontalBudgetStage(
	service: any,
	gameState: Instance,
	targetPlayer: Player,
	gracePlayer: Player,
	isolatedPlayer: Player
)
	local baselines = waitUntil("movement horizontal budget baseline", 4, function()
		local target = service:GetSnapshot(targetPlayer)
		local grace = service:GetSnapshot(gracePlayer)
		local isolated = service:GetSnapshot(isolatedPlayer)
		return if target and grace and isolated
			and isolated.HasBaseline
			and isolated.SafeReady
			and isolated.GameplayEligible
			and not isolated.HardLocked
			and not isolated.InIncident
			and isolated.Consecutive == 0
			and isolated.Status ~= "GRACE"
			and isolated.NetworkOwnershipMode == "AUTO"
			and math.abs(
				isolated.HorizontalBudgetBalance
					- Config.MovementIntegrity.HorizontalBudgetCapacityStuds
			) <= 0.001
			and isolated.HorizontalBudgetDeficit == 0
		then { Target = target, Grace = grace, Isolated = isolated } else nil
	end)
	local character = isolatedPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") then
		error("Movement horizontal budget character missing")
	end

	local originCFrame = root.CFrame
	local credits = isolatedPlayer:GetAttribute("Credits")
	local kills = isolatedPlayer:GetAttribute("Kills")
	local deaths = isolatedPlayer:GetAttribute("Deaths")
	local ammo = isolatedPlayer:GetAttribute("Ammo")
	local health = humanoid.Health
	local effectiveWalkSpeed = tonumber(isolatedPlayer:GetAttribute("EffectiveWalkSpeed"))
	if not effectiveWalkSpeed then
		error("Movement horizontal budget effective walk speed missing")
	end
	local refillSpeed = effectiveWalkSpeed
			* Config.MovementIntegrity.HorizontalBudgetMultiplier
		+ Config.MovementIntegrity.HorizontalBudgetSlackStudsPerSecond
	local forcedSpeed = refillSpeed + 6
	local sampleDistance = forcedSpeed * Config.MovementIntegrity.SampleIntervalSeconds
	local displacementAllowance = effectiveWalkSpeed
			* Config.MovementIntegrity.HorizontalSpeedMultiplier
			* Config.MovementIntegrity.SampleIntervalSeconds
		+ Config.MovementIntegrity.DistanceSlackStuds
	if sampleDistance >= displacementAllowance then
		error("Movement horizontal budget fixture exceeds per-sample displacement allowance")
	end

	local actionRejectTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityActionRejectTotal")
	) or 0
	local actionHardRejectTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")
	) or 0
	local suspiciousTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegritySuspiciousSampleTotal")
	) or 0
	local budgetSuspiciousTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityHorizontalBudgetSuspiciousSampleTotal")
	) or 0
	local velocitySuspiciousTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal")
	) or 0
	local incidentTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityIncidentTotal")
	) or 0
	local budgetIncidentTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityHorizontalBudgetIncidentTotal")
	) or 0
	local correctionTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityCorrectionTotal")
	) or 0
	local escalatedCorrectionTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
	) or 0
	local ownershipClaimTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal")
	) or 0
	local ownershipReleaseTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal")
	) or 0
	local ownershipFailureTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")
	) or 0
	local wasAnchored = root.Anchored
	local motionConnection: RBXScriptConnection? = nil
	local fixtureElapsed = 0
	local direction = Vector3.new(-1, 0, 0)

	local stageOk, stageFailure = xpcall(function()
		root.Anchored = false
		local canSetOwnership, ownershipReason = root:CanSetNetworkOwnership()
		if not canSetOwnership then
			error(
				"Movement horizontal budget fixture cannot set network ownership: "
					.. tostring(ownershipReason)
			)
		end
		root:SetNetworkOwner(nil)
		if root:GetNetworkOwnershipAuto() ~= false or root:GetNetworkOwner() ~= nil then
			error("Movement horizontal budget fixture did not obtain server ownership")
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		motionConnection = RunService.Heartbeat:Connect(function(deltaTime)
			if not root.Parent or root.Anchored then
				return
			end
			fixtureElapsed += math.max(0, deltaTime)
			local segment = math.floor(
				fixtureElapsed / Config.MovementIntegrity.SampleIntervalSeconds
			)
			local phase = (
				fixtureElapsed % Config.MovementIntegrity.SampleIntervalSeconds
			) / Config.MovementIntegrity.SampleIntervalSeconds
			local alpha = if segment % 2 == 0 then phase else 1 - phase
			root.CFrame = originCFrame + direction * (sampleDistance * alpha)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)

		for expectedCount = 1, 2 do
			waitUntil(
				"movement horizontal budget observation " .. tostring(expectedCount),
				3,
				function()
					local snapshot = service:GetSnapshot(isolatedPlayer)
					return snapshot
						and snapshot.HorizontalBudgetSuspiciousSamples
							== baselines.Isolated.HorizontalBudgetSuspiciousSamples + expectedCount
						and snapshot.HorizontalBudgetIncidentSerial
							== baselines.Isolated.HorizontalBudgetIncidentSerial
						and snapshot.HorizontalVelocitySuspiciousSamples
							== baselines.Isolated.HorizontalVelocitySuspiciousSamples
						and snapshot.IncidentSerial == baselines.Isolated.IncidentSerial
						and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial
						and snapshot.Consecutive == expectedCount
						and snapshot.LastChannel == "HORIZONTAL"
						and snapshot.LastCode == "HORIZONTAL_BUDGET"
						and snapshot.HorizontalBudgetBalance == 0
						and snapshot.HorizontalBudgetDeficit
							> Config.MovementIntegrity.HorizontalBudgetEpsilonStuds
						and snapshot.ObservedHorizontalBudgetSpeed
							> snapshot.AllowedHorizontalBudgetSpeed
						and snapshot.ObservedHorizontalVelocity
							<= snapshot.AllowedHorizontalVelocity
						and snapshot.GameplayEligible == false
				end
			)
		end

		local correction = waitUntil("movement horizontal budget correction", 4, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			return if snapshot
				and snapshot.HorizontalBudgetSuspiciousSamples
					== baselines.Isolated.HorizontalBudgetSuspiciousSamples + 3
				and snapshot.HorizontalBudgetIncidentSerial
					== baselines.Isolated.HorizontalBudgetIncidentSerial + 1
				and snapshot.HorizontalVelocitySuspiciousSamples
					== baselines.Isolated.HorizontalVelocitySuspiciousSamples
				and snapshot.IncidentSerial == baselines.Isolated.IncidentSerial + 1
				and snapshot.IncidentCode == "HORIZONTAL_BUDGET"
				and snapshot.IncidentChannel == "HORIZONTAL"
				and snapshot.IncidentObservedSpeed > snapshot.IncidentAllowedSpeed
				and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial + 1
				and movementCorrectionWindowTransitionReady(
					Config.MovementIntegrity,
					baselines.Isolated,
					snapshot
				)
				and snapshot.HardCorrectionWindowCount
					== baselines.Isolated.HardCorrectionWindowCount
				and snapshot.LastCorrectionCode == "HORIZONTAL_BUDGET"
				and snapshot.LastCorrectionChannel == "HORIZONTAL"
				and snapshot.HardLocked == false
				and snapshot.BurstLocked == false
			then snapshot else nil
		end)
		if motionConnection then
			motionConnection:Disconnect()
			motionConnection = nil
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero

		local targetAfter = service:GetSnapshot(targetPlayer)
		local graceAfter = service:GetSnapshot(gracePlayer)
		if (root.Position - originCFrame.Position).Magnitude > sampleDistance + 3
			or not targetAfter
			or not graceAfter
			or targetAfter.IncidentSerial ~= baselines.Target.IncidentSerial
			or graceAfter.IncidentSerial ~= baselines.Grace.IncidentSerial
			or targetAfter.CorrectionSerial ~= baselines.Target.CorrectionSerial
			or graceAfter.CorrectionSerial ~= baselines.Grace.CorrectionSerial
			or targetAfter.HorizontalBudgetSuspiciousSamples
				~= baselines.Target.HorizontalBudgetSuspiciousSamples
			or graceAfter.HorizontalBudgetSuspiciousSamples
				~= baselines.Grace.HorizontalBudgetSuspiciousSamples
			or (tonumber(gameState:GetAttribute("MovementIntegritySuspiciousSampleTotal")) or 0)
				~= suspiciousTotalBefore + 3
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityHorizontalBudgetSuspiciousSampleTotal")
			) or 0) ~= budgetSuspiciousTotalBefore + 3
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal")
			) or 0) ~= velocitySuspiciousTotalBefore
			or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= incidentTotalBefore + 1
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityHorizontalBudgetIncidentTotal")
			) or 0) ~= budgetIncidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= correctionTotalBefore + 1
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
			) or 0) ~= escalatedCorrectionTotalBefore
				+ if correction.LastCorrectionAction == "ESCALATED_CORRECT" then 1 else 0
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal")) or 0)
				~= ownershipClaimTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")) or 0)
				~= ownershipFailureTotalBefore
			or (tonumber(gameState:GetAttribute("MovementIntegrityActionRejectTotal")) or 0)
				~= actionRejectTotalBefore
			or (tonumber(gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")) or 0)
				~= actionHardRejectTotalBefore
			or isolatedPlayer:GetAttribute("Credits") ~= credits
			or isolatedPlayer:GetAttribute("Kills") ~= kills
			or isolatedPlayer:GetAttribute("Deaths") ~= deaths
			or isolatedPlayer:GetAttribute("Ammo") ~= ammo
			or humanoid.Health ~= health
			or correction.PenaltyMode ~= "NONE"
		then
			error("Movement horizontal budget correction or isolation mismatch")
		end

		local recovered = waitUntil("movement horizontal budget recovery", 4, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			local ownershipRead, automaticOwnership = pcall(function()
				return root:GetNetworkOwnershipAuto()
			end)
			return if snapshot
				and snapshot.HasBaseline
				and snapshot.SafeReady
				and snapshot.GameplayEligible
				and not snapshot.HardLocked
				and not snapshot.BurstLocked
				and not snapshot.InIncident
				and snapshot.Consecutive == 0
				and snapshot.HorizontalBudgetIncidentSerial
					== baselines.Isolated.HorizontalBudgetIncidentSerial + 1
				and math.abs(
					snapshot.HorizontalBudgetBalance
						- Config.MovementIntegrity.HorizontalBudgetCapacityStuds
				) <= 0.001
				and snapshot.HorizontalBudgetDeficit == 0
				and snapshot.CorrectionSerial == baselines.Isolated.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount == correction.CorrectionWindowCount
				and snapshot.CorrectionWindowStartedAt
					== correction.CorrectionWindowStartedAt
				and snapshot.LastCorrectionAction == correction.LastCorrectionAction
				and snapshot.NetworkOwnershipMode == "AUTO"
				and snapshot.NetworkOwnershipReason == "CLEAR"
				and ownershipRead
				and automaticOwnership == true
			then snapshot else nil
		end)
		if (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal")) or 0)
				~= ownershipReleaseTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")) or 0)
				~= ownershipFailureTotalBefore
		then
			error("Movement horizontal budget ownership recovery mismatch")
		end

		local replication = waitForCommand(sendCommand(isolatedPlayer, "ReadMovementIntegrity", {
			CorrectionSerial = recovered.CorrectionSerial,
			CorrectionWindowCount = recovered.CorrectionWindowCount,
			CorrectionWindowStartedAt = recovered.CorrectionWindowStartedAt,
			HorizontalBudgetSuspiciousSamples = recovered.HorizontalBudgetSuspiciousSamples,
			HorizontalBudgetIncidentSerial = recovered.HorizontalBudgetIncidentSerial,
			HorizontalBudgetBalance = Config.MovementIntegrity.HorizontalBudgetCapacityStuds,
			HorizontalBudgetDeficit = 0,
			LastCorrectionAction = recovered.LastCorrectionAction,
			GameplayEligible = true,
			HardLocked = false,
			NetworkOwnershipMode = "AUTO",
			NetworkOwnershipReason = "CLEAR",
		}), 5).Data
		if replication.LastCorrectionCode ~= "HORIZONTAL_BUDGET"
			or replication.LastCorrectionChannel ~= "HORIZONTAL"
		then
			error("Movement horizontal budget telemetry did not replicate")
		end
	end, debug.traceback)

	if motionConnection then
		motionConnection:Disconnect()
	end
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root:SetNetworkOwnershipAuto()
	end)
	root.Anchored = wasAnchored
	if not stageOk then
		error(stageFailure, 0)
	end
end

local function runMovementDownwardCorrectionStage(
	service: any,
	gameState: Instance,
	observerAPlayer: Player,
	observerBPlayer: Player,
	subjectPlayer: Player
)
	local baselines = waitUntil("movement hard downward baseline", 4, function()
		local observerA = service:GetSnapshot(observerAPlayer)
		local observerB = service:GetSnapshot(observerBPlayer)
		local subject = service:GetSnapshot(subjectPlayer)
		return if observerA and observerB and subject
			and subject.HasBaseline
			and subject.SafeReady
			and subject.GameplayEligible
			and not subject.HardLocked
			and not subject.BurstLocked
			and not subject.InIncident
			and subject.Consecutive == 0
			and subject.Status ~= "GRACE"
		then { ObserverA = observerA, ObserverB = observerB, Subject = subject } else nil
	end)
	local character = subjectPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") then
		error("Movement hard downward character missing")
	end

	local originPivot = character:GetPivot()
	local originPosition = root.Position
	local credits = subjectPlayer:GetAttribute("Credits")
	local kills = subjectPlayer:GetAttribute("Kills")
	local deaths = subjectPlayer:GetAttribute("Deaths")
	local ammo = subjectPlayer:GetAttribute("Ammo")
	local health = humanoid.Health
	local incidentTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityIncidentTotal")
	) or 0
	local correctionTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityCorrectionTotal")
	) or 0
	local suspiciousTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegritySuspiciousSampleTotal")
	) or 0
	local verticalSuspiciousTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityVerticalSuspiciousSampleTotal")
	) or 0
	local verticalIncidentTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityVerticalIncidentTotal")
	) or 0
	local actionRejectTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityActionRejectTotal")
	) or 0
	local actionHardRejectTotalBefore = tonumber(
		gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")
	) or 0
	local wasAnchored = root.Anchored
	local stabilizationConnection: RBXScriptConnection? = nil

	local stageOk, stageFailure = xpcall(function()
		root.Anchored = false
		local canSetOwnership, ownershipReason = root:CanSetNetworkOwnership()
		if not canSetOwnership then
			error(
				"Movement hard-downward fixture cannot set network ownership: "
					.. tostring(ownershipReason)
			)
		end
		root:SetNetworkOwner(nil)
		stabilizationConnection = RunService.Heartbeat:Connect(function()
			if root.Parent then
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end
		end)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		character:PivotTo(originPivot + Vector3.new(0, -80, 0))
		local correction = waitUntil("movement hard downward correction", 4, function()
			local snapshot = service:GetSnapshot(subjectPlayer)
			return if snapshot
				and snapshot.IncidentSerial == baselines.Subject.IncidentSerial + 1
				and snapshot.IncidentCode == "HARD_DOWNWARD_TELEPORT"
				and snapshot.IncidentChannel == "VERTICAL"
				and snapshot.CorrectionSerial == baselines.Subject.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount
					== baselines.Subject.CorrectionWindowCount + 1
				and snapshot.HardCorrectionWindowCount
					== baselines.Subject.HardCorrectionWindowCount + 1
				and snapshot.LastCorrectionAction == "CORRECT"
				and snapshot.LastCorrectionCode == "HARD_DOWNWARD_TELEPORT"
				and snapshot.LastCorrectionChannel == "VERTICAL"
				and snapshot.PenaltyMode == "NONE"
				and not snapshot.HardLocked
				and not snapshot.BurstLocked
			then snapshot else nil
		end)
		task.wait(Config.MovementIntegrity.SampleIntervalSeconds + 0.1)
		local observerAAfter = service:GetSnapshot(observerAPlayer)
		local observerBAfter = service:GetSnapshot(observerBPlayer)
		if (root.Position - originPosition).Magnitude > 3
			or math.abs(correction.IncidentObservedSpeed) <= correction.IncidentAllowedSpeed
			or not observerAAfter
			or not observerBAfter
			or observerAAfter.IncidentSerial ~= baselines.ObserverA.IncidentSerial
			or observerAAfter.CorrectionSerial ~= baselines.ObserverA.CorrectionSerial
			or observerAAfter.SuspiciousSamples ~= baselines.ObserverA.SuspiciousSamples
			or observerBAfter.IncidentSerial ~= baselines.ObserverB.IncidentSerial
			or observerBAfter.CorrectionSerial ~= baselines.ObserverB.CorrectionSerial
			or observerBAfter.SuspiciousSamples ~= baselines.ObserverB.SuspiciousSamples
			or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= incidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= correctionTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegritySuspiciousSampleTotal")) or 0)
				~= suspiciousTotalBefore + 1
			or (tonumber(
				gameState:GetAttribute("MovementIntegrityVerticalSuspiciousSampleTotal")
			) or 0) ~= verticalSuspiciousTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityVerticalIncidentTotal")) or 0)
				~= verticalIncidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityActionRejectTotal")) or 0)
				~= actionRejectTotalBefore
			or (tonumber(gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")) or 0)
				~= actionHardRejectTotalBefore
			or subjectPlayer:GetAttribute("Credits") ~= credits
			or subjectPlayer:GetAttribute("Kills") ~= kills
			or subjectPlayer:GetAttribute("Deaths") ~= deaths
			or subjectPlayer:GetAttribute("Ammo") ~= ammo
			or humanoid.Health ~= health
		then
			error("Hard downward movement correction or player isolation mismatch")
		end

		local recovered = waitUntil("movement hard downward recovery", 4, function()
			local snapshot = service:GetSnapshot(subjectPlayer)
			return if snapshot
				and snapshot.HasBaseline
				and snapshot.SafeReady
				and snapshot.GameplayEligible
				and not snapshot.HardLocked
				and not snapshot.BurstLocked
				and not snapshot.InIncident
				and snapshot.Consecutive == 0
				and snapshot.IncidentSerial == baselines.Subject.IncidentSerial + 1
				and snapshot.CorrectionSerial == baselines.Subject.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount
					== baselines.Subject.CorrectionWindowCount + 1
				and snapshot.HardCorrectionWindowCount
					== baselines.Subject.HardCorrectionWindowCount + 1
			then snapshot else nil
		end)
		local replication = waitForCommand(sendCommand(subjectPlayer, "ReadMovementIntegrity", {
			CorrectionSerial = recovered.CorrectionSerial,
			CorrectionWindowCount = recovered.CorrectionWindowCount,
			HardCorrectionWindowCount = recovered.HardCorrectionWindowCount,
			LastCorrectionAction = "CORRECT",
			GameplayEligible = true,
			HardLocked = false,
		}), 5).Data
		if replication.LastCorrectionCode ~= "HARD_DOWNWARD_TELEPORT"
			or replication.LastCorrectionChannel ~= "VERTICAL"
		then
			error("Hard downward correction telemetry did not replicate")
		end
	end, debug.traceback)

	if stabilizationConnection then
		stabilizationConnection:Disconnect()
	end
	if not stageOk then
		pcall(function()
			character:PivotTo(originPivot)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
	end
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root:SetNetworkOwnershipAuto()
	end)
	root.Anchored = wasAnchored
	if not stageOk then
		error(stageFailure, 0)
	end
end

local function verifyWorldWeaponVisualStage(testFolder, playersByTeam, stageAll)
	testFolder:SetAttribute("Stage", "WORLD_WEAPON_VISUALS")
	stageAll()
	for teamId = 1, 3 do
		local viewer = playersByTeam[teamId]
		local target = playersByTeam[(teamId % 3) + 1]
		local loadout = Config.LoadoutById[target:GetAttribute("ActiveLoadoutId")]
		if not loadout or target:GetAttribute("Downed") == true then
			error("World weapon final-stage target state invalid")
		end
		inspectLocalWorldWeaponAbsent(viewer)
		inspectWorldWeapon(viewer, target, loadout, true)
	end
	print("[TRI-FRONT][MULTI][STAGE_PASS] world_weapon_visuals")
end

local function findVehicle(runtime, vehicleType, teamId)
	for _, descendant in runtime:GetDescendants() do
		if descendant:IsA("Model")
			and descendant:GetAttribute("VehicleType") == vehicleType
			and descendant:GetAttribute("TeamId") == teamId
		then
			return descendant
		end
	end
	return nil
end

local function buildInfantryVehicleTtkSnapshot()
	local function resolve(loadout, maxHealth)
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
		Ready = assaultTankShots == 93 and math.abs(assaultTankTime - 16.42) < 0.000001
			and assaultJetShots == 60 and math.abs(assaultJetTime - 8.59) < 0.000001
			and supportTankShots == 124 and math.abs(supportTankTime - 17.87) < 0.000001
			and supportJetShots == 80 and math.abs(supportJetTime - 10.51) < 0.000001
			and marksmanTankShots == 50 and math.abs(marksmanTankTime - 40.6) < 0.000001
			and marksmanJetShots == 32 and math.abs(marksmanJetTime - 27) < 0.000001,
		AssaultTankTime = assaultTankTime,
		AssaultJetTime = assaultJetTime,
		SupportTankTime = supportTankTime,
		SupportJetTime = supportJetTime,
		MarksmanTankTime = marksmanTankTime,
		MarksmanJetTime = marksmanJetTime,
	}
end

local function verifyInfantryVehicleTtkContract()
	local snapshot = buildInfantryVehicleTtkSnapshot()
	if snapshot.Ready ~= true then
		error("Infantry vehicle TTK source contract mismatch")
	end
	testFolder:SetAttribute("InfantryVehicleTtkReady", true)
	testFolder:SetAttribute("AssaultTankTtkSeconds", snapshot.AssaultTankTime)
	testFolder:SetAttribute("AssaultJetTtkSeconds", snapshot.AssaultJetTime)
	testFolder:SetAttribute("SupportTankTtkSeconds", snapshot.SupportTankTime)
	testFolder:SetAttribute("SupportJetTtkSeconds", snapshot.SupportJetTime)
	testFolder:SetAttribute("MarksmanTankTtkSeconds", snapshot.MarksmanTankTime)
	testFolder:SetAttribute("MarksmanJetTtkSeconds", snapshot.MarksmanJetTime)
end

local function runInfantryVehicleDamageStage(
	runtime,
	playersByTeam,
	stageAll,
	economySnapshot,
	expectEconomyDelta
)
	testFolder:SetAttribute("Stage", "INFANTRY_VEHICLE_DAMAGE")
	local vehicleService = VehicleServiceModule.GetStudioTestInstance()
	local shooter = playersByTeam[2]
	local loadout = Config.LoadoutById.ASSAULT
	local targetVehicle = findVehicle(runtime, "Tank", 3)
	if not vehicleService or not loadout or not targetVehicle or not targetVehicle.PrimaryPart then
		error("Infantry vehicle-damage stage setup missing")
	end
	local targetVehicleId = targetVehicle:GetAttribute("VehicleId")
	local targetOriginalHealth = targetVehicle:GetAttribute("Health")
	if typeof(targetVehicleId) ~= "string" or typeof(targetOriginalHealth) ~= "number" then
		error("Infantry vehicle-damage target metadata missing")
	end
	local targetOriginalCFrame = targetVehicle:GetPivot()
	local targetCFrame = CFrame.lookAt(Vector3.new(0, 306, -62), Vector3.new(0, 306, -42))
	if not vehicleService:SetStudioTestVehicleState(
		targetVehicleId,
		targetCFrame,
		Config.Vehicles.Tank.MaxHealth
	) then
		error("Infantry vehicle-damage target could not be staged")
	end
	stageAll()
	positionPlayer(shooter, Vector3.new(0, 305, -18), targetVehicle.PrimaryPart.Position, true)
	local shooterCharacter = getCharacter(shooter)
	local shooterHead = shooterCharacter:FindFirstChild("Head")
	if not shooterHead or not shooterHead:IsA("BasePart") then
		error("Infantry vehicle-damage shooter head missing")
	end
	waitUntil("infantry vehicle-damage loadout", 5, function()
		return shooter:GetAttribute("ActiveLoadoutId") == loadout.Id
			and (tonumber(shooter:GetAttribute("Ammo")) or 0) > 0
	end)
	task.wait(loadout.Weapon.FireInterval + 0.12)
	local healthBefore = targetVehicle:GetAttribute("Health")
	local ammoBefore = tonumber(shooter:GetAttribute("Ammo")) or 0
	local economyBefore = economySnapshot(shooter)
	local expectedDamage = loadout.Weapon.Damage * loadout.Weapon.VehicleDamageMultiplier
	local report = waitForCommand(sendCommand(shooter, "FireRifleBurst", {
		Direction = (targetVehicle.PrimaryPart.Position - shooterHead.Position).Unit,
		WeaponType = loadout.Id,
		Shots = 1,
		ObserveSeconds = 0.35,
	}), 5).Data
	local healthAfter = targetVehicle:GetAttribute("Health")
	local falloff = report.DamageFalloff
	if typeof(healthBefore) ~= "number"
		or typeof(healthAfter) ~= "number"
		or math.abs((healthBefore - healthAfter) - expectedDamage) > 0.01
		or shooter:GetAttribute("Ammo") ~= ammoBefore - 1
		or report.ShotFXCount ~= 1
		or report.HitConfirmCount ~= 1
		or report.Killed == true
		or not falloff
		or falloff.LoadoutId ~= loadout.Id
		or falloff.TargetKind ~= "VEHICLE"
		or falloff.Multiplier ~= 1
		or math.abs((falloff.ResolvedDamage or 0) - expectedDamage) > 0.01
	then
		error("Infantry vehicle-damage production hit mismatch")
	end
	expectEconomyDelta(shooter, economyBefore, {}, 0, 0, "empty vehicle rifle damage")
	if not vehicleService:SetStudioTestVehicleState(
		targetVehicleId,
		targetOriginalCFrame,
		targetOriginalHealth
	) then
		error("Infantry vehicle-damage target could not be restored")
	end
	stageAll()
	print("[TRI-FRONT][MULTI][STAGE_PASS] infantry_vehicle_ttk")
end

local function createBlastSampleOccluders(parent, prefix, blastOrigin, targetPosition, verticalRadius, blockedSamples)
	local occluders = {}
	for index, sampleMultiplier in blockedSamples do
		local sampleTarget = targetPosition + Vector3.new(0, verticalRadius * sampleMultiplier, 0)
		local center = blastOrigin:Lerp(sampleTarget, 0.7)
		local occluder = Instance.new("Part")
		occluder.Name = prefix .. tostring(index)
		occluder.Size = Vector3.new(8, 0.45, 0.35)
		occluder.CFrame = CFrame.lookAt(center, sampleTarget)
		occluder.Anchored = true
		occluder.CanCollide = false
		occluder.CanTouch = false
		occluder.CanQuery = true
		occluder.CastShadow = false
		occluder.Transparency = 1
		occluder.Parent = parent
		table.insert(occluders, occluder)
	end
	return occluders
end

local function destroyInstances(instances)
	for _, instance in instances do
		instance:Destroy()
	end
end

local function createVehicleVisualLodFixture()
	local oldFixture = Workspace:FindFirstChild("TriFrontVehicleLodFixture")
	if oldFixture then
		oldFixture:Destroy()
	end
	local fixture = Instance.new("Model")
	fixture.Name = "TriFrontVehicleLodFixture"
	fixture:SetAttribute(Config.VehicleVisualLod.VehicleIdAttribute, "STUDIO-LOD-FIXTURE")
	fixture:SetAttribute(Config.VehicleVisualLod.VehicleTypeAttribute, "Tank")
	fixture:SetAttribute(Config.VehicleVisualLod.DriverUserIdAttribute, 0)
	local root = nil
	for index, tier in Config.VehicleVisualLod.TierOrder do
		local part = Instance.new("Part")
		part.Name = if tier == "CORE"
			then "Core"
			else if tier == "SECONDARY" then "Secondary" else "Detail"
		part.Size = Vector3.new(2, 2, 2)
		part.CFrame = CFrame.new(index * 3 - 6, 605, 0)
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part:SetAttribute(Config.VehicleVisualLod.VersionAttribute, Config.VehicleVisualLod.Version)
		part:SetAttribute(Config.VehicleVisualLod.TierAttribute, tier)
		part:SetAttribute(Config.VehicleVisualLod.RoleAttribute, "StudioFixture" .. tier)
		part.Parent = fixture
		if tier == "CORE" then
			root = part
		end
	end
	fixture.PrimaryPart = root
	fixture.Parent = Workspace
	return fixture
end

local function readDamageFeedbackSnapshot(player)
	return waitForCommand(sendCommand(player, "ReadDamageFeedback", {
		Ready = true,
		Bound = true,
	}), 5).Data
end

local function beginDamageFeedbackCapture(target, attacker, sourceId)
	local before = readDamageFeedbackSnapshot(target)
	local serialBefore = tonumber(before.EventSerial)
	local directionSerialBefore = tonumber(before.DirectionSignalSerial)
	local directionAcceptedBefore = tonumber(before.DirectionSignalAcceptedCount)
	local directionAppliedBefore = tonumber(before.DirectionSignalAppliedCount)
	local directionRejectedBefore = tonumber(before.DirectionSignalRejectedCount)
	local directionExpiredBefore = tonumber(before.DirectionSignalExpiredCount)
	local attackerCharacter = attacker.Character
	local attackerHead = attackerCharacter and attackerCharacter:FindFirstChild("Head")
	local expectedAttackerUserId = math.max(1, math.abs(attacker.UserId))
	if not serialBefore
		or not directionSerialBefore
		or not directionAcceptedBefore
		or not directionAppliedBefore
		or not directionRejectedBefore
		or not directionExpiredBefore
		or not attackerHead
		or not attackerHead:IsA("BasePart")
	then
		error("Directional damage feedback baseline missing before combat")
	end
	return {
		Before = before,
		SerialBefore = serialBefore,
		DirectionSerialBefore = directionSerialBefore,
		DirectionAcceptedBefore = directionAcceptedBefore,
		DirectionAppliedBefore = directionAppliedBefore,
		DirectionRejectedBefore = directionRejectedBefore,
		DirectionExpiredBefore = directionExpiredBefore,
		ExpectedAttackerUserId = expectedAttackerUserId,
		ExpectedSourceId = sourceId,
		ExpectedSourcePosition = attackerHead.Position,
		CommandId = sendCommand(target, "ReadDamageFeedback", {
			MinimumEventSerial = serialBefore + 1,
			MinimumDirectionSignalSerial = directionSerialBefore + 1,
			MinimumDirectionAppliedCount = directionAppliedBefore + 1,
			Active = true,
			Context = "FLASH",
			DirectionActive = true,
			LastDirectionalSourceId = sourceId,
			LastDirectionalAttackerUserId = expectedAttackerUserId,
			MinimumEdgeIntensity = 0.01,
			MinimumRenderedOpacitySpread = 0.01,
		}),
	}
end

local function verifyDamageFeedbackIsolation(player, before)
	local after = readDamageFeedbackSnapshot(player)
	if after.EventSerial ~= before.EventSerial
		or after.LastDamageAmount ~= before.LastDamageAmount
		or after.LastDamageFraction ~= before.LastDamageFraction
		or after.PeakFlashIntensity ~= before.PeakFlashIntensity
		or after.DirectionSignalSerial ~= before.DirectionSignalSerial
		or after.DirectionSignalAcceptedCount ~= before.DirectionSignalAcceptedCount
		or after.DirectionSignalAppliedCount ~= before.DirectionSignalAppliedCount
		or after.DirectionSignalRejectedCount ~= before.DirectionSignalRejectedCount
		or after.DirectionSignalExpiredCount ~= before.DirectionSignalExpiredCount
		or after.LastDirectionalSourceId ~= before.LastDirectionalSourceId
		or after.LastDirectionalAttackerUserId
			~= before.LastDirectionalAttackerUserId
		or after.LastDirectionalDamage ~= before.LastDirectionalDamage
	then
		error("Infantry damage feedback leaked between clients")
	end
end

local function verifyDamageFeedbackCapture(capture, healthBefore, targetHumanoid)
	local after = waitForCommand(capture.CommandId, 5).Data
	local expected = Config.InfantryDamageFeedback.ResolveDamageEvent(
		healthBefore,
		targetHumanoid.Health,
		targetHumanoid.MaxHealth
	)
	local renderedByEdge = {
		TOP = after.TopRenderedOpacity,
		BOTTOM = after.BottomRenderedOpacity,
		LEFT = after.LeftRenderedOpacity,
		RIGHT = after.RightRenderedOpacity,
	}
	local dominantRenderedOpacity = renderedByEdge[after.DominantEdge]
	if not expected.Valid
		or not expected.Damaged
		or after.SpecVersion ~= Config.InfantryDamageFeedback.Version
		or after.Mode ~= Config.InfantryDamageFeedback.Mode
		or after.EventSerial ~= capture.SerialBefore + 1
		or after.DirectionReady ~= true
		or after.DirectionSignalVersion
			~= Config.InfantryDamageFeedback.DirectionSignalVersion
		or after.DirectionSignalMode
			~= Config.InfantryDamageFeedback.DirectionSignalMode
		or after.DirectionSignalSerial ~= capture.DirectionSerialBefore + 1
		or after.DirectionSignalAcceptedCount
			~= capture.DirectionAcceptedBefore + 1
		or after.DirectionSignalAppliedCount
			~= capture.DirectionAppliedBefore + 1
		or after.DirectionSignalRejectedCount
			~= capture.DirectionRejectedBefore
		or after.DirectionSignalExpiredCount
			~= capture.DirectionExpiredBefore
		or after.DirectionEventSerial ~= after.EventSerial
		or after.DirectionActive ~= true
		or after.DirectionCode == "ALL"
		or after.DominantEdge == "ALL"
		or after.LastDirectionalSourceId ~= capture.ExpectedSourceId
		or after.LastDirectionalAttackerUserId
			~= capture.ExpectedAttackerUserId
		or typeof(after.LastDirectionalDamage) ~= "number"
		or math.abs(after.LastDirectionalDamage - expected.Damage) > 0.001
		or typeof(after.LastDirectionalSourcePosition) ~= "Vector3"
		or (after.LastDirectionalSourcePosition - capture.ExpectedSourcePosition).Magnitude > 3
		or typeof(after.LastDamageAmount) ~= "number"
		or math.abs(after.LastDamageAmount - expected.Damage) > 0.001
		or typeof(after.LastDamageFraction) ~= "number"
		or math.abs(after.LastDamageFraction - expected.DamageFraction) > 0.001
		or typeof(after.PeakFlashIntensity) ~= "number"
		or math.abs(after.PeakFlashIntensity - expected.FlashIntensity) > 0.001
		or typeof(after.EdgeIntensity) ~= "number"
		or after.EdgeIntensity <= 0
		or typeof(after.RenderedMaximumOpacity) ~= "number"
		or after.RenderedMaximumOpacity <= 0
		or typeof(after.RenderedOpacitySpread) ~= "number"
		or after.RenderedOpacitySpread <= 0.01
		or typeof(after.TopEdgeIntensity) ~= "number"
		or typeof(after.BottomEdgeIntensity) ~= "number"
		or typeof(after.LeftEdgeIntensity) ~= "number"
		or typeof(after.RightEdgeIntensity) ~= "number"
		or typeof(after.TopRenderedOpacity) ~= "number"
		or typeof(after.BottomRenderedOpacity) ~= "number"
		or typeof(after.LeftRenderedOpacity) ~= "number"
		or typeof(after.RightRenderedOpacity) ~= "number"
		or typeof(dominantRenderedOpacity) ~= "number"
		or math.abs(dominantRenderedOpacity - after.RenderedMaximumOpacity) > 0.005
		or after.LayerVisible ~= true
		or after.LiveLayerVisible ~= true
		or after.RenderedEdgeFrameCount
			~= Config.InfantryDamageFeedback.EdgeFrameCount
		or after.GradientCount
			~= Config.InfantryDamageFeedback.EdgeFrameCount
		or typeof(after.TopEdgeScale) ~= "number"
		or typeof(after.BottomEdgeScale) ~= "number"
		or typeof(after.LeftEdgeScale) ~= "number"
		or typeof(after.RightEdgeScale) ~= "number"
		or math.abs(math.max(
			after.TopEdgeScale,
			after.BottomEdgeScale,
			after.LeftEdgeScale,
			after.RightEdgeScale
		) - 1) > 0.001
		or math.min(
			after.TopEdgeScale,
			after.BottomEdgeScale,
			after.LeftEdgeScale,
			after.RightEdgeScale
		) < Config.InfantryDamageFeedback.DirectionLeakScale
	then
		error("Replicated directional infantry damage feedback mismatch "
			.. HttpService:JSONEncode({
				event = { after.EventSerial, capture.SerialBefore + 1 },
				directionSerial = { after.DirectionSignalSerial, capture.DirectionSerialBefore + 1 },
				accepted = { after.DirectionSignalAcceptedCount, capture.DirectionAcceptedBefore + 1 },
				applied = { after.DirectionSignalAppliedCount, capture.DirectionAppliedBefore + 1 },
				rejected = { after.DirectionSignalRejectedCount, capture.DirectionRejectedBefore },
				expired = { after.DirectionSignalExpiredCount, capture.DirectionExpiredBefore },
				directionEvent = { after.DirectionEventSerial, after.EventSerial },
				direction = { after.DirectionActive, after.DirectionCode, after.DominantEdge },
				source = { after.LastDirectionalSourceId, capture.ExpectedSourceId },
				attacker = { after.LastDirectionalAttackerUserId, capture.ExpectedAttackerUserId },
				damage = { after.LastDirectionalDamage, after.LastDamageAmount, expected.Damage },
				fraction = { after.LastDamageFraction, expected.DamageFraction },
				flash = { after.PeakFlashIntensity, expected.FlashIntensity, after.EdgeIntensity },
				opacity = {
					after.RenderedMaximumOpacity,
					after.RenderedOpacitySpread,
					after.TopRenderedOpacity,
					after.BottomRenderedOpacity,
					after.LeftRenderedOpacity,
					after.RightRenderedOpacity,
				},
				edgeIntensity = {
					after.TopEdgeIntensity,
					after.BottomEdgeIntensity,
					after.LeftEdgeIntensity,
					after.RightEdgeIntensity,
				},
				edgeScale = {
					after.TopEdgeScale,
					after.BottomEdgeScale,
					after.LeftEdgeScale,
					after.RightEdgeScale,
				},
				visible = { after.LayerVisible, after.LiveLayerVisible },
				rendered = { after.RenderedEdgeFrameCount, after.GradientCount },
				sourceDistance = if typeof(after.LastDirectionalSourcePosition) == "Vector3"
					then (after.LastDirectionalSourcePosition - capture.ExpectedSourcePosition).Magnitude
					else -1,
			}))
	end
end

local function finish(status, summary, failures)
	if finished then
		return
	end
	finished = true
	testFolder:SetAttribute("PauseBaseCapture", false)
	testFolder:SetAttribute("HoldVictoryReset", false)
	testFolder:SetAttribute("PauseSalary", false)
	testFolder:SetAttribute("PauseReserveStipend", false)
	testFolder:SetAttribute("Status", status)
	testFolder:SetAttribute("Summary", summary)
	testFolder:SetAttribute("Failures", failures)
	if status == "PASS" then
		print("[TRI-FRONT][MULTI][PASS] " .. summary)
	else
		warn("[TRI-FRONT][MULTI][FAIL] " .. failures)
	end
	StudioTestService:EndTest({
		Status = status,
		Summary = summary,
		Failures = failures,
		Nonce = nonce,
	})
end

local function runTest()
	testFolder:SetAttribute("Stage", "CLIENT_BOOT")
	local runtime = waitUntil("TriFront runtime", 20, function()
		return Workspace:FindFirstChild("TriFrontRuntime")
	end)
	local gameState = waitUntil("GameState", 20, function()
		return ReplicatedStorage:FindFirstChild("GameState")
	end)
	local minimumBaseDistance = math.huge
	for firstIndex = 1, #Config.Bases - 1 do
		for secondIndex = firstIndex + 1, #Config.Bases do
			minimumBaseDistance = math.min(
				minimumBaseDistance,
				(Config.Bases[firstIndex].Position - Config.Bases[secondIndex].Position).Magnitude
			)
		end
	end
	verifyInfantryVehicleTtkContract()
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
	if Config.ReleaseBalance ~= ReleaseBalanceSpec
		or releaseEvaluation.Mode ~= "SOURCE_CONTRACT_ONLY"
		or releaseEvaluation.Code ~= "SOURCE_PASS_REVIEW_REQUIRED"
		or releaseEvaluation.HardLimitsPassed ~= true
		or releaseEvaluation.ProductionReady ~= false
		or releaseEvaluation.DefenderCount ~= 6
		or releaseEvaluation.InfantryMatchupCount ~= 18
		or releaseEvaluation.VehicleMatchupCount ~= 4
		or #releaseEvaluation.FindingCodes ~= 9
		or releaseEvaluation.MinimumReinforcedHealth ~= 120
		or Config.EconomyProgression.Version ~= 1
		or releaseEvaluation.EconomyProgressionRowCount ~= 8
		or releaseEvaluation.EconomyFirstUpgradeActiveSeconds ~= 360
		or releaseEvaluation.EconomyMaximumPaidActiveSeconds ~= 1440
		or releaseEvaluation.EconomyMaximumEliminations ~= 6
		or releaseEvaluation.EconomyReserveRoundCredits ~= 6
		or Config.LoadoutById.ASSAULT.Weapon.VehicleDamageMultiplier ~= 0.25
		or Config.LoadoutById.SUPPORT.Weapon.Damage ~= 22
		or Config.LoadoutById.SUPPORT.Weapon.HeadshotMultiplier ~= 1.5
		or Config.LoadoutById.SUPPORT.Weapon.FireInterval ~= 0.09
		or Config.LoadoutById.SUPPORT.Weapon.VehicleDamageMultiplier ~= 0.24
		or Config.LoadoutById.MARKSMAN.Weapon.VehicleDamageMultiplier ~= 0.28
		or Config.LoadoutById.MARKSMAN.Weapon.Damage ~= 47
		or Config.LoadoutById.MARKSMAN.Weapon.HeadshotMultiplier ~= 1.6
		or Config.LoadoutById.MARKSMAN.Weapon.FireInterval ~= 0.6
		or Config.Vehicles.Tank.Damage ~= 115
		or releaseEvaluation.MinimumReinforcedHealth - Config.Vehicles.Tank.Damage ~= 5
		or Config.Economy.Events.ELIMINATION.Credits ~= 10
		or Config.Economy.Events.TANK_DESTROY.Credits ~= 10
		or Config.Shop.Items.VEHICLE_TANK_LICENSE.Cost ~= 40
		or Config.Economy.Events.ELIMINATION.Credits + Config.Economy.Events.TANK_DESTROY.Credits
			~= Config.Shop.Items.VEHICLE_TANK_LICENSE.Cost * 0.5
		or Config.Economy.Events.BASE_CAPTURE.Credits ~= 25
		or Config.Economy.Events.ROUND_WIN.Credits ~= 10
		or Config.Shop.Items.WEAPON_MG60.Cost ~= 35
		or Config.Economy.Events.BASE_CAPTURE.Credits + Config.Economy.Events.ROUND_WIN.Credits
			~= Config.Shop.Items.WEAPON_MG60.Cost
		or not productionEnvironmentContractReady()
	then
		error("Release source contract baseline mismatch")
	end
	testFolder:SetAttribute("ReleaseContractMode", "SOURCE_ONLY")
	testFolder:SetAttribute("ReleaseHardLimitsPassed", true)
	testFolder:SetAttribute("ReleaseProductionReady", false)
	testFolder:SetAttribute("ReleaseFindingCount", #releaseEvaluation.FindingCodes)
	testFolder:SetAttribute("ProductionEnvironmentVersion", Config.ProductionEnvironment.Version)
	testFolder:SetAttribute("ProductionEnvironmentConfigured", Config.ProductionEnvironment.ExpectedUniverseId ~= 0)
	testFolder:SetAttribute("ProductionEnvironmentReady", productionEnvironmentContractReady())
	testFolder:SetAttribute("ProductionEnvironmentCode", Config.ProductionEnvironment.Resolve(
		game.GameId,
		game.PlaceId,
		Config.ProductionEnvironment.ExpectedUniverseId,
		Config.ProductionEnvironment.AllowedPlaceIds
	).Code)
	testFolder:SetAttribute("EconomyProgressionReady", true)
	testFolder:SetAttribute("EconomyProgressionRowCount", releaseEvaluation.EconomyProgressionRowCount)
	testFolder:SetAttribute("EconomyFirstUpgradeActiveSeconds", releaseEvaluation.EconomyFirstUpgradeActiveSeconds)
	testFolder:SetAttribute("EconomyMaximumPaidActiveSeconds", releaseEvaluation.EconomyMaximumPaidActiveSeconds)
	testFolder:SetAttribute("EconomyMaximumEliminations", releaseEvaluation.EconomyMaximumEliminations)
	testFolder:SetAttribute("EconomyReserveRoundCredits", releaseEvaluation.EconomyReserveRoundCredits)
	testFolder:SetAttribute("ArmorVehicleBalanceReady", true)
	testFolder:SetAttribute("SupportWeaponDamage", Config.LoadoutById.SUPPORT.Weapon.Damage)
	testFolder:SetAttribute(
		"SupportVehicleDamageMultiplier",
		Config.LoadoutById.SUPPORT.Weapon.VehicleDamageMultiplier
	)
	testFolder:SetAttribute("SupportStandardBodyShotsMaximum", 5)
	testFolder:SetAttribute("SupportReinforcedBodyShotsMaximum", 6)
	testFolder:SetAttribute("TankInfantryDamage", Config.Vehicles.Tank.Damage)
	testFolder:SetAttribute(
		"TankReinforcedSurvivalHealth",
		releaseEvaluation.MinimumReinforcedHealth - Config.Vehicles.Tank.Damage
	)
	testFolder:SetAttribute("TankDestroyCredits", Config.Economy.Events.TANK_DESTROY.Credits)
	testFolder:SetAttribute(
		"OccupiedTankRewardCredits",
		Config.Economy.Events.ELIMINATION.Credits + Config.Economy.Events.TANK_DESTROY.Credits
	)
	testFolder:SetAttribute("VehicleRewardShareReady", true)
	testFolder:SetAttribute("BaseCaptureCredits", Config.Economy.Events.BASE_CAPTURE.Credits)
	testFolder:SetAttribute("RoundWinCredits", Config.Economy.Events.ROUND_WIN.Credits)
	testFolder:SetAttribute(
		"FinalBaseWinPayoutCredits",
		Config.Economy.Events.BASE_CAPTURE.Credits + Config.Economy.Events.ROUND_WIN.Credits
	)
	testFolder:SetAttribute("FinalBaseWinPayoutReady", true)
	testFolder:SetAttribute("DmrSkillRewardReady", true)
	testFolder:SetAttribute("DmrFullDamageBodyShots", 3)
	testFolder:SetAttribute("DmrFullDamageHeadShots", 2)
	testFolder:SetAttribute("DmrFullDamageBodyTtkSeconds", 1.2)
	testFolder:SetAttribute("DmrFullDamageHeadTtkSeconds", 0.6)
	testFolder:SetAttribute("DmrHeadshotDamage", 75.2)
	testFolder:SetAttribute("DmrMinimumBodyDamage", 35.25)
	testFolder:SetAttribute("DmrMinimumHeadshotDamage", 56.4)
	local basesState = waitUntil("base state", 20, function()
		return gameState:FindFirstChild("Bases")
	end)
	local roundDebriefState = waitUntil("round debrief state", 20, function()
		local candidate = gameState:FindFirstChild(Config.RoundDebrief.FolderName)
		return if candidate and candidate:IsA("Folder") then candidate else nil
	end)
	local roundStartedAt = gameState:GetAttribute("RoundStartedAt")
	local roundEndsAt = gameState:GetAttribute("RoundEndsAt")
	local damageFalloffValid, damageFalloffCode = Config.InfantryDamageFalloff.ValidateCatalog(Config.Loadouts)
	if not movementIntegrityBootContractReady(gameState) then
		error("Movement integrity initial boot contract mismatch")
	end
	if not damageFalloffValid
		or damageFalloffCode ~= "OK"
		or gameState:GetAttribute("DamageFalloffReady") ~= true
		or gameState:GetAttribute("DamageFalloffVersion") ~= Config.InfantryDamageFalloff.Version
		or gameState:GetAttribute("DamageFalloffCurve") ~= Config.InfantryDamageFalloff.Curve
		or gameState:GetAttribute("DamageFalloffProfileCount") ~= #Config.InfantryDamageFalloff.ProfileOrder
		or gameState:GetAttribute("RoundDebriefReady") ~= true
		or gameState:GetAttribute("RoundDebriefVersion") ~= Config.RoundDebrief.Version
		or gameState:GetAttribute("RoundLimitVersion") ~= Config.RoundLimit.Version
		or gameState:GetAttribute("RoundMaximumSeconds") ~= Config.Round.MaximumSeconds
		or typeof(roundStartedAt) ~= "number"
		or typeof(roundEndsAt) ~= "number"
		or roundEndsAt <= roundStartedAt
		or math.abs((roundEndsAt - roundStartedAt) - Config.Round.MaximumSeconds) >= 0.01
		or gameState:GetAttribute("RoundResolution") ~= "ACTIVE"
		or roundDebriefState:GetAttribute("Version") ~= Config.RoundDebrief.Version
		or roundDebriefState:GetAttribute("Active") ~= false
		or roundDebriefState:GetAttribute("RoundNumber") ~= 1
		or roundDebriefState:GetAttribute("WinnerTeamId") ~= 0
		or roundDebriefState:GetAttribute("PlayerCount") ~= 0
		or roundDebriefState:GetAttribute("TopCount") ~= 0
		or roundDebriefState:GetAttribute("ResolutionCode") ~= "ACTIVE"
		or #roundDebriefState:GetChildren() ~= 0
	then
		error("Round debrief initial state mismatch")
	end
	local objectivesState = waitUntil("objective state", 20, function()
		return gameState:FindFirstChild("Objectives")
	end)
	local centralState = waitUntil("central objective state", 20, function()
		return objectivesState:FindFirstChild(Config.CentralObjective.Id)
	end)
	if centralState:GetAttribute("OwnerTeamId") ~= Config.CentralObjective.InitialOwnerTeamId
		or centralState:GetAttribute("CaptureTeamId") ~= 0
		or centralState:GetAttribute("Contested") ~= false
		or centralState:GetAttribute("Active") ~= false
	then
		error("Central objective did not start neutral and inactive")
	end
	waitUntil("three players", 45, function()
		return #Players:GetPlayers() == 3
	end)
	waitUntil("three ready clients", 60, function()
		local count = 0
		for _ in readyReports do
			count += 1
		end
		return count == 3
	end)

	local playersByTeam = {}
	for _, player in Players:GetPlayers() do
		local teamId = player:GetAttribute("FactionId")
		if typeof(teamId) ~= "number" or not Config.TeamById[teamId] then
			error("Player has invalid faction: " .. player.Name)
		end
		if playersByTeam[teamId] then
			error("Two players assigned to faction " .. tostring(teamId))
		end
		playersByTeam[teamId] = player
		local report = readyReports[player.UserId]
		if not report
			or not report.CharacterReady
			or not report.HudReady
			or not report.ObjectiveHudReady
			or not report.LoadoutHudReady
			or not report.ViewmodelReady
			or not report.WorldWeaponControllerReady
			or not report.PerformanceQualityReady
			or Config.PerformanceQuality.ResolveProfile(report.PerformanceQualityProfile) == nil
			or not report.VehicleVisualLodReady
			or report.VehicleVisualLodVersion ~= Config.VehicleVisualLod.Version
			or Config.VehicleVisualLod.ResolveProfile(report.VehicleVisualLodProfile) == nil
			or not report.DamageFeedbackReady
			or report.DamageFeedbackVersion ~= Config.InfantryDamageFeedback.Version
			or report.DamageFeedbackMode ~= Config.InfantryDamageFeedback.Mode
			or report.DamageFeedbackDirectionSignalVersion
				~= Config.InfantryDamageFeedback.DirectionSignalVersion
			or report.DamageFeedbackDirectionSignalMode
				~= Config.InfantryDamageFeedback.DirectionSignalMode
			or not report.VehicleAbilityReady
			or not report.VehicleDamageStateReady
			or report.ViewmodelProfileId ~= Config.LoadoutById[Config.DefaultLoadoutId].ViewmodelProfile
			or not report.EconomyHudReady
			or not report.RoundDebriefReady
			or not report.ShopHudReady
			or not report.TacticalReady
			or not report.VehicleAccessReady
			or not report.PersistenceReady
			or not report.PersistenceWarningReady
			or not report.WeatherReady
			or not report.AudioReady
			or not report.HapticFeedbackReady
			or report.HapticFeedbackVersion ~= Config.HapticFeedback.Version
			or report.HapticFeedbackMode ~= Config.HapticFeedback.Mode
			or report.HapticFeedbackApiClass ~= Config.HapticFeedback.ApiClass
			or report.HapticFeedbackApiAvailable ~= true
			or not report.SpotHudReady
			or not report.MonetizationReady
			or not report.TacticalCompassReady
			or not report.ShotRequestReady
			or not report.MovementIntegrityReady
			or report.ShotRequestVersion ~= Config.InfantryShotRequest.Version
			or report.ShotRequestSequence ~= 0
			or report.ShotRequestCode ~= Config.InfantryShotRequest.Codes.INITIAL
			or report.ShotRequestAcceptedCount ~= 0
			or report.ShotRequestRejectedCount ~= 0
			or report.ShotRequestRevision ~= 0
			or typeof(report.NetworkAcceptance) ~= "table"
			or report.NetworkAcceptance.Version ~= Config.NetworkAcceptance.Version
			or report.NetworkAcceptance.Ready ~= false
			or report.NetworkAcceptance.Passed ~= false
			or report.NetworkAcceptance.Code ~= "SCENARIO_PENDING"
			or report.NetworkAcceptance.CompletedScenarios ~= 0
			or report.NetworkAcceptance.RequiredScenarios ~= #Config.NetworkAcceptance.ScenarioOrder
			or report.NetworkAcceptance.PendingScenario ~= Config.NetworkAcceptance.ScenarioOrder[1]
			or report.NetworkAcceptance.Active ~= false
			or report.NetworkAcceptance.Scenario ~= ""
			or report.NetworkAcceptance.ScenarioCode ~= "INACTIVE"
			or report.NetworkAcceptance.ContextLoadoutId ~= ""
			or report.NetworkAcceptance.ContextStartAmmo ~= 0
			or report.NetworkAcceptance.ContextMagazineSize ~= 0
			or report.NetworkAcceptance.ContextFireIntervalMs ~= 0
			or report.NetworkAcceptance.GameplayObservedCount ~= 0
			or report.NetworkAcceptance.GameplayAppliedCount ~= 0
			or report.NetworkAcceptance.GameplayRejectedCount ~= 0
			or report.NetworkAcceptance.GameplayMissingCount ~= 0
			or report.NetworkAcceptance.GameplayViolationCount ~= 0
			or report.NetworkAcceptance.GameplayApplicationPercent ~= 0
			or report.NetworkAcceptance.BeginCode ~= "INITIAL"
			or report.NetworkAcceptance.GameplayLastCode ~= "NONE"
			or report.NetworkAcceptance.Revision ~= 0
			or typeof(report.CombatInputAcceptance) ~= "table"
			or report.CombatInputAcceptance.ServiceReady ~= true
			or report.CombatInputAcceptance.Version ~= Config.CombatInputAcceptance.Version
			or report.CombatInputAcceptance.Armed ~= true
			or report.CombatInputAcceptance.Ready ~= false
			or report.CombatInputAcceptance.Passed ~= false
			or report.CombatInputAcceptance.Code ~= "SCENARIO_PENDING"
			or report.CombatInputAcceptance.CompletedScenarios ~= 0
			or report.CombatInputAcceptance.RequiredScenarios ~= #Config.CombatInputAcceptance.ScenarioOrder
			or report.CombatInputAcceptance.PendingScenario ~= Config.CombatInputAcceptance.ScenarioOrder[1]
			or report.CombatInputAcceptance.Active ~= false
			or report.CombatInputAcceptance.Scenario ~= ""
			or report.CombatInputAcceptance.ScenarioCode ~= "INACTIVE"
			or (tonumber(report.CombatInputAcceptance.Revision) or 0) < 1
			or not report.LagCompensationReady
			or report.LagCompensationVersion ~= Config.LagCompensation.Version
			or report.LagCompensationMode ~= Config.LagCompensation.Mode
			or report.LagCompensationEvaluationCount ~= 0
			or report.LagCompensationShadowCandidateCount ~= 0
			or report.LagCompensationMatchCount ~= 0
			or report.LagCompensationCode ~= Config.LagCompensation.Codes.INITIAL
			or report.LagCompensationRevision ~= 0
			or report.LagCompensationShotAgeMs ~= 0
			or report.LagCompensationCandidateUserId ~= 0
			or report.LagCompensationCandidatePart ~= ""
			or report.LagCompensationCurrentUserId ~= 0
			or report.LagCompensationCandidateDistance ~= -1
			or report.LagCompensationObstructionDistance ~= -1
			or report.LagCompensationOriginOffset ~= -1
			or report.LagCompensationApplied ~= false
			or report.MonetizationCatalogStatus ~= "MISSING_IDS"
			or report.MonetizationMode ~= "STUDIO_DISABLED"
			or report.PersistenceLockStatus ~= "HELD"
			or report.PersistenceLockMode ~= "Memory"
			or report.WeatherId ~= "CLEAR"
			then
				error(
					"Client did not finish character/HUD boot: "
						.. player.Name
						.. " report="
						.. HttpService:JSONEncode(report)
				)
			end
		if report.ActiveLoadoutId ~= Config.DefaultLoadoutId or report.PendingLoadoutId ~= Config.DefaultLoadoutId then
			error("Client did not start with the default loadout: " .. player.Name)
		end
		if report.BaseCardCount ~= #Config.Bases then
			error("HUD base card count mismatch for " .. player.Name)
		end
		if report.TeamText ~= Config.TeamById[teamId].Name then
			error("HUD team text mismatch for " .. player.Name)
		end
	end
	for _, teamData in Config.Teams do
		if not playersByTeam[teamData.Id] then
			error("No client assigned to faction " .. teamData.Key)
		end
	end
	if #Config.Teams ~= 3 or #Config.Loadouts ~= 3
		or Config.TeamById[1] == nil or Config.TeamById[2] == nil or Config.TeamById[3] == nil
		or Config.LoadoutById.ASSAULT == nil or Config.LoadoutById.SUPPORT == nil or Config.LoadoutById.MARKSMAN == nil
	then
		error("Three-faction loadout source catalog mismatch")
	end
	local factionLoadoutCatalogCount = 0
	for teamId = 1, 3 do
		local data = waitForCommand(sendCommand(playersByTeam[teamId], "ReadLoadoutHud", {
			ActiveLoadoutId = Config.DefaultLoadoutId,
			PendingLoadoutId = Config.DefaultLoadoutId,
		}), 5).Data
		if data.CardCount ~= 3
			or data.SlotCount ~= 3
			or data.SlotsReady ~= true
			or data.OwnedCount ~= 1
			or data.LockedCount ~= 2
			or data.ActiveButtonCount ~= 1
			or data.PendingButtonCount ~= 1
		then
			error("Initial three-loadout HUD catalog mismatch for faction " .. tostring(teamId))
		end
		factionLoadoutCatalogCount += data.CardCount
	end
	if factionLoadoutCatalogCount ~= 9 then
		error("Three-faction loadout HUD catalog did not reach 3x3")
	end
	testFolder:SetAttribute("FactionLoadoutCatalogCount", factionLoadoutCatalogCount)

	local function runViewmodelOnlyStage()
		testFolder:SetAttribute("Stage", "WEAPON_VIEWMODELS")
		local target = playersByTeam[1]
		local observerA = playersByTeam[2]
		local observerB = playersByTeam[3]
		local function stageFocusedPlayers()
			positionPlayer(target, Vector3.new(0, 605, 0), Vector3.new(0, 605, -10), true)
			positionPlayer(observerA, Vector3.new(-12, 605, 8), Vector3.new(0, 605, 0), true)
			positionPlayer(observerB, Vector3.new(12, 605, 8), Vector3.new(0, 605, 0), true)
		end
		local function inspect(client, loadout)
			local profile = RifleViewmodelSpec.ResolveProfile(loadout.ViewmodelProfile)
			if not profile then
				error("Focused viewmodel profile missing")
			end
			local data = waitForCommand(sendCommand(client, "ReadViewmodel", {
				ProfileId = profile.Id,
				WeaponName = profile.WeaponName,
				PartCount = #profile.Parts,
				Silhouette = profile.Silhouette,
			}), 5).Data
			if data.SpecVersion ~= RifleViewmodelSpec.Version
				or data.BasePartCount ~= #profile.Parts
				or data.ExpectedPartCount ~= #profile.Parts
				or data.PartBudget ~= RifleViewmodelSpec.PartBudget
				or data.RootCount ~= 1
				or data.MuzzleCount ~= 1
				or data.MagazineCount ~= 1
				or data.LeftArmCount ~= 1
				or data.LeftHandCount ~= 1
				or data.ParentIsCamera ~= true
				or data.GuiProfileId ~= profile.Id
			then
				error("Focused weapon viewmodel contract mismatch for " .. loadout.Id)
			end
		end
		local function switchTo(loadout)
			local previousCharacter = target.Character
			local previousLoadout = Config.LoadoutById[target:GetAttribute("ActiveLoadoutId")]
			local report = waitForCommand(sendCommand(target, "RequestLoadout", {
				LoadoutId = loadout.Id,
				ExpectedPendingId = loadout.Id,
			}), 5).Data
			if report.PendingLoadoutId ~= loadout.Id then
				error("Focused viewmodel loadout request failed")
			end
			if previousLoadout then
				inspectWorldWeapon(observerA, target, previousLoadout, true)
				inspectWorldWeapon(observerB, target, previousLoadout, true)
			end
			target:LoadCharacterAsync()
			waitUntil("focused viewmodel respawn " .. loadout.Id, 12, function()
				local character = target.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				return character ~= nil
					and character ~= previousCharacter
					and humanoid ~= nil
					and humanoid.Health > 0
					and target:GetAttribute("ActiveLoadoutId") == loadout.Id
					and target:GetAttribute("PendingLoadoutId") == loadout.Id
			end)
			stageFocusedPlayers()
			inspect(target, loadout)
			inspectLocalWorldWeaponAbsent(target)
			inspectWorldWeapon(observerA, target, loadout, true)
			inspectWorldWeapon(observerB, target, loadout, true)
		end

		local assault = Config.LoadoutById.ASSAULT
		local support = Config.LoadoutById.SUPPORT
		local marksman = Config.LoadoutById.MARKSMAN
		local function unlockFocusedLoadout(loadout)
			if loadout.Free == true then return end
			local unlock = Config.Shop.ResolveLoadoutUnlock(loadout.Id)
			local economyService = EconomyServiceModule.GetStudioTestInstance()
			if not unlock or not economyService then
				error("Focused weapon unlock dependencies missing")
			end
			if target:GetAttribute("Owns_" .. unlock.Id) == true then return end
			local economy = economyService:GetSnapshot(target)
			local beforeRevision = target:GetAttribute("ShopRevision") or 0
			if not economy or not economyService:ApplyPersistedCredits(target, economy.Credits + unlock.Cost, false) then
				error("Focused weapon unlock funding failed")
			end
			local purchase = waitForCommand(sendCommand(target, "ShopRequest", {
				Request = { Action = "Purchase", ItemId = unlock.Id },
			}), 5).Data
			if purchase.Result.Success ~= true
				or purchase.Result.Code ~= "PURCHASED"
				or purchase.OwnsItem ~= true
				or purchase.ShopRevision ~= beforeRevision + 1
				or purchase.Credits ~= economy.Credits
			then
				error("Focused weapon unlock purchase failed: " .. loadout.Id)
			end
			task.wait(0.15)
		end
		unlockFocusedLoadout(support)
		unlockFocusedLoadout(marksman)
		stageFocusedPlayers()
		for teamId = 1, 3 do
			inspect(playersByTeam[teamId], assault)
		end
		inspectLocalWorldWeaponAbsent(target)
		inspectWorldWeapon(observerA, target, assault, true)
		inspectWorldWeapon(observerB, target, assault, true)
		switchTo(support)
		inspect(playersByTeam[2], assault)
		inspect(playersByTeam[3], assault)
		switchTo(marksman)
		inspect(playersByTeam[2], assault)
		inspect(playersByTeam[3], assault)
		switchTo(assault)
		print("[TRI-FRONT][MULTI][STAGE_PASS] weapon_viewmodels_world")
	end

	if testScope == "ViewmodelOnly" then
		runViewmodelOnlyStage()
		finish("PASS", "clients=3 weapon_unlocks=pass weapon_viewmodels=3 world_weapons=3 world_weapon_support_pose=pass profile_switch=pass client_isolation=pass", "")
		return
	end

	local function runAudioStage()
	testFolder:SetAttribute("Stage", "AUDIO")
	local totalAudioAssets, validAudioAssets = Config.Audio.CountAssets()
	local sourceMasterCount = Config.Audio.CountSourceMasters()
	local sourceAssetCount = Config.Audio.CountSourceAssets()
	local loopPlayerCount = #Config.Audio.MusicOrder + #Config.Audio.AmbienceOrder
	local expectedAudioStatus = if validAudioAssets == totalAudioAssets then "CONFIGURED_IDS" else if validAudioAssets > 0 then "PARTIAL_IDS" else "MISSING_ASSETS"
	local function validateAudioGraph(data)
		local trackedCount = tonumber(data.VehicleLoopTrackedCount)
		local tankCount = tonumber(data.VehicleLoopTankCount)
		local jetCount = tonumber(data.VehicleLoopJetCount)
		local vehiclePlayerCount = tonumber(data.VehicleLoopPlayerCount)
		local streamedVehicleGraphReady = trackedCount ~= nil
			and tankCount ~= nil
			and jetCount ~= nil
			and vehiclePlayerCount ~= nil
			and trackedCount >= 2
			and trackedCount <= Config.Audio.VehicleLoopRuntime.MaxTrackedVehicles
			and tankCount >= 1
			and jetCount >= 1
			and tankCount + jetCount == trackedCount
			and vehiclePlayerCount == trackedCount + jetCount
		local expectedAudioPlayerCount = if vehiclePlayerCount then loopPlayerCount + vehiclePlayerCount else -1
		local expectedWireCount = 1 + expectedAudioPlayerCount
		local expectedGraphObjectCount = if trackedCount and vehiclePlayerCount
			then 3 + loopPlayerCount * 2 + trackedCount + vehiclePlayerCount * 2
			else -1
		if not streamedVehicleGraphReady
			or data.ModernAudio ~= true
			or data.GraphReady ~= true
			or data.Status ~= expectedAudioStatus
			or data.ConfiguredAssetCount ~= totalAudioAssets
			or data.ValidAssetCount ~= validAudioAssets
			or data.SourceMasterCount ~= sourceMasterCount
			or data.SourceAssetCount ~= sourceAssetCount
			or data.DeviceOutputCount ~= 1
			or data.ListenerCount ~= 1
			or typeof(data.WireCount) ~= "number"
			or data.WireCount < expectedWireCount
			or typeof(data.AudioPlayerCount) ~= "number"
			or data.AudioPlayerCount < expectedAudioPlayerCount
			or data.MusicPlayerCount ~= #Config.Audio.MusicOrder
			or data.AmbiencePlayerCount ~= #Config.Audio.AmbienceOrder
			or typeof(data.ActiveSfxCount) ~= "number"
			or data.VehicleLoopEmitterCount ~= trackedCount
			or typeof(data.VehicleLoopOccupiedCount) ~= "number"
			or typeof(data.VehicleLoopAudibleLayerCount) ~= "number"
			or typeof(data.VehicleLoopAfterburnerCount) ~= "number"
			or typeof(data.VehicleLoopPeakVolume) ~= "number"
			or typeof(data.VehicleLoopRevision) ~= "number"
			or data.VehicleLoopSpecVersion ~= Config.Audio.Version
			or data.VehicleLoopMaximumTracked ~= Config.Audio.VehicleLoopRuntime.MaxTrackedVehicles
			or data.VehicleLoopRefreshSeconds ~= Config.Audio.VehicleLoopRuntime.RefreshSeconds
			or data.VehicleLoopFadeSeconds ~= Config.Audio.VehicleLoopRuntime.FadeSeconds
			or data.EmitterCount ~= trackedCount
			or data.LegacySoundCount ~= 0
			or typeof(data.GraphObjectCount) ~= "number"
			or data.GraphObjectCount < expectedGraphObjectCount
			or data.RootClass ~= "Folder"
			or data.DeviceOutputClass ~= "AudioDeviceOutput"
			or data.ListenerClass ~= "AudioListener"
			or data.ListenerWireClass ~= "Wire"
			or data.ListenerWireSourceMatches ~= true
			or data.ListenerWireTargetMatches ~= true
			or data.OutputPlayerMatches ~= true
			or data.ListenerInteractionGroupMatches ~= true
			or data.ActiveWeatherId ~= "CLEAR"
		then
			error("Client modern audio graph contract mismatch")
		end
	end
	local function readAudio(teamId)
		local data = waitForCommand(sendCommand(playersByTeam[teamId], "ReadAudioState"), 5).Data
		validateAudioGraph(data)
		return data
	end
	local spatialGraph = waitForCommand(sendCommand(playersByTeam[1], "InspectSpatialAudioGraph"), 5).Data
	if spatialGraph.AnchorClass ~= "Part"
		or spatialGraph.PlayerClass ~= "AudioPlayer"
		or spatialGraph.EmitterClass ~= "AudioEmitter"
		or spatialGraph.WireClass ~= "Wire"
		or spatialGraph.SourceMatches ~= true
		or spatialGraph.TargetMatches ~= true
		or spatialGraph.InteractionGroupMatches ~= true
	then
		error("Client spatial audio graph contract mismatch")
	end
	local audioCommands = {}
	for teamId = 1, 3 do
		table.insert(audioCommands, sendCommand(playersByTeam[teamId], "ReadAudioState"))
	end
	local initialAudioByTeam = {}
	for teamId, commandId in audioCommands do
		local data = waitForCommand(commandId, 5).Data
		validateAudioGraph(data)
		initialAudioByTeam[teamId] = data
		local expectedAudioPlayerCount = loopPlayerCount + data.VehicleLoopPlayerCount
		local expectedWireCount = 1 + expectedAudioPlayerCount
		local expectedGraphObjectCount = 3
			+ loopPlayerCount * 2
			+ data.VehicleLoopTrackedCount
			+ data.VehicleLoopPlayerCount * 2
		if data.Muted ~= false
			or data.Mix ~= "CALM"
			or data.ForcedMix ~= "AUTO"
			or data.WireCount ~= expectedWireCount
			or data.AudioPlayerCount ~= expectedAudioPlayerCount
			or data.ActiveSfxCount ~= 0
			or data.VehicleLoopOccupiedCount ~= 0
			or data.VehicleLoopAudibleLayerCount ~= 0
			or data.VehicleLoopAfterburnerCount ~= 0
			or data.VehicleLoopPeakVolume ~= 0
			or data.GraphObjectCount ~= expectedGraphObjectCount
			or data.EffectiveMasterVolume ~= Config.Audio.MasterVolume
			or typeof(data.AmbientMusicVolume) ~= "number"
			or data.AmbientMusicVolume <= 0
			or data.CombatMusicVolume ~= 0
			or data.VictoryMusicVolume ~= 0
			or typeof(data.WeatherAmbienceVolume) ~= "number"
			or data.WeatherAmbienceVolume <= 0
		then
			error("Client audio initial mix contract mismatch")
		end
	end

	local engineLoopModels = {}
	for _, descendant in Workspace:GetDescendants() do
		if descendant:IsA("Model")
			and descendant:GetAttribute("VehicleType") == "Tank"
			and typeof(descendant:GetAttribute("VehicleId")) == "string"
		then
			table.insert(engineLoopModels, descendant)
		end
	end
	if #engineLoopModels ~= #Config.Bases then
		error("Tank model set missing for dynamic vehicle audio test")
	end
	local originalDriverUserIds = {}
	local studioDriverUserId = math.max(1, math.abs(playersByTeam[1].UserId))
	for _, engineLoopModel in engineLoopModels do
		originalDriverUserIds[engineLoopModel] = engineLoopModel:GetAttribute("DriverUserId")
		engineLoopModel:SetAttribute("DriverUserId", studioDriverUserId)
	end
	task.wait(0.35)
	for teamId = 1, 3 do
		local engineData = readAudio(teamId)
		if engineData.VehicleLoopOccupiedCount ~= engineData.VehicleLoopTankCount
			or engineData.VehicleLoopAudibleLayerCount ~= engineData.VehicleLoopTankCount
			or engineData.VehicleLoopPeakVolume <= 0
		then
			error("Dynamic tank engine audio did not activate for team " .. tostring(teamId))
		end
	end

	local function expectMuteState(teamId, expected)
		local data = readAudio(teamId)
		if data.Muted ~= expected or (expected and data.EffectiveMasterVolume ~= 0) then
			error("Audio mute isolation mismatch for team " .. tostring(teamId))
		end
		return data
	end
	waitForCommand(sendCommand(playersByTeam[1], "ToggleAudioMute"), 5)
	if expectMuteState(1, true).VehicleLoopPeakVolume ~= 0 then
		error("Vehicle engine audio ignored local mute")
	end
	if expectMuteState(2, false).VehicleLoopPeakVolume <= 0 then
		error("Vehicle engine mute leaked to another client")
	end
	expectMuteState(3, false)
	waitForCommand(sendCommand(playersByTeam[2], "ToggleAudioMute"), 5)
	expectMuteState(1, true)
	expectMuteState(2, true)
	expectMuteState(3, false)
	waitForCommand(sendCommand(playersByTeam[1], "ToggleAudioMute"), 5)
	expectMuteState(1, false)
	expectMuteState(2, true)
	expectMuteState(3, false)
	waitForCommand(sendCommand(playersByTeam[2], "ToggleAudioMute"), 5)
	expectMuteState(1, false)
	expectMuteState(2, false)
	expectMuteState(3, false)
	for _, engineLoopModel in engineLoopModels do
		engineLoopModel:SetAttribute("DriverUserId", originalDriverUserIds[engineLoopModel])
	end
	task.wait(0.35)
	for teamId = 1, 3 do
		local stoppedData = readAudio(teamId)
		if stoppedData.VehicleLoopOccupiedCount ~= 0
			or stoppedData.VehicleLoopAudibleLayerCount ~= 0
		then
			error("Parked tank engine target did not stop for team " .. tostring(teamId))
		end
	end

	local audioRemote = ReplicatedStorage.Remotes:FindFirstChild("AudioEvent")
	if not audioRemote or not audioRemote:IsA("RemoteEvent") then
		error("AudioEvent remote missing")
	end
	audioRemote:FireClient(playersByTeam[1], "BASE_CAPTURE", Vector3.zero)
	task.wait(0.15)
	local fallbackTarget = readAudio(1)
	local fallbackOther2 = readAudio(2)
	local fallbackOther3 = readAudio(3)
	local baseCaptureConfigured = Config.Audio.IsValidAssetId(Config.Audio.Sfx.BASE_CAPTURE.AssetId)
	local expectedFallbackPlayed = (initialAudioByTeam[1].PlayedSfxSerial or 0) + (if baseCaptureConfigured then 1 else 0)
	if fallbackTarget.SfxEventSerial ~= (initialAudioByTeam[1].SfxEventSerial or 0) + 1
		or fallbackTarget.LastSfxId ~= "BASE_CAPTURE"
		or fallbackTarget.PlayedSfxSerial ~= expectedFallbackPlayed
		or fallbackOther2.SfxEventSerial ~= initialAudioByTeam[2].SfxEventSerial
		or fallbackOther3.SfxEventSerial ~= initialAudioByTeam[3].SfxEventSerial
	then
		error("Audio missing-asset fallback or client targeting failed")
	end
	audioRemote:FireClient(playersByTeam[1], "FRAG_EXPLOSION", Vector3.new(100000, 0, 100000))
	task.wait(0.15)
	local farAudio = readAudio(1)
	if farAudio.SfxEventSerial ~= fallbackTarget.SfxEventSerial + 1
		or farAudio.LastSfxId ~= "FRAG_EXPLOSION"
		or farAudio.PlayedSfxSerial ~= fallbackTarget.PlayedSfxSerial
		or farAudio.Mix ~= "CALM"
	then
		error("Out-of-range spatial audio incorrectly played or entered combat mix")
	end

	waitForCommand(sendCommand(playersByTeam[1], "ForceAudioMix", { Mix = "COMBAT" }), 5)
	task.wait(0.15)
	local combatMixData = readAudio(1)
	if combatMixData.Mix ~= "COMBAT"
		or combatMixData.ForcedMix ~= "COMBAT"
		or typeof(combatMixData.CombatMusicVolume) ~= "number"
		or combatMixData.CombatMusicVolume <= 0
	then
		error("Audio combat mix automation failed")
	end
	if readAudio(2).Mix ~= "CALM" or readAudio(3).Mix ~= "CALM" then
		error("Audio forced mix leaked between clients")
	end
	waitForCommand(sendCommand(playersByTeam[1], "ForceAudioMix", { Mix = "VICTORY" }), 5)
	task.wait(0.15)
	local victoryMixData = readAudio(1)
	if victoryMixData.Mix ~= "VICTORY"
		or victoryMixData.ForcedMix ~= "VICTORY"
		or typeof(victoryMixData.VictoryMusicVolume) ~= "number"
		or victoryMixData.VictoryMusicVolume <= 0
	then
		error("Audio victory mix automation failed")
	end
	waitForCommand(sendCommand(playersByTeam[1], "ForceAudioMix", { Mix = "AUTO" }), 5)
	local automaticMixData = readAudio(1)
	if automaticMixData.Mix ~= "CALM" or automaticMixData.ForcedMix ~= "AUTO" then
		error("Audio automatic mix restoration failed")
	end
	print("[TRI-FRONT][MULTI][STAGE_PASS] audio")
	end
	if testScope ~= "MonetizationOnly" then
		runAudioStage()
		if testScope == "AudioOnly" then
			finish(
				"PASS",
				"clients=3 audio_graph=pass audio_vehicle_loops=pass audio_spatial_graph=pass audio_fallback=pass audio_mix=pass audio_mute_isolation=pass",
				""
			)
			return
		end
	end

	local function runMonetizationStage()
		testFolder:SetAttribute("Stage", "MONETIZATION")
		local monetizationService = MonetizationServiceModule.GetStudioTestInstance()
		if not monetizationService then
			error("MonetizationService Studio test instance missing")
		end
		local monetizationTotal, monetizationConfigured = Config.Monetization.CountConfigured()
		local productTotal, productConfigured = Config.Monetization.CountConfiguredProducts()
		local monetizationCatalogValid = select(1, Config.Monetization.ValidateCatalog())
		local shopCatalogValid = select(1, Config.Shop.ValidateCatalog())
		if Config.Monetization.Version ~= 8
			or Config.Monetization.ReceiptIngressPolicyVersion ~= 2
			or Config.Monetization.CatalogAuditPolicyVersion ~= 1
			or not monetizationCatalogValid
			or not shopCatalogValid
			or Config.Monetization.Enabled ~= false
			or Config.Monetization.ProductsEnabled ~= false
			or monetizationTotal ~= 2
			or monetizationConfigured ~= 0
			or productTotal ~= 3
			or productConfigured ~= 0
			or Config.Monetization.Passes.FRONTLINE_SUPPORTER.PassId ~= 0
			or Config.Monetization.Passes.COMMANDER_INSIGNIA.PassId ~= 0
			or Config.Monetization.Products.CREDITS_FIELD.CreditAmount ~= 50
			or Config.Monetization.Products.CREDITS_STRIKE.CreditAmount ~= 150
			or Config.Monetization.Products.CREDITS_COMMAND.CreditAmount ~= 400
			or gameState:GetAttribute("MonetizationCatalogStatus") ~= "MISSING_IDS"
			or gameState:GetAttribute("MonetizationProductCatalogStatus") ~= "MISSING_IDS"
			or gameState:GetAttribute("MonetizationMode") ~= "STUDIO_DISABLED"
			or gameState:GetAttribute("MonetizationEnabled") ~= false
			or gameState:GetAttribute("DeveloperProductsEnabled") ~= false
			or gameState:GetAttribute("ExternalOwnershipQueryCount") ~= 0
			or gameState:GetAttribute("PurchaseFinishedCount") ~= 0
			or gameState:GetAttribute("ReceiptProcessedCount") ~= 0
			or gameState:GetAttribute("ReceiptDeferredCount") ~= 0
			or gameState:GetAttribute("ReceiptIngressBlockedCount") ~= 0
			or gameState:GetAttribute("MarketplaceReceiptIngressPolicyVersion") ~= 2
			or gameState:GetAttribute("MarketplaceReceiptHandlerInstalled") ~= true
			or gameState:GetAttribute("MarketplaceReceiptIngressReady") ~= false
			or gameState:GetAttribute("MarketplaceReceiptIngressCode") ~= "RECEIPT_STUDIO_BLOCKED"
			or gameState:GetAttribute("MarketplaceReceiptPersistenceMode") ~= "Memory"
			or gameState:GetAttribute("MarketplaceReceiptPersistenceCloudReady") ~= false
			or gameState:GetAttribute("MarketplaceReceiptPersistenceCloudCode")
				~= "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
			or gameState:GetAttribute("PersistenceCloudHealthReady") ~= false
			or gameState:GetAttribute("PersistenceCloudHealthCode") ~= "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
			or gameState:GetAttribute("PersistenceCloudLockVerified") ~= false
			or gameState:GetAttribute("PersistenceCloudReadVerified") ~= false
			or gameState:GetAttribute("PersistenceCloudWriteVerified") ~= false
			or gameState:GetAttribute("PersistenceCloudProbeRunCount") ~= 0
			or gameState:GetAttribute("PersistenceCloudProbeRequestCount") ~= 0
		then
			error("Monetization Studio safety baseline mismatch")
		end

		local function gameplaySnapshot(target)
			local character = getCharacter(target)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if not humanoid then
				error("Humanoid missing for monetization snapshot")
			end
			local ownedItemParts = {}
			for _, itemId in Config.Shop.ItemOrder do
				table.insert(ownedItemParts, itemId .. "=" .. tostring(target:GetAttribute("Owns_" .. itemId) == true))
			end
			return {
				Credits = target:GetAttribute("Credits"),
				RoundScore = target:GetAttribute("RoundScore"),
				SessionScore = target:GetAttribute("SessionScore"),
				Kills = target:GetAttribute("Kills"),
				Deaths = target:GetAttribute("Deaths"),
				ShopRevision = target:GetAttribute("ShopRevision"),
				OwnedItemCount = target:GetAttribute("OwnedItemCount"),
				OwnedItemSignature = table.concat(ownedItemParts, "|"),
				EquippedArmorId = target:GetAttribute("EquippedArmorId"),
				ActiveArmorId = target:GetAttribute("ActiveArmorId"),
				EquippedTacticalId = target:GetAttribute("EquippedTacticalId"),
				ActiveTacticalId = target:GetAttribute("ActiveTacticalId"),
				EquippedVehicleId = target:GetAttribute("EquippedVehicleId"),
				ActiveLoadoutId = target:GetAttribute("ActiveLoadoutId"),
				PendingLoadoutId = target:GetAttribute("PendingLoadoutId"),
				AmmoLoadoutId = target:GetAttribute("AmmoLoadoutId"),
				Ammo = target:GetAttribute("Ammo"),
				MaxAmmo = target:GetAttribute("MaxAmmo"),
				ReserveAmmo = target:GetAttribute("ReserveAmmo"),
				TacticalCharges = target:GetAttribute("TacticalCharges"),
				TacticalMaxCharges = target:GetAttribute("TacticalMaxCharges"),
				FactionId = target:GetAttribute("FactionId"),
				Health = humanoid.Health,
				MaxHealth = humanoid.MaxHealth,
				WalkSpeed = humanoid.WalkSpeed,
				JumpPower = humanoid.JumpPower,
			}
		end

		local function expectGameplayUnchanged(target, before, label)
			local after = gameplaySnapshot(target)
			for key, value in before do
				if after[key] ~= value then
					error(string.format("%s changed gameplay field %s for %s", label, tostring(key), target.Name))
				end
			end
		end

		local initialShopByTeam = {}
		local shopPriceCatalogMatches = 0
		for teamId = 1, 3 do
			local target = playersByTeam[teamId]
			local data = waitForCommand(sendCommand(target, "ReadShopHud", {
				Open = false,
				Mode = "CREDITS",
				PremiumConfigured = false,
				PremiumOwned = false,
				PremiumConfiguredCount = 0,
				PremiumOwnedCount = 0,
				PremiumPassKey = "",
				PremiumThemeKey = "NONE",
				PremiumProductInfoStatus = "UNCONFIGURED",
				PremiumAction = "NONE",
				PremiumActionEnabled = false,
				PremiumExternalPromptCount = 0,
				PremiumExternalProductInfoQueryCount = 0,
				RequireWithinViewport = true,
				RequireTextFits = true,
			}), 5).Data
			local premiumCatalogReady = typeof(data.PremiumPasses) == "table"
			local developerProductCatalogReady = typeof(data.DeveloperProducts) == "table"
			for _, itemId in Config.Shop.ItemOrder do
				local item = Config.Shop.Items[itemId]
				local state = data.Items[itemId]
				if not state
					or state.Cost ~= item.Cost
					or state.LoadoutId ~= (item.LoadoutId or "")
					or state.VehicleType ~= (item.VehicleType or "")
				then
					error("Shop price/type catalog mismatch for team " .. tostring(teamId) .. " item " .. itemId)
				end
				shopPriceCatalogMatches += 1
			end
			for _, passKey in Config.Monetization.PassOrder do
				local pass = Config.Monetization.Passes[passKey]
				local state = premiumCatalogReady and data.PremiumPasses[passKey] or nil
				premiumCatalogReady = premiumCatalogReady
					and state ~= nil
					and state.Configured == false
					and state.CatalogEnabled == false
					and state.Owned == false
					and state.QueryStatus == "UNCONFIGURED"
					and state.ProductInfoStatus == "UNCONFIGURED"
					and state.GameplayImpact == "NONE"
					and state.ThemeKey == pass.ThemeKey
			end
			for _, productKey in Config.Monetization.ProductOrder do
				local product = Config.Monetization.Products[productKey]
				local state = developerProductCatalogReady and data.DeveloperProducts[productKey] or nil
				developerProductCatalogReady = developerProductCatalogReady
					and state ~= nil
					and state.Configured == false
					and state.CatalogEnabled == false
					and state.ProductId == 0
					and state.CreditAmount == product.CreditAmount
					and state.ProductInfoStatus == "UNCONFIGURED"
					and state.PriceInRobux == 0
					and state.Action == "NONE"
					and state.ActionEnabled == false
					and state.GameplayImpact == "CREDITS"
			end
			if data.CardCount ~= #Config.Shop.ItemOrder
				or data.PremiumCardCount ~= #Config.Monetization.PassOrder
				or data.PremiumCardsReady ~= true
				or data.PremiumConfiguredCount ~= 0
				or data.PremiumOwnedCount ~= 0
				or data.PremiumAllCosmetic ~= true
				or not premiumCatalogReady
				or data.MarketplacePassCatalogAuditCode ~= "CATALOG_AUDIT_UNCONFIGURED"
				or data.DeveloperProductsEnabled ~= false
				or data.DeveloperProductCatalogStatus ~= "MISSING_IDS"
				or data.MarketplaceProductCatalogAuditCode ~= "CATALOG_AUDIT_UNCONFIGURED"
				or data.MarketplaceDeveloperProductUniverseCatalogVerified ~= false
				or data.PersistenceCloudVerified ~= false
				or data.PersistenceCloudHealthCode ~= "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
				or data.MarketplaceReceiptPersistenceCloudReady ~= false
				or data.MarketplaceReceiptPersistenceCloudCode ~= "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
				or data.DeveloperProductCardCount ~= #Config.Monetization.ProductOrder
				or data.ExpectedDeveloperProductCardCount ~= #Config.Monetization.ProductOrder
				or data.DeveloperProductCardsReady ~= true
				or data.DeveloperProductConfiguredCount ~= 0
				or data.DeveloperProductBusyKey ~= ""
				or data.DeveloperProductsAllCredits ~= true
				or data.DeveloperProductPromptAttemptSerial ~= 0
				or data.DeveloperProductExternalPromptCount ~= 0
				or data.DeveloperProductExternalInfoQueryCount ~= 0
				or not developerProductCatalogReady
				or data.PremiumGameplayImpact ~= "NONE"
				or data.CreditsCardsVisible ~= true
				or data.PremiumCardsVisible ~= false
				or data.SupporterTheme ~= false
				or data.PremiumThemeActive ~= false
				or data.PremiumThemeKey ~= "NONE"
				or data.PremiumPassKey ~= ""
			then
				error("Initial monetization UI contract mismatch for team " .. tostring(teamId))
			end
			initialShopByTeam[teamId] = data
		end
		if shopPriceCatalogMatches ~= 27 then
			error("Three-faction shop price catalog did not reach 27/27")
		end
		testFolder:SetAttribute("ShopPriceCatalogMatches", shopPriceCatalogMatches)

		local targetPlayer = playersByTeam[1]
		local gameplayBeforeByTeam = {}
		for teamId = 1, 3 do
			gameplayBeforeByTeam[teamId] = gameplaySnapshot(playersByTeam[teamId])
		end
		local function expectAllGameplayUnchanged(label)
			for teamId = 1, 3 do
				expectGameplayUnchanged(playersByTeam[teamId], gameplayBeforeByTeam[teamId], label)
			end
		end
		waitForCommand(sendCommand(targetPlayer, "SetShopHudOpen", { Open = true }), 5)
		local premiumPage = waitForCommand(sendCommand(targetPlayer, "SetShopMode", { Mode = "ROBUX" }), 5).Data
		if premiumPage.Open ~= true
			or premiumPage.Mode ~= "ROBUX"
			or premiumPage.CreditsCardsVisible ~= false
			or premiumPage.PremiumCardsVisible ~= true
		then
			error("Target client did not enter isolated Robux shop mode")
		end
		for teamId = 2, 3 do
			local other = waitForCommand(sendCommand(playersByTeam[teamId], "ReadShopHud", {
				Open = false,
				Mode = "CREDITS",
			}), 5).Data
			if other.CreditsCardsVisible ~= true or other.PremiumCardsVisible ~= false then
				error("Robux shop mode leaked to another client")
			end
		end

		local expectedPromptSerial = initialShopByTeam[1].PremiumPromptAttemptSerial
		for _, passKey in Config.Monetization.PassOrder do
			expectedPromptSerial += 1
			local blocked = waitForCommand(sendCommand(targetPlayer, "ActivatePremiumPass", {
				PassKey = passKey,
			}), 5).Data
			if blocked.Code ~= "PASS_UNCONFIGURED"
				or typeof(blocked.Hud) ~= "table"
				or blocked.Hud.PremiumPromptAttemptSerial ~= expectedPromptSerial
				or blocked.Hud.PremiumExternalPromptCount ~= 0
				or blocked.Hud.PremiumExternalProductInfoQueryCount ~= 0
				or gameState:GetAttribute("ExternalOwnershipQueryCount") ~= 0
				or gameState:GetAttribute("PurchaseFinishedCount") ~= 0
			then
				error("Studio premium purchase block contract failed for " .. passKey)
			end
		end
		expectAllGameplayUnchanged("Blocked premium request")

		local expectedProductPromptSerial = initialShopByTeam[1].DeveloperProductPromptAttemptSerial
		for _, productKey in Config.Monetization.ProductOrder do
			expectedProductPromptSerial += 1
			local blocked = waitForCommand(sendCommand(targetPlayer, "ActivateDeveloperProduct", {
				ProductKey = productKey,
			}), 5).Data
			if blocked.Code ~= "PRODUCT_UNCONFIGURED"
				or typeof(blocked.Hud) ~= "table"
				or blocked.Hud.DeveloperProductPromptAttemptSerial ~= expectedProductPromptSerial
				or blocked.Hud.DeveloperProductExternalPromptCount ~= 0
				or blocked.Hud.DeveloperProductExternalInfoQueryCount ~= 0
				or gameState:GetAttribute("ReceiptProcessedCount") ~= 0
				or gameState:GetAttribute("ReceiptDeferredCount") ~= 0
			then
				error("Studio developer product purchase block contract failed for " .. productKey)
			end
		end
		expectAllGameplayUnchanged("Blocked developer product request")

		if not monetizationService:SetStudioTestOwnership(targetPlayer, "FRONTLINE_SUPPORTER", true) then
			error("Failed to set Studio supporter ownership")
		end
		if targetPlayer:GetAttribute("OwnsPass_FRONTLINE_SUPPORTER") ~= true
			or targetPlayer:GetAttribute("PassQueryStatus_FRONTLINE_SUPPORTER") ~= "STUDIO_OWNED"
			or targetPlayer:GetAttribute("MonetizationOwnedPassCount") ~= 1
		then
			error("Studio supporter ownership did not mirror to player")
		end
		for teamId = 1, 3 do
			local client = playersByTeam[teamId]
			local badge = waitForCommand(sendCommand(client, "ReadSupporterBadge", {
				TargetUserId = targetPlayer.UserId,
				Present = true,
				ActiveCount = 1,
				PassKey = "FRONTLINE_SUPPORTER",
				ThemeKey = "GOLD",
				LabelText = "SUPPORTER",
				LocalOwned = teamId == 1,
				LocalTheme = teamId == 1,
				LocalPassKey = if teamId == 1 then "FRONTLINE_SUPPORTER" else "",
				LocalThemeKey = if teamId == 1 then "GOLD" else "NONE",
			}), 7).Data
			if badge.OwnerUserId ~= targetPlayer.UserId
				or badge.TelemetryReady ~= true
			then
				error("Supporter badge replication contract failed for team " .. tostring(teamId))
			end
		end
		for teamId = 2, 3 do
			if playersByTeam[teamId]:GetAttribute("OwnsPass_FRONTLINE_SUPPORTER") ~= false
				or playersByTeam[teamId]:GetAttribute("OwnsPass_COMMANDER_INSIGNIA") ~= false
			then
				error("Premium ownership leaked to another player")
			end
		end
		expectAllGameplayUnchanged("Supporter cosmetic ownership")

		if not monetizationService:SetStudioTestOwnership(targetPlayer, "COMMANDER_INSIGNIA", true) then
			error("Failed to set Studio commander ownership")
		end
		if targetPlayer:GetAttribute("OwnsPass_COMMANDER_INSIGNIA") ~= true
			or targetPlayer:GetAttribute("PassQueryStatus_COMMANDER_INSIGNIA") ~= "STUDIO_OWNED"
			or targetPlayer:GetAttribute("MonetizationOwnedPassCount") ~= 2
		then
			error("Studio commander ownership did not mirror to player")
		end
		for teamId = 1, 3 do
			local badge = waitForCommand(sendCommand(playersByTeam[teamId], "ReadSupporterBadge", {
				TargetUserId = targetPlayer.UserId,
				Present = true,
				ActiveCount = 1,
				PassKey = "COMMANDER_INSIGNIA",
				ThemeKey = "STEEL",
				LabelText = "COMMANDER",
				LocalOwned = teamId == 1,
				LocalTheme = teamId == 1,
				LocalPassKey = if teamId == 1 then "COMMANDER_INSIGNIA" else "",
				LocalThemeKey = if teamId == 1 then "STEEL" else "NONE",
			}), 7).Data
			if badge.OwnerUserId ~= targetPlayer.UserId or badge.TelemetryReady ~= true then
				error("Commander badge priority contract failed for team " .. tostring(teamId))
			end
		end
		local commanderHud = waitForCommand(sendCommand(targetPlayer, "ReadShopHud", {
			PremiumOwnedCount = 2,
			PremiumPassKey = "COMMANDER_INSIGNIA",
			PremiumThemeKey = "STEEL",
		}), 5).Data
		if commanderHud.PremiumThemeActive ~= true
			or not commanderHud.PremiumPasses.COMMANDER_INSIGNIA.Owned
			or not commanderHud.PremiumPasses.FRONTLINE_SUPPORTER.Owned
		then
			error("Commander local premium theme contract failed")
		end
		expectAllGameplayUnchanged("Commander cosmetic ownership")

		if not monetizationService:SetStudioTestOwnership(targetPlayer, "COMMANDER_INSIGNIA", false) then
			error("Failed to clear Studio commander ownership")
		end
		for teamId = 1, 3 do
			waitForCommand(sendCommand(playersByTeam[teamId], "ReadSupporterBadge", {
				TargetUserId = targetPlayer.UserId,
				Present = true,
				ActiveCount = 1,
				PassKey = "FRONTLINE_SUPPORTER",
				ThemeKey = "GOLD",
				LabelText = "SUPPORTER",
				LocalOwned = teamId == 1,
				LocalTheme = teamId == 1,
				LocalPassKey = if teamId == 1 then "FRONTLINE_SUPPORTER" else "",
				LocalThemeKey = if teamId == 1 then "GOLD" else "NONE",
			}), 7)
		end
		expectAllGameplayUnchanged("Commander cosmetic removal with supporter fallback")
		if not monetizationService:SetStudioTestOwnership(targetPlayer, "FRONTLINE_SUPPORTER", false) then
			error("Failed to clear Studio supporter ownership")
		end
		for teamId = 1, 3 do
			waitForCommand(sendCommand(playersByTeam[teamId], "ReadSupporterBadge", {
				TargetUserId = targetPlayer.UserId,
				Present = false,
				ActiveCount = 0,
				LocalOwned = false,
				LocalTheme = false,
			}), 7)
		end
		expectAllGameplayUnchanged("Premium cosmetic removal")

		local persistenceService = PersistenceServiceModule.GetStudioTestInstance()
		if not persistenceService then
			error("PersistenceService Studio test instance missing for receipt stage")
		end
		local baselineSaved, baselineProfile = persistenceService:SaveStudioPlayer(targetPlayer)
		if not baselineSaved or not baselineProfile then
			error("Could not preserve pre-receipt Studio profile")
		end
		local blockedCreditsBefore = targetPlayer:GetAttribute("Credits")
		local blockedReceiptCountBefore = targetPlayer:GetAttribute("ProcessedReceiptCount")
		local blockedReceiptRevisionBefore = targetPlayer:GetAttribute("ReceiptRevision")
		local blockedGrantSerialBefore = targetPlayer:GetAttribute("DeveloperProductGrantSerial")
		local blockedSaveSerialBefore = targetPlayer:GetAttribute("PersistenceSaveSerial")
		local processedBeforeIngress = tonumber(gameState:GetAttribute("ReceiptProcessedCount")) or -1
		local deferredBeforeIngress = tonumber(gameState:GetAttribute("ReceiptDeferredCount")) or -1
		local blockedBeforeIngress = tonumber(gameState:GetAttribute("ReceiptIngressBlockedCount")) or -1
		local unknownProductId = 1
		while Config.Monetization.ResolveProductByProductId(unknownProductId) ~= nil do
			unknownProductId += 1
		end
		local blockedReceiptId = "studio-marketplace-ingress:" .. nonce .. ":" .. tostring(targetPlayer.UserId)
		local blockedDecision = monetizationService:ProcessStudioMarketplaceReceipt({
			PlayerId = targetPlayer.UserId,
			ProductId = unknownProductId,
			PurchaseId = blockedReceiptId,
		})
		if blockedDecision ~= Enum.ProductPurchaseDecision.NotProcessedYet
			or gameState:GetAttribute("ReceiptProcessedCount") ~= processedBeforeIngress
			or gameState:GetAttribute("ReceiptDeferredCount") ~= deferredBeforeIngress + 1
			or gameState:GetAttribute("ReceiptIngressBlockedCount") ~= blockedBeforeIngress + 1
			or gameState:GetAttribute("LastReceiptCode") ~= "RECEIPT_STUDIO_BLOCKED"
			or gameState:GetAttribute("MarketplaceReceiptIngressReady") ~= false
			or gameState:GetAttribute("MarketplaceReceiptIngressCode") ~= "RECEIPT_STUDIO_BLOCKED"
			or targetPlayer:GetAttribute("Credits") ~= blockedCreditsBefore
			or targetPlayer:GetAttribute("ProcessedReceiptCount") ~= blockedReceiptCountBefore
			or targetPlayer:GetAttribute("ReceiptRevision") ~= blockedReceiptRevisionBefore
			or targetPlayer:GetAttribute("DeveloperProductGrantSerial") ~= blockedGrantSerialBefore
			or targetPlayer:GetAttribute("PersistenceSaveSerial") ~= blockedSaveSerialBefore
		then
			error("Studio Marketplace receipt ingress did not fail closed before product lookup")
		end
		expectAllGameplayUnchanged("Blocked Marketplace receipt ingress")
		local blockedSaved, blockedProfile = persistenceService:SaveStudioPlayer(targetPlayer)
		if not blockedSaved
			or not blockedProfile
			or blockedProfile.Credits ~= baselineProfile.Credits
			or #blockedProfile.ProcessedReceiptIds ~= #baselineProfile.ProcessedReceiptIds
			or table.find(blockedProfile.ProcessedReceiptIds, blockedReceiptId) ~= nil
		then
			error("Blocked Marketplace receipt mutated the persisted profile")
		end
		for index, receiptId in baselineProfile.ProcessedReceiptIds do
			if blockedProfile.ProcessedReceiptIds[index] ~= receiptId then
				error("Blocked Marketplace receipt changed persisted receipt order")
			end
		end
		testFolder:SetAttribute("MarketplaceReceiptIngressBlocked", true)
		testFolder:SetAttribute("MarketplaceReceiptIngressCode", "RECEIPT_STUDIO_BLOCKED")

		local creditsBeforeReceipt = tonumber(targetPlayer:GetAttribute("Credits")) or -1
		local receiptCountBefore = tonumber(targetPlayer:GetAttribute("ProcessedReceiptCount")) or -1
		local grantSerialBefore = tonumber(targetPlayer:GetAttribute("DeveloperProductGrantSerial")) or -1
		local receiptId = "studio-credit-receipt:" .. nonce .. ":" .. tostring(targetPlayer.UserId)
		local granted, grantCode = monetizationService:ProcessStudioCreditReceipt(
			targetPlayer,
			"CREDITS_FIELD",
			receiptId
		)
		if not granted or grantCode ~= "GRANTED" then
			error("Studio credit receipt was not granted exactly once: " .. tostring(grantCode))
		end
		waitUntil("Studio credit receipt mirror", 3, function()
			return targetPlayer:GetAttribute("Credits") == creditsBeforeReceipt + 50
				and targetPlayer:GetAttribute("ProcessedReceiptCount") == receiptCountBefore + 1
				and targetPlayer:GetAttribute("DeveloperProductGrantSerial") == grantSerialBefore + 1
				and targetPlayer:GetAttribute("LastDeveloperProductKey") == "CREDITS_FIELD"
				and targetPlayer:GetAttribute("LastDeveloperProductCredits") == 50
		end)
		local receiptSaved, receiptProfile = persistenceService:SaveStudioPlayer(targetPlayer)
		if not receiptSaved
			or not receiptProfile
			or receiptProfile.Credits ~= creditsBeforeReceipt + 50
			or not table.find(receiptProfile.ProcessedReceiptIds, receiptId)
		then
			error("Granted Studio credit receipt was not persisted")
		end
		local duplicateGranted, duplicateCode = monetizationService:ProcessStudioCreditReceipt(
			targetPlayer,
			"CREDITS_FIELD",
			receiptId
		)
		if not duplicateGranted
			or duplicateCode ~= "ALREADY_PROCESSED"
			or targetPlayer:GetAttribute("Credits") ~= creditsBeforeReceipt + 50
			or targetPlayer:GetAttribute("ProcessedReceiptCount") ~= receiptCountBefore + 1
			or targetPlayer:GetAttribute("DeveloperProductGrantSerial") ~= grantSerialBefore + 1
		then
			error("Duplicate Studio credit receipt changed the wallet")
		end
		local restoredProfile, restoreInfo = persistenceService:ApplyStudioProfile(targetPlayer, baselineProfile)
		if not restoredProfile or not restoreInfo.Valid then
			error("Could not restore pre-receipt Studio profile")
		end
		local restoredSaved = persistenceService:SaveStudioPlayer(targetPlayer)
		if not restoredSaved
			or targetPlayer:GetAttribute("Credits") ~= creditsBeforeReceipt
			or targetPlayer:GetAttribute("ProcessedReceiptCount") ~= receiptCountBefore
		then
			error("Pre-receipt Studio profile restoration failed")
		end
		testFolder:SetAttribute("CreditReceiptIdempotent", true)

		waitForCommand(sendCommand(targetPlayer, "SetShopMode", { Mode = "CREDITS" }), 5)
		waitForCommand(sendCommand(targetPlayer, "SetShopHudOpen", { Open = false }), 5)
		if gameState:GetAttribute("ExternalOwnershipQueryCount") ~= 0
			or gameState:GetAttribute("PurchaseFinishedCount") ~= 0
			or gameState:GetAttribute("ReceiptProcessedCount") ~= processedBeforeIngress
			or gameState:GetAttribute("ReceiptDeferredCount") ~= deferredBeforeIngress + 1
			or gameState:GetAttribute("ReceiptIngressBlockedCount") ~= blockedBeforeIngress + 1
			or gameState:GetAttribute("LastReceiptCode") ~= "RECEIPT_STUDIO_BLOCKED"
		then
			error("Monetization Studio stage made an external marketplace call")
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] monetization")
	end

	runMonetizationStage()
	if testScope == "MonetizationOnly" then
		finish(
			"PASS",
			"clients=3 release_contract=source_only faction_loadout_catalog=3x3_pass shop_price_catalog=27/27 robux_cosmetic=studio_ownership_isolation credits_product_ui=disabled_safe marketplace_receipt_ingress=studio_fail_closed_pass credit_receipt=idempotent_pass monetization_ui_isolation=pass studio_purchase_block=pass premium_badge_priority=pass",
			""
		)
		return
	end

	testFolder:SetAttribute("Stage", "REMOTE_GUARD")
	do
		local remoteGuard = RemoteGuardServiceModule.GetStudioTestInstance()
		if not remoteGuard then
			error("RemoteGuardService Studio test instance missing")
		end
		local guardedPlayer = playersByTeam[1]
		local isolatedPlayer = playersByTeam[2]
		local policy = Config.RemoteGuard.Policies.ReloadWeapon
		local guardedBefore = remoteGuard:GetSnapshot(guardedPlayer)
		local isolatedBefore = remoteGuard:GetSnapshot(isolatedPlayer)
		if not guardedBefore or not isolatedBefore then
			error("Remote guard initial player state missing")
		end
		local ammoBeforeGuard = guardedPlayer:GetAttribute("Ammo")
		local reserveBeforeGuard = guardedPlayer:GetAttribute("ReserveAmmo")
		local reloadingBeforeGuard = guardedPlayer:GetAttribute("Reloading")
		local flood = waitForCommand(sendCommand(guardedPlayer, "FloodRemote", {
			RemoteName = "ReloadWeapon",
			Count = 20,
			ObserveSeconds = Config.RemoteGuard.TelemetryFlushSeconds + 0.15,
		}), 5).Data
		local guardedAfter = remoteGuard:GetSnapshot(guardedPlayer)
		local isolatedAfter = remoteGuard:GetSnapshot(isolatedPlayer)
		local reloadBucket = guardedAfter and guardedAfter.Buckets.ReloadWeapon
		local rejectDelta = if guardedAfter then guardedAfter.RejectedCount - guardedBefore.RejectedCount else 0
		if flood.Sent ~= 20
			or not reloadBucket
			or reloadBucket.AllowedCount < policy.Burst
			or rejectDelta < 20 - policy.Burst - 3
			or flood.LastRejected ~= "ReloadWeapon"
			or flood.RejectCount < guardedAfter.RejectedCount
			or guardedPlayer:GetAttribute("Ammo") ~= ammoBeforeGuard
			or guardedPlayer:GetAttribute("ReserveAmmo") ~= reserveBeforeGuard
			or guardedPlayer:GetAttribute("Reloading") ~= reloadingBeforeGuard
		then
			error("Remote guard reload flood contract failed")
		end
		if not isolatedAfter
			or isolatedAfter.RejectedCount ~= isolatedBefore.RejectedCount
			or isolatedPlayer:GetAttribute("RemoteGuardRejectCount") ~= isolatedBefore.RejectedCount
		then
			error("Remote guard rejection leaked between players")
		end
		local allowedBeforeRecovery = reloadBucket.AllowedCount
		local rejectedBeforeRecovery = reloadBucket.RejectedCount
		task.wait(1 / policy.Rate + 0.04)
		waitForCommand(sendCommand(guardedPlayer, "FloodRemote", {
			RemoteName = "ReloadWeapon",
			Count = 1,
			ObserveSeconds = 0.25,
		}), 5)
		local recovered = remoteGuard:GetSnapshot(guardedPlayer)
		local recoveredBucket = recovered and recovered.Buckets.ReloadWeapon
		if not recoveredBucket
			or recoveredBucket.AllowedCount ~= allowedBeforeRecovery + 1
			or recoveredBucket.RejectedCount ~= rejectedBeforeRecovery
		then
			error("Remote guard token recovery failed")
		end

		local aggregatePlayer = playersByTeam[3]
		local aggregateBefore = remoteGuard:GetSnapshot(aggregatePlayer)
		local aggregateIsolatedBefore = remoteGuard:GetSnapshot(isolatedPlayer)
		if not aggregateBefore or not aggregateBefore.Aggregate or not aggregateIsolatedBefore then
			error("Remote guard aggregate initial state missing")
		end
		local aggregatePolicyIds = {}
		for _, policyId in Config.RemoteGuard.IngressOrder do
			local candidatePolicy = Config.RemoteGuard.Policies[policyId]
			if candidatePolicy and candidatePolicy.Burst >= 4 then
				table.insert(aggregatePolicyIds, policyId)
			end
		end
		if #aggregatePolicyIds < 8 then
			error("Remote guard aggregate test policy set too small")
		end
		local aggregateAttempts = Config.RemoteGuard.AggregatePolicy.Burst + 12
		local aggregateAllowed = 0
		for index = 1, aggregateAttempts do
			local policyId = aggregatePolicyIds[((index - 1) % #aggregatePolicyIds) + 1]
			local allowed = remoteGuard:Allow(aggregatePlayer, policyId)
			if allowed then
				aggregateAllowed += 1
			end
		end
		task.wait(Config.RemoteGuard.TelemetryFlushSeconds + 0.15)
		local aggregateAfter = remoteGuard:GetSnapshot(aggregatePlayer)
		local aggregateIsolatedAfter = remoteGuard:GetSnapshot(isolatedPlayer)
		local aggregateRejectDelta = if aggregateAfter
			then aggregateAfter.AggregateRejectedCount - aggregateBefore.AggregateRejectedCount
			else 0
		if not aggregateAfter
			or not aggregateAfter.Aggregate
			or aggregateAllowed <= 0
			or aggregateAllowed >= aggregateAttempts
			or aggregateRejectDelta <= 0
			or aggregateAfter.LastRejectScope ~= "AGGREGATE"
			or aggregateAfter.Aggregate.RejectedCount - aggregateBefore.Aggregate.RejectedCount
				~= aggregateRejectDelta
			or aggregatePlayer:GetAttribute("RemoteGuardAggregateRejectCount")
				~= aggregateAfter.AggregateRejectedCount
			or aggregatePlayer:GetAttribute("RemoteGuardLastRejectScope") ~= "AGGREGATE"
		then
			error("Remote guard cross-policy aggregate contract failed")
		end
		if not aggregateIsolatedAfter
			or aggregateIsolatedAfter.RejectedCount ~= aggregateIsolatedBefore.RejectedCount
			or aggregateIsolatedAfter.AggregateRejectedCount
				~= aggregateIsolatedBefore.AggregateRejectedCount
		then
			error("Remote guard aggregate rejection leaked between players")
		end
		task.wait(
			Config.RemoteGuard.AggregatePolicy.Burst / Config.RemoteGuard.AggregatePolicy.Rate
				+ 0.15
		)
		local aggregateRecovered = remoteGuard:Allow(aggregatePlayer, "VehicleAim")
		if not aggregateRecovered then
			error("Remote guard aggregate token recovery failed")
		end
	end
	print("[TRI-FRONT][MULTI][STAGE_PASS] remote_guard aggregate")

	testFolder:SetAttribute("Stage", "SHOT_REQUEST")
	do
		local targetPlayer = playersByTeam[1]
		local isolatedPlayer = playersByTeam[2]
		local function playerSnapshot(target)
			return {
				Sequence = target:GetAttribute("ShotRequestSequence"),
				AgeMs = target:GetAttribute("ShotRequestAgeMs"),
				Code = target:GetAttribute("ShotRequestCode"),
				AcceptedCount = target:GetAttribute("ShotRequestAcceptedCount"),
				RejectedCount = target:GetAttribute("ShotRequestRejectedCount"),
				Revision = target:GetAttribute("ShotRequestRevision"),
			}
		end
		local targetBefore = playerSnapshot(targetPlayer)
		local isolatedBefore = playerSnapshot(isolatedPlayer)
		local acceptedTotalBefore = tonumber(gameState:GetAttribute("ShotRequestAcceptedTotal")) or 0
		local rejectedTotalBefore = tonumber(gameState:GetAttribute("ShotRequestRejectedTotal")) or 0
		local revisionBefore = tonumber(gameState:GetAttribute("ShotRequestRevision")) or 0
		local ammoBefore = targetPlayer:GetAttribute("Ammo")
		local reloadingBefore = targetPlayer:GetAttribute("Reloading")
		targetPlayer:SetAttribute("Reloading", true)
		local exercise = waitForCommand(sendCommand(targetPlayer, "ExerciseShotRequestProtocol"), 8).Data
		targetPlayer:SetAttribute("Reloading", reloadingBefore)
		local targetAfter = playerSnapshot(targetPlayer)
		local isolatedAfter = playerSnapshot(isolatedPlayer)
		local expectedCodes = {
			Config.InfantryShotRequest.Codes.ACCEPTED,
			Config.InfantryShotRequest.Codes.DUPLICATE,
			Config.InfantryShotRequest.Codes.STALE,
			Config.InfantryShotRequest.Codes.FUTURE,
			Config.InfantryShotRequest.Codes.OUT_OF_ORDER,
			Config.InfantryShotRequest.Codes.MALFORMED,
			Config.InfantryShotRequest.Codes.DIRECTION,
			Config.InfantryShotRequest.Codes.ACCEPTED,
		}
		if typeof(exercise.Steps) ~= "table" or #exercise.Steps ~= #expectedCodes then
			error("Shot request exercise did not return eight observations")
		end
		for index, expectedCode in expectedCodes do
			local step = exercise.Steps[index]
			if typeof(step) ~= "table" or step.Code ~= expectedCode then
				error(string.format(
					"Shot request step %d mismatch: expected=%s actual=%s",
					index,
					expectedCode,
					tostring(if typeof(step) == "table" then step.Code else nil)
				))
			end
		end
		local finalAgeMs = tonumber(targetAfter.AgeMs) or math.huge
		if targetAfter.AcceptedCount ~= (tonumber(targetBefore.AcceptedCount) or 0) + 2
			or targetAfter.RejectedCount ~= (tonumber(targetBefore.RejectedCount) or 0) + 6
			or targetAfter.Revision ~= (tonumber(targetBefore.Revision) or 0) + 8
			or (tonumber(targetAfter.Sequence) or 0) <= (tonumber(targetBefore.Sequence) or 0)
			or targetAfter.Code ~= Config.InfantryShotRequest.Codes.ACCEPTED
			or finalAgeMs < 300
			or finalAgeMs > Config.InfantryShotRequest.MaximumAgeSeconds * 1000
			or targetPlayer:GetAttribute("Ammo") ~= ammoBefore
		then
			error("Shot request player telemetry contract failed")
		end
		for key, value in isolatedBefore do
			if isolatedAfter[key] ~= value then
				error("Shot request telemetry leaked to isolated player: " .. key)
			end
		end
		if gameState:GetAttribute("ShotRequestAcceptedTotal") ~= acceptedTotalBefore + 2
			or gameState:GetAttribute("ShotRequestRejectedTotal") ~= rejectedTotalBefore + 6
			or gameState:GetAttribute("ShotRequestRevision") ~= revisionBefore + 8
			or gameState:GetAttribute("ShotRequestLastUserId") ~= targetPlayer.UserId
			or gameState:GetAttribute("ShotRequestLastCode") ~= Config.InfantryShotRequest.Codes.ACCEPTED
		then
			error("Shot request aggregate telemetry contract failed")
		end
	end
	print("[TRI-FRONT][MULTI][STAGE_PASS] shot_request sequence_age")

	local weatherService = WeatherServiceModule.GetStudioTestInstance()
	if not weatherService then
		error("WeatherService Studio test instance missing")
	end
	local function numberOrInfinity(value)
		return if typeof(value) == "number" then value else math.huge
	end

	local function verifyWeather(weatherId, dustEnabled)
		local profile = Config.Weather.ProfileById[weatherId]
		local commands = {}
		for teamId = 1, 3 do
			table.insert(commands, {
				Id = sendCommand(playersByTeam[teamId], "ReadWeatherVisual", {
					WeatherId = weatherId,
					DustEnabled = dustEnabled,
					RequireVisualReady = true,
				}),
				Player = playersByTeam[teamId],
			})
		end
		for _, command in commands do
			local data = waitForCommand(command.Id, 7).Data
			local qualityProfile = Config.PerformanceQuality.ResolveProfile(data.QualityProfile)
			local expectedDustRate = profile.Dust.Rate * (if qualityProfile then qualityProfile.DustRateScale else 1)
			local dustRate = numberOrInfinity(data.DustRate)
			local dustEffectiveRate = numberOrInfinity(data.DustEffectiveRate)
			local atmosphereDensity = numberOrInfinity(data.AtmosphereDensity)
			local atmosphereHaze = numberOrInfinity(data.AtmosphereHaze)
			local cloudCover = numberOrInfinity(data.CloudCover)
			local cloudDensity = numberOrInfinity(data.CloudDensity)
			local saturation = numberOrInfinity(data.Saturation)
			local bloomIntensity = numberOrInfinity(data.BloomIntensity)
			local bloomSize = numberOrInfinity(data.BloomSize)
			local bloomThreshold = numberOrInfinity(data.BloomThreshold)
			local sunRaysIntensity = numberOrInfinity(data.SunRaysIntensity)
			local sunRaysSpread = numberOrInfinity(data.SunRaysSpread)
			if data.WeatherId ~= weatherId
				or data.GameStateWeatherId ~= weatherId
				or data.VisualReady ~= true
				or data.VisualRevision ~= data.GameStateWeatherRevision
				or data.DustVisualRevision ~= data.GameStateWeatherRevision
				or data.DustEnabled ~= dustEnabled
				or not qualityProfile
				or data.QualityRateScale ~= qualityProfile.DustRateScale
				or data.DustBaseRate ~= profile.Dust.Rate
				or math.abs(dustRate - expectedDustRate) > 0.001
				or math.abs(dustEffectiveRate - expectedDustRate) > 0.001
				or math.abs(atmosphereDensity - profile.Atmosphere.Density) > 0.001
				or math.abs(atmosphereHaze - profile.Atmosphere.Haze) > 0.001
				or math.abs(cloudCover - profile.Clouds.Cover) > 0.001
				or math.abs(cloudDensity - profile.Clouds.Density) > 0.001
				or math.abs(saturation - profile.ColorCorrection.Saturation) > 0.001
				or math.abs(bloomIntensity - profile.Bloom.Intensity) > 0.001
				or math.abs(bloomSize - profile.Bloom.Size) > 0.001
				or math.abs(bloomThreshold - profile.Bloom.Threshold) > 0.001
				or math.abs(sunRaysIntensity - profile.SunRays.Intensity) > 0.001
				or math.abs(sunRaysSpread - profile.SunRays.Spread) > 0.001
				or data.CloudsEnabled ~= true
				or data.TextFits ~= true
			then
				error(string.format(
					"Weather client visual contract mismatch: expected=%s actual=%s game=%s ready=%s rev=%s/%s dustRev=%s dust=%s/%s rate=%s/%s atmosphere=%.4f/%.4f haze=%.4f/%.4f cloud=%.4f/%.4f density=%.4f/%.4f saturation=%.4f/%.4f bloom=%.4f/%.4f sun=%.4f/%.4f enabled=%s textFits=%s",
					weatherId,
					tostring(data.WeatherId),
					tostring(data.GameStateWeatherId),
					tostring(data.VisualReady),
					tostring(data.VisualRevision),
					tostring(data.GameStateWeatherRevision),
					tostring(data.DustVisualRevision),
					tostring(data.DustEnabled),
					tostring(dustEnabled),
					tostring(dustRate),
					tostring(expectedDustRate),
					atmosphereDensity,
					profile.Atmosphere.Density,
					atmosphereHaze,
					profile.Atmosphere.Haze,
					cloudCover,
					profile.Clouds.Cover,
					cloudDensity,
					profile.Clouds.Density,
					saturation,
					profile.ColorCorrection.Saturation,
					bloomIntensity,
					profile.Bloom.Intensity,
					sunRaysIntensity,
					profile.SunRays.Intensity,
					tostring(data.CloudsEnabled),
					tostring(data.TextFits)
				))
			end
		end
	end

	local weatherRevision = gameState:GetAttribute("WeatherRevision")
	if not weatherService:ForceStudioWeather("DUST_FRONT")
		or gameState:GetAttribute("WeatherRevision") ~= weatherRevision + 1
	then
		error("Weather service did not enter dust front")
	end
	verifyWeather("DUST_FRONT", true)
	if not weatherService:ForceStudioWeather("OVERCAST") then
		error("Weather service did not enter overcast")
	end
	verifyWeather("OVERCAST", false)
	if not weatherService:ForceStudioWeather("CLEAR") then
		error("Weather service did not restore clear weather")
	end
	verifyWeather("CLEAR", false)
	print("[TRI-FRONT][MULTI][STAGE_PASS] weather")

	local function economyNumber(player, attribute)
		local value = player:GetAttribute(attribute)
		if typeof(value) ~= "number" then
			error(string.format("Economy attribute %s missing for %s", attribute, player.Name))
		end
		return value
	end

	local function economySnapshot(player)
		local counters = {}
		for _, eventId in Config.Economy.EventOrder do
			local reward = Config.Economy.Events[eventId]
			counters[reward.CounterAttribute] = economyNumber(player, reward.CounterAttribute)
		end
		local leaderstats = player:FindFirstChild("leaderstats")
		local leaderScore = leaderstats and leaderstats:FindFirstChild("Score")
		if not leaderstats
			or not leaderstats:IsA("Folder")
			or not leaderScore
			or not leaderScore:IsA("IntValue")
			or leaderstats:FindFirstChild("Credits") ~= nil
		then
			error("Economy leaderstats contract mismatch for " .. player.Name)
		end
		return {
			RoundScore = economyNumber(player, "RoundScore"),
			SessionScore = economyNumber(player, "SessionScore"),
			Credits = economyNumber(player, "Credits"),
			Kills = economyNumber(player, "Kills"),
			Deaths = economyNumber(player, "Deaths"),
			RewardSerial = economyNumber(player, "RewardSerial"),
			LeaderScore = leaderScore.Value,
			Counters = counters,
		}
	end

	local function expectEconomyDelta(player, before, eventIds, killsDelta, deathsDelta, label)
		local scoreDelta = 0
		local creditsDelta = 0
		local counterDeltas = {}
		for _, eventId in eventIds do
			local reward = Config.Economy.Events[eventId]
			if not reward then
				error("Unknown economy event in smoke: " .. tostring(eventId))
			end
			scoreDelta += reward.Score
			creditsDelta += reward.Credits
			counterDeltas[reward.CounterAttribute] = (counterDeltas[reward.CounterAttribute] or 0) + 1
		end
		local after = economySnapshot(player)
		if after.RoundScore ~= before.RoundScore + scoreDelta
			or after.SessionScore ~= before.SessionScore + scoreDelta
			or after.Credits ~= before.Credits + creditsDelta
			or after.Kills ~= before.Kills + (killsDelta or 0)
			or after.Deaths ~= before.Deaths + (deathsDelta or 0)
			or after.RewardSerial ~= before.RewardSerial + #eventIds
			or after.LeaderScore ~= after.SessionScore
		then
			error(label .. " economy totals mismatch for " .. player.Name)
		end
		for _, eventId in Config.Economy.EventOrder do
			local counter = Config.Economy.Events[eventId].CounterAttribute
			if after.Counters[counter] ~= before.Counters[counter] + (counterDeltas[counter] or 0) then
				error(label .. " economy counter mismatch for " .. player.Name .. ": " .. counter)
			end
		end
		return after
	end

	local function verifyEconomyHud(player, expected)
		local command = sendCommand(player, "ReadEconomyHud", expected)
		local data = waitForCommand(command, 5).Data
		if data.EconomyReady ~= true
			or data.RoundScore ~= expected.RoundScore
			or data.SessionScore ~= expected.SessionScore
			or data.Credits ~= expected.Credits
			or data.Kills ~= expected.Kills
			or data.Deaths ~= expected.Deaths
			or data.SalaryStatus ~= expected.SalaryStatus
			or (expected.SalaryActivitySource ~= nil and data.SalaryActivitySource ~= expected.SalaryActivitySource)
			or (expected.SalaryActivitySerial ~= nil and data.SalaryActivitySerial ~= expected.SalaryActivitySerial)
			or (expected.SalaryGraceRemaining ~= nil and data.SalaryGraceRemaining ~= expected.SalaryGraceRemaining)
			or (expected.ReserveStipendStatus ~= nil and data.ReserveStipendStatus ~= expected.ReserveStipendStatus)
			or (expected.ReserveStipendRoundCount ~= nil and data.ReserveStipendRoundCount ~= expected.ReserveStipendRoundCount)
			or data.LeaderScore ~= data.SessionScore
			or data.HudEconomyReady ~= true
			or data.HudRoundScore ~= data.RoundScore
			or data.HudSessionScore ~= data.SessionScore
			or data.HudCredits ~= data.Credits
			or data.HudKills ~= data.Kills
			or data.HudDeaths ~= data.Deaths
			or data.HudSalaryStatus ~= data.SalaryStatus
			or data.HudSalaryRemaining ~= data.SalaryRemaining
			or data.HudSalaryRequired ~= data.SalaryRequired
			or data.HudSalaryActivitySource ~= data.SalaryActivitySource
			or data.HudSalaryActivitySerial ~= data.SalaryActivitySerial
			or data.HudSalaryGraceRemaining ~= data.SalaryGraceRemaining
			or data.SalaryTrustedRequired ~= true
			or data.HudSalaryTrustedRequired ~= true
			or data.HudReserveStipendStatus ~= data.ReserveStipendStatus
			or data.HudReserveStipendRemaining ~= data.ReserveStipendRemaining
			or data.HudReserveStipendRoundCount ~= data.ReserveStipendRoundCount
			or data.HudReserveStipendRoundCap ~= data.ReserveStipendRoundCap
			or data.ReserveStipendRoundCap ~= Config.Economy.ReserveStipend.MaxPerRound
			or data.ReserveStipendCredits ~= Config.Economy.Events.RESERVE_STIPEND.Credits
			or data.Visible ~= true
			or data.ScoreTextFits ~= true
			or data.WalletTextFits ~= true
			or typeof(data.ScoreText) ~= "string"
			or data.ScoreText == ""
			or typeof(data.WalletText) ~= "string"
			or data.WalletText == ""
		then
			error("Economy HUD mismatch for " .. player.Name)
		end
	end

	local function economySnapshotsByTeam()
		local snapshots = {}
		for _, teamData in Config.Teams do
			snapshots[teamData.Id] = economySnapshot(playersByTeam[teamData.Id])
		end
		return snapshots
	end

	local function expectOnlyTeamReward(beforeByTeam, rewardedTeamId, eventIds, label)
		local afterByTeam = {}
		for _, teamData in Config.Teams do
			afterByTeam[teamData.Id] = expectEconomyDelta(
				playersByTeam[teamData.Id],
				beforeByTeam[teamData.Id],
				if teamData.Id == rewardedTeamId then eventIds else {},
				0,
				0,
				label
			)
		end
		return afterByTeam
	end

	local function expectRoundResetPreserved(player, before, label)
		local after = economySnapshot(player)
		if after.RoundScore ~= 0
			or after.SessionScore ~= before.SessionScore
			or after.Credits ~= before.Credits
			or after.Kills ~= before.Kills
			or after.Deaths ~= before.Deaths
			or after.RewardSerial ~= before.RewardSerial
			or after.LeaderScore ~= before.SessionScore
		then
			error(label .. " reset economy mismatch for " .. player.Name)
		end
		for _, eventId in Config.Economy.EventOrder do
			local counter = Config.Economy.Events[eventId].CounterAttribute
			if after.Counters[counter] ~= before.Counters[counter] then
				error(label .. " reset counter mismatch for " .. player.Name .. ": " .. counter)
			end
		end
		return after
	end

	local function expectEconomySpend(player, before, cost, label)
		local after = economySnapshot(player)
		if after.RoundScore ~= before.RoundScore
			or after.SessionScore ~= before.SessionScore
			or after.Credits ~= before.Credits - cost
			or after.Kills ~= before.Kills
			or after.Deaths ~= before.Deaths
			or after.RewardSerial ~= before.RewardSerial
			or after.LeaderScore ~= before.LeaderScore
		then
			error(label .. " economy spend mismatch for " .. player.Name)
		end
		for _, eventId in Config.Economy.EventOrder do
			local counter = Config.Economy.Events[eventId].CounterAttribute
			if after.Counters[counter] ~= before.Counters[counter] then
				error(label .. " changed reward counter for " .. player.Name .. ": " .. counter)
			end
		end
		return after
	end

	for _, teamData in Config.Teams do
		local player = playersByTeam[teamData.Id]
		waitUntil("economy ready for " .. player.Name, 5, function()
			return player:GetAttribute("EconomyReady") == true
				and player:GetAttribute("ShopReady") == true
				and player:GetAttribute("SalaryStatus") == "ROUND_PAUSED"
				and player:GetAttribute("SalaryActivitySource") == "NONE"
				and player:GetAttribute("SalaryActivitySerial") == 0
				and player:GetAttribute("SalaryTrustedRequired") == true
				and player:GetAttribute("RoundContributionEligible") == false
		end)
		local initial = economySnapshot(player)
		if initial.RoundScore ~= 0
			or initial.SessionScore ~= 0
			or initial.Credits ~= Config.Economy.StartingCredits
			or initial.Kills ~= 0
			or initial.Deaths ~= 0
			or initial.RewardSerial ~= 0
			or initial.LeaderScore ~= 0
		then
			error("Economy did not start clean for " .. player.Name)
		end
		for _, count in initial.Counters do
			if count ~= 0 then
				error("Economy event counters did not start clean for " .. player.Name)
			end
		end
		if player:GetAttribute("OwnedItemCount") ~= 1
			or player:GetAttribute("Owns_ARMOR_STANDARD") ~= true
			or player:GetAttribute("Owns_ARMOR_REINFORCED") ~= false
			or player:GetAttribute("Owns_WEAPON_MG60") ~= false
			or player:GetAttribute("Owns_WEAPON_DMR52") ~= false
			or player:GetAttribute("EquippedArmorId") ~= "ARMOR_STANDARD"
			or player:GetAttribute("ActiveArmorId") ~= "ARMOR_STANDARD"
			or player:GetAttribute("ShopRevision") ~= 0
			or player:GetAttribute("EquippedTacticalId") ~= ""
			or player:GetAttribute("ActiveTacticalId") ~= ""
			or player:GetAttribute("TacticalCharges") ~= 0
			or player:GetAttribute("TacticalMaxCharges") ~= 0
			or player:GetAttribute("LastLoadoutCode") ~= "READY"
		then
			error("Shop did not start with standard armor for " .. player.Name)
		end
		verifyEconomyHud(player, {
			RoundScore = initial.RoundScore,
			SessionScore = initial.SessionScore,
			Credits = initial.Credits,
			Kills = initial.Kills,
			Deaths = initial.Deaths,
			SalaryStatus = "ROUND_PAUSED",
			SalaryActivitySource = "NONE",
			SalaryActivitySerial = 0,
			ReserveStipendStatus = "ROUND_PAUSED",
			ReserveStipendRoundCount = 0,
		})
	end

	local platform = Instance.new("Part")
	platform.Name = "MultiplayerTestPlatform"
	platform.Size = Vector3.new(220, 2, 160)
	platform.CFrame = CFrame.new(0, 300, 0)
	platform.Anchored = true
	platform.Material = Enum.Material.Concrete
	platform.Parent = Workspace

	local stagingPositions = {
		[1] = Vector3.new(-70, 305, 45),
		[2] = Vector3.new(0, 305, 45),
		[3] = Vector3.new(70, 305, 45),
	}
	local function stagePlayer(teamId)
		local position = stagingPositions[teamId]
		positionPlayer(playersByTeam[teamId], position, position + Vector3.new(0, 0, -10), true)
	end
	local function stageAll()
		for _, teamData in Config.Teams do
			stagePlayer(teamData.Id)
		end
	end
	local function moveToCentral(teamId, offsetX)
		local position = Config.CentralObjective.Position + Vector3.new(offsetX or 0, 4, 0)
		positionPlayer(playersByTeam[teamId], position, position + Vector3.new(0, 0, -10), true)
	end
	local function verifyObjectiveHud(ownerTeamId, captureTeamId, contested, active)
		local commands = {}
		for _, teamData in Config.Teams do
			commands[teamData.Id] = sendCommand(playersByTeam[teamData.Id], "ReadObjectiveHud", {
				OwnerTeamId = ownerTeamId,
				CaptureTeamId = captureTeamId,
				CaptureProgress = 0,
				Contested = contested,
				Active = active,
			})
		end
		for _, teamData in Config.Teams do
			local data = waitForCommand(commands[teamData.Id], 5).Data
			if data.ObjectiveId ~= Config.CentralObjective.Id
				or data.OwnerTeamId ~= ownerTeamId
				or data.CaptureTeamId ~= captureTeamId
				or typeof(data.CaptureProgress) ~= "number"
				or data.CaptureProgress ~= 0
				or data.Contested ~= contested
				or data.Active ~= active
				or data.Visible ~= true
				or typeof(data.Text) ~= "string"
				or data.Text == ""
			then
				error("Central objective HUD mismatch for " .. playersByTeam[teamData.Id].Name)
			end
			local expectedText = if contested
				then "争夺中"
				else if ownerTeamId ~= 0 and active
					then Config.TeamById[ownerTeamId].Name .. " 控制"
					else if ownerTeamId ~= 0 then "稳定中" else "中立"
			if string.find(data.Text, expectedText, 1, true) == nil then
				error("Central objective HUD text mismatch for " .. playersByTeam[teamData.Id].Name)
			end
		end
	end
	local function verifyBaseHud(baseId, expected)
		local commands = {}
		for _, teamData in Config.Teams do
			local payload = {
				BaseId = baseId,
				OwnerTeamId = expected.OwnerTeamId,
				CaptureTeamId = expected.CaptureTeamId,
				CaptureProgress = expected.CaptureProgress,
				Contested = expected.Contested,
				LeadingTeamId = expected.LeadingTeamId,
				LeadAdvantage = expected.LeadAdvantage,
				CaptureMultiplier = expected.CaptureMultiplier,
			}
			commands[teamData.Id] = sendCommand(playersByTeam[teamData.Id], "ReadBaseHud", payload)
		end
		for _, teamData in Config.Teams do
			local data = waitForCommand(commands[teamData.Id], 5).Data
			if data.BaseId ~= baseId
				or data.OwnerTeamId ~= expected.OwnerTeamId
				or (expected.CaptureTeamId ~= nil and data.CaptureTeamId ~= expected.CaptureTeamId)
				or (expected.CaptureProgress ~= nil and data.CaptureProgress ~= expected.CaptureProgress)
				or data.Contested ~= expected.Contested
				or data.LeadingTeamId ~= expected.LeadingTeamId
				or data.LeadAdvantage ~= expected.LeadAdvantage
				or (expected.CaptureMultiplier ~= nil and data.CaptureMultiplier ~= expected.CaptureMultiplier)
				or typeof(data.CaptureRevision) ~= "number"
				or data.Visible ~= true
				or data.TextFits ~= true
				or typeof(data.CaptureProgress) ~= "number"
				or typeof(data.Text) ~= "string"
				or string.find(data.Text, expected.TextFragment, 1, true) == nil
			then
				error("Base HUD mismatch for " .. baseId .. " on " .. playersByTeam[teamData.Id].Name)
			end
		end
	end
	local function verifyLoadoutHud(player, activeLoadoutId, pendingLoadoutId, selectionState)
		local command = sendCommand(player, "ReadLoadoutHud", {
			ActiveLoadoutId = activeLoadoutId,
			PendingLoadoutId = pendingLoadoutId,
			SelectionState = selectionState,
		})
		local data = waitForCommand(command, 5).Data
		local expectedOwnedCount = 0
		for _, loadout in Config.Loadouts do
			if loadout.Free == true
				or (typeof(loadout.UnlockItemId) == "string" and player:GetAttribute("Owns_" .. loadout.UnlockItemId) == true)
			then
				expectedOwnedCount += 1
			end
		end
		if data.ActiveLoadoutId ~= activeLoadoutId
			or data.PendingLoadoutId ~= pendingLoadoutId
			or data.SelectionState ~= selectionState
			or data.CardCount ~= #Config.Loadouts
			or data.SlotCount ~= #Config.Loadouts
			or data.SlotsReady ~= true
			or data.ActiveButtonCount ~= 1
			or data.PendingButtonCount ~= 1
			or data.OwnedCount ~= expectedOwnedCount
			or data.LockedCount ~= #Config.Loadouts - expectedOwnedCount
			or data.Visible ~= true
		then
			error("Loadout HUD mismatch for " .. player.Name)
		end
	end
	local function verifyViewmodel(player, loadout)
		local profile = RifleViewmodelSpec.ResolveProfile(loadout.ViewmodelProfile)
		if not profile then
			error("Viewmodel profile missing for " .. tostring(loadout.Id))
		end
		local data = waitForCommand(sendCommand(player, "ReadViewmodel", {
			ProfileId = profile.Id,
			WeaponName = profile.WeaponName,
			PartCount = #profile.Parts,
			Silhouette = profile.Silhouette,
		}), 5).Data
		if data.SpecVersion ~= RifleViewmodelSpec.Version
			or data.PartCount ~= #profile.Parts
			or data.BasePartCount ~= #profile.Parts
			or data.ExpectedPartCount ~= #profile.Parts
			or data.PartBudget ~= RifleViewmodelSpec.PartBudget
			or data.RootCount ~= 1
			or data.MuzzleCount ~= 1
			or data.MagazineCount ~= 1
			or data.LeftArmCount ~= 1
			or data.LeftHandCount ~= 1
			or data.ParentIsCamera ~= true
			or data.GuiProfileId ~= profile.Id
		then
			error("Weapon viewmodel runtime contract mismatch for " .. tostring(loadout.Id))
		end
	end
	stageAll()

	testFolder:SetAttribute("Stage", "LOADOUT")
	local shooter = playersByTeam[1]
	local defaultLoadout = Config.LoadoutById[Config.DefaultLoadoutId]
	for _, teamData in Config.Teams do
		local player = playersByTeam[teamData.Id]
		waitUntil("default loadout profile for " .. player.Name, 5, function()
			local character = getCharacter(player)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			return player:GetAttribute("ActiveLoadoutId") == defaultLoadout.Id
				and player:GetAttribute("PendingLoadoutId") == defaultLoadout.Id
				and player:GetAttribute("Ammo") == defaultLoadout.Weapon.MagazineSize
				and player:GetAttribute("ReserveAmmo") == defaultLoadout.Weapon.StartingReserveAmmo
				and humanoid ~= nil
				and humanoid.MaxHealth == defaultLoadout.Player.MaxHealth
				and math.abs(humanoid.WalkSpeed - defaultLoadout.Player.WalkSpeed) <= 0.01
		end)
		verifyViewmodel(player, defaultLoadout)
	end

	local loadoutCharacterBefore = shooter.Character
	local loadoutAmmoBefore = shooter:GetAttribute("Ammo")
	local loadoutReserveBefore = shooter:GetAttribute("ReserveAmmo")
	for _, invalidLoadout in { "UNKNOWN", 7, { Id = "SUPPORT" } } do
		local command = sendCommand(shooter, "RequestLoadout", {
			LoadoutId = invalidLoadout,
		})
		local report = waitForCommand(command, 5)
		if report.Data.ActiveLoadoutId ~= defaultLoadout.Id
			or report.Data.PendingLoadoutId ~= defaultLoadout.Id
			or report.Data.Ammo ~= loadoutAmmoBefore
			or report.Data.ReserveAmmo ~= loadoutReserveBefore
			or shooter.Character ~= loadoutCharacterBefore
		then
			error("Invalid loadout request changed player state")
		end
	end

	local supportLoadout = Config.LoadoutById.SUPPORT
	local marksmanLoadout = Config.LoadoutById.MARKSMAN
	local supportUnlock = Config.Shop.ResolveLoadoutUnlock(supportLoadout.Id)
	local marksmanUnlock = Config.Shop.ResolveLoadoutUnlock(marksmanLoadout.Id)
	if not supportUnlock or not marksmanUnlock then
		error("Weapon unlock catalogue missing")
	end
	local lockedSupport = waitForCommand(sendCommand(shooter, "RequestLoadout", {
		LoadoutId = supportLoadout.Id,
	}), 5).Data
	if lockedSupport.ActiveLoadoutId ~= defaultLoadout.Id
		or lockedSupport.PendingLoadoutId ~= defaultLoadout.Id
		or lockedSupport.LoadoutHud.LastLoadoutCode ~= "LOCKED"
		or lockedSupport.LoadoutHud.LastLoadoutId ~= supportLoadout.Id
		or lockedSupport.LoadoutHud.OwnedCount ~= 1
		or lockedSupport.LoadoutHud.LockedCount ~= 2
	then
		error("Unowned support loadout was not rejected")
	end
	local economyServiceForWeapons = EconomyServiceModule.GetStudioTestInstance()
	local creditsBeforeWeapons = economySnapshot(shooter).Credits
	local ownedBeforeWeapons = shooter:GetAttribute("OwnedItemCount")
	local shopRevisionBeforeWeapons = shooter:GetAttribute("ShopRevision") or 0
	if not economyServiceForWeapons
		or not economyServiceForWeapons:ApplyPersistedCredits(
			shooter,
			creditsBeforeWeapons + supportUnlock.Cost + marksmanUnlock.Cost,
			false
		)
	then
		error("Weapon unlock funding failed")
	end
	for index, unlock in { supportUnlock, marksmanUnlock } do
		local purchase = waitForCommand(sendCommand(shooter, "ShopRequest", {
			Request = { Action = "Purchase", ItemId = unlock.Id, Cost = 0, Credits = 999999 },
		}), 5).Data
		if purchase.Result.Success ~= true
			or purchase.Result.Code ~= "PURCHASED"
			or purchase.OwnsItem ~= true
			or purchase.ShopRevision ~= shopRevisionBeforeWeapons + index
		then
			error("Weapon unlock purchase contract failed: " .. unlock.Id)
		end
		task.wait(0.15)
	end
	if shooter:GetAttribute("Credits") ~= creditsBeforeWeapons
		or shooter:GetAttribute("OwnedItemCount") ~= ownedBeforeWeapons + 2
		or shooter:GetAttribute("Owns_" .. supportUnlock.Id) ~= true
		or shooter:GetAttribute("Owns_" .. marksmanUnlock.Id) ~= true
	then
		error("Weapon unlock ownership or exact credit spend mismatch")
	end
	verifyLoadoutHud(shooter, defaultLoadout.Id, defaultLoadout.Id, "Current")
	print("[TRI-FRONT][MULTI][STAGE_PASS] weapon_unlocks")
	local supportCommand = sendCommand(shooter, "RequestLoadout", {
		LoadoutId = supportLoadout.Id,
		ExpectedPendingId = supportLoadout.Id,
	})
	local supportReport = waitForCommand(supportCommand, 5)
	if supportReport.Data.ActiveLoadoutId ~= defaultLoadout.Id
		or supportReport.Data.PendingLoadoutId ~= supportLoadout.Id
		or supportReport.Data.Ammo ~= loadoutAmmoBefore
		or supportReport.Data.ReserveAmmo ~= loadoutReserveBefore
		or shooter.Character ~= loadoutCharacterBefore
	then
		error("Live loadout selection did not remain queued")
	end
	verifyLoadoutHud(shooter, defaultLoadout.Id, supportLoadout.Id, "Queued")
	shooter:LoadCharacterAsync()
	waitUntil("support loadout respawn", 12, function()
		local character = shooter.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local ready = character ~= nil
			and character ~= loadoutCharacterBefore
			and humanoid ~= nil
			and humanoid.Health == supportLoadout.Player.MaxHealth
			and humanoid.MaxHealth == supportLoadout.Player.MaxHealth
			and math.abs(humanoid.WalkSpeed - supportLoadout.Player.WalkSpeed) <= 0.01
			and math.abs(humanoid.JumpPower - supportLoadout.Player.JumpPower) <= 0.01
			and root ~= nil
			and root:IsA("BasePart")
			and shooter:GetAttribute("ActiveLoadoutId") == supportLoadout.Id
			and shooter:GetAttribute("PendingLoadoutId") == supportLoadout.Id
			and shooter:GetAttribute("Ammo") == supportLoadout.Weapon.MagazineSize
			and shooter:GetAttribute("ReserveAmmo") == supportLoadout.Weapon.StartingReserveAmmo
			and shooter:GetAttribute("AmmoLoadoutId") == supportLoadout.Id
		if character ~= nil and character ~= loadoutCharacterBefore and humanoid ~= nil and root ~= nil and not ready then
			error(string.format(
				"health=%.2f max=%.2f speed=%.2f jump=%.2f active=%s pending=%s ammo=%s reserve=%s ammoLoadout=%s equippedArmor=%s activeArmor=%s root=%s",
				humanoid.Health,
				humanoid.MaxHealth,
				humanoid.WalkSpeed,
				humanoid.JumpPower,
				tostring(shooter:GetAttribute("ActiveLoadoutId")),
				tostring(shooter:GetAttribute("PendingLoadoutId")),
				tostring(shooter:GetAttribute("Ammo")),
				tostring(shooter:GetAttribute("ReserveAmmo")),
				tostring(shooter:GetAttribute("AmmoLoadoutId")),
				tostring(shooter:GetAttribute("EquippedArmorId")),
				tostring(shooter:GetAttribute("ActiveArmorId")),
				tostring(root:IsA("BasePart"))
			))
		end
		return ready
	end)
	verifyLoadoutHud(shooter, supportLoadout.Id, supportLoadout.Id, "Current")
	verifyViewmodel(shooter, supportLoadout)
	stageAll()
	print("[TRI-FRONT][MULTI][STAGE_PASS] loadout")

	testFolder:SetAttribute("Stage", "COMBAT")
	local target = playersByTeam[2]
	positionPlayer(shooter, Vector3.new(0, 305, 35), Vector3.new(0, 305, 0), true)
	local targetCharacter, targetHumanoid, targetRoot = positionPlayer(target, Vector3.new(0, 305, 0), Vector3.new(0, 305, 35), true)
	stagePlayer(3)
	local shooterCharacter = getCharacter(shooter)
	local shooterHead = shooterCharacter:FindFirstChild("Head")
	local targetHead = targetCharacter:FindFirstChild("Head")
	if not shooterHead or not targetHead or not shooterHead:IsA("BasePart") or not targetHead:IsA("BasePart") then
		error("Combat test heads missing")
	end
	local healthBefore = targetHumanoid.Health
	local ammoBefore = shooter:GetAttribute("Ammo")
	local combatEconomyBefore = economySnapshot(shooter)
	local shotVisualObserver = playersByTeam[3]
	local shotVisualBefore = inspectWorldWeapon(shotVisualObserver, shooter, supportLoadout, true)
	local shotSerialBefore = tonumber(shotVisualBefore.ShotSerial)
	shotVisualBefore.BaselineRecoilSerial = tonumber(shotVisualBefore.RecoilSerial)
	shotVisualBefore.BaselineRecoilAnimationCount = tonumber(shotVisualBefore.ControllerRecoilAnimationCount)
	shotVisualBefore.ShooterDamageFeedback = readDamageFeedbackSnapshot(shooter)
	shotVisualBefore.ObserverDamageFeedback = readDamageFeedbackSnapshot(shotVisualObserver)
	if not shotSerialBefore
		or not shotVisualBefore.BaselineRecoilSerial
		or not shotVisualBefore.BaselineRecoilAnimationCount
	then
		error("World weapon shot/motion serial missing before combat")
	end
	shotVisualBefore.MotionCommandId = sendCommand(shotVisualObserver, "ReadWorldWeaponVisual", {
		TargetUserId = shooter.UserId,
		Absent = false,
		ProfileId = supportLoadout.Id,
		ModelCount = 1,
		Visible = true,
		MinimumShotSerial = shotSerialBefore + 1,
		MinimumRecoilSerial = shotVisualBefore.BaselineRecoilSerial + 1,
		MinimumRecoilAlpha = 0.05,
	})
	shotVisualBefore.DamageFeedback = beginDamageFeedbackCapture(
		target,
		shooter,
		supportLoadout.Id
	)
	local fireCommand = sendCommand(shooter, "FireRifleBurst", {
		Direction = (targetRoot.Position - shooterHead.Position).Unit,
		WeaponType = supportLoadout.Id,
		Shots = 2,
		Spacing = 0,
		ObserveSeconds = 0.3,
	})
	local fireReport = waitForCommand(fireCommand, 5)
	waitUntil("enemy rifle damage", 5, function()
		return targetHumanoid.Health < healthBefore
	end)
	if math.abs((healthBefore - targetHumanoid.Health) - supportLoadout.Weapon.Damage) > 0.01 then
		error("Support weapon body damage mismatch")
	end
	if typeof(ammoBefore) ~= "number" or shooter:GetAttribute("Ammo") ~= ammoBefore - 1 then
		error("Support fire-rate gate did not accept exactly one immediate shot")
	end
	if fireReport.Data.ShotFXCount ~= 1 or fireReport.Data.HitConfirmCount ~= 1 or fireReport.Data.Killed == true then
		error("Support immediate burst feedback mismatch")
	end
	verifyDamageFeedbackCapture(
		shotVisualBefore.DamageFeedback,
		healthBefore,
		targetHumanoid
	)
	verifyDamageFeedbackIsolation(shooter, shotVisualBefore.ShooterDamageFeedback)
	verifyDamageFeedbackIsolation(
		shotVisualObserver,
		shotVisualBefore.ObserverDamageFeedback
	)
	local shotVisualAfter = waitForCommand(shotVisualBefore.MotionCommandId, 7).Data
	if shotVisualAfter.ShotSerial ~= shotSerialBefore + 1
		or shotVisualAfter.RecoilSerial ~= shotVisualBefore.BaselineRecoilSerial + 1
		or shotVisualAfter.ControllerRecoilAnimationCount
			~= shotVisualBefore.BaselineRecoilAnimationCount + 1
		or shotVisualAfter.MotionActive ~= true
		or (tonumber(shotVisualAfter.RecoilAlpha) or 0) < 0.05
		or shotVisualAfter.LastShotShooterUserId ~= shooter.UserId
		or shotVisualAfter.LastShotWeaponType ~= supportLoadout.Id
		or shotVisualAfter.LastShotUsedMuzzleOrigin ~= true
		or typeof(shotVisualAfter.LastShotOriginOffset) ~= "number"
		or shotVisualAfter.LastShotOriginOffset < 0
		or shotVisualAfter.LastShotOriginOffset > Config.WorldWeaponVisual.ShotVisual.MaximumServerOriginOffset
		or shotVisualAfter.ControllerLastShotShooterUserId ~= shooter.UserId
		or shotVisualAfter.ControllerLastShotWeaponType ~= supportLoadout.Id
	then
		error("World weapon accepted-shot identity or muzzle presentation mismatch")
	end
	task.wait(supportLoadout.Weapon.FireInterval + 0.08)
	targetHumanoid.Health = targetHumanoid.MaxHealth
	local secondHealthBefore = targetHumanoid.Health
	local secondFireCommand = sendCommand(shooter, "FireRifleBurst", {
		Direction = (targetRoot.Position - shooterHead.Position).Unit,
		WeaponType = supportLoadout.Id,
		Shots = 1,
		ObserveSeconds = 0.3,
	})
	local secondFireReport = waitForCommand(secondFireCommand, 5)
	local secondResolvedDamage = secondFireReport.Data.DamageFalloff
		and secondFireReport.Data.DamageFalloff.ResolvedDamage
	if secondHealthBefore - targetHumanoid.Health <= 0
		or typeof(secondResolvedDamage) ~= "number"
		or math.abs(secondResolvedDamage - supportLoadout.Weapon.Damage) > 0.01
		or shooter:GetAttribute("Ammo") ~= ammoBefore - 2
		or secondFireReport.Data.ShotFXCount ~= 1
		or secondFireReport.Data.HitConfirmCount ~= 1
		or secondFireReport.Data.Killed == true
	then
		error(string.format(
			"Support post-cooldown shot mismatch netDamage=%.3f resolvedDamage=%s expected=%.3f ammo=%s expectedAmmo=%s shotFx=%s hitConfirm=%s killed=%s requestCode=%s",
			secondHealthBefore - targetHumanoid.Health,
			tostring(secondResolvedDamage),
			supportLoadout.Weapon.Damage,
			tostring(shooter:GetAttribute("Ammo")),
			tostring(ammoBefore - 2),
			tostring(secondFireReport.Data.ShotFXCount),
			tostring(secondFireReport.Data.HitConfirmCount),
			tostring(secondFireReport.Data.Killed),
			tostring(secondFireReport.Data.ShotRequest and secondFireReport.Data.ShotRequest.LastCode)
		))
	end
	do
		local reloadCommand = sendCommand(shooter, "ReloadRifle", {})
		local reloadMotionCommand = sendCommand(shotVisualObserver, "ReadWorldWeaponVisual", {
			TargetUserId = shooter.UserId,
			Absent = false,
			ProfileId = supportLoadout.Id,
			ModelCount = 1,
			Visible = true,
			MinimumRecoilSerial = shotVisualBefore.BaselineRecoilSerial + 2,
			Reloading = true,
			MinimumReloadAlpha = 0.5,
			MaximumSupportPoseWeight = 0.29,
		})
		local reloadMotion = waitForCommand(reloadMotionCommand, 5).Data
		local reloadReport = waitForCommand(reloadCommand, 7)
		if reloadReport.Data.Ammo ~= supportLoadout.Weapon.MagazineSize
			or reloadReport.Data.ReserveAmmo ~= supportLoadout.Weapon.StartingReserveAmmo - 2
		then
			error("Support weapon reload transfer mismatch")
		end
		if reloadMotion.RecoilSerial ~= shotVisualBefore.BaselineRecoilSerial + 2
			or reloadMotion.ControllerRecoilAnimationCount
				~= shotVisualBefore.BaselineRecoilAnimationCount + 2
			or reloadMotion.Reloading ~= true
			or reloadMotion.TargetReloading ~= true
			or reloadMotion.MotionActive ~= true
			or (tonumber(reloadMotion.ReloadAlpha) or 0) < 0.5
			or reloadMotion.MagazineAlpha ~= reloadMotion.ReloadAlpha
			or (tonumber(reloadMotion.ControllerActiveReloadCount) or 0) < 1
			or typeof(reloadMotion.SupportPoseWeight) ~= "number"
			or reloadMotion.SupportPoseWeight >= reloadMotion.SupportPoseBaseWeight
			or math.abs(reloadMotion.SupportControlWeight - reloadMotion.SupportPoseWeight) > 0.001
			or reloadMotion.SupportControlEnabled ~= reloadMotion.SupportPoseActive
		then
			error("World weapon replicated reload motion mismatch")
		end
		local reloadSettled = waitForCommand(sendCommand(shotVisualObserver, "ReadWorldWeaponVisual", {
			TargetUserId = shooter.UserId,
			Absent = false,
			ProfileId = supportLoadout.Id,
			ModelCount = 1,
			Visible = true,
			MinimumRecoilSerial = shotVisualBefore.BaselineRecoilSerial + 2,
			Reloading = false,
			MaximumReloadAlpha = 0.01,
			SupportPoseActive = true,
			MinimumSupportPoseWeight = 0.7,
		}), 5).Data
		if reloadSettled.Reloading ~= false
			or reloadSettled.TargetReloading ~= false
			or (tonumber(reloadSettled.ReloadAlpha) or math.huge) > 0.01
			or (tonumber(reloadSettled.MagazineAlpha) or math.huge) > 0.01
			or math.abs(reloadSettled.SupportPoseWeight - reloadSettled.SupportPoseBaseWeight) > 0.001
			or reloadSettled.SupportControlEnabled ~= true
			or math.abs(reloadSettled.SupportControlWeight - reloadSettled.SupportPoseWeight) > 0.001
		then
			error("World weapon reload motion did not settle")
		end
		testFolder:SetAttribute("WorldWeaponMotionReady", true)
		testFolder:SetAttribute("WorldWeaponMotionVersion", Config.WorldWeaponVisual.Motion.Version)
		testFolder:SetAttribute("WorldWeaponRecoilSerial", reloadSettled.RecoilSerial)
		testFolder:SetAttribute("WorldWeaponReloadPeakAlpha", reloadMotion.ReloadAlpha)
		testFolder:SetAttribute("WorldWeaponSupportPoseReady", true)
		testFolder:SetAttribute("WorldWeaponSupportPoseVersion", Config.WorldWeaponVisual.SupportPose.Version)
		print("[TRI-FRONT][MULTI][STAGE_PASS] world_weapon_motion recoil_reload")
		print("[TRI-FRONT][MULTI][STAGE_PASS] world_weapon_support_pose reload_release_restore")
	end
	do
		local blockedDirection = (targetRoot.Position - shooterHead.Position).Unit
		local muzzleBlocker = Instance.new("Part")
		muzzleBlocker.Name = "CombatMuzzleBlocker"
		muzzleBlocker.Size = Vector3.new(6, 6, 0.18)
		muzzleBlocker.CFrame = CFrame.lookAt(
			shooterHead.Position + blockedDirection * 0.75,
			shooterHead.Position + blockedDirection * 2
		)
		muzzleBlocker.Anchored = true
		muzzleBlocker.CanCollide = false
		muzzleBlocker.CanTouch = false
		muzzleBlocker.CanQuery = true
		muzzleBlocker.Transparency = 1
		muzzleBlocker.Parent = platform
		targetHumanoid.Health = targetHumanoid.MaxHealth
		local blockedHealthBefore = targetHumanoid.Health
		local blockedAmmoBefore = shooter:GetAttribute("Ammo")
		local blockedCommand = sendCommand(shooter, "FireRifleBurst", {
			Direction = blockedDirection,
			WeaponType = supportLoadout.Id,
			Shots = 1,
			ObserveSeconds = 0.3,
		})
		local blockedReport = waitForCommand(blockedCommand, 5).Data
		muzzleBlocker:Destroy()
		if typeof(blockedAmmoBefore) ~= "number"
			or shooter:GetAttribute("Ammo") ~= blockedAmmoBefore - 1
			or targetHumanoid.Health ~= blockedHealthBefore
			or blockedReport.ShotFXCount ~= 1
			or blockedReport.HitConfirmCount ~= 0
		then
			error("Rifle muzzle-origin wall guard failed")
		end
	end
	targetHumanoid.Health = targetHumanoid.MaxHealth
	expectEconomyDelta(shooter, combatEconomyBefore, {}, 0, 0, "nonlethal combat")
	print("[TRI-FRONT][MULTI][STAGE_PASS] combat damage_feedback replicated_hit direction=server_target")

	testFolder:SetAttribute("Stage", "LAG_COMPENSATION_SHADOW")
	do
		local lagService = LagCompensationServiceModule.GetStudioTestInstance()
		if not lagService then
			error("Lag compensation shadow test service unavailable")
		end

		task.wait(supportLoadout.Weapon.FireInterval + 0.08)
		local lagShooterCharacter, _, lagShooterRoot = positionPlayer(
			shooter,
			Vector3.new(0, 305, 35),
			Vector3.new(0, 305, 0),
			true
		)
		local lagTargetCharacter, lagTargetHumanoid, lagTargetRoot = positionPlayer(
			target,
			Vector3.new(0, 305, 0),
			Vector3.new(0, 305, 35),
			true
		)
		stagePlayer(3)
		local lagShooterHead = lagShooterCharacter:FindFirstChild("Head")
		if not lagShooterHead or not lagShooterHead:IsA("BasePart") then
			error("Lag compensation shooter head missing")
		end

		local historyPair = waitUntil("stationary lag compensation history", 4, function()
			local shooterHistory = lagService:GetHistorySnapshot(shooter)
			local targetHistory = lagService:GetHistorySnapshot(target)
			if shooterHistory
				and targetHistory
				and #shooterHistory.Samples >= 4
				and #targetHistory.Samples >= 4
			then
				return { Shooter = shooterHistory, Target = targetHistory }
			end
			return nil
		end)
		local historicalTarget = historyPair.Target.Samples[#historyPair.Target.Samples - 2]
		if not historicalTarget
			or historicalTarget.Character ~= lagTargetCharacter
			or (historicalTarget.HeadPosition - lagTargetCharacter.Head.Position).Magnitude > 1
		then
			error("Lag compensation historical target sample invalid")
		end

		local targetPivotBefore = lagTargetCharacter:GetPivot()
		local targetAnchoredBefore = lagTargetRoot.Anchored
		local targetHealthBeforeLag = lagTargetHumanoid.Health
		local targetLastDamageBeforeLag = target:GetAttribute("LastDamageAt")
		local shooterAmmoBeforeLag = shooter:GetAttribute("Ammo")
		local shooterReserveBeforeLag = shooter:GetAttribute("ReserveAmmo")
		local shooterReloadingBeforeLag = shooter:GetAttribute("Reloading")
		local economyBeforeLag = {
			[1] = economySnapshot(playersByTeam[1]),
			[2] = economySnapshot(playersByTeam[2]),
			[3] = economySnapshot(playersByTeam[3]),
		}
		local shooterLagBefore = lagService:GetSnapshot(shooter)
		local targetLagBefore = lagService:GetSnapshot(target)
		local observerLagBefore = lagService:GetSnapshot(playersByTeam[3])
		if not shooterLagBefore or not targetLagBefore or not observerLagBefore or typeof(shooterAmmoBeforeLag) ~= "number" then
			error("Lag compensation baseline telemetry missing")
		end
		local evaluationTotalBeforeLag = tonumber(gameState:GetAttribute("LagCompensationEvaluationTotal")) or 0
		local shadowTotalBeforeLag = tonumber(gameState:GetAttribute("LagCompensationShadowCandidateTotal")) or 0
		local matchTotalBeforeLag = tonumber(gameState:GetAttribute("LagCompensationMatchTotal")) or 0
		local errorTotalBeforeLag = tonumber(gameState:GetAttribute("LagCompensationErrorTotal")) or 0
		local gameRevisionBeforeLag = tonumber(gameState:GetAttribute("LagCompensationRevision")) or 0

		local stageOk, stageFailure = xpcall(function()
			positionPlayer(target, Vector3.new(18, 305, 0), Vector3.new(18, 305, 35), true)
			waitUntil("moved lag compensation history", 3, function()
				local history = lagService:GetHistorySnapshot(target)
				local latest = history and history.Samples[#history.Samples]
				return latest
					and latest.ServerTime > historicalTarget.ServerTime
					and (latest.HeadPosition - historicalTarget.HeadPosition).Magnitude >= 15
			end)
			waitUntil("lag compensation rewind minimum age", 2, function()
				local age = Workspace:GetServerTimeNow() - historicalTarget.ServerTime
				if age > 0.38 then
					error("Lag compensation historical sample aged out before request")
				end
				return age >= 0.22
			end)

			local historicalDirection = (historicalTarget.HeadPosition - lagShooterHead.Position).Unit
			local currentParams = RaycastParams.new()
			currentParams.FilterType = Enum.RaycastFilterType.Exclude
			currentParams.FilterDescendantsInstances = { lagShooterCharacter }
			currentParams.IgnoreWater = true
			local currentResult = Workspace:Raycast(
				lagShooterHead.Position,
				historicalDirection * supportLoadout.Weapon.Range,
				currentParams
			)
			if currentResult and currentResult.Instance:IsDescendantOf(lagTargetCharacter) then
				error("Lag compensation scene did not create a current-authority miss")
			end

			local report = waitForCommand(sendCommand(shooter, "FireRifleBurst", {
				Direction = historicalDirection,
				WeaponType = supportLoadout.Id,
				Shots = 1,
				Spacing = 0,
				ObserveSeconds = 0.3,
				ClientServerTime = historicalTarget.ServerTime,
				ExpectedLagRevision = shooterLagBefore.Revision,
			}), 5).Data
			local shooterLagAfter = waitUntil("lag compensation shadow telemetry", 3, function()
				local snapshot = lagService:GetSnapshot(shooter)
				return if snapshot and snapshot.Revision == shooterLagBefore.Revision + 1 then snapshot else nil
			end)

			if report.ShotFXCount ~= 1
				or report.HitConfirmCount ~= 0
				or report.Killed ~= false
				or report.ClientServerTime ~= historicalTarget.ServerTime
				or not report.ShotRequest
				or report.ShotRequest.Code ~= Config.InfantryShotRequest.Codes.ACCEPTED
				or not report.LagCompensation
				or report.LagCompensation.Code ~= Config.LagCompensation.Codes.SHADOW_HIT
				or report.LagCompensation.Applied ~= false
			then
				error("Lag compensation client shadow report mismatch "
					.. HttpService:JSONEncode({
						shotFx = report.ShotFXCount,
						hitConfirm = report.HitConfirmCount,
						killed = report.Killed,
						clientServerTime = report.ClientServerTime,
						expectedClientServerTime = historicalTarget.ServerTime,
						requestCode = report.ShotRequest and report.ShotRequest.Code,
						lagCode = report.LagCompensation and report.LagCompensation.Code,
						lagApplied = report.LagCompensation and report.LagCompensation.Applied,
						lagRevision = report.LagCompensation and report.LagCompensation.Revision,
					}))
			end
			if lagTargetHumanoid.Health ~= targetHealthBeforeLag
				or target:GetAttribute("LastDamageAt") ~= targetLastDamageBeforeLag
				or shooter:GetAttribute("Ammo") ~= shooterAmmoBeforeLag - 1
			then
				error("Lag compensation shadow observation changed gameplay authority")
			end
			if shooterLagAfter.Code ~= Config.LagCompensation.Codes.SHADOW_HIT
				or shooterLagAfter.CandidateUserId ~= math.max(1, math.abs(target.UserId))
				or shooterLagAfter.CurrentUserId ~= 0
				or shooterLagAfter.Applied ~= false
				or shooterLagAfter.EvaluationCount ~= shooterLagBefore.EvaluationCount + 1
				or shooterLagAfter.ShadowCandidateCount ~= shooterLagBefore.ShadowCandidateCount + 1
				or shooterLagAfter.MatchCount ~= shooterLagBefore.MatchCount
				or shooterLagAfter.CandidateDistance <= 0
				or (shooterLagAfter.CandidatePart ~= "Head" and shooterLagAfter.CandidatePart ~= "Body")
				or shooterLagAfter.ShotAgeSeconds < 0.2
				or shooterLagAfter.ShotAgeSeconds > Config.LagCompensation.MaximumRewindSeconds
			then
				error("Lag compensation server shadow candidate mismatch")
			end
			local targetLagAfter = lagService:GetSnapshot(target)
			local observerLagAfter = lagService:GetSnapshot(playersByTeam[3])
			if not targetLagAfter
				or not observerLagAfter
				or targetLagAfter.Revision ~= targetLagBefore.Revision
				or observerLagAfter.Revision ~= observerLagBefore.Revision
			then
				error("Lag compensation telemetry leaked to non-shooters")
			end
			if gameState:GetAttribute("LagCompensationEvaluationTotal") ~= evaluationTotalBeforeLag + 1
				or gameState:GetAttribute("LagCompensationShadowCandidateTotal") ~= shadowTotalBeforeLag + 1
				or gameState:GetAttribute("LagCompensationMatchTotal") ~= matchTotalBeforeLag
				or gameState:GetAttribute("LagCompensationErrorTotal") ~= errorTotalBeforeLag
				or gameState:GetAttribute("LagCompensationRevision") ~= gameRevisionBeforeLag + 1
				or gameState:GetAttribute("LagCompensationLastUserId") ~= shooter.UserId
				or gameState:GetAttribute("LagCompensationLastCandidateUserId")
					~= math.max(1, math.abs(target.UserId))
				or gameState:GetAttribute("LagCompensationLastCode") ~= Config.LagCompensation.Codes.SHADOW_HIT
				or gameState:GetAttribute("LagCompensationApplied") ~= false
			then
				error("Lag compensation game-state telemetry mismatch")
			end
			for teamId = 1, 3 do
				expectEconomyDelta(playersByTeam[teamId], economyBeforeLag[teamId], {}, 0, 0, "lag compensation shadow")
			end
		end, debug.traceback)

		if lagTargetCharacter.Parent then
			lagTargetCharacter:PivotTo(targetPivotBefore)
			lagTargetRoot.Anchored = targetAnchoredBefore
			lagTargetHumanoid.Health = targetHealthBeforeLag
		end
		target:SetAttribute("LastDamageAt", targetLastDamageBeforeLag)
		shooter:SetAttribute("Ammo", shooterAmmoBeforeLag)
		shooter:SetAttribute("ReserveAmmo", shooterReserveBeforeLag)
		shooter:SetAttribute("Reloading", shooterReloadingBeforeLag)
		lagService:ResetRound()
		task.wait(math.max(supportLoadout.Weapon.FireInterval + 0.08, Config.LagCompensation.SampleIntervalSeconds * 2))
		if not stageOk then
			error(stageFailure)
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] lag_compensation shadow_only")
	end

	testFolder:SetAttribute("Stage", "SPOTTING")
	local spotKiller = shooter
	local spotTarget = playersByTeam[2]
	local spotter = playersByTeam[3]
	local originalSpotterTeam = spotter.Team
	local originalSpotterFactionId = spotter:GetAttribute("FactionId")
	spotter.Team = spotKiller.Team
	spotter:SetAttribute("FactionId", spotKiller:GetAttribute("FactionId"))
	local spotterCharacter, _, _ = positionPlayer(
		spotter,
		Vector3.new(-18, 305, 38),
		Vector3.new(0, 305, 0),
		true
	)
	local _, _, spotKillerRoot = positionPlayer(
		spotKiller,
		Vector3.new(18, 305, 38),
		Vector3.new(0, 305, 0),
		true
	)
	local spotTargetCharacterBefore = spotTarget.Character
	local _, spotTargetHumanoid, spotTargetRoot = positionPlayer(
		spotTarget,
		Vector3.new(0, 305, 0),
		Vector3.new(0, 305, 38),
		true
	)
	local spotterHead = spotterCharacter:FindFirstChild("Head")
	local spotKillerCharacter = getCharacter(spotKiller)
	local spotKillerHead = spotKillerCharacter:FindFirstChild("Head")
	if not spotterHead
		or not spotterHead:IsA("BasePart")
		or not spotKillerHead
		or not spotKillerHead:IsA("BasePart")
	then
		error("Spotting test heads missing")
	end
	local playerSpotKey = Config.Spotting.TargetKey(Config.Spotting.TargetTypes.PLAYER, spotTarget.UserId)
	if not playerSpotKey then
		error("Player spot key missing")
	end

	local lineOfSightBlocker = Instance.new("Part")
	lineOfSightBlocker.Name = "SpotLineOfSightBlocker"
	lineOfSightBlocker.Size = Vector3.new(14, 12, 2)
	lineOfSightBlocker.CFrame = CFrame.lookAt(spotterHead.Position:Lerp(spotTargetRoot.Position, 0.5), spotTargetRoot.Position)
	lineOfSightBlocker.Anchored = true
	lineOfSightBlocker.CanCollide = false
	lineOfSightBlocker.CanTouch = false
	lineOfSightBlocker.CanQuery = true
	lineOfSightBlocker.Transparency = 1
	lineOfSightBlocker.Parent = platform
	local blockedSpotCommand = sendCommand(spotter, "RequestSpot", {
		Direction = (spotTargetRoot.Position - spotterHead.Position).Unit,
		ExpectedCode = "NO_TARGET",
		ExpectedActiveCount = 0,
	})
	local blockedSpot = waitForCommand(blockedSpotCommand, 5).Data
	lineOfSightBlocker:Destroy()
	if blockedSpot.Code ~= "NO_TARGET"
		or blockedSpot.TargetKey ~= ""
		or blockedSpot.Hud.ActiveCount ~= 0
	then
		error("Spot line-of-sight rejection mismatch")
	end
	task.wait(Config.Spotting.CooldownSeconds + 0.12)

	local spotCommand = sendCommand(spotter, "RequestSpot", {
		Direction = (spotTargetRoot.Position - spotterHead.Position).Unit,
		ExpectedCode = "SPOTTED",
		ExpectedTargetKey = playerSpotKey,
		ExpectedActiveCount = 1,
	})
	local spotResult = waitForCommand(spotCommand, 5).Data
	if spotResult.Code ~= "SPOTTED"
		or spotResult.TargetType ~= Config.Spotting.TargetTypes.PLAYER
		or spotResult.Hud.TargetKeys[playerSpotKey] ~= true
	then
		error("Enemy infantry spot registration mismatch")
	end
	local killerSpotHud = waitForCommand(sendCommand(spotKiller, "ReadSpotHud", {
		ActiveCount = 1,
		MarkerCount = 1,
		TargetKey = playerSpotKey,
		TargetPresent = true,
		TargetType = Config.Spotting.TargetTypes.PLAYER,
	}), 5).Data
	local enemySpotHud = waitForCommand(sendCommand(spotTarget, "ReadSpotHud", {
		ActiveCount = 0,
		MarkerCount = 0,
		TargetKey = playerSpotKey,
		TargetPresent = false,
	}), 5).Data
	if killerSpotHud.TargetKeys[playerSpotKey] ~= true or enemySpotHud.TargetKeys[playerSpotKey] == true then
		error("Spot marker team visibility mismatch")
	end
	local cooldownSpot = waitForCommand(sendCommand(spotter, "RequestSpot", {
		Direction = (spotTargetRoot.Position - spotterHead.Position).Unit,
		ExpectedCode = "COOLDOWN",
		ExpectedActiveCount = 1,
	}), 5).Data
	if cooldownSpot.Code ~= "COOLDOWN" or (cooldownSpot.CooldownRemaining or 0) <= 0 then
		error("Spot anti-spam cooldown mismatch")
	end

	local killerEconomyBeforeSpot = economySnapshot(spotKiller)
	local spotterEconomyBefore = economySnapshot(spotter)
	local targetEconomyBeforeSpot = economySnapshot(spotTarget)
	spotTargetHumanoid.Health = 1
	local lethalSpotCommand = sendCommand(spotKiller, "FireRifleBurst", {
		Direction = (spotTargetRoot.Position - spotKillerHead.Position).Unit,
		WeaponType = supportLoadout.Id,
		Shots = 1,
		ObserveSeconds = 0.35,
	})
	local lethalSpotReport = waitForCommand(lethalSpotCommand, 6).Data
	waitUntil("spot assist reward", 5, function()
		return spotTargetHumanoid.Health <= 0
			and spotKiller:GetAttribute("Kills") == killerEconomyBeforeSpot.Kills + 1
			and spotter:GetAttribute("RewardSerial") == spotterEconomyBefore.RewardSerial + 1
			and spotter:GetAttribute("LastRewardId") == "SPOT_ASSIST"
			and spotTarget:GetAttribute("Deaths") == targetEconomyBeforeSpot.Deaths + 1
	end)
	if lethalSpotReport.Killed ~= true then
		error("Spotted target lethal feedback mismatch")
	end
	expectEconomyDelta(spotKiller, killerEconomyBeforeSpot, { "ELIMINATION" }, 1, 0, "spotted target elimination")
	expectEconomyDelta(spotter, spotterEconomyBefore, { "SPOT_ASSIST" }, 0, 0, "spot assist")
	expectEconomyDelta(spotTarget, targetEconomyBeforeSpot, {}, 0, 1, "spotted target victim")
	local expectedKillSerial = gameState:GetAttribute("KillFeedLastSerial")
	if typeof(expectedKillSerial) ~= "number" or expectedKillSerial < 1 then
		error("Kill feed server serial missing")
	end
	for _, observer in { spotter, spotKiller, spotTarget } do
		local feed = waitForCommand(sendCommand(observer, "ReadKillFeed", {
			LastSerial = expectedKillSerial,
			LastSourceId = supportLoadout.Id,
			LastAttackerUserId = spotKiller.UserId,
			LastVictimUserId = spotTarget.UserId,
			MinimumEntryCount = 1,
		}), 6).Data
		if feed.Ready ~= true
			or feed.Version ~= Config.KillFeed.Version
			or feed.EntryCount ~= feed.RowCount
			or (feed.EntryCount or 0) > Config.KillFeed.MaxVisible
			or feed.NoOverflow ~= true
			or feed.TextFits ~= true
			or feed.CenterSafe ~= true
		then
			error("Three-client kill feed HUD contract mismatch")
		end
	end
	for _, observer in { spotter, spotKiller, spotTarget } do
		waitForCommand(sendCommand(observer, "ReadSpotHud", {
			ActiveCount = 0,
			MarkerCount = 0,
			TargetKey = playerSpotKey,
			TargetPresent = false,
		}), 5)
	end

	local vehicleServiceForSpot = VehicleServiceModule.GetStudioTestInstance()
	local spotService = SpotServiceModule.GetStudioTestInstance()
	local spottedVehicle = findVehicle(runtime, "Tank", 2)
	if not vehicleServiceForSpot or not spotService or not spottedVehicle or not spottedVehicle.PrimaryPart then
		error("Vehicle spotting test services or target missing")
	end
	local spottedVehicleId = spottedVehicle:GetAttribute("VehicleId")
	local spottedVehicleHealth = spottedVehicle:GetAttribute("Health")
	if typeof(spottedVehicleId) ~= "string" or typeof(spottedVehicleHealth) ~= "number" then
		error("Vehicle spotting target metadata missing")
	end
	local spottedVehicleOriginalCFrame = spottedVehicle:GetPivot()
	local spottedVehicleCFrame = CFrame.lookAt(Vector3.new(0, 306, -62), Vector3.new(0, 306, -42))
	if not vehicleServiceForSpot:SetStudioTestVehicleState(spottedVehicleId, spottedVehicleCFrame, spottedVehicleHealth) then
		error("Vehicle spotting target could not be staged")
	end
	task.wait(Config.Spotting.CooldownSeconds + 0.12)
	local stagedSpotterCharacter = getCharacter(spotter)
	local stagedSpotterHead = stagedSpotterCharacter:FindFirstChild("Head")
	positionPlayer(spotter, Vector3.new(0, 305, -18), spottedVehicle.PrimaryPart.Position, true)
	positionPlayer(spotKiller, Vector3.new(20, 305, -18), spottedVehicle.PrimaryPart.Position, true)
	stagedSpotterCharacter = getCharacter(spotter)
	stagedSpotterHead = stagedSpotterCharacter:FindFirstChild("Head")
	if not stagedSpotterHead or not stagedSpotterHead:IsA("BasePart") then
		error("Vehicle spotting head missing")
	end
	local vehicleSpotKey = Config.Spotting.TargetKey(Config.Spotting.TargetTypes.VEHICLE, spottedVehicleId)
	if not vehicleSpotKey then
		error("Vehicle spot key missing")
	end
	local vehicleSpotEconomyBefore = economySnapshot(spotter)
	local vehicleSpot = waitForCommand(sendCommand(spotter, "RequestSpot", {
		Direction = (spottedVehicle.PrimaryPart.Position - stagedSpotterHead.Position).Unit,
		ExpectedCode = "SPOTTED",
		ExpectedTargetKey = vehicleSpotKey,
		ExpectedActiveCount = 1,
	}), 5).Data
	if vehicleSpot.TargetType ~= Config.Spotting.TargetTypes.VEHICLE then
		error("Enemy vehicle spot registration mismatch")
	end
	waitForCommand(sendCommand(spotKiller, "ReadSpotHud", {
		ActiveCount = 1,
		MarkerCount = 1,
		TargetKey = vehicleSpotKey,
		TargetPresent = true,
		TargetType = Config.Spotting.TargetTypes.VEHICLE,
	}), 5)
	waitForCommand(sendCommand(spotTarget, "ReadSpotHud", {
		ActiveCount = 0,
		MarkerCount = 0,
		TargetKey = vehicleSpotKey,
		TargetPresent = false,
	}), 5)
	if not spotService:ClearStudioTestTarget(Config.Spotting.TargetTypes.VEHICLE, spottedVehicleId) then
		error("Vehicle spot cleanup gate rejected exact smoke protocol")
	end
	for _, observer in { spotter, spotKiller } do
		waitForCommand(sendCommand(observer, "ReadSpotHud", {
			ActiveCount = 0,
			MarkerCount = 0,
			TargetKey = vehicleSpotKey,
			TargetPresent = false,
		}), 5)
	end
	expectEconomyDelta(spotter, vehicleSpotEconomyBefore, {}, 0, 0, "vehicle spot cleanup")
	if not vehicleServiceForSpot:SetStudioTestVehicleState(spottedVehicleId, spottedVehicleOriginalCFrame, spottedVehicleHealth) then
		error("Vehicle spotting target could not be restored")
	end

	spotter.Team = originalSpotterTeam
	spotter:SetAttribute("FactionId", originalSpotterFactionId)
	waitUntil("spotted target respawn", Players.RespawnTime + 8, function()
		local character = spotTarget.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return character ~= nil and character ~= spotTargetCharacterBefore and humanoid ~= nil and humanoid.Health > 0
	end)
	stageAll()
	print("[TRI-FRONT][MULTI][STAGE_PASS] spotting")

	do
	testFolder:SetAttribute("Stage", "REVIVE")
	local reviveShooter = playersByTeam[1]
	local reviveTarget = playersByTeam[2]
	local reviver = playersByTeam[3]
	local originalReviverTeam = reviver.Team
	local originalReviverFactionId = reviver:GetAttribute("FactionId")
	reviver.Team = reviveTarget.Team
	reviver:SetAttribute("FactionId", reviveTarget:GetAttribute("FactionId"))
	waitUntil("temporary squad rebalance", 4, function()
		local targetKey = reviveTarget:GetAttribute("SquadKey")
		return typeof(targetKey) == "string"
			and targetKey ~= ""
			and reviver:GetAttribute("SquadKey") == targetKey
			and reviver:GetAttribute("SquadSlot") ~= reviveTarget:GetAttribute("SquadSlot")
	end)
	local _, _, reviveShooterRoot = positionPlayer(reviveShooter, Vector3.new(0, 305, 32), Vector3.new(0, 305, 0), true)
	local _, reviveTargetHumanoid, reviveTargetRoot = positionPlayer(reviveTarget, Vector3.new(0, 305, 0), Vector3.new(0, 305, 32), true)
	local _, _, reviverRoot = positionPlayer(reviver, Vector3.new(14, 305, 0), Vector3.new(0, 305, 0), true)
	local reviveShooterCharacter = getCharacter(reviveShooter)
	local reviveShooterHead = reviveShooterCharacter:FindFirstChild("Head")
	if not reviveShooterHead or not reviveShooterHead:IsA("BasePart") then
		error("Revive shooter head missing")
	end
	local squadState = waitForCommand(sendCommand(reviveTarget, "ReadSquadState", {}), 5).Data
	local squadAllyMarker = waitForCommand(sendCommand(reviveTarget, "ReadSquadMarker", {
		TargetUserId = reviver.UserId,
		Present = true,
	}), 5).Data
	local squadEnemyMarker = waitForCommand(sendCommand(reviveShooter, "ReadSquadMarker", {
		TargetUserId = reviver.UserId,
		Present = false,
	}), 5).Data
	if squadState.Key ~= reviveTarget:GetAttribute("SquadKey")
		or string.find(squadState.Text, squadState.Key, 1, true) == nil
		or squadAllyMarker.Present ~= true
		or (tonumber(squadAllyMarker.Distance) or 0) <= 0
		or squadEnemyMarker.Present ~= false
	then
		error("Squad assignment, HUD, or marker visibility mismatch")
	end
	local enemyRejectedDeploy = waitForCommand(sendCommand(reviveTarget, "RequestSquadDeploy", {
		TargetUserId = reviver.UserId,
		ExpectedStatus = "ENEMY_NEARBY",
	}), 5).Data
	if enemyRejectedDeploy.Status ~= "ENEMY_NEARBY" or enemyRejectedDeploy.TargetUserId ~= 0 then
		error("Enemy-proximity squad deploy rejection mismatch")
	end
	reviveShooterCharacter:PivotTo(CFrame.lookAt(Vector3.new(0, 305, 100), Vector3.new(0, 305, 0)))
	task.wait(Config.Squad.Deploy.RequestCooldownSeconds + 0.08)
	reviver:SetAttribute("LastDamageAt", os.clock())
	local combatRejectedDeploy = waitForCommand(sendCommand(reviveTarget, "RequestSquadDeploy", {
		TargetUserId = reviver.UserId,
		ExpectedStatus = "TARGET_UNDER_FIRE",
	}), 5).Data
	if combatRejectedDeploy.Status ~= "TARGET_UNDER_FIRE" or combatRejectedDeploy.TargetUserId ~= 0 then
		error("Under-fire squad deploy rejection mismatch")
	end
	reviver:SetAttribute("LastDamageAt", 0)
	task.wait(Config.Squad.Deploy.RequestCooldownSeconds + 0.08)
	local selectedDeploy = waitForCommand(sendCommand(reviveTarget, "RequestSquadDeploy", {
		TargetUserId = reviver.UserId,
		ExpectedStatus = "SELECTED",
	}), 5).Data
	if selectedDeploy.Status ~= "SELECTED" or selectedDeploy.TargetUserId ~= reviver.UserId then
		error("Eligible squad deploy selection mismatch")
	end
	local shooterBeforeRevive = economySnapshot(reviveShooter)
	local reviverBefore = economySnapshot(reviver)
	local targetBeforeRevive = economySnapshot(reviveTarget)
	reviveTargetRoot.Anchored = false
	reviveTargetRoot.AssemblyLinearVelocity = Vector3.zero
	reviveTargetRoot.AssemblyAngularVelocity = Vector3.zero
	reviveTargetHumanoid.Health = 1
	local downCommand = sendCommand(reviveShooter, "FireRifleBurst", {
		Direction = (reviveTargetRoot.Position - reviveShooterHead.Position).Unit,
		WeaponType = supportLoadout.Id,
		Shots = 1,
		ObserveSeconds = 0.35,
	})
	local downReport = waitForCommand(downCommand, 6).Data
	local downDeadline = os.clock() + 4
	while os.clock() < downDeadline and reviveTarget:GetAttribute("Downed") ~= true do
		task.wait(0.05)
	end
	if reviveTarget:GetAttribute("Downed") ~= true
		or reviveTargetHumanoid.Health ~= 1
		or reviveTargetHumanoid.PlatformStand ~= true
	then
		error(string.format(
			"Infantry downed mismatch health=%.2f platform=%s targetTeam=%s reviverTeam=%s distance=%.2f targetSeat=%s reviverSeat=%s shotFx=%s hit=%s killed=%s",
			reviveTargetHumanoid.Health,
			tostring(reviveTargetHumanoid.PlatformStand),
			tostring(reviveTarget:GetAttribute("FactionId")),
			tostring(reviver:GetAttribute("FactionId")),
			(reviverRoot.Position - reviveTargetRoot.Position).Magnitude,
			tostring(reviveTargetHumanoid.SeatPart),
			tostring((reviver.Character and reviver.Character:FindFirstChildOfClass("Humanoid") or nil).SeatPart),
			tostring(downReport.ShotFXCount),
			tostring(downReport.HitConfirmCount),
			tostring(downReport.Killed)
		))
	end
	if downReport.Killed == true
		or reviveShooter:GetAttribute("Kills") ~= shooterBeforeRevive.Kills
		or reviveTarget:GetAttribute("Deaths") ~= targetBeforeRevive.Deaths
	then
		error("Downed infantry was counted as an elimination")
	end
	do
		local downedHead = reviveTarget.Character and reviveTarget.Character:FindFirstChild("Head")
		local enemyRoot = reviveShooter.Character and reviveShooter.Character:FindFirstChild("HumanoidRootPart")
		if not downedHead or not downedHead:IsA("BasePart") or not enemyRoot or not enemyRoot:IsA("BasePart") then
			error("Downed spotting guard components missing")
		end
		local downedSpot = waitForCommand(sendCommand(reviveTarget, "RequestSpot", {
			Direction = (enemyRoot.Position - downedHead.Position).Unit,
			ExpectedCode = "NOT_ALIVE",
			ExpectedActiveCount = 0,
		}), 5).Data
		if downedSpot.Code ~= "NOT_ALIVE" or downedSpot.ActiveCount ~= 0 then
			error("Downed player created a spot")
		end
	end
	local downedHud = waitForCommand(sendCommand(reviveTarget, "ReadReviveHud", {
		Visible = true,
		Contains = "已倒地",
	}), 5).Data
	if downedHud.Visible ~= true or string.find(downedHud.Text, "已倒地", 1, true) == nil then
		error("Downed player revive HUD mismatch")
	end
	local allyMarker = waitForCommand(sendCommand(reviver, "ReadReviveMarker", {
		TargetUserId = reviveTarget.UserId,
		Present = true,
	}), 5).Data
	local enemyMarker = waitForCommand(sendCommand(reviveShooter, "ReadReviveMarker", {
		TargetUserId = reviveTarget.UserId,
		Present = false,
	}), 5).Data
	if allyMarker.Present ~= true
		or (tonumber(allyMarker.Distance) or 0) < 10
		or (tonumber(allyMarker.Remaining) or 0) <= 0
		or enemyMarker.Present ~= false
	then
		error("Revive world marker team visibility or telemetry mismatch")
	end
	local rejectedRevive = waitForCommand(sendCommand(reviver, "HoldRevive", {
		TargetUserId = reviveTarget.UserId,
		Duration = 0.35,
		Cancel = true,
	}), 5).Data
	if rejectedRevive.TargetUserId ~= 0
		or (tonumber(rejectedRevive.Progress) or 0) > 0
		or reviveTarget:GetAttribute("Downed") ~= true
	then
		error("Out-of-range revive request was accepted")
	end
	task.wait(Config.Revive.RequestCooldownSeconds + 0.08)
	reviverRoot.CFrame = CFrame.lookAt(reviveTargetRoot.Position + Vector3.new(0, 0, 5), reviveTargetRoot.Position)
	local reviveReport = waitForCommand(sendCommand(reviver, "HoldRevive", {
		TargetUserId = reviveTarget.UserId,
		Duration = Config.Revive.HoldSeconds + 0.45,
	}), Config.Revive.HoldSeconds + 3).Data
	waitUntil("ally revive completion", 3, function()
		return reviveTarget:GetAttribute("Downed") == false
			and reviveTargetHumanoid.Health >= math.min(reviveTargetHumanoid.MaxHealth, Config.Revive.RevivedHealth)
			and reviver:GetAttribute("LastRewardId") == "REVIVE"
	end)
	if reviveReport.TargetUserId ~= 0
		or reviveTargetHumanoid.PlatformStand == true
		or reviveTargetHumanoid.WalkSpeed <= 0
	then
		error("Revive completion did not restore infantry state")
	end
	waitForCommand(sendCommand(reviver, "ReadReviveMarker", {
		TargetUserId = reviveTarget.UserId,
		Present = false,
	}), 5)
	expectEconomyDelta(reviveShooter, shooterBeforeRevive, {}, 0, 0, "down without elimination")
	expectEconomyDelta(reviver, reviverBefore, { "REVIVE" }, 0, 0, "ally revive")
	expectEconomyDelta(reviveTarget, targetBeforeRevive, {}, 0, 0, "revived target")
	do
		local firstCharacter = reviveTarget.Character
		reviveTargetHumanoid.Health = 0
		local deployedCharacter = waitUntil("safe squad deployment", Players.RespawnTime + 8, function()
			local character = reviveTarget.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			return if character and character ~= firstCharacter and humanoid and humanoid.Health > 0
				and root and root:IsA("BasePart")
				and reviveTarget:GetAttribute("SquadDeployStatus") == "DEPLOYED"
				and (root.Position - reviverRoot.Position).Magnitude <= 20
			then character else nil
		end)
		local deployedHumanoid = deployedCharacter:FindFirstChildOfClass("Humanoid")
		if not deployedHumanoid then error("Deployed humanoid missing") end
		reviveShooterCharacter:PivotTo(CFrame.lookAt(reviverRoot.Position + Vector3.new(0, 0, 12), reviverRoot.Position))
		deployedHumanoid.Health = 0
		waitUntil("unsafe deployment base fallback", Players.RespawnTime + 8, function()
			local character = reviveTarget.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			return character ~= nil and character ~= deployedCharacter and humanoid ~= nil and humanoid.Health > 0
				and root ~= nil and root:IsA("BasePart")
				and reviveTarget:GetAttribute("SquadDeployStatus") == "FALLBACK_ENEMY_NEARBY"
				and reviveTarget:GetAttribute("SquadDeployTargetUserId") == 0
				and (root.Position - reviverRoot.Position).Magnitude > Config.Squad.Deploy.EnemyRadius
		end)
	end
	reviver.Team = originalReviverTeam
	reviver:SetAttribute("FactionId", originalReviverFactionId)
	stageAll()
	print("[TRI-FRONT][MULTI][STAGE_PASS] revive")
	end

	local function testInfantryWeaponProfile(profileShooter, profileTarget, loadout, label)
		stageAll()
		positionPlayer(profileShooter, Vector3.new(0, 305, 35), Vector3.new(0, 305, 0), true)
		local _, targetHumanoidForProfile, targetRootForProfile = positionPlayer(
			profileTarget,
			Vector3.new(0, 305, 0),
			Vector3.new(0, 305, 35),
			true
		)
		local profileShooterCharacter = getCharacter(profileShooter)
		local profileShooterHead = profileShooterCharacter:FindFirstChild("Head")
		if not profileShooterHead or not profileShooterHead:IsA("BasePart") then
			error(label .. " shooter head missing")
		end
		waitUntil(label .. " starting weapon profile", 5, function()
			return profileShooter:GetAttribute("ActiveLoadoutId") == loadout.Id
				and profileShooter:GetAttribute("Ammo") == loadout.Weapon.MagazineSize
				and profileShooter:GetAttribute("ReserveAmmo") == loadout.Weapon.StartingReserveAmmo
		end)
		local direction = (targetRootForProfile.Position - profileShooterHead.Position).Unit
		local healthBeforeProfile = targetHumanoidForProfile.Health
		local ammoBeforeProfile = profileShooter:GetAttribute("Ammo")
		local burstCommand = sendCommand(profileShooter, "FireRifleBurst", {
			Direction = direction,
			WeaponType = loadout.Id,
			Shots = 2,
			Spacing = 0,
			ObserveSeconds = 0.3,
		})
		local burstReport = waitForCommand(burstCommand, 5)
		local nearFalloff = burstReport.Data.DamageFalloff
		if math.abs((healthBeforeProfile - targetHumanoidForProfile.Health) - loadout.Weapon.Damage) > 0.01
			or profileShooter:GetAttribute("Ammo") ~= ammoBeforeProfile - 1
			or burstReport.Data.ShotFXCount ~= 1
			or burstReport.Data.HitConfirmCount ~= 1
			or burstReport.Data.Killed == true
			or not nearFalloff
			or nearFalloff.Version ~= Config.InfantryDamageFalloff.Version
			or nearFalloff.LoadoutId ~= loadout.Id
			or nearFalloff.Multiplier ~= 1
			or math.abs((nearFalloff.ResolvedDamage or 0) - loadout.Weapon.Damage) > 0.01
			or nearFalloff.TargetKind ~= "PLAYER"
			or typeof(nearFalloff.Revision) ~= "number"
			or nearFalloff.Revision < 1
		then
			error(label .. " immediate fire-rate gate mismatch")
		end
		targetHumanoidForProfile.Health = targetHumanoidForProfile.MaxHealth
-- The command's client-side observation window is not synchronized with the
-- exact server timestamp that accepted the first shot. Wait a full cooldown
-- after the report returns so this assertion cannot land on that boundary.
task.wait(loadout.Weapon.FireInterval + 0.12)
		local secondProfileHealth = targetHumanoidForProfile.Health
		local secondCommand = sendCommand(profileShooter, "FireRifleBurst", {
			Direction = direction,
			WeaponType = loadout.Id,
			Shots = 1,
			ObserveSeconds = 0.3,
		})
		local secondReport = waitForCommand(secondCommand, 5)
		if math.abs((secondProfileHealth - targetHumanoidForProfile.Health) - loadout.Weapon.Damage) > 0.01
			or profileShooter:GetAttribute("Ammo") ~= ammoBeforeProfile - 2
			or secondReport.Data.ShotFXCount ~= 1
			or secondReport.Data.HitConfirmCount ~= 1
			or secondReport.Data.Killed == true
then
	error(string.format(
		"%s post-cooldown shot mismatch damage=%.2f expected=%.2f ammo=%s expectedAmmo=%s shotFx=%s hit=%s killed=%s",
		label,
		secondProfileHealth - targetHumanoidForProfile.Health,
		loadout.Weapon.Damage,
		tostring(profileShooter:GetAttribute("Ammo")),
		tostring(ammoBeforeProfile - 2),
		tostring(secondReport.Data.ShotFXCount),
		tostring(secondReport.Data.HitConfirmCount),
		tostring(secondReport.Data.Killed)
	))
end
		local reloadProfileCommand = sendCommand(profileShooter, "ReloadRifle", {})
		local reloadProfileReport = waitForCommand(reloadProfileCommand, 7)
		if reloadProfileReport.Data.Ammo ~= loadout.Weapon.MagazineSize
			or reloadProfileReport.Data.ReserveAmmo ~= loadout.Weapon.StartingReserveAmmo - 2
		then
			error(label .. " reload transfer mismatch")
		end

		local falloffProfile = Config.InfantryDamageFalloff.ResolveProfile(loadout.Id)
		if not falloffProfile then
			error(label .. " falloff profile missing")
		end
		local farDistance = falloffProfile.EndDistance + 20
		local halfDistance = farDistance * 0.5
		positionPlayer(
			profileShooter,
			Vector3.new(0, 305, halfDistance),
			Vector3.new(0, 305, -halfDistance),
			true
		)
		local _, farTargetHumanoid, farTargetRoot = positionPlayer(
			profileTarget,
			Vector3.new(0, 305, -halfDistance),
			Vector3.new(0, 305, halfDistance),
			true
		)
		local farShooterCharacter = getCharacter(profileShooter)
		local farShooterHead = farShooterCharacter:FindFirstChild("Head")
		if not farShooterHead or not farShooterHead:IsA("BasePart") then
			error(label .. " far-falloff shooter head missing")
		end
		local farHealthBefore = farTargetHumanoid.Health
		local farAmmoBefore = profileShooter:GetAttribute("Ammo")
		local expectedFarDamage = loadout.Weapon.Damage * falloffProfile.MinimumMultiplier
		local farReport = waitForCommand(sendCommand(profileShooter, "FireRifleBurst", {
			Direction = (farTargetRoot.Position - farShooterHead.Position).Unit,
			WeaponType = loadout.Id,
			Shots = 1,
			ObserveSeconds = 0.3,
		}), 5).Data
		local farFalloff = farReport.DamageFalloff
		if math.abs((farHealthBefore - farTargetHumanoid.Health) - expectedFarDamage) > 0.02
			or profileShooter:GetAttribute("Ammo") ~= farAmmoBefore - 1
			or farReport.ShotFXCount ~= 1
			or farReport.HitConfirmCount ~= 1
			or farReport.Killed == true
			or not farFalloff
			or farFalloff.Version ~= Config.InfantryDamageFalloff.Version
			or farFalloff.LoadoutId ~= loadout.Id
			or typeof(farFalloff.Distance) ~= "number"
			or farFalloff.Distance < falloffProfile.EndDistance
			or math.abs((farFalloff.Multiplier or 0) - falloffProfile.MinimumMultiplier) > 0.000001
			or math.abs((farFalloff.ResolvedDamage or 0) - expectedFarDamage) > 0.02
			or farFalloff.TargetKind ~= "PLAYER"
			or typeof(farFalloff.Revision) ~= "number"
			or farFalloff.Revision <= nearFalloff.Revision
		then
			error(label .. " authoritative far-distance damage falloff mismatch")
		end
		if loadout.Id == "MARKSMAN" then
			task.wait(loadout.Weapon.FireInterval + 0.12)
			local headShooterCharacter = positionPlayer(
				profileShooter,
				Vector3.new(0, 305, 35),
				Vector3.new(0, 305, 0),
				true
			)
			local headTargetCharacter, headTargetHumanoid = positionPlayer(
				profileTarget,
				Vector3.new(0, 305, 0),
				Vector3.new(0, 305, 35),
				true
			)
			local headShooterHead = headShooterCharacter:FindFirstChild("Head")
			local headTargetHead = headTargetCharacter:FindFirstChild("Head")
			if not headShooterHead or not headShooterHead:IsA("BasePart")
				or not headTargetHead or not headTargetHead:IsA("BasePart")
			then
				error("marksman headshot test heads missing")
			end
			headTargetHumanoid.Health = headTargetHumanoid.MaxHealth
			local queryStates = {}
			for _, descendant in headTargetCharacter:GetDescendants() do
				if descendant:IsA("BasePart") and descendant ~= headTargetHead then
					queryStates[descendant] = descendant.CanQuery
					descendant.CanQuery = false
				end
			end
			local headOriginalCanQuery = headTargetHead.CanQuery
			headTargetHead.CanQuery = true
			local headHealthBefore = headTargetHumanoid.Health
			local headAmmoBefore = tonumber(profileShooter:GetAttribute("Ammo")) or 0
			local expectedHeadDamage = loadout.Weapon.Damage * loadout.Weapon.HeadshotMultiplier
			local headReport = waitForCommand(sendCommand(profileShooter, "FireRifleBurst", {
				Direction = (headTargetHead.Position - headShooterHead.Position).Unit,
				WeaponType = loadout.Id,
				Shots = 1,
				ObserveSeconds = 0.3,
			}), 5).Data
			local headFalloff = headReport.DamageFalloff
			local headMismatch = math.abs((headHealthBefore - headTargetHumanoid.Health) - expectedHeadDamage) > 0.02
				or profileShooter:GetAttribute("Ammo") ~= headAmmoBefore - 1
				or headReport.ShotFXCount ~= 1
				or headReport.HitConfirmCount ~= 1
				or headReport.Killed == true
				or not headFalloff
				or headFalloff.LoadoutId ~= loadout.Id
				or headFalloff.Multiplier ~= 1
				or math.abs((headFalloff.ResolvedDamage or 0) - expectedHeadDamage) > 0.02
				or headFalloff.TargetKind ~= "PLAYER"
				or typeof(headFalloff.Revision) ~= "number"
				or headFalloff.Revision <= farFalloff.Revision
			for part, canQuery in queryStates do
				if part.Parent then
					part.CanQuery = canQuery
				end
			end
			if headTargetHead.Parent then
				headTargetHead.CanQuery = headOriginalCanQuery
			end
			if headMismatch then
				error("marksman production headshot damage mismatch")
			end
		end
		targetHumanoidForProfile.Health = targetHumanoidForProfile.MaxHealth
		stageAll()
		print("[TRI-FRONT][MULTI][STAGE_PASS] " .. label)
	end

	testInfantryWeaponProfile(playersByTeam[2], playersByTeam[3], defaultLoadout, "assault_weapon")

	local function prepareVehicleWeaponTarget(targetPlayer, origin, direction, distance, proxySize)
		local targetPosition = origin + direction.Unit * distance
		local character, humanoid, root = positionPlayer(targetPlayer, targetPosition, origin, true)
		local originalMaxHealth = humanoid.MaxHealth
		local originalHealth = humanoid.Health
		humanoid.MaxHealth = 500
		humanoid.Health = 500

		local oldProxy = character:FindFirstChild("VehicleWeaponTarget")
		if oldProxy then
			oldProxy:Destroy()
		end
		local proxy = Instance.new("Part")
		proxy.Name = "VehicleWeaponTarget"
		proxy.Size = proxySize
		proxy.CFrame = CFrame.lookAt(root.Position, root.Position - direction.Unit)
		proxy.Anchored = true
		proxy.CanCollide = false
		proxy.CanTouch = false
		proxy.CanQuery = true
		proxy.Transparency = 1
		proxy.Parent = character

		return humanoid, proxy, root, originalMaxHealth, originalHealth
	end

	local function runVehicleRequisitionStage()
		testFolder:SetAttribute("Stage", "VEHICLE_REQUISITION")
		local economyService = EconomyServiceModule.GetStudioTestInstance()
		if not economyService then
			error("EconomyService Studio test instance missing")
		end
		local persistenceService = PersistenceServiceModule.GetStudioTestInstance()
		if not persistenceService then
			error("PersistenceService Studio test instance missing")
		end
		local persistedPlayer = playersByTeam[3]
		local competingOk, competingCode = persistenceService:TryStudioCompetingLock(
			persistedPlayer,
			"studio-competing-session"
		)
		if competingOk
			or competingCode ~= "SESSION_CONFLICT"
			or persistedPlayer:GetAttribute("PersistenceLockStatus") ~= "HELD"
		then
			error("Persistence session lock did not reject a competing owner")
		end
		local refreshSerialBefore = persistedPlayer:GetAttribute("PersistenceLockRefreshSerial") or 0
		local refreshOk, refreshCode = persistenceService:RefreshStudioPlayerLock(persistedPlayer)
		if not refreshOk
			or refreshCode ~= "REFRESHED"
			or persistedPlayer:GetAttribute("PersistenceLockRefreshSerial") ~= refreshSerialBefore + 1
			or persistedPlayer:GetAttribute("PersistenceLockStatus") ~= "HELD"
		then
			error("Persistence session lock refresh contract mismatch")
		end

		persistedPlayer:SetAttribute("PersistenceStatus", "SESSION_ONLY")
		persistedPlayer:SetAttribute("PersistenceMode", "SessionOnly")
		persistedPlayer:SetAttribute("LastPersistenceError", "LOCK_UNAVAILABLE")
		local warningCommand = sendCommand(persistedPlayer, "ReadPersistenceWarning", {
			Visible = true,
			Status = "SESSION_ONLY",
			ErrorCode = "LOCK_UNAVAILABLE",
		})
		local warningReport = waitForCommand(warningCommand, 5).Data
		if warningReport.HudVisible ~= true
			or warningReport.Text == ""
			or warningReport.TextFits ~= true
		then
			error("Persistence warning did not become visibly readable")
		end
		persistedPlayer:SetAttribute("PersistenceStatus", "READY")
		persistedPlayer:SetAttribute("PersistenceMode", "Memory")
		persistedPlayer:SetAttribute("LastPersistenceError", "")
		local warningClearCommand = sendCommand(persistedPlayer, "ReadPersistenceWarning", {
			Visible = false,
			Status = "READY",
			ErrorCode = "",
		})
		local warningClearReport = waitForCommand(warningClearCommand, 5).Data
		if warningClearReport.HudVisible ~= false then
			error("Persistence warning did not clear after recovery")
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] session_lock")
		print("[TRI-FRONT][MULTI][STAGE_PASS] persistence_warning")

		local loadSerialBefore = persistedPlayer:GetAttribute("PersistenceLoadSerial")
		local migratedProfile, migrationInfo = persistenceService:ApplyStudioProfile(persistedPlayer, {
			Version = 0,
			credits = 10,
			owned = { "UNKNOWN_LEGACY_ITEM" },
			equippedArmorId = "ARMOR_REINFORCED",
			equippedTacticalId = "UNKNOWN_TACTICAL",
		})
		if not migratedProfile
			or not migrationInfo
			or migrationInfo.Migrated ~= true
			or migratedProfile.Version ~= 1
			or migratedProfile.Credits ~= 10
			or persistedPlayer:GetAttribute("Credits") ~= 10
			or persistedPlayer:GetAttribute("Owns_ARMOR_REINFORCED") ~= true
			or persistedPlayer:GetAttribute("EquippedArmorId") ~= "ARMOR_REINFORCED"
			or persistedPlayer:GetAttribute("EquippedTacticalId") ~= ""
			or persistedPlayer:GetAttribute("PersistenceStatus") ~= "STUDIO_APPLIED"
			or persistedPlayer:GetAttribute("PersistenceLoadSerial") ~= loadSerialBefore + 1
		then
			error("Legacy persistence migration/application mismatch")
		end
		local tankLicense = Config.Shop.ResolveVehicleAccess("Tank")
		local jetLicense = Config.Shop.ResolveVehicleAccess("Jet")
		if not tankLicense or not jetLicense then
			error("Vehicle requisition catalogue missing")
		end

		local unlicensedPlayer = playersByTeam[1]
		local unlicensedVehicle = findVehicle(runtime, "Tank", 1)
		local unlicensedSeat = unlicensedVehicle and unlicensedVehicle:FindFirstChild("DriverSeat")
		if not unlicensedVehicle or not unlicensedSeat or not unlicensedSeat:IsA("VehicleSeat") then
			error("Team 1 tank missing for unlicensed access test")
		end
		local _, unlicensedHumanoid, unlicensedRoot = positionPlayer(
			unlicensedPlayer,
			unlicensedSeat.Position + Vector3.new(0, 4, 0),
			unlicensedSeat.Position + unlicensedSeat.CFrame.LookVector * 10,
			false
		)
		unlicensedRoot.Anchored = false
		local accessSerialBefore = unlicensedPlayer:GetAttribute("VehicleAccessSerial") or 0
		unlicensedSeat:Sit(unlicensedHumanoid)
		waitUntil("unlicensed tank access rejection", 5, function()
			return unlicensedSeat.Occupant == nil
				and unlicensedPlayer:GetAttribute("LastVehicleAccessCode") == "LICENSE_REQUIRED"
				and unlicensedPlayer:GetAttribute("LastVehicleAccessType") == "Tank"
				and unlicensedPlayer:GetAttribute("VehicleAccessSerial") == accessSerialBefore + 1
		end)
		if unlicensedVehicle:GetAttribute("DriverUserId") ~= 0
			or unlicensedPlayer:GetAttribute("Owns_" .. tankLicense.Id) ~= false
			or unlicensedPlayer:GetAttribute("VehicleDeploymentsUsed_Tank") ~= 0
			or unlicensedPlayer:GetAttribute("VehicleDeploymentsRemaining_Tank") ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
		then
			error("Unlicensed tank access was not server rejected")
		end
		stagePlayer(1)

		local grantSerial = 9000
		local function fundVehicle(player, teamId, item)
			local snapshot = economySnapshot(player)
			while snapshot.Credits < item.Cost do
				grantSerial += 1
				local awarded = economyService:RecordCapture(
					"CENTRAL_CAPTURE",
					"STUDIO_VEHICLE_REQUISITION",
					grantSerial,
					teamId,
					{ player }
				)
				if awarded ~= 1 then
					error("Vehicle requisition test funding failed for " .. player.Name)
				end
				snapshot = economySnapshot(player)
			end
			return snapshot
		end

		local tankFunded = fundVehicle(playersByTeam[1], 1, tankLicense)
		local jetFunded = fundVehicle(playersByTeam[2], 2, jetLicense)
		local targetTankFunded = fundVehicle(playersByTeam[3], 3, tankLicense)

		local openVehicleShop = sendCommand(playersByTeam[1], "SetShopHudOpen", { Open = true })
		local initialVehicleHud = waitForCommand(openVehicleShop, 5).Data
		if initialVehicleHud.CardCount ~= #Config.Shop.ItemOrder
			or initialVehicleHud.Items[tankLicense.Id].Owned ~= false
			or initialVehicleHud.Items[tankLicense.Id].Action ~= "Purchase"
			or initialVehicleHud.Items[tankLicense.Id].DeploymentLimit ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
			or initialVehicleHud.Items[tankLicense.Id].DeploymentsUsed ~= 0
			or initialVehicleHud.Items[tankLicense.Id].DeploymentsRemaining ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
			or initialVehicleHud.Items[tankLicense.Id].DeploymentAvailable ~= false
			or initialVehicleHud.Items[jetLicense.Id].Owned ~= false
		then
			error("Vehicle requisition cards did not render before purchase")
		end
		local teamOneShopRevisionBeforeTank = playersByTeam[1]:GetAttribute("ShopRevision") or 0
		local purchaseTankUi = sendCommand(playersByTeam[1], "ActivateShopUiItem", {
			ItemId = tankLicense.Id,
			ExpectedShopRevision = teamOneShopRevisionBeforeTank + 1,
			ExpectedCode = "PURCHASED",
		})
		local tankPurchaseHud = waitForCommand(purchaseTankUi, 7).Data
		if tankPurchaseHud.Items[tankLicense.Id].Owned ~= true
			or tankPurchaseHud.Items[tankLicense.Id].AccessUnlocked ~= true
			or tankPurchaseHud.Items[tankLicense.Id].Action ~= "NONE"
			or tankPurchaseHud.Items[tankLicense.Id].StatusText ~= "DEPLOY 2/2"
			or tankPurchaseHud.Items[tankLicense.Id].DeploymentsUsed ~= 0
			or tankPurchaseHud.Items[tankLicense.Id].DeploymentsRemaining ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
			or tankPurchaseHud.Items[tankLicense.Id].DeploymentAvailable ~= true
		then
			error("Tank requisition UI purchase did not unlock access")
		end
		expectEconomySpend(playersByTeam[1], tankFunded, tankLicense.Cost, "tank requisition UI")

		local function purchaseVehicleDirect(player, funded, item, label)
			local command = sendCommand(player, "ShopRequest", {
				Request = {
					Action = "Purchase",
					ItemId = item.Id,
					Cost = 1,
					Credits = 999999,
				},
			})
			local report = waitForCommand(command, 5).Data
			if report.Result.Success ~= true
				or report.Result.Code ~= "PURCHASED"
				or report.Result.Credits ~= funded.Credits - item.Cost
				or report.OwnsItem ~= true
				or report.ShopRevision ~= 1
				or report.Result.VehicleDeploymentRevision ~= 0
			then
				error(label .. " requisition purchase contract mismatch")
			end
			return expectEconomySpend(player, funded, item.Cost, label .. " requisition")
		end

		purchaseVehicleDirect(playersByTeam[2], jetFunded, jetLicense, "jet")
		local targetTankAfter = purchaseVehicleDirect(playersByTeam[3], targetTankFunded, tankLicense, "target tank")

		local saved, storedProfile = persistenceService:SaveStudioPlayer(persistedPlayer)
		local storedOwned = {}
		if storedProfile then
			for _, itemId in storedProfile.OwnedItemIds do
				storedOwned[itemId] = true
			end
		end
		if not saved
			or not storedProfile
			or storedProfile.Version ~= 1
			or storedProfile.CatalogVersion ~= Config.Shop.Version
			or storedProfile.Credits ~= targetTankAfter.Credits
			or storedProfile.Equipped.Armor ~= "ARMOR_REINFORCED"
			or storedProfile.Equipped.Tactical ~= nil
			or storedOwned.ARMOR_REINFORCED ~= true
			or storedOwned[tankLicense.Id] ~= nil
			or storedProfile.VehicleDeployments ~= nil
			or persistedPlayer:GetAttribute("PersistenceSaveSerial") ~= 1
			or persistedPlayer:GetAttribute("PersistenceStatus") ~= "READY"
		then
			error("Persistence memory save contract mismatch")
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] persistence")

		task.wait(0.15)
		local tankEconomyBeforeEquip = economySnapshot(playersByTeam[1])
		local equipCommand = sendCommand(playersByTeam[1], "ShopRequest", {
			Request = { Action = "Equip", ItemId = tankLicense.Id },
		})
		local equipReport = waitForCommand(equipCommand, 5).Data
		if equipReport.Result.Success ~= false
			or equipReport.Result.Code ~= "NOT_EQUIPPABLE"
			or equipReport.ShopRevision ~= teamOneShopRevisionBeforeTank + 1
			or equipReport.EquippedVehicleId ~= ""
		then
			error("Vehicle unlock incorrectly entered an equipment slot")
		end
		expectEconomyDelta(playersByTeam[1], tankEconomyBeforeEquip, {}, 0, 0, "vehicle unlock equip rejection")

		local closeVehicleShop = sendCommand(playersByTeam[1], "SetShopHudOpen", { Open = false })
		waitForCommand(closeVehicleShop, 5)
		print("[TRI-FRONT][MULTI][STAGE_PASS] vehicle_requisition")
	end

	runVehicleRequisitionStage()

	runInfantryVehicleDamageStage(runtime, playersByTeam, stageAll, economySnapshot, expectEconomyDelta)

	local function testVehicle(teamId, vehicleType, minimumDistance, targetTeamId)
		testFolder:SetAttribute("Stage", string.upper(vehicleType))
		local player = playersByTeam[teamId]
		local vehicle = findVehicle(runtime, vehicleType, teamId)
		if not vehicle then
			error(vehicleType .. " missing for team " .. tostring(teamId))
		end
		local seat = vehicle:FindFirstChild("DriverSeat")
		if not seat or not seat:IsA("VehicleSeat") then
			error(vehicleType .. " DriverSeat missing")
		end
		player:SetAttribute("StudioAutomationInput", true)
		task.wait(0.25)
		local character, humanoid, root = positionPlayer(player, seat.Position + Vector3.new(0, 4, 0), seat.Position + seat.CFrame.LookVector * 10, false)
		root.Anchored = false
		seat:Sit(humanoid)
		waitUntil(vehicleType .. " seat occupancy", 5, function()
			return seat.Occupant == humanoid
				and humanoid.SeatPart == seat
				and vehicle:GetAttribute("DriverUserId") == player.UserId
				and player:GetAttribute("LastVehicleAccessCode") == "ACCESS_GRANTED"
				and player:GetAttribute("LastVehicleAccessType") == vehicleType
				and player:GetAttribute("VehicleDeploymentsUsed_" .. vehicleType) == 1
				and player:GetAttribute("VehicleDeploymentsRemaining_" .. vehicleType)
					== Config.Shop.VehicleLicenseMaxDeploymentsPerRound - 1
				and vehicle:GetAttribute("DeploymentClaimCount") == 1
		end)
		local ability = Config.VehicleAbilities.Resolve(vehicleType)
		if not ability then error(vehicleType .. " ability missing") end
		local abilityReport = waitForCommand(sendCommand(player, "ActivateVehicleAbility", {
			Count = 2,
			ObserveSeconds = 0.2,
		}), 5).Data
		local expectedMultiplier = if vehicleType == "Jet" then ability.SpeedMultiplier else 1
		if abilityReport.AbilityVersion ~= Config.VehicleAbilities.Version
			or abilityReport.AbilityId ~= ability.Id
			or abilityReport.AbilityActive ~= true
			or abilityReport.AbilityStatus ~= "ABILITY_ACTIVE"
			or abilityReport.AbilityActivationSerial ~= abilityReport.BeforeActivationSerial + 1
			or abilityReport.AbilityRevision ~= abilityReport.BeforeRevision + 1
			or abilityReport.RequestSerial ~= abilityReport.BeforeRequestSerial + 2
			or abilityReport.LastCode ~= "ABILITY_ACTIVE"
			or abilityReport.LastAbilityId ~= ability.Id
			or abilityReport.AbilitySpeedMultiplier ~= expectedMultiplier
			or abilityReport.HudVisible ~= true
			or abilityReport.HudAbilityId ~= ability.Id
			or abilityReport.HudActive ~= true
			or abilityReport.HudAbilityTextFits ~= true
			or abilityReport.HudControlTextFits ~= true
			or abilityReport.DamageVersion ~= Config.VehicleDamageStates.Version
			or abilityReport.DamageState ~= "HEALTHY"
			or abilityReport.DamageHealthRatio ~= 1
			or abilityReport.DamageSpeedMultiplier ~= 1
			or abilityReport.DamageTurnMultiplier ~= 1
			or abilityReport.DamageRevision ~= 1
			or abilityReport.DamageEffectEmitterCount ~= Config.VehicleDamageStates.EffectEmitterCount
			or abilityReport.DamageAttachmentCount ~= 1
			or abilityReport.DamageEmitterCount ~= Config.VehicleDamageStates.EffectEmitterCount
			or abilityReport.ScalableDamageEmitterCount ~= Config.VehicleDamageStates.EffectEmitterCount
			or abilityReport.EnabledDamageEmitterCount ~= 0
			or abilityReport.DamageSmokeRate ~= 0
			or abilityReport.DamageSparkRate ~= 0
			or abilityReport.DamageFlameRate ~= 0
			or abilityReport.HudDamageState ~= "HEALTHY"
			or abilityReport.HudDamageHealthRatio ~= 1
			or abilityReport.HudDamageSpeedMultiplier ~= 1
			or abilityReport.HudDamageTurnMultiplier ~= 1
			or abilityReport.HudDamageRevision ~= 1
			or abilityReport.HudDamageTextFits ~= true
		then
			error(vehicleType .. " ability activation/repeat guard mismatch")
		end
		if vehicleType == "Tank" then
			local expectedSmokeBaseRate = Config.VehicleAbilities.SmokePartBudget * 6
			if abilityReport.SmokeModelCount ~= 1
				or abilityReport.SmokePartCount ~= Config.VehicleAbilities.SmokePartBudget
				or abilityReport.SmokeEmitterCount ~= Config.VehicleAbilities.SmokePartBudget
				or abilityReport.ScalableSmokeEmitterCount ~= Config.VehicleAbilities.SmokePartBudget
				or abilityReport.SmokeBaseRate ~= expectedSmokeBaseRate
				or math.abs(numberOrInfinity(abilityReport.SmokeEffectiveRate)
					- expectedSmokeBaseRate * numberOrInfinity(abilityReport.WorldEffectRateScale)) > 0.001
				or abilityReport.UnsafeSmokePartCount ~= 0
				or abilityReport.AbilityEffectPartCount ~= Config.VehicleAbilities.SmokePartBudget
			then
				error("Tank smoke visual safety/budget mismatch")
			end
		else
			local expectedCap = Config.Vehicles.Jet.MaxSpeed * ability.SpeedMultiplier
			if abilityReport.SmokeModelCount ~= 0
				or abilityReport.AbilityEffectPartCount ~= 0
				or abilityReport.AfterburnerActive ~= true
				or math.abs((abilityReport.AbilitySpeedCap or 0) - expectedCap) > 0.01
				or abilityReport.JetFlightHudVisible ~= true
				or abilityReport.JetCockpitPresentationVersion ~= JetVisualSpec.CockpitPresentationVersion
				or abilityReport.JetCameraMode ~= JetVisualSpec.DefaultCameraMode
				or abilityReport.JetCockpitActive ~= false
				or abilityReport.JetFlightHudTextFits ~= true
				or (tonumber(abilityReport.JetFlightHudSpeed) or -1) < 0
				or (tonumber(abilityReport.JetFlightHudAltitude) or -1) < 0
				or (tonumber(abilityReport.JetFlightHudTargetFieldOfView) or -1)
					< JetVisualSpec.ChaseFieldOfView
			then
				error("Jet afterburner cap/presentation mismatch")
			end
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] " .. (if vehicleType == "Tank" then "tank_smoke" else "jet_afterburner"))
		if vehicleType == "Jet" then
			local groundedY = vehicle:GetPivot().Position.Y
			task.wait(0.2)
			if math.abs(vehicle:GetPivot().Position.Y - groundedY) > 0.5 then
				error("Jet jumped vertically before throttle input")
			end
			local surfaceDirection = (vehicle:GetPivot().LookVector + Vector3.yAxis * 0.4).Unit
			local surfaceReport = waitForCommand(sendCommand(player, "DriveVehicle", {
				Direction = surfaceDirection,
				Throttle = 0,
				Steer = 1,
				Duration = 0.6,
				ObserveJetControlSurfaces = true,
			}), 6).Data
			if surfaceReport.JetControlSurfacePolicyVersion ~= JetVisualSpec.ControlSurfacePolicyVersion
				or surfaceReport.JetControlSurfaceMode ~= JetVisualSpec.ControlSurfaceMode
				or surfaceReport.JetControlSurfaceReady ~= true
				or surfaceReport.JetControlSurfacePartCount ~= JetVisualSpec.ControlSurfaceCount
				or surfaceReport.JetControlSurfaceUnsafePartCount ~= 0
				or surfaceReport.JetControlSurfaceObserved ~= true
				or not (surfaceReport.JetControlSurfaceObservedLeftDegrees > 1)
				or not (surfaceReport.JetControlSurfaceObservedRightDegrees < -1)
				or math.abs(surfaceReport.JetControlSurfaceObservedLeftDegrees)
					> JetVisualSpec.MaximumElevonDeflectionDegrees + 0.01
				or math.abs(surfaceReport.JetControlSurfaceObservedRightDegrees)
					> JetVisualSpec.MaximumElevonDeflectionDegrees + 0.01
				or surfaceReport.JetControlSurfaceObservedLeftAngle <= math.rad(1)
				or surfaceReport.JetControlSurfaceObservedRightAngle <= math.rad(1)
				or surfaceReport.JetControlSurfaceNeutral ~= true
				or math.abs(surfaceReport.JetControlSurfaceNeutralLeftDegrees) > 0.5
				or math.abs(surfaceReport.JetControlSurfaceNeutralRightDegrees) > 0.5
				or surfaceReport.JetControlSurfaceNeutralLeftAngle > math.rad(1)
				or surfaceReport.JetControlSurfaceNeutralRightAngle > math.rad(1)
				or math.abs(vehicle:GetAttribute("LeftElevonDegrees") or math.huge) > 0.5
				or math.abs(vehicle:GetAttribute("RightElevonDegrees") or math.huge) > 0.5
			then
				error("Jet control-surface input/replication/neutral contract mismatch")
			end
			print("[TRI-FRONT][MULTI][STAGE_PASS] jet_control_surfaces")
		end
		local salaryBeforeByTeam = {}
		local salaryActivitySerialBeforeByTeam = {}
		local stipendCounter = Config.Economy.Events.ACTIVE_STIPEND.CounterAttribute
		local economyService = nil
		if vehicleType == "Tank" then
			task.wait(0.45)
			economyService = EconomyServiceModule.GetStudioTestInstance()
			if not economyService then
				error("EconomyService Studio test instance missing for salary trust")
			end
			local primedProgress = economyService.Timing.SalaryIntervalSeconds - economyService.Timing.SampleSeconds
			for _, teamData in Config.Teams do
				local salaryPlayer = playersByTeam[teamData.Id]
				if not economyService:SetStudioSalaryTestState(salaryPlayer, primedProgress) then
					error("Salary trust test setup failed for " .. salaryPlayer.Name)
				end
				salaryBeforeByTeam[teamData.Id] = economySnapshot(salaryPlayer)
				salaryActivitySerialBeforeByTeam[teamData.Id] = salaryPlayer:GetAttribute("SalaryActivitySerial")
				if salaryPlayer:GetAttribute("SalaryActivitySource") ~= "NONE"
					or typeof(salaryActivitySerialBeforeByTeam[teamData.Id]) ~= "number"
					or salaryPlayer:GetAttribute("RoundContributionEligible") ~= false
				then
					error("Salary trust baseline mismatch for " .. salaryPlayer.Name)
				end
			end
		end
		local startPosition = vehicle:GetPivot().Position
		local startLook = vehicle:GetPivot().LookVector
		local driveCommand = sendCommand(player, "DriveVehicle", {
			Direction = vehicle:GetPivot().LookVector,
			Throttle = 1,
			Steer = 0,
			Duration = 1.1,
		})
		if vehicleType == "Tank" then
			testFolder:SetAttribute("PauseSalary", false)
		end
		local driveReport = waitForCommand(driveCommand, 6)
		if vehicleType == "Tank" then
			waitUntil("movement-only salary stays AFK", 2, function()
				for _, teamData in Config.Teams do
					if playersByTeam[teamData.Id]:GetAttribute("SalaryStatus") ~= "AFK" then
						return false
					end
				end
				return true
			end)
			task.wait(0.25)
			for _, teamData in Config.Teams do
				local salaryPlayer = playersByTeam[teamData.Id]
				expectEconomyDelta(salaryPlayer, salaryBeforeByTeam[teamData.Id], {}, 0, 0, "movement-only salary")
				if salaryPlayer:GetAttribute("SalaryActivitySource") ~= "NONE"
					or salaryPlayer:GetAttribute("SalaryActivitySerial") ~= salaryActivitySerialBeforeByTeam[teamData.Id]
					or salaryPlayer:GetAttribute("RoundContributionEligible") ~= false
				then
					error("Movement or vehicle action refreshed trusted salary for " .. salaryPlayer.Name)
				end
			end

			testFolder:SetAttribute("PauseSalary", true)
			waitUntil("salary pause reflected", 2, function()
				for _, teamData in Config.Teams do
					if playersByTeam[teamData.Id]:GetAttribute("SalaryStatus") ~= "ROUND_PAUSED" then
						return false
					end
				end
				return true
			end)
			testFolder:SetAttribute("PauseSalary", false)
			if not economyService:RecordDamageActivity(player, 1) then
				error("Trusted damage activity was rejected")
			end
			waitUntil("trusted activity stipend", 3, function()
				return player:GetAttribute(stipendCounter) == salaryBeforeByTeam[teamId].Counters[stipendCounter] + 1
					and player:GetAttribute("SalaryActivitySource") == "DAMAGE"
					and player:GetAttribute("SalaryActivitySerial") == salaryActivitySerialBeforeByTeam[teamId] + 1
					and player:GetAttribute("RoundContributionEligible") == true
			end)
			testFolder:SetAttribute("PauseSalary", true)
			waitUntil("trusted salary pause reflected", 2, function()
				return player:GetAttribute("SalaryStatus") == "ROUND_PAUSED"
			end)
			for _, teamData in Config.Teams do
				local salaryPlayer = playersByTeam[teamData.Id]
				local after = if teamData.Id == teamId
					then expectEconomyDelta(
						salaryPlayer,
						salaryBeforeByTeam[teamData.Id],
						{ "ACTIVE_STIPEND" },
						0,
						0,
						"active salary"
					)
					else expectEconomyDelta(
						salaryPlayer,
						salaryBeforeByTeam[teamData.Id],
						{},
						0,
						0,
						"stationary salary"
					)
				verifyEconomyHud(salaryPlayer, {
					RoundScore = after.RoundScore,
					SessionScore = after.SessionScore,
					Credits = after.Credits,
					Kills = after.Kills,
					Deaths = after.Deaths,
					SalaryStatus = "ROUND_PAUSED",
					SalaryActivitySource = if teamData.Id == teamId then "DAMAGE" else "NONE",
					SalaryActivitySerial = salaryActivitySerialBeforeByTeam[teamData.Id] + (if teamData.Id == teamId then 1 else 0),
				})
			end
			print("[TRI-FRONT][MULTI][STAGE_PASS] active_salary")
			print("[TRI-FRONT][MULTI][STAGE_PASS] salary_trust")

			local reserveBeforeByTeam = {}
			local reserveCounter = Config.Economy.Events.RESERVE_STIPEND.CounterAttribute
			local reserveCap = Config.Economy.ReserveStipend.MaxPerRound
			for _, teamData in Config.Teams do
				reserveBeforeByTeam[teamData.Id] = economySnapshot(playersByTeam[teamData.Id])
			end
			testFolder:SetAttribute("PauseReserveStipend", false)
			waitUntil("capped reserve stipend for all clients", 5, function()
				for _, teamData in Config.Teams do
					local reservePlayer = playersByTeam[teamData.Id]
					if reservePlayer:GetAttribute(reserveCounter)
						~= reserveBeforeByTeam[teamData.Id].Counters[reserveCounter] + reserveCap
					then
						return false
					end
				end
				return true
			end)
			local reserveEvents = {}
			for _ = 1, reserveCap do table.insert(reserveEvents, "RESERVE_STIPEND") end
			local reserveCappedByTeam = {}
			for _, teamData in Config.Teams do
				local reservePlayer = playersByTeam[teamData.Id]
				local after = expectEconomyDelta(
					reservePlayer,
					reserveBeforeByTeam[teamData.Id],
					reserveEvents,
					0,
					0,
					"capped reserve stipend"
				)
				reserveCappedByTeam[teamData.Id] = after
				verifyEconomyHud(reservePlayer, {
					RoundScore = after.RoundScore,
					SessionScore = after.SessionScore,
					Credits = after.Credits,
					Kills = after.Kills,
					Deaths = after.Deaths,
					SalaryStatus = "ROUND_PAUSED",
					ReserveStipendStatus = "CAPPED",
					ReserveStipendRoundCount = reserveCap,
				})
			end
			task.wait(0.7)
			for _, teamData in Config.Teams do
				expectEconomyDelta(
					playersByTeam[teamData.Id],
					reserveCappedByTeam[teamData.Id],
					{},
					0,
					0,
					"reserve stipend cap guard"
				)
			end
			testFolder:SetAttribute("PauseReserveStipend", true)
			print("[TRI-FRONT][MULTI][STAGE_PASS] reserve_stipend")
		end
		waitUntil(vehicleType .. " movement", 6, function()
			return (vehicle:GetPivot().Position - startPosition):Dot(startLook) >= minimumDistance
		end)
		if not driveReport.Data.VehicleHudReady then
			error(vehicleType .. " HUD did not switch into vehicle mode: " .. tostring(driveReport.Data.VehicleHudText))
		end
		local expiredAbility = waitForCommand(sendCommand(player, "ReadVehicleAbility", {
			VehicleId = vehicle:GetAttribute("VehicleId"),
		}), 5).Data
		if expiredAbility.AbilityActive ~= false
			or expiredAbility.AbilityStatus ~= "ABILITY_COOLDOWN"
			or expiredAbility.SmokeModelCount ~= 0
			or expiredAbility.UnsafeSmokePartCount ~= 0
			or (vehicleType == "Jet" and expiredAbility.AfterburnerActive ~= false)
		then
			error(vehicleType .. " ability expiry/cleanup mismatch")
		end

		local damageTestService = VehicleServiceModule.GetStudioTestInstance()
		local damageVehicleId = vehicle:GetAttribute("VehicleId")
		local damageMaxHealth = vehicle:GetAttribute("MaxHealth")
		if not damageTestService or typeof(damageVehicleId) ~= "string" or typeof(damageMaxHealth) ~= "number" then
			error(vehicleType .. " damage-state test setup missing")
		end
		local damageRevision = expiredAbility.DamageRevision
		for _, damageCase in {
			{ Ratio = 0.65, Id = "DAMAGED", Speed = 0.90, Turn = 0.92, Smoke = 8, Sparks = 2, Flame = 0, Enabled = 2 },
			{ Ratio = 0.30, Id = "CRITICAL", Speed = 0.72, Turn = 0.78, Smoke = 20, Sparks = 6, Flame = 4, Enabled = 3 },
		} do
			if not damageTestService:SetStudioTestVehicleHealth(damageVehicleId, damageMaxHealth * damageCase.Ratio) then
				error(vehicleType .. " damage-state staging failed: " .. damageCase.Id)
			end
			damageRevision += 1
			task.wait(0.2)
			local damageData = waitForCommand(sendCommand(player, "ReadVehicleAbility", {
				VehicleId = damageVehicleId,
			}), 5).Data
			local expectedCap = if vehicleType == "Jet"
				then Config.Vehicles.Jet.MaxSpeed * damageCase.Speed
				else 0
			local worldEffectRateScale = numberOrInfinity(damageData.WorldEffectRateScale)
			if damageData.DamageState ~= damageCase.Id
				or math.abs((damageData.DamageHealthRatio or 0) - damageCase.Ratio) > 0.001
				or damageData.DamageSpeedMultiplier ~= damageCase.Speed
				or damageData.DamageTurnMultiplier ~= damageCase.Turn
				or damageData.DamageRevision ~= damageRevision
				or damageData.DamageAttachmentCount ~= 1
				or damageData.DamageEmitterCount ~= Config.VehicleDamageStates.EffectEmitterCount
				or damageData.ScalableDamageEmitterCount ~= Config.VehicleDamageStates.EffectEmitterCount
				or damageData.EnabledDamageEmitterCount ~= damageCase.Enabled
				or damageData.DamageSmokeBaseRate ~= damageCase.Smoke
				or damageData.DamageSparkBaseRate ~= damageCase.Sparks
				or damageData.DamageFlameBaseRate ~= damageCase.Flame
				or math.abs(numberOrInfinity(damageData.DamageSmokeRate)
					- damageCase.Smoke * worldEffectRateScale) > 0.001
				or math.abs(numberOrInfinity(damageData.DamageSparkRate)
					- damageCase.Sparks * worldEffectRateScale) > 0.001
				or math.abs(numberOrInfinity(damageData.DamageFlameRate)
					- damageCase.Flame * worldEffectRateScale) > 0.001
				or damageData.HudDamageState ~= damageCase.Id
				or math.abs((damageData.HudDamageHealthRatio or 0) - damageCase.Ratio) > 0.001
				or damageData.HudDamageSpeedMultiplier ~= damageCase.Speed
				or damageData.HudDamageTurnMultiplier ~= damageCase.Turn
				or damageData.HudDamageRevision ~= damageRevision
				or damageData.HudDamageTextFits ~= true
				or math.abs((damageData.AbilitySpeedCap or 0) - expectedCap) > 0.01
			then
				error(vehicleType .. " damage-state replication/VFX mismatch: " .. damageCase.Id)
			end
		end
		if not damageTestService:SetStudioTestVehicleHealth(damageVehicleId, damageMaxHealth) then
			error(vehicleType .. " healthy restoration staging failed")
		end
		damageRevision += 1
		task.wait(0.2)
		local restoredDamage = waitForCommand(sendCommand(player, "ReadVehicleAbility", {
			VehicleId = damageVehicleId,
		}), 5).Data
		if restoredDamage.DamageState ~= "HEALTHY"
			or restoredDamage.DamageHealthRatio ~= 1
			or restoredDamage.DamageSpeedMultiplier ~= 1
			or restoredDamage.DamageTurnMultiplier ~= 1
			or restoredDamage.DamageRevision ~= damageRevision
			or restoredDamage.EnabledDamageEmitterCount ~= 0
			or restoredDamage.ScalableDamageEmitterCount ~= Config.VehicleDamageStates.EffectEmitterCount
			or restoredDamage.DamageSmokeRate ~= 0
			or restoredDamage.DamageSparkRate ~= 0
			or restoredDamage.DamageFlameRate ~= 0
			or restoredDamage.HudDamageState ~= "HEALTHY"
			or restoredDamage.HudDamageTextFits ~= true
		then
			error(vehicleType .. " damage-state restoration mismatch")
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] " .. string.lower(vehicleType) .. "_damage_states")

		testFolder:SetAttribute("Stage", string.upper(vehicleType) .. "_WEAPON")
		local muzzle = vehicle:FindFirstChild("Muzzle", true)
		if not muzzle or not muzzle:IsA("BasePart") then
			error(vehicleType .. " muzzle missing")
		end
		local fireDirection = vehicle:GetPivot().LookVector
		local targetDistance = if vehicleType == "Tank" then 18 else 180
		local proxySize = if vehicleType == "Tank" then Vector3.new(12, 12, 4) else Vector3.new(100, 100, 100)
		local targetPlayer = playersByTeam[targetTeamId]
		local targetHumanoid, targetProxy, targetRoot, originalMaxHealth, originalHealth = prepareVehicleWeaponTarget(
			targetPlayer,
			muzzle.Position,
			fireDirection,
			targetDistance,
			proxySize
		)
		local targetHealthBefore = targetHumanoid.Health
		local fireCommand = sendCommand(player, "FireVehicle", {
			Direction = fireDirection,
			WeaponType = vehicleType,
			Shots = 2,
			Spacing = 0,
			CooldownRetrySeconds = (if vehicleType == "Tank" then Config.Vehicles.Tank.FireInterval else Config.Vehicles.Jet.FireInterval) + 0.15,
			ObserveSeconds = 0.45,
		})
		local fireReport = waitForCommand(fireCommand, 8)
		waitUntil(vehicleType .. " weapon damage", 4, function()
			return targetHumanoid.Health < targetHealthBefore
		end)
		local damageDealt = targetHealthBefore - targetHumanoid.Health
		local maximumSingleShotDamage = if vehicleType == "Tank" then Config.Vehicles.Tank.Damage else Config.Vehicles.Jet.Damage
		if damageDealt <= maximumSingleShotDamage or damageDealt > maximumSingleShotDamage * 2 + 0.75 then
			error(vehicleType .. " cooldown/retry damage was outside two accepted shots: " .. tostring(damageDealt))
		end
		if fireReport.Data.ShotFXCount ~= 2 then
			error(vehicleType .. " expected two accepted ShotFX, got " .. tostring(fireReport.Data.ShotFXCount))
		end
		if fireReport.Data.HitConfirmCount ~= 2 then
			error(vehicleType .. " expected two hit confirmations, got " .. tostring(fireReport.Data.HitConfirmCount))
		end
		if typeof(fireReport.Data.LastHitPosition) ~= "Vector3" then
			error(vehicleType .. " did not report an impact position")
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] " .. string.lower(vehicleType) .. "_fire")
		if vehicleType == "Tank" then
			local playerImpactPosition = fireReport.Data.LastHitPosition
			local playerBlastOrigin = playerImpactPosition
				+ (playerImpactPosition - targetRoot.Position).Unit * 0.25
			local playerFalloff = 1
				- ((targetRoot.Position - playerImpactPosition).Magnitude / Config.Vehicles.Tank.BlastRadius) * 0.45
			local function runPlayerOcclusionCase(label, blockedSamples, expectedVisibility)
				targetHumanoid.Health = targetHealthBefore
				local occluders = createBlastSampleOccluders(
					runtime,
					label,
					playerBlastOrigin,
					targetRoot.Position,
					1.8,
					blockedSamples
				)
				task.wait(Config.Vehicles.Tank.FireInterval + 0.2)
				local healthBeforeCase = targetHumanoid.Health
				local command = sendCommand(player, "FireVehicle", {
					Direction = fireDirection,
					WeaponType = vehicleType,
					Shots = 1,
					Spacing = 0,
					CooldownRetrySeconds = 0,
					ObserveSeconds = 0.35,
				})
				local report = waitForCommand(command, 6)
				destroyInstances(occluders)
				local damage = healthBeforeCase - targetHumanoid.Health
				local expectedDamage = Config.Vehicles.Tank.Damage * playerFalloff * expectedVisibility
				if math.abs(damage - expectedDamage) > 1 then
					error(label .. " damage mismatch: " .. tostring(damage) .. " expected " .. tostring(expectedDamage))
				end
				local expectedHitConfirms = if expectedVisibility > 0 then 1 else 0
				if report.Data.ShotFXCount ~= 1
					or report.Data.HitConfirmCount ~= expectedHitConfirms
					or report.Data.Killed == true
				then
					error(label .. " feedback mismatch")
				end
				if typeof(report.Data.LastHitPosition) ~= "Vector3"
					or (report.Data.LastHitPosition - playerImpactPosition).Magnitude > 0.1
				then
					error(label .. " changed the fixed blast impact")
				end
				print("[TRI-FRONT][MULTI][STAGE_PASS] " .. label)
			end

			runPlayerOcclusionCase("tank_blast_two_thirds", { -1 }, 2 / 3)
			runPlayerOcclusionCase("tank_blast_one_third", { -1, 1 }, 1 / 3)
			runPlayerOcclusionCase("tank_blast_blocked", { -1, 0, 1 }, 0)

			targetHumanoid.Health = targetHealthBefore
			stagePlayer(targetTeamId)
			local vehicleService = VehicleServiceModule.GetStudioTestInstance()
			if not vehicleService then
				error("VehicleService Studio test instance missing")
			end
			local targetVehicle = findVehicle(runtime, "Tank", 3)
			if not targetVehicle then
				error("Enemy tank missing for blast branch test")
			end
			local targetVehicleId = targetVehicle:GetAttribute("VehicleId")
			if typeof(targetVehicleId) ~= "string" then
				error("Enemy tank VehicleId missing")
			end
			local horizontalDirection = Vector3.new(fireDirection.X, 0, fireDirection.Z)
			if horizontalDirection.Magnitude < 0.8 then
				error("Tank fire direction is not horizontal enough for blast test")
			end
			horizontalDirection = horizontalDirection.Unit
			local right = horizontalDirection:Cross(Vector3.yAxis).Unit
			local impactCenter = muzzle.Position + fireDirection * 18
			local impactPart = Instance.new("Part")
			impactPart.Name = "TankVehicleBlastImpact"
			impactPart.Size = Vector3.new(4, 4, 2)
			impactPart.CFrame = CFrame.lookAt(impactCenter, impactCenter + fireDirection)
			impactPart.Anchored = true
			impactPart.CanCollide = false
			impactPart.CanTouch = false
			impactPart.CanQuery = true
			impactPart.CastShadow = false
			impactPart.Transparency = 1
			impactPart.Parent = runtime
			local targetVehiclePosition = Vector3.new(
				impactCenter.X + right.X * 18,
				vehicle:GetPivot().Position.Y,
				impactCenter.Z + right.Z * 18
			)
			local targetVehicleCFrame = CFrame.lookAt(
				targetVehiclePosition,
				Vector3.new(impactCenter.X, targetVehiclePosition.Y, impactCenter.Z)
			)
			if not vehicleService:SetStudioTestVehicleState(
				targetVehicleId,
				targetVehicleCFrame,
				Config.Vehicles.Tank.MaxHealth
			) then
				error("Enemy tank could not be staged for blast test")
			end
			task.wait(Config.Vehicles.Tank.FireInterval + 0.2)
			local vehicleHealthBefore = targetVehicle:GetAttribute("Health")
			local vehicleCommand = sendCommand(player, "FireVehicle", {
				Direction = fireDirection,
				WeaponType = vehicleType,
				Shots = 1,
				Spacing = 0,
				CooldownRetrySeconds = 0,
				ObserveSeconds = 0.35,
			})
			local vehicleReport = waitForCommand(vehicleCommand, 6)
			local vehicleHealthAfter = targetVehicle:GetAttribute("Health")
			if typeof(vehicleHealthBefore) ~= "number"
				or typeof(vehicleHealthAfter) ~= "number"
				or math.abs((vehicleHealthBefore - vehicleHealthAfter) - Config.Vehicles.Tank.VehicleDamage) > 0.01
			then
				error("Tank blast vehicle damage mismatch")
			end
			if vehicleReport.Data.ShotFXCount ~= 1
				or vehicleReport.Data.HitConfirmCount ~= 1
				or vehicleReport.Data.Killed == true
				or typeof(vehicleReport.Data.LastHitPosition) ~= "Vector3"
			then
				error("Tank blast vehicle hit feedback mismatch")
			end
			local vehicleImpactPosition = vehicleReport.Data.LastHitPosition
			local vehicleBlastOrigin = vehicleImpactPosition - fireDirection * 0.25
			if not vehicleService:SetStudioTestVehicleState(
				targetVehicleId,
				targetVehicleCFrame,
				Config.Vehicles.Tank.MaxHealth
			) then
				error("Enemy tank could not be reset for blocked blast test")
			end
			local vehicleOccluders = createBlastSampleOccluders(
				runtime,
				"TankVehicleBlastCover",
				vehicleBlastOrigin,
				targetVehiclePosition,
				2.2,
				{ -1, 0, 1 }
			)
			local blockedVehicleHealth = targetVehicle:GetAttribute("Health")
			task.wait(Config.Vehicles.Tank.FireInterval + 0.2)
			local blockedVehicleCommand = sendCommand(player, "FireVehicle", {
				Direction = fireDirection,
				WeaponType = vehicleType,
				Shots = 1,
				Spacing = 0,
				CooldownRetrySeconds = 0,
				ObserveSeconds = 0.35,
			})
			local blockedVehicleReport = waitForCommand(blockedVehicleCommand, 6)
			destroyInstances(vehicleOccluders)
			if targetVehicle:GetAttribute("Health") ~= blockedVehicleHealth
				or blockedVehicleReport.Data.ShotFXCount ~= 1
				or blockedVehicleReport.Data.HitConfirmCount ~= 0
				or blockedVehicleReport.Data.Killed == true
			then
				error("Tank blast vehicle occlusion mismatch")
			end
			if not vehicleService:SetStudioTestVehicleState(
				targetVehicleId,
				targetVehicleCFrame,
				Config.Vehicles.Tank.VehicleDamage
			) then
				error("Enemy tank could not be staged for destruction feedback test")
			end
			local targetDriver = playersByTeam[3]
			local targetDriverSeat = targetVehicle:FindFirstChild("DriverSeat")
			if not targetDriverSeat or not targetDriverSeat:IsA("VehicleSeat") then
				error("Enemy tank DriverSeat missing for occupant destruction test")
			end
			targetDriver:SetAttribute("StudioAutomationInput", true)
			local targetDriverCharacter, targetDriverHumanoid, targetDriverRoot = positionPlayer(
				targetDriver,
				targetDriverSeat.Position + Vector3.new(0, 4, 0),
				targetDriverSeat.Position + targetDriverSeat.CFrame.LookVector * 10,
				false
			)
			targetDriverHumanoid.MaxHealth = 500
			targetDriverHumanoid.Health = 500
			local destructionForceField = Instance.new("ForceField")
			destructionForceField.Name = "VehicleDestructionForceField"
			destructionForceField.Visible = false
			destructionForceField.Parent = targetDriverCharacter
			targetDriverRoot.Anchored = false
			targetDriverSeat:Sit(targetDriverHumanoid)
			waitUntil("enemy tank occupant seated", 5, function()
				return targetDriverSeat.Occupant == targetDriverHumanoid
					and targetDriverHumanoid.SeatPart == targetDriverSeat
					and targetVehicle:GetAttribute("DriverUserId") == targetDriver.UserId
					and targetDriver:GetAttribute("LastVehicleAccessCode") == "ACCESS_GRANTED"
					and targetDriver:GetAttribute("VehicleDeploymentsUsed_Tank") == 1
					and targetVehicle:GetAttribute("DeploymentClaimCount") == 1
			end)
			local shooterKillsBefore = player:GetAttribute("Kills")
			local targetDriverDeathsBefore = targetDriver:GetAttribute("Deaths")
			local shooterEconomyBefore = economySnapshot(player)
			local targetDriverEconomyBefore = economySnapshot(targetDriver)
			if typeof(shooterKillsBefore) ~= "number" or typeof(targetDriverDeathsBefore) ~= "number" then
				error("Kill/death counters missing before vehicle occupant test")
			end
			task.wait(Config.Vehicles.Tank.FireInterval + 0.2)
			local lethalVehicleCommand = sendCommand(player, "FireVehicle", {
				Direction = fireDirection,
				WeaponType = vehicleType,
				Shots = 1,
				Spacing = 0,
				CooldownRetrySeconds = 0,
				ObserveSeconds = 0.45,
			})
			local lethalVehicleReport = waitForCommand(lethalVehicleCommand, 6)
			waitUntil("destroyed vehicle occupant death", 4, function()
				return targetDriverHumanoid.Health <= 0
			end)
			waitUntil("vehicle occupant scoring", 4, function()
				return player:GetAttribute("Kills") == shooterKillsBefore + 1
					and targetDriver:GetAttribute("Deaths") == targetDriverDeathsBefore + 1
			end)
			if targetVehicle.Parent ~= nil
				or lethalVehicleReport.Data.ShotFXCount ~= 1
				or lethalVehicleReport.Data.HitConfirmCount ~= 1
				or lethalVehicleReport.Data.Killed ~= true
				or player:GetAttribute("Kills") ~= shooterKillsBefore + 1
				or targetDriver:GetAttribute("Deaths") ~= targetDriverDeathsBefore + 1
			then
				error("Tank vehicle occupant destruction or scoring mismatch")
			end
			local shooterEconomyAfter = expectEconomyDelta(
				player,
				shooterEconomyBefore,
				{ "ELIMINATION", "TANK_DESTROY" },
				1,
				0,
				"occupied tank destruction"
			)
			local targetDriverEconomyAfter = expectEconomyDelta(
				targetDriver,
				targetDriverEconomyBefore,
				{},
				0,
				1,
				"occupied tank victim"
			)
			task.wait(0.2)
			expectEconomyDelta(player, shooterEconomyAfter, {}, 0, 0, "occupied tank duplicate guard")
			expectEconomyDelta(targetDriver, targetDriverEconomyAfter, {}, 0, 0, "occupied tank victim duplicate guard")
			targetDriver:SetAttribute("StudioAutomationInput", false)
			local reinforcedArmorId = "ARMOR_REINFORCED"
			local reinforcedLoadout = Config.LoadoutById[Config.DefaultLoadoutId]
			if not reinforcedLoadout or reinforcedLoadout.Id ~= "ASSAULT" then
				error("Tank reinforced-center target loadout missing")
			end
			local reinforcedProfile = Config.Shop.ResolvePlayerProfile(reinforcedLoadout.Player, reinforcedArmorId)
			if reinforcedProfile.MaxHealth ~= 125
				or reinforcedProfile.MaxHealth - Config.Vehicles.Tank.Damage ~= 10
			then
				error("Tank reinforced-center source profile mismatch")
			end
			waitUntil("vehicle occupant respawn", Players.RespawnTime + 8, function()
				local character = targetDriver.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local root = character and character:FindFirstChild("HumanoidRootPart")
				return character ~= nil
					and character ~= targetDriverCharacter
					and humanoid ~= nil
					and humanoid.Health == reinforcedProfile.MaxHealth
					and humanoid.MaxHealth == reinforcedProfile.MaxHealth
					and root ~= nil
					and root:IsA("BasePart")
					and targetDriver:GetAttribute("ActiveLoadoutId") == reinforcedLoadout.Id
					and targetDriver:GetAttribute("EquippedArmorId") == reinforcedArmorId
					and targetDriver:GetAttribute("ActiveArmorId") == reinforcedArmorId
					and character:GetAttribute("ArmorId") == reinforcedArmorId
			end)
			impactPart:Destroy()
			testFolder:SetAttribute("Stage", "TANK_REINFORCED_CENTER")
			local centerTargetCharacter = targetDriver.Character
			local centerTargetHumanoid = centerTargetCharacter
				and centerTargetCharacter:FindFirstChildOfClass("Humanoid")
			local centerTargetRoot = centerTargetCharacter
				and centerTargetCharacter:FindFirstChild("HumanoidRootPart")
			if not centerTargetCharacter
				or not centerTargetHumanoid
				or not centerTargetRoot
				or not centerTargetRoot:IsA("BasePart")
			then
				error("Tank reinforced-center target character missing")
			end
			local centerShooterEconomyBefore = economySnapshot(player)
			local centerTargetEconomyBefore = economySnapshot(targetDriver)
			local centerLastDamageAtBefore = targetDriver:GetAttribute("LastDamageAt")
			local centerQueryStates = {}
			local centerProxy = nil
			local centerDamage = nil
			local centerRemainingHealth = nil
			local centerFireDirection = vehicle:GetPivot().LookVector
			if centerFireDirection.Magnitude < 0.8 then
				error("Tank reinforced-center fire direction invalid")
			end
			centerFireDirection = centerFireDirection.Unit
			local centerImpactPosition = muzzle.Position + centerFireDirection * 18
			local centerHitOk, centerHitFailure = xpcall(function()
				local stagedCharacter, stagedHumanoid, stagedRoot = positionPlayer(
					targetDriver,
					centerImpactPosition,
					muzzle.Position,
					true
				)
				if stagedCharacter ~= centerTargetCharacter
					or stagedHumanoid ~= centerTargetHumanoid
					or stagedRoot ~= centerTargetRoot
				then
					error("Tank reinforced-center target changed during staging")
				end
				for _, descendant in stagedCharacter:GetDescendants() do
					if descendant:IsA("BasePart") then
						centerQueryStates[descendant] = descendant.CanQuery
						descendant.CanQuery = false
					end
				end

				local proxyCenter = stagedRoot.Position + centerFireDirection * 0.05
				centerProxy = Instance.new("Part")
				centerProxy.Name = "TankReinforcedCenterImpact"
				centerProxy.Size = Vector3.new(8, 8, 0.1)
				centerProxy.CFrame = CFrame.lookAt(proxyCenter, proxyCenter + centerFireDirection)
				centerProxy.Anchored = true
				centerProxy.CanCollide = false
				centerProxy.CanTouch = false
				centerProxy.CanQuery = true
				centerProxy.CastShadow = false
				centerProxy.Transparency = 1
				centerProxy.Parent = stagedCharacter

				if not economyService:ResetStudioOpponentContributionPair(player, targetDriver) then
					error("Tank reinforced-center contribution reset failed")
				end
				local contributionBefore = economyService:GetOpponentContributionSnapshot(player, targetDriver)
				if not contributionBefore
					or contributionBefore.RewardedEliminations ~= 0
					or contributionBefore.TrustedDamage ~= 0
				then
					error("Tank reinforced-center contribution baseline mismatch")
				end

				task.wait(Config.Vehicles.Tank.FireInterval + 0.2)
				local healthBeforeCenterHit = stagedHumanoid.Health
				local centerReport = waitForCommand(sendCommand(player, "FireVehicle", {
					Direction = centerFireDirection,
					WeaponType = vehicleType,
					Shots = 1,
					Spacing = 0,
					CooldownRetrySeconds = 0,
					ObserveSeconds = 0.45,
				}), 6).Data
				waitUntil("tank reinforced-center damage", 4, function()
					return stagedHumanoid.Health < healthBeforeCenterHit
				end)
				centerDamage = healthBeforeCenterHit - stagedHumanoid.Health
				centerRemainingHealth = stagedHumanoid.Health
				local contributionAfter = economyService:GetOpponentContributionSnapshot(player, targetDriver)
				if math.abs(centerDamage - Config.Vehicles.Tank.Damage) > 0.01
					or math.abs(centerRemainingHealth - 10) > 0.01
					or centerReport.ShotFXCount ~= 1
					or centerReport.HitConfirmCount ~= 1
					or centerReport.Killed ~= false
					or typeof(centerReport.LastHitPosition) ~= "Vector3"
					or (centerReport.LastHitPosition - stagedRoot.Position).Magnitude > 0.1
					or not contributionAfter
					or contributionAfter.RewardedEliminations ~= 0
					or math.abs(contributionAfter.TrustedDamage - Config.Vehicles.Tank.Damage) > 0.01
					or targetDriver:GetAttribute("ActiveLoadoutId") ~= reinforcedLoadout.Id
					or targetDriver:GetAttribute("EquippedArmorId") ~= reinforcedArmorId
					or targetDriver:GetAttribute("ActiveArmorId") ~= reinforcedArmorId
					or stagedCharacter:GetAttribute("ArmorId") ~= reinforcedArmorId
				then
					error("Tank reinforced-center production hit mismatch")
				end
				expectEconomyDelta(player, centerShooterEconomyBefore, {}, 0, 0, "reinforced-center shooter")
				expectEconomyDelta(targetDriver, centerTargetEconomyBefore, {}, 0, 0, "reinforced-center target")
			end, debug.traceback)

			for part, canQuery in centerQueryStates do
				if part.Parent then
					part.CanQuery = canQuery
				end
			end
			if centerProxy then
				centerProxy:Destroy()
			end
			targetDriver:SetAttribute("LastDamageAt", centerLastDamageAtBefore)
			local centerContributionReset = economyService:ResetStudioOpponentContributionPair(player, targetDriver)
			if centerTargetHumanoid.Parent and centerTargetHumanoid.Health > 0 then
				centerTargetHumanoid.Health = reinforcedProfile.MaxHealth
				stagePlayer(3)
			end
			if not centerHitOk then
				error(centerHitFailure)
			end
			if not centerContributionReset then
				error("Tank reinforced-center contribution cleanup failed")
			end
			testFolder:SetAttribute("TankReinforcedCenterHitReady", true)
			testFolder:SetAttribute("TankReinforcedCenterTargetHealth", reinforcedProfile.MaxHealth)
			testFolder:SetAttribute("TankReinforcedCenterDamage", centerDamage)
			testFolder:SetAttribute("TankReinforcedCenterRemainingHealth", centerRemainingHealth)
			testFolder:SetAttribute("TankReinforcedCenterArmorId", reinforcedArmorId)
			testFolder:SetAttribute("TankReinforcedCenterLoadoutId", reinforcedLoadout.Id)
			print("[TRI-FRONT][MULTI][STAGE_PASS] tank_reinforced_center assault125_to10")
			print("[TRI-FRONT][MULTI][STAGE_PASS] tank_blast_vehicle_occupant")
		end
		targetProxy:Destroy()
		if vehicleType == "Tank" then
			local destructionService = DestructionServiceModule.GetStudioTestInstance()
			local cover = destructionService and destructionService:GetFirstCover() or nil
			if not destructionService or not cover then error("DestructionService Studio cover missing") end
			local originalCoverCFrame = cover.Core.CFrame
			local stagedCoverCFrame = CFrame.lookAt(muzzle.Position + fireDirection * 22, muzzle.Position)
			if not destructionService:SetStudioTestCoverCFrame(cover.Id, stagedCoverCFrame) then
				error("Destructible cover staging failed")
			end
			local destructionEconomyBefore = economySnapshot(player)
			task.wait(Config.Vehicles.Tank.FireInterval + 0.2)
			local coverFire = waitForCommand(sendCommand(player, "FireVehicle", {
				Direction = fireDirection,
				WeaponType = "Tank",
				Shots = 1,
				Spacing = 0,
				CooldownRetrySeconds = 0,
				ObserveSeconds = 0.4,
			}), 6).Data
			waitUntil("tank destructible cover", 4, function()
				return cover.Destroyed == true
					and cover.Model:GetAttribute("LastDamageSource") == "TANK"
					and cover.State:GetAttribute("Health") == 0
			end)
			for _, partRecord in cover.Parts do
				if partRecord.Part.CanCollide or partRecord.Part.CanQuery then error("Destroyed cover still blocks movement or raycasts") end
			end
			local replicatedCover = waitForCommand(sendCommand(player, "ReadDestructionState", { Id = cover.Id }), 5).Data
			if replicatedCover.Health ~= 0
				or replicatedCover.Destroyed ~= true
				or replicatedCover.Source ~= "TANK"
				or replicatedCover.ModelHealth ~= 0
				or replicatedCover.ModelDestroyed ~= true
				or replicatedCover.PartCount ~= Config.Destruction.PartBudget.MaximumParts / Config.Destruction.PartBudget.MaximumCovers
				or replicatedCover.Collidable ~= 0
				or replicatedCover.Queryable ~= 0
			then
				error("Destructible client replication mismatch")
			end
			if coverFire.ShotFXCount ~= 1 or coverFire.HitConfirmCount ~= 1 or coverFire.Killed ~= false then
				error("Tank destructible feedback mismatch")
			end
			local revisionAfterDestroy = cover.State:GetAttribute("Revision")
			local duplicateHit = destructionService:DamageCover(cover, 50, "TANK")
			if duplicateHit ~= false or cover.State:GetAttribute("Revision") ~= revisionAfterDestroy then
				error("Destroyed cover duplicate damage guard failed")
			end
			if not destructionService:SetStudioTestCoverCFrame(cover.Id, originalCoverCFrame)
				or cover.Destroyed ~= false
				or cover.Health ~= Config.Destruction.MaxHealth
			then
				error("Destructible cover test restore failed")
			end
			expectEconomyDelta(player, destructionEconomyBefore, {}, 0, 0, "destructible cover no reward")
			print("[TRI-FRONT][MULTI][STAGE_PASS] destruction_tank")
		end
		targetHumanoid.MaxHealth = originalMaxHealth
		targetHumanoid.Health = math.min(originalHealth, originalMaxHealth)
		stagePlayer(targetTeamId)

		if vehicleType == "Jet" then
			waitUntil("jet afterburner cooldown", 4, function()
				local report = waitForCommand(sendCommand(player, "ReadVehicleAbility", {
					VehicleId = vehicle:GetAttribute("VehicleId"),
				}), 5).Data
				return report.AbilityStatus == "READY"
			end)
			if not damageTestService:SetStudioTestVehicleHealth(damageVehicleId, damageMaxHealth * 0.30) then
				error("Jet critical afterburner staging failed")
			end
			task.wait(0.2)
			local reactivated = waitForCommand(sendCommand(player, "ActivateVehicleAbility", {
				Count = 1,
				ObserveSeconds = 0.15,
			}), 5).Data
			local criticalBoostCap = Config.Vehicles.Jet.MaxSpeed
				* Config.VehicleDamageStates.States.CRITICAL.SpeedMultiplier
				* Config.VehicleAbilities.Abilities.JET_AFTERBURNER.SpeedMultiplier
			if reactivated.AbilityActive ~= true
				or reactivated.LastCode ~= "ACTIVATED"
				or reactivated.DamageState ~= "CRITICAL"
				or reactivated.EnabledDamageEmitterCount ~= 3
				or math.abs((reactivated.AbilitySpeedCap or 0) - criticalBoostCap) > 0.01
			then
				error("Jet afterburner reactivation mismatch")
			end
			if not damageTestService:SetStudioTestVehicleHealth(damageVehicleId, damageMaxHealth) then
				error("Jet post-boost damage restoration failed")
			end
		end
		local vehicleIdForExit = vehicle:GetAttribute("VehicleId")
		local exitCommand = sendCommand(player, "ExitVehicle", {})
		waitForCommand(exitCommand, 4)
		waitUntil(vehicleType .. " exit", 4, function()
			return seat.Occupant == nil and vehicle:GetAttribute("DriverUserId") == 0
		end)
		if vehicleType == "Jet" then
			local exitedAbility = waitForCommand(sendCommand(player, "ReadVehicleAbility", {
				VehicleId = vehicleIdForExit,
			}), 5).Data
			if exitedAbility.AbilityActive ~= false
				or exitedAbility.AfterburnerActive ~= false
				or exitedAbility.AbilityCancelCode ~= "DRIVER_EXITED"
			then
				error("Jet afterburner did not cancel on exit")
			end
		end
		player:SetAttribute("StudioAutomationInput", false)
		stagePlayer(teamId)
		print("[TRI-FRONT][MULTI][STAGE_PASS] " .. string.lower(vehicleType))
	end

	testVehicle(1, "Tank", 4, 2)
	testVehicle(2, "Jet", 12, 3)
	stageAll()

	local function baseState(baseId)
		return basesState:FindFirstChild(baseId)
	end
	local function expectInitialBaseOwners()
		for _, baseData in Config.Bases do
			if baseState(baseData.Id):GetAttribute("OwnerTeamId") ~= baseData.InitialTeamId then
				error(baseData.Id .. " changed owner during central objective test")
			end
		end
	end

	testFolder:SetAttribute("Stage", "CENTRAL_CAPTURE")
	local centralEconomyBefore = economySnapshotsByTeam()
	moveToCentral(1, 0)
	waitUntil("central objective captured by team 1", 5, function()
		return centralState:GetAttribute("OwnerTeamId") == 1
			and centralState:GetAttribute("CaptureTeamId") == 0
			and centralState:GetAttribute("Contested") == false
			and centralState:GetAttribute("Active") == true
	end)
	if gameState:GetAttribute("RoundPhase") ~= "Active" or gameState:GetAttribute("WinnerTeamId") ~= 0 then
		error("Central objective incorrectly affected round victory")
	end
	expectInitialBaseOwners()
	local centralEconomyAfter = expectOnlyTeamReward(
		centralEconomyBefore,
		1,
		{ "CENTRAL_CAPTURE" },
		"central capture"
	)
	verifyEconomyHud(playersByTeam[1], {
		RoundScore = centralEconomyAfter[1].RoundScore,
		SessionScore = centralEconomyAfter[1].SessionScore,
		Credits = centralEconomyAfter[1].Credits,
		Kills = centralEconomyAfter[1].Kills,
		Deaths = centralEconomyAfter[1].Deaths,
		SalaryStatus = "ROUND_PAUSED",
	})
	verifyObjectiveHud(1, 0, false, true)
	print("[TRI-FRONT][MULTI][STAGE_PASS] central_capture")

	testFolder:SetAttribute("Stage", "CENTRAL_SUPPLY")
	local supplyPlayer = playersByTeam[1]
	local _, supplyHumanoid = positionPlayer(
		supplyPlayer,
		Config.CentralObjective.Position + Vector3.new(0, 4, 0),
		Config.CentralObjective.Position + Vector3.new(0, 4, -10),
		true
	)
	supplyHumanoid.Health = math.max(1, supplyHumanoid.MaxHealth - 40)
	local supplyHealthBefore = supplyHumanoid.Health
	supplyPlayer:SetAttribute("LastDamageAt", 0)
	supplyPlayer:SetAttribute("ReserveAmmo", 0)
	local supplyLoadout = Config.LoadoutById[supplyPlayer:GetAttribute("ActiveLoadoutId")]
	local expectedSupplyAmmo = supplyLoadout.Weapon.ReserveAmmoPerSupplyPulse
	waitUntil("central infantry supply", 4, function()
		return supplyHumanoid.Health > supplyHealthBefore
			and supplyPlayer:GetAttribute("ReserveAmmo") == expectedSupplyAmmo
	end)

	stageAll()
	local vehicleService = VehicleServiceModule.GetStudioTestInstance()
	if not vehicleService then
		error("VehicleService Studio test instance missing for central repair")
	end
	local repairTank = findVehicle(runtime, "Tank", 1)
	if not repairTank then
		error("Team 1 tank missing for central repair")
	end
	local repairTankId = repairTank:GetAttribute("VehicleId")
	local repairTankMaxHealth = repairTank:GetAttribute("MaxHealth")
	local repairTankOriginalHealth = repairTank:GetAttribute("Health")
	if typeof(repairTankId) ~= "string"
		or typeof(repairTankMaxHealth) ~= "number"
		or typeof(repairTankOriginalHealth) ~= "number"
	then
		error("Team 1 tank repair attributes missing")
	end
	local repairTankOriginalCFrame = repairTank:GetPivot()
	local repairPosition = Config.CentralObjective.Position + Vector3.new(92, 4, 0)
	local repairCFrame = CFrame.lookAt(repairPosition, repairPosition + Vector3.new(0, 0, -10))
	if not vehicleService:SetStudioTestVehicleState(repairTankId, repairCFrame, repairTankMaxHealth * 0.5) then
		error("Team 1 tank could not be staged for central repair")
	end
	task.wait(0.2)
	local stagedRepairDamage = waitForCommand(sendCommand(supplyPlayer, "ReadVehicleAbility", {
		VehicleId = repairTankId,
	}), 5).Data
	if stagedRepairDamage.DamageState ~= "DAMAGED"
		or stagedRepairDamage.DamageSmokeBaseRate ~= Config.VehicleDamageStates.States.DAMAGED.SmokeRate
		or stagedRepairDamage.DamageSparkBaseRate ~= Config.VehicleDamageStates.States.DAMAGED.SparkRate
		or stagedRepairDamage.DamageFlameBaseRate ~= 0
		or math.abs(numberOrInfinity(stagedRepairDamage.DamageSmokeRate)
			- Config.VehicleDamageStates.States.DAMAGED.SmokeRate
				* numberOrInfinity(stagedRepairDamage.WorldEffectRateScale)) > 0.001
		or math.abs(numberOrInfinity(stagedRepairDamage.DamageSparkRate)
			- Config.VehicleDamageStates.States.DAMAGED.SparkRate
				* numberOrInfinity(stagedRepairDamage.WorldEffectRateScale)) > 0.001
		or stagedRepairDamage.DamageFlameRate ~= 0
	then
		error("Central repair did not start from damaged vehicle state")
	end
	local repairSeat = repairTank:FindFirstChild("DriverSeat")
	if not repairSeat or not repairSeat:IsA("VehicleSeat") then
		error("Team 1 tank DriverSeat missing for central repair")
	end
	supplyPlayer:SetAttribute("StudioAutomationInput", true)
	local _, repairHumanoid, repairRoot = positionPlayer(
		supplyPlayer,
		repairSeat.Position + Vector3.new(0, 4, 0),
		repairSeat.Position + repairSeat.CFrame.LookVector * 10,
		false
	)
	repairRoot.Anchored = false
	repairSeat:Sit(repairHumanoid)
	waitUntil("central repair tank occupancy", 5, function()
		return repairSeat.Occupant == repairHumanoid
			and repairHumanoid.SeatPart == repairSeat
			and supplyPlayer:GetAttribute("VehicleDeploymentsUsed_Tank") == 1
			and repairTank:GetAttribute("DeploymentClaimCount") == 1
	end)
	local repairHealthBefore = repairTank:GetAttribute("Health")
	waitUntil("central vehicle repair", 4, function()
		local health = repairTank:GetAttribute("Health")
		return typeof(health) == "number"
			and typeof(repairHealthBefore) == "number"
			and health > repairHealthBefore
			and health <= repairTankMaxHealth * Config.CentralObjective.VehicleRepairCapFraction
	end)
	local repairCap = repairTankMaxHealth * Config.CentralObjective.VehicleRepairCapFraction
	waitUntil("central vehicle repair cap", 6, function()
		local health = repairTank:GetAttribute("Health")
		return typeof(health) == "number" and health >= repairCap - 0.01
	end)
	task.wait(0.45)
	if math.abs((repairTank:GetAttribute("Health") or 0) - repairCap) > 0.01 then
		error("Central vehicle repair exceeded or missed its cap")
	end
	local repairedDamage = waitForCommand(sendCommand(supplyPlayer, "ReadVehicleAbility", {
		VehicleId = repairTankId,
	}), 5).Data
	if repairedDamage.DamageState ~= "HEALTHY"
		or repairedDamage.EnabledDamageEmitterCount ~= 0
		or repairedDamage.DamageSmokeRate ~= 0
		or repairedDamage.DamageSparkRate ~= 0
		or repairedDamage.DamageFlameRate ~= 0
		or repairedDamage.HudDamageState ~= "HEALTHY"
		or repairedDamage.HudDamageTextFits ~= true
	then
		error("Central repair did not clear damaged vehicle presentation")
	end
	repairHumanoid.Sit = false
	waitUntil("central repair tank exit", 4, function()
		return repairSeat.Occupant == nil
	end)
	supplyPlayer:SetAttribute("StudioAutomationInput", false)
	stagePlayer(1)
	if not vehicleService:SetStudioTestVehicleState(
		repairTankId,
		repairTankOriginalCFrame,
		repairTankOriginalHealth
	) then
		error("Team 1 tank could not be restored after central repair")
	end
	print("[TRI-FRONT][MULTI][STAGE_PASS] central_supply")

	testFolder:SetAttribute("Stage", "CENTRAL_SUPPLY_THREAT")
	stageAll()
	moveToCentral(1, -92)
	local threatOwner = playersByTeam[1]
	local threatCharacter = getCharacter(threatOwner)
	local threatHumanoid = threatCharacter:FindFirstChildOfClass("Humanoid")
	if not threatHumanoid then
		error("Central supply threat owner humanoid missing")
	end
	threatHumanoid.Health = math.max(1, threatHumanoid.MaxHealth - 30)
	local threatHealth = threatHumanoid.Health
	threatOwner:SetAttribute("LastDamageAt", 0)
	threatOwner:SetAttribute("ReserveAmmo", 0)
	moveToCentral(3, 92)
	waitUntil("central outer supply threat", 4, function()
		return centralState:GetAttribute("OwnerTeamId") == 1
			and centralState:GetAttribute("CaptureTeamId") == 0
			and centralState:GetAttribute("Contested") == false
			and centralState:GetAttribute("Active") == false
	end)
	verifyObjectiveHud(1, 0, false, false)
	task.wait(0.45)
	if threatHumanoid.Health - threatHealth >= Config.CentralObjective.HealthPerTick * 0.5
		or threatOwner:GetAttribute("ReserveAmmo") ~= 0
	then
		error("Outer supply threat did not stop infantry supply")
	end
	stagePlayer(3)
	waitUntil("central supply restabilized", 4, function()
		return centralState:GetAttribute("OwnerTeamId") == 1
			and centralState:GetAttribute("CaptureTeamId") == 0
			and centralState:GetAttribute("Active") == true
	end)
	task.wait(0.12)
	if threatHumanoid.Health - threatHealth >= Config.CentralObjective.HealthPerTick * 0.5
		or threatOwner:GetAttribute("ReserveAmmo") ~= 0
	then
		error("Central supply pulsed before its full activation interval")
	end
	waitUntil("central supply first full pulse", 2, function()
		local threatLoadout = Config.LoadoutById[threatOwner:GetAttribute("ActiveLoadoutId")]
		return threatHumanoid.Health > threatHealth
			and threatOwner:GetAttribute("ReserveAmmo") == threatLoadout.Weapon.ReserveAmmoPerSupplyPulse
	end)

	local function seatSupplyThreat(vehicleType)
		local seat = Instance.new("VehicleSeat")
		seat.Name = "CentralThreat" .. vehicleType
		seat.Size = Vector3.new(4, 1, 4)
		seat.CFrame = CFrame.new(Config.CentralObjective.Position + Vector3.new(92, 4, 0))
		seat.Anchored = true
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat.Transparency = 1
		seat:SetAttribute("VehicleType", vehicleType)
		seat.Parent = runtime
		local player = playersByTeam[3]
		local _, humanoid, root = positionPlayer(
			player,
			seat.Position + Vector3.new(0, 4, 0),
			seat.Position + Vector3.new(0, 4, -10),
			false
		)
		root.Anchored = false
		seat:Sit(humanoid)
		waitUntil(vehicleType .. " supply threat seat", 4, function()
			return seat.Occupant == humanoid and humanoid.SeatPart == seat
		end)
		return seat, humanoid
	end

	stageAll()
	local tankThreatSeat, tankThreatHumanoid = seatSupplyThreat("Tank")
	waitUntil("enemy tank suppresses central supply", 4, function()
		return centralState:GetAttribute("OwnerTeamId") == 1
			and centralState:GetAttribute("CaptureTeamId") == 0
			and centralState:GetAttribute("Contested") == false
			and centralState:GetAttribute("Active") == false
	end)
	tankThreatHumanoid.Sit = false
	waitUntil("tank supply threat exit", 4, function()
		return tankThreatSeat.Occupant == nil
	end)
	tankThreatSeat:Destroy()
	stagePlayer(3)
	waitUntil("central supply restabilized after tank", 4, function()
		return centralState:GetAttribute("Active") == true
	end)

	local jetThreatSeat, jetThreatHumanoid = seatSupplyThreat("Jet")
	task.wait(0.45)
	if centralState:GetAttribute("OwnerTeamId") ~= 1
		or centralState:GetAttribute("CaptureTeamId") ~= 0
		or centralState:GetAttribute("Contested") ~= false
		or centralState:GetAttribute("Active") ~= true
	then
		error("Enemy jet incorrectly suppressed central supply")
	end
	jetThreatHumanoid.Sit = false
	waitUntil("jet supply threat exit", 4, function()
		return jetThreatSeat.Occupant == nil
	end)
	jetThreatSeat:Destroy()
	stagePlayer(3)
	print("[TRI-FRONT][MULTI][STAGE_PASS] central_supply_threat")

	testFolder:SetAttribute("Stage", "CENTRAL_THREE_WAY")
	stageAll()
	moveToCentral(1, -8)
	moveToCentral(2, 0)
	moveToCentral(3, 8)
	waitUntil("central three-way contest", 4, function()
		return centralState:GetAttribute("Contested") == true
			and centralState:GetAttribute("Active") == false
	end)
	local threeWayProgress = centralState:GetAttribute("CaptureProgress") or 0
	task.wait(0.35)
	if math.abs((centralState:GetAttribute("CaptureProgress") or 0) - threeWayProgress) > 0.02 then
		error("Central objective progress changed during three-way tie")
	end
	verifyObjectiveHud(1, centralState:GetAttribute("CaptureTeamId") or 0, true, false)
	print("[TRI-FRONT][MULTI][STAGE_PASS] central_three_way")

	testFolder:SetAttribute("Stage", "CENTRAL_CONTESTED")
	stageAll()
	moveToCentral(1, -4)
	moveToCentral(3, 4)
	waitUntil("central objective contested", 4, function()
		return centralState:GetAttribute("Contested") == true
			and centralState:GetAttribute("Active") == false
	end)
	local contestedOwner = playersByTeam[1]
	local contestedCharacter = getCharacter(contestedOwner)
	local contestedHumanoid = contestedCharacter:FindFirstChildOfClass("Humanoid")
	if not contestedHumanoid then
		error("Central contested owner humanoid missing")
	end
	contestedHumanoid.Health = math.max(1, contestedHumanoid.MaxHealth - 35)
	local contestedHealth = contestedHumanoid.Health
	contestedOwner:SetAttribute("LastDamageAt", 0)
	contestedOwner:SetAttribute("ReserveAmmo", 0)
	local centralContestedProgress = centralState:GetAttribute("CaptureProgress") or 0
	task.wait(0.75)
	local centralAfterContested = centralState:GetAttribute("CaptureProgress") or 0
	if math.abs(centralAfterContested - centralContestedProgress) > 0.02 then
		error("Central objective progress changed while tied")
	end
	if contestedHumanoid.Health - contestedHealth >= Config.CentralObjective.HealthPerTick * 0.5
		or contestedOwner:GetAttribute("ReserveAmmo") ~= 0
	then
		error("Central supply remained active while contested")
	end
	verifyObjectiveHud(1, centralState:GetAttribute("CaptureTeamId") or 0, true, false)
	local centralRetakeEconomyBefore = economySnapshotsByTeam()
	stagePlayer(1)
	waitUntil("central objective captured by team 3", 5, function()
		return centralState:GetAttribute("OwnerTeamId") == 3
			and centralState:GetAttribute("CaptureTeamId") == 0
			and centralState:GetAttribute("CaptureProgress") == 0
			and centralState:GetAttribute("Contested") == false
			and centralState:GetAttribute("Active") == true
	end)
	if gameState:GetAttribute("RoundPhase") ~= "Active" or gameState:GetAttribute("WinnerTeamId") ~= 0 then
		error("Central objective retake incorrectly affected round victory")
	end
	expectInitialBaseOwners()
	expectOnlyTeamReward(centralRetakeEconomyBefore, 3, { "CENTRAL_CAPTURE" }, "central retake")
	verifyObjectiveHud(3, 0, false, true)
	print("[TRI-FRONT][MULTI][STAGE_PASS] central_contested_retake")
	stageAll()

	testFolder:SetAttribute("Stage", "VEHICLE_DEPLOYMENT_BUDGET")
	local shopService = ShopServiceModule.GetStudioTestInstance()
	if not shopService then
		error("ShopService Studio test instance missing")
	end
	local budgetPlayer = playersByTeam[1]
	local budgetVehicleType = "Tank"
	local budgetLicense = Config.Shop.ResolveVehicleAccess(budgetVehicleType)
	local budgetBefore = shopService:GetVehicleDeploymentSnapshot(budgetPlayer, budgetVehicleType)
	if not budgetLicense
		or not budgetBefore
		or budgetBefore.Used ~= 1
		or budgetBefore.Remaining ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound - 1
		or budgetPlayer:GetAttribute("VehicleDeploymentsUsed_Jet") ~= 0
		or playersByTeam[2]:GetAttribute("VehicleDeploymentsUsed_Tank") ~= 0
		or playersByTeam[2]:GetAttribute("VehicleDeploymentsUsed_Jet") ~= 1
		or playersByTeam[3]:GetAttribute("VehicleDeploymentsUsed_Tank") ~= 1
	then
		error("Vehicle deployment budget type/player isolation baseline mismatch")
	end

	local shopRevisionBeforeBudget = budgetPlayer:GetAttribute("ShopRevision")
	local deploymentRevisionBeforeReconnect = budgetPlayer:GetAttribute("VehicleDeploymentRevision")
	shopService:ReleasePlayer(budgetPlayer)
	shopService:EnsurePlayer(budgetPlayer)
	local restoredBudget = shopService:GetVehicleDeploymentSnapshot(budgetPlayer, budgetVehicleType)
	if budgetPlayer:GetAttribute("Owns_" .. budgetLicense.Id) ~= true
		or not restoredBudget
		or restoredBudget.Used ~= 1
		or restoredBudget.Remaining ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound - 1
		or budgetPlayer:GetAttribute("VehicleDeploymentRevision") ~= deploymentRevisionBeforeReconnect
		or budgetPlayer:GetAttribute("ShopRevision") ~= shopRevisionBeforeBudget
	then
		error("Same-server reconnect reset round vehicle deployment state")
	end

	local firstVehicle = findVehicle(runtime, budgetVehicleType, 1)
	local firstVehicleId = firstVehicle and firstVehicle:GetAttribute("VehicleId")
	local secondVehicleId = firstVehicleId and vehicleService:RespawnStudioTestVehicle(firstVehicleId)
	if typeof(secondVehicleId) ~= "string" or secondVehicleId == firstVehicleId then
		error("Second tank deployment instance could not be staged")
	end
	local secondVehicle = waitUntil("second tank deployment instance", 4, function()
		local candidate = findVehicle(runtime, budgetVehicleType, 1)
		return if candidate and candidate:GetAttribute("VehicleId") == secondVehicleId then candidate else nil
	end)
	local secondSeat = secondVehicle:FindFirstChild("DriverSeat")
	if not secondSeat or not secondSeat:IsA("VehicleSeat") then
		error("Second tank deployment seat missing")
	end
	budgetPlayer:SetAttribute("StudioAutomationInput", true)
	local _, secondHumanoid, secondRoot = positionPlayer(
		budgetPlayer,
		secondSeat.Position + Vector3.new(0, 4, 0),
		secondSeat.Position + secondSeat.CFrame.LookVector * 10,
		false
	)
	secondRoot.Anchored = false
	secondSeat:Sit(secondHumanoid)
	waitUntil("second tank deployment consumed", 5, function()
		return secondSeat.Occupant == secondHumanoid
			and secondVehicle:GetAttribute("DriverUserId") == budgetPlayer.UserId
			and secondVehicle:GetAttribute("DeploymentClaimCount") == 1
			and budgetPlayer:GetAttribute("VehicleDeploymentsUsed_Tank") == 2
			and budgetPlayer:GetAttribute("VehicleDeploymentsRemaining_Tank") == 0
	end)
	if budgetPlayer:GetAttribute("ShopRevision") ~= shopRevisionBeforeBudget then
		error("Vehicle deployment consumption dirtied persistent shop state")
	end
	secondHumanoid.Sit = false
	waitUntil("second tank deployment exit", 4, function()
		return secondSeat.Occupant == nil and secondVehicle:GetAttribute("DriverUserId") == 0
	end)

	local thirdVehicleId = vehicleService:RespawnStudioTestVehicle(secondVehicleId)
	if typeof(thirdVehicleId) ~= "string" or thirdVehicleId == secondVehicleId then
		error("Third tank deployment instance could not be staged")
	end
	local thirdVehicle = waitUntil("third tank deployment instance", 4, function()
		local candidate = findVehicle(runtime, budgetVehicleType, 1)
		return if candidate and candidate:GetAttribute("VehicleId") == thirdVehicleId then candidate else nil
	end)
	local thirdSeat = thirdVehicle:FindFirstChild("DriverSeat")
	if not thirdSeat or not thirdSeat:IsA("VehicleSeat") then
		error("Third tank deployment seat missing")
	end
	local _, thirdHumanoid, thirdRoot = positionPlayer(
		budgetPlayer,
		thirdSeat.Position + Vector3.new(0, 4, 0),
		thirdSeat.Position + thirdSeat.CFrame.LookVector * 10,
		false
	)
	thirdRoot.Anchored = false
	local accessSerialBeforeLimit = budgetPlayer:GetAttribute("VehicleAccessSerial") or 0
	thirdSeat:Sit(thirdHumanoid)
	waitUntil("third tank deployment rejected", 5, function()
		return thirdSeat.Occupant == nil
			and thirdVehicle:GetAttribute("DriverUserId") == 0
			and thirdVehicle:GetAttribute("DeploymentClaimCount") == 0
			and budgetPlayer:GetAttribute("LastVehicleAccessCode") == "DEPLOYMENT_LIMIT_REACHED"
			and budgetPlayer:GetAttribute("VehicleAccessSerial") == accessSerialBeforeLimit + 1
	end)
	local exhaustedBudget = shopService:GetVehicleDeploymentSnapshot(budgetPlayer, budgetVehicleType)
	if not exhaustedBudget
		or exhaustedBudget.Used ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
		or exhaustedBudget.Remaining ~= 0
		or budgetPlayer:GetAttribute("VehicleDeploymentsUsed_Jet") ~= 0
		or budgetPlayer:GetAttribute("ShopRevision") ~= shopRevisionBeforeBudget
	then
		error("Rejected third deployment mutated or crossed an isolated budget")
	end
	local exhaustedHud = waitForCommand(sendCommand(budgetPlayer, "ReadShopHud", {
		ItemId = budgetLicense.Id,
		ItemOwned = true,
		ItemAccessUnlocked = true,
		ItemDeploymentLimit = Config.Shop.VehicleLicenseMaxDeploymentsPerRound,
		ItemDeploymentsUsed = Config.Shop.VehicleLicenseMaxDeploymentsPerRound,
		ItemDeploymentsRemaining = 0,
	}), 5).Data
	if exhaustedHud.Items[budgetLicense.Id].StatusText ~= "ROUND LIMIT"
		or exhaustedHud.Items[budgetLicense.Id].DeploymentAvailable ~= false
	then
		error("Exhausted vehicle deployment budget was not visible in the shop HUD")
	end
	budgetPlayer:SetAttribute("StudioAutomationInput", false)
	testFolder:SetAttribute("VehicleDeploymentBudgetReady", true)
	testFolder:SetAttribute("VehicleDeploymentLimit", Config.Shop.VehicleLicenseMaxDeploymentsPerRound)
	stageAll()
	print("[TRI-FRONT][MULTI][STAGE_PASS] vehicle_deployment_budget 2_per_type")

	local function runCaptureAndRoundResetStages()
	local function moveToBase(teamId, baseId, offsetX)
		local baseData = Config.BaseById[baseId]
		local position = baseData.Position + Vector3.new(offsetX or 0, 4, 0)
		positionPlayer(playersByTeam[teamId], position, position + Vector3.new(0, 0, -10), true)
	end

	local function verifyApproachAccentOwner(baseId, teamId)
		local runtime = Workspace:FindFirstChild("TriFrontRuntime")
		local central = runtime and runtime:FindFirstChild("CentralFort")
		local approach = central and central:FindFirstChild("Approach_" .. baseId)
		local teamData = Config.TeamById[teamId]
		if not approach
			or not approach:IsA("Folder")
			or not teamData
			or approach:GetAttribute("AccentOwnerTeamId") ~= teamId
			or approach:GetAttribute("AccentPartCount") ~= BattlefieldLayout.PartBudget.ApproachAccentPartsPerCopy
			or approach:GetAttribute("AccentOwnerMode") ~= "CURRENT_BASE_OWNER"
		then
			error("Approach accent owner folder mismatch: " .. baseId)
		end
		local liveCount = 0
		for _, accentName in BattlefieldLayout.ApproachAccentNames do
			local accent = approach:FindFirstChild(accentName)
			if not accent
				or not accent:IsA("BasePart")
				or accent.Color ~= teamData.Color
				or accent.Material ~= Enum.Material.Neon
				or accent:GetAttribute("BattlefieldRole") ~= "ApproachAccent"
				or accent:GetAttribute("FactionAccent") ~= true
				or accent:GetAttribute("VisualColorKey") ~= "Team"
				or not accent.Anchored
				or accent.CanCollide
				or accent.CanTouch
				or accent.CanQuery
				or accent.CastShadow
				or accent:FindFirstChildWhichIsA("Light") ~= nil
			then
				error("Approach accent owner presentation mismatch: " .. baseId .. "/" .. accentName)
			end
			liveCount += 1
		end
		if liveCount ~= BattlefieldLayout.PartBudget.ApproachAccentPartsPerCopy then
			error("Approach accent live count mismatch: " .. baseId)
		end
	end

	testFolder:SetAttribute("Stage", "CAPTURE")
	stageAll()
	local alphaEconomyBefore = economySnapshotsByTeam()
	moveToBase(2, "ALPHA", 0)
	waitUntil("ALPHA captured by team 2", 6, function()
		return baseState("ALPHA"):GetAttribute("OwnerTeamId") == 2
	end)
	verifyApproachAccentOwner("ALPHA", 2)
	expectOnlyTeamReward(alphaEconomyBefore, 2, { "BASE_CAPTURE" }, "ALPHA capture")
	print("[TRI-FRONT][MULTI][STAGE_PASS] capture")

	testFolder:SetAttribute("Stage", "CONTESTED")
	stageAll()
	moveToBase(1, "BRAVO", -4)
	moveToBase(3, "BRAVO", 4)
	waitUntil("BRAVO contested", 4, function()
		local state = baseState("BRAVO")
		return state:GetAttribute("Contested") == true
			and state:GetAttribute("LeadingTeamId") == 0
			and state:GetAttribute("LeadAdvantage") == 0
	end)
	local contestedProgress = baseState("BRAVO"):GetAttribute("CaptureProgress") or 0
	task.wait(0.35)
	local afterContested = baseState("BRAVO"):GetAttribute("CaptureProgress") or 0
	if afterContested ~= contestedProgress then
		error("Capture progress changed while contested")
	end
	verifyBaseHud("BRAVO", {
		OwnerTeamId = 2,
		CaptureTeamId = baseState("BRAVO"):GetAttribute("CaptureTeamId"),
		Contested = true,
		LeadingTeamId = 0,
		LeadAdvantage = 0,
		CaptureMultiplier = 1,
		TextFragment = "争夺中",
	})

	local temporaryPlayer = playersByTeam[3]
	local originalTemporaryTeam = temporaryPlayer.Team
	local originalTemporaryFactionId = temporaryPlayer:GetAttribute("FactionId")
	temporaryPlayer.Team = playersByTeam[1].Team
	temporaryPlayer:SetAttribute("FactionId", 1)
	waitUntil("BRAVO 2v0 advantage", 4, function()
		local state = baseState("BRAVO")
		return state:GetAttribute("Contested") == false
			and state:GetAttribute("LeadingTeamId") == 1
			and state:GetAttribute("LeadAdvantage") == 2
			and state:GetAttribute("CaptureMultiplier") == Config.Capture.AdvantageMultipliers[2]
			and state:GetAttribute("CaptureTeamId") == 1
			and (state:GetAttribute("CaptureProgress") or 0) > contestedProgress
	end)
	testFolder:SetAttribute("PauseBaseCapture", true)
	task.wait(0.15)
	verifyBaseHud("BRAVO", {
		OwnerTeamId = 2,
		CaptureTeamId = 1,
		Contested = false,
		LeadingTeamId = 1,
		LeadAdvantage = 2,
		CaptureMultiplier = Config.Capture.AdvantageMultipliers[2],
		TextFragment = "+2",
	})
	moveToBase(2, "BRAVO", 0)
	testFolder:SetAttribute("PauseBaseCapture", false)
	waitUntil("BRAVO 2v1 advantage", 4, function()
		local state = baseState("BRAVO")
		return state:GetAttribute("Contested") == false
			and state:GetAttribute("LeadingTeamId") == 1
			and state:GetAttribute("LeadAdvantage") == 1
			and state:GetAttribute("CaptureMultiplier") == Config.Capture.AdvantageMultipliers[1]
			and state:GetAttribute("CaptureTeamId") == 1
			and (state:GetAttribute("CaptureProgress") or 0) >= 20
	end)
	testFolder:SetAttribute("PauseBaseCapture", true)
	task.wait(0.15)
	verifyBaseHud("BRAVO", {
		OwnerTeamId = 2,
		CaptureTeamId = 1,
		Contested = false,
		LeadingTeamId = 1,
		LeadAdvantage = 1,
		CaptureMultiplier = Config.Capture.AdvantageMultipliers[1],
		TextFragment = "+1",
	})
	testFolder:SetAttribute("PauseBaseCapture", false)
	waitUntil("BRAVO capture progress for decay", 3, function()
		return (baseState("BRAVO"):GetAttribute("CaptureProgress") or 0) >= 60
	end)
	testFolder:SetAttribute("PauseBaseCapture", true)
	task.wait(0.15)
	stagePlayer(3)
	temporaryPlayer.Team = originalTemporaryTeam
	temporaryPlayer:SetAttribute("FactionId", originalTemporaryFactionId)
	stagePlayer(1)
	stagePlayer(2)
	testFolder:SetAttribute("PauseBaseCapture", false)
	local decayProgress = waitUntil("BRAVO empty decay", 3, function()
		local state = baseState("BRAVO")
		local progress = state:GetAttribute("CaptureProgress") or 0
		return if state:GetAttribute("Contested") == false
			and state:GetAttribute("LeadingTeamId") == 0
			and state:GetAttribute("LeadAdvantage") == 0
			and state:GetAttribute("CaptureMultiplier") == 1
			and state:GetAttribute("CaptureTeamId") == 1
			and progress > 0
		then progress else nil
	end)
	testFolder:SetAttribute("PauseBaseCapture", true)
	task.wait(0.15)
	verifyBaseHud("BRAVO", {
		OwnerTeamId = 2,
		CaptureTeamId = 1,
		Contested = false,
		LeadingTeamId = 0,
		LeadAdvantage = 0,
		CaptureMultiplier = 1,
		TextFragment = "衰减",
	})
	testFolder:SetAttribute("PauseBaseCapture", false)
	waitUntil("BRAVO empty decay advances", 2, function()
		return (baseState("BRAVO"):GetAttribute("CaptureProgress") or 0) < decayProgress
	end)
	testFolder:SetAttribute("PauseBaseCapture", true)
	local bravoEconomyBefore = economySnapshotsByTeam()
	moveToBase(1, "BRAVO", 0)
	testFolder:SetAttribute("PauseBaseCapture", false)
	waitUntil("BRAVO captured by team 1", 6, function()
		return baseState("BRAVO"):GetAttribute("OwnerTeamId") == 1
	end)
	verifyApproachAccentOwner("BRAVO", 1)
	expectOnlyTeamReward(bravoEconomyBefore, 1, { "BASE_CAPTURE" }, "BRAVO capture")
	print("[TRI-FRONT][MULTI][STAGE_PASS] contested")

	testFolder:SetAttribute("Stage", "VICTORY")
	stageAll()
	local victoryAlphaEconomyBefore = economySnapshotsByTeam()
	moveToBase(1, "ALPHA", 0)
	waitUntil("ALPHA captured by team 1", 6, function()
		return baseState("ALPHA"):GetAttribute("OwnerTeamId") == 1
	end)
	expectOnlyTeamReward(victoryAlphaEconomyBefore, 1, { "BASE_CAPTURE" }, "victory ALPHA capture")
	stageAll()
	marksmanLoadout = Config.LoadoutById.MARKSMAN
	local nextRoundLoadoutCommand = sendCommand(shooter, "RequestLoadout", {
		LoadoutId = marksmanLoadout.Id,
		ExpectedPendingId = marksmanLoadout.Id,
	})
	local nextRoundLoadoutReport = waitForCommand(nextRoundLoadoutCommand, 5)
	if nextRoundLoadoutReport.Data.ActiveLoadoutId ~= supportLoadout.Id
		or nextRoundLoadoutReport.Data.PendingLoadoutId ~= marksmanLoadout.Id
	then
		error("Victory loadout selection did not remain queued")
	end
	verifyLoadoutHud(shooter, supportLoadout.Id, marksmanLoadout.Id, "Queued")
	local preResetCharacters = {}
	local expectedResetLoadouts = {}
	local shooterPreResetSerial = shooter:GetAttribute("LoadoutSpawnSerial")
	local loadoutCommitState = nil
	local loadoutCommitConnection = shooter:GetAttributeChangedSignal("ActiveLoadoutId"):Connect(function()
		if not loadoutCommitState and shooter:GetAttribute("ActiveLoadoutId") == marksmanLoadout.Id then
			loadoutCommitState = {
				Character = shooter.Character,
				RoundPhase = gameState:GetAttribute("RoundPhase"),
			}
		end
	end)
	for _, teamData in Config.Teams do
		local player = playersByTeam[teamData.Id]
		preResetCharacters[teamData.Id] = player.Character
		expectedResetLoadouts[teamData.Id] = player:GetAttribute("PendingLoadoutId")
	end
	local victoryEconomyBefore = economySnapshotsByTeam()
	do
		local destructionService = DestructionServiceModule.GetStudioTestInstance()
		local cover = destructionService and destructionService:GetFirstCover() or nil
		if not destructionService or not cover then error("Round reset destructible cover missing") end
		local hit, destroyed = destructionService:DamageCover(cover, Config.Destruction.MaxHealth, "ROUND_TEST")
		if hit ~= true or destroyed ~= true or cover.Destroyed ~= true then error("Round reset cover staging failed") end
		testFolder:SetAttribute("RoundResetCoverId", cover.Id)
	end
	testFolder:SetAttribute("HoldVictoryReset", true)
	moveToBase(1, "CHARLIE", 0)
	waitUntil("team 1 victory", 6, function()
		return gameState:GetAttribute("RoundPhase") == "Victory" and gameState:GetAttribute("WinnerTeamId") == 1
	end)
	do
		local victoryTarget = playersByTeam[2]
		local _, victoryTargetHumanoid, victoryTargetRoot = positionPlayer(
			victoryTarget,
			Vector3.new(0, 305, -24),
			Vector3.new(0, 305, 0),
			true
		)
		local victoryShooterCharacter, _, _ = positionPlayer(
			shooter,
			Vector3.new(0, 305, 0),
			victoryTargetRoot.Position,
			true
		)
		local victoryShooterHead = victoryShooterCharacter:FindFirstChild("Head")
		if not victoryShooterHead or not victoryShooterHead:IsA("BasePart") then
			error("Victory combat guard shooter head missing")
		end
		victoryTargetHumanoid.Health = victoryTargetHumanoid.MaxHealth
		local victoryHealthBefore = victoryTargetHumanoid.Health
		local victoryAmmo = tonumber(shooter:GetAttribute("Ammo")) or 0
		if victoryAmmo <= 0 then
			victoryAmmo = 1
			shooter:SetAttribute("Ammo", victoryAmmo)
		end
		local victoryFire = waitForCommand(sendCommand(shooter, "FireRifleBurst", {
			Direction = (victoryTargetRoot.Position - victoryShooterHead.Position).Unit,
			WeaponType = supportLoadout.Id,
			Shots = 1,
			ObserveSeconds = 0.3,
		}), 5).Data
		if shooter:GetAttribute("Ammo") ~= victoryAmmo
			or victoryTargetHumanoid.Health ~= victoryHealthBefore
			or victoryFire.ShotFXCount ~= 0
			or victoryFire.HitConfirmCount ~= 0
		then
			error("Victory phase accepted infantry combat")
		end
	end
	for _, baseData in Config.Bases do
		local state = baseState(baseData.Id)
		if state:GetAttribute("CaptureTeamId") ~= 0
			or (state:GetAttribute("CaptureProgress") or 0) ~= 0
			or state:GetAttribute("Contested") ~= false
			or state:GetAttribute("LeadingTeamId") ~= 0
			or state:GetAttribute("LeadAdvantage") ~= 0
			or state:GetAttribute("CaptureMultiplier") ~= 1
		then
			error(baseData.Id .. " capture state remained active during victory")
		end
		verifyBaseHud(baseData.Id, {
			OwnerTeamId = 1,
			CaptureTeamId = 0,
			CaptureProgress = 0,
			Contested = false,
			LeadingTeamId = 0,
			LeadAdvantage = 0,
			CaptureMultiplier = 1,
			TextFragment = Config.TeamById[1].Name,
		})
	end
	local victoryEconomyAfter = expectOnlyTeamReward(
		victoryEconomyBefore,
		1,
		{ "BASE_CAPTURE", "ROUND_WIN" },
		"final base victory"
	)
	task.wait(0.2)
	for _, teamData in Config.Teams do
		expectEconomyDelta(
			playersByTeam[teamData.Id],
			victoryEconomyAfter[teamData.Id],
			{},
			0,
			0,
			"victory duplicate guard"
		)
	end
	local debriefRawEntries = {}
	for _, target in Players:GetPlayers() do
		table.insert(debriefRawEntries, {
			UserId = target.UserId,
			UserName = target.Name,
			DisplayName = target.DisplayName,
			TeamId = target:GetAttribute("FactionId"),
			RoundScore = target:GetAttribute("RoundScore"),
			SessionScore = target:GetAttribute("SessionScore"),
			Credits = target:GetAttribute("Credits"),
			Kills = target:GetAttribute("Kills"),
			Deaths = target:GetAttribute("Deaths"),
		})
	end
	local expectedDebrief = Config.RoundDebrief.Build(1, 1, debriefRawEntries)
	if not expectedDebrief then error("Expected round debrief could not be built") end
	local debriefRevision = roundDebriefState:GetAttribute("Revision")
	if roundDebriefState:GetAttribute("Version") ~= Config.RoundDebrief.Version
		or roundDebriefState:GetAttribute("Active") ~= true
		or roundDebriefState:GetAttribute("RoundNumber") ~= 1
		or roundDebriefState:GetAttribute("WinnerTeamId") ~= 1
		or roundDebriefState:GetAttribute("PlayerCount") ~= expectedDebrief.PlayerCount
		or roundDebriefState:GetAttribute("TopCount") ~= expectedDebrief.TopCount
		or typeof(roundDebriefState:GetAttribute("VictoryEndsAt")) ~= "number"
		or (roundDebriefState:GetAttribute("VictoryEndsAt") or 0) <= 0
		or roundDebriefState:GetAttribute("ResolutionCode") ~= Config.RoundLimit.Codes.TOTAL_CONTROL
		or gameState:GetAttribute("RoundResolution") ~= Config.RoundLimit.Codes.TOTAL_CONTROL
		or gameState:GetAttribute("RoundEndsAt") ~= 0
		or typeof(debriefRevision) ~= "number"
		or debriefRevision <= 1
		or #roundDebriefState:GetChildren() ~= expectedDebrief.PlayerCount
	then
		error("Round debrief server snapshot mismatch")
	end
	for _, expectedEntry in expectedDebrief.Entries do
		local entryName = Config.RoundDebrief.EntryName(expectedEntry.UserId)
		local actualEntry = entryName and roundDebriefState:FindFirstChild(entryName)
		if not actualEntry
			or not actualEntry:IsA("Folder")
			or actualEntry:GetAttribute("UserId") ~= expectedEntry.UserId
			or actualEntry:GetAttribute("UserName") ~= expectedEntry.UserName
			or actualEntry:GetAttribute("DisplayName") ~= expectedEntry.DisplayName
			or actualEntry:GetAttribute("TeamId") ~= expectedEntry.TeamId
			or actualEntry:GetAttribute("RoundScore") ~= expectedEntry.RoundScore
			or actualEntry:GetAttribute("SessionScore") ~= expectedEntry.SessionScore
			or actualEntry:GetAttribute("Credits") ~= expectedEntry.Credits
			or actualEntry:GetAttribute("Kills") ~= expectedEntry.Kills
			or actualEntry:GetAttribute("Deaths") ~= expectedEntry.Deaths
			or actualEntry:GetAttribute("Rank") ~= expectedEntry.Rank
			or actualEntry:GetAttribute("Winner") ~= expectedEntry.Winner
			or actualEntry:GetAttribute("Top") ~= expectedEntry.Top
		then
			error("Round debrief entry mismatch for " .. tostring(expectedEntry.UserId))
		end
	end
	for _, teamData in Config.Teams do
		local target = playersByTeam[teamData.Id]
		local expectedEntry = Config.RoundDebrief.FindEntry(expectedDebrief, target.UserId)
		if not expectedEntry then error("Expected local debrief entry missing") end
		local expectedOutcome = if teamData.Id == 1 then "VICTORY" else "DEFEAT"
		local debriefHud = waitForCommand(sendCommand(target, "ReadRoundDebrief", {
			Active = true,
			RoundNumber = 1,
			WinnerTeamId = 1,
			PlayerCount = expectedDebrief.PlayerCount,
			OverlayVisible = true,
			HudOutcome = expectedOutcome,
			TextFits = true,
			InputContext = "MENU",
		}), 6).Data
		if debriefHud.Ready ~= true
			or debriefHud.Version ~= Config.RoundDebrief.Version
			or debriefHud.GameStateVersion ~= Config.RoundDebrief.Version
			or debriefHud.EntryCount ~= expectedDebrief.PlayerCount
			or debriefHud.TopCount ~= expectedDebrief.TopCount
			or debriefHud.LocalEntryPresent ~= true
			or debriefHud.LocalEntryRank ~= expectedEntry.Rank
			or debriefHud.LocalEntryRoundScore ~= expectedEntry.RoundScore
			or debriefHud.LocalEntryWinner ~= expectedEntry.Winner
			or debriefHud.HudVisible ~= true
			or debriefHud.HudVersion ~= Config.RoundDebrief.Version
			or debriefHud.HudRevision ~= debriefRevision
			or debriefHud.HudRoundNumber ~= 1
			or debriefHud.HudWinnerTeamId ~= 1
			or debriefHud.HudPlayerCount ~= expectedDebrief.PlayerCount
			or debriefHud.HudTopCount ~= expectedDebrief.TopCount
			or debriefHud.HudLocalRank ~= expectedEntry.Rank
			or debriefHud.HudLocalRoundScore ~= expectedEntry.RoundScore
			or debriefHud.VisibleRowCount ~= expectedDebrief.TopCount
			or debriefHud.FooterTextFits ~= true
			or debriefHud.ShopOpen ~= false
			or debriefHud.CrosshairVisible ~= false
			or debriefHud.GunReticleVisible ~= false
			or typeof(debriefHud.CountdownSeconds) ~= "number"
			or debriefHud.CountdownSeconds < 0
			or debriefHud.CountdownSeconds > Config.Round.VictoryDisplaySeconds
			or typeof(debriefHud.PanelWidth) ~= "number"
			or debriefHud.PanelWidth <= 0
			or typeof(debriefHud.PanelHeight) ~= "number"
			or debriefHud.PanelHeight <= 0
			or debriefHud.TitleText ~= (if expectedOutcome == "VICTORY" then "胜利" else "战败")
			or not string.find(debriefHud.OutcomeText, Config.TeamById[1].Name, 1, true)
			or not string.find(debriefHud.PersonalText, tostring(expectedEntry.RoundScore), 1, true)
		then
			error("Round debrief client HUD mismatch for " .. target.Name)
		end
		for rank = 1, expectedDebrief.TopCount do
			local row = debriefHud.Rows[rank]
			local expectedLeader = expectedDebrief.Entries[rank]
			if not row
				or row.Visible ~= true
				or row.Rank ~= expectedLeader.Rank
				or row.UserId ~= expectedLeader.UserId
				or row.TeamId ~= expectedLeader.TeamId
				or row.RoundScore ~= expectedLeader.RoundScore
				or row.TextFits ~= true
			then
				error("Round debrief leader row mismatch for rank " .. tostring(rank))
			end
		end
	end
	local blockedVictoryShop = waitForCommand(sendCommand(playersByTeam[2], "SetShopHudOpen", {
		Open = true,
		ExpectedOpen = false,
	}), 5).Data
	if blockedVictoryShop.Open ~= false or blockedVictoryShop.OverlayVisible ~= false then
		error("Victory phase allowed the shop to reopen")
	end
	local victoryMutationPlayer = shooter
	local victoryMutationItem = Config.Shop.Items.VEHICLE_JET_LICENSE
	local victoryMutationEconomy = economySnapshot(victoryMutationPlayer)
	local victoryMutationRevision = victoryMutationPlayer:GetAttribute("ShopRevision")
	local victoryMutationOwned = victoryMutationPlayer:GetAttribute("Owns_" .. victoryMutationItem.Id)
	local blockedVictoryMutation = waitForCommand(sendCommand(victoryMutationPlayer, "ShopRequest", {
		Request = { Action = "Purchase", ItemId = victoryMutationItem.Id },
	}), 5).Data
	if blockedVictoryMutation.Result.Success ~= false
		or blockedVictoryMutation.Result.Code ~= "ROUND_INACTIVE"
		or blockedVictoryMutation.Result.Credits ~= victoryMutationEconomy.Credits
		or victoryMutationPlayer:GetAttribute("ShopRevision") ~= victoryMutationRevision
		or victoryMutationPlayer:GetAttribute("Owns_" .. victoryMutationItem.Id) ~= victoryMutationOwned
	then
		error("Victory phase shop mutation was not server rejected atomically")
	end
	print("[TRI-FRONT][MULTI][STAGE_PASS] round_debrief")
	if shooter:GetAttribute("ActiveLoadoutId") ~= supportLoadout.Id then
		error("Queued loadout applied before the reset character")
	end
	testFolder:SetAttribute("HoldVictoryReset", false)
	print("[TRI-FRONT][MULTI][STAGE_PASS] victory")

	testFolder:SetAttribute("Stage", "RESET")
	waitUntil("round reset", 8, function()
		return gameState:GetAttribute("RoundPhase") == "Active"
			and (gameState:GetAttribute("RoundNumber") or 0) >= 2
	end)
	local resetRoundNumber = gameState:GetAttribute("RoundNumber")
	local resetDebriefRevision = roundDebriefState:GetAttribute("Revision")
	local resetRoundStartedAt = gameState:GetAttribute("RoundStartedAt")
	local resetRoundEndsAt = gameState:GetAttribute("RoundEndsAt")
	if roundDebriefState:GetAttribute("Active") ~= false
		or roundDebriefState:GetAttribute("RoundNumber") ~= resetRoundNumber
		or roundDebriefState:GetAttribute("WinnerTeamId") ~= 0
		or roundDebriefState:GetAttribute("PlayerCount") ~= 0
		or roundDebriefState:GetAttribute("TopCount") ~= 0
		or roundDebriefState:GetAttribute("VictoryEndsAt") ~= 0
		or roundDebriefState:GetAttribute("ResolutionCode") ~= "ACTIVE"
		or gameState:GetAttribute("RoundResolution") ~= "ACTIVE"
		or typeof(resetRoundStartedAt) ~= "number"
		or typeof(resetRoundEndsAt) ~= "number"
		or resetRoundEndsAt <= resetRoundStartedAt
		or math.abs((resetRoundEndsAt - resetRoundStartedAt) - Config.Round.MaximumSeconds) >= 0.01
		or typeof(resetDebriefRevision) ~= "number"
		or resetDebriefRevision <= debriefRevision
		or #roundDebriefState:GetChildren() ~= 0
	then
		error("Round debrief did not clear for reset")
	end
	for _, teamData in Config.Teams do
		local resetDebriefHud = waitForCommand(sendCommand(playersByTeam[teamData.Id], "ReadRoundDebrief", {
			Active = false,
			RoundNumber = resetRoundNumber,
			WinnerTeamId = 0,
			PlayerCount = 0,
			OverlayVisible = false,
			HudOutcome = "HIDDEN",
		}), 5).Data
		if resetDebriefHud.EntryCount ~= 0
			or resetDebriefHud.TopCount ~= 0
			or resetDebriefHud.LocalEntryPresent ~= false
			or resetDebriefHud.HudVisible ~= false
			or resetDebriefHud.HudRevision ~= resetDebriefRevision
			or resetDebriefHud.HudRoundNumber ~= resetRoundNumber
			or resetDebriefHud.HudWinnerTeamId ~= 0
			or resetDebriefHud.HudPlayerCount ~= 0
			or resetDebriefHud.HudTopCount ~= 0
			or resetDebriefHud.HudLocalRank ~= 0
			or resetDebriefHud.HudLocalRoundScore ~= 0
			or resetDebriefHud.CountdownSeconds ~= 0
			or resetDebriefHud.VisibleRowCount ~= 0
			or resetDebriefHud.ShopOpen ~= false
		then
			error("Round debrief reset HUD mismatch for team " .. tostring(teamData.Id))
		end
	end
	do
		local destructionService = DestructionServiceModule.GetStudioTestInstance()
		local coverId = testFolder:GetAttribute("RoundResetCoverId")
		local cover = destructionService and typeof(coverId) == "string" and destructionService.Covers[coverId] or nil
		if not cover
			or cover.Health ~= Config.Destruction.MaxHealth
			or cover.Destroyed ~= false
			or cover.Model:GetAttribute("LastDamageSource") ~= "RESET"
		then
			error("Round reset did not restore destructible cover")
		end
		for _, partRecord in cover.Parts do
			if not partRecord.Part.CanCollide or not partRecord.Part.CanQuery then error("Round reset cover collision was not restored") end
		end
		local resetCover = waitForCommand(sendCommand(shooter, "ReadDestructionState", { Id = cover.Id }), 5).Data
		if resetCover.Health ~= Config.Destruction.MaxHealth
			or resetCover.Destroyed ~= false
			or resetCover.Collidable ~= 7
			or resetCover.Queryable ~= 7
		then
			error("Round reset cover client replication mismatch")
		end
	end
	for _, teamData in Config.Teams do
		local player = playersByTeam[teamData.Id]
		local expectedLoadout = Config.LoadoutById[expectedResetLoadouts[teamData.Id]]
		local expectedPlayerProfile = Config.Shop.ResolvePlayerProfile(
			expectedLoadout.Player,
			player:GetAttribute("EquippedArmorId")
		)
		waitUntil("fresh reset character for " .. player.Name, 12, function()
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			return character ~= nil
				and character ~= preResetCharacters[teamData.Id]
				and humanoid ~= nil
				and humanoid.Health > 0
				and root ~= nil
				and root:IsA("BasePart")
				and player:GetAttribute("ActiveLoadoutId") == expectedLoadout.Id
				and player:GetAttribute("PendingLoadoutId") == expectedLoadout.Id
				and player:GetAttribute("ActiveArmorId") == expectedPlayerProfile.ArmorId
				and character:GetAttribute("ArmorId") == expectedPlayerProfile.ArmorId
				and humanoid.MaxHealth == expectedPlayerProfile.MaxHealth
				and math.abs(humanoid.WalkSpeed - expectedPlayerProfile.WalkSpeed) <= 0.01
				and player:GetAttribute("Ammo") == expectedLoadout.Weapon.MagazineSize
				and player:GetAttribute("ReserveAmmo") == expectedLoadout.Weapon.StartingReserveAmmo
		end)
	end
	for _, teamData in Config.Teams do
		local player = playersByTeam[teamData.Id]
		if player:GetAttribute("ShopRoundNumber") ~= resetRoundNumber
			or player:GetAttribute("Owns_VEHICLE_TANK_LICENSE") ~= false
			or player:GetAttribute("Owns_VEHICLE_JET_LICENSE") ~= false
			or player:GetAttribute("VehicleDeploymentsUsed_Tank") ~= 0
			or player:GetAttribute("VehicleDeploymentsRemaining_Tank") ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
			or player:GetAttribute("VehicleDeploymentsUsed_Jet") ~= 0
			or player:GetAttribute("VehicleDeploymentsRemaining_Jet") ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
			or player:GetAttribute("VehicleDeploymentRevision") ~= 0
		then
			error("Round vehicle requisition ownership did not reset for " .. player.Name)
		end
		local resetEconomy = expectRoundResetPreserved(player, victoryEconomyAfter[teamData.Id], "round reset")
		waitUntil("reset salary pause for " .. player.Name, 2, function()
			return player:GetAttribute("SalaryStatus") == "ROUND_PAUSED"
				and player:GetAttribute("ReserveStipendStatus") == "ROUND_PAUSED"
				and player:GetAttribute("ReserveStipendRoundCount") == 0
		end)
		verifyEconomyHud(player, {
			RoundScore = resetEconomy.RoundScore,
			SessionScore = resetEconomy.SessionScore,
			Credits = resetEconomy.Credits,
			Kills = resetEconomy.Kills,
			Deaths = resetEconomy.Deaths,
			SalaryStatus = "ROUND_PAUSED",
			ReserveStipendStatus = "ROUND_PAUSED",
			ReserveStipendRoundCount = 0,
		})
	end
	loadoutCommitConnection:Disconnect()
	if not loadoutCommitState
		or loadoutCommitState.Character == preResetCharacters[1]
		or loadoutCommitState.Character ~= shooter.Character
		or (loadoutCommitState.RoundPhase ~= "Resetting" and loadoutCommitState.RoundPhase ~= "Active")
	then
		error("Pending loadout did not commit on the new reset character")
	end
	if shooter:GetAttribute("LoadoutSpawnSerial") ~= shooterPreResetSerial + 1 then
		error("Loadout spawn serial did not advance exactly once on reset")
	end
	verifyLoadoutHud(shooter, marksmanLoadout.Id, marksmanLoadout.Id, "Current")
	verifyViewmodel(shooter, marksmanLoadout)
	testInfantryWeaponProfile(shooter, playersByTeam[2], marksmanLoadout, "marksman_weapon")
	for _, baseData in Config.Bases do
		local state = baseState(baseData.Id)
		if state:GetAttribute("OwnerTeamId") ~= baseData.InitialTeamId then
			error(baseData.Id .. " owner did not reset")
		end
		if state:GetAttribute("CaptureTeamId") ~= 0
			or (state:GetAttribute("CaptureProgress") or 0) ~= 0
			or state:GetAttribute("Contested") ~= false
			or state:GetAttribute("LeadingTeamId") ~= 0
			or state:GetAttribute("LeadAdvantage") ~= 0
			or state:GetAttribute("CaptureMultiplier") ~= 1
			or typeof(state:GetAttribute("CaptureRevision")) ~= "number"
		then
			error(baseData.Id .. " capture advantage state did not reset")
		end
		verifyBaseHud(baseData.Id, {
			OwnerTeamId = baseData.InitialTeamId,
			CaptureTeamId = 0,
			CaptureProgress = 0,
			Contested = false,
			LeadingTeamId = 0,
			LeadAdvantage = 0,
			CaptureMultiplier = 1,
			TextFragment = Config.TeamById[baseData.InitialTeamId].Name,
		})
		verifyApproachAccentOwner(baseData.Id, baseData.InitialTeamId)
	end
	testFolder:SetAttribute("ApproachAccentOwnershipReady", true)
	if centralState:GetAttribute("OwnerTeamId") ~= Config.CentralObjective.InitialOwnerTeamId
		or centralState:GetAttribute("CaptureTeamId") ~= 0
		or (centralState:GetAttribute("CaptureProgress") or 0) ~= 0
		or centralState:GetAttribute("Contested") ~= false
		or centralState:GetAttribute("Active") ~= false
	then
		error("Central objective did not reset to neutral")
	end
	verifyObjectiveHud(Config.CentralObjective.InitialOwnerTeamId, 0, false, false)
	local resetPlayer = playersByTeam[1]
	local _, resetHumanoid = positionPlayer(
		resetPlayer,
		Config.CentralObjective.Position + Vector3.new(92, 4, 0),
		Config.CentralObjective.Position + Vector3.new(92, 4, -10),
		true
	)
	resetHumanoid.Health = math.max(1, resetHumanoid.MaxHealth - 30)
	local resetHealth = resetHumanoid.Health
	resetPlayer:SetAttribute("LastDamageAt", 0)
	resetPlayer:SetAttribute("ReserveAmmo", 0)
	task.wait(0.6)
	if resetHumanoid.Health - resetHealth >= Config.CentralObjective.HealthPerTick * 0.5
		or resetPlayer:GetAttribute("ReserveAmmo") ~= 0
	then
		error("Neutral central objective supplied a player after reset")
	end
	print("[TRI-FRONT][MULTI][STAGE_PASS] reset")
	end

	runCaptureAndRoundResetStages()

	local function runShopAndTacticalStages()
	testFolder:SetAttribute("Stage", "SHOP_ARMOR")
	local shopPlayer = shooter
	local reinforcedArmor = Config.Shop.Items.ARMOR_REINFORCED
	local standardArmor = Config.Shop.Items.ARMOR_STANDARD
	local tankLicense = Config.Shop.Items.VEHICLE_TANK_LICENSE
	local shopRevisionBefore = shopPlayer:GetAttribute("ShopRevision")
	local ownedItemCountBefore = shopPlayer:GetAttribute("OwnedItemCount")
	if typeof(shopRevisionBefore) ~= "number" or typeof(ownedItemCountBefore) ~= "number" then
		error("Shop state missing before armor stage")
	end
	local shopEconomyBefore = economySnapshot(shopPlayer)
	local requiredShopCredits = tankLicense.Cost
		+ reinforcedArmor.Cost
		+ Config.Shop.Items.TACTICAL_FRAG.Cost
		+ Config.Shop.Items.TACTICAL_SMOKE.Cost
		+ Config.Shop.Items.TACTICAL_FIELD_SUPPLY.Cost
	if shopEconomyBefore.Credits < requiredShopCredits then
		local economyService = EconomyServiceModule.GetStudioTestInstance()
		if not economyService or not economyService:ApplyPersistedCredits(shopPlayer, requiredShopCredits, false) then
			error("Shop round-two test funding failed")
		end
		shopEconomyBefore = economySnapshot(shopPlayer)
	end
	if shopEconomyBefore.Credits < reinforcedArmor.Cost then
		error(string.format("Shop test player has %d Credits but needs %d", shopEconomyBefore.Credits, reinforcedArmor.Cost))
	end
	local function invokeShop(request)
		local command = sendCommand(shopPlayer, "ShopRequest", { Request = request })
		return waitForCommand(command, 5).Data
	end
	local function readShopHud(expected)
		local command = sendCommand(shopPlayer, "ReadShopHud", expected)
		return waitForCommand(command, 5).Data
	end

	local openShopCommand = sendCommand(shopPlayer, "SetShopHudOpen", { Open = true })
	local openShopHud = waitForCommand(openShopCommand, 5).Data
	local initialShopHud = readShopHud({
		Open = true,
		EquippedArmorId = standardArmor.Id,
		ActiveArmorId = standardArmor.Id,
		ReinforcedOwned = false,
		ReinforcedAction = "Purchase",
		CrosshairVisible = false,
		RequireWithinViewport = true,
		RequireTextFits = true,
	})
	if openShopHud.Open ~= true
		or initialShopHud.Open ~= true
		or initialShopHud.CardCount ~= #Config.Shop.ItemOrder
		or initialShopHud.ExpectedCardCount ~= #Config.Shop.ItemOrder
		or initialShopHud.CardsReady ~= true
		or initialShopHud.Items.ARMOR_STANDARD.Owned ~= true
		or initialShopHud.Items.ARMOR_STANDARD.Equipped ~= true
		or initialShopHud.Items.ARMOR_REINFORCED.Cost ~= reinforcedArmor.Cost
		or initialShopHud.Items[tankLicense.Id].Owned ~= false
		or initialShopHud.Items[tankLicense.Id].AccessUnlocked ~= false
		or initialShopHud.Items[tankLicense.Id].Action ~= "Purchase"
		or initialShopHud.Items[tankLicense.Id].DeploymentLimit ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
		or initialShopHud.Items[tankLicense.Id].DeploymentsUsed ~= 0
		or initialShopHud.Items[tankLicense.Id].DeploymentsRemaining ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
		or initialShopHud.Items[tankLicense.Id].DeploymentAvailable ~= false
	then
		error("Initial player-facing shop HUD contract mismatch")
	end
	local roundTwoTankPurchase = invokeShop({ Action = "Purchase", ItemId = tankLicense.Id })
	if roundTwoTankPurchase.Result.Success ~= true
		or roundTwoTankPurchase.Result.Code ~= "PURCHASED"
		or roundTwoTankPurchase.Result.Credits ~= shopEconomyBefore.Credits - tankLicense.Cost
		or roundTwoTankPurchase.OwnsItem ~= true
		or roundTwoTankPurchase.TankDeploymentsUsed ~= 0
		or roundTwoTankPurchase.TankDeploymentsRemaining ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
	then
		error("Round-two vehicle requisition could not be purchased again")
	end
	shopEconomyBefore = expectEconomySpend(shopPlayer, shopEconomyBefore, tankLicense.Cost, "round-two tank requisition")
	local roundTwoTankHud = readShopHud({
		Open = true,
		EquippedArmorId = standardArmor.Id,
		ActiveArmorId = standardArmor.Id,
		CrosshairVisible = false,
		RequireWithinViewport = true,
		RequireTextFits = true,
	})
	if roundTwoTankHud.Items[tankLicense.Id].Owned ~= true
		or roundTwoTankHud.Items[tankLicense.Id].AccessUnlocked ~= true
		or roundTwoTankHud.Items[tankLicense.Id].Action ~= "NONE"
		or roundTwoTankHud.Items[tankLicense.Id].StatusText ~= "DEPLOY 2/2"
		or roundTwoTankHud.Items[tankLicense.Id].DeploymentsUsed ~= 0
		or roundTwoTankHud.Items[tankLicense.Id].DeploymentsRemaining ~= Config.Shop.VehicleLicenseMaxDeploymentsPerRound
		or roundTwoTankHud.Items[tankLicense.Id].DeploymentAvailable ~= true
	then
		error("Round-two vehicle requisition did not update the shop HUD")
	end
	shopRevisionBefore = shopPlayer:GetAttribute("ShopRevision")
	ownedItemCountBefore = shopPlayer:GetAttribute("OwnedItemCount")
	task.wait(0.15)

	local unownedEquip = invokeShop({ Action = "Equip", ItemId = reinforcedArmor.Id })
	if unownedEquip.Result.Success ~= false
		or unownedEquip.Result.Code ~= "NOT_OWNED"
		or unownedEquip.Credits ~= shopEconomyBefore.Credits
		or unownedEquip.EquippedArmorId ~= standardArmor.Id
	then
		error("Unowned reinforced armor equip was not rejected")
	end
	task.wait(0.15)
	local unknownPurchase = invokeShop({ Action = "Purchase", ItemId = "ARMOR_UNKNOWN", Cost = 0 })
	if unknownPurchase.Result.Success ~= false
		or unknownPurchase.Result.Code ~= "UNKNOWN_ITEM"
		or unknownPurchase.Credits ~= shopEconomyBefore.Credits
	then
		error("Unknown shop item purchase changed state")
	end
	task.wait(0.15)

	local purchased = invokeShop({
		Action = "Purchase",
		ItemId = reinforcedArmor.Id,
		Cost = 1,
		Credits = 999999,
	})
	if purchased.Result.Success ~= true
		or purchased.Result.Code ~= "PURCHASED"
		or purchased.Result.Credits ~= shopEconomyBefore.Credits - reinforcedArmor.Cost
		or purchased.Credits ~= purchased.Result.Credits
		or purchased.OwnsItem ~= true
		or purchased.OwnedItemCount ~= ownedItemCountBefore + 1
		or purchased.EquippedArmorId ~= standardArmor.Id
		or purchased.ActiveArmorId ~= standardArmor.Id
	then
		error("Reinforced armor purchase contract mismatch")
	end
	local shopEconomyAfter = expectEconomySpend(shopPlayer, shopEconomyBefore, reinforcedArmor.Cost, "reinforced armor")
	local purchasedShopHud = readShopHud({
		Open = true,
		EquippedArmorId = standardArmor.Id,
		ActiveArmorId = standardArmor.Id,
		ReinforcedOwned = true,
		ReinforcedAction = "Equip",
		CrosshairVisible = false,
		RequireWithinViewport = true,
		RequireTextFits = true,
	})
	if purchasedShopHud.Credits ~= shopEconomyAfter.Credits
		or purchasedShopHud.Items.ARMOR_REINFORCED.ActionEnabled ~= true
		or purchasedShopHud.Items.ARMOR_REINFORCED.StatusText ~= "已拥有"
	then
		error("Purchased armor did not update the shop HUD")
	end
	verifyEconomyHud(shopPlayer, {
		RoundScore = shopEconomyAfter.RoundScore,
		SessionScore = shopEconomyAfter.SessionScore,
		Credits = shopEconomyAfter.Credits,
		Kills = shopEconomyAfter.Kills,
		Deaths = shopEconomyAfter.Deaths,
		SalaryStatus = "ROUND_PAUSED",
	})
	task.wait(0.15)

	local duplicatePurchase = invokeShop({ Action = "Purchase", ItemId = reinforcedArmor.Id })
	if duplicatePurchase.Result.Success ~= true
		or duplicatePurchase.Result.Code ~= "ALREADY_OWNED"
		or duplicatePurchase.Credits ~= shopEconomyAfter.Credits
		or duplicatePurchase.ShopRevision ~= purchased.ShopRevision
	then
		error("Duplicate armor purchase was not idempotent")
	end
	task.wait(0.15)
	local characterBeforeArmor = shopPlayer.Character
	local humanoidBeforeArmor = characterBeforeArmor and characterBeforeArmor:FindFirstChildOfClass("Humanoid")
	local spawnSerialBeforeArmor = shopPlayer:GetAttribute("LoadoutSpawnSerial")
	local equipUiCommand = sendCommand(shopPlayer, "ActivateShopUiItem", {
		ItemId = reinforcedArmor.Id,
		ExpectedShopRevision = shopRevisionBefore + 2,
		ExpectedCode = "EQUIPPED",
	})
	local equippedHud = waitForCommand(equipUiCommand, 7).Data
	if equippedHud.EquippedArmorId ~= reinforcedArmor.Id
		or equippedHud.ActiveArmorId ~= standardArmor.Id
		or equippedHud.Items.ARMOR_REINFORCED.Equipped ~= true
		or equippedHud.Items.ARMOR_REINFORCED.Action ~= "NONE"
		or equippedHud.Items.ARMOR_REINFORCED.StatusText ~= "下次出生"
		or not humanoidBeforeArmor
		or humanoidBeforeArmor.MaxHealth ~= marksmanLoadout.Player.MaxHealth
	then
		error("Reinforced armor equip did not remain queued for respawn")
	end
	local closeShopCommand = sendCommand(shopPlayer, "SetShopHudOpen", { Open = false })
	local closedShopHud = waitForCommand(closeShopCommand, 5).Data
	if closedShopHud.Open ~= false or closedShopHud.OverlayVisible ~= false or closedShopHud.CrosshairVisible ~= true then
		error("Closing the shop did not restore the combat HUD")
	end

	local resolvedArmorProfile = Config.Shop.ResolvePlayerProfile(marksmanLoadout.Player, reinforcedArmor.Id)
	shopPlayer:LoadCharacterAsync()
	waitUntil("reinforced armor respawn", 12, function()
		local character = shopPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return character ~= nil
			and character ~= characterBeforeArmor
			and humanoid ~= nil
			and humanoid.Health == resolvedArmorProfile.MaxHealth
			and humanoid.MaxHealth == resolvedArmorProfile.MaxHealth
			and math.abs(humanoid.WalkSpeed - resolvedArmorProfile.WalkSpeed) <= 0.01
			and root ~= nil
			and root:IsA("BasePart")
			and shopPlayer:GetAttribute("ActiveArmorId") == reinforcedArmor.Id
			and character:GetAttribute("ArmorId") == reinforcedArmor.Id
			and shopPlayer:GetAttribute("EquippedArmorId") == reinforcedArmor.Id
			and shopPlayer:GetAttribute("ShopRevision") == shopRevisionBefore + 2
			and shopPlayer:GetAttribute("LoadoutSpawnSerial") == spawnSerialBeforeArmor + 1
			and shopPlayer:GetAttribute("ActiveLoadoutId") == marksmanLoadout.Id
			and shopPlayer:GetAttribute("Ammo") == marksmanLoadout.Weapon.MagazineSize
	end)
	local finalShopState = invokeShop({ Action = "GetState" })
	if finalShopState.Result.Success ~= true
		or finalShopState.Result.Code ~= "STATE"
		or finalShopState.Result.Credits ~= shopEconomyAfter.Credits
		or finalShopState.Result.Equipped.Armor ~= reinforcedArmor.Id
		or finalShopState.ActiveArmorId ~= reinforcedArmor.Id
		or finalShopState.CharacterArmorId ~= reinforcedArmor.Id
		or finalShopState.MaxHealth ~= resolvedArmorProfile.MaxHealth
		or math.abs(finalShopState.WalkSpeed - resolvedArmorProfile.WalkSpeed) > 0.01
	then
		error("Reinforced armor active profile mismatch")
	end
	local reopenShopCommand = sendCommand(shopPlayer, "SetShopHudOpen", { Open = true })
	waitForCommand(reopenShopCommand, 5)
	local activeArmorHud = readShopHud({
		Open = true,
		EquippedArmorId = reinforcedArmor.Id,
		ActiveArmorId = reinforcedArmor.Id,
		ReinforcedOwned = true,
		CrosshairVisible = false,
		RequireWithinViewport = true,
		RequireTextFits = true,
	})
	if activeArmorHud.Items.ARMOR_REINFORCED.StatusText ~= "当前生效"
		or activeArmorHud.Items.ARMOR_REINFORCED.ActionEnabled ~= false
	then
		error("Active armor state did not render in the shop HUD")
	end
	local finalCloseCommand = sendCommand(shopPlayer, "SetShopHudOpen", { Open = false })
	waitForCommand(finalCloseCommand, 5)

	local function runTacticalStage()
	testFolder:SetAttribute("Stage", "TACTICAL")
	local fragItem = Config.Shop.Items.TACTICAL_FRAG
	local smokeItem = Config.Shop.Items.TACTICAL_SMOKE
	local supplyItem = Config.Shop.Items.TACTICAL_FIELD_SUPPLY
	local tacticalCreditsBefore = economySnapshot(shopPlayer)
	if tacticalCreditsBefore.Credits < fragItem.Cost + smokeItem.Cost + supplyItem.Cost then
		error("Shop test player lacks Credits for tactical items")
	end
	local rejectedThrowCommand = sendCommand(shopPlayer, "ThrowTactical", {
		Direction = Vector3.new(1, 0, 0),
		TestPosition = Vector3.new(0, 310, 0),
		ExpectAccepted = false,
	})
	local rejectedThrow = waitForCommand(rejectedThrowCommand, 5).Data
	if rejectedThrow.ThrowSerial ~= 0 or rejectedThrow.Charges ~= 0 or rejectedThrow.ActiveTacticalId ~= "" then
		error("Player threw a tactical item without an active equipped item")
	end

	task.wait(0.15)
	local fragPurchase = invokeShop({ Action = "Purchase", ItemId = fragItem.Id })
	if fragPurchase.Result.Success ~= true
		or fragPurchase.Result.Code ~= "PURCHASED"
		or fragPurchase.Result.Credits ~= tacticalCreditsBefore.Credits - fragItem.Cost
	then
		error("Fragmentation grenade purchase failed")
	end
	local tacticalEconomyAfterFrag = expectEconomySpend(shopPlayer, tacticalCreditsBefore, fragItem.Cost, "frag purchase")
	local openTacticalShop = sendCommand(shopPlayer, "SetShopHudOpen", { Open = true })
	waitForCommand(openTacticalShop, 5)
	local fragShopHud = readShopHud({ Open = true, CrosshairVisible = false, RequireWithinViewport = true, RequireTextFits = true })
	if fragShopHud.CardCount ~= #Config.Shop.ItemOrder
		or fragShopHud.Items.TACTICAL_FRAG.Owned ~= true
		or fragShopHud.Items.TACTICAL_FRAG.Action ~= "Equip"
		or fragShopHud.Items.TACTICAL_SMOKE.Owned ~= false
		or fragShopHud.Items.TACTICAL_FIELD_SUPPLY.Owned ~= false
	then
		error("Tactical catalogue did not render after frag purchase")
	end
	local equipFragCommand = sendCommand(shopPlayer, "ActivateShopUiItem", {
		ItemId = fragItem.Id,
		ExpectedShopRevision = shopRevisionBefore + 4,
		ExpectedCode = "EQUIPPED",
	})
	local equippedFragHud = waitForCommand(equipFragCommand, 7).Data
	if equippedFragHud.Items.TACTICAL_FRAG.Equipped ~= true
		or equippedFragHud.Items.TACTICAL_FRAG.StatusText ~= "下次出生"
	then
		error("Fragmentation grenade UI equip failed")
	end
	local closeTacticalShop = sendCommand(shopPlayer, "SetShopHudOpen", { Open = false })
	waitForCommand(closeTacticalShop, 5)

	local characterBeforeFrag = shopPlayer.Character
	local fragSpawnSerial = shopPlayer:GetAttribute("LoadoutSpawnSerial")
	shopPlayer:LoadCharacterAsync()
	waitUntil("frag tactical respawn", 12, function()
		local character = shopPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return character ~= nil
			and character ~= characterBeforeFrag
			and humanoid ~= nil
			and humanoid.Health > 0
			and shopPlayer:GetAttribute("LoadoutSpawnSerial") == fragSpawnSerial + 1
			and shopPlayer:GetAttribute("ActiveTacticalId") == fragItem.Id
			and shopPlayer:GetAttribute("TacticalCharges") == fragItem.Effects.MaxCharges
			and shopPlayer:GetAttribute("TacticalMaxCharges") == fragItem.Effects.MaxCharges
	end)

	local fragTarget = playersByTeam[2]
	local fragBystander = playersByTeam[3]
	local _, fragShooterHumanoid, fragShooterRoot = positionPlayer(
		shopPlayer,
		Vector3.new(-36, 306, 20),
		Vector3.new(0, 306, 20),
		true
	)
	local _, fragTargetHumanoid, fragTargetRoot = positionPlayer(
		fragTarget,
		Vector3.new(0, 306, 20),
		Vector3.new(-10, 306, 20),
		true
	)
	positionPlayer(fragBystander, Vector3.new(80, 306, 20), Vector3.new(70, 306, 20), true)
	do
		local serialBeforeDownedThrow = shopPlayer:GetAttribute("TacticalThrowSerial") or 0
		local chargesBeforeDownedThrow = shopPlayer:GetAttribute("TacticalCharges") or 0
		shopPlayer:SetAttribute("Downed", true)
		local downedThrow = waitForCommand(sendCommand(shopPlayer, "ThrowTactical", {
			Direction = Vector3.new(1, 0, 0),
			TestPosition = fragTargetRoot.Position,
			ExpectAccepted = false,
		}), 5).Data
		shopPlayer:SetAttribute("Downed", false)
		if downedThrow.ThrowSerial ~= serialBeforeDownedThrow
			or downedThrow.Charges ~= chargesBeforeDownedThrow
		then
			error("Downed player consumed or threw a tactical item")
		end
	end
	do
		local fragShooterHead = shopPlayer.Character and shopPlayer.Character:FindFirstChild("Head")
		if not fragShooterHead or not fragShooterHead:IsA("BasePart") then
			error("Throwable shape guard shooter head missing")
		end
		local blockedDirection = (fragTargetRoot.Position - fragShooterHead.Position).Unit
		local launchBlocker = Instance.new("Part")
		launchBlocker.Name = "ThrowableLaunchBlocker"
		launchBlocker.Size = Vector3.new(6, 6, 0.18)
		launchBlocker.CFrame = CFrame.lookAt(
			fragShooterHead.Position + blockedDirection * 0.75,
			fragShooterHead.Position + blockedDirection * 2
		)
		launchBlocker.Anchored = true
		launchBlocker.CanCollide = false
		launchBlocker.CanTouch = false
		launchBlocker.CanQuery = true
		launchBlocker.Transparency = 1
		launchBlocker.Parent = platform
		local serialBeforeBlockedThrow = shopPlayer:GetAttribute("TacticalThrowSerial") or 0
		local chargesBeforeBlockedThrow = shopPlayer:GetAttribute("TacticalCharges") or 0
		local blockedThrow = waitForCommand(sendCommand(shopPlayer, "ThrowTactical", {
			Direction = blockedDirection,
			TestPosition = fragTargetRoot.Position,
			ExpectAccepted = false,
		}), 5).Data
		launchBlocker:Destroy()
		if blockedThrow.ThrowSerial ~= serialBeforeBlockedThrow
			or blockedThrow.Charges ~= chargesBeforeBlockedThrow
		then
			error("Blocked throwable launch consumed or created a tactical item")
		end
	end
	fragTargetHumanoid.Health = fragTargetHumanoid.MaxHealth
	local fragHealthBefore = fragTargetHumanoid.Health
	local shooterHealthBeforeFrag = fragShooterHumanoid.Health
	local fragPosition = fragTargetRoot.Position + Vector3.new(0, 0, 4)
	local fragDestructionService = DestructionServiceModule.GetStudioTestInstance()
	local fragCover = fragDestructionService and fragDestructionService:GetFirstCover() or nil
	if not fragDestructionService or not fragCover then error("Frag destructible cover missing") end
	local fragCoverOriginalCFrame = fragCover.Core.CFrame
	if not fragDestructionService:SetStudioTestCoverCFrame(fragCover.Id, CFrame.new(fragPosition + Vector3.new(14, 0, 0))) then
		error("Frag destructible cover staging failed")
	end
	local expectedFragDamage = ThrowableMath.damageAtDistance(
		fragItem.Effects.MaxDamage,
		fragItem.Effects.MinDamage,
		fragItem.Effects.BlastRadius,
		4,
		1
	)
	local expectedFragCoverDamage = Config.Destruction.DamageAtDistance(
		fragItem.Effects.MaxDamage * Config.Destruction.FragDamageMultiplier,
		fragItem.Effects.BlastRadius,
		14
	)
	local fragThrowCommand = sendCommand(shopPlayer, "ThrowTactical", {
		Direction = (fragPosition - fragShooterRoot.Position).Unit,
		TestPosition = fragPosition,
		ExpectedEffect = "FRAG",
	})
	local fragThrow = waitForCommand(fragThrowCommand, 6).Data
	if fragThrow.ActiveTacticalId ~= fragItem.Id
		or fragThrow.Charges ~= 0
		or fragThrow.DamageCount ~= 1
		or math.abs((fragHealthBefore - fragTargetHumanoid.Health) - expectedFragDamage) > 0.05
		or fragShooterHumanoid.Health ~= shooterHealthBeforeFrag
		or fragThrow.CoverDamageCount ~= 1
		or fragThrow.CoverDestroyedCount ~= 0
		or math.abs(fragCover.Health - (Config.Destruction.MaxHealth - expectedFragCoverDamage)) > 0.05
		or fragCover.Model:GetAttribute("LastDamageSource") ~= "FRAG"
	then
		error("Fragmentation grenade damage/friendly safety mismatch")
	end
	if not fragDestructionService:SetStudioTestCoverCFrame(fragCover.Id, fragCoverOriginalCFrame) then
		error("Frag destructible cover restore failed")
	end

	local characterBeforeBlockedFrag = shopPlayer.Character
	local blockedFragSpawnSerial = shopPlayer:GetAttribute("LoadoutSpawnSerial")
	shopPlayer:LoadCharacterAsync()
	waitUntil("blocked frag refill", 12, function()
		return shopPlayer.Character ~= characterBeforeBlockedFrag
			and shopPlayer:GetAttribute("LoadoutSpawnSerial") == blockedFragSpawnSerial + 1
			and shopPlayer:GetAttribute("ActiveTacticalId") == fragItem.Id
			and shopPlayer:GetAttribute("TacticalCharges") == fragItem.Effects.MaxCharges
	end)
	local _, _, blockedShooterRoot = positionPlayer(shopPlayer, Vector3.new(-36, 306, -30), Vector3.new(0, 306, -30), true)
	local _, blockedHumanoid, blockedRoot = positionPlayer(fragTarget, Vector3.new(0, 306, -30), Vector3.new(-10, 306, -30), true)
	blockedHumanoid.Health = blockedHumanoid.MaxHealth
	local blockedHealthBefore = blockedHumanoid.Health
	local blockedOrigin = blockedRoot.Position + Vector3.new(0, 0, 4)
	local fragOccluders = createBlastSampleOccluders(platform, "FragOccluder", blockedOrigin, blockedRoot.Position, 1.6, { -1, 0, 1 })
	local blockedFragCommand = sendCommand(shopPlayer, "ThrowTactical", {
		Direction = (blockedOrigin - blockedShooterRoot.Position).Unit,
		TestPosition = blockedOrigin,
		ExpectedEffect = "FRAG",
	})
	local blockedFrag = waitForCommand(blockedFragCommand, 6).Data
	destroyInstances(fragOccluders)
	if blockedFrag.Charges ~= 0
		or blockedFrag.DamageCount ~= 0
		or blockedHumanoid.Health ~= blockedHealthBefore
	then
		error("Fragmentation grenade ignored complete line-of-sight cover")
	end
	print("[TRI-FRONT][MULTI][STAGE_PASS] frag")

	task.wait(0.15)
	local smokePurchaseBefore = economySnapshot(shopPlayer)
	local smokePurchase = invokeShop({ Action = "Purchase", ItemId = smokeItem.Id })
	if smokePurchase.Result.Success ~= true
		or smokePurchase.Result.Code ~= "PURCHASED"
		or smokePurchase.Result.Credits ~= smokePurchaseBefore.Credits - smokeItem.Cost
	then
		error("Smoke grenade purchase failed")
	end
	local tacticalEconomyAfterSmoke = expectEconomySpend(shopPlayer, smokePurchaseBefore, smokeItem.Cost, "smoke purchase")
	if tacticalEconomyAfterSmoke.Credits ~= tacticalEconomyAfterFrag.Credits - smokeItem.Cost then
		error("Tactical purchase totals mismatch")
	end
	task.wait(0.15)
	local openSmokeShop = sendCommand(shopPlayer, "SetShopHudOpen", { Open = true })
	waitForCommand(openSmokeShop, 5)
	local equipSmokeCommand = sendCommand(shopPlayer, "ActivateShopUiItem", {
		ItemId = smokeItem.Id,
		ExpectedShopRevision = shopRevisionBefore + 6,
		ExpectedCode = "EQUIPPED",
	})
	local equippedSmokeHud = waitForCommand(equipSmokeCommand, 7).Data
	if equippedSmokeHud.Items.TACTICAL_SMOKE.Equipped ~= true
		or equippedSmokeHud.Items.TACTICAL_SMOKE.StatusText ~= "下次出生"
	then
		error("Smoke grenade UI equip failed")
	end
	local closeSmokeShop = sendCommand(shopPlayer, "SetShopHudOpen", { Open = false })
	waitForCommand(closeSmokeShop, 5)

	local characterBeforeSmoke = shopPlayer.Character
	local smokeSpawnSerial = shopPlayer:GetAttribute("LoadoutSpawnSerial")
	shopPlayer:LoadCharacterAsync()
	waitUntil("smoke tactical respawn", 12, function()
		return shopPlayer.Character ~= characterBeforeSmoke
			and shopPlayer:GetAttribute("LoadoutSpawnSerial") == smokeSpawnSerial + 1
			and shopPlayer:GetAttribute("ActiveTacticalId") == smokeItem.Id
			and shopPlayer:GetAttribute("TacticalCharges") == smokeItem.Effects.MaxCharges
	end)
	local _, _, smokeRoot = positionPlayer(shopPlayer, Vector3.new(-40, 306, 70), Vector3.new(0, 306, 70), true)
	local smokePosition = Vector3.new(0, 306, 70)
	local healthBeforeSmoke = {}
	for _, teamData in Config.Teams do
		local player = playersByTeam[teamData.Id]
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		healthBeforeSmoke[player.UserId] = humanoid and humanoid.Health or 0
	end
	local smokeThrowCommand = sendCommand(shopPlayer, "ThrowTactical", {
		Direction = (smokePosition - smokeRoot.Position).Unit,
		TestPosition = smokePosition,
		ExpectedEffect = "SMOKE",
	})
	local smokeThrow = waitForCommand(smokeThrowCommand, 6).Data
	if smokeThrow.ActiveTacticalId ~= smokeItem.Id or smokeThrow.Charges ~= smokeItem.Effects.MaxCharges - 1 then
		error("Smoke grenade charge consumption mismatch")
	end
	local throwablesFolder = runtime:FindFirstChild("Throwables")
	local smokeCloud = waitUntil("active smoke cloud", 3, function()
		if not throwablesFolder then
			return nil
		end
		for _, child in throwablesFolder:GetChildren() do
			if child:IsA("BasePart")
				and child:GetAttribute("TacticalId") == smokeItem.Id
				and child:GetAttribute("Active") == true
				and child.Size.X >= smokeItem.Effects.SmokeRadius * 1.8
			then
				return child
			end
		end
		return nil
	end)
	local denseSmokeEmitter = smokeCloud:FindFirstChild("DenseSmoke", true)
	if smokeCloud:GetAttribute("Radius") ~= smokeItem.Effects.SmokeRadius
		or smokeCloud.CanCollide
		or smokeCloud.CanQuery
		or not denseSmokeEmitter
		or not denseSmokeEmitter:IsA("ParticleEmitter")
		or denseSmokeEmitter:GetAttribute(Config.PerformanceQuality.WorldEffectScalableAttribute) ~= true
		or denseSmokeEmitter:GetAttribute(Config.PerformanceQuality.WorldEffectBaseRateAttribute) ~= 120
	then
		error("Smoke cloud visual/physics contract mismatch")
	end
	for _, teamData in Config.Teams do
		local player = playersByTeam[teamData.Id]
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health ~= healthBeforeSmoke[player.UserId] then
			error("Smoke grenade changed player health")
		end
	end
	local smokeSerialBeforeReject = shopPlayer:GetAttribute("TacticalThrowSerial")
	local smokeCooldownCommand = sendCommand(shopPlayer, "ThrowTactical", {
		Direction = (smokePosition - smokeRoot.Position).Unit,
		TestPosition = smokePosition + Vector3.new(8, 0, 0),
		ExpectAccepted = false,
		ObserveSeconds = 0.2,
	})
	local smokeCooldown = waitForCommand(smokeCooldownCommand, 5).Data
	if smokeCooldown.ThrowSerial ~= smokeSerialBeforeReject
		or smokeCooldown.Charges ~= smokeItem.Effects.MaxCharges - 1
	then
		error("Smoke grenade cooldown did not reject rapid throw")
	end
	waitUntil("smoke cloud cleanup", 4, function()
		return not smokeCloud.Parent
	end)
	print("[TRI-FRONT][MULTI][STAGE_PASS] smoke")

	task.wait(0.15)
	local supplyPurchaseBefore = economySnapshot(shopPlayer)
	local supplyPurchase = invokeShop({ Action = "Purchase", ItemId = supplyItem.Id })
	if supplyPurchase.Result.Success ~= true
		or supplyPurchase.Result.Code ~= "PURCHASED"
		or supplyPurchase.Result.Credits ~= supplyPurchaseBefore.Credits - supplyItem.Cost
	then
		error("Field supply purchase failed")
	end
	local tacticalEconomyAfterSupply = expectEconomySpend(
		shopPlayer,
		supplyPurchaseBefore,
		supplyItem.Cost,
		"field supply purchase"
	)
	if tacticalEconomyAfterSupply.Credits ~= tacticalEconomyAfterSmoke.Credits - supplyItem.Cost then
		error("Field supply purchase totals mismatch")
	end
	task.wait(0.15)
	local openSupplyShop = sendCommand(shopPlayer, "SetShopHudOpen", { Open = true })
	waitForCommand(openSupplyShop, 5)
	local equipSupplyCommand = sendCommand(shopPlayer, "ActivateShopUiItem", {
		ItemId = supplyItem.Id,
		ExpectedShopRevision = shopRevisionBefore + 8,
		ExpectedCode = "EQUIPPED",
	})
	local equippedSupplyHud = waitForCommand(equipSupplyCommand, 7).Data
	if equippedSupplyHud.Items.TACTICAL_FIELD_SUPPLY.Equipped ~= true
		or equippedSupplyHud.Items.TACTICAL_FIELD_SUPPLY.StatusText ~= "下次出生"
		or equippedSupplyHud.Items.TACTICAL_FIELD_SUPPLY.TextFits ~= true
	then
		error("Field supply UI equip failed")
	end
	local closeSupplyShop = sendCommand(shopPlayer, "SetShopHudOpen", { Open = false })
	waitForCommand(closeSupplyShop, 5)

	local characterBeforeSupply = shopPlayer.Character
	local supplySpawnSerial = shopPlayer:GetAttribute("LoadoutSpawnSerial")
	shopPlayer:LoadCharacterAsync()
	waitUntil("field supply tactical respawn", 12, function()
		return shopPlayer.Character ~= characterBeforeSupply
			and shopPlayer:GetAttribute("LoadoutSpawnSerial") == supplySpawnSerial + 1
			and shopPlayer:GetAttribute("ActiveTacticalId") == supplyItem.Id
			and shopPlayer:GetAttribute("TacticalCharges") == supplyItem.Effects.MaxCharges
	end)

	local supplyTarget = playersByTeam[2]
	local supplyEnemy = playersByTeam[3]
	local originalSupplyTargetTeam = supplyTarget.Team
	local originalSupplyTargetFactionId = supplyTarget:GetAttribute("FactionId")
	supplyTarget.Team = shopPlayer.Team
	supplyTarget:SetAttribute("FactionId", shopPlayer:GetAttribute("FactionId"))
	local _, _, supplyRoot = positionPlayer(
		shopPlayer,
		Vector3.new(-34, 306, 118),
		Vector3.new(0, 306, 118),
		true
	)
	local _, supplyTargetHumanoid = positionPlayer(
		supplyTarget,
		Vector3.new(4, 306, 118),
		Vector3.new(-6, 306, 118),
		true
	)
	local _, supplyEnemyHumanoid = positionPlayer(
		supplyEnemy,
		Vector3.new(8, 306, 118),
		Vector3.new(-2, 306, 118),
		true
	)
	do
		local supplyHead = shopPlayer.Character and shopPlayer.Character:FindFirstChild("Head")
		if not supplyHead or not supplyHead:IsA("BasePart") then
			error("Field supply blockcast shooter head missing")
		end
		local supplyDirection = (Vector3.new(0, 306, 118) - supplyHead.Position).Unit
		local supplyLaunchBlocker = Instance.new("Part")
		supplyLaunchBlocker.Name = "FieldSupplyLaunchBlocker"
		supplyLaunchBlocker.Size = Vector3.new(6, 6, 0.18)
		supplyLaunchBlocker.CFrame = CFrame.lookAt(
			supplyHead.Position + supplyDirection * 1.45,
			supplyHead.Position + supplyDirection * 3
		)
		supplyLaunchBlocker.Anchored = true
		supplyLaunchBlocker.CanCollide = false
		supplyLaunchBlocker.CanTouch = false
		supplyLaunchBlocker.CanQuery = true
		supplyLaunchBlocker.Transparency = 1
		supplyLaunchBlocker.Parent = platform
		local serialBeforeBlockedSupply = shopPlayer:GetAttribute("TacticalThrowSerial") or 0
		local chargesBeforeBlockedSupply = shopPlayer:GetAttribute("TacticalCharges") or 0
		local blockedSupply = waitForCommand(sendCommand(shopPlayer, "ThrowTactical", {
			Direction = supplyDirection,
			TestPosition = Vector3.new(0, 306, 118),
			ExpectAccepted = false,
		}), 5).Data
		supplyLaunchBlocker:Destroy()
		if blockedSupply.ThrowSerial ~= serialBeforeBlockedSupply
			or blockedSupply.Charges ~= chargesBeforeBlockedSupply
		then
			error("Blocked field supply launch consumed or created the tactical item")
		end
	end
	supplyTargetHumanoid.Health = math.max(1, supplyTargetHumanoid.MaxHealth - 36)
	supplyEnemyHumanoid.Health = math.max(1, supplyEnemyHumanoid.MaxHealth - 36)
	local targetHealthBeforeSupply = supplyTargetHumanoid.Health
	local enemyHealthBeforeSupply = supplyEnemyHumanoid.Health
	supplyTarget:SetAttribute("ReserveAmmo", 0)
	supplyEnemy:SetAttribute("ReserveAmmo", 0)
	supplyTarget:SetAttribute("LastDamageAt", 0)
	supplyEnemy:SetAttribute("LastDamageAt", 0)
	local targetReceiveSerialBefore = supplyTarget:GetAttribute("FieldSupplyReceiveSerial") or 0
	local enemyReceiveSerialBefore = supplyEnemy:GetAttribute("FieldSupplyReceiveSerial") or 0
	local supplyRewardBefore = economySnapshot(shopPlayer)
	local supplyPosition = Vector3.new(0, 306, 118)
	local supplyThrowCommand = sendCommand(shopPlayer, "ThrowTactical", {
		Direction = (supplyPosition - supplyRoot.Position).Unit,
		TestPosition = supplyPosition,
		ExpectedEffect = "FIELD_SUPPLY",
	})
	local supplyThrow = waitForCommand(supplyThrowCommand, 6).Data
	if supplyThrow.ActiveTacticalId ~= supplyItem.Id
		or supplyThrow.Charges ~= 0
		or supplyThrow.Effect ~= "FIELD_SUPPLY"
	then
		error("Field supply deployment did not consume the tactical charge")
	end
	local supplyCrate = waitUntil("active field supply crate", 4, function()
		for _, child in throwablesFolder:GetChildren() do
			if child:IsA("Model")
				and child:GetAttribute("TacticalId") == supplyItem.Id
				and child:GetAttribute("Active") == true
			then
				return child
			end
		end
		return nil
	end)
	local supplyBody = supplyCrate:FindFirstChild("Body")
	local supplyRadius = supplyCrate:FindFirstChild("SupplyRadius")
	if not supplyBody
		or not supplyBody:IsA("BasePart")
		or supplyBody.CanCollide ~= true
		or not supplyRadius
		or not supplyRadius:IsA("BasePart")
		or supplyRadius.CanCollide
		or supplyRadius.CanQuery
		or supplyCrate:GetAttribute("Radius") ~= supplyItem.Effects.SupplyRadius
		or not supplyCrate:FindFirstChild("MedicalHorizontal")
		or not supplyCrate:FindFirstChild("MedicalVertical")
		or not supplyCrate:FindFirstChild("SupplyLight", true)
		or not supplyCrate:FindFirstChild("SupplyLabel", true)
	then
		error("Field supply model/physics contract mismatch")
	end
	waitUntil("field supply allied recovery", 4, function()
		return supplyTargetHumanoid.Health > targetHealthBeforeSupply
			and (supplyTarget:GetAttribute("ReserveAmmo") or 0) > 0
			and (supplyTarget:GetAttribute("FieldSupplyReceiveSerial") or 0) > targetReceiveSerialBefore
			and shopPlayer:GetAttribute("LastSupplyRewardCount") == 1
	end)
	local supplyRewardAfter = expectEconomyDelta(
		shopPlayer,
		supplyRewardBefore,
		{ "FIELD_SUPPLY" },
		0,
		0,
		"field supply contribution"
	)
	local rewardSerialAfterSupply = supplyRewardAfter.RewardSerial
	task.wait(0.8)
	if shopPlayer:GetAttribute("RewardSerial") ~= rewardSerialAfterSupply
		or shopPlayer:GetAttribute("LastSupplyRewardCount") ~= 1
		or supplyCrate:GetAttribute("RewardCount") ~= 1
		or (supplyCrate:GetAttribute("SupplyCount") or 0) < 1
		or supplyEnemyHumanoid.Health - enemyHealthBeforeSupply >= (supplyItem.Effects.HealthPerPulse or 0) * 0.5
		or supplyEnemy:GetAttribute("ReserveAmmo") ~= 0
		or (supplyEnemy:GetAttribute("FieldSupplyReceiveSerial") or 0) ~= enemyReceiveSerialBefore
	then
		error(string.format(
			"Field supply team safety or reward de-duplication mismatch rewardSerial=%s/%s playerRewards=%s crateRewards=%s supplyCount=%s enemyHealth=%.2f/%.2f enemyAmmo=%s enemyReceive=%s/%s",
			tostring(shopPlayer:GetAttribute("RewardSerial")),
			tostring(rewardSerialAfterSupply),
			tostring(shopPlayer:GetAttribute("LastSupplyRewardCount")),
			tostring(supplyCrate:GetAttribute("RewardCount")),
			tostring(supplyCrate:GetAttribute("SupplyCount")),
			supplyEnemyHumanoid.Health,
			enemyHealthBeforeSupply,
			tostring(supplyEnemy:GetAttribute("ReserveAmmo")),
			tostring(supplyEnemy:GetAttribute("FieldSupplyReceiveSerial") or 0),
			tostring(enemyReceiveSerialBefore)
		))
	end
	local economyService = EconomyServiceModule.GetStudioTestInstance()
	local deploymentSerial = supplyCrate:GetAttribute("ThrowSerial")
	local originalSupplyEnemyTeam = supplyEnemy.Team
	local originalSupplyEnemyFactionId = supplyEnemy:GetAttribute("FactionId")
	if not economyService
		or typeof(deploymentSerial) ~= "number"
		or not economyService:SetStudioFieldSupplyRewardCount(
			shopPlayer,
			deploymentSerial,
			Config.Economy.FieldSupplyRewardCapPerDeployment
		)
	then
		error("Field supply cap test setup failed")
	end
	local cappedRewardBefore = economySnapshot(shopPlayer)
	local cappedCrateRewardCount = supplyCrate:GetAttribute("RewardCount")
	local cappedEnemyReceiveSerial = supplyEnemy:GetAttribute("FieldSupplyReceiveSerial") or 0
	supplyEnemy.Team = shopPlayer.Team
	supplyEnemy:SetAttribute("FactionId", shopPlayer:GetAttribute("FactionId"))
	supplyEnemyHumanoid.Health = math.max(1, supplyEnemyHumanoid.MaxHealth - 24)
	local cappedEnemyHealth = supplyEnemyHumanoid.Health
	supplyEnemy:SetAttribute("ReserveAmmo", 0)
	supplyEnemy:SetAttribute("LastDamageAt", 0)
	waitUntil("field supply effect beyond reward cap", 4, function()
		return supplyEnemyHumanoid.Health > cappedEnemyHealth
			and (supplyEnemy:GetAttribute("ReserveAmmo") or 0) > 0
			and (supplyEnemy:GetAttribute("FieldSupplyReceiveSerial") or 0) > cappedEnemyReceiveSerial
	end)
	local cappedRewardAfter = economySnapshot(shopPlayer)
	if cappedRewardAfter.RoundScore ~= cappedRewardBefore.RoundScore
		or cappedRewardAfter.SessionScore ~= cappedRewardBefore.SessionScore
		or cappedRewardAfter.Credits ~= cappedRewardBefore.Credits
		or cappedRewardAfter.RewardSerial ~= cappedRewardBefore.RewardSerial
		or cappedRewardAfter.Counters.FieldSupplies ~= cappedRewardBefore.Counters.FieldSupplies
		or supplyCrate:GetAttribute("RewardCount") ~= cappedCrateRewardCount
		or shopPlayer:GetAttribute("LastSupplyRewardCount") ~= cappedCrateRewardCount
		or shopPlayer:GetAttribute("FieldSupplyRewardDeploymentSerial") ~= deploymentSerial
		or shopPlayer:GetAttribute("FieldSupplyRewardCount") ~= Config.Economy.FieldSupplyRewardCapPerDeployment
	then
		error("Field supply effect continued to issue economy rewards beyond the deployment cap")
	end
	supplyEnemy.Team = originalSupplyEnemyTeam
	supplyEnemy:SetAttribute("FactionId", originalSupplyEnemyFactionId)
	waitUntil("field supply cleanup", 5, function()
		return not supplyCrate.Parent
	end)
	supplyTarget.Team = originalSupplyTargetTeam
	supplyTarget:SetAttribute("FactionId", originalSupplyTargetFactionId)
	stageAll()
	print("[TRI-FRONT][MULTI][STAGE_PASS] field_supply")
	print("[TRI-FRONT][MULTI][STAGE_PASS] tactical")
	end
	runTacticalStage()
	print("[TRI-FRONT][MULTI][STAGE_PASS] shop_ui")
	print("[TRI-FRONT][MULTI][STAGE_PASS] shop_armor")
	end

	runShopAndTacticalStages()

	local function runFrontlineDirectiveStage()
		testFolder:SetAttribute("Stage", "FRONTLINE_DIRECTIVE")
		local economyService = EconomyServiceModule.GetStudioTestInstance()
		if not economyService then
			error("EconomyService Studio test instance missing for frontline directive")
		end
		local targetPlayer = playersByTeam[1]
		local isolatedPlayer = playersByTeam[2]
		local definition = Config.FrontlineDirective.Resolve("OBJECTIVE")
		if not definition or definition.Target ~= 2 then
			error("Frontline objective directive config mismatch")
		end
		local isolatedBefore = economyService:GetDirectiveSnapshot(isolatedPlayer)
		local isolatedEconomyBefore = economySnapshot(isolatedPlayer)
		if not isolatedBefore then
			error("Isolated frontline directive state missing")
		end
		if not economyService:SetStudioDirective(targetPlayer, definition.Id) then
			error("Frontline directive Studio assignment failed")
		end
		local assigned = economyService:GetDirectiveSnapshot(targetPlayer)
		if not assigned
			or assigned.DirectiveId ~= definition.Id
			or assigned.Progress ~= 0
			or assigned.Target ~= definition.Target
			or assigned.Complete ~= false
		then
			error("Frontline directive initial state mismatch")
		end
		local initialHud = waitForCommand(sendCommand(targetPlayer, "ReadDirectiveHud", {
			Ready = true,
			DirectiveRound = assigned.RoundNumber,
			DirectiveId = definition.Id,
			Progress = 0,
			Target = definition.Target,
			Complete = false,
			Revision = assigned.Revision,
		}), 5).Data
		if initialHud.Visible ~= true or initialHud.TextFits ~= true or not string.find(initialHud.Text, definition.ShortName, 1, true) then
			error("Frontline directive initial HUD mismatch")
		end

		local before = economySnapshot(targetPlayer)
		local rewardSerialBefore = targetPlayer:GetAttribute("DirectiveRewardSerial") or 0
		local completedBefore = targetPlayer:GetAttribute("DirectivesCompleted") or 0
		local eventReward = Config.Economy.Events.CENTRAL_CAPTURE
		for index = 1, definition.Target do
			local granted = economyService:_grant(
				targetPlayer,
				"CENTRAL_CAPTURE",
				string.format("studio-frontline-directive:%d:%d", targetPlayer.UserId, index)
			)
			if not granted then
				error("Frontline directive validated event grant failed")
			end
		end
		local after = economySnapshot(targetPlayer)
		local completed = economyService:GetDirectiveSnapshot(targetPlayer)
		if not completed
			or completed.DirectiveId ~= definition.Id
			or completed.Progress ~= definition.Target
			or completed.Complete ~= true
			or completed.Revision ~= assigned.Revision + definition.Target
			or completed.RewardSerial ~= rewardSerialBefore + 1
			or completed.DirectivesCompleted ~= completedBefore + 1
			or after.RoundScore ~= before.RoundScore + eventReward.Score * definition.Target + Config.FrontlineDirective.Reward.Score
			or after.SessionScore ~= before.SessionScore + eventReward.Score * definition.Target + Config.FrontlineDirective.Reward.Score
			or after.Credits ~= before.Credits + eventReward.Credits * definition.Target
			or after.RewardSerial ~= before.RewardSerial + definition.Target
			or targetPlayer:GetAttribute("LastRewardId") ~= "CENTRAL_CAPTURE"
			or targetPlayer:GetAttribute("LastRewardScore") ~= eventReward.Score
			or targetPlayer:GetAttribute("LastRewardCredits") ~= eventReward.Credits
		then
			error("Frontline directive completion reward contract mismatch")
		end
		local completedHud = waitForCommand(sendCommand(targetPlayer, "ReadDirectiveHud", {
			Ready = true,
			DirectiveRound = completed.RoundNumber,
			DirectiveId = definition.Id,
			Progress = definition.Target,
			Target = definition.Target,
			Complete = true,
			Revision = completed.Revision,
			RewardSerial = rewardSerialBefore + 1,
			CompletedCount = completedBefore + 1,
		}), 5).Data
		if completedHud.Visible ~= true
			or completedHud.TextFits ~= true
			or not string.find(completedHud.Text, "指令完成", 1, true)
		then
			error("Frontline directive completion HUD mismatch")
		end

		local isolatedAfter = economyService:GetDirectiveSnapshot(isolatedPlayer)
		expectEconomyDelta(isolatedPlayer, isolatedEconomyBefore, {}, 0, 0, "frontline directive isolation")
		if not isolatedAfter
			or isolatedAfter.RoundNumber ~= isolatedBefore.RoundNumber
			or isolatedAfter.DirectiveId ~= isolatedBefore.DirectiveId
			or isolatedAfter.Progress ~= isolatedBefore.Progress
			or isolatedAfter.Complete ~= isolatedBefore.Complete
			or isolatedAfter.Revision ~= isolatedBefore.Revision
			or isolatedAfter.RewardSerial ~= isolatedBefore.RewardSerial
			or isolatedAfter.DirectivesCompleted ~= isolatedBefore.DirectivesCompleted
		then
			error("Frontline directive progress leaked between players")
		end

		local lockedRewardSerial = completed.RewardSerial
		local lockedCompletedCount = completed.DirectivesCompleted
		local lockedRevision = completed.Revision
		if not economyService:_grant(
			targetPlayer,
			"CENTRAL_CAPTURE",
			string.format("studio-frontline-directive:%d:after", targetPlayer.UserId)
		) then
			error("Post-completion ordinary reward failed")
		end
		expectEconomyDelta(targetPlayer, after, { "CENTRAL_CAPTURE" }, 0, 0, "frontline directive completion lock")
		local locked = economyService:GetDirectiveSnapshot(targetPlayer)
		if not locked
			or locked.Progress ~= definition.Target
			or locked.Complete ~= true
			or locked.Revision ~= lockedRevision
			or locked.RewardSerial ~= lockedRewardSerial
			or locked.DirectivesCompleted ~= lockedCompletedCount
		then
			error("Completed frontline directive did not lock")
		end
		stageAll()
		print("[TRI-FRONT][MULTI][STAGE_PASS] frontline_directive")
	end

	runFrontlineDirectiveStage()

	local function runCrossPlatformInputStage()
		testFolder:SetAttribute("Stage", "CROSS_PLATFORM_INPUT")
		stageAll()
		local targetPlayer = playersByTeam[1]
		local isolatedPlayer = playersByTeam[2]
		local expectedActionCount = #Config.InputActions.ActionOrder
		local expectedTouchCount = #Config.InputActions.TouchOrder
		local initialTarget = waitForCommand(sendCommand(targetPlayer, "ReadInputHud", {
			Ready = true,
			Version = Config.InputActions.Version,
			Context = "INFANTRY",
			ActionCount = expectedActionCount,
			TouchActionCount = expectedTouchCount,
			InterruptionReady = true,
			HeldActionCount = 0,
			SprintReady = true,
			SprintVersion = Config.InfantryMovement.Version,
			SprintRequested = false,
			MovementReady = true,
			MovementVersion = Config.InfantryMovement.Version,
			MovementState = "WALK",
			MovementDesiredSprint = false,
		}), 5).Data
		local isolatedBefore = waitForCommand(sendCommand(isolatedPlayer, "ReadInputHud", {
			Ready = true,
			Version = Config.InputActions.Version,
			Context = "INFANTRY",
			ActionCount = expectedActionCount,
			TouchActionCount = expectedTouchCount,
			InterruptionReady = true,
			HeldActionCount = 0,
			SprintReady = true,
			SprintVersion = Config.InfantryMovement.Version,
			SprintRequested = false,
			MovementReady = true,
			MovementVersion = Config.InfantryMovement.Version,
			MovementState = "WALK",
			MovementDesiredSprint = false,
		}), 5).Data
		if not Config.InputActions.ModeById[initialTarget.Mode]
			or not Config.InputActions.ModeById[isolatedBefore.Mode]
			or typeof(initialTarget.Revision) ~= "number"
			or typeof(isolatedBefore.Revision) ~= "number"
			or typeof(initialTarget.InterruptionSerial) ~= "number"
			or typeof(isolatedBefore.InterruptionSerial) ~= "number"
			or typeof(initialTarget.ConnectedGamepadCount) ~= "number"
			or typeof(isolatedBefore.ConnectedGamepadCount) ~= "number"
		then
			error("Cross-platform input initial mode contract mismatch")
		end
		if initialTarget.AimReady ~= true
			or initialTarget.AimVersion ~= Config.InfantryAim.Version
			or initialTarget.AimRequested ~= false
			or initialTarget.AimActive ~= false
		then
			error("Infantry aim initial contract mismatch")
		end
		if initialTarget.SprintReady ~= true
			or initialTarget.SprintVersion ~= Config.InfantryMovement.Version
			or initialTarget.SprintRequested ~= false
			or initialTarget.MovementReady ~= true
			or initialTarget.MovementState ~= "WALK"
			or initialTarget.MovementDesiredSprint ~= false
			or typeof(initialTarget.BaseWalkSpeed) ~= "number"
			or math.abs((tonumber(initialTarget.EffectiveWalkSpeed) or 0) - initialTarget.BaseWalkSpeed) > 0.01
		then
			error("Infantry movement initial contract mismatch")
		end
		local function exerciseAim(modeId)
			local aimed = waitForCommand(sendCommand(targetPlayer, "SetInfantryAim", true), 6).Data
			if aimed.Mode ~= modeId
				or aimed.Context ~= "INFANTRY"
				or aimed.AimRequested ~= true
				or aimed.AimActive ~= true
				or (tonumber(aimed.AimAlpha) or 0) < 0.9
				or (tonumber(aimed.ViewmodelAimAlpha) or 0) < 0.85
				or (tonumber(aimed.CameraFieldOfView) or math.huge) > Config.InfantryAim.AimFieldOfView + 1
			then
				error("Infantry aim engage contract mismatch: " .. modeId)
			end
			local released = waitForCommand(sendCommand(targetPlayer, "SetInfantryAim", false), 6).Data
			if released.Mode ~= modeId
				or released.AimRequested ~= false
				or released.AimActive ~= false
				or (tonumber(released.AimAlpha) or 1) > 0.1
				or (tonumber(released.CameraFieldOfView) or 0) < Config.InfantryAim.HipFieldOfView - 1
			then
				error("Infantry aim release contract mismatch: " .. modeId)
			end
			return released
		end
		local function waitForMovementState(stateId, desiredSprint)
			local snapshot = waitUntil("movement " .. stateId, 4, function()
				local character = targetPlayer.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local baseSpeed = targetPlayer:GetAttribute("BaseWalkSpeed")
				local expectedSpeed = if stateId == "SPRINT" and typeof(baseSpeed) == "number"
					then baseSpeed * Config.InfantryMovement.SprintMultiplier
					else baseSpeed
				if not humanoid or typeof(expectedSpeed) ~= "number" then return nil end
				return if targetPlayer:GetAttribute("MovementState") == stateId
					and targetPlayer:GetAttribute("MovementDesiredSprint") == desiredSprint
					and math.abs((targetPlayer:GetAttribute("EffectiveWalkSpeed") or 0) - expectedSpeed) <= 0.01
					and math.abs(humanoid.WalkSpeed - expectedSpeed) <= 0.01
				then {
					State = stateId,
					BaseWalkSpeed = baseSpeed,
					EffectiveWalkSpeed = expectedSpeed,
				} else nil
			end)
			if not snapshot then error("Infantry movement state did not settle: " .. stateId) end
			return snapshot
		end
		local function exerciseSprint(modeId, combatCancellation)
			waitForCommand(sendCommand(targetPlayer, "SetInfantryMove", true), 5)
			local requested = waitForCommand(sendCommand(targetPlayer, "SetInfantrySprint", true), 5).Data
			if requested.Mode ~= modeId or requested.SprintRequested ~= true or requested.SprintInputSource ~= "INPUT" then
				error("Infantry sprint input contract mismatch: " .. modeId)
			end
			waitForMovementState("SPRINT", true)
			if combatCancellation then
				waitForCommand(sendCommand(targetPlayer, "FireRifle", { Direction = Vector3.new(0, 1, 0) }), 5)
				waitForMovementState("WALK", false)
				waitForCommand(sendCommand(targetPlayer, "SetInfantrySprint", false), 5)
				waitForCommand(sendCommand(targetPlayer, "SetInfantrySprint", true), 5)
				waitForMovementState("SPRINT", true)
				waitForCommand(sendCommand(targetPlayer, "ReloadRifle"), 8)
				waitForMovementState("WALK", false)
			end
			waitForCommand(sendCommand(targetPlayer, "SetInfantrySprint", false), 5)
			waitForCommand(sendCommand(targetPlayer, "SetInfantryMove", false), 5)
			waitForMovementState("WALK", false)
		end
		waitForCommand(sendCommand(targetPlayer, "SetInputMode", "KEYBOARD_MOUSE"), 5)
		local targetBefore = waitForCommand(sendCommand(targetPlayer, "ReadInputHud", {
			Ready = true,
			Version = Config.InputActions.Version,
			Mode = "KEYBOARD_MOUSE",
			Context = "INFANTRY",
			TouchVisible = false,
			VisibleButtonCount = 0,
		}), 5).Data
		exerciseAim("KEYBOARD_MOUSE")
		exerciseSprint("KEYBOARD_MOUSE", true)

		waitForCommand(sendCommand(targetPlayer, "SetInputMode", "TOUCH"), 5)
		local touchState = waitForCommand(sendCommand(targetPlayer, "ReadInputHud", {
			Ready = true,
			Version = Config.InputActions.Version,
			Mode = "TOUCH",
			Context = "INFANTRY",
			ActionCount = expectedActionCount,
			TouchActionCount = expectedTouchCount,
			TouchVisible = true,
			VisibleButtonCount = Config.InputActions.TouchMaximumVisible,
			NoOverlap = true,
			WithinViewport = true,
			TextFits = true,
		}), 5).Data
		if touchState.FrameVisible ~= true
			or (tonumber(touchState.MinimumTarget) or 0) < Config.InputActions.TouchMinimumTarget
			or (tonumber(touchState.Revision) or 0) <= targetBefore.Revision
			or (tonumber(touchState.LayoutRevision) or 0) <= 0
		then
			error("Touch input HUD geometry contract mismatch")
		end
		exerciseAim("TOUCH")
		waitForCommand(sendCommand(targetPlayer, "SetInfantryMove", true), 5)
		waitForMovementState("SPRINT", true)
		local touchSprint = waitForCommand(sendCommand(targetPlayer, "ReadInputHud", {
			SprintRequested = true,
			SprintTouchAuto = true,
			MovementState = "SPRINT",
			MovementDesiredSprint = true,
		}), 5).Data
		if touchSprint.SprintInputSource ~= "TOUCH" then error("Touch auto-sprint source mismatch") end
		waitForCommand(sendCommand(targetPlayer, "SetInfantryMove", false), 5)
		waitForMovementState("WALK", false)

		local isolatedAfterTouch = waitForCommand(sendCommand(isolatedPlayer, "ReadInputHud", {
			Ready = true,
			Version = Config.InputActions.Version,
			Mode = isolatedBefore.Mode,
			Context = isolatedBefore.Context,
			Revision = isolatedBefore.Revision,
			AimRequested = isolatedBefore.AimRequested,
			AimActive = isolatedBefore.AimActive,
			AimRevision = isolatedBefore.AimRevision,
			SprintRequested = isolatedBefore.SprintRequested,
			MovementState = isolatedBefore.MovementState,
			MovementDesiredSprint = isolatedBefore.MovementDesiredSprint,
		}), 5).Data
		if isolatedAfterTouch.TouchVisible ~= isolatedBefore.TouchVisible
			or isolatedAfterTouch.VisibleButtonCount ~= isolatedBefore.VisibleButtonCount
			or isolatedAfterTouch.LayoutRevision ~= isolatedBefore.LayoutRevision
			or isolatedAfterTouch.MovementRevision ~= isolatedBefore.MovementRevision
		then
			error("Input mode override leaked between clients")
		end

		waitForCommand(sendCommand(targetPlayer, "SetInputMode", "GAMEPAD"), 5)
		local gamepadState = waitForCommand(sendCommand(targetPlayer, "ReadInputHud", {
			Ready = true,
			Version = Config.InputActions.Version,
			Mode = "GAMEPAD",
			Context = "INFANTRY",
			TouchVisible = false,
			VisibleButtonCount = 0,
		}), 5).Data
		if gamepadState.FrameVisible ~= false or (tonumber(gamepadState.Revision) or 0) <= touchState.Revision then
			error("Gamepad input HUD contract mismatch")
		end
		exerciseAim("GAMEPAD")
		exerciseSprint("GAMEPAD", false)

		local interruptionBefore = waitForCommand(sendCommand(targetPlayer, "ReadInputHud", {
			InterruptionReady = true,
			HeldActionCount = 0,
			AimRequested = false,
			SprintRequested = false,
		}), 5).Data
		local isolatedInterruptionBefore = waitForCommand(sendCommand(isolatedPlayer, "ReadInputHud", {
			InterruptionReady = true,
			HeldActionCount = 0,
		}), 5).Data
		waitForCommand(sendCommand(targetPlayer, "SetInfantryAim", true), 6)
		local disconnected = waitForCommand(sendCommand(targetPlayer, "InterruptInput", {
			EventId = "GAMEPAD_DISCONNECTED",
			SourceName = "Gamepad1",
			ExpectedHeldActionCount = 0,
			ExpectedAimRequested = false,
		}), 6).Data
		if disconnected.InterruptionSerial ~= interruptionBefore.InterruptionSerial + 1
			or disconnected.LastInterruptionEvent ~= "GAMEPAD_DISCONNECTED"
			or disconnected.LastInterruptionCode ~= "GAMEPAD_DISCONNECT_ACTIVE"
			or disconnected.LastInterruptionSource ~= "Gamepad1"
		then
			error("Gamepad disconnect release telemetry mismatch")
		end
		waitForCommand(sendCommand(targetPlayer, "ReadInputHud", {
			AimRequested = false,
			AimActive = false,
			HeldActionCount = 0,
		}), 6)

		waitForCommand(sendCommand(targetPlayer, "SetInfantryMove", true), 5)
		waitForCommand(sendCommand(targetPlayer, "SetInfantrySprint", true), 5)
		waitForMovementState("SPRINT", true)
		local focusReleased = waitForCommand(sendCommand(targetPlayer, "InterruptInput", {
			EventId = "WINDOW_FOCUS_RELEASED",
			SourceName = "",
			ExpectedHeldActionCount = 0,
			ExpectedSprintRequested = false,
		}), 6).Data
		if focusReleased.InterruptionSerial ~= interruptionBefore.InterruptionSerial + 2
			or focusReleased.LastInterruptionEvent ~= "WINDOW_FOCUS_RELEASED"
			or focusReleased.LastInterruptionCode ~= "FOCUS_RELEASE_ALL"
			or focusReleased.LastInterruptionSource ~= ""
		then
			error("Window focus release telemetry mismatch")
		end
		waitForMovementState("WALK", false)
		waitForCommand(sendCommand(targetPlayer, "SetInfantryMove", false), 5)
		local isolatedInterruptionAfter = waitForCommand(sendCommand(isolatedPlayer, "ReadInputHud", {
			InterruptionReady = true,
			InterruptionSerial = isolatedInterruptionBefore.InterruptionSerial,
			LastInterruptionEvent = isolatedInterruptionBefore.LastInterruptionEvent,
			LastInterruptionCode = isolatedInterruptionBefore.LastInterruptionCode,
			LastInterruptionSource = isolatedInterruptionBefore.LastInterruptionSource,
			HeldActionCount = 0,
			AimRequested = isolatedInterruptionBefore.AimRequested,
			SprintRequested = isolatedInterruptionBefore.SprintRequested,
			Revision = isolatedInterruptionBefore.Revision,
		}), 5).Data
		if isolatedInterruptionAfter.ConnectedGamepadCount
			~= isolatedInterruptionBefore.ConnectedGamepadCount
		then
			error("Input interruption leaked between clients")
		end

		local invalidBeforeRevision = targetPlayer:GetAttribute("MovementRequestRevision") or 0
		local invalidMovement = waitForCommand(sendCommand(targetPlayer, "SendMovementPayload", {
			Sprint = true,
			Speed = 999,
		}), 5).Data
		if invalidMovement.MovementLastRequestCode ~= "INVALID_PAYLOAD"
			or (tonumber(invalidMovement.MovementRequestRevision) or 0) <= invalidBeforeRevision
			or invalidMovement.MovementState ~= "WALK"
		then
			error("Malformed movement payload was not rejected")
		end
		local rejectCountBefore = targetPlayer:GetAttribute("RemoteGuardRejectCount") or 0
		local floodMovement = waitForCommand(sendCommand(targetPlayer, "FloodMovementState", 20), 5).Data
		if (tonumber(floodMovement.RejectCount) or 0) <= rejectCountBefore
			or floodMovement.LastRejected ~= "MovementStateRequest"
			or floodMovement.MovementState ~= "WALK"
		then
			error("Movement flood isolation contract failed")
		end
		task.wait(0.75)
		waitForCommand(sendCommand(targetPlayer, "SendMovementPayload", false), 5)
		waitForMovementState("WALK", false)

		waitForCommand(sendCommand(targetPlayer, "SetInputMode", {
			Mode = "AUTO",
			ExpectedMode = initialTarget.Mode,
		}), 5)
		local restored = waitForCommand(sendCommand(targetPlayer, "ReadInputHud", {
			Ready = true,
			Version = Config.InputActions.Version,
			Mode = initialTarget.Mode,
			Context = "INFANTRY",
		}), 5).Data
		if (tonumber(restored.Revision) or 0) <= gamepadState.Revision then
			error("Input mode restoration did not commit")
		end
		local syntheticAcceptance = waitForCommand(sendCommand(targetPlayer, "ReadCombatInputAcceptance"), 5).Data
		local initialAcceptance = initialTarget.CombatInputAcceptance
		if typeof(initialAcceptance) ~= "table"
			or typeof(syntheticAcceptance) ~= "table"
			or syntheticAcceptance.Ready ~= false
			or syntheticAcceptance.Passed ~= false
			or syntheticAcceptance.Code ~= "SCENARIO_PENDING"
			or syntheticAcceptance.CompletedScenarios ~= 0
			or syntheticAcceptance.Active ~= false
			or syntheticAcceptance.Scenario ~= ""
			or syntheticAcceptance.ScenarioCode ~= "INACTIVE"
			or syntheticAcceptance.Revision ~= initialAcceptance.Revision
		then
			error("Synthetic input mode stage contaminated physical combat-input acceptance")
		end
		stageAll()
		print("[TRI-FRONT][MULTI][STAGE_PASS] cross_platform_input movement input_interruption")
	end

	runCrossPlatformInputStage()

	local function runHapticFeedbackStage()
		testFolder:SetAttribute("Stage", "HAPTIC_FEEDBACK")
		stageAll()
		local targetPlayer = playersByTeam[1]
		local isolatedPlayer = playersByTeam[2]
		local observerPlayer = playersByTeam[3]
		local targetInput = waitForCommand(sendCommand(targetPlayer, "ReadInputHud"), 5).Data
		local isolatedInput = waitForCommand(sendCommand(isolatedPlayer, "ReadInputHud"), 5).Data
		local targetBefore = waitForCommand(sendCommand(targetPlayer, "ReadHapticFeedback"), 5).Data
		local isolatedBefore = waitForCommand(sendCommand(isolatedPlayer, "ReadHapticFeedback"), 5).Data
		local observerBefore = waitForCommand(sendCommand(observerPlayer, "ReadHapticFeedback"), 5).Data
		for label, state in {
			target = targetBefore,
			isolated = isolatedBefore,
			observer = observerBefore,
		} do
			if state.Ready ~= true
				or state.SpecVersion ~= Config.HapticFeedback.Version
				or state.FeedbackMode ~= Config.HapticFeedback.Mode
				or state.ApiClass ~= Config.HapticFeedback.ApiClass
				or state.ApiAvailable ~= true
				or state.MaxActiveEffects ~= Config.HapticFeedback.MaxActiveEffects
				or typeof(state.AttemptSerial) ~= "number"
				or typeof(state.PlaySerial) ~= "number"
				or typeof(state.SuppressedCount) ~= "number"
				or typeof(state.ModeSuppressedCount) ~= "number"
				or typeof(state.CooldownCount) ~= "number"
				or typeof(state.ErrorCount) ~= "number"
				or typeof(state.Revision) ~= "number"
			then
				error("Haptic feedback initial contract mismatch: " .. label)
			end
		end

		waitForCommand(sendCommand(targetPlayer, "SetInputMode", "GAMEPAD"), 5)
		waitForCommand(sendCommand(isolatedPlayer, "SetInputMode", "KEYBOARD_MOUSE"), 5)
		local idleTarget = waitUntil("haptic feedback idle", 4, function()
			local state = waitForCommand(sendCommand(targetPlayer, "ReadHapticFeedback"), 5).Data
			return if state.ActiveCount == 0 and state.InputMode == "GAMEPAD" then state else nil
		end)
		local pair = waitForCommand(sendCommand(targetPlayer, "TriggerHapticFeedbackPair", {
			EventId = "BASE_CAPTURE",
		}), 5).Data
		local first = pair.First
		local second = pair.Second
		if typeof(first) ~= "table"
			or typeof(second) ~= "table"
			or first.PlaySerial ~= idleTarget.PlaySerial + 1
			or first.AttemptSerial ~= idleTarget.AttemptSerial + 1
			or first.LastEventId ~= "BASE_CAPTURE"
			or first.LastEffectType ~= "UINotification"
			or first.LastCode ~= "PLAYED"
			or first.InputMode ~= "GAMEPAD"
			or first.ErrorCount ~= idleTarget.ErrorCount
			or second.PlaySerial ~= first.PlaySerial
			or second.AttemptSerial ~= first.AttemptSerial + 1
			or second.CooldownCount ~= first.CooldownCount + 1
			or second.SuppressedCount ~= first.SuppressedCount + 1
			or second.LastEventId ~= "BASE_CAPTURE"
			or second.LastCode ~= "COOLDOWN"
		then
			error("Haptic feedback play/cooldown contract mismatch")
		end

		local isolatedSuppressed = waitForCommand(sendCommand(isolatedPlayer, "TriggerHapticFeedback", {
			EventId = "LOCAL_RIFLE_SHOT",
		}), 5).Data
		if isolatedSuppressed.InputMode ~= "KEYBOARD_MOUSE"
			or isolatedSuppressed.AttemptSerial ~= isolatedBefore.AttemptSerial + 1
			or isolatedSuppressed.PlaySerial ~= isolatedBefore.PlaySerial
			or isolatedSuppressed.SuppressedCount ~= isolatedBefore.SuppressedCount + 1
			or isolatedSuppressed.ModeSuppressedCount ~= isolatedBefore.ModeSuppressedCount + 1
			or isolatedSuppressed.LastEventId ~= "LOCAL_RIFLE_SHOT"
			or isolatedSuppressed.LastEffectType ~= "GameplayCollision"
			or isolatedSuppressed.LastCode ~= "MODE_DISABLED"
		then
			error("Haptic feedback input-mode gate mismatch")
		end

		local observerAfter = waitForCommand(sendCommand(observerPlayer, "ReadHapticFeedback"), 5).Data
		if observerAfter.AttemptSerial ~= observerBefore.AttemptSerial
			or observerAfter.PlaySerial ~= observerBefore.PlaySerial
			or observerAfter.SuppressedCount ~= observerBefore.SuppressedCount
			or observerAfter.ModeSuppressedCount ~= observerBefore.ModeSuppressedCount
			or observerAfter.CooldownCount ~= observerBefore.CooldownCount
			or observerAfter.ErrorCount ~= observerBefore.ErrorCount
			or observerAfter.LastEventId ~= observerBefore.LastEventId
			or observerAfter.LastCode ~= observerBefore.LastCode
			or observerAfter.Revision ~= observerBefore.Revision
		then
			error("Haptic feedback leaked to observer client")
		end

		waitForCommand(sendCommand(targetPlayer, "SetInputMode", {
			Mode = "AUTO",
			ExpectedMode = targetInput.Mode,
		}), 5)
		waitForCommand(sendCommand(isolatedPlayer, "SetInputMode", {
			Mode = "AUTO",
			ExpectedMode = isolatedInput.Mode,
		}), 5)
		local targetRestored = waitForCommand(sendCommand(targetPlayer, "ReadHapticFeedback"), 5).Data
		local isolatedRestored = waitForCommand(sendCommand(isolatedPlayer, "ReadHapticFeedback"), 5).Data
		if targetRestored.InputMode ~= targetInput.Mode
			or isolatedRestored.InputMode ~= isolatedInput.Mode
			or targetRestored.PlaySerial ~= first.PlaySerial
			or isolatedRestored.PlaySerial ~= isolatedBefore.PlaySerial
		then
			error("Haptic feedback input-mode restoration mismatch")
		end
		stageAll()
		print("[TRI-FRONT][MULTI][STAGE_PASS] haptic_feedback=api_isolation_pass")
	end

	runHapticFeedbackStage()

	local function runPerformanceQualityStage()
		testFolder:SetAttribute("Stage", "PERFORMANCE_QUALITY")
		local oldFixture = Workspace:FindFirstChild("TriFrontPerformanceEffectFixture")
		if oldFixture then oldFixture:Destroy() end
		local effectFixture = Instance.new("Part")
		effectFixture.Name = "TriFrontPerformanceEffectFixture"
		effectFixture.Size = Vector3.new(1, 1, 1)
		effectFixture.Anchored = true
		effectFixture.CanCollide = false
		effectFixture.CanTouch = false
		effectFixture.CanQuery = false
		effectFixture.CastShadow = false
		effectFixture.Transparency = 1
		local fixtureAttachment = Instance.new("Attachment")
		fixtureAttachment.Name = "QualityFixtureAttachment"
		fixtureAttachment.Parent = effectFixture
		local fixtureEmitter = Instance.new("ParticleEmitter")
		fixtureEmitter.Name = "QualityFixtureEmitter"
		fixtureEmitter.Enabled = true
		fixtureEmitter.Rate = 100
		fixtureEmitter:SetAttribute(Config.PerformanceQuality.WorldEffectScalableAttribute, true)
		fixtureEmitter:SetAttribute(Config.PerformanceQuality.WorldEffectBaseRateAttribute, 100)
		fixtureEmitter.Parent = fixtureAttachment
		effectFixture.Parent = Workspace
		local vehicleLodFixture = createVehicleVisualLodFixture()
		task.delay(30, function()
			if effectFixture.Parent then effectFixture:Destroy() end
			if vehicleLodFixture.Parent then vehicleLodFixture:Destroy() end
		end)
		local targetPlayer = playersByTeam[1]
		local isolatedPlayers = { playersByTeam[2], playersByTeam[3] }
		local targetBefore = waitForCommand(sendCommand(targetPlayer, "ReadPerformanceQuality", {
			WorldEffectFixtureBaseRate = 100,
			MinimumVehicleLodTrackedParts = (
				Config.VehicleVisualLod.ExpectedTierCounts.Tank.Total
				+ Config.VehicleVisualLod.ExpectedTierCounts.Jet.Total
			) * 3 + 3,
		}), 5).Data
		local targetBeforeRevision = numberOrInfinity(targetBefore.Revision)
		if targetBeforeRevision == math.huge then
			error("Performance quality target revision missing")
		end
		local isolatedFrozen = {}
		for _, isolatedPlayer in isolatedPlayers do
			local before = waitForCommand(sendCommand(isolatedPlayer, "ReadPerformanceQuality", {
				WorldEffectFixtureBaseRate = 100,
				MinimumVehicleLodTrackedParts = (
					Config.VehicleVisualLod.ExpectedTierCounts.Tank.Total
					+ Config.VehicleVisualLod.ExpectedTierCounts.Jet.Total
				) * 3 + 3,
			}), 5).Data
			local frozen = waitForCommand(
				sendCommand(isolatedPlayer, "SetPerformanceQuality", before.Profile),
				5
			).Data
			isolatedFrozen[isolatedPlayer] = frozen
		end
		if not weatherService:ForceStudioWeather("DUST_FRONT") then
			error("Performance quality could not enter dust front")
		end
		verifyWeather("DUST_FRONT", true)

		local lowProfile = Config.PerformanceQuality.ResolveProfile("LOW")
		local highProfile = Config.PerformanceQuality.ResolveProfile("HIGH")
		if not lowProfile or not highProfile then
			error("Performance quality profiles missing")
		end
		local lowState = waitForCommand(
			sendCommand(targetPlayer, "SetPerformanceQuality", "LOW"),
			5
		).Data
		local expectedLowDustRate = Config.Weather.ProfileById.DUST_FRONT.Dust.Rate * lowProfile.DustRateScale
		if lowState.Ready ~= true
			or lowState.Version ~= Config.PerformanceQuality.Version
			or lowState.Profile ~= lowProfile.Id
			or lowState.Forced ~= true
			or lowState.DustRateScale ~= lowProfile.DustRateScale
			or lowState.WorldEffectRateScale ~= lowProfile.WorldEffectRateScale
			or lowState.WeatherQualityProfile ~= lowProfile.Id
			or lowState.WeatherDustRateScale ~= lowProfile.DustRateScale
			or math.abs(numberOrInfinity(lowState.WeatherEffectiveDustRate) - expectedLowDustRate) > 0.001
			or lowState.WorldWeaponQualityProfile ~= lowProfile.Id
			or lowState.WorldWeaponEffectiveMaxVisible ~= lowProfile.WorldWeaponMaxVisible
			or lowState.WorldWeaponEffectiveMaxDistance ~= lowProfile.WorldWeaponMaxDistance
			or lowState.WorldWeaponEffectiveRefreshSeconds ~= lowProfile.WorldWeaponRefreshSeconds
			or (lowState.WorldWeaponActiveModelCount or 0) > lowProfile.WorldWeaponMaxVisible
			or (lowState.WorldWeaponActivePartCount or 0)
				> lowProfile.WorldWeaponMaxVisible * Config.WorldWeaponVisual.PartBudget
			or lowState.WorldEffectReady ~= true
			or lowState.WorldEffectSpecVersion ~= Config.PerformanceQuality.Version
			or lowState.WorldEffectQualityProfile ~= lowProfile.Id
			or lowState.WorldEffectEffectiveRateScale ~= lowProfile.WorldEffectRateScale
			or math.abs(numberOrInfinity(lowState.WorldEffectFixtureRate)
				- 100 * lowProfile.WorldEffectRateScale) > 0.001
			or lowState.VehicleLodReady ~= true
			or lowState.VehicleLodSpecVersion ~= Config.VehicleVisualLod.Version
			or lowState.VehicleLodMode ~= Config.VehicleVisualLod.Mode
			or lowState.VehicleLodQualityProfile ~= lowProfile.Id
			or lowState.VehicleLodRefreshSeconds
				~= Config.VehicleVisualLod.ResolveProfile("LOW").RefreshSeconds
			or (lowState.VehicleLodTrackedPartCount or 0) < (
				Config.VehicleVisualLod.ExpectedTierCounts.Tank.Total
				+ Config.VehicleVisualLod.ExpectedTierCounts.Jet.Total
			) * 3 + 3
			or (lowState.VehicleLodCulledScalablePartCount or 0) < 2
			or lowState.VehicleLodFixtureCoreModifier ~= 0
			or lowState.VehicleLodFixtureSecondaryModifier ~= 1
			or lowState.VehicleLodFixtureDetailModifier ~= 1
		then
			error("LOW performance quality did not apply all visual load reductions")
		end
		for _, isolatedPlayer in isolatedPlayers do
			local frozen = isolatedFrozen[isolatedPlayer]
			local isolatedAfter = waitForCommand(sendCommand(isolatedPlayer, "ReadPerformanceQuality", {
				Profile = frozen.Profile,
				Forced = true,
				MinimumRevision = frozen.Revision,
			}), 5).Data
			if isolatedAfter.Revision ~= frozen.Revision
				or isolatedAfter.Profile ~= frozen.Profile
				or isolatedAfter.WorldWeaponQualityProfile ~= frozen.Profile
				or isolatedAfter.WeatherQualityProfile ~= frozen.Profile
				or isolatedAfter.WorldEffectQualityProfile ~= frozen.Profile
				or isolatedAfter.VehicleLodQualityProfile ~= frozen.Profile
				or isolatedAfter.WorldEffectFixtureRate ~= frozen.WorldEffectFixtureRate
				or isolatedAfter.VehicleLodFixtureCoreModifier
					~= frozen.VehicleLodFixtureCoreModifier
				or isolatedAfter.VehicleLodFixtureSecondaryModifier
					~= frozen.VehicleLodFixtureSecondaryModifier
				or isolatedAfter.VehicleLodFixtureDetailModifier
					~= frozen.VehicleLodFixtureDetailModifier
			then
				error("Performance quality override leaked between clients")
			end
		end

		local highState = waitForCommand(
			sendCommand(targetPlayer, "SetPerformanceQuality", "HIGH"),
			5
		).Data
		if highState.Profile ~= highProfile.Id
			or highState.DustRateScale ~= highProfile.DustRateScale
			or highState.WorldEffectRateScale ~= highProfile.WorldEffectRateScale
			or math.abs(numberOrInfinity(highState.WeatherEffectiveDustRate)
				- Config.Weather.ProfileById.DUST_FRONT.Dust.Rate) > 0.001
			or highState.WorldWeaponEffectiveMaxVisible ~= Config.WorldWeaponVisual.MaxVisibleRemoteWeapons
			or highState.WorldWeaponEffectiveMaxDistance ~= Config.WorldWeaponVisual.MaxRenderDistance
			or highState.WorldEffectQualityProfile ~= highProfile.Id
			or highState.WorldEffectEffectiveRateScale ~= highProfile.WorldEffectRateScale
			or math.abs(numberOrInfinity(highState.WorldEffectFixtureRate) - 100) > 0.001
			or highState.VehicleLodQualityProfile ~= highProfile.Id
			or highState.VehicleLodRefreshSeconds
				~= Config.VehicleVisualLod.ResolveProfile("HIGH").RefreshSeconds
			or highState.VehicleLodCulledScalablePartCount ~= 0
			or typeof(highState.VehicleLodVisibleScalablePartCount) ~= "number"
			or typeof(highState.VehicleLodSecondaryPartCount) ~= "number"
			or typeof(highState.VehicleLodDetailPartCount) ~= "number"
			or highState.VehicleLodVisibleScalablePartCount
				~= highState.VehicleLodSecondaryPartCount + highState.VehicleLodDetailPartCount
			or highState.VehicleLodFixtureCoreModifier ~= 0
			or highState.VehicleLodFixtureSecondaryModifier ~= 0
			or highState.VehicleLodFixtureDetailModifier ~= 0
		then
			error("HIGH performance quality restoration mismatch")
		end
		effectFixture:Destroy()
		vehicleLodFixture:Destroy()
		if not weatherService:ForceStudioWeather("CLEAR") then
			error("Performance quality did not restore clear weather")
		end
		verifyWeather("CLEAR", false)
		local restoredTarget = waitForCommand(
			sendCommand(targetPlayer, "SetPerformanceQuality", "AUTO"),
			5
		).Data
		if restoredTarget.Forced ~= false
			or not Config.PerformanceQuality.ResolveProfile(restoredTarget.Profile)
			or numberOrInfinity(restoredTarget.Revision) <= targetBeforeRevision
		then
			error("Performance quality AUTO restoration mismatch")
		end
		for _, isolatedPlayer in isolatedPlayers do
			local restored = waitForCommand(
				sendCommand(isolatedPlayer, "SetPerformanceQuality", "AUTO"),
				5
			).Data
			if restored.Forced ~= false or not Config.PerformanceQuality.ResolveProfile(restored.Profile) then
				error("Isolated performance quality AUTO restoration mismatch")
			end
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] performance_quality adaptive_isolated vehicle_visual_lod_profile_distance")
	end

	runPerformanceQualityStage()

	local function runMovementIntegrityStage()
		testFolder:SetAttribute("Stage", "MOVEMENT_INTEGRITY")
		local service = MovementIntegrityServiceModule.GetStudioTestInstance()
		if not service then
			error("MovementIntegrityService Studio test instance missing")
		end
		if Config.MovementIntegrity.Mode ~= "SERVER_CORRECTION"
			or Config.MovementIntegrity.PenaltyMode ~= "NONE"
			or Config.MovementIntegrity.Version ~= 25
			or Config.MovementIntegrity.RootPhysicsPolicyVersion ~= 1
			or typeof(Config.MovementIntegrity.ResolveRootPhysicsState) ~= "function"
			or Config.MovementIntegrity.CorrectionLifecyclePolicyVersion ~= 1
			or table.concat(Config.MovementIntegrity.CorrectionLifecycleEventOrder, ",")
				~= "CHARACTER_RESET,ROUND_CHANGED"
			or Config.MovementIntegrity.NetworkOwnershipPolicyVersion ~= 1
			or Config.MovementIntegrity.HorizontalVelocityPolicyVersion ~= 1
			or Config.MovementIntegrity.HorizontalVelocityMultiplier ~= 1.75
			or Config.MovementIntegrity.HorizontalVelocitySlackStudsPerSecond ~= 4
			or Config.MovementIntegrity.HorizontalBudgetPolicyVersion ~= 1
			or Config.MovementIntegrity.HorizontalBudgetMode ~= "TOKEN_BUCKET_SOFT3"
			or Config.MovementIntegrity.HorizontalBudgetMultiplier ~= 1.75
			or Config.MovementIntegrity.HorizontalBudgetSlackStudsPerSecond ~= 4
			or Config.MovementIntegrity.HorizontalBudgetCapacityStuds ~= 4
			or Config.MovementIntegrity.HorizontalBudgetEpsilonStuds ~= 0.05
			or Config.MovementIntegrity.VerticalDownwardPolicyVersion ~= 1
			or Config.MovementIntegrity.DownwardCorrectionPolicyVersion ~= 1
			or Config.MovementIntegrity.DownwardGravityStudsPerSecondSquared ~= 196.2
			or Config.MovementIntegrity.DownwardDistanceSlackStuds ~= 6
			or Config.MovementIntegrity.HardDownwardDistanceStuds ~= 60
			or typeof(Config.MovementIntegrity.ResolveDownwardSample) ~= "function"
			or Config.MovementIntegrity.MixedChannelRequiredSamples ~= 4
			or Config.MovementIntegrity.MixedChannelObservationWindowSeconds ~= 1.25
			or Config.MovementIntegrity.IntermittentRequiredSuspiciousSamples ~= 3
			or Config.MovementIntegrity.IntermittentObservationWindowSeconds ~= 1.25
			or Config.MovementIntegrity.HardLockCorrectionCount ~= 5
			or gameState:GetAttribute("MovementIntegrityServiceReady") ~= true
			or gameState:GetAttribute("MovementIntegrityVersion") ~= Config.MovementIntegrity.Version
			or gameState:GetAttribute("MovementIntegrityMixedChannelReady") ~= true
			or gameState:GetAttribute("MovementIntegrityMixedChannelRequiredSamples")
				~= Config.MovementIntegrity.MixedChannelRequiredSamples
			or gameState:GetAttribute("MovementIntegrityMixedChannelWindowSeconds")
				~= Config.MovementIntegrity.MixedChannelObservationWindowSeconds
			or typeof(gameState:GetAttribute("MovementIntegrityMixedIncidentTotal")) ~= "number"
			or gameState:GetAttribute("MovementIntegrityIntermittentReady") ~= true
			or gameState:GetAttribute("MovementIntegrityIntermittentRequiredSamples")
				~= Config.MovementIntegrity.IntermittentRequiredSuspiciousSamples
			or gameState:GetAttribute("MovementIntegrityIntermittentWindowSeconds")
				~= Config.MovementIntegrity.IntermittentObservationWindowSeconds
			or typeof(
				gameState:GetAttribute("MovementIntegrityIntermittentIncidentTotal")
			) ~= "number"
			or gameState:GetAttribute("MovementIntegrityCorrectionLifecycleReady") ~= true
			or gameState:GetAttribute("MovementIntegrityCorrectionLifecyclePolicyVersion")
				~= Config.MovementIntegrity.CorrectionLifecyclePolicyVersion
			or gameState:GetAttribute("MovementIntegrityBurstLockThreshold")
				~= Config.MovementIntegrity.HardLockCorrectionCount
			or gameState:GetAttribute("MovementIntegrityHardCorrectionWindowSeconds")
				~= Config.MovementIntegrity.HardCorrectionWindowSeconds
			or typeof(gameState:GetAttribute("MovementIntegrityBurstLockTotal")) ~= "number"
			or gameState:GetAttribute("MovementIntegrityNetworkOwnershipReady") ~= true
			or gameState:GetAttribute("MovementIntegrityDownwardReady") ~= true
			or gameState:GetAttribute("MovementIntegrityDownwardPolicyVersion")
				~= Config.MovementIntegrity.VerticalDownwardPolicyVersion
			or gameState:GetAttribute("MovementIntegrityDownwardCorrectionReady") ~= true
			or gameState:GetAttribute("MovementIntegrityDownwardCorrectionPolicyVersion")
				~= Config.MovementIntegrity.DownwardCorrectionPolicyVersion
			or gameState:GetAttribute("MovementIntegrityDownwardGravity")
				~= Config.MovementIntegrity.DownwardGravityStudsPerSecondSquared
			or gameState:GetAttribute("MovementIntegrityDownwardDistanceSlack")
				~= Config.MovementIntegrity.DownwardDistanceSlackStuds
			or gameState:GetAttribute("MovementIntegrityDownwardHardDistance")
				~= Config.MovementIntegrity.HardDownwardDistanceStuds
			or gameState:GetAttribute("MovementIntegrityNetworkOwnershipPolicyVersion")
				~= Config.MovementIntegrity.NetworkOwnershipPolicyVersion
			or typeof(
				gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal")
			) ~= "number"
			or typeof(
				gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal")
			) ~= "number"
			or typeof(
				gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")
			) ~= "number"
			or gameState:GetAttribute("MovementIntegrityRootPhysicsReady") ~= true
			or gameState:GetAttribute("MovementIntegrityRootPhysicsPolicyVersion")
				~= Config.MovementIntegrity.RootPhysicsPolicyVersion
			or typeof(
				gameState:GetAttribute("MovementIntegrityRootAnchoredDetectionTotal")
			) ~= "number"
			or typeof(
				gameState:GetAttribute("MovementIntegrityRootAnchoredRepairTotal")
			) ~= "number"
			or typeof(
				gameState:GetAttribute("MovementIntegrityRootAnchoredRepairFailureTotal")
			) ~= "number"
			or gameState:GetAttribute("MovementIntegrityHorizontalVelocityReady") ~= true
			or gameState:GetAttribute("MovementIntegrityHorizontalVelocityPolicyVersion")
				~= Config.MovementIntegrity.HorizontalVelocityPolicyVersion
			or gameState:GetAttribute("MovementIntegrityHorizontalVelocityMultiplier")
				~= Config.MovementIntegrity.HorizontalVelocityMultiplier
			or gameState:GetAttribute("MovementIntegrityHorizontalVelocitySlack")
				~= Config.MovementIntegrity.HorizontalVelocitySlackStudsPerSecond
			or typeof(
				gameState:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSampleTotal")
			) ~= "number"
			or typeof(
				gameState:GetAttribute("MovementIntegrityHorizontalVelocityIncidentTotal")
			) ~= "number"
			or gameState:GetAttribute("MovementIntegrityHorizontalBudgetReady") ~= true
			or gameState:GetAttribute("MovementIntegrityHorizontalBudgetPolicyVersion")
				~= Config.MovementIntegrity.HorizontalBudgetPolicyVersion
			or gameState:GetAttribute("MovementIntegrityHorizontalBudgetMode")
				~= Config.MovementIntegrity.HorizontalBudgetMode
			or gameState:GetAttribute("MovementIntegrityHorizontalBudgetCapacity")
				~= Config.MovementIntegrity.HorizontalBudgetCapacityStuds
			or gameState:GetAttribute("MovementIntegrityHorizontalBudgetMultiplier")
				~= Config.MovementIntegrity.HorizontalBudgetMultiplier
			or gameState:GetAttribute("MovementIntegrityHorizontalBudgetSlack")
				~= Config.MovementIntegrity.HorizontalBudgetSlackStudsPerSecond
			or typeof(
				gameState:GetAttribute("MovementIntegrityHorizontalBudgetSuspiciousSampleTotal")
			) ~= "number"
			or typeof(
				gameState:GetAttribute("MovementIntegrityHorizontalBudgetIncidentTotal")
			) ~= "number"
		then
			error("Movement integrity service contract mismatch")
		end
		local targetPlayer = playersByTeam[1]
		local gracePlayer = playersByTeam[2]
		local isolatedPlayer = playersByTeam[3]
		if not service:GrantGrace(targetPlayer, "STUDIO_TEST", 1.5)
			or not service:GrantGrace(gracePlayer, "STUDIO_TEST", 1.5)
			or not service:GrantGrace(isolatedPlayer, "STUDIO_TEST", 1.5)
		then
			error("Movement integrity Studio grace rejected")
		end
		stageAll()
		local baselines = waitUntil("movement integrity isolated baselines", 4, function()
			local target = service:GetSnapshot(targetPlayer)
			local grace = service:GetSnapshot(gracePlayer)
			local isolated = service:GetSnapshot(isolatedPlayer)
			return if target and grace and isolated
				and target.HasBaseline and grace.HasBaseline and isolated.HasBaseline
				and target.SafeReady and grace.SafeReady and isolated.SafeReady
				and target.GameplayEligible and grace.GameplayEligible and isolated.GameplayEligible
				and not target.HardLocked and not grace.HardLocked and not isolated.HardLocked
				and not target.BurstLocked and not grace.BurstLocked and not isolated.BurstLocked
				and typeof(target.CorrectionLifecycleSerial) == "number"
				and typeof(grace.CorrectionLifecycleSerial) == "number"
				and typeof(isolated.CorrectionLifecycleSerial) == "number"
				and typeof(target.CorrectionWindowStartedAt) == "number"
				and typeof(grace.CorrectionWindowStartedAt) == "number"
				and typeof(isolated.CorrectionWindowStartedAt) == "number"
				and typeof(target.HardCorrectionWindowStartedAt) == "number"
				and typeof(grace.HardCorrectionWindowStartedAt) == "number"
				and typeof(isolated.HardCorrectionWindowStartedAt) == "number"
				and typeof(target.CorrectionLifecycleCode) == "string"
				and typeof(grace.CorrectionLifecycleCode) == "string"
				and typeof(isolated.CorrectionLifecycleCode) == "string"
				and target.InIncident ~= true and grace.InIncident ~= true and isolated.InIncident ~= true
				and target.Status ~= "GRACE" and grace.Status ~= "GRACE" and isolated.Status ~= "GRACE"
			then { Target = target, Grace = grace, Isolated = isolated } else nil
		end)
		local character = targetPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not root or not root:IsA("BasePart") then
			error("Movement integrity test character missing")
		end
		root.Anchored = false
		waitUntil("movement integrity automatic network ownership baseline", 3, function()
			local snapshot = service:GetSnapshot(targetPlayer)
			local canRead, canSet = pcall(function()
				local allowed = root:CanSetNetworkOwnership()
				return allowed
			end)
			local ownershipRead, automatic = pcall(function()
				return root:GetNetworkOwnershipAuto()
			end)
			return snapshot
				and snapshot.HasBaseline
				and snapshot.SafeReady
				and snapshot.GameplayEligible
				and snapshot.NetworkOwnershipMode == "AUTO"
				and canRead
				and canSet == true
				and ownershipRead
				and automatic == true
		end)
		local originalPivot = character:GetPivot()
		local originalPosition = root.Position
		local horizontalIncidentTotalBefore = tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0
		local horizontalCorrectionTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityCorrectionTotal")
		) or 0
		local ownershipClaimTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal")
		) or 0
		local ownershipReleaseTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal")
		) or 0
		local ownershipFailureTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")
		) or 0
		character:PivotTo(originalPivot + Vector3.new(80, 0, 0))
		local incident = waitUntil("movement integrity hard correction", 3, function()
			local snapshot = service:GetSnapshot(targetPlayer)
			local ownershipRead, serverOwned = pcall(function()
				return root:GetNetworkOwnershipAuto() == false and root:GetNetworkOwner() == nil
			end)
			return if snapshot
				and snapshot.IncidentSerial == baselines.Target.IncidentSerial + 1
				and snapshot.IncidentCode == "HARD_SPEED"
				and snapshot.IncidentChannel == "HORIZONTAL"
				and snapshot.CorrectionSerial == baselines.Target.CorrectionSerial + 1
				and snapshot.LastCorrectionAction == "CORRECT"
				and snapshot.LastCorrectionCode == "HARD_SPEED"
				and snapshot.LastCorrectionChannel == "HORIZONTAL"
				and snapshot.NetworkOwnershipMode == "SERVER"
				and snapshot.NetworkOwnershipReason == "CORRECTION_QUARANTINE"
				and snapshot.NetworkOwnershipSerial > baselines.Target.NetworkOwnershipSerial
				and ownershipRead
				and serverOwned
			then snapshot else nil
		end)
		local displacedRoot = character:FindFirstChild("HumanoidRootPart")
		if not displacedRoot
			or not displacedRoot:IsA("BasePart")
			or (Vector3.new(displacedRoot.Position.X, 0, displacedRoot.Position.Z)
				- Vector3.new(originalPosition.X, 0, originalPosition.Z)).Magnitude > 3
		then
			error("Hard horizontal movement was not corrected to the safe anchor")
		end
		local graceAfterHorizontal = service:GetSnapshot(gracePlayer)
		local isolatedAfter = service:GetSnapshot(isolatedPlayer)
		if not graceAfterHorizontal
			or not isolatedAfter
			or graceAfterHorizontal.IncidentSerial ~= baselines.Grace.IncidentSerial
			or graceAfterHorizontal.SuspiciousSamples ~= baselines.Grace.SuspiciousSamples
			or isolatedAfter.IncidentSerial ~= baselines.Isolated.IncidentSerial
			or isolatedAfter.SuspiciousSamples ~= baselines.Isolated.SuspiciousSamples
		then
			error("Movement integrity evidence leaked between players")
		end
		if (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= horizontalIncidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= horizontalCorrectionTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipClaimTotal")) or 0)
				~= ownershipClaimTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")) or 0)
				~= ownershipFailureTotalBefore
			or incident.IncidentObservedSpeed <= incident.IncidentAllowedSpeed
		then
			error("Movement integrity correction or server-ownership lease telemetry mismatch")
		end
		local horizontalRecovered = waitUntil("movement integrity recovery", 3, function()
			local snapshot = service:GetSnapshot(targetPlayer)
			local ownershipRead, automatic = pcall(function()
				return root:GetNetworkOwnershipAuto()
			end)
			return if snapshot
				and snapshot.HasBaseline
				and snapshot.InIncident ~= true
				and snapshot.Score == 0
				and snapshot.Status ~= "GRACE"
				and snapshot.IncidentSerial == baselines.Target.IncidentSerial + 1
				and snapshot.CorrectionSerial == baselines.Target.CorrectionSerial + 1
				and snapshot.GameplayEligible == true
				and snapshot.NetworkOwnershipMode == "AUTO"
				and snapshot.NetworkOwnershipReason == "CLEAR"
				and snapshot.NetworkOwnershipSerial > incident.NetworkOwnershipSerial
				and ownershipRead
				and automatic == true
			then snapshot else nil
		end)
		if (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipReleaseTotal")) or 0)
				~= ownershipReleaseTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityNetworkOwnershipFailureTotal")) or 0)
				~= ownershipFailureTotalBefore
		then
			error("Movement integrity automatic network-ownership restoration mismatch")
		end
		local targetReplication = waitForCommand(sendCommand(targetPlayer, "ReadMovementIntegrity", {
			CorrectionSerial = baselines.Target.CorrectionSerial + 1,
			CorrectionWindowCount = 1,
			HardCorrectionWindowCount = 1,
			LastCorrectionAction = "CORRECT",
			GameplayEligible = true,
			HardLocked = false,
			NetworkOwnershipMode = "AUTO",
			NetworkOwnershipReason = "CLEAR",
		}), 5).Data
		local graceReplication = waitForCommand(sendCommand(gracePlayer, "ReadMovementIntegrity", {
			CorrectionSerial = baselines.Grace.CorrectionSerial,
		}), 5).Data
		local isolatedReplication = waitForCommand(sendCommand(isolatedPlayer, "ReadMovementIntegrity", {
			CorrectionSerial = baselines.Isolated.CorrectionSerial,
		}), 5).Data
		if targetReplication.LastCorrectionCode ~= "HARD_SPEED"
			or targetReplication.LastCorrectionChannel ~= "HORIZONTAL"
			or graceReplication.CorrectionWindowCount ~= baselines.Grace.CorrectionWindowCount
			or isolatedReplication.CorrectionWindowCount ~= baselines.Isolated.CorrectionWindowCount
		then
			error("Movement integrity correction replication was not player-isolated")
		end
		local verticalBaselines = waitUntil("movement integrity vertical baselines", 2, function()
			local grace = service:GetSnapshot(gracePlayer)
			local isolated = service:GetSnapshot(isolatedPlayer)
			return if grace and isolated
				and grace.HasBaseline and isolated.HasBaseline
				and grace.InIncident ~= true and isolated.InIncident ~= true
				and grace.Status ~= "GRACE" and isolated.Status ~= "GRACE"
			then { Target = horizontalRecovered, Grace = grace, Isolated = isolated } else nil
		end)
		local graceCharacter = gracePlayer.Character
		local graceRoot = graceCharacter and graceCharacter:FindFirstChild("HumanoidRootPart")
		local isolatedCharacter = isolatedPlayer.Character
		local isolatedRoot = isolatedCharacter and isolatedCharacter:FindFirstChild("HumanoidRootPart")
		if not graceCharacter
			or not graceRoot
			or not graceRoot:IsA("BasePart")
			or not isolatedCharacter
			or not isolatedRoot
			or not isolatedRoot:IsA("BasePart")
		then
			error("Movement integrity vertical test character missing")
		end
		local verticalTargetPivot = character:GetPivot()
		local verticalGracePivot = graceCharacter:GetPivot()
		local verticalIsolatedPivot = isolatedCharacter:GetPivot()
		local targetVerticalOrigin = root.Position.Y
		local graceVerticalOrigin = graceRoot.Position.Y
		local verticalIncidentTotalBefore = tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0
		local verticalCorrectionTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityCorrectionTotal")
		) or 0
		local verticalChannelTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityVerticalIncidentTotal")
		) or 0
		if not service:GrantGrace(gracePlayer, "STUDIO_TEST", 1.5) then
			error("Movement integrity vertical grace rejected")
		end
		character:PivotTo(verticalTargetPivot + Vector3.new(0, 80, 0))
		graceCharacter:PivotTo(verticalGracePivot + Vector3.new(0, 80, 0))
		local verticalEvidence = waitUntil("movement integrity vertical observation", 3, function()
			local target = service:GetSnapshot(targetPlayer)
			local grace = service:GetSnapshot(gracePlayer)
			return if target and grace
				and target.IncidentSerial == verticalBaselines.Target.IncidentSerial + 1
				and target.IncidentCode == "HARD_VERTICAL_RISE"
				and target.IncidentChannel == "VERTICAL"
				and target.CorrectionSerial == verticalBaselines.Target.CorrectionSerial + 1
				and target.CorrectionWindowCount == 2
				and target.LastCorrectionAction == "CORRECT"
				and target.LastCorrectionChannel == "VERTICAL"
				and grace.HasBaseline
				and grace.Status == "GRACE"
				and grace.GraceReason == "STUDIO_TEST"
			then { Target = target, Grace = grace } else nil
		end)
		task.wait(Config.MovementIntegrity.SampleIntervalSeconds + 0.1)
		if math.abs(root.Position.Y - targetVerticalOrigin) > 3
			or math.abs(graceRoot.Position.Y - (graceVerticalOrigin + 80)) > 3
		then
			error("Hard vertical movement correction or Studio-only grace mismatch")
		end
		local verticalIsolatedAfter = service:GetSnapshot(isolatedPlayer)
		if verticalEvidence.Grace.IncidentSerial ~= verticalBaselines.Grace.IncidentSerial
			or not verticalIsolatedAfter
			or verticalIsolatedAfter.IncidentSerial ~= verticalBaselines.Isolated.IncidentSerial
			or verticalIsolatedAfter.SuspiciousSamples ~= verticalBaselines.Isolated.SuspiciousSamples
		then
			error("Vertical movement integrity evidence leaked between players")
		end
		if (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= verticalIncidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= verticalCorrectionTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityVerticalIncidentTotal")) or 0)
				~= verticalChannelTotalBefore + 1
			or verticalEvidence.Target.IncidentObservedSpeed <= verticalEvidence.Target.IncidentAllowedSpeed
		then
			error("Movement integrity vertical telemetry did not record exactly one hard correction")
		end
		if not service:GrantGrace(targetPlayer, "STUDIO_TEST", 1.25)
			or not service:GrantGrace(gracePlayer, "STUDIO_TEST", 1.25)
			or not service:GrantGrace(isolatedPlayer, "STUDIO_TEST", 1.25)
		then
			error("Movement integrity vertical recovery grace rejected")
		end
		character:PivotTo(verticalTargetPivot)
		graceCharacter:PivotTo(verticalGracePivot)
		isolatedCharacter:PivotTo(verticalIsolatedPivot)
		waitUntil("movement integrity vertical recovery", 2, function()
			local target = service:GetSnapshot(targetPlayer)
			local grace = service:GetSnapshot(gracePlayer)
			local isolated = service:GetSnapshot(isolatedPlayer)
			return target and grace and isolated
				and target.HasBaseline and grace.HasBaseline and isolated.HasBaseline
				and target.InIncident ~= true and grace.InIncident ~= true and isolated.InIncident ~= true
				and target.Score == 0 and grace.Score == 0 and isolated.Score == 0
				and target.IncidentSerial == verticalBaselines.Target.IncidentSerial + 1
				and target.CorrectionSerial == verticalBaselines.Target.CorrectionSerial + 1
				and grace.IncidentSerial == verticalBaselines.Grace.IncidentSerial
				and isolated.IncidentSerial == verticalBaselines.Isolated.IncidentSerial
		end)

		runMovementDownwardCorrectionStage(
			service,
			gameState,
			targetPlayer,
			isolatedPlayer,
			gracePlayer
		)

		do
		local sustainedBaselines = waitUntil("movement integrity sustained soft baseline", 3, function()
			local target = service:GetSnapshot(targetPlayer)
			local grace = service:GetSnapshot(gracePlayer)
			local isolated = service:GetSnapshot(isolatedPlayer)
			return if target and grace and isolated
				and isolated.HasBaseline
				and isolated.SafeReady
				and isolated.GameplayEligible
				and not isolated.HardLocked
				and not isolated.InIncident
				and isolated.Consecutive == 0
			then { Target = target, Grace = grace, Isolated = isolated } else nil
		end)
		local sustainedPivot = isolatedCharacter:GetPivot()
		local sustainedOrigin = isolatedRoot.Position
		local sustainedCredits = isolatedPlayer:GetAttribute("Credits")
		local sustainedKills = isolatedPlayer:GetAttribute("Kills")
		local sustainedDeaths = isolatedPlayer:GetAttribute("Deaths")
		local sustainedHumanoid = isolatedCharacter:FindFirstChildOfClass("Humanoid")
		local sustainedHealth = sustainedHumanoid and sustainedHumanoid.Health or 0
		local sustainedIncidentTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityIncidentTotal")
		) or 0
		local sustainedCorrectionTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityCorrectionTotal")
		) or 0
		for sampleIndex = 1, Config.MovementIntegrity.RequiredConsecutiveSamples do
			isolatedCharacter:PivotTo(sustainedPivot + Vector3.new(24 * sampleIndex, 0, 0))
			if sampleIndex < Config.MovementIntegrity.RequiredConsecutiveSamples then
				waitUntil("movement integrity sustained soft sample " .. sampleIndex, 2, function()
					local snapshot = service:GetSnapshot(isolatedPlayer)
					return snapshot
						and snapshot.IncidentSerial == sustainedBaselines.Isolated.IncidentSerial
						and snapshot.CorrectionSerial == sustainedBaselines.Isolated.CorrectionSerial
						and snapshot.Consecutive == sampleIndex
						and snapshot.LastChannel == "HORIZONTAL"
						and snapshot.LastCode == "SPEED"
						and snapshot.SuspiciousSamples
							== sustainedBaselines.Isolated.SuspiciousSamples + sampleIndex
				end)
			end
		end
		local sustainedCorrection = waitUntil("movement integrity sustained soft correction", 3, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			return if snapshot
				and snapshot.IncidentSerial == sustainedBaselines.Isolated.IncidentSerial + 1
				and snapshot.IncidentCode == "SPEED"
				and snapshot.IncidentChannel == "HORIZONTAL"
				and snapshot.CorrectionSerial == sustainedBaselines.Isolated.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount == sustainedBaselines.Isolated.CorrectionWindowCount + 1
				and snapshot.LastCorrectionAction == "CORRECT"
				and snapshot.LastCorrectionCode == "SPEED"
				and snapshot.LastCorrectionChannel == "HORIZONTAL"
				and snapshot.SuspiciousSamples
					== sustainedBaselines.Isolated.SuspiciousSamples
						+ Config.MovementIntegrity.RequiredConsecutiveSamples
			then snapshot else nil
		end)
		local targetAfterSustained = service:GetSnapshot(targetPlayer)
		local graceAfterSustained = service:GetSnapshot(gracePlayer)
		if (Vector3.new(isolatedRoot.Position.X, 0, isolatedRoot.Position.Z)
				- Vector3.new(sustainedOrigin.X, 0, sustainedOrigin.Z)).Magnitude > 3
			or sustainedCorrection.IncidentObservedSpeed <= sustainedCorrection.IncidentAllowedSpeed
			or not targetAfterSustained
			or not graceAfterSustained
			or targetAfterSustained.IncidentSerial ~= sustainedBaselines.Target.IncidentSerial
			or graceAfterSustained.IncidentSerial ~= sustainedBaselines.Grace.IncidentSerial
			or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= sustainedIncidentTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= sustainedCorrectionTotalBefore + 1
			or isolatedPlayer:GetAttribute("Credits") ~= sustainedCredits
			or isolatedPlayer:GetAttribute("Kills") ~= sustainedKills
			or isolatedPlayer:GetAttribute("Deaths") ~= sustainedDeaths
			or (sustainedHumanoid and sustainedHumanoid.Health or 0) ~= sustainedHealth
			or sustainedCorrection.PenaltyMode ~= "NONE"
		then
			error("Sustained soft movement was not corrected in isolation")
		end
		waitUntil("movement integrity sustained soft recovery", 3, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			return snapshot
				and snapshot.HasBaseline
				and snapshot.SafeReady
				and snapshot.GameplayEligible
				and not snapshot.HardLocked
				and not snapshot.InIncident
				and snapshot.CorrectionSerial == sustainedBaselines.Isolated.CorrectionSerial + 1
		end)
		end

		runMovementMixedChannelStage(
			service,
			gameState,
			targetPlayer,
			gracePlayer,
			isolatedPlayer,
			isolatedCharacter,
			isolatedRoot
		)
		runMovementIntermittentStage(
			service,
			gameState,
			targetPlayer,
			gracePlayer,
			isolatedPlayer,
			isolatedCharacter,
			isolatedRoot
		)

		local wallFixture = Instance.new("Folder")
		wallFixture.Name = "MovementIntegrityWallFixture"
		wallFixture.Parent = Workspace
		local wallOriginalPivots = {
			[targetPlayer] = character:GetPivot(),
			[gracePlayer] = graceCharacter:GetPivot(),
			[isolatedPlayer] = isolatedCharacter:GetPivot(),
		}
		local wallTargetIncidentSerial = nil
		local wallGraceIncidentSerial = nil
		local wallIsolatedIncidentSerial = nil
		local wallStageOk, wallStageFailure = xpcall(function()
			if not service:GrantGrace(targetPlayer, "STUDIO_TEST", 1.5)
				or not service:GrantGrace(gracePlayer, "STUDIO_TEST", 1.5)
				or not service:GrantGrace(isolatedPlayer, "STUDIO_TEST", 1.5)
			then
				error("Movement integrity wall staging grace rejected")
			end
			local wallPositions = {
				[targetPlayer] = Vector3.new(-4, 305, -48),
				[gracePlayer] = Vector3.new(-4, 305, -32),
				[isolatedPlayer] = Vector3.new(-4, 305, -16),
			}
			local wallCharacters = {}
			local wallRoots = {}
			for _, wallPlayer in { targetPlayer, gracePlayer, isolatedPlayer } do
				local position = wallPositions[wallPlayer]
				local wallCharacter, _, wallRoot = positionPlayer(
					wallPlayer,
					position,
					position + Vector3.new(10, 0, 0),
					true
				)
				wallCharacters[wallPlayer] = wallCharacter
				wallRoots[wallPlayer] = wallRoot
			end

			local minimumRootY = math.min(
				wallRoots[targetPlayer].Position.Y,
				wallRoots[gracePlayer].Position.Y,
				wallRoots[isolatedPlayer].Position.Y
			)
			local wallFloor = Instance.new("Part")
			wallFloor.Name = "Ground"
			wallFloor.Size = Vector3.new(24, 1, 48)
			wallFloor.CFrame = CFrame.new(0, minimumRootY - 3.5, -32)
			wallFloor.Anchored = true
			wallFloor.CanCollide = true
			wallFloor.CanTouch = false
			wallFloor.CanQuery = true
			wallFloor.Transparency = 1
			wallFloor.Parent = wallFixture
			for _, wallPlayer in { targetPlayer, gracePlayer, isolatedPlayer } do
				wallRoots[wallPlayer].Anchored = false
			end
			task.wait(0.3)

			local targetStartPivot = wallCharacters[targetPlayer]:GetPivot()
			local graceStartPivot = wallCharacters[gracePlayer]:GetPivot()
			local isolatedStartPivot = wallCharacters[isolatedPlayer]:GetPivot()
			local targetStart = wallRoots[targetPlayer].Position
			local graceStart = wallRoots[gracePlayer].Position
			local isolatedStart = wallRoots[isolatedPlayer].Position
			local function createWall(name, x, z)
				local wall = Instance.new("Part")
				wall.Name = name
				wall.Size = Vector3.new(0.5, 10, 8)
				wall.CFrame = CFrame.new(x, targetStart.Y, z)
				wall.Anchored = true
				wall.CanCollide = true
				wall.CanTouch = false
				wall.CanQuery = true
				wall.Transparency = 1
				wall.Parent = wallFixture
				return wall
			end
			local firstWall = createWall("SolidWallA", targetStart.X + 2, targetStart.Z)
			local secondWall = createWall("SolidWallB", targetStart.X + 6, targetStart.Z)
			local destructibleWall = createWall(
				"ExcludedDestructibleWall",
				graceStart.X + 2,
				graceStart.Z
			)
			destructibleWall:SetAttribute("DestructibleId", "STUDIO_TEST")
			local dynamicWall = createWall("ExcludedDynamicWall", graceStart.X + 6, graceStart.Z)
			dynamicWall:SetAttribute("MovementIntegrityDynamicObstacle", true)
			local slowWall = createWall("SolidSlowWall", isolatedStart.X + 2, isolatedStart.Z)
			for _, descendant in wallCharacters[isolatedPlayer]:GetDescendants() do
				if descendant:IsA("BasePart") then
					local noCollision = Instance.new("NoCollisionConstraint")
					noCollision.Name = "SlowWallNoclipFixture"
					noCollision.Part0 = slowWall
					noCollision.Part1 = descendant
					noCollision.Parent = wallFixture
				end
			end
			local fixtureParams = RaycastParams.new()
			fixtureParams.FilterType = Enum.RaycastFilterType.Include
			fixtureParams.FilterDescendantsInstances = { wallFixture }
			fixtureParams.IgnoreWater = true
			fixtureParams.RespectCanCollide = true
			for _, offsetY in Config.MovementIntegrity.WallProbeOffsets do
				local offset = Vector3.new(0, offsetY, 0)
				local firstHit = Workspace:Raycast(targetStart + offset, Vector3.new(4, 0, 0), fixtureParams)
				local firstReverse = Workspace:Raycast(
					targetStart + offset + Vector3.new(4, 0, 0),
					Vector3.new(-4, 0, 0),
					fixtureParams
				)
				local secondHit = Workspace:Raycast(
					targetStart + offset + Vector3.new(4, 0, 0),
					Vector3.new(4, 0, 0),
					fixtureParams
				)
				local secondReverse = Workspace:Raycast(
					targetStart + offset + Vector3.new(8, 0, 0),
					Vector3.new(-4, 0, 0),
					fixtureParams
				)
				local clearHit = Workspace:Raycast(graceStart + offset, Vector3.new(8, 0, 0), fixtureParams)
				local clearReverse = Workspace:Raycast(
					graceStart + offset + Vector3.new(8, 0, 0),
					Vector3.new(-8, 0, 0),
					fixtureParams
				)
				local slowHit = Workspace:Raycast(
					isolatedStart + offset,
					Vector3.new(4, 0, 0),
					fixtureParams
				)
				local slowReverse = Workspace:Raycast(
					isolatedStart + offset + Vector3.new(4, 0, 0),
					Vector3.new(-4, 0, 0),
					fixtureParams
				)
				if not firstHit
					or firstHit.Instance ~= firstWall
					or not firstReverse
					or firstReverse.Instance ~= firstWall
					or not secondHit
					or secondHit.Instance ~= secondWall
					or not secondReverse
					or secondReverse.Instance ~= secondWall
					or not clearHit
					or clearHit.Instance ~= destructibleWall
					or not clearReverse
					or clearReverse.Instance ~= dynamicWall
					or not slowHit
					or slowHit.Instance ~= slowWall
					or not slowReverse
					or slowReverse.Instance ~= slowWall
				then
					error("Movement integrity wall fixture preflight failed")
				end
			end

			local wallBaselines = waitUntil("movement integrity wall grounded baselines", 4, function()
				local target = service:GetSnapshot(targetPlayer)
				local grace = service:GetSnapshot(gracePlayer)
				local isolated = service:GetSnapshot(isolatedPlayer)
				return if target and grace and isolated
					and target.HasBaseline and grace.HasBaseline and isolated.HasBaseline
					and target.HasGroundedBaseline and grace.HasGroundedBaseline and isolated.HasGroundedBaseline
					and target.AirborneSeconds == 0 and grace.AirborneSeconds == 0 and isolated.AirborneSeconds == 0
					and target.InIncident ~= true and grace.InIncident ~= true and isolated.InIncident ~= true
					and target.Status ~= "GRACE" and grace.Status ~= "GRACE" and isolated.Status ~= "GRACE"
				then { Target = target, Grace = grace, Isolated = isolated } else nil
			end)
			local incidentTotalBefore = tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0
			local correctionTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityCorrectionTotal")
			) or 0
			local wallIncidentTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityWallIncidentTotal")
			) or 0
			local wallEscalatedTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
			) or 0
			local wallSuspiciousTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityWallSuspiciousSampleTotal")
			) or 0

			wallCharacters[targetPlayer]:PivotTo(targetStartPivot + Vector3.new(4, 0, 0))
			wallCharacters[gracePlayer]:PivotTo(graceStartPivot + Vector3.new(4, 0, 0))
			local firstObservation = waitUntil("movement integrity first wall observation", 3, function()
				local snapshot = service:GetSnapshot(targetPlayer)
				return if snapshot
					and snapshot.WallEvidenceCount == 1
					and snapshot.WallSuspiciousSamples == wallBaselines.Target.WallSuspiciousSamples + 1
					and snapshot.IncidentSerial == wallBaselines.Target.IncidentSerial
					and snapshot.LastChannel == "WALL"
					and snapshot.WallObstacleName == firstWall.Name
				then snapshot else nil
			end)
			local graceAfterFirst = service:GetSnapshot(gracePlayer)
			local isolatedAfterFirst = service:GetSnapshot(isolatedPlayer)
			if firstObservation.WallProbeHitCount < Config.MovementIntegrity.WallRequiredProbeCount
				or not graceAfterFirst
				or not isolatedAfterFirst
				or graceAfterFirst.WallSuspiciousSamples ~= wallBaselines.Grace.WallSuspiciousSamples
				or graceAfterFirst.WallEvidenceCount ~= 0
				or isolatedAfterFirst.WallSuspiciousSamples ~= wallBaselines.Isolated.WallSuspiciousSamples
				or isolatedAfterFirst.WallEvidenceCount ~= 0
				or (tonumber(gameState:GetAttribute("MovementIntegrityWallSuspiciousSampleTotal")) or 0)
					~= wallSuspiciousTotalBefore + 1
				or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0) ~= incidentTotalBefore
			then
				error("Movement integrity first wall observation was not isolated")
			end

			wallCharacters[targetPlayer]:PivotTo(targetStartPivot + Vector3.new(8, 0, 0))
			wallCharacters[gracePlayer]:PivotTo(graceStartPivot + Vector3.new(8, 0, 0))
			local differentObstacleObservation = waitUntil(
				"movement integrity different wall isolation",
				3,
				function()
					local snapshot = service:GetSnapshot(targetPlayer)
					return if snapshot
						and snapshot.WallEvidenceCount == 1
						and snapshot.IncidentSerial == wallBaselines.Target.IncidentSerial
						and snapshot.CorrectionSerial == wallBaselines.Target.CorrectionSerial
						and snapshot.WallSuspiciousSamples == wallBaselines.Target.WallSuspiciousSamples + 2
						and snapshot.WallObstacleName == secondWall.Name
					then snapshot else nil
				end
			)
			if differentObstacleObservation.InIncident == true
				or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0) ~= incidentTotalBefore
				or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
					~= correctionTotalBefore
			then
				error("Different wall instances were combined into one correction incident")
			end

			wallCharacters[targetPlayer]:PivotTo(targetStartPivot + Vector3.new(4, 0, 0))
			local wallCorrection = waitUntil("movement integrity same-wall correction", 3, function()
				local snapshot = service:GetSnapshot(targetPlayer)
				return if snapshot
					and snapshot.IncidentSerial == wallBaselines.Target.IncidentSerial + 1
					and snapshot.WallIncidentSerial == wallBaselines.Target.WallIncidentSerial + 1
					and snapshot.IncidentChannel == "WALL"
					and snapshot.IncidentCode == "WALL_CROSSING_CORROBORATED"
					and snapshot.CorrectionSerial == wallBaselines.Target.CorrectionSerial + 1
					and snapshot.CorrectionWindowCount == Config.MovementIntegrity.EscalatedCorrectionCount
					and snapshot.LastCorrectionAction == "ESCALATED_CORRECT"
					and snapshot.LastCorrectionCode == "WALL_CROSSING_CORROBORATED"
					and snapshot.LastCorrectionChannel == "WALL"
					and snapshot.WallSuspiciousSamples == wallBaselines.Target.WallSuspiciousSamples + 3
					and snapshot.WallObstacleName == secondWall.Name
				then snapshot else nil
			end)
			task.wait(Config.MovementIntegrity.SampleIntervalSeconds + 0.1)
			if math.abs(wallRoots[targetPlayer].Position.X - targetStart.X) > 1
				or math.abs(wallRoots[gracePlayer].Position.X - (graceStart.X + 8)) > 1
				or wallCorrection.IncidentObservedSpeed > wallCorrection.IncidentAllowedSpeed
			then
				error("Same-wall correction missed its anchor or overlapped speed evidence")
			end
			local graceAfterWall = service:GetSnapshot(gracePlayer)
			local isolatedAfterWall = service:GetSnapshot(isolatedPlayer)
			if not graceAfterWall
				or not isolatedAfterWall
				or graceAfterWall.IncidentSerial ~= wallBaselines.Grace.IncidentSerial
				or graceAfterWall.WallIncidentSerial ~= wallBaselines.Grace.WallIncidentSerial
				or graceAfterWall.WallSuspiciousSamples ~= wallBaselines.Grace.WallSuspiciousSamples
				or isolatedAfterWall.IncidentSerial ~= wallBaselines.Isolated.IncidentSerial
				or isolatedAfterWall.WallIncidentSerial ~= wallBaselines.Isolated.WallIncidentSerial
				or isolatedAfterWall.WallSuspiciousSamples ~= wallBaselines.Isolated.WallSuspiciousSamples
				or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
					~= incidentTotalBefore + 1
				or (tonumber(gameState:GetAttribute("MovementIntegrityWallIncidentTotal")) or 0)
					~= wallIncidentTotalBefore + 1
				or (tonumber(gameState:GetAttribute("MovementIntegrityWallSuspiciousSampleTotal")) or 0)
					~= wallSuspiciousTotalBefore + 3
				or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
					~= correctionTotalBefore + 1
				or (tonumber(gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")) or 0)
					~= wallEscalatedTotalBefore + 1
			then
				error("Movement integrity same-wall correction telemetry was not isolated")
			end
			local slowBaseline = service:GetSnapshot(isolatedPlayer)
			if not slowBaseline
				or slowBaseline.WallEvidenceCount ~= 0
				or slowBaseline.IncidentSerial ~= wallBaselines.Isolated.IncidentSerial
				or slowBaseline.CorrectionSerial ~= wallBaselines.Isolated.CorrectionSerial
			then
				error("Movement integrity accumulated-wall baseline was not isolated")
			end
			local slowIncidentTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityIncidentTotal")
			) or 0
			local slowWallIncidentTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityWallIncidentTotal")
			) or 0
			local slowCorrectionTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityCorrectionTotal")
			) or 0
			local slowWallSuspiciousTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityWallSuspiciousSampleTotal")
			) or 0
			local slowObservation = nil
			local slowObservationStep = 0
			local slowStepDistance = 0.75
			if slowStepDistance >= Config.MovementIntegrity.WallMinimumDistanceStuds then
				error("Movement integrity accumulated-wall fixture is not sub-threshold")
			end
			for step = 1, 6 do
				wallCharacters[isolatedPlayer]:PivotTo(
					isolatedStartPivot + Vector3.new(step * slowStepDistance, 0, 0)
				)
				task.wait(Config.MovementIntegrity.SampleIntervalSeconds + 0.08)
				local snapshot = service:GetSnapshot(isolatedPlayer)
				if snapshot
					and snapshot.WallEvidenceCount == 1
					and snapshot.WallSuspiciousSamples == slowBaseline.WallSuspiciousSamples + 1
					and snapshot.WallObstacleName == slowWall.Name
				then
					slowObservation = snapshot
					slowObservationStep = step
					break
				end
			end
			if not slowObservation
				or slowObservationStep >= 6
				or slowObservation.WallAccumulationCode ~= "WALL_TRACE_ACCUMULATED"
				or slowObservation.WallAccumulatedDistance
					< Config.MovementIntegrity.WallMinimumDistanceStuds
				or slowObservation.WallAccumulationSeconds
					> Config.MovementIntegrity.WallAccumulationWindowSeconds
				or slowObservation.IncidentSerial ~= slowBaseline.IncidentSerial
				or slowObservation.CorrectionSerial ~= slowBaseline.CorrectionSerial
			then
				error("Sub-threshold wall crawl did not create accumulated wall evidence")
			end

			wallCharacters[isolatedPlayer]:PivotTo(
				isolatedStartPivot + Vector3.new((slowObservationStep + 1) * slowStepDistance, 0, 0)
			)
			local slowCorrection = waitUntil(
				"movement integrity accumulated slow-wall correction",
				3,
				function()
					local snapshot = service:GetSnapshot(isolatedPlayer)
					return if snapshot
						and snapshot.IncidentSerial == slowBaseline.IncidentSerial + 1
						and snapshot.WallIncidentSerial == slowBaseline.WallIncidentSerial + 1
						and snapshot.IncidentChannel == "WALL"
						and snapshot.IncidentCode == "WALL_CROSSING_CORROBORATED"
						and snapshot.CorrectionSerial == slowBaseline.CorrectionSerial + 1
						and snapshot.LastCorrectionChannel == "WALL"
						and snapshot.WallSuspiciousSamples == slowBaseline.WallSuspiciousSamples + 2
						and snapshot.WallObstacleName == slowWall.Name
					then snapshot else nil
				end
			)
			task.wait(Config.MovementIntegrity.SampleIntervalSeconds + 0.1)
			if math.abs(wallRoots[isolatedPlayer].Position.X - isolatedStart.X) > 1
				or slowCorrection.IncidentObservedSpeed > slowCorrection.IncidentAllowedSpeed
				or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
					~= slowIncidentTotalBefore + 1
				or (tonumber(gameState:GetAttribute("MovementIntegrityWallIncidentTotal")) or 0)
					~= slowWallIncidentTotalBefore + 1
				or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
					~= slowCorrectionTotalBefore + 1
				or (tonumber(gameState:GetAttribute("MovementIntegrityWallSuspiciousSampleTotal")) or 0)
					~= slowWallSuspiciousTotalBefore + 2
			then
				error("Accumulated slow-wall correction or telemetry failed")
			end
			wallTargetIncidentSerial = wallBaselines.Target.IncidentSerial + 1
			wallGraceIncidentSerial = wallBaselines.Grace.IncidentSerial
			wallIsolatedIncidentSerial = wallBaselines.Isolated.IncidentSerial + 1
		end, debug.traceback)

		service:GrantGrace(targetPlayer, "STUDIO_TEST", 1.25)
		service:GrantGrace(gracePlayer, "STUDIO_TEST", 1.25)
		service:GrantGrace(isolatedPlayer, "STUDIO_TEST", 1.25)
		wallFixture:Destroy()
		for wallPlayer, pivot in wallOriginalPivots do
			local wallCharacter = wallPlayer.Character
			if wallCharacter then
				wallCharacter:PivotTo(pivot)
			end
		end
		if not wallStageOk then
			error(wallStageFailure)
		end
		local wallRecovered = waitUntil("movement integrity wall recovery", 3, function()
			local target = service:GetSnapshot(targetPlayer)
			local grace = service:GetSnapshot(gracePlayer)
			local isolated = service:GetSnapshot(isolatedPlayer)
			return if target and grace and isolated
				and target.HasBaseline and grace.HasBaseline and isolated.HasBaseline
				and target.InIncident ~= true and grace.InIncident ~= true and isolated.InIncident ~= true
				and target.Score == 0 and grace.Score == 0 and isolated.Score == 0
				and target.WallEvidenceCount == 0 and grace.WallEvidenceCount == 0 and isolated.WallEvidenceCount == 0
				and target.IncidentSerial == wallTargetIncidentSerial
				and grace.IncidentSerial == wallGraceIncidentSerial
				and isolated.IncidentSerial == wallIsolatedIncidentSerial
			then { Target = target, Grace = grace, Isolated = isolated } else nil
		end)
		local escalationCharacter = targetPlayer.Character
		local escalationHumanoid = escalationCharacter and escalationCharacter:FindFirstChildOfClass("Humanoid")
		local escalationRoot = escalationCharacter and escalationCharacter:FindFirstChild("HumanoidRootPart")
		if not escalationCharacter
			or not escalationHumanoid
			or not escalationRoot
			or not escalationRoot:IsA("BasePart")
		then
			error("Movement integrity escalation character missing")
		end
		local escalationPivot = escalationCharacter:GetPivot()
		local escalationOrigin = escalationRoot.Position
		local escalationCredits = targetPlayer:GetAttribute("Credits")
		local escalationKills = targetPlayer:GetAttribute("Kills")
		local escalationDeaths = targetPlayer:GetAttribute("Deaths")
		local escalationHealth = escalationHumanoid.Health
		local correctionTotalBefore = tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0
		local escalatedTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
		) or 0
		escalationCharacter:PivotTo(escalationPivot + Vector3.new(80, 0, 0))
		local escalated = waitUntil("movement integrity subsequent correction escalation", 3, function()
			local snapshot = service:GetSnapshot(targetPlayer)
			return if snapshot
				and snapshot.CorrectionSerial == wallRecovered.Target.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount == wallRecovered.Target.CorrectionWindowCount + 1
				and snapshot.CorrectionWindowCount > Config.MovementIntegrity.EscalatedCorrectionCount
				and snapshot.LastCorrectionAction == "ESCALATED_CORRECT"
				and snapshot.LastCorrectionCode == "HARD_SPEED"
				and snapshot.LastCorrectionChannel == "HORIZONTAL"
			then snapshot else nil
		end)
		if (Vector3.new(escalationRoot.Position.X, 0, escalationRoot.Position.Z)
				- Vector3.new(escalationOrigin.X, 0, escalationOrigin.Z)).Magnitude > 3
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= correctionTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")) or 0)
				~= escalatedTotalBefore + 1
			or targetPlayer:GetAttribute("Credits") ~= escalationCredits
			or targetPlayer:GetAttribute("Kills") ~= escalationKills
			or targetPlayer:GetAttribute("Deaths") ~= escalationDeaths
			or escalationHumanoid.Health ~= escalationHealth
			or escalated.PenaltyMode ~= "NONE"
		then
			error("Escalated movement correction changed gameplay stats or failed to roll back")
		end
		do
		local burstLockBaseline = waitUntil("movement integrity burst-lock baseline", 4, function()
			local target = service:GetSnapshot(targetPlayer)
			local grace = service:GetSnapshot(gracePlayer)
			local isolated = service:GetSnapshot(isolatedPlayer)
			return if target and grace and isolated
				and target.HasBaseline
				and target.SafeReady
				and target.GameplayEligible
				and not target.HardLocked
				and not target.BurstLocked
				and target.CorrectionWindowCount == Config.MovementIntegrity.HardLockCorrectionCount - 1
				and target.HardCorrectionWindowCount == Config.MovementIntegrity.HardLockCorrectionCount - 1
				and target.Status ~= "GRACE"
			then { Target = target, Grace = grace, Isolated = isolated } else nil
		end)
		local burstLockPivot = escalationCharacter:GetPivot()
		local burstLockOrigin = escalationRoot.Position
		local burstLockTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityBurstLockTotal")
		) or 0
		local burstLockCorrectionTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityCorrectionTotal")
		) or 0
		local burstLockEscalatedTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")
		) or 0
		escalationCharacter:PivotTo(burstLockPivot + Vector3.new(80, 0, 0))
		local burstLocked = waitUntil("movement integrity fifth hard correction lock", 3, function()
			local snapshot = service:GetSnapshot(targetPlayer)
			return if snapshot
				and snapshot.CorrectionSerial == burstLockBaseline.Target.CorrectionSerial + 1
				and snapshot.CorrectionWindowCount == Config.MovementIntegrity.HardLockCorrectionCount
				and snapshot.HardCorrectionWindowCount == Config.MovementIntegrity.HardLockCorrectionCount
				and snapshot.LastCorrectionAction == "HARD_LOCK_CORRECT"
				and snapshot.LastCorrectionCode == "HARD_SPEED"
				and snapshot.LastCorrectionChannel == "HORIZONTAL"
				and snapshot.HardLocked == true
				and snapshot.BurstLocked == true
				and snapshot.GameplayEligible == false
				and snapshot.NetworkOwnershipMode == "SERVER"
				and snapshot.NetworkOwnershipReason == "BURST_LOCK"
			then snapshot else nil
		end)
		local graceAfterBurstLock = service:GetSnapshot(gracePlayer)
		local isolatedAfterBurstLock = service:GetSnapshot(isolatedPlayer)
		if (Vector3.new(escalationRoot.Position.X, 0, escalationRoot.Position.Z)
				- Vector3.new(burstLockOrigin.X, 0, burstLockOrigin.Z)).Magnitude > 3
			or (tonumber(gameState:GetAttribute("MovementIntegrityBurstLockTotal")) or 0)
				~= burstLockTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= burstLockCorrectionTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")) or 0)
				~= burstLockEscalatedTotalBefore + 1
			or service:ValidateGameplayPose(targetPlayer) ~= false
			or not graceAfterBurstLock
			or not isolatedAfterBurstLock
			or graceAfterBurstLock.IncidentSerial ~= burstLockBaseline.Grace.IncidentSerial
			or graceAfterBurstLock.CorrectionSerial ~= burstLockBaseline.Grace.CorrectionSerial
			or graceAfterBurstLock.HardCorrectionWindowCount
				~= burstLockBaseline.Grace.HardCorrectionWindowCount
			or graceAfterBurstLock.BurstLocked ~= false
			or isolatedAfterBurstLock.IncidentSerial ~= burstLockBaseline.Isolated.IncidentSerial
			or isolatedAfterBurstLock.CorrectionSerial ~= burstLockBaseline.Isolated.CorrectionSerial
			or isolatedAfterBurstLock.HardCorrectionWindowCount
				~= burstLockBaseline.Isolated.HardCorrectionWindowCount
			or isolatedAfterBurstLock.BurstLocked ~= false
			or targetPlayer:GetAttribute("Credits") ~= escalationCredits
			or targetPlayer:GetAttribute("Kills") ~= escalationKills
			or targetPlayer:GetAttribute("Deaths") ~= escalationDeaths
			or escalationHumanoid.Health ~= escalationHealth
			or burstLocked.PenaltyMode ~= "NONE"
		then
			error("Fifth hard movement correction did not isolate a non-punitive burst lock")
		end
		escalationCharacter:PivotTo(burstLockPivot + Vector3.new(40, 0, 0))
		waitUntil("movement burst-lock anchor reassertion", 2, function()
			local snapshot = service:GetSnapshot(targetPlayer)
			local distance = (Vector3.new(escalationRoot.Position.X, 0, escalationRoot.Position.Z)
				- Vector3.new(burstLockOrigin.X, 0, burstLockOrigin.Z)).Magnitude
			return snapshot
				and distance <= 3
				and snapshot.CorrectionSerial == burstLockBaseline.Target.CorrectionSerial + 1
				and snapshot.HardCorrectionWindowCount == Config.MovementIntegrity.HardLockCorrectionCount
				and snapshot.HardLocked == true
				and snapshot.BurstLocked == true
				and snapshot.GameplayEligible == false
				and snapshot.LastCode == "BURST_LOCKED"
		end)
		if (tonumber(gameState:GetAttribute("MovementIntegrityBurstLockTotal")) or 0)
				~= burstLockTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= burstLockCorrectionTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityEscalatedCorrectionTotal")) or 0)
				~= burstLockEscalatedTotalBefore + 1
		then
			error("Burst-lock anchor reassertion duplicated integrity telemetry")
		end
		local burstLockReplication = waitForCommand(sendCommand(targetPlayer, "ReadMovementIntegrity", {
			CorrectionSerial = burstLockBaseline.Target.CorrectionSerial + 1,
			CorrectionWindowCount = Config.MovementIntegrity.HardLockCorrectionCount,
			HardCorrectionWindowCount = Config.MovementIntegrity.HardLockCorrectionCount,
			LastCorrectionAction = "HARD_LOCK_CORRECT",
			GameplayEligible = false,
			HardLocked = true,
			BurstLocked = true,
			NetworkOwnershipMode = "SERVER",
			NetworkOwnershipReason = "BURST_LOCK",
		}), 5).Data
		if burstLockReplication.LastCorrectionCode ~= "HARD_SPEED"
			or burstLockReplication.LastCorrectionChannel ~= "HORIZONTAL"
		then
			error("Movement burst-lock replication mismatch")
		end
		local burstLockCharacter = targetPlayer.Character
		local correctionLifecycleSerialBefore = burstLocked.CorrectionLifecycleSerial
		local hardCorrectionWindowStartedAtBefore = burstLocked.HardCorrectionWindowStartedAt
		local respawnRequested, respawnError = pcall(function()
			targetPlayer:LoadCharacter()
		end)
		if not respawnRequested then
			error("Movement correction lifecycle respawn failed: " .. tostring(respawnError))
		end
		local respawnLifecycle = waitUntil("movement correction lifecycle respawn", 8, function()
			local snapshot = service:GetSnapshot(targetPlayer)
			local characterAfterReset = targetPlayer.Character
			return if snapshot
				and characterAfterReset
				and characterAfterReset ~= burstLockCharacter
				and snapshot.HasBaseline
				and snapshot.SafeReady
				and snapshot.GameplayEligible
				and snapshot.HardLocked == false
				and snapshot.BurstLocked == false
				and snapshot.CorrectionWindowCount == 0
				and snapshot.CorrectionWindowStartedAt == 0
				and snapshot.HardCorrectionWindowCount
					== Config.MovementIntegrity.HardLockCorrectionCount
				and snapshot.HardCorrectionWindowStartedAt
					== hardCorrectionWindowStartedAtBefore
				and snapshot.CorrectionLifecycleSerial > correctionLifecycleSerialBefore
				and snapshot.CorrectionLifecycleCode == "CHARACTER_RESET_HARD_RETAINED"
				and snapshot.NetworkOwnershipMode == "AUTO"
			then snapshot else nil
		end)
		local respawnLifecycleReplication = waitForCommand(sendCommand(
			targetPlayer,
			"ReadMovementIntegrity",
			{
				CorrectionWindowCount = 0,
				CorrectionWindowStartedAt = 0,
				HardCorrectionWindowCount = Config.MovementIntegrity.HardLockCorrectionCount,
				HardCorrectionWindowStartedAt = hardCorrectionWindowStartedAtBefore,
				CorrectionLifecycleCode = "CHARACTER_RESET_HARD_RETAINED",
				GameplayEligible = true,
				HardLocked = false,
				BurstLocked = false,
				NetworkOwnershipMode = "AUTO",
			}
		), 5).Data
		if respawnLifecycleReplication.CorrectionLifecycleSerial
				~= respawnLifecycle.CorrectionLifecycleSerial
			or respawnLifecycleReplication.CorrectionLifecycleCode
				~= respawnLifecycle.CorrectionLifecycleCode
		then
			error("Movement correction lifecycle replication mismatch")
		end
		end
		local actionBaseline = waitUntil("movement action guard baseline", 4, function()
			local snapshot = service:GetSnapshot(isolatedPlayer)
			return if snapshot
				and snapshot.HasBaseline
				and snapshot.SafeReady
				and snapshot.GameplayEligible
				and not snapshot.HardLocked
				and not snapshot.InIncident
				and snapshot.Status ~= "GRACE"
			then snapshot else nil
		end)
		local actionCharacter = isolatedPlayer.Character
		local actionHumanoid = actionCharacter and actionCharacter:FindFirstChildOfClass("Humanoid")
		local actionRoot = actionCharacter and actionCharacter:FindFirstChild("HumanoidRootPart")
		if not actionCharacter
			or not actionHumanoid
			or not actionRoot
			or not actionRoot:IsA("BasePart")
		then
			error("Movement action guard character missing")
		end
		local actionPivot = actionCharacter:GetPivot()
		local actionOrigin = actionRoot.Position
		local actionCredits = isolatedPlayer:GetAttribute("Credits")
		local actionKills = isolatedPlayer:GetAttribute("Kills")
		local actionDeaths = isolatedPlayer:GetAttribute("Deaths")
		local actionAmmo = isolatedPlayer:GetAttribute("Ammo")
		local actionHealth = actionHumanoid.Health
		local actionRejectTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityActionRejectTotal")
		) or 0
		local actionHardRejectTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")
		) or 0
		local actionCorrectionTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityCorrectionTotal")
		) or 0
		local actionIncidentTotalBefore = tonumber(
			gameState:GetAttribute("MovementIntegrityIncidentTotal")
		) or 0
		actionCharacter:PivotTo(actionPivot + Vector3.new(80, 0, 0))
		if service:ValidateGameplayAction(isolatedPlayer, "FIRE_WEAPON") ~= false then
			error("Hard displaced sensitive action was accepted")
		end
		local actionRejected = service:GetSnapshot(isolatedPlayer)
		if not actionRejected
			or actionRejected.ActionRejectSerial ~= actionBaseline.ActionRejectSerial + 1
			or actionRejected.ActionHardRejectSerial ~= actionBaseline.ActionHardRejectSerial + 1
			or actionRejected.LastActionId ~= "FIRE_WEAPON"
			or actionRejected.LastActionCode ~= "HARD_SPEED"
			or actionRejected.LastActionChannel ~= "HORIZONTAL"
			or actionRejected.LastActionHard ~= true
			or actionRejected.LastActionHorizontalDistance < 60
			or actionRejected.CorrectionSerial ~= actionBaseline.CorrectionSerial + 1
			or actionRejected.IncidentSerial ~= actionBaseline.IncidentSerial + 1
			or actionRejected.LastCorrectionCode ~= "HARD_SPEED"
			or actionRejected.LastCorrectionChannel ~= "HORIZONTAL"
			or (Vector3.new(actionRoot.Position.X, 0, actionRoot.Position.Z)
				- Vector3.new(actionOrigin.X, 0, actionOrigin.Z)).Magnitude > 3
			or (tonumber(gameState:GetAttribute("MovementIntegrityActionRejectTotal")) or 0)
				~= actionRejectTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityActionHardRejectTotal")) or 0)
				~= actionHardRejectTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
				~= actionCorrectionTotalBefore + 1
			or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
				~= actionIncidentTotalBefore + 1
			or isolatedPlayer:GetAttribute("Credits") ~= actionCredits
			or isolatedPlayer:GetAttribute("Kills") ~= actionKills
			or isolatedPlayer:GetAttribute("Deaths") ~= actionDeaths
			or isolatedPlayer:GetAttribute("Ammo") ~= actionAmmo
			or actionHumanoid.Health ~= actionHealth
			or actionRejected.PenaltyMode ~= "NONE"
		then
			error("Movement action guard correction or telemetry mismatch")
		end
		if service:ValidateGameplayAction(isolatedPlayer, "CLIENT_TELEPORT") ~= false then
			error("Unknown movement action id was accepted")
		end
		local unknownActionSnapshot = service:GetSnapshot(isolatedPlayer)
		if not unknownActionSnapshot
			or unknownActionSnapshot.ActionRejectSerial ~= actionRejected.ActionRejectSerial
			or unknownActionSnapshot.ActionHardRejectSerial ~= actionRejected.ActionHardRejectSerial
		then
			error("Unknown movement action id polluted trusted telemetry")
		end
		if not service:GrantGrace(targetPlayer, "STUDIO_TEST", 1.25)
			or not service:GrantGrace(gracePlayer, "STUDIO_TEST", 1.25)
			or not service:GrantGrace(isolatedPlayer, "STUDIO_TEST", 1.25)
		then
			error("Movement integrity final staging grace rejected")
		end
		stageAll()
		waitUntil("movement burst-lock trusted recovery", 4, function()
			local snapshot = service:GetSnapshot(targetPlayer)
			return snapshot
				and snapshot.HasBaseline
				and snapshot.SafeReady
				and snapshot.GameplayEligible
				and snapshot.HardLocked == false
				and snapshot.BurstLocked == false
		end)
		do
			local vehicleTransitionBaseline = waitUntil("vehicle transition guard baseline", 4, function()
				local target = service:GetSnapshot(targetPlayer)
				local grace = service:GetSnapshot(gracePlayer)
				local isolated = service:GetSnapshot(isolatedPlayer)
				return if target and grace and isolated
					and isolated.HasBaseline
					and isolated.SafeReady
					and isolated.GameplayEligible
					and not isolated.HardLocked
					and isolated.VehicleEntryAuthorized == false
					and isolated.VehicleSeatIdentityValid == false
					and isolated.Status ~= "GRACE"
				then { Target = target, Grace = grace, Isolated = isolated } else nil
			end)
			local vehicleTransitionCharacter = isolatedPlayer.Character
			local vehicleTransitionHumanoid = vehicleTransitionCharacter
				and vehicleTransitionCharacter:FindFirstChildOfClass("Humanoid")
			local vehicleTransitionRoot = vehicleTransitionCharacter
				and vehicleTransitionCharacter:FindFirstChild("HumanoidRootPart")
			if not vehicleTransitionCharacter
				or not vehicleTransitionHumanoid
				or not vehicleTransitionRoot
				or not vehicleTransitionRoot:IsA("BasePart")
			then
				error("Vehicle transition guard character missing")
			end
			local vehicleTransitionOrigin = vehicleTransitionRoot.Position
			local vehicleTransitionCredits = isolatedPlayer:GetAttribute("Credits")
			local vehicleTransitionKills = isolatedPlayer:GetAttribute("Kills")
			local vehicleTransitionDeaths = isolatedPlayer:GetAttribute("Deaths")
			local vehicleTransitionHealth = vehicleTransitionHumanoid.Health
			local vehicleTransitionIncidentTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityIncidentTotal")
			) or 0
			local vehicleTransitionCorrectionTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityCorrectionTotal")
			) or 0
			local untrustedSeat = Instance.new("VehicleSeat")
			untrustedSeat.Name = "UntrustedMovementIntegritySeat"
			untrustedSeat.Size = Vector3.new(3, 1, 3)
			untrustedSeat.CFrame = vehicleTransitionRoot.CFrame
			untrustedSeat.Anchored = true
			untrustedSeat.CanCollide = false
			untrustedSeat.CanTouch = false
			untrustedSeat.Parent = Workspace
			local vehicleTransitionOk, vehicleTransitionFailure = xpcall(function()
				untrustedSeat:Sit(vehicleTransitionHumanoid)
				waitUntil("untrusted vehicle seat rejection", 2, function()
					local snapshot = service:GetSnapshot(isolatedPlayer)
					return snapshot
						and vehicleTransitionHumanoid.SeatPart == untrustedSeat
						and snapshot.VehicleEntryAuthorized == false
						and snapshot.VehicleSeatIdentityValid == false
						and snapshot.SafeReady == true
						and snapshot.GameplayEligible == false
						and snapshot.LastCode == "VEHICLE_SEAT_UNTRUSTED"
				end)
				vehicleTransitionHumanoid.Sit = false
				local corrected = waitUntil("untrusted vehicle exit correction", 3, function()
					local snapshot = service:GetSnapshot(isolatedPlayer)
					return if snapshot
						and snapshot.IncidentSerial == vehicleTransitionBaseline.Isolated.IncidentSerial + 1
						and snapshot.IncidentCode == "UNAUTHORIZED_VEHICLE_TRANSITION"
						and snapshot.IncidentChannel == "INTEGRITY"
						and snapshot.CorrectionSerial == vehicleTransitionBaseline.Isolated.CorrectionSerial + 1
						and snapshot.LastCorrectionCode == "UNAUTHORIZED_VEHICLE_TRANSITION"
						and snapshot.LastCorrectionChannel == "INTEGRITY"
						and snapshot.VehicleEntryAuthorized == false
						and snapshot.VehicleSeatIdentityValid == false
						and snapshot.HardLocked == false
					then snapshot else nil
				end)
				local targetAfterVehicleTransition = service:GetSnapshot(targetPlayer)
				local graceAfterVehicleTransition = service:GetSnapshot(gracePlayer)
				if (vehicleTransitionRoot.Position - vehicleTransitionOrigin).Magnitude > 3
					or not targetAfterVehicleTransition
					or not graceAfterVehicleTransition
					or targetAfterVehicleTransition.IncidentSerial
						~= vehicleTransitionBaseline.Target.IncidentSerial
					or graceAfterVehicleTransition.IncidentSerial
						~= vehicleTransitionBaseline.Grace.IncidentSerial
					or (tonumber(gameState:GetAttribute("MovementIntegrityIncidentTotal")) or 0)
						~= vehicleTransitionIncidentTotalBefore + 1
					or (tonumber(gameState:GetAttribute("MovementIntegrityCorrectionTotal")) or 0)
						~= vehicleTransitionCorrectionTotalBefore + 1
					or isolatedPlayer:GetAttribute("Credits") ~= vehicleTransitionCredits
					or isolatedPlayer:GetAttribute("Kills") ~= vehicleTransitionKills
					or isolatedPlayer:GetAttribute("Deaths") ~= vehicleTransitionDeaths
					or vehicleTransitionHumanoid.Health ~= vehicleTransitionHealth
					or corrected.PenaltyMode ~= "NONE"
				then
					error("Untrusted vehicle transition correction or isolation mismatch")
				end
			end, debug.traceback)
			vehicleTransitionHumanoid.Sit = false
			untrustedSeat:Destroy()
			if not vehicleTransitionOk then
				error(vehicleTransitionFailure)
			end
			waitUntil("vehicle transition guard recovery", 3, function()
				local snapshot = service:GetSnapshot(isolatedPlayer)
				return snapshot
					and snapshot.HasBaseline
					and snapshot.SafeReady
					and snapshot.GameplayEligible
					and not snapshot.HardLocked
					and snapshot.VehicleEntryAuthorized == false
					and snapshot.VehicleSeatIdentityValid == false
			end)
		end
		runMovementHorizontalVelocityStage(
			service,
			gameState,
			targetPlayer,
			gracePlayer,
			isolatedPlayer
		)
		runMovementHorizontalBudgetStage(
			service,
			gameState,
			targetPlayer,
			gracePlayer,
			isolatedPlayer
		)
		do
			local anchoredBaseline = waitUntil("movement integrity anchored-root baseline", 4, function()
				local target = service:GetSnapshot(targetPlayer)
				local subject = service:GetSnapshot(gracePlayer)
				local isolated = service:GetSnapshot(isolatedPlayer)
				local subjectCharacter = gracePlayer.Character
				local subjectRoot = subjectCharacter
					and subjectCharacter:FindFirstChild("HumanoidRootPart")
				return if target
					and subject
					and isolated
					and subjectRoot
					and subjectRoot:IsA("BasePart")
					and not subjectRoot.Anchored
					and subject.HasBaseline
					and subject.SafeReady
					and subject.GameplayEligible
					and not subject.HardLocked
					and not subject.BurstLocked
					and subject.HardCorrectionWindowCount
						< Config.MovementIntegrity.HardLockCorrectionCount - 1
				then {
					Target = target,
					Subject = subject,
					Isolated = isolated,
					Character = subjectCharacter,
					Root = subjectRoot,
				} else nil
			end)
			local anchoredCharacter = anchoredBaseline.Character
			local anchoredRoot = anchoredBaseline.Root
			local anchoredHumanoid = anchoredCharacter:FindFirstChildOfClass("Humanoid")
			if not anchoredHumanoid then
				error("Movement integrity anchored-root humanoid missing")
			end
			local anchoredOrigin = anchoredRoot.Position
			local anchoredCredits = gracePlayer:GetAttribute("Credits")
			local anchoredKills = gracePlayer:GetAttribute("Kills")
			local anchoredDeaths = gracePlayer:GetAttribute("Deaths")
			local anchoredHealth = anchoredHumanoid.Health
			local detectionTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityRootAnchoredDetectionTotal")
			) or 0
			local repairTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityRootAnchoredRepairTotal")
			) or 0
			local repairFailureTotalBefore = tonumber(
				gameState:GetAttribute("MovementIntegrityRootAnchoredRepairFailureTotal")
			) or 0
			anchoredRoot.Anchored = true
			if service:ValidateGameplayAction(gracePlayer, "FIRE_WEAPON") ~= false then
				error("Anchored root was allowed to perform a sensitive action")
			end
			local anchoredRepair = waitUntil("movement integrity anchored-root repair", 3, function()
				local snapshot = service:GetSnapshot(gracePlayer)
				return if snapshot
					and not anchoredRoot.Anchored
					and snapshot.RootPhysicsCode == "ROOT_ANCHORED"
					and snapshot.RootAnchoredDetections
						== anchoredBaseline.Subject.RootAnchoredDetections + 1
					and snapshot.RootAnchoredRepairs
						== anchoredBaseline.Subject.RootAnchoredRepairs + 1
					and snapshot.RootAnchoredRepairFailures
						== anchoredBaseline.Subject.RootAnchoredRepairFailures
					and snapshot.ActionRejectSerial
						== anchoredBaseline.Subject.ActionRejectSerial + 1
					and snapshot.LastActionCode == "ROOT_ANCHORED"
					and snapshot.LastActionChannel == "INTEGRITY"
					and snapshot.LastActionHard == true
					and snapshot.IncidentSerial
						== anchoredBaseline.Subject.IncidentSerial + 1
					and snapshot.IncidentCode == "ROOT_ANCHORED"
					and snapshot.CorrectionSerial
						== anchoredBaseline.Subject.CorrectionSerial + 1
					and snapshot.LastCorrectionCode == "ROOT_ANCHORED"
					and snapshot.LastCorrectionChannel == "INTEGRITY"
				then snapshot else nil
			end)
			local targetAfterAnchored = service:GetSnapshot(targetPlayer)
			local isolatedAfterAnchored = service:GetSnapshot(isolatedPlayer)
			if (anchoredRoot.Position - anchoredOrigin).Magnitude > 3
				or not targetAfterAnchored
				or not isolatedAfterAnchored
				or targetAfterAnchored.IncidentSerial
					~= anchoredBaseline.Target.IncidentSerial
				or isolatedAfterAnchored.IncidentSerial
					~= anchoredBaseline.Isolated.IncidentSerial
				or (tonumber(
					gameState:GetAttribute("MovementIntegrityRootAnchoredDetectionTotal")
				) or 0) ~= detectionTotalBefore + 1
				or (tonumber(
					gameState:GetAttribute("MovementIntegrityRootAnchoredRepairTotal")
				) or 0) ~= repairTotalBefore + 1
				or (tonumber(
					gameState:GetAttribute("MovementIntegrityRootAnchoredRepairFailureTotal")
				) or 0) ~= repairFailureTotalBefore
				or gracePlayer:GetAttribute("Credits") ~= anchoredCredits
				or gracePlayer:GetAttribute("Kills") ~= anchoredKills
				or gracePlayer:GetAttribute("Deaths") ~= anchoredDeaths
				or anchoredHumanoid.Health ~= anchoredHealth
				or anchoredRepair.PenaltyMode ~= "NONE"
			then
				error("Anchored-root repair changed gameplay state or leaked between players")
			end
			waitUntil("movement integrity anchored-root recovery", 3, function()
				local snapshot = service:GetSnapshot(gracePlayer)
				return snapshot
					and snapshot.HasBaseline
					and snapshot.SafeReady
					and snapshot.GameplayEligible
					and not snapshot.HardLocked
					and not snapshot.BurstLocked
					and not anchoredRoot.Anchored
					and snapshot.RootPhysicsCode == "ROOT_OK"
			end)
		end
		print("[TRI-FRONT][MULTI][STAGE_PASS] movement_integrity hard_hv_correct hard_downward_correct sustained_soft_correct mixed_channel_4_correct intermittent_gap_3_escalated horizontal_velocity_soft3_correct horizontal_budget_soft3_correct root_anchored_action_reject_repair repeat_3 burst_hard_lock_5 respawn_hard_retain network_ownership_server_lease_restore wall_same_correct action_guard_immediate_hard vehicle_transition_guard penalty_none")
	end

	runMovementIntegrityStage()

	local function runOpponentContributionStage()
		testFolder:SetAttribute("Stage", "OPPONENT_CONTRIBUTION")
		stageAll()
		local economyService = EconomyServiceModule.GetStudioTestInstance()
		local attacker = playersByTeam[1]
		local repeatedVictim = playersByTeam[2]
		local differentVictim = playersByTeam[3]
		if not economyService
			or gameState:GetAttribute("RoundPhase") ~= "Active"
			or not economyService:SetStudioDirective(attacker, "ASSAULT")
			or not economyService:SetStudioSalaryTestState(attacker, 0)
			or not economyService:ResetStudioOpponentContributionPair(attacker, repeatedVictim)
			or not economyService:ResetStudioOpponentContributionPair(attacker, differentVictim)
		then
			error("Opponent contribution Studio test setup failed")
		end

		local repeatedBefore = economyService:GetOpponentContributionSnapshot(attacker, repeatedVictim)
		local differentBefore = economyService:GetOpponentContributionSnapshot(attacker, differentVictim)
		if not repeatedBefore
			or not differentBefore
			or repeatedBefore.RewardedEliminations ~= 0
			or repeatedBefore.TrustedDamage ~= 0
			or repeatedBefore.SuppressionCount ~= 0
			or repeatedBefore.Revision ~= 0
			or differentBefore.RewardedEliminations ~= 0
			or differentBefore.TrustedDamage ~= 0
		then
			error("Opponent contribution pair reset was not deterministic")
		end

		local attackerEconomyBefore = economySnapshot(attacker)
		local repeatedEconomyBefore = economySnapshot(repeatedVictim)
		local differentEconomyBefore = economySnapshot(differentVictim)
		local evaluationTotalBefore = gameState:GetAttribute("OpponentContributionEvaluationTotal")
		local suppressedTotalBefore = gameState:GetAttribute("OpponentContributionSuppressedTotal")
		local killFeedSerialBefore = gameState:GetAttribute("KillFeedLastSerial")
		if typeof(evaluationTotalBefore) ~= "number"
			or typeof(suppressedTotalBefore) ~= "number"
			or typeof(killFeedSerialBefore) ~= "number"
			or typeof(attacker:GetAttribute("SalaryActivitySerial")) ~= "number"
			or attacker:GetAttribute("SalaryActivitySource") ~= "NONE"
			or attacker:GetAttribute("RoundContributionEligible") ~= false
		then
			error("Opponent contribution server telemetry baseline missing")
		end
		local activitySerialBeforeDamage = tonumber(attacker:GetAttribute("SalaryActivitySerial")) or -1
		if economyService:RecordDamageActivity(attacker, 250, repeatedVictim) ~= true then
			error("Opponent contribution first trusted-damage budget was rejected")
		end
		local activitySerialAfterDamage = tonumber(attacker:GetAttribute("SalaryActivitySerial")) or -1
		if activitySerialAfterDamage <= activitySerialBeforeDamage
			or attacker:GetAttribute("SalaryActivitySource") ~= "DAMAGE"
			or attacker:GetAttribute("RoundContributionEligible") ~= true
			or economyService:RecordDamageActivity(attacker, 1, repeatedVictim) ~= false
			or attacker:GetAttribute("SalaryActivitySerial") ~= activitySerialAfterDamage
			or attacker:GetAttribute("SalaryActivitySource") ~= "DAMAGE"
		then
			error("Opponent contribution trusted-damage suppression mismatch")
		end
		local damageCapped = economyService:GetOpponentContributionSnapshot(attacker, repeatedVictim)
		if not damageCapped
			or damageCapped.RewardedEliminations ~= 0
			or damageCapped.TrustedDamage ~= 250
			or damageCapped.SuppressionCount ~= 1
			or damageCapped.Revision ~= 2
			or attacker:GetAttribute("OpponentContributionCode") ~= "DAMAGE_SUPPRESSED"
			or attacker:GetAttribute("OpponentContributionTrustedDamage") ~= 250
		then
			error("Opponent contribution trusted-damage telemetry mismatch")
		end

		local repeatedCharacters = {}
		local activitySerialBeforeSuppressedElimination = nil
		local directiveBeforeSuppressedElimination = nil
		for index = 1, 3 do
			local victimCharacter = Instance.new("Model")
			victimCharacter.Name = "OpponentContributionRepeatedVictim" .. tostring(index)
			table.insert(repeatedCharacters, victimCharacter)
			local granted, rewardEligible = economyService:RecordElimination(
				attacker,
				repeatedVictim,
				victimCharacter,
				"ASSAULT"
			)
			local expectedReward = index <= Config.Economy.OpponentContribution.MaxRewardedEliminations
			if granted ~= expectedReward
				or rewardEligible ~= expectedReward
				or economyService:RecordDeath(repeatedVictim, victimCharacter) ~= true
			then
				error("Opponent contribution repeated elimination result mismatch at " .. tostring(index))
			end
			if index == Config.Economy.OpponentContribution.MaxRewardedEliminations then
				activitySerialBeforeSuppressedElimination = attacker:GetAttribute("SalaryActivitySerial")
				directiveBeforeSuppressedElimination = economyService:GetDirectiveSnapshot(attacker)
			end
		end
		local directiveAfterSuppressedElimination = economyService:GetDirectiveSnapshot(attacker)
		if typeof(activitySerialBeforeSuppressedElimination) ~= "number"
			or attacker:GetAttribute("SalaryActivitySerial") ~= activitySerialBeforeSuppressedElimination
			or not directiveBeforeSuppressedElimination
			or not directiveAfterSuppressedElimination
			or directiveAfterSuppressedElimination.Progress ~= directiveBeforeSuppressedElimination.Progress
			or directiveAfterSuppressedElimination.Revision ~= directiveBeforeSuppressedElimination.Revision
			or directiveAfterSuppressedElimination.RewardSerial ~= directiveBeforeSuppressedElimination.RewardSerial
		then
			error("Suppressed elimination refreshed trusted activity or directive progress")
		end
		local duplicateGranted, duplicateRewardEligible = economyService:RecordElimination(
			attacker,
			repeatedVictim,
			repeatedCharacters[3],
			"ASSAULT"
		)
		if duplicateGranted ~= false
			or duplicateRewardEligible ~= nil
			or economyService:RecordDeath(repeatedVictim, repeatedCharacters[3]) ~= false
		then
			error("Opponent contribution character de-duplication regressed")
		end

		expectEconomyDelta(
			attacker,
			attackerEconomyBefore,
			{ "ELIMINATION", "ELIMINATION" },
			3,
			0,
			"opponent contribution repeated pair"
		)
		expectEconomyDelta(
			repeatedVictim,
			repeatedEconomyBefore,
			{},
			0,
			3,
			"opponent contribution repeated victim"
		)
		expectEconomyDelta(
			differentVictim,
			differentEconomyBefore,
			{},
			0,
			0,
			"opponent contribution untouched victim"
		)

		local repeatedAfter = economyService:GetOpponentContributionSnapshot(attacker, repeatedVictim)
		if not repeatedAfter
			or repeatedAfter.RewardedEliminations ~= 2
			or repeatedAfter.TrustedDamage ~= 250
			or repeatedAfter.SuppressionCount ~= 2
			or repeatedAfter.Revision ~= 5
			or attacker:GetAttribute("OpponentContributionVictimUserId") ~= repeatedVictim.UserId
			or attacker:GetAttribute("OpponentContributionCode") ~= "ELIMINATION_SUPPRESSED"
			or attacker:GetAttribute("OpponentContributionRewardedEliminations") ~= 2
			or attacker:GetAttribute("OpponentContributionTrustedDamage") ~= 250
			or attacker:GetAttribute("OpponentContributionSuppressionCount") ~= 2
			or attacker:GetAttribute("OpponentContributionRevision") ~= 5
			or attacker:GetAttribute("OpponentContributionRewardsAdjusted") ~= true
			or attacker:GetAttribute("RoundContributionEligible") ~= true
			or gameState:GetAttribute("OpponentContributionEvaluationTotal") ~= evaluationTotalBefore + 5
			or gameState:GetAttribute("OpponentContributionSuppressedTotal") ~= suppressedTotalBefore + 2
			or gameState:GetAttribute("KillFeedLastSerial") ~= killFeedSerialBefore + 3
		then
			error("Opponent contribution suppression or telemetry mismatch")
		end
		for _, observer in { attacker, repeatedVictim, differentVictim } do
			waitForCommand(sendCommand(observer, "ReadKillFeed", {
				LastSerial = killFeedSerialBefore + 3,
				LastSourceId = "ASSAULT",
				LastAttackerUserId = attacker.UserId,
				LastVictimUserId = repeatedVictim.UserId,
				MinimumEntryCount = 1,
			}), 6)
		end

		local attackerBeforeDifferent = economySnapshot(attacker)
		local repeatedBeforeDifferent = economySnapshot(repeatedVictim)
		local differentBeforeElimination = economySnapshot(differentVictim)
		local differentCharacter = Instance.new("Model")
		differentCharacter.Name = "OpponentContributionDifferentVictim"
		local differentGranted, differentRewardEligible = economyService:RecordElimination(
			attacker,
			differentVictim,
			differentCharacter,
			"ASSAULT"
		)
		if differentGranted ~= true
			or differentRewardEligible ~= true
			or economyService:RecordDeath(differentVictim, differentCharacter) ~= true
		then
			error("Opponent contribution budget leaked to a different victim")
		end
		expectEconomyDelta(
			attacker,
			attackerBeforeDifferent,
			{ "ELIMINATION" },
			1,
			0,
			"opponent contribution different pair"
		)
		expectEconomyDelta(
			repeatedVictim,
			repeatedBeforeDifferent,
			{},
			0,
			0,
			"opponent contribution repeated pair isolation"
		)
		expectEconomyDelta(
			differentVictim,
			differentBeforeElimination,
			{},
			0,
			1,
			"opponent contribution different victim"
		)
		local repeatedFinal = economyService:GetOpponentContributionSnapshot(attacker, repeatedVictim)
		local differentFinal = economyService:GetOpponentContributionSnapshot(attacker, differentVictim)
		if not repeatedFinal
			or not differentFinal
			or repeatedFinal.RewardedEliminations ~= 2
			or repeatedFinal.TrustedDamage ~= 250
			or differentFinal.RewardedEliminations ~= 1
			or differentFinal.TrustedDamage ~= 0
			or differentFinal.SuppressionCount ~= 2
			or differentFinal.Revision ~= 6
			or attacker:GetAttribute("OpponentContributionVictimUserId") ~= differentVictim.UserId
			or attacker:GetAttribute("OpponentContributionCode") ~= "ELIMINATION_ACCEPTED"
			or gameState:GetAttribute("OpponentContributionEvaluationTotal") ~= evaluationTotalBefore + 6
			or gameState:GetAttribute("OpponentContributionSuppressedTotal") ~= suppressedTotalBefore + 2
			or gameState:GetAttribute("KillFeedLastSerial") ~= killFeedSerialBefore + 4
		then
			error("Opponent contribution pair isolation telemetry mismatch")
		end
		local finalDirective = economyService:GetDirectiveSnapshot(attacker)
		if not finalDirective
			or finalDirective.DirectiveId ~= "ASSAULT"
			or finalDirective.Progress ~= 3
			or finalDirective.Complete ~= false
		then
			error("Opponent contribution rewarded elimination directive contract mismatch")
		end

		for _, victimCharacter in repeatedCharacters do
			victimCharacter:Destroy()
		end
		differentCharacter:Destroy()
		stageAll()
		print("[TRI-FRONT][MULTI][STAGE_PASS] opponent_contribution pair_budget_isolated")
	end

	runOpponentContributionStage()

	verifyWorldWeaponVisualStage(testFolder, playersByTeam, stageAll)

	local summary = "clients=3 release_contract=source_only faction_loadout_catalog=3x3_pass shop_price_catalog=27/27 robux_cosmetic=studio_ownership_isolation credits_product_ui=disabled_safe marketplace_receipt_ingress=studio_fail_closed_pass credit_receipt=idempotent_pass hud=3 kill_feed=pass weapon_unlocks=pass weapon_viewmodels=3 world_weapons=pass world_muzzle_fx=identity_pass damage_feedback=replicated_hit_pass damage_direction=server_target_pass performance_quality=pass vehicle_visual_lod=profile_distance_pass vehicle_abilities=pass vehicle_damage_states=pass jet_control_surfaces=server_input_neutral_pass round_limit=20m_clock_pass infantry_falloff=pass round_debrief=pass combat_integrity=pass remote_guard=pass shot_request=sequence_pass lag_comp=shadow_pass movement_integrity=hard_correction_pass movement_root_physics=anchored_repair_pass sustained_movement=correction_pass mixed_movement=correction_pass intermittent_movement=correction_pass movement_velocity=soft3_correction_pass movement_budget=soft3_correction_pass movement_downward=hard_correction_pass movement_action_guard=pass movement_burst_lock=hard5_pass movement_network_ownership=server_lease_restore_pass vehicle_transition=trusted_pass vertical_integrity=hard_correction_pass wall_integrity=same_obstacle_correction_pass movement_penalty=none repeat_correction=3_pass opponent_contribution=pair_pass frontline_directive=pass cross_platform_input=pass movement=pass input_interruption=release_pass haptic_feedback=api_isolation_pass audio_graph=pass audio_fallback=pass audio_mix=pass audio_mute_isolation=pass monetization_ui_isolation=pass studio_purchase_block=pass premium_badge_priority=pass squad=pass squad_marker=pass squad_deploy=pass destruction=pass weather=pass spotting=pass revive=pass revive_marker=pass persistence=pass session_lock=pass persistence_warning=pass migration=pass save=pass economy_hud=pass economy_events=pass active_salary=pass salary_trust=pass reserve_stipend=pass shop=pass shop_ui=pass shop_round_gate=pass armor=pass tactical=pass frag=pass smoke=pass field_supply=pass field_supply_cap=pass vehicle_requisition=pass vehicle_scope=round_pass vehicle_repurchase=pass vehicle_access=pass vehicle_deployment_budget=2_per_type_pass objective_hud=pass base_hud=pass base_advantage=2v0_2v1 base_decay=pass approach_accents=owner_sync_pass loadout_hud=pass loadout=pass invalid_loadout=pass queued_loadout=pass assault_weapon=pass support_weapon=pass marksman_weapon=pass tank=pass tank_fire=pass tank_blast=pass tank_vehicle=pass tank_occupant=pass jet=pass jet_fire=pass central=pass central_three_way=pass supply=pass supply_threat=pass repair=pass repair_cap=pass capture=pass contested=pass victory=pass reset=pass"
	summary ..= " movement_correction_lifecycle=respawn_hard_retain_pass"
	summary ..= " infantry_vehicle_ttk=source_assault_hit_pass"
	summary ..= " vehicle_reward_share=half_license_pass"
	summary ..= " final_base_win_payout=weapon_boundary_pass"
	summary ..= " dmr_skill_reward=body3_head2_pass"
	summary ..= " armor_vehicle_balance=mg5_6_tank_survive5_pass"
	summary ..= " tank_reinforced_center=assault10_pass"
	summary ..= " world_weapon_motion=recoil_reload_pass"
	summary ..= " world_weapon_support_pose=reload_release_restore_pass"
	summary ..= " remote_guard_aggregate=pass"
	finish("PASS", summary, "")
end

task.delay(200, function()
	if not finished then
		finish("FAIL", "multiplayer smoke timed out", "PlayServer test exceeded 180 seconds")
	end
end)

local ok, failure = xpcall(runTest, debug.traceback)
if not ok then
	finish("FAIL", "multiplayer smoke failed", tostring(failure))
end
