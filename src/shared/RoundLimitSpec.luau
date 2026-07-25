--!strict

export type Resolution = {
	WinnerTeamId: number,
	Phase: string,
	Code: string,
}

local RoundLimitSpec = {
	Version = 1,
	TeamCount = 3,
	BaseCount = 3,
	MinimumSeconds = 60,
	MaximumSeconds = 20 * 60,
	MaximumAllowedSeconds = 60 * 60,
	Codes = {
		TOTAL_CONTROL = "TOTAL_CONTROL",
		TIME_LIMIT_DRAW = "TIME_LIMIT_DRAW",
	},
}

local function finiteNumber(value: unknown): number?
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	return value
end

local function integerInRange(value: unknown, minimum: number, maximum: number): number?
	local numberValue = finiteNumber(value)
	if numberValue == nil
		or numberValue ~= math.floor(numberValue)
		or numberValue < minimum
		or numberValue > maximum
	then
		return nil
	end
	return numberValue
end

function RoundLimitSpec.Validate(maximumSeconds: unknown): (boolean, string)
	local resolved = integerInRange(
		maximumSeconds,
		RoundLimitSpec.MinimumSeconds,
		RoundLimitSpec.MaximumAllowedSeconds
	)
	if resolved then
		return true, "OK"
	end
	return false, "ROUND_MAXIMUM_SECONDS_INVALID"
end

function RoundLimitSpec.ResolveTimeout(ownerTeamIds: unknown): Resolution?
	if typeof(ownerTeamIds) ~= "table" then
		return nil
	end

	local count = 0
	for index, _ in ownerTeamIds do
		if integerInRange(index, 1, RoundLimitSpec.BaseCount) == nil then
			return nil
		end
		count += 1
	end
	if count ~= RoundLimitSpec.BaseCount then
		return nil
	end

	local firstOwner = nil
	local totalControl = true
	for index = 1, RoundLimitSpec.BaseCount do
		local ownerTeamId = integerInRange(
			(ownerTeamIds :: { unknown })[index],
			1,
			RoundLimitSpec.TeamCount
		)
		if ownerTeamId == nil then
			return nil
		end
		if firstOwner == nil then
			firstOwner = ownerTeamId
		elseif ownerTeamId ~= firstOwner then
			totalControl = false
		end
	end

	if totalControl and firstOwner then
		return {
			WinnerTeamId = firstOwner,
			Phase = "Victory",
			Code = RoundLimitSpec.Codes.TOTAL_CONTROL,
		}
	end
	return {
		WinnerTeamId = 0,
		Phase = "Draw",
		Code = RoundLimitSpec.Codes.TIME_LIMIT_DRAW,
	}
end

function RoundLimitSpec.SecondsRemaining(endsAt: unknown, now: unknown): number
	local safeEndsAt = finiteNumber(endsAt)
	local safeNow = finiteNumber(now)
	if safeEndsAt == nil or safeNow == nil then
		return 0
	end
	local difference = finiteNumber(safeEndsAt - safeNow)
	if difference == nil then
		return 0
	end
	return math.max(0, math.ceil(difference))
end

function RoundLimitSpec.FormatClock(seconds: unknown): string
	local safeSeconds = finiteNumber(seconds)
	if safeSeconds == nil
		or safeSeconds <= 0
		or safeSeconds > RoundLimitSpec.MaximumAllowedSeconds
	then
		return "00:00"
	end
	local wholeSeconds = math.ceil(safeSeconds)
	local minutes = math.floor(wholeSeconds / 60)
	local remainder = wholeSeconds % 60
	return string.format("%02d:%02d", minutes, remainder)
end

local valid, code = RoundLimitSpec.Validate(RoundLimitSpec.MaximumSeconds)
assert(valid, "Round limit rejected: " .. code)

return RoundLimitSpec
