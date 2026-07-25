--!strict

local ThrowableMath = {}

local function finite(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

function ThrowableMath.damageAtDistance(
	maximumDamage: number,
	minimumDamage: number,
	radius: number,
	distance: number,
	visibility: number
): number
	if not finite(maximumDamage)
		or not finite(minimumDamage)
		or not finite(radius)
		or not finite(distance)
		or not finite(visibility)
		or maximumDamage < 0
		or minimumDamage < 0
		or minimumDamage > maximumDamage
		or radius <= 0
		or distance < 0
		or distance > radius
	then
		return 0
	end
	local falloff = 1 - distance / radius
	local rawDamage = minimumDamage + (maximumDamage - minimumDamage) * falloff
	return rawDamage * math.clamp(visibility, 0, 1)
end

function ThrowableMath.visibleFraction(visibleSamples: number, totalSamples: number): number
	if not finite(visibleSamples)
		or not finite(totalSamples)
		or totalSamples <= 0
		or visibleSamples < 0
	then
		return 0
	end
	return math.clamp(visibleSamples / totalSamples, 0, 1)
end

return ThrowableMath
