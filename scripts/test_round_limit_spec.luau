local Spec = require("../src/shared/RoundLimitSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local valid, validCode = Spec.Validate(Spec.MaximumSeconds)
check(Spec.Version == 1, "round limit version mismatch")
check(Spec.TeamCount == 3 and Spec.BaseCount == 3, "three-faction/base contract mismatch")
check(Spec.MaximumSeconds == 1200, "production round limit mismatch")
check(valid and validCode == "OK", "production round limit rejected")

for _, invalid in {
	nil,
	0,
	59,
	3601,
	60.5,
	0 / 0,
	math.huge,
	"1200",
} do
	local accepted, code = Spec.Validate(invalid)
	check(not accepted and code == "ROUND_MAXIMUM_SECONDS_INVALID", "invalid round limit accepted")
end
check(Spec.Validate(60), "minimum round limit rejected")
check(Spec.Validate(3600), "maximum allowed round limit rejected")

local victory = Spec.ResolveTimeout({ 2, 2, 2 })
check(victory ~= nil, "total-control timeout rejected")
check(victory and victory.WinnerTeamId == 2, "total-control winner mismatch")
check(victory and victory.Phase == "Victory", "total-control phase mismatch")
check(victory and victory.Code == "TOTAL_CONTROL", "total-control code mismatch")

local draw = Spec.ResolveTimeout({ 1, 2, 3 })
check(draw ~= nil, "mixed-control timeout rejected")
check(draw and draw.WinnerTeamId == 0, "draw winner must remain zero")
check(draw and draw.Phase == "Draw", "draw phase mismatch")
check(draw and draw.Code == "TIME_LIMIT_DRAW", "draw code mismatch")

check(Spec.ResolveTimeout({ 1, 1, 2 }) and Spec.ResolveTimeout({ 1, 1, 2 }).WinnerTeamId == 0, "two-base lead became a victory")
check(Spec.ResolveTimeout({ 1, 1 }) == nil, "short base list accepted")
check(Spec.ResolveTimeout({ 1, 1, 1, 1 }) == nil, "oversized base list accepted")
check(Spec.ResolveTimeout({ 1, 1, 4 }) == nil, "unknown owner accepted")
check(Spec.ResolveTimeout({ [1] = 1, [2] = 1, [4] = 1 }) == nil, "sparse base list accepted")
check(Spec.ResolveTimeout("bad") == nil, "non-table owner list accepted")

check(Spec.SecondsRemaining(1200, 0) == 1200, "full countdown mismatch")
check(Spec.SecondsRemaining(65.1, 0) == 66, "countdown ceiling mismatch")
check(Spec.SecondsRemaining(5, 10) == 0, "expired countdown mismatch")
check(Spec.SecondsRemaining(0 / 0, 0) == 0, "invalid countdown accepted")
check(Spec.SecondsRemaining(1e308, -1e308) == 0, "overflowing countdown accepted")
check(Spec.FormatClock(1200) == "20:00", "production clock mismatch")
check(Spec.FormatClock(65) == "01:05", "minute clock mismatch")
check(Spec.FormatClock(0) == "00:00", "zero clock mismatch")
check(Spec.FormatClock(math.huge) == "00:00", "invalid clock mismatch")
check(Spec.FormatClock(1e308) == "00:00", "oversized clock mismatch")

print(string.format(
	"ROUND_LIMIT_SPEC_OK cases=%d version=%d maximum=%ds outcome=total_control_or_draw",
	cases,
	Spec.Version,
	Spec.MaximumSeconds
))
