--!strict

local DestructionSpec = {
	Version = 1,
	MaxHealth = 180,
	TankDamageMultiplier = 1.8,
	FragDamageMultiplier = 0.75,
	PartBudget = {
		MaximumCovers = 12,
		MaximumParts = 84,
	},
	ApproachOffsets = {
		{ Id = "LEFT_NEAR", X = -38, Z = -46, Yaw = 12 },
		{ Id = "RIGHT_NEAR", X = 38, Z = -46, Yaw = -12 },
		{ Id = "LEFT_FAR", X = -44, Z = -64, Yaw = -18 },
		{ Id = "RIGHT_FAR", X = 44, Z = -64, Yaw = 18 },
	},
}

function DestructionSpec.DamageAtDistance(maxDamage, radius, distance)
	if typeof(maxDamage) ~= "number" or maxDamage ~= maxDamage or math.abs(maxDamage) >= 1e7 or maxDamage <= 0
		or typeof(radius) ~= "number" or radius ~= radius or math.abs(radius) >= 1e7 or radius <= 0
		or typeof(distance) ~= "number" or distance ~= distance or math.abs(distance) >= 1e7 or distance < 0 or distance > radius
	then
		return 0
	end
	return maxDamage * (1 - (distance / radius) * 0.55)
end

function DestructionSpec.NextHealth(health, damage)
	if typeof(health) ~= "number" or health ~= health or math.abs(health) >= 1e7
		or typeof(damage) ~= "number" or damage ~= damage or math.abs(damage) >= 1e7 or damage <= 0
	then
		return health
	end
	return math.max(0, health - damage)
end

return DestructionSpec
