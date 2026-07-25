--!strict

local WorldGeometrySpec = require(script.Parent:WaitForChild("WorldGeometrySpec"))
local CentralObjectiveSpec = require(script.Parent:WaitForChild("CentralObjectiveSpec"))
local InfantryLoadoutSpec = require(script.Parent:WaitForChild("InfantryLoadoutSpec"))
local InfantryDamageFalloffSpec = require(script.Parent:WaitForChild("InfantryDamageFalloffSpec"))
local CaptureMath = require(script.Parent:WaitForChild("CaptureMath"))
local EconomySpec = require(script.Parent:WaitForChild("EconomySpec"))
local EconomyProgressionSpec = require(script.Parent:WaitForChild("EconomyProgressionSpec"))
local SpotSpec = require(script.Parent:WaitForChild("SpotSpec"))
local ReviveSpec = require(script.Parent:WaitForChild("ReviveSpec"))
local SquadSpec = require(script.Parent:WaitForChild("SquadSpec"))
local DestructionSpec = require(script.Parent:WaitForChild("DestructionSpec"))
local AudioSpec = require(script.Parent:WaitForChild("AudioSpec"))
local MonetizationSpec = require(script.Parent:WaitForChild("MonetizationSpec"))
local ProductionConfig = require(script.Parent:WaitForChild("ProductionConfig"))
local PersistenceHealthSpec = require(script.Parent:WaitForChild("PersistenceHealthSpec"))
local CombatIntegritySpec = require(script.Parent:WaitForChild("CombatIntegritySpec"))
local InfantryShotRequestSpec = require(script.Parent:WaitForChild("InfantryShotRequestSpec"))
local LagCompensationSpec = require(script.Parent:WaitForChild("LagCompensationSpec"))
local NetworkAcceptanceSpec = require(script.Parent:WaitForChild("NetworkAcceptanceSpec"))
local RemoteGuardSpec = require(script.Parent:WaitForChild("RemoteGuardSpec"))
local FactionVisualSpec = require(script.Parent:WaitForChild("FactionVisualSpec"))
local SoldierVisualSpec = require(script.Parent:WaitForChild("SoldierVisualSpec"))
local FrontlineDirectiveSpec = require(script.Parent:WaitForChild("FrontlineDirectiveSpec"))
local InputActionSpec = require(script.Parent:WaitForChild("InputActionSpec"))
local CombatInputAcceptanceSpec = require(script.Parent:WaitForChild("CombatInputAcceptanceSpec"))
local HapticFeedbackSpec = require(script.Parent:WaitForChild("HapticFeedbackSpec"))
local InfantryAimSpec = require(script.Parent:WaitForChild("InfantryAimSpec"))
local InfantryCameraSpec = require(script.Parent:WaitForChild("InfantryCameraSpec"))
local InfantryDamageFeedbackSpec = require(script.Parent:WaitForChild("InfantryDamageFeedbackSpec"))
local InfantryMovementSpec = require(script.Parent:WaitForChild("InfantryMovementSpec"))
local MovementIntegritySpec = require(script.Parent:WaitForChild("MovementIntegritySpec"))
local PerformanceQualitySpec = require(script.Parent:WaitForChild("PerformanceQualitySpec"))
local VehicleVisualLodSpec = require(script.Parent:WaitForChild("VehicleVisualLodSpec"))
local TacticalCompassSpec = require(script.Parent:WaitForChild("TacticalCompassSpec"))
local VehicleAbilitySpec = require(script.Parent:WaitForChild("VehicleAbilitySpec"))
local VehicleCombatSpec = require(script.Parent:WaitForChild("VehicleCombatSpec"))
local VehicleDamageStateSpec = require(script.Parent:WaitForChild("VehicleDamageStateSpec"))
local RoundLimitSpec = require(script.Parent:WaitForChild("RoundLimitSpec"))
local RoundDebriefSpec = require(script.Parent:WaitForChild("RoundDebriefSpec"))
local KillFeedSpec = require(script.Parent:WaitForChild("KillFeedSpec"))
local RifleViewmodelSpec = require(script.Parent:WaitForChild("RifleViewmodelSpec"))
local WorldWeaponVisualSpec = require(script.Parent:WaitForChild("WorldWeaponVisualSpec"))
local ShopSpec = require(script.Parent:WaitForChild("ShopSpec"))
local ReleaseBalanceSpec = require(script.Parent:WaitForChild("ReleaseBalanceSpec"))
local SessionLease = require(script.Parent:WaitForChild("SessionLease"))
local WeatherSpec = require(script.Parent:WaitForChild("WeatherSpec"))
local ProductionEnvironmentSpec = require(script.Parent:WaitForChild("ProductionEnvironmentSpec"))

local shopCatalogValid, shopCatalogCode = ShopSpec.ValidateCatalog()
assert(shopCatalogValid, "Shop catalog rejected: " .. shopCatalogCode)
local economyProgressionValid, economyProgressionCode = EconomyProgressionSpec.Validate(EconomySpec, ShopSpec)
assert(economyProgressionValid, "Economy progression rejected: " .. economyProgressionCode)
local productionConfigValid, productionConfigCode = ProductionConfig.Validate()
assert(productionConfigValid, "Production config rejected: " .. productionConfigCode)
local monetizationApplied, monetizationApplyCode = ProductionConfig.ApplyMonetization(MonetizationSpec)
assert(monetizationApplied, "Production monetization config rejected: " .. monetizationApplyCode)
local monetizationCatalogValid, monetizationCatalogCode = MonetizationSpec.ValidateCatalog()
assert(monetizationCatalogValid, "Monetization catalog rejected: " .. monetizationCatalogCode)
local infantryDamageFalloffValid, infantryDamageFalloffCode = InfantryDamageFalloffSpec.ValidateCatalog(
	InfantryLoadoutSpec.Loadouts
)
assert(infantryDamageFalloffValid, "Infantry damage falloff rejected: " .. infantryDamageFalloffCode)
local vehicleConfigValid, vehicleConfigCode = ReleaseBalanceSpec.ValidateVehicleConfig(
	VehicleCombatSpec,
	VehicleDamageStateSpec,
	VehicleAbilitySpec
)
assert(vehicleConfigValid, "Vehicle combat config rejected: " .. vehicleConfigCode)

local Config = {}

local function rgb(values)
	return Color3.fromRGB(values[1], values[2], values[3])
end

Config.GameName = "TRI-FRONT"

Config.Teams = {
	{
		Id = 1,
		Key = "Vanguard",
		Name = "赤焰军团",
		BrickColor = "Bright red",
		Color = Color3.fromRGB(220, 55, 55),
		InitialBaseId = "ALPHA",
	},
	{
		Id = 2,
		Key = "Aegis",
		Name = "苍穹军团",
		BrickColor = "Bright blue",
		Color = Color3.fromRGB(50, 125, 235),
		InitialBaseId = "BRAVO",
	},
	{
		Id = 3,
		Key = "Nomad",
		Name = "荒原军团",
		BrickColor = "Lime green",
		Color = Color3.fromRGB(80, 190, 90),
		InitialBaseId = "CHARLIE",
	},
}

Config.Bases = {
	{
		Id = "ALPHA",
		DisplayName = "ALPHA 北境基地",
		InitialTeamId = 1,
		Position = Vector3.new(
			WorldGeometrySpec.BasePositions.ALPHA[1],
			WorldGeometrySpec.BasePositions.ALPHA[2],
			WorldGeometrySpec.BasePositions.ALPHA[3]
		),
	},
	{
		Id = "BRAVO",
		DisplayName = "BRAVO 西南基地",
		InitialTeamId = 2,
		Position = Vector3.new(
			WorldGeometrySpec.BasePositions.BRAVO[1],
			WorldGeometrySpec.BasePositions.BRAVO[2],
			WorldGeometrySpec.BasePositions.BRAVO[3]
		),
	},
	{
		Id = "CHARLIE",
		DisplayName = "CHARLIE 东南基地",
		InitialTeamId = 3,
		Position = Vector3.new(
			WorldGeometrySpec.BasePositions.CHARLIE[1],
			WorldGeometrySpec.BasePositions.CHARLIE[2],
			WorldGeometrySpec.BasePositions.CHARLIE[3]
		),
	},
}

Config.Map = {
	HalfSize = WorldGeometrySpec.Map.HalfSize,
	GroundY = 0,
	GroundThickness = WorldGeometrySpec.Ground.Thickness,
	CaptureRadius = 48,
	BaseRadius = 105,
	WorldBoundary = WorldGeometrySpec.Map.WorldBoundary,
	JetMinAltitude = 18,
	JetMaxAltitude = 430,
}

Config.Player = {
	WalkSpeed = 18,
	JumpPower = 50,
	SpawnProtectionSeconds = 4,
}

Config.Capture = {
	TickSeconds = 0.25,
	CaptureSeconds = 16,
	RecoverySeconds = 8,
	EmptyDecaySeconds = 28,
	AdvantageMultipliers = CaptureMath.AdvantageMultipliers,
}

Config.Economy = EconomySpec
Config.EconomyProgression = EconomyProgressionSpec
Config.Spotting = SpotSpec
Config.Revive = ReviveSpec
Config.Squad = SquadSpec
Config.Destruction = DestructionSpec
Config.Audio = AudioSpec
Config.Monetization = MonetizationSpec
Config.Production = ProductionConfig
Config.PersistenceHealth = PersistenceHealthSpec
Config.CombatIntegrity = CombatIntegritySpec
Config.InfantryShotRequest = InfantryShotRequestSpec
Config.LagCompensation = LagCompensationSpec
Config.NetworkAcceptance = NetworkAcceptanceSpec
Config.RemoteGuard = RemoteGuardSpec
Config.FactionVisual = FactionVisualSpec
Config.SoldierVisual = SoldierVisualSpec
Config.FrontlineDirective = FrontlineDirectiveSpec
Config.InputActions = InputActionSpec
Config.CombatInputAcceptance = CombatInputAcceptanceSpec
Config.HapticFeedback = HapticFeedbackSpec
Config.InfantryAim = InfantryAimSpec
Config.InfantryCamera = InfantryCameraSpec
Config.InfantryDamageFeedback = InfantryDamageFeedbackSpec
Config.InfantryMovement = InfantryMovementSpec
Config.InfantryDamageFalloff = InfantryDamageFalloffSpec
Config.MovementIntegrity = MovementIntegritySpec
Config.PerformanceQuality = PerformanceQualitySpec
Config.VehicleVisualLod = VehicleVisualLodSpec
Config.TacticalCompass = TacticalCompassSpec
Config.Shop = ShopSpec
Config.ReleaseBalance = ReleaseBalanceSpec
local expectedUniverseId, allowedPlaceIds = ProductionConfig.ResolveEnvironment()
Config.ProductionEnvironment = {
	Version = ProductionEnvironmentSpec.Version,
	ExpectedUniverseId = expectedUniverseId,
	AllowedPlaceIds = allowedPlaceIds,
	Validate = ProductionEnvironmentSpec.Validate,
	Resolve = ProductionEnvironmentSpec.Resolve,
}
Config.Persistence = {
	DataStoreName = ProductionConfig.DataStoreName,
	KeyPrefix = "player:",
	CloudHealthKeyPrefix = PersistenceHealthSpec.DefaultProbeKeyPrefix,
	MaxAttempts = 3,
	RetryBaseSeconds = 0.5,
	AutosaveSeconds = 60,
	ShutdownTimeoutSeconds = 20,
	SessionLockMapName = ProductionConfig.SessionLockMapName,
	SessionLeaseSeconds = SessionLease.DefaultLeaseSeconds,
	SessionRefreshSeconds = SessionLease.DefaultRefreshSeconds,
	LockMaxAttempts = 3,
	LockRetryBaseSeconds = 0.5,
}
local persistenceHealthConfigValid, persistenceHealthConfigCode =
	PersistenceHealthSpec.ValidateProbeKeyPrefix(Config.Persistence.CloudHealthKeyPrefix)
assert(persistenceHealthConfigValid, "Persistence health config rejected: " .. persistenceHealthConfigCode)

Config.Weather = {
	Version = WeatherSpec.Version,
	DefaultId = WeatherSpec.DefaultId,
	TransitionSeconds = WeatherSpec.TransitionSeconds,
	StudioTransitionSeconds = WeatherSpec.StudioTransitionSeconds,
	Order = WeatherSpec.Order,
	Profiles = {},
	ProfileById = {},
	NextId = WeatherSpec.NextId,
}
for _, weatherId in WeatherSpec.Order do
	local source = WeatherSpec.Profiles[weatherId]
	local profile = {
		Id = source.Id,
		DisplayName = source.DisplayName,
		Announcement = source.Announcement,
		DurationSeconds = source.DurationSeconds,
		Lighting = {
			Brightness = source.Lighting.Brightness,
			ClockTime = source.Lighting.ClockTime,
			ExposureCompensation = source.Lighting.ExposureCompensation,
			Ambient = rgb(source.Lighting.Ambient),
			OutdoorAmbient = rgb(source.Lighting.OutdoorAmbient),
		},
		Atmosphere = {
			Density = source.Atmosphere.Density,
			Offset = source.Atmosphere.Offset,
			Haze = source.Atmosphere.Haze,
			Glare = source.Atmosphere.Glare,
			Color = rgb(source.Atmosphere.Color),
			Decay = rgb(source.Atmosphere.Decay),
		},
		Clouds = {
			Cover = source.Clouds.Cover,
			Density = source.Clouds.Density,
			Color = rgb(source.Clouds.Color),
		},
		ColorCorrection = {
			Brightness = source.ColorCorrection.Brightness,
			Contrast = source.ColorCorrection.Contrast,
			Saturation = source.ColorCorrection.Saturation,
			TintColor = rgb(source.ColorCorrection.TintColor),
		},
		Bloom = {
			Intensity = source.Bloom.Intensity,
			Size = source.Bloom.Size,
			Threshold = source.Bloom.Threshold,
		},
		SunRays = {
			Intensity = source.SunRays.Intensity,
			Spread = source.SunRays.Spread,
		},
		Dust = {
			Rate = source.Dust.Rate,
			Color = rgb(source.Dust.Color),
		},
	}
	table.insert(Config.Weather.Profiles, profile)
	Config.Weather.ProfileById[weatherId] = profile
end

Config.CentralObjective = {
	Id = CentralObjectiveSpec.Id,
	DisplayName = CentralObjectiveSpec.DisplayName,
	ObjectiveType = CentralObjectiveSpec.ObjectiveType,
	Position = Vector3.new(
		CentralObjectiveSpec.Position[1],
		CentralObjectiveSpec.Position[2],
		CentralObjectiveSpec.Position[3]
	),
	InitialOwnerTeamId = CentralObjectiveSpec.InitialOwnerTeamId,
	CaptureRadius = CentralObjectiveSpec.CaptureRadius,
	VerticalTolerance = CentralObjectiveSpec.VerticalTolerance,
	SupplyRadius = CentralObjectiveSpec.SupplyRadius,
	CaptureSeconds = CentralObjectiveSpec.CaptureSeconds,
	NeutralizeSeconds = CentralObjectiveSpec.NeutralizeSeconds,
	RecoverySeconds = CentralObjectiveSpec.RecoverySeconds,
	EmptyGraceSeconds = CentralObjectiveSpec.EmptyGraceSeconds,
	EmptyDecaySeconds = CentralObjectiveSpec.EmptyDecaySeconds,
	StabilizeSeconds = CentralObjectiveSpec.StabilizeSeconds,
	AdvantageMultipliers = CentralObjectiveSpec.AdvantageMultipliers,
	SupplyTickSeconds = CentralObjectiveSpec.SupplyTickSeconds,
	HealthPerTick = CentralObjectiveSpec.HealthPerTick,
	HealthDamageDelaySeconds = CentralObjectiveSpec.HealthDamageDelaySeconds,
	AmmoPulseSeconds = CentralObjectiveSpec.AmmoPulseSeconds,
	VehicleRepairFractionPerTick = CentralObjectiveSpec.VehicleRepairFractionPerTick,
	VehicleRepairCapFraction = CentralObjectiveSpec.VehicleRepairCapFraction,
	VehicleDamageDelaySeconds = CentralObjectiveSpec.VehicleDamageDelaySeconds,
	VehicleFireDelaySeconds = CentralObjectiveSpec.VehicleFireDelaySeconds,
}

Config.DefaultLoadoutId = InfantryLoadoutSpec.DefaultId
Config.Loadouts = {}
Config.LoadoutById = {}
Config.LoadoutByHotkey = {}
for _, source in InfantryLoadoutSpec.Loadouts do
	local weapon = {}
	for key, value in source.Weapon do
		weapon[key] = value
	end
	local loadout = {
		Id = source.Id,
		Hotkey = source.Hotkey,
		DisplayName = source.DisplayName,
		ShortName = source.ShortName,
		WeaponName = source.WeaponName,
		ViewmodelProfile = source.ViewmodelProfile,
		Description = source.Description,
		Free = source.Free,
		UnlockItemId = source.UnlockItemId,
		Player = {
			MaxHealth = source.Player.MaxHealth,
			WalkSpeed = source.Player.WalkSpeed,
			JumpPower = source.Player.JumpPower,
		},
		Weapon = weapon,
	}
	table.insert(Config.Loadouts, loadout)
	Config.LoadoutById[loadout.Id] = loadout
	Config.LoadoutByHotkey[loadout.Hotkey] = loadout
end

Config.WeaponViewmodel = {
		BaseX = 0.64,
		BaseY = -0.72,
		BaseZ = -1.85,
		BobX = 0.025,
		BobY = 0.018,
		BobRoll = math.rad(0.7),
		BobFrequency = 9,
		BreathY = 0.006,
		BreathPitch = math.rad(0.18),
		BreathFrequency = 1.7,
		SwayPosition = 0.025,
		SwayAngle = math.rad(1.2),
		SwayResponse = 18,
		RecoilKick = 0.085,
		RecoilPitch = math.rad(2.4),
		RecoilYaw = math.rad(0.35),
		RecoilRoll = math.rad(0.5),
		RecoilMax = 1.3,
		RecoilReturnSpeed = 16,
		ReloadX = 0.06,
		ReloadY = 0.09,
		ReloadZ = 0.08,
		ReloadYaw = math.rad(-8),
		ReloadRoll = math.rad(-12),
		ReloadSeconds = 2.1,
		MuzzleFlashSeconds = 0.045,
}
Config.WorldWeaponVisual = WorldWeaponVisualSpec.Build(RifleViewmodelSpec)

Config.Vehicles = VehicleCombatSpec
Config.VehicleAbilities = VehicleAbilitySpec
Config.VehicleDamageStates = VehicleDamageStateSpec
Config.RoundLimit = RoundLimitSpec
Config.RoundDebrief = RoundDebriefSpec
Config.KillFeed = KillFeedSpec

Config.Round = {
	MaximumSeconds = RoundLimitSpec.MaximumSeconds,
	VictoryDisplaySeconds = 10,
	ResetDelaySeconds = 3,
}

Config.RemoteNames = {
	"FireWeapon",
	"ReloadWeapon",
	"MovementStateRequest",
	"SelectLoadout",
	"VehicleAim",
	"VehicleFire",
	"VehicleAbility",
	"ExitVehicle",
	"ShotFX",
	"HitConfirm",
	"DamageFeedback",
	"Announcement",
	"ThrowTactical",
	"SpotRequest",
	"SpotUpdate",
	"ReviveRequest",
	"SquadDeployRequest",
	"AudioEvent",
	"KillFeed",
}

Config.RemoteFunctionNames = {
	"ShopRequest",
}

local teamById = {}
for _, teamData in Config.Teams do
	teamById[teamData.Id] = teamData
end
Config.TeamById = teamById

local baseById = {}
for _, baseData in Config.Bases do
	baseById[baseData.Id] = baseData
end
Config.BaseById = baseById

return Config
