--!strict

local JetVisualSpec = {}
JetVisualSpec.DetailRevision = 7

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
}

JetVisualSpec.SeatOffset = { 0, 1, -3.4 }
JetVisualSpec.SeatTransparency = 1
JetVisualSpec.SeatCanCollide = false
JetVisualSpec.CockpitPresentationVersion = 1
JetVisualSpec.DefaultCameraMode = "CHASE"
JetVisualSpec.CameraModeOrder = { "CHASE", "COCKPIT" }
JetVisualSpec.CockpitCameraOffset = { 0, 2.62, -3.15 }
JetVisualSpec.ChaseFieldOfView = 70
JetVisualSpec.CockpitFieldOfView = 76
JetVisualSpec.ChaseSpeedFieldOfViewBonus = 8
JetVisualSpec.CockpitSpeedFieldOfViewBonus = 4
JetVisualSpec.ChaseBoostFieldOfViewBonus = 4
JetVisualSpec.CockpitBoostFieldOfViewBonus = 2
JetVisualSpec.BoardingPolicyVersion = 3
JetVisualSpec.BoardingPromptAnchorName = "BoardingStep"
JetVisualSpec.BoardingPromptMaxDistance = 12
JetVisualSpec.BoardingMarkerPolicyVersion = 1
JetVisualSpec.BoardingMarkerText = "JET  /  BOARD  [E]"
JetVisualSpec.BoardingMarkerMaxDistance = 120
JetVisualSpec.BoardingMarkerLightRange = 18
JetVisualSpec.BoardingMarkerLightBrightness = 1.8
JetVisualSpec.BoardingApproachOffset = { -7.4, -0.9, -3.4 }
JetVisualSpec.BoardingCharacterRadius = 2
JetVisualSpec.BoardingRoutePolicyVersion = 2
JetVisualSpec.BoardingRouteOrder = {
	"RunwayExterior",
	"Nose",
	"Tail",
	"LeftWing",
	"RightWing",
}
JetVisualSpec.BoardingRoutes = {
	RunwayExterior = {
		{ -13, -0.9, -3.4 },
		{ -7.4, -0.9, -3.4 },
	},
	Nose = {
		{ 0, -0.9, -28 },
		{ -9, -0.9, -17 },
		{ -9, -0.9, -3.4 },
		{ -7.4, -0.9, -3.4 },
	},
	Tail = {
		{ 0, -0.9, 28 },
		{ -9, -0.9, 17 },
		{ -9, -0.9, -3.4 },
		{ -7.4, -0.9, -3.4 },
	},
	LeftWing = {
		{ -24, -0.9, 4 },
		{ -9, -0.9, 4 },
		{ -9, -0.9, -3.4 },
		{ -7.4, -0.9, -3.4 },
	},
	RightWing = {
		{ 24, -0.9, 4 },
		{ 10, -0.9, -17 },
		{ -9, -0.9, -17 },
		{ -9, -0.9, -3.4 },
		{ -7.4, -0.9, -3.4 },
	},
}
JetVisualSpec.ParkedCollisionEnvelope = { 6.2, 3.6, 24 }
JetVisualSpec.ParkedCollisionEnvelopeOffset = { 0, 0, 0 }
JetVisualSpec.CollisionEnvelope = { 36, 10.4, 44 }
JetVisualSpec.CollisionEnvelopeOffset = { 0, 2.34, 0 }
JetVisualSpec.GroundClearance = 3.8
JetVisualSpec.MuzzleOffset = { 1.9, -0.35, -22 }
JetVisualSpec.TakeoffSpeed = 122
JetVisualSpec.AutoLiftRate = 42
JetVisualSpec.GroundAccelerationResponse = 2.4
JetVisualSpec.GroundBrakeResponse = 4
JetVisualSpec.TakeoffPitch = 0.12
JetVisualSpec.TakeoffClearancePolicyVersion = 1
JetVisualSpec.MinimumTakeoffSweepClearance = 0.75
JetVisualSpec.GearHideAltitude = 28
JetVisualSpec.GearHideSpeed = 132
JetVisualSpec.ControlSurfacePolicyVersion = 1
JetVisualSpec.ControlSurfaceMode = "SERVER_INPUT_SMOOTHED_FAIL_NEUTRAL"
JetVisualSpec.ControlSurfaceNames = {
	Left = "LeftElevon",
	Right = "RightElevon",
}
JetVisualSpec.ControlSurfaceCount = 2
JetVisualSpec.MaximumElevonDeflectionDegrees = 18
JetVisualSpec.ElevonPitchWeight = 0.65
JetVisualSpec.ElevonResponsePerSecond = 9
JetVisualSpec.ControlSurfaceMaximumStepSeconds = 0.1
JetVisualSpec.PartBudget = {
	Minimum = 88,
	Maximum = 162,
	MaximumCollidable = 1,
	FactionTintMinimum = 36,
	FactionTintMaximum = 37,
	LandingGearParts = 6,
	EngineNozzles = 2,
	BoardingParts = 8,
	WedgeParts = 30,
	WingFenceParts = 2,
	TailActuatorParts = 2,
	EngineHeatShieldParts = 2,
	CockpitDetailParts = 10,
	ExternalStoreParts = 10,
	EngineDetailParts = 14,
	SurfaceDetailParts = 13,
	GearDoorParts = 4,
	CanopyFrameParts = 6,
	FactionPanelParts = 28,
	FineDetailParts = 24,
}
JetVisualSpec.FineDetailNames = {
	"NoseRadarBand",
	"LeftNoseSensorPanel",
	"RightNoseSensorPanel",
	"LeftIntakeSplitter",
	"RightIntakeSplitter",
	"LeftIntakeGuideGlow",
	"RightIntakeGuideGlow",
	"LeftNozzleInnerRing",
	"RightNozzleInnerRing",
	"LeftNozzleInnerPetal",
	"RightNozzleInnerPetal",
	"LeftDorsalFormationStrip",
	"RightDorsalFormationStrip",
	"CockpitControlStick",
	"SeatHarnessDisplay",
	"CanopyTopSpine",
	"LeftCockpitSideConsole",
	"RightCockpitSideConsole",
	"LeftCockpitSideConsoleGlow",
	"RightCockpitSideConsoleGlow",
	"LeftWingInspectionPanel",
	"RightWingInspectionPanel",
	"LeftTailIFFGlow",
	"RightTailIFFGlow",
}

local function isFiniteNumber(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function isValidOffset(offset: { number }): boolean
	return #offset == 3
		and isFiniteNumber(offset[1])
		and isFiniteNumber(offset[2])
		and isFiniteNumber(offset[3])
end

function JetVisualSpec.isBoardingPointOutsideExpandedProxy(offset: { number }): boolean
	if not isValidOffset(offset) then
		return false
	end
	for _, axis in { 1, 3 } do
		local delta = math.abs(offset[axis] - JetVisualSpec.ParkedCollisionEnvelopeOffset[axis])
		local expandedHalfSize = JetVisualSpec.ParkedCollisionEnvelope[axis] * 0.5
			+ JetVisualSpec.BoardingCharacterRadius
		if delta > expandedHalfSize then
			return true
		end
	end
	return false
end

function JetVisualSpec.isBoardingSegmentClear(startOffset: { number }, endOffset: { number }): boolean
	if not isValidOffset(startOffset) or not isValidOffset(endOffset) then
		return false
	end
	local minimumT = 0
	local maximumT = 1
	for _, axis in { 1, 3 } do
		local minimum = JetVisualSpec.ParkedCollisionEnvelopeOffset[axis]
			- JetVisualSpec.ParkedCollisionEnvelope[axis] * 0.5
			- JetVisualSpec.BoardingCharacterRadius
		local maximum = JetVisualSpec.ParkedCollisionEnvelopeOffset[axis]
			+ JetVisualSpec.ParkedCollisionEnvelope[axis] * 0.5
			+ JetVisualSpec.BoardingCharacterRadius
		local startValue = startOffset[axis]
		local delta = endOffset[axis] - startValue
		if math.abs(delta) <= 1e-6 then
			if startValue < minimum or startValue > maximum then
				return true
			end
		else
			local first = (minimum - startValue) / delta
			local second = (maximum - startValue) / delta
			if first > second then
				first, second = second, first
			end
			minimumT = math.max(minimumT, first)
			maximumT = math.min(maximumT, second)
			if minimumT > maximumT then
				return true
			end
		end
	end
	return false
end

function JetVisualSpec.validateBoardingRoute(route: { { number } }): (boolean, string)
	if #route < 2 then
		return false, "TOO_SHORT"
	end
	for index, point in route do
		if not JetVisualSpec.isBoardingPointOutsideExpandedProxy(point) then
			return false, "POINT_BLOCKED_" .. tostring(index)
		end
		if index > 1 and not JetVisualSpec.isBoardingSegmentClear(route[index - 1], point) then
			return false, "SEGMENT_BLOCKED_" .. tostring(index - 1)
		end
	end
	local finalPoint = route[#route]
	for axis = 1, 3 do
		if math.abs(finalPoint[axis] - JetVisualSpec.BoardingApproachOffset[axis]) > 0.001 then
			return false, "APPROACH_MISMATCH"
		end
	end
	return true, "OK"
end

function JetVisualSpec.stepControlSurfaces(
	currentLeftDegrees: number,
	currentRightDegrees: number,
	steerInput: number,
	pitchInput: number,
	deltaTime: number
): (number, number, number, number, string)
	if not isFiniteNumber(currentLeftDegrees)
		or not isFiniteNumber(currentRightDegrees)
		or not isFiniteNumber(steerInput)
		or not isFiniteNumber(pitchInput)
		or not isFiniteNumber(deltaTime)
	then
		return 0, 0, 0, 0, "INVALID_INPUT"
	end

	local maximum = JetVisualSpec.MaximumElevonDeflectionDegrees
	local safeLeft = math.clamp(currentLeftDegrees, -maximum, maximum)
	local safeRight = math.clamp(currentRightDegrees, -maximum, maximum)
	local steer = math.clamp(steerInput, -1, 1)
	local pitch = math.clamp(pitchInput, -1, 1) * JetVisualSpec.ElevonPitchWeight
	local targetLeft = math.clamp((pitch + steer) * maximum, -maximum, maximum)
	local targetRight = math.clamp((pitch - steer) * maximum, -maximum, maximum)
	local step = math.clamp(deltaTime, 0, JetVisualSpec.ControlSurfaceMaximumStepSeconds)
	local alpha = 1 - math.exp(-JetVisualSpec.ElevonResponsePerSecond * step)
	local nextLeft = safeLeft + (targetLeft - safeLeft) * alpha
	local nextRight = safeRight + (targetRight - safeRight) * alpha
	if math.abs(nextLeft) < 1e-6 then nextLeft = 0 end
	if math.abs(nextRight) < 1e-6 then nextRight = 0 end
	return nextLeft, nextRight, targetLeft, targetRight, "OK"
end

function JetVisualSpec.stepGroundMotion(
	currentSpeed: number,
	throttle: number,
	altitude: number,
	runwayY: number,
	maxSpeed: number,
	deltaTime: number
): (number, number, number, string)
	local step = math.clamp(deltaTime, 0, 0.1)
	local targetSpeed = if throttle > 0 then maxSpeed * math.clamp(throttle, 0, 1) else 0
	local response = if throttle < 0 then JetVisualSpec.GroundBrakeResponse else JetVisualSpec.GroundAccelerationResponse
	local nextSpeed = currentSpeed + (targetSpeed - currentSpeed) * math.min(1, step * response)
	if nextSpeed < 0.05 then
		nextSpeed = 0
	end
	local liftAlpha = math.clamp((nextSpeed - JetVisualSpec.TakeoffSpeed) / math.max(1, maxSpeed - JetVisualSpec.TakeoffSpeed), 0, 1)
	local verticalSpeed = liftAlpha * JetVisualSpec.AutoLiftRate
	if liftAlpha == 0 and altitude > runwayY then
		verticalSpeed = -JetVisualSpec.AutoLiftRate * 0.45
	end
	local intendedY = math.max(runwayY, altitude + verticalSpeed * step)
	local flightState = if nextSpeed >= JetVisualSpec.TakeoffSpeed or intendedY > runwayY + 0.05
		then "Takeoff"
		else "Grounded"
	return nextSpeed, intendedY, liftAlpha, flightState
end

function JetVisualSpec.NextCameraMode(mode: any): string
	return if mode == "CHASE" then "COCKPIT" else "CHASE"
end

local parts: { PartSpec } = {}

local function add(name: string, size: { number }, position: { number }, rotation: { number }?, options: Options?)
	local settings = (options or {}) :: Options
	local canCollide: boolean = if settings.CanCollide == nil then false else settings.CanCollide
	local canQuery: boolean = if settings.CanQuery == nil then true else settings.CanQuery
	local castShadow: boolean = if settings.CastShadow == nil then size[1] >= 1 and size[2] >= 1 and size[3] >= 1 else settings.CastShadow
	local factionTint: boolean = if settings.FactionTint == nil then false else settings.FactionTint
	table.insert(parts, {
		Name = name,
		Size = size,
		Position = position,
		Rotation = rotation or { 0, 0, 0 },
		Color = settings.Color or "Airframe",
		Material = settings.Material or "Metal",
		Role = settings.Role or "Detail",
		CanCollide = canCollide,
		CanQuery = canQuery,
		CastShadow = castShadow,
		Transparency = settings.Transparency or 0,
		Shape = settings.Shape or "Block",
		FactionTint = factionTint,
	})
end

add("Fuselage", { 5.4, 3.2, 24 }, { 0, 0, 0 }, nil, {
	Color = "AirframeDark",
	Role = "Root",
	CanQuery = false,
	CastShadow = false,
	Transparency = 1,
})
add("FuselageSkin", { 24, 2.5, 5.3 }, { 0, 0, 0 }, { 0, 90, 0 }, {
	Role = "Airframe",
	Shape = "Cylinder",
})
add("ParkedCollisionProxy", JetVisualSpec.ParkedCollisionEnvelope, JetVisualSpec.ParkedCollisionEnvelopeOffset, nil, {
	Color = "AirframeDark",
	Role = "CollisionProxy",
	CanCollide = true,
	CanQuery = false,
	CastShadow = false,
	Transparency = 1,
})
add("ForwardFuselage", { 9, 2.35, 4.6 }, { 0, -0.05, -13.6 }, { 0, 90, 0 }, {
	Role = "Airframe",
	Shape = "Cylinder",
})
for sideIndex, side in { -1, 1 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(sideName .. "NoseUpperChine", { 2.2, 1.25, 8.5 }, { side * 1.55, 0.72, -14 }, {
		0,
		0,
		if side < 0 then 180 else 0,
	}, { Color = "Airframe", Role = "Airframe", Shape = "Wedge" })
	add(sideName .. "NoseLowerChine", { 2.1, 1.05, 8.1 }, { side * 1.48, -0.78, -14.2 }, {
		180,
		0,
		if side < 0 then 180 else 0,
	}, { Color = "AirframeDark", Role = "Airframe", Shape = "Wedge" })
end
add("NoseCone", { 3.6, 2.35, 2.35 }, { 0, -0.05, -19.5 }, { 0, 90, 0 }, { Color = "AirframeDark", Role = "Airframe", Shape = "Cylinder" })
add("NoseRadarBand", { 0.25, 2.55, 2.55 }, { 0, -0.05, -18.55 }, { 0, 90, 0 }, {
	Color = "Gunmetal",
	Role = "SurfaceDetail",
	Shape = "Cylinder",
	CanQuery = false,
	CastShadow = false,
})
for sideIndex, side in { -1, 1 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(sideName .. "NoseSensorPanel", { 0.18, 0.9, 2.2 }, { side * 1.93, 0.42, -16.55 }, {
		0,
		0,
		if side < 0 then -11 else 11,
	}, {
		Color = "Intake",
		Material = "Neon",
		Role = "SurfaceDetail",
		Shape = "Wedge",
		CanQuery = false,
		CastShadow = false,
	})
end
add("RearFuselage", { 8, 2.8, 5.6 }, { 0, 0.1, 13.3 }, { 0, 90, 0 }, {
	Color = "AirframeDark",
	Role = "Airframe",
	Shape = "Cylinder",
})
add("DorsalSpine", { 2, 1, 17 }, { 0, 2, 2.5 }, nil, { Color = "AirframeDark", Role = "Airframe" })
add("LeftFuselagePanel", { 0.14, 0.95, 7.5 }, { -2.72, 0.48, 4 }, { 0, 0, -8 }, {
	Color = "AirframeDark",
	Role = "SurfaceDetail",
	CanQuery = false,
	CastShadow = false,
})
add("RightFuselagePanel", { 0.14, 0.95, 7.5 }, { 2.72, 0.48, 4 }, { 0, 0, 8 }, {
	Color = "AirframeDark",
	Role = "SurfaceDetail",
	CanQuery = false,
	CastShadow = false,
})
add("CockpitTub", { 3.5, 1.2, 6.5 }, { 0, 1.15, -2.4 }, nil, { Color = "Cockpit", Role = "Cockpit" })
add("Canopy", { 3.8, 2.25, 6.2 }, { 0, 2.5, -2.5 }, { -4, 0, 0 }, {
	Color = "Canopy",
	Material = "Glass",
	Role = "Canopy",
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.32,
})
add("CanopyForwardFairing", { 3.65, 1.05, 2.4 }, { 0, 1.75, -6.6 }, { 0, 180, 0 }, {
	Color = "Airframe",
	Role = "CanopyFrame",
	Shape = "Wedge",
	CanQuery = false,
	CastShadow = false,
})
add("CanopyRearFairing", { 3.6, 1.1, 2.1 }, { 0, 1.72, 1 }, nil, {
	Color = "AirframeDark",
	Role = "CanopyFrame",
	Shape = "Wedge",
	CanQuery = false,
	CastShadow = false,
})
add("CanopyLeftFrame", { 0.22, 0.3, 6.3 }, { -1.78, 2.45, -2.5 }, { -4, 0, 0 }, { Color = "AirframeDark", Role = "CanopyFrame", CanQuery = false, CastShadow = false })
add("CanopyRightFrame", { 0.22, 0.3, 6.3 }, { 1.78, 2.45, -2.5 }, { -4, 0, 0 }, { Color = "AirframeDark", Role = "CanopyFrame", CanQuery = false, CastShadow = false })
add("CanopyCenterFrame", { 3.6, 0.25, 0.28 }, { 0, 3.3, -3.6 }, nil, { Color = "AirframeDark", Role = "CanopyFrame", CanQuery = false, CastShadow = false })
add("CanopyBowFrame", { 3.45, 0.22, 0.3 }, { 0, 2.95, -5.15 }, { -6, 0, 0 }, {
	Color = "AirframeDark",
	Role = "CanopyFrame",
	CanQuery = false,
	CastShadow = false,
})
add("CanopyLeftSillAccent", { 0.16, 0.18, 5.4 }, { -1.92, 1.78, -2.7 }, { -4, 0, 0 }, {
	Color = "Team",
	Material = "Neon",
	Role = "FactionPanel",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("CanopyRightSillAccent", { 0.16, 0.18, 5.4 }, { 1.92, 1.78, -2.7 }, { -4, 0, 0 }, {
	Color = "Team",
	Material = "Neon",
	Role = "FactionPanel",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("LeftCockpitDisplay", { 0.95, 0.12, 0.62 }, { -0.72, 2.03, -4.25 }, { -18, 0, 0 }, {
	Color = "Canopy",
	Material = "Neon",
	Role = "CockpitDetail",
	CanQuery = false,
	CastShadow = false,
})
add("RightCockpitDisplay", { 0.95, 0.12, 0.62 }, { 0.72, 2.03, -4.25 }, { -18, 0, 0 }, {
	Color = "Canopy",
	Material = "Neon",
	Role = "CockpitDetail",
	CanQuery = false,
	CastShadow = false,
})
for sideIndex, side in { -1, 1 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(sideName .. "CockpitSideConsole", { 0.65, 0.18, 3.2 }, { side * 1.25, 1.9, -2.7 }, { -6, 0, side * 10 }, {
		Color = "Gunmetal",
		Role = "CockpitDetail",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "CockpitSideConsoleGlow", { 0.46, 0.08, 2.2 }, { side * 1.27, 2.03, -2.7 }, { -6, 0, side * 10 }, {
		Color = "Canopy",
		Material = "Neon",
		Role = "CockpitDetail",
		CanQuery = false,
		CastShadow = false,
	})
end

for sideIndex, x in { -3.25, 3.25 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(sideName .. "Intake", { 2, 2.4, 4.4 }, { x, -0.1, -5 }, { 0, if x < 0 then -7 else 7, 0 }, { Color = "AirframeDark", Role = "Intake" })
	add(sideName .. "IntakeLip", { 2.2, 2.6, 0.45 }, { x, -0.1, -7.3 }, nil, { Color = "Intake", Role = "Intake", CanQuery = false, CastShadow = false })
	add(sideName .. "IntakeWarningStripe", { 2.3, 0.16, 0.34 }, { x, 1.18, -7.55 }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "FactionPanel",
		CanQuery = false,
		CastShadow = false,
		FactionTint = true,
	})
	add(sideName .. "IntakeRamp", { 1.75, 0.55, 3.4 }, { x, 0.72, -5.1 }, {
		0,
		if x < 0 then -7 else 7,
		if x < 0 then 180 else 0,
	}, { Color = "Intake", Role = "IntakeDetail", Shape = "Wedge", CanQuery = false, CastShadow = false })
	add(sideName .. "IntakeSplitter", { 0.22, 2.05, 1.8 }, { x, -0.05, -6.25 }, {
		0,
		if x < 0 then -7 else 7,
		if x < 0 then 180 else 0,
	}, {
		Color = "Gunmetal",
		Role = "IntakeDetail",
		Shape = "Wedge",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "IntakeGuideGlow", { 0.16, 1.75, 2.4 }, {
		x + (if x < 0 then 0.72 else -0.72),
		0,
		-5.95,
	}, {
		0,
		if x < 0 then -7 else 7,
		0,
	}, {
		Color = "Intake",
		Material = "Neon",
		Role = "IntakeDetail",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "EngineNacelle", { 10.2, 2.75, 2.75 }, { x * 0.8, -0.25, 8.8 }, { 0, 90, 0 }, { Color = "AirframeDark", Role = "Engine", Shape = "Cylinder" })
	add(sideName .. "EngineNozzle", { 2, 2.45, 2.45 }, { x * 0.8, -0.25, 15 }, { 0, 90, 0 }, { Color = "Engine", Role = "EngineNozzle", Shape = "Cylinder" })
	add(sideName .. "NozzleRing", { 0.46, 2.85, 2.85 }, { x * 0.8, -0.25, 14.45 }, { 0, 90, 0 }, {
		Color = "Gunmetal",
		Role = "EngineDetail",
		Shape = "Cylinder",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "AfterburnerCore", { 0.62, 1.25, 1.25 }, { x * 0.8, -0.25, 15.85 }, { 0, 90, 0 }, {
		Color = "Afterburner",
		Material = "Neon",
		Role = "EngineDetail",
		Shape = "Cylinder",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "NozzleInnerRing", { 0.24, 1.72, 1.72 }, { x * 0.8, -0.25, 15.62 }, { 0, 90, 0 }, {
		Color = "Afterburner",
		Material = "Neon",
		Role = "EngineDetail",
		Shape = "Cylinder",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "NozzleInnerPetal", { 0.18, 1.55, 1.05 }, { x * 0.8, 0.42, 15.55 }, {
		8,
		0,
		0,
	}, {
		Color = "Gunmetal",
		Role = "EngineDetail",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "NozzlePetalUpper", { 1.55, 0.18, 1.35 }, { x * 0.8, 0.88, 15.15 }, { 8, 0, 0 }, {
		Color = "Gunmetal",
		Role = "EngineDetail",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "NozzlePetalLower", { 1.55, 0.18, 1.35 }, { x * 0.8, -1.38, 15.15 }, { -8, 0, 0 }, {
		Color = "Gunmetal",
		Role = "EngineDetail",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "NozzlePetalOuter", { 0.18, 1.35, 1.55 }, {
		x * 0.8 + (if x < 0 then -1.12 else 1.12),
		-0.25,
		15.15,
	}, {
		0,
		0,
		if x < 0 then -8 else 8,
	}, {
		Color = "Gunmetal",
		Role = "EngineDetail",
		CanQuery = false,
		CastShadow = false,
	})
end

for sideIndex, side in { -1, 1 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(sideName .. "InnerWing", { 12, 0.48, 7.2 }, { side * 7.2, 0.15, 1.8 }, {
		0,
		-side * 13,
		if side < 0 then 180 else 0,
	}, { Role = "Wing", Shape = "CornerWedge" })
	add(sideName .. "WingRootFairing", { 4.4, 0.72, 6.4 }, { side * 3.75, 0.48, 0.5 }, {
		0,
		-side * 10,
		if side < 0 then 180 else 0,
	}, { Color = "Airframe", Role = "Wing", Shape = "Wedge" })
	add(sideName .. "OuterWing", { 5.4, 0.38, 4.4 }, { side * 14.2, 0.08, 4.2 }, {
		0,
		-side * 24,
		if side < 0 then 180 else 0,
	}, { Color = "AirframeDark", Role = "Wing", Shape = "CornerWedge" })
	add(sideName .. "WingTipCap", { 2.4, 0.42, 2.4 }, { side * 16, 0.08, 5.1 }, {
		0,
		-side * 30,
		if side < 0 then 180 else 0,
	}, { Color = "AirframeDark", Role = "Wing", Shape = "CornerWedge" })
	add(sideName .. "LeadingEdge", { 8.2, 0.14, 0.38 }, { side * 8.2, 0.48, -1.4 }, { 0, -side * 13, 0 }, { Color = "AirframeDark", Role = "WingDetail", CanQuery = false, CastShadow = false })
	add(sideName .. "Elevon", { 6.4, 0.18, 1.4 }, { side * 8.2, -0.18, 5.1 }, { 0, -side * 13, 0 }, { Color = "AirframeDark", Role = "ControlSurface", CanQuery = false, CastShadow = false })
	add(sideName .. "WingIFF", { 4.8, 0.16, 0.7 }, { side * 11, 0.48, 2.8 }, { 0, -side * 18, 0 }, { Color = "Team", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
	add(sideName .. "WingChevron", { 5.2, 0.14, 0.52 }, { side * 10.6, 0.53, 4.15 }, {
		0,
		-side * 18,
		0,
	}, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
	add(sideName .. "WingtipStripe", { 2.4, 0.16, 0.7 }, { side * 15.5, 0.36, 5 }, {
		0,
		-side * 28,
		0,
	}, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
	add(sideName .. "HardpointInner", { 0.7, 0.8, 2.2 }, { side * 6.2, -0.7, 3 }, nil, { Color = "AirframeDark", Role = "Hardpoint", CanQuery = false, CastShadow = false })
	add(sideName .. "HardpointOuter", { 0.7, 0.65, 1.8 }, { side * 11.2, -0.55, 4.3 }, nil, { Color = "AirframeDark", Role = "Hardpoint", CanQuery = false, CastShadow = false })
	add(sideName .. "AAMBody", { 5.2, 0.58, 0.58 }, { side * 11.2, -1, 2 }, { 0, 90, 0 }, {
		Color = "Gunmetal",
		Role = "ExternalStore",
		Shape = "Cylinder",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "AAMIdentityBand", { 0.36, 0.72, 0.72 }, { side * 11.2, -1, 0.35 }, { 0, 90, 0 }, {
		Color = "Team",
		Material = "Neon",
		Role = "FactionPanel",
		Shape = "Cylinder",
		CanQuery = false,
		CastShadow = false,
		FactionTint = true,
	})
	add(sideName .. "AAMNoseUpper", { 0.58, 0.29, 1.2 }, { side * 11.2, -0.855, -1.2 }, nil, {
		Color = "Gunmetal",
		Role = "ExternalStore",
		Shape = "Wedge",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "AAMNoseLower", { 0.58, 0.29, 1.2 }, { side * 11.2, -1.145, -1.2 }, { 180, 0, 0 }, {
		Color = "Gunmetal",
		Role = "ExternalStore",
		Shape = "Wedge",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "AAMTopFin", { 0.12, 0.72, 1 }, { side * 11.2, -0.64, 4.05 }, nil, {
		Color = "AirframeDark",
		Role = "ExternalStore",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "AAMSideFin", { 0.72, 0.12, 1 }, { side * 11.2, -1, 4.05 }, nil, {
		Color = "AirframeDark",
		Role = "ExternalStore",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "HorizontalTail", { 6.2, 0.38, 4.2 }, { side * 4.5, 0.8, 14 }, {
		0,
		-side * 19,
		if side < 0 then 180 else 0,
	}, { Role = "Tail", Shape = "CornerWedge" })
	add(sideName .. "TailFin", { 0.65, 5, 4.5 }, { side * 1.75, 3.15, 13.8 }, {
		0,
		0,
		-side * 13,
	}, { Color = "AirframeDark", Role = "Tail", Shape = "Wedge" })
	add(sideName .. "TailIFF", { 0.18, 2.5, 1.8 }, { side * 2.02, 3.45, 13.6 }, { 0, 0, -side * 13 }, { Color = "Team", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
	add(sideName .. "TailIFFGlow", { 0.12, 1.8, 0.3 }, { side * 2.24, 3.6, 13.6 }, { 0, 0, -side * 13 }, {
		Color = "Team",
		Material = "Neon",
		Role = "FactionPanel",
		CanQuery = false,
		CastShadow = false,
		FactionTint = true,
	})
	add(sideName .. "TailTipPanel", { 0.2, 1.2, 1.4 }, { side * 2.2, 5.15, 14.1 }, { 0, 0, -side * 13 }, {
		Color = "Team",
		Material = "Neon",
		Role = "FactionPanel",
		CanQuery = false,
		CastShadow = false,
		FactionTint = true,
	})
	add(sideName .. "VentralFin", { 0.5, 2.35, 3.1 }, { side * 1.45, -1.55, 13.6 }, {
		0,
		0,
		-side * 12,
	}, { Color = "AirframeDark", Role = "Tail", Shape = "Wedge" })
end

add("LeftFuselageStripe", { 0.18, 0.7, 5.4 }, { -2.78, 0.75, 4 }, nil, { Color = "Team", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add("RightFuselageStripe", { 0.18, 0.7, 5.4 }, { 2.78, 0.75, 4 }, nil, { Color = "Team", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add("LeftFuselageChevron", { 0.16, 1.15, 4.2 }, { -2.48, 0.82, -10.8 }, { 0, 0, -12 }, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add("RightFuselageChevron", { 0.16, 1.15, 4.2 }, { 2.48, 0.82, -10.8 }, { 0, 0, 12 }, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add("LeftNoseCrest", { 0.16, 0.9, 2.8 }, { -2.5, 1, -8.35 }, { 0, 0, -12 }, {
	Color = "Team",
	Material = "Neon",
	Role = "FactionPanel",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("RightNoseCrest", { 0.16, 0.9, 2.8 }, { 2.5, 1, -8.35 }, { 0, 0, 12 }, {
	Color = "Team",
	Material = "Neon",
	Role = "FactionPanel",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("DorsalIFF", { 1.3, 0.35, 1.3 }, { 0, 2.65, 7.2 }, nil, { Color = "Team", Material = "Neon", Role = "FactionPanel", CanQuery = false, CastShadow = false, FactionTint = true })
add("LeftDorsalFormationStrip", { 0.16, 0.12, 5.8 }, { -0.76, 2.57, 0.6 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "FactionPanel",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("RightDorsalFormationStrip", { 0.16, 0.12, 5.8 }, { 0.76, 2.57, 0.6 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "FactionPanel",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("LeftNosePanelLine", { 0.14, 0.42, 5.8 }, { -2.34, 0.18, -13.1 }, { 0, 0, -10 }, {
	Color = "Gunmetal",
	Role = "SurfaceDetail",
	CanQuery = false,
	CastShadow = false,
})
add("RightNosePanelLine", { 0.14, 0.42, 5.8 }, { 2.34, 0.18, -13.1 }, { 0, 0, 10 }, {
	Color = "Gunmetal",
	Role = "SurfaceDetail",
	CanQuery = false,
	CastShadow = false,
})
add("LeftDorsalPanelLine", { 0.14, 0.28, 6.6 }, { -0.92, 2.35, 5 }, nil, {
	Color = "AirframeDark",
	Role = "SurfaceDetail",
	CanQuery = false,
	CastShadow = false,
})
add("RightDorsalPanelLine", { 0.14, 0.28, 6.6 }, { 0.92, 2.35, 5 }, nil, {
	Color = "AirframeDark",
	Role = "SurfaceDetail",
	CanQuery = false,
	CastShadow = false,
})
add("LeftDorsalAccessPanel", { 0.72, 0.12, 3.2 }, { -0.88, 2.46, 4.7 }, { 0, -4, 0 }, {
	Color = "Gunmetal",
	Role = "SurfaceDetail",
	CanQuery = false,
	CastShadow = false,
})
add("RightDorsalAccessPanel", { 0.72, 0.12, 3.2 }, { 0.88, 2.46, 4.7 }, { 0, 4, 0 }, {
	Color = "Gunmetal",
	Role = "SurfaceDetail",
	CanQuery = false,
	CastShadow = false,
})
for sideIndex, side in { -1, 1 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(sideName .. "WingInspectionPanel", { 2.4, 0.1, 1.2 }, { side * 8.2, 0.75, 1.4 }, { 0, side * 8, 0 }, {
		Color = "Gunmetal",
		Role = "SurfaceDetail",
		CanQuery = false,
		CastShadow = false,
	})
end
add("BoardingStep", { 4.8, 0.18, 1.4 }, { -5.2, -0.9, -3.4 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "BoardingStep",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("BoardingHandhold", { 0.18, 1.8, 1.8 }, { -3.35, 0.25, -3.25 }, { 0, 0, -12 }, {
	Color = "Team",
	Material = "Neon",
	Role = "BoardingGuide",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("BoardingLadderForwardRail", { 0.18, 2.4, 0.18 }, { -4.72, 0.05, -4.05 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "BoardingGuide",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
add("BoardingLadderAftRail", { 0.18, 2.4, 0.18 }, { -4.72, 0.05, -2.75 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "BoardingGuide",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})
for rungIndex, y in { -0.72, 0, 0.72 } do
	add("BoardingLadderRung" .. tostring(rungIndex), { 0.18, 0.16, 1.3 }, { -4.72, y, -3.4 }, nil, {
		Color = "Team",
		Material = "Neon",
		Role = "BoardingGuide",
		CanQuery = false,
		CastShadow = false,
		FactionTint = true,
	})
end
add("BoardingBeacon", { 0.36, 1.8, 0.36 }, { -6.9, 0, -3.4 }, nil, {
	Color = "Team",
	Material = "Neon",
	Role = "BoardingGuide",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})

for sideIndex, side in { -1, 1 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(sideName .. "WingFence", { 0.18, 0.85, 2.6 }, { side * 9.4, 0.72, 2.5 }, { 0, -side * 16, -side * 3 }, {
		Color = "AirframeDark",
		Role = "WingFence",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "TailActuator", { 0.65, 0.55, 2.8 }, { side * 3.4, 1.2, 13.2 }, { 0, -side * 12, 0 }, {
		Color = "AirframeDark",
		Role = "TailActuator",
		CanQuery = false,
		CastShadow = false,
	})
	add(sideName .. "NacelleHeatShield", { 0.18, 1.1, 4.6 }, { side * 2.75, 0.35, 10.5 }, nil, {
		Color = "Engine",
		Role = "EngineHeatShield",
		CanQuery = false,
		CastShadow = false,
	})
end

add("HUDCombinerGlass", { 1.8, 0.85, 0.12 }, { 0, 2.1, -5 }, { -12, 0, 0 }, {
	Color = "Canopy",
	Material = "Glass",
	Role = "CockpitDetail",
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.45,
})
add("EjectionHeadrest", { 1.3, 1.35, 0.75 }, { 0, 1.75, 0.1 }, nil, {
	Color = "Cockpit",
	Role = "CockpitDetail",
	CanQuery = false,
})
add("CockpitControlStick", { 1.05, 0.18, 0.18 }, { 0, 1.72, -3.05 }, { 0, 0, -18 }, {
	Color = "Gunmetal",
	Role = "CockpitDetail",
	Shape = "Cylinder",
	CanQuery = false,
	CastShadow = false,
})
add("SeatHarnessDisplay", { 1.05, 0.14, 1.45 }, { 0, 2.02, -0.05 }, { -12, 0, 0 }, {
	Color = "Canopy",
	Material = "Neon",
	Role = "CockpitDetail",
	CanQuery = false,
	CastShadow = false,
})
add("CanopyTopSpine", { 0.18, 0.18, 4.6 }, { 0, 3.42, -2.35 }, { -4, 0, 0 }, {
	Color = "Team",
	Material = "Neon",
	Role = "FactionPanel",
	CanQuery = false,
	CastShadow = false,
	FactionTint = true,
})

add("CannonHousing", { 1.5, 1.05, 5 }, { 1.9, -0.35, -15.8 }, nil, { Color = "AirframeDark", Role = "Weapon" })
add("CannonBarrel", { 3.8, 0.35, 0.35 }, { 1.9, -0.35, -19.9 }, { 0, 90, 0 }, { Color = "Gunmetal", Role = "Weapon", Shape = "Cylinder" })
add("NoseProbe", { 2.5, 0.18, 0.18 }, { 0, 0.45, -21 }, { 0, 90, 0 }, { Color = "Gunmetal", Role = "Detail", Shape = "Cylinder", CanQuery = false, CastShadow = false })
add("LeftNavLight", { 0.55, 0.22, 0.55 }, { -16.6, 0.18, 5.3 }, nil, { Color = "NavRed", Material = "Neon", Role = "LightDetail", CanQuery = false, CastShadow = false })
add("RightNavLight", { 0.55, 0.22, 0.55 }, { 16.6, 0.18, 5.3 }, nil, { Color = "NavGreen", Material = "Neon", Role = "LightDetail", CanQuery = false, CastShadow = false })
add("TailNavLight", { 0.5, 0.3, 0.35 }, { 0, 1.3, 17.1 }, nil, { Color = "NavWhite", Material = "Neon", Role = "LightDetail", CanQuery = false, CastShadow = false })

add("NoseGearStrut", { 0.45, 3.1, 0.45 }, { 0, -2.25, -8.5 }, nil, { Color = "Gear", Role = "LandingGear", CanQuery = false, CastShadow = false })
add("NoseGearWheel", { 0.55, 1.2, 1.2 }, { 0, -3.1, -8.5 }, nil, { Color = "Wheel", Role = "LandingGear", Shape = "Cylinder", CanQuery = false, CastShadow = false })
add("NoseGearDoorLeft", { 0.62, 0.14, 3.5 }, { -0.5, -1.7, -8.4 }, { 0, 0, -12 }, {
	Color = "AirframeDark",
	Role = "GearDoor",
	CanQuery = false,
	CastShadow = false,
})
add("NoseGearDoorRight", { 0.62, 0.14, 3.5 }, { 0.5, -1.7, -8.4 }, { 0, 0, 12 }, {
	Color = "AirframeDark",
	Role = "GearDoor",
	CanQuery = false,
	CastShadow = false,
})
for sideIndex, x in { -5.2, 5.2 } do
	local sideName = if sideIndex == 1 then "Left" else "Right"
	add(sideName .. "MainGearStrut", { 0.5, 3.2, 0.5 }, { x, -2.18, 4.2 }, { 0, 0, if x < 0 then -8 else 8 }, { Color = "Gear", Role = "LandingGear", CanQuery = false, CastShadow = false })
	add(sideName .. "MainGearWheel", { 0.65, 1.5, 1.5 }, { x * 1.05, -3.05, 4.2 }, nil, { Color = "Wheel", Role = "LandingGear", Shape = "Cylinder", CanQuery = false, CastShadow = false })
end
add("LeftGearDoor", { 1.1, 0.14, 4.3 }, { -2.3, -1.75, 3.8 }, { 0, 0, -18 }, { Color = "AirframeDark", Role = "GearDoor", CanQuery = false, CastShadow = false })
add("RightGearDoor", { 1.1, 0.14, 4.3 }, { 2.3, -1.75, 3.8 }, { 0, 0, 18 }, { Color = "AirframeDark", Role = "GearDoor", CanQuery = false, CastShadow = false })

JetVisualSpec.Parts = parts

return JetVisualSpec
