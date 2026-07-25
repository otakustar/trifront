--!strict

export type Profile = {
	Id: string,
	StartDistance: number,
	EndDistance: number,
	MinimumMultiplier: number,
}

local InfantryDamageFalloffSpec = {
	Version = 1,
	Curve = "LINEAR",
	MaximumDistance = 15000,
	ProfileOrder = {
		"ASSAULT",
		"SUPPORT",
		"MARKSMAN",
	},
	Profiles = {
		ASSAULT = {
			Id = "ASSAULT",
			StartDistance = 120,
			EndDistance = 600,
			MinimumMultiplier = 0.65,
		},
		SUPPORT = {
			Id = "SUPPORT",
			StartDistance = 100,
			EndDistance = 500,
			MinimumMultiplier = 0.70,
		},
		MARKSMAN = {
			Id = "MARKSMAN",
			StartDistance = 250,
			EndDistance = 1000,
			MinimumMultiplier = 0.75,
		},
	},
}

local PROFILE_FIELDS = {
	Id = true,
	StartDistance = true,
	EndDistance = true,
	MinimumMultiplier = true,
}

local function finiteNumber(value: unknown): number?
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	return value
end

local function positiveInteger(value: unknown): number?
	local resolved = finiteNumber(value)
	if resolved == nil or resolved <= 0 or resolved ~= math.floor(resolved) then
		return nil
	end
	return resolved
end

local function denseArrayCount(values: unknown): number?
	if typeof(values) ~= "table" then
		return nil
	end
	local count = #values
	for key, _ in values do
		if typeof(key) ~= "number"
			or key ~= math.floor(key)
			or key < 1
			or key > count
		then
			return nil
		end
	end
	return count
end

function InfantryDamageFalloffSpec.ResolveProfile(profileId: unknown): Profile?
	if typeof(profileId) ~= "string" then
		return nil
	end
	return InfantryDamageFalloffSpec.Profiles[profileId]
end

function InfantryDamageFalloffSpec.ValidateCatalog(
	loadouts: unknown,
	profilesOverride: unknown?,
	orderOverride: unknown?
): (boolean, string)
	local profiles = if profilesOverride == nil then InfantryDamageFalloffSpec.Profiles else profilesOverride
	local order = if orderOverride == nil then InfantryDamageFalloffSpec.ProfileOrder else orderOverride
	local loadoutCount = denseArrayCount(loadouts)
	local orderCount = denseArrayCount(order)
	if loadoutCount == nil
		or orderCount == nil
		or loadoutCount ~= #InfantryDamageFalloffSpec.ProfileOrder
		or orderCount ~= #InfantryDamageFalloffSpec.ProfileOrder
		or typeof(profiles) ~= "table"
	then
		return false, "FALLOFF_CATALOG_SHAPE_INVALID"
	end

	local loadoutById = {}
	for _, loadout in loadouts :: { any } do
		if typeof(loadout) ~= "table"
			or typeof(loadout.Id) ~= "string"
			or loadout.Id == ""
			or loadoutById[loadout.Id] ~= nil
			or typeof(loadout.Weapon) ~= "table"
			or positiveInteger(loadout.Weapon.Range) == nil
		then
			return false, "FALLOFF_LOADOUT_INVALID"
		end
		loadoutById[loadout.Id] = loadout
	end

	local seenIds = {}
	for _, profileId in order :: { any } do
		if typeof(profileId) ~= "string" or profileId == "" or seenIds[profileId] then
			return false, "FALLOFF_ORDER_INVALID"
		end
		seenIds[profileId] = true
		local profile = (profiles :: any)[profileId]
		local loadout = loadoutById[profileId]
		if typeof(profile) ~= "table" or not loadout then
			return false, "FALLOFF_PROFILE_MISSING"
		end
		for field, _ in profile do
			if PROFILE_FIELDS[field] ~= true then
				return false, "FALLOFF_PROFILE_FIELD_INVALID"
			end
		end
		local startDistance = positiveInteger(profile.StartDistance)
		local endDistance = positiveInteger(profile.EndDistance)
		local minimumMultiplier = finiteNumber(profile.MinimumMultiplier)
		if profile.Id ~= profileId
			or startDistance == nil
			or endDistance == nil
			or endDistance <= startDistance
			or endDistance > loadout.Weapon.Range
			or minimumMultiplier == nil
			or minimumMultiplier < 0.5
			or minimumMultiplier >= 1
		then
			return false, "FALLOFF_PROFILE_INVALID"
		end
	end

	local profileCount = 0
	for profileId, _ in profiles :: any do
		if typeof(profileId) ~= "string" or not seenIds[profileId] then
			return false, "FALLOFF_PROFILE_SET_INVALID"
		end
		profileCount += 1
	end
	if profileCount ~= orderCount then
		return false, "FALLOFF_PROFILE_SET_INVALID"
	end
	for loadoutId, _ in loadoutById do
		if not seenIds[loadoutId] then
			return false, "FALLOFF_LOADOUT_PROFILE_MISSING"
		end
	end

	return true, "OK"
end

function InfantryDamageFalloffSpec.ResolveMultiplier(profileId: unknown, distance: unknown): number?
	local profile = InfantryDamageFalloffSpec.ResolveProfile(profileId)
	local safeDistance = finiteNumber(distance)
	if not profile
		or safeDistance == nil
		or safeDistance < 0
		or safeDistance > InfantryDamageFalloffSpec.MaximumDistance
	then
		return nil
	end
	if safeDistance <= profile.StartDistance then
		return 1
	end
	if safeDistance >= profile.EndDistance then
		return profile.MinimumMultiplier
	end
	local alpha = (safeDistance - profile.StartDistance) / (profile.EndDistance - profile.StartDistance)
	return 1 + (profile.MinimumMultiplier - 1) * alpha
end

function InfantryDamageFalloffSpec.ResolveDamage(
	profileId: unknown,
	baseDamage: unknown,
	headshotMultiplier: unknown,
	isHeadshot: unknown,
	distance: unknown
): (number?, number?)
	local safeBaseDamage = finiteNumber(baseDamage)
	local safeHeadshotMultiplier = finiteNumber(headshotMultiplier)
	local multiplier = InfantryDamageFalloffSpec.ResolveMultiplier(profileId, distance)
	if safeBaseDamage == nil
		or safeBaseDamage <= 0
		or safeBaseDamage > 1000
		or safeHeadshotMultiplier == nil
		or safeHeadshotMultiplier < 1
		or safeHeadshotMultiplier > 4
		or typeof(isHeadshot) ~= "boolean"
		or multiplier == nil
	then
		return nil, nil
	end
	local damage = safeBaseDamage * multiplier * (if isHeadshot then safeHeadshotMultiplier else 1)
	if finiteNumber(damage) == nil or damage <= 0 then
		return nil, nil
	end
	return damage, multiplier
end

return InfantryDamageFalloffSpec
