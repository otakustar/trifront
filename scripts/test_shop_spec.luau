local ShopSpec = require("../src/shared/ShopSpec")
local ShopLedger = require("../src/shared/ShopLedger")

assert(ShopSpec.Version == 6, "shop version mismatch")
assert(ShopSpec.VehicleLicenseMaxDeploymentsPerRound == 2, "vehicle deployment cap mismatch")
assert(
	#ShopSpec.SlotOrder == 3
		and ShopSpec.SlotOrder[1] == "Armor"
		and ShopSpec.SlotOrder[2] == "Tactical"
		and ShopSpec.SlotOrder[3] == "Vehicle",
	"shop slot contract mismatch"
)
assert(#ShopSpec.ItemOrder == 9, "shop must contain weapon, armor, tactical, and vehicle choices")
local catalogValid, catalogCode = ShopSpec.ValidateCatalog()
assert(catalogValid and catalogCode == "OK", "shop catalog validator rejected production catalog")
assert(not ShopSpec.ValidateCatalog(false), "false shop catalog fell back to production catalog")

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

local function catalogSnapshot()
	return {
		ItemOrder = clone(ShopSpec.ItemOrder),
		Items = clone(ShopSpec.Items),
		DefaultEquipped = clone(ShopSpec.DefaultEquipped),
		VehicleAccessByType = clone(ShopSpec.VehicleAccessByType),
		LoadoutUnlockById = clone(ShopSpec.LoadoutUnlockById),
		VehicleLicenseMaxDeploymentsPerRound = ShopSpec.VehicleLicenseMaxDeploymentsPerRound,
	}
end

local hiddenItem = catalogSnapshot()
hiddenItem.Items.HIDDEN = clone(hiddenItem.Items.ARMOR_STANDARD)
hiddenItem.Items.HIDDEN.Id = "HIDDEN"
assert(select(2, ShopSpec.ValidateCatalog(hiddenItem)) == "ITEM_NOT_ORDERED", "hidden purchasable item accepted")
local infiniteCost = catalogSnapshot()
infiniteCost.Items.ARMOR_REINFORCED.Cost = math.huge
assert(select(2, ShopSpec.ValidateCatalog(infiniteCost)) == "ITEM_COST_INVALID", "infinite price accepted")
local duplicateOrder = catalogSnapshot()
duplicateOrder.ItemOrder[2] = duplicateOrder.ItemOrder[1]
assert(select(2, ShopSpec.ValidateCatalog(duplicateOrder)) == "ITEM_ORDER_DUPLICATE", "duplicate order accepted")
local badMapping = catalogSnapshot()
badMapping.LoadoutUnlockById.SUPPORT = "WEAPON_DMR52"
assert(select(2, ShopSpec.ValidateCatalog(badMapping)) == "LOADOUT_MAPPING_MISSING", "bad loadout mapping accepted")
local hiddenEffect = catalogSnapshot()
hiddenEffect.Items.ARMOR_REINFORCED.Effects.DamageMultiplier = 2
assert(select(2, ShopSpec.ValidateCatalog(hiddenEffect)) == "ITEM_EFFECT_INVALID", "unknown gameplay effect accepted")
local noDefaultArmor = catalogSnapshot()
noDefaultArmor.DefaultEquipped = {}
assert(select(2, ShopSpec.ValidateCatalog(noDefaultArmor)) == "DEFAULT_EQUIPPED_INVALID", "missing default armor accepted")
for _, invalidCap in { false, 0, 1.5, math.huge, 0 / 0 } do
	local invalidDeploymentCap = catalogSnapshot()
	invalidDeploymentCap.VehicleLicenseMaxDeploymentsPerRound = invalidCap
	assert(
		select(2, ShopSpec.ValidateCatalog(invalidDeploymentCap)) == "VEHICLE_DEPLOYMENT_CAP_INVALID",
		"invalid vehicle deployment cap accepted"
	)
end

local seen = {}
for _, itemId in ShopSpec.ItemOrder do
	local item = ShopSpec.Items[itemId]
	assert(item ~= nil and item.Id == itemId, "shop item missing: " .. tostring(itemId))
	assert(not seen[itemId], "duplicate shop item: " .. itemId)
	seen[itemId] = true
	assert(
		(item.Category == "Armor" and item.Slot == "Armor")
			or (item.Category == "Weapon" and item.Slot == "Weapon")
			or (item.Category == "Tactical" and item.Slot == "Tactical")
			or (item.Category == "Vehicle" and item.Slot == "Vehicle"),
		"item has invalid slot: " .. itemId
	)
	assert(type(item.Cost) == "number" and item.Cost >= 0 and item.Cost == math.floor(item.Cost), "invalid item cost")
	assert(type(item.DisplayName) == "string" and item.DisplayName ~= "", "item display name missing")
	assert(type(item.Description) == "string" and item.Description ~= "", "item description missing")
	assert(item.OwnershipScope == "PERMANENT" or item.OwnershipScope == "ROUND", "item ownership scope missing")
	if item.Slot == "Armor" then
		assert(item.OwnershipScope == "PERMANENT", "armor must persist")
		assert(item.Effects.MaxHealthBonus >= 0, "armor health bonus cannot be negative")
		assert(item.Effects.WalkSpeedMultiplier > 0 and item.Effects.WalkSpeedMultiplier <= 1, "invalid armor speed multiplier")
	elseif item.Slot == "Weapon" then
		assert(item.OwnershipScope == "PERMANENT", "weapon unlock must persist")
		assert(item.Equipable == false, "weapon access items must be unlocks, not equipment")
		assert(item.LoadoutId == "SUPPORT" or item.LoadoutId == "MARKSMAN", "weapon loadout id missing")
	elseif item.Slot == "Tactical" then
		assert(item.OwnershipScope == "PERMANENT", "tactical unlock must persist")
		assert(item.Effects.MaxCharges >= 1 and item.Effects.MaxCharges <= 3, "invalid tactical charges")
		assert(item.Effects.FuseSeconds > 0 and item.Effects.ThrowSpeed > 0 and item.Effects.CooldownSeconds > 0, "invalid tactical timing")
	else
		assert(item.OwnershipScope == "ROUND", "vehicle requisition must reset each round")
		assert(item.Equipable == false, "vehicle access items must be unlocks, not equipment")
		assert(item.VehicleType == "Tank" or item.VehicleType == "Jet", "vehicle access type missing")
	end
end

local standard = ShopSpec.Items.ARMOR_STANDARD
local reinforced = ShopSpec.Items.ARMOR_REINFORCED
assert(standard.DefaultOwned and standard.Cost == 0, "standard armor must be free and owned")
assert(not reinforced.DefaultOwned and reinforced.Cost == 25, "reinforced armor price contract mismatch")
assert(reinforced.Effects.MaxHealthBonus == 25, "reinforced armor health effect mismatch")
assert(reinforced.Effects.WalkSpeedMultiplier == 0.92, "reinforced armor mobility tradeoff mismatch")
local frag = ShopSpec.Items.TACTICAL_FRAG
local smoke = ShopSpec.Items.TACTICAL_SMOKE
local fieldSupply = ShopSpec.Items.TACTICAL_FIELD_SUPPLY
assert(frag.Cost == 20 and frag.Effects.MaxCharges == 1 and frag.Effects.MaxDamage == 95, "frag contract mismatch")
assert(smoke.Cost == 15 and smoke.Effects.MaxCharges == 2 and smoke.Effects.DurationSeconds == 14, "smoke contract mismatch")
assert(
	fieldSupply.Cost == 30
		and fieldSupply.Effects.MaxCharges == 1
		and fieldSupply.Effects.SupplyRadius == 20
		and fieldSupply.Effects.HealthPerPulse == 8
		and fieldSupply.Effects.AmmoPerPulse == 14,
	"field supply contract mismatch"
)
assert(
	ShopSpec.ResolveTactical(frag.Id) == frag
		and ShopSpec.ResolveTactical(smoke.Id) == smoke
		and ShopSpec.ResolveTactical(fieldSupply.Id) == fieldSupply,
	"tactical resolver mismatch"
)
assert(ShopSpec.ResolveTactical(standard.Id) == nil, "armor resolved as tactical")
local supportUnlock = ShopSpec.Items.WEAPON_MG60
local marksmanUnlock = ShopSpec.Items.WEAPON_DMR52
assert(supportUnlock.Cost == 35 and not supportUnlock.DefaultOwned and not supportUnlock.Equipable, "support unlock contract mismatch")
assert(marksmanUnlock.Cost == 45 and not marksmanUnlock.DefaultOwned and not marksmanUnlock.Equipable, "marksman unlock contract mismatch")
assert(ShopSpec.ResolveLoadoutUnlock("SUPPORT") == supportUnlock, "support loadout unlock resolver mismatch")
assert(ShopSpec.ResolveLoadoutUnlock("MARKSMAN") == marksmanUnlock, "marksman loadout unlock resolver mismatch")
assert(ShopSpec.ResolveLoadoutUnlock("ASSAULT") == nil, "free assault resolved as a paid unlock")
local tankLicense = ShopSpec.Items.VEHICLE_TANK_LICENSE
local jetLicense = ShopSpec.Items.VEHICLE_JET_LICENSE
assert(tankLicense.Cost == 40 and tankLicense.OwnershipScope == "ROUND" and not tankLicense.DefaultOwned and not tankLicense.Equipable, "tank license contract mismatch")
assert(jetLicense.Cost == 60 and jetLicense.OwnershipScope == "ROUND" and not jetLicense.DefaultOwned and not jetLicense.Equipable, "jet license contract mismatch")
assert(ShopSpec.ResolveVehicleAccess("Tank") == tankLicense, "tank access resolver mismatch")
assert(ShopSpec.ResolveVehicleAccess("Jet") == jetLicense, "jet access resolver mismatch")
assert(ShopSpec.ResolveVehicleAccess("Boat") == nil, "unknown vehicle access resolved")

local ledger = ShopLedger.new(ShopSpec)
local initial = ledger:Snapshot()
assert(#initial.OwnedItemIds == 1 and initial.OwnedItemIds[1] == standard.Id, "initial ownership mismatch")
assert(initial.Equipped.Armor == standard.Id and initial.Revision == 0, "initial equip mismatch")
local equipped, code = ledger:Equip(reinforced.Id)
assert(not equipped and code == "NOT_OWNED", "unowned armor equipped")
assert(ledger:Own(reinforced.Id), "reinforced armor ownership failed")
assert(not ledger:Own(reinforced.Id), "duplicate ownership changed the ledger")
equipped, code = ledger:Equip(reinforced.Id)
assert(equipped and code == "EQUIPPED", "owned armor equip failed")
local final = ledger:Snapshot()
assert(#final.OwnedItemIds == 2 and final.Equipped.Armor == reinforced.Id, "final shop snapshot mismatch")
assert(final.Revision == 2, "shop revision must advance once per ownership/equip mutation")
final.Equipped.Armor = standard.Id
assert(ledger:Snapshot().Equipped.Armor == reinforced.Id, "shop snapshot leaked mutable state")
assert(ledger:Own(supportUnlock.Id), "support weapon ownership failed")
equipped, code = ledger:Equip(supportUnlock.Id)
assert(not equipped and code == "NOT_EQUIPPABLE", "weapon unlock was equipped as gear")

local profile = ShopSpec.ResolvePlayerProfile({ MaxHealth = 100, WalkSpeed = 18, JumpPower = 50 }, reinforced.Id)
assert(profile.MaxHealth == 125, "reinforced health was not applied")
assert(math.abs(profile.WalkSpeed - 16.56) <= 0.001, "reinforced speed tradeoff mismatch")
assert(profile.JumpPower == 50 and profile.ArmorId == reinforced.Id, "resolved armor profile mismatch")

assert(ledger:Own(tankLicense.Id), "tank license ownership failed")
equipped, code = ledger:Equip(tankLicense.Id)
assert(not equipped and code == "NOT_EQUIPPABLE", "vehicle license was equipped")
assert(ledger:Snapshot().Equipped.Vehicle == nil, "vehicle unlock polluted equipped slots")
local persistenceSnapshot = ledger:PersistenceSnapshot()
assert(not table.find(persistenceSnapshot.OwnedItemIds, tankLicense.Id), "round vehicle license entered persistence snapshot")
assert(table.find(persistenceSnapshot.OwnedItemIds, reinforced.Id), "permanent armor missing from persistence snapshot")
local revisionBeforeRoundReset = ledger:Snapshot().Revision
assert(ledger:ResetRoundOwnership() == 1, "round reset did not remove exactly one vehicle license")
assert(not ledger:IsOwned(tankLicense.Id), "round reset retained vehicle license")
assert(ledger:Snapshot().Revision == revisionBeforeRoundReset + 1, "round reset did not advance revision exactly once")
assert(ledger:ResetRoundOwnership() == 0, "idempotent round reset reported a removal")
assert(ledger:Snapshot().Revision == revisionBeforeRoundReset + 1, "idempotent round reset changed revision")

ledger:Hydrate({
	OwnedItemIds = { reinforced.Id, frag.Id, tankLicense.Id, "UNKNOWN" },
	Equipped = { Armor = reinforced.Id, Tactical = frag.Id, Vehicle = tankLicense.Id },
	Revision = 999,
})
local hydrated = ledger:Snapshot()
assert(hydrated.Revision == 0, "hydration preserved runtime mutation revision")
assert(hydrated.Equipped.Armor == reinforced.Id and hydrated.Equipped.Tactical == frag.Id, "hydrated equipment mismatch")
assert(hydrated.Equipped.Vehicle == nil and not ledger:IsOwned(tankLicense.Id), "saved round vehicle license survived hydration")
assert(#hydrated.OwnedItemIds == 3, "hydration did not retain only permanent valid ownership")

print(string.format(
	"SHOP_SPEC_OK items=%d armor=%d support=%d marksman=%d frag=%d smoke=%d supply=%d tank=%d jet=%d ledger=pass",
	#ShopSpec.ItemOrder,
	reinforced.Cost,
	supportUnlock.Cost,
	marksmanUnlock.Cost,
	frag.Cost,
	smoke.Cost,
	fieldSupply.Cost,
	tankLicense.Cost,
	jetLicense.Cost
))
