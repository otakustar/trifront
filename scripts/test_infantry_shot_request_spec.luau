local Spec = require("../src/shared/InfantryShotRequestSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function evaluate(sequence, clientTime, serverTime, lastSequence, version)
	return Spec.Evaluate(version or Spec.Version, sequence, clientTime, serverTime, lastSequence)
end

check(Spec.Version == 1, "shot request version mismatch")
check(Spec.MaximumAgeSeconds == 0.5, "shot request maximum age mismatch")
check(Spec.MaximumFutureLeadSeconds == 0.1, "shot request future tolerance mismatch")
check(Spec.HighLatencyAcceptanceSeconds == 0.35, "shot request latency sample mismatch")
check(#Spec.CodeOrder == 11 and Spec.Codes.ACCEPTED == "ACCEPTED", "shot request code catalog mismatch")

for _, sequence in { 1, 2, 99, Spec.MaximumSequence } do
	check(Spec.IsSequence(sequence, false), "valid sequence rejected")
end
for _, sequence in { 0, -1, 1.5, 0 / 0, math.huge, Spec.MaximumSequence + 1, "1" } do
	check(not Spec.IsSequence(sequence, false), "invalid sequence accepted")
end
check(Spec.IsSequence(0, true), "server initial sequence rejected")

local immediate = evaluate(1, 100, 100, 0)
check(immediate.Accepted and immediate.Code == "ACCEPTED" and immediate.AgeSeconds == 0 and immediate.NextSequence == 1, "immediate request rejected")
local highLatency = evaluate(2, 100, 100.35, 1)
check(highLatency.Accepted and math.abs(highLatency.AgeSeconds - 0.35) < 0.0001, "350ms request rejected")
local maximumAge = evaluate(3, 100, 100.5, 2)
check(maximumAge.Accepted and maximumAge.NextSequence == 3, "maximum-age boundary rejected")
local futureBoundary = evaluate(4, 100.1, 100, 3)
check(futureBoundary.Accepted and math.abs(futureBoundary.AgeSeconds + 0.1) < 0.0001, "future boundary rejected")

local stale = evaluate(5, 100, 100.501, 4)
check(not stale.Accepted and stale.Code == "STALE" and stale.NextSequence == 5, "stale request did not fail closed")
local future = evaluate(6, 100.101, 100, 5)
check(not future.Accepted and future.Code == "FUTURE" and future.NextSequence == 6, "future request did not fail closed")
local duplicate = evaluate(6, 100, 100, 6)
check(not duplicate.Accepted and duplicate.Code == "DUPLICATE" and duplicate.NextSequence == 6, "duplicate request accepted")
local reversed = evaluate(5, 100, 100, 6)
check(not reversed.Accepted and reversed.Code == "OUT_OF_ORDER" and reversed.NextSequence == 6, "out-of-order request accepted")
local gap = evaluate(20, 100, 100, 6)
check(gap.Accepted and gap.NextSequence == 20, "sequence gap rejected")

for _, invalid in {
	Spec.Evaluate(2, 1, 100, 100, 0),
	Spec.Evaluate(nil, 1, 100, 100, 0),
} do
	check(not invalid.Accepted and invalid.Code == "INVALID_VERSION" and invalid.NextSequence == 0, "invalid version advanced sequence")
end
for _, invalidSequence in { 0, -1, 1.5, math.huge, 0 / 0 } do
	local invalid = evaluate(invalidSequence, 100, 100, 0)
	check(not invalid.Accepted and invalid.Code == "INVALID_SEQUENCE" and invalid.NextSequence == 0, "invalid request sequence advanced state")
end
for _, invalidTime in { -1, math.huge, 0 / 0, Spec.MaximumTimestamp + 1 } do
	local invalidClient = evaluate(1, invalidTime, 100, 0)
	local invalidServer = evaluate(1, 100, invalidTime, 0)
	check(not invalidClient.Accepted and invalidClient.Code == "INVALID_TIME" and invalidClient.NextSequence == 0, "invalid client time advanced state")
	check(not invalidServer.Accepted and invalidServer.Code == "INVALID_TIME" and invalidServer.NextSequence == 0, "invalid server time advanced state")
end
local invalidState = Spec.Evaluate(Spec.Version, 1, 100, 100, -1)
check(not invalidState.Accepted and invalidState.Code == "INVALID_SEQUENCE", "invalid server sequence state accepted")

print(string.format(
	"INFANTRY_SHOT_REQUEST_SPEC_OK cases=%d version=%d age_ms=%d future_ms=%d latency_ms=%d sequence_max=%d codes=%d",
	cases,
	Spec.Version,
	Spec.MaximumAgeSeconds * 1000,
	Spec.MaximumFutureLeadSeconds * 1000,
	Spec.HighLatencyAcceptanceSeconds * 1000,
	Spec.MaximumSequence,
	#Spec.CodeOrder
))
