--!strict

local MAX_SAFE_INTEGER = 9007199254740991

local CombatIntegritySpec = {
	Version = 1,
	ActiveRoundPhase = "Active",
	RifleVisualOffset = 1.5,
	ThrowableSpawnOffset = 2,
	MinimumThrowableLaunchDistance = 0.2,
	SurfacePadding = 0.08,
	ProjectileBodyOrder = {
		"TACTICAL_FRAG",
		"TACTICAL_SMOKE",
		"TACTICAL_FIELD_SUPPLY",
	},
	ProjectileBodies = {
		TACTICAL_FRAG = {
			Shape = "Sphere",
			Size = { 1.05, 1.05, 1.05 },
		},
		TACTICAL_SMOKE = {
			Shape = "Sphere",
			Size = { 1.05, 1.05, 1.05 },
		},
		TACTICAL_FIELD_SUPPLY = {
			Shape = "Block",
			Size = { 2.35, 1.25, 1.75 },
		},
	},
}

function CombatIntegritySpec.IsFiniteNumber(value)
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function CombatIntegritySpec.IsActiveRound(roundPhase)
	return roundPhase == CombatIntegritySpec.ActiveRoundPhase
end

function CombatIntegritySpec.CanAct(roundPhase, health, downed)
	return CombatIntegritySpec.IsActiveRound(roundPhase)
		and CombatIntegritySpec.IsFiniteNumber(health)
		and health > 0
		and downed ~= true
end

function CombatIntegritySpec.SafeLaunchDistance(desiredDistance, obstructionDistance)
	if not CombatIntegritySpec.IsFiniteNumber(desiredDistance) or desiredDistance <= 0 then
		return 0
	end
	if obstructionDistance == nil then
		return desiredDistance
	end
	if not CombatIntegritySpec.IsFiniteNumber(obstructionDistance) or obstructionDistance < 0 then
		return 0
	end
	return math.clamp(
		obstructionDistance - CombatIntegritySpec.SurfacePadding,
		0,
		desiredDistance
	)
end

function CombatIntegritySpec.IsValidUserId(value)
	return CombatIntegritySpec.IsFiniteNumber(value)
		and value ~= 0
		and value == math.floor(value)
		and math.abs(value) <= MAX_SAFE_INTEGER
end

function CombatIntegritySpec.ResolveProjectileBody(itemId)
	if typeof(itemId) ~= "string" then
		return nil
	end
	return CombatIntegritySpec.ProjectileBodies[itemId]
end

return CombatIntegritySpec
