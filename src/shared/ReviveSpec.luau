--!strict

local ReviveSpec = {
	Version = 1,
	AllyEligibilityRadius = 36,
	InteractionRange = 9,
	BleedoutSeconds = 12,
	HoldSeconds = 2.75,
	RevivedHealth = 45,
	RequestCooldownSeconds = 0.15,
	MarkerMaxDistance = 300,
	MaxSafeUserIdMagnitude = 9007199254740991,
}

function ReviveSpec.IsValidUserId(value)
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
		and value ~= 0
		and value == math.floor(value)
		and math.abs(value) <= ReviveSpec.MaxSafeUserIdMagnitude
end

function ReviveSpec.Progress(startedAt, now)
	if typeof(startedAt) ~= "number" or typeof(now) ~= "number" or now <= startedAt then
		return 0
	end
	return math.clamp((now - startedAt) / ReviveSpec.HoldSeconds, 0, 1)
end

function ReviveSpec.CanInteract(distance, sameTeam, reviverAlive, targetDowned)
	return typeof(distance) == "number"
		and distance >= 0
		and distance <= ReviveSpec.InteractionRange
		and sameTeam == true
		and reviverAlive == true
		and targetDowned == true
end

return ReviveSpec
