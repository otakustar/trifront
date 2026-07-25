local EconomySpec = require("../src/shared/EconomySpec")
local EconomyLedger = require("../src/shared/EconomyLedger")
local FrontlineDirectiveSpec = require("../src/shared/FrontlineDirectiveSpec")
local ShopSpec = require("../src/shared/ShopSpec")
local economyEvents = EconomySpec.Events :: any

local function nonNegativeInteger(value)
	return typeof(value) == "number"
		and value == value
		and math.abs(value) < math.huge
		and value >= 0
		and value == math.floor(value)
end

assert(nonNegativeInteger(EconomySpec.StartingCredits), "starting credits must be a non-negative integer")
assert(EconomySpec.Salary.IntervalSeconds >= 60, "salary interval is too short")
assert(EconomySpec.Salary.ActivityGraceSeconds < EconomySpec.Salary.IntervalSeconds, "activity grace must not sustain a full salary cycle")
assert(EconomySpec.Salary.SampleSeconds > 0, "salary sample interval must be positive")
assert(EconomySpec.Activity.Version == 1, "salary activity version mismatch")
assert(EconomySpec.Activity.MovementEligible == false, "movement must not authorize active salary")
assert(EconomySpec.Activity.RoundRewardRequiresTrustedActivity == true, "movement-only victory reward remained enabled")
assert(EconomySpec.Activity.TelemetryIntervalSeconds >= 1, "salary activity telemetry is too noisy")
assert(EconomySpec.OpponentContribution.Version == 1, "opponent contribution version mismatch")
assert(EconomySpec.OpponentContribution.Scope == "ATTACKER_VICTIM_ROUND", "opponent contribution scope mismatch")
assert(EconomySpec.OpponentContribution.SuppressionMode == "ECONOMY_ONLY", "anti-farm changed combat results")
assert(EconomySpec.OpponentContribution.WindowSeconds == 120, "opponent contribution window mismatch")
assert(EconomySpec.OpponentContribution.MaxRewardedEliminations == 2, "rewarded elimination pair cap mismatch")
assert(EconomySpec.OpponentContribution.MaxTrustedDamage == 250, "trusted pair damage cap mismatch")

local pair = EconomySpec.ResolveOpponentContribution(-1, 0, 0, 100, "DAMAGE", 100)
assert(pair.Accepted and pair.Reset and pair.Code == "DAMAGE_ACCEPTED", "first pair damage rejected")
pair = EconomySpec.ResolveOpponentContribution(
	pair.WindowStartedAt,
	pair.RewardedEliminations,
	pair.TrustedDamage,
	101,
	"DAMAGE",
	150
)
assert(pair.Accepted and pair.TrustedDamage == 250 and pair.RemainingDamage == 0, "pair damage cap did not fill")
local suppressedDamage = EconomySpec.ResolveOpponentContribution(
	pair.WindowStartedAt,
	pair.RewardedEliminations,
	pair.TrustedDamage,
	102,
	"DAMAGE",
	1
)
assert(not suppressedDamage.Accepted and suppressedDamage.Code == "DAMAGE_SUPPRESSED", "excess pair damage stayed trusted")
local firstPairElimination = EconomySpec.ResolveOpponentContribution(
	pair.WindowStartedAt,
	pair.RewardedEliminations,
	pair.TrustedDamage,
	103,
	"ELIMINATION",
	0
)
local secondPairElimination = EconomySpec.ResolveOpponentContribution(
	firstPairElimination.WindowStartedAt,
	firstPairElimination.RewardedEliminations,
	firstPairElimination.TrustedDamage,
	104,
	"ELIMINATION",
	0
)
local thirdPairElimination = EconomySpec.ResolveOpponentContribution(
	secondPairElimination.WindowStartedAt,
	secondPairElimination.RewardedEliminations,
	secondPairElimination.TrustedDamage,
	105,
	"ELIMINATION",
	0
)
assert(firstPairElimination.Accepted and secondPairElimination.Accepted, "first two pair eliminations were not rewarded")
assert(
	not thirdPairElimination.Accepted and thirdPairElimination.Code == "ELIMINATION_SUPPRESSED",
	"third pair elimination remained reward eligible"
)
local expiredPair = EconomySpec.ResolveOpponentContribution(
	secondPairElimination.WindowStartedAt,
	secondPairElimination.RewardedEliminations,
	secondPairElimination.TrustedDamage,
	220,
	"ELIMINATION",
	0
)
assert(
	expiredPair.Accepted and expiredPair.Reset and expiredPair.RewardedEliminations == 1 and expiredPair.TrustedDamage == 0,
	"expired pair window did not restore one reward"
)
local invalidPair = EconomySpec.ResolveOpponentContribution(100, 1, 20, 99, "ELIMINATION", 0)
assert(not invalidPair.Accepted and invalidPair.Code == "INVALID", "backward pair time accepted")

local expectedActivitySources = {
	"DAMAGE",
	"FIELD_SUPPLY",
	"SPOT_ASSIST",
	"ELIMINATION",
	"REVIVE",
	"VEHICLE_DESTROY",
	"CAPTURE_PROGRESS",
	"CAPTURE_COMPLETE",
}
assert(#EconomySpec.Activity.TrustedSourceOrder == #expectedActivitySources, "trusted activity source count mismatch")
local activitySources = {}
for index, source in EconomySpec.Activity.TrustedSourceOrder do
	assert(source == expectedActivitySources[index], "trusted activity source order mismatch")
	assert(EconomySpec.IsTrustedActivitySource(source), "trusted activity source rejected: " .. source)
	assert(not activitySources[source], "duplicate trusted activity source: " .. source)
	activitySources[source] = true
end
for _, source in { "INFANTRY_MOVEMENT", "VEHICLE_ENTER", "VEHICLE_ABILITY", "VEHICLE_TRAVEL", "", 1, {}, nil } do
	assert(not EconomySpec.IsTrustedActivitySource(source), "unsafe activity source accepted: " .. tostring(source))
end

local grace = EconomySpec.Salary.ActivityGraceSeconds
assert(EconomySpec.ResolveSalaryStatus(true, false, true, "DAMAGE", 0, grace) == "EARNING", "fresh trusted activity did not earn")
assert(EconomySpec.ResolveSalaryStatus(true, false, true, "CAPTURE_PROGRESS", grace, grace) == "EARNING", "grace boundary rejected")
assert(EconomySpec.ResolveSalaryStatus(true, false, true, "DAMAGE", grace + 0.01, grace) == "AFK", "expired activity kept earning")
assert(EconomySpec.ResolveSalaryStatus(true, false, true, "INFANTRY_MOVEMENT", 0, grace) == "AFK", "movement authorized salary")
assert(EconomySpec.ResolveSalaryStatus(true, false, true, "VEHICLE_ABILITY", 0, grace) == "AFK", "vehicle ability authorized salary")
assert(EconomySpec.ResolveSalaryStatus(true, false, false, "DAMAGE", 0, grace) == "AFK", "dead player earned salary")
assert(EconomySpec.ResolveSalaryStatus(true, false, true, "DAMAGE", -1, grace) == "AFK", "negative activity age accepted")
assert(EconomySpec.ResolveSalaryStatus(true, false, true, "DAMAGE", math.huge, grace) == "AFK", "infinite activity age accepted")
assert(EconomySpec.ResolveSalaryStatus(true, true, true, "DAMAGE", 0, grace) == "ROUND_PAUSED", "salary pause did not win")
assert(EconomySpec.ResolveSalaryStatus(false, false, true, "DAMAGE", 0, grace) == "ROUND_PAUSED", "inactive round did not pause salary")
assert(EconomySpec.ReserveStipend.IntervalSeconds >= 300, "reserve stipend interval is too farmable")
assert(EconomySpec.ReserveStipend.MaxPerRound == 3, "reserve stipend cap mismatch")
assert(EconomySpec.Events.RESERVE_STIPEND.Credits < EconomySpec.Events.ACTIVE_STIPEND.Credits, "AFK income must remain below active income")
assert(EconomySpec.CanGrantReserveStipend(0), "first reserve stipend rejected")
assert(EconomySpec.CanGrantReserveStipend(2), "last allowed reserve stipend rejected")
assert(not EconomySpec.CanGrantReserveStipend(3), "reserve stipend cap bypassed")
assert(not EconomySpec.CanGrantReserveStipend(-1), "negative reserve count accepted")
assert(not EconomySpec.CanGrantReserveStipend(1.5), "fractional reserve count accepted")
assert(EconomySpec.FieldSupplyRewardCapPerDeployment == 3, "field supply reward cap mismatch")
assert(EconomySpec.CanGrantFieldSupplyReward(0), "first field supply reward rejected")
assert(EconomySpec.CanGrantFieldSupplyReward(2), "last allowed field supply reward rejected")
assert(not EconomySpec.CanGrantFieldSupplyReward(3), "field supply reward cap bypassed")
assert(not EconomySpec.CanGrantFieldSupplyReward(-1), "negative field supply reward count accepted")
assert(not EconomySpec.CanGrantFieldSupplyReward(1.5), "fractional field supply reward count accepted")
assert(
	EconomySpec.Events.FIELD_SUPPLY.Credits * EconomySpec.FieldSupplyRewardCapPerDeployment
		<= EconomySpec.Events.CENTRAL_CAPTURE.Credits,
	"one supply deployment can out-earn a central capture"
)

local eventIds = {}
local counters = {}
for _, eventId in EconomySpec.EventOrder do
	local reward = economyEvents[eventId]
	assert(reward ~= nil, "missing economy event: " .. eventId)
	assert(reward.Id == eventId, "economy event id mismatch: " .. eventId)
	assert(not eventIds[eventId], "duplicate economy event: " .. eventId)
	assert(nonNegativeInteger(reward.Score), "event score must be a non-negative integer: " .. eventId)
	assert(nonNegativeInteger(reward.Credits), "event credits must be a non-negative integer: " .. eventId)
	assert(typeof(reward.CounterAttribute) == "string" and reward.CounterAttribute ~= "", "event counter missing: " .. eventId)
	assert(not counters[reward.CounterAttribute], "duplicate event counter: " .. reward.CounterAttribute)
	eventIds[eventId] = true
	counters[reward.CounterAttribute] = true
end
assert(#EconomySpec.EventOrder == 11, "economy event count mismatch")
assert(EconomySpec.VehicleDestroyEventByType.Tank == "TANK_DESTROY", "tank reward mapping mismatch")
assert(EconomySpec.VehicleDestroyEventByType.Jet == "JET_DESTROY", "jet reward mapping mismatch")
local occupiedTankRewardCredits =
	EconomySpec.Events.ELIMINATION.Credits + EconomySpec.Events.TANK_DESTROY.Credits
assert(
	EconomySpec.Events.ELIMINATION.Credits == 10
		and EconomySpec.Events.TANK_DESTROY.Credits == 10
		and occupiedTankRewardCredits == 20,
	"occupied tank reward-share candidate mismatch"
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
	EconomySpec.Events.SPOT_ASSIST.Score == 40
		and EconomySpec.Events.SPOT_ASSIST.Credits == 4
		and EconomySpec.Events.SPOT_ASSIST.CounterAttribute == "SpotAssists",
	"spot assist reward mismatch"
)
assert(
	EconomySpec.Events.FIELD_SUPPLY.Score == 50
		and EconomySpec.Events.FIELD_SUPPLY.Credits == 5
		and EconomySpec.Events.FIELD_SUPPLY.CounterAttribute == "FieldSupplies",
	"field supply reward mismatch"
)

local ledger = EconomyLedger.new(EconomySpec.StartingCredits)
assert(ledger:SetCredits(20), "persisted credits load failed")
assert(not ledger:SetCredits(-1), "negative persisted credits were accepted")
assert(ledger:Grant("kill:1", economyEvents.ELIMINATION), "first elimination grant failed")
assert(not ledger:Grant("kill:1", economyEvents.ELIMINATION), "duplicate elimination grant was accepted")
ledger:AddKill()
ledger:AddDeath()
assert(ledger:Grant("salary:1", economyEvents.ACTIVE_STIPEND), "salary grant failed")
assert(ledger:Grant("reserve:1", economyEvents.RESERVE_STIPEND), "reserve stipend grant failed")
local afterGrants = ledger:Snapshot()
assert(afterGrants.RoundScore == 100 and afterGrants.SessionScore == 100, "score ledger mismatch")
assert(afterGrants.Credits == 37, "credit ledger mismatch")
assert(afterGrants.Kills == 1 and afterGrants.Deaths == 1, "K/D ledger mismatch")
assert(afterGrants.Counters.Eliminations == 1 and afterGrants.Counters.Stipends == 1 and afterGrants.Counters.ReserveStipends == 1, "counter ledger mismatch")
assert(ledger:Grant("directive:1", FrontlineDirectiveSpec.Reward :: any), "directive reward grant failed")
assert(not ledger:Grant("directive:1", FrontlineDirectiveSpec.Reward :: any), "duplicate directive reward was accepted")
local afterDirective = ledger:Snapshot()
assert(afterDirective.RoundScore == 200 and afterDirective.SessionScore == 200, "directive score reward mismatch")
assert(afterDirective.Credits == 37, "directive reward changed credits")
assert(afterDirective.Counters.DirectivesCompleted == 1, "directive completion counter mismatch")
assert(ledger:SetCredits(40), "persisted balance replacement failed")
local afterPersistedBalance = ledger:Snapshot()
assert(afterPersistedBalance.RoundScore == 200 and afterPersistedBalance.SessionScore == 200, "balance hydration changed score")
assert(afterPersistedBalance.Kills == 1 and afterPersistedBalance.Deaths == 1, "balance hydration changed K/D")
assert(ledger:Spend("shop:smoke", 5), "valid shop spend failed")
assert(not ledger:Spend("shop:smoke", 5), "duplicate shop spend was accepted")
assert(not ledger:Spend("shop:too-expensive", 999), "insufficient-credit spend was accepted")
ledger:ResetRound()
local final = ledger:Snapshot()
assert(final.RoundScore == 0, "round score did not reset")
assert(final.SessionScore == 200 and final.Credits == 35, "session values changed during round reset")

print(string.format(
	"ECONOMY_SPEC_OK events=%d tank=C%d+kill/C%d final=C%d+C%d/C%d active=%ds/C%d activity=v%d/%d movement=%s pair=v%d/%ds/%d/%.0f reserve=%ds/C%d/cap%d directive=%d/%d ledger=pass",
	#EconomySpec.EventOrder,
	EconomySpec.Events.TANK_DESTROY.Credits,
	occupiedTankRewardCredits,
	EconomySpec.Events.BASE_CAPTURE.Credits,
	EconomySpec.Events.ROUND_WIN.Credits,
	finalBaseWinPayoutCredits,
	EconomySpec.Salary.IntervalSeconds,
	EconomySpec.Events.ACTIVE_STIPEND.Credits,
	EconomySpec.Activity.Version,
	#EconomySpec.Activity.TrustedSourceOrder,
	tostring(EconomySpec.Activity.MovementEligible),
	EconomySpec.OpponentContribution.Version,
	EconomySpec.OpponentContribution.WindowSeconds,
	EconomySpec.OpponentContribution.MaxRewardedEliminations,
	EconomySpec.OpponentContribution.MaxTrustedDamage,
	EconomySpec.ReserveStipend.IntervalSeconds,
	EconomySpec.Events.RESERVE_STIPEND.Credits,
	EconomySpec.ReserveStipend.MaxPerRound,
	FrontlineDirectiveSpec.Reward.Score,
	FrontlineDirectiveSpec.Reward.Credits
))
