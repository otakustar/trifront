local Spec = require("../src/shared/NetworkAcceptanceSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function captureContext(overrides)
	local context = {
		LoadoutId = "ASSAULT",
		StartAmmo = 30,
		MagazineSize = 30,
		FireIntervalSeconds = 0.11,
		RoundPhase = "Active",
		InfantryReady = true,
	}
	if type(overrides) == "table" then
		for key, value in overrides do
			context[key] = value
		end
	end
	return context
end

local function createCapture(scenarioId, startSequence, expectedCount, packetLossPercent, contextOverrides)
	return Spec.CreateCapture(
		scenarioId,
		startSequence,
		expectedCount,
		packetLossPercent,
		captureContext(contextOverrides)
	)
end

local function recordRange(capture, firstSequence, count, ageSeconds, acceptedCount, gameplayAppliedCount)
	local appliedLimit = gameplayAppliedCount or acceptedCount
	for offset = 0, count - 1 do
		local accepted = offset < acceptedCount
		local sequence = firstSequence + offset
		Spec.Record(
			capture,
			sequence,
			ageSeconds,
			if accepted then "ACCEPTED" else "STALE",
			accepted
		)
		if accepted then
			local applied = offset < appliedLimit
			Spec.RecordGameplay(
				capture,
				sequence,
				applied,
				if applied then "APPLIED" else "FIRE_INTERVAL"
			)
		end
	end
end

check(Spec.Version == 2, "network acceptance version mismatch")
check(#Spec.ScenarioOrder == 4, "scenario count mismatch")
check(Spec.MinimumRequestsPerScenario == 20, "minimum sample count mismatch")
check(Spec.MinimumAcceptancePercent == 95, "acceptance threshold mismatch")
check(Spec.MinimumInTargetPercent == 80, "target-age threshold mismatch")
check(Spec.MinimumGameplayApplicationPercent == 95, "gameplay application threshold mismatch")
check(Spec.GameplaySpacingMarginSeconds == 0.03, "gameplay spacing margin mismatch")

for _, invalid in {
	createCapture("UNKNOWN", 0, 20, 0),
	createCapture("LATENCY_100", -1, 20, 0),
	createCapture("LATENCY_100", 0, 19, 0),
	createCapture("LATENCY_100", 0, 20, 10),
	createCapture("PACKET_LOSS", 0, 20, 0),
	createCapture("PACKET_LOSS", 0, 20, 51),
	createCapture("LATENCY_350", Spec.MaximumSequence - 19, 20, 0),
	Spec.CreateCapture("LATENCY_100", 0, 20, 0, nil),
	createCapture("LATENCY_100", 0, 20, 0, { StartAmmo = 19 }),
	createCapture("LATENCY_100", 0, 20, 0, { MagazineSize = 19 }),
	createCapture("LATENCY_100", 0, 20, 0, { FireIntervalSeconds = 0 }),
	createCapture("LATENCY_100", 0, 20, 0, { RoundPhase = "Lobby" }),
	createCapture("LATENCY_100", 0, 20, 0, { InfantryReady = false }),
} do
	check(invalid == nil, "invalid capture context accepted")
end

local collecting = assert(createCapture("LATENCY_100", 10, 20, 0))
recordRange(collecting, 11, 10, 0.1, 10)
local collectingResult = Spec.EvaluateCapture(collecting)
check(not collectingResult.Ready and not collectingResult.Passed and collectingResult.Code == "COLLECTING",
	"active capture did not fail closed")
check(collectingResult.ReceivedCount == 10 and collectingResult.AverageAgeMs == 100,
	"collecting metrics mismatch")
check(collectingResult.GameplayAppliedCount == 10 and collectingResult.GameplayApplicationPercent == 100,
	"collecting gameplay metrics mismatch")
check(collectingResult.ContextLoadoutId == "ASSAULT"
	and collectingResult.ContextStartAmmo == 30
	and collectingResult.ContextFireIntervalMs == 110, "capture context metrics mismatch")

local suite = Spec.CreateSuite()
check(not Spec.EvaluateSuite(suite).Ready and Spec.EvaluateSuite(suite).PendingScenarioId == "LATENCY_100",
	"empty suite did not fail closed")

local nextSequence = 100
for _, fixture in {
	{ Id = "LATENCY_100", Age = 0.1, Loss = 0 },
	{ Id = "LATENCY_200", Age = 0.2, Loss = 0 },
	{ Id = "LATENCY_350", Age = 0.35, Loss = 0 },
	{ Id = "PACKET_LOSS", Age = 0.22, Loss = 10 },
} do
	local capture = assert(createCapture(fixture.Id, nextSequence, 20, fixture.Loss))
	recordRange(capture, nextSequence + 1, 20, fixture.Age, 19)
	local result = Spec.FinalizeCapture(capture)
	check(result.Ready and result.Passed and result.Code == "PASS", fixture.Id .. " healthy scenario failed")
	check(result.ReceivedCount == 20 and result.AcceptedCount == 19 and result.RejectedCount == 1,
		fixture.Id .. " delivery counts mismatch")
	check(result.AcceptancePercent == 95 and result.InTargetPercent == 100,
		fixture.Id .. " ratios mismatch")
	check(result.GameplayObservedCount == 19
		and result.GameplayAppliedCount == 19
		and result.GameplayApplicationPercent == 100, fixture.Id .. " gameplay counts mismatch")
	check(result.SequenceGapCount == 0 and result.SequenceViolationCount == 0,
		fixture.Id .. " sequence integrity mismatch")
	check(Spec.ApplyResult(suite, result), fixture.Id .. " result was not applied")
	nextSequence += 20
end

local suiteResult = Spec.EvaluateSuite(suite)
check(suiteResult.Ready and suiteResult.Passed and suiteResult.Code == "PASS",
	"complete healthy suite failed")
check(suiteResult.CompletedScenarios == 4 and suiteResult.RequiredScenarios == 4,
	"suite completion metrics mismatch")

local missing = assert(createCapture("LATENCY_200", 0, 20, 0))
recordRange(missing, 1, 19, 0.2, 19)
local missingResult = Spec.FinalizeCapture(missing)
check(missingResult.Ready and not missingResult.Passed and missingResult.Code == "DELIVERY_INCOMPLETE",
	"missing delivery passed")
check(missingResult.SequenceGapCount == 1, "missing delivery gap was not measured")

local duplicate = assert(createCapture("LATENCY_100", 0, 20, 0))
recordRange(duplicate, 1, 20, 0.1, 20)
check(not Spec.Record(duplicate, 20, 0.1, "DUPLICATE", false), "duplicate counted as unique delivery")
local duplicateResult = Spec.FinalizeCapture(duplicate)
check(not duplicateResult.Passed and duplicateResult.Code == "SEQUENCE_VIOLATION",
	"duplicate sequence passed")

local wrongAge = assert(createCapture("LATENCY_350", 0, 20, 0))
recordRange(wrongAge, 1, 20, 0.1, 20)
local wrongAgeResult = Spec.FinalizeCapture(wrongAge)
check(not wrongAgeResult.Passed and wrongAgeResult.Code == "TARGET_AGE_MISMATCH",
	"wrong observed latency passed")

local lowAcceptance = assert(createCapture("PACKET_LOSS", 0, 20, 15))
recordRange(lowAcceptance, 1, 20, 0.2, 18)
local lowAcceptanceResult = Spec.FinalizeCapture(lowAcceptance)
check(not lowAcceptanceResult.Passed and lowAcceptanceResult.Code == "ACCEPTANCE_LOW",
	"low packet-loss acceptance passed")

local invalidAge = assert(createCapture("LATENCY_100", 0, 20, 0))
recordRange(invalidAge, 1, 19, 0.1, 19)
Spec.Record(invalidAge, 20, 0 / 0, "ACCEPTED", true)
local invalidAgeResult = Spec.FinalizeCapture(invalidAge)
check(not invalidAgeResult.Passed and invalidAgeResult.Code == "INVALID_AGE",
	"invalid age passed")

local missingGameplay = assert(createCapture("LATENCY_100", 0, 20, 0))
for sequence = 1, 20 do
	Spec.Record(missingGameplay, sequence, 0.1, "ACCEPTED", true)
end
local missingGameplayResult = Spec.FinalizeCapture(missingGameplay)
check(
	not missingGameplayResult.Passed
		and missingGameplayResult.Code == "GAMEPLAY_OUTCOME_INCOMPLETE"
		and missingGameplayResult.GameplayMissingCount == 20,
	"missing gameplay outcomes passed"
)

local lowGameplay = assert(createCapture("LATENCY_200", 0, 20, 0))
recordRange(lowGameplay, 1, 20, 0.2, 20, 18)
local lowGameplayResult = Spec.FinalizeCapture(lowGameplay)
check(
	not lowGameplayResult.Passed
		and lowGameplayResult.Code == "GAMEPLAY_APPLICATION_LOW"
		and lowGameplayResult.GameplayApplicationPercent == 90,
	"low gameplay application passed"
)

local duplicateGameplay = assert(createCapture("LATENCY_350", 0, 20, 0))
recordRange(duplicateGameplay, 1, 20, 0.35, 20)
check(
	not Spec.RecordGameplay(duplicateGameplay, 20, true, "APPLIED"),
	"duplicate gameplay outcome was accepted"
)
local duplicateGameplayResult = Spec.FinalizeCapture(duplicateGameplay)
check(
	not duplicateGameplayResult.Passed
		and duplicateGameplayResult.Code == "GAMEPLAY_OUTCOME_INVALID"
		and duplicateGameplayResult.GameplayViolationCount == 1,
	"duplicate gameplay outcome passed"
)

local incompleteSuite = Spec.CreateSuite()
check(Spec.ApplyResult(incompleteSuite, missingResult), "failed ready result was not retained")
local incompleteSuiteResult = Spec.EvaluateSuite(incompleteSuite)
check(not incompleteSuiteResult.Ready and not incompleteSuiteResult.Passed,
	"incomplete failed suite became ready")

print(string.format(
	"NETWORK_ACCEPTANCE_SPEC_OK cases=%d version=%d scenarios=%d samples=%d acceptance=%d target=%d gameplay=%d spacing=%.2f loss=%g-%d",
	cases,
	Spec.Version,
	#Spec.ScenarioOrder,
	Spec.MinimumRequestsPerScenario,
	Spec.MinimumAcceptancePercent,
	Spec.MinimumInTargetPercent,
	Spec.MinimumGameplayApplicationPercent,
	Spec.GameplaySpacingMarginSeconds,
	Spec.MinimumPacketLossPercent,
	Spec.MaximumPacketLossPercent
))
