--!strict

export type AbilityDefinition = {
	Id: string,
	VehicleType: string,
	DisplayName: string,
	ActiveSeconds: number,
	CooldownSeconds: number,
	SpeedMultiplier: number?,
}

export type AbilityState = {
	Ability: AbilityDefinition?,
	CanActivate: boolean,
	Code: string,
	Active: boolean,
	ActiveRemaining: number,
	CooldownRemaining: number,
}

local VehicleAbilitySpec = {
	Version = 1,
	RemoteName = "VehicleAbility",
	ActionId = "TACTICAL",
	SmokeModelName = "TriFrontTankSmoke",
	AbilityOrder = { "TANK_SMOKE", "JET_AFTERBURNER" },
	SmokePartBudget = 5,
	SmokeOffsets = {
		{ -5.5, 1.4, 4.5 },
		{ 0, 1.6, 5.5 },
		{ 5.5, 1.4, 4.5 },
		{ -3, 1.2, 9 },
		{ 3, 1.2, 9 },
	},
	Abilities = {
		TANK_SMOKE = {
			Id = "TANK_SMOKE",
			VehicleType = "Tank",
			DisplayName = "烟幕",
			ActiveSeconds = 8,
			CooldownSeconds = 24,
		},
		JET_AFTERBURNER = {
			Id = "JET_AFTERBURNER",
			VehicleType = "Jet",
			DisplayName = "加力",
			ActiveSeconds = 5,
			CooldownSeconds = 18,
			SpeedMultiplier = 1.28,
		},
	},
}

local abilityByVehicleType: { [string]: AbilityDefinition } = {}
for _, abilityId in VehicleAbilitySpec.AbilityOrder do
	local ability = VehicleAbilitySpec.Abilities[abilityId]
	abilityByVehicleType[ability.VehicleType] = ability
end
VehicleAbilitySpec.AbilityByVehicleType = abilityByVehicleType

local function finite(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function safeEndpoint(value: unknown): number
	return if finite(value) then math.max(0, value :: number) else 0
end

function VehicleAbilitySpec.Resolve(vehicleType: unknown): AbilityDefinition?
	return if typeof(vehicleType) == "string" then abilityByVehicleType[vehicleType] else nil
end

function VehicleAbilitySpec.ActivationWindow(vehicleType: unknown, now: unknown, timingScale: unknown): (number?, number?)
	local ability = VehicleAbilitySpec.Resolve(vehicleType)
	if not ability or not finite(now) then
		return nil, nil
	end
	local scale = if finite(timingScale) then math.clamp(timingScale :: number, 0.01, 1) else 1
	return (now :: number) + ability.ActiveSeconds * scale, (now :: number) + ability.CooldownSeconds * scale
end

function VehicleAbilitySpec.Evaluate(
	vehicleType: unknown,
	now: unknown,
	activeUntil: unknown,
	cooldownEndsAt: unknown,
	roundActive: unknown,
	vehicleAlive: unknown,
	driverValid: unknown
): AbilityState
	local ability = VehicleAbilitySpec.Resolve(vehicleType)
	if not ability then
		return { Ability = nil, CanActivate = false, Code = "UNKNOWN_VEHICLE", Active = false, ActiveRemaining = 0, CooldownRemaining = 0 }
	end
	if not finite(now) then
		return { Ability = ability, CanActivate = false, Code = "INVALID_TIME", Active = false, ActiveRemaining = 0, CooldownRemaining = 0 }
	end
	local safeNow = now :: number
	local activeRemaining = math.max(0, safeEndpoint(activeUntil) - safeNow)
	local cooldownRemaining = math.max(0, safeEndpoint(cooldownEndsAt) - safeNow)
	local active = activeRemaining > 0
	if roundActive ~= true then
		return { Ability = ability, CanActivate = false, Code = "ROUND_INACTIVE", Active = active, ActiveRemaining = activeRemaining, CooldownRemaining = cooldownRemaining }
	elseif vehicleAlive ~= true then
		return { Ability = ability, CanActivate = false, Code = "VEHICLE_INACTIVE", Active = active, ActiveRemaining = activeRemaining, CooldownRemaining = cooldownRemaining }
	elseif driverValid ~= true then
		return { Ability = ability, CanActivate = false, Code = "DRIVER_REQUIRED", Active = active, ActiveRemaining = activeRemaining, CooldownRemaining = cooldownRemaining }
	elseif active then
		return { Ability = ability, CanActivate = false, Code = "ABILITY_ACTIVE", Active = true, ActiveRemaining = activeRemaining, CooldownRemaining = cooldownRemaining }
	elseif cooldownRemaining > 0 then
		return { Ability = ability, CanActivate = false, Code = "ABILITY_COOLDOWN", Active = false, ActiveRemaining = 0, CooldownRemaining = cooldownRemaining }
	end
	return { Ability = ability, CanActivate = true, Code = "READY", Active = false, ActiveRemaining = 0, CooldownRemaining = 0 }
end

function VehicleAbilitySpec.EffectiveJetMaxSpeed(baseMaxSpeed: unknown, now: unknown, activeUntil: unknown): number
	local base = if finite(baseMaxSpeed) then math.max(0, baseMaxSpeed :: number) else 0
	local active = finite(now) and safeEndpoint(activeUntil) > (now :: number)
	local ability = VehicleAbilitySpec.Abilities.JET_AFTERBURNER
	return base * (if active then ability.SpeedMultiplier or 1 else 1)
end

return VehicleAbilitySpec
