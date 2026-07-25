local Spec = require("../src/shared/DestructionSpec")
local BattlefieldLayout = require("../src/shared/BattlefieldLayout")

assert(Spec.Version == 1, "destruction version mismatch")
assert(#Spec.ApproachOffsets == 4, "cover offset count mismatch")
assert(Spec.PartBudget.MaximumCovers == #Spec.ApproachOffsets * 3, "cover budget mismatch")
assert(Spec.PartBudget.MaximumParts == Spec.PartBudget.MaximumCovers * 7, "part budget mismatch")
local ids = {}
for _, offset in Spec.ApproachOffsets do
	assert(not ids[offset.Id], "duplicate destructible offset id")
	ids[offset.Id] = true
	assert(math.abs(offset.X) - 9 > BattlefieldLayout.TankLaneHalfWidth, "destructible cover clips tank lane")
end
assert(Spec.DamageAtDistance(100, 20, 0) == 100, "direct damage mismatch")
assert(math.abs(Spec.DamageAtDistance(100, 20, 20) - 45) < 0.001, "edge falloff mismatch")
assert(Spec.DamageAtDistance(100, 20, 21) == 0, "outside damage accepted")
assert(Spec.DamageAtDistance(100, 20, 5) > Spec.DamageAtDistance(100, 20, 10), "damage falloff is not monotonic")
assert(Spec.NextHealth(180, 40) == 140, "health reduction mismatch")
assert(Spec.NextHealth(20, 40) == 0, "health floor mismatch")
assert(Spec.NextHealth(180, 0 / 0) == 180, "NaN damage accepted")
assert(Spec.NextHealth(180, math.huge) == 180, "infinite damage accepted")
assert(Spec.DamageAtDistance(math.huge, 20, 0) == 0, "infinite blast accepted")

print(string.format("DESTRUCTION_SPEC_OK health=%d covers=%d parts=%d", Spec.MaxHealth, #Spec.ApproachOffsets * 3, Spec.PartBudget.MaximumParts))
