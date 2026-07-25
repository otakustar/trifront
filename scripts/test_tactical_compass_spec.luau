local Compass = require("../src/shared/TacticalCompassSpec")

local function approx(actual, expected, epsilon, message)
	assert(math.abs(actual - expected) <= (epsilon or 0.001), message or string.format("%.4f ~= %.4f", actual, expected))
end

assert(Compass.Version == 1, "tactical compass version mismatch")
assert(Compass.FieldOfViewDegrees == 120, "tactical compass field of view mismatch")
assert(Compass.TickStepDegrees == 15 and Compass.MajorTickDegrees == 45, "tactical compass tick cadence mismatch")
assert(Compass.UpdateIntervalSeconds == 0.05, "tactical compass update interval mismatch")
assert(Compass.MinWidth == 240 and Compass.MaxWidth == 520 and Compass.Height == 40, "tactical compass layout budget mismatch")
assert(Compass.MarkerEdgePadding > 0 and Compass.MarkerEdgePadding < 0.1, "tactical compass marker padding mismatch")

approx(Compass.NormalizeDegrees(-10), 350)
approx(Compass.NormalizeDegrees(370), 10)
approx(Compass.NormalizeDegrees(720), 0)
approx(Compass.NormalizeDegrees(0 / 0), 0)
approx(Compass.SignedDeltaDegrees(10, 350), 20)
approx(Compass.SignedDeltaDegrees(350, 10), -20)
approx(math.abs(Compass.SignedDeltaDegrees(180, 0)), 180)

approx(Compass.BearingDegrees(0, 0, 0, -10), 0)
approx(Compass.BearingDegrees(0, 0, 10, 0), 90)
approx(Compass.BearingDegrees(0, 0, 0, 10), 180)
approx(Compass.BearingDegrees(0, 0, -10, 0), 270)
assert(Compass.BearingDegrees(5, 5, 5, 5) == nil, "zero-distance bearing should be absent")

local expectedCardinals = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
for index, label in expectedCardinals do
	assert(Compass.CardinalLabel((index - 1) * 45) == label, "cardinal label mismatch: " .. label)
end
assert(Compass.FormatHeading(359.6) == "N  000°", "heading wrap format mismatch")
assert(Compass.FormatHeading(91.2) == "E  091°", "east heading format mismatch")

local centered = Compass.ProjectBearing(25, 25)
approx(centered.XScale, 0.5)
assert(centered.OffscreenSide == 0, "center bearing marked offscreen")
local leftEdge = Compass.ProjectBearing(300, 0)
approx(leftEdge.XScale, 0)
assert(leftEdge.OffscreenSide == 0, "left boundary should remain onscreen")
local rightOffscreen = Compass.ProjectBearing(100, 0)
approx(rightOffscreen.XScale, 1)
assert(rightOffscreen.OffscreenSide == 1 and rightOffscreen.DeltaDegrees == 100, "right offscreen projection mismatch")
local wrapped = Compass.ProjectBearing(10, 350)
approx(wrapped.XScale, 0.5 + 20 / 120)
assert(wrapped.OffscreenSide == 0, "wrapped target incorrectly marked offscreen")

for _, facing in { 0, 7, 89, 179, 271, 359 } do
	local ticks = Compass.BuildTicks(facing)
	assert(#ticks >= 8 and #ticks <= 9, "unexpected tactical compass tick count")
	local previousX = -1
	for _, tick in ticks do
		assert(tick.XScale >= 0 and tick.XScale <= 1, "tick projection outside strip")
		assert(tick.XScale > previousX, "ticks are not strictly ordered")
		assert(math.abs(tick.DeltaDegrees) <= Compass.FieldOfViewDegrees * 0.5 + 0.001, "tick outside field of view")
		assert(tick.Major == (tick.Label ~= ""), "tick label/major mismatch")
		previousX = tick.XScale
	end
end

print(string.format(
	"TACTICAL_COMPASS_SPEC_OK version=%d fov=%d tick=%d update_hz=%d headings=%d",
	Compass.Version,
	Compass.FieldOfViewDegrees,
	Compass.TickStepDegrees,
	math.floor(1 / Compass.UpdateIntervalSeconds + 0.5),
	#expectedCardinals
))
