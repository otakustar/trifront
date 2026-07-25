local EconomySpec = require("../src/shared/EconomySpec")
local EconomyProgressionSpec = require("../src/shared/EconomyProgressionSpec")
local InfantryDamageFalloffSpec = require("../src/shared/InfantryDamageFalloffSpec")
local InfantryLoadoutSpec = require("../src/shared/InfantryLoadoutSpec")
local MonetizationSpec = require("../src/shared/MonetizationSpec")
local MovementIntegritySpec = require("../src/shared/MovementIntegritySpec")
local PersistenceHealthSpec = require("../src/shared/PersistenceHealthSpec")
local ReleaseBalanceSpec = require("../src/shared/ReleaseBalanceSpec")
local ShopSpec = require("../src/shared/ShopSpec")
local VehicleAbilitySpec = require("../src/shared/VehicleAbilitySpec")
local VehicleCombatSpec = require("../src/shared/VehicleCombatSpec")
local VehicleDamageStateSpec = require("../src/shared/VehicleDamageStateSpec")
local WorldGeometrySpec = require("../src/shared/WorldGeometrySpec")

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

local function hasCode(codes, expected)
	for _, code in codes do
		if code == expected then
			return true
		end
	end
	return false
end

local function minimumBaseDistance()
	local positions = WorldGeometrySpec.BasePositions
	local order = { "ALPHA", "BRAVO", "CHARLIE" }
	local minimum = math.huge
	for firstIndex = 1, #order - 1 do
		for secondIndex = firstIndex + 1, #order do
			local first = positions[order[firstIndex]]
			local second = positions[order[secondIndex]]
			local x = first[1] - second[1]
			local y = first[2] - second[2]
			local z = first[3] - second[3]
			minimum = math.min(minimum, math.sqrt(x * x + y * y + z * z))
		end
	end
	return minimum
end

local function resolveInfantryVehicleTime(loadout, maxHealth)
	local weapon = loadout.Weapon
	local perShotDamage = weapon.Damage * weapon.VehicleDamageMultiplier
	local shots = math.ceil(maxHealth / perShotDamage)
	return ReleaseBalanceSpec.ResolveSustainedTime(
		shots,
		weapon.FireInterval,
		weapon.MagazineSize,
		weapon.ReloadSeconds
	), shots, perShotDamage
end

local input = {
	Loadouts = InfantryLoadoutSpec.Loadouts,
	Shop = ShopSpec,
	Vehicles = VehicleCombatSpec,
	VehicleAbilities = VehicleAbilitySpec,
	VehicleDamageStates = VehicleDamageStateSpec,
	Economy = EconomySpec,
	EconomyProgression = EconomyProgressionSpec,
	Monetization = MonetizationSpec,
	PersistenceHealth = PersistenceHealthSpec,
	MovementIntegrity = MovementIntegritySpec,
	MinimumBaseDistance = minimumBaseDistance(),
	InfantryDamageFalloff = InfantryDamageFalloffSpec,
	VehicleLicenseMaxDeploymentsPerRound = ShopSpec.VehicleLicenseMaxDeploymentsPerRound,
	RoundMaximumSeconds = 1200,
}

assert(ReleaseBalanceSpec.Version == 1, "release balance version mismatch")
assert(ReleaseBalanceSpec.Mode == "SOURCE_CONTRACT_ONLY", "release contract mode mismatch")
assert(ReleaseBalanceSpec.RequiredLiveMatches == 20, "live-match evidence floor mismatch")
assert(ReleaseBalanceSpec.Thresholds.MinimumVehicleRespawnSeconds == 25, "vehicle respawn review boundary mismatch")
assert(
	ShopSpec.Items.ARMOR_REINFORCED.Effects.WalkSpeedMultiplier
		== ReleaseBalanceSpec.Thresholds.LargeArmorMaximumWalkSpeedMultiplier,
	"reinforced armor mobility boundary mismatch"
)
assert(VehicleCombatSpec.Version == 1
	and VehicleCombatSpec.RespawnSeconds == ReleaseBalanceSpec.Thresholds.MinimumVehicleRespawnSeconds
	and VehicleCombatSpec.Tank.MaxHealth == 650
	and VehicleCombatSpec.Jet.MaxHealth == 420, "shared production vehicle source mismatch")
local duel = ReleaseBalanceSpec.ResolveDuel(28, 0.11, 100)
assert(duel and duel.Shots == 4 and math.abs(duel.TTKSeconds - 0.33) < 0.0001, "duel timing mismatch")
assert(ReleaseBalanceSpec.ResolveDuel(0, 0.11, 100) == nil, "zero damage accepted")
assert(ReleaseBalanceSpec.ResolveDuel(28, 0, 100) == nil, "zero fire interval accepted")
assert(ReleaseBalanceSpec.ResolveDuel(28, 0 / 0, 100) == nil, "NaN interval accepted")
assert(ReleaseBalanceSpec.ResolveDuel(28, 0.11, math.huge) == nil, "infinite health accepted")
assert(ReleaseBalanceSpec.ResolveDuel(1, 1.7e308, 100) == nil, "overflowing duel TTK accepted")
assert(ReleaseBalanceSpec.ResolveDuel(1.7e308, 0.1, 5e-324) == nil, "underflowing duel shot count accepted")
local assaultTankTime = ReleaseBalanceSpec.ResolveSustainedTime(52, 0.11, 30, 2.1)
assert(assaultTankTime and math.abs(assaultTankTime - 7.71) < 0.0001, "reload-aware sustained timing mismatch")
assert(ReleaseBalanceSpec.ResolveSustainedTime(0, 0.11, 30, 2.1) == nil, "zero-shot timing accepted")
assert(MonetizationSpec.Version == 8, "release monetization version mismatch")
assert(MonetizationSpec.ReceiptIngressPolicyVersion == 2, "release receipt ingress policy version mismatch")
assert(MonetizationSpec.CatalogAuditPolicyVersion == 1, "release catalog audit policy version mismatch")
assert(select(1, MonetizationSpec.ResolveReceiptIngress(false, true, "DataStore", true, true)) == true,
	"durable live receipt ingress rejected")
assert(
	select(2, MonetizationSpec.ResolveReceiptIngress(false, true, "DataStore", true, false))
		== "RECEIPT_CLOUD_UNVERIFIED",
	"unverified cloud receipt ingress accepted"
)
assert(PersistenceHealthSpec.Resolve(
	false,
	true,
	true,
	"DataStore",
	"MemoryStore",
	true,
	true,
	true
).Ready, "verified production persistence health rejected")
assert(
	select(1, MonetizationSpec.ResolveMarketplaceCatalogAudit(true, false, true, true, 2, 2, 0)) == true,
	"verified live marketplace catalog rejected"
)

local vehicleConfigValid, vehicleConfigCode = ReleaseBalanceSpec.ValidateVehicleConfig(
	VehicleCombatSpec,
	VehicleDamageStateSpec,
	VehicleAbilitySpec
)
assert(vehicleConfigValid and vehicleConfigCode == "OK", "production vehicle startup contract rejected")
local invalidVehicleVersion = clone(VehicleCombatSpec)
invalidVehicleVersion.Version = 2
local invalidVehicleVersionValid = ReleaseBalanceSpec.ValidateVehicleConfig(
	invalidVehicleVersion,
	VehicleDamageStateSpec,
	VehicleAbilitySpec
)
assert(not invalidVehicleVersionValid, "unknown vehicle combat version passed startup validation")
assert(
	ReleaseBalanceSpec.VehicleRuntimeBounds.MaximumSpeed
			* ReleaseBalanceSpec.VehicleRuntimeBounds.MaximumSimulationStepSeconds
		<= ReleaseBalanceSpec.VehicleRuntimeBounds.MaximumBlockcastDistance,
	"configured speed ceiling exceeds the blockcast-safe step distance"
)

local result = ReleaseBalanceSpec.Evaluate(input)
assert(result.Mode == "SOURCE_CONTRACT_ONLY", "evaluation mode mismatch")
assert(result.HardLimitsPassed, "current source crossed a hard combat limit")
assert(not result.ProductionReady, "source-only evidence was promoted to production ready")
assert(result.Code == "SOURCE_PASS_REVIEW_REQUIRED", "release evaluation code mismatch")
assert(#result.ViolationCodes == 0, "current source has unexpected hard violations")
assert(result.DefenderCount == 6, "real base/reinforced defender matrix incomplete")
assert(result.InfantryMatchupCount == 18, "three-by-six infantry matrix incomplete")
assert(result.VehicleMatchupCount == 4, "vehicle duel matrix incomplete")
assert(result.MinimumBaseHealth == 95 and result.MinimumReinforcedHealth == 120, "real health extrema mismatch")
assert(result.MinimumBaseDistance and result.MinimumBaseDistance > 1073 and result.MinimumBaseDistance < 1075, "base distance mismatch")
assert(
	result.EconomyProgressionRowCount == 8
		and result.EconomyFirstUpgradeActiveSeconds == 360
		and result.EconomyMaximumPaidActiveSeconds == 1440
		and result.EconomyMaximumEliminations == 6
		and result.EconomyReserveRoundCredits == 6,
	"economy progression matrix missing from release evaluation"
)
assert(
	VehicleCombatSpec.Tank.Damage == 115
		and result.MinimumReinforcedHealth - VehicleCombatSpec.Tank.Damage == 5,
	"tank reinforced-survival candidate changed"
)
local reinforcedAssaultProfile = ShopSpec.ResolvePlayerProfile(
	InfantryLoadoutSpec.Loadouts[1].Player,
	"ARMOR_REINFORCED"
)
assert(
	InfantryLoadoutSpec.DefaultId == "ASSAULT"
		and InfantryLoadoutSpec.Loadouts[1].Id == "ASSAULT"
		and reinforcedAssaultProfile.ArmorId == "ARMOR_REINFORCED"
		and reinforcedAssaultProfile.MaxHealth == 125
		and reinforcedAssaultProfile.MaxHealth - VehicleCombatSpec.Tank.Damage == 10,
	"three-client reinforced Assault center-hit profile changed"
)

assert(VehicleCombatSpec.Jet.FireInterval == 0.16, "jet cannon cadence changed")
assert(VehicleCombatSpec.Jet.Damage == 20, "jet infantry damage candidate changed")
assert(VehicleCombatSpec.Jet.VehicleDamage == 24, "jet vehicle damage candidate changed")
local marksmanWeapon = InfantryLoadoutSpec.Loadouts[3].Weapon
assert(
	marksmanWeapon.Damage == 47
		and marksmanWeapon.HeadshotMultiplier == 1.6
		and marksmanWeapon.FireInterval == 0.6,
	"DMR skill-reward candidate changed"
)
assert(
	math.abs(marksmanWeapon.Damage * marksmanWeapon.HeadshotMultiplier - 75.2) < 0.000001,
	"DMR headshot damage candidate mismatch"
)
local jetInfantry = ReleaseBalanceSpec.ResolveDuel(
	VehicleCombatSpec.Jet.Damage,
	VehicleCombatSpec.Jet.FireInterval,
	result.MinimumBaseHealth
)
local jetTank = ReleaseBalanceSpec.ResolveDuel(
	VehicleCombatSpec.Jet.VehicleDamage,
	VehicleCombatSpec.Jet.FireInterval,
	VehicleCombatSpec.Tank.MaxHealth
)
local jetJet = ReleaseBalanceSpec.ResolveDuel(
	VehicleCombatSpec.Jet.VehicleDamage,
	VehicleCombatSpec.Jet.FireInterval,
	VehicleCombatSpec.Jet.MaxHealth
)
assert(jetInfantry and jetInfantry.Shots == 5 and math.abs(jetInfantry.TTKSeconds - 0.64) < 0.000001,
	"jet infantry TTK candidate mismatch")
assert(jetTank and jetTank.Shots == 28 and math.abs(jetTank.TTKSeconds - 4.32) < 0.000001,
	"jet tank TTK candidate mismatch")
assert(jetJet and jetJet.Shots == 18 and math.abs(jetJet.TTKSeconds - 2.72) < 0.000001,
	"jet duel TTK candidate mismatch")
assert(not hasCode(result.FindingCodes, "JET_INFANTRY_TTK_LOW"), "jet infantry TTK finding remained")
assert(not hasCode(result.FindingCodes, "JET_TANK_TTK_LOW"), "jet tank TTK finding remained")
assert(not hasCode(result.FindingCodes, "JET_JET_TTK_LOW"), "jet duel TTK finding remained")
assert(not hasCode(result.FindingCodes, "VEHICLE_RESPAWN_TOO_FAST"), "25-second vehicle respawn finding remained")
assert(not hasCode(result.FindingCodes, "ARMOR_SPEED_TRADEOFF_WEAK"), "reinforced armor mobility finding remained")
assert(not hasCode(result.FindingCodes, "HEADSHOT_MARGIN_LOW"), "DMR headshot margin finding remained")
assert(not hasCode(result.FindingCodes, "HEADSHOT_NO_STK_GAIN"), "DMR headshot skill reward finding remained")
assert(not hasCode(result.FindingCodes, "ARMOR_TTK_SPIKE"), "DMR armor TTK ratio finding remained")
assert(not hasCode(result.FindingCodes, "REINFORCED_TTK_HIGH"), "DMR reinforced TTK finding remained")
assert(not hasCode(result.FindingCodes, "ARMOR_BODY_STK_SPIKE"), "reinforced armor body-STK finding remained")
assert(not hasCode(result.FindingCodes, "TANK_REINFORCED_ONE_SHOT"), "tank reinforced one-shot finding remained")
local assaultWeapon = InfantryLoadoutSpec.Loadouts[1].Weapon
local supportWeapon = InfantryLoadoutSpec.Loadouts[2].Weapon
assert(
	assaultWeapon.VehicleDamageMultiplier == 0.25
		and supportWeapon.Damage == 22
		and supportWeapon.HeadshotMultiplier == 1.5
		and supportWeapon.FireInterval == 0.09
		and supportWeapon.VehicleDamageMultiplier == 0.24
		and marksmanWeapon.VehicleDamageMultiplier == 0.28,
	"MG armor/vehicle candidate changed"
)
local assaultTankTime, assaultTankShots, assaultVehicleDamage =
	resolveInfantryVehicleTime(InfantryLoadoutSpec.Loadouts[1], VehicleCombatSpec.Tank.MaxHealth)
local assaultJetTime, assaultJetShots =
	resolveInfantryVehicleTime(InfantryLoadoutSpec.Loadouts[1], VehicleCombatSpec.Jet.MaxHealth)
local supportTankTime, supportTankShots, supportVehicleDamage =
	resolveInfantryVehicleTime(InfantryLoadoutSpec.Loadouts[2], VehicleCombatSpec.Tank.MaxHealth)
local supportJetTime, supportJetShots =
	resolveInfantryVehicleTime(InfantryLoadoutSpec.Loadouts[2], VehicleCombatSpec.Jet.MaxHealth)
local marksmanTankTime, marksmanTankShots, marksmanVehicleDamage =
	resolveInfantryVehicleTime(InfantryLoadoutSpec.Loadouts[3], VehicleCombatSpec.Tank.MaxHealth)
local marksmanJetTime, marksmanJetShots =
	resolveInfantryVehicleTime(InfantryLoadoutSpec.Loadouts[3], VehicleCombatSpec.Jet.MaxHealth)
assert(
	assaultVehicleDamage == 7
		and assaultTankShots == 93 and math.abs(assaultTankTime - 16.42) < 0.000001
		and assaultJetShots == 60 and math.abs(assaultJetTime - 8.59) < 0.000001,
	"assault vehicle TTK candidate mismatch"
)
assert(
	math.abs(supportVehicleDamage - 5.28) < 0.000001
		and supportTankShots == 124 and math.abs(supportTankTime - 17.87) < 0.000001
		and supportJetShots == 80 and math.abs(supportJetTime - 10.51) < 0.000001,
	"support vehicle TTK candidate mismatch"
)
assert(
	math.abs(marksmanVehicleDamage - 13.16) < 0.000001
		and marksmanTankShots == 50 and math.abs(marksmanTankTime - 40.6) < 0.000001
		and marksmanJetShots == 32 and math.abs(marksmanJetTime - 27) < 0.000001,
	"marksman vehicle TTK candidate mismatch"
)
assert(not hasCode(result.FindingCodes, "INFANTRY_TANK_TTK_LOW"), "infantry-tank TTK finding remained")
assert(not hasCode(result.FindingCodes, "INFANTRY_JET_TTK_LOW"), "infantry-jet TTK finding remained")
local occupiedTankRewardCredits =
	EconomySpec.Events.ELIMINATION.Credits + EconomySpec.Events.TANK_DESTROY.Credits
assert(
	EconomySpec.Events.ELIMINATION.Credits == 10
		and EconomySpec.Events.TANK_DESTROY.Credits == 10
		and ShopSpec.Items.VEHICLE_TANK_LICENSE.Cost == 40
		and occupiedTankRewardCredits == ShopSpec.Items.VEHICLE_TANK_LICENSE.Cost * 0.5,
	"occupied tank reward-share candidate mismatch"
)
assert(
	not hasCode(result.FindingCodes, "VEHICLE_REWARD_OVER_LICENSE_SHARE"),
	"tank reward-share finding remained"
)
local finalBaseWinPayoutCredits =
	EconomySpec.Events.BASE_CAPTURE.Credits + EconomySpec.Events.ROUND_WIN.Credits
assert(
	EconomySpec.Events.BASE_CAPTURE.Credits == 25
		and EconomySpec.Events.ROUND_WIN.Credits == 10
		and ShopSpec.Items.WEAPON_MG60.Cost == 35
		and finalBaseWinPayoutCredits == ShopSpec.Items.WEAPON_MG60.Cost,
	"final-base win payout candidate mismatch"
)
assert(
	not hasCode(result.FindingCodes, "FINAL_BASE_WIN_PAYOUT_TOO_HIGH"),
	"final-base win payout finding remained"
)

local expected = {
	["ASSAULT:ASSAULT:ARMOR_STANDARD"] = { 4, 3 },
	["ASSAULT:ASSAULT:ARMOR_REINFORCED"] = { 5, 3 },
	["ASSAULT:SUPPORT:ARMOR_STANDARD"] = { 4, 3 },
	["ASSAULT:SUPPORT:ARMOR_REINFORCED"] = { 5, 3 },
	["ASSAULT:MARKSMAN:ARMOR_STANDARD"] = { 4, 2 },
	["ASSAULT:MARKSMAN:ARMOR_REINFORCED"] = { 5, 3 },
	["SUPPORT:ASSAULT:ARMOR_STANDARD"] = { 5, 4 },
	["SUPPORT:ASSAULT:ARMOR_REINFORCED"] = { 6, 4 },
	["SUPPORT:SUPPORT:ARMOR_STANDARD"] = { 5, 4 },
	["SUPPORT:SUPPORT:ARMOR_REINFORCED"] = { 6, 4 },
	["SUPPORT:MARKSMAN:ARMOR_STANDARD"] = { 5, 3 },
	["SUPPORT:MARKSMAN:ARMOR_REINFORCED"] = { 6, 4 },
	["MARKSMAN:ASSAULT:ARMOR_STANDARD"] = { 3, 2 },
	["MARKSMAN:ASSAULT:ARMOR_REINFORCED"] = { 3, 2 },
	["MARKSMAN:SUPPORT:ARMOR_STANDARD"] = { 3, 2 },
	["MARKSMAN:SUPPORT:ARMOR_REINFORCED"] = { 3, 2 },
	["MARKSMAN:MARKSMAN:ARMOR_STANDARD"] = { 3, 2 },
	["MARKSMAN:MARKSMAN:ARMOR_REINFORCED"] = { 3, 2 },
}
for _, metric in result.InfantryMatchups do
	local key = metric.AttackerId .. ":" .. metric.DefenderId .. ":" .. metric.ArmorId
	local expectedShots = expected[key]
	assert(expectedShots, "unexpected matchup " .. key)
	assert(metric.BodyShots == expectedShots[1] and metric.HeadShots == expectedShots[2], "STK mismatch " .. key)
	expected[key] = nil
end
assert(next(expected) == nil, "expected matchup missing")

local expectedFindings = {
	"MONETIZATION_DISABLED",
	"MONETIZATION_PASS_IDS_MISSING",
	"MONETIZATION_PRODUCTS_DISABLED",
	"MONETIZATION_PRODUCT_IDS_MISSING",
	"ENGINE_EVIDENCE_MISSING",
	"DEVICE_EVIDENCE_MISSING",
	"NETWORK_EVIDENCE_MISSING",
	"PRODUCTION_SERVICES_EVIDENCE_MISSING",
	"LIVE_MATCH_EVIDENCE_MISSING",
}
for _, findingCode in expectedFindings do
	assert(hasCode(result.FindingCodes, findingCode), "expected release finding missing: " .. findingCode)
end
table.sort(expectedFindings)
assert(#result.FindingCodes == #expectedFindings, "unexpected release finding entered the baseline")
for index, findingCode in expectedFindings do
	assert(result.FindingCodes[index] == findingCode, "release finding order/content mismatch")
end

local unsafeReceiptMonetization = clone(MonetizationSpec)
unsafeReceiptMonetization.ResolveReceiptIngress = function()
	return true, "RECEIPT_INGRESS_READY"
end
local unsafeReceiptInput = clone(input)
unsafeReceiptInput.Monetization = unsafeReceiptMonetization
local unsafeReceiptResult = ReleaseBalanceSpec.Evaluate(unsafeReceiptInput)
assert(
	not unsafeReceiptResult.HardLimitsPassed
		and hasCode(unsafeReceiptResult.ViolationCodes, "RECEIPT_INGRESS_POLICY_INVALID"),
	"unsafe marketplace receipt ingress escaped release hard limit"
)
local missingReceiptPolicyMonetization = clone(MonetizationSpec)
missingReceiptPolicyMonetization.ResolveReceiptIngress = nil
local missingReceiptPolicyInput = clone(input)
missingReceiptPolicyInput.Monetization = missingReceiptPolicyMonetization
local missingReceiptPolicyResult = ReleaseBalanceSpec.Evaluate(missingReceiptPolicyInput)
assert(
	not missingReceiptPolicyResult.HardLimitsPassed
		and hasCode(missingReceiptPolicyResult.ViolationCodes, "RECEIPT_INGRESS_POLICY_INVALID"),
	"missing marketplace receipt ingress policy escaped release hard limit"
)
local unsafeCatalogAuditMonetization = clone(MonetizationSpec)
unsafeCatalogAuditMonetization.ResolveMarketplaceCatalogAudit = function()
	return true, "CATALOG_AUDIT_READY"
end
local unsafeCatalogAuditInput = clone(input)
unsafeCatalogAuditInput.Monetization = unsafeCatalogAuditMonetization
local unsafeCatalogAuditResult = ReleaseBalanceSpec.Evaluate(unsafeCatalogAuditInput)
assert(
	not unsafeCatalogAuditResult.HardLimitsPassed
		and hasCode(unsafeCatalogAuditResult.ViolationCodes, "MARKETPLACE_CATALOG_AUDIT_POLICY_INVALID"),
	"unsafe marketplace catalog audit escaped release hard limit"
)
local missingListingValidatorMonetization = clone(MonetizationSpec)
missingListingValidatorMonetization.ValidateMarketplaceListing = nil
local missingListingValidatorInput = clone(input)
missingListingValidatorInput.Monetization = missingListingValidatorMonetization
local missingListingValidatorResult = ReleaseBalanceSpec.Evaluate(missingListingValidatorInput)
assert(
	not missingListingValidatorResult.HardLimitsPassed
		and hasCode(missingListingValidatorResult.ViolationCodes, "MARKETPLACE_CATALOG_AUDIT_POLICY_INVALID"),
	"missing marketplace listing validator escaped release hard limit"
)
local unsafePersistenceHealth = clone(PersistenceHealthSpec)
unsafePersistenceHealth.Resolve = function()
	return {
		Ready = true,
		Code = "PERSISTENCE_CLOUD_READY",
	}
end
local unsafePersistenceHealthInput = clone(input)
unsafePersistenceHealthInput.PersistenceHealth = unsafePersistenceHealth
local unsafePersistenceHealthResult = ReleaseBalanceSpec.Evaluate(unsafePersistenceHealthInput)
assert(
	not unsafePersistenceHealthResult.HardLimitsPassed
		and hasCode(unsafePersistenceHealthResult.ViolationCodes, "PERSISTENCE_CLOUD_HEALTH_POLICY_INVALID"),
	"unsafe persistence cloud health resolver escaped release hard limit"
)
local missingPersistenceHealthInput = clone(input)
missingPersistenceHealthInput.PersistenceHealth = nil
local missingPersistenceHealthResult = ReleaseBalanceSpec.Evaluate(missingPersistenceHealthInput)
assert(
	not missingPersistenceHealthResult.HardLimitsPassed
		and hasCode(missingPersistenceHealthResult.ViolationCodes, "PERSISTENCE_CLOUD_HEALTH_POLICY_INVALID"),
	"missing persistence cloud health policy escaped release hard limit"
)

do
	local oldSupportDamageLoadouts = clone(InfantryLoadoutSpec.Loadouts)
	oldSupportDamageLoadouts[2].Weapon.Damage = 21
	local oldSupportDamageInput = clone(input)
	oldSupportDamageInput.Loadouts = oldSupportDamageLoadouts
	oldSupportDamageInput.Shop = ShopSpec
	oldSupportDamageInput.Monetization = MonetizationSpec
	local oldSupportDamage = ReleaseBalanceSpec.Evaluate(oldSupportDamageInput)
	assert(
		oldSupportDamage.HardLimitsPassed
			and #oldSupportDamage.FindingCodes == #result.FindingCodes + 1
			and hasCode(oldSupportDamage.FindingCodes, "ARMOR_BODY_STK_SPIKE")
			and not hasCode(oldSupportDamage.FindingCodes, "INFANTRY_TANK_TTK_LOW"),
		"21-damage MG escaped reinforced body-STK review"
	)
end

do
	local oldSupportVehicleLoadouts = clone(InfantryLoadoutSpec.Loadouts)
	oldSupportVehicleLoadouts[2].Weapon.VehicleDamageMultiplier = 0.25
	local oldSupportVehicleInput = clone(input)
	oldSupportVehicleInput.Loadouts = oldSupportVehicleLoadouts
	oldSupportVehicleInput.Shop = ShopSpec
	oldSupportVehicleInput.Monetization = MonetizationSpec
	local oldSupportVehicle = ReleaseBalanceSpec.Evaluate(oldSupportVehicleInput)
	assert(
		oldSupportVehicle.HardLimitsPassed
			and #oldSupportVehicle.FindingCodes == #result.FindingCodes + 1
			and hasCode(oldSupportVehicle.FindingCodes, "INFANTRY_TANK_TTK_LOW")
			and not hasCode(oldSupportVehicle.FindingCodes, "INFANTRY_JET_TTK_LOW"),
		"22-damage MG with 0.25 vehicle multiplier escaped tank TTK review"
	)
end

do
	local oldTankDamageVehicles = clone(VehicleCombatSpec)
	oldTankDamageVehicles.Tank.Damage = 120
	local oldTankDamageInput = clone(input)
	oldTankDamageInput.Vehicles = oldTankDamageVehicles
	oldTankDamageInput.Shop = ShopSpec
	oldTankDamageInput.Monetization = MonetizationSpec
	local oldTankDamage = ReleaseBalanceSpec.Evaluate(oldTankDamageInput)
	assert(
		oldTankDamage.HardLimitsPassed
			and #oldTankDamage.FindingCodes == #result.FindingCodes + 1
			and hasCode(oldTankDamage.FindingCodes, "TANK_REINFORCED_ONE_SHOT"),
		"120-damage tank escaped reinforced one-shot review"
	)
end

local fastRespawnInput = clone(input)
fastRespawnInput.Shop = ShopSpec
fastRespawnInput.Monetization = MonetizationSpec
fastRespawnInput.Vehicles.RespawnSeconds = ReleaseBalanceSpec.Thresholds.MinimumVehicleRespawnSeconds - 1
local fastRespawn = ReleaseBalanceSpec.Evaluate(fastRespawnInput)
assert(
	fastRespawn.HardLimitsPassed and hasCode(fastRespawn.FindingCodes, "VEHICLE_RESPAWN_TOO_FAST"),
	"sub-boundary vehicle respawn escaped release review"
)

local weakArmorShop = clone(ShopSpec)
weakArmorShop.Items.ARMOR_REINFORCED.Effects.WalkSpeedMultiplier =
	ReleaseBalanceSpec.Thresholds.LargeArmorMaximumWalkSpeedMultiplier + 0.01
local weakArmorInput = clone(input)
weakArmorInput.Shop = weakArmorShop
weakArmorInput.Monetization = MonetizationSpec
local weakArmor = ReleaseBalanceSpec.Evaluate(weakArmorInput)
assert(
	weakArmor.HardLimitsPassed and hasCode(weakArmor.FindingCodes, "ARMOR_SPEED_TRADEOFF_WEAK"),
	"sub-boundary reinforced armor mobility tradeoff escaped release review"
)

local narrowHeadshotMarginLoadouts = clone(InfantryLoadoutSpec.Loadouts)
narrowHeadshotMarginLoadouts[3].Weapon.HeadshotMultiplier = 1.93
local narrowHeadshotMarginInput = clone(input)
narrowHeadshotMarginInput.Loadouts = narrowHeadshotMarginLoadouts
narrowHeadshotMarginInput.Shop = ShopSpec
narrowHeadshotMarginInput.Monetization = MonetizationSpec
local narrowHeadshotMargin = ReleaseBalanceSpec.Evaluate(narrowHeadshotMarginInput)
assert(
	narrowHeadshotMargin.HardLimitsPassed
		and #narrowHeadshotMargin.FindingCodes == #result.FindingCodes + 1
		and hasCode(narrowHeadshotMargin.FindingCodes, "HEADSHOT_MARGIN_LOW")
		and not hasCode(narrowHeadshotMargin.ViolationCodes, "HEADSHOT_ONE_SHOT"),
	"1.93x DMR headshot margin escaped release review"
)

do
	local highDamageDmrLoadouts = clone(InfantryLoadoutSpec.Loadouts)
	highDamageDmrLoadouts[3].Weapon.Damage = 48
	local highDamageDmrInput = clone(input)
	highDamageDmrInput.Loadouts = highDamageDmrLoadouts
	highDamageDmrInput.Shop = ShopSpec
	highDamageDmrInput.Monetization = MonetizationSpec
	local highDamageDmr = ReleaseBalanceSpec.Evaluate(highDamageDmrInput)
	assert(
		highDamageDmr.HardLimitsPassed
			and #highDamageDmr.FindingCodes == #result.FindingCodes + 2
			and hasCode(highDamageDmr.FindingCodes, "HEADSHOT_NO_STK_GAIN")
			and hasCode(highDamageDmr.FindingCodes, "ARMOR_TTK_SPIKE")
			and not hasCode(highDamageDmr.FindingCodes, "REINFORCED_TTK_HIGH"),
		"48-damage DMR escaped headshot or armor-ratio review"
	)
end

do
	local slowDmrLoadouts = clone(InfantryLoadoutSpec.Loadouts)
	slowDmrLoadouts[3].Weapon.FireInterval = 0.61
	local slowDmrInput = clone(input)
	slowDmrInput.Loadouts = slowDmrLoadouts
	slowDmrInput.Shop = ShopSpec
	slowDmrInput.Monetization = MonetizationSpec
	local slowDmr = ReleaseBalanceSpec.Evaluate(slowDmrInput)
	assert(
		slowDmr.HardLimitsPassed
			and #slowDmr.FindingCodes == #result.FindingCodes + 1
			and hasCode(slowDmr.FindingCodes, "REINFORCED_TTK_HIGH")
			and not hasCode(slowDmr.FindingCodes, "HEADSHOT_NO_STK_GAIN")
			and not hasCode(slowDmr.FindingCodes, "ARMOR_TTK_SPIKE"),
		"0.61-second DMR escaped reinforced TTK review"
	)
end

local excessiveVehicleRewardInput = clone(input)
excessiveVehicleRewardInput.Shop = ShopSpec
excessiveVehicleRewardInput.Monetization = MonetizationSpec
excessiveVehicleRewardInput.Economy.Events.TANK_DESTROY.Credits = 11
local excessiveVehicleReward = ReleaseBalanceSpec.Evaluate(excessiveVehicleRewardInput)
assert(
	excessiveVehicleReward.HardLimitsPassed
		and hasCode(excessiveVehicleReward.FindingCodes, "VEHICLE_REWARD_OVER_LICENSE_SHARE"),
	"C11 tank-destroy reward escaped license-share review"
)

do
	local excessiveFinalBaseWinEconomy = clone(EconomySpec)
	excessiveFinalBaseWinEconomy.Events.ROUND_WIN.Credits = 11
	local excessiveFinalBaseWinInput = clone(input)
	excessiveFinalBaseWinInput.Economy = excessiveFinalBaseWinEconomy
	excessiveFinalBaseWinInput.Shop = ShopSpec
	excessiveFinalBaseWinInput.Monetization = MonetizationSpec
	local excessiveFinalBaseWin = ReleaseBalanceSpec.Evaluate(excessiveFinalBaseWinInput)
	assert(
		excessiveFinalBaseWin.HardLimitsPassed
			and #excessiveFinalBaseWin.FindingCodes == #result.FindingCodes + 1
			and hasCode(excessiveFinalBaseWin.FindingCodes, "FINAL_BASE_WIN_PAYOUT_TOO_HIGH"),
		"C11 round-win reward escaped final-base payout review"
	)
end

local subBoundaryInfantryVehicleLoadouts = clone(InfantryLoadoutSpec.Loadouts)
subBoundaryInfantryVehicleLoadouts[1].Weapon.VehicleDamageMultiplier = 0.26
subBoundaryInfantryVehicleLoadouts[2].Weapon.VehicleDamageMultiplier = 0.26
local subBoundaryInfantryVehicleInput = clone(input)
subBoundaryInfantryVehicleInput.Loadouts = subBoundaryInfantryVehicleLoadouts
subBoundaryInfantryVehicleInput.Shop = ShopSpec
subBoundaryInfantryVehicleInput.Monetization = MonetizationSpec
local subBoundaryInfantryVehicle = ReleaseBalanceSpec.Evaluate(subBoundaryInfantryVehicleInput)
assert(
	subBoundaryInfantryVehicle.HardLimitsPassed
		and hasCode(subBoundaryInfantryVehicle.FindingCodes, "INFANTRY_TANK_TTK_LOW")
		and not hasCode(subBoundaryInfantryVehicle.FindingCodes, "INFANTRY_JET_TTK_LOW"),
	"0.26 automatic-rifle vehicle multiplier escaped tank TTK review"
)

local oldInfantryVehicleLoadouts = clone(InfantryLoadoutSpec.Loadouts)
oldInfantryVehicleLoadouts[1].Weapon.VehicleDamageMultiplier = 0.45
oldInfantryVehicleLoadouts[2].Weapon.VehicleDamageMultiplier = 0.32
local oldInfantryVehicleInput = clone(input)
oldInfantryVehicleInput.Loadouts = oldInfantryVehicleLoadouts
oldInfantryVehicleInput.Shop = ShopSpec
oldInfantryVehicleInput.Monetization = MonetizationSpec
local oldInfantryVehicle = ReleaseBalanceSpec.Evaluate(oldInfantryVehicleInput)
assert(
	oldInfantryVehicle.HardLimitsPassed
		and hasCode(oldInfantryVehicle.FindingCodes, "INFANTRY_TANK_TTK_LOW")
		and hasCode(oldInfantryVehicle.FindingCodes, "INFANTRY_JET_TTK_LOW"),
	"prior automatic-rifle vehicle multipliers escaped release review"
)

local reversedLoadouts = clone(InfantryLoadoutSpec.Loadouts)
reversedLoadouts[1], reversedLoadouts[3] = reversedLoadouts[3], reversedLoadouts[1]
local reversedInput = clone(input)
reversedInput.Loadouts = reversedLoadouts
reversedInput.Shop = ShopSpec
reversedInput.Monetization = MonetizationSpec
local reversed = ReleaseBalanceSpec.Evaluate(reversedInput)
assert(reversed.HardLimitsPassed and reversed.MinimumBaseHealth == 95, "loadout order changed the hard boundary")
assert(reversed.InfantryMatchupCount == 18, "loadout order changed matrix coverage")

local oneShotLoadouts = clone(InfantryLoadoutSpec.Loadouts)
oneShotLoadouts[3].Weapon.Damage = 48
oneShotLoadouts[3].Weapon.HeadshotMultiplier = 2
local oneShotInput = clone(input)
oneShotInput.Loadouts = oneShotLoadouts
oneShotInput.Shop = ShopSpec
oneShotInput.Monetization = MonetizationSpec
local oneShot = ReleaseBalanceSpec.Evaluate(oneShotInput)
assert(
	not oneShot.HardLimitsPassed and hasCode(oneShot.ViolationCodes, "HEADSHOT_ONE_SHOT"),
	"48x2 DMR one-shot mutation passed"
)

local invalidLoadouts = clone(InfantryLoadoutSpec.Loadouts)
invalidLoadouts[1].Weapon.Damage = 0
local invalidInput = clone(input)
invalidInput.Loadouts = invalidLoadouts
invalidInput.Shop = ShopSpec
invalidInput.Monetization = MonetizationSpec
local invalid = ReleaseBalanceSpec.Evaluate(invalidInput)
assert(not invalid.HardLimitsPassed and hasCode(invalid.ViolationCodes, "INVALID_WEAPON_OR_PLAYER_NUMERIC"), "invalid damage mutation passed")

local invalidVehicleMutations = {
	{ Name = "zero tank speed", Vehicle = "Tank", Field = "Speed", Value = 0 },
	{ Name = "infinite tank turn rate", Vehicle = "Tank", Field = "TurnRate", Value = math.huge },
	{ Name = "zero tank range", Vehicle = "Tank", Field = "Range", Value = 0 },
	{ Name = "NaN tank blast radius", Vehicle = "Tank", Field = "BlastRadius", Value = 0 / 0 },
	{ Name = "zero jet minimum speed", Vehicle = "Jet", Field = "MinSpeed", Value = 0 },
	{ Name = "zero jet maximum speed", Vehicle = "Jet", Field = "MaxSpeed", Value = 0 },
	{ Name = "infinite jet turn responsiveness", Vehicle = "Jet", Field = "TurnResponsiveness", Value = math.huge },
	{ Name = "zero jet range", Vehicle = "Jet", Field = "Range", Value = 0 },
	{ Name = "overflowing tank fire interval", Vehicle = "Tank", Field = "FireInterval", Value = 1.7e308 },
	{ Name = "overflowing boosted jet speed", Vehicle = "Jet", Field = "MaxSpeed", Value = 1.7e308 },
	{ Name = "subnormal tank health", Vehicle = "Tank", Field = "MaxHealth", Value = 5e-324 },
	{ Name = "tank range above raycast limit", Vehicle = "Tank", Field = "Range", Value = 15001 },
	{ Name = "jet range above raycast limit", Vehicle = "Jet", Field = "Range", Value = 15001 },
	{ Name = "tank blast above explosion limit", Vehicle = "Tank", Field = "BlastRadius", Value = 101 },
	{ Name = "tank speed above startup ceiling", Vehicle = "Tank", Field = "Speed", Value = 10001 },
	{
		Name = "reversed jet speed interval",
		Vehicle = "Jet",
		Field = "MaxSpeed",
		Value = VehicleCombatSpec.Jet.MinSpeed - 1,
	},
}
for _, mutation in invalidVehicleMutations do
	local invalidVehicleInput = clone(input)
	invalidVehicleInput.Shop = ShopSpec
	invalidVehicleInput.Monetization = MonetizationSpec
	invalidVehicleInput.Vehicles[mutation.Vehicle][mutation.Field] = mutation.Value
	local directValid, directCode = ReleaseBalanceSpec.ValidateVehicleConfig(
		invalidVehicleInput.Vehicles,
		VehicleDamageStateSpec,
		VehicleAbilitySpec
	)
	assert(not directValid and directCode == "VEHICLE_CONFIG_INVALID", mutation.Name .. " passed startup validation")
	local invalidVehicle = ReleaseBalanceSpec.Evaluate(invalidVehicleInput)
	assert(
		not invalidVehicle.HardLimitsPassed and hasCode(invalidVehicle.ViolationCodes, "VEHICLE_CONFIG_INVALID"),
		mutation.Name .. " passed release validation"
	)
end

local damagedJetIntervalInput = clone(input)
damagedJetIntervalInput.Shop = ShopSpec
damagedJetIntervalInput.Monetization = MonetizationSpec
damagedJetIntervalInput.Vehicles.Jet.MinSpeed = 180
damagedJetIntervalInput.Vehicles.Jet.MaxSpeed = 210
local damagedJetIntervalValid, damagedJetIntervalCode = ReleaseBalanceSpec.ValidateVehicleConfig(
	damagedJetIntervalInput.Vehicles,
	VehicleDamageStateSpec,
	VehicleAbilitySpec
)
assert(
	not damagedJetIntervalValid and damagedJetIntervalCode == "VEHICLE_CONFIG_INVALID",
	"critical damage reversed the jet speed interval"
)
local damagedJetInterval = ReleaseBalanceSpec.Evaluate(damagedJetIntervalInput)
assert(
	not damagedJetInterval.HardLimitsPassed
		and hasCode(damagedJetInterval.ViolationCodes, "VEHICLE_CONFIG_INVALID"),
	"derived critical jet speed interval passed release validation"
)

local combinedOverflowInput = clone(input)
combinedOverflowInput.Shop = ShopSpec
combinedOverflowInput.Monetization = MonetizationSpec
combinedOverflowInput.Vehicles.Tank.FireInterval = 1.7e308
combinedOverflowInput.Vehicles.Tank.VehicleDamage = 1.7e308
local combinedOverflowValid = ReleaseBalanceSpec.ValidateVehicleConfig(
	combinedOverflowInput.Vehicles,
	VehicleDamageStateSpec,
	VehicleAbilitySpec
)
assert(not combinedOverflowValid, "one-shot vehicle damage hid an overflowing fire interval")
local combinedOverflow = ReleaseBalanceSpec.Evaluate(combinedOverflowInput)
assert(
	not combinedOverflow.HardLimitsPassed
		and hasCode(combinedOverflow.ViolationCodes, "VEHICLE_CONFIG_INVALID"),
	"combined fire interval/damage overflow passed release validation"
)

local boostedSpeedInput = clone(input)
boostedSpeedInput.Shop = ShopSpec
boostedSpeedInput.Monetization = MonetizationSpec
boostedSpeedInput.Vehicles.Jet.MaxSpeed = 9000
boostedSpeedInput.VehicleAbilities.Abilities.JET_AFTERBURNER.SpeedMultiplier = 2
local boostedSpeedValid = ReleaseBalanceSpec.ValidateVehicleConfig(
	boostedSpeedInput.Vehicles,
	boostedSpeedInput.VehicleDamageStates,
	boostedSpeedInput.VehicleAbilities
)
assert(not boostedSpeedValid, "derived jet speed exceeded the startup ceiling")
local boostedSpeed = ReleaseBalanceSpec.Evaluate(boostedSpeedInput)
assert(
	not boostedSpeed.HardLimitsPassed
		and hasCode(boostedSpeed.ViolationCodes, "VEHICLE_CONFIG_INVALID"),
	"derived jet speed above the startup ceiling passed release validation"
)

local vehicleDependencyMutations = {
	{
		Name = "missing destroyed damage state",
		Apply = function(damageStates)
			damageStates.States.DESTROYED = nil
		end,
	},
	{
		Name = "string damage smoke rate",
		Apply = function(damageStates)
			damageStates.States.HEALTHY.SmokeRate = "bad"
		end,
	},
	{
		Name = "NaN damage flame rate",
		Apply = function(damageStates)
			damageStates.States.CRITICAL.FlameRate = 0 / 0
		end,
	},
	{
		Name = "NaN damaged threshold",
		Apply = function(damageStates)
			damageStates.Thresholds.DamagedAtOrBelow = 0 / 0
		end,
	},
	{
		Name = "reversed damage thresholds",
		Apply = function(damageStates)
			damageStates.Thresholds.CriticalAtOrBelow = 0.8
		end,
	},
	{
		Name = "beneficial damaged speed",
		Apply = function(damageStates)
			damageStates.States.DAMAGED.SpeedMultiplier = 2
		end,
	},
	{
		Name = "nonmonotonic critical speed",
		Apply = function(damageStates)
			damageStates.States.CRITICAL.SpeedMultiplier = 0.95
		end,
	},
	{
		Name = "moving destroyed state",
		Apply = function(damageStates)
			damageStates.States.DESTROYED.TurnMultiplier = 0.1
		end,
	},
	{
		Name = "NaN tank ability duration",
		Apply = function(_, abilities)
			abilities.Abilities.TANK_SMOKE.ActiveSeconds = 0 / 0
		end,
	},
	{
		Name = "NaN jet ability cooldown",
		Apply = function(_, abilities)
			abilities.Abilities.JET_AFTERBURNER.CooldownSeconds = 0 / 0
		end,
	},
	{
		Name = "cooldown shorter than active ability",
		Apply = function(_, abilities)
			abilities.Abilities.TANK_SMOKE.CooldownSeconds = 1
		end,
	},
	{
		Name = "afterburner slows jet",
		Apply = function(_, abilities)
			abilities.Abilities.JET_AFTERBURNER.SpeedMultiplier = 0.8
		end,
	},
	{
		Name = "afterburner has no effect",
		Apply = function(_, abilities)
			abilities.Abilities.JET_AFTERBURNER.SpeedMultiplier = 1
		end,
	},
	{
		Name = "NaN tank smoke offset",
		Apply = function(_, abilities)
			abilities.SmokeOffsets[1][1] = 0 / 0
		end,
	},
	{
		Name = "extra keyed tank smoke offsets",
		Apply = function(_, abilities)
			abilities.SmokeOffsets.EXTRA = { 0, 1, 0 }
		end,
	},
	{
		Name = "damage effect emitter count disagrees with runtime",
		Apply = function(damageStates)
			damageStates.EffectEmitterCount = 2
		end,
	},
	{
		Name = "damage effect emitter name disagrees with runtime",
		Apply = function(damageStates)
			damageStates.EffectNames[2] = "OtherEmitter"
		end,
	},
	{
		Name = "extra damage state key",
		Apply = function(damageStates)
			damageStates.States.ROGUE = clone(damageStates.States.HEALTHY)
		end,
	},
	{
		Name = "extra damage threshold key",
		Apply = function(damageStates)
			damageStates.Thresholds.EXTRA = 0.1
		end,
	},
	{
		Name = "extra keyed vehicle ability order entry",
		Apply = function(_, abilities)
			abilities.AbilityOrder.EXTRA = "ROGUE"
		end,
	},
	{
		Name = "rogue keyed vehicle ability definition",
		Apply = function(_, abilities)
			abilities.Abilities.ROGUE = clone(abilities.Abilities.JET_AFTERBURNER)
		end,
	},
	{
		Name = "unknown damage state schema version",
		Apply = function(damageStates)
			damageStates.Version = 2
		end,
	},
	{
		Name = "unknown vehicle ability schema version",
		Apply = function(_, abilities)
			abilities.Version = 2
		end,
	},
	{
		Name = "missing tank smoke ability",
		Apply = function(_, abilities)
			abilities.Abilities.TANK_SMOKE = nil
		end,
	},
}
for _, mutation in vehicleDependencyMutations do
	local damageStates = clone(VehicleDamageStateSpec)
	local abilities = clone(VehicleAbilitySpec)
	mutation.Apply(damageStates, abilities)
	local dependencyValid, dependencyCode = ReleaseBalanceSpec.ValidateVehicleConfig(
		VehicleCombatSpec,
		damageStates,
		abilities
	)
	assert(
		not dependencyValid and dependencyCode == "VEHICLE_CONFIG_INVALID",
		mutation.Name .. " passed startup validation"
	)
	local dependencyInput = clone(input)
	dependencyInput.Shop = ShopSpec
	dependencyInput.Monetization = MonetizationSpec
	dependencyInput.VehicleDamageStates = damageStates
	dependencyInput.VehicleAbilities = abilities
	local dependencyResult = ReleaseBalanceSpec.Evaluate(dependencyInput)
	assert(
		not dependencyResult.HardLimitsPassed
			and hasCode(dependencyResult.ViolationCodes, "VEHICLE_CONFIG_INVALID"),
		mutation.Name .. " passed release validation"
	)
end

local duplicateLoadouts = clone(InfantryLoadoutSpec.Loadouts)
duplicateLoadouts[3].Id = "SUPPORT"
local duplicateLoadoutInput = clone(input)
duplicateLoadoutInput.Loadouts = duplicateLoadouts
duplicateLoadoutInput.Shop = ShopSpec
duplicateLoadoutInput.Monetization = MonetizationSpec
local duplicateLoadout = ReleaseBalanceSpec.Evaluate(duplicateLoadoutInput)
assert(not duplicateLoadout.HardLimitsPassed
	and hasCode(duplicateLoadout.ViolationCodes, "LOADOUT_SET_INVALID"), "duplicate loadout id passed")

local tinyMagazineLoadouts = clone(InfantryLoadoutSpec.Loadouts)
tinyMagazineLoadouts[1].Weapon.MagazineSize = 5
local tinyMagazineInput = clone(input)
tinyMagazineInput.Loadouts = tinyMagazineLoadouts
tinyMagazineInput.Shop = ShopSpec
tinyMagazineInput.Monetization = MonetizationSpec
local tinyMagazine = ReleaseBalanceSpec.Evaluate(tinyMagazineInput)
assert(not tinyMagazine.HardLimitsPassed
	and hasCode(tinyMagazine.ViolationCodes, "REINFORCED_MAGAZINE_CAPACITY_LOW"), "small-magazine mutation passed")

local invalidEconomy = clone(EconomySpec)
invalidEconomy.Events.BASE_CAPTURE.Credits = -1
local invalidEconomyInput = clone(input)
invalidEconomyInput.Shop = ShopSpec
invalidEconomyInput.Monetization = MonetizationSpec
invalidEconomyInput.Economy = invalidEconomy
local invalidEconomyResult = ReleaseBalanceSpec.Evaluate(invalidEconomyInput)
assert(not invalidEconomyResult.HardLimitsPassed
	and hasCode(invalidEconomyResult.ViolationCodes, "ECONOMY_CONFIG_INVALID"), "invalid economy mutation passed")

local missingProgressionInput = clone(input)
missingProgressionInput.Shop = ShopSpec
missingProgressionInput.Monetization = MonetizationSpec
missingProgressionInput.EconomyProgression = nil
local missingProgression = ReleaseBalanceSpec.Evaluate(missingProgressionInput)
assert(
	not missingProgression.HardLimitsPassed
		and hasCode(missingProgression.ViolationCodes, "ECONOMY_PROGRESSION_INVALID"),
	"missing economy progression contract passed"
)

local slowProgressionShop = clone(ShopSpec)
slowProgressionShop.Items.VEHICLE_JET_LICENSE.Cost = 65
local slowProgressionInput = clone(input)
slowProgressionInput.Shop = slowProgressionShop
slowProgressionInput.Monetization = MonetizationSpec
local slowProgression = ReleaseBalanceSpec.Evaluate(slowProgressionInput)
assert(
	not slowProgression.HardLimitsPassed
		and hasCode(slowProgression.ViolationCodes, "ECONOMY_PROGRESSION_INVALID"),
	"slow economy progression matrix passed"
)

for _, incomeEventId in { "ELIMINATION", "RESERVE_STIPEND", "ACTIVE_STIPEND" } do
	local zeroIncomeEconomy = clone(EconomySpec)
	zeroIncomeEconomy.Events[incomeEventId].Credits = 0
	local zeroIncomeInput = clone(input)
	zeroIncomeInput.Shop = ShopSpec
	zeroIncomeInput.Monetization = MonetizationSpec
	zeroIncomeInput.Economy = zeroIncomeEconomy
	local zeroIncome = ReleaseBalanceSpec.Evaluate(zeroIncomeInput)
	assert(not zeroIncome.HardLimitsPassed
		and hasCode(zeroIncome.ViolationCodes, "ECONOMY_CONFIG_INVALID"), "zero " .. incomeEventId .. " income passed")
end

local freeVehicleShop = clone(ShopSpec)
freeVehicleShop.Items.VEHICLE_TANK_LICENSE.Cost = 0
local freeVehicleInput = clone(input)
freeVehicleInput.Shop = freeVehicleShop
freeVehicleInput.Monetization = MonetizationSpec
local freeVehicle = ReleaseBalanceSpec.Evaluate(freeVehicleInput)
assert(not freeVehicle.HardLimitsPassed
	and hasCode(freeVehicle.ViolationCodes, "VEHICLE_REQUISITION_FREE"), "free vehicle requisition passed")

local missingDeploymentCapInput = clone(input)
missingDeploymentCapInput.Shop = ShopSpec
missingDeploymentCapInput.Monetization = MonetizationSpec
missingDeploymentCapInput.VehicleLicenseMaxDeploymentsPerRound = 0
local missingDeploymentCap = ReleaseBalanceSpec.Evaluate(missingDeploymentCapInput)
assert(
	hasCode(missingDeploymentCap.FindingCodes, "VEHICLE_LICENSE_DEPLOYMENT_CAP_MISSING"),
	"missing vehicle deployment cap passed"
)

local missingRoundCapInput = clone(input)
missingRoundCapInput.Shop = ShopSpec
missingRoundCapInput.Monetization = MonetizationSpec
missingRoundCapInput.RoundMaximumSeconds = 0
local missingRoundCap = ReleaseBalanceSpec.Evaluate(missingRoundCapInput)
assert(
	hasCode(missingRoundCap.FindingCodes, "ROUND_DURATION_CAP_MISSING"),
	"missing round duration cap passed"
)

local missingFalloffInput = clone(input)
missingFalloffInput.Shop = ShopSpec
missingFalloffInput.Monetization = MonetizationSpec
missingFalloffInput.InfantryDamageFalloff = {}
local missingFalloff = ReleaseBalanceSpec.Evaluate(missingFalloffInput)
assert(
	hasCode(missingFalloff.FindingCodes, "NO_FALLOFF_RANGE_EXCEEDS_BASELINE"),
	"missing infantry damage falloff passed"
)

local missingActionGuardInput = clone(input)
missingActionGuardInput.Shop = ShopSpec
missingActionGuardInput.Monetization = MonetizationSpec
missingActionGuardInput.MovementIntegrity = {}
local missingActionGuard = ReleaseBalanceSpec.Evaluate(missingActionGuardInput)
assert(
	not missingActionGuard.HardLimitsPassed
		and hasCode(missingActionGuard.ViolationCodes, "MOVEMENT_ACTION_GUARD_INVALID"),
	"missing movement action guard passed"
)
local staleActionGuard = clone(MovementIntegritySpec)
staleActionGuard.Version = 18
local staleActionGuardInput = clone(input)
staleActionGuardInput.Shop = ShopSpec
staleActionGuardInput.Monetization = MonetizationSpec
staleActionGuardInput.MovementIntegrity = staleActionGuard
local staleActionGuardResult = ReleaseBalanceSpec.Evaluate(staleActionGuardInput)
assert(
	not staleActionGuardResult.HardLimitsPassed
		and hasCode(staleActionGuardResult.ViolationCodes, "MOVEMENT_ACTION_GUARD_INVALID"),
	"stale movement action guard passed"
)
local missingRootPhysicsGuard = clone(MovementIntegritySpec)
missingRootPhysicsGuard.ResolveRootPhysicsState = nil
local missingRootPhysicsGuardInput = clone(input)
missingRootPhysicsGuardInput.Shop = ShopSpec
missingRootPhysicsGuardInput.Monetization = MonetizationSpec
missingRootPhysicsGuardInput.MovementIntegrity = missingRootPhysicsGuard
local missingRootPhysicsGuardResult = ReleaseBalanceSpec.Evaluate(missingRootPhysicsGuardInput)
assert(
	not missingRootPhysicsGuardResult.HardLimitsPassed
		and hasCode(
			missingRootPhysicsGuardResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing root physics guard passed"
)
local missingBurstLockGuard = clone(MovementIntegritySpec)
missingBurstLockGuard.HardLockCorrectionCount = nil
local missingBurstLockGuardInput = clone(input)
missingBurstLockGuardInput.Shop = ShopSpec
missingBurstLockGuardInput.Monetization = MonetizationSpec
missingBurstLockGuardInput.MovementIntegrity = missingBurstLockGuard
local missingBurstLockGuardResult = ReleaseBalanceSpec.Evaluate(missingBurstLockGuardInput)
assert(
	not missingBurstLockGuardResult.HardLimitsPassed
		and hasCode(missingBurstLockGuardResult.ViolationCodes, "MOVEMENT_ACTION_GUARD_INVALID"),
	"missing movement burst-lock guard passed"
)
local missingCorrectionLifecycleGuard = clone(MovementIntegritySpec)
missingCorrectionLifecycleGuard.ResolveCorrectionLifecycle = nil
local missingCorrectionLifecycleGuardInput = clone(input)
missingCorrectionLifecycleGuardInput.Shop = ShopSpec
missingCorrectionLifecycleGuardInput.Monetization = MonetizationSpec
missingCorrectionLifecycleGuardInput.MovementIntegrity = missingCorrectionLifecycleGuard
local missingCorrectionLifecycleGuardResult = ReleaseBalanceSpec.Evaluate(
	missingCorrectionLifecycleGuardInput
)
assert(
	not missingCorrectionLifecycleGuardResult.HardLimitsPassed
		and hasCode(
			missingCorrectionLifecycleGuardResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing movement correction lifecycle guard passed"
)
local missingMixedChannelGuard = clone(MovementIntegritySpec)
missingMixedChannelGuard.ResolveMixedEvidence = nil
local missingMixedChannelGuardInput = clone(input)
missingMixedChannelGuardInput.Shop = ShopSpec
missingMixedChannelGuardInput.Monetization = MonetizationSpec
missingMixedChannelGuardInput.MovementIntegrity = missingMixedChannelGuard
local missingMixedChannelGuardResult = ReleaseBalanceSpec.Evaluate(missingMixedChannelGuardInput)
assert(
	not missingMixedChannelGuardResult.HardLimitsPassed
		and hasCode(
			missingMixedChannelGuardResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing mixed-channel movement guard passed"
)
local missingMixedAnchorGuard = clone(MovementIntegritySpec)
missingMixedAnchorGuard.MaximumCorrectionAnchorAgeSeconds = nil
local missingMixedAnchorGuardInput = clone(input)
missingMixedAnchorGuardInput.Shop = ShopSpec
missingMixedAnchorGuardInput.Monetization = MonetizationSpec
missingMixedAnchorGuardInput.MovementIntegrity = missingMixedAnchorGuard
local missingMixedAnchorGuardResult = ReleaseBalanceSpec.Evaluate(missingMixedAnchorGuardInput)
assert(
	not missingMixedAnchorGuardResult.HardLimitsPassed
		and hasCode(
			missingMixedAnchorGuardResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing mixed-channel correction anchor limit passed"
)
local missingIntermittentGuard = clone(MovementIntegritySpec)
missingIntermittentGuard.ResolveIntermittentEvidence = nil
local missingIntermittentGuardInput = clone(input)
missingIntermittentGuardInput.Shop = ShopSpec
missingIntermittentGuardInput.Monetization = MonetizationSpec
missingIntermittentGuardInput.MovementIntegrity = missingIntermittentGuard
local missingIntermittentGuardResult = ReleaseBalanceSpec.Evaluate(
	missingIntermittentGuardInput
)
assert(
	not missingIntermittentGuardResult.HardLimitsPassed
		and hasCode(
			missingIntermittentGuardResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing intermittent movement guard passed"
)
local missingNetworkOwnershipGuard = clone(MovementIntegritySpec)
missingNetworkOwnershipGuard.ResolveNetworkOwnershipLease = nil
local missingNetworkOwnershipGuardInput = clone(input)
missingNetworkOwnershipGuardInput.Shop = ShopSpec
missingNetworkOwnershipGuardInput.Monetization = MonetizationSpec
missingNetworkOwnershipGuardInput.MovementIntegrity = missingNetworkOwnershipGuard
local missingNetworkOwnershipGuardResult = ReleaseBalanceSpec.Evaluate(
	missingNetworkOwnershipGuardInput
)
assert(
	not missingNetworkOwnershipGuardResult.HardLimitsPassed
		and hasCode(
			missingNetworkOwnershipGuardResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing movement network-ownership guard passed"
)
local missingHorizontalVelocityGuard = clone(MovementIntegritySpec)
missingHorizontalVelocityGuard.ResolveHorizontalVelocitySample = nil
local missingHorizontalVelocityGuardInput = clone(input)
missingHorizontalVelocityGuardInput.Shop = ShopSpec
missingHorizontalVelocityGuardInput.Monetization = MonetizationSpec
missingHorizontalVelocityGuardInput.MovementIntegrity = missingHorizontalVelocityGuard
local missingHorizontalVelocityGuardResult = ReleaseBalanceSpec.Evaluate(
	missingHorizontalVelocityGuardInput
)
assert(
	not missingHorizontalVelocityGuardResult.HardLimitsPassed
		and hasCode(
			missingHorizontalVelocityGuardResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing horizontal assembly-velocity guard passed"
)
local missingHorizontalBudgetGuard = clone(MovementIntegritySpec)
missingHorizontalBudgetGuard.ResolveHorizontalBudgetSample = nil
local missingHorizontalBudgetGuardInput = clone(input)
missingHorizontalBudgetGuardInput.Shop = ShopSpec
missingHorizontalBudgetGuardInput.Monetization = MonetizationSpec
missingHorizontalBudgetGuardInput.MovementIntegrity = missingHorizontalBudgetGuard
local missingHorizontalBudgetGuardResult = ReleaseBalanceSpec.Evaluate(
	missingHorizontalBudgetGuardInput
)
assert(
	not missingHorizontalBudgetGuardResult.HardLimitsPassed
		and hasCode(
			missingHorizontalBudgetGuardResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing horizontal token-budget guard passed"
)
local missingDownwardGuard = clone(MovementIntegritySpec)
missingDownwardGuard.ResolveDownwardSample = nil
local missingDownwardGuardInput = clone(input)
missingDownwardGuardInput.Shop = ShopSpec
missingDownwardGuardInput.Monetization = MonetizationSpec
missingDownwardGuardInput.MovementIntegrity = missingDownwardGuard
local missingDownwardGuardResult = ReleaseBalanceSpec.Evaluate(missingDownwardGuardInput)
assert(
	not missingDownwardGuardResult.HardLimitsPassed
		and hasCode(missingDownwardGuardResult.ViolationCodes, "MOVEMENT_ACTION_GUARD_INVALID"),
	"missing downward movement guard passed"
)
local missingDownwardCorrectionGuard = clone(MovementIntegritySpec)
local originalResolveEnforcementAction = MovementIntegritySpec.ResolveEnforcementAction
missingDownwardCorrectionGuard.ResolveEnforcementAction = function(channel, incidentCode, ...)
	if channel == "VERTICAL" and incidentCode == "HARD_DOWNWARD_TELEPORT" then
		return {
			Eligible = true,
			ShouldCorrect = false,
			Code = "OBSERVE_ONLY",
			NextWindowCount = 0,
			ResetWindow = false,
			CommitWindow = false,
		}
	end
	return originalResolveEnforcementAction(channel, incidentCode, ...)
end
local missingDownwardCorrectionInput = clone(input)
missingDownwardCorrectionInput.Shop = ShopSpec
missingDownwardCorrectionInput.Monetization = MonetizationSpec
missingDownwardCorrectionInput.MovementIntegrity = missingDownwardCorrectionGuard
local missingDownwardCorrectionResult = ReleaseBalanceSpec.Evaluate(
	missingDownwardCorrectionInput
)
assert(
	not missingDownwardCorrectionResult.HardLimitsPassed
		and hasCode(
			missingDownwardCorrectionResult.ViolationCodes,
			"MOVEMENT_ACTION_GUARD_INVALID"
		),
	"missing hard downward correction mapping passed"
)
local missingBurstLockResolver = clone(MovementIntegritySpec)
missingBurstLockResolver.ResolveHardCorrectionWindow = nil
local missingBurstLockResolverInput = clone(input)
missingBurstLockResolverInput.Shop = ShopSpec
missingBurstLockResolverInput.Monetization = MonetizationSpec
missingBurstLockResolverInput.MovementIntegrity = missingBurstLockResolver
local missingBurstLockResolverResult = ReleaseBalanceSpec.Evaluate(missingBurstLockResolverInput)
assert(
	not missingBurstLockResolverResult.HardLimitsPassed
		and hasCode(missingBurstLockResolverResult.ViolationCodes, "MOVEMENT_ACTION_GUARD_INVALID"),
	"missing hard-correction window resolver passed"
)
local missingTraversalGuard = clone(MovementIntegritySpec)
missingTraversalGuard.ResolveTraversalExemption = nil
local missingTraversalGuardInput = clone(input)
missingTraversalGuardInput.Shop = ShopSpec
missingTraversalGuardInput.Monetization = MonetizationSpec
missingTraversalGuardInput.MovementIntegrity = missingTraversalGuard
local missingTraversalGuardResult = ReleaseBalanceSpec.Evaluate(missingTraversalGuardInput)
assert(
	not missingTraversalGuardResult.HardLimitsPassed
		and hasCode(missingTraversalGuardResult.ViolationCodes, "MOVEMENT_ACTION_GUARD_INVALID"),
	"missing traversal environment guard passed"
)

local missingVehicleTransitionGuard = clone(MovementIntegritySpec)
missingVehicleTransitionGuard.ResolveVehicleExitPolicy = nil
local missingVehicleTransitionGuardInput = clone(input)
missingVehicleTransitionGuardInput.Shop = ShopSpec
missingVehicleTransitionGuardInput.Monetization = MonetizationSpec
missingVehicleTransitionGuardInput.MovementIntegrity = missingVehicleTransitionGuard
local missingVehicleTransitionGuardResult = ReleaseBalanceSpec.Evaluate(missingVehicleTransitionGuardInput)
assert(
	not missingVehicleTransitionGuardResult.HardLimitsPassed
		and hasCode(missingVehicleTransitionGuardResult.ViolationCodes, "MOVEMENT_ACTION_GUARD_INVALID"),
	"missing vehicle transition guard passed"
)

local forgedEvidenceInput = clone(input)
forgedEvidenceInput.Shop = ShopSpec
forgedEvidenceInput.Monetization = MonetizationSpec
forgedEvidenceInput.Evidence = {
	RuntimePassed = true,
	MultiplayerPassed = true,
	MobilePassed = true,
	ControllerPassed = true,
	PerformancePassed = true,
	HighLatencyPassed = true,
	PublishedPersistencePassed = true,
	RealRobuxPassed = true,
	LiveMatchCount = 1000,
}
local forgedEvidence = ReleaseBalanceSpec.Evaluate(forgedEvidenceInput)
assert(not forgedEvidence.ProductionReady and forgedEvidence.Code ~= "PRODUCTION_READY", "source-only mode trusted forged evidence")

assert(InfantryLoadoutSpec.Loadouts[1].Weapon.Damage == 28, "evaluation mutated production loadouts")
assert(ShopSpec.Items.ARMOR_REINFORCED.Cost == 25, "evaluation mutated shop catalog")
local pairWindowCredits = EconomySpec.Events.ELIMINATION.Credits
	* EconomySpec.OpponentContribution.MaxRewardedEliminations
assert(pairWindowCredits < ShopSpec.Items.VEHICLE_TANK_LICENSE.Cost, "pair anti-farm budget can fund a tank")

print(string.format(
	"RELEASE_BALANCE_SOURCE_CONTRACT_OK hard=%s ready=%s defenders=%d infantry=%d vehicle=%d findings=%d live_matches=%d",
	tostring(result.HardLimitsPassed),
	tostring(result.ProductionReady),
	result.DefenderCount,
	result.InfantryMatchupCount,
	result.VehicleMatchupCount,
	#result.FindingCodes,
	ReleaseBalanceSpec.RequiredLiveMatches
))
