local BattlefieldLayout = require("../src/shared/BattlefieldLayout")
local BaseSectorLayout = require("../src/shared/BaseSectorLayout")
local CentralObjectiveSpec = require("../src/shared/CentralObjectiveSpec")
local WorldGeometrySpec = require("../src/shared/WorldGeometrySpec")

local validColors = {
	Concrete = true,
	ConcreteDark = true,
	Metal = true,
	MetalDark = true,
	Sandbag = true,
	Crate = true,
	Earth = true,
	EarthDark = true,
	BurntMetal = true,
	Asphalt = true,
	Marking = true,
	Team = true,
	WarmLight = true,
	WarningRed = true,
}

local validMaterials = {
	Concrete = true,
	Metal = true,
	Fabric = true,
	Wood = true,
	Ground = true,
	Neon = true,
	SmoothPlastic = true,
	Asphalt = true,
}

local validShapes = {
	Block = true,
	Cylinder = true,
	Wedge = true,
	CornerWedge = true,
}

local function finite(value)
	return value == value and math.abs(value) < math.huge
end

local function rotateX(x, y, z, angle)
	local cosine = math.cos(angle)
	local sine = math.sin(angle)
	return x, y * cosine - z * sine, y * sine + z * cosine
end

local function rotateY(x, y, z, angle)
	local cosine = math.cos(angle)
	local sine = math.sin(angle)
	return x * cosine + z * sine, y, -x * sine + z * cosine
end

local function rotateZ(x, y, z, angle)
	local cosine = math.cos(angle)
	local sine = math.sin(angle)
	return x * cosine - y * sine, x * sine + y * cosine, z
end

local function rotatedBounds(part)
	local minimum = { math.huge, math.huge, math.huge }
	local maximum = { -math.huge, -math.huge, -math.huge }
	for xSign = -1, 1, 2 do
		for ySign = -1, 1, 2 do
			for zSign = -1, 1, 2 do
				local x = part.Size[1] * 0.5 * xSign
				local y = part.Size[2] * 0.5 * ySign
				local z = part.Size[3] * 0.5 * zSign
				x, y, z = rotateZ(x, y, z, math.rad(part.Rotation[3]))
				x, y, z = rotateY(x, y, z, math.rad(part.Rotation[2]))
				x, y, z = rotateX(x, y, z, math.rad(part.Rotation[1]))
				x += part.Position[1]
				y += part.Position[2]
				z += part.Position[3]
				minimum[1] = math.min(minimum[1], x)
				minimum[2] = math.min(minimum[2], y)
				minimum[3] = math.min(minimum[3], z)
				maximum[1] = math.max(maximum[1], x)
				maximum[2] = math.max(maximum[2], y)
				maximum[3] = math.max(maximum[3], z)
			end
		end
	end
	return minimum, maximum
end

local names = {}
local roleCounts = {}
local leftParts = {}
local rightParts = {}
local sectorPartsByName = {}
local battleDamageWedgeCount = 0
local relayArchitectureWedgeCount = 0
local roadsideSceneryWedgeCount = 0
local perimeterSceneryWedgeCount = 0
local perimeterSignalCount = 0
local groundBlendWedgeCount = 0

local function inspect(parts, prefix)
	for _, part in parts do
		local fullName = prefix .. part.Name
		assert(not names[fullName], "duplicate battlefield part name: " .. fullName)
		names[fullName] = true
		assert(validColors[part.Color], "unknown battlefield color: " .. part.Color)
		assert(validMaterials[part.Material], "unknown battlefield material: " .. part.Material)
		assert(validShapes[part.Shape], "unknown battlefield shape: " .. part.Shape)
		assert(#part.Size == 3 and #part.Position == 3 and #part.Rotation == 3, "invalid battlefield transform: " .. fullName)
		for _, value in part.Size do
			assert(finite(value) and value > 0, "invalid battlefield size: " .. fullName)
		end
		for _, value in part.Position do
			assert(finite(value), "invalid battlefield position: " .. fullName)
		end
		for _, value in part.Rotation do
			assert(finite(value), "invalid battlefield rotation: " .. fullName)
		end
		if part.Light then
			assert(part.Light.Brightness > 0 and part.Light.Range > 0, "invalid battlefield light: " .. fullName)
			assert(validColors[part.Light.Color], "unknown battlefield light color: " .. fullName)
		end
		if part.Role == "RelayDetail" then
			assert(
				not part.CanCollide and not part.CanQuery and not part.CastShadow and part.Light == nil,
				"relay detail affects gameplay: " .. fullName
			)
		elseif part.Role == "WreckDetail" then
			assert(
				not part.CanCollide and not part.CanQuery and not part.CastShadow,
				"wreck detail affects gameplay: " .. fullName
			)
			assert(part.Material == "Metal", "wreck detail must use metal material: " .. fullName)
		elseif part.Role == "ForwardDetail" then
			assert(
				not part.CanCollide and not part.CanQuery and not part.CastShadow and part.Light == nil,
				"forward-position detail affects gameplay: " .. fullName
			)
		elseif part.Role == "ApproachAccent" then
			assert(
				part.Color == "Team"
					and part.Material == BattlefieldLayout.ApproachGuidanceMaterial
					and not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil
					and part.Transparency > 0
					and part.Transparency < 1,
				"approach accent is not cosmetic-only team geometry: " .. fullName
			)
		elseif part.Role == "RoadWearDetail" then
			assert(
				part.Color == "EarthDark"
					and part.Material == "Ground"
					and not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil
					and part.Transparency > 0
					and part.Transparency < 1,
				"road-wear detail is not cosmetic-only ground geometry: " .. fullName
			)
		elseif part.Role == "BattleDamageDetail" then
			assert(
				not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil,
				"battle-damage detail affects gameplay: " .. fullName
			)
			if part.Shape == "Wedge" or part.Shape == "CornerWedge" then
				battleDamageWedgeCount += 1
			end
		elseif part.Role == "RelayArchitectureDetail" then
			assert(
				not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil,
				"relay architecture detail affects gameplay: " .. fullName
			)
			if part.Shape == "Wedge" or part.Shape == "CornerWedge" then
				relayArchitectureWedgeCount += 1
			end
		elseif part.Role == "RelayHeroDetail" then
			assert(
				not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil,
				"relay hero detail affects gameplay: " .. fullName
			)
		elseif part.Role == "RoadsideSceneryDetail" then
			assert(
				not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil,
				"roadside scenery affects gameplay: " .. fullName
			)
			if part.Shape == "Wedge" or part.Shape == "CornerWedge" then
				roadsideSceneryWedgeCount += 1
			end
		elseif part.Role == "FrontlineSceneryDetail" then
			assert(
				not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil,
				"frontline scenery affects gameplay: " .. fullName
			)
		elseif part.Role == "SurfaceFinishDetail" then
			assert(
				not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and (part.Name == "ForwardBeacon") == (part.Light ~= nil),
				"surface finish affects gameplay or light budget: " .. fullName
			)
		elseif part.Role == "GroundBlendDetail" then
			assert(
				part.Material == "Ground"
					and not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil
					and part.Transparency >= 0.15
					and part.Transparency <= 0.4
					and part.Position[2] >= 0.66
					and part.Position[2] <= 0.7,
				"ground blend is not bounded cosmetic terrain: " .. fullName
			)
			if part.Shape == "Wedge" or part.Shape == "CornerWedge" then
				groundBlendWedgeCount += 1
			end
		elseif part.Role == "PerimeterSceneryDetail" then
			assert(
				not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow
					and part.Light == nil
					and math.abs(part.Position[1]) >= 117,
				"perimeter scenery affects gameplay or encroaches on lanes: " .. fullName
			)
			if part.Shape == "Wedge" or part.Shape == "CornerWedge" then
				perimeterSceneryWedgeCount += 1
			end
			if string.find(part.Name, "SignalFlag", 1, true) then
				assert(
					part.Color == "Team"
						and part.Material == "Neon"
						and part.Transparency > 0
						and part.Transparency < 1,
					"perimeter signal is not vivid team geometry: " .. fullName
				)
				perimeterSignalCount += 1
			end
		end
		roleCounts[part.Role] = (roleCounts[part.Role] or 0) + 1
		if prefix == "Sector/" then
			sectorPartsByName[part.Name] = part
			if string.sub(part.Name, 1, 4) == "Left" then
				leftParts[string.sub(part.Name, 5)] = part
			elseif string.sub(part.Name, 1, 5) == "Right" then
				rightParts[string.sub(part.Name, 6)] = part
			end
		end
	end
end

inspect(BattlefieldLayout.CoreParts, "Core/")
inspect(BattlefieldLayout.SectorParts, "Sector/")

assert(BattlefieldLayout.Version == 17, "battlefield layout version mismatch")
assert(BattlefieldLayout.ApproachGuidanceStyleVersion == 2, "approach guidance style version mismatch")
assert(BattlefieldLayout.ApproachGuidanceMode == "OVERHEAD_GATE", "approach guidance is still a ground symbol")
assert(BattlefieldLayout.ApproachGuidanceMaterial == "Metal", "approach guidance material mismatch")
local totalParts = #BattlefieldLayout.CoreParts + #BattlefieldLayout.SectorParts * BattlefieldLayout.SectorCopies
local runtimeCollidable = 0
local runtimeQueryable = 0
local runtimeShadowCasters = 0
for _, part in BattlefieldLayout.CoreParts do
	if part.CanCollide then
		runtimeCollidable += 1
	end
	if part.CanQuery then
		runtimeQueryable += 1
	end
	if part.CastShadow then
		runtimeShadowCasters += 1
	end
end
for _, part in BattlefieldLayout.SectorParts do
	if part.CanCollide then
		runtimeCollidable += BattlefieldLayout.SectorCopies
	end
	if part.CanQuery then
		runtimeQueryable += BattlefieldLayout.SectorCopies
	end
	if part.CastShadow then
		runtimeShadowCasters += BattlefieldLayout.SectorCopies
	end
end
local runtimeLights = 0
for _, part in BattlefieldLayout.CoreParts do
	if part.Light then
		runtimeLights += 1
	end
end
for _, part in BattlefieldLayout.SectorParts do
	if part.Light then
		runtimeLights += BattlefieldLayout.SectorCopies
	end
end

assert(totalParts == BattlefieldLayout.PartBudget.Maximum, "battlefield detail kit no longer fills its audited part budget")
assert(runtimeCollidable <= BattlefieldLayout.PartBudget.MaximumCollidable, "battlefield collidable budget failed")
assert(runtimeQueryable <= BattlefieldLayout.PartBudget.MaximumQueryable, "battlefield query budget failed")
assert(runtimeShadowCasters <= BattlefieldLayout.PartBudget.MaximumShadowCasters, "battlefield shadow budget failed")
assert(runtimeLights <= BattlefieldLayout.PartBudget.MaximumLights, "battlefield light budget failed")
assert(runtimeCollidable == BattlefieldLayout.PartBudget.ExpectedCollidable, "battlefield collidable audit drifted")
assert(runtimeQueryable == BattlefieldLayout.PartBudget.ExpectedQueryable, "battlefield query audit drifted")
assert(runtimeShadowCasters == BattlefieldLayout.PartBudget.ExpectedShadowCasters, "battlefield shadow audit drifted")
assert(runtimeLights == BattlefieldLayout.PartBudget.ExpectedLights, "battlefield light audit drifted")
assert(#BattlefieldLayout.SectorParts >= 40, "battlefield approach sectors are under-detailed")
assert(BattlefieldLayout.SectorCopies == 3, "battlefield must have one identical approach sector per faction")
assert(
	#BattlefieldLayout.RelayDetailNames == BattlefieldLayout.PartBudget.RelayDetailPartsPerCopy
		and (roleCounts.RelayDetail or 0)
			== BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RelayDetailPartsPerCopy,
	"relay detail count mismatch"
)
assert(
	(roleCounts.WreckDetail or 0) == 2 * BattlefieldLayout.PartBudget.WreckDetailPartsPerWreck,
	"wreck detail count mismatch"
)
assert(
	#BattlefieldLayout.ForwardDetailNames == BattlefieldLayout.PartBudget.ForwardDetailPartsPerSide
		and (roleCounts.ForwardDetail or 0) == 2 * BattlefieldLayout.PartBudget.ForwardDetailPartsPerSide,
	"forward-position detail count mismatch"
)
assert(
	#BattlefieldLayout.ApproachAccentNames == BattlefieldLayout.PartBudget.ApproachAccentPartsPerCopy
		and (roleCounts.ApproachAccent or 0) == BattlefieldLayout.PartBudget.ApproachAccentPartsPerCopy,
	"approach accent count mismatch"
)
assert(
	#BattlefieldLayout.RoadWearDetailNames == BattlefieldLayout.PartBudget.RoadWearDetailPartsPerCopy
		and (roleCounts.RoadWearDetail or 0) == BattlefieldLayout.PartBudget.RoadWearDetailPartsPerCopy,
	"road-wear detail count mismatch"
)
assert(
	#BattlefieldLayout.BattleDamageDetailNames == BattlefieldLayout.PartBudget.BattleDamagePartsPerSide
		and (roleCounts.BattleDamageDetail or 0) == 2 * BattlefieldLayout.PartBudget.BattleDamagePartsPerSide,
	"battle-damage detail count mismatch"
)
assert(
	battleDamageWedgeCount == BattlefieldLayout.PartBudget.BattleDamageWedgePartsPerSector,
	"battle-damage wedge count mismatch"
)
assert(
	#BattlefieldLayout.RelayArchitectureDetailNames
			== BattlefieldLayout.PartBudget.RelayArchitecturePartsPerCopy
		and (roleCounts.RelayArchitectureDetail or 0)
			== BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RelayArchitecturePartsPerCopy,
	"relay architecture detail count mismatch"
)
assert(
	relayArchitectureWedgeCount
		== BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RelayArchitectureWedgePartsPerCopy,
	"relay architecture wedge count mismatch"
)
assert(
	#BattlefieldLayout.RelayHeroDetailNames == BattlefieldLayout.PartBudget.RelayHeroPartsPerCopy
		and (roleCounts.RelayHeroDetail or 0)
			== BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.RelayHeroPartsPerCopy,
	"relay hero detail count mismatch"
)
assert(
	#BattlefieldLayout.ObjectiveHeroDetailNames == BattlefieldLayout.PartBudget.ObjectiveHeroPartsPerCopy
		and (roleCounts.ObjectiveHeroDetail or 0)
			== BattlefieldLayout.SectorCopies * BattlefieldLayout.PartBudget.ObjectiveHeroPartsPerCopy,
	"objective hero detail count mismatch"
)
assert(
	#BattlefieldLayout.RoadsideSceneryDetailNames
			== BattlefieldLayout.PartBudget.RoadsideSceneryPartsPerSide
		and (roleCounts.RoadsideSceneryDetail or 0)
			== 2 * BattlefieldLayout.PartBudget.RoadsideSceneryPartsPerSide,
	"roadside scenery detail count mismatch"
)
assert(
	roadsideSceneryWedgeCount == BattlefieldLayout.PartBudget.RoadsideSceneryWedgePartsPerSector,
	"roadside scenery wedge count mismatch"
)
assert(
	#BattlefieldLayout.FrontlineSceneryDetailNames
			== BattlefieldLayout.PartBudget.FrontlineSceneryPartsPerSide
		and (roleCounts.FrontlineSceneryDetail or 0)
			== 2 * BattlefieldLayout.PartBudget.FrontlineSceneryPartsPerSide,
	"frontline scenery detail count mismatch"
)
assert(
	#BattlefieldLayout.SurfaceFinishDetailNames == BattlefieldLayout.PartBudget.SurfaceFinishPartsPerCopy
		and (roleCounts.SurfaceFinishDetail or 0) == BattlefieldLayout.PartBudget.SurfaceFinishPartsPerCopy,
	"surface-finish detail count mismatch"
)
assert(
	#BattlefieldLayout.GroundBlendDetailNames == BattlefieldLayout.PartBudget.GroundBlendPartsPerCopy
		and (roleCounts.GroundBlendDetail or 0) == BattlefieldLayout.PartBudget.GroundBlendPartsPerCopy,
	"ground-blend detail count mismatch"
)
assert(
	groundBlendWedgeCount == BattlefieldLayout.PartBudget.GroundBlendPartsPerCopy,
	"ground-blend silhouette count mismatch"
)
assert(
	#BattlefieldLayout.PerimeterSceneryDetailNames == BattlefieldLayout.PartBudget.PerimeterSceneryPartsPerCopy
		and (roleCounts.PerimeterSceneryDetail or 0)
			== BattlefieldLayout.PartBudget.PerimeterSceneryPartsPerCopy,
	"perimeter-scenery detail count mismatch"
)
assert(perimeterSceneryWedgeCount == 6, "perimeter-scenery angled silhouette count mismatch")
assert(perimeterSignalCount == 2, "perimeter-scenery signal count mismatch")
for relayIndex = 1, BattlefieldLayout.SectorCopies do
	for _, suffix in BattlefieldLayout.RelayDetailNames do
		assert(names["Core/Relay" .. tostring(relayIndex) .. suffix], "relay detail missing: " .. tostring(relayIndex) .. suffix)
	end
		for _, suffix in BattlefieldLayout.RelayArchitectureDetailNames do
		assert(
			names["Core/Relay" .. tostring(relayIndex) .. suffix],
			"relay architecture detail missing: " .. tostring(relayIndex) .. suffix
			)
		end
		for _, suffix in BattlefieldLayout.RelayHeroDetailNames do
			local part = BattlefieldLayout.CoreParts[1]
			local fullName = "Core/Relay" .. tostring(relayIndex) .. suffix
			assert(names[fullName], "relay hero detail missing: " .. tostring(relayIndex) .. suffix)
			for _, candidate in BattlefieldLayout.CoreParts do
				if candidate.Name == "Relay" .. tostring(relayIndex) .. suffix then
					part = candidate
					break
				end
			end
			if suffix ~= "DishMechanicalSpine" then
				assert(
					part.Color == "WarmLight" and part.Material == "Neon",
					"relay hero accent is not vivid: " .. fullName
				)
			end
		end
		for _, suffix in BattlefieldLayout.ObjectiveHeroDetailNames do
			local part = BattlefieldLayout.CoreParts[1]
			local fullName = "Core/Relay" .. tostring(relayIndex) .. suffix
			assert(names[fullName], "objective hero detail missing: " .. tostring(relayIndex) .. suffix)
			for _, candidate in BattlefieldLayout.CoreParts do
				if candidate.Name == "Relay" .. tostring(relayIndex) .. suffix then
					part = candidate
					break
				end
			end
			assert(
				part.Role == "ObjectiveHeroDetail"
					and not part.CanCollide
					and not part.CanQuery
					and not part.CastShadow,
				"objective hero detail affects gameplay: " .. fullName
			)
		end
	end
for _, accentName in BattlefieldLayout.ApproachAccentNames do
	assert(names["Sector/" .. accentName], "approach accent missing: " .. accentName)
end
for _, roadWearName in BattlefieldLayout.RoadWearDetailNames do
	assert(names["Sector/" .. roadWearName], "road-wear detail missing: " .. roadWearName)
end
for _, suffix in BattlefieldLayout.BattleDamageDetailNames do
	assert(names["Sector/Left" .. suffix], "left battle-damage detail missing: " .. suffix)
	assert(names["Sector/Right" .. suffix], "right battle-damage detail missing: " .. suffix)
end
for _, suffix in BattlefieldLayout.RoadsideSceneryDetailNames do
	assert(names["Sector/Left" .. suffix], "left roadside scenery missing: " .. suffix)
	assert(names["Sector/Right" .. suffix], "right roadside scenery missing: " .. suffix)
end
for _, suffix in BattlefieldLayout.FrontlineSceneryDetailNames do
	assert(names["Sector/Left" .. suffix], "left frontline scenery missing: " .. suffix)
	assert(names["Sector/Right" .. suffix], "right frontline scenery missing: " .. suffix)
end
for _, surfaceName in BattlefieldLayout.SurfaceFinishDetailNames do
	assert(names["Sector/" .. surfaceName], "surface-finish detail missing: " .. surfaceName)
end
for _, blendName in BattlefieldLayout.GroundBlendDetailNames do
	assert(names["Sector/" .. blendName], "ground-blend detail missing: " .. blendName)
end
for _, sceneryName in BattlefieldLayout.PerimeterSceneryDetailNames do
	assert(names["Sector/" .. sceneryName], "perimeter scenery missing: " .. sceneryName)
end

local centralSupplyZone = nil
local centralSupplyPerimeter = nil
for _, part in BattlefieldLayout.CoreParts do
	if part.Name == "CentralSupplyZone" then
		centralSupplyZone = part
	elseif part.Name == "CentralSupplyPerimeter" then
		centralSupplyPerimeter = part
	end
end
assert(
	centralSupplyZone ~= nil
		and centralSupplyZone.Shape == "Cylinder"
		and centralSupplyZone.Role == "ObjectiveZone"
		and centralSupplyZone.Size[2] == CentralObjectiveSpec.CaptureRadius * 2
		and centralSupplyZone.Size[3] == CentralObjectiveSpec.CaptureRadius * 2
		and not centralSupplyZone.CanCollide
		and not centralSupplyZone.CanQuery,
	"central capture zone contract failed"
)
assert(centralSupplyZone.Transparency >= 0.85, "central capture zone is visually too opaque")
assert(
	centralSupplyPerimeter ~= nil
		and centralSupplyPerimeter.Shape == "Cylinder"
		and centralSupplyPerimeter.Role == "SupplyPerimeter"
		and centralSupplyPerimeter.Size[2] == CentralObjectiveSpec.SupplyRadius * 2
		and centralSupplyPerimeter.Size[3] == CentralObjectiveSpec.SupplyRadius * 2
		and not centralSupplyPerimeter.CanCollide
		and not centralSupplyPerimeter.CanQuery,
	"central supply perimeter contract failed"
)

local centerPad = BattlefieldLayout.CoreParts[1]
assert(
	centerPad.Name == "CenterPad"
		and centerPad.Shape == "Cylinder"
		and math.abs(math.abs(centerPad.Rotation[3] % 180) - 90) < 0.001
		and math.abs(centerPad.Position[2] + centerPad.Size[1] * 0.5 - BattlefieldLayout.DrivingSurfaceTop) < 0.001
		and WorldGeometrySpec.Road.TopY - BattlefieldLayout.DrivingSurfaceTop > 0
		and WorldGeometrySpec.Road.TopY - BattlefieldLayout.DrivingSurfaceTop <= 0.05,
	"center driving surface must align to road top"
)

local baseVectors = {}
for baseId, basePosition in WorldGeometrySpec.BasePositions do
	local radius = math.sqrt(basePosition[1] * basePosition[1] + basePosition[3] * basePosition[3])
	table.insert(baseVectors, { Id = baseId, X = basePosition[1] / radius, Z = basePosition[3] / radius, Radius = radius })
end
assert(#baseVectors == BattlefieldLayout.SectorCopies, "base count does not match battlefield sector copies")
for firstIndex = 1, #baseVectors do
	for secondIndex = firstIndex + 1, #baseVectors do
		local first = baseVectors[firstIndex]
		local second = baseVectors[secondIndex]
		assert(math.abs(first.Radius - second.Radius) <= 0.01, "base radii are not equal")
		assert(math.abs(first.X * second.X + first.Z * second.Z + 0.5) <= 0.001, "base bearings are not separated by 120 degrees")
	end
end

local relayGroups = {}
for _, part in BattlefieldLayout.CoreParts do
	local relayIndex, suffix = string.match(part.Name, "^Relay(%d)(.+)$")
	if relayIndex and suffix then
		relayGroups[suffix] = relayGroups[suffix] or {}
		relayGroups[suffix][tonumber(relayIndex)] = part
	end
end
for suffix, copies in relayGroups do
	local canonical = copies[1]
	assert(canonical ~= nil and copies[2] ~= nil and copies[3] ~= nil, "relay canonical copy missing: " .. suffix)
	for relayIndex = 2, 3 do
		local copy = copies[relayIndex]
		local angle = math.rad((relayIndex - 1) * 120)
		local expectedX = canonical.Position[1] * math.cos(angle) + canonical.Position[3] * math.sin(angle)
		local expectedZ = -canonical.Position[1] * math.sin(angle) + canonical.Position[3] * math.cos(angle)
		assert(math.abs(copy.Position[1] - expectedX) <= 0.01 and math.abs(copy.Position[3] - expectedZ) <= 0.01, "relay position is not a 120-degree copy: " .. suffix)
		assert(copy.Size[1] == canonical.Size[1] and copy.Size[2] == canonical.Size[2] and copy.Size[3] == canonical.Size[3], "relay size mismatch: " .. suffix)
		local expectedYaw = (canonical.Rotation[2] + (relayIndex - 1) * 120) % 360
		assert(math.abs((copy.Rotation[2] % 360) - expectedYaw) <= 0.01, "relay yaw is not canonical: " .. suffix)
		assert(copy.Color == canonical.Color and copy.Material == canonical.Material and copy.Role == canonical.Role, "relay presentation mismatch: " .. suffix)
		assert(copy.CanCollide == canonical.CanCollide and copy.CanQuery == canonical.CanQuery and copy.CastShadow == canonical.CastShadow, "relay behavior mismatch: " .. suffix)
	end
end

local canonicalControlBlock = relayGroups.ControlBlock[1]
local canonicalFoundation = relayGroups.Foundation[1]
local canonicalRadarDish = relayGroups.RadarDish[1]
local canonicalDishHub = relayGroups.DishHub[1]
local canonicalDishRibLeft = relayGroups.DishRibLeft[1]
local canonicalDishRibRight = relayGroups.DishRibRight[1]
local canonicalDishPivotLeft = relayGroups.DishPivotLeft[1]
local canonicalDishPivotRight = relayGroups.DishPivotRight[1]
local canonicalMastJunctionBox = relayGroups.MastJunctionBox[1]
local canonicalServicePanel = relayGroups.ServicePanel[1]
local canonicalStatusDisplay = relayGroups.StatusDisplay[1]
local canonicalCableConduit = relayGroups.CableConduit[1]
assert(
	canonicalRadarDish.Shape == "Cylinder"
		and canonicalRadarDish.Size[1] <= 1
		and canonicalRadarDish.Size[2] >= 8
		and canonicalRadarDish.Size[3] >= 12,
	"relay radar dish is not a flattened elliptical cylinder"
)
assert(
	canonicalDishHub.Shape == "Cylinder"
		and canonicalDishHub.Material == "Metal"
		and not canonicalDishHub.CanCollide
		and not canonicalDishHub.CanQuery,
	"relay dish hub contract failed"
)
assert(
	canonicalDishRibLeft.Size[2] >= 7
		and canonicalDishRibRight.Size[2] >= 7
		and canonicalDishRibLeft.Material == "Metal"
		and canonicalDishRibRight.Material == "Metal",
	"relay dish reinforcement ribs are incomplete"
)
assert(
	canonicalDishPivotLeft.Shape == "Cylinder"
		and canonicalDishPivotRight.Shape == "Cylinder"
		and canonicalDishPivotLeft.Material == "Metal"
		and canonicalDishPivotRight.Material == "Metal",
	"relay dish pivot housings are incomplete"
)
assert(
	canonicalMastJunctionBox.Shape == "Block"
		and canonicalMastJunctionBox.Material == "Metal"
		and not canonicalMastJunctionBox.CanCollide
		and not canonicalMastJunctionBox.CanQuery,
	"relay mast junction box contract failed"
)
assert(
	canonicalServicePanel.Material == "Metal"
		and math.abs(
			(canonicalServicePanel.Position[3] - canonicalServicePanel.Size[3] * 0.5)
				- (canonicalControlBlock.Position[3] + canonicalControlBlock.Size[3] * 0.5)
		) <= 0.05
		and canonicalServicePanel.Position[2] - canonicalServicePanel.Size[2] * 0.5
			>= canonicalControlBlock.Position[2] - canonicalControlBlock.Size[2] * 0.5
		and canonicalServicePanel.Position[2] + canonicalServicePanel.Size[2] * 0.5
			<= canonicalControlBlock.Position[2] + canonicalControlBlock.Size[2] * 0.5,
	"relay service panel is not mounted to the control block"
)
assert(
	canonicalStatusDisplay.Material == "Neon"
		and math.abs(
			(canonicalStatusDisplay.Position[3] - canonicalStatusDisplay.Size[3] * 0.5)
				- (canonicalServicePanel.Position[3] + canonicalServicePanel.Size[3] * 0.5)
		) <= 0.05
		and math.abs(canonicalStatusDisplay.Position[1] - canonicalServicePanel.Position[1])
				+ canonicalStatusDisplay.Size[1] * 0.5
			<= canonicalServicePanel.Size[1] * 0.5
		and canonicalStatusDisplay.Position[2] - canonicalStatusDisplay.Size[2] * 0.5
			>= canonicalServicePanel.Position[2] - canonicalServicePanel.Size[2] * 0.5
		and canonicalStatusDisplay.Position[2] + canonicalStatusDisplay.Size[2] * 0.5
			<= canonicalServicePanel.Position[2] + canonicalServicePanel.Size[2] * 0.5,
	"relay status display is not mounted to its service panel"
)
assert(
	canonicalCableConduit.Material == "Metal"
		and canonicalCableConduit.Position[2] - canonicalCableConduit.Size[2] * 0.5
			<= canonicalFoundation.Position[2] + canonicalFoundation.Size[2] * 0.5
		and canonicalCableConduit.Position[2] + canonicalCableConduit.Size[2] * 0.5
			>= canonicalServicePanel.Position[2] - canonicalServicePanel.Size[2] * 0.5
		and math.abs(canonicalCableConduit.Position[1] - canonicalServicePanel.Position[1])
				+ canonicalCableConduit.Size[1] * 0.5
			<= canonicalServicePanel.Size[1] * 0.5,
	"relay cable conduit does not bridge the foundation and service panel"
)

local anchorMargins = {
	OwnedSpawn = 13,
	ReinforcementSpawn = 13,
	TankSpawn = 14,
	JetSpawn = 29,
}
for baseId, basePosition in WorldGeometrySpec.BasePositions do
	local radius = math.sqrt(basePosition[1] * basePosition[1] + basePosition[3] * basePosition[3])
	local outwardX = basePosition[1] / radius
	local outwardZ = basePosition[3] / radius
	local rightX = outwardZ
	local rightZ = -outwardX
	for anchorName, margin in anchorMargins do
		local anchor = BaseSectorLayout.Anchors[anchorName]
		local worldX = basePosition[1] + rightX * anchor[1] + outwardX * anchor[3]
		local worldZ = basePosition[3] + rightZ * anchor[1] + outwardZ * anchor[3]
		assert(
			math.abs(worldX) + margin <= WorldGeometrySpec.Map.WorldBoundary
				and math.abs(worldZ) + margin <= WorldGeometrySpec.Map.WorldBoundary,
			string.format("%s %s exceeds world boundary", baseId, anchorName)
		)
	end

	local function assertLocalRectangleWithinBoundary(name, localX, localZ, halfX, halfZ)
		local worldX = basePosition[1] + rightX * localX + outwardX * localZ
		local worldZ = basePosition[3] + rightZ * localX + outwardZ * localZ
		local worldHalfX = math.abs(rightX) * halfX + math.abs(outwardX) * halfZ
		local worldHalfZ = math.abs(rightZ) * halfX + math.abs(outwardZ) * halfZ
		assert(
			math.abs(worldX) + worldHalfX <= WorldGeometrySpec.Map.WorldBoundary
				and math.abs(worldZ) + worldHalfZ <= WorldGeometrySpec.Map.WorldBoundary,
			string.format("%s %s geometry exceeds world boundary", baseId, name)
		)
	end
	assertLocalRectangleWithinBoundary(
		"BasePad",
		BaseSectorLayout.BasePad.Position[1],
		BaseSectorLayout.BasePad.Position[3],
		BaseSectorLayout.BasePad.Size[1] * 0.5,
		BaseSectorLayout.BasePad.Size[3] * 0.5
	)
	assertLocalRectangleWithinBoundary(
		"Runway",
		BaseSectorLayout.Runway.Position[1],
		BaseSectorLayout.Runway.Position[3],
		BaseSectorLayout.Runway.Size[1] * 0.5,
		BaseSectorLayout.Runway.Size[3] * 0.5
	)
	for _, zone in BaseSectorLayout.ClearanceZones do
		assertLocalRectangleWithinBoundary(zone.Name, zone.X, zone.Z, zone.HalfX, zone.HalfZ)
	end
end
assert(WorldGeometrySpec.Map.HalfSize - WorldGeometrySpec.Map.WorldBoundary >= 40, "world boundary lacks edge safety margin")
assert(
	math.abs(WorldGeometrySpec.Road.TopY - (WorldGeometrySpec.Road.CenterY + WorldGeometrySpec.Road.Thickness * 0.5)) <= 0.001,
	"road TopY is inconsistent with CenterY and Thickness"
)
for _, part in BattlefieldLayout.CoreParts do
	if part.CanCollide and part.Role ~= "Ground" then
		local minimum, maximum = rotatedBounds(part)
		local centerX = (minimum[1] + maximum[1]) * 0.5
		local centerZ = (minimum[3] + maximum[3]) * 0.5
		local radius = math.sqrt((maximum[1] - minimum[1]) ^ 2 + (maximum[3] - minimum[3]) ^ 2) * 0.5
		assert(math.sqrt(centerX * centerX + centerZ * centerZ) - radius >= BattlefieldLayout.OpenCenterRadius, "core landmark blocks the open center: " .. part.Name)
		for baseId, basePosition in WorldGeometrySpec.BasePositions do
			local magnitude = math.sqrt(basePosition[1] * basePosition[1] + basePosition[3] * basePosition[3])
			local directionX = basePosition[1] / magnitude
			local directionZ = basePosition[3] / magnitude
			local along = centerX * directionX + centerZ * directionZ
			local clearance = if along > 0
				then math.abs(centerX * directionZ - centerZ * directionX) - radius
				else math.sqrt(centerX * centerX + centerZ * centerZ) - radius
			assert(clearance >= BattlefieldLayout.TankLaneHalfWidth, "core landmark blocks faction approach: " .. part.Name .. "/" .. baseId)
		end
	end
end

for suffix, left in leftParts do
	local right = rightParts[suffix]
	assert(right ~= nil, "missing mirrored right battlefield part: " .. suffix)
	assert(left.Size[1] == right.Size[1] and left.Size[2] == right.Size[2] and left.Size[3] == right.Size[3], "mirrored battlefield size mismatch: " .. suffix)
	assert(math.abs(left.Position[1] + right.Position[1]) < 0.001, "mirrored battlefield X mismatch: " .. suffix)
	assert(math.abs(left.Position[2] - right.Position[2]) < 0.001 and math.abs(left.Position[3] - right.Position[3]) < 0.001, "mirrored battlefield Y/Z mismatch: " .. suffix)
end
for suffix in rightParts do
	assert(leftParts[suffix] ~= nil, "missing mirrored left battlefield part: " .. suffix)
end
for _, suffix in { "WreckInnerTrack", "WreckOuterTrack", "WreckGunBarrel" } do
	local left = leftParts[suffix]
	local right = rightParts[suffix]
	assert(left ~= nil and right ~= nil, "missing mirrored wreck detail: " .. suffix)
	assert(
		left.Role == "WreckDetail"
			and right.Role == "WreckDetail"
			and not left.CanCollide
			and not right.CanCollide
			and not left.CanQuery
			and not right.CanQuery
			and not left.CastShadow
			and not right.CastShadow,
		"wreck detail is not cosmetic-only: " .. suffix
	)
end
for _, suffix in BattlefieldLayout.ForwardDetailNames do
	local left = leftParts[suffix]
	local right = rightParts[suffix]
	assert(left ~= nil and right ~= nil, "missing mirrored forward-position detail: " .. suffix)
	assert(
		left.Role == "ForwardDetail"
			and right.Role == "ForwardDetail"
			and not left.CanCollide
			and not right.CanCollide
			and not left.CanQuery
			and not right.CanQuery
			and not left.CastShadow
			and not right.CastShadow
			and left.Light == nil
			and right.Light == nil,
		"forward-position detail is not cosmetic-only: " .. suffix
	)
end
for _, suffix in BattlefieldLayout.FrontlineSceneryDetailNames do
	local left = leftParts[suffix]
	local right = rightParts[suffix]
	assert(left ~= nil and right ~= nil, "missing mirrored frontline scenery: " .. suffix)
	assert(
		left.Role == "FrontlineSceneryDetail"
			and right.Role == "FrontlineSceneryDetail"
			and not left.CanCollide
			and not right.CanCollide
			and not left.CanQuery
			and not right.CanQuery
			and not left.CastShadow
			and not right.CastShadow
			and left.Light == nil
			and right.Light == nil,
		"frontline scenery is not cosmetic-only: " .. suffix
	)
end
for sideName, parts in { Left = leftParts, Right = rightParts } do
	assert(
		parts.RadioScreen.Material == "Neon"
			and parts.RadioScreen.Color == "WarmLight"
			and parts.RadioAntennaTip.Material == "Neon"
			and parts.SignalLamp.Material == "Neon",
		"frontline electronics lost their readable accents: " .. sideName
	)
	assert(
		parts.SignalBanner.Material == "Fabric"
			and parts.SignalBanner.Shape == "Wedge"
			and parts.SignalBanner.Size[1] >= 4
			and parts.SignalBanner.Size[2] >= 3.5,
		"frontline signal banner silhouette mismatch: " .. sideName
	)
	assert(
		math.abs(parts.WirePostForward.Position[3] - parts.WirePostRear.Position[3]) >= 17
			and parts.WireStrandUpper.Size[3] >= 18
			and parts.WireStrandLower.Size[3] >= 18
			and parts.WireStrandUpper.Position[2] > parts.WireStrandLower.Position[2],
		"frontline wire emplacement geometry mismatch: " .. sideName
	)
end
assert(
	leftParts.WreckInnerTrack.Position[1] > leftParts.WreckHull.Position[1]
		and leftParts.WreckOuterTrack.Position[1] < leftParts.WreckHull.Position[1]
		and rightParts.WreckInnerTrack.Position[1] < rightParts.WreckHull.Position[1]
		and rightParts.WreckOuterTrack.Position[1] > rightParts.WreckHull.Position[1],
	"wreck track placement does not flank the hull"
)
assert(
	leftParts.WreckGunBarrel.Size[3] >= 12 and rightParts.WreckGunBarrel.Size[3] >= 12,
	"wreck gun silhouette is too short"
)
for sideName, parts in { Left = leftParts, Right = rightParts } do
	local floor = parts.TrenchFloor
	local duckboard = parts.TrenchDuckboard
	local innerRevetment = parts.TrenchInnerRevetment
	local outerRevetment = parts.TrenchOuterRevetment
	local bunkerRearWall = parts.BunkerRearWall
	local bunkerRoof = parts.BunkerRoof
	local bunkerBench = parts.BunkerBench
	local bunkerStatusPanel = parts.BunkerStatusPanel
	assert(
		floor ~= nil
			and duckboard ~= nil
			and innerRevetment ~= nil
			and outerRevetment ~= nil
			and bunkerRearWall ~= nil
			and bunkerRoof ~= nil
			and bunkerBench ~= nil
			and bunkerStatusPanel ~= nil,
		"forward-position structure missing: " .. sideName
	)
	assert(
		duckboard.Material == "Wood"
			and math.abs(duckboard.Position[3] - floor.Position[3]) + duckboard.Size[3] * 0.5 <= floor.Size[3] * 0.5
			and duckboard.Position[2] - duckboard.Size[2] * 0.5 >= floor.Position[2] + floor.Size[2] * 0.5
			and duckboard.Position[2] - duckboard.Size[2] * 0.5 <= floor.Position[2] + floor.Size[2] * 0.5 + 0.05,
		"trench duckboard is not seated on its floor: " .. sideName
	)
	assert(
		innerRevetment.Material == "Metal"
			and outerRevetment.Material == "Metal"
			and math.abs(innerRevetment.Position[1]) + innerRevetment.Size[1] * 0.5
				< math.abs(duckboard.Position[1]) - duckboard.Size[1] * 0.5
			and math.abs(outerRevetment.Position[1]) - outerRevetment.Size[1] * 0.5
				> math.abs(duckboard.Position[1]) + duckboard.Size[1] * 0.5
			and math.abs(innerRevetment.Position[3] - floor.Position[3]) + innerRevetment.Size[3] * 0.5
				<= floor.Size[3] * 0.5
			and math.abs(outerRevetment.Position[3] - floor.Position[3]) + outerRevetment.Size[3] * 0.5
				<= floor.Size[3] * 0.5,
		"trench revetments do not flank the duckboard: " .. sideName
	)
	assert(
		bunkerBench.Material == "Wood"
			and math.abs(bunkerBench.Position[1] - bunkerRoof.Position[1]) + bunkerBench.Size[1] * 0.5
				<= bunkerRoof.Size[1] * 0.5
			and math.abs(bunkerBench.Position[3] - bunkerRoof.Position[3]) + bunkerBench.Size[3] * 0.5
				<= bunkerRoof.Size[3] * 0.5
			and bunkerBench.Position[2] + bunkerBench.Size[2] * 0.5 < bunkerRoof.Position[2] - bunkerRoof.Size[2] * 0.5,
		"bunker bench is outside its shelter: " .. sideName
	)
	assert(
		bunkerStatusPanel.Material == "Neon"
			and math.abs(bunkerStatusPanel.Position[1] - bunkerRearWall.Position[1]) + bunkerStatusPanel.Size[1] * 0.5
				<= bunkerRearWall.Size[1] * 0.5
			and math.abs(
				(bunkerStatusPanel.Position[3] - bunkerStatusPanel.Size[3] * 0.5)
					- (bunkerRearWall.Position[3] + bunkerRearWall.Size[3] * 0.5)
			) <= 0.1
			and bunkerStatusPanel.Position[2] - bunkerStatusPanel.Size[2] * 0.5
				>= bunkerRearWall.Position[2] - bunkerRearWall.Size[2] * 0.5
			and bunkerStatusPanel.Position[2] + bunkerStatusPanel.Size[2] * 0.5
				<= bunkerRearWall.Position[2] + bunkerRearWall.Size[2] * 0.5,
		"bunker status panel is not mounted to its rear wall: " .. sideName
	)
end

local entryRoadPlate = sectorPartsByName.EntryRoadPlate
local routeArrowStem = sectorPartsByName.RouteArrowStem
local routeArrowLeftWing = sectorPartsByName.RouteArrowLeftWing
local routeArrowRightWing = sectorPartsByName.RouteArrowRightWing
assert(
	entryRoadPlate ~= nil
		and routeArrowStem ~= nil
		and routeArrowLeftWing ~= nil
		and routeArrowRightWing ~= nil,
	"approach route arrow structure missing"
)
for _, accentName in BattlefieldLayout.ApproachAccentNames do
	local accent = sectorPartsByName[accentName]
	local minimum, maximum = rotatedBounds(accent)
	assert(
		minimum[1] >= -31
			and maximum[1] <= 31
			and minimum[3] >= -111
			and maximum[3] <= -109
			and minimum[2] >= 6
			and maximum[2] <= 15,
		"approach gate accent leaves its audited overhead envelope: " .. accentName
	)
end
assert(
	math.abs(routeArrowStem.Position[1]) <= 0.001
		and routeArrowLeftWing.Position[1] == -routeArrowRightWing.Position[1]
		and routeArrowLeftWing.Position[2] == routeArrowRightWing.Position[2]
		and routeArrowLeftWing.Position[3] == routeArrowRightWing.Position[3]
		and routeArrowLeftWing.Rotation[3] == -routeArrowRightWing.Rotation[3]
		and routeArrowStem.Size[1] >= 40
		and routeArrowStem.Position[2] > routeArrowLeftWing.Position[2]
		and routeArrowStem.Position[3] == routeArrowLeftWing.Position[3],
	"approach guidance is not a symmetric overhead checkpoint gate"
)

local roadHalfWidth = WorldGeometrySpec.Road.Width * 0.5
for _, roadWearName in BattlefieldLayout.RoadWearDetailNames do
	local roadWear = sectorPartsByName[roadWearName]
	assert(roadWear ~= nil, "road-wear detail structure missing: " .. roadWearName)
	local minimum, maximum = rotatedBounds(roadWear)
	assert(
		minimum[1] >= -roadHalfWidth
			and maximum[1] <= roadHalfWidth
			and minimum[3] >= -380
			and maximum[3] <= -125,
		"road-wear detail leaves its audited road envelope: " .. roadWearName
	)
	assert(
		minimum[2] >= WorldGeometrySpec.Road.TopY + 0.001
			and minimum[2] - WorldGeometrySpec.Road.TopY <= 0.01
			and maximum[2] - WorldGeometrySpec.Road.TopY <= 0.04
			and roadWear.Size[1] >= 1.5
			and roadWear.Size[1] <= 3
			and roadWear.Size[2] <= 0.05
			and roadWear.Size[3] >= 50
			and roadWear.Size[3] <= 80,
		"road-wear detail is not safely seated above the road: " .. roadWearName
	)
end
for _, suffix in { "NearTrackWear", "FarTrackWear" } do
	local left = leftParts[suffix]
	local right = rightParts[suffix]
	assert(
		left ~= nil
			and right ~= nil
			and left.Role == "RoadWearDetail"
			and right.Role == "RoadWearDetail"
			and math.abs(left.Rotation[2] + right.Rotation[2]) <= 0.001
			and math.abs(left.Rotation[2]) >= 1
			and math.abs(left.Rotation[2]) <= 2,
		"road-wear pair lost its mirrored track alignment: " .. suffix
	)
end

local laneHalfWidth = BattlefieldLayout.TankLaneHalfWidth
for _, part in BattlefieldLayout.SectorParts do
	local minimum, maximum = rotatedBounds(part)
	assert(minimum[3] >= BattlefieldLayout.SectorFarZ - 0.001, "battlefield part exceeds far sector limit: " .. part.Name)
	assert(maximum[3] <= BattlefieldLayout.SectorNearZ + 0.001, "battlefield part exceeds near sector limit: " .. part.Name)
	if part.CanCollide and part.Role ~= "Overhead" then
		assert(maximum[1] <= -laneHalfWidth or minimum[1] >= laneHalfWidth, "tank lane blocked by " .. part.Name)
	elseif part.Role == "Overhead" then
		assert(minimum[2] >= 10, "overhead gateway is too low for vehicles")
	end
	if part.Role == "Crater" then
		assert(maximum[2] <= 0.05, "crater disk protrudes above the battlefield surface")
	elseif part.Name == "LeftGatePillar" or part.Name == "RightGatePillar" then
		assert(part.CanCollide and part.CanQuery, "gateway pillars must be solid hard cover")
	elseif part.Name == "LeftWreckHull" or part.Name == "RightWreckHull" then
		assert(part.CanCollide and math.abs(part.Rotation[3]) < 0.001, "wreck hull must be stable hard cover")
	end
end

for _, role in { "Ruin", "Trench", "Bunker", "Wreck", "Crater", "InfantryCover", "VehicleCover", "Obstacle" } do
	assert((roleCounts[role] or 0) >= 2, "battlefield role is underrepresented: " .. role)
end
assert((roleCounts.CraterRim or 0) >= 4, "battlefield craters are missing raised rims")

local centralReach = 0
for _, parts in { BattlefieldLayout.CoreParts, BattlefieldLayout.SectorParts } do
	for _, part in parts do
		local minimum, maximum = rotatedBounds(part)
		local centerX = (minimum[1] + maximum[1]) * 0.5
		local centerZ = (minimum[3] + maximum[3]) * 0.5
		local radius = math.sqrt((maximum[1] - minimum[1]) ^ 2 + (maximum[3] - minimum[3]) ^ 2) * 0.5
		centralReach = math.max(centralReach, math.sqrt(centerX * centerX + centerZ * centerZ) + radius)
	end
end
local baseCenterwardReach = math.max(
	-(BaseSectorLayout.BasePad.Position[3] - BaseSectorLayout.BasePad.Size[3] * 0.5),
	-(BaseSectorLayout.Runway.Position[3] - BaseSectorLayout.Runway.Size[3] * 0.5)
)
for _, zone in BaseSectorLayout.ClearanceZones do
	baseCenterwardReach = math.max(baseCenterwardReach, -(zone.Z - zone.HalfZ))
end
for baseId, basePosition in WorldGeometrySpec.BasePositions do
	local baseRadius = math.sqrt(basePosition[1] * basePosition[1] + basePosition[3] * basePosition[3])
	assert(
		baseRadius - baseCenterwardReach - centralReach >= BattlefieldLayout.MinimumBaseGeometryGap,
		"central battlefield enters base clearance geometry: " .. baseId
	)
end

print(string.format(
	"BATTLEFIELD_LAYOUT_OK version=%d parts=%d collidable=%d query=%d shadows=%d lights=%d relay_details=%d relay_architecture=%d relay_wedges=%d wreck_details=%d forward_details=%d approach_accents=%d road_wear=%d battle_damage=%d damage_wedges=%d roadside_scenery=%d scenery_wedges=%d frontline_scenery=%d surface_finish=%d perimeter_scenery=%d perimeter_wedges=%d perimeter_signals=%d core=%d sector=%d lane=%.1f gap=%.1f",
	BattlefieldLayout.Version,
	totalParts,
	runtimeCollidable,
	runtimeQueryable,
	runtimeShadowCasters,
	runtimeLights,
	roleCounts.RelayDetail or 0,
	roleCounts.RelayArchitectureDetail or 0,
	relayArchitectureWedgeCount,
	roleCounts.WreckDetail or 0,
	(roleCounts.ForwardDetail or 0) * BattlefieldLayout.SectorCopies,
	(roleCounts.ApproachAccent or 0) * BattlefieldLayout.SectorCopies,
	(roleCounts.RoadWearDetail or 0) * BattlefieldLayout.SectorCopies,
	(roleCounts.BattleDamageDetail or 0) * BattlefieldLayout.SectorCopies,
	battleDamageWedgeCount * BattlefieldLayout.SectorCopies,
	(roleCounts.RoadsideSceneryDetail or 0) * BattlefieldLayout.SectorCopies,
	roadsideSceneryWedgeCount * BattlefieldLayout.SectorCopies,
	(roleCounts.FrontlineSceneryDetail or 0) * BattlefieldLayout.SectorCopies,
	(roleCounts.SurfaceFinishDetail or 0) * BattlefieldLayout.SectorCopies,
	(roleCounts.PerimeterSceneryDetail or 0) * BattlefieldLayout.SectorCopies,
	perimeterSceneryWedgeCount * BattlefieldLayout.SectorCopies,
	perimeterSignalCount * BattlefieldLayout.SectorCopies,
	#BattlefieldLayout.CoreParts,
	#BattlefieldLayout.SectorParts,
	laneHalfWidth * 2,
	math.min(
		math.sqrt(WorldGeometrySpec.BasePositions.ALPHA[1] ^ 2 + WorldGeometrySpec.BasePositions.ALPHA[3] ^ 2),
		math.sqrt(WorldGeometrySpec.BasePositions.BRAVO[1] ^ 2 + WorldGeometrySpec.BasePositions.BRAVO[3] ^ 2),
		math.sqrt(WorldGeometrySpec.BasePositions.CHARLIE[1] ^ 2 + WorldGeometrySpec.BasePositions.CHARLIE[3] ^ 2)
	) - baseCenterwardReach - centralReach
))
