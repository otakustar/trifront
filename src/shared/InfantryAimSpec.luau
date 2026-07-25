--!strict

export type ViewmodelOffset = {
	X: number,
	Y: number,
	Z: number,
}

local profileOffsets: { [string]: ViewmodelOffset } = {
	ASSAULT = { X = -0.82, Y = 0.23, Z = 0.08 },
	SUPPORT = { X = -0.92, Y = 0.39, Z = 0.06 },
	MARKSMAN = { X = -1.00, Y = 0.25, Z = 0.08 },
}

local InfantryAimSpec = {
	Version = 1,
	HipFieldOfView = 70,
	AimFieldOfView = 55,
	TransitionResponse = 13,
	MotionScaleAtAim = 0.30,
	CrosshairScaleAtAim = 0.56,
	CrosshairTransparencyAtAim = 0.22,
	ProfileOrder = { "ASSAULT", "SUPPORT", "MARKSMAN" },
	ProfileOffsets = profileOffsets,
}

local function finiteNumber(value, fallback)
	local number = tonumber(value)
	if not number or number ~= number or math.abs(number) == math.huge then
		return fallback
	end
	return number
end

local function alpha(value)
	return math.clamp(finiteNumber(value, 0), 0, 1)
end

function InfantryAimSpec.IsAllowed(roundActive, infantry, alive, shopOpen, downed, reloading)
	return roundActive == true
		and infantry == true
		and alive == true
		and shopOpen ~= true
		and downed ~= true
		and reloading ~= true
end

function InfantryAimSpec.TargetAlpha(requested, allowed)
	return if requested == true and allowed == true then 1 else 0
end

function InfantryAimSpec.StepAlpha(current, target, deltaTime)
	local currentAlpha = alpha(current)
	local targetAlpha = alpha(target)
	local dt = math.clamp(finiteNumber(deltaTime, 0), 0, 0.1)
	if dt <= 0 then
		return currentAlpha
	end
	local blend = 1 - math.exp(-InfantryAimSpec.TransitionResponse * dt)
	return math.clamp(currentAlpha + (targetAlpha - currentAlpha) * blend, 0, 1)
end

function InfantryAimSpec.ResolveFieldOfView(aimAlpha)
	local amount = alpha(aimAlpha)
	return InfantryAimSpec.HipFieldOfView
		+ (InfantryAimSpec.AimFieldOfView - InfantryAimSpec.HipFieldOfView) * amount
end

function InfantryAimSpec.ResolveMotionScale(aimAlpha)
	local amount = alpha(aimAlpha)
	return 1 + (InfantryAimSpec.MotionScaleAtAim - 1) * amount
end

function InfantryAimSpec.ResolveCrosshair(aimAlpha)
	local amount = alpha(aimAlpha)
	return {
		Scale = 1 + (InfantryAimSpec.CrosshairScaleAtAim - 1) * amount,
		Transparency = InfantryAimSpec.CrosshairTransparencyAtAim * amount,
	}
end

function InfantryAimSpec.ResolveViewmodelOffset(profileId, aimAlpha)
	local offset = if type(profileId) == "string" then InfantryAimSpec.ProfileOffsets[profileId] else nil
	local amount = alpha(aimAlpha)
	if not offset then
		return { X = 0, Y = 0, Z = 0 }
	end
	return {
		X = offset.X * amount,
		Y = offset.Y * amount,
		Z = offset.Z * amount,
	}
end

return InfantryAimSpec
