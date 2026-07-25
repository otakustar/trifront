--!strict

export type State = {
	Id: string,
	DisplayName: string,
	SpeedMultiplier: number,
	TurnMultiplier: number,
	SmokeRate: number,
	SparkRate: number,
	FlameRate: number,
	HudColorKey: string,
}

export type Snapshot = State & {
	Health: number,
	MaxHealth: number,
	HealthRatio: number,
}

local VehicleDamageStateSpec = {
	Version = 1,
	Order = { "HEALTHY", "DAMAGED", "CRITICAL", "DESTROYED" },
	EffectEmitterCount = 3,
	EffectNames = { "DamageSmoke", "DamageSparks", "DamageFlame" },
	Thresholds = {
		DamagedAtOrBelow = 0.65,
		CriticalAtOrBelow = 0.30,
	},
}

local states: { [string]: State } = {
	HEALTHY = {
		Id = "HEALTHY",
		DisplayName = "完好",
		SpeedMultiplier = 1,
		TurnMultiplier = 1,
		SmokeRate = 0,
		SparkRate = 0,
		FlameRate = 0,
		HudColorKey = "HEALTHY",
	},
	DAMAGED = {
		Id = "DAMAGED",
		DisplayName = "受损",
		SpeedMultiplier = 0.90,
		TurnMultiplier = 0.92,
		SmokeRate = 8,
		SparkRate = 2,
		FlameRate = 0,
		HudColorKey = "DAMAGED",
	},
	CRITICAL = {
		Id = "CRITICAL",
		DisplayName = "危急",
		SpeedMultiplier = 0.72,
		TurnMultiplier = 0.78,
		SmokeRate = 20,
		SparkRate = 6,
		FlameRate = 4,
		HudColorKey = "CRITICAL",
	},
	DESTROYED = {
		Id = "DESTROYED",
		DisplayName = "摧毁",
		SpeedMultiplier = 0,
		TurnMultiplier = 0,
		SmokeRate = 0,
		SparkRate = 0,
		FlameRate = 0,
		HudColorKey = "DESTROYED",
	},
}
VehicleDamageStateSpec.States = states

local function finiteNumber(value: unknown): number?
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	return value
end

function VehicleDamageStateSpec.Resolve(health: unknown, maxHealth: unknown): Snapshot?
	local safeHealth = finiteNumber(health)
	local safeMaxHealth = finiteNumber(maxHealth)
	if safeHealth == nil or safeMaxHealth == nil or safeHealth < 0 or safeMaxHealth <= 0 then
		return nil
	end
	local clampedHealth = math.min(safeHealth, safeMaxHealth)
	local ratio = clampedHealth / safeMaxHealth
	local state
	if ratio <= 0 then
		state = states.DESTROYED
	elseif ratio <= VehicleDamageStateSpec.Thresholds.CriticalAtOrBelow then
		state = states.CRITICAL
	elseif ratio <= VehicleDamageStateSpec.Thresholds.DamagedAtOrBelow then
		state = states.DAMAGED
	else
		state = states.HEALTHY
	end
	return {
		Id = state.Id,
		DisplayName = state.DisplayName,
		SpeedMultiplier = state.SpeedMultiplier,
		TurnMultiplier = state.TurnMultiplier,
		SmokeRate = state.SmokeRate,
		SparkRate = state.SparkRate,
		FlameRate = state.FlameRate,
		HudColorKey = state.HudColorKey,
		Health = clampedHealth,
		MaxHealth = safeMaxHealth,
		HealthRatio = ratio,
	}
end

function VehicleDamageStateSpec.ResolveId(health: unknown, maxHealth: unknown): string?
	local snapshot = VehicleDamageStateSpec.Resolve(health, maxHealth)
	return if snapshot then snapshot.Id else nil
end

function VehicleDamageStateSpec.EffectiveValue(baseValue: unknown, multiplier: unknown): number?
	local safeBase = finiteNumber(baseValue)
	local safeMultiplier = finiteNumber(multiplier)
	if safeBase == nil or safeMultiplier == nil or safeBase < 0 or safeMultiplier < 0 or safeMultiplier > 1 then
		return nil
	end
	return safeBase * safeMultiplier
end

return VehicleDamageStateSpec
