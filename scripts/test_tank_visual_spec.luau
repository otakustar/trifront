local TankVisualSpec = require("../src/shared/TankVisualSpec")
local BaseSectorLayout = require("../src/shared/BaseSectorLayout")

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

local validColors = {
	Team = true,
	TeamDark = true,
	ArmorBase = true,
	ArmorDark = true,
	Track = true,
	Wheel = true,
	Exhaust = true,
	Glass = true,
	LightWhite = true,
	LightRed = true,
	Gunmetal = true,
}

local validMaterials = {
	Metal = true,
	DiamondPlate = true,
	Glass = true,
	Neon = true,
	SmoothPlastic = true,
}

local validShapes = {
	Block = true,
	Cylinder = true,
	Wedge = true,
	CornerWedge = true,
}

local names = {
	DriverSeat = true,
	Muzzle = true,
}
local totalParts = 2
local collidableCount = if TankVisualSpec.SeatCanCollide then 1 else 0
local lightCount = 0
local factionTintCount = 1 -- DriverSeat
local wheelCount = 0
local roadWheelCount = 0
local trackCleatCount = 0
local leftTrackCleatCount = 0
local rightTrackCleatCount = 0
local runningGearDetailCount = 0
local coaxialCount = 0
local wedgePartCount = 0
local sideSkirtPanelCount = 0
local towCableCount = 0
local rearStowageCount = 0
local mudFlapCount = 0
local turretEraCount = 0
local turretStowageCount = 0
local remoteWeaponCount = 0
local secondaryAntennaCount = 0
local opticGuardCount = 0
local fineDetailCount = 0
local fineDetailFactionTintCount = 0
local fineDetailNeonCount = 0
local fineDetailSet = {}
for _, name in TankVisualSpec.FineDetailNames do
	assert(not fineDetailSet[name], "duplicate fine detail contract name: " .. name)
	fineDetailSet[name] = true
end
local trackBottom = math.huge
local bodyMinimum = { math.huge, math.huge, math.huge }
local bodyMaximum = { -math.huge, -math.huge, -math.huge }

local function inspect(parts, group)
	for _, part in parts do
		assert(not names[part.Name], "duplicate tank part name: " .. part.Name)
		names[part.Name] = true
		totalParts += 1
		assert(validColors[part.Color], "unknown color key: " .. part.Color)
		assert(validMaterials[part.Material], "unknown material key: " .. part.Material)
		assert(validShapes[part.Shape], "unknown shape: " .. part.Shape)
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
		assert(part.Transparency >= 0 and part.Transparency <= 1, "invalid transparency: " .. part.Name)
		if part.CanCollide then
			collidableCount += 1
		end
		if part.FactionTint then
			factionTintCount += 1
		end
		if part.Light then
			lightCount += 1
			assert(part.CanCollide == false and part.CanQuery == false, "light detail affects gameplay: " .. part.Name)
		end
		if part.Role == "Wheel" then
			wheelCount += 1
			if string.find(part.Name, "RoadWheel", 1, true) then
				roadWheelCount += 1
			else
				runningGearDetailCount += 1
			end
		end
		if part.Role == "TrackCleat" then
			trackCleatCount += 1
			assert(not part.CanCollide and not part.CanQuery and not part.CastShadow, "track cleat affects gameplay: " .. part.Name)
			assert(part.Material == "DiamondPlate", "track cleat material changed: " .. part.Name)
			assert(math.abs(part.Position[1]) > 7.7, "track cleat is not on the outer track face: " .. part.Name)
			assert(part.Size[2] > 2 and part.Size[3] > 1 and part.Size[3] < 2, "track cleat proportions changed: " .. part.Name)
			if part.Position[1] < 0 then
				leftTrackCleatCount += 1
			else
				rightTrackCleatCount += 1
			end
		end
		if part.Role == "CoaxialWeapon" then
			coaxialCount += 1
			assert(not part.CanCollide and not part.CanQuery, "coaxial detail affects gameplay: " .. part.Name)
		end
		if part.Shape == "Wedge" or part.Shape == "CornerWedge" then
			wedgePartCount += 1
		end
		if part.Role == "ArmorDetail"
			or part.Role == "Stowage"
			or part.Role == "RemoteWeapon"
			or string.find(part.Name, "TowCable", 1, true)
			or string.find(part.Name, "RearMudFlap", 1, true)
		then
			assert(not part.CanCollide and not part.CanQuery, "tank cosmetic detail affects gameplay: " .. part.Name)
		end
		if string.find(part.Name, "SideSkirtPanel", 1, true) then sideSkirtPanelCount += 1 end
		if string.find(part.Name, "TowCable", 1, true) then towCableCount += 1 end
		if string.find(part.Name, "RearStowageBin", 1, true) then rearStowageCount += 1 end
		if string.find(part.Name, "RearMudFlap", 1, true) then mudFlapCount += 1 end
		if string.find(part.Name, "TurretEra", 1, true) then turretEraCount += 1 end
		if string.find(part.Name, "TurretStowageRack", 1, true) then turretStowageCount += 1 end
		if part.Role == "RemoteWeapon" then remoteWeaponCount += 1 end
		if string.find(part.Name, "SecondaryAntenna", 1, true) then secondaryAntennaCount += 1 end
		if part.Name == "OpticGuardTop" then opticGuardCount += 1 end
		if fineDetailSet[part.Name] then
			fineDetailCount += 1
			if part.FactionTint then fineDetailFactionTintCount += 1 end
			if part.Material == "Neon" then fineDetailNeonCount += 1 end
			assert(not part.CanCollide and not part.CanQuery, "fine tank detail affects gameplay: " .. part.Name)
		end
		if part.Role == "Track" then
			trackBottom = math.min(trackBottom, part.Position[2] - part.Size[2] * 0.5)
		end
		if group == "Body" then
			local minimum, maximum = rotatedBounds(part)
			for axis = 1, 3 do
				bodyMinimum[axis] = math.min(bodyMinimum[axis], minimum[axis])
				bodyMaximum[axis] = math.max(bodyMaximum[axis], maximum[axis])
			end
			if part.Role == "CollisionProxy" then
				assert(part.CanCollide == true and part.CanQuery == false, "collision proxy flags changed")
				for collisionAxis = 1, 3 do
					assert(math.abs(part.Size[collisionAxis] - TankVisualSpec.CollisionEnvelope[collisionAxis]) < 0.001, "collision proxy size drift")
					assert(math.abs(part.Position[collisionAxis] - TankVisualSpec.CollisionEnvelopeOffset[collisionAxis]) < 0.001, "collision proxy offset drift")
				end
			else
				assert(part.CanCollide == false, "visible body part expands movement collision: " .. part.Name)
			end
		elseif group == "Gun" then
			assert(part.CanCollide == false, "gun detail should not expand movement collision: " .. part.Name)
		end
	end
end

inspect(TankVisualSpec.BodyParts, "Body")
inspect(TankVisualSpec.TurretParts, "Turret")
inspect(TankVisualSpec.GunParts, "Gun")

assert(TankVisualSpec.BodyParts[1].Name == "Chassis" and TankVisualSpec.BodyParts[1].Role == "Root", "Chassis root contract changed")
assert(TankVisualSpec.TurretParts[1].Name == "TurretBase" and TankVisualSpec.TurretParts[1].Role == "TurretRoot", "TurretBase contract changed")
assert(TankVisualSpec.GunParts[1].Name == "GunPivot" and TankVisualSpec.GunParts[1].Role == "GunRoot", "GunPivot contract changed")
assert(totalParts == TankVisualSpec.PartBudget.Maximum, "tank detail kit no longer fills its audited part budget")
assert(collidableCount <= TankVisualSpec.PartBudget.MaximumCollidable, "tank collision budget failed")
assert(lightCount == TankVisualSpec.PartBudget.MaximumLights, "tank headlight budget changed")
assert(factionTintCount == TankVisualSpec.PartBudget.FactionTintParts, "tank faction tint coverage changed")
assert(roadWheelCount == 12, "tank must expose six road wheels per side")
assert(trackCleatCount == TankVisualSpec.PartBudget.TrackCleatParts, "tank track cleat count changed")
assert(leftTrackCleatCount == 6 and rightTrackCleatCount == 6, "tank track cleats must remain mirrored")
assert(wheelCount == 12 + TankVisualSpec.PartBudget.RunningGearDetailParts, "tank running gear detail count changed")
assert(runningGearDetailCount == TankVisualSpec.PartBudget.RunningGearDetailParts, "tank idler/sprocket count changed")
assert(coaxialCount == TankVisualSpec.PartBudget.CoaxialParts, "tank coaxial detail count changed")
assert(TankVisualSpec.DetailRevision == 6, "tank detail revision mismatch")
assert(wedgePartCount == TankVisualSpec.PartBudget.WedgeParts, "tank wedge armor count changed")
assert(sideSkirtPanelCount == TankVisualSpec.PartBudget.SideSkirtPanelParts, "tank skirt panel count changed")
assert(towCableCount == TankVisualSpec.PartBudget.TowCableParts, "tank tow cable count changed")
assert(rearStowageCount == TankVisualSpec.PartBudget.RearStowageParts, "tank rear stowage count changed")
assert(mudFlapCount == TankVisualSpec.PartBudget.MudFlapParts, "tank mud flap count changed")
assert(turretEraCount == TankVisualSpec.PartBudget.TurretEraParts, "tank turret ERA count changed")
assert(turretStowageCount == TankVisualSpec.PartBudget.TurretStowageParts, "tank turret stowage count changed")
assert(remoteWeaponCount == TankVisualSpec.PartBudget.RemoteWeaponParts, "tank remote weapon count changed")
assert(secondaryAntennaCount == TankVisualSpec.PartBudget.SecondaryAntennaParts, "tank secondary antenna count changed")
assert(opticGuardCount == TankVisualSpec.PartBudget.OpticGuardParts, "tank optic guard count changed")
assert(fineDetailCount == TankVisualSpec.PartBudget.FineDetailParts, "tank fine detail kit is incomplete")
assert(
	fineDetailFactionTintCount == TankVisualSpec.PartBudget.FineDetailFactionTintParts,
	"tank fine detail faction tint coverage changed"
)
assert(fineDetailNeonCount >= TankVisualSpec.PartBudget.FineDetailNeonParts, "tank fine detail is not vivid enough")
for _, name in TankVisualSpec.FineDetailNames do
	assert(names[name], "missing audited tank fine detail: " .. name)
end
assert(names.CoaxialHousing and names.CoaxialBarrel, "tank coaxial model is incomplete")
assert(names.RemoteWeaponReceiver and names.RemoteWeaponBarrel and names.RemoteWeaponOptic, "tank remote weapon station is incomplete")
assert(TankVisualSpec.MuzzleOffset[3] < -16, "muzzle is not beyond the barrel")
assert(math.abs(TankVisualSpec.TurretPivot[1]) < 0.001 and TankVisualSpec.TurretPivot[2] > 3, "turret pivot is invalid")
assert(TankVisualSpec.GunPivot[3] < -3.5, "gun pivot is not at the turret face")
assert(TankVisualSpec.SeatTransparency == 1 and TankVisualSpec.SeatCanCollide == false, "driver seat must stay hidden inside the hull")
assert(math.abs(TankVisualSpec.GroundClearance + trackBottom) < 0.001, "ground clearance does not place tracks on the surface")
assert(
	TankVisualSpec.GroundClearance + TankVisualSpec.CollisionEnvelopeOffset[2] - TankVisualSpec.CollisionEnvelope[2] * 0.5 > 0,
	"collision proxy intersects the ground plane"
)
local basePadTop = BaseSectorLayout.BasePad.Position[2] + BaseSectorLayout.BasePad.Size[2] * 0.5
assert(
	math.abs(BaseSectorLayout.Anchors.TankSpawn[2] - (basePadTop + TankVisualSpec.GroundClearance)) < 0.001,
	"tank spawn height no longer places tracks on the base pad"
)

local bodyWidth = bodyMaximum[1] - bodyMinimum[1]
local bodyHeight = bodyMaximum[2] - bodyMinimum[2]
local bodyLength = bodyMaximum[3] - bodyMinimum[3]
assert(bodyWidth <= 16 and bodyLength <= 22, "visible hull escaped movement envelope")

print(string.format(
	"TANK_VISUAL_SPEC_OK parts=%d collidable=%d tint=%d wheels=%d+%d coaxial=%d wedges=%d skirt=%d era=%d rws=%d stowage=%d hull=%.1fx%.1fx%.1f muzzle=%.2f",
	totalParts,
	collidableCount,
	factionTintCount,
	roadWheelCount,
	runningGearDetailCount,
	coaxialCount,
	wedgePartCount,
	sideSkirtPanelCount,
	turretEraCount,
	remoteWeaponCount,
	rearStowageCount + turretStowageCount,
	bodyWidth,
	bodyHeight,
	bodyLength,
	TankVisualSpec.MuzzleOffset[3]
))
