--!strict

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() then
	return
end

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local InfantryShotRequest = require(script.Parent:WaitForChild("InfantryShotRequest"))
local RifleViewmodelSpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RifleViewmodelSpec"))
local remotes = ReplicatedStorage:WaitForChild("Remotes", 20)
local testFolder = ReplicatedStorage:WaitForChild("MultiplayerTest", 20)
local gameState = ReplicatedStorage:WaitForChild("GameState", 20)
if not remotes or not testFolder or not gameState then
	return
end
local basesState = gameState:WaitForChild("Bases")
if testFolder:GetAttribute("Protocol") ~= "TriFrontMultiplayerSmoke" then
	return
end
local nonce = testFolder:GetAttribute("Nonce")
if typeof(nonce) ~= "string" or nonce == "" then
	warn("[TRI-FRONT][MULTI][CLIENT_FAIL] nonce missing")
	return
end

local automatedForwardMovement = false
RunService.RenderStepped:Connect(function()
	if not automatedForwardMovement then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		humanoid:Move(root.CFrame.LookVector, false)
	end
end)

local BOOT_TIMEOUT_SECONDS = 50

local commandRemote = testFolder:WaitForChild("Command", 10)
local reportRemote = testFolder:WaitForChild("Report", 10)
if not commandRemote or not reportRemote or not commandRemote:IsA("RemoteEvent") or not reportRemote:IsA("RemoteEvent") then
	warn("[TRI-FRONT][MULTI][CLIENT_FAIL] test remotes missing")
	return
end

local function waitUntil(timeoutSeconds, predicate)
	local deadline = os.clock() + timeoutSeconds
	while os.clock() < deadline do
		local ok, result = pcall(predicate)
		if ok and result then
			return result
		end
		task.wait(0.1)
	end
	return nil
end

local function vehicleHudText()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local ammoPanel = hud and hud:FindFirstChild("AmmoPanel")
	local label = ammoPanel and ammoPanel:FindFirstChild("Vehicle")
	return if label and label:IsA("TextLabel") then label.Text else ""
end

local function currentVehicleModel()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local current = humanoid and humanoid.SeatPart
	while current and current ~= Workspace do
		if current:IsA("Model") and typeof(current:GetAttribute("VehicleId")) == "string" then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function vehicleAbilityData(requestedVehicleId)
	local vehicle = currentVehicleModel()
	local runtime = Workspace:FindFirstChild("TriFrontRuntime")
	if typeof(requestedVehicleId) == "string" and runtime then
		for _, descendant in runtime:GetDescendants() do
			if descendant:IsA("Model") and descendant:GetAttribute("VehicleId") == requestedVehicleId then
				vehicle = descendant
				break
			end
		end
	end
	if not vehicle then return nil end
	local vehicleId = vehicle:GetAttribute("VehicleId")
	local vehicleType = vehicle:GetAttribute("VehicleType")
	local smokeModelCount = 0
	local smokePartCount = 0
	local smokeEmitterCount = 0
	local scalableSmokeEmitterCount = 0
	local smokeBaseRate = 0
	local smokeEffectiveRate = 0
	local unsafeSmokePartCount = 0
	local damageAttachmentCount = 0
	local damageEmitterCount = 0
	local scalableDamageEmitterCount = 0
	local enabledDamageEmitterCount = 0
	local damageSmokeRate = 0
	local damageSparkRate = 0
	local damageFlameRate = 0
	local damageSmokeBaseRate = 0
	local damageSparkBaseRate = 0
	local damageFlameBaseRate = 0
	for _, descendant in vehicle:GetDescendants() do
		if descendant:IsA("Attachment") and descendant.Name == "DamageFX" then
			damageAttachmentCount += 1
		elseif descendant:IsA("ParticleEmitter") then
			local baseRate = descendant:GetAttribute(Config.PerformanceQuality.WorldEffectBaseRateAttribute)
			local scalable = descendant:GetAttribute(Config.PerformanceQuality.WorldEffectScalableAttribute) == true
			if descendant.Name == "DamageSmoke" then
				damageEmitterCount += 1
				damageSmokeRate += descendant.Rate
				damageSmokeBaseRate += if typeof(baseRate) == "number" then baseRate else 0
			elseif descendant.Name == "DamageSparks" then
				damageEmitterCount += 1
				damageSparkRate += descendant.Rate
				damageSparkBaseRate += if typeof(baseRate) == "number" then baseRate else 0
			elseif descendant.Name == "DamageFlame" then
				damageEmitterCount += 1
				damageFlameRate += descendant.Rate
				damageFlameBaseRate += if typeof(baseRate) == "number" then baseRate else 0
			end
			if scalable and (descendant.Name == "DamageSmoke"
				or descendant.Name == "DamageSparks"
				or descendant.Name == "DamageFlame")
			then
				scalableDamageEmitterCount += 1
			end
			if (descendant.Name == "DamageSmoke" or descendant.Name == "DamageSparks" or descendant.Name == "DamageFlame")
				and descendant.Enabled
			then
				enabledDamageEmitterCount += 1
			end
		end
	end
	if runtime then
		for _, child in runtime:GetChildren() do
			if child:IsA("Model")
				and child.Name == Config.VehicleAbilities.SmokeModelName
				and child:GetAttribute("SourceVehicleId") == vehicleId
			then
				smokeModelCount += 1
				for _, descendant in child:GetDescendants() do
					if descendant:IsA("BasePart") then
						smokePartCount += 1
						if descendant.CanCollide or descendant.CanTouch or descendant.CanQuery or descendant.CastShadow then
							unsafeSmokePartCount += 1
						end
					elseif descendant:IsA("ParticleEmitter") and descendant.Name == "TacticalSmoke" then
						smokeEmitterCount += 1
						smokeEffectiveRate += descendant.Rate
						local baseRate = descendant:GetAttribute(Config.PerformanceQuality.WorldEffectBaseRateAttribute)
						if descendant:GetAttribute(Config.PerformanceQuality.WorldEffectScalableAttribute) == true
							and typeof(baseRate) == "number"
						then
							scalableSmokeEmitterCount += 1
							smokeBaseRate += baseRate
						end
					end
				end
			end
		end
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local ammoPanel = hud and hud:FindFirstChild("AmmoPanel")
	local jetFlightHud = hud and hud:FindFirstChild("JetFlightHUD")
	return {
		VehicleId = vehicleId,
		VehicleType = vehicleType,
		RequisitionDeploymentLimit = vehicle:GetAttribute("RequisitionDeploymentLimit"),
		DeploymentClaimCount = vehicle:GetAttribute("DeploymentClaimCount"),
		DeploymentsUsed = if typeof(vehicleType) == "string"
			then player:GetAttribute("VehicleDeploymentsUsed_" .. vehicleType)
			else nil,
		DeploymentsRemaining = if typeof(vehicleType) == "string"
			then player:GetAttribute("VehicleDeploymentsRemaining_" .. vehicleType)
			else nil,
		Health = vehicle:GetAttribute("Health"),
		MaxHealth = vehicle:GetAttribute("MaxHealth"),
		AbilityVersion = vehicle:GetAttribute("AbilityVersion"),
		AbilityId = vehicle:GetAttribute("AbilityId"),
		AbilityActive = vehicle:GetAttribute("AbilityActive"),
		AbilityActiveUntil = vehicle:GetAttribute("AbilityActiveUntil"),
		AbilityCooldownEndsAt = vehicle:GetAttribute("AbilityCooldownEndsAt"),
		AbilityStatus = vehicle:GetAttribute("AbilityStatus"),
		AbilityCancelCode = vehicle:GetAttribute("AbilityCancelCode"),
		AbilityRevision = vehicle:GetAttribute("AbilityRevision"),
		AbilityActivationSerial = vehicle:GetAttribute("AbilityActivationSerial"),
		AbilityEffectPartCount = vehicle:GetAttribute("AbilityEffectPartCount"),
		AbilitySpeedMultiplier = vehicle:GetAttribute("AbilitySpeedMultiplier"),
		AbilitySpeedCap = vehicle:GetAttribute("AbilitySpeedCap"),
		AfterburnerActive = vehicle:GetAttribute("AfterburnerActive"),
		DamageVersion = vehicle:GetAttribute("DamageVersion"),
		DamageState = vehicle:GetAttribute("DamageState"),
		DamageDisplayName = vehicle:GetAttribute("DamageDisplayName"),
		DamageHealthRatio = vehicle:GetAttribute("DamageHealthRatio"),
		DamageSpeedMultiplier = vehicle:GetAttribute("DamageSpeedMultiplier"),
		DamageTurnMultiplier = vehicle:GetAttribute("DamageTurnMultiplier"),
		DamageRevision = vehicle:GetAttribute("DamageRevision"),
		DamageEffectEmitterCount = vehicle:GetAttribute("DamageEffectEmitterCount"),
		DamageAttachmentCount = damageAttachmentCount,
		DamageEmitterCount = damageEmitterCount,
		ScalableDamageEmitterCount = scalableDamageEmitterCount,
		EnabledDamageEmitterCount = enabledDamageEmitterCount,
		DamageSmokeRate = damageSmokeRate,
		DamageSparkRate = damageSparkRate,
		DamageFlameRate = damageFlameRate,
		DamageSmokeBaseRate = damageSmokeBaseRate,
		DamageSparkBaseRate = damageSparkBaseRate,
		DamageFlameBaseRate = damageFlameBaseRate,
		Speed = vehicle:GetAttribute("Speed"),
		DriverUserId = vehicle:GetAttribute("DriverUserId"),
		SmokeModelCount = smokeModelCount,
		SmokePartCount = smokePartCount,
		SmokeEmitterCount = smokeEmitterCount,
		ScalableSmokeEmitterCount = scalableSmokeEmitterCount,
		SmokeBaseRate = smokeBaseRate,
		SmokeEffectiveRate = smokeEffectiveRate,
		UnsafeSmokePartCount = unsafeSmokePartCount,
		WorldEffectRateScale = hud and hud:GetAttribute("PerformanceQualityWorldEffectRateScale") or nil,
		RequestSerial = player:GetAttribute("VehicleAbilityRequestSerial") or 0,
		LastCode = player:GetAttribute("LastVehicleAbilityCode") or "",
		LastAbilityId = player:GetAttribute("LastVehicleAbilityId") or "",
		HudVisible = ammoPanel and ammoPanel:GetAttribute("VehicleAbilityVisible") or false,
		HudAbilityId = ammoPanel and ammoPanel:GetAttribute("VehicleAbilityId") or "",
		HudActive = ammoPanel and ammoPanel:GetAttribute("VehicleAbilityActive") or false,
		HudStatus = ammoPanel and ammoPanel:GetAttribute("VehicleAbilityStatus") or "",
		HudAbilityTextFits = ammoPanel and ammoPanel:GetAttribute("VehicleAbilityTextFits") or false,
		HudControlTextFits = ammoPanel and ammoPanel:GetAttribute("VehicleControlTextFits") or false,
		HudDamageState = ammoPanel and ammoPanel:GetAttribute("VehicleDamageState") or "",
		HudDamageHealthRatio = ammoPanel and ammoPanel:GetAttribute("VehicleDamageHealthRatio") or 0,
		HudDamageSpeedMultiplier = ammoPanel and ammoPanel:GetAttribute("VehicleDamageSpeedMultiplier") or 0,
		HudDamageTurnMultiplier = ammoPanel and ammoPanel:GetAttribute("VehicleDamageTurnMultiplier") or 0,
		HudDamageRevision = ammoPanel and ammoPanel:GetAttribute("VehicleDamageRevision") or 0,
		HudDamageTextFits = ammoPanel and ammoPanel:GetAttribute("VehicleDamageTextFits") or false,
		JetFlightHudVisible = jetFlightHud and jetFlightHud:IsA("Frame") and jetFlightHud.Visible or false,
		JetCockpitPresentationVersion = jetFlightHud and jetFlightHud:GetAttribute("CockpitPresentationVersion") or 0,
		JetCameraMode = jetFlightHud and jetFlightHud:GetAttribute("CameraMode") or "",
		JetCockpitActive = jetFlightHud and jetFlightHud:GetAttribute("CockpitActive") or false,
		JetFlightHudTextFits = jetFlightHud and jetFlightHud:GetAttribute("TextFits") or false,
		JetFlightHudSpeed = jetFlightHud and jetFlightHud:GetAttribute("Speed") or -1,
		JetFlightHudAltitude = jetFlightHud and jetFlightHud:GetAttribute("Altitude") or -1,
		JetFlightHudTargetFieldOfView = jetFlightHud and jetFlightHud:GetAttribute("TargetFieldOfView") or -1,
	}
end

local function objectiveHudData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local statusPanel = hud and hud:FindFirstChild("StatusPanel")
	local objective = statusPanel and statusPanel:FindFirstChild("Objective")
	if not objective or not objective:IsA("TextLabel") then
		return nil
	end
	return {
		ObjectiveId = objective:GetAttribute("ObjectiveId"),
		OwnerTeamId = objective:GetAttribute("OwnerTeamId"),
		CaptureTeamId = objective:GetAttribute("CaptureTeamId"),
		CaptureProgress = objective:GetAttribute("CaptureProgress"),
		Contested = objective:GetAttribute("Contested"),
		Active = objective:GetAttribute("Active"),
		Visible = objective.Visible,
		Text = objective.Text,
	}
end

local function directiveHudData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local statusPanel = hud and hud:FindFirstChild("StatusPanel")
	local directive = statusPanel and statusPanel:FindFirstChild("Directive")
	if not directive or not directive:IsA("TextLabel") then
		return nil
	end
	return {
		Ready = directive:GetAttribute("Ready"),
		DirectiveRound = directive:GetAttribute("DirectiveRound"),
		DirectiveId = directive:GetAttribute("DirectiveId"),
		Progress = directive:GetAttribute("Progress"),
		Target = directive:GetAttribute("Target"),
		Complete = directive:GetAttribute("Complete"),
		Revision = directive:GetAttribute("Revision"),
		RewardSerial = directive:GetAttribute("RewardSerial"),
		CompletedCount = directive:GetAttribute("CompletedCount"),
		Visible = directive.Visible,
		Text = directive.Text,
		TextFits = directive.TextFits,
	}
end

local function inputHudData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local touch = hud and hud:FindFirstChild("TouchControls")
	local crosshair = hud and hud:FindFirstChild("Crosshair")
	local aimScale = crosshair and crosshair:FindFirstChild("AimScale")
	local camera = Workspace.CurrentCamera
	local viewmodel = camera and camera:FindFirstChild("TriFrontRifleViewmodel")
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not hud or not hud:IsA("ScreenGui") or not touch or not touch:IsA("Frame") then
		return nil
	end
	return {
		Ready = hud:GetAttribute("InputReady"),
		Version = hud:GetAttribute("InputVersion"),
		Mode = hud:GetAttribute("InputMode"),
		Context = hud:GetAttribute("InputContext"),
		Revision = hud:GetAttribute("InputRevision"),
		ActionCount = hud:GetAttribute("InputActionCount"),
		TouchActionCount = hud:GetAttribute("InputTouchActionCount"),
		PreferredName = hud:GetAttribute("InputPreferredName"),
		InterruptionReady = hud:GetAttribute("InputInterruptionReady"),
		InterruptionSerial = hud:GetAttribute("InputInterruptionSerial"),
		LastInterruptionEvent = hud:GetAttribute("InputLastInterruptionEvent"),
		LastInterruptionCode = hud:GetAttribute("InputLastInterruptionCode"),
		LastInterruptionSource = hud:GetAttribute("InputLastInterruptionSource"),
		HeldActionCount = hud:GetAttribute("InputHeldActionCount"),
		ConnectedGamepadCount = hud:GetAttribute("InputConnectedGamepadCount"),
		TouchVisible = hud:GetAttribute("TouchControlsVisible"),
		VisibleButtonCount = hud:GetAttribute("TouchVisibleButtonCount"),
		NoOverlap = hud:GetAttribute("TouchNoOverlap"),
		WithinViewport = hud:GetAttribute("TouchWithinViewport"),
		MinimumTarget = hud:GetAttribute("TouchMinimumTarget"),
		TextFits = hud:GetAttribute("TouchTextFits"),
		LayoutRevision = hud:GetAttribute("TouchLayoutRevision"),
		FrameVisible = touch.Visible,
		AimReady = hud:GetAttribute("AimReady"),
		AimVersion = hud:GetAttribute("AimVersion"),
		AimRequested = hud:GetAttribute("AimRequested"),
		AimActive = hud:GetAttribute("AimActive"),
		AimAlpha = hud:GetAttribute("AimAlpha"),
		AimFieldOfView = hud:GetAttribute("AimFieldOfView"),
		AimProfileId = hud:GetAttribute("AimProfileId"),
		AimRevision = hud:GetAttribute("AimRevision"),
		CameraFieldOfView = camera and camera.FieldOfView or nil,
		CrosshairScale = aimScale and aimScale:IsA("UIScale") and aimScale.Scale or nil,
		ViewmodelAiming = if viewmodel then viewmodel:GetAttribute("Aiming") else nil,
		ViewmodelAimAlpha = viewmodel and viewmodel:GetAttribute("AimAlpha") or nil,
		SprintReady = hud:GetAttribute("SprintReady"),
		SprintVersion = hud:GetAttribute("SprintVersion"),
		SprintRequested = hud:GetAttribute("SprintRequested"),
		SprintInputSource = hud:GetAttribute("SprintInputSource"),
		SprintTouchAuto = hud:GetAttribute("SprintTouchAuto"),
		SprintRevision = hud:GetAttribute("SprintRevision"),
		MovementReady = player:GetAttribute("MovementReady"),
		MovementVersion = player:GetAttribute("MovementVersion"),
		MovementState = player:GetAttribute("MovementState"),
		MovementDesiredSprint = player:GetAttribute("MovementDesiredSprint"),
		MovementRevision = player:GetAttribute("MovementRevision"),
		MovementRequestRevision = player:GetAttribute("MovementRequestRevision"),
		MovementLastRequestCode = player:GetAttribute("MovementLastRequestCode"),
		BaseWalkSpeed = player:GetAttribute("BaseWalkSpeed"),
		EffectiveWalkSpeed = player:GetAttribute("EffectiveWalkSpeed"),
		HumanoidWalkSpeed = humanoid and humanoid.WalkSpeed or nil,
		CombatInputAcceptance = {
			ServiceReady = hud:GetAttribute("CombatInputAcceptanceServiceReady"),
			Version = hud:GetAttribute("CombatInputAcceptanceVersion"),
			Armed = hud:GetAttribute("CombatInputAcceptanceArmed"),
			Ready = hud:GetAttribute("CombatInputAcceptanceReady"),
			Passed = hud:GetAttribute("CombatInputAcceptancePassed"),
			Code = hud:GetAttribute("CombatInputAcceptanceCode"),
			CompletedScenarios = hud:GetAttribute("CombatInputAcceptanceCompletedScenarios"),
			RequiredScenarios = hud:GetAttribute("CombatInputAcceptanceRequiredScenarios"),
			PendingScenario = hud:GetAttribute("CombatInputAcceptancePendingScenario"),
			Active = hud:GetAttribute("CombatInputAcceptanceActive"),
			Scenario = hud:GetAttribute("CombatInputAcceptanceScenario"),
			ScenarioReady = hud:GetAttribute("CombatInputAcceptanceScenarioReady"),
			ScenarioPassed = hud:GetAttribute("CombatInputAcceptanceScenarioPassed"),
			ScenarioCode = hud:GetAttribute("CombatInputAcceptanceScenarioCode"),
			RequiredCount = hud:GetAttribute("CombatInputAcceptanceRequiredCount"),
			CompletedCount = hud:GetAttribute("CombatInputAcceptanceCompletedCount"),
			MissingCount = hud:GetAttribute("CombatInputAcceptanceMissingCount"),
			EventCount = hud:GetAttribute("CombatInputAcceptanceEventCount"),
			SourceMismatchCount = hud:GetAttribute("CombatInputAcceptanceSourceMismatchCount"),
			TouchLayoutPassed = hud:GetAttribute("CombatInputAcceptanceTouchLayoutPassed"),
			Mode = hud:GetAttribute("CombatInputAcceptanceMode"),
			Context = hud:GetAttribute("CombatInputAcceptanceContext"),
			PreferredInputName = hud:GetAttribute("CombatInputAcceptancePreferredInputName"),
			PlatformName = hud:GetAttribute("CombatInputAcceptancePlatformName"),
			ViewportWidth = hud:GetAttribute("CombatInputAcceptanceViewportWidth"),
			ViewportHeight = hud:GetAttribute("CombatInputAcceptanceViewportHeight"),
			LayoutRevision = hud:GetAttribute("CombatInputAcceptanceLayoutRevision"),
			Revision = hud:GetAttribute("CombatInputAcceptanceRevision"),
		},
	}
end

local function performanceQualityData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local worldWeapons = hud and hud:FindFirstChild("TriFrontWorldWeapons")
	local worldEffects = hud and hud:FindFirstChild("TriFrontWorldEffects")
	local vehicleLod = hud and hud:FindFirstChild("TriFrontVehicleVisualLod")
	local dustPart = Workspace:FindFirstChild("TriFrontWeatherDust")
	local fixture = Workspace:FindFirstChild("TriFrontPerformanceEffectFixture")
	local fixtureEmitter = fixture and fixture:FindFirstChild("QualityFixtureEmitter", true)
	local vehicleLodFixture = Workspace:FindFirstChild("TriFrontVehicleLodFixture")
	local vehicleLodFixtureCore = vehicleLodFixture and vehicleLodFixture:FindFirstChild("Core")
	local vehicleLodFixtureSecondary = vehicleLodFixture and vehicleLodFixture:FindFirstChild("Secondary")
	local vehicleLodFixtureDetail = vehicleLodFixture and vehicleLodFixture:FindFirstChild("Detail")
	if not hud
		or not hud:IsA("ScreenGui")
		or not worldWeapons
		or not worldWeapons:IsA("Folder")
		or not worldEffects
		or not worldEffects:IsA("Folder")
		or not vehicleLod
		or not vehicleLod:IsA("Folder")
		or not dustPart
		or not dustPart:IsA("BasePart")
	then
		return nil
	end
	return {
		Ready = hud:GetAttribute("PerformanceQualityReady"),
		Version = hud:GetAttribute("PerformanceQualityVersion"),
		Profile = hud:GetAttribute("PerformanceQualityProfile"),
		Reason = hud:GetAttribute("PerformanceQualityReason"),
		Revision = hud:GetAttribute("PerformanceQualityRevision"),
		Forced = hud:GetAttribute("PerformanceQualityForced"),
		SampleFps = hud:GetAttribute("PerformanceQualitySampleFps"),
		AcceptanceReady = hud:GetAttribute("PerformanceAcceptanceReady"),
		AcceptancePassed = hud:GetAttribute("PerformanceAcceptancePassed"),
		AcceptanceCode = hud:GetAttribute("PerformanceAcceptanceCode"),
		AcceptanceSampleCount = hud:GetAttribute("PerformanceAcceptanceSampleCount"),
		AcceptanceWindowSeconds = hud:GetAttribute("PerformanceAcceptanceWindowSeconds"),
		AcceptanceAverageFps = hud:GetAttribute("PerformanceAcceptanceAverageFps"),
		AcceptanceP10Fps = hud:GetAttribute("PerformanceAcceptanceP10Fps"),
		AcceptanceMinimumFps = hud:GetAttribute("PerformanceAcceptanceMinimumFps"),
		AcceptanceContext = hud:GetAttribute("PerformanceAcceptanceContext"),
		AcceptanceInputMode = hud:GetAttribute("PerformanceAcceptanceInputMode"),
		AcceptanceProfile = hud:GetAttribute("PerformanceAcceptanceProfile"),
		AcceptanceViewportWidth = hud:GetAttribute("PerformanceAcceptanceViewportWidth"),
		AcceptanceViewportHeight = hud:GetAttribute("PerformanceAcceptanceViewportHeight"),
		LowSamples = hud:GetAttribute("PerformanceQualityLowSamples"),
		HighSamples = hud:GetAttribute("PerformanceQualityHighSamples"),
		Cooldown = hud:GetAttribute("PerformanceQualityCooldown"),
		DustRateScale = hud:GetAttribute("PerformanceQualityDustRateScale"),
		WorldEffectRateScale = hud:GetAttribute("PerformanceQualityWorldEffectRateScale"),
		WorldWeaponMaxVisible = hud:GetAttribute("PerformanceQualityWorldWeaponMaxVisible"),
		WorldWeaponMaxDistance = hud:GetAttribute("PerformanceQualityWorldWeaponMaxDistance"),
		WorldWeaponRefreshSeconds = hud:GetAttribute("PerformanceQualityWorldWeaponRefreshSeconds"),
		WeatherQualityProfile = dustPart:GetAttribute("QualityProfile"),
		WeatherDustRateScale = dustPart:GetAttribute("QualityRateScale"),
		WeatherBaseDustRate = dustPart:GetAttribute("BaseDustRate"),
		WeatherEffectiveDustRate = dustPart:GetAttribute("EffectiveDustRate"),
		WorldWeaponQualityProfile = worldWeapons:GetAttribute("QualityProfile"),
		WorldWeaponEffectiveMaxVisible = worldWeapons:GetAttribute("MaxVisible"),
		WorldWeaponEffectiveMaxDistance = worldWeapons:GetAttribute("MaxRenderDistance"),
		WorldWeaponEffectiveRefreshSeconds = worldWeapons:GetAttribute("RefreshSeconds"),
		WorldWeaponActiveModelCount = worldWeapons:GetAttribute("ActiveModelCount"),
		WorldWeaponActivePartCount = worldWeapons:GetAttribute("ActivePartCount"),
		WorldEffectReady = worldEffects:GetAttribute("Ready"),
		WorldEffectSpecVersion = worldEffects:GetAttribute("SpecVersion"),
		WorldEffectQualityProfile = worldEffects:GetAttribute("QualityProfile"),
		WorldEffectEffectiveRateScale = worldEffects:GetAttribute("RateScale"),
		WorldEffectTrackedEmitterCount = worldEffects:GetAttribute("TrackedEmitterCount"),
		WorldEffectEnabledEmitterCount = worldEffects:GetAttribute("EnabledEmitterCount"),
		WorldEffectBaseRateTotal = worldEffects:GetAttribute("BaseRateTotal"),
		WorldEffectEffectiveRateTotal = worldEffects:GetAttribute("EffectiveRateTotal"),
		WorldEffectRevision = worldEffects:GetAttribute("Revision"),
		VehicleLodReady = vehicleLod:GetAttribute("Ready"),
		VehicleLodSpecVersion = vehicleLod:GetAttribute("SpecVersion"),
		VehicleLodMode = vehicleLod:GetAttribute("Mode"),
		VehicleLodQualityProfile = vehicleLod:GetAttribute("QualityProfile"),
		VehicleLodRefreshSeconds = vehicleLod:GetAttribute("RefreshSeconds"),
		VehicleLodTrackedVehicleCount = vehicleLod:GetAttribute("TrackedVehicleCount"),
		VehicleLodTrackedPartCount = vehicleLod:GetAttribute("TrackedPartCount"),
		VehicleLodCorePartCount = vehicleLod:GetAttribute("CorePartCount"),
		VehicleLodSecondaryPartCount = vehicleLod:GetAttribute("SecondaryPartCount"),
		VehicleLodDetailPartCount = vehicleLod:GetAttribute("DetailPartCount"),
		VehicleLodVisibleScalablePartCount = vehicleLod:GetAttribute(
			"VisibleScalablePartCount"
		),
		VehicleLodCulledScalablePartCount = vehicleLod:GetAttribute(
			"CulledScalablePartCount"
		),
		VehicleLodLocalOccupiedVehicleCount = vehicleLod:GetAttribute(
			"LocalOccupiedVehicleCount"
		),
		VehicleLodCameraAvailable = vehicleLod:GetAttribute("CameraAvailable"),
		VehicleLodRevision = vehicleLod:GetAttribute("Revision"),
		VehicleLodFixtureCoreModifier = if vehicleLodFixtureCore
				and vehicleLodFixtureCore:IsA("BasePart")
			then vehicleLodFixtureCore.LocalTransparencyModifier
			else nil,
		VehicleLodFixtureSecondaryModifier = if vehicleLodFixtureSecondary
				and vehicleLodFixtureSecondary:IsA("BasePart")
			then vehicleLodFixtureSecondary.LocalTransparencyModifier
			else nil,
		VehicleLodFixtureDetailModifier = if vehicleLodFixtureDetail
				and vehicleLodFixtureDetail:IsA("BasePart")
			then vehicleLodFixtureDetail.LocalTransparencyModifier
			else nil,
		WorldEffectFixtureBaseRate = if fixtureEmitter and fixtureEmitter:IsA("ParticleEmitter")
			then fixtureEmitter:GetAttribute(Config.PerformanceQuality.WorldEffectBaseRateAttribute)
			else nil,
		WorldEffectFixtureRate = if fixtureEmitter and fixtureEmitter:IsA("ParticleEmitter")
			then fixtureEmitter.Rate
			else nil,
	}
end

local function damageFeedbackData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local telemetry = hud and hud:FindFirstChild("TriFrontInfantryDamageFeedback")
	local layer = hud and hud:FindFirstChild("InfantryDamageFeedback")
	if not hud
		or not hud:IsA("ScreenGui")
		or not telemetry
		or not telemetry:IsA("Folder")
		or not layer
		or not layer:IsA("Frame")
	then
		return nil
	end
	local renderedEdgeFrameCount = 0
	local gradientCount = 0
	local maximumOpacity = 0
	local minimumOpacity = 1
	local renderedOpacityByName = {}
	for _, edgeName in { "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" } do
		local edge = layer:FindFirstChild(edgeName)
		if edge and edge:IsA("Frame") then
			renderedEdgeFrameCount += 1
			local opacity = 1 - edge.BackgroundTransparency
			renderedOpacityByName[edgeName] = opacity
			maximumOpacity = math.max(maximumOpacity, opacity)
			minimumOpacity = math.min(minimumOpacity, opacity)
			local gradient = edge:FindFirstChild("InwardFade")
			if gradient and gradient:IsA("UIGradient") then
				gradientCount += 1
			end
		end
	end
	return {
		Ready = telemetry:GetAttribute("Ready"),
		SpecVersion = telemetry:GetAttribute("SpecVersion"),
		Mode = telemetry:GetAttribute("Mode"),
		DirectionReady = telemetry:GetAttribute("DirectionReady"),
		DirectionSignalVersion = telemetry:GetAttribute("DirectionSignalVersion"),
		DirectionSignalMode = telemetry:GetAttribute("DirectionSignalMode"),
		Bound = telemetry:GetAttribute("Bound"),
		Active = telemetry:GetAttribute("Active"),
		Context = telemetry:GetAttribute("Context"),
		EdgeFrameCount = telemetry:GetAttribute("EdgeFrameCount"),
		EventSerial = telemetry:GetAttribute("EventSerial"),
		LastDamageAmount = telemetry:GetAttribute("LastDamageAmount"),
		LastDamageFraction = telemetry:GetAttribute("LastDamageFraction"),
		PeakFlashIntensity = telemetry:GetAttribute("PeakFlashIntensity"),
		DirectionSignalSerial = telemetry:GetAttribute("DirectionSignalSerial"),
		DirectionSignalAcceptedCount = telemetry:GetAttribute("DirectionSignalAcceptedCount"),
		DirectionSignalAppliedCount = telemetry:GetAttribute("DirectionSignalAppliedCount"),
		DirectionSignalRejectedCount = telemetry:GetAttribute("DirectionSignalRejectedCount"),
		DirectionSignalExpiredCount = telemetry:GetAttribute("DirectionSignalExpiredCount"),
		DirectionEventSerial = telemetry:GetAttribute("DirectionEventSerial"),
		DirectionActive = telemetry:GetAttribute("DirectionActive"),
		DirectionCode = telemetry:GetAttribute("DirectionCode"),
		DominantEdge = telemetry:GetAttribute("DominantEdge"),
		LastDirectionalSourceId = telemetry:GetAttribute("LastDirectionalSourceId"),
		LastDirectionalAttackerUserId = telemetry:GetAttribute("LastDirectionalAttackerUserId"),
		LastDirectionalDamage = telemetry:GetAttribute("LastDirectionalDamage"),
		LastDirectionalSourcePosition = telemetry:GetAttribute("LastDirectionalSourcePosition"),
		TopEdgeScale = telemetry:GetAttribute("TopEdgeScale"),
		BottomEdgeScale = telemetry:GetAttribute("BottomEdgeScale"),
		LeftEdgeScale = telemetry:GetAttribute("LeftEdgeScale"),
		RightEdgeScale = telemetry:GetAttribute("RightEdgeScale"),
		TopEdgeIntensity = telemetry:GetAttribute("TopEdgeIntensity"),
		BottomEdgeIntensity = telemetry:GetAttribute("BottomEdgeIntensity"),
		LeftEdgeIntensity = telemetry:GetAttribute("LeftEdgeIntensity"),
		RightEdgeIntensity = telemetry:GetAttribute("RightEdgeIntensity"),
		FlashIntensity = telemetry:GetAttribute("FlashIntensity"),
		LowHealthIntensity = telemetry:GetAttribute("LowHealthIntensity"),
		EdgeIntensity = telemetry:GetAttribute("EdgeIntensity"),
		HealthRatio = telemetry:GetAttribute("HealthRatio"),
		Downed = telemetry:GetAttribute("Downed"),
		Dead = telemetry:GetAttribute("Dead"),
		LayerVisible = telemetry:GetAttribute("LayerVisible"),
		Revision = telemetry:GetAttribute("Revision"),
		RenderedEdgeFrameCount = renderedEdgeFrameCount,
		GradientCount = gradientCount,
		RenderedMaximumOpacity = maximumOpacity,
		RenderedMinimumOpacity = if renderedEdgeFrameCount == 4 then minimumOpacity else 0,
		RenderedOpacitySpread = if renderedEdgeFrameCount == 4
			then maximumOpacity - minimumOpacity
			else 0,
		TopRenderedOpacity = renderedOpacityByName.TopEdge or 0,
		BottomRenderedOpacity = renderedOpacityByName.BottomEdge or 0,
		LeftRenderedOpacity = renderedOpacityByName.LeftEdge or 0,
		RightRenderedOpacity = renderedOpacityByName.RightEdge or 0,
		LiveLayerVisible = layer.Visible,
	}
end

local function economyHudData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local statusPanel = hud and hud:FindFirstChild("StatusPanel")
	local score = statusPanel and statusPanel:FindFirstChild("Score")
	local wallet = statusPanel and statusPanel:FindFirstChild("Wallet")
	local leaderstats = player:FindFirstChild("leaderstats")
	local leaderScore = leaderstats and leaderstats:FindFirstChild("Score")
	if not statusPanel
		or not statusPanel:IsA("Frame")
		or not score
		or not score:IsA("TextLabel")
		or not wallet
		or not wallet:IsA("TextLabel")
		or not leaderScore
		or not leaderScore:IsA("IntValue")
	then
		return nil
	end
	return {
		EconomyReady = player:GetAttribute("EconomyReady"),
		RoundScore = player:GetAttribute("RoundScore"),
		SessionScore = player:GetAttribute("SessionScore"),
		Credits = player:GetAttribute("Credits"),
		Kills = player:GetAttribute("Kills"),
		Deaths = player:GetAttribute("Deaths"),
		SalaryStatus = player:GetAttribute("SalaryStatus"),
		SalaryRemaining = player:GetAttribute("SalaryRemaining"),
		SalaryRequired = player:GetAttribute("SalaryRequired"),
		SalaryActivitySource = player:GetAttribute("SalaryActivitySource"),
		SalaryActivitySerial = player:GetAttribute("SalaryActivitySerial"),
		SalaryGraceRemaining = player:GetAttribute("SalaryGraceRemaining"),
		SalaryTrustedRequired = player:GetAttribute("SalaryTrustedRequired"),
		ReserveStipendStatus = player:GetAttribute("ReserveStipendStatus"),
		ReserveStipendRemaining = player:GetAttribute("ReserveStipendRemaining"),
		ReserveStipendRequired = player:GetAttribute("ReserveStipendRequired"),
		ReserveStipendRoundCount = player:GetAttribute("ReserveStipendRoundCount"),
		ReserveStipendRoundCap = player:GetAttribute("ReserveStipendRoundCap"),
		ReserveStipendCredits = player:GetAttribute("ReserveStipendCredits"),
		LeaderScore = leaderScore.Value,
		HudEconomyReady = statusPanel:GetAttribute("EconomyReady"),
		HudRoundScore = statusPanel:GetAttribute("RoundScore"),
		HudSessionScore = statusPanel:GetAttribute("SessionScore"),
		HudCredits = statusPanel:GetAttribute("Credits"),
		HudKills = statusPanel:GetAttribute("Kills"),
		HudDeaths = statusPanel:GetAttribute("Deaths"),
		HudSalaryStatus = statusPanel:GetAttribute("SalaryStatus"),
		HudSalaryRemaining = statusPanel:GetAttribute("SalaryRemaining"),
		HudSalaryRequired = statusPanel:GetAttribute("SalaryRequired"),
		HudSalaryActivitySource = statusPanel:GetAttribute("SalaryActivitySource"),
		HudSalaryActivitySerial = statusPanel:GetAttribute("SalaryActivitySerial"),
		HudSalaryGraceRemaining = statusPanel:GetAttribute("SalaryGraceRemaining"),
		HudSalaryTrustedRequired = statusPanel:GetAttribute("SalaryTrustedRequired"),
		HudReserveStipendStatus = statusPanel:GetAttribute("ReserveStipendStatus"),
		HudReserveStipendRemaining = statusPanel:GetAttribute("ReserveStipendRemaining"),
		HudReserveStipendRoundCount = statusPanel:GetAttribute("ReserveStipendRoundCount"),
		HudReserveStipendRoundCap = statusPanel:GetAttribute("ReserveStipendRoundCap"),
		Compact = statusPanel:GetAttribute("EconomyCompact"),
		Visible = statusPanel.Visible and score.Visible and wallet.Visible,
		ScoreText = score.Text,
		WalletText = wallet.Text,
		ScoreTextFits = score.TextFits,
		WalletTextFits = wallet.TextFits,
	}
end

local function roundDebriefHudData()
	local state = gameState:FindFirstChild(Config.RoundDebrief.FolderName)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local topBar = hud and hud:FindFirstChild("TopBar")
	local roundLabel = topBar and topBar:FindFirstChild("Round")
	local overlay = hud and hud:FindFirstChild("RoundDebrief")
	local panel = overlay and overlay:FindFirstChild("Panel")
	local crosshair = hud and hud:FindFirstChild("Crosshair")
	local gunReticle = hud and hud:FindFirstChild("JetGunReticle")
	local title = panel and panel:FindFirstChild("Title")
	local outcome = panel and panel:FindFirstChild("Outcome")
	local personal = panel and panel:FindFirstChild("Personal")
	local footer = panel and panel:FindFirstChild("Footer")
	if not state
		or not state:IsA("Folder")
		or not overlay
		or not overlay:IsA("Frame")
		or not roundLabel
		or not roundLabel:IsA("TextLabel")
		or not panel
		or not panel:IsA("Frame")
		or not title
		or not title:IsA("TextLabel")
		or not outcome
		or not outcome:IsA("TextLabel")
		or not personal
		or not personal:IsA("TextLabel")
		or not footer
		or not footer:IsA("TextLabel")
	then
		return nil
	end
	local entryCount = 0
	for _, child in state:GetChildren() do
		if child:IsA("Folder") then entryCount += 1 end
	end
	local rows = {}
	local visibleRowCount = 0
	for index = 1, Config.RoundDebrief.MaxLeaders do
		local row = panel:FindFirstChild("Rank" .. tostring(index))
		if not row or not row:IsA("TextLabel") then return nil end
		if row.Visible then visibleRowCount += 1 end
		table.insert(rows, {
			Visible = row.Visible,
			Rank = row:GetAttribute("Rank"),
			UserId = row:GetAttribute("UserId"),
			TeamId = row:GetAttribute("TeamId"),
			RoundScore = row:GetAttribute("RoundScore"),
			Text = row.Text,
			TextFits = row.TextFits,
		})
	end
	local entryName = Config.RoundDebrief.EntryName(player.UserId)
	local localEntry = if entryName then state:FindFirstChild(entryName) else nil
	return {
		Ready = gameState:GetAttribute("RoundDebriefReady") == true and overlay:GetAttribute("Ready") == true,
		Version = state:GetAttribute("Version"),
		GameStateVersion = gameState:GetAttribute("RoundDebriefVersion"),
		Active = state:GetAttribute("Active"),
		RoundNumber = state:GetAttribute("RoundNumber"),
		WinnerTeamId = state:GetAttribute("WinnerTeamId"),
		Revision = state:GetAttribute("Revision"),
		PlayerCount = state:GetAttribute("PlayerCount"),
		TopCount = state:GetAttribute("TopCount"),
		VictoryEndsAt = state:GetAttribute("VictoryEndsAt"),
		ResolutionCode = state:GetAttribute("ResolutionCode"),
		GameStateRoundLimitVersion = gameState:GetAttribute("RoundLimitVersion"),
		RoundMaximumSeconds = gameState:GetAttribute("RoundMaximumSeconds"),
		RoundStartedAt = gameState:GetAttribute("RoundStartedAt"),
		RoundEndsAt = gameState:GetAttribute("RoundEndsAt"),
		RoundResolution = gameState:GetAttribute("RoundResolution"),
		RoundLabelLimitVersion = roundLabel:GetAttribute("RoundLimitVersion"),
		RoundLabelPhase = roundLabel:GetAttribute("Phase"),
		RoundLabelCountdownSeconds = roundLabel:GetAttribute("CountdownSeconds"),
		RoundLabelText = roundLabel.Text,
		RoundLabelTextFits = roundLabel.TextFits,
		EntryCount = entryCount,
		LocalEntryPresent = localEntry ~= nil and localEntry:IsA("Folder"),
		LocalEntryRank = if localEntry then localEntry:GetAttribute("Rank") else 0,
		LocalEntryRoundScore = if localEntry then localEntry:GetAttribute("RoundScore") else 0,
		LocalEntryWinner = if localEntry then localEntry:GetAttribute("Winner") else false,
		OverlayVisible = overlay.Visible,
		HudVisible = overlay:GetAttribute("Visible"),
		HudVersion = overlay:GetAttribute("Version"),
		HudRevision = overlay:GetAttribute("Revision"),
		HudRoundNumber = overlay:GetAttribute("RoundNumber"),
		HudWinnerTeamId = overlay:GetAttribute("WinnerTeamId"),
		HudOutcome = overlay:GetAttribute("Outcome"),
		HudPlayerCount = overlay:GetAttribute("PlayerCount"),
		HudTopCount = overlay:GetAttribute("TopCount"),
		HudLocalRank = overlay:GetAttribute("LocalRank"),
		HudLocalRoundScore = overlay:GetAttribute("LocalRoundScore"),
		CountdownSeconds = overlay:GetAttribute("CountdownSeconds"),
		TextFits = overlay:GetAttribute("TextFits"),
		FooterTextFits = footer.TextFits,
		PanelWidth = panel:GetAttribute("PanelWidth"),
		PanelHeight = panel:GetAttribute("PanelHeight"),
		PanelCompact = panel:GetAttribute("Compact"),
		TitleText = title.Text,
		OutcomeText = outcome.Text,
		PersonalText = personal.Text,
		FooterText = footer.Text,
		VisibleRowCount = visibleRowCount,
		Rows = rows,
		ShopOpen = hud:GetAttribute("ShopOpen") == true,
		InputContext = hud:GetAttribute("InputContext"),
		CrosshairVisible = crosshair ~= nil and crosshair:IsA("GuiObject") and crosshair.Visible,
		GunReticleVisible = gunReticle ~= nil and gunReticle:IsA("GuiObject") and gunReticle.Visible,
	}
end

local function killFeedHudData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local feed = hud and hud:FindFirstChild("KillFeed")
	if not hud or not hud:IsA("ScreenGui") or not feed or not feed:IsA("Frame") then
		return nil
	end
	local rowCount = 0
	local textFits = true
	for _, child in feed:GetChildren() do
		if child:IsA("TextLabel") then
			rowCount += 1
			textFits = textFits and child.TextFits
		end
	end
	return {
		Ready = feed:GetAttribute("Ready"),
		Version = feed:GetAttribute("Version"),
		Visible = feed.Visible,
		EntryCount = feed:GetAttribute("EntryCount"),
		RowCount = rowCount,
		NoOverflow = feed:GetAttribute("NoOverflow"),
		TextFits = textFits,
		CenterSafe = feed:GetAttribute("CenterSafe"),
		Width = feed:GetAttribute("Width"),
		LastSerial = feed:GetAttribute("LastSerial"),
		LastSourceId = feed:GetAttribute("LastSourceId"),
		LastAttackerUserId = feed:GetAttribute("LastAttackerUserId"),
		LastVictimUserId = feed:GetAttribute("LastVictimUserId"),
	}
end

local function baseHudData(baseId)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local topBar = hud and hud:FindFirstChild("TopBar")
	local baseStrip = topBar and topBar:FindFirstChild("BaseStrip")
	local card = baseStrip and baseStrip:FindFirstChild(baseId)
	local label = card and card:FindFirstChild("Label")
	if not card or not card:IsA("Frame") or not label or not label:IsA("TextLabel") then
		return nil
	end
	return {
		BaseId = baseId,
		OwnerTeamId = card:GetAttribute("OwnerTeamId"),
		CaptureTeamId = card:GetAttribute("CaptureTeamId"),
		CaptureProgress = card:GetAttribute("CaptureProgress"),
		Contested = card:GetAttribute("Contested"),
		LeadingTeamId = card:GetAttribute("LeadingTeamId"),
		LeadAdvantage = card:GetAttribute("LeadAdvantage"),
		CaptureMultiplier = card:GetAttribute("CaptureMultiplier"),
		CaptureRevision = card:GetAttribute("CaptureRevision"),
		Visible = card.Visible and label.Visible,
		TextFits = label.TextFits,
		Text = label.Text,
	}
end

local function loadoutHudData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local statusPanel = hud and hud:FindFirstChild("StatusPanel")
	local rail = statusPanel and statusPanel:FindFirstChild("LoadoutRail")
	if not rail or not rail:IsA("Frame") then
		return nil
	end
	local buttons = rail:FindFirstChild("Buttons")
	local slotCount = 0
	local activeButtonCount = 0
	local pendingButtonCount = 0
	local ownedCount = 0
	local lockedCount = 0
	local activeLoadoutId = rail:GetAttribute("ActiveLoadoutId")
	local pendingLoadoutId = rail:GetAttribute("PendingLoadoutId")
	local slotsReady = buttons ~= nil and buttons:IsA("Frame")
	for _, loadout in Config.Loadouts do
		local button = buttons and buttons:FindFirstChild("Slot" .. tostring(loadout.Hotkey))
		if button and button:IsA("TextButton") then
			local owned = loadout.Free == true
				or (typeof(loadout.UnlockItemId) == "string" and player:GetAttribute("Owns_" .. loadout.UnlockItemId) == true)
			if owned then ownedCount += 1 else lockedCount += 1 end
			slotCount += 1
			slotsReady = slotsReady
				and button:GetAttribute("LoadoutId") == loadout.Id
				and button:GetAttribute("Slot") == loadout.Hotkey
				and button:GetAttribute("Enabled") == owned
				and button:GetAttribute("Locked") == (not owned)
			local isActive = button:GetAttribute("IsActive") == true
			local isPending = button:GetAttribute("IsPending") == true
			slotsReady = slotsReady
				and isActive == (loadout.Id == activeLoadoutId)
				and isPending == (loadout.Id == pendingLoadoutId)
			if isActive then
				activeButtonCount += 1
			end
			if isPending then
				pendingButtonCount += 1
			end
		else
			slotsReady = false
		end
	end
	return {
		ActiveLoadoutId = activeLoadoutId,
		PendingLoadoutId = pendingLoadoutId,
		SelectionState = rail:GetAttribute("SelectionState"),
		CardCount = rail:GetAttribute("CardCount"),
		Compact = rail:GetAttribute("Compact"),
		Expanded = rail:GetAttribute("Expanded"),
		Visible = rail.Visible,
		SlotCount = slotCount,
		SlotsReady = slotsReady,
		ActiveButtonCount = activeButtonCount,
		PendingButtonCount = pendingButtonCount,
		OwnedCount = ownedCount,
		LockedCount = lockedCount,
		LastLoadoutCode = rail:GetAttribute("LastLoadoutCode"),
		LastLoadoutId = rail:GetAttribute("LastLoadoutId"),
		SelectionSerial = rail:GetAttribute("SelectionSerial"),
	}
end

local function viewmodelData()
	local camera = Workspace.CurrentCamera
	local model = camera and camera:FindFirstChild("TriFrontRifleViewmodel")
	if not camera or not model or not model:IsA("Model") then
		return nil
	end
	local basePartCount = 0
	local roleCounts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			basePartCount += 1
			local role = descendant:GetAttribute("Role")
			if typeof(role) == "string" then
				roleCounts[role] = (roleCounts[role] or 0) + 1
			end
		end
	end
	local profileId = model:GetAttribute("ProfileId")
	local profile = RifleViewmodelSpec.ResolveProfile(profileId)
	return {
		ProfileId = profileId,
		WeaponName = model:GetAttribute("WeaponName"),
		Silhouette = model:GetAttribute("Silhouette"),
		SpecVersion = model:GetAttribute("SpecVersion"),
		PartCount = model:GetAttribute("PartCount"),
		PartBudget = model:GetAttribute("PartBudget"),
		BasePartCount = basePartCount,
		ExpectedPartCount = profile and #profile.Parts or 0,
		MuzzleFlashParticles = model:GetAttribute("MuzzleFlashParticles"),
		RootCount = roleCounts.Root or 0,
		MuzzleCount = roleCounts.Muzzle or 0,
		MagazineCount = roleCounts.Magazine or 0,
		LeftArmCount = roleCounts.LeftArm or 0,
		LeftHandCount = roleCounts.LeftHand or 0,
		ParentIsCamera = model.Parent == camera,
		GuiProfileId = (player:FindFirstChildOfClass("PlayerGui") and player.PlayerGui:FindFirstChild("TriFrontHUD"))
			and player.PlayerGui.TriFrontHUD:GetAttribute("ViewmodelProfileId") or nil,
	}
end

local function worldWeaponVisualData(targetUserId)
	if typeof(targetUserId) ~= "number" or targetUserId ~= math.floor(targetUserId) then return nil end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then return nil end
	local character = target.Character
	local modelCount = 0
	local model = nil
	if character then
		for _, child in character:GetChildren() do
			if child.Name == Config.WorldWeaponVisual.ModelName and child:IsA("Model") then
				modelCount += 1
				model = child
			end
		end
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local telemetry = hud and hud:FindFirstChild("TriFrontWorldWeapons")
	local controllerReady = telemetry ~= nil
		and telemetry:IsA("Folder")
		and telemetry:GetAttribute("Ready") == true
	local base: any = {
		Absent = model == nil,
		TargetUserId = target.UserId,
		ViewerUserId = player.UserId,
		LocalTarget = target == player,
		ModelCount = modelCount,
		ControllerReady = controllerReady,
		ControllerSpecVersion = telemetry and telemetry:GetAttribute("SpecVersion") or 0,
		ControllerProfileCount = telemetry and telemetry:GetAttribute("ProfileCount") or 0,
		ControllerPartBudget = telemetry and telemetry:GetAttribute("PartBudget") or 0,
		ControllerActiveModelCount = telemetry and telemetry:GetAttribute("ActiveModelCount") or 0,
		ControllerActivePartCount = telemetry and telemetry:GetAttribute("ActivePartCount") or 0,
		ControllerShotVisualVersion = telemetry and telemetry:GetAttribute("ShotVisualVersion") or 0,
		ControllerAcceptedShotCount = telemetry and telemetry:GetAttribute("AcceptedShotCount") or 0,
		ControllerLastShotShooterUserId = telemetry and telemetry:GetAttribute("LastShotShooterUserId") or 0,
		ControllerLastShotWeaponType = telemetry and telemetry:GetAttribute("LastShotWeaponType") or "",
		ControllerMotionVersion = telemetry and telemetry:GetAttribute("MotionVersion") or 0,
		ControllerSupportPoseVersion = telemetry and telemetry:GetAttribute("SupportPoseVersion") or 0,
		ControllerRecoilAnimationCount = telemetry and telemetry:GetAttribute("RecoilAnimationCount") or 0,
		ControllerActiveMotionCount = telemetry and telemetry:GetAttribute("ActiveMotionCount") or 0,
		ControllerActiveReloadCount = telemetry and telemetry:GetAttribute("ActiveReloadCount") or 0,
		ControllerActiveSupportPoseCount = telemetry and telemetry:GetAttribute("ActiveSupportPoseCount") or 0,
		TargetLoadoutId = target:GetAttribute("ActiveLoadoutId"),
		TargetLoadoutSpawnSerial = target:GetAttribute("LoadoutSpawnSerial"),
		TargetReloading = target:GetAttribute("Reloading") == true,
	}
	if not model or not character then return base end

	local basePartCount = 0
	local safePartCount = 0
	local anchoredPartCount = 0
	local weldCount = 0
	local gripMotorCount = 0
	local magazineMotorCount = 0
	local muzzleAttachmentCount = 0
	local supportAttachmentCount = 0
	local supportAttachment = nil
	local muzzleEmitterCount = 0
	local muzzleLightCount = 0
	local roleCounts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			basePartCount += 1
			if not descendant.Anchored
				and descendant.Massless
				and not descendant.CanCollide
				and not descendant.CanTouch
				and not descendant.CanQuery
				and not descendant.CastShadow
			then
				safePartCount += 1
			end
			if descendant.Anchored then anchoredPartCount += 1 end
			local role = descendant:GetAttribute("WorldWeaponRole")
			if typeof(role) == "string" then roleCounts[role] = (roleCounts[role] or 0) + 1 end
		elseif descendant:IsA("WeldConstraint") then
			weldCount += 1
		elseif descendant:IsA("Motor6D") and descendant.Name == Config.WorldWeaponVisual.GripMotorName then
			gripMotorCount += 1
		elseif descendant:IsA("Motor6D") and descendant.Name == Config.WorldWeaponVisual.MagazineMotorName then
			magazineMotorCount += 1
		elseif descendant:IsA("Attachment")
			and descendant.Name == Config.WorldWeaponVisual.ShotVisual.AttachmentName
		then
			muzzleAttachmentCount += 1
		elseif descendant:IsA("Attachment")
			and descendant.Name == Config.WorldWeaponVisual.SupportPose.TargetAttachmentName
		then
			supportAttachmentCount += 1
			supportAttachment = descendant
		elseif descendant:IsA("ParticleEmitter")
			and descendant.Name == Config.WorldWeaponVisual.ShotVisual.EmitterName
		then
			muzzleEmitterCount += 1
		elseif descendant:IsA("PointLight")
			and descendant.Name == Config.WorldWeaponVisual.ShotVisual.LightName
		then
			muzzleLightCount += 1
		end
	end
	local supportControlCount = 0
	local supportControl = nil
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		for _, child in humanoid:GetChildren() do
			if child:IsA("IKControl")
				and child.Name == Config.WorldWeaponVisual.SupportPose.ControlName
				and child:GetAttribute("OwnerUserId") == target.UserId
				and child:GetAttribute("ViewerUserId") == player.UserId
			then
				supportControlCount += 1
				supportControl = child
			end
		end
	end
	local profileId = model:GetAttribute("ProfileId")
	local profile = Config.WorldWeaponVisual.ResolveProfile(profileId)
	base.Absent = false
	base.ProfileId = profileId
	base.WeaponName = model:GetAttribute("WeaponName")
	base.Silhouette = model:GetAttribute("Silhouette")
	base.SpecVersion = model:GetAttribute("SpecVersion")
	base.SourceViewmodelVersion = model:GetAttribute("SourceViewmodelVersion")
	base.PartCount = model:GetAttribute("PartCount")
	base.PartBudget = model:GetAttribute("PartBudget")
	base.JointCount = model:GetAttribute("JointCount")
	base.JointBudget = model:GetAttribute("JointBudget")
	base.RigType = model:GetAttribute("RigType")
	base.GripPartName = model:GetAttribute("GripPartName")
	base.LoadoutSpawnSerial = model:GetAttribute("LoadoutSpawnSerial")
	base.Visible = model:GetAttribute("Visible")
	base.Ready = model:GetAttribute("Ready")
	base.ShotVisualVersion = model:GetAttribute("ShotVisualVersion")
	base.ShotSerial = model:GetAttribute("ShotSerial")
	base.LastShotShooterUserId = model:GetAttribute("LastShotShooterUserId")
	base.LastShotWeaponType = model:GetAttribute("LastShotWeaponType")
	base.LastShotOriginOffset = model:GetAttribute("LastShotOriginOffset")
	base.LastShotUsedMuzzleOrigin = model:GetAttribute("LastShotUsedMuzzleOrigin")
	base.MotionVersion = model:GetAttribute("MotionVersion")
	base.SupportPoseVersion = model:GetAttribute("SupportPoseVersion")
	base.SupportPoseReady = model:GetAttribute("SupportPoseReady")
	base.SupportPoseRigType = model:GetAttribute("SupportPoseRigType")
	base.SupportPoseWeight = model:GetAttribute("SupportPoseWeight")
	base.SupportPoseBaseWeight = model:GetAttribute("SupportPoseBaseWeight")
	base.SupportPoseActive = model:GetAttribute("SupportPoseActive")
	base.RecoilSerial = model:GetAttribute("RecoilSerial")
	base.Reloading = model:GetAttribute("Reloading")
	base.MotionActive = model:GetAttribute("MotionActive")
	base.RecoilAlpha = model:GetAttribute("RecoilAlpha")
	base.ReloadAlpha = model:GetAttribute("ReloadAlpha")
	base.MagazineAlpha = model:GetAttribute("MagazineAlpha")
	base.ParentIsCharacter = model.Parent == character
	base.BasePartCount = basePartCount
	base.ExpectedPartCount = profile and #profile.Parts or 0
	base.SafePartCount = safePartCount
	base.AnchoredPartCount = anchoredPartCount
	base.WeldCount = weldCount
	base.GripMotorCount = gripMotorCount
	base.MagazineMotorCount = magazineMotorCount
	base.MuzzleAttachmentCount = muzzleAttachmentCount
	base.SupportAttachmentCount = supportAttachmentCount
	base.MuzzleEmitterCount = muzzleEmitterCount
	base.MuzzleLightCount = muzzleLightCount
	base.SupportControlCount = supportControlCount
	base.SupportControlParentIsHumanoid = supportControl ~= nil and supportControl.Parent == humanoid
	base.SupportControlTargetMatches = supportControl ~= nil and supportControl.Target == supportAttachment
	base.SupportControlEnabled = supportControl and supportControl.Enabled or false
	base.SupportControlWeight = supportControl and supportControl.Weight or 0
	base.SupportChainRootName = supportControl and supportControl.ChainRoot and supportControl.ChainRoot.Name or ""
	base.SupportEndEffectorName = supportControl and supportControl.EndEffector and supportControl.EndEffector.Name or ""
	base.RootCount = roleCounts.Root or 0
	base.MuzzleCount = roleCounts.Muzzle or 0
	base.MagazineCount = roleCounts.Magazine or 0
	return base
end

local function shopHudData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local overlay = hud and hud:FindFirstChild("ShopOverlay")
	local panel = overlay and overlay:FindFirstChild("ShopPanel")
	local trigger = hud and hud:FindFirstChild("ShopOpenButton")
	local cards = panel and panel:FindFirstChild("Cards")
	local premiumCards = panel and panel:FindFirstChild("PremiumCards")
	local creditsTab = panel and panel:FindFirstChild("CreditsTab")
	local robuxTab = panel and panel:FindFirstChild("RobuxTab")
	local crosshair = hud and hud:FindFirstChild("Crosshair")
	local topBar = hud and hud:FindFirstChild("TopBar")
	local supporterHudBadge = topBar and topBar:FindFirstChild("SupporterBadge")
	if not hud
		or not hud:IsA("ScreenGui")
		or not overlay
		or not overlay:IsA("Frame")
		or not panel
		or not panel:IsA("Frame")
		or not trigger
		or not trigger:IsA("TextButton")
		or not cards
		or not cards:IsA("ScrollingFrame")
		or not premiumCards
		or not premiumCards:IsA("ScrollingFrame")
		or not creditsTab
		or not creditsTab:IsA("TextButton")
		or not robuxTab
		or not robuxTab:IsA("TextButton")
	then
		return nil
	end
	local itemData = {}
	local cardCount = 0
	local cardsReady = true
	local cardTextFits = true
	for _, itemId in Config.Shop.ItemOrder do
		local card = cards:FindFirstChild(itemId)
		local action = card and card:FindFirstChild("Action")
		local status = card and card:FindFirstChild("Status")
		local name = card and card:FindFirstChild("Name")
		local stats = card and card:FindFirstChild("Stats")
		local price = card and card:FindFirstChild("Price")
		if card
			and card:IsA("Frame")
			and action
			and action:IsA("TextButton")
			and status
			and status:IsA("TextLabel")
			and name
			and name:IsA("TextLabel")
			and stats
			and stats:IsA("TextLabel")
			and price
			and price:IsA("TextLabel")
		then
			cardCount += 1
			local textFits = name.TextFits and stats.TextFits and price.TextFits and status.TextFits and action.TextFits
			cardTextFits = cardTextFits and textFits
			itemData[itemId] = {
				Owned = card:GetAttribute("Owned"),
				Equipped = card:GetAttribute("Equipped"),
				ActiveArmor = card:GetAttribute("ActiveArmor"),
				AccessUnlocked = card:GetAttribute("AccessUnlocked"),
				VehicleType = card:GetAttribute("VehicleType"),
				LoadoutId = card:GetAttribute("LoadoutId"),
				Cost = card:GetAttribute("Cost"),
				DeploymentLimit = card:GetAttribute("DeploymentLimit"),
				DeploymentsUsed = card:GetAttribute("DeploymentsUsed"),
				DeploymentsRemaining = card:GetAttribute("DeploymentsRemaining"),
				DeploymentAvailable = card:GetAttribute("DeploymentAvailable"),
				StatusText = status.Text,
				ActionText = action.Text,
				Action = action:GetAttribute("Action"),
				ActionEnabled = action:GetAttribute("Enabled"),
				TextFits = textFits,
			}
		else
			cardsReady = false
		end
	end
	local premiumPassData = {}
	local premiumCardCount = 0
	local premiumCardsReady = true
	local premiumTextFits = true
	for _, passKey in Config.Monetization.PassOrder do
		local card = premiumCards:FindFirstChild(passKey)
		local action = card and card:FindFirstChild("Action")
		local name = card and card:FindFirstChild("Name")
		local description = card and card:FindFirstChild("Description")
		local benefit = card and card:FindFirstChild("Benefit")
		local price = card and card:FindFirstChild("Price")
		local status = card and card:FindFirstChild("Status")
		local ready = card ~= nil
			and card:IsA("Frame")
			and action ~= nil
			and action:IsA("TextButton")
			and name ~= nil
			and name:IsA("TextLabel")
			and description ~= nil
			and description:IsA("TextLabel")
			and benefit ~= nil
			and benefit:IsA("TextLabel")
			and price ~= nil
			and price:IsA("TextLabel")
			and status ~= nil
			and status:IsA("TextLabel")
		if ready then
			premiumCardCount += 1
			local textFits = name.TextFits
				and description.TextFits
				and benefit.TextFits
				and price.TextFits
				and status.TextFits
				and action.TextFits
			premiumTextFits = premiumTextFits and textFits
			premiumPassData[passKey] = {
				Configured = card:GetAttribute("Configured"),
				CatalogEnabled = card:GetAttribute("CatalogEnabled"),
				Owned = card:GetAttribute("Owned"),
				QueryStatus = card:GetAttribute("QueryStatus"),
				ProductInfoStatus = card:GetAttribute("ProductInfoStatus"),
				PriceInRobux = card:GetAttribute("PriceInRobux"),
				GameplayImpact = card:GetAttribute("GameplayImpact"),
				ThemeKey = card:GetAttribute("ThemeKey"),
				Action = action:GetAttribute("Action"),
				ActionEnabled = action:GetAttribute("Enabled"),
				ActionText = action.Text,
				PriceText = price.Text,
				StatusText = status.Text,
				TextFits = textFits,
			}
		else
			premiumCardsReady = false
			premiumTextFits = false
		end
	end
	local developerProductData = {}
	local developerProductCardCount = 0
	local developerProductCardsReady = true
	for _, productKey in Config.Monetization.ProductOrder do
		local card = premiumCards:FindFirstChild(productKey)
		local action = card and card:FindFirstChild("Action")
		local name = card and card:FindFirstChild("Name")
		local description = card and card:FindFirstChild("Description")
		local benefit = card and card:FindFirstChild("Benefit")
		local price = card and card:FindFirstChild("Price")
		local status = card and card:FindFirstChild("Status")
		local ready = card ~= nil
			and card:IsA("Frame")
			and action ~= nil
			and action:IsA("TextButton")
			and name ~= nil
			and name:IsA("TextLabel")
			and description ~= nil
			and description:IsA("TextLabel")
			and benefit ~= nil
			and benefit:IsA("TextLabel")
			and price ~= nil
			and price:IsA("TextLabel")
			and status ~= nil
			and status:IsA("TextLabel")
		if ready then
			developerProductCardCount += 1
			local textFits = name.TextFits
				and description.TextFits
				and benefit.TextFits
				and price.TextFits
				and status.TextFits
				and action.TextFits
			premiumTextFits = premiumTextFits and textFits
			developerProductData[productKey] = {
				Configured = card:GetAttribute("Configured"),
				CatalogEnabled = card:GetAttribute("CatalogEnabled"),
				ProductId = card:GetAttribute("ProductId"),
				CreditAmount = card:GetAttribute("CreditAmount"),
				ProductInfoStatus = card:GetAttribute("ProductInfoStatus"),
				PriceInRobux = card:GetAttribute("PriceInRobux"),
				PersistenceDurable = card:GetAttribute("PersistenceDurable"),
				GameplayImpact = card:GetAttribute("GameplayImpact"),
				Action = action:GetAttribute("Action"),
				ActionEnabled = action:GetAttribute("Enabled"),
				ActionText = action.Text,
				PriceText = price.Text,
				StatusText = status.Text,
				TextFits = textFits,
			}
		else
			developerProductCardsReady = false
			premiumTextFits = false
		end
	end
	local hudSize = hud.AbsoluteSize
	local panelSize = panel.AbsoluteSize
	return {
		ShopReady = player:GetAttribute("ShopReady"),
		PersistenceReady = panel:GetAttribute("PersistenceReady"),
		PersistenceStatus = panel:GetAttribute("PersistenceStatus"),
		PersistenceMode = panel:GetAttribute("PersistenceMode"),
		PersistenceCloudVerified = panel:GetAttribute("PersistenceCloudVerified"),
		PersistenceCloudHealthCode = panel:GetAttribute("PersistenceCloudHealthCode"),
		Open = overlay.Visible and overlay:GetAttribute("Open") == true and hud:GetAttribute("ShopOpen") == true,
		OverlayVisible = overlay.Visible,
		TriggerVisible = trigger.Visible,
		TriggerTextFits = trigger.TextFits,
		CrosshairVisible = if crosshair and crosshair:IsA("Frame") then crosshair.Visible else nil,
		Mode = panel:GetAttribute("Mode"),
		CreditsCardsVisible = cards.Visible,
		PremiumCardsVisible = premiumCards.Visible,
		CreditsTabTextFits = creditsTab.TextFits,
		RobuxTabTextFits = robuxTab.TextFits,
		CardCount = cardCount,
		ExpectedCardCount = panel:GetAttribute("CardCount"),
		CardsReady = cardsReady,
		CardTextFits = cardTextFits,
		PanelTextFits = panel:GetAttribute("TextFits"),
		PanelWithinViewport = panelSize.X <= hudSize.X + 0.5 and panelSize.Y <= hudSize.Y + 0.5,
		Compact = panel:GetAttribute("Compact"),
		CardsVertical = panel:GetAttribute("CardsVertical"),
		Busy = panel:GetAttribute("Busy"),
		Credits = panel:GetAttribute("Credits"),
		EquippedArmorId = panel:GetAttribute("EquippedArmorId"),
		ActiveArmorId = panel:GetAttribute("ActiveArmorId"),
		EquippedTacticalId = panel:GetAttribute("EquippedTacticalId"),
		ActiveTacticalId = panel:GetAttribute("ActiveTacticalId"),
		EquippedVehicleId = panel:GetAttribute("EquippedVehicleId"),
		Feedback = panel:GetAttribute("Feedback"),
		MonetizationReady = panel:GetAttribute("MonetizationReady"),
		MonetizationEnabled = panel:GetAttribute("MonetizationEnabled"),
		MonetizationCatalogStatus = panel:GetAttribute("MonetizationCatalogStatus"),
		MarketplacePassCatalogAuditCode = panel:GetAttribute("MarketplacePassCatalogAuditCode"),
		PremiumCardCount = premiumCardCount,
		ExpectedPremiumCardCount = panel:GetAttribute("PremiumCardCount"),
		PremiumCardsReady = panel:GetAttribute("PremiumCardsReady") == true and premiumCardsReady,
		PremiumTextFits = premiumTextFits,
		PremiumConfiguredCount = panel:GetAttribute("PremiumConfiguredCount"),
		PremiumOwnedCount = panel:GetAttribute("PremiumOwnedCount"),
		PremiumBusyPassKey = panel:GetAttribute("PremiumBusyPassKey"),
		PremiumAllCosmetic = panel:GetAttribute("PremiumAllCosmetic"),
		PremiumConfigured = panel:GetAttribute("PremiumConfigured"),
		PremiumOwned = panel:GetAttribute("PremiumOwned"),
		PremiumQueryStatus = panel:GetAttribute("PremiumQueryStatus"),
		PremiumProductInfoStatus = panel:GetAttribute("PremiumProductInfoStatus"),
		PremiumAction = panel:GetAttribute("PremiumAction"),
		PremiumActionEnabled = panel:GetAttribute("PremiumActionEnabled"),
		PremiumGameplayImpact = panel:GetAttribute("PremiumGameplayImpact"),
		PremiumPromptAttemptSerial = panel:GetAttribute("PremiumPromptAttemptSerial"),
		PremiumExternalPromptCount = panel:GetAttribute("PremiumExternalPromptCount"),
		PremiumExternalProductInfoQueryCount = panel:GetAttribute("PremiumExternalProductInfoQueryCount"),
		DeveloperProductsEnabled = panel:GetAttribute("DeveloperProductsEnabled"),
		DeveloperProductCatalogStatus = panel:GetAttribute("DeveloperProductCatalogStatus"),
		MarketplaceProductCatalogAuditCode = panel:GetAttribute("MarketplaceProductCatalogAuditCode"),
		MarketplaceDeveloperProductUniverseCatalogVerified =
			panel:GetAttribute("MarketplaceDeveloperProductUniverseCatalogVerified"),
		MarketplaceReceiptPersistenceCloudReady =
			panel:GetAttribute("MarketplaceReceiptPersistenceCloudReady"),
		MarketplaceReceiptPersistenceCloudCode =
			panel:GetAttribute("MarketplaceReceiptPersistenceCloudCode"),
		DeveloperProductCardCount = developerProductCardCount,
		ExpectedDeveloperProductCardCount = panel:GetAttribute("DeveloperProductCardCount"),
		DeveloperProductCardsReady = panel:GetAttribute("DeveloperProductCardsReady") == true
			and developerProductCardsReady,
		DeveloperProductConfiguredCount = panel:GetAttribute("DeveloperProductConfiguredCount"),
		DeveloperProductBusyKey = panel:GetAttribute("DeveloperProductBusyKey"),
		DeveloperProductsAllCredits = panel:GetAttribute("DeveloperProductsAllCredits"),
		DeveloperProductPromptAttemptSerial = panel:GetAttribute("DeveloperProductPromptAttemptSerial"),
		DeveloperProductExternalPromptCount = panel:GetAttribute("DeveloperProductExternalPromptCount"),
		DeveloperProductExternalInfoQueryCount = panel:GetAttribute("DeveloperProductExternalInfoQueryCount"),
		DeveloperProducts = developerProductData,
		SupporterTheme = hud:GetAttribute("SupporterTheme"),
		PremiumThemeActive = hud:GetAttribute("PremiumThemeActive"),
		PremiumThemeKey = hud:GetAttribute("PremiumThemeKey"),
		PremiumPassKey = hud:GetAttribute("PremiumPassKey"),
		SupporterHudBadgeVisible = if supporterHudBadge and supporterHudBadge:IsA("TextLabel") then supporterHudBadge.Visible else nil,
		PremiumPass = premiumPassData[Config.Monetization.PassOrder[1]],
		PremiumPasses = premiumPassData,
		Items = itemData,
	}
end

local function supporterBadgeData(targetUserId)
	local target = Players:GetPlayerByUserId(targetUserId)
	local character = target and target.Character
	local head = character and character:FindFirstChild("Head")
	local billboard = head and head:FindFirstChild("TriFrontSupporterBadge")
	local label = billboard and billboard:FindFirstChild("Label")
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local telemetry = hud and hud:FindFirstChild("TriFrontSupporterBadges")
	local topBar = hud and hud:FindFirstChild("TopBar")
	local localBadge = topBar and topBar:FindFirstChild("SupporterBadge")
	return {
		TargetExists = target ~= nil,
		Present = billboard ~= nil and billboard:IsA("BillboardGui"),
		OwnerUserId = billboard and billboard:GetAttribute("OwnerUserId") or 0,
		PassKey = billboard and billboard:GetAttribute("PassKey") or "",
		ThemeKey = billboard and billboard:GetAttribute("ThemeKey") or "",
		LabelText = if label and label:IsA("TextLabel") then label.Text else "",
		TelemetryReady = telemetry ~= nil and telemetry:GetAttribute("Ready") == true,
		ActiveCount = telemetry and telemetry:GetAttribute("ActiveCount") or 0,
		Revision = telemetry and telemetry:GetAttribute("Revision") or 0,
		LocalOwned = (tonumber(player:GetAttribute("MonetizationOwnedPassCount")) or 0) > 0,
		LocalTheme = hud ~= nil and hud:GetAttribute("PremiumThemeActive") == true,
		LocalPassKey = hud and hud:GetAttribute("PremiumPassKey") or "",
		LocalThemeKey = hud and hud:GetAttribute("PremiumThemeKey") or "NONE",
		LocalHudBadgeVisible = localBadge ~= nil and localBadge:IsA("TextLabel") and localBadge.Visible,
	}
end

local function persistenceWarningData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local warning = hud and hud:FindFirstChild("PersistenceWarning")
	if not hud
		or not hud:IsA("ScreenGui")
		or not warning
		or not warning:IsA("TextLabel")
	then
		return nil
	end
	return {
		Visible = warning.Visible,
		Text = warning.Text,
		TextFits = warning.TextFits,
		Status = warning:GetAttribute("Status"),
		ErrorCode = warning:GetAttribute("ErrorCode"),
		HudVisible = hud:GetAttribute("PersistenceWarningVisible"),
		PlayerStatus = player:GetAttribute("PersistenceStatus"),
		PlayerMode = player:GetAttribute("PersistenceMode"),
		LockStatus = player:GetAttribute("PersistenceLockStatus"),
		LockMode = player:GetAttribute("PersistenceLockMode"),
		LockRevision = player:GetAttribute("PersistenceLockRevision"),
		LockRefreshSerial = player:GetAttribute("PersistenceLockRefreshSerial"),
	}
end

local function weatherVisualData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local topBar = hud and hud:FindFirstChild("TopBar")
	local badge = topBar and topBar:FindFirstChild("Weather")
	local atmosphere = Lighting:FindFirstChild("TriFrontClientAtmosphere")
	local colorCorrection = Lighting:FindFirstChild("TriFrontWeatherColor")
	local bloom = Lighting:FindFirstChild("TriFrontWeatherBloom")
	local sunRays = Lighting:FindFirstChild("TriFrontWeatherSunRays")
	local clouds = Workspace.Terrain:FindFirstChild("TriFrontClientClouds")
	local dustPart = Workspace:FindFirstChild("TriFrontWeatherDust")
	local dust = dustPart and dustPart:FindFirstChild("Dust")
	if not hud
		or not hud:IsA("ScreenGui")
		or not badge
		or not badge:IsA("TextLabel")
		or not atmosphere
		or not atmosphere:IsA("Atmosphere")
		or not colorCorrection
		or not colorCorrection:IsA("ColorCorrectionEffect")
		or not bloom
		or not bloom:IsA("BloomEffect")
		or not sunRays
		or not sunRays:IsA("SunRaysEffect")
		or not clouds
		or not clouds:IsA("Clouds")
		or not dustPart
		or not dustPart:IsA("BasePart")
		or not dust
		or not dust:IsA("ParticleEmitter")
	then
		return nil
	end
	return {
		WeatherId = badge:GetAttribute("WeatherId"),
		DisplayName = badge:GetAttribute("DisplayName"),
		WeatherRevision = badge:GetAttribute("WeatherRevision"),
		VisualRevision = badge:GetAttribute("VisualRevision"),
		VisualReady = hud:GetAttribute("WeatherReady"),
		BadgeVisible = badge.Visible,
		CompactHidden = badge:GetAttribute("CompactHidden"),
		Text = badge.Text,
		TextFits = badge.TextFits,
		AtmosphereDensity = atmosphere.Density,
		AtmosphereHaze = atmosphere.Haze,
		CloudCover = clouds.Cover,
		CloudDensity = clouds.Density,
		CloudsEnabled = clouds.Enabled,
		Saturation = colorCorrection.Saturation,
		BloomIntensity = bloom.Intensity,
		BloomSize = bloom.Size,
		BloomThreshold = bloom.Threshold,
		SunRaysIntensity = sunRays.Intensity,
		SunRaysSpread = sunRays.Spread,
		DustEnabled = dust.Enabled,
		DustRate = dust.Rate,
		DustBaseRate = dustPart:GetAttribute("BaseDustRate"),
		DustEffectiveRate = dustPart:GetAttribute("EffectiveDustRate"),
		QualityProfile = dustPart:GetAttribute("QualityProfile"),
		QualityRateScale = dustPart:GetAttribute("QualityRateScale"),
		DustWeatherId = dustPart:GetAttribute("WeatherId"),
		DustVisualRevision = dustPart:GetAttribute("VisualRevision"),
		GameStateWeatherId = gameState:GetAttribute("WeatherId"),
		GameStateWeatherRevision = gameState:GetAttribute("WeatherRevision"),
	}
end

local function invokeAudioAutomation(action, value)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local automation = hud and hud:FindFirstChild("AudioAutomation")
	if not automation or not automation:IsA("BindableFunction") then
		return nil
	end
	return automation:Invoke(action, value)
end

local function invokeHapticFeedbackAutomation(action, value)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local automation = hud and hud:FindFirstChild("HapticFeedbackAutomation")
	if not automation or not automation:IsA("BindableFunction") then
		return nil
	end
	return automation:Invoke(action, value)
end

local function spotHudData()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	local layer = hud and hud:FindFirstChild("TriFrontSpotMarkers")
	local status = hud and hud:FindFirstChild("SpotStatus")
	if not hud
		or not hud:IsA("ScreenGui")
		or not layer
		or not layer:IsA("Folder")
		or not status
		or not status:IsA("TextLabel")
	then
		return nil
	end
	local targetKeys = {}
	local targetTypes = {}
	local markerCount = 0
	local labelsFit = true
	for _, child in playerGui:GetChildren() do
		if child:IsA("BillboardGui") and child:GetAttribute("TriFrontSpotMarker") == true then
			markerCount += 1
			local targetKey = child:GetAttribute("TargetKey")
			local targetType = child:GetAttribute("TargetType")
			if typeof(targetKey) == "string" and targetKey ~= "" then
				targetKeys[targetKey] = true
				targetTypes[targetKey] = targetType
			end
			local distance = child:FindFirstChild("Distance")
			labelsFit = labelsFit and distance ~= nil and distance:IsA("TextLabel") and distance.TextFits
		end
	end
	return {
		HudReady = hud:GetAttribute("SpotHudReady"),
		ActiveCount = layer:GetAttribute("ActiveCount"),
		MarkerCount = markerCount,
		TargetKeys = targetKeys,
		TargetTypes = targetTypes,
		LabelsFit = labelsFit,
		LastAction = layer:GetAttribute("LastAction"),
		LastTargetKey = layer:GetAttribute("LastTargetKey"),
		Revision = layer:GetAttribute("Revision"),
		StatusText = status.Text,
		StatusVisible = status.TextTransparency < 1,
		RequestSerial = layer:GetAttribute("RequestSerial"),
		LastResultCode = layer:GetAttribute("LastResultCode"),
		LastResultTargetKey = layer:GetAttribute("LastResultTargetKey"),
		LastResultTargetType = layer:GetAttribute("LastResultTargetType"),
		CooldownRemaining = layer:GetAttribute("CooldownRemaining"),
		LastRemoteAction = layer:GetAttribute("LastRemoteAction"),
		LastRemoteTargetKey = layer:GetAttribute("LastRemoteTargetKey"),
		LastRemoteTargetType = layer:GetAttribute("LastRemoteTargetType"),
		LastRemoteTargetAvailable = layer:GetAttribute("LastRemoteTargetAvailable"),
		LastMarkerReject = layer:GetAttribute("LastMarkerReject"),
		RemoteRevision = layer:GetAttribute("RemoteRevision"),
	}
end

local function networkAcceptanceData()
	return {
		Version = player:GetAttribute("NetworkAcceptanceVersion"),
		Ready = player:GetAttribute("NetworkAcceptanceReady"),
		Passed = player:GetAttribute("NetworkAcceptancePassed"),
		Code = player:GetAttribute("NetworkAcceptanceCode"),
		CompletedScenarios = player:GetAttribute("NetworkAcceptanceCompletedScenarios"),
		RequiredScenarios = player:GetAttribute("NetworkAcceptanceRequiredScenarios"),
		PendingScenario = player:GetAttribute("NetworkAcceptancePendingScenario"),
		Active = player:GetAttribute("NetworkAcceptanceActive"),
		Scenario = player:GetAttribute("NetworkAcceptanceScenario"),
		ScenarioReady = player:GetAttribute("NetworkAcceptanceScenarioReady"),
		ScenarioPassed = player:GetAttribute("NetworkAcceptanceScenarioPassed"),
		ScenarioCode = player:GetAttribute("NetworkAcceptanceScenarioCode"),
		ExpectedCount = player:GetAttribute("NetworkAcceptanceExpectedCount"),
		ObservedCount = player:GetAttribute("NetworkAcceptanceObservedCount"),
		ReceivedCount = player:GetAttribute("NetworkAcceptanceReceivedCount"),
		AcceptedCount = player:GetAttribute("NetworkAcceptanceAcceptedCount"),
		RejectedCount = player:GetAttribute("NetworkAcceptanceRejectedCount"),
		InTargetCount = player:GetAttribute("NetworkAcceptanceInTargetCount"),
		SequenceGapCount = player:GetAttribute("NetworkAcceptanceSequenceGapCount"),
		SequenceViolationCount = player:GetAttribute("NetworkAcceptanceSequenceViolationCount"),
		AcceptancePercent = player:GetAttribute("NetworkAcceptanceAcceptancePercent"),
		InTargetPercent = player:GetAttribute("NetworkAcceptanceInTargetPercent"),
		AverageAgeMs = player:GetAttribute("NetworkAcceptanceAverageAgeMs"),
		P95AgeMs = player:GetAttribute("NetworkAcceptanceP95AgeMs"),
		MaximumAgeMs = player:GetAttribute("NetworkAcceptanceMaximumAgeMs"),
		PacketLossPercent = player:GetAttribute("NetworkAcceptancePacketLossPercent"),
		ContextLoadoutId = player:GetAttribute("NetworkAcceptanceContextLoadoutId"),
		ContextStartAmmo = player:GetAttribute("NetworkAcceptanceContextStartAmmo"),
		ContextMagazineSize = player:GetAttribute("NetworkAcceptanceContextMagazineSize"),
		ContextFireIntervalMs = player:GetAttribute("NetworkAcceptanceContextFireIntervalMs"),
		GameplayObservedCount = player:GetAttribute("NetworkAcceptanceGameplayObservedCount"),
		GameplayAppliedCount = player:GetAttribute("NetworkAcceptanceGameplayAppliedCount"),
		GameplayRejectedCount = player:GetAttribute("NetworkAcceptanceGameplayRejectedCount"),
		GameplayMissingCount = player:GetAttribute("NetworkAcceptanceGameplayMissingCount"),
		GameplayViolationCount = player:GetAttribute("NetworkAcceptanceGameplayViolationCount"),
		GameplayApplicationPercent = player:GetAttribute(
			"NetworkAcceptanceGameplayApplicationPercent"
		),
		BeginCode = player:GetAttribute("NetworkAcceptanceBeginCode"),
		GameplayLastCode = player:GetAttribute("NetworkAcceptanceGameplayLastCode"),
		Revision = player:GetAttribute("NetworkAcceptanceRevision"),
	}
end

local function shotRequestData()
	return {
		Ready = player:GetAttribute("ShotRequestReady"),
		Version = player:GetAttribute("ShotRequestVersion"),
		Sequence = player:GetAttribute("ShotRequestSequence"),
		AgeMs = player:GetAttribute("ShotRequestAgeMs"),
		Code = player:GetAttribute("ShotRequestCode"),
		AcceptedCount = player:GetAttribute("ShotRequestAcceptedCount"),
		RejectedCount = player:GetAttribute("ShotRequestRejectedCount"),
		Revision = player:GetAttribute("ShotRequestRevision"),
		NetworkAcceptance = networkAcceptanceData(),
	}
end

local function lagCompensationData()
	return {
		Ready = player:GetAttribute("LagCompensationReady"),
		Version = player:GetAttribute("LagCompensationVersion"),
		Mode = player:GetAttribute("LagCompensationMode"),
		EvaluationCount = player:GetAttribute("LagCompensationEvaluationCount"),
		ShadowCandidateCount = player:GetAttribute("LagCompensationShadowCandidateCount"),
		MatchCount = player:GetAttribute("LagCompensationMatchCount"),
		Revision = player:GetAttribute("LagCompensationRevision"),
		Code = player:GetAttribute("LagCompensationCode"),
		ShotAgeMs = player:GetAttribute("LagCompensationShotAgeMs"),
		CandidateUserId = player:GetAttribute("LagCompensationCandidateUserId"),
		CandidatePart = player:GetAttribute("LagCompensationCandidatePart"),
		CurrentUserId = player:GetAttribute("LagCompensationCurrentUserId"),
		CandidateDistance = player:GetAttribute("LagCompensationCandidateDistance"),
		ObstructionDistance = player:GetAttribute("LagCompensationObstructionDistance"),
		OriginOffset = player:GetAttribute("LagCompensationOriginOffset"),
		Applied = player:GetAttribute("LagCompensationApplied"),
	}
end

local function executeCommand(payload)
	local action = payload.Action
	local data = payload.Data
	if action == "FloodRemote" then
		if typeof(data) ~= "table" or data.RemoteName ~= "ReloadWeapon" then
			error("FloodRemote only permits ReloadWeapon")
		end
		local remote = remotes:FindFirstChild(data.RemoteName)
		if not remote or not remote:IsA("RemoteEvent") then
			error("FloodRemote target missing")
		end
		local count = math.clamp(math.floor(tonumber(data.Count) or 1), 1, 40)
		for _ = 1, count do
			remote:FireServer()
		end
		task.wait(math.clamp(tonumber(data.ObserveSeconds) or 0.35, 0.25, 1))
		return {
			Sent = count,
			RejectCount = player:GetAttribute("RemoteGuardRejectCount") or 0,
			LastRejected = player:GetAttribute("RemoteGuardLastRejected") or "",
			RetryAfter = player:GetAttribute("RemoteGuardRetryAfter") or 0,
			Revision = player:GetAttribute("RemoteGuardRevision") or 0,
		}
	elseif action == "ReadShotRequest" then
		return shotRequestData()
	elseif action == "ReadNetworkAcceptance" then
		return networkAcceptanceData()
	elseif action == "ReadLagCompensation" then
		return lagCompensationData()
	elseif action == "FireNetworkAcceptanceBurst" then
		if typeof(data) ~= "table"
			or typeof(data.Direction) ~= "Vector3"
			or data.Direction.Magnitude < 0.8
			or typeof(data.Count) ~= "number"
			or data.Count ~= math.floor(data.Count)
			or data.Count < Config.NetworkAcceptance.MinimumRequestsPerScenario
			or data.Count > Config.NetworkAcceptance.MaximumRequestsPerScenario
		then
			error("FireNetworkAcceptanceBurst payload invalid")
		end
		if player:GetAttribute("NetworkAcceptanceActive") ~= true
			or player:GetAttribute("NetworkAcceptanceExpectedCount") ~= data.Count
		then
			error("Network acceptance server capture is not active for the requested count")
		end
		local fireWeapon = remotes:FindFirstChild("FireWeapon")
		if not fireWeapon or not fireWeapon:IsA("RemoteEvent") then
			error("FireWeapon remote missing")
		end
		local activeLoadout = Config.LoadoutById[player:GetAttribute("ActiveLoadoutId")]
		if not activeLoadout or not activeLoadout.Weapon then
			error("Network acceptance active loadout missing")
		end
		local minimumSpacing = activeLoadout.Weapon.FireInterval
			+ Config.NetworkAcceptance.GameplaySpacingMarginSeconds
		if minimumSpacing > 1 then
			error("Network acceptance fire interval exceeds probe budget")
		end
		local requestedSpacing = tonumber(data.Spacing)
		if not requestedSpacing
			or requestedSpacing ~= requestedSpacing
			or math.abs(requestedSpacing) == math.huge
		then
			requestedSpacing = minimumSpacing
		end
		local spacing = math.clamp(
			math.max(requestedSpacing, minimumSpacing),
			minimumSpacing,
			1
		)
		local firstSequence = 0
		local lastSequence = 0
		for index = 1, data.Count do
			local request = InfantryShotRequest.Create(
				Config.InfantryShotRequest,
				data.Direction.Unit,
				nil
			)
			if not request then
				error("Shot request sequence exhausted")
			end
			if index == 1 then
				firstSequence = request.Sequence
			end
			lastSequence = request.Sequence
			fireWeapon:FireServer(request)
			if index < data.Count then
				task.wait(spacing)
			end
		end
		local observed = waitUntil(math.clamp(tonumber(data.ObserveSeconds) or 5, 1, 10), function()
			local current = networkAcceptanceData()
			return if (tonumber(current.ReceivedCount) or 0) >= data.Count
				and (tonumber(current.GameplayObservedCount) or 0)
					>= (tonumber(current.AcceptedCount) or 0)
			then current else nil
		end)
		return {
			SentCount = data.Count,
			FirstSequence = firstSequence,
			LastSequence = lastSequence,
			Spacing = spacing,
			Observed = observed or networkAcceptanceData(),
		}
	elseif action == "ExerciseShotRequestProtocol" then
		local fireWeapon = remotes:FindFirstChild("FireWeapon")
		if not fireWeapon or not fireWeapon:IsA("RemoteEvent") then
			error("FireWeapon remote missing")
		end
		local spec = Config.InfantryShotRequest
		local direction = Vector3.new(0, 0, -1)
		local function createRequest(clientServerTime, requestDirection)
			local request = InfantryShotRequest.Create(
				spec,
				requestDirection or direction,
				clientServerTime
			)
			if not request then
				error("Shot request sequence exhausted")
			end
			return request
		end
		local function sendAndObserve(request)
			local beforeRevision = tonumber(player:GetAttribute("ShotRequestRevision")) or 0
			fireWeapon:FireServer(request)
			local observed = waitUntil(2, function()
				local current = shotRequestData()
				return if (tonumber(current.Revision) or 0) > beforeRevision then current else nil
			end)
			if not observed then
				error("Shot request telemetry did not advance")
			end
			task.wait(0.08)
			return observed
		end

		local before = shotRequestData()
		local acceptedRequest = createRequest(Workspace:GetServerTimeNow(), direction)
		local accepted = sendAndObserve(acceptedRequest)
		local duplicate = sendAndObserve(acceptedRequest)
		local staleRequest = createRequest(
			Workspace:GetServerTimeNow() - spec.MaximumAgeSeconds - 0.05,
			direction
		)
		local stale = sendAndObserve(staleRequest)
		local futureRequest = createRequest(
			Workspace:GetServerTimeNow() + spec.MaximumFutureLeadSeconds + 0.35,
			direction
		)
		local future = sendAndObserve(futureRequest)
		local outOfOrder = sendAndObserve(staleRequest)
		local malformed = sendAndObserve(direction)
		local invalidDirectionRequest = createRequest(Workspace:GetServerTimeNow(), Vector3.new(0, 0, -2))
		local invalidDirection = sendAndObserve(invalidDirectionRequest)
		local highLatencyRequest = createRequest(
			Workspace:GetServerTimeNow() - spec.HighLatencyAcceptanceSeconds,
			direction
		)
		local highLatency = sendAndObserve(highLatencyRequest)
		return {
			Before = before,
			Steps = {
				accepted,
				duplicate,
				stale,
				future,
				outOfOrder,
				malformed,
				invalidDirection,
				highLatency,
			},
			After = shotRequestData(),
		}
	elseif action == "FireRifle" then
		if typeof(data) ~= "table" or typeof(data.Direction) ~= "Vector3" then
			error("FireRifle direction missing")
		end
		local fireWeapon = remotes:FindFirstChild("FireWeapon")
		if not fireWeapon or not fireWeapon:IsA("RemoteEvent") then
			error("FireWeapon remote missing")
		end
		local request = InfantryShotRequest.Create(Config.InfantryShotRequest, data.Direction, nil)
		if not request then
			error("Shot request sequence exhausted")
		end
		fireWeapon:FireServer(request)
		return {}
	elseif action == "FireRifleBurst" then
		if typeof(data) ~= "table"
			or typeof(data.Direction) ~= "Vector3"
			or data.Direction.Magnitude < 0.8
			or typeof(data.WeaponType) ~= "string"
		then
			error("FireRifleBurst payload invalid")
		end
		local fireWeapon = remotes:FindFirstChild("FireWeapon")
		local shotFx = remotes:FindFirstChild("ShotFX")
		local hitConfirm = remotes:FindFirstChild("HitConfirm")
		if not fireWeapon or not fireWeapon:IsA("RemoteEvent") then
			error("FireWeapon remote missing")
		end
		if not shotFx or not shotFx:IsA("RemoteEvent") or not hitConfirm or not hitConfirm:IsA("RemoteEvent") then
			error("Rifle feedback remotes missing")
		end
		local shotFxCount = 0
		local hitConfirmCount = 0
		local killed = false
		local shotConnection = shotFx.OnClientEvent:Connect(
			function(_origin, _hitPosition, _teamId, weaponType, shooterUserId)
				if weaponType == data.WeaponType and shooterUserId == player.UserId then
					shotFxCount += 1
				end
			end
		)
		local hitConnection = hitConfirm.OnClientEvent:Connect(function(didKill)
			hitConfirmCount += 1
			killed = killed or didKill == true
		end)
		local shots = math.clamp(math.floor(tonumber(data.Shots) or 2), 1, 4)
		local spacing = math.clamp(tonumber(data.Spacing) or 0, 0, 1)
		local explicitClientServerTime = data.ClientServerTime
		local lagRevisionBefore = tonumber(data.ExpectedLagRevision)
			or tonumber(player:GetAttribute("LagCompensationRevision"))
			or 0
		if lagRevisionBefore < 0 or lagRevisionBefore ~= math.floor(lagRevisionBefore) then
			error("FireRifleBurst expected lag revision invalid")
		end
		if explicitClientServerTime ~= nil
			and (typeof(explicitClientServerTime) ~= "number"
				or explicitClientServerTime ~= explicitClientServerTime
				or explicitClientServerTime < 0
				or explicitClientServerTime > Config.InfantryShotRequest.MaximumTimestamp)
		then
			error("FireRifleBurst client server time invalid")
		end
		local lastRequestSequence = 0
		local lastClientServerTime = 0
		for index = 1, shots do
			local request = InfantryShotRequest.Create(
				Config.InfantryShotRequest,
				data.Direction.Unit,
				explicitClientServerTime
			)
			if not request then
				error("Shot request sequence exhausted")
			end
			lastRequestSequence = request.Sequence
			lastClientServerTime = request.ClientServerTime
			fireWeapon:FireServer(request)
			if spacing > 0 and index < shots then
				task.wait(spacing)
			end
		end
		task.wait(math.clamp(tonumber(data.ObserveSeconds) or 0.3, 0.2, 1))
		local lagCompensation = nil
		if explicitClientServerTime ~= nil then
			lagCompensation = waitUntil(2, function()
				local current = lagCompensationData()
				return if (tonumber(current.Revision) or 0) > lagRevisionBefore then current else nil
			end)
		end
		shotConnection:Disconnect()
		hitConnection:Disconnect()
		if explicitClientServerTime ~= nil and not lagCompensation then
			local requestState = shotRequestData()
			local lagState = lagCompensationData()
			error(string.format(
				"Lag compensation telemetry did not advance expectedRevision=%s currentRevision=%s requestCode=%s requestAgeMs=%s requestSequence=%s requestRevision=%s fireApplied=%s fireOutcome=%s fireOutcomeRevision=%s",
				tostring(lagRevisionBefore),
				tostring(lagState.Revision),
				tostring(requestState.Code),
				tostring(requestState.AgeMs),
				tostring(requestState.Sequence),
				tostring(requestState.Revision),
				tostring(player:GetAttribute("StudioLastFireApplied")),
				tostring(player:GetAttribute("StudioLastFireOutcomeCode")),
				tostring(player:GetAttribute("StudioLastFireOutcomeRevision"))
			))
		end
		return {
			ShotFXCount = shotFxCount,
			HitConfirmCount = hitConfirmCount,
			Killed = killed,
			DamageFalloff = {
				Version = player:GetAttribute("DamageFalloffVersion"),
				LoadoutId = player:GetAttribute("LastRifleFalloffLoadoutId"),
				Distance = player:GetAttribute("LastRifleHitDistance"),
				Multiplier = player:GetAttribute("LastRifleDamageMultiplier"),
				ResolvedDamage = player:GetAttribute("LastRifleResolvedDamage"),
				TargetKind = player:GetAttribute("LastRifleTargetKind"),
				Revision = player:GetAttribute("DamageFalloffRevision"),
			},
			RequestSequence = lastRequestSequence,
			ClientServerTime = lastClientServerTime,
			ShotRequest = shotRequestData(),
			LagCompensation = lagCompensation or lagCompensationData(),
		}
	elseif action == "DriveVehicle" then
		if typeof(data) ~= "table" or typeof(data.Direction) ~= "Vector3" then
			error("DriveVehicle payload invalid")
		end
		local vehicleAim = remotes:FindFirstChild("VehicleAim")
		if not vehicleAim or not vehicleAim:IsA("RemoteEvent") then
			error("VehicleAim remote missing")
		end
		local duration = math.clamp(tonumber(data.Duration) or 1, 0.2, 2.5)
		local throttle = math.clamp(tonumber(data.Throttle) or 0, -1, 1)
		local steer = math.clamp(tonumber(data.Steer) or 0, -1, 1)
		local vehicle = currentVehicleModel()
		local observeJetControlSurfaces = data.ObserveJetControlSurfaces == true
			and vehicle ~= nil
			and vehicle:GetAttribute("VehicleType") == "Jet"
		local leftElevon = if observeJetControlSurfaces and vehicle
			then vehicle:FindFirstChild("LeftElevon")
			else nil
		local rightElevon = if observeJetControlSurfaces and vehicle
			then vehicle:FindFirstChild("RightElevon")
			else nil
		local leftBaseCFrame = if leftElevon and leftElevon:IsA("BasePart") and vehicle
			then vehicle:GetPivot():ToObjectSpace(leftElevon.CFrame)
			else nil
		local rightBaseCFrame = if rightElevon and rightElevon:IsA("BasePart") and vehicle
			then vehicle:GetPivot():ToObjectSpace(rightElevon.CFrame)
			else nil
		local controlSurfacePartCount = 0
		local unsafeControlSurfacePartCount = 0
		if observeJetControlSurfaces and vehicle then
			for _, descendant in vehicle:GetDescendants() do
				if descendant:IsA("BasePart") and descendant:GetAttribute("VehicleVisualRole") == "ControlSurface" then
					controlSurfacePartCount += 1
					if descendant:GetAttribute("JetControlSurfaceDynamic") ~= true
						or descendant.CanCollide
						or descendant.CanTouch
						or descendant.CanQuery
						or descendant.CastShadow
					then
						unsafeControlSurfacePartCount += 1
					end
				end
			end
		end
		local observedLeftDegrees = 0
		local observedRightDegrees = 0
		local observedLeftAngle = 0
		local observedRightAngle = 0
		local observedScore = 0
		local observedDynamicPair = false
		local function sampleJetControlSurfaces()
			if not observeJetControlSurfaces
				or not vehicle
				or not leftElevon
				or not leftElevon:IsA("BasePart")
				or not rightElevon
				or not rightElevon:IsA("BasePart")
				or not leftBaseCFrame
				or not rightBaseCFrame
			then
				return nil
			end
			local leftDegrees = vehicle:GetAttribute("LeftElevonDegrees")
			local rightDegrees = vehicle:GetAttribute("RightElevonDegrees")
			if typeof(leftDegrees) ~= "number" or typeof(rightDegrees) ~= "number" then
				return nil
			end
			local leftRelative = vehicle:GetPivot():ToObjectSpace(leftElevon.CFrame)
			local rightRelative = vehicle:GetPivot():ToObjectSpace(rightElevon.CFrame)
			local _, leftAngle = leftBaseCFrame:ToObjectSpace(leftRelative):ToAxisAngle()
			local _, rightAngle = rightBaseCFrame:ToObjectSpace(rightRelative):ToAxisAngle()
			leftAngle = math.abs(leftAngle)
			rightAngle = math.abs(rightAngle)
			local score = math.abs(leftDegrees) + math.abs(rightDegrees)
			if score > observedScore then
				observedScore = score
				observedLeftDegrees = leftDegrees
				observedRightDegrees = rightDegrees
				observedLeftAngle = leftAngle
				observedRightAngle = rightAngle
			end
			if leftDegrees > 1
				and rightDegrees < -1
				and leftAngle > math.rad(1)
				and rightAngle > math.rad(1)
			then
				observedDynamicPair = true
			end
			return {
				LeftDegrees = leftDegrees,
				RightDegrees = rightDegrees,
				LeftAngle = leftAngle,
				RightAngle = rightAngle,
			}
		end
		local deadline = os.clock() + duration
		while os.clock() < deadline do
			vehicleAim:FireServer(data.Direction.Unit, throttle, steer)
			task.wait(0.05)
			sampleJetControlSurfaces()
		end
		vehicleAim:FireServer(data.Direction.Unit, 0, 0)
		local neutralRestored = not observeJetControlSurfaces
		local neutralLeftDegrees = 0
		local neutralRightDegrees = 0
		local neutralLeftAngle = 0
		local neutralRightAngle = 0
		if observeJetControlSurfaces then
			local neutralDeadline = os.clock() + 1.2
			while os.clock() < neutralDeadline do
				task.wait(0.05)
				local sample = sampleJetControlSurfaces()
				if sample then
					neutralLeftDegrees = sample.LeftDegrees
					neutralRightDegrees = sample.RightDegrees
					neutralLeftAngle = sample.LeftAngle
					neutralRightAngle = sample.RightAngle
					if math.abs(neutralLeftDegrees) <= 0.5
						and math.abs(neutralRightDegrees) <= 0.5
						and neutralLeftAngle <= math.rad(1)
						and neutralRightAngle <= math.rad(1)
					then
						neutralRestored = true
						break
					end
				end
			end
		end
		local text = vehicleHudText()
		local activeLoadout = Config.LoadoutById[player:GetAttribute("ActiveLoadoutId")]
		return {
			VehicleHudText = text,
			VehicleHudReady = text ~= "" and (not activeLoadout or text ~= activeLoadout.WeaponName),
			JetControlSurfacePolicyVersion = if vehicle
				then vehicle:GetAttribute("JetControlSurfacePolicyVersion")
				else nil,
			JetControlSurfaceMode = if vehicle then vehicle:GetAttribute("JetControlSurfaceMode") else nil,
			JetControlSurfaceReady = if vehicle then vehicle:GetAttribute("JetControlSurfaceReady") else nil,
			JetControlSurfacePartCount = controlSurfacePartCount,
			JetControlSurfaceUnsafePartCount = unsafeControlSurfacePartCount,
			JetControlSurfaceObserved = observedDynamicPair,
			JetControlSurfaceObservedLeftDegrees = observedLeftDegrees,
			JetControlSurfaceObservedRightDegrees = observedRightDegrees,
			JetControlSurfaceObservedLeftAngle = observedLeftAngle,
			JetControlSurfaceObservedRightAngle = observedRightAngle,
			JetControlSurfaceNeutral = neutralRestored,
			JetControlSurfaceNeutralLeftDegrees = neutralLeftDegrees,
			JetControlSurfaceNeutralRightDegrees = neutralRightDegrees,
			JetControlSurfaceNeutralLeftAngle = neutralLeftAngle,
			JetControlSurfaceNeutralRightAngle = neutralRightAngle,
		}
	elseif action == "ActivateVehicleAbility" then
		if typeof(data) ~= "table" then
			error("ActivateVehicleAbility payload invalid")
		end
		local remote = remotes:FindFirstChild("VehicleAbility")
		if not remote or not remote:IsA("RemoteEvent") then
			error("VehicleAbility remote missing")
		end
		local before = vehicleAbilityData(nil)
		if not before then error("Current vehicle ability state missing") end
		local count = math.clamp(math.floor(tonumber(data.Count) or 1), 1, 3)
		for _ = 1, count do remote:FireServer() end
		task.wait(math.clamp(tonumber(data.ObserveSeconds) or 0.2, 0.1, 1))
		local after = vehicleAbilityData(before.VehicleId)
		if not after then error("Vehicle ability state disappeared") end
		after.BeforeRevision = before.AbilityRevision
		after.BeforeActivationSerial = before.AbilityActivationSerial
		after.BeforeRequestSerial = before.RequestSerial
		after.Sent = count
		return after
	elseif action == "ReadVehicleAbility" then
		local requestedVehicleId = if typeof(data) == "table" then data.VehicleId else nil
		local current = vehicleAbilityData(requestedVehicleId)
		if not current then error("Vehicle ability state missing") end
		return current
	elseif action == "FireVehicle" then
		if typeof(data) ~= "table"
			or typeof(data.Direction) ~= "Vector3"
			or data.Direction.Magnitude < 0.8
			or typeof(data.WeaponType) ~= "string"
		then
			error("FireVehicle payload invalid")
		end
		local vehicleFire = remotes:FindFirstChild("VehicleFire")
		local shotFx = remotes:FindFirstChild("ShotFX")
		local hitConfirm = remotes:FindFirstChild("HitConfirm")
		if not vehicleFire or not vehicleFire:IsA("RemoteEvent") then
			error("VehicleFire remote missing")
		end
		if not shotFx or not shotFx:IsA("RemoteEvent") or not hitConfirm or not hitConfirm:IsA("RemoteEvent") then
			error("Vehicle weapon feedback remotes missing")
		end

		local shotFxCount = 0
		local hitConfirmCount = 0
		local killed = false
		local lastHitPosition = nil
		local shotConnection = shotFx.OnClientEvent:Connect(
			function(_origin, hitPosition, _teamId, weaponType, shooterUserId)
				if weaponType == data.WeaponType and shooterUserId == player.UserId then
					shotFxCount += 1
					if typeof(hitPosition) == "Vector3" then
						lastHitPosition = hitPosition
					end
				end
			end
		)
		local hitConnection = hitConfirm.OnClientEvent:Connect(function(didKill)
			hitConfirmCount += 1
			killed = killed or didKill == true
		end)

		local shots = math.clamp(math.floor(tonumber(data.Shots) or 1), 1, 4)
		local spacing = math.clamp(tonumber(data.Spacing) or 0, 0, 1)
		for index = 1, shots do
			vehicleFire:FireServer(data.Direction.Unit)
			if spacing > 0 and index < shots then
				task.wait(spacing)
			end
		end
		local cooldownRetrySeconds = math.clamp(tonumber(data.CooldownRetrySeconds) or 0, 0, 3)
		if cooldownRetrySeconds > 0 then
			task.wait(cooldownRetrySeconds)
			vehicleFire:FireServer(data.Direction.Unit)
		end
		task.wait(math.clamp(tonumber(data.ObserveSeconds) or 0.45, 0.2, 2))
		shotConnection:Disconnect()
		hitConnection:Disconnect()
		return {
			ShotFXCount = shotFxCount,
			HitConfirmCount = hitConfirmCount,
			Killed = killed,
			LastHitPosition = lastHitPosition,
		}
	elseif action == "ReadObjectiveHud" then
		local expected = if typeof(data) == "table" then data else {}
		local objectiveData = waitUntil(3, function()
			local current = objectiveHudData()
			return if current
				and current.ObjectiveId == Config.CentralObjective.Id
				and (expected.OwnerTeamId == nil or current.OwnerTeamId == expected.OwnerTeamId)
				and (expected.CaptureTeamId == nil or current.CaptureTeamId == expected.CaptureTeamId)
				and (expected.CaptureProgress == nil or current.CaptureProgress == expected.CaptureProgress)
				and (expected.Contested == nil or current.Contested == expected.Contested)
				and (expected.Active == nil or current.Active == expected.Active)
			then current else nil
		end)
		if not objectiveData then
			error("Central objective HUD state missing")
		end
		return objectiveData
	elseif action == "ReadBaseHud" then
		if typeof(data) ~= "table" or typeof(data.BaseId) ~= "string" or not Config.BaseById[data.BaseId] then
			error("ReadBaseHud payload invalid")
		end
		local expected = data
		local current = waitUntil(3, function()
			local candidate = baseHudData(expected.BaseId)
			return if candidate
				and (expected.OwnerTeamId == nil or candidate.OwnerTeamId == expected.OwnerTeamId)
				and (expected.CaptureTeamId == nil or candidate.CaptureTeamId == expected.CaptureTeamId)
				and (expected.CaptureProgress == nil or candidate.CaptureProgress == expected.CaptureProgress)
				and (expected.Contested == nil or candidate.Contested == expected.Contested)
				and (expected.LeadingTeamId == nil or candidate.LeadingTeamId == expected.LeadingTeamId)
				and (expected.LeadAdvantage == nil or candidate.LeadAdvantage == expected.LeadAdvantage)
				and (expected.CaptureMultiplier == nil or candidate.CaptureMultiplier == expected.CaptureMultiplier)
			then candidate else nil
		end)
		if not current then
			error("Base HUD state missing: " .. expected.BaseId)
		end
		return current
	elseif action == "ShopRequest" then
		if typeof(data) ~= "table" or typeof(data.Request) ~= "table" then
			error("ShopRequest payload missing")
		end
		local shopRequest = remotes:FindFirstChild("ShopRequest")
		if not shopRequest or not shopRequest:IsA("RemoteFunction") then
			error("ShopRequest remote missing")
		end
		local result = shopRequest:InvokeServer(data.Request)
		if typeof(result) ~= "table" then
			error("ShopRequest returned invalid result")
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local itemId = data.Request.ItemId
		return {
			Result = result,
			Credits = player:GetAttribute("Credits"),
			ShopReady = player:GetAttribute("ShopReady"),
			ShopRevision = player:GetAttribute("ShopRevision"),
			PersistenceReady = player:GetAttribute("PersistenceReady"),
			PersistenceStatus = player:GetAttribute("PersistenceStatus"),
			PersistenceMode = player:GetAttribute("PersistenceMode"),
			PersistenceCloudVerified = player:GetAttribute("PersistenceCloudVerified"),
			PersistenceCloudHealthCode = player:GetAttribute("PersistenceCloudHealthCode"),
			PersistenceLoadSerial = player:GetAttribute("PersistenceLoadSerial"),
			PersistenceSaveSerial = player:GetAttribute("PersistenceSaveSerial"),
			OwnedItemCount = player:GetAttribute("OwnedItemCount"),
			OwnsItem = if typeof(itemId) == "string" then player:GetAttribute("Owns_" .. itemId) else nil,
			EquippedArmorId = player:GetAttribute("EquippedArmorId"),
			ActiveArmorId = player:GetAttribute("ActiveArmorId"),
			EquippedVehicleId = player:GetAttribute("EquippedVehicleId"),
			LastVehicleAccessCode = player:GetAttribute("LastVehicleAccessCode"),
			LastVehicleAccessType = player:GetAttribute("LastVehicleAccessType"),
			VehicleAccessSerial = player:GetAttribute("VehicleAccessSerial"),
			VehicleDeploymentRevision = player:GetAttribute("VehicleDeploymentRevision"),
			TankDeploymentsUsed = player:GetAttribute("VehicleDeploymentsUsed_Tank"),
			TankDeploymentsRemaining = player:GetAttribute("VehicleDeploymentsRemaining_Tank"),
			JetDeploymentsUsed = player:GetAttribute("VehicleDeploymentsUsed_Jet"),
			JetDeploymentsRemaining = player:GetAttribute("VehicleDeploymentsRemaining_Jet"),
			CharacterArmorId = if character then character:GetAttribute("ArmorId") else nil,
			MaxHealth = if humanoid then humanoid.MaxHealth else nil,
			WalkSpeed = if humanoid then humanoid.WalkSpeed else nil,
		}
	elseif action == "ThrowTactical" then
		if typeof(data) ~= "table"
			or typeof(data.Direction) ~= "Vector3"
			or data.Direction.Magnitude < 0.8
		then
			error("ThrowTactical payload invalid")
		end
		local throwRemote = remotes:FindFirstChild("ThrowTactical")
		if not throwRemote or not throwRemote:IsA("RemoteEvent") then
			error("ThrowTactical remote missing")
		end
		local beforeSerial = player:GetAttribute("TacticalThrowSerial") or 0
		throwRemote:FireServer({
			Direction = data.Direction.Unit,
			TestPosition = data.TestPosition,
		})
		if data.ExpectAccepted == false then
			task.wait(math.clamp(tonumber(data.ObserveSeconds) or 0.25, 0.1, 1))
			return {
				ActiveTacticalId = player:GetAttribute("ActiveTacticalId"),
				Charges = player:GetAttribute("TacticalCharges"),
				MaxCharges = player:GetAttribute("TacticalMaxCharges"),
				ThrowSerial = player:GetAttribute("TacticalThrowSerial"),
				LastTacticalId = player:GetAttribute("LastTacticalId"),
				Effect = player:GetAttribute("LastTacticalEffect"),
				DamageCount = player:GetAttribute("LastTacticalDamageCount"),
				KilledCount = player:GetAttribute("LastTacticalKilledCount"),
				CoverDamageCount = player:GetAttribute("LastTacticalCoverDamageCount"),
				CoverDestroyedCount = player:GetAttribute("LastTacticalCoverDestroyedCount"),
				SupplyTargetCount = player:GetAttribute("LastSupplyTargetCount"),
				SupplyRewardCount = player:GetAttribute("LastSupplyRewardCount"),
				SupplyHealthRestored = player:GetAttribute("LastSupplyHealthRestored"),
				SupplyAmmoRestored = player:GetAttribute("LastSupplyAmmoRestored"),
				SupplyPulseSerial = player:GetAttribute("LastSupplyPulseSerial"),
			}
		end
		local completed = waitUntil(4, function()
			return player:GetAttribute("TacticalThrowSerial") == beforeSerial + 1
				and (data.ExpectedEffect == nil or player:GetAttribute("LastTacticalEffect") == data.ExpectedEffect)
		end)
		if not completed then
			error("Tactical throw did not complete")
		end
		return {
			ActiveTacticalId = player:GetAttribute("ActiveTacticalId"),
			Charges = player:GetAttribute("TacticalCharges"),
			MaxCharges = player:GetAttribute("TacticalMaxCharges"),
			ThrowSerial = player:GetAttribute("TacticalThrowSerial"),
			LastTacticalId = player:GetAttribute("LastTacticalId"),
			Effect = player:GetAttribute("LastTacticalEffect"),
			DamageCount = player:GetAttribute("LastTacticalDamageCount"),
			KilledCount = player:GetAttribute("LastTacticalKilledCount"),
			CoverDamageCount = player:GetAttribute("LastTacticalCoverDamageCount"),
			CoverDestroyedCount = player:GetAttribute("LastTacticalCoverDestroyedCount"),
			SupplyTargetCount = player:GetAttribute("LastSupplyTargetCount"),
			SupplyRewardCount = player:GetAttribute("LastSupplyRewardCount"),
			SupplyHealthRestored = player:GetAttribute("LastSupplyHealthRestored"),
			SupplyAmmoRestored = player:GetAttribute("LastSupplyAmmoRestored"),
			SupplyPulseSerial = player:GetAttribute("LastSupplyPulseSerial"),
		}
	elseif action == "SetShopHudOpen" then
		if typeof(data) ~= "table" or typeof(data.Open) ~= "boolean" then
			error("SetShopHudOpen payload invalid")
		end
		local expectedOpen = if typeof(data.ExpectedOpen) == "boolean" then data.ExpectedOpen else data.Open
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("ShopUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Shop UI automation missing")
		end
		if automation:Invoke("SetOpen", data.Open) ~= true then
			error("Shop UI open command rejected")
		end
		local current = waitUntil(3, function()
			local candidate = shopHudData()
			return if candidate and candidate.Open == expectedOpen and candidate.OverlayVisible == expectedOpen then candidate else nil
		end)
		if not current then
			error("Shop UI did not reach requested visibility")
		end
		return current
	elseif action == "SetShopMode" then
		if typeof(data) ~= "table" or (data.Mode ~= "CREDITS" and data.Mode ~= "ROBUX") then
			error("SetShopMode payload invalid")
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("ShopUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Shop UI automation missing")
		end
		if automation:Invoke("SetMode", data.Mode) ~= true then
			error("Shop UI mode command rejected")
		end
		local current = waitUntil(3, function()
			local candidate = shopHudData()
			return if candidate
				and candidate.Mode == data.Mode
				and candidate.CreditsCardsVisible == (data.Mode == "CREDITS")
				and candidate.PremiumCardsVisible == (data.Mode == "ROBUX")
			then candidate else nil
		end)
		if not current then
			error("Shop UI did not reach requested mode")
		end
		return current
	elseif action == "ActivatePremiumPass" then
		if typeof(data) ~= "table"
			or typeof(data.PassKey) ~= "string"
			or Config.Monetization.Passes[data.PassKey] == nil
		then
			error("ActivatePremiumPass payload invalid")
		end
		local before = shopHudData()
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("ShopUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Shop UI automation missing")
		end
		local code = automation:Invoke("ActivatePass", data.PassKey)
		if typeof(code) ~= "string" then
			error("Premium pass action returned invalid code")
		end
		local current = waitUntil(3, function()
			local candidate = shopHudData()
			return if candidate
				and candidate.PremiumPromptAttemptSerial == ((before and before.PremiumPromptAttemptSerial) or 0) + 1
			then candidate else nil
		end)
		if not current then
			error("Premium pass action did not publish state")
		end
		return {
			Code = code,
			Hud = current,
		}
	elseif action == "ActivateDeveloperProduct" then
		if typeof(data) ~= "table"
			or typeof(data.ProductKey) ~= "string"
			or Config.Monetization.Products[data.ProductKey] == nil
		then
			error("ActivateDeveloperProduct payload invalid")
		end
		local before = shopHudData()
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("ShopUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Shop UI automation missing")
		end
		local code = automation:Invoke("ActivateProduct", data.ProductKey)
		if typeof(code) ~= "string" then
			error("Developer product action returned invalid code")
		end
		local current = waitUntil(3, function()
			local candidate = shopHudData()
			return if candidate
				and candidate.DeveloperProductPromptAttemptSerial
					== ((before and before.DeveloperProductPromptAttemptSerial) or 0) + 1
			then candidate else nil
		end)
		if not current then
			error("Developer product action did not publish state")
		end
		return {
			Code = code,
			Hud = current,
		}
	elseif action == "ActivateShopUiItem" then
		if typeof(data) ~= "table" or typeof(data.ItemId) ~= "string" then
			error("ActivateShopUiItem payload invalid")
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("ShopUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Shop UI automation missing")
		end
		if automation:Invoke("ActivateItem", data.ItemId) ~= true then
			error("Shop UI item action rejected")
		end
		local current = waitUntil(5, function()
			local candidate = shopHudData()
			return if candidate
				and candidate.Busy == false
				and (data.ExpectedShopRevision == nil or player:GetAttribute("ShopRevision") == data.ExpectedShopRevision)
				and (data.ExpectedCode == nil or player:GetAttribute("LastShopCode") == data.ExpectedCode)
			then candidate else nil
		end)
		if not current then
			error("Shop UI item action did not complete")
		end
		return current
	elseif action == "ReadShopHud" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = shopHudData()
			local reinforced = candidate and candidate.Items.ARMOR_REINFORCED
			local expectedItem = candidate
				and typeof(expected.ItemId) == "string"
				and candidate.Items[expected.ItemId]
			return if candidate
				and (expected.Open == nil or candidate.Open == expected.Open)
				and (expected.EquippedArmorId == nil or candidate.EquippedArmorId == expected.EquippedArmorId)
				and (expected.ActiveArmorId == nil or candidate.ActiveArmorId == expected.ActiveArmorId)
				and (expected.ReinforcedOwned == nil or (reinforced and reinforced.Owned) == expected.ReinforcedOwned)
				and (expected.ReinforcedAction == nil or (reinforced and reinforced.Action) == expected.ReinforcedAction)
				and (expected.ItemOwned == nil or (expectedItem and expectedItem.Owned) == expected.ItemOwned)
				and (expected.ItemAction == nil or (expectedItem and expectedItem.Action) == expected.ItemAction)
				and (expected.ItemAccessUnlocked == nil
					or (expectedItem and expectedItem.AccessUnlocked) == expected.ItemAccessUnlocked)
				and (expected.ItemDeploymentLimit == nil
					or (expectedItem and expectedItem.DeploymentLimit) == expected.ItemDeploymentLimit)
				and (expected.ItemDeploymentsUsed == nil
					or (expectedItem and expectedItem.DeploymentsUsed) == expected.ItemDeploymentsUsed)
				and (expected.ItemDeploymentsRemaining == nil
					or (expectedItem and expectedItem.DeploymentsRemaining) == expected.ItemDeploymentsRemaining)
				and (expected.CrosshairVisible == nil or candidate.CrosshairVisible == expected.CrosshairVisible)
				and (expected.Mode == nil or candidate.Mode == expected.Mode)
				and (expected.PremiumConfigured == nil or candidate.PremiumConfigured == expected.PremiumConfigured)
				and (expected.PremiumOwned == nil or candidate.PremiumOwned == expected.PremiumOwned)
				and (expected.PremiumConfiguredCount == nil
					or candidate.PremiumConfiguredCount == expected.PremiumConfiguredCount)
				and (expected.PremiumOwnedCount == nil
					or candidate.PremiumOwnedCount == expected.PremiumOwnedCount)
				and (expected.PremiumPassKey == nil or candidate.PremiumPassKey == expected.PremiumPassKey)
				and (expected.PremiumThemeKey == nil or candidate.PremiumThemeKey == expected.PremiumThemeKey)
				and (expected.PremiumProductInfoStatus == nil
					or candidate.PremiumProductInfoStatus == expected.PremiumProductInfoStatus)
				and (expected.PremiumAction == nil or candidate.PremiumAction == expected.PremiumAction)
				and (expected.PremiumActionEnabled == nil
					or candidate.PremiumActionEnabled == expected.PremiumActionEnabled)
				and (expected.PremiumExternalPromptCount == nil
					or candidate.PremiumExternalPromptCount == expected.PremiumExternalPromptCount)
				and (expected.PremiumExternalProductInfoQueryCount == nil
					or candidate.PremiumExternalProductInfoQueryCount == expected.PremiumExternalProductInfoQueryCount)
				and (expected.RequireWithinViewport ~= true or candidate.PanelWithinViewport == true)
				and (expected.RequireTextFits ~= true
					or (candidate.PanelTextFits == true
						and candidate.CardTextFits == true
						and candidate.PremiumTextFits == true
						and candidate.TriggerTextFits == true
						and candidate.CreditsTabTextFits == true
						and candidate.RobuxTabTextFits == true))
			then candidate else nil
		end)
		if not current then
			error("Shop HUD state missing")
		end
		return current
	elseif action == "ReadSupporterBadge" then
		if typeof(data) ~= "table" or typeof(data.TargetUserId) ~= "number" then
			error("ReadSupporterBadge payload invalid")
		end
		local current = waitUntil(5, function()
			local candidate = supporterBadgeData(data.TargetUserId)
			return if candidate
				and (data.Present == nil or candidate.Present == data.Present)
				and (data.ActiveCount == nil or candidate.ActiveCount == data.ActiveCount)
				and (data.PassKey == nil or candidate.PassKey == data.PassKey)
				and (data.ThemeKey == nil or candidate.ThemeKey == data.ThemeKey)
				and (data.LabelText == nil or candidate.LabelText == data.LabelText)
				and (data.LocalOwned == nil or candidate.LocalOwned == data.LocalOwned)
				and (data.LocalTheme == nil or candidate.LocalTheme == data.LocalTheme)
				and (data.LocalPassKey == nil or candidate.LocalPassKey == data.LocalPassKey)
				and (data.LocalThemeKey == nil or candidate.LocalThemeKey == data.LocalThemeKey)
			then candidate else nil
		end)
		if not current then
			error("Supporter badge state missing")
		end
		return current
	elseif action == "ReadPersistenceWarning" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = persistenceWarningData()
			return if candidate
				and (expected.Visible == nil or candidate.Visible == expected.Visible)
				and (expected.Status == nil or candidate.Status == expected.Status)
				and (expected.ErrorCode == nil or candidate.ErrorCode == expected.ErrorCode)
			then candidate else nil
		end)
		if not current then
			error("Persistence warning state missing")
		end
		return current
	elseif action == "ReadAudioState" then
		local current = invokeAudioAutomation("Read", nil)
		if typeof(current) ~= "table" then
			error("Audio automation state missing")
		end
		return current
	elseif action == "ToggleAudioMute" then
		local current = invokeAudioAutomation("ToggleMute", nil)
		if typeof(current) ~= "table" then
			error("Audio mute automation failed")
		end
		return current
	elseif action == "ForceAudioMix" then
		if typeof(data) ~= "table" or typeof(data.Mix) ~= "string" then
			error("ForceAudioMix payload invalid")
		end
		local current = invokeAudioAutomation("ForceMix", data.Mix)
		if typeof(current) ~= "table" then
			error("Audio mix automation failed")
		end
		return current
	elseif action == "InspectSpatialAudioGraph" then
		local current = invokeAudioAutomation("InspectSpatialGraph", nil)
		if typeof(current) ~= "table" then
			error("Spatial audio graph inspection failed")
		end
		return current
	elseif action == "ReadHapticFeedback" then
		local current = invokeHapticFeedbackAutomation("Read", nil)
		if typeof(current) ~= "table" then
			error("Haptic feedback automation state missing")
		end
		return current
	elseif action == "TriggerHapticFeedback" then
		if typeof(data) ~= "table"
			or typeof(data.EventId) ~= "string"
			or Config.HapticFeedback.Resolve(data.EventId) == nil
			or (data.Position ~= nil and typeof(data.Position) ~= "Vector3")
		then
			error("TriggerHapticFeedback payload invalid")
		end
		local current = invokeHapticFeedbackAutomation("Trigger", data)
		if typeof(current) ~= "table" then
			error("Haptic feedback trigger failed")
		end
		return current
	elseif action == "TriggerHapticFeedbackPair" then
		if typeof(data) ~= "table"
			or typeof(data.EventId) ~= "string"
			or Config.HapticFeedback.Resolve(data.EventId) == nil
			or (data.Position ~= nil and typeof(data.Position) ~= "Vector3")
		then
			error("TriggerHapticFeedbackPair payload invalid")
		end
		local first = invokeHapticFeedbackAutomation("Trigger", data)
		local second = invokeHapticFeedbackAutomation("Trigger", data)
		if typeof(first) ~= "table" or typeof(second) ~= "table" then
			error("Haptic feedback pair trigger failed")
		end
		return {
			First = first,
			Second = second,
		}
	elseif action == "ReadWeatherVisual" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(5, function()
			local candidate = weatherVisualData()
			return if candidate
				and (expected.WeatherId == nil or candidate.WeatherId == expected.WeatherId)
				and (expected.DustEnabled == nil or candidate.DustEnabled == expected.DustEnabled)
				and (expected.RequireVisualReady ~= true or candidate.VisualReady == true)
				and candidate.VisualRevision == candidate.GameStateWeatherRevision
			then candidate else nil
		end)
		if not current then
			error("Weather visual state missing")
		end
		return current
	elseif action == "RequestSpot" then
		if typeof(data) ~= "table"
			or typeof(data.Direction) ~= "Vector3"
			or data.Direction.Magnitude < 0.8
		then
			error("RequestSpot payload invalid")
		end
		local spotRequest = remotes:FindFirstChild("SpotRequest")
		if not spotRequest or not spotRequest:IsA("RemoteEvent") then
			error("SpotRequest remote missing")
		end
		local before = spotHudData()
		local beforeSerial = if before then before.RequestSerial or 0 else 0
		spotRequest:FireServer({ Direction = data.Direction.Unit })
		local result = waitUntil(4, function()
			local current = spotHudData()
			return if current
				and current.RequestSerial == beforeSerial + 1
				and (data.ExpectedCode == nil or current.LastResultCode == data.ExpectedCode)
				and (data.ExpectedTargetKey == nil or current.LastResultTargetKey == data.ExpectedTargetKey)
				and (data.ExpectedActiveCount == nil or current.ActiveCount == data.ExpectedActiveCount)
			then current else nil
		end)
		if not result then
			error("Spot request did not reach expected result")
		end
		return {
			Code = result.LastResultCode,
			TargetKey = result.LastResultTargetKey,
			TargetType = result.LastResultTargetType,
			RequestSerial = result.RequestSerial,
			CooldownRemaining = result.CooldownRemaining,
			Hud = result,
		}
	elseif action == "HoldRevive" then
		if typeof(data) ~= "table" or typeof(data.TargetUserId) ~= "number" then
			error("HoldRevive payload invalid")
		end
		local reviveRequest = remotes:FindFirstChild("ReviveRequest")
		if not reviveRequest or not reviveRequest:IsA("RemoteEvent") then
			error("ReviveRequest remote missing")
		end
		reviveRequest:FireServer({ Action = "Begin", TargetUserId = data.TargetUserId })
		task.wait(math.clamp(tonumber(data.Duration) or 0.5, 0.1, 5))
		if data.Cancel == true then
			reviveRequest:FireServer({ Action = "Cancel" })
		end
		return {
			Downed = player:GetAttribute("Downed"),
			TargetUserId = player:GetAttribute("ReviveTargetUserId"),
			Progress = player:GetAttribute("ReviveProgress"),
			LastRewardId = player:GetAttribute("LastRewardId"),
			RewardSerial = player:GetAttribute("RewardSerial"),
		}
	elseif action == "ReadReviveHud" then
		local expected = if typeof(data) == "table" then data else {}
		local hud = player:WaitForChild("PlayerGui", 5):FindFirstChild("TriFrontHUD")
		local prompt = hud and hud:FindFirstChild("RevivePrompt")
		if not prompt or not prompt:IsA("TextLabel") then
			error("Revive HUD prompt missing")
		end
		local matched = waitUntil(3, function()
			local visibleOk = expected.Visible == nil or prompt.Visible == expected.Visible
			local textOk = expected.Contains == nil or string.find(prompt.Text, expected.Contains, 1, true) ~= nil
			return visibleOk and textOk
		end)
		if not matched then
			error(string.format("Revive HUD mismatch visible=%s text=%s", tostring(prompt.Visible), prompt.Text))
		end
		return { Visible = prompt.Visible, Text = prompt.Text }
	elseif action == "ReadReviveMarker" then
		if typeof(data) ~= "table" or typeof(data.TargetUserId) ~= "number" or typeof(data.Present) ~= "boolean" then
			error("ReadReviveMarker payload invalid")
		end
		local playerGui = player:WaitForChild("PlayerGui", 5)
		local hud = playerGui:FindFirstChild("TriFrontHUD")
		local folder = hud and hud:FindFirstChild("TriFrontReviveMarkers")
		local markerName = "Revive_" .. tostring(data.TargetUserId)
		local marker = waitUntil(4, function()
			local candidate = folder and folder:FindFirstChild(markerName)
			return if data.Present then candidate else if candidate == nil then true else nil
		end)
		if not marker then
			error("Revive world marker presence mismatch")
	end
		local candidate = folder and folder:FindFirstChild(markerName)
		return {
			Present = candidate ~= nil,
			Distance = candidate and candidate:GetAttribute("Distance") or nil,
			Remaining = candidate and candidate:GetAttribute("Remaining") or nil,
			Progress = candidate and candidate:GetAttribute("Progress") or nil,
			ActiveRevive = candidate and candidate:GetAttribute("ActiveRevive") or nil,
		}
	elseif action == "ReadSquadState" then
		local playerGui = player:WaitForChild("PlayerGui", 5)
		local hud = playerGui:FindFirstChild("TriFrontHUD")
		local topBar = hud and hud:FindFirstChild("TopBar")
		local label = topBar and topBar:FindFirstChild("Squad")
		if not label or not label:IsA("TextLabel") then
			error("Squad HUD label missing")
		end
		return {
			Key = player:GetAttribute("SquadKey"),
			Number = player:GetAttribute("SquadNumber"),
			Slot = player:GetAttribute("SquadSlot"),
			Leader = player:GetAttribute("SquadLeader"),
			Text = label.Text,
			DeployTargetUserId = player:GetAttribute("SquadDeployTargetUserId"),
			DeployStatus = player:GetAttribute("SquadDeployStatus"),
			DeployRevision = player:GetAttribute("SquadDeployRevision"),
		}
	elseif action == "ReadDestructionState" then
		if typeof(data) ~= "table" or typeof(data.Id) ~= "string" then error("ReadDestructionState payload invalid") end
		local stateFolder = gameState:FindFirstChild("Destructibles")
		local state = stateFolder and stateFolder:FindFirstChild(data.Id)
		local runtime = workspace:FindFirstChild("TriFrontRuntime")
		local central = runtime and runtime:FindFirstChild("CentralFort")
		local folder = central and central:FindFirstChild("DestructibleCover")
		local model = folder and folder:FindFirstChild(data.Id)
		if not state or not model or not model:IsA("Model") then error("Destruction replicated state missing") end
		local collidable = 0
		local queryable = 0
		local partCount = 0
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				partCount += 1
				if descendant.CanCollide then collidable += 1 end
				if descendant.CanQuery then queryable += 1 end
			end
		end
		return {
			Health = state:GetAttribute("Health"),
			Destroyed = state:GetAttribute("Destroyed"),
			Source = state:GetAttribute("LastDamageSource"),
			Revision = state:GetAttribute("Revision"),
			ModelHealth = model:GetAttribute("Health"),
			ModelDestroyed = model:GetAttribute("Destroyed"),
			PartCount = partCount,
			Collidable = collidable,
			Queryable = queryable,
		}
	elseif action == "RequestSquadDeploy" then
		if typeof(data) ~= "table" or typeof(data.TargetUserId) ~= "number" then
			error("RequestSquadDeploy payload invalid")
		end
		local remote = remotes:FindFirstChild("SquadDeployRequest")
		if not remote or not remote:IsA("RemoteEvent") then error("SquadDeployRequest remote missing") end
		local before = tonumber(player:GetAttribute("SquadDeployRevision")) or 0
		remote:FireServer({ TargetUserId = data.TargetUserId })
		local matched = waitUntil(4, function()
			local revision = tonumber(player:GetAttribute("SquadDeployRevision")) or 0
			local status = player:GetAttribute("SquadDeployStatus")
			return revision > before and (data.ExpectedStatus == nil or status == data.ExpectedStatus)
		end)
		if not matched then error("Squad deploy request result missing") end
		return {
			Status = player:GetAttribute("SquadDeployStatus"),
			TargetUserId = player:GetAttribute("SquadDeployTargetUserId"),
			Revision = player:GetAttribute("SquadDeployRevision"),
		}
	elseif action == "ReadSquadMarker" then
		if typeof(data) ~= "table" or typeof(data.TargetUserId) ~= "number" or typeof(data.Present) ~= "boolean" then
			error("ReadSquadMarker payload invalid")
		end
		local playerGui = player:WaitForChild("PlayerGui", 5)
		local hud = playerGui:FindFirstChild("TriFrontHUD")
		local folder = hud and hud:FindFirstChild("TriFrontSquadMarkers")
		local markerName = "Squad_" .. tostring(data.TargetUserId)
		local matched = waitUntil(4, function()
			local candidate = folder and folder:FindFirstChild(markerName)
			return if data.Present then candidate else if candidate == nil then true else nil
		end)
		if not matched then
			error("Squad marker presence mismatch")
		end
		local marker = folder and folder:FindFirstChild(markerName)
		return {
			Present = marker ~= nil,
			Distance = marker and marker:GetAttribute("Distance") or nil,
			HealthRatio = marker and marker:GetAttribute("HealthRatio") or nil,
			Leader = marker and marker:GetAttribute("Leader") or nil,
		}
	elseif action == "ReadSpotHud" then
		local expected = if typeof(data) == "table" then data else {}
		local lastCandidate = nil
		local current = waitUntil(4, function()
			local candidate = spotHudData()
			lastCandidate = candidate
			local targetPresent = candidate
				and typeof(expected.TargetKey) == "string"
				and candidate.TargetKeys[expected.TargetKey] == true
			return if candidate
				and (expected.ActiveCount == nil or candidate.ActiveCount == expected.ActiveCount)
				and (expected.MarkerCount == nil or candidate.MarkerCount == expected.MarkerCount)
				and (expected.TargetPresent == nil or targetPresent == expected.TargetPresent)
				and (expected.TargetType == nil
					or (typeof(expected.TargetKey) == "string" and candidate.TargetTypes[expected.TargetKey] == expected.TargetType))
			then candidate else nil
		end)
		if not current then
			local keys = {}
			if lastCandidate then
				for targetKey in lastCandidate.TargetKeys do
					table.insert(keys, targetKey)
				end
			table.sort(keys)
			end
			error(string.format(
				"Spot HUD state missing active=%s marker=%s keys=%s lastAction=%s lastKey=%s lastType=%s targetAvailable=%s reject=%s remoteRevision=%s",
				tostring(lastCandidate and lastCandidate.ActiveCount),
				tostring(lastCandidate and lastCandidate.MarkerCount),
				table.concat(keys, ","),
				tostring(lastCandidate and lastCandidate.LastRemoteAction),
				tostring(lastCandidate and lastCandidate.LastRemoteTargetKey),
				tostring(lastCandidate and lastCandidate.LastRemoteTargetType),
				tostring(lastCandidate and lastCandidate.LastRemoteTargetAvailable),
				tostring(lastCandidate and lastCandidate.LastMarkerReject),
				tostring(lastCandidate and lastCandidate.RemoteRevision)
			))
		end
		return current
	elseif action == "RequestLoadout" then
		if typeof(data) ~= "table" then
			error("RequestLoadout payload missing")
		end
		local selectLoadout = remotes:FindFirstChild("SelectLoadout")
		if not selectLoadout or not selectLoadout:IsA("RemoteEvent") then
			error("SelectLoadout remote missing")
		end
		selectLoadout:FireServer(data.LoadoutId)
		if typeof(data.ExpectedPendingId) == "string" then
			waitUntil(3, function()
				return player:GetAttribute("PendingLoadoutId") == data.ExpectedPendingId
			end)
		else
			task.wait(0.35)
		end
		return {
			ActiveLoadoutId = player:GetAttribute("ActiveLoadoutId"),
			PendingLoadoutId = player:GetAttribute("PendingLoadoutId"),
			Ammo = player:GetAttribute("Ammo"),
			ReserveAmmo = player:GetAttribute("ReserveAmmo"),
			LoadoutHud = loadoutHudData(),
		}
	elseif action == "ReadLoadoutHud" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = loadoutHudData()
			return if candidate
				and (expected.ActiveLoadoutId == nil or candidate.ActiveLoadoutId == expected.ActiveLoadoutId)
				and (expected.PendingLoadoutId == nil or candidate.PendingLoadoutId == expected.PendingLoadoutId)
				and (expected.SelectionState == nil or candidate.SelectionState == expected.SelectionState)
			then candidate else nil
		end)
		if not current then
			error("Loadout HUD state missing")
		end
		return current
	elseif action == "ReadViewmodel" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(4, function()
			local candidate = viewmodelData()
			return if candidate
				and (expected.ProfileId == nil or candidate.ProfileId == expected.ProfileId)
				and (expected.WeaponName == nil or candidate.WeaponName == expected.WeaponName)
				and (expected.PartCount == nil or candidate.PartCount == expected.PartCount)
				and (expected.Silhouette == nil or candidate.Silhouette == expected.Silhouette)
			then candidate else nil
		end)
		if not current then
			error("Weapon viewmodel state missing")
		end
		return current
	elseif action == "ReadWorldWeaponVisual" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(5, function()
			local candidate = worldWeaponVisualData(expected.TargetUserId)
			return if candidate
				and (expected.Absent == nil or candidate.Absent == expected.Absent)
				and (expected.ProfileId == nil or candidate.ProfileId == expected.ProfileId)
				and (expected.WeaponName == nil or candidate.WeaponName == expected.WeaponName)
				and (expected.ModelCount == nil or candidate.ModelCount == expected.ModelCount)
				and (expected.Visible == nil or candidate.Visible == expected.Visible)
				and (expected.MinimumShotSerial == nil
					or (tonumber(candidate.ShotSerial) or -1) >= expected.MinimumShotSerial)
				and (expected.MinimumRecoilSerial == nil
					or (tonumber(candidate.RecoilSerial) or -1) >= expected.MinimumRecoilSerial)
				and (expected.MinimumRecoilAlpha == nil
					or (tonumber(candidate.RecoilAlpha) or -1) >= expected.MinimumRecoilAlpha)
				and (expected.Reloading == nil or candidate.Reloading == expected.Reloading)
				and (expected.MinimumReloadAlpha == nil
					or (tonumber(candidate.ReloadAlpha) or -1) >= expected.MinimumReloadAlpha)
				and (expected.MaximumReloadAlpha == nil
					or (tonumber(candidate.ReloadAlpha) or math.huge) <= expected.MaximumReloadAlpha)
				and (expected.SupportPoseActive == nil
					or candidate.SupportPoseActive == expected.SupportPoseActive)
				and (expected.MinimumSupportPoseWeight == nil
					or (tonumber(candidate.SupportPoseWeight) or -1) >= expected.MinimumSupportPoseWeight)
				and (expected.MaximumSupportPoseWeight == nil
					or (tonumber(candidate.SupportPoseWeight) or math.huge) <= expected.MaximumSupportPoseWeight)
			then candidate else nil
		end)
		if not current then error("World weapon visual state missing") end
		return current
	elseif action == "ReadRoundDebrief" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(4, function()
			local candidate = roundDebriefHudData()
			return if candidate
				and (expected.Active == nil or candidate.Active == expected.Active)
				and (expected.RoundNumber == nil or candidate.RoundNumber == expected.RoundNumber)
				and (expected.WinnerTeamId == nil or candidate.WinnerTeamId == expected.WinnerTeamId)
				and (expected.PlayerCount == nil or candidate.PlayerCount == expected.PlayerCount)
				and (expected.OverlayVisible == nil or candidate.OverlayVisible == expected.OverlayVisible)
				and (expected.HudOutcome == nil or candidate.HudOutcome == expected.HudOutcome)
				and (expected.TextFits == nil or candidate.TextFits == expected.TextFits)
				and (expected.InputContext == nil or candidate.InputContext == expected.InputContext)
			then candidate else nil
		end)
		if not current then error("Round debrief HUD state missing") end
		return current
	elseif action == "ReadKillFeed" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(4, function()
			local candidate = killFeedHudData()
			return if candidate
				and (expected.LastSerial == nil or candidate.LastSerial == expected.LastSerial)
				and (expected.LastSourceId == nil or candidate.LastSourceId == expected.LastSourceId)
				and (expected.LastAttackerUserId == nil or candidate.LastAttackerUserId == expected.LastAttackerUserId)
				and (expected.LastVictimUserId == nil or candidate.LastVictimUserId == expected.LastVictimUserId)
				and (expected.MinimumEntryCount == nil or (candidate.EntryCount or 0) >= expected.MinimumEntryCount)
			then candidate else nil
		end)
		if not current then error("Kill feed HUD state missing") end
		return current
	elseif action == "ReadEconomyHud" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = economyHudData()
			return if candidate
				and (expected.RoundScore == nil or candidate.RoundScore == expected.RoundScore)
				and (expected.SessionScore == nil or candidate.SessionScore == expected.SessionScore)
				and (expected.Credits == nil or candidate.Credits == expected.Credits)
				and (expected.Kills == nil or candidate.Kills == expected.Kills)
				and (expected.Deaths == nil or candidate.Deaths == expected.Deaths)
				and (expected.SalaryStatus == nil or candidate.SalaryStatus == expected.SalaryStatus)
				and (expected.SalaryRemaining == nil or candidate.SalaryRemaining == expected.SalaryRemaining)
				and (expected.SalaryActivitySource == nil or candidate.SalaryActivitySource == expected.SalaryActivitySource)
				and (expected.SalaryActivitySerial == nil or candidate.SalaryActivitySerial == expected.SalaryActivitySerial)
				and (expected.SalaryGraceRemaining == nil or candidate.SalaryGraceRemaining == expected.SalaryGraceRemaining)
				and (expected.ReserveStipendStatus == nil or candidate.ReserveStipendStatus == expected.ReserveStipendStatus)
				and (expected.ReserveStipendRoundCount == nil or candidate.ReserveStipendRoundCount == expected.ReserveStipendRoundCount)
			then candidate else nil
		end)
		if not current then
			error("Economy HUD state missing")
		end
		return current
	elseif action == "ReadMovementIntegrity" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = {
				Version = player:GetAttribute("MovementIntegrityVersion"),
				Mode = player:GetAttribute("MovementIntegrityMode"),
				PenaltyMode = player:GetAttribute("MovementIntegrityPenaltyMode"),
				CorrectionSerial = player:GetAttribute("MovementIntegrityCorrectionSerial"),
				CorrectionWindowCount = player:GetAttribute("MovementIntegrityCorrectionWindowCount"),
				CorrectionWindowStartedAt = player:GetAttribute(
					"MovementIntegrityCorrectionWindowStartedAt"
				),
				HorizontalVelocitySuspiciousSamples = player:GetAttribute(
					"MovementIntegrityHorizontalVelocitySuspiciousSamples"
				),
				HorizontalVelocityIncidentSerial = player:GetAttribute(
					"MovementIntegrityHorizontalVelocityIncidentSerial"
				),
				ObservedHorizontalVelocity = player:GetAttribute(
					"MovementIntegrityObservedHorizontalVelocity"
				),
				AllowedHorizontalVelocity = player:GetAttribute(
					"MovementIntegrityAllowedHorizontalVelocity"
				),
				MixedIncidentSerial = player:GetAttribute("MovementIntegrityMixedIncidentSerial"),
				MixedConsecutive = player:GetAttribute("MovementIntegrityMixedConsecutive"),
				MixedChannelMask = player:GetAttribute("MovementIntegrityMixedChannelMask"),
				MixedWindowStartedAt = player:GetAttribute(
					"MovementIntegrityMixedWindowStartedAt"
				),
				MixedIncident = player:GetAttribute("MovementIntegrityMixedIncident"),
				IntermittentIncidentSerial = player:GetAttribute(
					"MovementIntegrityIntermittentIncidentSerial"
				),
				IntermittentSuspiciousCount = player:GetAttribute(
					"MovementIntegrityIntermittentSuspiciousCount"
				),
				IntermittentGapObserved = player:GetAttribute(
					"MovementIntegrityIntermittentGapObserved"
				),
				IntermittentWindowStartedAt = player:GetAttribute(
					"MovementIntegrityIntermittentWindowStartedAt"
				),
				IntermittentIncident = player:GetAttribute(
					"MovementIntegrityIntermittentIncident"
				),
				HardCorrectionWindowCount = player:GetAttribute(
					"MovementIntegrityHardCorrectionWindowCount"
				),
				HardCorrectionWindowStartedAt = player:GetAttribute(
					"MovementIntegrityHardCorrectionWindowStartedAt"
				),
				CorrectionLifecycleSerial = player:GetAttribute(
					"MovementIntegrityCorrectionLifecycleSerial"
				),
				CorrectionLifecycleCode = player:GetAttribute(
					"MovementIntegrityCorrectionLifecycleCode"
				),
				LastCorrectionAction = player:GetAttribute("MovementIntegrityLastCorrectionAction"),
				LastCorrectionCode = player:GetAttribute("MovementIntegrityLastCorrectionCode"),
				LastCorrectionChannel = player:GetAttribute("MovementIntegrityLastCorrectionChannel"),
				ActionGuardReady = player:GetAttribute("MovementIntegrityActionGuardReady"),
				ActionRejectSerial = player:GetAttribute("MovementIntegrityActionRejectSerial"),
				ActionHardRejectSerial = player:GetAttribute("MovementIntegrityActionHardRejectSerial"),
				LastActionId = player:GetAttribute("MovementIntegrityLastActionId"),
				LastActionCode = player:GetAttribute("MovementIntegrityLastActionCode"),
				LastActionChannel = player:GetAttribute("MovementIntegrityLastActionChannel"),
				LastActionHard = player:GetAttribute("MovementIntegrityLastActionHard"),
				LastActionPoseAge = player:GetAttribute("MovementIntegrityLastActionPoseAge"),
				LastActionHorizontalDistance = player:GetAttribute(
					"MovementIntegrityLastActionHorizontalDistance"
				),
				LastActionVerticalDelta = player:GetAttribute("MovementIntegrityLastActionVerticalDelta"),
				TraversalMode = player:GetAttribute("MovementIntegrityTraversalMode"),
				TraversalCode = player:GetAttribute("MovementIntegrityTraversalCode"),
				TraversalEnvironmentCorroborated = player:GetAttribute(
					"MovementIntegrityTraversalEnvironmentCorroborated"
				),
				TraversalExempt = player:GetAttribute("MovementIntegrityTraversalExempt"),
				TraversalUncorroboratedSamples = player:GetAttribute(
					"MovementIntegrityTraversalUncorroboratedSamples"
				),
				SafeReady = player:GetAttribute("MovementIntegritySafeReady"),
				GameplayEligible = player:GetAttribute("MovementIntegrityGameplayEligible"),
				HardLocked = player:GetAttribute("MovementIntegrityHardLocked"),
				BurstLocked = player:GetAttribute("MovementIntegrityBurstLocked"),
				VehicleEntryAuthorized = player:GetAttribute("MovementIntegrityVehicleEntryAuthorized"),
				VehicleSeatIdentityValid = player:GetAttribute(
					"MovementIntegrityVehicleSeatIdentityValid"
				),
				QuarantineReassertions = player:GetAttribute("MovementIntegrityQuarantineReassertions"),
				NetworkOwnershipMode = player:GetAttribute(
					"MovementIntegrityNetworkOwnershipMode"
				),
				NetworkOwnershipReason = player:GetAttribute(
					"MovementIntegrityNetworkOwnershipReason"
				),
				NetworkOwnershipSerial = player:GetAttribute(
					"MovementIntegrityNetworkOwnershipSerial"
				),
				NetworkOwnershipFailures = player:GetAttribute(
					"MovementIntegrityNetworkOwnershipFailures"
				),
			}
			return if candidate.Version == Config.MovementIntegrity.Version
				and candidate.Mode == Config.MovementIntegrity.Mode
				and candidate.PenaltyMode == Config.MovementIntegrity.PenaltyMode
				and typeof(candidate.CorrectionSerial) == "number"
				and typeof(candidate.CorrectionWindowCount) == "number"
				and typeof(candidate.CorrectionWindowStartedAt) == "number"
				and typeof(candidate.HorizontalVelocitySuspiciousSamples) == "number"
				and typeof(candidate.HorizontalVelocityIncidentSerial) == "number"
				and typeof(candidate.ObservedHorizontalVelocity) == "number"
				and typeof(candidate.AllowedHorizontalVelocity) == "number"
				and typeof(candidate.MixedIncidentSerial) == "number"
				and typeof(candidate.MixedConsecutive) == "number"
				and typeof(candidate.MixedChannelMask) == "number"
				and typeof(candidate.MixedWindowStartedAt) == "number"
				and typeof(candidate.MixedIncident) == "boolean"
				and typeof(candidate.IntermittentIncidentSerial) == "number"
				and typeof(candidate.IntermittentSuspiciousCount) == "number"
				and typeof(candidate.IntermittentGapObserved) == "boolean"
				and typeof(candidate.IntermittentWindowStartedAt) == "number"
				and typeof(candidate.IntermittentIncident) == "boolean"
				and typeof(candidate.HardCorrectionWindowCount) == "number"
				and typeof(candidate.HardCorrectionWindowStartedAt) == "number"
				and typeof(candidate.CorrectionLifecycleSerial) == "number"
				and typeof(candidate.CorrectionLifecycleCode) == "string"
				and candidate.ActionGuardReady == true
				and typeof(candidate.ActionRejectSerial) == "number"
				and typeof(candidate.ActionHardRejectSerial) == "number"
				and typeof(candidate.LastActionId) == "string"
				and typeof(candidate.LastActionCode) == "string"
				and typeof(candidate.LastActionChannel) == "string"
				and typeof(candidate.LastActionHard) == "boolean"
				and typeof(candidate.TraversalMode) == "string"
				and typeof(candidate.TraversalCode) == "string"
				and typeof(candidate.TraversalEnvironmentCorroborated) == "boolean"
				and typeof(candidate.TraversalExempt) == "boolean"
				and typeof(candidate.TraversalUncorroboratedSamples) == "number"
				and typeof(candidate.SafeReady) == "boolean"
				and typeof(candidate.GameplayEligible) == "boolean"
				and typeof(candidate.HardLocked) == "boolean"
				and typeof(candidate.BurstLocked) == "boolean"
				and typeof(candidate.VehicleEntryAuthorized) == "boolean"
				and typeof(candidate.VehicleSeatIdentityValid) == "boolean"
				and typeof(candidate.NetworkOwnershipMode) == "string"
				and typeof(candidate.NetworkOwnershipReason) == "string"
				and typeof(candidate.NetworkOwnershipSerial) == "number"
				and typeof(candidate.NetworkOwnershipFailures) == "number"
				and (expected.CorrectionSerial == nil or candidate.CorrectionSerial == expected.CorrectionSerial)
				and (expected.CorrectionWindowCount == nil
					or candidate.CorrectionWindowCount == expected.CorrectionWindowCount)
				and (expected.CorrectionWindowStartedAt == nil
					or candidate.CorrectionWindowStartedAt == expected.CorrectionWindowStartedAt)
				and (expected.HorizontalVelocitySuspiciousSamples == nil
					or candidate.HorizontalVelocitySuspiciousSamples
						== expected.HorizontalVelocitySuspiciousSamples)
				and (expected.HorizontalVelocityIncidentSerial == nil
					or candidate.HorizontalVelocityIncidentSerial
						== expected.HorizontalVelocityIncidentSerial)
				and (expected.MixedIncidentSerial == nil
					or candidate.MixedIncidentSerial == expected.MixedIncidentSerial)
				and (expected.MixedConsecutive == nil
					or candidate.MixedConsecutive == expected.MixedConsecutive)
				and (expected.MixedChannelMask == nil
					or candidate.MixedChannelMask == expected.MixedChannelMask)
				and (expected.MixedIncident == nil
					or candidate.MixedIncident == expected.MixedIncident)
				and (expected.IntermittentIncidentSerial == nil
					or candidate.IntermittentIncidentSerial
						== expected.IntermittentIncidentSerial)
				and (expected.IntermittentSuspiciousCount == nil
					or candidate.IntermittentSuspiciousCount
						== expected.IntermittentSuspiciousCount)
				and (expected.IntermittentGapObserved == nil
					or candidate.IntermittentGapObserved
						== expected.IntermittentGapObserved)
				and (expected.IntermittentIncident == nil
					or candidate.IntermittentIncident == expected.IntermittentIncident)
				and (expected.HardCorrectionWindowCount == nil
					or candidate.HardCorrectionWindowCount == expected.HardCorrectionWindowCount)
				and (expected.HardCorrectionWindowStartedAt == nil
					or candidate.HardCorrectionWindowStartedAt
						== expected.HardCorrectionWindowStartedAt)
				and (expected.CorrectionLifecycleSerial == nil
					or candidate.CorrectionLifecycleSerial == expected.CorrectionLifecycleSerial)
				and (expected.CorrectionLifecycleCode == nil
					or candidate.CorrectionLifecycleCode == expected.CorrectionLifecycleCode)
				and (expected.LastCorrectionAction == nil
					or candidate.LastCorrectionAction == expected.LastCorrectionAction)
				and (expected.ActionRejectSerial == nil
					or candidate.ActionRejectSerial == expected.ActionRejectSerial)
				and (expected.ActionHardRejectSerial == nil
					or candidate.ActionHardRejectSerial == expected.ActionHardRejectSerial)
				and (expected.LastActionId == nil or candidate.LastActionId == expected.LastActionId)
				and (expected.LastActionCode == nil or candidate.LastActionCode == expected.LastActionCode)
				and (expected.LastActionChannel == nil
					or candidate.LastActionChannel == expected.LastActionChannel)
				and (expected.LastActionHard == nil or candidate.LastActionHard == expected.LastActionHard)
				and (expected.VehicleEntryAuthorized == nil
					or candidate.VehicleEntryAuthorized == expected.VehicleEntryAuthorized)
				and (expected.VehicleSeatIdentityValid == nil
					or candidate.VehicleSeatIdentityValid == expected.VehicleSeatIdentityValid)
				and (expected.TraversalMode == nil or candidate.TraversalMode == expected.TraversalMode)
				and (expected.TraversalCode == nil or candidate.TraversalCode == expected.TraversalCode)
				and (expected.TraversalEnvironmentCorroborated == nil
					or candidate.TraversalEnvironmentCorroborated
						== expected.TraversalEnvironmentCorroborated)
				and (expected.TraversalExempt == nil
					or candidate.TraversalExempt == expected.TraversalExempt)
				and (expected.TraversalUncorroboratedSamples == nil
					or candidate.TraversalUncorroboratedSamples
						== expected.TraversalUncorroboratedSamples)
				and (expected.GameplayEligible == nil
					or candidate.GameplayEligible == expected.GameplayEligible)
				and (expected.HardLocked == nil or candidate.HardLocked == expected.HardLocked)
				and (expected.BurstLocked == nil or candidate.BurstLocked == expected.BurstLocked)
				and (expected.NetworkOwnershipMode == nil
					or candidate.NetworkOwnershipMode == expected.NetworkOwnershipMode)
				and (expected.NetworkOwnershipReason == nil
					or candidate.NetworkOwnershipReason == expected.NetworkOwnershipReason)
			then candidate else nil
		end)
		if not current then error("Movement integrity replication state missing") end
		return current
	elseif action == "ReadDamageFeedback" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = damageFeedbackData()
			return if candidate
				and (expected.Ready == nil or candidate.Ready == expected.Ready)
				and (expected.Bound == nil or candidate.Bound == expected.Bound)
				and (expected.Active == nil or candidate.Active == expected.Active)
				and (expected.Context == nil or candidate.Context == expected.Context)
				and (expected.MinimumEventSerial == nil
					or (typeof(candidate.EventSerial) == "number"
						and typeof(expected.MinimumEventSerial) == "number"
						and candidate.EventSerial >= expected.MinimumEventSerial))
				and (expected.MinimumDirectionSignalSerial == nil
					or (typeof(candidate.DirectionSignalSerial) == "number"
						and typeof(expected.MinimumDirectionSignalSerial) == "number"
						and candidate.DirectionSignalSerial
							>= expected.MinimumDirectionSignalSerial))
				and (expected.MinimumDirectionAppliedCount == nil
					or (typeof(candidate.DirectionSignalAppliedCount) == "number"
						and typeof(expected.MinimumDirectionAppliedCount) == "number"
						and candidate.DirectionSignalAppliedCount
							>= expected.MinimumDirectionAppliedCount))
				and (expected.DirectionActive == nil
					or candidate.DirectionActive == expected.DirectionActive)
				and (expected.LastDirectionalSourceId == nil
					or candidate.LastDirectionalSourceId
						== expected.LastDirectionalSourceId)
				and (expected.LastDirectionalAttackerUserId == nil
					or candidate.LastDirectionalAttackerUserId
						== expected.LastDirectionalAttackerUserId)
				and (expected.MinimumRenderedOpacitySpread == nil
					or (typeof(candidate.RenderedOpacitySpread) == "number"
						and typeof(expected.MinimumRenderedOpacitySpread) == "number"
						and candidate.RenderedOpacitySpread
							>= expected.MinimumRenderedOpacitySpread))
				and (expected.MinimumEdgeIntensity == nil
					or (typeof(candidate.EdgeIntensity) == "number"
						and typeof(expected.MinimumEdgeIntensity) == "number"
						and candidate.EdgeIntensity >= expected.MinimumEdgeIntensity))
			then candidate else nil
		end)
		if not current then error("Infantry damage feedback state missing") end
		return current
	elseif action == "ReadPerformanceQuality" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = performanceQualityData()
			return if candidate
				and (expected.Profile == nil or candidate.Profile == expected.Profile)
				and (expected.Forced == nil or candidate.Forced == expected.Forced)
				and (expected.AcceptanceReady == nil
					or candidate.AcceptanceReady == expected.AcceptanceReady)
				and (expected.AcceptancePassed == nil
					or candidate.AcceptancePassed == expected.AcceptancePassed)
				and (expected.AcceptanceCode == nil
					or candidate.AcceptanceCode == expected.AcceptanceCode)
				and (expected.MinimumAcceptanceSamples == nil
					or (typeof(candidate.AcceptanceSampleCount) == "number"
						and typeof(expected.MinimumAcceptanceSamples) == "number"
						and candidate.AcceptanceSampleCount >= expected.MinimumAcceptanceSamples))
				and (expected.WorldEffectFixtureBaseRate == nil
					or candidate.WorldEffectFixtureBaseRate == expected.WorldEffectFixtureBaseRate)
				and (expected.VehicleLodFixtureCoreModifier == nil
					or candidate.VehicleLodFixtureCoreModifier
						== expected.VehicleLodFixtureCoreModifier)
				and (expected.VehicleLodFixtureSecondaryModifier == nil
					or candidate.VehicleLodFixtureSecondaryModifier
						== expected.VehicleLodFixtureSecondaryModifier)
				and (expected.VehicleLodFixtureDetailModifier == nil
					or candidate.VehicleLodFixtureDetailModifier
						== expected.VehicleLodFixtureDetailModifier)
				and (expected.MinimumVehicleLodTrackedParts == nil
					or (typeof(candidate.VehicleLodTrackedPartCount) == "number"
						and typeof(expected.MinimumVehicleLodTrackedParts) == "number"
						and candidate.VehicleLodTrackedPartCount
							>= expected.MinimumVehicleLodTrackedParts))
				and (expected.MinimumRevision == nil
					or (typeof(candidate.Revision) == "number"
						and typeof(expected.MinimumRevision) == "number"
						and candidate.Revision >= expected.MinimumRevision))
			then candidate else nil
		end)
		if not current then error("Performance quality state missing") end
		return current
	elseif action == "SetPerformanceQuality" then
		if typeof(data) ~= "string" then error("Performance quality override payload invalid") end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("PerformanceQualityAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Performance quality automation missing")
		end
		if not automation:Invoke("SetProfile", data) then
			error("Performance quality override rejected")
		end
		local expectedProfile = if data == "AUTO"
			then Config.PerformanceQuality.ResolveInitialProfile(
				hud:GetAttribute("InputMode"),
				hud.AbsoluteSize.X,
				hud.AbsoluteSize.Y
			).Id
			else data
		local current = waitUntil(3, function()
			local candidate = performanceQualityData()
			local candidateProfile = candidate and Config.PerformanceQuality.ResolveProfile(candidate.Profile)
			local fixtureMatches = candidate ~= nil
				and (candidate.WorldEffectFixtureBaseRate == nil
					or (typeof(candidate.WorldEffectFixtureBaseRate) == "number"
						and candidateProfile ~= nil
						and typeof(candidate.WorldEffectFixtureRate) == "number"
						and math.abs(candidate.WorldEffectFixtureRate
							- candidate.WorldEffectFixtureBaseRate * candidateProfile.WorldEffectRateScale) <= 0.001))
			return if candidate
				and candidate.Profile == expectedProfile
				and candidate.Forced == (data ~= "AUTO")
				and candidate.WorldEffectQualityProfile == expectedProfile
				and candidate.VehicleLodQualityProfile == expectedProfile
				and fixtureMatches
			then candidate else nil
		end)
		if not current then error("Performance quality override did not apply") end
		return current
	elseif action == "SetInputMode" then
		local requestedMode = if typeof(data) == "table" then data.Mode else data
		local expectedMode = if typeof(data) == "table" then data.ExpectedMode else requestedMode
		if requestedMode == "AUTO" and typeof(data) ~= "table" then
			expectedMode = nil
		end
		if typeof(requestedMode) ~= "string" or (expectedMode ~= nil and typeof(expectedMode) ~= "string") then
			error("Input mode override payload invalid")
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("InputUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Input UI automation missing")
		end
		if not automation:Invoke("SetMode", requestedMode) then
			error("Input mode override rejected")
		end
		local current = waitUntil(3, function()
			local candidate = inputHudData()
			return if candidate and (expectedMode == nil or candidate.Mode == expectedMode) then candidate else nil
		end)
		if not current then error("Input mode override did not apply") end
		return current
	elseif action == "InterruptInput" then
		if typeof(data) ~= "table"
			or typeof(data.EventId) ~= "string"
			or typeof(data.SourceName) ~= "string"
		then
			error("Input interruption payload invalid")
		end
		local before = inputHudData()
		if not before or typeof(before.InterruptionSerial) ~= "number" then
			error("Input interruption telemetry missing")
		end
		local policy = Config.InputActions.ResolveInterruption(data.EventId, before.Mode)
		if not policy.Valid then
			error("Input interruption policy rejected")
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("InputUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Input UI automation missing")
		end
		if not automation:Invoke("Interrupt", {
			EventId = data.EventId,
			SourceName = data.SourceName,
		}) then
			error("Input interruption rejected")
		end
		local current = waitUntil(4, function()
			local candidate = inputHudData()
			return if candidate
				and candidate.InterruptionReady == true
				and candidate.InterruptionSerial == before.InterruptionSerial + 1
				and candidate.LastInterruptionEvent == data.EventId
				and candidate.LastInterruptionCode == policy.Code
				and candidate.LastInterruptionSource == data.SourceName
				and (data.ExpectedHeldActionCount == nil
					or candidate.HeldActionCount == data.ExpectedHeldActionCount)
				and (data.ExpectedAimRequested == nil
					or candidate.AimRequested == data.ExpectedAimRequested)
				and (data.ExpectedSprintRequested == nil
					or candidate.SprintRequested == data.ExpectedSprintRequested)
			then candidate else nil
		end)
		if not current then error("Input interruption did not settle") end
		return current
	elseif action == "SetInfantryMove" then
		if typeof(data) ~= "boolean" then error("Infantry move payload invalid") end
		automatedForwardMovement = data
		if not data then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then humanoid:Move(Vector3.zero, false) end
		end
		task.wait(0.2)
		return inputHudData()
	elseif action == "SetInfantrySprint" then
		if typeof(data) ~= "boolean" then error("Infantry sprint payload invalid") end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("InputUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Input UI automation missing")
		end
		local phase = if data then "Begin" else "End"
		local snapshot = inputHudData()
		local sourceName = if snapshot and snapshot.Mode == "GAMEPAD"
			then "Gamepad1"
			else if snapshot and snapshot.Mode == "TOUCH" then "Touch" else "Keyboard"
		if not automation:Invoke("Dispatch", {
			ActionId = "SPRINT",
			Phase = phase,
			SourceName = sourceName,
		}) then
			error("Infantry sprint dispatch rejected")
		end
		local current = waitUntil(3, function()
			local candidate = inputHudData()
			return if candidate
				and candidate.SprintReady == true
				and candidate.SprintVersion == Config.InfantryMovement.Version
				and candidate.SprintRequested == data
			then candidate else nil
		end)
		if not current then error("Infantry sprint request did not settle") end
		return current
	elseif action == "SendMovementPayload" then
		local remote = remotes:FindFirstChild("MovementStateRequest")
		if not remote or not remote:IsA("RemoteEvent") then error("Movement remote missing") end
		remote:FireServer(data)
		task.wait(0.25)
		return inputHudData()
	elseif action == "FloodMovementState" then
		local remote = remotes:FindFirstChild("MovementStateRequest")
		if not remote or not remote:IsA("RemoteEvent") then error("Movement remote missing") end
		local count = math.clamp(math.floor(tonumber(data) or 20), 6, 40)
		for _ = 1, count do remote:FireServer(true) end
		task.wait(0.5)
		return {
			Sent = count,
			RejectCount = player:GetAttribute("RemoteGuardRejectCount") or 0,
			LastRejected = player:GetAttribute("RemoteGuardLastRejected") or "",
			MovementState = player:GetAttribute("MovementState"),
			MovementDesiredSprint = player:GetAttribute("MovementDesiredSprint"),
		}
	elseif action == "SetInfantryAim" then
		if typeof(data) ~= "boolean" then error("Infantry aim payload invalid") end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("TriFrontHUD")
		local automation = hud and hud:FindFirstChild("InputUiAutomation")
		if not automation or not automation:IsA("BindableFunction") then
			error("Input UI automation missing")
		end
		local phase = if data then "Begin" else "End"
		local snapshot = inputHudData()
		local sourceName = if snapshot and snapshot.Mode == "GAMEPAD"
			then "Gamepad1"
			else if snapshot and snapshot.Mode == "TOUCH" then "Touch" else "MouseButton2"
		if not automation:Invoke("Dispatch", {
			ActionId = "AIM",
			Phase = phase,
			SourceName = sourceName,
		}) then
			error("Infantry aim dispatch rejected")
		end
		local current = waitUntil(4, function()
			local candidate = inputHudData()
			if not candidate
				or candidate.AimReady ~= true
				or candidate.AimVersion ~= Config.InfantryAim.Version
				or candidate.AimRequested ~= data
				or candidate.AimActive ~= data
			then
				return nil
			end
			local aimAlpha = tonumber(candidate.AimAlpha) or -1
			local cameraFov = tonumber(candidate.CameraFieldOfView) or -1
			local crosshairScale = tonumber(candidate.CrosshairScale) or -1
			local viewmodelAlpha = tonumber(candidate.ViewmodelAimAlpha) or -1
			if data then
				return if aimAlpha >= 0.9
					and viewmodelAlpha >= 0.85
					and cameraFov <= Config.InfantryAim.AimFieldOfView + 1
					and crosshairScale <= Config.InfantryAim.CrosshairScaleAtAim + 0.05
					and candidate.ViewmodelAiming == true
				then candidate else nil
			end
			return if aimAlpha <= 0.1
				and viewmodelAlpha <= 0.15
				and cameraFov >= Config.InfantryAim.HipFieldOfView - 1
				and crosshairScale >= 0.95
				and candidate.ViewmodelAiming == false
			then candidate else nil
		end)
		if not current then error("Infantry aim transition did not settle") end
		return current
	elseif action == "ReadInputHud" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = inputHudData()
			return if candidate
				and (expected.Ready == nil or candidate.Ready == expected.Ready)
				and (expected.Version == nil or candidate.Version == expected.Version)
				and (expected.Mode == nil or candidate.Mode == expected.Mode)
				and (expected.Context == nil or candidate.Context == expected.Context)
				and (expected.Revision == nil or candidate.Revision == expected.Revision)
				and (expected.ActionCount == nil or candidate.ActionCount == expected.ActionCount)
				and (expected.TouchActionCount == nil or candidate.TouchActionCount == expected.TouchActionCount)
				and (expected.InterruptionReady == nil
					or candidate.InterruptionReady == expected.InterruptionReady)
				and (expected.InterruptionSerial == nil
					or candidate.InterruptionSerial == expected.InterruptionSerial)
				and (expected.LastInterruptionEvent == nil
					or candidate.LastInterruptionEvent == expected.LastInterruptionEvent)
				and (expected.LastInterruptionCode == nil
					or candidate.LastInterruptionCode == expected.LastInterruptionCode)
				and (expected.LastInterruptionSource == nil
					or candidate.LastInterruptionSource == expected.LastInterruptionSource)
				and (expected.HeldActionCount == nil
					or candidate.HeldActionCount == expected.HeldActionCount)
				and (expected.ConnectedGamepadCount == nil
					or candidate.ConnectedGamepadCount == expected.ConnectedGamepadCount)
				and (expected.TouchVisible == nil or candidate.TouchVisible == expected.TouchVisible)
				and (expected.VisibleButtonCount == nil or candidate.VisibleButtonCount == expected.VisibleButtonCount)
				and (expected.NoOverlap == nil or candidate.NoOverlap == expected.NoOverlap)
				and (expected.WithinViewport == nil or candidate.WithinViewport == expected.WithinViewport)
				and (expected.MinimumTarget == nil or candidate.MinimumTarget == expected.MinimumTarget)
				and (expected.TextFits == nil or candidate.TextFits == expected.TextFits)
				and (expected.AimReady == nil or candidate.AimReady == expected.AimReady)
				and (expected.AimVersion == nil or candidate.AimVersion == expected.AimVersion)
				and (expected.AimRequested == nil or candidate.AimRequested == expected.AimRequested)
				and (expected.AimActive == nil or candidate.AimActive == expected.AimActive)
				and (expected.AimRevision == nil or candidate.AimRevision == expected.AimRevision)
				and (expected.SprintReady == nil or candidate.SprintReady == expected.SprintReady)
				and (expected.SprintVersion == nil or candidate.SprintVersion == expected.SprintVersion)
				and (expected.SprintRequested == nil or candidate.SprintRequested == expected.SprintRequested)
				and (expected.SprintTouchAuto == nil or candidate.SprintTouchAuto == expected.SprintTouchAuto)
				and (expected.MovementReady == nil or candidate.MovementReady == expected.MovementReady)
				and (expected.MovementVersion == nil or candidate.MovementVersion == expected.MovementVersion)
				and (expected.MovementState == nil or candidate.MovementState == expected.MovementState)
				and (expected.MovementDesiredSprint == nil or candidate.MovementDesiredSprint == expected.MovementDesiredSprint)
			then candidate else nil
		end)
		if not current then error("Input HUD state missing") end
		return current
	elseif action == "ReadCombatInputAcceptance" then
		local current = inputHudData()
		if not current or typeof(current.CombatInputAcceptance) ~= "table" then
			error("Combat input acceptance state missing")
		end
		return current.CombatInputAcceptance
	elseif action == "ReadDirectiveHud" then
		local expected = if typeof(data) == "table" then data else {}
		local current = waitUntil(3, function()
			local candidate = directiveHudData()
			return if candidate
				and (expected.Ready == nil or candidate.Ready == expected.Ready)
				and (expected.DirectiveRound == nil or candidate.DirectiveRound == expected.DirectiveRound)
				and (expected.DirectiveId == nil or candidate.DirectiveId == expected.DirectiveId)
				and (expected.Progress == nil or candidate.Progress == expected.Progress)
				and (expected.Target == nil or candidate.Target == expected.Target)
				and (expected.Complete == nil or candidate.Complete == expected.Complete)
				and (expected.Revision == nil or candidate.Revision == expected.Revision)
				and (expected.RewardSerial == nil or candidate.RewardSerial == expected.RewardSerial)
				and (expected.CompletedCount == nil or candidate.CompletedCount == expected.CompletedCount)
			then candidate else nil
		end)
		if not current then
			error("Frontline directive HUD state missing")
		end
		return current
	elseif action == "ReloadRifle" then
		local reloadWeapon = remotes:FindFirstChild("ReloadWeapon")
		if not reloadWeapon or not reloadWeapon:IsA("RemoteEvent") then
			error("ReloadWeapon remote missing")
		end
		reloadWeapon:FireServer()
		local started = waitUntil(2, function()
			return player:GetAttribute("Reloading") == true
		end)
		if not started then
			error("Rifle reload did not start")
		end
		local finished = waitUntil(6, function()
			return player:GetAttribute("Reloading") == false
		end)
		if not finished then
			error("Rifle reload did not finish")
		end
		return {
			Ammo = player:GetAttribute("Ammo"),
			ReserveAmmo = player:GetAttribute("ReserveAmmo"),
		}
	elseif action == "ExitVehicle" then
		local exitVehicle = remotes:FindFirstChild("ExitVehicle")
		if not exitVehicle or not exitVehicle:IsA("RemoteEvent") then
			error("ExitVehicle remote missing")
		end
		exitVehicle:FireServer()
		return {}
	end
	error("Unknown test command: " .. tostring(action))
end

commandRemote.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" or payload.Nonce ~= nonce or typeof(payload.Id) ~= "number" then
		return
	end
	task.spawn(function()
		local ok, result = xpcall(function()
			return executeCommand(payload)
		end, debug.traceback)
		reportRemote:FireServer({
			Kind = "CommandComplete",
			Nonce = nonce,
			CommandId = payload.Id,
			Success = ok,
			Error = if ok then "" else tostring(result),
			Data = if ok then result else {},
		})
	end)
end)

local factionId = waitUntil(BOOT_TIMEOUT_SECONDS, function()
	local value = player:GetAttribute("FactionId")
	return if typeof(value) == "number" then value else nil
end)
local character = waitUntil(BOOT_TIMEOUT_SECONDS, function()
	local current = player.Character
	return if current and current:FindFirstChildOfClass("Humanoid") and current:FindFirstChild("HumanoidRootPart") then current else nil
end)
local hud = waitUntil(BOOT_TIMEOUT_SECONDS, function()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local candidate = playerGui and playerGui:FindFirstChild("TriFrontHUD")
	return if candidate and candidate:GetAttribute("Ready") == true then candidate else nil
end)

local teamText = ""
local baseCardCount = 0
local objectiveHudReady = false
local loadoutHudReady = false
local viewmodelReady = false
local viewmodelState = nil
local worldWeaponControllerReady = false
local performanceQualityReady = false
local performanceQualityProfile = ""
local damageFeedbackState = nil
local vehicleAbilityReady = false
local vehicleDamageStateReady = false
local economyHudReady = false
local roundDebriefReady = false
local shopHudReady = false
local tacticalReady = false
local vehicleAccessReady = false
local persistenceReady = false
local persistenceWarningReady = false
local weatherReady = false
local audioReady = false
local hapticFeedbackReady = false
local hapticFeedbackState = nil
local spotHudReady = false
local monetizationReady = false
local tacticalCompassReady = false
local qualityData = nil
if hud then
	local topBar = hud:FindFirstChild("TopBar")
	local teamLabel = topBar and topBar:FindFirstChild("Team")
	local baseStrip = topBar and topBar:FindFirstChild("BaseStrip")
	local expectedTeam = factionId and Config.TeamById[factionId]
	if teamLabel and teamLabel:IsA("TextLabel") and expectedTeam then
		waitUntil(10, function()
			return teamLabel.Text == expectedTeam.Name
		end)
		teamText = teamLabel.Text
	end
	if baseStrip then
		for _, baseData in Config.Bases do
			local card = baseStrip:FindFirstChild(baseData.Id)
			if card and card:IsA("Frame") then
				baseCardCount += 1
			end
		end
	end
	local compassData = waitUntil(10, function()
		local compass = hud:FindFirstChild("TacticalCompass")
		local markerStrip = compass and compass:FindFirstChild("MarkerStrip")
		local compassMarkerCount = 0
		local compassOwnersReady = true
		if markerStrip then
			for _, baseData in Config.Bases do
				local marker = markerStrip:FindFirstChild(baseData.Id)
				local state = basesState:FindFirstChild(baseData.Id)
				if marker and marker:IsA("TextLabel") and state then
					compassMarkerCount += 1
					compassOwnersReady = compassOwnersReady
						and marker:GetAttribute("BaseId") == baseData.Id
						and marker:GetAttribute("OwnerTeamId") == state:GetAttribute("OwnerTeamId")
						and typeof(marker:GetAttribute("BearingDegrees")) == "number"
						and typeof(marker:GetAttribute("DistanceStuds")) == "number"
						and typeof(marker:GetAttribute("OffscreenSide")) == "number"
				else
					compassOwnersReady = false
				end
			end
		else
			compassOwnersReady = false
		end
		return if compass ~= nil
			and compass:IsA("Frame")
			and compass:GetAttribute("Ready") == true
			and compass:GetAttribute("Version") == Config.TacticalCompass.Version
			and compass:GetAttribute("MarkerCount") == #Config.Bases
			and compass:GetAttribute("TickStepDegrees") == Config.TacticalCompass.TickStepDegrees
			and compass:GetAttribute("FieldOfViewDegrees") == Config.TacticalCompass.FieldOfViewDegrees
			and typeof(compass:GetAttribute("HeadingDegrees")) == "number"
			and compass:FindFirstChild("Heading") ~= nil
			and compass:FindFirstChild("TickStrip") ~= nil
			and compass:FindFirstChild("CenterNotch") ~= nil
			and compassMarkerCount == #Config.Bases
			and compassOwnersReady
		then compass
		else nil
	end)
	tacticalCompassReady = compassData ~= nil
	local objectiveData = waitUntil(10, function()
		local current = objectiveHudData()
		return if current
			and current.ObjectiveId == Config.CentralObjective.Id
			and current.OwnerTeamId == Config.CentralObjective.InitialOwnerTeamId
			and current.Visible == true
		then current else nil
	end)
	objectiveHudReady = objectiveData ~= nil
	local loadoutData = waitUntil(10, function()
		local current = loadoutHudData()
		return if current
			and current.ActiveLoadoutId == Config.DefaultLoadoutId
			and current.PendingLoadoutId == Config.DefaultLoadoutId
			and current.SelectionState == "Current"
			and current.CardCount == #Config.Loadouts
			and current.SlotCount == #Config.Loadouts
			and current.SlotsReady == true
			and current.ActiveButtonCount == 1
			and current.PendingButtonCount == 1
			and current.Visible == true
		then current else nil
	end)
	loadoutHudReady = loadoutData ~= nil
	local defaultViewmodel = RifleViewmodelSpec.ResolveProfile(Config.LoadoutById[Config.DefaultLoadoutId].ViewmodelProfile)
	viewmodelState = waitUntil(10, function()
		local current = viewmodelData()
		return if current
			and defaultViewmodel
			and current.ProfileId == defaultViewmodel.Id
			and current.WeaponName == defaultViewmodel.WeaponName
			and current.Silhouette == defaultViewmodel.Silhouette
			and current.SpecVersion == RifleViewmodelSpec.Version
			and current.PartCount == #defaultViewmodel.Parts
			and current.BasePartCount == #defaultViewmodel.Parts
			and current.ExpectedPartCount == #defaultViewmodel.Parts
			and current.PartBudget == RifleViewmodelSpec.PartBudget
			and current.RootCount == 1
			and current.MuzzleCount == 1
			and current.MagazineCount == 1
			and current.LeftArmCount == 1
			and current.LeftHandCount == 1
			and current.ParentIsCamera == true
			and current.GuiProfileId == defaultViewmodel.Id
		then current else nil
	end)
	viewmodelReady = viewmodelState ~= nil
	local worldWeaponTelemetry = hud:FindFirstChild("TriFrontWorldWeapons")
	worldWeaponControllerReady = worldWeaponTelemetry ~= nil
		and worldWeaponTelemetry:IsA("Folder")
		and worldWeaponTelemetry:GetAttribute("Ready") == true
		and worldWeaponTelemetry:GetAttribute("SpecVersion") == Config.WorldWeaponVisual.Version
		and worldWeaponTelemetry:GetAttribute("ProfileCount") == #Config.WorldWeaponVisual.ProfileOrder
		and worldWeaponTelemetry:GetAttribute("PartBudget") == Config.WorldWeaponVisual.PartBudget
		and worldWeaponTelemetry:GetAttribute("MotionVersion") == Config.WorldWeaponVisual.Motion.Version
		and worldWeaponTelemetry:GetAttribute("SupportPoseVersion") == Config.WorldWeaponVisual.SupportPose.Version
		qualityData = waitUntil(10, function()
			local current = performanceQualityData()
			return if current
				and current.Ready == true
				and current.VehicleLodReady == true
				and typeof(current.VehicleLodQualityProfile) == "string"
				and current.VehicleLodQualityProfile ~= ""
			then current else nil
		end)
	local qualityProfile = qualityData and Config.PerformanceQuality.ResolveProfile(qualityData.Profile)
		performanceQualityReady = qualityData ~= nil
		and qualityData.Ready == true
		and qualityData.Version == Config.PerformanceQuality.Version
		and typeof(qualityData.Revision) == "number"
		and typeof(qualityData.AcceptanceReady) == "boolean"
		and typeof(qualityData.AcceptancePassed) == "boolean"
		and typeof(qualityData.AcceptanceCode) == "string"
		and typeof(qualityData.AcceptanceSampleCount) == "number"
		and typeof(qualityData.AcceptanceWindowSeconds) == "number"
		and typeof(qualityData.AcceptanceAverageFps) == "number"
		and typeof(qualityData.AcceptanceP10Fps) == "number"
		and typeof(qualityData.AcceptanceMinimumFps) == "number"
		and typeof(qualityData.AcceptanceContext) == "string"
		and typeof(qualityData.AcceptanceProfile) == "string"
		and typeof(qualityData.AcceptanceViewportWidth) == "number"
		and typeof(qualityData.AcceptanceViewportHeight) == "number"
		and qualityProfile ~= nil
		and qualityData.DustRateScale == qualityProfile.DustRateScale
		and qualityData.WorldEffectRateScale == qualityProfile.WorldEffectRateScale
		and qualityData.WorldWeaponMaxVisible == qualityProfile.WorldWeaponMaxVisible
		and qualityData.WorldWeaponMaxDistance == qualityProfile.WorldWeaponMaxDistance
		and qualityData.WorldWeaponRefreshSeconds == qualityProfile.WorldWeaponRefreshSeconds
		and qualityData.WeatherQualityProfile == qualityProfile.Id
		and qualityData.WeatherDustRateScale == qualityProfile.DustRateScale
		and qualityData.WorldWeaponQualityProfile == qualityProfile.Id
		and qualityData.WorldWeaponEffectiveMaxVisible == qualityProfile.WorldWeaponMaxVisible
		and qualityData.WorldWeaponEffectiveMaxDistance == qualityProfile.WorldWeaponMaxDistance
		and qualityData.WorldWeaponEffectiveRefreshSeconds == qualityProfile.WorldWeaponRefreshSeconds
		and qualityData.WorldEffectReady == true
		and qualityData.WorldEffectSpecVersion == Config.PerformanceQuality.Version
		and qualityData.WorldEffectQualityProfile == qualityProfile.Id
		and qualityData.WorldEffectEffectiveRateScale == qualityProfile.WorldEffectRateScale
		and qualityData.VehicleLodReady == true
		and qualityData.VehicleLodSpecVersion == Config.VehicleVisualLod.Version
		and qualityData.VehicleLodMode == Config.VehicleVisualLod.Mode
		and qualityData.VehicleLodQualityProfile == qualityProfile.Id
		and typeof(qualityData.VehicleLodTrackedVehicleCount) == "number"
		and typeof(qualityData.VehicleLodTrackedPartCount) == "number"
		and typeof(qualityData.VehicleLodCorePartCount) == "number"
		and typeof(qualityData.VehicleLodSecondaryPartCount) == "number"
		and typeof(qualityData.VehicleLodDetailPartCount) == "number"
		and typeof(qualityData.VehicleLodVisibleScalablePartCount) == "number"
		and typeof(qualityData.VehicleLodCulledScalablePartCount) == "number"
		and typeof(qualityData.VehicleLodLocalOccupiedVehicleCount) == "number"
			and typeof(qualityData.VehicleLodCameraAvailable) == "boolean"
			and typeof(qualityData.VehicleLodRevision) == "number"
		if not performanceQualityReady then
			warn("[TRI-FRONT][MULTI][QUALITY_BOOT_DIAG] " .. HttpService:JSONEncode(qualityData))
		end
		performanceQualityProfile = if qualityProfile then qualityProfile.Id else ""
	damageFeedbackState = waitUntil(10, function()
		local candidate = damageFeedbackData()
		return if candidate
			and candidate.Ready == true
			and candidate.SpecVersion == Config.InfantryDamageFeedback.Version
			and candidate.Mode == Config.InfantryDamageFeedback.Mode
			and candidate.DirectionReady == true
			and candidate.DirectionSignalVersion
				== Config.InfantryDamageFeedback.DirectionSignalVersion
			and candidate.DirectionSignalMode
				== Config.InfantryDamageFeedback.DirectionSignalMode
			and candidate.Bound == true
			and candidate.EdgeFrameCount == Config.InfantryDamageFeedback.EdgeFrameCount
			and candidate.RenderedEdgeFrameCount
				== Config.InfantryDamageFeedback.EdgeFrameCount
			and candidate.GradientCount == Config.InfantryDamageFeedback.EdgeFrameCount
		then candidate else nil
	end)
	local vehicleAbilityRemote = remotes:FindFirstChild("VehicleAbility")
	vehicleAbilityReady = Config.VehicleAbilities.Version == 1
		and Config.InputActions.Actions.TACTICAL.Contexts.VEHICLE_TANK == true
		and Config.InputActions.Actions.TACTICAL.Contexts.VEHICLE_JET == true
		and vehicleAbilityRemote ~= nil
		and vehicleAbilityRemote:IsA("RemoteEvent")
	vehicleDamageStateReady = Config.VehicleDamageStates.Version == 1
		and #Config.VehicleDamageStates.Order == 4
		and Config.VehicleDamageStates.EffectEmitterCount == 3
		and gameState:GetAttribute("VehicleDamageStateReady") == true
		and gameState:GetAttribute("VehicleDamageStateVersion") == Config.VehicleDamageStates.Version
		and gameState:GetAttribute("VehicleDamageStateCount") == #Config.VehicleDamageStates.Order
		and gameState:GetAttribute("VehicleDamageEffectEmitterCount") == Config.VehicleDamageStates.EffectEmitterCount
	local economyData = waitUntil(10, function()
		local current = economyHudData()
		return if current
			and current.EconomyReady == true
			and typeof(current.RoundScore) == "number"
			and typeof(current.SessionScore) == "number"
			and typeof(current.Credits) == "number"
			and typeof(current.SalaryRemaining) == "number"
			and typeof(current.SalaryActivitySource) == "string"
			and typeof(current.SalaryActivitySerial) == "number"
			and typeof(current.SalaryGraceRemaining) == "number"
			and current.SalaryTrustedRequired == true
			and current.LeaderScore == current.SessionScore
			and current.HudEconomyReady == true
			and current.HudRoundScore == current.RoundScore
			and current.HudSessionScore == current.SessionScore
			and current.HudCredits == current.Credits
			and current.HudKills == current.Kills
			and current.HudDeaths == current.Deaths
			and current.HudSalaryStatus == current.SalaryStatus
			and current.HudSalaryRemaining == current.SalaryRemaining
			and current.HudSalaryRequired == current.SalaryRequired
			and current.HudSalaryActivitySource == current.SalaryActivitySource
			and current.HudSalaryActivitySerial == current.SalaryActivitySerial
			and current.HudSalaryGraceRemaining == current.SalaryGraceRemaining
			and current.HudSalaryTrustedRequired == current.SalaryTrustedRequired
			and current.Visible == true
		then current else nil
	end)
	economyHudReady = economyData ~= nil
	local function premiumCatalogAtSafeBaseline(current)
		if not current or typeof(current.PremiumPasses) ~= "table" then
			return false
		end
		for _, passKey in Config.Monetization.PassOrder do
			local pass = Config.Monetization.Passes[passKey]
			local state = current.PremiumPasses[passKey]
			if not state
				or state.Configured ~= false
				or state.CatalogEnabled ~= false
				or state.Owned ~= false
				or state.QueryStatus ~= "UNCONFIGURED"
				or state.ProductInfoStatus ~= "UNCONFIGURED"
				or state.Action ~= "NONE"
				or state.ActionEnabled ~= false
				or state.GameplayImpact ~= "NONE"
				or state.ThemeKey ~= pass.ThemeKey
			then
				return false
			end
		end
		return true
	end
	local function developerProductCatalogAtSafeBaseline(current)
		if not current or typeof(current.DeveloperProducts) ~= "table" then
			return false
		end
		for _, productKey in Config.Monetization.ProductOrder do
			local product = Config.Monetization.Products[productKey]
			local state = current.DeveloperProducts[productKey]
			if not state
				or state.Configured ~= false
				or state.CatalogEnabled ~= false
				or state.ProductId ~= 0
				or state.CreditAmount ~= product.CreditAmount
				or state.ProductInfoStatus ~= "UNCONFIGURED"
				or state.PriceInRobux ~= 0
				or state.Action ~= "NONE"
				or state.ActionEnabled ~= false
				or state.GameplayImpact ~= "CREDITS"
			then
				return false
			end
		end
		return true
	end
	local shopData = waitUntil(10, function()
		local current = shopHudData()
		local standard = current and current.Items.ARMOR_STANDARD
		local reinforced = current and current.Items.ARMOR_REINFORCED
		local tankLicense = current and current.Items.VEHICLE_TANK_LICENSE
		local jetLicense = current and current.Items.VEHICLE_JET_LICENSE
		return if current
			and current.ShopReady == true
			and current.PersistenceReady == true
			and current.PersistenceStatus == "READY"
			and current.PersistenceMode == "Memory"
			and current.PersistenceCloudVerified == false
			and current.PersistenceCloudHealthCode == "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
			and current.Open == false
			and current.OverlayVisible == false
			and current.TriggerVisible == true
			and current.CardCount == #Config.Shop.ItemOrder
			and current.ExpectedCardCount == #Config.Shop.ItemOrder
			and current.CardsReady == true
			and current.Mode == "CREDITS"
			and current.CreditsCardsVisible == true
			and current.PremiumCardsVisible == false
			and current.MonetizationReady == true
			and current.MonetizationEnabled == false
			and current.MonetizationCatalogStatus == "MISSING_IDS"
			and current.MarketplacePassCatalogAuditCode == "CATALOG_AUDIT_UNCONFIGURED"
			and current.PremiumCardCount == #Config.Monetization.PassOrder
			and current.ExpectedPremiumCardCount == #Config.Monetization.PassOrder
			and current.PremiumCardsReady == true
			and current.PremiumConfiguredCount == 0
			and current.PremiumOwnedCount == 0
			and current.PremiumBusyPassKey == ""
			and current.PremiumAllCosmetic == true
			and premiumCatalogAtSafeBaseline(current)
			and current.PremiumConfigured == false
			and current.PremiumOwned == false
			and current.PremiumQueryStatus == "UNCONFIGURED"
			and current.PremiumProductInfoStatus == "UNCONFIGURED"
			and current.PremiumAction == "NONE"
			and current.PremiumActionEnabled == false
			and current.PremiumGameplayImpact == "NONE"
			and current.PremiumExternalPromptCount == 0
			and current.PremiumExternalProductInfoQueryCount == 0
			and current.DeveloperProductsEnabled == false
			and current.DeveloperProductCatalogStatus == "MISSING_IDS"
			and current.MarketplaceProductCatalogAuditCode == "CATALOG_AUDIT_UNCONFIGURED"
			and current.MarketplaceDeveloperProductUniverseCatalogVerified == false
			and current.MarketplaceReceiptPersistenceCloudReady == false
			and current.MarketplaceReceiptPersistenceCloudCode == "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
			and current.DeveloperProductCardCount == #Config.Monetization.ProductOrder
			and current.ExpectedDeveloperProductCardCount == #Config.Monetization.ProductOrder
			and current.DeveloperProductCardsReady == true
			and current.DeveloperProductConfiguredCount == 0
			and current.DeveloperProductBusyKey == ""
			and current.DeveloperProductsAllCredits == true
			and current.DeveloperProductPromptAttemptSerial == 0
			and current.DeveloperProductExternalPromptCount == 0
			and current.DeveloperProductExternalInfoQueryCount == 0
			and developerProductCatalogAtSafeBaseline(current)
			and current.SupporterTheme == false
			and current.PremiumThemeActive == false
			and current.PremiumThemeKey == "NONE"
			and current.PremiumPassKey == ""
			and current.SupporterHudBadgeVisible == false
			and current.PanelWithinViewport == true
			and standard
			and standard.Owned == true
			and standard.Equipped == true
			and standard.ActiveArmor == true
			and reinforced
			and reinforced.Owned == false
			and tankLicense
			and tankLicense.Owned == false
			and tankLicense.VehicleType == "Tank"
			and jetLicense
			and jetLicense.Owned == false
			and jetLicense.VehicleType == "Jet"
		then current else nil
	end)
	shopHudReady = shopData ~= nil
	local playerPassAttributesReady = true
	for _, passKey in Config.Monetization.PassOrder do
		playerPassAttributesReady = playerPassAttributesReady
			and player:GetAttribute("PassConfigured_" .. passKey) == false
			and player:GetAttribute("PassQueryStatus_" .. passKey) == "UNCONFIGURED"
			and player:GetAttribute("OwnsPass_" .. passKey) == false
	end
	monetizationReady = shopData ~= nil
		and player:GetAttribute("MonetizationReady") == true
		and player:GetAttribute("MonetizationRevision") == 0
		and player:GetAttribute("MonetizationOwnedPassCount") == 0
		and playerPassAttributesReady
		and player:GetAttribute("LastMonetizationCode") == "MISSING_IDS"
		and player:GetAttribute("LastMonetizationPassKey") == ""
	local warningData = waitUntil(10, function()
		local current = persistenceWarningData()
		return if current
			and current.Visible == false
			and current.HudVisible == false
			and current.Status == "READY"
			and current.LockStatus == "HELD"
			and current.LockMode == "Memory"
		then current else nil
	end)
	persistenceWarningReady = warningData ~= nil
	local weatherData = waitUntil(10, function()
		local current = weatherVisualData()
		local profile = Config.Weather.ProfileById.CLEAR
		return if current
			and current.WeatherId == "CLEAR"
			and current.GameStateWeatherId == "CLEAR"
			and current.VisualReady == true
			and current.VisualRevision == current.GameStateWeatherRevision
			and current.DustEnabled == false
			and current.DustRate == 0
			and math.abs(current.AtmosphereDensity - profile.Atmosphere.Density) <= 0.001
			and math.abs(current.CloudCover - profile.Clouds.Cover) <= 0.001
			and math.abs(current.Saturation - profile.ColorCorrection.Saturation) <= 0.001
			and math.abs(current.BloomIntensity - profile.Bloom.Intensity) <= 0.001
			and math.abs(current.SunRaysIntensity - profile.SunRays.Intensity) <= 0.001
			and current.CloudsEnabled == true
			and current.TextFits == true
			and (current.BadgeVisible == true or current.CompactHidden == true)
		then current else nil
	end)
	weatherReady = weatherData ~= nil
		local lastAudioData = nil
		local audioData = waitUntil(10, function()
		local current = invokeAudioAutomation("Read", nil)
		lastAudioData = current
		local totalAssetCount, validAssetCount = Config.Audio.CountAssets()
		local loopPlayerCount = #Config.Audio.MusicOrder + #Config.Audio.AmbienceOrder
		local vehicleLoopTrackedCount = if typeof(current) == "table"
			then tonumber(current.VehicleLoopTrackedCount)
			else nil
		local vehicleLoopTankCount = if typeof(current) == "table"
			then tonumber(current.VehicleLoopTankCount)
			else nil
		local vehicleLoopJetCount = if typeof(current) == "table"
			then tonumber(current.VehicleLoopJetCount)
			else nil
		local vehicleLoopPlayerCount = if typeof(current) == "table"
			then tonumber(current.VehicleLoopPlayerCount)
			else nil
		local streamedVehicleGraphReady = vehicleLoopTrackedCount ~= nil
			and vehicleLoopTankCount ~= nil
			and vehicleLoopJetCount ~= nil
			and vehicleLoopPlayerCount ~= nil
			and vehicleLoopTrackedCount >= 2
			and vehicleLoopTrackedCount <= Config.Audio.VehicleLoopRuntime.MaxTrackedVehicles
			and vehicleLoopTankCount >= 1
			and vehicleLoopJetCount >= 1
			and vehicleLoopTankCount + vehicleLoopJetCount == vehicleLoopTrackedCount
			and vehicleLoopPlayerCount == vehicleLoopTrackedCount + vehicleLoopJetCount
		local audioPlayerCount = loopPlayerCount + vehicleLoopPlayerCount
		local expectedStatus = if validAssetCount == totalAssetCount then "CONFIGURED_IDS" else if validAssetCount > 0 then "PARTIAL_IDS" else "MISSING_ASSETS"
		return if typeof(current) == "table"
			and streamedVehicleGraphReady
			and current.ModernAudio == true
			and current.GraphReady == true
			and current.Status == expectedStatus
			and current.ConfiguredAssetCount == totalAssetCount
			and current.ValidAssetCount == validAssetCount
			and current.DeviceOutputCount == 1
			and current.ListenerCount == 1
			and current.WireCount == 1 + audioPlayerCount
			and current.AudioPlayerCount == audioPlayerCount
			and current.MusicPlayerCount == #Config.Audio.MusicOrder
			and current.AmbiencePlayerCount == #Config.Audio.AmbienceOrder
			and current.VehicleLoopTrackedCount == vehicleLoopTrackedCount
			and current.VehicleLoopPlayerCount == vehicleLoopPlayerCount
			and current.VehicleLoopEmitterCount == vehicleLoopTrackedCount
			and current.VehicleLoopTankCount == vehicleLoopTankCount
			and current.VehicleLoopJetCount == vehicleLoopJetCount
			and current.VehicleLoopOccupiedCount == 0
			and current.VehicleLoopAudibleLayerCount == 0
			and current.VehicleLoopAfterburnerCount == 0
			and current.VehicleLoopPeakVolume == 0
			and current.VehicleLoopSpecVersion == Config.Audio.Version
			and current.VehicleLoopMaximumTracked == Config.Audio.VehicleLoopRuntime.MaxTrackedVehicles
			and current.VehicleLoopRefreshSeconds == Config.Audio.VehicleLoopRuntime.RefreshSeconds
			and current.VehicleLoopFadeSeconds == Config.Audio.VehicleLoopRuntime.FadeSeconds
			and current.EmitterCount == vehicleLoopTrackedCount
			and current.LegacySoundCount == 0
			and current.GraphObjectCount
				== 3 + loopPlayerCount * 2 + vehicleLoopTrackedCount + vehicleLoopPlayerCount * 2
			and current.RootClass == "Folder"
			and current.DeviceOutputClass == "AudioDeviceOutput"
			and current.ListenerClass == "AudioListener"
			and current.ListenerWireClass == "Wire"
			and current.ListenerWireSourceMatches == true
			and current.ListenerWireTargetMatches == true
			and current.OutputPlayerMatches == true
			and current.ListenerInteractionGroupMatches == true
			and current.Muted == false
			and current.Mix == "CALM"
			and current.EffectiveMasterVolume == Config.Audio.MasterVolume
			and current.AmbientMusicVolume > 0
			and current.CombatMusicVolume == 0
			and current.VictoryMusicVolume == 0
			and current.WeatherAmbienceVolume > 0
		then current else nil
		end)
		audioReady = audioData ~= nil
		if not audioReady then
			warn("[TRI-FRONT][MULTI][AUDIO_BOOT_DIAG] " .. HttpService:JSONEncode(lastAudioData))
		end
	hapticFeedbackState = waitUntil(10, function()
		local current = invokeHapticFeedbackAutomation("Read", nil)
		return if typeof(current) == "table"
			and current.Ready == true
			and current.SpecVersion == Config.HapticFeedback.Version
			and current.FeedbackMode == Config.HapticFeedback.Mode
			and current.ApiClass == Config.HapticFeedback.ApiClass
			and current.ApiAvailable == true
			and current.MaxActiveEffects == Config.HapticFeedback.MaxActiveEffects
			and current.ActiveCount == 0
			and current.AttemptSerial == 0
			and current.PlaySerial == 0
			and current.SuppressedCount == 0
			and current.ErrorCount == 0
			and current.LastCode == "INITIAL"
		then current else nil
	end)
	hapticFeedbackReady = hapticFeedbackState ~= nil
	local spotData = waitUntil(10, function()
		local current = spotHudData()
		return if current
			and current.HudReady == true
			and current.ActiveCount == 0
			and current.MarkerCount == 0
			and current.LabelsFit == true
		then current else nil
	end)
	spotHudReady = spotData ~= nil
	local debriefData = waitUntil(10, function()
		local current = roundDebriefHudData()
		return if current
			and current.Ready == true
			and current.Version == Config.RoundDebrief.Version
			and current.GameStateVersion == Config.RoundDebrief.Version
			and current.Active == false
			and current.RoundNumber == 1
			and current.WinnerTeamId == 0
			and current.PlayerCount == 0
			and current.TopCount == 0
			and current.ResolutionCode == "ACTIVE"
			and current.GameStateRoundLimitVersion == Config.RoundLimit.Version
			and current.RoundMaximumSeconds == Config.Round.MaximumSeconds
			and typeof(current.RoundStartedAt) == "number"
			and typeof(current.RoundEndsAt) == "number"
			and current.RoundEndsAt > current.RoundStartedAt
			and current.RoundResolution == "ACTIVE"
			and current.RoundLabelLimitVersion == Config.RoundLimit.Version
			and current.RoundLabelPhase == "Active"
			and typeof(current.RoundLabelCountdownSeconds) == "number"
			and current.RoundLabelCountdownSeconds > 0
			and current.RoundLabelCountdownSeconds <= Config.Round.MaximumSeconds
			and current.RoundLabelTextFits == true
			and current.EntryCount == 0
			and current.OverlayVisible == false
			and current.HudVisible == false
			and current.HudVersion == Config.RoundDebrief.Version
		then current else nil
	end)
	roundDebriefReady = debriefData ~= nil
	persistenceReady = shopData ~= nil
		and player:GetAttribute("PersistenceReady") == true
		and player:GetAttribute("PersistenceStatus") == "READY"
		and player:GetAttribute("PersistenceMode") == "Memory"
		and player:GetAttribute("PersistenceCloudVerified") == false
		and player:GetAttribute("PersistenceCloudHealthCode") == "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
		and player:GetAttribute("PersistenceLoadSerial") == 1
		and player:GetAttribute("PersistenceLockStatus") == "HELD"
		and player:GetAttribute("PersistenceLockMode") == "Memory"
		and persistenceWarningReady
	vehicleAccessReady = shopData ~= nil
		and player:GetAttribute("Owns_VEHICLE_TANK_LICENSE") == false
		and player:GetAttribute("Owns_VEHICLE_JET_LICENSE") == false
		and player:GetAttribute("EquippedVehicleId") == ""
		and player:GetAttribute("VehicleDeploymentLimit_Tank") == Config.Shop.VehicleLicenseMaxDeploymentsPerRound
		and player:GetAttribute("VehicleDeploymentsUsed_Tank") == 0
		and player:GetAttribute("VehicleDeploymentsRemaining_Tank") == Config.Shop.VehicleLicenseMaxDeploymentsPerRound
		and player:GetAttribute("VehicleDeploymentLimit_Jet") == Config.Shop.VehicleLicenseMaxDeploymentsPerRound
		and player:GetAttribute("VehicleDeploymentsUsed_Jet") == 0
		and player:GetAttribute("VehicleDeploymentsRemaining_Jet") == Config.Shop.VehicleLicenseMaxDeploymentsPerRound
	tacticalReady = player:GetAttribute("TacticalReady") == true
		and player:GetAttribute("ActiveTacticalId") == ""
		and player:GetAttribute("TacticalCharges") == 0
		and player:GetAttribute("TacticalMaxCharges") == 0
end

local readyReport = {
	Kind = "Ready",
	Nonce = nonce,
	FactionId = factionId or 0,
	CharacterReady = character ~= nil,
	HudReady = hud ~= nil,
	TeamText = teamText,
	BaseCardCount = baseCardCount,
	ObjectiveHudReady = objectiveHudReady,
	LoadoutHudReady = loadoutHudReady,
	ViewmodelReady = viewmodelReady,
	ViewmodelProfileId = viewmodelState and viewmodelState.ProfileId or "",
	WorldWeaponControllerReady = worldWeaponControllerReady,
	PerformanceQualityReady = performanceQualityReady,
	PerformanceQualityProfile = performanceQualityProfile,
	VehicleVisualLodReady = qualityData ~= nil
		and qualityData.VehicleLodReady == true
		and qualityData.VehicleLodSpecVersion == Config.VehicleVisualLod.Version,
	VehicleVisualLodVersion = qualityData and qualityData.VehicleLodSpecVersion or 0,
	VehicleVisualLodProfile = qualityData and qualityData.VehicleLodQualityProfile or "",
	DamageFeedbackReady = damageFeedbackState ~= nil
		and damageFeedbackState.Ready == true
		and damageFeedbackState.SpecVersion == Config.InfantryDamageFeedback.Version
		and damageFeedbackState.Mode == Config.InfantryDamageFeedback.Mode
		and damageFeedbackState.DirectionReady == true
		and damageFeedbackState.DirectionSignalVersion
			== Config.InfantryDamageFeedback.DirectionSignalVersion
		and damageFeedbackState.DirectionSignalMode
			== Config.InfantryDamageFeedback.DirectionSignalMode
		and damageFeedbackState.Bound == true
		and damageFeedbackState.EdgeFrameCount == Config.InfantryDamageFeedback.EdgeFrameCount
		and damageFeedbackState.RenderedEdgeFrameCount
			== Config.InfantryDamageFeedback.EdgeFrameCount
		and damageFeedbackState.GradientCount == Config.InfantryDamageFeedback.EdgeFrameCount,
	DamageFeedbackVersion = damageFeedbackState and damageFeedbackState.SpecVersion or 0,
	DamageFeedbackMode = damageFeedbackState and damageFeedbackState.Mode or "",
	DamageFeedbackDirectionSignalVersion = damageFeedbackState
		and damageFeedbackState.DirectionSignalVersion
		or 0,
	DamageFeedbackDirectionSignalMode = damageFeedbackState
		and damageFeedbackState.DirectionSignalMode
		or "",
	VehicleAbilityReady = vehicleAbilityReady,
	VehicleDamageStateReady = vehicleDamageStateReady,
	EconomyHudReady = economyHudReady,
	RoundDebriefReady = roundDebriefReady,
	ShopHudReady = shopHudReady,
	TacticalReady = tacticalReady,
	VehicleAccessReady = vehicleAccessReady,
	PersistenceReady = persistenceReady,
	PersistenceWarningReady = persistenceWarningReady,
	WeatherReady = weatherReady,
	AudioReady = audioReady,
	HapticFeedbackReady = hapticFeedbackReady,
	HapticFeedbackVersion = hapticFeedbackState and hapticFeedbackState.SpecVersion or 0,
	HapticFeedbackMode = hapticFeedbackState and hapticFeedbackState.FeedbackMode or "",
	HapticFeedbackApiClass = hapticFeedbackState and hapticFeedbackState.ApiClass or "",
	HapticFeedbackApiAvailable = hapticFeedbackState and hapticFeedbackState.ApiAvailable or false,
	SpotHudReady = spotHudReady,
	MonetizationReady = monetizationReady,
	TacticalCompassReady = tacticalCompassReady,
	ShotRequestReady = player:GetAttribute("ShotRequestReady") == true,
	MovementIntegrityReady = player:GetAttribute("MovementIntegrityVersion") == Config.MovementIntegrity.Version
		and player:GetAttribute("MovementIntegrityMode") == Config.MovementIntegrity.Mode
		and player:GetAttribute("MovementIntegrityPenaltyMode") == Config.MovementIntegrity.PenaltyMode
		and player:GetAttribute("MovementIntegrityActionGuardReady") == true
		and typeof(player:GetAttribute("MovementIntegrityActionRejectSerial")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityActionHardRejectSerial")) == "number"
		and typeof(
			player:GetAttribute("MovementIntegrityHorizontalVelocitySuspiciousSamples")
		) == "number"
		and typeof(
			player:GetAttribute("MovementIntegrityHorizontalVelocityIncidentSerial")
		) == "number"
		and typeof(player:GetAttribute("MovementIntegrityObservedHorizontalVelocity")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityAllowedHorizontalVelocity")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityMixedIncidentSerial")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityMixedConsecutive")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityMixedChannelMask")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityMixedWindowStartedAt")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityMixedIncident")) == "boolean"
		and typeof(
			player:GetAttribute("MovementIntegrityIntermittentIncidentSerial")
		) == "number"
		and typeof(
			player:GetAttribute("MovementIntegrityIntermittentSuspiciousCount")
		) == "number"
		and typeof(
			player:GetAttribute("MovementIntegrityIntermittentGapObserved")
		) == "boolean"
		and typeof(
			player:GetAttribute("MovementIntegrityIntermittentWindowStartedAt")
		) == "number"
		and typeof(player:GetAttribute("MovementIntegrityIntermittentIncident")) == "boolean"
		and typeof(player:GetAttribute("MovementIntegrityTraversalMode")) == "string"
		and typeof(player:GetAttribute("MovementIntegrityTraversalCode")) == "string"
		and typeof(player:GetAttribute("MovementIntegrityTraversalEnvironmentCorroborated")) == "boolean"
		and typeof(player:GetAttribute("MovementIntegrityTraversalExempt")) == "boolean"
		and typeof(player:GetAttribute("MovementIntegrityTraversalUncorroboratedSamples")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityNetworkOwnershipMode")) == "string"
		and typeof(player:GetAttribute("MovementIntegrityNetworkOwnershipReason")) == "string"
		and typeof(player:GetAttribute("MovementIntegrityNetworkOwnershipSerial")) == "number"
		and typeof(player:GetAttribute("MovementIntegrityNetworkOwnershipFailures")) == "number",
	ShotRequestVersion = player:GetAttribute("ShotRequestVersion"),
	ShotRequestSequence = player:GetAttribute("ShotRequestSequence"),
	ShotRequestCode = player:GetAttribute("ShotRequestCode"),
	ShotRequestAcceptedCount = player:GetAttribute("ShotRequestAcceptedCount"),
	ShotRequestRejectedCount = player:GetAttribute("ShotRequestRejectedCount"),
	ShotRequestRevision = player:GetAttribute("ShotRequestRevision"),
	NetworkAcceptance = networkAcceptanceData(),
	CombatInputAcceptance = (inputHudData() or {}).CombatInputAcceptance,
	LagCompensationReady = player:GetAttribute("LagCompensationReady") == true,
	LagCompensationVersion = player:GetAttribute("LagCompensationVersion"),
	LagCompensationMode = player:GetAttribute("LagCompensationMode"),
	LagCompensationEvaluationCount = player:GetAttribute("LagCompensationEvaluationCount"),
	LagCompensationShadowCandidateCount = player:GetAttribute("LagCompensationShadowCandidateCount"),
	LagCompensationMatchCount = player:GetAttribute("LagCompensationMatchCount"),
	LagCompensationCode = player:GetAttribute("LagCompensationCode"),
	LagCompensationRevision = player:GetAttribute("LagCompensationRevision"),
	LagCompensationShotAgeMs = player:GetAttribute("LagCompensationShotAgeMs"),
	LagCompensationCandidateUserId = player:GetAttribute("LagCompensationCandidateUserId"),
	LagCompensationCandidatePart = player:GetAttribute("LagCompensationCandidatePart"),
	LagCompensationCurrentUserId = player:GetAttribute("LagCompensationCurrentUserId"),
	LagCompensationCandidateDistance = player:GetAttribute("LagCompensationCandidateDistance"),
	LagCompensationObstructionDistance = player:GetAttribute("LagCompensationObstructionDistance"),
	LagCompensationOriginOffset = player:GetAttribute("LagCompensationOriginOffset"),
	LagCompensationApplied = player:GetAttribute("LagCompensationApplied"),
	MonetizationRevision = player:GetAttribute("MonetizationRevision"),
	MonetizationOwnedPassCount = player:GetAttribute("MonetizationOwnedPassCount"),
	MonetizationCatalogStatus = gameState:GetAttribute("MonetizationCatalogStatus"),
	MonetizationMode = gameState:GetAttribute("MonetizationMode"),
	PersistenceStatus = player:GetAttribute("PersistenceStatus"),
	PersistenceMode = player:GetAttribute("PersistenceMode"),
	PersistenceLoadSerial = player:GetAttribute("PersistenceLoadSerial"),
	PersistenceSaveSerial = player:GetAttribute("PersistenceSaveSerial"),
	PersistenceLockStatus = player:GetAttribute("PersistenceLockStatus"),
	PersistenceLockMode = player:GetAttribute("PersistenceLockMode"),
	PersistenceLockRevision = player:GetAttribute("PersistenceLockRevision"),
	PersistenceLockRefreshSerial = player:GetAttribute("PersistenceLockRefreshSerial"),
	WeatherId = gameState:GetAttribute("WeatherId"),
	WeatherRevision = gameState:GetAttribute("WeatherRevision"),
	RoundScore = player:GetAttribute("RoundScore"),
	SessionScore = player:GetAttribute("SessionScore"),
	Credits = player:GetAttribute("Credits"),
	SalaryStatus = player:GetAttribute("SalaryStatus"),
	ActiveLoadoutId = player:GetAttribute("ActiveLoadoutId"),
	PendingLoadoutId = player:GetAttribute("PendingLoadoutId"),
}
local missingBootFlags = {}
for _, fieldName in {
	"CharacterReady",
	"HudReady",
	"ObjectiveHudReady",
	"LoadoutHudReady",
	"ViewmodelReady",
	"WorldWeaponControllerReady",
	"PerformanceQualityReady",
	"VehicleVisualLodReady",
	"DamageFeedbackReady",
	"VehicleAbilityReady",
	"VehicleDamageStateReady",
	"EconomyHudReady",
	"RoundDebriefReady",
	"ShopHudReady",
	"TacticalReady",
	"VehicleAccessReady",
	"PersistenceReady",
	"PersistenceWarningReady",
	"WeatherReady",
	"AudioReady",
	"HapticFeedbackReady",
	"SpotHudReady",
	"MonetizationReady",
	"TacticalCompassReady",
	"ShotRequestReady",
	"MovementIntegrityReady",
	"LagCompensationReady",
} do
	if readyReport[fieldName] ~= true then
		table.insert(missingBootFlags, fieldName .. "=" .. tostring(readyReport[fieldName]))
	end
end
print(
	"[TRI-FRONT][MULTI][BOOT_FLAGS] user="
		.. tostring(player.UserId)
		.. " missing="
		.. (if #missingBootFlags > 0 then table.concat(missingBootFlags, ",") else "NONE")
		.. " quality="
		.. tostring(readyReport.PerformanceQualityProfile)
		.. "/"
		.. tostring(readyReport.VehicleVisualLodProfile)
)
reportRemote:FireServer(readyReport)
print(string.format("[TRI-FRONT][MULTI][CLIENT_READY] user=%d faction=%s hud=%s", player.UserId, tostring(factionId), tostring(hud ~= nil)))
