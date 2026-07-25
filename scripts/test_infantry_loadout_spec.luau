local InfantryLoadoutSpec = require("../src/shared/InfantryLoadoutSpec")
local RifleViewmodelSpec = require("../src/shared/RifleViewmodelSpec")
local ShopSpec = require("../src/shared/ShopSpec")

assert(type(InfantryLoadoutSpec.DefaultId) == "string" and InfantryLoadoutSpec.DefaultId ~= "", "default loadout id missing")
assert(#InfantryLoadoutSpec.Loadouts == 3, "exactly three infantry loadouts are required")

local ids = {}
local hotkeys = {}
local defaultFound = false
local magazineSizes = {}
local damages = {}
local fireIntervals = {}
local viewmodelProfiles = {}
local minimumHealth = math.huge
local freeCount = 0
local unlockCount = 0
local unlockIds = {}
for _, loadout in InfantryLoadoutSpec.Loadouts do
	minimumHealth = math.min(minimumHealth, loadout.Player.MaxHealth)
end
for _, loadout in InfantryLoadoutSpec.Loadouts do
	assert(type(loadout.Id) == "string" and loadout.Id ~= "", "loadout id missing")
	assert(not ids[loadout.Id], "duplicate loadout id: " .. loadout.Id)
	ids[loadout.Id] = true
	assert(type(loadout.Hotkey) == "number" and loadout.Hotkey >= 1 and loadout.Hotkey <= 3, "invalid hotkey")
	assert(not hotkeys[loadout.Hotkey], "duplicate loadout hotkey")
	hotkeys[loadout.Hotkey] = true
	assert(type(loadout.DisplayName) == "string" and loadout.DisplayName ~= "", "display name missing")
	assert(type(loadout.ShortName) == "string" and loadout.ShortName ~= "", "short name missing")
	assert(type(loadout.WeaponName) == "string" and loadout.WeaponName ~= "", "weapon name missing")
	assert(type(loadout.ViewmodelProfile) == "string" and loadout.ViewmodelProfile ~= "", "viewmodel profile missing")
	local viewmodel = RifleViewmodelSpec.ResolveProfile(loadout.ViewmodelProfile)
	assert(viewmodel ~= nil, "unknown viewmodel profile: " .. loadout.ViewmodelProfile)
	assert(viewmodel.WeaponName == loadout.WeaponName, "viewmodel weapon name mismatch")
	assert(not viewmodelProfiles[loadout.ViewmodelProfile], "duplicate loadout viewmodel profile")
	viewmodelProfiles[loadout.ViewmodelProfile] = true
	assert(type(loadout.Description) == "string" and loadout.Description ~= "", "description missing")
	if loadout.Free == true then
		freeCount += 1
		assert(loadout.UnlockItemId == nil, "free loadout has an unlock item")
	else
		unlockCount += 1
		assert(type(loadout.UnlockItemId) == "string" and loadout.UnlockItemId ~= "", "locked loadout missing unlock item")
		assert(not unlockIds[loadout.UnlockItemId], "duplicate loadout unlock item")
		unlockIds[loadout.UnlockItemId] = true
		local unlock = ShopSpec.ResolveLoadoutUnlock(loadout.Id)
		assert(unlock ~= nil and unlock.Id == loadout.UnlockItemId, "loadout/shop unlock mapping mismatch")
		assert(unlock.Equipable == false and unlock.DefaultOwned == false, "weapon unlock must be purchased ownership")
	end
	local player = loadout.Player
	assert(player.MaxHealth >= 90 and player.MaxHealth <= 110, "health outside infantry bounds")
	assert(player.WalkSpeed >= 15 and player.WalkSpeed <= 20, "walk speed outside infantry bounds")
	assert(player.JumpPower >= 45 and player.JumpPower <= 55, "jump power outside infantry bounds")
	local weapon = loadout.Weapon
	assert(weapon.MagazineSize >= 10 and weapon.MagazineSize <= 80, "magazine outside bounds")
	assert(weapon.StartingReserveAmmo >= weapon.MagazineSize, "starting reserve below one magazine")
	assert(weapon.MaxReserveAmmo >= weapon.StartingReserveAmmo, "reserve cap below starting reserve")
	assert(weapon.ReserveAmmoPerSupplyPulse > 0 and weapon.ReserveAmmoPerSupplyPulse <= weapon.MagazineSize, "supply pulse outside bounds")
	assert(weapon.Damage > 0 and weapon.Damage < 100, "damage outside bounds")
	assert(weapon.HeadshotMultiplier >= 1 and weapon.HeadshotMultiplier <= 2, "headshot multiplier outside bounds")
	assert(weapon.Damage * weapon.HeadshotMultiplier < minimumHealth, "infantry primary must not one-shot the lowest-health loadout")
	assert(weapon.FireInterval >= 0.07 and weapon.FireInterval <= 0.8, "fire interval outside bounds")
	assert(weapon.ReloadSeconds >= 1.5 and weapon.ReloadSeconds <= 4, "reload outside bounds")
	assert(weapon.Range >= 600 and weapon.Range <= 1400, "range outside bounds")
	assert(weapon.VehicleDamageMultiplier > 0 and weapon.VehicleDamageMultiplier <= 0.5, "vehicle damage multiplier outside bounds")
	assert(weapon.FireMode == "Auto" or weapon.FireMode == "Semi", "invalid fire mode")
	magazineSizes[weapon.MagazineSize] = true
	damages[weapon.Damage] = true
	fireIntervals[weapon.FireInterval] = true
	defaultFound = defaultFound or loadout.Id == InfantryLoadoutSpec.DefaultId
end

local function keyCount(values)
	local count = 0
	for _ in values do
		count += 1
	end
	return count
end

assert(defaultFound, "default loadout does not exist")
assert(InfantryLoadoutSpec.Loadouts[1].Id == InfantryLoadoutSpec.DefaultId and InfantryLoadoutSpec.Loadouts[1].Free == true, "default loadout must remain free")
assert(freeCount == 1 and unlockCount == 2, "loadout progression must keep one free and two credit unlocks")
assert(keyCount(magazineSizes) == 3, "loadouts need distinct magazine identities")
assert(keyCount(damages) == 3, "loadouts need distinct damage identities")
assert(keyCount(fireIntervals) == 3, "loadouts need distinct fire-rate identities")
assert(keyCount(viewmodelProfiles) == 3, "loadouts need distinct viewmodel identities")
assert(
	InfantryLoadoutSpec.Loadouts[1].Weapon.VehicleDamageMultiplier == 0.25
		and InfantryLoadoutSpec.Loadouts[2].Weapon.VehicleDamageMultiplier == 0.24
		and InfantryLoadoutSpec.Loadouts[3].Weapon.VehicleDamageMultiplier == 0.28,
	"infantry vehicle-damage candidate mismatch"
)
local supportWeapon = InfantryLoadoutSpec.Loadouts[2].Weapon
assert(
	supportWeapon.Damage == 22
		and supportWeapon.HeadshotMultiplier == 1.5
		and supportWeapon.FireInterval == 0.09
		and supportWeapon.VehicleDamageMultiplier == 0.24,
	"MG armor-balance candidate mismatch"
)
local marksmanWeapon = InfantryLoadoutSpec.Loadouts[3].Weapon
assert(
	marksmanWeapon.Damage == 47
		and marksmanWeapon.HeadshotMultiplier == 1.6
		and marksmanWeapon.FireInterval == 0.6
		and marksmanWeapon.MagazineSize == 10
		and marksmanWeapon.ReloadSeconds == 2.8,
	"DMR skill-reward candidate mismatch"
)

print(string.format(
	"INFANTRY_LOADOUT_SPEC_OK loadouts=%d default=%s free=%d unlocks=%d magazines=3 damages=3 fire_rates=3 viewmodels=3 vehicle=25/24/28%% mg=22/1.5/0.09s dmr=47/1.6/0.60s",
	#InfantryLoadoutSpec.Loadouts,
	InfantryLoadoutSpec.DefaultId,
	freeCount,
	unlockCount
))
