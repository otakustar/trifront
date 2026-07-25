--!strict

local VehicleCombatSpec = {
	Version = 1,
	RespawnSeconds = 25,
	Tank = {
		MaxHealth = 650,
		Speed = 62,
		TurnRate = math.rad(58),
		FireInterval = 2.2,
		Range = 850,
		BlastRadius = 30,
		Damage = 115,
		VehicleDamage = 180,
	},
	Jet = {
		MaxHealth = 420,
		MinSpeed = 85,
		MaxSpeed = 210,
		TurnResponsiveness = 1.8,
		FireInterval = 0.16,
		Range = 1300,
		Damage = 20,
		VehicleDamage = 24,
	},
}

return VehicleCombatSpec
