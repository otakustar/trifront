local Spec = require("../src/shared/InfantryAimSpec")

assert(Spec.Version == 1, "infantry aim version mismatch")
assert(Spec.HipFieldOfView == 70, "hip field of view mismatch")
assert(Spec.AimFieldOfView == 55, "aim field of view mismatch")
assert(Spec.TransitionResponse > 0, "aim transition response must be positive")
assert(#Spec.ProfileOrder == 3, "aim profile count mismatch")

assert(Spec.IsAllowed(true, true, true, false, false, false), "valid infantry aim rejected")
for _, denied in {
	{ false, true, true, false, false, false },
	{ true, false, true, false, false, false },
	{ true, true, false, false, false, false },
	{ true, true, true, true, false, false },
	{ true, true, true, false, true, false },
	{ true, true, true, false, false, true },
} do
	assert(not Spec.IsAllowed(table.unpack(denied)), "invalid infantry aim accepted")
end
assert(Spec.TargetAlpha(true, true) == 1, "requested aim target mismatch")
assert(Spec.TargetAlpha(true, false) == 0, "blocked aim target mismatch")

local rising = Spec.StepAlpha(0, 1, 1 / 60)
assert(rising > 0 and rising < 1, "aim transition must be smooth")
local converged = 0
for _ = 1, 240 do
	converged = Spec.StepAlpha(converged, 1, 1 / 60)
end
assert(converged > 0.999, "aim transition did not converge")
local falling = Spec.StepAlpha(converged, 0, 1 / 60)
assert(falling >= 0 and falling < converged, "aim release transition mismatch")
assert(Spec.StepAlpha(0.5, 1, -1) == 0.5, "invalid delta time must not advance aim")
assert(Spec.StepAlpha(0 / 0, 1, 0) == 0, "nan aim alpha must be rejected")

assert(Spec.ResolveFieldOfView(0) == 70, "hip field of view resolver mismatch")
assert(Spec.ResolveFieldOfView(1) == 55, "aim field of view resolver mismatch")
assert(Spec.ResolveFieldOfView(0.5) == 62.5, "mid aim field of view mismatch")
assert(Spec.ResolveMotionScale(0) == 1, "hip motion scale mismatch")
assert(math.abs(Spec.ResolveMotionScale(1) - Spec.MotionScaleAtAim) < 0.0001, "aim motion scale mismatch")

local crosshair = Spec.ResolveCrosshair(1)
assert(math.abs(crosshair.Scale - Spec.CrosshairScaleAtAim) < 0.0001, "aim crosshair scale mismatch")
assert(math.abs(crosshair.Transparency - Spec.CrosshairTransparencyAtAim) < 0.0001, "aim crosshair transparency mismatch")

for _, profileId in Spec.ProfileOrder do
	local configured = Spec.ProfileOffsets[profileId]
	assert(configured ~= nil, "missing aim offset " .. profileId)
	local hip = Spec.ResolveViewmodelOffset(profileId, 0)
	local aimed = Spec.ResolveViewmodelOffset(profileId, 1)
	assert(hip.X == 0 and hip.Y == 0 and hip.Z == 0, "hip viewmodel offset must be neutral")
	assert(aimed.X == configured.X and aimed.Y == configured.Y and aimed.Z == configured.Z, "aim viewmodel offset mismatch")
end
local unknown = Spec.ResolveViewmodelOffset("UNKNOWN", 1)
assert(unknown.X == 0 and unknown.Y == 0 and unknown.Z == 0, "unknown profile must fail safe")

print(string.format(
	"INFANTRY_AIM_SPEC_OK version=%d hip_fov=%d aim_fov=%d response=%d profiles=%d",
	Spec.Version,
	Spec.HipFieldOfView,
	Spec.AimFieldOfView,
	Spec.TransitionResponse,
	#Spec.ProfileOrder
))
