local ThrowableMath = require("../src/shared/ThrowableMath")

local function close(actual, expected, label)
	assert(math.abs(actual - expected) <= 0.001, string.format("%s: %.3f ~= %.3f", label, actual, expected))
end

close(ThrowableMath.damageAtDistance(95, 20, 24, 0, 1), 95, "center damage")
close(ThrowableMath.damageAtDistance(95, 20, 24, 12, 1), 57.5, "half-radius damage")
close(ThrowableMath.damageAtDistance(95, 20, 24, 24, 1), 20, "edge damage")
close(ThrowableMath.damageAtDistance(95, 20, 24, 12, 2 / 3), 57.5 * 2 / 3, "partial cover damage")
close(ThrowableMath.damageAtDistance(95, 20, 24, 12, 0), 0, "blocked damage")
assert(ThrowableMath.damageAtDistance(95, 20, 24, 25, 1) == 0, "outside-radius damage")
assert(ThrowableMath.damageAtDistance(20, 95, 24, 0, 1) == 0, "invalid damage bounds accepted")
close(ThrowableMath.visibleFraction(2, 3), 2 / 3, "visibility fraction")
assert(ThrowableMath.visibleFraction(4, 3) == 1, "visibility fraction must clamp")
assert(ThrowableMath.visibleFraction(1, 0) == 0, "zero sample count accepted")

print("THROWABLE_MATH_OK cases=10 radius=24 max_damage=95")
