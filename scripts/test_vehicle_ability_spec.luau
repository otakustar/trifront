local Spec = require("../src/shared/VehicleAbilitySpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

check(Spec.Version == 1, "vehicle ability version mismatch")
check(Spec.RemoteName == "VehicleAbility" and Spec.ActionId == "TACTICAL", "vehicle ability ingress mismatch")
check(Spec.SmokeModelName == "TriFrontTankSmoke", "tank smoke model name mismatch")
check(#Spec.AbilityOrder == 2, "vehicle ability count mismatch")
check(#Spec.SmokeOffsets == Spec.SmokePartBudget and Spec.SmokePartBudget == 5, "tank smoke budget mismatch")

local tank = Spec.Resolve("Tank")
local jet = Spec.Resolve("Jet")
check(tank and tank.Id == "TANK_SMOKE" and tank.ActiveSeconds == 8 and tank.CooldownSeconds == 24, "tank smoke contract mismatch")
check(jet and jet.Id == "JET_AFTERBURNER" and jet.ActiveSeconds == 5 and jet.CooldownSeconds == 18, "jet afterburner contract mismatch")
check(jet and jet.SpeedMultiplier == 1.28, "jet afterburner multiplier mismatch")
check(Spec.Resolve("Hovercraft") == nil and Spec.Resolve(5) == nil, "unknown vehicle ability accepted")

local activeUntil, cooldownEndsAt = Spec.ActivationWindow("Tank", 100, 1)
check(activeUntil == 108 and cooldownEndsAt == 124, "production tank timing window mismatch")
local testActiveUntil, testCooldownEndsAt = Spec.ActivationWindow("Jet", 20, 0.1)
check(math.abs((testActiveUntil or 0) - 20.5) < 0.0001 and math.abs((testCooldownEndsAt or 0) - 21.8) < 0.0001, "scaled jet timing window mismatch")
local invalidActiveUntil, invalidCooldownEndsAt = Spec.ActivationWindow("Tank", 0 / 0, 1)
check(invalidActiveUntil == nil and invalidCooldownEndsAt == nil, "invalid activation time accepted")

local ready = Spec.Evaluate("Tank", 100, 0, 0, true, true, true)
check(ready.CanActivate and ready.Code == "READY" and not ready.Active, "ready ability rejected")
local active = Spec.Evaluate("Tank", 102, 108, 124, true, true, true)
check(not active.CanActivate and active.Code == "ABILITY_ACTIVE" and active.ActiveRemaining == 6 and active.CooldownRemaining == 22, "active ability state mismatch")
local cooldown = Spec.Evaluate("Tank", 110, 108, 124, true, true, true)
check(not cooldown.CanActivate and cooldown.Code == "ABILITY_COOLDOWN" and not cooldown.Active and cooldown.CooldownRemaining == 14, "ability cooldown state mismatch")
check(Spec.Evaluate("Tank", 125, 108, 124, true, true, true).CanActivate, "expired cooldown stayed locked")
check(Spec.Evaluate("Tank", 100, 0, 0, false, true, true).Code == "ROUND_INACTIVE", "inactive round accepted")
check(Spec.Evaluate("Tank", 100, 0, 0, true, false, true).Code == "VEHICLE_INACTIVE", "destroyed vehicle accepted")
check(Spec.Evaluate("Tank", 100, 0, 0, true, true, false).Code == "DRIVER_REQUIRED", "non-driver accepted")
check(Spec.Evaluate("Tank", 0 / 0, 0, 0, true, true, true).Code == "INVALID_TIME", "invalid state time accepted")

check(Spec.EffectiveJetMaxSpeed(210, 10, 9) == 210, "inactive jet speed cap mismatch")
check(math.abs(Spec.EffectiveJetMaxSpeed(210, 10, 11) - 268.8) < 0.0001, "afterburner speed cap mismatch")
check(Spec.EffectiveJetMaxSpeed(-5, 10, 11) == 0 and Spec.EffectiveJetMaxSpeed(0 / 0, 10, 11) == 0, "invalid base speed accepted")

local seenOffsets = {}
for _, offset in Spec.SmokeOffsets do
	check(#offset == 3 and offset[2] >= 0, "invalid smoke offset")
	local key = table.concat(offset, ":")
	check(not seenOffsets[key], "duplicate smoke offset")
	seenOffsets[key] = true
end

print(string.format(
	"VEHICLE_ABILITY_SPEC_OK cases=%d abilities=%d smoke_parts=%d tank=%d/%d jet=%d/%d boost=%.2f",
	cases,
	#Spec.AbilityOrder,
	Spec.SmokePartBudget,
	tank.ActiveSeconds,
	tank.CooldownSeconds,
	jet.ActiveSeconds,
	jet.CooldownSeconds,
	jet.SpeedMultiplier
))
