--!strict

export type Vector = {
	X: number,
	Y: number,
	Z: number,
}

export type AgeResult = {
	Eligible: boolean,
	Code: string,
	AgeSeconds: number,
}

export type HistoryResult = {
	Eligible: boolean,
	Code: string,
	LowerIndex: number,
	UpperIndex: number,
	Alpha: number,
	SampleTime: number,
}

export type ObservationResult = {
	Code: string,
	CurrentUserId: number,
	CandidateUserId: number,
	ShadowCandidate: boolean,
	MayApplyDamage: boolean,
}

local codeOrder = {
	"INITIAL",
	"ELIGIBLE",
	"INVALID_TIME",
	"FUTURE",
	"STALE",
	"EMPTY_HISTORY",
	"INVALID_HISTORY",
	"INTERPOLATED",
	"NEAREST",
	"NO_HISTORY",
	"MISS",
	"CURRENT_ONLY",
	"MATCH",
	"SHADOW_HIT",
	"DIVERGENT_TARGET",
	"FRIENDLY_BLOCKED",
	"OCCLUDED",
	"NO_SHOOTER_HISTORY",
	"ROUND_INACTIVE",
	"ERROR",
}

local codes = {}
for _, code in codeOrder do
	codes[code] = code
end

local FLOAT_EPSILON = 1e-9

local LagCompensationSpec = {
	Version = 1,
	Mode = "SHADOW_ONLY",
	SampleIntervalSeconds = 0.05,
	HistorySeconds = 0.75,
	MaximumSnapshots = 18,
	MaximumRewindSeconds = 0.5,
	NearestSampleToleranceSeconds = 0.075,
	MaximumInterpolationGapSeconds = 0.125,
	MaximumRayDistanceStuds = 1500,
	MaximumCoordinateMagnitude = 1e7,
	StaticSurfacePaddingStuds = 0.05,
	BodyHalfSize = { X = 1.75, Y = 2.75, Z = 1.5 },
	HeadRadius = 1.05,
	HeadPriorityPaddingStuds = 0.15,
	CodeOrder = codeOrder,
	Codes = codes,
}

function LagCompensationSpec.IsFiniteNumber(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function LagCompensationSpec.IsVector(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local candidate = value :: any
	return LagCompensationSpec.IsFiniteNumber(candidate.X)
		and LagCompensationSpec.IsFiniteNumber(candidate.Y)
		and LagCompensationSpec.IsFiniteNumber(candidate.Z)
		and math.abs(candidate.X) <= LagCompensationSpec.MaximumCoordinateMagnitude
		and math.abs(candidate.Y) <= LagCompensationSpec.MaximumCoordinateMagnitude
		and math.abs(candidate.Z) <= LagCompensationSpec.MaximumCoordinateMagnitude
end

local function asUserId(value: unknown): number
	if not LagCompensationSpec.IsFiniteNumber(value) then
		return 0
	end
	local userId = value :: number
	if userId <= 0 or userId ~= math.floor(userId) then
		return 0
	end
	return userId
end

local function magnitude(vector: Vector): number
	return math.sqrt(vector.X * vector.X + vector.Y * vector.Y + vector.Z * vector.Z)
end

local function normalize(vector: Vector): Vector?
	local length = magnitude(vector)
	if length <= 1e-8 then
		return nil
	end
	return {
		X = vector.X / length,
		Y = vector.Y / length,
		Z = vector.Z / length,
	}
end

local function dot(left: Vector, right: Vector): number
	return left.X * right.X + left.Y * right.Y + left.Z * right.Z
end

function LagCompensationSpec.ResolveAge(ageSeconds: unknown): AgeResult
	if not LagCompensationSpec.IsFiniteNumber(ageSeconds) then
		return { Eligible = false, Code = codes.INVALID_TIME, AgeSeconds = 0 }
	end
	local age = ageSeconds :: number
	if age < 0 then
		return { Eligible = false, Code = codes.FUTURE, AgeSeconds = age }
	end
	if age > LagCompensationSpec.MaximumRewindSeconds then
		return { Eligible = false, Code = codes.STALE, AgeSeconds = age }
	end
	return { Eligible = true, Code = codes.ELIGIBLE, AgeSeconds = age }
end

local function historyResult(code: string, lowerIndex: number?, upperIndex: number?, alpha: number?, sampleTime: number?): HistoryResult
	return {
		Eligible = code == codes.INTERPOLATED or code == codes.NEAREST,
		Code = code,
		LowerIndex = lowerIndex or 0,
		UpperIndex = upperIndex or 0,
		Alpha = alpha or 0,
		SampleTime = sampleTime or 0,
	}
end

function LagCompensationSpec.ResolveHistoryWindow(history: unknown, shotTime: unknown): HistoryResult
	if not LagCompensationSpec.IsFiniteNumber(shotTime) then
		return historyResult(codes.INVALID_TIME)
	end
	if type(history) ~= "table" or #history == 0 then
		return historyResult(codes.EMPTY_HISTORY)
	end

	local samples = history :: any
	local previousTime = -math.huge
	for index = 1, #samples do
		local sample = samples[index]
		if type(sample) ~= "table" or not LagCompensationSpec.IsFiniteNumber(sample.ServerTime) then
			return historyResult(codes.INVALID_HISTORY)
		end
		if sample.ServerTime <= previousTime then
			return historyResult(codes.INVALID_HISTORY)
		end
		previousTime = sample.ServerTime
	end

	local targetTime = shotTime :: number
	local firstTime = samples[1].ServerTime :: number
	local lastIndex = #samples
	local lastTime = samples[lastIndex].ServerTime :: number
	if targetTime <= firstTime then
		local distance = firstTime - targetTime
		if distance <= LagCompensationSpec.NearestSampleToleranceSeconds + FLOAT_EPSILON then
			return historyResult(codes.NEAREST, 1, 1, 0, firstTime)
		end
		return historyResult(codes.NO_HISTORY)
	end
	if targetTime >= lastTime then
		local distance = targetTime - lastTime
		if distance <= LagCompensationSpec.NearestSampleToleranceSeconds + FLOAT_EPSILON then
			return historyResult(codes.NEAREST, lastIndex, lastIndex, 0, lastTime)
		end
		return historyResult(codes.NO_HISTORY)
	end

	for index = 1, lastIndex - 1 do
		local lowerTime = samples[index].ServerTime :: number
		local upperTime = samples[index + 1].ServerTime :: number
		if targetTime == lowerTime then
			return historyResult(codes.NEAREST, index, index, 0, lowerTime)
		end
		if targetTime == upperTime then
			return historyResult(codes.NEAREST, index + 1, index + 1, 0, upperTime)
		end
		if targetTime > lowerTime and targetTime < upperTime then
			local gap = upperTime - lowerTime
			if gap <= LagCompensationSpec.MaximumInterpolationGapSeconds + FLOAT_EPSILON then
				local alpha = (targetTime - lowerTime) / gap
				return historyResult(codes.INTERPOLATED, index, index + 1, alpha, targetTime)
			end
			local lowerDistance = targetTime - lowerTime
			local upperDistance = upperTime - targetTime
			if math.min(lowerDistance, upperDistance) <= LagCompensationSpec.NearestSampleToleranceSeconds + FLOAT_EPSILON then
				if lowerDistance <= upperDistance then
					return historyResult(codes.NEAREST, index, index, 0, lowerTime)
				end
				return historyResult(codes.NEAREST, index + 1, index + 1, 0, upperTime)
			end
			return historyResult(codes.NO_HISTORY)
		end
	end
	return historyResult(codes.NO_HISTORY)
end

function LagCompensationSpec.RaySphereDistance(
	originValue: unknown,
	directionValue: unknown,
	centerValue: unknown,
	radiusValue: unknown,
	maximumDistanceValue: unknown
): number?
	if not LagCompensationSpec.IsVector(originValue)
		or not LagCompensationSpec.IsVector(directionValue)
		or not LagCompensationSpec.IsVector(centerValue)
		or not LagCompensationSpec.IsFiniteNumber(radiusValue)
		or not LagCompensationSpec.IsFiniteNumber(maximumDistanceValue)
	then
		return nil
	end
	local origin = originValue :: Vector
	local direction = normalize(directionValue :: Vector)
	local center = centerValue :: Vector
	local radius = radiusValue :: number
	local maximumDistance = maximumDistanceValue :: number
	if not direction or radius <= 0 or maximumDistance < 0 or maximumDistance > LagCompensationSpec.MaximumRayDistanceStuds then
		return nil
	end
	local offset = {
		X = origin.X - center.X,
		Y = origin.Y - center.Y,
		Z = origin.Z - center.Z,
	}
	local offsetLengthSquared = dot(offset, offset)
	local radiusSquared = radius * radius
	if offsetLengthSquared <= radiusSquared then
		return 0
	end
	local projection = dot(offset, direction)
	if projection > 0 then
		return nil
	end
	local discriminant = projection * projection - (offsetLengthSquared - radiusSquared)
	if discriminant < 0 then
		return nil
	end
	local distance = -projection - math.sqrt(discriminant)
	if not LagCompensationSpec.IsFiniteNumber(distance) or distance < 0 or distance > maximumDistance then
		return nil
	end
	return distance
end

function LagCompensationSpec.RayAabbDistance(
	originValue: unknown,
	directionValue: unknown,
	centerValue: unknown,
	halfSizeValue: unknown,
	maximumDistanceValue: unknown
): number?
	if not LagCompensationSpec.IsVector(originValue)
		or not LagCompensationSpec.IsVector(directionValue)
		or not LagCompensationSpec.IsVector(centerValue)
		or not LagCompensationSpec.IsVector(halfSizeValue)
		or not LagCompensationSpec.IsFiniteNumber(maximumDistanceValue)
	then
		return nil
	end
	local origin = originValue :: Vector
	local direction = normalize(directionValue :: Vector)
	local center = centerValue :: Vector
	local halfSize = halfSizeValue :: Vector
	local maximumDistance = maximumDistanceValue :: number
	if not direction
		or halfSize.X <= 0
		or halfSize.Y <= 0
		or halfSize.Z <= 0
		or maximumDistance < 0
		or maximumDistance > LagCompensationSpec.MaximumRayDistanceStuds
	then
		return nil
	end

	local minimumDistance = 0
	local maximumHitDistance = maximumDistance
	local originByAxis = origin :: any
	local directionByAxis = direction :: any
	local centerByAxis = center :: any
	local halfSizeByAxis = halfSize :: any
	for _, axis in { "X", "Y", "Z" } do
		local axisOrigin = originByAxis[axis]
		local axisDirection = directionByAxis[axis]
		local minimum = centerByAxis[axis] - halfSizeByAxis[axis]
		local maximum = centerByAxis[axis] + halfSizeByAxis[axis]
		if math.abs(axisDirection) <= 1e-8 then
			if axisOrigin < minimum or axisOrigin > maximum then
				return nil
			end
		else
			local first = (minimum - axisOrigin) / axisDirection
			local second = (maximum - axisOrigin) / axisDirection
			if first > second then
				first, second = second, first
			end
			minimumDistance = math.max(minimumDistance, first)
			maximumHitDistance = math.min(maximumHitDistance, second)
			if minimumDistance > maximumHitDistance then
				return nil
			end
		end
	end
	if maximumHitDistance < 0 or minimumDistance > maximumDistance then
		return nil
	end
	local distance = math.max(0, minimumDistance)
	return if LagCompensationSpec.IsFiniteNumber(distance) then distance else nil
end

function LagCompensationSpec.ResolveObservation(
	currentUserIdValue: unknown,
	candidateUserIdValue: unknown,
	candidateFriendly: unknown,
	occluded: unknown
): ObservationResult
	local currentUserId = asUserId(currentUserIdValue)
	local candidateUserId = asUserId(candidateUserIdValue)
	local code = codes.MISS
	if candidateUserId == 0 then
		if currentUserId > 0 then
			code = codes.CURRENT_ONLY
		end
	elseif occluded == true then
		code = codes.OCCLUDED
	elseif candidateFriendly == true then
		code = codes.FRIENDLY_BLOCKED
	elseif currentUserId == candidateUserId then
		code = codes.MATCH
	elseif currentUserId == 0 then
		code = codes.SHADOW_HIT
	else
		code = codes.DIVERGENT_TARGET
	end
	return {
		Code = code,
		CurrentUserId = currentUserId,
		CandidateUserId = candidateUserId,
		ShadowCandidate = code == codes.SHADOW_HIT or code == codes.DIVERGENT_TARGET,
		MayApplyDamage = false,
	}
end

return LagCompensationSpec
