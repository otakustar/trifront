local BattlefieldLayout = require("../src/shared/BattlefieldLayout")
local CentralObjectiveSpec = require("../src/shared/CentralObjectiveSpec")

assert(CentralObjectiveSpec.Id == "CENTRAL_SUPPLY", "central objective id mismatch")
assert(CentralObjectiveSpec.InitialOwnerTeamId == 0, "central objective must start neutral")
assert(CentralObjectiveSpec.CaptureRadius == 78, "central capture radius mismatch")
assert(CentralObjectiveSpec.SupplyRadius == 105, "central supply radius mismatch")
assert(CentralObjectiveSpec.SupplyRadius < 115, "central supply must stay inside the command pad")
assert(CentralObjectiveSpec.CaptureRadius > 30 * 2, "central capture area is too easy for one tank blast to deny")
assert(CentralObjectiveSpec.VerticalTolerance <= 18, "central capture vertical tolerance is too permissive")
assert(CentralObjectiveSpec.CaptureSeconds >= 12 and CentralObjectiveSpec.CaptureSeconds <= 20, "central neutral capture time is out of bounds")
assert(CentralObjectiveSpec.NeutralizeSeconds >= 10, "owned central objective neutralizes too quickly")
assert(CentralObjectiveSpec.StabilizeSeconds >= 3, "central supply activates too quickly")
assert(CentralObjectiveSpec.HealthPerTick <= 10, "central healing is too strong")
assert(CentralObjectiveSpec.VehicleRepairCapFraction <= 0.9, "central repair may restore full vehicle health")
assert(CentralObjectiveSpec.VehicleRepairFractionPerTick <= 0.025, "central vehicle repair is too strong")

local multipliers = CentralObjectiveSpec.AdvantageMultipliers
assert(#multipliers == 3 and multipliers[1] == 1 and multipliers[2] == 1.25 and multipliers[3] == 1.5, "central advantage multipliers mismatch")

local objectiveZone = nil
for _, part in BattlefieldLayout.CoreParts do
	if part.Name == "CentralSupplyZone" then
		objectiveZone = part
		break
	end
end
assert(objectiveZone ~= nil, "central supply visual zone missing")
assert(objectiveZone.Shape == "Cylinder", "central supply visual must be circular")
assert(objectiveZone.Size[2] == CentralObjectiveSpec.CaptureRadius * 2, "central supply visual radius mismatch")
assert(not objectiveZone.CanCollide and not objectiveZone.CanQuery and not objectiveZone.CastShadow, "central supply visual must not affect combat or movement")

print(string.format(
	"CENTRAL_OBJECTIVE_SPEC_OK capture=%d supply=%d capture_time=%d neutralize=%d heal=%d repair=%.3f cap=%.2f",
	CentralObjectiveSpec.CaptureRadius,
	CentralObjectiveSpec.SupplyRadius,
	CentralObjectiveSpec.CaptureSeconds,
	CentralObjectiveSpec.NeutralizeSeconds,
	CentralObjectiveSpec.HealthPerTick,
	CentralObjectiveSpec.VehicleRepairFractionPerTick,
	CentralObjectiveSpec.VehicleRepairCapFraction
))
