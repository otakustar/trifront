--!strict

local TankVisualSpec = {}

export type LightSpec = {
	Brightness: number,
	Range: number,
	Color: string,
}

export type PartSpec = {
	Name: string,
	Size: { number },
	Position: { number },
	Rotation: { number },
	Color: string,
	Material: string,
	Role: string,
	CanCollide: boolean,
	CanQuery: boolean,
	CastShadow: boolean,
	Transparency: number,
	Shape: string,
	FactionTint: boolean,
	Light: LightSpec?,
}

type Options = {
	Color: string?,
	Material: string?,
	Role: string?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	CastShadow: boolean?,
	Transparency: number?,
	Shape: string?,
	FactionTint: boolean?,
	Light: LightSpec?,
}

TankVisualSpec.TurretPivot = { 0, 3.6, -1 }
TankVisualSpec.GunPivot = { 0, 0.25, -4.15 }
TankVisualSpec.MuzzleOffset = { 0, 0, -17.15 }
TankVisualSpec.SeatOffset = { 0, 2.8, 4 }
TankVisualSpec.SeatTransparency = 1
TankVisualSpec.SeatCanCollide = false
TankVisualSpec.CollisionEnvelope = { 16, 4.8, 22 }
TankVisualSpec.CollisionEnvelopeOffset = { 0, 0.2, 0 }
TankVisualSpec.GroundClearance = 2.25
TankVisualSpec.MinimumGunElevation = math.rad(-8)
TankVisualSpec.MaximumGunElevation = math.rad(25)
TankVisualSpec.DetailRevision = 6
TankVisualSpec.PartBudget = {
	Minimum = 58,
	Maximum = 150,
	MaximumCollidable = 1,
	MaximumLights = 1,
	CoaxialParts = 2,
	WedgeParts = 13,
	FactionTintParts = 27,
	TrackCleatParts = 12,
	SideSkirtPanelParts = 12,
	RunningGearDetailParts = 4,
	TowCableParts = 4,
	RearStowageParts = 2,
	MudFlapParts = 2,
	TurretEraParts = 4,
	TurretStowageParts = 2,
	RemoteWeaponParts = 5,
	SecondaryAntennaParts = 2,
	OpticGuardParts = 1,
	FineDetailParts = 16,
	FineDetailFactionTintParts = 3,
	FineDetailNeonParts = 3,
}
TankVisualSpec.FineDetailNames = {
	"EngineDeckSpine",
	"EngineDeckRearBrace",
	"LeftEngineAccessLatch",
	"RightEngineAccessLatch",
	"LeftSkirtFastenerRail",
	"RightSkirtFastenerRail",
	"OpticGuardLeftPost",
	"OpticGuardRightPost",
	"OpticStatusStrip",
	"GunnerThermalHousing",
	"GunnerThermalGlass",
	"TurretFrontChevron",
	"CommanderPeriscope",
	"LoaderPeriscope",
	"MantletLeftSightMark",
	"MantletRightSightMark",
}

local function add(target: { PartSpec }, name: string, size: { number }, position: { number }, rotation: { number }?, options: Options?)
	local settings = (options or {}) :: Options
	local canCollide: boolean = if settings.CanCollide == nil then false else settings.CanCollide
	local canQuery: boolean = if settings.CanQuery == nil then true else settings.CanQuery
	local castShadow: boolean = if settings.CastShadow == nil then size[1] >= 1 and size[2] >= 1 and size[3] >= 1 else settings.CastShadow
	local factionTint: boolean = if settings.FactionTint == nil then false else settings.FactionTint
	table.insert(target, {
		Name = name,
		Size = size,
		Position = position,
		Rotation = rotation or { 0, 0, 0 },
		Color = settings.Color or "ArmorDark",
		Material = settings.Material or "Metal",
		Role = settings.Role or "Detail",
		CanCollide = canCollide,
		CanQuery = canQuery,
		CastShadow = castShadow,
		Transparency = settings.Transparency or 0,
		Shape = settings.Shape or "Block",
		FactionTint = factionTint,
		Light = settings.Light,
	})
end

local body: { PartSpec } = {}
add(body, "Chassis", { 12, 3.2, 18 }, { 0, 0, 0 }, nil, {
	Color = "ArmorBase",
	Role = "Root",
})
add(body, "CollisionProxy", TankVisualSpec.CollisionEnvelope, TankVisualSpec.CollisionEnvelopeOffset, nil, {
	Color = "ArmorDark",
	Role = "CollisionProxy",
	CanCollide = true,
	CanQuery = false,
	CastShadow = false,
	Transparency = 1,
})
add(body, "LowerHull", { 11.2, 1.2, 16.8 }, { 0, -1.65, 0 }, nil, { Role = "Armor" })
add(body, "FrontGlacis", { 11.4, 2.6, 3 }, { 0, 0.65, -9.1 }, { -14, 0, 0 }, {
	Color = "ArmorBase",
	Role = "Armor",
	Shape = "Wedge",
})
add(body, "FrontLowerArmor", { 10.5, 1.1, 2 }, { 0, -1, -9.45 }, { 9, 0, 0 }, {
	Color = "ArmorDark",
	Role = "Armor",
	Shape = "Wedge",
})
add(body, "RearArmor", { 11, 2.8, 2 }, { 0, 0.15, 9 }, nil, {
	Color = "ArmorBase",
	Role = "Armor",
})
add(body, "LeftTrack", { 2.5, 2.5, 19.2 }, { -6.55, -1, 0 }, nil, {
	Color = "Track",
	Material = "DiamondPlate",
	Role = "Track",
})
add(body, "RightTrack", { 2.5, 2.5, 19.2 }, { 6.55, -1, 0 }, nil, {
	Color = "Track",
	Material = "DiamondPlate",
	Role = "Track",
})
add(body, "LeftSideSkirt", { 0.75, 1.4, 17.4 }, { -6.05, 0.3, 0 }, nil, {
	Color = "ArmorBase",
	Role = "Armor",
	Shape = "Wedge",
})
add(body, "RightSideSkirt", { 0.75, 1.4, 17.4 }, { 6.05, 0.3, 0 }, nil, {
	Color = "ArmorBase",
	Role = "Armor",
	Shape = "Wedge",
})
add(body, "LeftFender", { 1.1, 0.3, 18.5 }, { -6.2, 1.55, 0 }, nil, {
	Color = "ArmorBase",
	Role = "Armor",
	Shape = "Wedge",
})
add(body, "RightFender", { 1.1, 0.3, 18.5 }, { 6.2, 1.55, 0 }, nil, {
	Color = "ArmorBase",
	Role = "Armor",
	Shape = "Wedge",
})
add(body, "FrontIFFLeft", { 2.2, 0.4, 0.2 }, { -3.2, 1.25, -10.15 }, nil, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add(body, "FrontIFFRight", { 2.2, 0.4, 0.2 }, { 3.2, 1.25, -10.15 }, nil, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add(body, "LeftHullStripe", { 0.2, 0.65, 5 }, { -6.48, 0.8, -1 }, nil, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add(body, "RightHullStripe", { 0.2, 0.65, 5 }, { 6.48, 0.8, -1 }, nil, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })

for sideIndex, x in { -6.43, 6.43 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	for panelIndex, z in { -7.5, -4.5, -1.5, 1.5, 4.5, 7.5 } do
		local identityPanel = panelIndex == 1 or panelIndex == 3 or panelIndex == 4 or panelIndex == 6
		add(body, sideName .. "SideSkirtPanel" .. tostring(panelIndex), { 0.22, 1.05, 2.35 }, { x, 0.35, z }, nil, {
			Color = if identityPanel then "TeamDark" else "ArmorDark",
			Material = if identityPanel then "Neon" else "Metal",
			Role = "ArmorDetail",
			CanQuery = false,
			CastShadow = false,
			FactionTint = identityPanel,
		})
	end
end

for sideIndex, x in { -7.65, 7.65 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	for wheelIndex, z in { -7.5, -4.5, -1.5, 1.5, 4.5, 7.5 } do
		add(body, sideName .. "RoadWheel" .. tostring(wheelIndex), { 0.5, 2.2, 2.2 }, { x, -1, z }, nil, {
			Color = "Wheel",
			Role = "Wheel",
			Shape = "Cylinder",
			CanQuery = false,
			CastShadow = false,
		})
		add(body, sideName .. "TrackCleat" .. tostring(wheelIndex), { 0.18, 2.4, 1.55 }, { x + (if x < 0 then -0.2 else 0.2), -1, z }, nil, {
			Color = if wheelIndex % 2 == 0 then "Gunmetal" else "Track",
			Material = "DiamondPlate",
			Role = "TrackCleat",
			CanQuery = false,
			CastShadow = false,
		})
	end
	for gearIndex, z in { -9, 9 } do
		add(
			body,
			sideName .. (if gearIndex == 1 then "IdlerWheel" else "DriveSprocket"),
			{ 0.55, 2.7, 2.7 },
			{ x, -1, z },
			nil,
			{
				Color = if gearIndex == 1 then "Wheel" else "Gunmetal",
				Role = "Wheel",
				Shape = "Cylinder",
				CanQuery = false,
				CastShadow = false,
			}
		)
	end
	for cableIndex, z in { -5.3, 0.1 } do
		add(body, sideName .. "TowCable" .. tostring(cableIndex), { 5, 0.18, 0.18 }, { x * 0.71, 2.2, z }, { 0, 90, 0 }, {
			Color = "Exhaust",
			Role = "Detail",
			Shape = "Cylinder",
			CanQuery = false,
			CastShadow = false,
		})
	end
end

add(body, "EngineDeck", { 10.2, 0.45, 6 }, { 0, 1.78, 4.7 }, nil, { Color = "ArmorDark", Role = "Engine" })
for index, x in { -3.2, -1.6, 0, 1.6, 3.2 } do
	add(body, "EngineVent" .. tostring(index), { 1.05, 0.2, 4.4 }, { x, 2.08, 5 }, nil, {
		Color = "Track",
		Role = "EngineDetail",
		CastShadow = false,
	})
end
add(body, "EngineDeckSpine", { 0.32, 0.2, 4.8 }, { 0, 2.22, 5 }, nil, {
	Color = "TeamDark",
	Material = "Neon",
	Role = "EngineDetail",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add(body, "EngineDeckRearBrace", { 9.2, 0.22, 0.28 }, { 0, 2.2, 7.25 }, nil, {
	Color = "Gunmetal",
	Role = "EngineDetail",
	CanQuery = false,
	CastShadow = false,
})
for sideIndex, x in { -4.15, 4.15 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(body, sideName .. "EngineAccessLatch", { 0.42, 0.22, 0.82 }, { x, 2.22, 3.25 }, nil, {
		Color = "Exhaust",
		Role = "EngineDetail",
		CanQuery = false,
		CastShadow = false,
	})
	add(body, sideName .. "SkirtFastenerRail", { 0.16, 0.18, 15.4 }, { x * 1.56, 0.88, 0 }, nil, {
		Color = "Gunmetal",
		Role = "ArmorDetail",
		CanQuery = false,
		CastShadow = false,
	})
end
for sideIndex, x in { -4.55, 4.55 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(body, sideName .. "Exhaust", { 2.7, 0.58, 0.58 }, { x, 2.85, 7.3 }, { 0, 0, 90 }, {
		Color = "Exhaust",
		Role = "EngineDetail",
		Shape = "Cylinder",
	})
	add(body, sideName .. "FuelDrum", { 1.1, 1.85, 1.85 }, { x * 0.92, 1, 9.75 }, nil, {
		Color = "ArmorDark",
		Role = "EngineDetail",
		Shape = "Cylinder",
	})
	add(body, sideName .. "TowHook", { 0.75, 0.75, 1.25 }, { x * 0.84, -0.5, -10 }, nil, {
		Color = "Track",
		Role = "Detail",
		CastShadow = false,
	})
end

for sideIndex, x in { -4.1, 4.1 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(body, sideName .. "Headlight", { 0.95, 0.7, 0.35 }, { x, 0.75, -9.95 }, nil, {
		Color = "LightWhite",
		Material = "Neon",
		Role = "Light",
		CanQuery = false,
		CastShadow = false,
		Light = if sideIndex == 2 then { Brightness = 1.5, Range = 18, Color = "LightWhite" } else nil,
	})
	add(body, sideName .. "RearLight", { 0.7, 0.5, 0.3 }, { x * 1.08, 0.55, 10.02 }, nil, {
		Color = "LightRed",
		Material = "Neon",
		Role = "LightDetail",
		CanQuery = false,
		CastShadow = false,
	})
end
add(body, "HullToolbox", { 1.35, 0.65, 4 }, { 5.25, 2, 2 }, nil, { Color = "ArmorDark", Role = "Detail" })
for sideIndex, x in { -3.7, 3.7 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(body, sideName .. "RearStowageBin", { 3, 0.9, 1.6 }, { x, 2.45, 7.45 }, nil, {
		Color = "ArmorDark",
		Role = "Stowage",
		CanQuery = false,
		CastShadow = false,
	})
	add(body, sideName .. "RearMudFlap", { 2.1, 1.9, 0.18 }, { x * 1.77, -0.8, 9.75 }, nil, {
		Color = "Track",
		Role = "Detail",
		CanQuery = false,
		CastShadow = false,
	})
end
TankVisualSpec.BodyParts = body

local turret: { PartSpec } = {}
add(turret, "TurretBase", { 8.4, 2.5, 7.6 }, { 0, 0, 0 }, nil, {
	Color = "ArmorBase",
	Role = "TurretRoot",
})
add(turret, "TurretRing", { 1, 6.8, 6.8 }, { 0, -1.15, 0.2 }, { 0, 0, 90 }, {
	Color = "ArmorDark",
	Role = "TurretArmor",
	Shape = "Cylinder",
})
add(turret, "TurretFrontArmor", { 7.6, 2.2, 2 }, { 0, 0.1, -4.1 }, { -8, 0, 0 }, {
	Color = "ArmorBase",
	Role = "TurretArmor",
	Shape = "Wedge",
})
add(turret, "TurretLeftArmor", { 1, 2.2, 6 }, { -4.25, 0, 0 }, { 0, 0, -8 }, {
	Color = "ArmorBase",
	Role = "TurretArmor",
	Shape = "Wedge",
})
add(turret, "TurretRightArmor", { 1, 2.2, 6 }, { 4.25, 0, 0 }, { 0, 0, 8 }, {
	Color = "ArmorBase",
	Role = "TurretArmor",
	Shape = "Wedge",
})
for sideIndex, x in { -2.35, 2.35 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(turret, sideName .. "TurretEraUpper", { 2.05, 0.62, 0.36 }, { x, 0.7, -4.82 }, { -8, 0, 0 }, {
		Color = "TeamDark",
		Material = "Neon",
		Role = "ArmorDetail",
		CanQuery = false,
		CastShadow = false,
		FactionTint = true,
	})
	add(turret, sideName .. "TurretEraLower", { 2.05, 0.62, 0.36 }, { x, -0.15, -4.72 }, { -8, 0, 0 }, {
		Color = "TeamDark",
		Material = "Neon",
		Role = "ArmorDetail",
		CanQuery = false,
		CastShadow = false,
		FactionTint = true,
	})
end
for sideIndex, x in { -3.45, 3.45 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(turret, sideName .. "TurretCheekAccent", { 1.35, 0.34, 2.65 }, { x, 0.95, -4.7 }, {
		-8,
		if x < 0 then -7 else 7,
		0,
	}, {
		Color = "Team",
		Material = "Neon",
		Role = "ArmorDetail",
		CanQuery = false,
		CastShadow = false,
		Shape = "Wedge",
		FactionTint = true,
	})
end
add(turret, "TurretBustle", { 7.4, 1.8, 3.2 }, { 0, 0.2, 5.1 }, nil, { Color = "ArmorDark", Role = "TurretDetail", Shape = "Wedge" })
for index, x in { -2.5, 0, 2.5 } do
	add(turret, "BustleRail" .. tostring(index), { 0.35, 1.4, 4 }, { x, 1.35, 5.2 }, nil, {
		Color = "Track",
		Role = "TurretDetail",
		CastShadow = false,
	})
end
add(turret, "CommanderCupola", { 1.1, 3, 3 }, { -1.8, 1.9, 0.65 }, { 0, 0, 90 }, {
	Color = "ArmorDark",
	Role = "TurretDetail",
	Shape = "Cylinder",
})
add(turret, "CommanderHatch", { 3.1, 0.35, 3.1 }, { -1.8, 2.55, 0.65 }, nil, {
	Color = "ArmorBase",
	Role = "TurretDetail",
})
add(turret, "LoaderHatch", { 2.7, 0.3, 2.4 }, { 1.8, 1.55, 0.9 }, { 0, 8, 0 }, {
	Color = "ArmorBase",
	Role = "TurretDetail",
	Shape = "Wedge",
})
add(turret, "OpticHousing", { 1.15, 1.35, 1.8 }, { 2.65, 1.45, -2.35 }, nil, { Color = "ArmorDark", Role = "Optic" })
add(turret, "OpticGlass", { 0.85, 0.75, 0.18 }, { 2.65, 1.45, -3.34 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "Optic",
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.2,
})
add(turret, "OpticGuardTop", { 1.5, 0.2, 0.22 }, { 2.65, 2.25, -3.43 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "Optic",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
for sideIndex, x in { 2.02, 3.28 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(turret, "OpticGuard" .. sideName .. "Post", { 0.18, 1.38, 0.22 }, { x, 1.55, -3.43 }, nil, {
		Color = "Gunmetal",
		Role = "Optic",
		CanQuery = false,
		CastShadow = false,
	})
end
add(turret, "OpticStatusStrip", { 0.58, 0.14, 0.12 }, { 2.65, 1.94, -3.48 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "Optic",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add(turret, "GunnerThermalHousing", { 1.05, 0.72, 0.85 }, { -2.75, 1.48, -2.55 }, nil, {
	Color = "ArmorDark",
	Role = "Optic",
	CanQuery = false,
	CastShadow = false,
})
add(turret, "GunnerThermalGlass", { 0.68, 0.42, 0.12 }, { -2.75, 1.48, -3.04 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "Optic",
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.18,
})
add(turret, "TurretFrontChevron", { 1.35, 0.18, 0.2 }, { 0, 0.92, -5.08 }, { -8, 0, 0 }, {
	Color = "Team",
	Material = "Neon",
	Role = "ArmorDetail",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add(turret, "CommanderPeriscope", { 0.68, 0.48, 0.3 }, { -2.35, 2.76, -0.2 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "Optic",
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.18,
})
add(turret, "LoaderPeriscope", { 0.62, 0.42, 0.28 }, { 1.85, 1.88, -0.35 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "Optic",
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.18,
})
for sideIndex, x in { -4.55, 4.55 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(turret, sideName .. "SmokeLauncher", { 2.6, 0.65, 0.65 }, { x, 0.5, -1.35 }, { 0, if x < 0 then -18 else 18, 12 }, {
		Color = "Track",
		Role = "TurretDetail",
		Shape = "Cylinder",
		CastShadow = false,
	})
	add(turret, sideName .. "FactionPanel", { 0.22, 1.1, 3.4 }, { x * 0.96, 0, 0.7 }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "FactionPanel",
		CanQuery = false,
		CastShadow = false,
		FactionTint = true,
	})
	add(turret, sideName .. "TurretStowageRack", { 0.35, 1.1, 3.6 }, { x * 1.04, 0, 3.15 }, nil, {
		Color = "Track",
		Role = "Stowage",
		CanQuery = false,
		CastShadow = false,
	})
end
add(turret, "TurretRearIFF", { 3.6, 0.55, 0.2 }, { 0, 0.4, 6.72 }, nil, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add(turret, "IFFBeacon", { 0.65, 0.45, 0.65 }, { 0, 2, 2.2 }, nil, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add(turret, "AntennaBase", { 0.7, 0.45, 0.7 }, { 3, 1.6, 3.1 }, nil, { Color = "ArmorDark", Role = "Antenna" })
add(turret, "Antenna", { 7, 0.22, 0.22 }, { 3, 5, 3.1 }, { 0, 0, 90 }, {
	Color = "Track",
	Role = "Antenna",
	Shape = "Cylinder",
	CanQuery = false,
	CastShadow = false,
})
add(turret, "SecondaryAntennaBase", { 0.65, 0.4, 0.65 }, { -3, 1.6, 3.1 }, nil, {
	Color = "ArmorDark",
	Role = "Antenna",
	CanQuery = false,
	CastShadow = false,
})
add(turret, "SecondaryAntenna", { 5.5, 0.18, 0.18 }, { -3, 4.2, 3.1 }, { 0, 0, 90 }, {
	Color = "Track",
	Role = "Antenna",
	Shape = "Cylinder",
	CanQuery = false,
	CastShadow = false,
})
add(turret, "RemoteWeaponBase", { 1.5, 0.35, 1.3 }, { -1.8, 3, -0.1 }, nil, {
	Color = "ArmorDark",
	Role = "RemoteWeapon",
	CanQuery = false,
	CastShadow = false,
})
add(turret, "RemoteWeaponMount", { 0.55, 1.1, 0.55 }, { -1.8, 3.65, -0.15 }, nil, {
	Color = "Gunmetal",
	Role = "RemoteWeapon",
	CanQuery = false,
	CastShadow = false,
})
add(turret, "RemoteWeaponReceiver", { 1, 0.7, 1.6 }, { -1.8, 4.2, -0.75 }, nil, {
	Color = "ArmorDark",
	Role = "RemoteWeapon",
	CanQuery = false,
	CastShadow = false,
})
add(turret, "RemoteWeaponBarrel", { 4.2, 0.24, 0.24 }, { -1.8, 4.2, -3.45 }, { 0, 90, 0 }, {
	Color = "Gunmetal",
	Role = "RemoteWeapon",
	Shape = "Cylinder",
	CanQuery = false,
	CastShadow = false,
})
add(turret, "RemoteWeaponOptic", { 0.55, 0.5, 0.7 }, { -1.15, 4.45, -1.1 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "RemoteWeapon",
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.15,
})
TankVisualSpec.TurretParts = turret

local gun: { PartSpec } = {}
add(gun, "GunPivot", { 0.2, 0.2, 0.2 }, { 0, 0, 0 }, nil, {
	Color = "ArmorDark",
	Role = "GunRoot",
	CanQuery = false,
	CastShadow = false,
	Transparency = 1,
})
add(gun, "Mantlet", { 5.8, 2.1, 1.5 }, { 0, 0, -0.45 }, nil, { Color = "ArmorBase", Role = "GunArmor" })
for sideIndex, x in { -1.82, 1.82 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(gun, "Mantlet" .. sideName .. "SightMark", { 0.42, 0.42, 0.16 }, { x, 0.58, -1.24 }, nil, {
		Color = "LightWhite",
		Material = "Neon",
		Role = "GunDetail",
		CanQuery = false,
		CastShadow = false,
	})
end
add(gun, "BarrelSleeve", { 3.4, 1.75, 1.75 }, { 0, 0, -2.8 }, { 0, 90, 0 }, {
	Color = "ArmorDark",
	Role = "Gun",
	Shape = "Cylinder",
})
add(gun, "Barrel", { 10.8, 1.02, 1.02 }, { 0, 0, -9.4 }, { 0, 90, 0 }, {
	Color = "Gunmetal",
	Role = "Gun",
	Shape = "Cylinder",
})
for index, z in { -5.2, -8.1, -11, -13.8 } do
	add(gun, "ThermalBand" .. tostring(index), { 0.28, 1.32, 1.32 }, { 0, 0, z }, { 0, 90, 0 }, {
		Color = "Track",
		Role = "GunDetail",
		Shape = "Cylinder",
		CastShadow = false,
	})
end
add(gun, "MuzzleBrake", { 2.5, 1.8, 1.8 }, { 0, 0, -15.65 }, { 0, 90, 0 }, {
	Color = "Gunmetal",
	Role = "Gun",
	Shape = "Cylinder",
})
add(gun, "MuzzleBrakeLeftPort", { 1.15, 0.55, 1.25 }, { -1, 0, -15.65 }, nil, { Color = "Track", Role = "GunDetail" })
add(gun, "MuzzleBrakeRightPort", { 1.15, 0.55, 1.25 }, { 1, 0, -15.65 }, nil, { Color = "Track", Role = "GunDetail" })
add(gun, "CoaxialHousing", { 1.15, 0.9, 1.5 }, { -2.25, 0.25, -0.55 }, nil, {
	Color = "ArmorDark",
	Role = "CoaxialWeapon",
	CanQuery = false,
})
add(gun, "CoaxialBarrel", { 4.8, 0.28, 0.28 }, { -2.25, 0.25, -3.3 }, { 0, 90, 0 }, {
	Color = "Gunmetal",
	Role = "CoaxialWeapon",
	Shape = "Cylinder",
	CanQuery = false,
	CastShadow = false,
})
TankVisualSpec.GunParts = gun

return TankVisualSpec
