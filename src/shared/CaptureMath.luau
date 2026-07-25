--!strict

local CaptureMath = {}

export type StepInput = {
	TeamIds: { number },
	Counts: { [number]: number? },
	OwnerTeamId: number,
	CaptureTeamId: number,
	Progress: number,
	DeltaTime: number,
	CaptureSeconds: number,
	RecoverySeconds: number,
	EmptyDecaySeconds: number,
	AdvantageMultipliers: { number }?,
}

export type StepResult = {
	CaptureTeamId: number,
	Progress: number,
	Contested: boolean,
	LeadingTeamId: number,
	LeadAdvantage: number,
	Multiplier: number,
	CapturedTeamId: number,
}

local DEFAULT_ADVANTAGE_MULTIPLIERS: { number } = { 1, 1.35, 1.6 }
CaptureMath.AdvantageMultipliers = DEFAULT_ADVANTAGE_MULTIPLIERS

local function finiteNumber(value: unknown, fallback: number): number
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return fallback
	end
	return value
end

local function normalizedCount(value: unknown): number
	return math.max(0, math.floor(finiteNumber(value, 0)))
end

function CaptureMath.ResolveLeader(teamIds: { number }, counts: { [number]: number? }): (number, number, boolean)
	local highest = 0
	local secondHighest = 0
	local leaderId = 0
	local leadersAtHighest = 0

	for _, teamId in teamIds do
		local count = normalizedCount(counts[teamId])
		if count > highest then
			secondHighest = highest
			highest = count
			leaderId = teamId
			leadersAtHighest = 1
		elseif count == highest and count > 0 then
			secondHighest = highest
			leadersAtHighest += 1
		elseif count > secondHighest then
			secondHighest = count
		end
	end

	if highest <= 0 then
		return 0, 0, false
	end
	if leadersAtHighest > 1 then
		return 0, 0, true
	end
	return leaderId, math.max(1, highest - secondHighest), false
end

function CaptureMath.MultiplierForAdvantage(advantage: unknown, multipliers: { number }?): number
	local source = multipliers or CaptureMath.AdvantageMultipliers
	if #source == 0 then
		return 1
	end
	local index = math.clamp(math.floor(finiteNumber(advantage, 1)), 1, #source)
	return math.max(0.01, finiteNumber(source[index], 1))
end

function CaptureMath.Step(input: StepInput): StepResult
	local leaderId, advantage, tied = CaptureMath.ResolveLeader(input.TeamIds, input.Counts)
	local captureTeamId = normalizedCount(input.CaptureTeamId)
	local ownerTeamId = normalizedCount(input.OwnerTeamId)
	local progress = math.clamp(finiteNumber(input.Progress, 0), 0, 1)
	local deltaTime = math.max(0, finiteNumber(input.DeltaTime, 0))
	local captureSeconds = math.max(0.001, finiteNumber(input.CaptureSeconds, 1))
	local recoverySeconds = math.max(0.001, finiteNumber(input.RecoverySeconds, 1))
	local emptyDecaySeconds = math.max(0.001, finiteNumber(input.EmptyDecaySeconds, 1))
	local multiplier = if leaderId ~= 0
		then CaptureMath.MultiplierForAdvantage(advantage, input.AdvantageMultipliers)
		else 1
	local capturedTeamId = 0

	if tied then
		-- Equal leaders freeze the current state.
	elseif leaderId ~= 0 then
		if leaderId == ownerTeamId then
			progress = math.max(0, progress - deltaTime * multiplier / recoverySeconds)
			if progress <= 0 then
				captureTeamId = 0
			end
		elseif captureTeamId == 0 or captureTeamId == leaderId then
			captureTeamId = leaderId
			progress = math.min(1, progress + deltaTime * multiplier / captureSeconds)
		else
			progress = math.max(0, progress - deltaTime * multiplier / recoverySeconds)
			if progress <= 0 then
				captureTeamId = leaderId
			end
		end
	else
		progress = math.max(0, progress - deltaTime / emptyDecaySeconds)
		if progress <= 0 then
			captureTeamId = 0
		end
	end

	if progress >= 1 and captureTeamId ~= 0 then
		capturedTeamId = captureTeamId
		captureTeamId = 0
		progress = 0
	end

	return {
		CaptureTeamId = captureTeamId,
		Progress = progress,
		Contested = tied,
		LeadingTeamId = leaderId,
		LeadAdvantage = advantage,
		Multiplier = multiplier,
		CapturedTeamId = capturedTeamId,
	}
end

return CaptureMath
