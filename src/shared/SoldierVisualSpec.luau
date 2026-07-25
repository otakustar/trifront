--!strict

local SoldierVisualSpec = {
	Version = 2,
	ModelName = "TriFrontSoldierVisual",
	DefaultFactionKey = "Neutral",
	DefaultArmorId = "ARMOR_STANDARD",
	StandardPartCount = 32,
	ReinforcedPartCount = 40,
	FactionOrder = { "Vanguard", "Aegis", "Nomad" },
	PaletteKeys = { "Fabric", "Armor", "ArmorDark", "Accent", "Visor", "Emissive" },
	Parts = {},
	Palettes = {
		Neutral = {
			Fabric = { 68, 75, 70 },
			Armor = { 112, 120, 118 },
			ArmorDark = { 42, 48, 48 },
			Accent = { 230, 184, 72 },
			Visor = { 72, 184, 214 },
			Emissive = { 255, 206, 88 },
		},
		Vanguard = {
			Fabric = { 82, 34, 39 },
			Armor = { 230, 108, 42 },
			ArmorDark = { 78, 24, 34 },
			Accent = { 255, 194, 54 },
			Visor = { 45, 215, 255 },
			Emissive = { 255, 104, 32 },
		},
		Aegis = {
			Fabric = { 28, 54, 92 },
			Armor = { 54, 174, 238 },
			ArmorDark = { 18, 44, 94 },
			Accent = { 108, 232, 255 },
			Visor = { 40, 225, 255 },
			Emissive = { 42, 188, 255 },
		},
		Nomad = {
			Fabric = { 46, 76, 34 },
			Armor = { 166, 224, 38 },
			ArmorDark = { 35, 74, 25 },
			Accent = { 236, 255, 82 },
			Visor = { 48, 228, 176 },
			Emissive = { 174, 255, 48 },
		},
	},
}

export type PartSpec = {
	Name: string,
	AnchorR15: string,
	AnchorR6: string,
	Size: { number },
	Position: { number },
	Rotation: { number },
	Color: string,
	Material: string,
	Shape: string,
	MinimumArmorId: string,
}

local function add(
	name,
	anchorR15,
	anchorR6,
	size,
	position,
	rotation,
	color,
	material,
	shape,
	minimumArmorId
)
	table.insert(SoldierVisualSpec.Parts, {
		Name = name,
		AnchorR15 = anchorR15,
		AnchorR6 = anchorR6,
		Size = size,
		Position = position,
		Rotation = rotation,
		Color = color,
		Material = material,
		Shape = shape,
		MinimumArmorId = minimumArmorId or "ARMOR_STANDARD",
	})
end

add("HelmetShell", "Head", "Head", { 2.08, 0.62, 2.04 }, { 0, 0.36, 0 }, { 0, 0, 0 }, "Armor", "Metal", "Block")
add("HelmetBrow", "Head", "Head", { 2.14, 0.18, 0.42 }, { 0, 0.14, -0.91 }, { -8, 0, 0 }, "ArmorDark", "Metal", "Block")
add("TacticalVisor", "Head", "Head", { 1.50, 0.30, 0.10 }, { 0, 0.02, -1.035 }, { 0, 0, 0 }, "Visor", "Glass", "Block")
add("ChestPlate", "UpperTorso", "Torso", { 1.72, 1.38, 0.24 }, { 0, 0.04, -0.58 }, { -4, 0, 0 }, "Armor", "Metal", "Block")
add("ChestIdentityBar", "UpperTorso", "Torso", { 1.32, 0.13, 0.08 }, { 0, 0.35, -0.735 }, { 0, 0, 0 }, "Emissive", "Neon", "Block")
add("LeftShoulderPad", "LeftUpperArm", "Left Arm", { 0.72, 0.52, 0.78 }, { 0, 0.34, 0 }, { 0, 0, -7 }, "Armor", "Metal", "Block")
add("RightShoulderPad", "RightUpperArm", "Right Arm", { 0.72, 0.52, 0.78 }, { 0, 0.34, 0 }, { 0, 0, 7 }, "Armor", "Metal", "Block")
add("TacticalBackpack", "UpperTorso", "Torso", { 1.38, 1.50, 0.46 }, { 0, 0, 0.68 }, { 0, 0, 0 }, "Fabric", "Fabric", "Block")
add("BackpackIdentityBar", "UpperTorso", "Torso", { 0.96, 0.12, 0.08 }, { 0, 0.34, 0.93 }, { 0, 0, 0 }, "Accent", "Neon", "Block")
add("UtilityBelt", "LowerTorso", "Torso", { 1.82, 0.25, 1.04 }, { 0, -0.34, 0 }, { 0, 0, 0 }, "ArmorDark", "SmoothPlastic", "Block")
add("RadioPack", "UpperTorso", "Torso", { 0.42, 0.72, 0.30 }, { 0.82, 0.12, 0.55 }, { 0, 0, 0 }, "ArmorDark", "Metal", "Block")
add("RadioAntenna", "UpperTorso", "Torso", { 0.08, 0.72, 0.08 }, { 0.88, 0.80, 0.55 }, { 0, 0, 90 }, "Accent", "Metal", "Cylinder")
add("HelmetRailLeft", "Head", "Head", { 0.16, 0.22, 0.84 }, { -1.02, 0.32, 0 }, { 0, 0, 0 }, "ArmorDark", "Metal", "Block")
add("HelmetRailRight", "Head", "Head", { 0.16, 0.22, 0.84 }, { 1.02, 0.32, 0 }, { 0, 0, 0 }, "ArmorDark", "Metal", "Block")
add("ChestPouchLeft", "UpperTorso", "Torso", { 0.62, 0.48, 0.22 }, { -0.39, -0.38, -0.74 }, { -4, 0, 0 }, "Fabric", "Fabric", "Block")
add("ChestPouchRight", "UpperTorso", "Torso", { 0.62, 0.48, 0.22 }, { 0.39, -0.38, -0.74 }, { -4, 0, 0 }, "Fabric", "Fabric", "Block")
add("LeftKneePad", "LeftLowerLeg", "Left Leg", { 0.72, 0.55, 0.18 }, { 0, 0.28, -0.46 }, { -6, 0, 0 }, "ArmorDark", "Metal", "Block")
add("RightKneePad", "RightLowerLeg", "Right Leg", { 0.72, 0.55, 0.18 }, { 0, 0.28, -0.46 }, { -6, 0, 0 }, "ArmorDark", "Metal", "Block")
add("HelmetCrownRidge", "Head", "Head", { 0.20, 0.24, 1.32 }, { 0, 0.73, 0.08 }, { 0, 0, 0 }, "Accent", "Metal", "Block")
add("HelmetSlantLeft", "Head", "Head", { 0.54, 0.46, 0.78 }, { -0.78, 0.28, -0.58 }, { 0, 0, 90 }, "Armor", "Metal", "Wedge")
add("HelmetSlantRight", "Head", "Head", { 0.54, 0.46, 0.78 }, { 0.78, 0.28, -0.58 }, { 0, 0, -90 }, "Armor", "Metal", "Wedge")
add("VisorTempleLeft", "Head", "Head", { 0.28, 0.18, 0.16 }, { -0.88, 0.02, -0.98 }, { 0, 0, -8 }, "Emissive", "Neon", "Block")
add("VisorTempleRight", "Head", "Head", { 0.28, 0.18, 0.16 }, { 0.88, 0.02, -0.98 }, { 0, 0, 8 }, "Emissive", "Neon", "Block")
add("ChestBevelLeft", "UpperTorso", "Torso", { 0.70, 1.04, 0.12 }, { -0.47, 0.02, -0.74 }, { 0, 0, 90 }, "Armor", "Metal", "Wedge")
add("ChestBevelRight", "UpperTorso", "Torso", { 0.70, 1.04, 0.12 }, { 0.47, 0.02, -0.74 }, { 0, 0, -90 }, "Armor", "Metal", "Wedge")
add("AbdomenPlate", "LowerTorso", "Torso", { 1.18, 0.46, 0.14 }, { 0, 0.16, -0.53 }, { -5, 0, 0 }, "ArmorDark", "Metal", "Block")
add("LeftShoulderSignal", "LeftUpperArm", "Left Arm", { 0.42, 0.10, 0.10 }, { 0, 0.40, -0.43 }, { 0, 0, -7 }, "Emissive", "Neon", "Block")
add("RightShoulderSignal", "RightUpperArm", "Right Arm", { 0.42, 0.10, 0.10 }, { 0, 0.40, -0.43 }, { 0, 0, 7 }, "Emissive", "Neon", "Block")
add("BackpackCanisterLeft", "UpperTorso", "Torso", { 0.92, 0.28, 0.28 }, { -0.58, -0.06, 0.96 }, { 0, 0, 90 }, "ArmorDark", "Metal", "Cylinder")
add("BackpackCanisterRight", "UpperTorso", "Torso", { 0.92, 0.28, 0.28 }, { 0.58, -0.06, 0.96 }, { 0, 0, 90 }, "ArmorDark", "Metal", "Cylinder")
add("LeftBootGuard", "LeftLowerLeg", "Left Leg", { 0.76, 0.48, 0.20 }, { 0, -0.34, -0.44 }, { -6, 0, 0 }, "Armor", "Metal", "Wedge")
add("RightBootGuard", "RightLowerLeg", "Right Leg", { 0.76, 0.48, 0.20 }, { 0, -0.34, -0.44 }, { -6, 0, 0 }, "Armor", "Metal", "Wedge")

add("ReinforcedCollarLeft", "UpperTorso", "Torso", { 0.42, 0.40, 0.42 }, { -0.62, 0.62, -0.16 }, { 0, 0, -12 }, "Armor", "Metal", "Block", "ARMOR_REINFORCED")
add("ReinforcedCollarRight", "UpperTorso", "Torso", { 0.42, 0.40, 0.42 }, { 0.62, 0.62, -0.16 }, { 0, 0, 12 }, "Armor", "Metal", "Block", "ARMOR_REINFORCED")
add("LeftThighPlate", "LeftUpperLeg", "Left Leg", { 0.76, 0.82, 0.18 }, { 0, 0.12, -0.48 }, { -4, 0, 0 }, "Armor", "Metal", "Block", "ARMOR_REINFORCED")
add("RightThighPlate", "RightUpperLeg", "Right Leg", { 0.76, 0.82, 0.18 }, { 0, 0.12, -0.48 }, { -4, 0, 0 }, "Armor", "Metal", "Block", "ARMOR_REINFORCED")
add("LeftForearmPlate", "LeftLowerArm", "Left Arm", { 0.58, 0.72, 0.18 }, { 0, -0.02, -0.42 }, { -5, 0, 0 }, "Armor", "Metal", "Block", "ARMOR_REINFORCED")
add("RightForearmPlate", "RightLowerArm", "Right Arm", { 0.58, 0.72, 0.18 }, { 0, -0.02, -0.42 }, { -5, 0, 0 }, "Armor", "Metal", "Block", "ARMOR_REINFORCED")
add("ReinforcedForearmSignalLeft", "LeftLowerArm", "Left Arm", { 0.34, 0.10, 0.08 }, { 0, 0.04, -0.54 }, { -5, 0, 0 }, "Emissive", "Neon", "Block", "ARMOR_REINFORCED")
add("ReinforcedForearmSignalRight", "RightLowerArm", "Right Arm", { 0.34, 0.10, 0.08 }, { 0, 0.04, -0.54 }, { -5, 0, 0 }, "Emissive", "Neon", "Block", "ARMOR_REINFORCED")

function SoldierVisualSpec.ResolveFactionKey(factionKey: unknown): string
	if typeof(factionKey) == "string" and SoldierVisualSpec.Palettes[factionKey] then
		return factionKey
	end
	return SoldierVisualSpec.DefaultFactionKey
end

function SoldierVisualSpec.ResolvePalette(factionKey: unknown)
	return SoldierVisualSpec.Palettes[SoldierVisualSpec.ResolveFactionKey(factionKey)]
end

function SoldierVisualSpec.ResolveProfile(armorId: unknown)
	local reinforced = armorId == "ARMOR_REINFORCED"
	return {
		ArmorId = if reinforced then "ARMOR_REINFORCED" else SoldierVisualSpec.DefaultArmorId,
		PartCount = if reinforced
			then SoldierVisualSpec.ReinforcedPartCount
			else SoldierVisualSpec.StandardPartCount,
		Reinforced = reinforced,
	}
end

function SoldierVisualSpec.ShouldIncludePart(part: PartSpec, armorId: unknown): boolean
	return part.MinimumArmorId ~= "ARMOR_REINFORCED" or armorId == "ARMOR_REINFORCED"
end

return SoldierVisualSpec
