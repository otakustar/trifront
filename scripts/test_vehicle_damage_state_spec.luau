local Spec = require("../src/shared/VehicleDamageStateSpec")
local VehicleAbilitySpec = require("../src/shared/VehicleAbilitySpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

check(Spec.Version == 1, "damage-state version mismatch")
check(#Spec.Order == 4, "damage-state count mismatch")
check(Spec.EffectEmitterCount == 3 and #Spec.EffectNames == 3, "damage effect budget mismatch")
check(Spec.Thresholds.DamagedAtOrBelow == 0.65, "damaged threshold mismatch")
check(Spec.Thresholds.CriticalAtOrBelow == 0.30, "critical threshold mismatch")

local expected = {
	HEALTHY = { Speed = 1, Turn = 1, Smoke = 0, Sparks = 0, Flame = 0 },
	DAMAGED = { Speed = 0.90, Turn = 0.92, Smoke = 8, Sparks = 2, Flame = 0 },
	CRITICAL = { Speed = 0.72, Turn = 0.78, Smoke = 20, Sparks = 6, Flame = 4 },
	DESTROYED = { Speed = 0, Turn = 0, Smoke = 0, Sparks = 0, Flame = 0 },
}
local seen = {}
for _, stateId in Spec.Order do
	local state = Spec.States[stateId]
	local values = expected[stateId]
	check(state ~= nil and values ~= nil, "damage state missing: " .. stateId)
	check(not seen[stateId], "duplicate damage state: " .. stateId)
	check(state.Id == stateId and state.DisplayName ~= "", "damage state identity mismatch: " .. stateId)
	check(state.SpeedMultiplier == values.Speed and state.TurnMultiplier == values.Turn, "damage mobility mismatch: " .. stateId)
	check(state.SmokeRate == values.Smoke and state.SparkRate == values.Sparks and state.FlameRate == values.Flame, "damage VFX mismatch: " .. stateId)
	check(state.SpeedMultiplier >= 0 and state.SpeedMultiplier <= 1, "damage speed multiplier outside bounds")
	check(state.TurnMultiplier >= 0 and state.TurnMultiplier <= 1, "damage turn multiplier outside bounds")
	seen[stateId] = true
end

local boundaries = {
	{ Health = 100, Max = 100, Id = "HEALTHY", Ratio = 1 },
	{ Health = 65.01, Max = 100, Id = "HEALTHY" },
	{ Health = 65, Max = 100, Id = "DAMAGED", Ratio = 0.65 },
	{ Health = 30.01, Max = 100, Id = "DAMAGED" },
	{ Health = 30, Max = 100, Id = "CRITICAL", Ratio = 0.30 },
	{ Health = 0.01, Max = 100, Id = "CRITICAL" },
	{ Health = 0, Max = 100, Id = "DESTROYED", Ratio = 0 },
	{ Health = 125, Max = 100, Id = "HEALTHY", Ratio = 1 },
}
for _, boundary in boundaries do
	local snapshot = Spec.Resolve(boundary.Health, boundary.Max)
	check(snapshot ~= nil and snapshot.Id == boundary.Id, "damage boundary mismatch: " .. tostring(boundary.Health))
	if boundary.Ratio ~= nil then
		check(math.abs(snapshot.HealthRatio - boundary.Ratio) <= 0.0001, "damage ratio mismatch")
	end
	check(snapshot.Health >= 0 and snapshot.Health <= snapshot.MaxHealth, "damage health clamp mismatch")
end

check(Spec.ResolveId(650, 1000) == "DAMAGED", "resolve id mismatch")
check(Spec.Resolve(-1, 100) == nil, "negative health accepted")
check(Spec.Resolve(10, 0) == nil, "zero max health accepted")
check(Spec.Resolve(0 / 0, 100) == nil, "NaN health accepted")
check(Spec.Resolve(10, math.huge) == nil, "infinite max health accepted")
check(Spec.EffectiveValue(100, 0.72) == 72, "effective value mismatch")
check(Spec.EffectiveValue(210, 0.9) == 189, "jet effective value mismatch")
check(Spec.EffectiveValue(-1, 1) == nil, "negative base accepted")
check(Spec.EffectiveValue(100, 1.01) == nil, "beneficial damage multiplier accepted")

local healthy = Spec.Resolve(100, 100)
local damaged = Spec.Resolve(65, 100)
local critical = Spec.Resolve(30, 100)
check(healthy.SpeedMultiplier > damaged.SpeedMultiplier and damaged.SpeedMultiplier > critical.SpeedMultiplier, "damage speed is not monotonic")
check(healthy.TurnMultiplier > damaged.TurnMultiplier and damaged.TurnMultiplier > critical.TurnMultiplier, "damage turn is not monotonic")
check(critical.SmokeRate > damaged.SmokeRate and critical.FlameRate > damaged.FlameRate, "critical VFX is not stronger")
local criticalJetBase = Spec.EffectiveValue(210, critical.SpeedMultiplier)
local criticalBoostCap = VehicleAbilitySpec.EffectiveJetMaxSpeed(criticalJetBase, 10, 15)
check(math.abs(criticalBoostCap - 210 * 0.72 * 1.28) <= 0.0001, "critical jet/afterburner composition mismatch")

print(string.format(
	"VEHICLE_DAMAGE_STATE_SPEC_OK cases=%d states=%d thresholds=%.2f/%.2f emitters=%d",
	cases,
	#Spec.Order,
	Spec.Thresholds.DamagedAtOrBelow,
	Spec.Thresholds.CriticalAtOrBelow,
	Spec.EffectEmitterCount
))
