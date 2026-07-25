local Spec = require("../src/shared/InfantryCameraSpec")

assert(Spec.Version == 1, "camera spec version mismatch")
assert(Spec.DefaultMode == "FIRST_PERSON", "camera default mode mismatch")
assert(#Spec.ModeOrder == 2, "camera mode count mismatch")
assert(Spec.NormalizeMode("FIRST_PERSON") == "FIRST_PERSON", "first-person normalization failed")
assert(Spec.NormalizeMode("THIRD_PERSON") == "THIRD_PERSON", "third-person normalization failed")
assert(Spec.NormalizeMode("INVALID") == "FIRST_PERSON", "camera fallback failed")
assert(Spec.NextMode("FIRST_PERSON") == "THIRD_PERSON", "first-to-third toggle failed")
assert(Spec.NextMode("THIRD_PERSON") == "FIRST_PERSON", "third-to-first toggle failed")

local first = Spec.Resolve("FIRST_PERSON")
assert(first.LockFirstPerson == true, "first-person lock mismatch")
assert(first.ShowViewmodel == true, "first-person viewmodel mismatch")
assert(first.MinZoomDistance == 0.5 and first.MaxZoomDistance == 0.5, "first-person zoom mismatch")

local third = Spec.Resolve("THIRD_PERSON")
assert(third.LockFirstPerson == false, "third-person lock mismatch")
assert(third.ShowViewmodel == false, "third-person viewmodel mismatch")
assert(third.MinZoomDistance == 6, "third-person minimum zoom mismatch")
assert(third.MaxZoomDistance == 14, "third-person maximum zoom mismatch")
assert(third.MinZoomDistance < third.MaxZoomDistance, "third-person zoom range invalid")

assert(Spec.CanToggle(true, true, true, false, false), "valid camera toggle rejected")
assert(not Spec.CanToggle(false, true, true, false, false), "inactive-round camera toggle accepted")
assert(not Spec.CanToggle(true, false, true, false, false), "vehicle camera toggle accepted")
assert(not Spec.CanToggle(true, true, false, false, false), "dead camera toggle accepted")
assert(not Spec.CanToggle(true, true, true, true, false), "menu camera toggle accepted")
assert(not Spec.CanToggle(true, true, true, false, true), "downed camera toggle accepted")

print(string.format(
	"INFANTRY_CAMERA_SPEC_OK version=%d modes=%d default=%s third=%.1f-%.1f",
	Spec.Version,
	#Spec.ModeOrder,
	Spec.DefaultMode,
	third.MinZoomDistance,
	third.MaxZoomDistance
))
