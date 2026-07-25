local Spec = require("../src/shared/CombatIntegritySpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

check(Spec.Version == 1, "combat integrity version mismatch")
check(Spec.CanAct("Active", 100, false), "healthy active player rejected")
check(Spec.CanAct("Active", 1, nil), "unset downed attribute rejected")
check(not Spec.CanAct("Victory", 100, false), "victory combat accepted")
check(not Spec.CanAct("Resetting", 100, false), "reset combat accepted")
check(not Spec.CanAct("Active", 0, false), "dead player action accepted")
check(not Spec.CanAct("Active", 1, true), "downed player action accepted")
check(not Spec.CanAct("Active", 0 / 0, false), "NaN health accepted")
check(not Spec.CanAct("Active", math.huge, false), "infinite health accepted")

check(Spec.SafeLaunchDistance(2, nil) == 2, "clear launch distance changed")
check(math.abs(Spec.SafeLaunchDistance(2, 0.5) - 0.42) < 0.0001, "near wall launch was not clamped")
check(Spec.SafeLaunchDistance(2, 3) == 2, "distant obstruction shortened launch")
check(Spec.SafeLaunchDistance(2, 0.01) == 0, "surface padding crossed obstruction")
check(Spec.SafeLaunchDistance(-1, nil) == 0, "negative desired distance accepted")
check(Spec.SafeLaunchDistance(2, 0 / 0) == 0, "NaN obstruction accepted")

local seenBodies = {}
for _, itemId in Spec.ProjectileBodyOrder do
	local body = Spec.ResolveProjectileBody(itemId)
	check(body ~= nil, "projectile body missing: " .. itemId)
	assert(body)
	check(body.Shape == "Sphere" or body.Shape == "Block", "projectile body shape invalid: " .. itemId)
	check(#body.Size == 3 and body.Size[1] > 0 and body.Size[2] > 0 and body.Size[3] > 0, "projectile body size invalid: " .. itemId)
	check(not seenBodies[itemId], "duplicate projectile body: " .. itemId)
	seenBodies[itemId] = true
end
check(Spec.ResolveProjectileBody("UNKNOWN") == nil, "unknown projectile body accepted")

check(Spec.IsValidUserId(42), "normal user id rejected")
check(Spec.IsValidUserId(-42), "Studio user id rejected")
check(not Spec.IsValidUserId(0), "zero user id accepted")
check(not Spec.IsValidUserId(1.5), "fractional user id accepted")
check(not Spec.IsValidUserId(math.huge), "infinite user id accepted")
check(not Spec.IsValidUserId(9007199254740992), "unsafe integer user id accepted")

print(string.format(
	"COMBAT_INTEGRITY_SPEC_OK cases=%d bodies=%d rifle=%.2f throwable=%.2f padding=%.2f",
	cases,
	#Spec.ProjectileBodyOrder,
	Spec.RifleVisualOffset,
	Spec.ThrowableSpawnOffset,
	Spec.SurfacePadding
))
