--!strict

local BattlefieldLayout = {}

BattlefieldLayout.Version = 17
BattlefieldLayout.ApproachGuidanceStyleVersion = 2
BattlefieldLayout.ApproachGuidanceMode = "OVERHEAD_GATE"
BattlefieldLayout.ApproachGuidanceMaterial = "Metal"

export type LightSpec = {
	Brightness: number,
	Range: number,
	Color: string,
	Shadows: boolean,
}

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
	Light: LightSpec?,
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
	Light: LightSpec?,
}

BattlefieldLayout.SectorCopies = 3
BattlefieldLayout.TankLaneHalfWidth = 26
BattlefieldLayout.OpenCenterRadius = 24
BattlefieldLayout.DrivingSurfaceTop = 0.58
BattlefieldLayout.MinimumBaseGeometryGap = 95
BattlefieldLayout.SectorNearZ = -38
BattlefieldLayout.SectorFarZ = -415
BattlefieldLayout.PartBudget = {
	Minimum = 460,
	Maximum = 577,
	MaximumCollidable = 100,
	MaximumQueryable = 120,
	MaximumShadowCasters = 100,
	MaximumLights = 6,
	ExpectedCollidable = 97,
	ExpectedQueryable = 112,
	ExpectedShadowCasters = 91,
	ExpectedLights = 6,
	RelayDetailPartsPerCopy = 7,
	WreckDetailPartsPerWreck = 3,
	ForwardDetailPartsPerSide = 5,
	ApproachAccentPartsPerCopy = 3,
	RoadWearDetailPartsPerCopy = 4,
	BattleDamagePartsPerSide = 8,
	BattleDamageWedgePartsPerSector = 8,
	RelayArchitecturePartsPerCopy = 18,
	RelayArchitectureWedgePartsPerCopy = 3,
	RelayHeroPartsPerCopy = 6,
	ObjectiveHeroPartsPerCopy = 6,
	RoadsideSceneryPartsPerSide = 7,
	RoadsideSceneryWedgePartsPerSector = 6,
	FrontlineSceneryPartsPerSide = 14,
	SurfaceFinishPartsPerCopy = 9,
	GroundBlendPartsPerCopy = 8,
	PerimeterSceneryPartsPerCopy = 8,
}
BattlefieldLayout.RelayDetailNames = {
	"DishFeedArm",
	"DishFeed",
	"LeftDishBrace",
	"RightDishBrace",
	"ServicePanel",
	"StatusDisplay",
	"CableConduit",
}
BattlefieldLayout.ForwardDetailNames = {
	"TrenchDuckboard",
	"TrenchInnerRevetment",
	"TrenchOuterRevetment",
	"BunkerBench",
	"BunkerStatusPanel",
}
BattlefieldLayout.ApproachAccentNames = {
	"RouteArrowStem",
	"RouteArrowLeftWing",
	"RouteArrowRightWing",
}
BattlefieldLayout.RoadWearDetailNames = {
	"LeftNearTrackWear",
	"RightNearTrackWear",
	"LeftFarTrackWear",
	"RightFarTrackWear",
}
BattlefieldLayout.BattleDamageDetailNames = {
	"RuinCap",
	"InnerRuinShard",
	"TrenchSupportForward",
	"TrenchSupportRear",
	"BunkerBlastAwning",
	"BunkerRoofVent",
	"WreckCommanderHatch",
	"CraterBrokenRim",
}
BattlefieldLayout.RelayArchitectureDetailNames = {
	"DishBacking",
	"DishRimTop",
	"DishRimBottom",
	"DishRimLeft",
	"DishRimRight",
	"DishHub",
	"DishRibLeft",
	"DishRibRight",
	"DishPivotLeft",
	"DishPivotRight",
	"MastJunctionBox",
	"ControlRoofInner",
	"ControlRoofOuter",
	"ControlCanopy",
	"ControlRoofVent",
	"MastCollar",
	"MastBraceLeft",
	"MastBraceRight",
}
BattlefieldLayout.RelayHeroDetailNames = {
	"PowerRing",
	"MastLightStripInner",
	"MastLightStripOuter",
	"DishMechanicalSpine",
	"DishGlowSpine",
	"RearControlWindow",
}
BattlefieldLayout.ObjectiveHeroDetailNames = {
	"ObjectiveSupplyRack",
	"ObjectiveSupplyCellLeft",
	"ObjectiveSupplyCellRight",
	"ObjectiveMarkerFrame",
	"ObjectiveMarkerGlow",
	"ObjectiveGroundChevron",
}
BattlefieldLayout.RoadsideSceneryDetailNames = {
	"RoadsideRockLarge",
	"RoadsideRockSmall",
	"BurntTreeTrunk",
	"BurntBranchLower",
	"BurntBranchUpper",
	"BurntBranchMid",
	"BurntTreeRoot",
}
BattlefieldLayout.FrontlineSceneryDetailNames = {
	"RadioTable",
	"RadioConsole",
	"RadioScreen",
	"RadioAntenna",
	"RadioAntennaTip",
	"CableRun",
	"WirePostForward",
	"WirePostRear",
	"WireStrandUpper",
	"WireStrandLower",
	"SignalPole",
	"SignalCrossbar",
	"SignalBanner",
	"SignalLamp",
}
BattlefieldLayout.SurfaceFinishDetailNames = {
	"LeftMudField",
	"RightMudField",
	"NearWetSheen",
	"FarWetSheen",
	"NearBlastScorch",
	"FarBlastScorch",
	"LeftHazardStripe",
	"RightHazardStripe",
	"ForwardBeacon",
}
BattlefieldLayout.GroundBlendDetailNames = {
	"LeftMudFeatherNear",
	"RightMudFeatherNear",
	"LeftMudFeatherMid",
	"RightMudFeatherMid",
	"LeftMudFeatherFar",
	"RightMudFeatherFar",
	"NearScorchFeather",
	"FarScorchFeather",
}
BattlefieldLayout.PerimeterSceneryDetailNames = {
	"LeftPerimeterBerm",
	"RightPerimeterBerm",
	"LeftPerimeterRock",
	"RightPerimeterRock",
	"LeftPerimeterSignalPole",
	"RightPerimeterSignalPole",
	"LeftPerimeterSignalFlag",
	"RightPerimeterSignalFlag",
}

local function add(
	target: { PartSpec },
	name: string,
	size: { number },
	position: { number },
	rotation: { number }?,
	options: Options?
)
	local settings = (options or {}) :: Options
	local canCollide = if settings.CanCollide == nil then true else settings.CanCollide
	local canQuery = if settings.CanQuery == nil then canCollide else settings.CanQuery
	local castShadow = if settings.CastShadow == nil then canCollide else settings.CastShadow
	table.insert(target, {
		Name = name,
		Size = size,
		Position = position,
		Rotation = rotation or { 0, 0, 0 },
		Color = settings.Color or "Concrete",
		Material = settings.Material or "Concrete",
		Role = settings.Role or "Cover",
		CanCollide = canCollide,
		CanQuery = canQuery,
		CastShadow = castShadow,
		Transparency = settings.Transparency or 0,
		Shape = settings.Shape or "Block",
		Light = settings.Light,
	})
end

local function addBattleDamage(
	target: { PartSpec },
	name: string,
	size: { number },
	position: { number },
	rotation: { number }?,
	color: string,
	material: string,
	shape: string
)
	add(target, name, size, position, rotation, {
		Color = color,
		Material = material,
		Role = "BattleDamageDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = shape,
	})
end

local function addRelayArchitecture(
	target: { PartSpec },
	name: string,
	size: { number },
	position: { number },
	rotation: { number }?,
	color: string,
	material: string,
	shape: string
)
	add(target, name, size, position, rotation, {
		Color = color,
		Material = material,
		Role = "RelayArchitectureDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = shape,
	})
end

local function addRoadsideScenery(
	target: { PartSpec },
	name: string,
	size: { number },
	position: { number },
	rotation: { number }?,
	color: string,
	material: string,
	shape: string
)
	add(target, name, size, position, rotation, {
		Color = color,
		Material = material,
		Role = "RoadsideSceneryDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = shape,
	})
end

local function addFrontlineScenery(
	target: { PartSpec },
	name: string,
	size: { number },
	position: { number },
	rotation: { number }?,
	color: string,
	material: string,
	shape: string
)
	add(target, name, size, position, rotation, {
		Color = color,
		Material = material,
		Role = "FrontlineSceneryDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = shape,
	})
end

local coreParts: { PartSpec } = {}
add(coreParts, "CenterPad", { 0.6, 230, 230 }, { 0, 0.28, 0 }, { 0, 0, 90 }, { Color = "Concrete", Role = "Ground", Shape = "Cylinder" })
add(coreParts, "InnerCommandPad", { 0.12, 116, 116 }, { 0, 0.64, 0 }, { 0, 0, 90 }, {
	Color = "ConcreteDark",
	Shape = "Cylinder",
	Role = "GroundDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
add(coreParts, "CentralSupplyPerimeter", { 0.08, 210, 210 }, { 0, 0.68, 0 }, { 0, 0, 90 }, {
	Color = "WarmLight",
	Material = "Neon",
	Shape = "Cylinder",
	Role = "SupplyPerimeter",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.94,
})
add(coreParts, "CentralSupplyZone", { 0.1, 156, 156 }, { 0, 0.72, 0 }, { 0, 0, 90 }, {
	Color = "WarmLight",
	Material = "Neon",
	Shape = "Cylinder",
	Role = "ObjectiveZone",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.86,
})
for relayIndex, angleDegrees in { 0, 120, 240 } do
	local angle = math.rad(angleDegrees)
	local x = math.sin(angle) * 82
	local z = math.cos(angle) * 82
	local radialX = math.sin(angle)
	local radialZ = math.cos(angle)
	local tangentX = math.cos(angle)
	local tangentZ = -math.sin(angle)
	local dishX = x - radialX * 3
	local dishZ = z - radialZ * 3
	local prefix = "Relay" .. tostring(relayIndex)
	add(coreParts, prefix .. "Foundation", { 26, 4, 26 }, { x, 2.6, z }, { 0, angleDegrees, 0 }, { Color = "ConcreteDark", Role = "Landmark" })
	add(coreParts, prefix .. "ControlBlock", { 12, 9, 12 }, { x, 9.1, z }, { 0, angleDegrees, 0 }, { Color = "MetalDark", Material = "Metal", Role = "Landmark" })
	add(coreParts, prefix .. "RadarMast", { 3, 28, 3 }, { x, 27.6, z }, { 0, angleDegrees, 0 }, { Color = "Metal", Material = "Metal", Role = "Landmark", CanCollide = false, CanQuery = true })
	add(coreParts, prefix .. "RadarDish", { 1, 9, 13 }, { dishX, 42, dishZ }, { -10, angleDegrees - 90, 0 }, {
		Color = "Concrete",
		Material = "Metal",
		Role = "LandmarkDetail",
		CanCollide = false,
		CanQuery = false,
		Shape = "Cylinder",
	})
	add(coreParts, prefix .. "Beacon", { 1.4, 1.4, 1.4 }, { x, 47.5, z }, { 0, angleDegrees, 0 }, {
		Color = "WarningRed",
		Material = "Neon",
		Role = "LightDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Light = { Brightness = 1.5, Range = 30, Color = "WarningRed", Shadows = false },
	})
	addRelayArchitecture(coreParts, prefix .. "DishBacking", { 0.45, 8, 12 }, {
		dishX + radialX * 0.55,
		42,
		dishZ + radialZ * 0.55,
	}, { -10, angleDegrees - 90, 0 }, "MetalDark", "Metal", "Cylinder")
	addRelayArchitecture(coreParts, prefix .. "DishRimTop", { 5.8, 0.5, 0.5 }, {
		dishX,
		46.2,
		dishZ,
	}, { 0, angleDegrees, 0 }, "Marking", "Metal", "Cylinder")
	addRelayArchitecture(coreParts, prefix .. "DishRimBottom", { 5.8, 0.5, 0.5 }, {
		dishX,
		37.8,
		dishZ,
	}, { 0, angleDegrees, 0 }, "Marking", "Metal", "Cylinder")
	addRelayArchitecture(coreParts, prefix .. "DishRimLeft", { 0.45, 7.2, 0.45 }, {
		dishX - tangentX * 6.15,
		42,
		dishZ - tangentZ * 6.15,
	}, { 0, angleDegrees, 0 }, "Marking", "Metal", "Block")
	addRelayArchitecture(coreParts, prefix .. "DishRimRight", { 0.45, 7.2, 0.45 }, {
		dishX + tangentX * 6.15,
		42,
		dishZ + tangentZ * 6.15,
	}, { 0, angleDegrees, 0 }, "Marking", "Metal", "Block")
	addRelayArchitecture(coreParts, prefix .. "DishHub", { 1.2, 2.4, 2.4 }, {
		dishX + radialX * 1.05,
		42,
		dishZ + radialZ * 1.05,
	}, { -10, angleDegrees - 90, 0 }, "Metal", "Metal", "Cylinder")
	for sideIndex, side in { -1, 1 } do
		local sideName = if sideIndex == 1 then "Left" else "Right"
		addRelayArchitecture(coreParts, prefix .. "DishRib" .. sideName, { 0.34, 7, 0.34 }, {
			dishX + tangentX * side * 3.1 + radialX * 0.74,
			42,
			dishZ + tangentZ * side * 3.1 + radialZ * 0.74,
		}, { -10, angleDegrees, 0 }, "Metal", "Metal", "Block")
		addRelayArchitecture(coreParts, prefix .. "DishPivot" .. sideName, { 1.5, 1.5, 1.5 }, {
			dishX + tangentX * side * 6.45 + radialX * 0.95,
			42,
			dishZ + tangentZ * side * 6.45 + radialZ * 0.95,
		}, { 0, angleDegrees, 90 }, "MetalDark", "Metal", "Cylinder")
	end
	addRelayArchitecture(coreParts, prefix .. "MastJunctionBox", { 1, 3.2, 2.2 }, {
		x + radialX * 1.8,
		28.5,
		z + radialZ * 1.8,
	}, { 0, angleDegrees, 0 }, "MetalDark", "Metal", "Block")
	addRelayArchitecture(coreParts, prefix .. "ControlRoofInner", { 11.5, 1.8, 5.8 }, {
		x - radialX * 3,
		14.5,
		z - radialZ * 3,
	}, { 0, angleDegrees, 0 }, "ConcreteDark", "Metal", "Wedge")
	addRelayArchitecture(coreParts, prefix .. "ControlRoofOuter", { 11.5, 1.8, 5.8 }, {
		x + radialX * 3,
		14.5,
		z + radialZ * 3,
	}, { 0, angleDegrees + 180, 0 }, "ConcreteDark", "Metal", "Wedge")
	addRelayArchitecture(coreParts, prefix .. "ControlCanopy", { 8, 1.2, 4.5 }, {
		x + radialX * 8.2,
		12.7,
		z + radialZ * 8.2,
	}, { 0, angleDegrees + 180, 0 }, "WarmLight", "Metal", "Wedge")
	addRelayArchitecture(coreParts, prefix .. "ControlRoofVent", { 2.6, 2.1, 2.1 }, {
		x - radialX * 2.8,
		16.8,
		z - radialZ * 2.8,
	}, { 0, angleDegrees, 90 }, "Metal", "Metal", "Cylinder")
	addRelayArchitecture(coreParts, prefix .. "MastCollar", { 1.2, 5, 5 }, {
		x,
		15.7,
		z,
	}, { 0, angleDegrees, 90 }, "MetalDark", "Metal", "Cylinder")
	addRelayArchitecture(coreParts, prefix .. "MastBraceLeft", { 0.5, 9, 0.5 }, {
		x - tangentX * 2.3,
		19,
		z - tangentZ * 2.3,
	}, { 0, angleDegrees, -28 }, "MetalDark", "Metal", "Block")
		addRelayArchitecture(coreParts, prefix .. "MastBraceRight", { 0.5, 9, 0.5 }, {
			x + tangentX * 2.3,
			19,
			z + tangentZ * 2.3,
		}, { 0, angleDegrees, 28 }, "MetalDark", "Metal", "Block")
		add(coreParts, prefix .. "PowerRing", { 0.52, 7.2, 7.2 }, { x, 31.2, z }, { 0, angleDegrees, 90 }, {
			Color = "WarmLight",
			Material = "Neon",
			Role = "RelayHeroDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Shape = "Cylinder",
		})
		for sideIndex, side in { -1, 1 } do
			local sideName = if sideIndex == 1 then "Inner" else "Outer"
			add(coreParts, prefix .. "MastLightStrip" .. sideName, { 0.28, 14, 0.28 }, {
				x + tangentX * side * 1.58,
				27.2,
				z + tangentZ * side * 1.58,
			}, { 0, angleDegrees, 0 }, {
				Color = "WarmLight",
				Material = "Neon",
				Role = "RelayHeroDetail",
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			})
		end
		add(coreParts, prefix .. "DishMechanicalSpine", { 12.4, 0.42, 0.42 }, {
			dishX + radialX * 0.68,
			42,
			dishZ + radialZ * 0.68,
		}, { -10, angleDegrees, 0 }, {
			Color = "Metal",
			Material = "Metal",
			Role = "RelayHeroDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		add(coreParts, prefix .. "DishGlowSpine", { 0.26, 7.4, 0.26 }, {
			dishX - radialX * 0.62,
			42,
			dishZ - radialZ * 0.62,
		}, { -10, angleDegrees, 0 }, {
			Color = "WarmLight",
			Material = "Neon",
			Role = "RelayHeroDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		add(coreParts, prefix .. "RearControlWindow", { 5.6, 2.2, 0.14 }, {
			x - radialX * 6.2,
			9.4,
			z - radialZ * 6.2,
		}, { 0, angleDegrees, 0 }, {
			Color = "WarmLight",
			Material = "Neon",
			Role = "RelayHeroDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Transparency = 0.18,
		})
		add(coreParts, prefix .. "ObjectiveSupplyRack", { 7.5, 4.2, 1.2 }, {
			x - radialX * 10,
			3,
			z - radialZ * 10,
		}, { 0, angleDegrees, 0 }, {
			Color = "Metal",
			Material = "Metal",
			Role = "ObjectiveHeroDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		for sideIndex, side in { -1, 1 } do
			local sideName = if sideIndex == 1 then "Left" else "Right"
			add(coreParts, prefix .. "ObjectiveSupplyCell" .. sideName, { 1.5, 1.5, 2.2 }, {
				x - radialX * 10 + tangentX * side * 2.2,
				5.55,
				z - radialZ * 10 + tangentZ * side * 2.2,
			}, { 0, angleDegrees, 90 }, {
				Color = if sideIndex == 1 then "WarmLight" else "Marking",
				Material = "Neon",
				Role = "ObjectiveHeroDetail",
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Shape = "Cylinder",
			})
		end
		add(coreParts, prefix .. "ObjectiveMarkerFrame", { 0.5, 8, 0.5 }, {
			x + radialX * 9,
			4.7,
			z + radialZ * 9,
		}, { 0, angleDegrees, 0 }, {
			Color = "MetalDark",
			Material = "Metal",
			Role = "ObjectiveHeroDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		add(coreParts, prefix .. "ObjectiveMarkerGlow", { 0.2, 6.4, 0.2 }, {
			x + radialX * 9 - tangentX * 0.42,
			4.7,
			z + radialZ * 9 - tangentZ * 0.42,
		}, { 0, angleDegrees, 0 }, {
			Color = "WarmLight",
			Material = "Neon",
			Role = "ObjectiveHeroDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		add(coreParts, prefix .. "ObjectiveGroundChevron", { 5.4, 0.08, 1.35 }, {
			x - radialX * 16,
			0.79,
			z - radialZ * 16,
		}, { 0, angleDegrees, 0 }, {
			Color = "Marking",
			Material = "SmoothPlastic",
			Role = "ObjectiveHeroDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Transparency = 0.3,
			Shape = "Wedge",
		})
		add(coreParts, prefix .. "DishFeedArm", { 0.45, 0.45, 4.2 }, { x - radialX * 5.1, 42.2, z - radialZ * 5.1 }, { -10, angleDegrees, 0 }, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "RelayDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(coreParts, prefix .. "DishFeed", { 1.15, 1.15, 1.15 }, { x - radialX * 7.4, 42.4, z - radialZ * 7.4 }, { 0, angleDegrees, 0 }, {
		Color = "WarmLight",
		Material = "Neon",
		Role = "RelayDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	for sideIndex, side in { -1, 1 } do
		local sideName = if sideIndex == 1 then "Left" else "Right"
		add(coreParts, prefix .. sideName .. "DishBrace", { 0.42, 8, 0.42 }, {
			x - radialX * 1.4 + tangentX * side * 2.65,
			37.2,
			z - radialZ * 1.4 + tangentZ * side * 2.65,
		}, { side * 16, angleDegrees, side * 18 }, {
			Color = "MetalDark",
			Material = "Metal",
			Role = "RelayDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
	end
	add(coreParts, prefix .. "ServicePanel", { 5.4, 3.4, 0.24 }, {
		x + radialX * 6.14,
		9.2,
		z + radialZ * 6.14,
	}, { 0, angleDegrees, 0 }, {
		Color = "Metal",
		Material = "Metal",
		Role = "RelayDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(coreParts, prefix .. "StatusDisplay", { 3.6, 1.1, 0.12 }, {
		x + radialX * 6.28,
		9.55,
		z + radialZ * 6.28,
	}, { 0, angleDegrees, 0 }, {
		Color = "WarmLight",
		Material = "Neon",
		Role = "RelayDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(coreParts, prefix .. "CableConduit", { 0.38, 3.4, 0.28 }, {
		x + radialX * 6.22 + tangentX * 2.15,
		6.1,
		z + radialZ * 6.22 + tangentZ * 2.15,
	}, { 0, angleDegrees, 0 }, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "RelayDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end

local sectorParts: { PartSpec } = {}
add(sectorParts, "EntryRoadPlate", { 52, 0.18, 76 }, { 0, 0.64, -78 }, nil, {
	Color = "Asphalt",
	Material = "Asphalt",
	Role = "RoadSurface",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
})
add(sectorParts, "RouteArrowStem", { 48, 1.2, 1.2 }, { 0, 14, -110 }, nil, {
	Color = "Team",
	Material = "Metal",
	Role = "ApproachAccent",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.04,
})
add(sectorParts, "RouteArrowLeftWing", { 1, 8, 1 }, { -26.2, 10.6, -110 }, { 0, 0, -38 }, {
	Color = "Team",
	Material = "Metal",
	Role = "ApproachAccent",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.04,
})
add(sectorParts, "RouteArrowRightWing", { 1, 8, 1 }, { 26.2, 10.6, -110 }, { 0, 0, 38 }, {
	Color = "Team",
	Material = "Metal",
	Role = "ApproachAccent",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.04,
})
for _, wear in {
	{ Suffix = "NearTrackWear", Z = -170, Length = 68, Yaw = 1.5 },
	{ Suffix = "FarTrackWear", Z = -315, Length = 72, Yaw = -1.25 },
} do
	for _, side in { -1, 1 } do
		local sideName = if side < 0 then "Left" else "Right"
		add(sectorParts, sideName .. wear.Suffix, { 2.2, 0.03, wear.Length }, { side * 6.5, 0.62, wear.Z }, { 0, side * wear.Yaw, 0 }, {
			Color = "EarthDark",
			Material = "Ground",
			Role = "RoadWearDetail",
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Transparency = 0.28,
		})
	end
end
add(sectorParts, "LeftMudField", { 60, 0.08, 310 }, { -64, 0.62, -225 }, nil, {
	Color = "Earth",
	Material = "Ground",
	Role = "SurfaceFinishDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.12,
})
add(sectorParts, "RightMudField", { 60, 0.08, 310 }, { 64, 0.62, -225 }, nil, {
	Color = "EarthDark",
	Material = "Ground",
	Role = "SurfaceFinishDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.16,
})
add(sectorParts, "NearWetSheen", { 0.03, 18, 10 }, { -11, 0.67, -142 }, { 0, 0, 90 }, {
	Color = "MetalDark",
	Material = "SmoothPlastic",
	Role = "SurfaceFinishDetail",
	Shape = "Cylinder",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.42,
})
add(sectorParts, "FarWetSheen", { 0.03, 14, 8 }, { 13, 0.67, -330 }, { 0, 0, 90 }, {
	Color = "MetalDark",
	Material = "SmoothPlastic",
	Role = "SurfaceFinishDetail",
	Shape = "Cylinder",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.48,
})
add(sectorParts, "NearBlastScorch", { 0.03, 15, 15 }, { 11, 0.675, -120 }, { 0, 0, 90 }, {
	Color = "BurntMetal",
	Material = "Ground",
	Role = "SurfaceFinishDetail",
	Shape = "Cylinder",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.2,
})
add(sectorParts, "FarBlastScorch", { 0.03, 18, 18 }, { -12, 0.675, -362 }, { 0, 0, 90 }, {
	Color = "BurntMetal",
	Material = "Ground",
	Role = "SurfaceFinishDetail",
	Shape = "Cylinder",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.24,
})
add(sectorParts, "LeftHazardStripe", { 1.1, 0.04, 18 }, { -18, 0.68, -260 }, { 0, -12, 0 }, {
	Color = "Marking",
	Material = "SmoothPlastic",
	Role = "SurfaceFinishDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.35,
})
add(sectorParts, "RightHazardStripe", { 1.1, 0.04, 18 }, { 18, 0.68, -260 }, { 0, 12, 0 }, {
	Color = "Marking",
	Material = "SmoothPlastic",
	Role = "SurfaceFinishDetail",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Transparency = 0.35,
})
add(sectorParts, "ForwardBeacon", { 3.4, 0.7, 0.7 }, { 24, 2, -220 }, { 0, 0, 90 }, {
	Color = "WarningRed",
	Material = "Neon",
	Role = "SurfaceFinishDetail",
	Shape = "Cylinder",
	CanCollide = false,
	CanQuery = false,
	CastShadow = false,
	Light = { Brightness = 1.15, Range = 24, Color = "WarningRed", Shadows = false },
})
for _, blend in {
	{ Name = "LeftMudFeatherNear", Size = { 22, 0.06, 44 }, Position = { -87, 0.67, -91 }, Yaw = -14, Color = "Earth", Shape = "Wedge", Transparency = 0.18 },
	{ Name = "RightMudFeatherNear", Size = { 22, 0.06, 44 }, Position = { 87, 0.67, -91 }, Yaw = 14, Color = "EarthDark", Shape = "Wedge", Transparency = 0.2 },
	{ Name = "LeftMudFeatherMid", Size = { 18, 0.06, 70 }, Position = { -93, 0.67, -230 }, Yaw = -10, Color = "EarthDark", Shape = "CornerWedge", Transparency = 0.22 },
	{ Name = "RightMudFeatherMid", Size = { 18, 0.06, 70 }, Position = { 93, 0.67, -230 }, Yaw = 10, Color = "Earth", Shape = "CornerWedge", Transparency = 0.2 },
	{ Name = "LeftMudFeatherFar", Size = { 26, 0.06, 42 }, Position = { -83, 0.67, -350 }, Yaw = 16, Color = "Earth", Shape = "Wedge", Transparency = 0.2 },
	{ Name = "RightMudFeatherFar", Size = { 26, 0.06, 42 }, Position = { 83, 0.67, -350 }, Yaw = -16, Color = "EarthDark", Shape = "Wedge", Transparency = 0.22 },
	{ Name = "NearScorchFeather", Size = { 26, 0.05, 22 }, Position = { 11, 0.68, -120 }, Yaw = 28, Color = "BurntMetal", Shape = "CornerWedge", Transparency = 0.32 },
	{ Name = "FarScorchFeather", Size = { 30, 0.05, 25 }, Position = { -12, 0.68, -362 }, Yaw = -22, Color = "BurntMetal", Shape = "CornerWedge", Transparency = 0.34 },
} do
	add(sectorParts, blend.Name, blend.Size, blend.Position, { 0, blend.Yaw, 0 }, {
		Color = blend.Color,
		Material = "Ground",
		Role = "GroundBlendDetail",
		Shape = blend.Shape,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Transparency = blend.Transparency,
	})
end
for _, side in { -1, 1 } do
	local sideName = if side < 0 then "Left" else "Right"
	add(sectorParts, sideName .. "PerimeterBerm", { 34, 5, 22 }, { side * 128, 2.5, -225 }, {
		0,
		side * 18,
		0,
	}, {
		Color = "EarthDark",
		Material = "Ground",
		Role = "PerimeterSceneryDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = "Wedge",
	})
	add(sectorParts, sideName .. "PerimeterRock", { 12, 4.4, 9 }, { side * 140, 2.2, -160 }, {
		0,
		-side * 24,
		0,
	}, {
		Color = "Earth",
		Material = "Ground",
		Role = "PerimeterSceneryDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = "CornerWedge",
	})
	add(sectorParts, sideName .. "PerimeterSignalPole", { 12, 0.46, 0.46 }, {
		side * 120,
		6,
		-305,
	}, { 0, 0, 90 }, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "PerimeterSceneryDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Shape = "Cylinder",
	})
	add(sectorParts, sideName .. "PerimeterSignalFlag", { 5.8, 3.8, 0.22 }, {
		side * 117.1,
		9.25,
		-305,
	}, { 0, side * 90, 0 }, {
		Color = "Team",
		Material = "Neon",
		Role = "PerimeterSceneryDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Transparency = 0.12,
		Shape = "Wedge",
	})
end
for _, side in { -1, 1 } do
	local sideName = if side < 0 then "Left" else "Right"
	add(sectorParts, sideName .. "GatePillar", { 4, 14, 4 }, { side * 30, 7.6, -110 }, nil, { Color = "ConcreteDark", Role = "Gateway", CanCollide = true, CanQuery = true, CastShadow = false })
	add(sectorParts, sideName .. "OuterRuinWall", { 10, 14, 34 }, { side * 53, 7.6, -76 }, { 0, side * 8, 0 }, { Color = "ConcreteDark", Role = "Ruin" })
	add(sectorParts, sideName .. "InnerBrokenWall", { 16, 8, 5 }, { side * 42, 4.6, -89 }, { 0, -side * 13, side * 4 }, { Color = "Concrete", Role = "Ruin" })
	addBattleDamage(sectorParts, sideName .. "RuinCap", { 9.5, 3, 12 }, { side * 53, 16.1, -76 }, { 0, side * 8, 0 }, "ConcreteDark", "Concrete", "Wedge")
	addBattleDamage(sectorParts, sideName .. "InnerRuinShard", { 8, 6, 5 }, { side * 42, 11.6, -89 }, { 0, -side * 13, side * 4 }, "Concrete", "Concrete", "CornerWedge")
	add(sectorParts, sideName .. "EntrySandbags", { 14, 3.2, 4 }, { side * 35, 2.3, -104 }, { 0, -side * 7, 0 }, { Color = "Sandbag", Material = "Fabric", Role = "InfantryCover" })
	addRoadsideScenery(sectorParts, sideName .. "RoadsideRockLarge", { 10, 3, 8 }, { side * 98, 1.5, -145 }, { 0, side * 25, 0 }, "EarthDark", "Ground", "Wedge")
	addRoadsideScenery(sectorParts, sideName .. "RoadsideRockSmall", { 6, 2, 5 }, { side * 108, 1, -153 }, { 0, -side * 18, 0 }, "Earth", "Ground", "CornerWedge")
	addRoadsideScenery(sectorParts, sideName .. "BurntTreeTrunk", { 14, 1.4, 1.4 }, { side * 104, 7, -335 }, { 0, 0, 90 }, "BurntMetal", "Metal", "Cylinder")
	addRoadsideScenery(sectorParts, sideName .. "BurntBranchLower", { 7, 0.8, 0.8 }, { side * 107, 8.5, -335 }, { 0, 0, side * 35 }, "BurntMetal", "Metal", "Cylinder")
	addRoadsideScenery(sectorParts, sideName .. "BurntBranchUpper", { 6, 0.75, 0.75 }, { side * 101.8, 11.2, -335 }, { 0, 0, -side * 42 }, "BurntMetal", "Metal", "Cylinder")
	addRoadsideScenery(sectorParts, sideName .. "BurntBranchMid", { 5, 0.65, 0.65 }, { side * 105.7, 10.5, -335 }, { 0, 0, side * 68 }, "BurntMetal", "Metal", "Cylinder")
	addRoadsideScenery(sectorParts, sideName .. "BurntTreeRoot", { 5, 1.2, 4 }, { side * 104, 0.6, -335 }, { 0, side * 30, 0 }, "EarthDark", "Ground", "CornerWedge")
	addFrontlineScenery(sectorParts, sideName .. "RadioTable", { 8, 1, 5 }, { side * 84, 0.95, -190 }, { 0, side * 5, 0 }, "Crate", "Wood", "Block")
	addFrontlineScenery(sectorParts, sideName .. "RadioConsole", { 5, 2.5, 3.5 }, { side * 84, 2.7, -190 }, { 0, side * 5, 0 }, "MetalDark", "Metal", "Block")
	addFrontlineScenery(sectorParts, sideName .. "RadioScreen", { 0.14, 1.25, 2.35 }, { side * 81.43, 2.95, -190 }, { 0, side * 5, 0 }, "WarmLight", "Neon", "Block")
	addFrontlineScenery(sectorParts, sideName .. "RadioAntenna", { 6.4, 0.28, 0.28 }, { side * 86.7, 5.35, -191.2 }, { 0, 0, 90 }, "Metal", "Metal", "Cylinder")
	addFrontlineScenery(sectorParts, sideName .. "RadioAntennaTip", { 0.7, 0.7, 0.7 }, { side * 86.7, 8.55, -191.2 }, { 0, 0, 90 }, "WarningRed", "Neon", "Cylinder")
	addFrontlineScenery(sectorParts, sideName .. "CableRun", { 0.22, 0.08, 12 }, { side * 88.2, 0.68, -184 }, { 0, side * 8, 0 }, "MetalDark", "Metal", "Block")
	addFrontlineScenery(sectorParts, sideName .. "WirePostForward", { 6.4, 0.42, 0.42 }, { side * 92, 3.2, -291 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
	addFrontlineScenery(sectorParts, sideName .. "WirePostRear", { 6.4, 0.42, 0.42 }, { side * 92, 3.2, -309 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
	addFrontlineScenery(sectorParts, sideName .. "WireStrandUpper", { 0.22, 0.22, 18 }, { side * 92, 4.2, -300 }, nil, "Metal", "Metal", "Block")
	addFrontlineScenery(sectorParts, sideName .. "WireStrandLower", { 0.22, 0.22, 18 }, { side * 92, 2.15, -300 }, nil, "Metal", "Metal", "Block")
	addFrontlineScenery(sectorParts, sideName .. "SignalPole", { 10, 0.42, 0.42 }, { side * 90, 5, -130 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
	addFrontlineScenery(sectorParts, sideName .. "SignalCrossbar", { 4.8, 0.32, 0.32 }, { side * 88, 9, -130 }, nil, "Metal", "Metal", "Cylinder")
	addFrontlineScenery(sectorParts, sideName .. "SignalBanner", { 4.2, 3.8, 0.16 }, { side * 87.8, 7, -130 }, { 0, 0, if side < 0 then 180 else 0 }, "Marking", "Fabric", "Wedge")
	addFrontlineScenery(sectorParts, sideName .. "SignalLamp", { 0.8, 0.8, 0.8 }, { side * 90, 10.2, -130 }, { 0, 0, 90 }, "WarmLight", "Neon", "Cylinder")
	add(sectorParts, sideName .. "TrenchInnerBerm", { 6, 4, 64 }, { side * 43, 2, -190 }, nil, { Color = "Earth", Material = "Ground", Role = "Trench" })
	add(sectorParts, sideName .. "TrenchOuterBerm", { 6, 4, 64 }, { side * 61, 2, -190 }, nil, { Color = "Earth", Material = "Ground", Role = "Trench" })
	add(sectorParts, sideName .. "TrenchFloor", { 12, 0.2, 60 }, { side * 52, 0.1, -190 }, nil, {
		Color = "EarthDark",
		Material = "Ground",
		Role = "TrenchFloor",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(sectorParts, sideName .. "TrenchDuckboard", { 8, 0.18, 44 }, { side * 52, 0.31, -190 }, nil, {
		Color = "Crate",
		Material = "Wood",
		Role = "ForwardDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(sectorParts, sideName .. "TrenchInnerRevetment", { 0.3, 2.4, 44 }, { side * 46.15, 1.2, -190 }, nil, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "ForwardDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(sectorParts, sideName .. "TrenchOuterRevetment", { 0.3, 2.4, 44 }, { side * 57.85, 1.2, -190 }, nil, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "ForwardDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	addBattleDamage(sectorParts, sideName .. "TrenchSupportForward", { 0.5, 4.6, 0.5 }, { side * 46.2, 2.3, -173 }, nil, "MetalDark", "Metal", "Block")
	addBattleDamage(sectorParts, sideName .. "TrenchSupportRear", { 0.5, 4.6, 0.5 }, { side * 46.2, 2.3, -207 }, nil, "MetalDark", "Metal", "Block")
	add(sectorParts, sideName .. "TrenchForwardSandbags", { 16, 3, 4 }, { side * 52, 1.5, -158 }, nil, { Color = "Sandbag", Material = "Fabric", Role = "InfantryCover" })

	local bunkerX = side * 58
	add(sectorParts, sideName .. "BunkerRearWall", { 24, 8, 4 }, { bunkerX, 4, -281 }, nil, { Color = "Concrete", Role = "Bunker" })
	add(sectorParts, sideName .. "BunkerOuterWall", { 4, 8, 24 }, { side * 68, 4, -270 }, nil, { Color = "Concrete", Role = "Bunker" })
	add(sectorParts, sideName .. "BunkerRoof", { 24, 1.5, 26 }, { bunkerX, 8.75, -270 }, nil, { Color = "ConcreteDark", Role = "Bunker", CanCollide = true, CanQuery = true })
	addBattleDamage(sectorParts, sideName .. "BunkerBlastAwning", { 18, 1.4, 5 }, { bunkerX, 8.4, -254.5 }, { 0, 180, 0 }, "Team", "Metal", "Wedge")
	addBattleDamage(sectorParts, sideName .. "BunkerRoofVent", { 2.8, 2, 2 }, { bunkerX + side * 6, 11.1, -270 }, { 0, 0, 90 }, "MetalDark", "Metal", "Cylinder")
	add(sectorParts, sideName .. "BunkerBench", { 8, 1.4, 2 }, { bunkerX, 0.7, -275 }, nil, {
		Color = "Crate",
		Material = "Wood",
		Role = "ForwardDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(sectorParts, sideName .. "BunkerStatusPanel", { 5.5, 2.8, 0.14 }, { bunkerX, 4.5, -278.85 }, nil, {
		Color = "WarmLight",
		Material = "Neon",
		Role = "ForwardDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})

	add(sectorParts, sideName .. "HedgehogBeamA", { 9, 0.7, 0.7 }, { side * 33, 3.45, -244 }, { 0, 0, 45 }, { Color = "MetalDark", Material = "Metal", Role = "Obstacle" })
	add(sectorParts, sideName .. "HedgehogBeamB", { 9, 0.7, 0.7 }, { side * 33, 3.45, -244 }, { 0, 0, -45 }, { Color = "MetalDark", Material = "Metal", Role = "Obstacle", CanCollide = false, CanQuery = true })

	local wreckX = side * 38
	add(sectorParts, sideName .. "WreckHull", { 12, 3, 22 }, { wreckX, 1.5, -355 }, { 0, side * 12, 0 }, { Color = "BurntMetal", Material = "Metal", Role = "Wreck", CanCollide = true, CanQuery = true })
	add(sectorParts, sideName .. "WreckTurret", { 8, 3, 8 }, { wreckX + side * 1.5, 4.4, -357 }, { 0, -side * 24, 0 }, { Color = "MetalDark", Material = "Metal", Role = "Wreck", CanCollide = false, CanQuery = true })
	addBattleDamage(sectorParts, sideName .. "WreckCommanderHatch", { 0.6, 4.2, 4.2 }, { wreckX + side * 1.5, 6.2, -357 }, { 0, 0, 90 }, "BurntMetal", "Metal", "Cylinder")
	add(sectorParts, sideName .. "WreckInnerTrack", { 2, 2.3, 19 }, { wreckX - side * 5, 1.15, -355 }, { 0, side * 12, 0 }, {
		Color = "BurntMetal",
		Material = "Metal",
		Role = "WreckDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(sectorParts, sideName .. "WreckOuterTrack", { 2, 2.3, 19 }, { wreckX + side * 5, 1.15, -355 }, { 0, side * 12, 0 }, {
		Color = "BurntMetal",
		Material = "Metal",
		Role = "WreckDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	add(sectorParts, sideName .. "WreckGunBarrel", { 1.1, 1.1, 13 }, { wreckX + side * 0.8, 4.8, -348.5 }, { 0, -side * 24, 0 }, {
		Color = "MetalDark",
		Material = "Metal",
		Role = "WreckDetail",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})

	add(sectorParts, sideName .. "MidCrater", { 0.25, 22, 22 }, { side * 82, -0.1, -244 }, { 0, 0, 90 }, { Color = "EarthDark", Material = "Ground", Role = "Crater", Shape = "Cylinder", CanCollide = false, CanQuery = false, CastShadow = false })
	add(sectorParts, sideName .. "CraterNearRim", { 10, 0.7, 3 }, { side * 82, 0.35, -235 }, { 0, side * 12, 0 }, { Color = "Earth", Material = "Ground", Role = "CraterRim", CanCollide = false, CanQuery = false, CastShadow = false })
	add(sectorParts, sideName .. "CraterFarRim", { 10, 0.7, 3 }, { side * 82, 0.35, -253 }, { 0, -side * 12, 0 }, { Color = "Earth", Material = "Ground", Role = "CraterRim", CanCollide = false, CanQuery = false, CastShadow = false })
	addBattleDamage(sectorParts, sideName .. "CraterBrokenRim", { 7, 1.5, 4 }, { side * 91, 0.75, -244 }, { 0, side * 90, 0 }, "Earth", "Ground", "Wedge")
	add(sectorParts, sideName .. "SupplyCrate", { 8, 6, 8 }, { side * 34, 3, -205 }, { 0, side * 14, 0 }, { Color = "Crate", Material = "Wood", Role = "InfantryCover" })
	add(sectorParts, sideName .. "FarSandbags", { 14, 3, 4 }, { side * 34, 1.5, -318 }, { 0, -side * 8, 0 }, { Color = "Sandbag", Material = "Fabric", Role = "InfantryCover" })
	add(sectorParts, sideName .. "TransitionCover", { 14, 5, 5 }, { side * 42, 2.5, -400 }, { 0, side * 10, 0 }, { Color = "ConcreteDark", Role = "VehicleCover" })
end

BattlefieldLayout.CoreParts = coreParts
BattlefieldLayout.SectorParts = sectorParts

return BattlefieldLayout
