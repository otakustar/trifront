local CaptureMath = require("../src/shared/CaptureMath")

local TEAM_IDS = { 1, 2, 3 }
local TIMING = {
	CaptureSeconds = 10,
	RecoverySeconds = 10,
	EmptyDecaySeconds = 10,
}

local function close(actual, expected, label)
	assert(math.abs(actual - expected) < 0.0001, string.format("%s: %.4f ~= %.4f", label, actual, expected))
end

local function step(ownerTeamId, captureTeamId, progress, counts, deltaTime)
	return CaptureMath.Step({
		TeamIds = TEAM_IDS,
		Counts = counts,
		OwnerTeamId = ownerTeamId,
		CaptureTeamId = captureTeamId,
		Progress = progress,
		DeltaTime = deltaTime,
		CaptureSeconds = TIMING.CaptureSeconds,
		RecoverySeconds = TIMING.RecoverySeconds,
		EmptyDecaySeconds = TIMING.EmptyDecaySeconds,
		AdvantageMultipliers = CaptureMath.AdvantageMultipliers,
	})
end

assert(#CaptureMath.AdvantageMultipliers == 3, "base capture multiplier count mismatch")
close(CaptureMath.AdvantageMultipliers[1], 1, "single advantage multiplier")
close(CaptureMath.AdvantageMultipliers[2], 1.35, "double advantage multiplier")
close(CaptureMath.AdvantageMultipliers[3], 1.6, "maximum advantage multiplier")

local emptyLeader, emptyAdvantage, emptyTied = CaptureMath.ResolveLeader(TEAM_IDS, { [1] = 0, [2] = 0, [3] = 0 })
assert(emptyLeader == 0 and emptyAdvantage == 0 and emptyTied == false, "empty presence resolution mismatch")

local tie = step(1, 2, 0.4, { [1] = 1, [2] = 1, [3] = 0 }, 1)
assert(tie.Contested and tie.LeadingTeamId == 0 and tie.LeadAdvantage == 0, "1v1 must tie")
close(tie.Progress, 0.4, "1v1 frozen progress")

local twoVersusOne = step(1, 0, 0, { [1] = 1, [2] = 2, [3] = 0 }, 1)
assert(not twoVersusOne.Contested and twoVersusOne.LeadingTeamId == 2 and twoVersusOne.LeadAdvantage == 1, "2v1 leader mismatch")
assert(twoVersusOne.CaptureTeamId == 2, "2v1 capture team mismatch")
close(twoVersusOne.Progress, 0.1, "2v1 progress")

local twoVersusZero = step(1, 0, 0, { [1] = 0, [2] = 2, [3] = 0 }, 1)
assert(twoVersusZero.LeadingTeamId == 2 and twoVersusZero.LeadAdvantage == 2, "2v0 leader mismatch")
close(twoVersusZero.Multiplier, 1.35, "2v0 multiplier")
close(twoVersusZero.Progress, 0.135, "2v0 progress")

local threeWayTie = step(3, 1, 0.55, { [1] = 2, [2] = 2, [3] = 1 }, 1)
assert(threeWayTie.Contested and threeWayTie.LeadingTeamId == 0, "2v2v1 must tie")
close(threeWayTie.Progress, 0.55, "2v2v1 frozen progress")

local emptyDecay = step(1, 2, 0.5, { [1] = 0, [2] = 0, [3] = 0 }, 1)
assert(not emptyDecay.Contested and emptyDecay.LeadingTeamId == 0, "empty decay leader mismatch")
close(emptyDecay.Progress, 0.4, "empty decay progress")

local ownerRecovery = step(1, 2, 0.5, { [1] = 3, [2] = 1, [3] = 0 }, 1)
assert(ownerRecovery.LeadingTeamId == 1 and ownerRecovery.LeadAdvantage == 2, "owner recovery leader mismatch")
close(ownerRecovery.Progress, 0.365, "owner recovery progress")

local switchedLeader = step(1, 2, 0.1, { [1] = 0, [2] = 1, [3] = 2 }, 1)
assert(switchedLeader.LeadingTeamId == 3 and switchedLeader.CaptureTeamId == 3, "leader switch did not clear old capture team")
close(switchedLeader.Progress, 0, "leader switch progress")

local completed = step(1, 2, 0.95, { [1] = 0, [2] = 2, [3] = 0 }, 1)
assert(completed.CapturedTeamId == 2 and completed.CaptureTeamId == 0, "capture completion mismatch")
close(completed.Progress, 0, "capture completion progress")

print("BASE_CAPTURE_MATH_OK cases=9 multipliers=3")
