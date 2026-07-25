local Spec = require("../src/shared/InfantryMovementSpec")
local InfantryLoadoutSpec = require("../src/shared/InfantryLoadoutSpec")
local ShopSpec = require("../src/shared/ShopSpec")

local function close(actual, expected)
	return math.abs(actual - expected) <= 0.0001
end

assert(Spec.Version == 1, "movement version mismatch")
assert(Spec.DefaultState == "WALK", "movement default mismatch")
assert(#Spec.StateOrder == 2 and Spec.StateOrder[2] == "SPRINT", "movement states mismatch")
assert(Spec.NormalizeState("SPRINT") == "SPRINT", "sprint normalization failed")
assert(Spec.NormalizeState("FLY") == "WALK", "unknown state failed closed")
assert(Spec.IsCancelReason("FIRE") and Spec.IsCancelReason("REVIVE"), "cancel rules missing")
assert(not Spec.IsCancelReason("CLIENT_SPEED"), "unknown cancel reason accepted")

local expectedSpeeds = {
	{ 18, "WALK", 18 },
	{ 18, "SPRINT", 23.4 },
	{ 16.5, "SPRINT", 21.45 },
	{ 17.5, "SPRINT", 22.75 },
	{ 16.56, "SPRINT", 21.528 },
}
for _, case in expectedSpeeds do
	local speed = Spec.ResolveEffectiveWalkSpeed(case[1], case[2])
	assert(speed and close(speed, case[3]), "class/armor-relative sprint speed mismatch")
end
local resolvedProfileCount = 0
for _, loadout in InfantryLoadoutSpec.Loadouts do
	for _, armorId in { "ARMOR_STANDARD", "ARMOR_REINFORCED" } do
		local profile = ShopSpec.ResolvePlayerProfile(loadout.Player, armorId)
		local sprintSpeed = Spec.ResolveEffectiveWalkSpeed(profile.WalkSpeed, "SPRINT")
		assert(sprintSpeed and close(sprintSpeed, loadout.Player.WalkSpeed * profile.ArmorWalkSpeedMultiplier * 1.3), "resolved loadout/armor sprint mismatch")
		resolvedProfileCount += 1
	end
end
assert(resolvedProfileCount == 6, "resolved movement profile count mismatch")
assert(Spec.ResolveEffectiveWalkSpeed(0 / 0, "SPRINT") == nil, "NaN speed accepted")
assert(Spec.ResolveEffectiveWalkSpeed(math.huge, "SPRINT") == nil, "infinite speed accepted")
assert(Spec.ResolveEffectiveWalkSpeed(0, "SPRINT") == nil, "zero base speed accepted")
assert(Spec.ResolveEffectiveWalkSpeed(41, "SPRINT") == nil, "excessive base speed accepted")

local allowed = {
	RoundActive = true,
	Infantry = true,
	Alive = true,
	Downed = false,
	Seated = false,
	Reloading = false,
	MovementMagnitude = 1,
	ForwardIntent = Spec.MinimumForwardIntent,
}
assert(Spec.CanSprint(allowed), "valid sprint rejected")
assert(Spec.ResolveState(true, allowed) == "SPRINT", "valid desired sprint did not engage")
assert(Spec.ResolveState(false, allowed) == "WALK", "released sprint did not walk")
for _, key in { "RoundActive", "Infantry", "Alive" } do
	local denied = table.clone(allowed)
	denied[key] = false
	assert(Spec.ResolveState(true, denied) == "WALK", key .. " cancel precedence failed")
end
for _, key in { "Downed", "Seated", "Reloading" } do
	local denied = table.clone(allowed)
	denied[key] = true
	assert(Spec.ResolveState(true, denied) == "WALK", key .. " cancel precedence failed")
end
local sideways = table.clone(allowed)
sideways.ForwardIntent = Spec.MinimumForwardIntent - 0.001
assert(not Spec.CanSprint(sideways), "insufficient forward intent accepted")
local stopped = table.clone(allowed)
stopped.MovementMagnitude = Spec.MinimumForwardIntent - 0.001
assert(not Spec.CanSprint(stopped), "insufficient movement accepted")
local invalid = table.clone(allowed)
invalid.ForwardIntent = 0 / 0
assert(not Spec.CanSprint(invalid), "NaN forward intent accepted")

assert(not Spec.TouchShouldSprint(false, 1, 1, Spec.TouchEngageSeconds - 0.01), "touch sprint engaged too early")
assert(Spec.TouchShouldSprint(false, Spec.TouchEngageMagnitude, 1, Spec.TouchEngageSeconds), "touch sprint did not engage")
assert(Spec.TouchShouldSprint(true, Spec.TouchReleaseMagnitude, 1, 0), "touch hysteresis did not hold")
assert(not Spec.TouchShouldSprint(true, Spec.TouchReleaseMagnitude - 0.01, 1, 0), "touch sprint did not release")
assert(not Spec.TouchShouldSprint(true, 1, Spec.MinimumForwardIntent - 0.01, 0), "touch sideways motion stayed sprinting")
assert(not Spec.TouchShouldSprint(false, 0 / 0, 1, 1), "touch NaN accepted")

print(string.format(
	"INFANTRY_MOVEMENT_SPEC_OK version=%d multiplier=%.2f forward=%.2f touch=%.2f/%.2f",
	Spec.Version,
	Spec.SprintMultiplier,
	Spec.MinimumForwardIntent,
	Spec.TouchEngageMagnitude,
	Spec.TouchReleaseMagnitude
))
