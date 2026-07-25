--!strict

export type DamageEvent = {
	Valid: boolean,
	Code: string,
	Damaged: boolean,
	Damage: number,
	DamageFraction: number,
	FlashIntensity: number,
}

export type VisualState = {
	Valid: boolean,
	Code: string,
	Active: boolean,
	HealthRatio: number,
	FlashIntensity: number,
	LowHealthIntensity: number,
	EdgeIntensity: number,
}

export type DirectionState = {
	Valid: boolean,
	Code: string,
	Directional: boolean,
	TopScale: number,
	BottomScale: number,
	LeftScale: number,
	RightScale: number,
	DominantEdge: string,
}

export type EdgeState = {
	Valid: boolean,
	Active: boolean,
	Directional: boolean,
	DirectionCode: string,
	DominantEdge: string,
	TopIntensity: number,
	BottomIntensity: number,
	LeftIntensity: number,
	RightIntensity: number,
	MaximumIntensity: number,
}

local InfantryDamageFeedbackSpec = {
	Version = 2,
	Mode = "SERVER_DIRECTION_CLIENT_COSMETIC",
	EdgeFrameCount = 4,
	EdgeDepthScale = 0.16,
	LayerZIndex = 8,
	FlashDurationSeconds = 0.9,
	FlashMinimumDamageFraction = 0.01,
	FlashMaximumDamageFraction = 0.45,
	FlashMinimumIntensity = 0.24,
	FlashMaximumIntensity = 0.74,
	LowHealthThreshold = 0.3,
	LowHealthMinimumIntensity = 0.12,
	LowHealthMaximumIntensity = 0.32,
	LowHealthPulseHz = 1.1,
	LowHealthPulseMinimumScale = 0.72,
	TelemetryIntervalSeconds = 0.1,
	DirectionSignalVersion = 1,
	DirectionSignalMode = "SERVER_TO_TARGET_ONLY",
	DirectionSignalWindowSeconds = 0.75,
	DirectionSourceIdMaximumLength = 48,
	DirectionMinimumHorizontalMagnitude = 0.05,
	DirectionMaximumSourceDistance = 15000,
	DirectionLeakScale = 0.12,
	DirectionBasisMaximumDot = 0.35,
	DirectionAxisCodeThreshold = 0.35,
}

function InfantryDamageFeedbackSpec.IsFiniteNumber(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function InfantryDamageFeedbackSpec.ValidateDirectionSignalFields(
	version: unknown,
	serial: unknown,
	sourceX: unknown,
	sourceY: unknown,
	sourceZ: unknown,
	damage: unknown,
	healthBefore: unknown,
	healthAfter: unknown,
	sourceId: unknown,
	attackerUserId: unknown,
	targetUserId: unknown
): (boolean, string)
	if version ~= InfantryDamageFeedbackSpec.DirectionSignalVersion then
		return false, "VERSION"
	end
	for _, value in {
		serial,
		sourceX,
		sourceY,
		sourceZ,
		damage,
		healthBefore,
		healthAfter,
		attackerUserId,
		targetUserId,
	} do
		if not InfantryDamageFeedbackSpec.IsFiniteNumber(value) then
			return false, "NUMBER"
		end
	end
	local resolvedSerial = serial :: number
	local resolvedDamage = damage :: number
	local before = healthBefore :: number
	local after = healthAfter :: number
	local attackerId = attackerUserId :: number
	local targetId = targetUserId :: number
	if resolvedSerial <= 0 or resolvedSerial ~= math.floor(resolvedSerial) then
		return false, "SERIAL"
	end
	if before <= after
		or after < 0
		or resolvedDamage <= 0
		or math.abs(resolvedDamage - (before - after)) > 0.01
	then
		return false, "DAMAGE"
	end
	if type(sourceId) ~= "string"
		or #sourceId < 1
		or #sourceId > InfantryDamageFeedbackSpec.DirectionSourceIdMaximumLength
	then
		return false, "SOURCE"
	end
	if attackerId <= 0
		or attackerId ~= math.floor(attackerId)
		or targetId <= 0
		or targetId ~= math.floor(targetId)
		or attackerId == targetId
	then
		return false, "PLAYER"
	end
	return true, "VALID"
end

local function invalidDamageEvent(): DamageEvent
	return {
		Valid = false,
		Code = "INVALID",
		Damaged = false,
		Damage = 0,
		DamageFraction = 0,
		FlashIntensity = 0,
	}
end

function InfantryDamageFeedbackSpec.ResolveDamageEvent(
	previousHealth: unknown,
	currentHealth: unknown,
	maxHealth: unknown
): DamageEvent
	if not InfantryDamageFeedbackSpec.IsFiniteNumber(previousHealth)
		or not InfantryDamageFeedbackSpec.IsFiniteNumber(currentHealth)
		or not InfantryDamageFeedbackSpec.IsFiniteNumber(maxHealth)
	then
		return invalidDamageEvent()
	end
	local previous = previousHealth :: number
	local current = currentHealth :: number
	local maximum = maxHealth :: number
	if maximum <= 0
		or previous < 0
		or current < 0
		or previous > maximum
		or current > maximum
	then
		return invalidDamageEvent()
	end
	if current >= previous then
		return {
			Valid = true,
			Code = if current > previous then "HEALED" else "UNCHANGED",
			Damaged = false,
			Damage = 0,
			DamageFraction = 0,
			FlashIntensity = 0,
		}
	end

	local damage = previous - current
	local fraction = math.clamp(damage / maximum, 0, 1)
	local range = InfantryDamageFeedbackSpec.FlashMaximumDamageFraction
		- InfantryDamageFeedbackSpec.FlashMinimumDamageFraction
	local alpha = math.clamp(
		(fraction - InfantryDamageFeedbackSpec.FlashMinimumDamageFraction) / range,
		0,
		1
	)
	local intensity = InfantryDamageFeedbackSpec.FlashMinimumIntensity
		+ (
			InfantryDamageFeedbackSpec.FlashMaximumIntensity
			- InfantryDamageFeedbackSpec.FlashMinimumIntensity
		) * alpha
	return {
		Valid = true,
		Code = "DAMAGED",
		Damaged = true,
		Damage = damage,
		DamageFraction = fraction,
		FlashIntensity = intensity,
	}
end

local function invalidVisualState(): VisualState
	return {
		Valid = false,
		Code = "INVALID",
		Active = false,
		HealthRatio = 0,
		FlashIntensity = 0,
		LowHealthIntensity = 0,
		EdgeIntensity = 0,
	}
end

local function uniformDirection(valid: boolean, code: string): DirectionState
	return {
		Valid = valid,
		Code = code,
		Directional = false,
		TopScale = 1,
		BottomScale = 1,
		LeftScale = 1,
		RightScale = 1,
		DominantEdge = "ALL",
	}
end

function InfantryDamageFeedbackSpec.ResolveDirection(
	playerX: unknown,
	playerZ: unknown,
	sourceX: unknown,
	sourceZ: unknown,
	cameraForwardX: unknown,
	cameraForwardZ: unknown,
	cameraRightX: unknown,
	cameraRightZ: unknown
): DirectionState
	for _, value in {
		playerX,
		playerZ,
		sourceX,
		sourceZ,
		cameraForwardX,
		cameraForwardZ,
		cameraRightX,
		cameraRightZ,
	} do
		if not InfantryDamageFeedbackSpec.IsFiniteNumber(value) then
			return uniformDirection(false, "INVALID_FALLBACK")
		end
	end

	local toSourceX = (sourceX :: number) - (playerX :: number)
	local toSourceZ = (sourceZ :: number) - (playerZ :: number)
	local sourceDistance = math.sqrt(toSourceX * toSourceX + toSourceZ * toSourceZ)
	if sourceDistance < InfantryDamageFeedbackSpec.DirectionMinimumHorizontalMagnitude then
		return uniformDirection(true, "NEAR_FALLBACK")
	end
	if sourceDistance > InfantryDamageFeedbackSpec.DirectionMaximumSourceDistance then
		return uniformDirection(false, "DISTANCE_FALLBACK")
	end

	local forwardX = cameraForwardX :: number
	local forwardZ = cameraForwardZ :: number
	local rightX = cameraRightX :: number
	local rightZ = cameraRightZ :: number
	local forwardMagnitude = math.sqrt(forwardX * forwardX + forwardZ * forwardZ)
	local rightMagnitude = math.sqrt(rightX * rightX + rightZ * rightZ)
	if forwardMagnitude < InfantryDamageFeedbackSpec.DirectionMinimumHorizontalMagnitude
		or rightMagnitude < InfantryDamageFeedbackSpec.DirectionMinimumHorizontalMagnitude
	then
		return uniformDirection(false, "BASIS_FALLBACK")
	end

	forwardX /= forwardMagnitude
	forwardZ /= forwardMagnitude
	rightX /= rightMagnitude
	rightZ /= rightMagnitude
	local basisDot = forwardX * rightX + forwardZ * rightZ
	if math.abs(basisDot) > InfantryDamageFeedbackSpec.DirectionBasisMaximumDot then
		return uniformDirection(false, "BASIS_FALLBACK")
	end

	toSourceX /= sourceDistance
	toSourceZ /= sourceDistance
	local forward = math.clamp(toSourceX * forwardX + toSourceZ * forwardZ, -1, 1)
	local right = math.clamp(toSourceX * rightX + toSourceZ * rightZ, -1, 1)
	local topRaw = math.max(0, forward)
	local bottomRaw = math.max(0, -forward)
	local leftRaw = math.max(0, -right)
	local rightRaw = math.max(0, right)
	local maximum = math.max(topRaw, bottomRaw, leftRaw, rightRaw)
	if maximum <= 0 then
		return uniformDirection(false, "PROJECTION_FALLBACK")
	end

	local leak = InfantryDamageFeedbackSpec.DirectionLeakScale
	local function scale(raw: number): number
		return leak + (1 - leak) * math.clamp(raw / maximum, 0, 1)
	end

	local dominantEdge = "TOP"
	local dominantValue = topRaw
	if bottomRaw > dominantValue then
		dominantEdge = "BOTTOM"
		dominantValue = bottomRaw
	end
	if leftRaw > dominantValue then
		dominantEdge = "LEFT"
		dominantValue = leftRaw
	end
	if rightRaw > dominantValue then
		dominantEdge = "RIGHT"
	end

	local threshold = InfantryDamageFeedbackSpec.DirectionAxisCodeThreshold
	local longitudinal = if forward >= threshold
		then "FRONT"
		else if forward <= -threshold then "BACK" else ""
	local lateral = if right >= threshold
		then "RIGHT"
		else if right <= -threshold then "LEFT" else ""
	local code
	if longitudinal ~= "" and lateral ~= "" then
		code = longitudinal .. "_" .. lateral
	elseif longitudinal ~= "" then
		code = longitudinal
	elseif lateral ~= "" then
		code = lateral
	else
		code = dominantEdge
	end

	return {
		Valid = true,
		Code = code,
		Directional = true,
		TopScale = scale(topRaw),
		BottomScale = scale(bottomRaw),
		LeftScale = scale(leftRaw),
		RightScale = scale(rightRaw),
		DominantEdge = dominantEdge,
	}
end

function InfantryDamageFeedbackSpec.ResolveVisualState(
	health: unknown,
	maxHealth: unknown,
	downed: unknown,
	dead: unknown,
	damageAgeSeconds: unknown,
	peakFlashIntensity: unknown,
	pulseClockSeconds: unknown
): VisualState
	if not InfantryDamageFeedbackSpec.IsFiniteNumber(health)
		or not InfantryDamageFeedbackSpec.IsFiniteNumber(maxHealth)
		or type(downed) ~= "boolean"
		or type(dead) ~= "boolean"
		or not InfantryDamageFeedbackSpec.IsFiniteNumber(damageAgeSeconds)
		or not InfantryDamageFeedbackSpec.IsFiniteNumber(peakFlashIntensity)
		or not InfantryDamageFeedbackSpec.IsFiniteNumber(pulseClockSeconds)
	then
		return invalidVisualState()
	end
	local current = health :: number
	local maximum = maxHealth :: number
	local age = damageAgeSeconds :: number
	local peak = peakFlashIntensity :: number
	local pulseClock = pulseClockSeconds :: number
	if maximum <= 0
		or current < 0
		or current > maximum
		or age < 0
		or peak < 0
		or peak > 1
		or pulseClock < 0
	then
		return invalidVisualState()
	end

	local ratio = math.clamp(current / maximum, 0, 1)
	if dead then
		return {
			Valid = true,
			Code = "DEAD",
			Active = false,
			HealthRatio = ratio,
			FlashIntensity = 0,
			LowHealthIntensity = 0,
			EdgeIntensity = 0,
		}
	end

	local flash = 0
	if peak > 0 and age < InfantryDamageFeedbackSpec.FlashDurationSeconds then
		local remaining = 1 - age / InfantryDamageFeedbackSpec.FlashDurationSeconds
		flash = peak * remaining * remaining
	end

	local lowHealth = 0
	if downed or ratio < InfantryDamageFeedbackSpec.LowHealthThreshold then
		local severity = if downed
			then 1
			else math.clamp(
				(InfantryDamageFeedbackSpec.LowHealthThreshold - ratio)
					/ InfantryDamageFeedbackSpec.LowHealthThreshold,
				0,
				1
			)
		local base = InfantryDamageFeedbackSpec.LowHealthMinimumIntensity
			+ (
				InfantryDamageFeedbackSpec.LowHealthMaximumIntensity
				- InfantryDamageFeedbackSpec.LowHealthMinimumIntensity
			) * severity
		local pulse = (math.sin(
			pulseClock * math.pi * 2 * InfantryDamageFeedbackSpec.LowHealthPulseHz
		) + 1) * 0.5
		local pulseScale = InfantryDamageFeedbackSpec.LowHealthPulseMinimumScale
			+ (1 - InfantryDamageFeedbackSpec.LowHealthPulseMinimumScale) * pulse
		lowHealth = base * pulseScale
	end

	local edge = math.max(flash, lowHealth)
	local code = if downed
		then "DOWNED"
		else if flash >= lowHealth and flash > 0
			then "FLASH"
			else if lowHealth > 0 then "LOW_HEALTH" else "CLEAR"
	return {
		Valid = true,
		Code = code,
		Active = edge > 0,
		HealthRatio = ratio,
		FlashIntensity = flash,
		LowHealthIntensity = lowHealth,
		EdgeIntensity = edge,
	}
end

function InfantryDamageFeedbackSpec.ResolveEdgeState(
	visualState: unknown,
	directionState: unknown
): EdgeState
	if type(visualState) ~= "table" or type(directionState) ~= "table" then
		return {
			Valid = false,
			Active = false,
			Directional = false,
			DirectionCode = "INVALID",
			DominantEdge = "ALL",
			TopIntensity = 0,
			BottomIntensity = 0,
			LeftIntensity = 0,
			RightIntensity = 0,
			MaximumIntensity = 0,
		}
	end
	local visual = visualState :: any
	local direction = directionState :: any
	local function validUnit(value): boolean
		return InfantryDamageFeedbackSpec.IsFiniteNumber(value)
			and value >= 0
			and value <= 1
	end
	if visual.Valid ~= true
		or type(visual.Active) ~= "boolean"
		or not validUnit(visual.FlashIntensity)
		or not validUnit(visual.LowHealthIntensity)
		or not validUnit(direction.TopScale)
		or not validUnit(direction.BottomScale)
		or not validUnit(direction.LeftScale)
		or not validUnit(direction.RightScale)
	then
		return InfantryDamageFeedbackSpec.ResolveEdgeState(nil, nil)
	end
	if not visual.Active then
		return {
			Valid = true,
			Active = false,
			Directional = false,
			DirectionCode = "CLEAR",
			DominantEdge = "ALL",
			TopIntensity = 0,
			BottomIntensity = 0,
			LeftIntensity = 0,
			RightIntensity = 0,
			MaximumIntensity = 0,
		}
	end

	local lowHealth = visual.LowHealthIntensity
	local flash = visual.FlashIntensity
	local top = math.max(lowHealth, flash * direction.TopScale)
	local bottom = math.max(lowHealth, flash * direction.BottomScale)
	local left = math.max(lowHealth, flash * direction.LeftScale)
	local right = math.max(lowHealth, flash * direction.RightScale)
	local maximum = math.max(top, bottom, left, right)
	local directional = direction.Valid == true
		and direction.Directional == true
		and flash > 0
	return {
		Valid = true,
		Active = maximum > 0,
		Directional = directional,
		DirectionCode = if directional and type(direction.Code) == "string"
			then direction.Code
			else "ALL",
		DominantEdge = if directional and type(direction.DominantEdge) == "string"
			then direction.DominantEdge
			else "ALL",
		TopIntensity = top,
		BottomIntensity = bottom,
		LeftIntensity = left,
		RightIntensity = right,
		MaximumIntensity = maximum,
	}
end

return InfantryDamageFeedbackSpec
