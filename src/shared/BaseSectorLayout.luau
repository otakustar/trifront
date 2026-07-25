--!strict

local BaseSectorLayout = {}
BaseSectorLayout.Version = 18
BaseSectorLayout.StructuralSurfacePolicyVersion = 1
BaseSectorLayout.DefaultStructuralColor = "ConcreteDark"
BaseSectorLayout.SpawnVisualPolicyVersion = 1
BaseSectorLayout.SpawnLocationTransparency = 1

export type LightSpec = {
	Brightness: number,
	Range: number,
	Color: string,
	Shadows: boolean,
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
	Light: LightSpec?,
}

type PartOptions = {
	Color: string?,
	Material: string?,
	Role: string?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	CastShadow: boolean?,
	Transparency: number?,
	Shape: string?,
	Light: LightSpec?,
}

BaseSectorLayout.BasePad = {
	Size = { 230, 2, 210 },
	Position = { 0, 1, 8 },
	Color = "ConcreteDark",
	Material = "Concrete",
}

BaseSectorLayout.Runway = {
	Size = { 48, 0.5, 270 },
	Position = { 64, 2.25, 27 },
}

BaseSectorLayout.Anchors = {
	Capture = { 0, 0, 0 },
	OwnedSpawn = { 0, 2.5, 82 },
	ReinforcementSpawn = { 0, 3, 132 },
	TankSpawn = { -54, 4.25, 42 },
	JetSpawn = { 64, 6.3, 84 },
}
-- Face the player toward the first jet-access chevrons instead of the spawn blast wall.
BaseSectorLayout.OwnedSpawnYawDegrees = -90
BaseSectorLayout.OwnedSpawnFacingPolicyVersion = 1

BaseSectorLayout.ClearanceZones = {
	{ Name = "OwnedSpawn", X = 0, Z = 82, HalfX = 12, HalfZ = 12 },
	{ Name = "CaptureCore", X = 0, Z = 0, HalfX = 3.5, HalfZ = 3.5 },
	{ Name = "TankForwardLane", X = -54, Z = -21, HalfX = 18, HalfZ = 73 },
	{ Name = "JetRunway", X = 64, Z = 27, HalfX = 26, HalfZ = 139 },
	{ Name = "InfantryFrontGate", X = 0, Z = -94, HalfX = 17, HalfZ = 6 },
}

-- Reviewed horizontal envelopes make the three buildings a deliberate campus
-- instead of an unchecked pile of parts. Door and hangar openings remain
-- explicit gameplay openings; every other exterior edge is structurally closed.
BaseSectorLayout.BuildingShells = {
	{ Name = "CommandBunker", Minimum = { -34, -1 }, Maximum = { -4, 31 } },
	{ Name = "SupplyBuilding", Minimum = { 13, 64 }, Maximum = { 37, 92 } },
	{ Name = "AircrewShed", Minimum = { 93, 62 }, Maximum = { 113, 90 } },
	{ Name = "LogisticsDepot", Minimum = { -108, 52 }, Maximum = { -84, 78 } },
	{ Name = "TankMaintenanceHangar", Minimum = { -78.5, 31 }, Maximum = { -29.5, 73 } },
}
BaseSectorLayout.LogisticsDoorWidth = 8
BaseSectorLayout.LogisticsDoorClearHeight = 9
BaseSectorLayout.TankHangarDoorWidth = 43
BaseSectorLayout.TankHangarDoorClearHeight = 16
BaseSectorLayout.TankHangarMinimumOverheadY = 18

BaseSectorLayout.JetAccessRoutePolicyVersion = 1
BaseSectorLayout.JetAccessCharacterRadius = 2
BaseSectorLayout.JetAccessCharacterHalfHeight = 2.4
BaseSectorLayout.JetAccessSampleSpacing = 1
BaseSectorLayout.JetAccessDoorWidth = 8
BaseSectorLayout.JetAccessDoorClearHeight = 8
BaseSectorLayout.JetAccessRoute = {
	{ 0, 6, 82 },
	{ 8, 5.95, 82 },
	{ 20, 5.8, 81.75 },
	{ 32, 5.65, 81.45 },
	{ 44, 5.5, 81.05 },
	{ 56.6, 5.4, 80.6 },
}
BaseSectorLayout.JetAccessGuideNames = {
	"JetAccessLane01South",
	"JetAccessLane01North",
	"JetAccessLane02South",
	"JetAccessLane02North",
	"JetAccessLane03South",
	"JetAccessLane03North",
	"JetAccessLane04South",
	"JetAccessLane04North",
	"SupplyTransitPortalLeftSouth",
	"SupplyTransitPortalLeftNorth",
	"SupplyTransitPortalLeftTop",
	"SupplyTransitPortalRightSouth",
	"SupplyTransitPortalRightNorth",
	"SupplyTransitPortalRightTop",
}

BaseSectorLayout.PartBudget = {
	Minimum = 130,
	Maximum = 344,
	MaximumCollidable = 73,
	MaximumLights = 6,
	TankServiceGantryParts = 3,
	InteriorDetailParts = 16,
	ArchitectureDetailParts = 25,
	ArchitectureWedgeParts = 16,
	FacadeDetailParts = 48,
	JetAccessGuideParts = 14,
	AirfieldDetailParts = 34,
	GatePylonParts = 8,
	RearSafetyParts = 6,
	TankHangarDetailParts = 18,
}
BaseSectorLayout.RearSafetyNames = {
	"SpawnRearSafetyBarrier",
	"SpawnRearSafetyBand",
	"SpawnRearSafetyPylonLeft",
	"SpawnRearSafetyPylonRight",
	"SpawnRearReturnChevronLeft",
	"SpawnRearReturnChevronRight",
}
BaseSectorLayout.VariantPartCount = 14
BaseSectorLayout.InteriorDetailNames = {
	"CommandConsoleBody",
	"CommandConsoleScreenLeft",
	"CommandConsoleScreenCenter",
	"CommandConsoleScreenRight",
	"CommandTacticalTable",
	"CommandTacticalSurface",
	"SupplyRackLeftPost",
	"SupplyRackRightPost",
	"SupplyRackLowerShelf",
	"SupplyRackUpperShelf",
	"AircrewLockerBank",
	"AircrewBriefingBoard",
	"LogisticsRackLeftPost",
	"LogisticsRackRightPost",
	"LogisticsRackLowerShelf",
	"LogisticsRackUpperShelf",
}
BaseSectorLayout.ArchitectureDetailNames = {
	"CommandRoofSlopeSouth",
	"CommandRoofSlopeNorth",
	"CommandRoofVentLeft",
	"CommandRoofVentRight",
	"CommandDoorCanopy",
	"CommandButtressWestSouth",
	"CommandButtressWestNorth",
	"CommandButtressEastSouth",
	"CommandButtressEastNorth",
	"SupplyRoofSlopeSouth",
	"SupplyRoofSlopeNorth",
	"SupplyRoofVentLeft",
	"SupplyRoofVentRight",
	"SupplyDoorCanopy",
	"AircrewRoofSlopeSouth",
	"AircrewRoofSlopeNorth",
	"AircrewRoofVent",
	"AircrewRunwayCanopy",
	"TowerCrossBraceLeft",
	"TowerCrossBraceRight",
	"LogisticsRoofSlopeSouth",
	"LogisticsRoofSlopeNorth",
	"LogisticsRoofVentLeft",
	"LogisticsRoofVentRight",
	"LogisticsDoorCanopy",
}
BaseSectorLayout.FacadeDetailNames = {
	"CommandFacadeLowerBand",
	"CommandFacadeUpperBand",
	"CommandWindowMullionLeft",
	"CommandWindowMullionRight",
	"CommandFacadeFinLeft",
	"CommandFacadeFinRight",
	"CommandDoorFrameSouth",
	"CommandDoorFrameNorth",
	"CommandDoorFrameHeader",
	"CommandDoorThreshold",
	"CommandWindowAwningLeft",
	"CommandWindowAwningRight",
	"CommandFacadeArmorPlateLeft",
	"CommandFacadeArmorPlateRight",
	"CommandFacadePulseLeft",
	"CommandFacadePulseRight",
	"CommandRoofSpine",
	"CommandRoofSpineGlow",
	"CommandRearPulseLeft",
	"CommandRearPulseRight",
	"CommandWestPulseSouth",
	"CommandWestPulseNorth",
	"CommandRoofBeaconSouthWest",
	"CommandRoofBeaconSouthEast",
	"CommandRoofBeaconNorthWest",
	"CommandRoofBeaconNorthEast",
	"CommandForecourtDeck",
	"CommandForecourtEdgeSouth",
	"CommandForecourtEdgeNorth",
	"SupplyDoorFrameLeft",
	"SupplyDoorFrameRight",
	"LogisticsDoorFrameLeft",
	"LogisticsDoorFrameRight",
	"LogisticsDoorFrameHeader",
	"LogisticsRoofBand",
	"LogisticsFacadePulseLeft",
	"LogisticsFacadePulseRight",
	"LogisticsLoadingApron",
	"LogisticsSideRibWestSouth",
	"LogisticsSideRibWestNorth",
	"LogisticsSideRibEastSouth",
	"LogisticsSideRibEastNorth",
	"LogisticsFacadeArmorLeft",
	"LogisticsFacadeArmorRight",
	"LogisticsRoofSpine",
	"LogisticsRoofSpineGlow",
	"LogisticsDockBumperLeft",
	"LogisticsDockBumperRight",
}
BaseSectorLayout.AirfieldDetailNames = {
	"AircrewPortalSouthPost",
	"AircrewPortalNorthPost",
	"AircrewPortalHeader",
	"AircrewPortalSouthGlow",
	"AircrewPortalNorthGlow",
	"AircrewPortalHeaderGlow",
	"AircrewCanopyBraceSouth",
	"AircrewCanopyBraceNorth",
	"JetPadOutlineFront",
	"JetPadOutlineRear",
	"JetPadOutlineLeft",
	"JetPadOutlineRight",
	"JetPadThresholdFrontLeft",
	"JetPadThresholdFrontRight",
	"JetPadThresholdRearLeft",
	"JetPadThresholdRearRight",
	"JetBoardingLaneSouth",
	"JetBoardingLaneNorth",
	"TowTractorChassis",
	"TowTractorCab",
	"TowTractorBumper",
	"TowTractorBeacon",
	"TowTractorWheelFrontSouth",
	"TowTractorWheelFrontNorth",
	"TowTractorWheelRearSouth",
	"TowTractorWheelRearNorth",
	"FuelCartTank",
	"FuelCartCradle",
	"FuelCartHoseReel",
	"FuelCartBeacon",
	"MaintenanceStandSouthPost",
	"MaintenanceStandNorthPost",
	"MaintenanceStandPlatform",
	"MaintenanceStandEdgeGlow",
}
BaseSectorLayout.TankHangarDetailNames = {
	"TankHangarRoofSlopeWest",
	"TankHangarRoofSlopeEast",
	"TankHangarRoofVentFront",
	"TankHangarRoofVentRear",
	"TankHangarRoofSpine",
	"TankHangarRoofSpineGlow",
	"TankHangarPortalFrameLeft",
	"TankHangarPortalFrameRight",
	"TankHangarPortalGlowLeft",
	"TankHangarPortalGlowRight",
	"TankHangarPortalHeaderArmor",
	"TankHangarPortalHeaderBand",
	"TankHangarSideRibWestFront",
	"TankHangarSideRibWestRear",
	"TankHangarSideRibEastFront",
	"TankHangarSideRibEastRear",
	"TankHangarCeilingLightFront",
	"TankHangarCeilingLightRear",
}

local parts: { PartSpec } = {}

local function finite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function validPoint(point: { number }): boolean
	return #point == 3 and finite(point[1]) and finite(point[2]) and finite(point[3])
end

local function segmentIntersectsExpandedPart(
	startPoint: { number },
	endPoint: { number },
	part: PartSpec
): boolean
	local routeMinimumY = math.min(startPoint[2], endPoint[2]) - BaseSectorLayout.JetAccessCharacterHalfHeight
	local routeMaximumY = math.max(startPoint[2], endPoint[2]) + BaseSectorLayout.JetAccessCharacterHalfHeight
	local partMinimumY = part.Position[2] - part.Size[2] * 0.5
	local partMaximumY = part.Position[2] + part.Size[2] * 0.5
	if partMaximumY <= routeMinimumY + 0.001 or partMinimumY >= routeMaximumY - 0.001 then
		return false
	end

	local angle = math.rad(-part.Rotation[2])
	local cosine = math.cos(angle)
	local sine = math.sin(angle)
	local function toPartSpace(point: { number }): (number, number)
		local offsetX = point[1] - part.Position[1]
		local offsetZ = point[3] - part.Position[3]
		return offsetX * cosine + offsetZ * sine, -offsetX * sine + offsetZ * cosine
	end
	local startX, startZ = toPartSpace(startPoint)
	local endX, endZ = toPartSpace(endPoint)
	local halfX = part.Size[1] * 0.5 + BaseSectorLayout.JetAccessCharacterRadius
	local halfZ = part.Size[3] * 0.5 + BaseSectorLayout.JetAccessCharacterRadius
	local minimumT = 0
	local maximumT = 1
	for _, axis in {
		{ Start = startX, Delta = endX - startX, HalfSize = halfX },
		{ Start = startZ, Delta = endZ - startZ, HalfSize = halfZ },
	} do
		if math.abs(axis.Delta) <= 1e-6 then
			if axis.Start < -axis.HalfSize or axis.Start > axis.HalfSize then
				return false
			end
		else
			local first = (-axis.HalfSize - axis.Start) / axis.Delta
			local second = (axis.HalfSize - axis.Start) / axis.Delta
			if first > second then
				first, second = second, first
			end
			minimumT = math.max(minimumT, first)
			maximumT = math.min(maximumT, second)
			if minimumT > maximumT then
				return false
			end
		end
	end
	return true
end

function BaseSectorLayout.ValidateJetAccessRoute(route: { { number } }): (boolean, string)
	if #route < 2 then
		return false, "TOO_SHORT"
	end
	for index, point in route do
		if not validPoint(point) then
			return false, "INVALID_POINT_" .. tostring(index)
		end
		if index > 1 then
			for _, part in parts do
				if part.CanCollide and segmentIntersectsExpandedPart(route[index - 1], point, part) then
					return false, string.format("BLOCKED_%d_%s", index - 1, part.Name)
				end
			end
		end
	end
	return true, "OK"
end

local function addPart(
	name: string,
	size: { number },
	position: { number },
	rotation: { number }?,
	options: PartOptions?
)
	local settings = (options or {}) :: PartOptions
	local canCollide: boolean = if settings.CanCollide == nil then true else settings.CanCollide
	local canQuery: boolean = if settings.CanQuery == nil then canCollide else settings.CanQuery
	local castShadow: boolean = if settings.CastShadow == nil then canCollide else settings.CastShadow
	table.insert(parts, {
		Name = name,
		Size = size,
		Position = position,
		Rotation = rotation or { 0, 0, 0 },
		Color = settings.Color or BaseSectorLayout.DefaultStructuralColor,
		Material = settings.Material or "Concrete",
		Role = settings.Role or "Structure",
		CanCollide = canCollide,
		CanQuery = canQuery,
		CastShadow = castShadow,
		Transparency = settings.Transparency or 0,
		Shape = settings.Shape or "Block",
		Light = settings.Light,
	})
end

local function addAccent(name: string, size: { number }, position: { number }, rotation: { number }?)
	addPart(name, size, position, rotation, {
		Color = "Team",
		Material = "Neon",
		Role = "Accent",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end

local function addArchitecture(
	name: string,
	size: { number },
	position: { number },
	rotation: { number }?,
	color: string,
	material: string,
	shape: string
)
	addPart(name, size, position, rotation, {
		Color = color,
		Material = material,
		Role = "ArchitectureDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = shape,
	})
end

local function addWallSegment(name: string, sizeX: number, sizeZ: number, x: number, z: number)
	addPart(name, { sizeX, 9, sizeZ }, { x, 6.5, z }, nil, {
		Color = "ConcreteDark",
		Material = "Concrete",
		Role = "Perimeter",
	})
	addAccent(name .. "Accent", { sizeX, 0.45, sizeZ + 0.08 }, { x, 11.22, z })
end

local function addGatePylon(name: string, x: number, z: number)
	addPart(name, { 2.4, 13, 2.4 }, { x, 8.5, z }, nil, {
		Color = "TeamDark",
		Material = "Metal",
		Role = "GateMarker",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = "Wedge",
	})
	addAccent(name .. "Beacon", { 3, 0.5, 3 }, { x, 15.25, z })
end

-- Command bunker: roof is deliberately non-traversable and the east wall opens toward the flag.
addPart("CommandFoundation", { 30, 1, 32 }, { -19, 2.5, 15 }, nil, {
	Color = "ConcreteDark",
	Material = "Concrete",
	Role = "CommandBunker",
})
addPart("CommandRoof", { 30, 1.2, 32 }, { -19, 16.6, 15 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "CommandBunker",
})
addArchitecture("CommandRoofSlopeSouth", { 29.5, 2.4, 15.8 }, { -19, 18.4, 7.1 }, nil, "ConcreteDark", "Metal", "Wedge")
addArchitecture("CommandRoofSlopeNorth", { 29.5, 2.4, 15.8 }, { -19, 18.4, 22.9 }, { 0, 180, 0 }, "ConcreteDark", "Metal", "Wedge")
addArchitecture("CommandRoofVentLeft", { 3, 2.4, 2.4 }, { -26, 20.2, 15 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
addArchitecture("CommandRoofVentRight", { 3, 2.4, 2.4 }, { -12, 20.2, 15 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
addPart("CommandWestWall", { 2, 14, 30 }, { -33, 9, 15 }, nil, { Role = "CommandBunker" })
addPart("CommandNorthWall", { 28, 14, 2 }, { -19, 9, 30 }, nil, { Role = "CommandBunker" })
addPart("CommandSouthWall", { 28, 14, 2 }, { -19, 9, 0 }, nil, { Role = "CommandBunker" })
addPart("CommandEastSouthWall", { 2, 14, 8 }, { -5, 9, 4 }, nil, { Role = "CommandBunker" })
addPart("CommandEastNorthWall", { 2, 14, 12 }, { -5, 9, 24 }, nil, { Role = "CommandBunker" })
addPart("CommandDoorLintel", { 2, 3, 10 }, { -5, 14.5, 13 }, nil, { Role = "CommandBunker" })
addPart("CommandWindowLeft", { 8, 3.2, 0.25 }, { -26, 10, -1.08 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "Window",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.28,
})
addPart("CommandWindowRight", { 8, 3.2, 0.25 }, { -12, 10, -1.08 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "Window",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.28,
})
addAccent("CommandRoofBand", { 29, 0.55, 0.6 }, { -19, 16.1, -1.45 })
addAccent("CommandDoorSign", { 0.35, 4.5, 9 }, { -3.92, 11.8, 13 })
addArchitecture("CommandDoorCanopy", { 5, 1.2, 10 }, { -2.5, 15.2, 13 }, { 0, -90, 0 }, "Team", "Metal", "Wedge")
addArchitecture("CommandButtressWestSouth", { 3.2, 6.5, 3.2 }, { -33.4, 5.75, 0.2 }, { 0, 45, 0 }, "ConcreteDark", "Concrete", "Wedge")
addArchitecture("CommandButtressWestNorth", { 3.2, 6.5, 3.2 }, { -33.4, 5.75, 29.8 }, { 0, 135, 0 }, "ConcreteDark", "Concrete", "Wedge")
addArchitecture("CommandButtressEastSouth", { 3.2, 6.5, 3.2 }, { -2.8, 5.75, 6.2 }, { 0, -45, 0 }, "ConcreteDark", "Concrete", "Wedge")
addArchitecture("CommandButtressEastNorth", { 3.2, 6.5, 3.2 }, { -2.8, 5.75, 27.5 }, { 0, -135, 0 }, "ConcreteDark", "Concrete", "Wedge")
addPart("CommandFacadeLowerBand", { 27.5, 0.32, 0.28 }, { -19, 5.25, -1.22 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("CommandFacadeUpperBand", { 27.5, 0.32, 0.28 }, { -19, 13.7, -1.22 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for _, mullion in {
	{ "CommandWindowMullionLeft", -26 },
	{ "CommandWindowMullionRight", -12 },
} do
	addPart(mullion[1], { 0.38, 3.65, 0.3 }, { mullion[2], 10, -1.24 }, nil, {
		Color = "Metal",
		Material = "Metal",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end
addPart("CommandFacadeFinLeft", { 1.1, 11.5, 1.8 }, { -32.25, 9, -1.55 }, { 0, 0, 0 }, {
	Color = "Metal",
	Material = "Metal",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
	Shape = "Wedge",
})
addPart("CommandFacadeFinRight", { 1.1, 11.5, 1.8 }, { -5.75, 9, -1.55 }, { 0, 180, 0 }, {
	Color = "Metal",
	Material = "Metal",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
	Shape = "Wedge",
})
for _, doorFrame in {
	{ "CommandDoorFrameSouth", 8.25 },
	{ "CommandDoorFrameNorth", 17.75 },
} do
	addPart(doorFrame[1], { 0.42, 9.5, 0.55 }, { -3.86, 7.8, doorFrame[2] }, nil, {
		Color = "Metal",
		Material = "Metal",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end
addPart("CommandDoorFrameHeader", { 0.42, 0.55, 10.05 }, { -3.86, 12.55, 13 }, nil, {
	Color = "Metal",
	Material = "Metal",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
})
addPart("CommandDoorThreshold", { 0.48, 0.14, 9.1 }, { -3.8, 3.08, 13 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for _, awning in {
	{ "CommandWindowAwningLeft", -26 },
	{ "CommandWindowAwningRight", -12 },
} do
	local data: any = awning
	addPart(data[1], { 8.8, 0.8, 1.4 }, { data[2], 12.25, -1.55 }, nil, {
		Color = "TeamDark",
		Material = "Metal",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = "Wedge",
	})
end
for _, plate in {
	{ "CommandFacadeArmorPlateLeft", -26 },
	{ "CommandFacadeArmorPlateRight", -12 },
} do
	local data: any = plate
	addPart(data[1], { 8, 3.2, 0.22 }, { data[2], 6.75, -1.24 }, nil, {
		Color = "MetalDark",
		Material = "DiamondPlate",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = "Wedge",
	})
end
for _, pulse in {
	{ "CommandFacadePulseLeft", -30.4 },
	{ "CommandFacadePulseRight", -7.6 },
} do
	local data: any = pulse
	addPart(data[1], { 0.28, 5.2, 0.24 }, { data[2], 9.4, -1.42 }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
addPart("CommandRoofSpine", { 1.2, 1.35, 27 }, { -19, 20.25, 15 }, nil, {
	Color = "TeamDark",
	Material = "DiamondPlate",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("CommandRoofSpineGlow", { 0.3, 0.24, 24.5 }, { -19, 21.05, 15 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for _, pulse in {
	{ "CommandRearPulseLeft", -28, 31.12 },
	{ "CommandRearPulseRight", -10, 31.12 },
} do
	local data: any = pulse
	addPart(data[1], { 0.34, 6.8, 0.24 }, { data[2], 9.2, data[3] }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
for _, pulse in {
	{ "CommandWestPulseSouth", -34.12, 7 },
	{ "CommandWestPulseNorth", -34.12, 23 },
} do
	local data: any = pulse
	addPart(data[1], { 0.24, 6.8, 0.34 }, { data[2], 9.2, data[3] }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
for _, beacon in {
	{ "CommandRoofBeaconSouthWest", -30.5, 3.5 },
	{ "CommandRoofBeaconSouthEast", -7.5, 3.5 },
	{ "CommandRoofBeaconNorthWest", -30.5, 26.5 },
	{ "CommandRoofBeaconNorthEast", -7.5, 26.5 },
} do
	local data: any = beacon
	addPart(data[1], { 0.55, 1.4, 1.4 }, { data[2], 20.45, data[3] }, { 0, 0, 90 }, {
		Color = "Team",
		Material = "Neon",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = "Cylinder",
	})
end
addPart("CommandForecourtDeck", { 12, 0.16, 14 }, { 1, 2.09, 13 }, nil, {
	Color = "MetalDark",
	Material = "DiamondPlate",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for _, edge in {
	{ "CommandForecourtEdgeSouth", 6.08 },
	{ "CommandForecourtEdgeNorth", 19.92 },
} do
	local data: any = edge
	addPart(data[1], { 12.2, 0.1, 0.22 }, { 1, 2.2, data[2] }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
addPart("CommandInteriorLight", { 2.2, 0.3, 2.2 }, { -19, 15.7, 15 }, nil, {
	Color = "WarmLight",
	Material = "Neon",
	Role = "Light",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Light = { Brightness = 1.4, Range = 25, Color = "WarmLight", Shadows = false },
})
addPart("CommandConsoleBody", { 0.75, 3.2, 10 }, { -31.55, 5.1, 15 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for index, z in { 12, 15, 18 } do
	local screenName = if index == 1
		then "CommandConsoleScreenLeft"
		else if index == 2 then "CommandConsoleScreenCenter" else "CommandConsoleScreenRight"
	addPart(screenName, { 0.16, 1.25, 2.35 }, { -31.1, 5.65, z }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "InteriorDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
addPart("CommandTacticalTable", { 6, 1.25, 3.6 }, { -24.5, 3.65, 27 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("CommandTacticalSurface", { 5.6, 0.08, 3.2 }, { -24.5, 4.32, 27 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})

-- The supply building doubles as a protected aircrew connector. Its two side portals preserve
-- cover while providing a direct, full-avatar route from the owned spawn to the runway.
addPart("SupplyFoundation", { 24, 1, 28 }, { 25, 2.5, 78 }, nil, {
	Color = "ConcreteDark",
	Role = "SupplyBuilding",
})
addPart("SupplyRoof", { 24, 1, 28 }, { 25, 14.5, 78 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "SupplyBuilding",
})
addArchitecture("SupplyRoofSlopeSouth", { 23.5, 2, 13.8 }, { 25, 16, 71.1 }, nil, "ConcreteDark", "Metal", "Wedge")
addArchitecture("SupplyRoofSlopeNorth", { 23.5, 2, 13.8 }, { 25, 16, 84.9 }, { 0, 180, 0 }, "ConcreteDark", "Metal", "Wedge")
addArchitecture("SupplyRoofVentLeft", { 2.6, 2, 2 }, { 20, 17.7, 78 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
addArchitecture("SupplyRoofVentRight", { 2.6, 2, 2 }, { 30, 17.7, 78 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
addPart("SupplyBackWall", { 22, 12, 2 }, { 25, 8, 91 }, nil, { Role = "SupplyBuilding" })
addPart("SupplyLeftWallSouth", { 2, 12, 13 }, { 14, 8, 71.5 }, nil, { Role = "SupplyBuilding" })
addPart("SupplyLeftWallNorth", { 2, 12, 5 }, { 14, 8, 88.5 }, nil, { Role = "SupplyBuilding" })
addPart("SupplyRightWallSouth", { 2, 12, 13 }, { 36, 8, 71.5 }, nil, { Role = "SupplyBuilding" })
addPart("SupplyRightWallNorth", { 2, 12, 5 }, { 36, 8, 88.5 }, nil, { Role = "SupplyBuilding" })
addPart("SupplyLeftTransitLintel", { 2, 3, 8 }, { 14, 12.5, 82 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "SupplyBuilding",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("SupplyRightTransitLintel", { 2, 3, 8 }, { 36, 12.5, 82 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "SupplyBuilding",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("SupplyFrontLeft", { 7, 12, 2 }, { 17.5, 8, 65 }, nil, { Role = "SupplyBuilding" })
addPart("SupplyFrontRight", { 7, 12, 2 }, { 32.5, 8, 65 }, nil, { Role = "SupplyBuilding" })
addPart("SupplyDoorLintel", { 8, 3, 2 }, { 25, 13.5, 65 }, nil, { Role = "SupplyBuilding" })
addPart("SupplySouthWindow", { 0.25, 3, 7 }, { 37.08, 9.5, 71.5 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "Window",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.3,
})
addPart("SupplyNorthWindow", { 0.25, 3, 3 }, { 37.08, 9.5, 88.5 }, nil, {
	Color = "Glass",
	Material = "Glass",
	Role = "Window",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.3,
})
addAccent("SupplyRoofBand", { 23, 0.5, 0.6 }, { 25, 14.05, 64.55 })
addArchitecture("SupplyDoorCanopy", { 8, 1.2, 5 }, { 25, 13.9, 62.5 }, nil, "Team", "Metal", "Wedge")
for _, doorFrame in {
	{ "SupplyDoorFrameLeft", 21.2 },
	{ "SupplyDoorFrameRight", 28.8 },
} do
	addPart(doorFrame[1], { 0.55, 8.5, 0.48 }, { doorFrame[2], 7.4, 63.86 }, nil, {
		Color = "Metal",
		Material = "Metal",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end

for index, marker in {
	{ 7, 82 },
	{ 20, 81.75 },
	{ 33, 81.4 },
	{ 47, 80.95 },
} do
	local markerData: any = marker
	addPart("JetAccessLane0" .. tostring(index) .. "South", { 3.6, 0.1, 0.38 }, {
		markerData[1],
		3.08,
		markerData[2] - 0.9,
	}, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "JetAccessGuide",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	addPart("JetAccessLane0" .. tostring(index) .. "North", { 3.6, 0.1, 0.38 }, {
		markerData[1],
		3.08,
		markerData[2] + 0.9,
	}, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "JetAccessGuide",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end

for _, portal in {
	{ Name = "Left", X = 14 },
	{ Name = "Right", X = 36 },
} do
	local portalData: any = portal
	local sideName = portalData.Name
	local x = portalData.X
	addPart("SupplyTransitPortal" .. sideName .. "South", { 0.22, 7.5, 0.22 }, { x, 6.75, 78.15 }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "JetAccessGuide",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	addPart("SupplyTransitPortal" .. sideName .. "North", { 0.22, 7.5, 0.22 }, { x, 6.75, 85.85 }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "JetAccessGuide",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	addPart("SupplyTransitPortal" .. sideName .. "Top", { 0.22, 0.22, 7.92 }, { x, 10.55, 82 }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "JetAccessGuide",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end

addPart("SupplyRackLeftPost", { 0.35, 7, 0.35 }, { 20.6, 6.5, 88.5 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("SupplyRackRightPost", { 0.35, 7, 0.35 }, { 29.4, 6.5, 88.5 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("SupplyRackLowerShelf", { 9.2, 0.28, 2.4 }, { 25, 4.2, 88.5 }, nil, {
	Color = "Crate",
	Material = "Wood",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("SupplyRackUpperShelf", { 9.2, 0.28, 2.4 }, { 25, 8.15, 88.5 }, nil, {
	Color = "Crate",
	Material = "Wood",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})

-- A closed logistics depot replaces the empty western hardstand with one readable
-- military function. Its south loading door is the only exterior opening.
addPart("LogisticsFoundation", { 24, 1, 26 }, { -96, 2.5, 65 }, nil, {
	Color = "ConcreteDark",
	Material = "Concrete",
	Role = "LogisticsDepot",
})
addPart("LogisticsRoof", { 24, 1, 26 }, { -96, 15.5, 65 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "LogisticsDepot",
})
addPart("LogisticsWestWall", { 2, 12, 24 }, { -107, 9, 65 }, nil, { Role = "LogisticsDepot" })
addPart("LogisticsEastWall", { 2, 12, 24 }, { -85, 9, 65 }, nil, { Role = "LogisticsDepot" })
addPart("LogisticsRearWall", { 22, 12, 2 }, { -96, 9, 77 }, nil, { Role = "LogisticsDepot" })
addPart("LogisticsFrontLeftWall", { 7, 12, 2 }, { -103.5, 9, 53 }, nil, { Role = "LogisticsDepot" })
addPart("LogisticsFrontRightWall", { 7, 12, 2 }, { -88.5, 9, 53 }, nil, { Role = "LogisticsDepot" })
addPart("LogisticsDoorLintel", { 8, 3, 2 }, { -96, 13.5, 53 }, nil, { Role = "LogisticsDepot" })
addArchitecture(
	"LogisticsRoofSlopeSouth",
	{ 23.5, 2, 13 },
	{ -96, 17, 58.5 },
	nil,
	"ConcreteDark",
	"Metal",
	"Wedge"
)
addArchitecture(
	"LogisticsRoofSlopeNorth",
	{ 23.5, 2, 13 },
	{ -96, 17, 71.5 },
	{ 0, 180, 0 },
	"ConcreteDark",
	"Metal",
	"Wedge"
)
addArchitecture("LogisticsRoofVentLeft", { 2.6, 2, 2 }, { -101, 18.7, 65 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
addArchitecture("LogisticsRoofVentRight", { 2.6, 2, 2 }, { -91, 18.7, 65 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
addArchitecture("LogisticsDoorCanopy", { 8, 1.2, 5 }, { -96, 13.9, 50.5 }, nil, "Team", "Metal", "Wedge")
for _, frame in {
	{ "LogisticsDoorFrameLeft", -100.2, 7.5, { 0.42, 9, 0.55 } },
	{ "LogisticsDoorFrameRight", -91.8, 7.5, { 0.42, 9, 0.55 } },
	{ "LogisticsDoorFrameHeader", -96, 12.25, { 8.8, 0.5, 0.55 } },
} do
	local data: any = frame
	addPart(data[1], data[4], { data[2], data[3], 51.9 }, nil, {
		Color = "Metal",
		Material = "Metal",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end
addPart("LogisticsRoofBand", { 23, 0.5, 0.6 }, { -96, 15.05, 51.45 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for _, pulse in {
	{ "LogisticsFacadePulseLeft", -104.5 },
	{ "LogisticsFacadePulseRight", -87.5 },
} do
	local data: any = pulse
	addPart(data[1], { 0.3, 6, 0.25 }, { data[2], 9, 51.55 }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
addPart("LogisticsLoadingApron", { 16, 0.16, 7 }, { -96, 2.09, 48.5 }, nil, {
	Color = "MetalDark",
	Material = "DiamondPlate",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for _, rib in {
	{ "LogisticsSideRibWestSouth", -108.1, 59 },
	{ "LogisticsSideRibWestNorth", -108.1, 71 },
	{ "LogisticsSideRibEastSouth", -83.9, 59 },
	{ "LogisticsSideRibEastNorth", -83.9, 71 },
} do
	local data: any = rib
	addPart(data[1], { 0.3, 9, 0.8 }, { data[2], 9, data[3] }, nil, {
		Color = "TeamDark",
		Material = "Metal",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end
for _, plate in {
	{ "LogisticsFacadeArmorLeft", -103.5 },
	{ "LogisticsFacadeArmorRight", -88.5 },
} do
	local data: any = plate
	addPart(data[1], { 5.8, 4.5, 0.25 }, { data[2], 8, 51.85 }, nil, {
		Color = "MetalDark",
		Material = "DiamondPlate",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end
addPart("LogisticsRoofSpine", { 1.1, 1, 21 }, { -96, 18.55, 65 }, nil, {
	Color = "TeamDark",
	Material = "DiamondPlate",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
})
addPart("LogisticsRoofSpineGlow", { 0.24, 0.14, 19.5 }, { -96, 19.08, 65 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "FacadeDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for _, bumper in {
	{ "LogisticsDockBumperLeft", -101.5 },
	{ "LogisticsDockBumperRight", -90.5 },
} do
	local data: any = bumper
	addPart(data[1], { 1.5, 1.2, 0.4 }, { data[2], 3.25, 51.7 }, nil, {
		Color = "MetalDark",
		Material = "DiamondPlate",
		Role = "FacadeDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end
addPart("LogisticsRackLeftPost", { 0.35, 7, 0.35 }, { -100.5, 6.5, 73 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("LogisticsRackRightPost", { 0.35, 7, 0.35 }, { -91.5, 6.5, 73 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("LogisticsRackLowerShelf", { 9.2, 0.28, 2.4 }, { -96, 4.2, 73 }, nil, {
	Color = "Crate",
	Material = "Wood",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("LogisticsRackUpperShelf", { 9.2, 0.28, 2.4 }, { -96, 8.15, 73 }, nil, {
	Color = "Crate",
	Material = "Wood",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})

-- The original long right wall intersected the command bunker. The covered
-- maintenance hangar starts one stud behind that reviewed shell and preserves
-- the full 36-stud tank-forward lane below an 18-stud overhead plane.
addPart("TankBayLeftWall", { 3, 16, 40 }, { -77, 10, 52 }, nil, { Color = "ConcreteDark", Role = "TankBay" })
addPart("TankBayRightWall", { 3, 16, 40 }, { -31, 10, 52 }, nil, { Color = "ConcreteDark", Role = "TankBay" })
addPart("TankBayRearWall", { 49, 16, 3 }, { -54, 10, 72 }, nil, { Color = "ConcreteDark", Role = "TankBay" })
addPart("TankBayRoof", { 49, 1, 40 }, { -54, 18.5, 52 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "TankBay",
})
addPart("TankBayFrontHeader", { 49, 2, 2 }, { -54, 19, 32 }, nil, {
	Color = "ConcreteDark",
	Material = "Metal",
	Role = "TankBay",
})
addAccent("TankBayLeftBand", { 0.5, 0.55, 38 }, { -75.22, 18.15, 52 })
addAccent("TankBayRightBand", { 0.5, 0.55, 38 }, { -32.78, 18.15, 52 })
addAccent("TankBayRearBand", { 47, 0.55, 0.5 }, { -54, 18.15, 70.22 })
for _, detail in {
	{ "TankHangarRoofSlopeWest", { 39.5, 2, 24.5 }, { -66.25, 20, 52 }, { 0, 90, 0 }, "ConcreteDark", "Metal", "Wedge", true },
	{ "TankHangarRoofSlopeEast", { 39.5, 2, 24.5 }, { -41.75, 20, 52 }, { 0, -90, 0 }, "ConcreteDark", "Metal", "Wedge", true },
	{ "TankHangarRoofVentFront", { 2.8, 2.2, 2.2 }, { -54, 21.7, 44 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder", true },
	{ "TankHangarRoofVentRear", { 2.8, 2.2, 2.2 }, { -54, 21.7, 60 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder", true },
	{ "TankHangarRoofSpine", { 1.1, 1, 36 }, { -54, 21.45, 52 }, nil, "TeamDark", "DiamondPlate", "Block", true },
	{ "TankHangarRoofSpineGlow", { 0.24, 0.14, 34 }, { -54, 21.98, 52 }, nil, "Team", "Neon", "Block", false },
	{ "TankHangarPortalFrameLeft", { 1, 16, 0.5 }, { -76.4, 10, 31.75 }, nil, "Metal", "Metal", "Block", true },
	{ "TankHangarPortalFrameRight", { 1, 16, 0.5 }, { -31.6, 10, 31.75 }, nil, "Metal", "Metal", "Block", true },
	{ "TankHangarPortalGlowLeft", { 0.25, 12, 0.24 }, { -75.82, 10, 31.45 }, nil, "Team", "Neon", "Block", false },
	{ "TankHangarPortalGlowRight", { 0.25, 12, 0.24 }, { -32.18, 10, 31.45 }, nil, "Team", "Neon", "Block", false },
	{ "TankHangarPortalHeaderArmor", { 42, 1, 1 }, { -54, 18.6, 30.9 }, nil, "MetalDark", "DiamondPlate", "Block", true },
	{ "TankHangarPortalHeaderBand", { 40, 0.3, 0.3 }, { -54, 19.28, 30.72 }, nil, "Team", "Neon", "Block", false },
	{ "TankHangarSideRibWestFront", { 0.3, 13, 0.8 }, { -78.62, 10.5, 42 }, nil, "TeamDark", "Metal", "Block", true },
	{ "TankHangarSideRibWestRear", { 0.3, 13, 0.8 }, { -78.62, 10.5, 62 }, nil, "TeamDark", "Metal", "Block", true },
	{ "TankHangarSideRibEastFront", { 0.3, 13, 0.8 }, { -29.38, 10.5, 42 }, nil, "TeamDark", "Metal", "Block", true },
	{ "TankHangarSideRibEastRear", { 0.3, 13, 0.8 }, { -29.38, 10.5, 62 }, nil, "TeamDark", "Metal", "Block", true },
	{ "TankHangarCeilingLightFront", { 6, 0.1, 1 }, { -54, 18.06, 43 }, nil, "WarmLight", "Neon", "Block", false },
	{ "TankHangarCeilingLightRear", { 6, 0.1, 1 }, { -54, 18.06, 61 }, nil, "WarmLight", "Neon", "Block", false },
} do
	local data: any = detail
	addPart(data[1], data[2], data[3], data[4], {
		Color = data[5],
		Material = data[6],
		Role = "TankHangarDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = data[8],
		Shape = data[7],
	})
end

-- A visual-only maintenance gantry frames the parked tank without entering its forward clearance lane.
addPart("TankServiceGantryLeftPost", { 0.8, 17, 0.8 }, { -72.5, 10.5, 56 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "TankServiceGantry",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("TankServiceGantryRightPost", { 0.8, 17, 0.8 }, { -35.5, 10.5, 56 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "TankServiceGantry",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("TankServiceGantryBeam", { 38, 0.9, 0.9 }, { -54, 19.15, 56 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "TankServiceGantry",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})

-- Aircrew shed sits outside the runway clearance and opens toward the runway.
addPart("AircrewFoundation", { 20, 1, 28 }, { 103, 2.5, 76 }, nil, {
	Color = "ConcreteDark",
	Role = "AircrewShed",
})
addPart("AircrewRoof", { 20, 1, 28 }, { 103, 13, 76 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "AircrewShed",
})
addArchitecture("AircrewRoofSlopeSouth", { 19.5, 1.8, 13.8 }, { 103, 14.4, 69.1 }, nil, "ConcreteDark", "Metal", "Wedge")
addArchitecture("AircrewRoofSlopeNorth", { 19.5, 1.8, 13.8 }, { 103, 14.4, 82.9 }, { 0, 180, 0 }, "ConcreteDark", "Metal", "Wedge")
addArchitecture("AircrewRoofVent", { 2.5, 1.9, 1.9 }, { 103, 16.1, 76 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
addPart("AircrewRightWall", { 2, 10, 26 }, { 112, 7.5, 76 }, nil, { Role = "AircrewShed" })
addPart("AircrewFrontWall", { 18, 10, 2 }, { 103, 7.5, 63 }, nil, { Role = "AircrewShed" })
addPart("AircrewBackWall", { 18, 10, 2 }, { 103, 7.5, 89 }, nil, { Role = "AircrewShed" })
addPart("AircrewLeftSouthWall", { 2, 10, 6 }, { 94, 7.5, 67 }, nil, { Role = "AircrewShed" })
addPart("AircrewLeftNorthWall", { 2, 10, 6 }, { 94, 7.5, 85 }, nil, { Role = "AircrewShed" })
addAccent("AircrewRoofBand", { 19, 0.5, 0.6 }, { 103, 12.55, 62.55 })
addArchitecture("AircrewRunwayCanopy", { 12, 1.2, 2.5 }, { 91.75, 12.2, 76 }, { 0, 90, 0 }, "Team", "Metal", "Wedge")
addPart("AircrewLockerBank", { 1.1, 6.8, 7 }, { 110.4, 6.4, 80 }, nil, {
	Color = "MetalDark",
	Material = "Metal",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("AircrewBriefingBoard", { 0.16, 3.4, 7 }, { 110.9, 8, 70 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "InteriorDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})

-- The runway-facing aircrew portal and parking stencil give the jet bay a layered,
-- saturated silhouette while remaining fully visual-only around the boarding route.
for _, frame in {
	{ "AircrewPortalSouthPost", { 0.65, 9.2, 0.65 }, { 92.55, 7.6, 64.7 } },
	{ "AircrewPortalNorthPost", { 0.65, 9.2, 0.65 }, { 92.55, 7.6, 87.3 } },
	{ "AircrewPortalHeader", { 0.65, 0.65, 23.25 }, { 92.55, 12.2, 76 } },
} do
	local data: any = frame
	addPart(data[1], data[2], data[3], nil, {
		Color = "Metal",
		Material = "Metal",
		Role = "AirfieldDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end
for _, glow in {
	{ "AircrewPortalSouthGlow", { 0.18, 8.4, 0.28 }, { 92.18, 7.6, 64.7 } },
	{ "AircrewPortalNorthGlow", { 0.18, 8.4, 0.28 }, { 92.18, 7.6, 87.3 } },
	{ "AircrewPortalHeaderGlow", { 0.18, 0.22, 22.5 }, { 92.18, 12.2, 76 } },
} do
	local data: any = glow
	addPart(data[1], data[2], data[3], nil, {
		Color = "Team",
		Material = "Neon",
		Role = "AirfieldDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
for _, brace in {
	{ "AircrewCanopyBraceSouth", 67.5, -90 },
	{ "AircrewCanopyBraceNorth", 84.5, 90 },
} do
	local data: any = brace
	addPart(data[1], { 2.8, 3.2, 0.8 }, { 91.25, 10.4, data[2] }, { 0, data[3], 0 }, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "AirfieldDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
		Shape = "Wedge",
	})
end
for _, outline in {
	{ "JetPadOutlineFront", { 29, 0.12, 0.45 }, { 64, 2.6, 69.5 } },
	{ "JetPadOutlineRear", { 29, 0.12, 0.45 }, { 64, 2.6, 98.5 } },
	{ "JetPadOutlineLeft", { 0.45, 0.12, 29 }, { 49.5, 2.6, 84 } },
	{ "JetPadOutlineRight", { 0.45, 0.12, 29 }, { 78.5, 2.6, 84 } },
} do
	local data: any = outline
	addPart(data[1], data[2], data[3], nil, {
		Color = "Team",
		Material = "Neon",
		Role = "AirfieldDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Transparency = 0.08,
	})
end
for _, threshold in {
	{ "JetPadThresholdFrontLeft", 52, 72 },
	{ "JetPadThresholdFrontRight", 76, 72 },
	{ "JetPadThresholdRearLeft", 52, 96 },
	{ "JetPadThresholdRearRight", 76, 96 },
} do
	local data: any = threshold
	addPart(data[1], { 3.2, 0.12, 0.45 }, { data[2], 2.62, data[3] }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "AirfieldDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Transparency = 0.05,
	})
end
for _, lane in {
	{ "JetBoardingLaneSouth", 55.5, 79.25 },
	{ "JetBoardingLaneNorth", 55.5, 82.85 },
} do
	local data: any = lane
	addPart(data[1], { 6.2, 0.12, 0.38 }, { data[2], 2.64, data[3] }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "AirfieldDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end

-- A compact ground-service strip gives the parked Jet believable scale and a
-- readable destination without entering the left-side boarding route. Every
-- service part remains visual-only so neither infantry nor the aircraft can be
-- trapped by decorative equipment.
addPart("TowTractorChassis", { 5.8, 1.2, 3.2 }, { 85, 3.1, 72 }, nil, {
	Color = "Metal",
	Material = "DiamondPlate",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
})
addPart("TowTractorCab", { 2.6, 1.8, 2.8 }, { 86.2, 4.55, 72 }, nil, {
	Color = "TeamDark",
	Material = "Metal",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
})
addPart("TowTractorBumper", { 0.3, 0.6, 3.4 }, { 81.95, 3.1, 72 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
addPart("TowTractorBeacon", { 0.42, 0.42, 0.42 }, { 86.2, 5.68, 72 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Shape = "Cylinder",
})
for _, wheel in {
	{ "TowTractorWheelFrontSouth", 83.6, 70.48 },
	{ "TowTractorWheelFrontNorth", 83.6, 73.52 },
	{ "TowTractorWheelRearSouth", 86.4, 70.48 },
	{ "TowTractorWheelRearNorth", 86.4, 73.52 },
} do
	local data: any = wheel
	addPart(data[1], { 1.15, 0.55, 1.15 }, { data[2], 2.95, data[3] }, { 0, 90, 0 }, {
		Color = "MetalDark",
		Material = "SmoothPlastic",
		Role = "AirfieldDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
		Shape = "Cylinder",
	})
end

addPart("FuelCartTank", { 4.8, 2.2, 2.2 }, { 86, 3.8, 95 }, nil, {
	Color = "Metal",
	Material = "Metal",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
	Shape = "Cylinder",
})
addPart("FuelCartCradle", { 5.3, 0.45, 2.8 }, { 86, 2.72, 95 }, nil, {
	Color = "MetalDark",
	Material = "DiamondPlate",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
})
addPart("FuelCartHoseReel", { 0.5, 1.6, 1.6 }, { 83.2, 3.65, 95 }, nil, {
	Color = "TeamDark",
	Material = "Metal",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
	Shape = "Cylinder",
})
addPart("FuelCartBeacon", { 0.38, 0.38, 0.38 }, { 88.35, 4.78, 95 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Shape = "Cylinder",
})

for _, post in {
	{ "MaintenanceStandSouthPost", 81.9 },
	{ "MaintenanceStandNorthPost", 86.1 },
} do
	local data: any = post
	addPart(data[1], { 0.35, 2.4, 0.35 }, { 85, 3.7, data[2] }, nil, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "AirfieldDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = true,
	})
end
addPart("MaintenanceStandPlatform", { 2.8, 0.3, 5.2 }, { 85, 5.02, 84 }, nil, {
	Color = "Metal",
	Material = "DiamondPlate",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = true,
})
addPart("MaintenanceStandEdgeGlow", { 2.9, 0.12, 5.3 }, { 85, 5.23, 84 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "AirfieldDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})

-- Two side exits around this wall prevent a direct protected-spawn sightline into the capture point.
addPart("SpawnBlastWall", { 30, 9, 3 }, { 0, 6.5, 61 }, nil, {
	Color = "ConcreteDark",
	Role = "SpawnShield",
})
addAccent("SpawnBlastWallBand", { 29, 0.5, 0.55 }, { 0, 11.15, 59.2 })

-- Perimeter walls leave explicit infantry, tank, infiltration, and runway gates.
for _, segment in {
	{ "FrontFarLeft", 38, 3, -95, -94 },
	{ "FrontTankRight", 17, 3, -27.5, -94 },
	{ "FrontInfantryRight", 19, 3, 28.5, -94 },
	{ "FrontRunwayRight", 24, 3, 102, -94 },
	{ "RearFarLeft", 52, 3, -88, 110 },
	{ "RearMidLeft", 39, 3, -38.5, 110 },
	{ "RearInfantryRight", 19, 3, 28.5, 110 },
	{ "RearRunwayRight", 24, 3, 102, 110 },
} do
	local data: any = segment
	addWallSegment(data[1], data[2], data[3], data[4], data[5])
end

for _, segment in {
	{ "LeftFront", 3, 60, -114, -64 },
	{ "LeftMiddle", 3, 60, -114, 22 },
	{ "LeftRear", 3, 52, -114, 84 },
	{ "RightFront", 3, 112, 114, -38 },
	{ "RightRear", 3, 64, 114, 78 },
} do
	local data: any = segment
	addWallSegment(data[1], data[2], data[3], data[4], data[5])
end

for _, pylon in {
	{ "TankGateLeft", -76, -94 },
	{ "TankGateRight", -36, -94 },
	{ "InfantryGateLeft", -19, -94 },
	{ "InfantryGateRight", 19, -94 },
	{ "RunwayGateLeft", 38, -94 },
	{ "RunwayGateRight", 90, -94 },
	{ "RearGateLeft", -19, 110 },
	{ "RearGateRight", 19, 110 },
} do
	local data: any = pylon
	addGatePylon(data[1], data[2], data[3])
end

-- Observation tower outside both capture core and runway clearance.
for index, offset in {
	{ -3, -3 },
	{ 3, -3 },
	{ -3, 3 },
	{ 3, 3 },
} do
	addPart("TowerLeg" .. tostring(index), { 1, 14, 1 }, { 28 + offset[1], 9, -61 + offset[2] }, nil, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "WatchTower",
	})
end
addArchitecture("TowerCrossBraceLeft", { 0.45, 14, 0.45 }, { 28, 9, -64 }, { 0, 0, -24 }, "MetalDark", "Metal", "Block")
addArchitecture("TowerCrossBraceRight", { 0.45, 14, 0.45 }, { 28, 9, -64 }, { 0, 0, 24 }, "MetalDark", "Metal", "Block")
addPart("TowerDeck", { 9, 1, 9 }, { 28, 16.5, -61 }, nil, { Color = "MetalDark", Material = "Metal", Role = "WatchTower" })
addPart("TowerRoof", { 11, 0.8, 11 }, { 28, 23, -61 }, nil, { Color = "ConcreteDark", Material = "Metal", Role = "WatchTower" })
addPart("TowerFrontRail", { 9, 2.5, 0.5 }, { 28, 18.2, -65 }, nil, { Color = "MetalDark", Material = "Metal", Role = "WatchTower", CanCollide = false, CanQuery = false })
addPart("TowerBackRail", { 9, 2.5, 0.5 }, { 28, 18.2, -57 }, nil, { Color = "MetalDark", Material = "Metal", Role = "WatchTower", CanCollide = false, CanQuery = false })
addPart("TowerLeftRail", { 0.5, 2.5, 8 }, { 24, 18.2, -61 }, nil, { Color = "MetalDark", Material = "Metal", Role = "WatchTower", CanCollide = false, CanQuery = false })
addPart("TowerRightRail", { 0.5, 2.5, 8 }, { 32, 18.2, -61 }, nil, { Color = "MetalDark", Material = "Metal", Role = "WatchTower", CanCollide = false, CanQuery = false })
addAccent("TowerRoofBeacon", { 5, 0.45, 5 }, { 28, 23.65, -61 })

-- Infantry cover forms short 18-28 stud moves without sealing the objective into a bunker.
for _, cover in {
	{ "ApproachBarrierLeft", 16, 4.5, 2.2, -13, -62, 12, "ConcreteDark" },
	{ "ApproachBarrierRight", 16, 4.5, 2.2, 13, -43, -12, "ConcreteDark" },
	{ "CaptureCoverWest", 12, 4.5, 2.4, -29, -9, 28, "Sandbag" },
	{ "CaptureCoverEast", 12, 4.5, 2.4, 25, 10, -25, "Sandbag" },
	{ "CaptureCoverRear", 11, 4.5, 2.4, 3, 31, 8, "Sandbag" },
	{ "TowerLaneCover", 11, 4.5, 2.4, 22, -25, -38, "ConcreteDark" },
} do
	local data: any = cover
	addPart(data[1], { data[2], data[3], data[4] }, { data[5], 4.25, data[6] }, { 0, data[7], 0 }, {
		Color = data[8],
		Material = if data[8] == "Sandbag" then "Fabric" else "Concrete",
		Role = "InfantryCover",
	})
end

for index, crate in {
	{ -29, 4, 35 },
	{ -24, 4, 35 },
	{ -24, 8, 35 },
	{ 10, 4, -18 },
	{ 15, 4, -18 },
	{ 15, 8, -18 },
} do
	addPart("SupplyCrate" .. tostring(index), { 4, 4, 4 }, { crate[1], crate[2], crate[3] }, nil, {
		Color = "Crate",
		Material = "Wood",
		Role = "Crate",
	})
end

-- Low non-colliding earthwork markings reserve future Terrain trenches without blocking vehicles today.
for index, earthwork in {
	{ -52, -108, 44, 8, 0 },
	{ 27, -108, 22, 8, 0 },
	{ -122, -21, 8, 26, 0 },
} do
	addPart("Earthwork" .. tostring(index), { earthwork[3], 0.25, earthwork[4] }, { earthwork[1], 0.12, earthwork[2] }, { 0, earthwork[5], 0 }, {
		Color = "Earth",
		Material = "Ground",
		Role = "Earthwork",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end

-- Runway support, center markings, and low edge lights remain outside collision/query workloads.
addPart("ReinforcementPlatform", { 30, 2.5, 38 }, { 0, 1.25, 132 }, nil, {
	Color = "ConcreteDark",
	Material = "Concrete",
	Role = "SpawnPlatform",
})
addPart("SpawnRearSafetyBarrier", { 30, 4, 1 }, { 0, 4, 151.5 }, nil, {
	Color = "ConcreteDark",
	Material = "Concrete",
	Role = "RearSafety",
})
addPart("SpawnRearSafetyBand", { 29, 0.3, 0.25 }, { 0, 6.15, 150.9 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "RearSafety",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
for _, pylon in {
	{ "SpawnRearSafetyPylonLeft", -15.5 },
	{ "SpawnRearSafetyPylonRight", 15.5 },
} do
	addPart(pylon[1], { 1, 6, 1 }, { pylon[2], 4, 151.5 }, nil, {
		Color = "TeamDark",
		Material = "Metal",
		Role = "RearSafety",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
for _, chevron in {
	{ "SpawnRearReturnChevronLeft", -5, -45 },
	{ "SpawnRearReturnChevronRight", 5, 45 },
} do
	addPart(chevron[1], { 5, 0.12, 2.2 }, { chevron[2], 2.66, 149.7 }, { 0, chevron[3], 0 }, {
		Color = "Team",
		Material = "Neon",
		Role = "RearSafety",
		Shape = "Wedge",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
addPart("RunwayOuterFoundation", { 48, 2, 54 }, { 64, 1, 135 }, nil, {
	Color = "ConcreteDark",
	Material = "Concrete",
	Role = "RunwaySupport",
})
for index = 0, 9 do
	addPart("RunwayStripe" .. tostring(index + 1), { 1.4, 0.08, 10 }, { 64, 2.56, -80 + index * 25 }, nil, {
		Color = "Marking",
		Material = "SmoothPlastic",
		Role = "RunwayMark",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end
for index, z in { -80, -30, 20, 70, 120 } do
	for side, x in { 39.5, 88.5 } do
		addAccent("RunwayEdge" .. tostring(index) .. "_" .. tostring(side), { 0.45, 0.18, 0.45 }, { x, 2.62, z })
	end
end

-- Segmented low capture markers reduce the giant-neon-disc effect while keeping ownership readable.
for index = 1, 12 do
	local angle = ((index - 1) / 12) * math.pi * 2
	local degrees = math.deg(angle)
	addPart("CaptureMarker" .. tostring(index), { 7, 0.16, 1.2 }, { math.cos(angle) * 42, 2.58, math.sin(angle) * 42 }, { 0, -degrees, 0 }, {
		Color = "Team",
		Material = "Neon",
		Role = "CaptureMarker",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Transparency = 0.15,
	})
end

local function addFloodlight(name: string, x: number, z: number, shadows: boolean)
	addPart(name .. "Pole", { 0.7, 18, 0.7 }, { x, 11, z }, nil, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "Floodlight",
		CanCollide = false,
		CanQuery = false,
	})
	addPart(name .. "Head", { 3.2, 0.8, 1.2 }, { x, 20.2, z }, { 0, 0, -12 }, {
		Color = "WarmLight",
		Material = "Neon",
		Role = "Light",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Light = { Brightness = 2.1, Range = 42, Color = "WarmLight", Shadows = shadows },
	})
end

addFloodlight("FloodFrontLeft", -104, -78, false)
addFloodlight("FloodLeftRear", -104, 62, false)
addFloodlight("FloodRearLeft", -25, 101, false)
addFloodlight("FloodRearRight", 25, 101, false)
addFloodlight("FloodAirFront", 102, -72, false)

BaseSectorLayout.Parts = parts

-- Variant pieces are non-colliding: each base keeps identical gameplay geometry while gaining a distinct silhouette.
BaseSectorLayout.Variants = {
	Vanguard = {
		{ Name = "RadarMast", Size = { 1.2, 15, 1.2 }, Position = { -19, 24.7, 15 }, Rotation = { 0, 0, 0 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "RadarBar", Size = { 13, 0.8, 0.8 }, Position = { -19, 31.5, 15 }, Rotation = { 0, 18, 12 }, Color = "Team", Material = "Metal", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "RadarDish", Size = { 0.7, 7, 7 }, Position = { -19, 31.5, 15 }, Rotation = { 0, 18, 0 }, Color = "Concrete", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Cylinder" },
		{ Name = "RadarFeedHorn", Size = { 3.2, 0.6, 0.6 }, Position = { -14.9, 31.5, 15 }, Rotation = { 0, 18, 0 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "RadarBraceLeft", Size = { 8.5, 0.45, 0.45 }, Position = { -22.5, 27.6, 15 }, Rotation = { 0, 0, 58 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "RadarBraceRight", Size = { 8.5, 0.45, 0.45 }, Position = { -15.5, 27.6, 15 }, Rotation = { 0, 0, -58 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "RadarCounterweight", Size = { 3.2, 1.2, 1.2 }, Position = { -24.5, 31.5, 15 }, Rotation = { 0, 18, 0 }, Color = "ConcreteDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "RadarBeacon", Size = { 0.8, 1.4, 1.4 }, Position = { -19, 34.5, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Cylinder" },
		{ Name = "RadarDishRimTop", Size = { 0.4, 0.4, 7.5 }, Position = { -18.55, 35, 15 }, Rotation = { 0, 18, 0 }, Color = "Team", Material = "Metal", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "RadarDishRimBottom", Size = { 0.4, 0.4, 7.5 }, Position = { -18.55, 28, 15 }, Rotation = { 0, 18, 0 }, Color = "Team", Material = "Metal", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "RadarDishRimLeft", Size = { 0.4, 7, 0.4 }, Position = { -19.65, 31.5, 11.65 }, Rotation = { 0, 18, 0 }, Color = "Metal", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "RadarDishRimRight", Size = { 0.4, 7, 0.4 }, Position = { -17.45, 31.5, 18.35 }, Rotation = { 0, 18, 0 }, Color = "Metal", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "RadarGlowSpine", Size = { 0.24, 6.2, 0.24 }, Position = { -18.05, 31.5, 15 }, Rotation = { 0, 18, 0 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "RadarMastCollar", Size = { 0.55, 3.2, 3.2 }, Position = { -19, 23.2, 15 }, Rotation = { 0, 0, 90 }, Color = "ConcreteDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Cylinder" },
	},
	Aegis = {
		{ Name = "CommsMastLeft", Size = { 0.8, 17, 0.8 }, Position = { -27, 25, 15 }, Rotation = { 0, 0, 0 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "CommsMastRight", Size = { 0.8, 17, 0.8 }, Position = { -11, 25, 15 }, Rotation = { 0, 0, 0 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "CommsBridge", Size = { 17, 0.6, 0.6 }, Position = { -19, 31, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "CommsTopBeam", Size = { 20, 0.5, 0.5 }, Position = { -19, 33.2, 15 }, Rotation = { 0, 0, 0 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "CommsArrayLeft", Size = { 0.6, 4, 4 }, Position = { -27, 32.2, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Metal", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Cylinder" },
		{ Name = "CommsArrayRight", Size = { 0.6, 4, 4 }, Position = { -11, 32.2, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Metal", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Cylinder" },
		{ Name = "CommsRelayPod", Size = { 8, 2.2, 2.2 }, Position = { -19, 27, 15 }, Rotation = { 0, 0, 0 }, Color = "ConcreteDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "CommsStatusStrip", Size = { 7.4, 0.35, 2.3 }, Position = { -19, 28.25, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "CommsBraceLeft", Size = { 0.45, 9.2, 0.45 }, Position = { -23, 26.5, 15 }, Rotation = { 0, 0, -54 }, Color = "Metal", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "CommsBraceRight", Size = { 0.45, 9.2, 0.45 }, Position = { -15, 26.5, 15 }, Rotation = { 0, 0, 54 }, Color = "Metal", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "CommsBeaconLeft", Size = { 0.7, 1.2, 1.2 }, Position = { -27, 34.7, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Cylinder" },
		{ Name = "CommsBeaconRight", Size = { 0.7, 1.2, 1.2 }, Position = { -11, 34.7, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Cylinder" },
		{ Name = "CommsArrayGlowLeft", Size = { 0.25, 2.8, 2.8 }, Position = { -26.65, 32.2, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Cylinder" },
		{ Name = "CommsArrayGlowRight", Size = { 0.25, 2.8, 2.8 }, Position = { -10.65, 32.2, 15 }, Rotation = { 0, 0, 0 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Cylinder" },
	},
	Nomad = {
		{ Name = "NomadSpireLeft", Size = { 1, 18, 1 }, Position = { -27, 25.5, 15 }, Rotation = { 0, 0, -10 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "NomadSpireRight", Size = { 1, 18, 1 }, Position = { -11, 25.5, 15 }, Rotation = { 0, 0, 10 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "NomadDiamond", Size = { 9, 0.7, 0.7 }, Position = { -19, 31.2, 15 }, Rotation = { 0, 0, 45 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "NomadDiamondCross", Size = { 9, 0.7, 0.7 }, Position = { -19, 31.2, 15 }, Rotation = { 0, 0, -45 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "NomadLowerBeam", Size = { 14, 0.6, 0.6 }, Position = { -19, 27.1, 15 }, Rotation = { 0, 0, 0 }, Color = "MetalDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Block" },
		{ Name = "NomadSignalShardLeft", Size = { 0.5, 5, 1.2 }, Position = { -25.2, 31.4, 15 }, Rotation = { 0, 0, -14 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "NomadSignalShardRight", Size = { 0.5, 5, 1.2 }, Position = { -12.8, 31.4, 15 }, Rotation = { 0, 0, 14 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "NomadCrown", Size = { 0.9, 3.8, 3.8 }, Position = { -19, 35, 15 }, Rotation = { 0, 0, 0 }, Color = "ConcreteDark", Material = "Metal", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = true, Transparency = 0, Shape = "Cylinder" },
		{ Name = "NomadSpireTipLeft", Size = { 0.7, 1.4, 1.4 }, Position = { -28.55, 34.4, 15 }, Rotation = { 0, 0, -10 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Cylinder" },
		{ Name = "NomadSpireTipRight", Size = { 0.7, 1.4, 1.4 }, Position = { -9.45, 34.4, 15 }, Rotation = { 0, 0, 10 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Cylinder" },
		{ Name = "NomadSignalInnerSlash", Size = { 6, 0.32, 0.32 }, Position = { -19, 31.2, 14.45 }, Rotation = { 0, 0, 45 }, Color = "WarmLight", Material = "Neon", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "NomadSignalInnerBackslash", Size = { 6, 0.32, 0.32 }, Position = { -19, 31.2, 14.45 }, Rotation = { 0, 0, -45 }, Color = "WarmLight", Material = "Neon", Role = "Variant", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "NomadLowerGlowLeft", Size = { 0.3, 6.2, 0.3 }, Position = { -23.4, 27, 15 }, Rotation = { 0, 0, -10 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
		{ Name = "NomadLowerGlowRight", Size = { 0.3, 6.2, 0.3 }, Position = { -14.6, 27, 15 }, Rotation = { 0, 0, 10 }, Color = "Team", Material = "Neon", Role = "Accent", CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0, Shape = "Block" },
	},
}

return BaseSectorLayout
