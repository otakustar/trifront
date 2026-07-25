--!strict

export type Scenario = {
	Id: string,
	TargetAgeMs: number?,
	MinimumAgeMs: number,
	MaximumAgeMs: number,
	RequiresPacketLoss: boolean,
}

export type CaptureContext = {
	LoadoutId: string,
	StartAmmo: number,
	MagazineSize: number,
	FireIntervalSeconds: number,
	RoundPhase: string,
	InfantryReady: boolean,
}

export type Capture = {
	ScenarioId: string,
	Context: CaptureContext,
	StartSequence: number,
	ExpectedCount: number,
	PacketLossPercent: number,
	Active: boolean,
	ObservedCount: number,
	ReceivedCount: number,
	AcceptedCount: number,
	RejectedCount: number,
	InTargetCount: number,
	DuplicateCount: number,
	OutOfOrderCount: number,
	UnexpectedSequenceCount: number,
	ConsistencyErrorCount: number,
	InvalidAgeCount: number,
	GameplayObservedCount: number,
	GameplayAppliedCount: number,
	GameplayRejectedCount: number,
	GameplayConsistencyErrorCount: number,
	LastObservedSequence: number,
	SeenSequences: { [number]: boolean },
	AcceptedSequences: { [number]: boolean },
	GameplaySeenSequences: { [number]: boolean },
	AgesSeconds: { number },
}

export type ScenarioResult = {
	Ready: boolean,
	Passed: boolean,
	Code: string,
	ScenarioId: string,
	ExpectedCount: number,
	ObservedCount: number,
	ReceivedCount: number,
	AcceptedCount: number,
	RejectedCount: number,
	InTargetCount: number,
	SequenceGapCount: number,
	SequenceViolationCount: number,
	AcceptancePercent: number,
	InTargetPercent: number,
	AverageAgeMs: number,
	P95AgeMs: number,
	MaximumAgeMs: number,
	PacketLossPercent: number,
	ContextLoadoutId: string,
	ContextStartAmmo: number,
	ContextMagazineSize: number,
	ContextFireIntervalMs: number,
	GameplayObservedCount: number,
	GameplayAppliedCount: number,
	GameplayRejectedCount: number,
	GameplayMissingCount: number,
	GameplayViolationCount: number,
	GameplayApplicationPercent: number,
}

export type Suite = {
	Results: { [string]: ScenarioResult },
}

export type SuiteResult = {
	Ready: boolean,
	Passed: boolean,
	Code: string,
	CompletedScenarios: number,
	RequiredScenarios: number,
	PendingScenarioId: string,
}

local scenarioOrder = {
	"LATENCY_100",
	"LATENCY_200",
	"LATENCY_350",
	"PACKET_LOSS",
}

local scenarios: { [string]: Scenario } = {
	LATENCY_100 = {
		Id = "LATENCY_100",
		TargetAgeMs = 100,
		MinimumAgeMs = 50,
		MaximumAgeMs = 150,
		RequiresPacketLoss = false,
	},
	LATENCY_200 = {
		Id = "LATENCY_200",
		TargetAgeMs = 200,
		MinimumAgeMs = 150,
		MaximumAgeMs = 275,
		RequiresPacketLoss = false,
	},
	LATENCY_350 = {
		Id = "LATENCY_350",
		TargetAgeMs = 350,
		MinimumAgeMs = 275,
		MaximumAgeMs = 425,
		RequiresPacketLoss = false,
	},
	PACKET_LOSS = {
		Id = "PACKET_LOSS",
		TargetAgeMs = nil,
		MinimumAgeMs = 0,
		MaximumAgeMs = 500,
		RequiresPacketLoss = true,
	},
}

local NetworkAcceptanceSpec = {
	Version = 2,
	ScenarioOrder = scenarioOrder,
	Scenarios = scenarios,
	MinimumRequestsPerScenario = 20,
	MaximumRequestsPerScenario = 200,
	MinimumAcceptancePercent = 95,
	MinimumInTargetPercent = 80,
	MinimumGameplayApplicationPercent = 95,
	GameplaySpacingMarginSeconds = 0.03,
	MinimumPacketLossPercent = 0.1,
	MaximumPacketLossPercent = 50,
	MaximumSequence = 2147483647,
}

local function finite(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function integerInRange(value: unknown, minimum: number, maximum: number): boolean
	return finite(value)
		and (value :: number) == math.floor(value :: number)
		and (value :: number) >= minimum
		and (value :: number) <= maximum
end

local function roundedPercent(numerator: number, denominator: number): number
	if denominator <= 0 then
		return 0
	end
	return math.floor((numerator / denominator) * 1000 + 0.5) / 10
end

local function roundedMilliseconds(seconds: number): number
	return math.floor(seconds * 1000 + 0.5)
end

local function validCaptureContext(context: unknown, expectedCount: number): boolean
	if typeof(context) ~= "table" then
		return false
	end
	local candidate = context :: any
	return type(candidate.LoadoutId) == "string"
		and #candidate.LoadoutId > 0
		and #candidate.LoadoutId <= 32
		and integerInRange(candidate.StartAmmo, expectedCount, 1000)
		and integerInRange(candidate.MagazineSize, expectedCount, 1000)
		and candidate.StartAmmo <= candidate.MagazineSize
		and finite(candidate.FireIntervalSeconds)
		and candidate.FireIntervalSeconds >= 0.03
		and candidate.FireIntervalSeconds <= 5
		and candidate.RoundPhase == "Active"
		and candidate.InfantryReady == true
end

local function emptyScenarioResult(capture: Capture, code: string): ScenarioResult
	return {
		Ready = false,
		Passed = false,
		Code = code,
		ScenarioId = capture.ScenarioId,
		ExpectedCount = capture.ExpectedCount,
		ObservedCount = capture.ObservedCount,
		ReceivedCount = capture.ReceivedCount,
		AcceptedCount = capture.AcceptedCount,
		RejectedCount = capture.RejectedCount,
		InTargetCount = capture.InTargetCount,
		SequenceGapCount = math.max(0, capture.ExpectedCount - capture.ReceivedCount),
		SequenceViolationCount = capture.DuplicateCount
			+ capture.OutOfOrderCount
			+ capture.UnexpectedSequenceCount
			+ capture.ConsistencyErrorCount,
		AcceptancePercent = roundedPercent(capture.AcceptedCount, capture.ExpectedCount),
		InTargetPercent = roundedPercent(capture.InTargetCount, capture.ExpectedCount),
		AverageAgeMs = 0,
		P95AgeMs = 0,
		MaximumAgeMs = 0,
		PacketLossPercent = capture.PacketLossPercent,
		ContextLoadoutId = capture.Context.LoadoutId,
		ContextStartAmmo = capture.Context.StartAmmo,
		ContextMagazineSize = capture.Context.MagazineSize,
		ContextFireIntervalMs = roundedMilliseconds(capture.Context.FireIntervalSeconds),
		GameplayObservedCount = capture.GameplayObservedCount,
		GameplayAppliedCount = capture.GameplayAppliedCount,
		GameplayRejectedCount = capture.GameplayRejectedCount,
		GameplayMissingCount = math.max(0, capture.AcceptedCount - capture.GameplayObservedCount),
		GameplayViolationCount = capture.GameplayConsistencyErrorCount,
		GameplayApplicationPercent = roundedPercent(
			capture.GameplayAppliedCount,
			capture.AcceptedCount
		),
	}
end

function NetworkAcceptanceSpec.GetScenario(scenarioId: unknown): Scenario?
	return if type(scenarioId) == "string" then scenarios[scenarioId] else nil
end

function NetworkAcceptanceSpec.CreateCapture(
	scenarioId: unknown,
	startSequence: unknown,
	expectedCount: unknown,
	packetLossPercent: unknown,
	context: unknown
): Capture?
	local scenario = NetworkAcceptanceSpec.GetScenario(scenarioId)
	if not scenario
		or not integerInRange(startSequence, 0, NetworkAcceptanceSpec.MaximumSequence)
		or not integerInRange(
			expectedCount,
			NetworkAcceptanceSpec.MinimumRequestsPerScenario,
			NetworkAcceptanceSpec.MaximumRequestsPerScenario
		)
	then
		return nil
	end

	local sequence = startSequence :: number
	local count = expectedCount :: number
	if sequence + count > NetworkAcceptanceSpec.MaximumSequence then
		return nil
	end
	if not validCaptureContext(context, count) then
		return nil
	end
	local captureContext = context :: any

	local lossPercent = if finite(packetLossPercent) then packetLossPercent :: number else -1
	if scenario.RequiresPacketLoss then
		if lossPercent < NetworkAcceptanceSpec.MinimumPacketLossPercent
			or lossPercent > NetworkAcceptanceSpec.MaximumPacketLossPercent
		then
			return nil
		end
	elseif lossPercent ~= 0 then
		return nil
	end

	return {
		ScenarioId = scenario.Id,
		Context = {
			LoadoutId = captureContext.LoadoutId,
			StartAmmo = captureContext.StartAmmo,
			MagazineSize = captureContext.MagazineSize,
			FireIntervalSeconds = captureContext.FireIntervalSeconds,
			RoundPhase = captureContext.RoundPhase,
			InfantryReady = captureContext.InfantryReady,
		},
		StartSequence = sequence,
		ExpectedCount = count,
		PacketLossPercent = lossPercent,
		Active = true,
		ObservedCount = 0,
		ReceivedCount = 0,
		AcceptedCount = 0,
		RejectedCount = 0,
		InTargetCount = 0,
		DuplicateCount = 0,
		OutOfOrderCount = 0,
		UnexpectedSequenceCount = 0,
		ConsistencyErrorCount = 0,
		InvalidAgeCount = 0,
		GameplayObservedCount = 0,
		GameplayAppliedCount = 0,
		GameplayRejectedCount = 0,
		GameplayConsistencyErrorCount = 0,
		LastObservedSequence = sequence,
		SeenSequences = {},
		AcceptedSequences = {},
		GameplaySeenSequences = {},
		AgesSeconds = {},
	}
end

function NetworkAcceptanceSpec.Record(
	capture: Capture,
	sequence: unknown,
	ageSeconds: unknown,
	code: unknown,
	accepted: unknown
): boolean
	if capture.Active ~= true then
		return false
	end
	capture.ObservedCount += 1

	if not integerInRange(sequence, 1, NetworkAcceptanceSpec.MaximumSequence) then
		capture.UnexpectedSequenceCount += 1
		return false
	end

	local requestSequence = sequence :: number
	local minimumSequence = capture.StartSequence + 1
	local maximumSequence = capture.StartSequence + capture.ExpectedCount
	if requestSequence < minimumSequence or requestSequence > maximumSequence then
		capture.UnexpectedSequenceCount += 1
		if code == "DUPLICATE" then
			capture.DuplicateCount += 1
		elseif code == "OUT_OF_ORDER" then
			capture.OutOfOrderCount += 1
		end
		return false
	end
	if capture.SeenSequences[requestSequence] then
		capture.DuplicateCount += 1
		return false
	end
	if requestSequence < capture.LastObservedSequence then
		capture.OutOfOrderCount += 1
	end
	capture.LastObservedSequence = math.max(capture.LastObservedSequence, requestSequence)
	capture.SeenSequences[requestSequence] = true
	capture.ReceivedCount += 1

	local didAccept = accepted == true
	if didAccept then
		capture.AcceptedCount += 1
		capture.AcceptedSequences[requestSequence] = true
	else
		capture.RejectedCount += 1
	end
	if (didAccept and code ~= "ACCEPTED") or (not didAccept and code == "ACCEPTED") then
		capture.ConsistencyErrorCount += 1
	end

	if not finite(ageSeconds) then
		capture.InvalidAgeCount += 1
		return true
	end
	local age = ageSeconds :: number
	table.insert(capture.AgesSeconds, age)
	local scenario = scenarios[capture.ScenarioId]
	local ageMs = age * 1000
	if ageMs >= scenario.MinimumAgeMs and ageMs <= scenario.MaximumAgeMs then
		capture.InTargetCount += 1
	end
	return true
end

function NetworkAcceptanceSpec.RecordGameplay(
	capture: Capture,
	sequence: unknown,
	applied: unknown,
	outcomeCode: unknown
): boolean
	if capture.Active ~= true then
		return false
	end
	if not integerInRange(sequence, 1, NetworkAcceptanceSpec.MaximumSequence) then
		capture.GameplayConsistencyErrorCount += 1
		return false
	end
	local requestSequence = sequence :: number
	if capture.AcceptedSequences[requestSequence] ~= true
		or capture.GameplaySeenSequences[requestSequence] == true
	then
		capture.GameplayConsistencyErrorCount += 1
		return false
	end
	capture.GameplaySeenSequences[requestSequence] = true
	capture.GameplayObservedCount += 1
	local didApply = applied == true
	if didApply then
		capture.GameplayAppliedCount += 1
	else
		capture.GameplayRejectedCount += 1
	end
	if type(outcomeCode) ~= "string"
		or #outcomeCode == 0
		or (didApply and outcomeCode ~= "APPLIED")
		or (not didApply and outcomeCode == "APPLIED")
	then
		capture.GameplayConsistencyErrorCount += 1
	end
	return true
end

function NetworkAcceptanceSpec.EvaluateCapture(capture: Capture): ScenarioResult
	local result = emptyScenarioResult(capture, if capture.Active then "COLLECTING" else "INVALID")
	local sampleCount = #capture.AgesSeconds
	if sampleCount > 0 then
		local sorted = {}
		local total = 0
		for _, age in capture.AgesSeconds do
			table.insert(sorted, age)
			total += age
		end
		table.sort(sorted)
		result.AverageAgeMs = roundedMilliseconds(total / sampleCount)
		result.P95AgeMs = roundedMilliseconds(sorted[math.max(1, math.ceil(sampleCount * 0.95))])
		result.MaximumAgeMs = roundedMilliseconds(sorted[sampleCount])
	end
	if capture.Active then
		return result
	end

	result.Ready = true
	local scenario = scenarios[capture.ScenarioId]
	if not scenario then
		result.Code = "INVALID_CONTEXT"
	elseif scenario.RequiresPacketLoss
		and (capture.PacketLossPercent < NetworkAcceptanceSpec.MinimumPacketLossPercent
			or capture.PacketLossPercent > NetworkAcceptanceSpec.MaximumPacketLossPercent)
	then
		result.Code = "PACKET_LOSS_CONTEXT_REQUIRED"
	elseif capture.ReceivedCount ~= capture.ExpectedCount then
		result.Code = "DELIVERY_INCOMPLETE"
	elseif result.SequenceViolationCount > 0 then
		result.Code = "SEQUENCE_VIOLATION"
	elseif capture.InvalidAgeCount > 0 or sampleCount ~= capture.ExpectedCount then
		result.Code = "INVALID_AGE"
	elseif result.AcceptancePercent < NetworkAcceptanceSpec.MinimumAcceptancePercent then
		result.Code = "ACCEPTANCE_LOW"
	elseif result.InTargetPercent < NetworkAcceptanceSpec.MinimumInTargetPercent then
		result.Code = if scenario.RequiresPacketLoss then "DELIVERY_AGE_HIGH" else "TARGET_AGE_MISMATCH"
	elseif scenario.TargetAgeMs ~= nil
		and (result.AverageAgeMs < scenario.MinimumAgeMs or result.AverageAgeMs > scenario.MaximumAgeMs)
	then
		result.Code = "TARGET_AGE_MISMATCH"
	elseif result.GameplayObservedCount ~= result.AcceptedCount then
		result.Code = "GAMEPLAY_OUTCOME_INCOMPLETE"
	elseif result.GameplayViolationCount > 0 then
		result.Code = "GAMEPLAY_OUTCOME_INVALID"
	elseif result.GameplayApplicationPercent < NetworkAcceptanceSpec.MinimumGameplayApplicationPercent then
		result.Code = "GAMEPLAY_APPLICATION_LOW"
	else
		result.Code = "PASS"
		result.Passed = true
	end
	return result
end

function NetworkAcceptanceSpec.FinalizeCapture(capture: Capture): ScenarioResult
	capture.Active = false
	return NetworkAcceptanceSpec.EvaluateCapture(capture)
end

function NetworkAcceptanceSpec.CreateSuite(): Suite
	return {
		Results = {},
	}
end

function NetworkAcceptanceSpec.ApplyResult(suite: Suite, result: ScenarioResult): boolean
	if result.Ready ~= true or not scenarios[result.ScenarioId] then
		return false
	end
	suite.Results[result.ScenarioId] = result
	return true
end

function NetworkAcceptanceSpec.EvaluateSuite(suite: Suite): SuiteResult
	local completed = 0
	local firstFailure = nil
	for _, scenarioId in scenarioOrder do
		local result = suite.Results[scenarioId]
		if result then
			completed += 1
			if result.Passed ~= true and firstFailure == nil then
				firstFailure = scenarioId .. "_" .. result.Code
			end
		else
			return {
				Ready = false,
				Passed = false,
				Code = "SCENARIO_PENDING",
				CompletedScenarios = completed,
				RequiredScenarios = #scenarioOrder,
				PendingScenarioId = scenarioId,
			}
		end
	end
	return {
		Ready = true,
		Passed = firstFailure == nil,
		Code = firstFailure or "PASS",
		CompletedScenarios = completed,
		RequiredScenarios = #scenarioOrder,
		PendingScenarioId = "",
	}
end

return NetworkAcceptanceSpec
