local EconomyProgressionSpec = require("../src/shared/EconomyProgressionSpec")
local EconomySpec = require("../src/shared/EconomySpec")
local ShopSpec = require("../src/shared/ShopSpec")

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

local function evaluate(economy, shop)
	return EconomyProgressionSpec.Evaluate(economy or EconomySpec, shop or ShopSpec)
end

assert(EconomyProgressionSpec.Version == 1, "economy progression version mismatch")
assert(EconomyProgressionSpec.Thresholds.ExpectedPaidItemCount == 8, "paid item count threshold mismatch")
assert(EconomyProgressionSpec.Thresholds.MaximumFirstUpgradeActiveSeconds == 360, "first-upgrade threshold mismatch")
assert(EconomyProgressionSpec.Thresholds.MaximumPermanentActiveSeconds == 1080, "permanent threshold mismatch")
assert(EconomyProgressionSpec.Thresholds.MaximumPaidActiveSeconds == 1440, "paid progression threshold mismatch")
assert(EconomyProgressionSpec.Thresholds.MaximumEliminations == 6, "elimination threshold mismatch")
assert(EconomyProgressionSpec.Thresholds.MaximumCentralCaptures == 4, "objective threshold mismatch")
assert(EconomyProgressionSpec.Thresholds.MaximumFinalBaseWins == 2, "victory threshold mismatch")
assert(EconomyProgressionSpec.EventsToAfford(0, 5) == 0, "free item event count mismatch")
assert(EconomyProgressionSpec.EventsToAfford(15, 5) == 3, "exact event count mismatch")
assert(EconomyProgressionSpec.EventsToAfford(16, 5) == 4, "rounded event count mismatch")
assert(EconomyProgressionSpec.EventsToAfford(-1, 5) == nil, "negative cost accepted")
assert(EconomyProgressionSpec.EventsToAfford(15, 0) == nil, "zero income accepted")
assert(EconomyProgressionSpec.EventsToAfford(math.huge, 5) == nil, "infinite cost accepted")

local result = evaluate()
assert(result.Valid and result.Code == "OK", "production economy progression rejected: " .. result.Code)
assert(result.RowCount == 8 and #result.Rows == 8, "paid progression matrix incomplete")
assert(result.CheapestPaidCost == 15 and result.HighestPaidCost == 60, "paid price range mismatch")
assert(result.FirstUpgradeActiveSeconds == 360, "first upgrade active timing mismatch")
assert(result.MaximumPermanentActiveSeconds == 1080, "permanent active timing mismatch")
assert(result.MaximumPaidActiveSeconds == 1440, "maximum active timing mismatch")
assert(result.MaximumEliminations == 6, "maximum elimination count mismatch")
assert(result.MaximumCentralCaptures == 4, "maximum central capture count mismatch")
assert(result.MaximumFinalBaseWins == 2, "maximum final-base victory count mismatch")
assert(result.ActiveHourlyCredits == 150, "active hourly rate mismatch")
assert(result.ReserveHourlyCredits == 24, "reserve hourly rate mismatch")
assert(result.ReserveRoundCredits == 6, "reserve round cap mismatch")

local expectedRows = {
	ARMOR_REINFORCED = { 25, 5, 600, 3, 2, 1, 13 },
	WEAPON_MG60 = { 35, 7, 840, 4, 3, 1, 18 },
	WEAPON_DMR52 = { 45, 9, 1080, 5, 3, 2, 23 },
	TACTICAL_FRAG = { 20, 4, 480, 2, 2, 1, 10 },
	TACTICAL_SMOKE = { 15, 3, 360, 2, 1, 1, 8 },
	TACTICAL_FIELD_SUPPLY = { 30, 6, 720, 3, 2, 1, 15 },
	VEHICLE_TANK_LICENSE = { 40, 8, 960, 4, 3, 2, 20 },
	VEHICLE_JET_LICENSE = { 60, 12, 1440, 6, 4, 2, 30 },
}
for _, row in result.Rows do
	local expected = expectedRows[row.ItemId]
	assert(expected ~= nil, "unexpected progression row: " .. row.ItemId)
	assert(
		row.Cost == expected[1]
			and row.ActiveStipends == expected[2]
			and row.ActiveSeconds == expected[3]
			and row.Eliminations == expected[4]
			and row.CentralCaptures == expected[5]
			and row.FinalBaseWins == expected[6]
			and row.ReserveStipends == expected[7],
		"progression row mismatch: " .. row.ItemId
	)
	assert(not row.ReservePurchasableThisRound, "reserve stipend can buy: " .. row.ItemId)
	expectedRows[row.ItemId] = nil
end
assert(next(expectedRows) == nil, "expected progression row missing")
assert(select(1, EconomyProgressionSpec.Validate(EconomySpec, ShopSpec)), "validator rejected production matrix")
assert(not EconomyProgressionSpec.Evaluate(false, ShopSpec).Valid, "invalid economy input accepted")

local noActiveIncome = clone(EconomySpec)
noActiveIncome.Events.ACTIVE_STIPEND.Credits = 0
assert(evaluate(noActiveIncome, ShopSpec).Code == "ECONOMY_INPUT_INVALID", "zero active income accepted")

local weakActiveRate = clone(EconomySpec)
weakActiveRate.Salary.IntervalSeconds = 150
assert(evaluate(weakActiveRate, ShopSpec).Code == "ACTIVE_RATE_NOT_DOMINANT", "weak active/reserve rate accepted")

local slowFirstShop = clone(ShopSpec)
slowFirstShop.Items.TACTICAL_SMOKE.Cost = 16
assert(evaluate(EconomySpec, slowFirstShop).Code == "FIRST_UPGRADE_TOO_SLOW", "slow first upgrade accepted")

local slowPermanentShop = clone(ShopSpec)
slowPermanentShop.Items.WEAPON_DMR52.Cost = 50
assert(evaluate(EconomySpec, slowPermanentShop).Code == "PERMANENT_PROGRESSION_TOO_SLOW", "slow permanent unlock accepted")

local slowPaidShop = clone(ShopSpec)
slowPaidShop.Items.VEHICLE_JET_LICENSE.Cost = 65
assert(evaluate(EconomySpec, slowPaidShop).Code == "PAID_PROGRESSION_TOO_SLOW", "slow paid item accepted")

local weakEliminationIncome = clone(EconomySpec)
weakEliminationIncome.Events.ELIMINATION.Credits = 9
assert(evaluate(weakEliminationIncome, ShopSpec).Code == "ELIMINATION_PROGRESSION_TOO_SLOW", "slow elimination path accepted")

local weakObjectiveIncome = clone(EconomySpec)
weakObjectiveIncome.Events.CENTRAL_CAPTURE.Credits = 14
assert(evaluate(weakObjectiveIncome, ShopSpec).Code == "OBJECTIVE_PROGRESSION_TOO_SLOW", "slow objective path accepted")

local weakVictoryIncome = clone(EconomySpec)
weakVictoryIncome.Events.BASE_CAPTURE.Credits = 10
weakVictoryIncome.Events.ROUND_WIN.Credits = 10
assert(evaluate(weakVictoryIncome, ShopSpec).Code == "VICTORY_PROGRESSION_TOO_SLOW", "slow victory path accepted")

local farmableReserve = clone(EconomySpec)
farmableReserve.ReserveStipend.MaxPerRound = 8
assert(evaluate(farmableReserve, ShopSpec).Code == "RESERVE_PURCHASES_ITEM", "farmable reserve path accepted")

local missingPaidItemShop = clone(ShopSpec)
missingPaidItemShop.Items.TACTICAL_FRAG = nil
table.remove(missingPaidItemShop.ItemOrder, table.find(missingPaidItemShop.ItemOrder, "TACTICAL_FRAG"))
assert(evaluate(EconomySpec, missingPaidItemShop).Code == "PAID_ITEM_COUNT_INVALID", "missing paid item accepted")

local wrongSlotMixShop = clone(ShopSpec)
wrongSlotMixShop.Items.TACTICAL_FRAG.Slot = "Weapon"
assert(evaluate(EconomySpec, wrongSlotMixShop).Code == "PAID_SLOT_COUNT_INVALID", "wrong paid slot mix accepted")

print(string.format(
	"ECONOMY_PROGRESSION_SPEC_OK rows=%d first=%ds permanent=%ds all=%ds kills=%d central=%d wins=%d rates=%d/%d reserve_cap=%d",
	result.RowCount,
	result.FirstUpgradeActiveSeconds,
	result.MaximumPermanentActiveSeconds,
	result.MaximumPaidActiveSeconds,
	result.MaximumEliminations,
	result.MaximumCentralCaptures,
	result.MaximumFinalBaseWins,
	result.ActiveHourlyCredits,
	result.ReserveHourlyCredits,
	result.ReserveRoundCredits
))
