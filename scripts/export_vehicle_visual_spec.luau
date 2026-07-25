local FactionVisualSpec = require("../src/shared/FactionVisualSpec")
local JetVisualSpec = require("../src/shared/JetVisualSpec")
local TankVisualSpec = require("../src/shared/TankVisualSpec")

local teamColors = {
	Vanguard = { 220, 55, 55 },
	Aegis = { 50, 125, 235 },
	Nomad = { 80, 190, 90 },
}

local function flag(value)
	return if value then "1" else "0"
end

local function emitParts(vehicleType, group, parts, offset)
	for _, part in parts do
		print(table.concat({
			"PART",
			vehicleType,
			group,
			part.Name,
			string.format("%.6f", part.Size[1]),
			string.format("%.6f", part.Size[2]),
			string.format("%.6f", part.Size[3]),
			string.format("%.6f", part.Position[1] + offset[1]),
			string.format("%.6f", part.Position[2] + offset[2]),
			string.format("%.6f", part.Position[3] + offset[3]),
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
			flag(part.FactionTint),
		}, "\t"))
	end
end

print(table.concat({
	"SPEC",
	tostring(FactionVisualSpec.Version),
	tostring(TankVisualSpec.DetailRevision),
	tostring(TankVisualSpec.PartBudget.Maximum),
	tostring(JetVisualSpec.PartBudget.Maximum),
	tostring(#TankVisualSpec.BodyParts + #TankVisualSpec.TurretParts + #TankVisualSpec.GunParts),
	tostring(#JetVisualSpec.Parts),
	tostring(JetVisualSpec.DetailRevision),
}, "\t"))

for _, factionKey in FactionVisualSpec.FactionOrder do
	local teamColor = teamColors[factionKey]
	print(table.concat({
		"TEAM",
		factionKey,
		tostring(teamColor[1]),
		tostring(teamColor[2]),
		tostring(teamColor[3]),
	}, "\t"))
	for _, domain in FactionVisualSpec.DomainOrder do
		for _, colorKey in FactionVisualSpec.DomainColorKeys[domain] do
			local color = FactionVisualSpec.ResolveColor(factionKey, domain, colorKey)
			print(table.concat({
				"COLOR",
				factionKey,
				domain,
				colorKey,
				tostring(color[1]),
				tostring(color[2]),
				tostring(color[3]),
			}, "\t"))
		end
	end
end

print(table.concat({
	"BOARDING",
	tostring(JetVisualSpec.BoardingPolicyVersion),
	JetVisualSpec.BoardingPromptAnchorName,
	string.format("%.6f", JetVisualSpec.BoardingPromptMaxDistance),
	string.format("%.6f", JetVisualSpec.BoardingApproachOffset[1]),
	string.format("%.6f", JetVisualSpec.BoardingApproachOffset[2]),
	string.format("%.6f", JetVisualSpec.BoardingApproachOffset[3]),
	string.format("%.6f", JetVisualSpec.BoardingCharacterRadius),
	string.format("%.6f", JetVisualSpec.ParkedCollisionEnvelope[1]),
	string.format("%.6f", JetVisualSpec.ParkedCollisionEnvelope[2]),
	string.format("%.6f", JetVisualSpec.ParkedCollisionEnvelope[3]),
	string.format("%.6f", JetVisualSpec.ParkedCollisionEnvelopeOffset[1]),
	string.format("%.6f", JetVisualSpec.ParkedCollisionEnvelopeOffset[2]),
	string.format("%.6f", JetVisualSpec.ParkedCollisionEnvelopeOffset[3]),
	string.format("%.6f", JetVisualSpec.CollisionEnvelope[1]),
	string.format("%.6f", JetVisualSpec.CollisionEnvelope[2]),
	string.format("%.6f", JetVisualSpec.CollisionEnvelope[3]),
	string.format("%.6f", JetVisualSpec.CollisionEnvelopeOffset[1]),
	string.format("%.6f", JetVisualSpec.CollisionEnvelopeOffset[2]),
	string.format("%.6f", JetVisualSpec.CollisionEnvelopeOffset[3]),
}, "\t"))

for _, routeName in JetVisualSpec.BoardingRouteOrder do
	local fields = {
		"ROUTE",
		routeName,
	}
	for _, point in JetVisualSpec.BoardingRoutes[routeName] do
		table.insert(fields, string.format("%.6f", point[1]))
		table.insert(fields, string.format("%.6f", point[2]))
		table.insert(fields, string.format("%.6f", point[3]))
	end
	print(table.concat(fields, "\t"))
end

emitParts("Tank", "Body", TankVisualSpec.BodyParts, { 0, 0, 0 })
emitParts("Tank", "Turret", TankVisualSpec.TurretParts, TankVisualSpec.TurretPivot)
emitParts("Tank", "Gun", TankVisualSpec.GunParts, {
	TankVisualSpec.TurretPivot[1] + TankVisualSpec.GunPivot[1],
	TankVisualSpec.TurretPivot[2] + TankVisualSpec.GunPivot[2],
	TankVisualSpec.TurretPivot[3] + TankVisualSpec.GunPivot[3],
})
emitParts("Jet", "Airframe", JetVisualSpec.Parts, { 0, 0, 0 })
