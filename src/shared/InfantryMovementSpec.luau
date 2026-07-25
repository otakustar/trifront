--!strict

export type SprintConditions = {
	RoundActive: boolean,
	Infantry: boolean,
	Alive: boolean,
	Downed: boolean,
	Seated: boolean,
	Reloading: boolean,
	MovementMagnitude: number,
	ForwardIntent: number,
}

local InfantryMovementSpec = {
	Version = 1,
	DefaultState = "WALK",
	StateOrder = { "WALK", "SPRINT" },
	SprintMultiplier = 1.30,
	MinimumForwardIntent = 0.55,
	TouchEngageMagnitude = 0.92,
	TouchReleaseMagnitude = 0.72,
	TouchEngageSeconds = 0.45,
	ValidationIntervalSeconds = 0.10,
	MinimumBaseWalkSpeed = 1,
	MaximumBaseWalkSpeed = 40,
	CancelReasonOrder = {
		"CHARACTER",
		"ROUND",
		"DEAD",
		"DOWNED",
		"SEATED",
		"RELOAD",
		"FIRE",
		"TACTICAL",
		"REVIVE",
		"VEHICLE",
		"LOADOUT",
		"SQUAD_DEPLOY",
	},
}

local stateById = {
	WALK = true,
	SPRINT = true,
}

local cancelReasonById = {}
for _, reasonId in InfantryMovementSpec.CancelReasonOrder do
	cancelReasonById[reasonId] = true
end

function InfantryMovementSpec.IsFiniteNumber(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function InfantryMovementSpec.NormalizeState(stateId: unknown): string
	return if type(stateId) == "string" and stateById[stateId] then stateId else InfantryMovementSpec.DefaultState
end

function InfantryMovementSpec.IsCancelReason(reasonId: unknown): boolean
	return type(reasonId) == "string" and cancelReasonById[reasonId] == true
end

function InfantryMovementSpec.ResolveEffectiveWalkSpeed(baseWalkSpeed: unknown, stateId: unknown): number?
	if not InfantryMovementSpec.IsFiniteNumber(baseWalkSpeed) then
		return nil
	end
	local base = baseWalkSpeed :: number
	if base < InfantryMovementSpec.MinimumBaseWalkSpeed or base > InfantryMovementSpec.MaximumBaseWalkSpeed then
		return nil
	end
	local multiplier = if InfantryMovementSpec.NormalizeState(stateId) == "SPRINT"
		then InfantryMovementSpec.SprintMultiplier
		else 1
	return base * multiplier
end

function InfantryMovementSpec.CanSprint(conditions: unknown): boolean
	if type(conditions) ~= "table" then
		return false
	end
	local resolved = conditions :: any
	return resolved.RoundActive == true
		and resolved.Infantry == true
		and resolved.Alive == true
		and resolved.Downed ~= true
		and resolved.Seated ~= true
		and resolved.Reloading ~= true
		and InfantryMovementSpec.IsFiniteNumber(resolved.MovementMagnitude)
		and resolved.MovementMagnitude >= InfantryMovementSpec.MinimumForwardIntent
		and InfantryMovementSpec.IsFiniteNumber(resolved.ForwardIntent)
		and resolved.ForwardIntent >= InfantryMovementSpec.MinimumForwardIntent
end

function InfantryMovementSpec.ResolveState(desiredSprint: unknown, conditions: unknown): string
	return if desiredSprint == true and InfantryMovementSpec.CanSprint(conditions) then "SPRINT" else "WALK"
end

function InfantryMovementSpec.TouchShouldSprint(
	active: unknown,
	movementMagnitude: unknown,
	forwardIntent: unknown,
	heldSeconds: unknown
): boolean
	if not InfantryMovementSpec.IsFiniteNumber(movementMagnitude)
		or not InfantryMovementSpec.IsFiniteNumber(forwardIntent)
		or not InfantryMovementSpec.IsFiniteNumber(heldSeconds)
	then
		return false
	end
	local magnitude = movementMagnitude :: number
	local forward = forwardIntent :: number
	local held = heldSeconds :: number
	if active == true then
		return magnitude >= InfantryMovementSpec.TouchReleaseMagnitude
			and forward >= InfantryMovementSpec.MinimumForwardIntent
	end
	return magnitude >= InfantryMovementSpec.TouchEngageMagnitude
		and forward >= InfantryMovementSpec.MinimumForwardIntent
		and held >= InfantryMovementSpec.TouchEngageSeconds
end

return InfantryMovementSpec
