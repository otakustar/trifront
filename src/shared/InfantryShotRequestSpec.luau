--!strict

export type Evaluation = {
	Accepted: boolean,
	Code: string,
	AgeSeconds: number,
	NextSequence: number,
}

local codeOrder = {
	"INITIAL",
	"ACCEPTED",
	"MALFORMED",
	"INVALID_VERSION",
	"INVALID_SEQUENCE",
	"INVALID_TIME",
	"DUPLICATE",
	"OUT_OF_ORDER",
	"FUTURE",
	"STALE",
	"DIRECTION",
}

local codes = {}
for _, code in codeOrder do
	codes[code] = code
end

local InfantryShotRequestSpec = {
	Version = 1,
	MaximumAgeSeconds = 0.5,
	MaximumFutureLeadSeconds = 0.1,
	HighLatencyAcceptanceSeconds = 0.35,
	MinimumSequence = 1,
	MaximumSequence = 2147483647,
	MaximumTimestamp = 1e12,
	CodeOrder = codeOrder,
	Codes = codes,
}

local function finite(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function InfantryShotRequestSpec.IsSequence(value: unknown, allowZero: boolean?): boolean
	if not finite(value) then
		return false
	end
	local numberValue = value :: number
	local minimum = if allowZero == true then 0 else InfantryShotRequestSpec.MinimumSequence
	return numberValue >= minimum
		and numberValue <= InfantryShotRequestSpec.MaximumSequence
		and numberValue == math.floor(numberValue)
end

function InfantryShotRequestSpec.Evaluate(
	version: unknown,
	sequence: unknown,
	clientServerTime: unknown,
	serverTime: unknown,
	lastSequence: unknown
): Evaluation
	local currentSequence = if InfantryShotRequestSpec.IsSequence(lastSequence, true)
		then lastSequence :: number
		else 0
	local function reject(code: string, ageSeconds: number?, nextSequence: number?): Evaluation
		return {
			Accepted = false,
			Code = code,
			AgeSeconds = ageSeconds or 0,
			NextSequence = nextSequence or currentSequence,
		}
	end

	if version ~= InfantryShotRequestSpec.Version then
		return reject(codes.INVALID_VERSION)
	end
	if not InfantryShotRequestSpec.IsSequence(sequence, false) then
		return reject(codes.INVALID_SEQUENCE)
	end
	if not InfantryShotRequestSpec.IsSequence(lastSequence, true) then
		return reject(codes.INVALID_SEQUENCE)
	end
	if not finite(clientServerTime)
		or not finite(serverTime)
		or (clientServerTime :: number) < 0
		or (serverTime :: number) < 0
		or (clientServerTime :: number) > InfantryShotRequestSpec.MaximumTimestamp
		or (serverTime :: number) > InfantryShotRequestSpec.MaximumTimestamp
	then
		return reject(codes.INVALID_TIME)
	end

	local requestSequence = sequence :: number
	if requestSequence == currentSequence then
		return reject(codes.DUPLICATE)
	end
	if requestSequence < currentSequence then
		return reject(codes.OUT_OF_ORDER)
	end

	local ageSeconds = (serverTime :: number) - (clientServerTime :: number)
	if ageSeconds < -InfantryShotRequestSpec.MaximumFutureLeadSeconds then
		return reject(codes.FUTURE, ageSeconds, requestSequence)
	end
	if ageSeconds > InfantryShotRequestSpec.MaximumAgeSeconds then
		return reject(codes.STALE, ageSeconds, requestSequence)
	end
	return {
		Accepted = true,
		Code = codes.ACCEPTED,
		AgeSeconds = ageSeconds,
		NextSequence = requestSequence,
	}
end

return InfantryShotRequestSpec
