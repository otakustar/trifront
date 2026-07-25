--!strict

local CentralObjectiveSpec = {
	Id = "CENTRAL_SUPPLY",
	DisplayName = "中央补给通讯站",
	ObjectiveType = "Supply",
	Position = { 0, 0, 0 },
	InitialOwnerTeamId = 0,
	CaptureRadius = 78,
	VerticalTolerance = 18,
	SupplyRadius = 105,
	CaptureSeconds = 16,
	NeutralizeSeconds = 12,
	RecoverySeconds = 8,
	EmptyGraceSeconds = 3,
	EmptyDecaySeconds = 24,
	StabilizeSeconds = 4,
	AdvantageMultipliers = { 1, 1.25, 1.5 },
	SupplyTickSeconds = 1,
	HealthPerTick = 8,
	HealthDamageDelaySeconds = 6,
	AmmoPulseSeconds = 5,
	VehicleRepairFractionPerTick = 0.025,
	VehicleRepairCapFraction = 0.9,
	VehicleDamageDelaySeconds = 10,
	VehicleFireDelaySeconds = 6,
}

return CentralObjectiveSpec
