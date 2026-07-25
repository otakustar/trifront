--!strict

local WorldGeometrySpec = {}

WorldGeometrySpec.BasePositions = {
	ALPHA = { 0, 0, -620 },
	BRAVO = { -536.936, 0, 310 },
	CHARLIE = { 536.936, 0, 310 },
}

WorldGeometrySpec.Road = {
	Width = 34,
	Thickness = 0.6,
	CenterY = 0.3,
	TopY = 0.6,
}

WorldGeometrySpec.Ground = {
	Thickness = 12,
	Color = { 78, 111, 63 },
	Material = "Grass",
}

WorldGeometrySpec.Map = {
	HalfSize = 850,
	WorldBoundary = 810,
}

return WorldGeometrySpec
