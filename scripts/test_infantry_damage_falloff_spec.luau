local InfantryDamageFalloffSpec = require("../src/shared/InfantryDamageFalloffSpec")
local InfantryLoadoutSpec = require("../src/shared/InfantryLoadoutSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function clone(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, nested in value do
		copy[key] = clone(nested)
	end
	return copy
end

local valid, code = InfantryDamageFalloffSpec.ValidateCatalog(InfantryLoadoutSpec.Loadouts)
check(InfantryDamageFalloffSpec.Version == 1, "falloff version mismatch")
check(InfantryDamageFalloffSpec.Curve == "LINEAR", "falloff curve mismatch")
check(InfantryDamageFalloffSpec.MaximumDistance == 15000, "falloff distance ceiling mismatch")
check(valid and code == "OK", "production falloff catalog rejected")
check(#InfantryDamageFalloffSpec.ProfileOrder == 3, "falloff profile count mismatch")

local expected = {
	ASSAULT = { 120, 600, 0.65, 360, 0.825 },
	SUPPORT = { 100, 500, 0.70, 300, 0.85 },
	MARKSMAN = { 250, 1000, 0.75, 625, 0.875 },
}
for _, profileId in InfantryDamageFalloffSpec.ProfileOrder do
	local profile = InfantryDamageFalloffSpec.ResolveProfile(profileId)
	local values = expected[profileId]
	check(profile ~= nil, "falloff profile missing")
	check(profile.StartDistance == values[1], "falloff start mismatch")
	check(profile.EndDistance == values[2], "falloff end mismatch")
	check(profile.MinimumMultiplier == values[3], "falloff minimum mismatch")
	check(InfantryDamageFalloffSpec.ResolveMultiplier(profileId, 0) == 1, "zero-distance damage changed")
	check(InfantryDamageFalloffSpec.ResolveMultiplier(profileId, values[1]) == 1, "start boundary mismatch")
	check(math.abs(InfantryDamageFalloffSpec.ResolveMultiplier(profileId, values[4]) - values[5]) < 0.000001, "linear midpoint mismatch")
	check(InfantryDamageFalloffSpec.ResolveMultiplier(profileId, values[2]) == values[3], "end boundary mismatch")
	check(InfantryDamageFalloffSpec.ResolveMultiplier(profileId, values[2] + 500) == values[3], "minimum clamp mismatch")

	local previous = 1
	for distance = 0, profile.EndDistance + 100, 10 do
		local multiplier = InfantryDamageFalloffSpec.ResolveMultiplier(profileId, distance)
		check(multiplier <= previous + 0.000001, "falloff was not monotonic")
		check(multiplier >= profile.MinimumMultiplier and multiplier <= 1, "falloff escaped profile bounds")
		previous = multiplier
	end
end

local assaultBody, assaultMultiplier = InfantryDamageFalloffSpec.ResolveDamage("ASSAULT", 28, 1.75, false, 600)
local assaultHead = InfantryDamageFalloffSpec.ResolveDamage("ASSAULT", 28, 1.75, true, 600)
check(math.abs(assaultBody - 18.2) < 0.000001 and assaultMultiplier == 0.65, "assault minimum body damage mismatch")
check(math.abs(assaultHead - 31.85) < 0.000001, "assault minimum head damage mismatch")
local supportWeapon = InfantryLoadoutSpec.Loadouts[2].Weapon
check(
	supportWeapon.Damage == 22
		and supportWeapon.HeadshotMultiplier == 1.5
		and supportWeapon.FireInterval == 0.09
		and supportWeapon.VehicleDamageMultiplier == 0.24,
	"support production damage contract mismatch"
)
local supportBody = InfantryDamageFalloffSpec.ResolveDamage(
	"SUPPORT",
	supportWeapon.Damage,
	supportWeapon.HeadshotMultiplier,
	false,
	500
)
local supportHead = InfantryDamageFalloffSpec.ResolveDamage(
	"SUPPORT",
	supportWeapon.Damage,
	supportWeapon.HeadshotMultiplier,
	true,
	500
)
check(math.abs(supportBody - 15.4) < 0.000001, "support minimum body damage mismatch")
check(math.abs(supportHead - 23.1) < 0.000001, "support minimum head damage mismatch")
local marksmanWeapon = InfantryLoadoutSpec.Loadouts[3].Weapon
check(
	marksmanWeapon.Damage == 47
		and marksmanWeapon.HeadshotMultiplier == 1.6
		and marksmanWeapon.FireInterval == 0.6,
	"marksman production damage contract mismatch"
)
local marksmanBody = InfantryDamageFalloffSpec.ResolveDamage(
	"MARKSMAN",
	marksmanWeapon.Damage,
	marksmanWeapon.HeadshotMultiplier,
	false,
	1000
)
local marksmanHead = InfantryDamageFalloffSpec.ResolveDamage(
	"MARKSMAN",
	marksmanWeapon.Damage,
	marksmanWeapon.HeadshotMultiplier,
	true,
	1000
)
check(math.abs(marksmanBody - 35.25) < 0.000001, "marksman minimum body damage mismatch")
check(math.abs(marksmanHead - 56.4) < 0.000001, "marksman minimum head damage mismatch")

check(InfantryDamageFalloffSpec.ResolveProfile("UNKNOWN") == nil, "unknown profile resolved")
check(InfantryDamageFalloffSpec.ResolveMultiplier("ASSAULT", -1) == nil, "negative distance accepted")
check(InfantryDamageFalloffSpec.ResolveMultiplier("ASSAULT", 0 / 0) == nil, "NaN distance accepted")
check(InfantryDamageFalloffSpec.ResolveMultiplier("ASSAULT", math.huge) == nil, "infinite distance accepted")
check(InfantryDamageFalloffSpec.ResolveMultiplier("ASSAULT", 15001) == nil, "oversized distance accepted")
check(InfantryDamageFalloffSpec.ResolveDamage("ASSAULT", 0, 1.75, false, 10) == nil, "zero damage accepted")
check(InfantryDamageFalloffSpec.ResolveDamage("ASSAULT", 28, 0, false, 10) == nil, "zero headshot multiplier accepted")
check(InfantryDamageFalloffSpec.ResolveDamage("ASSAULT", 28, 1.75, "false", 10) == nil, "non-boolean hit kind accepted")

local shortRangeLoadouts = clone(InfantryLoadoutSpec.Loadouts)
shortRangeLoadouts[1].Weapon.Range = 599
check(not InfantryDamageFalloffSpec.ValidateCatalog(shortRangeLoadouts), "profile beyond weapon range accepted")
local duplicateLoadouts = clone(InfantryLoadoutSpec.Loadouts)
duplicateLoadouts[2].Id = "ASSAULT"
check(not InfantryDamageFalloffSpec.ValidateCatalog(duplicateLoadouts), "duplicate loadout accepted")
local missingLoadouts = clone(InfantryLoadoutSpec.Loadouts)
table.remove(missingLoadouts, 3)
check(not InfantryDamageFalloffSpec.ValidateCatalog(missingLoadouts), "missing loadout accepted")

local invalidProfiles = clone(InfantryDamageFalloffSpec.Profiles)
invalidProfiles.ASSAULT.MinimumMultiplier = 1
check(not InfantryDamageFalloffSpec.ValidateCatalog(InfantryLoadoutSpec.Loadouts, invalidProfiles), "unity minimum accepted")
invalidProfiles = clone(InfantryDamageFalloffSpec.Profiles)
invalidProfiles.SUPPORT.StartDistance = invalidProfiles.SUPPORT.EndDistance
check(not InfantryDamageFalloffSpec.ValidateCatalog(InfantryLoadoutSpec.Loadouts, invalidProfiles), "reversed interval accepted")
invalidProfiles = clone(InfantryDamageFalloffSpec.Profiles)
invalidProfiles.MARKSMAN.Unknown = true
check(not InfantryDamageFalloffSpec.ValidateCatalog(InfantryLoadoutSpec.Loadouts, invalidProfiles), "unknown profile field accepted")
invalidProfiles = clone(InfantryDamageFalloffSpec.Profiles)
invalidProfiles.EXTRA = clone(invalidProfiles.ASSAULT)
invalidProfiles.EXTRA.Id = "EXTRA"
check(not InfantryDamageFalloffSpec.ValidateCatalog(InfantryLoadoutSpec.Loadouts, invalidProfiles), "extra profile accepted")

local invalidOrder = clone(InfantryDamageFalloffSpec.ProfileOrder)
invalidOrder[3] = "ASSAULT"
check(not InfantryDamageFalloffSpec.ValidateCatalog(InfantryLoadoutSpec.Loadouts, nil, invalidOrder), "duplicate profile order accepted")

print(string.format(
	"INFANTRY_DAMAGE_FALLOFF_SPEC_OK cases=%d version=%d profiles=%d assault=120-600/65%% support=100-500/70%% marksman=250-1000/75%%",
	cases,
	InfantryDamageFalloffSpec.Version,
	#InfantryDamageFalloffSpec.ProfileOrder
))
