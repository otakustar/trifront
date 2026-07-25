--!strict

local TacticalCompassSpec = {
	Version = 1,
	FieldOfViewDegrees = 120,
	TickStepDegrees = 15,
	MajorTickDegrees = 45,
	UpdateIntervalSeconds = 0.05,
	MinWidth = 240,
	MaxWidth = 520,
	Height = 40,
	MarkerEdgePadding = 0.065,
	Cardinals = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" },
}

export type Projection = {
	DeltaDegrees: number,
	XScale: number,
	OffscreenSide: number,
}

export type Tick = {
	BearingDegrees: number,
	DeltaDegrees: number,
	XScale: number,
	Major: boolean,
	Label: string,
}

local function finite(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

function TacticalCompassSpec.NormalizeDegrees(value: number): number
	if not finite(value) then
		return 0
	end
	return (value % 360 + 360) % 360
end

function TacticalCompassSpec.SignedDeltaDegrees(targetDegrees: number, facingDegrees: number): number
	local target = TacticalCompassSpec.NormalizeDegrees(targetDegrees)
	local facing = TacticalCompassSpec.NormalizeDegrees(facingDegrees)
	return (target - facing + 180) % 360 - 180
end

function TacticalCompassSpec.BearingDegrees(fromX: number, fromZ: number, toX: number, toZ: number): number?
	local deltaX = toX - fromX
	local deltaZ = toZ - fromZ
	if not finite(deltaX) or not finite(deltaZ) or deltaX * deltaX + deltaZ * deltaZ <= 1e-8 then
		return nil
	end
	return TacticalCompassSpec.NormalizeDegrees(math.deg(math.atan2(deltaX, -deltaZ)))
end

function TacticalCompassSpec.CardinalLabel(bearingDegrees: number): string
	local normalized = TacticalCompassSpec.NormalizeDegrees(bearingDegrees)
	local index = math.floor((normalized + 22.5) / 45) % #TacticalCompassSpec.Cardinals + 1
	return TacticalCompassSpec.Cardinals[index]
end

function TacticalCompassSpec.FormatHeading(bearingDegrees: number): string
	local normalized = TacticalCompassSpec.NormalizeDegrees(bearingDegrees)
	local rounded = math.floor(normalized + 0.5) % 360
	return string.format("%s  %03d°", TacticalCompassSpec.CardinalLabel(normalized), rounded)
end

function TacticalCompassSpec.ProjectBearing(targetDegrees: number, facingDegrees: number): Projection
	local delta = TacticalCompassSpec.SignedDeltaDegrees(targetDegrees, facingDegrees)
	local halfView = TacticalCompassSpec.FieldOfViewDegrees * 0.5
	local offscreenSide = if delta < -halfView then -1 else if delta > halfView then 1 else 0
	local clampedDelta = math.clamp(delta, -halfView, halfView)
	return {
		DeltaDegrees = delta,
		XScale = 0.5 + clampedDelta / TacticalCompassSpec.FieldOfViewDegrees,
		OffscreenSide = offscreenSide,
	}
end

function TacticalCompassSpec.BuildTicks(facingDegrees: number): { Tick }
	local facing = TacticalCompassSpec.NormalizeDegrees(facingDegrees)
	local halfView = TacticalCompassSpec.FieldOfViewDegrees * 0.5
	local step = TacticalCompassSpec.TickStepDegrees
	local first = math.ceil((facing - halfView) / step) * step
	local last = math.floor((facing + halfView) / step) * step
	local ticks = {}
	local bearing = first
	while bearing <= last + 1e-6 do
		local normalized = TacticalCompassSpec.NormalizeDegrees(bearing)
		local projection = TacticalCompassSpec.ProjectBearing(normalized, facing)
		local rounded = math.floor(normalized + 0.5) % 360
		local major = rounded % TacticalCompassSpec.MajorTickDegrees == 0
		table.insert(ticks, {
			BearingDegrees = normalized,
			DeltaDegrees = projection.DeltaDegrees,
			XScale = projection.XScale,
			Major = major,
			Label = if major then TacticalCompassSpec.CardinalLabel(normalized) else "",
		})
		bearing += step
	end
	return ticks
end

return TacticalCompassSpec
