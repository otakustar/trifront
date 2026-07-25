local JetVisualSpec = require("../src/shared/JetVisualSpec")

assert(JetVisualSpec.CockpitPresentationVersion == 1, "cockpit presentation version mismatch")
assert(JetVisualSpec.DefaultCameraMode == "CHASE", "default Jet camera mode mismatch")
assert(#JetVisualSpec.CameraModeOrder == 2, "Jet camera mode count mismatch")
assert(JetVisualSpec.NextCameraMode("CHASE") == "COCKPIT", "Jet cockpit toggle mismatch")
assert(JetVisualSpec.NextCameraMode("COCKPIT") == "CHASE", "Jet chase toggle mismatch")
assert(JetVisualSpec.NextCameraMode("UNKNOWN") == "CHASE", "Jet camera fallback mismatch")
assert(
	JetVisualSpec.CockpitCameraOffset[2] > 2
		and JetVisualSpec.CockpitCameraOffset[3] < 0
		and JetVisualSpec.CockpitFieldOfView > JetVisualSpec.ChaseFieldOfView,
	"Jet cockpit camera framing mismatch"
)
assert(
	JetVisualSpec.CockpitSpeedFieldOfViewBonus < JetVisualSpec.ChaseSpeedFieldOfViewBonus
		and JetVisualSpec.CockpitBoostFieldOfViewBonus < JetVisualSpec.ChaseBoostFieldOfViewBonus,
	"Jet cockpit FOV must remain steadier than chase view"
)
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
	Airframe = true,
	AirframeDark = true,
	Cockpit = true,
	Canopy = true,
	Intake = true,
	Engine = true,
	Afterburner = true,
	Team = true,
	Gunmetal = true,
	NavRed = true,
	NavGreen = true,
	NavWhite = true,
	Gear = true,
	Wheel = true,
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
local partsByName = {}
local totalParts = 2
local collidableCount = if JetVisualSpec.SeatCanCollide then 1 else 0
local factionTintCount = 1 -- hidden DriverSeat
local gearCount = 0
local gearBottom = math.huge
local nozzleCount = 0
local wingFenceCount = 0
local tailActuatorCount = 0
local engineHeatShieldCount = 0
local cockpitDetailCount = 0
local externalStoreCount = 0
local engineDetailCount = 0
local surfaceDetailCount = 0
local controlSurfaceCount = 0
local controlSurfaceNames = {}
local boardingPartCount = 0
local wedgePartCount = 0
local gearDoorCount = 0
local canopyFrameCount = 0
local factionPanelCount = 0
local boardingPromptAnchor = nil
local silhouetteMinimum = { math.huge, math.huge, math.huge }
local silhouetteMaximum = { -math.huge, -math.huge, -math.huge }

for _, part in JetVisualSpec.Parts do
	assert(not names[part.Name], "duplicate jet part name: " .. part.Name)
	names[part.Name] = true
	partsByName[part.Name] = part
	totalParts += 1
	assert(validColors[part.Color], "unknown jet color key: " .. part.Color)
	assert(validMaterials[part.Material], "unknown jet material key: " .. part.Material)
	assert(validShapes[part.Shape], "unknown jet shape: " .. part.Shape)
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
	if part.Role == "LandingGear" then
		gearCount += 1
		local gearMinimum = rotatedBounds(part)
		gearBottom = math.min(gearBottom, gearMinimum[2])
	end
	if part.Role == "BoardingStep" or part.Role == "BoardingGuide" then
		boardingPartCount += 1
		assert(not part.CanCollide and not part.CanQuery, "jet boarding guide blocks or damages players")
	end
	if part.Role == "GearDoor" then
		gearDoorCount += 1
	elseif part.Role == "CanopyFrame" then
		canopyFrameCount += 1
	elseif part.Role == "FactionPanel" then
		factionPanelCount += 1
	end
	if part.Shape == "Wedge" or part.Shape == "CornerWedge" then
		wedgePartCount += 1
	end
	if part.Name == JetVisualSpec.BoardingPromptAnchorName then
		boardingPromptAnchor = part
	end
	if part.Role == "EngineNozzle" then
		nozzleCount += 1
	end
	if part.Role == "WingFence" then
		wingFenceCount += 1
	elseif part.Role == "TailActuator" then
		tailActuatorCount += 1
	elseif part.Role == "EngineHeatShield" then
		engineHeatShieldCount += 1
	elseif part.Role == "CockpitDetail" then
		cockpitDetailCount += 1
	elseif part.Role == "ExternalStore" then
		externalStoreCount += 1
	elseif part.Role == "EngineDetail" then
		engineDetailCount += 1
	elseif part.Role == "SurfaceDetail" then
		surfaceDetailCount += 1
	end
	if part.Role == "ControlSurface" then
		controlSurfaceCount += 1
		controlSurfaceNames[part.Name] = true
		assert(
			not part.CanCollide and not part.CanQuery and not part.CastShadow,
			"jet control surface affects gameplay or shadow budget: " .. part.Name
		)
	end
	if table.find({
		"CanopyFrame",
		"GearDoor",
		"WingFence",
		"TailActuator",
		"EngineHeatShield",
		"CockpitDetail",
		"ExternalStore",
		"EngineDetail",
		"SurfaceDetail",
	}, part.Role) then
		assert(not part.CanCollide and not part.CanQuery, "jet surface detail affects gameplay: " .. part.Name)
	end

	local minimum, maximum = rotatedBounds(part)
	if part.Role == "CollisionProxy" then
		assert(part.CanCollide and not part.CanQuery and part.Transparency == 1, "invalid parked collision proxy flags")
		for axis = 1, 3 do
			assert(
				math.abs(part.Size[axis] - JetVisualSpec.ParkedCollisionEnvelope[axis]) < 0.001,
				"parked proxy size drift"
			)
			assert(
				math.abs(part.Position[axis] - JetVisualSpec.ParkedCollisionEnvelopeOffset[axis]) < 0.001,
				"parked proxy offset drift"
			)
		end
	else
		assert(not part.CanCollide, "visible jet part expands flight collision: " .. part.Name)
	end
	if part.Role ~= "Weapon"
		and part.Role ~= "Detail"
		and part.Role ~= "LightDetail"
		and part.Role ~= "LandingGear"
		and part.Role ~= "CollisionProxy"
	then
		for axis = 1, 3 do
			silhouetteMinimum[axis] = math.min(silhouetteMinimum[axis], minimum[axis])
			silhouetteMaximum[axis] = math.max(silhouetteMaximum[axis], maximum[axis])
		end
	end
end

assert(JetVisualSpec.Parts[1].Name == "Fuselage" and JetVisualSpec.Parts[1].Role == "Root", "Fuselage root contract changed")
assert(totalParts == JetVisualSpec.PartBudget.Maximum, "jet detail kit no longer fills its audited part budget")
assert(collidableCount == JetVisualSpec.PartBudget.MaximumCollidable, "jet must use one collision proxy")
assert(
	factionTintCount >= JetVisualSpec.PartBudget.FactionTintMinimum
		and factionTintCount <= JetVisualSpec.PartBudget.FactionTintMaximum,
	"jet faction tint is too weak or too saturated"
)
assert(gearCount == JetVisualSpec.PartBudget.LandingGearParts, "landing gear part count changed")
assert(nozzleCount == JetVisualSpec.PartBudget.EngineNozzles, "jet must have two engine nozzles")
assert(boardingPartCount == JetVisualSpec.PartBudget.BoardingParts, "jet boarding part count changed")
assert(wedgePartCount == JetVisualSpec.PartBudget.WedgeParts, "jet wedge detail count changed")
assert(wingFenceCount == JetVisualSpec.PartBudget.WingFenceParts, "jet wing fence count changed")
assert(tailActuatorCount == JetVisualSpec.PartBudget.TailActuatorParts, "jet tail actuator count changed")
assert(engineHeatShieldCount == JetVisualSpec.PartBudget.EngineHeatShieldParts, "jet heat shield count changed")
assert(cockpitDetailCount == JetVisualSpec.PartBudget.CockpitDetailParts, "jet cockpit detail count changed")
assert(externalStoreCount == JetVisualSpec.PartBudget.ExternalStoreParts, "jet external-store detail count changed")
assert(engineDetailCount == JetVisualSpec.PartBudget.EngineDetailParts, "jet engine detail count changed")
assert(surfaceDetailCount == JetVisualSpec.PartBudget.SurfaceDetailParts, "jet surface detail count changed")
assert(gearDoorCount == JetVisualSpec.PartBudget.GearDoorParts, "jet gear-door detail count changed")
assert(canopyFrameCount == JetVisualSpec.PartBudget.CanopyFrameParts, "jet canopy-frame detail count changed")
assert(factionPanelCount == JetVisualSpec.PartBudget.FactionPanelParts, "jet faction-panel detail count changed")
assert(#JetVisualSpec.FineDetailNames == JetVisualSpec.PartBudget.FineDetailParts, "jet fine-detail budget changed")
local fineFactionCount = 0
local fineNeonCount = 0
for _, name in JetVisualSpec.FineDetailNames do
	local part = partsByName[name]
	assert(part ~= nil, "jet fine-detail part missing: " .. name)
	assert(not part.CanCollide and not part.CanQuery, "jet fine-detail part affects gameplay: " .. name)
	if part.FactionTint then
		fineFactionCount += 1
	end
	if part.Material == "Neon" then
		fineNeonCount += 1
	end
end
assert(fineFactionCount == 5, "jet fine-detail faction accent count changed")
assert(fineNeonCount >= 12, "jet fine-detail lighting is too weak")
for _, sideName in { "Left", "Right" } do
	local console = partsByName[sideName .. "CockpitSideConsole"]
	local consoleGlow = partsByName[sideName .. "CockpitSideConsoleGlow"]
	local wingPanel = partsByName[sideName .. "WingInspectionPanel"]
	local tailGlow = partsByName[sideName .. "TailIFFGlow"]
	assert(
		console.Role == "CockpitDetail"
			and console.Color == "Gunmetal"
			and not console.CanCollide
			and not console.CanQuery,
		sideName .. " cockpit console contract changed"
	)
	assert(
		consoleGlow.Role == "CockpitDetail"
			and consoleGlow.Material == "Neon"
			and consoleGlow.Color == "Canopy"
			and not consoleGlow.CanCollide
			and not consoleGlow.CanQuery,
		sideName .. " cockpit console glow contract changed"
	)
	assert(
		wingPanel.Role == "SurfaceDetail"
			and wingPanel.Color == "Gunmetal"
			and not wingPanel.CanCollide
			and not wingPanel.CanQuery,
		sideName .. " wing inspection panel contract changed"
	)
	assert(
		tailGlow.Role == "FactionPanel"
			and tailGlow.Material == "Neon"
			and tailGlow.Color == "Team"
			and tailGlow.FactionTint
			and not tailGlow.CanCollide
			and not tailGlow.CanQuery,
		sideName .. " tail IFF glow contract changed"
	)
end
assert(JetVisualSpec.DetailRevision == 7, "jet detail revision changed")
assert(JetVisualSpec.ControlSurfacePolicyVersion == 1, "jet control-surface policy version changed")
assert(
	JetVisualSpec.ControlSurfaceMode == "SERVER_INPUT_SMOOTHED_FAIL_NEUTRAL",
	"jet control-surface authority mode changed"
)
assert(JetVisualSpec.ControlSurfaceCount == 2, "jet control-surface count contract changed")
assert(controlSurfaceCount == JetVisualSpec.ControlSurfaceCount, "jet control-surface part count changed")
assert(
	JetVisualSpec.ControlSurfaceNames.Left == "LeftElevon"
		and JetVisualSpec.ControlSurfaceNames.Right == "RightElevon"
		and controlSurfaceNames[JetVisualSpec.ControlSurfaceNames.Left] == true
		and controlSurfaceNames[JetVisualSpec.ControlSurfaceNames.Right] == true,
	"jet control-surface identity changed"
)
assert(
	JetVisualSpec.MaximumElevonDeflectionDegrees == 18
		and JetVisualSpec.ElevonPitchWeight == 0.65
		and JetVisualSpec.ElevonResponsePerSecond == 9
		and JetVisualSpec.ControlSurfaceMaximumStepSeconds == 0.1,
	"jet control-surface tuning changed"
)
assert(JetVisualSpec.SeatTransparency == 1 and not JetVisualSpec.SeatCanCollide, "jet seat must be hidden and non-colliding")
assert(JetVisualSpec.SeatOffset[3] < 0, "jet seat is behind the cockpit")
assert(JetVisualSpec.BoardingPolicyVersion == 3, "jet boarding policy version changed")
assert(JetVisualSpec.BoardingRoutePolicyVersion == 2, "jet boarding-route policy version changed")
assert(
	JetVisualSpec.BoardingMarkerPolicyVersion == 1
		and JetVisualSpec.BoardingMarkerText == "JET  /  BOARD  [E]"
		and JetVisualSpec.BoardingMarkerMaxDistance == 120
		and JetVisualSpec.BoardingMarkerLightRange == 18
		and JetVisualSpec.BoardingMarkerLightBrightness == 1.8,
	"jet boarding marker policy changed"
)
assert(
	type(JetVisualSpec.BoardingPromptAnchorName) == "string"
		and JetVisualSpec.BoardingPromptAnchorName ~= ""
		and boardingPromptAnchor ~= nil,
	"jet boarding prompt anchor is missing"
)
assert(
	JetVisualSpec.BoardingPromptMaxDistance >= 8 and JetVisualSpec.BoardingPromptMaxDistance <= 14,
	"jet boarding prompt range is unsafe"
)
assert(
	JetVisualSpec.ParkedCollisionEnvelope[1] + JetVisualSpec.BoardingCharacterRadius * 2
		< JetVisualSpec.CollisionEnvelope[1],
	"parked jet collision was not separated from the flight sweep envelope"
)
local boardingApproachDistance = math.sqrt(
	(JetVisualSpec.BoardingApproachOffset[1] - boardingPromptAnchor.Position[1]) ^ 2
		+ (JetVisualSpec.BoardingApproachOffset[2] - boardingPromptAnchor.Position[2]) ^ 2
		+ (JetVisualSpec.BoardingApproachOffset[3] - boardingPromptAnchor.Position[3]) ^ 2
)
assert(
	boardingApproachDistance <= JetVisualSpec.BoardingPromptMaxDistance - 1,
	"jet boarding approach cannot reach the prompt"
)
local approachOutsideExpandedProxy = false
for axis = 1, 3 do
	local delta = math.abs(
		JetVisualSpec.BoardingApproachOffset[axis] - JetVisualSpec.ParkedCollisionEnvelopeOffset[axis]
	)
	local expandedHalfSize = JetVisualSpec.ParkedCollisionEnvelope[axis] * 0.5
		+ JetVisualSpec.BoardingCharacterRadius
	if delta > expandedHalfSize then
		approachOutsideExpandedProxy = true
	end
end
assert(approachOutsideExpandedProxy, "jet boarding approach is trapped inside the parked collision proxy")
assert(
	math.abs(JetVisualSpec.BoardingApproachOffset[1])
			- JetVisualSpec.ParkedCollisionEnvelope[1] * 0.5
			- JetVisualSpec.BoardingCharacterRadius
		>= 2,
	"jet boarding approach lacks full-avatar side clearance"
)
assert(#JetVisualSpec.BoardingRouteOrder == 5, "jet must expose all five boarding approach routes")
local routeNames = {}
for _, routeName in JetVisualSpec.BoardingRouteOrder do
	assert(not routeNames[routeName], "duplicate jet boarding route: " .. routeName)
	routeNames[routeName] = true
	local route = JetVisualSpec.BoardingRoutes[routeName]
	assert(type(route) == "table", "missing jet boarding route: " .. routeName)
	local routeReady, routeCode = JetVisualSpec.validateBoardingRoute(route)
	assert(routeReady and routeCode == "OK", string.format("blocked jet boarding route %s: %s", routeName, routeCode))
end
assert(
	routeNames.RunwayExterior
		and routeNames.Nose
		and routeNames.Tail
		and routeNames.LeftWing
		and routeNames.RightWing,
	"jet boarding route coverage changed"
)
assert(
	not JetVisualSpec.isBoardingSegmentClear({ 24, -0.9, 4 }, JetVisualSpec.BoardingApproachOffset),
	"jet boarding negative fixture no longer crosses the parked proxy"
)
assert(
	JetVisualSpec.CollisionEnvelope[1] * 0.5 > JetVisualSpec.BoardingPromptMaxDistance,
	"boarding regression fixture no longer covers the original full-envelope failure"
)
local baseAccessEnd = BaseSectorLayout.JetAccessRoute[#BaseSectorLayout.JetAccessRoute]
assert(
	math.abs(baseAccessEnd[1] - (BaseSectorLayout.Anchors.JetSpawn[1] + JetVisualSpec.BoardingApproachOffset[1])) < 0.001
		and math.abs(baseAccessEnd[2] - (BaseSectorLayout.Anchors.JetSpawn[2] + JetVisualSpec.BoardingApproachOffset[2])) < 0.001
		and math.abs(baseAccessEnd[3] - (BaseSectorLayout.Anchors.JetSpawn[3] + JetVisualSpec.BoardingApproachOffset[3])) < 0.001,
	"base access route does not hand off to the jet boarding approach"
)
assert(JetVisualSpec.MuzzleOffset[1] > 1 and JetVisualSpec.MuzzleOffset[3] < -21, "jet muzzle is not aligned to the cannon")
assert(JetVisualSpec.TakeoffSpeed >= 105 and JetVisualSpec.TakeoffSpeed <= 135, "takeoff speed is outside the runway target")
assert(JetVisualSpec.GearHideSpeed > JetVisualSpec.TakeoffSpeed, "landing gear hides before takeoff")

local neutralLeft, neutralRight, neutralTargetLeft, neutralTargetRight, neutralCode =
	JetVisualSpec.stepControlSurfaces(0, 0, 0, 0, 1 / 60)
assert(
	neutralCode == "OK"
		and neutralLeft == 0
		and neutralRight == 0
		and neutralTargetLeft == 0
		and neutralTargetRight == 0,
	"neutral jet control surfaces moved"
)

local pitchLeft, pitchRight, pitchTargetLeft, pitchTargetRight, pitchCode =
	JetVisualSpec.stepControlSurfaces(0, 0, 0, 1, 0.1)
assert(
	pitchCode == "OK"
		and pitchLeft > 0
		and math.abs(pitchLeft - pitchRight) < 1e-6
		and pitchTargetLeft == JetVisualSpec.MaximumElevonDeflectionDegrees * JetVisualSpec.ElevonPitchWeight
		and pitchTargetRight == pitchTargetLeft,
	"pitch input did not move both elevons together"
)

local steerLeft, steerRight, steerTargetLeft, steerTargetRight, steerCode =
	JetVisualSpec.stepControlSurfaces(0, 0, 1, 0, 0.1)
assert(
	steerCode == "OK"
		and steerLeft > 0
		and steerRight < 0
		and math.abs(steerLeft + steerRight) < 1e-6
		and steerTargetLeft == JetVisualSpec.MaximumElevonDeflectionDegrees
		and steerTargetRight == -JetVisualSpec.MaximumElevonDeflectionDegrees,
	"steer input did not move elevons in opposite directions"
)

local combinedLeft, combinedRight, combinedTargetLeft, combinedTargetRight, combinedCode =
	JetVisualSpec.stepControlSurfaces(0, 0, 1, 1, 0.1)
assert(
	combinedCode == "OK"
		and combinedLeft > 0
		and combinedRight < 0
		and combinedTargetLeft == JetVisualSpec.MaximumElevonDeflectionDegrees
		and math.abs(combinedTargetRight + 6.3) < 1e-6,
	"combined pitch/steer input did not clamp safely"
)

local hitchLeft, hitchRight = JetVisualSpec.stepControlSurfaces(0, 0, 1, -1, 1)
local cappedLeft, cappedRight = JetVisualSpec.stepControlSurfaces(
	0,
	0,
	1,
	-1,
	JetVisualSpec.ControlSurfaceMaximumStepSeconds
)
assert(
	math.abs(hitchLeft - cappedLeft) < 1e-6 and math.abs(hitchRight - cappedRight) < 1e-6,
	"control-surface hitch clamp changed"
)

local convergedLeft = 0
local convergedRight = 0
local previousLeft = 0
local previousRight = 0
for _ = 1, 90 do
	convergedLeft, convergedRight = JetVisualSpec.stepControlSurfaces(
		convergedLeft,
		convergedRight,
		0.75,
		-0.4,
		1 / 60
	)
	assert(convergedLeft >= previousLeft and convergedRight <= previousRight, "control-surface smoothing overshot")
	assert(
		math.abs(convergedLeft) <= JetVisualSpec.MaximumElevonDeflectionDegrees
			and math.abs(convergedRight) <= JetVisualSpec.MaximumElevonDeflectionDegrees,
		"control-surface smoothing escaped deflection limit"
	)
	previousLeft = convergedLeft
	previousRight = convergedRight
end
local _, _, convergedTargetLeft, convergedTargetRight =
	JetVisualSpec.stepControlSurfaces(convergedLeft, convergedRight, 0.75, -0.4, 0)
assert(
	math.abs(convergedLeft - convergedTargetLeft) < 0.001
		and math.abs(convergedRight - convergedTargetRight) < 0.001,
	"control surfaces did not converge"
)

local returnedLeft = convergedLeft
local returnedRight = convergedRight
for _ = 1, 90 do
	returnedLeft, returnedRight = JetVisualSpec.stepControlSurfaces(returnedLeft, returnedRight, 0, 0, 1 / 60)
end
assert(math.abs(returnedLeft) < 0.001 and math.abs(returnedRight) < 0.001, "control surfaces did not return to neutral")

local invalidLeft, invalidRight, invalidTargetLeft, invalidTargetRight, invalidCode =
	JetVisualSpec.stepControlSurfaces(0 / 0, 0, 1, 1, 1 / 60)
assert(
	invalidCode == "INVALID_INPUT"
		and invalidLeft == 0
		and invalidRight == 0
		and invalidTargetLeft == 0
		and invalidTargetRight == 0,
	"invalid control-surface input did not fail neutral"
)
local infiniteLeft, infiniteRight, _, _, infiniteCode =
	JetVisualSpec.stepControlSurfaces(0, math.huge, 0, 0, 1 / 60)
assert(infiniteCode == "INVALID_INPUT" and infiniteLeft == 0 and infiniteRight == 0, "infinite control state was accepted")

local silhouetteWidth = silhouetteMaximum[1] - silhouetteMinimum[1]
local silhouetteHeight = silhouetteMaximum[2] - silhouetteMinimum[2]
local silhouetteLength = silhouetteMaximum[3] - silhouetteMinimum[3]
for axis = 1, 3 do
	local proxyMinimum = JetVisualSpec.CollisionEnvelopeOffset[axis] - JetVisualSpec.CollisionEnvelope[axis] * 0.5
	local proxyMaximum = JetVisualSpec.CollisionEnvelopeOffset[axis] + JetVisualSpec.CollisionEnvelope[axis] * 0.5
	assert(silhouetteMinimum[axis] >= proxyMinimum - 0.001, "jet silhouette escapes collision proxy minimum")
	assert(silhouetteMaximum[axis] <= proxyMaximum + 0.001, "jet silhouette escapes collision proxy maximum")
end
local verticalProxyMinimum =
	JetVisualSpec.CollisionEnvelopeOffset[2] - JetVisualSpec.CollisionEnvelope[2] * 0.5
local verticalProxyMaximum =
	JetVisualSpec.CollisionEnvelopeOffset[2] + JetVisualSpec.CollisionEnvelope[2] * 0.5
assert(
	silhouetteMinimum[2] >= verticalProxyMinimum + 0.1
		and silhouetteMaximum[2] <= verticalProxyMaximum - 0.1,
	"jet flight sweep envelope lacks vertical silhouette margin"
)
assert(
	JetVisualSpec.TakeoffClearancePolicyVersion == 1
		and JetVisualSpec.MinimumTakeoffSweepClearance >= 0.75,
	"jet takeoff-clearance policy contract changed"
)

local runwayTop = BaseSectorLayout.Runway.Position[2] + BaseSectorLayout.Runway.Size[2] * 0.5
assert(
	math.abs(BaseSectorLayout.Anchors.JetSpawn[2] - (runwayTop + JetVisualSpec.GroundClearance)) < 0.001,
	"jet landing gear is not grounded at spawn"
)
assert(
	math.abs(JetVisualSpec.GroundClearance + gearBottom) < 0.001,
	string.format("jet ground clearance does not match landing gear: %.3f", gearBottom)
)
assert(
	JetVisualSpec.GroundClearance
			+ JetVisualSpec.ParkedCollisionEnvelopeOffset[2]
			- JetVisualSpec.ParkedCollisionEnvelope[2] * 0.5
		> 0.05,
	"parked jet collision proxy intersects the runway"
)
assert(
	JetVisualSpec.GroundClearance
			+ JetVisualSpec.CollisionEnvelopeOffset[2]
			- JetVisualSpec.CollisionEnvelope[2] * 0.5
		> 0.05,
	"jet flight sweep envelope intersects the runway"
)

local simulationDelta = 1 / 60
local simulationMaxSpeed = 210
local simulationSpeed = 0
local simulationAltitude = BaseSectorLayout.Anchors.JetSpawn[2]
local simulationDistance = 0
local simulationState = "Grounded"
local hitchSpeed, hitchAltitude = JetVisualSpec.stepGroundMotion(
	0,
	1,
	simulationAltitude,
	simulationAltitude,
	simulationMaxSpeed,
	0.3
)
assert(hitchSpeed < JetVisualSpec.TakeoffSpeed, "single hitch frame skips the runway acceleration phase")
assert(math.abs(hitchAltitude - simulationAltitude) < 0.001, "single hitch frame creates a vertical takeoff jump")
for _ = 1, 12 do
	simulationSpeed, simulationAltitude, _, simulationState = JetVisualSpec.stepGroundMotion(
		simulationSpeed,
		1,
		simulationAltitude,
		BaseSectorLayout.Anchors.JetSpawn[2],
		simulationMaxSpeed,
		simulationDelta
	)
	simulationDistance += simulationSpeed * simulationDelta
end
assert(math.abs(simulationAltitude - BaseSectorLayout.Anchors.JetSpawn[2]) < 0.001, "jet jumps vertically during its first 0.2 seconds")
assert(simulationState == "Grounded", "jet leaves Grounded before reaching takeoff speed")

local targetAirborneAltitude = 18
local simulationSeconds = 0.2
while simulationAltitude < targetAirborneAltitude and simulationSeconds < 4 do
	simulationSpeed, simulationAltitude, _, simulationState = JetVisualSpec.stepGroundMotion(
		simulationSpeed,
		1,
		simulationAltitude,
		BaseSectorLayout.Anchors.JetSpawn[2],
		simulationMaxSpeed,
		simulationDelta
	)
	simulationDistance += simulationSpeed * simulationDelta
	simulationSeconds += simulationDelta
end
local runwayFront = BaseSectorLayout.Runway.Position[3] - BaseSectorLayout.Runway.Size[3] * 0.5
local runwayAvailable = BaseSectorLayout.Anchors.JetSpawn[3] - runwayFront
assert(simulationAltitude >= targetAirborneAltitude, "jet never reaches airborne altitude")
assert(simulationState == "Takeoff", "ground motion does not enter Takeoff")
assert(simulationDistance < runwayAvailable, "jet cannot take off within the runway")

local clearanceSpeed = 0
local clearanceAltitude = BaseSectorLayout.Anchors.JetSpawn[2]
local clearancePitch = 0
local minimumDynamicClearance = math.huge
for _ = 1, 240 do
	local previousAltitude = clearanceAltitude
	local previousPitch = clearancePitch
	local nextSpeed, nextAltitude, liftAlpha = JetVisualSpec.stepGroundMotion(
		clearanceSpeed,
		1,
		clearanceAltitude,
		BaseSectorLayout.Anchors.JetSpawn[2],
		simulationMaxSpeed,
		simulationDelta
	)
	clearanceSpeed = nextSpeed
	clearanceAltitude = nextAltitude
	clearancePitch = math.atan(math.min(JetVisualSpec.TakeoffPitch, liftAlpha * JetVisualSpec.TakeoffPitch))
	for _, sample in {
		{ Altitude = (previousAltitude + clearanceAltitude) * 0.5, Pitch = (previousPitch + clearancePitch) * 0.5 },
		{ Altitude = clearanceAltitude, Pitch = clearancePitch },
	} do
		local proxyBottom = sample.Altitude
			+ (JetVisualSpec.CollisionEnvelopeOffset[2] - JetVisualSpec.CollisionEnvelope[2] * 0.5) * math.cos(sample.Pitch)
			- JetVisualSpec.CollisionEnvelope[3] * 0.5 * math.sin(sample.Pitch)
		minimumDynamicClearance = math.min(minimumDynamicClearance, proxyBottom - runwayTop)
	end
	if clearanceAltitude >= targetAirborneAltitude then
		break
	end
end
assert(clearanceAltitude >= targetAirborneAltitude, "dynamic clearance simulation never reaches airborne altitude")
assert(
	minimumDynamicClearance >= JetVisualSpec.MinimumTakeoffSweepClearance,
	string.format(
		"pitched jet collision proxy lacks the required runway safety margin: %.3f < %.3f",
		minimumDynamicClearance,
		JetVisualSpec.MinimumTakeoffSweepClearance
	)
)

print(string.format(
	"JET_VISUAL_SPEC_OK parts=%d collidable=%d tint=%d gear=%d nozzles=%d details=%d wedges=%d boarding=v%d/routes=%d/%.1f surfaces=v%d/%d silhouette=%.1fx%.1fx%.1f/y=[%.2f,%.2f] takeoff=%d run=%.1f clearance=%.2f",
	totalParts,
	collidableCount,
	factionTintCount,
	gearCount,
	nozzleCount,
	wingFenceCount + tailActuatorCount + engineHeatShieldCount + cockpitDetailCount,
	wedgePartCount,
	JetVisualSpec.BoardingPolicyVersion,
	#JetVisualSpec.BoardingRouteOrder,
	boardingApproachDistance,
	JetVisualSpec.ControlSurfacePolicyVersion,
	controlSurfaceCount,
	silhouetteWidth,
	silhouetteHeight,
	silhouetteLength,
	silhouetteMinimum[2],
	silhouetteMaximum[2],
	JetVisualSpec.TakeoffSpeed,
	simulationDistance,
	minimumDynamicClearance
))
