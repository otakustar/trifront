local Spec = require("../src/shared/HapticFeedbackSpec")

assert(Spec.Version == 1, "haptic version mismatch")
assert(Spec.Mode == "GAMEPAD_HAPTIC_EFFECT_V1", "haptic mode mismatch")
assert(Spec.ApiClass == "HapticEffect", "haptic API class mismatch")
assert(Spec.MaxActiveEffects == 4, "haptic active cap mismatch")
assert(#Spec.EventOrder == 10, "haptic event count mismatch")

local catalogReady, catalogCode = Spec.ValidateCatalog()
assert(catalogReady and catalogCode == "READY", "haptic catalog invalid")

for _, eventId in Spec.EventOrder do
	local definition = Spec.Resolve(eventId)
	assert(definition ~= nil and definition.Id == eventId, "haptic event missing: " .. eventId)
	assert(definition.CooldownSeconds >= 0, "haptic cooldown invalid: " .. eventId)
	assert(definition.LifetimeSeconds > 0, "haptic lifetime invalid: " .. eventId)
	assert(
		(definition.Spatial and definition.Radius > 0)
			or (not definition.Spatial and definition.Radius == 0),
		"haptic spatial contract invalid: " .. eventId
	)
end

assert(Spec.ShotEventId("AR27") == "LOCAL_RIFLE_SHOT", "rifle haptic mapping mismatch")
assert(Spec.ShotEventId("Tank") == "LOCAL_TANK_SHOT", "tank haptic mapping mismatch")
assert(Spec.ShotEventId("Jet") == "LOCAL_JET_SHOT", "jet haptic mapping mismatch")
assert(Spec.ShotEventId("") == nil and Spec.ShotEventId(nil) == nil, "invalid shot haptic accepted")
assert(Spec.AudioEventId("FRAG_EXPLOSION") == "FRAG_EXPLOSION", "frag haptic mapping mismatch")
assert(Spec.AudioEventId("VEHICLE_EXPLOSION") == "VEHICLE_EXPLOSION", "vehicle haptic mapping mismatch")
assert(Spec.AudioEventId("REVIVE_COMPLETE") == "REVIVE_COMPLETE", "revive haptic mapping mismatch")
assert(Spec.AudioEventId("BASE_CAPTURE") == "BASE_CAPTURE", "capture haptic mapping mismatch")
assert(Spec.AudioEventId("RIFLE_SHOT") == nil, "remote rifle audio incorrectly mapped")

local accepted = Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "GAMEPAD", 10, nil, 0)
assert(
	accepted.Accepted
		and accepted.Code == "ACCEPTED"
		and accepted.EffectType == "GameplayCollision"
		and accepted.EventId == "LOCAL_RIFLE_SHOT",
	"valid gamepad haptic rejected"
)

local cooldown = Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "GAMEPAD", 10.05, 10, 0)
assert(
	not cooldown.Accepted
		and cooldown.Code == "COOLDOWN"
		and math.abs(cooldown.CooldownRemaining - 0.06) < 0.000001,
	"haptic cooldown not enforced"
)
assert(
	Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "GAMEPAD", 10.11, 10, 0).Accepted,
	"haptic cooldown boundary rejected"
)

local disabled = Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "TOUCH", 10, nil, 0)
assert(not disabled.Accepted and disabled.Code == "MODE_DISABLED", "touch haptic mode accepted")
assert(
	Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "KEYBOARD_MOUSE", 10, nil, 0).Code == "MODE_DISABLED",
	"keyboard haptic mode accepted"
)
assert(
	Spec.ResolveRequest("UNKNOWN", "GAMEPAD", 10, nil, 0).Code == "UNKNOWN_EVENT",
	"unknown haptic event accepted"
)
assert(
	Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "GAMEPAD", 0 / 0, nil, 0).Code == "INVALID_TIME",
	"nan haptic time accepted"
)
assert(
	Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "GAMEPAD", 9, 10, 0).Code == "INVALID_TIME",
	"reversed haptic time accepted"
)
assert(
	Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "GAMEPAD", 10, nil, 4).Code == "ACTIVE_CAP",
	"haptic active cap not enforced"
)
assert(
	Spec.ResolveRequest("LOCAL_RIFLE_SHOT", "GAMEPAD", 10, nil, -1).Code == "ACTIVE_CAP",
	"invalid haptic active count did not fail closed"
)

local frag = Spec.ResolveRequest("FRAG_EXPLOSION", "GAMEPAD", 20, nil, 1)
assert(
	frag.Accepted
		and frag.Spatial
		and frag.Radius == 220
		and frag.EffectType == "GameplayExplosion",
	"spatial frag haptic contract mismatch"
)
local vehicle = Spec.Resolve("VEHICLE_EXPLOSION")
assert(
	vehicle and vehicle.Spatial and vehicle.Radius == 420 and vehicle.CooldownSeconds == 0.6,
	"vehicle explosion haptic bounds mismatch"
)

print(string.format(
	"HAPTIC_FEEDBACK_SPEC_OK version=%d events=%d mode=%s api=%s cap=%d",
	Spec.Version,
	#Spec.EventOrder,
	Spec.Mode,
	Spec.ApiClass,
	Spec.MaxActiveEffects
))
