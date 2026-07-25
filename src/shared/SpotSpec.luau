--!strict

local SpotSpec = {
	Version = 1,
	DurationSeconds = 6,
	CooldownSeconds = 1.25,
	RejectedResponseFloorSeconds = 0.2,
	SyncCooldownSeconds = 0.5,
	InfantryRange = 650,
	VehicleRange = 1100,
	MarkerMaxDistance = 1400,
	TargetTypes = {
		PLAYER = "PLAYER",
		VEHICLE = "VEHICLE",
	},
}

local function isFiniteNumber(value: any): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

function SpotSpec.IsValidUnitComponents(x: any, y: any, z: any): boolean
	if typeof(x) ~= "number"
		or typeof(y) ~= "number"
		or typeof(z) ~= "number"
		or not isFiniteNumber(x)
		or not isFiniteNumber(y)
		or not isFiniteNumber(z)
	then
		return false
	end
	local magnitudeSquared = x * x + y * y + z * z
	return magnitudeSquared > 0.64 and magnitudeSquared < 1.44
end

function SpotSpec.TargetKey(targetType: any, targetId: any): string?
	if targetType == SpotSpec.TargetTypes.PLAYER
		and typeof(targetId) == "number"
		and targetId ~= 0
		and targetId == math.floor(targetId)
	then
		return "P:" .. tostring(targetId)
	end
	if targetType == SpotSpec.TargetTypes.VEHICLE
		and typeof(targetId) == "string"
		and targetId ~= ""
		and #targetId <= 64
	then
		return "V:" .. targetId
	end
	return nil
end

function SpotSpec.IsActive(expiresAt: any, now: any): boolean
	return typeof(expiresAt) == "number"
		and typeof(now) == "number"
		and isFiniteNumber(expiresAt)
		and isFiniteNumber(now)
		and expiresAt > now
end

function SpotSpec.CanAwardAssist(
	spotterUserId: any,
	killerUserId: any,
	sameTeam: any,
	expiresAt: any,
	now: any
): boolean
	return typeof(spotterUserId) == "number"
		and spotterUserId ~= 0
		and spotterUserId == math.floor(spotterUserId)
		and typeof(killerUserId) == "number"
		and killerUserId ~= 0
		and killerUserId == math.floor(killerUserId)
		and spotterUserId ~= killerUserId
		and sameTeam == true
		and SpotSpec.IsActive(expiresAt, now)
end

return SpotSpec
