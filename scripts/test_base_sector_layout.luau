local BaseSectorLayout = require("../src/shared/BaseSectorLayout")
assert(BaseSectorLayout.Version == 18, "base sector layout version mismatch")
assert(BaseSectorLayout.StructuralSurfacePolicyVersion == 1, "structural surface policy mismatch")
assert(BaseSectorLayout.DefaultStructuralColor == "ConcreteDark", "structural surface color is not controlled")
assert(BaseSectorLayout.SpawnVisualPolicyVersion == 1, "spawn visual policy mismatch")
assert(BaseSectorLayout.SpawnLocationTransparency == 1, "logical spawn surface is still visibly covering the base")

local function finite(value)
	return value == value and math.abs(value) < math.huge
end

local function rotatedHalfExtents(part)
	local angle = math.rad(part.Rotation[2])
	local cosine = math.abs(math.cos(angle))
	local sine = math.abs(math.sin(angle))
	local halfX = part.Size[1] * 0.5 * cosine + part.Size[3] * 0.5 * sine
	local halfZ = part.Size[1] * 0.5 * sine + part.Size[3] * 0.5 * cosine
	return halfX, halfZ
end

local function overlapsZone(part, zone)
	local halfX, halfZ = rotatedHalfExtents(part)
	return math.abs(part.Position[1] - zone.X) < halfX + zone.HalfX
		and math.abs(part.Position[3] - zone.Z) < halfZ + zone.HalfZ
end

local materialNames = {
	Concrete = true,
	Metal = true,
	DiamondPlate = true,
	Glass = true,
	Fabric = true,
	Wood = true,
	Ground = true,
	Neon = true,
	SmoothPlastic = true,
}

local colorNames = {
	Team = true,
	TeamDark = true,
	Concrete = true,
	ConcreteDark = true,
	Metal = true,
	MetalDark = true,
	Glass = true,
	Sandbag = true,
	Crate = true,
	Earth = true,
	Marking = true,
	WarmLight = true,
}

local validShapes = {
	Block = true,
	Cylinder = true,
	Wedge = true,
	CornerWedge = true,
}

local names = {}
local partsByName = {}
local collidableCount = 0
local lightCount = 0
local accentCount = 0
local roleCounts = {}
local gantryParts = {}
local interiorParts = {}
local architectureParts = {}
local architectureWedgeCount = 0
local facadeParts = {}
local jetAccessGuideParts = {}
local airfieldDetailParts = {}
local gatePylonParts = {}
local rearSafetyParts = {}
local neonAccentCount = 0
local tankHangarDetailParts = {}

for _, part in BaseSectorLayout.Parts do
	assert(not names[part.Name], "duplicate shared part name: " .. part.Name)
	names[part.Name] = true
	partsByName[part.Name] = part
	assert(#part.Size == 3 and #part.Position == 3 and #part.Rotation == 3, "invalid transform tuple: " .. part.Name)
	for _, value in part.Size do
		assert(finite(value) and value > 0, "invalid size: " .. part.Name)
	end
	for _, value in part.Position do
		assert(finite(value), "invalid position: " .. part.Name)
	end
	for _, value in part.Rotation do
		assert(finite(value), "invalid rotation: " .. part.Name)
	end
	assert(materialNames[part.Material], "unknown material key: " .. part.Material)
	assert(colorNames[part.Color], "unknown color key: " .. part.Color)
	assert(validShapes[part.Shape], "unknown shape: " .. part.Shape)
	assert(part.Transparency >= 0 and part.Transparency <= 1, "invalid transparency: " .. part.Name)
	roleCounts[part.Role] = (roleCounts[part.Role] or 0) + 1
	if part.CanCollide then
		collidableCount += 1
		for _, zone in BaseSectorLayout.ClearanceZones do
			local allowedGround = zone.Name == "JetRunway" and part.Role == "RunwaySupport"
			local partBottom = part.Position[2] - part.Size[2] * 0.5
			local allowedTankOverhead = zone.Name == "TankForwardLane"
				and (part.Name == "TankBayRoof" or part.Name == "TankBayFrontHeader")
				and partBottom >= BaseSectorLayout.TankHangarMinimumOverheadY
			assert(
				allowedGround or allowedTankOverhead or not overlapsZone(part, zone),
				part.Name .. " blocks " .. zone.Name
			)
		end
	end
	if part.Light then
		lightCount += 1
		assert(part.CanCollide == false, "light head should not collide: " .. part.Name)
		assert(part.Light.Brightness > 0 and part.Light.Range > 0, "invalid light: " .. part.Name)
	end
	if part.Color == "Team" then
		accentCount += 1
		assert(part.CanCollide == false, "team accent changes must not alter collision: " .. part.Name)
	end
	if part.Role == "Accent" then
		assert(part.Color == "Team" and part.Material == "Neon", part.Name .. " must remain a vivid neon accent")
		neonAccentCount += 1
	end
	if part.Role == "GateMarker" then
		table.insert(gatePylonParts, part)
		assert(
			part.Color == "TeamDark"
				and part.Material == "Metal"
				and part.Shape == "Wedge"
				and part.CanCollide == false
				and part.CanQuery == false
				and part.CastShadow == false,
			part.Name .. " must remain a visual-only angular faction gate marker"
		)
	end
	if part.Role == "RunwayMark" then
		local runwayMin = BaseSectorLayout.Runway.Position[3] - BaseSectorLayout.Runway.Size[3] * 0.5
		local runwayMax = BaseSectorLayout.Runway.Position[3] + BaseSectorLayout.Runway.Size[3] * 0.5
		assert(part.Position[3] - part.Size[3] * 0.5 >= runwayMin, part.Name .. " starts before runway")
		assert(part.Position[3] + part.Size[3] * 0.5 <= runwayMax, part.Name .. " ends after runway")
	end
	if part.Role == "TankServiceGantry" then
		table.insert(gantryParts, part)
		assert(
			part.CanCollide == false and part.CanQuery == false and part.CastShadow == false,
			part.Name .. " must remain visual-only"
		)
	end
	if part.Role == "InteriorDetail" then
		table.insert(interiorParts, part)
		assert(
			part.CanCollide == false
				and part.CanQuery == false
				and part.CastShadow == false
				and part.Light == nil,
			part.Name .. " must remain low-cost visual-only interior detail"
		)
		for _, zone in BaseSectorLayout.ClearanceZones do
			assert(not overlapsZone(part, zone), part.Name .. " enters " .. zone.Name)
		end
	end
	if part.Role == "ArchitectureDetail" then
		table.insert(architectureParts, part)
		if part.Shape == "Wedge" or part.Shape == "CornerWedge" then
			architectureWedgeCount += 1
		end
		assert(
			part.CanCollide == false
				and part.CanQuery == false
				and part.CastShadow == false
				and part.Light == nil,
			part.Name .. " must remain low-cost visual-only architecture"
		)
		for _, zone in BaseSectorLayout.ClearanceZones do
			assert(not overlapsZone(part, zone), part.Name .. " enters " .. zone.Name)
		end
		end
		if part.Role == "FacadeDetail" then
			table.insert(facadeParts, part)
			assert(
				part.CanCollide == false
					and part.CanQuery == false
					and part.Light == nil,
				part.Name .. " must remain visual-only facade detail"
			)
			for _, zone in BaseSectorLayout.ClearanceZones do
				assert(not overlapsZone(part, zone), part.Name .. " enters " .. zone.Name)
			end
		end
		if part.Role == "JetAccessGuide" then
		table.insert(jetAccessGuideParts, part)
		assert(
			part.Color == "Team"
				and part.Material == "Neon"
				and part.CanCollide == false
				and part.CanQuery == false
				and part.CastShadow == false,
			part.Name .. " must remain a vivid visual-only route guide"
		)
	end
	if part.Role == "AirfieldDetail" then
		table.insert(airfieldDetailParts, part)
		assert(
			part.CanCollide == false
				and part.CanQuery == false
				and part.Light == nil,
			part.Name .. " must remain visual-only airfield detail"
		)
	end
	if part.Role == "TankHangarDetail" then
		table.insert(tankHangarDetailParts, part)
		assert(
			not part.CanCollide and not part.CanQuery and part.Light == nil,
			part.Name .. " must remain visual-only tank-hangar detail"
		)
		for _, zone in BaseSectorLayout.ClearanceZones do
			if overlapsZone(part, zone) then
				local partBottom = part.Position[2] - part.Size[2] * 0.5
				assert(
					zone.Name == "TankForwardLane"
						and partBottom >= BaseSectorLayout.TankHangarMinimumOverheadY,
					part.Name .. " enters " .. zone.Name
				)
			end
		end
	end
	if part.Role == "RearSafety" then
		table.insert(rearSafetyParts, part)
		if part.Name ~= "SpawnRearSafetyBarrier" then
			assert(
				not part.CanCollide and not part.CanQuery and not part.CastShadow,
				part.Name .. " rear-safety guide must remain visual-only"
			)
		end
	end
end

local sharedCount = #BaseSectorLayout.Parts
assert(sharedCount >= BaseSectorLayout.PartBudget.Minimum, "base sector is below its detail floor")
assert(
	collidableCount <= BaseSectorLayout.PartBudget.MaximumCollidable,
	string.format("too many collidable base parts: %d", collidableCount)
)
assert(lightCount <= BaseSectorLayout.PartBudget.MaximumLights, "too many dynamic lights")
assert(accentCount >= 24, "ownership accents are too sparse")
assert(neonAccentCount >= 24, "base perimeter neon accents are too sparse")
assert(#gatePylonParts == BaseSectorLayout.PartBudget.GatePylonParts, "gate pylon count mismatch")
assert(
	#rearSafetyParts == BaseSectorLayout.PartBudget.RearSafetyParts
		and #BaseSectorLayout.RearSafetyNames == BaseSectorLayout.PartBudget.RearSafetyParts,
	"spawn rear-safety part count mismatch"
)
assert((roleCounts.CommandBunker or 0) >= 8, "command bunker lacks structural detail")
assert((roleCounts.InfantryCover or 0) >= 6, "insufficient infantry cover")
assert((roleCounts.Perimeter or 0) >= 12, "perimeter has insufficient segmentation")
assert(
	#gantryParts == BaseSectorLayout.PartBudget.TankServiceGantryParts,
	"tank service gantry part count mismatch"
)
assert(
	#interiorParts == BaseSectorLayout.PartBudget.InteriorDetailParts
		and #BaseSectorLayout.InteriorDetailNames == BaseSectorLayout.PartBudget.InteriorDetailParts,
	"base interior detail count mismatch"
)
assert(
	#architectureParts == BaseSectorLayout.PartBudget.ArchitectureDetailParts
		and #BaseSectorLayout.ArchitectureDetailNames == BaseSectorLayout.PartBudget.ArchitectureDetailParts,
	"base architecture detail count mismatch"
)
assert(
	architectureWedgeCount == BaseSectorLayout.PartBudget.ArchitectureWedgeParts,
	"base architecture wedge count mismatch"
)
assert(
	#facadeParts == BaseSectorLayout.PartBudget.FacadeDetailParts
		and #BaseSectorLayout.FacadeDetailNames == BaseSectorLayout.PartBudget.FacadeDetailParts,
	"base facade detail count mismatch"
)
assert(
	#jetAccessGuideParts == BaseSectorLayout.PartBudget.JetAccessGuideParts
		and #BaseSectorLayout.JetAccessGuideNames == BaseSectorLayout.PartBudget.JetAccessGuideParts,
	"jet access guide count mismatch"
)
assert(
	#airfieldDetailParts == BaseSectorLayout.PartBudget.AirfieldDetailParts
		and #BaseSectorLayout.AirfieldDetailNames == BaseSectorLayout.PartBudget.AirfieldDetailParts,
	"airfield detail count mismatch"
)
assert(
	#tankHangarDetailParts == BaseSectorLayout.PartBudget.TankHangarDetailParts
		and #BaseSectorLayout.TankHangarDetailNames == BaseSectorLayout.PartBudget.TankHangarDetailParts,
	"tank maintenance hangar detail count mismatch"
)

local expectedInteriorNames = {}
for _, name in BaseSectorLayout.InteriorDetailNames do
	assert(not expectedInteriorNames[name], "duplicate interior detail contract name: " .. name)
	expectedInteriorNames[name] = true
end

local function insideInteriorEnvelope(part, minimum, maximum)
	for axis = 1, 3 do
		assert(math.abs(part.Rotation[axis]) <= 0.001, part.Name .. " interior rotation is not axis-aligned")
		local partMinimum = part.Position[axis] - part.Size[axis] * 0.5
		local partMaximum = part.Position[axis] + part.Size[axis] * 0.5
		assert(
			partMinimum >= minimum[axis] - 0.001 and partMaximum <= maximum[axis] + 0.001,
			part.Name .. " leaves its building envelope"
		)
	end
end

for _, part in interiorParts do
	assert(expectedInteriorNames[part.Name], "unexpected interior detail: " .. part.Name)
	expectedInteriorNames[part.Name] = nil
	if string.sub(part.Name, 1, 7) == "Command" then
		insideInteriorEnvelope(part, { -32, 3, 1 }, { -6, 16, 29 })
	elseif string.sub(part.Name, 1, 6) == "Supply" then
		insideInteriorEnvelope(part, { 15, 3, 66 }, { 35, 14, 90 })
	elseif string.sub(part.Name, 1, 7) == "Aircrew" then
		insideInteriorEnvelope(part, { 93, 3, 64 }, { 111, 12.5, 88 })
	elseif string.sub(part.Name, 1, 9) == "Logistics" then
		insideInteriorEnvelope(part, { -106, 3, 54 }, { -86, 15, 76 })
	else
		error("interior detail has no reviewed building: " .. part.Name)
	end
end
assert(next(expectedInteriorNames) == nil, "expected interior detail is missing")

local expectedArchitectureNames = {}
for _, name in BaseSectorLayout.ArchitectureDetailNames do
	assert(not expectedArchitectureNames[name], "duplicate architecture detail contract name: " .. name)
	expectedArchitectureNames[name] = true
end
for _, part in architectureParts do
	assert(expectedArchitectureNames[part.Name], "unexpected architecture detail: " .. part.Name)
	expectedArchitectureNames[part.Name] = nil
end
assert(next(expectedArchitectureNames) == nil, "expected architecture detail is missing")

local expectedFacadeNames = {}
local facadeAccentCount = 0
for _, name in BaseSectorLayout.FacadeDetailNames do
	assert(not expectedFacadeNames[name], "duplicate facade detail contract name: " .. name)
	expectedFacadeNames[name] = true
end
for _, part in facadeParts do
	assert(expectedFacadeNames[part.Name], "unexpected facade detail: " .. part.Name)
	expectedFacadeNames[part.Name] = nil
	if part.Color == "Team" and part.Material == "Neon" then
		facadeAccentCount += 1
	end
end
assert(next(expectedFacadeNames) == nil, "expected facade detail is missing")
assert(facadeAccentCount >= 6, "facade lacks vivid faction accents")
for _, name in {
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
} do
	local part = assert(partsByName[name], "missing command exterior detail: " .. name)
	assert(not part.CanCollide and not part.CanQuery and part.Light == nil, name .. " must stay cosmetic")
end
assert(partsByName.CommandWindowAwningLeft.Shape == "Wedge", "left command window awning lost its angular profile")
assert(partsByName.CommandWindowAwningRight.Shape == "Wedge", "right command window awning lost its angular profile")
assert(partsByName.CommandRoofSpine.Material == "DiamondPlate", "command roof spine lost mechanical material")
assert(
	partsByName.CommandRoofSpineGlow.Color == "Team" and partsByName.CommandRoofSpineGlow.Material == "Neon",
	"command roof spine lost vivid faction identification"
)
for _, name in {
	"CommandRearPulseLeft",
	"CommandRearPulseRight",
	"CommandWestPulseSouth",
	"CommandWestPulseNorth",
	"CommandRoofBeaconSouthWest",
	"CommandRoofBeaconSouthEast",
	"CommandRoofBeaconNorthWest",
	"CommandRoofBeaconNorthEast",
	"CommandForecourtEdgeSouth",
	"CommandForecourtEdgeNorth",
} do
	local part = partsByName[name]
	assert(part.Color == "Team" and part.Material == "Neon", name .. " lost vivid faction identification")
end
assert(
	partsByName.CommandForecourtDeck.Material == "DiamondPlate"
		and partsByName.CommandForecourtDeck.Color == "MetalDark",
	"command forecourt lost its restrained military material"
)
assert(
	partsByName.LogisticsRoofSpine.Material == "DiamondPlate"
		and partsByName.LogisticsRoofSpineGlow.Color == "Team"
		and partsByName.LogisticsRoofSpineGlow.Material == "Neon",
	"logistics roofline lost its mechanical faction identity"
)
for _, name in {
	"LogisticsFacadeArmorLeft",
	"LogisticsFacadeArmorRight",
	"LogisticsDockBumperLeft",
	"LogisticsDockBumperRight",
} do
	assert(partsByName[name].Material == "DiamondPlate", name .. " lost its armored material")
end

local expectedJetAccessGuideNames = {}
for _, name in BaseSectorLayout.JetAccessGuideNames do
	assert(not expectedJetAccessGuideNames[name], "duplicate jet access guide contract name: " .. name)
	expectedJetAccessGuideNames[name] = true
end
for _, part in jetAccessGuideParts do
	assert(expectedJetAccessGuideNames[part.Name], "unexpected jet access guide: " .. part.Name)
	expectedJetAccessGuideNames[part.Name] = nil
end
assert(next(expectedJetAccessGuideNames) == nil, "expected jet access guide is missing")

local expectedAirfieldDetailNames = {}
local airfieldFactionAccentCount = 0
local airfieldWedgeCount = 0
for _, name in BaseSectorLayout.AirfieldDetailNames do
	assert(not expectedAirfieldDetailNames[name], "duplicate airfield detail contract name: " .. name)
	expectedAirfieldDetailNames[name] = true
end
for _, part in airfieldDetailParts do
	assert(expectedAirfieldDetailNames[part.Name], "unexpected airfield detail: " .. part.Name)
	expectedAirfieldDetailNames[part.Name] = nil
	if part.Color == "Team" and part.Material == "Neon" then
		airfieldFactionAccentCount += 1
		assert(part.CastShadow == false, part.Name .. " vivid airfield accent casts a shadow")
	end
	if part.Shape == "Wedge" then
		airfieldWedgeCount += 1
	end
end
assert(next(expectedAirfieldDetailNames) == nil, "expected airfield detail is missing")

local expectedTankHangarDetailNames = {}
for _, name in BaseSectorLayout.TankHangarDetailNames do
	assert(not expectedTankHangarDetailNames[name], "duplicate tank hangar detail contract name: " .. name)
	expectedTankHangarDetailNames[name] = true
end
for _, part in tankHangarDetailParts do
	assert(expectedTankHangarDetailNames[part.Name], "unexpected tank hangar detail: " .. part.Name)
	expectedTankHangarDetailNames[part.Name] = nil
end
assert(next(expectedTankHangarDetailNames) == nil, "expected tank hangar detail is missing")
assert(partsByName.TankHangarRoofSlopeWest.Shape == "Wedge", "west tank-hangar roof lost its slope")
assert(partsByName.TankHangarRoofSlopeEast.Shape == "Wedge", "east tank-hangar roof lost its slope")
for _, name in { "TankHangarRoofSlopeWest", "TankHangarRoofSlopeEast" } do
	local part = partsByName[name]
	local halfX, halfZ = rotatedHalfExtents(part)
	assert(
		part.Position[1] - halfX >= -78.5
			and part.Position[1] + halfX <= -29.5
			and part.Position[3] - halfZ >= 31
			and part.Position[3] + halfZ <= 73,
		name .. " leaves the reviewed tank-hangar roof envelope"
	)
end
assert(
	partsByName.TankHangarRoofSpineGlow.Color == "Team"
		and partsByName.TankHangarRoofSpineGlow.Material == "Neon",
	"tank-hangar roofline lost faction identity"
)
assert(airfieldFactionAccentCount >= 12, "airfield detail lacks vivid faction accents")
assert(airfieldWedgeCount >= 2, "airfield architecture lost its structural canopy braces")

for _, name in {
	"JetAccessLane01South",
	"JetAccessLane01North",
	"JetAccessLane02South",
	"JetAccessLane02North",
	"JetAccessLane03South",
	"JetAccessLane03North",
	"JetAccessLane04South",
	"JetAccessLane04North",
	"JetPadThresholdFrontLeft",
	"JetPadThresholdFrontRight",
	"JetPadThresholdRearLeft",
	"JetPadThresholdRearRight",
	"JetBoardingLaneSouth",
	"JetBoardingLaneNorth",
} do
	local part = assert(partsByName[name], "missing standardized airfield ground marking: " .. name)
	assert(part.Shape == "Block", name .. " regressed to a glyph-like wedge")
	assert(math.abs(part.Rotation[2]) < 0.001, name .. " regressed to a glyph-like diagonal")
	assert(part.Size[3] <= 0.5, name .. " is too broad to read as a clean lane marking")
end

local groundServiceNames = {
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
local groundServiceNeonCount = 0
local groundServiceDiamondPlateCount = 0
for _, name in groundServiceNames do
	local part = assert(partsByName[name], "missing airfield ground-service detail: " .. name)
	assert(
		part.Role == "AirfieldDetail" and not part.CanCollide and not part.CanQuery,
		name .. " may block Jet boarding or player movement"
	)
	assert(
		part.Position[1] - part.Size[1] * 0.5 >= 81.8,
		name .. " enters the left-side Jet boarding corridor"
	)
	if part.Color == "Team" and part.Material == "Neon" then
		groundServiceNeonCount += 1
	end
	if part.Material == "DiamondPlate" then
		groundServiceDiamondPlateCount += 1
	end
end
assert(groundServiceNeonCount == 4, "airfield ground-service strip lacks vivid faction guidance")
assert(groundServiceDiamondPlateCount == 3, "airfield ground-service strip lacks mechanical material detail")
for _, name in {
	"TowTractorWheelFrontSouth",
	"TowTractorWheelFrontNorth",
	"TowTractorWheelRearSouth",
	"TowTractorWheelRearNorth",
	"FuelCartTank",
	"FuelCartHoseReel",
} do
	assert(partsByName[name].Shape == "Cylinder", name .. " lost its mechanical cylindrical profile")
end

local expectedRearSafetyNames = {}
for _, name in BaseSectorLayout.RearSafetyNames do
	assert(not expectedRearSafetyNames[name], "duplicate rear-safety contract name: " .. name)
	expectedRearSafetyNames[name] = true
end
local rearSafetyNeonCount = 0
for _, part in rearSafetyParts do
	assert(expectedRearSafetyNames[part.Name], "unexpected rear-safety part: " .. part.Name)
	expectedRearSafetyNames[part.Name] = nil
	if part.Material == "Neon" and part.Color == "Team" then
		rearSafetyNeonCount += 1
	end
end
assert(next(expectedRearSafetyNames) == nil, "expected rear-safety part is missing")
assert(rearSafetyNeonCount == 3, "rear-safety boundary lacks vivid return guidance")
local rearBarrier = partsByName.SpawnRearSafetyBarrier
assert(
	rearBarrier.CanCollide
		and rearBarrier.Position[3] - rearBarrier.Size[3] * 0.5 >= 151
		and rearBarrier.Position[1] + rearBarrier.Size[1] * 0.5 < 38,
	"rear-safety barrier does not protect the reinforcement edge or enters the runway"
)

local gantryNames = {
	"TankServiceGantryLeftPost",
	"TankServiceGantryRightPost",
	"TankServiceGantryBeam",
}
for _, name in gantryNames do
	assert(partsByName[name] ~= nil, "missing tank service gantry part: " .. name)
end

local tankForwardLane = nil
for _, zone in BaseSectorLayout.ClearanceZones do
	if zone.Name == "TankForwardLane" then
		tankForwardLane = zone
		break
	end
end
assert(tankForwardLane ~= nil, "tank forward clearance zone missing")
for _, part in gantryParts do
	assert(not overlapsZone(part, tankForwardLane), part.Name .. " enters the tank forward clearance lane")
end

local baseTop = BaseSectorLayout.BasePad.Position[2] + BaseSectorLayout.BasePad.Size[2] * 0.5
for _, name in { "TankServiceGantryLeftPost", "TankServiceGantryRightPost" } do
	local post = partsByName[name]
	assert(math.abs(post.Position[2] - post.Size[2] * 0.5 - baseTop) <= 0.001, name .. " is not grounded")
end
local gantryBeam = partsByName.TankServiceGantryBeam
assert(gantryBeam.Position[2] - gantryBeam.Size[2] * 0.5 >= 18, "tank service gantry beam is too low")

local maxVariantCount = 0
for variantName, variantParts in BaseSectorLayout.Variants do
	assert(#variantParts == BaseSectorLayout.VariantPartCount, variantName .. " variant part count mismatch")
	maxVariantCount = math.max(maxVariantCount, #variantParts)
	local variantNames = {}
	local variantAccentCount = 0
	for _, part in variantParts do
		assert(not names[part.Name] and not variantNames[part.Name], variantName .. " has a duplicate part name")
		variantNames[part.Name] = true
		assert(part.CanCollide == false and part.CanQuery == false, variantName .. " changes gameplay collision")
		assert(colorNames[part.Color], variantName .. " uses an unknown color key")
		assert(materialNames[part.Material], variantName .. " uses an unknown material key")
		assert(validShapes[part.Shape], variantName .. " uses an unknown shape")
		if part.Color == "Team" then
			variantAccentCount += 1
		end
	end
	assert(variantAccentCount >= 5, variantName .. " lacks faction-readable skyline accents")
end
assert(sharedCount + maxVariantCount == BaseSectorLayout.PartBudget.Maximum, "base sector must fill its reviewed part budget")
assert(colorNames[BaseSectorLayout.BasePad.Color], "base pad uses an unknown color key")
assert(materialNames[BaseSectorLayout.BasePad.Material], "base pad uses an unknown material key")

local shellNames = {}
for _, shell in BaseSectorLayout.BuildingShells do
	assert(not shellNames[shell.Name], "duplicate building shell envelope: " .. shell.Name)
	shellNames[shell.Name] = true
	assert(shell.Minimum[1] < shell.Maximum[1] and shell.Minimum[2] < shell.Maximum[2], shell.Name .. " has invalid bounds")
end
assert(#BaseSectorLayout.BuildingShells == 5, "base campus must retain exactly five reviewed building shells")
for index, first in BaseSectorLayout.BuildingShells do
	for otherIndex = index + 1, #BaseSectorLayout.BuildingShells do
		local second = BaseSectorLayout.BuildingShells[otherIndex]
		local overlapsX = first.Minimum[1] < second.Maximum[1] and second.Minimum[1] < first.Maximum[1]
		local overlapsZ = first.Minimum[2] < second.Maximum[2] and second.Minimum[2] < first.Maximum[2]
		assert(not (overlapsX and overlapsZ), first.Name .. " overlaps building shell " .. second.Name)
	end
end

for _, name in {
	"CommandFoundation",
	"CommandRoof",
	"CommandWestWall",
	"CommandNorthWall",
	"CommandSouthWall",
	"CommandEastSouthWall",
	"CommandEastNorthWall",
	"CommandDoorLintel",
	"SupplyFoundation",
	"SupplyRoof",
	"SupplyBackWall",
	"SupplyLeftWallSouth",
	"SupplyLeftWallNorth",
	"SupplyRightWallSouth",
	"SupplyRightWallNorth",
	"SupplyLeftTransitLintel",
	"SupplyRightTransitLintel",
	"SupplyFrontLeft",
	"SupplyFrontRight",
	"SupplyDoorLintel",
	"AircrewFoundation",
	"AircrewRoof",
	"AircrewRightWall",
	"AircrewFrontWall",
	"AircrewBackWall",
	"AircrewLeftSouthWall",
	"AircrewLeftNorthWall",
	"LogisticsFoundation",
	"LogisticsRoof",
	"LogisticsWestWall",
	"LogisticsEastWall",
	"LogisticsRearWall",
	"LogisticsFrontLeftWall",
	"LogisticsFrontRightWall",
	"LogisticsDoorLintel",
	"TankBayLeftWall",
	"TankBayRightWall",
	"TankBayRearWall",
	"TankBayRoof",
	"TankBayFrontHeader",
} do
	local part = assert(partsByName[name], "building shell is incomplete: " .. name)
	assert(
		part.Role == "CommandBunker"
			or part.Role == "SupplyBuilding"
			or part.Role == "AircrewShed"
			or part.Role == "LogisticsDepot"
			or part.Role == "TankBay",
		"building shell part lost its structural role: " .. name
	)
end

for _, name in {
	"CommandFoundation",
	"CommandRoof",
	"CommandWestWall",
	"CommandNorthWall",
	"CommandSouthWall",
	"CommandEastSouthWall",
	"CommandEastNorthWall",
	"CommandDoorLintel",
	"SupplyFoundation",
	"SupplyRoof",
	"SupplyBackWall",
	"SupplyLeftWallSouth",
	"SupplyLeftWallNorth",
	"SupplyRightWallSouth",
	"SupplyRightWallNorth",
	"SupplyFrontLeft",
	"SupplyFrontRight",
	"SupplyDoorLintel",
	"AircrewFoundation",
	"AircrewRoof",
	"AircrewRightWall",
	"AircrewFrontWall",
	"AircrewBackWall",
	"AircrewLeftSouthWall",
	"AircrewLeftNorthWall",
	"LogisticsFoundation",
	"LogisticsRoof",
	"LogisticsWestWall",
	"LogisticsEastWall",
	"LogisticsRearWall",
	"LogisticsFrontLeftWall",
	"LogisticsFrontRightWall",
	"LogisticsDoorLintel",
	"TankBayLeftWall",
	"TankBayRightWall",
	"TankBayRearWall",
	"TankBayRoof",
	"TankBayFrontHeader",
} do
	assert(partsByName[name].CanCollide, "structural shell part must remain collidable: " .. name)
end

local aircrewSouthReturn = partsByName.AircrewLeftSouthWall
local aircrewNorthReturn = partsByName.AircrewLeftNorthWall
local aircrewOpeningSouth = aircrewSouthReturn.Position[3] + aircrewSouthReturn.Size[3] * 0.5
local aircrewOpeningNorth = aircrewNorthReturn.Position[3] - aircrewNorthReturn.Size[3] * 0.5
assert(math.abs(aircrewOpeningSouth - 70) < 0.001, "aircrew hangar south wall return no longer closes its corner")
assert(math.abs(aircrewOpeningNorth - 82) < 0.001, "aircrew hangar north wall return no longer closes its corner")
assert(aircrewOpeningNorth - aircrewOpeningSouth == 12, "aircrew hangar door width changed")

local logisticsLeftWall = partsByName.LogisticsFrontLeftWall
local logisticsRightWall = partsByName.LogisticsFrontRightWall
local logisticsOpeningLeft = logisticsLeftWall.Position[1] + logisticsLeftWall.Size[1] * 0.5
local logisticsOpeningRight = logisticsRightWall.Position[1] - logisticsRightWall.Size[1] * 0.5
local logisticsLintel = partsByName.LogisticsDoorLintel
local logisticsFoundationTop = partsByName.LogisticsFoundation.Position[2]
	+ partsByName.LogisticsFoundation.Size[2] * 0.5
local logisticsLintelBottom = logisticsLintel.Position[2] - logisticsLintel.Size[2] * 0.5
assert(
	math.abs(logisticsOpeningRight - logisticsOpeningLeft - BaseSectorLayout.LogisticsDoorWidth) < 0.001,
	"logistics loading door width changed"
)
assert(
	math.abs(logisticsLintelBottom - logisticsFoundationTop - BaseSectorLayout.LogisticsDoorClearHeight) < 0.001,
	"logistics loading door height changed"
)
assert((roleCounts.LogisticsDepot or 0) == 8, "logistics depot shell count changed")

local tankLeftWall = partsByName.TankBayLeftWall
local tankRightWall = partsByName.TankBayRightWall
local tankDoorLeft = tankLeftWall.Position[1] + tankLeftWall.Size[1] * 0.5
local tankDoorRight = tankRightWall.Position[1] - tankRightWall.Size[1] * 0.5
local tankHeaderBottom = partsByName.TankBayFrontHeader.Position[2]
	- partsByName.TankBayFrontHeader.Size[2] * 0.5
local basePadTop = BaseSectorLayout.BasePad.Position[2] + BaseSectorLayout.BasePad.Size[2] * 0.5
assert(tankLeftWall.Size[3] == 40 and tankRightWall.Size[3] == 40, "tank bay walls returned to overlapping length")
assert(tankLeftWall.Position[3] == 52 and tankRightWall.Position[3] == 52, "tank bay walls moved into command shell")
assert(
	math.abs(tankDoorRight - tankDoorLeft - BaseSectorLayout.TankHangarDoorWidth) < 0.001,
	"tank maintenance door width changed"
)
assert(
	math.abs(tankHeaderBottom - basePadTop - BaseSectorLayout.TankHangarDoorClearHeight) < 0.001,
	"tank maintenance door height changed"
)
assert(
	partsByName.TankBayRoof.Position[2] - partsByName.TankBayRoof.Size[2] * 0.5
		>= BaseSectorLayout.TankHangarMinimumOverheadY,
	"tank maintenance roof is below safe overhead clearance"
)
local tankRoofBottom = partsByName.TankBayRoof.Position[2] - partsByName.TankBayRoof.Size[2] * 0.5
for _, name in { "TankBayLeftWall", "TankBayRightWall", "TankBayRearWall" } do
	local wall = partsByName[name]
	local wallTop = wall.Position[2] + wall.Size[2] * 0.5
	assert(math.abs(wallTop - tankRoofBottom) < 0.001, name .. " leaves an open gap below the tank-hangar roof")
end

local capture = BaseSectorLayout.Anchors.Capture
local ownedSpawn = BaseSectorLayout.Anchors.OwnedSpawn
local tankSpawn = BaseSectorLayout.Anchors.TankSpawn
local jetSpawn = BaseSectorLayout.Anchors.JetSpawn
local spawnDistance = math.sqrt((ownedSpawn[1] - capture[1]) ^ 2 + (ownedSpawn[3] - capture[3]) ^ 2)
local spawnNearestEdge = spawnDistance - 12
assert(spawnNearestEdge > 48, "owned spawn board overlaps the capture radius")
assert(tankSpawn[1] < -36 and tankSpawn[3] > 0, "tank spawn is outside its protected bay")
assert(math.abs(jetSpawn[1] - BaseSectorLayout.Runway.Position[1]) < 0.001, "jet spawn is not centered on runway")
assert(BaseSectorLayout.Runway.Size[1] >= 48 and BaseSectorLayout.Runway.Size[3] >= 260, "runway is below vehicle clearance target")
assert(BaseSectorLayout.JetAccessRoutePolicyVersion == 1, "jet access route policy version mismatch")
assert(
	BaseSectorLayout.JetAccessCharacterRadius == 2
		and BaseSectorLayout.JetAccessCharacterHalfHeight >= 2.4
		and BaseSectorLayout.JetAccessSampleSpacing <= 1,
	"jet access character clearance contract changed"
)
assert(
	BaseSectorLayout.JetAccessDoorWidth >= BaseSectorLayout.JetAccessCharacterRadius * 2 + 3
		and BaseSectorLayout.JetAccessDoorClearHeight >= BaseSectorLayout.JetAccessCharacterHalfHeight * 2 + 3,
	"jet access portal is too small for a full avatar"
)
local accessReady, accessCode = BaseSectorLayout.ValidateJetAccessRoute(BaseSectorLayout.JetAccessRoute)
assert(accessReady and accessCode == "OK", "owned-spawn jet access route is blocked: " .. accessCode)
local accessStart = BaseSectorLayout.JetAccessRoute[1]
assert(
	math.abs(accessStart[1] - ownedSpawn[1]) < 0.001
		and math.abs(accessStart[3] - ownedSpawn[3]) < 0.001,
	"jet access route does not start at the owned spawn"
)
assert(
	BaseSectorLayout.OwnedSpawnYawDegrees == -90 and BaseSectorLayout.JetAccessRoute[2][1] > ownedSpawn[1],
	"owned spawn must face the first jet-access guide instead of the blast wall"
)
assert(BaseSectorLayout.OwnedSpawnFacingPolicyVersion == 1, "owned spawn facing policy mismatch")

print(string.format(
	"BASE_SECTOR_LAYOUT_OK version=%d parts=%d collidable=%d lights=%d accents=%d/neon%d gates=%d gantry=%d interiors=%d architecture=%d wedges=%d jet_access=%d/%d spawn_edge=%.1f",
	BaseSectorLayout.Version,
	sharedCount + maxVariantCount,
	collidableCount,
	lightCount,
	accentCount,
	neonAccentCount,
	#gatePylonParts,
	#gantryParts,
	#interiorParts,
	#architectureParts,
	architectureWedgeCount,
	#jetAccessGuideParts,
	#BaseSectorLayout.JetAccessRoute,
	spawnNearestEdge
))
