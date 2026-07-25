local SpotSpec = require("../src/shared/SpotSpec")

assert(SpotSpec.Version == 1, "spot version mismatch")
assert(SpotSpec.DurationSeconds >= 4 and SpotSpec.DurationSeconds <= 10, "spot duration outside gameplay budget")
assert(SpotSpec.CooldownSeconds >= 1, "spot cooldown is too short")
assert(
	SpotSpec.RejectedResponseFloorSeconds > 0
		and SpotSpec.RejectedResponseFloorSeconds <= 0.25
		and SpotSpec.RejectedResponseFloorSeconds < SpotSpec.CooldownSeconds,
	"spot rejection response throttle mismatch"
)
assert(
	SpotSpec.SyncCooldownSeconds >= SpotSpec.RejectedResponseFloorSeconds
		and SpotSpec.SyncCooldownSeconds < SpotSpec.CooldownSeconds,
	"spot state sync cooldown mismatch"
)
assert(SpotSpec.VehicleRange > SpotSpec.InfantryRange, "vehicle spot range must exceed infantry range")
assert(SpotSpec.MarkerMaxDistance >= SpotSpec.VehicleRange, "marker distance clips valid vehicle spots")

assert(SpotSpec.IsValidUnitComponents(1, 0, 0), "unit direction rejected")
assert(SpotSpec.IsValidUnitComponents(0, 0.8, 0), "lower direction tolerance rejected")
assert(not SpotSpec.IsValidUnitComponents(0, 0, 0), "zero direction accepted")
assert(not SpotSpec.IsValidUnitComponents(2, 0, 0), "oversized direction accepted")
assert(not SpotSpec.IsValidUnitComponents(0 / 0, 0, 1), "NaN direction accepted")

assert(SpotSpec.TargetKey("PLAYER", 42) == "P:42", "player target key mismatch")
assert(SpotSpec.TargetKey("PLAYER", -42) == "P:-42", "Studio player target key mismatch")
assert(SpotSpec.TargetKey("VEHICLE", "VEH-7") == "V:VEH-7", "vehicle target key mismatch")
assert(SpotSpec.TargetKey("PLAYER", 0) == nil, "zero player target accepted")
assert(SpotSpec.TargetKey("VEHICLE", "") == nil, "empty vehicle target accepted")
assert(SpotSpec.TargetKey("UNKNOWN", 42) == nil, "unknown target type accepted")

assert(SpotSpec.IsActive(10, 9.9), "active spot rejected")
assert(not SpotSpec.IsActive(10, 10), "expired spot accepted")
assert(SpotSpec.CanAwardAssist(1, 2, true, 10, 9), "valid assist rejected")
assert(SpotSpec.CanAwardAssist(-1, -2, true, 10, 9), "Studio assist rejected")
assert(not SpotSpec.CanAwardAssist(1, 1, true, 10, 9), "self assist accepted")
assert(not SpotSpec.CanAwardAssist(1, 2, false, 10, 9), "cross-team assist accepted")
assert(not SpotSpec.CanAwardAssist(1, 2, true, 10, 10), "expired assist accepted")

print(string.format(
	"SPOT_SPEC_OK duration=%.2f cooldown=%.2f infantry=%d vehicle=%d",
	SpotSpec.DurationSeconds,
	SpotSpec.CooldownSeconds,
	SpotSpec.InfantryRange,
	SpotSpec.VehicleRange
))
