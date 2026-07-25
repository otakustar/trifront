--!strict

export type Profile = {
	Id: string,
	SecondaryDistance: number,
	DetailDistance: number,
	RefreshSeconds: number,
}

export type VisibilityResult = {
	Valid: boolean,
	Code: string,
	Visible: boolean,
	Tier: string,
	Threshold: number,
	RefreshSeconds: number,
}

local tierOrder = { "CORE", "SECONDARY", "DETAIL" }
local profileOrder = { "LOW", "BALANCED", "HIGH" }
local profiles: { [string]: Profile } = {
	LOW = {
		Id = "LOW",
		SecondaryDistance = 200,
		DetailDistance = 90,
		RefreshSeconds = 0.5,
	},
	BALANCED = {
		Id = "BALANCED",
		SecondaryDistance = 320,
		DetailDistance = 180,
		RefreshSeconds = 0.35,
	},
	HIGH = {
		Id = "HIGH",
		SecondaryDistance = 100000,
		DetailDistance = 100000,
		RefreshSeconds = 0.25,
	},
}

local roleTierByVehicleType = {
	Tank = {
		Wheel = "SECONDARY",
		Light = "SECONDARY",
		EngineDetail = "DETAIL",
		LightDetail = "DETAIL",
		Detail = "DETAIL",
		TurretDetail = "DETAIL",
		ArmorDetail = "DETAIL",
		Stowage = "DETAIL",
		RemoteWeapon = "DETAIL",
		Optic = "DETAIL",
		Antenna = "DETAIL",
		GunDetail = "DETAIL",
		CoaxialWeapon = "DETAIL",
	},
	Jet = {
		CanopyFrame = "SECONDARY",
		ControlSurface = "SECONDARY",
		Hardpoint = "SECONDARY",
		LandingGear = "SECONDARY",
		GearDoor = "SECONDARY",
		WingDetail = "DETAIL",
		IntakeDetail = "DETAIL",
		WingFence = "DETAIL",
		TailActuator = "DETAIL",
		EngineHeatShield = "DETAIL",
		EngineDetail = "DETAIL",
		ExternalStore = "DETAIL",
		SurfaceDetail = "DETAIL",
		CockpitDetail = "DETAIL",
		LightDetail = "DETAIL",
		Detail = "DETAIL",
	},
}

local tierSet = {}
for _, tier in tierOrder do
	tierSet[tier] = true
end

local VehicleVisualLodSpec = {
	Version = 2,
	Mode = "LOCAL_PRESENTATION_ONLY",
	TierOrder = tierOrder,
	ProfileOrder = profileOrder,
	Profiles = profiles,
	RoleTierByVehicleType = roleTierByVehicleType,
	ExpectedTierCounts = {
		Tank = { CORE = 90, SECONDARY = 18, DETAIL = 40, Total = 148 },
		Jet = { CORE = 73, SECONDARY = 22, DETAIL = 65, Total = 160 },
	},
	HysteresisStuds = 20,
	MaximumTrackedParts = 864,
	VersionAttribute = "VehicleVisualLodVersion",
	TierAttribute = "VehicleVisualLodTier",
	RoleAttribute = "VehicleVisualRole",
	VehicleTypeAttribute = "VehicleType",
	VehicleIdAttribute = "VehicleId",
	DriverUserIdAttribute = "DriverUserId",
}

function VehicleVisualLodSpec.IsFiniteNumber(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function VehicleVisualLodSpec.ResolveProfile(profileId: unknown): Profile?
	return if type(profileId) == "string" then profiles[profileId] else nil
end

function VehicleVisualLodSpec.IsTier(tier: unknown): boolean
	return type(tier) == "string" and tierSet[tier] == true
end

function VehicleVisualLodSpec.IsVehicleType(vehicleType: unknown): boolean
	return type(vehicleType) == "string" and roleTierByVehicleType[vehicleType] ~= nil
end

function VehicleVisualLodSpec.ResolveTier(
	vehicleType: unknown,
	role: unknown,
	canCollide: unknown,
	canQuery: unknown,
	factionTint: unknown
): string
	if type(vehicleType) ~= "string"
		or type(role) ~= "string"
		or type(canCollide) ~= "boolean"
		or type(canQuery) ~= "boolean"
		or type(factionTint) ~= "boolean"
	then
		return "CORE"
	end
	if canCollide or canQuery or factionTint then
		return "CORE"
	end
	local roleTiers = roleTierByVehicleType[vehicleType]
	return if roleTiers then roleTiers[role] or "CORE" else "CORE"
end

local function invalidVisibility(): VisibilityResult
	return {
		Valid = false,
		Code = "INVALID",
		Visible = true,
		Tier = "CORE",
		Threshold = 0,
		RefreshSeconds = profiles.HIGH.RefreshSeconds,
	}
end

function VehicleVisualLodSpec.ResolveVisibility(
	profileId: unknown,
	tier: unknown,
	distanceStuds: unknown,
	localOccupied: unknown,
	previousVisible: unknown
): VisibilityResult
	local profile = VehicleVisualLodSpec.ResolveProfile(profileId)
	if not profile
		or not VehicleVisualLodSpec.IsTier(tier)
		or not VehicleVisualLodSpec.IsFiniteNumber(distanceStuds)
		or (distanceStuds :: number) < 0
		or type(localOccupied) ~= "boolean"
		or (previousVisible ~= nil and type(previousVisible) ~= "boolean")
	then
		return invalidVisibility()
	end
	local resolvedTier = tier :: string
	if localOccupied then
		return {
			Valid = true,
			Code = "LOCAL_OCCUPANT",
			Visible = true,
			Tier = resolvedTier,
			Threshold = 100000,
			RefreshSeconds = profile.RefreshSeconds,
		}
	end
	if resolvedTier == "CORE" then
		return {
			Valid = true,
			Code = "CORE",
			Visible = true,
			Tier = resolvedTier,
			Threshold = 100000,
			RefreshSeconds = profile.RefreshSeconds,
		}
	end

	local threshold = if resolvedTier == "SECONDARY"
		then profile.SecondaryDistance
		else profile.DetailDistance
	local boundary = threshold
	if previousVisible == true then
		boundary += VehicleVisualLodSpec.HysteresisStuds
	elseif previousVisible == false then
		boundary = math.max(0, boundary - VehicleVisualLodSpec.HysteresisStuds)
	end
	local visible = (distanceStuds :: number) <= boundary
	return {
		Valid = true,
		Code = if visible then "VISIBLE" else "CULLED",
		Visible = visible,
		Tier = resolvedTier,
		Threshold = threshold,
		RefreshSeconds = profile.RefreshSeconds,
	}
end

return VehicleVisualLodSpec
