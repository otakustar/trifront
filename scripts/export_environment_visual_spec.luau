local BaseSectorLayout = require("../src/shared/BaseSectorLayout")
local BattlefieldLayout = require("../src/shared/BattlefieldLayout")
local FactionVisualSpec = require("../src/shared/FactionVisualSpec")
local WorldGeometrySpec = require("../src/shared/WorldGeometrySpec")

local teamColors = {
	Vanguard = { 220, 55, 55 },
	Aegis = { 50, 125, 235 },
	Nomad = { 80, 190, 90 },
}

local function flag(value)
	return if value then "1" else "0"
end

local function emitPart(scene, group, part)
	print(table.concat({
		"PART",
		scene,
		group,
		part.Name,
		string.format("%.6f", part.Size[1]),
		string.format("%.6f", part.Size[2]),
		string.format("%.6f", part.Size[3]),
		string.format("%.6f", part.Position[1]),
		string.format("%.6f", part.Position[2]),
		string.format("%.6f", part.Position[3]),
		string.format("%.6f", part.Rotation[1]),
		string.format("%.6f", part.Rotation[2]),
		string.format("%.6f", part.Rotation[3]),
		part.Color,
		part.Material,
		part.Shape,
		part.Role,
		string.format("%.6f", part.Transparency),
		flag(part.CanCollide),
		flag(part.CanQuery),
	}, "\t"))
end

print(table.concat({
	"SPEC",
	tostring(FactionVisualSpec.Version),
	tostring(BaseSectorLayout.Version),
	tostring(BattlefieldLayout.Version),
	tostring(BaseSectorLayout.PartBudget.Maximum),
	tostring(BattlefieldLayout.PartBudget.Maximum),
	tostring(#BaseSectorLayout.Parts),
	tostring(BaseSectorLayout.VariantPartCount),
	tostring(#BattlefieldLayout.CoreParts),
	tostring(#BattlefieldLayout.SectorParts),
	tostring(BattlefieldLayout.SectorCopies),
}, "\t"))

print(table.concat({
	"WORLD",
	tostring(WorldGeometrySpec.Map.HalfSize),
	tostring(WorldGeometrySpec.Ground.Thickness),
	tostring(WorldGeometrySpec.Ground.Color[1]),
	tostring(WorldGeometrySpec.Ground.Color[2]),
	tostring(WorldGeometrySpec.Ground.Color[3]),
	WorldGeometrySpec.Ground.Material,
	tostring(WorldGeometrySpec.Road.Width),
	tostring(WorldGeometrySpec.Road.Thickness),
	tostring(WorldGeometrySpec.Road.CenterY),
}, "\t"))

for factionKey, color in teamColors do
	print(table.concat({
		"TEAM",
		factionKey,
		tostring(color[1]),
		tostring(color[2]),
		tostring(color[3]),
	}, "\t"))
end

for _, factionKey in { "Neutral", "Vanguard", "Aegis", "Nomad" } do
	for _, colorKey in FactionVisualSpec.DomainColorKeys.Base do
		local color = FactionVisualSpec.ResolveColor(factionKey, "Base", colorKey)
		print(table.concat({
			"COLOR",
			factionKey,
			colorKey,
			tostring(color[1]),
			tostring(color[2]),
			tostring(color[3]),
		}, "\t"))
	end
end

emitPart("Base", "Extra", {
	Name = "BasePad",
	Size = BaseSectorLayout.BasePad.Size,
	Position = BaseSectorLayout.BasePad.Position,
	Rotation = { 0, 0, 0 },
	Color = BaseSectorLayout.BasePad.Color,
	Material = BaseSectorLayout.BasePad.Material,
	Shape = "Block",
	Role = "BasePad",
	Transparency = 0,
	CanCollide = true,
	CanQuery = true,
})
emitPart("Base", "Extra", {
	Name = "Runway",
	Size = BaseSectorLayout.Runway.Size,
	Position = BaseSectorLayout.Runway.Position,
	Rotation = { 0, 0, 0 },
	Color = "Asphalt",
	Material = "Asphalt",
	Shape = "Block",
	Role = "Runway",
	Transparency = 0,
	CanCollide = true,
	CanQuery = true,
})

for _, part in BaseSectorLayout.Parts do
	emitPart("Base", "Shared", part)
end
for factionKey, parts in BaseSectorLayout.Variants do
	for _, part in parts do
		emitPart("Base", factionKey, part)
	end
end
for _, zone in BaseSectorLayout.ClearanceZones do
	print(table.concat({
		"CLEARANCE",
		zone.Name,
		tostring(zone.X),
		tostring(zone.Z),
		tostring(zone.HalfX),
		tostring(zone.HalfZ),
	}, "\t"))
end
for anchorName, position in BaseSectorLayout.Anchors do
	print(table.concat({
		"ANCHOR",
		anchorName,
		tostring(position[1]),
		tostring(position[2]),
		tostring(position[3]),
	}, "\t"))
end

print(table.concat({
	"JET_ACCESS",
	tostring(BaseSectorLayout.JetAccessRoutePolicyVersion),
	tostring(BaseSectorLayout.JetAccessCharacterRadius),
	tostring(BaseSectorLayout.JetAccessCharacterHalfHeight),
	tostring(BaseSectorLayout.JetAccessSampleSpacing),
	tostring(BaseSectorLayout.JetAccessDoorWidth),
	tostring(BaseSectorLayout.JetAccessDoorClearHeight),
}, "\t"))
for index, point in BaseSectorLayout.JetAccessRoute do
	print(table.concat({
		"JET_ACCESS_POINT",
		tostring(index),
		tostring(point[1]),
		tostring(point[2]),
		tostring(point[3]),
	}, "\t"))
end

for baseId, position in WorldGeometrySpec.BasePositions do
	local x = position[1]
	local z = position[3]
	local distance = math.sqrt(x * x + z * z)
	emitPart("Battlefield", "World", {
		Name = "Road_" .. baseId,
		Size = { WorldGeometrySpec.Road.Width, WorldGeometrySpec.Road.Thickness, distance },
		Position = { x * 0.5, WorldGeometrySpec.Road.CenterY, z * 0.5 },
		Rotation = { 0, math.deg(math.atan2(x, z)), 0 },
		Color = "Asphalt",
		Material = "Asphalt",
		Shape = "Block",
		Role = "WorldRoad",
		Transparency = 0,
		CanCollide = true,
		CanQuery = true,
	})
end

for _, part in BattlefieldLayout.CoreParts do
	emitPart("Battlefield", "Core", part)
end
for _, part in BattlefieldLayout.SectorParts do
	emitPart("Battlefield", "Sector", part)
end
