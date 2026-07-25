--!strict

local RifleViewmodelSpec = {
	Version = 5,
	DefaultProfileId = "ASSAULT",
	PartBudget = 40,
	ProfileOrder = { "ASSAULT", "SUPPORT", "MARKSMAN" },
	Profiles = {},
}

export type PartSpec = {
	Name: string,
	Size: { number },
	Position: { number },
	Rotation: { number },
	Color: string,
	Material: string,
	Shape: string,
	Role: string,
	Transparency: number?,
}

export type Profile = {
	Id: string,
	WeaponName: string,
	Silhouette: string,
	BaseOffset: { number },
	MuzzleFlashParticles: number,
	Parts: { PartSpec },
}

local function add(
	parts,
	name,
	size,
	position,
	rotation,
	color,
	material,
	shape,
	role,
	transparency
)
	table.insert(parts, {
		Name = name,
		Size = size,
		Position = position,
		Rotation = rotation,
		Color = color,
		Material = material,
		Shape = shape,
		Role = role,
		Transparency = transparency,
	})
end

local function addRoot(parts)
	add(parts, "Root", { 0.05, 0.05, 0.05 }, { 0, 0, 0 }, { 0, 0, 0 }, "Invisible", "SmoothPlastic", "Block", "Root", 1)
end

local function addArms(parts, leftHandZ, leftHandX, leftPitch)
	add(parts, "RightSleeve", { 0.31, 0.34, 0.70 }, { 0.30, -0.58, 0.52 }, { -18, -8, -16 }, "Uniform", "Fabric", "Block", "Static")
	add(parts, "RightGlove", { 0.27, 0.25, 0.34 }, { 0.15, -0.32, 0.20 }, { -8, 0, -8 }, "Glove", "SmoothPlastic", "Block", "Static")
	add(parts, "LeftSleeve", { 0.31, 0.34, 0.76 }, { leftHandX - 0.19, -0.55, leftHandZ + 0.35 }, { leftPitch - 18, 15, 19 }, "Uniform", "Fabric", "Block", "LeftArm")
	add(parts, "LeftGlove", { 0.28, 0.25, 0.34 }, { leftHandX, -0.27, leftHandZ }, { leftPitch, 7, 12 }, "Glove", "SmoothPlastic", "Block", "LeftHand")
end

local assaultParts = {}
addRoot(assaultParts)
add(assaultParts, "Receiver", { 0.34, 0.26, 0.70 }, { 0, -0.01, 0.01 }, { 0, 0, 0 }, "Gunmetal", "Metal", "Block", "Static")
add(assaultParts, "UpperReceiver", { 0.30, 0.12, 0.78 }, { 0, 0.18, -0.05 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "Handguard", { 0.33, 0.29, 0.78 }, { 0, 0.02, -0.73 }, { 0, 0, 0 }, "Polymer", "SmoothPlastic", "Block", "Static")
add(assaultParts, "HeatShield", { 0.29, 0.055, 0.70 }, { 0, 0.205, -0.73 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "GasBlock", { 0.28, 0.18, 0.18 }, { 0, 0.04, -1.17 }, { 0, 0, 0 }, "Gunmetal", "Metal", "Block", "Static")
add(assaultParts, "HandguardSideRail", { 0.045, 0.09, 0.58 }, { 0.19, 0.02, -0.72 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "Barrel", { 0.82, 0.095, 0.095 }, { 0, 0.04, -1.49 }, { 0, 90, 0 }, "GunBlack", "Metal", "Cylinder", "Static")
add(assaultParts, "Muzzle", { 0.30, 0.16, 0.16 }, { 0, 0.04, -2.05 }, { 0, 90, 0 }, "Gunmetal", "Metal", "Cylinder", "Muzzle")
add(assaultParts, "Stock", { 0.35, 0.29, 0.68 }, { 0, 0.01, 0.66 }, { 0, 0, 0 }, "Polymer", "SmoothPlastic", "Block", "Static")
add(assaultParts, "ButtPad", { 0.39, 0.38, 0.13 }, { 0, -0.015, 1.06 }, { 0, 0, 0 }, "GunBlack", "SmoothPlastic", "Block", "Static")
add(assaultParts, "PistolGrip", { 0.23, 0.48, 0.24 }, { 0, -0.34, 0.27 }, { -13, 0, 0 }, "GunBlack", "SmoothPlastic", "Block", "Static")
add(assaultParts, "Magazine", { 0.25, 0.55, 0.34 }, { 0, -0.41, -0.21 }, { -8, 0, 0 }, "Accent", "Metal", "Block", "Magazine")
add(assaultParts, "TopRail", { 0.15, 0.065, 1.05 }, { 0, 0.275, -0.34 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "HoloBase", { 0.25, 0.16, 0.23 }, { 0, 0.39, -0.08 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "HoloGlass", { 0.16, 0.17, 0.025 }, { 0, 0.49, -0.13 }, { 0, 0, 0 }, "Lens", "Glass", "Block", "Static", 0.35)
add(assaultParts, "FrontSight", { 0.15, 0.21, 0.09 }, { 0, 0.35, -1.04 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "EjectionPort", { 0.025, 0.13, 0.31 }, { 0.183, 0.07, -0.05 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(assaultParts, "Foregrip", { 0.19, 0.38, 0.20 }, { 0, -0.27, -0.72 }, { -6, 0, 0 }, "GunBlack", "SmoothPlastic", "Block", "Static")
add(assaultParts, "ChargingHandle", { 0.24, 0.06, 0.08 }, { 0.19, 0.19, 0.22 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(assaultParts, "ReceiverAccentLeft", { 0.035, 0.075, 0.42 }, { -0.177, 0.10, -0.04 }, { 0, 0, 0 }, "SignalOrange", "Neon", "Block", "Static")
add(assaultParts, "ReceiverAccentRight", { 0.035, 0.075, 0.42 }, { 0.177, 0.10, -0.04 }, { 0, 0, 0 }, "SignalOrange", "Neon", "Block", "Static")
add(assaultParts, "HandguardVentLeft", { 0.040, 0.12, 0.34 }, { -0.174, 0.03, -0.77 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(assaultParts, "HandguardVentRight", { 0.040, 0.12, 0.34 }, { 0.174, 0.03, -0.77 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(assaultParts, "MagazineWitness", { 0.030, 0.24, 0.10 }, { 0.140, -0.41, -0.22 }, { -8, 0, 0 }, "SignalOrange", "SmoothPlastic", "Block", "Static")
add(assaultParts, "HoloEmitter", { 0.10, 0.035, 0.035 }, { 0, 0.39, -0.205 }, { 0, 0, 0 }, "SignalCyan", "Neon", "Block", "Static")
add(assaultParts, "StockCheekAccent", { 0.20, 0.035, 0.36 }, { 0, 0.17, 0.67 }, { 0, 0, 0 }, "SignalOrange", "Neon", "Block", "Static")
add(assaultParts, "MuzzleBand", { 0.08, 0.18, 0.18 }, { 0, 0.04, -1.94 }, { 0, 90, 0 }, "SignalOrange", "Metal", "Cylinder", "Static")
add(assaultParts, "ReceiverLowerBevel", { 0.32, 0.16, 0.42 }, { 0, -0.17, 0.02 }, { 0, 180, 0 }, "Gunmetal", "Metal", "Wedge", "Static")
add(assaultParts, "HandguardTopBevel", { 0.31, 0.12, 0.66 }, { 0, 0.24, -0.73 }, { 0, 180, 0 }, "Polymer", "Metal", "Wedge", "Static")
add(assaultParts, "StockTopBevel", { 0.33, 0.14, 0.50 }, { 0, 0.20, 0.68 }, { 0, 0, 0 }, "Polymer", "SmoothPlastic", "Wedge", "Static")
add(assaultParts, "HoloFrameLeft", { 0.035, 0.18, 0.04 }, { -0.10, 0.49, -0.13 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "HoloFrameRight", { 0.035, 0.18, 0.04 }, { 0.10, 0.49, -0.13 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "HoloFrameTop", { 0.23, 0.035, 0.04 }, { 0, 0.585, -0.13 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "MagazineBasePlate", { 0.29, 0.06, 0.34 }, { 0, -0.69, -0.25 }, { -8, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(assaultParts, "FireSelector", { 0.06, 0.09, 0.09 }, { 0.19, 0.12, 0.18 }, { 0, 90, 0 }, "SignalOrange", "Neon", "Cylinder", "Static")
addArms(assaultParts, -0.64, -0.19, -5)

local supportParts = {}
addRoot(supportParts)
add(supportParts, "Receiver", { 0.42, 0.32, 0.82 }, { 0, -0.01, 0.02 }, { 0, 0, 0 }, "Gunmetal", "Metal", "Block", "Static")
add(supportParts, "UpperReceiver", { 0.37, 0.15, 0.93 }, { 0, 0.21, -0.08 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(supportParts, "FeedCover", { 0.34, 0.08, 0.45 }, { 0, 0.32, 0.03 }, { 0, 0, 0 }, "Olive", "Metal", "Block", "Static")
add(supportParts, "Handguard", { 0.40, 0.34, 0.94 }, { 0, 0.02, -0.86 }, { 0, 0, 0 }, "Olive", "SmoothPlastic", "Block", "Static")
add(supportParts, "HeatShield", { 0.35, 0.075, 0.88 }, { 0, 0.24, -0.86 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(supportParts, "GasRegulator", { 0.10, 0.14, 0.24 }, { 0.24, -0.10, -1.34 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(supportParts, "Barrel", { 1.02, 0.12, 0.12 }, { 0, 0.04, -1.77 }, { 0, 90, 0 }, "GunBlack", "Metal", "Cylinder", "Static")
add(supportParts, "Muzzle", { 0.36, 0.20, 0.20 }, { 0, 0.04, -2.46 }, { 0, 90, 0 }, "Steel", "Metal", "Cylinder", "Muzzle")
add(supportParts, "Stock", { 0.42, 0.38, 0.72 }, { 0, 0.00, 0.66 }, { 0, 0, 0 }, "Olive", "SmoothPlastic", "Block", "Static")
add(supportParts, "ButtPad", { 0.46, 0.47, 0.15 }, { 0, -0.02, 1.06 }, { 0, 0, 0 }, "GunBlack", "SmoothPlastic", "Block", "Static")
add(supportParts, "PistolGrip", { 0.25, 0.52, 0.27 }, { 0, -0.38, 0.32 }, { -12, 0, 0 }, "GunBlack", "SmoothPlastic", "Block", "Static")
add(supportParts, "Magazine", { 0.52, 0.52, 0.43 }, { 0, -0.43, -0.23 }, { -3, 0, 0 }, "Olive", "Metal", "Block", "Magazine")
add(supportParts, "AmmoBelt", { 0.46, 0.09, 0.13 }, { 0.25, -0.10, -0.10 }, { 0, 0, 12 }, "Brass", "Metal", "Block", "Static")
add(supportParts, "CarryHandle", { 0.30, 0.08, 0.72 }, { 0, 0.43, -0.28 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(supportParts, "TopRail", { 0.16, 0.06, 0.84 }, { 0, 0.33, -0.46 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(supportParts, "BipodMount", { 0.32, 0.15, 0.18 }, { 0, -0.16, -1.20 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(supportParts, "BipodLeft", { 0.07, 0.52, 0.07 }, { -0.18, -0.33, -1.24 }, { -6, 0, -15 }, "Steel", "Metal", "Block", "Static")
add(supportParts, "BipodRight", { 0.07, 0.52, 0.07 }, { 0.18, -0.33, -1.24 }, { -6, 0, 15 }, "Steel", "Metal", "Block", "Static")
add(supportParts, "EjectionPort", { 0.025, 0.15, 0.35 }, { 0.223, 0.07, -0.07 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(supportParts, "FeedCoverAccent", { 0.24, 0.035, 0.30 }, { 0, 0.382, 0.03 }, { 0, 0, 0 }, "SignalLime", "Neon", "Block", "Static")
add(supportParts, "AmmoIndicator", { 0.035, 0.09, 0.20 }, { 0.221, 0.19, 0.02 }, { 0, 0, 0 }, "SignalOrange", "Neon", "Block", "Static")
add(supportParts, "HandguardVentLeft", { 0.04, 0.13, 0.42 }, { -0.22, 0.03, -0.90 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(supportParts, "HandguardVentRight", { 0.04, 0.13, 0.42 }, { 0.22, 0.03, -0.90 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(supportParts, "CarryHandleGrip", { 0.20, 0.055, 0.42 }, { 0, 0.442, -0.28 }, { 0, 0, 0 }, "SignalLime", "Neon", "Block", "Static")
add(supportParts, "BipodHingeLeft", { 0.13, 0.13, 0.08 }, { -0.18, -0.16, -1.24 }, { 0, 0, 0 }, "SignalLime", "Metal", "Cylinder", "Static")
add(supportParts, "BipodHingeRight", { 0.13, 0.13, 0.08 }, { 0.18, -0.16, -1.24 }, { 0, 0, 0 }, "SignalLime", "Metal", "Cylinder", "Static")
add(supportParts, "MuzzleBand", { 0.09, 0.22, 0.22 }, { 0, 0.04, -2.30 }, { 0, 90, 0 }, "SignalOrange", "Metal", "Cylinder", "Static")
add(supportParts, "ReceiverLowerBevel", { 0.38, 0.18, 0.50 }, { 0, -0.20, 0.04 }, { 0, 180, 0 }, "Gunmetal", "Metal", "Wedge", "Static")
add(supportParts, "StockCombBevel", { 0.40, 0.15, 0.54 }, { 0, 0.24, 0.66 }, { 0, 0, 0 }, "Olive", "SmoothPlastic", "Wedge", "Static")
add(supportParts, "FeedHingeLeft", { 0.08, 0.12, 0.12 }, { -0.18, 0.34, 0.22 }, { 0, 90, 0 }, "Steel", "Metal", "Cylinder", "Static")
add(supportParts, "FeedHingeRight", { 0.08, 0.12, 0.12 }, { 0.18, 0.34, 0.22 }, { 0, 90, 0 }, "Steel", "Metal", "Cylinder", "Static")
add(supportParts, "BarrelCollar", { 0.14, 0.16, 0.16 }, { 0, 0.04, -1.38 }, { 0, 90, 0 }, "SignalOrange", "Metal", "Cylinder", "Static")
add(supportParts, "HeatVentLeft", { 0.035, 0.08, 0.36 }, { -0.21, 0.12, -0.88 }, { 0, 0, 0 }, "SignalLime", "Neon", "Block", "Static")
add(supportParts, "HeatVentRight", { 0.035, 0.08, 0.36 }, { 0.21, 0.12, -0.88 }, { 0, 0, 0 }, "SignalLime", "Neon", "Block", "Static")
add(supportParts, "MagazineBasePlate", { 0.56, 0.07, 0.45 }, { 0, -0.70, -0.23 }, { -3, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
addArms(supportParts, -0.79, -0.22, -7)

local marksmanParts = {}
addRoot(marksmanParts)
add(marksmanParts, "Receiver", { 0.34, 0.27, 0.83 }, { 0, -0.01, 0.02 }, { 0, 0, 0 }, "Gunmetal", "Metal", "Block", "Static")
add(marksmanParts, "UpperReceiver", { 0.30, 0.12, 0.92 }, { 0, 0.18, -0.10 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(marksmanParts, "Handguard", { 0.31, 0.27, 1.02 }, { 0, 0.02, -0.91 }, { 0, 0, 0 }, "Tan", "SmoothPlastic", "Block", "Static")
add(marksmanParts, "HandguardRail", { 0.14, 0.055, 0.94 }, { 0, 0.19, -0.91 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(marksmanParts, "Barrel", { 1.20, 0.085, 0.085 }, { 0, 0.04, -1.94 }, { 0, 90, 0 }, "GunBlack", "Metal", "Cylinder", "Static")
add(marksmanParts, "Muzzle", { 0.44, 0.18, 0.18 }, { 0, 0.04, -2.76 }, { 0, 90, 0 }, "Steel", "Metal", "Cylinder", "Muzzle")
add(marksmanParts, "Stock", { 0.36, 0.32, 0.76 }, { 0, 0.01, 0.67 }, { 0, 0, 0 }, "Tan", "SmoothPlastic", "Block", "Static")
add(marksmanParts, "ButtPad", { 0.40, 0.41, 0.14 }, { 0, -0.02, 1.08 }, { 0, 0, 0 }, "GunBlack", "SmoothPlastic", "Block", "Static")
add(marksmanParts, "CheekRest", { 0.31, 0.13, 0.50 }, { 0, 0.25, 0.68 }, { 0, 0, 0 }, "GunBlack", "SmoothPlastic", "Block", "Static")
add(marksmanParts, "PistolGrip", { 0.22, 0.48, 0.24 }, { 0, -0.34, 0.30 }, { -12, 0, 0 }, "GunBlack", "SmoothPlastic", "Block", "Static")
add(marksmanParts, "Magazine", { 0.24, 0.43, 0.29 }, { 0, -0.34, -0.24 }, { -5, 0, 0 }, "Tan", "Metal", "Block", "Magazine")
add(marksmanParts, "TopRail", { 0.15, 0.06, 1.30 }, { 0, 0.275, -0.22 }, { 0, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(marksmanParts, "ScopeTube", { 0.92, 0.17, 0.17 }, { 0, 0.47, -0.24 }, { 0, 90, 0 }, "GunBlack", "Metal", "Cylinder", "Static")
add(marksmanParts, "ScopeFront", { 0.24, 0.25, 0.25 }, { 0, 0.47, -0.79 }, { 0, 90, 0 }, "Steel", "Metal", "Cylinder", "Static")
add(marksmanParts, "ScopeRear", { 0.20, 0.23, 0.23 }, { 0, 0.47, 0.28 }, { 0, 90, 0 }, "Steel", "Metal", "Cylinder", "Static")
add(marksmanParts, "ScopeLens", { 0.025, 0.20, 0.20 }, { 0, 0.47, -0.925 }, { 0, 90, 0 }, "Lens", "Glass", "Cylinder", "Static", 0.22)
add(marksmanParts, "ScopeMountFront", { 0.07, 0.19, 0.07 }, { 0, 0.34, -0.50 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(marksmanParts, "ScopeMountRear", { 0.07, 0.19, 0.07 }, { 0, 0.34, 0.05 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(marksmanParts, "EjectionPort", { 0.025, 0.13, 0.33 }, { 0.183, 0.07, -0.04 }, { 0, 0, 0 }, "Steel", "Metal", "Block", "Static")
add(marksmanParts, "ScopeStatusRail", { 0.035, 0.045, 0.42 }, { 0.10, 0.535, -0.22 }, { 0, 0, 0 }, "SignalCyan", "Neon", "Block", "Static")
add(marksmanParts, "ScopeDialLeft", { 0.10, 0.11, 0.11 }, { -0.13, 0.48, -0.22 }, { 0, 90, 0 }, "SignalCyan", "Metal", "Cylinder", "Static")
add(marksmanParts, "ScopeDialRight", { 0.10, 0.11, 0.11 }, { 0.13, 0.48, -0.22 }, { 0, 90, 0 }, "SignalCyan", "Metal", "Cylinder", "Static")
add(marksmanParts, "HandguardAccentLeft", { 0.035, 0.07, 0.54 }, { -0.175, 0.09, -0.91 }, { 0, 0, 0 }, "SignalCyan", "Neon", "Block", "Static")
add(marksmanParts, "HandguardAccentRight", { 0.035, 0.07, 0.54 }, { 0.175, 0.09, -0.91 }, { 0, 0, 0 }, "SignalCyan", "Neon", "Block", "Static")
add(marksmanParts, "MagazineWitness", { 0.03, 0.18, 0.09 }, { 0.135, -0.34, -0.24 }, { -5, 0, 0 }, "SignalOrange", "SmoothPlastic", "Block", "Static")
add(marksmanParts, "StockCheekAccent", { 0.20, 0.035, 0.34 }, { 0, 0.325, 0.68 }, { 0, 0, 0 }, "SignalCyan", "Neon", "Block", "Static")
add(marksmanParts, "MuzzleBand", { 0.09, 0.20, 0.20 }, { 0, 0.04, -2.58 }, { 0, 90, 0 }, "SignalOrange", "Metal", "Cylinder", "Static")
add(marksmanParts, "ReceiverLowerBevel", { 0.32, 0.16, 0.46 }, { 0, -0.17, 0.04 }, { 0, 180, 0 }, "Gunmetal", "Metal", "Wedge", "Static")
add(marksmanParts, "HandguardTopBevel", { 0.29, 0.11, 0.84 }, { 0, 0.20, -0.90 }, { 0, 180, 0 }, "Tan", "Metal", "Wedge", "Static")
add(marksmanParts, "StockTopBevel", { 0.34, 0.14, 0.54 }, { 0, 0.22, 0.68 }, { 0, 0, 0 }, "Tan", "SmoothPlastic", "Wedge", "Static")
add(marksmanParts, "ScopeShadeFront", { 0.16, 0.28, 0.28 }, { 0, 0.47, -0.86 }, { 0, 90, 0 }, "GunBlack", "Metal", "Cylinder", "Static")
add(marksmanParts, "BoltHandleStem", { 0.18, 0.045, 0.045 }, { 0.26, 0.08, 0.18 }, { 0, 0, 0 }, "Steel", "Metal", "Cylinder", "Static")
add(marksmanParts, "BoltHandleKnob", { 0.09, 0.09, 0.09 }, { 0.36, 0.08, 0.18 }, { 0, 0, 0 }, "SignalCyan", "Metal", "Cylinder", "Static")
add(marksmanParts, "MagazineBasePlate", { 0.28, 0.06, 0.31 }, { 0, -0.56, -0.26 }, { -5, 0, 0 }, "GunBlack", "Metal", "Block", "Static")
add(marksmanParts, "ScopeReticleEmitter", { 0.035, 0.09, 0.09 }, { 0, 0.47, -0.91 }, { 0, 90, 0 }, "SignalCyan", "Neon", "Cylinder", "Static")
addArms(marksmanParts, -0.84, -0.20, -6)

RifleViewmodelSpec.Profiles.ASSAULT = {
	Id = "ASSAULT",
	WeaponName = "AR-27 突击步枪",
	Silhouette = "COMPACT_CARBINE",
	BaseOffset = { 0.18, 0, 0 },
	MuzzleFlashParticles = 3,
	Parts = assaultParts,
}
RifleViewmodelSpec.Profiles.SUPPORT = {
	Id = "SUPPORT",
	WeaponName = "MG-60 轻机枪",
	Silhouette = "BOX_MAG_BIPOD_LMG",
	BaseOffset = { 0.28, 0, 0 },
	MuzzleFlashParticles = 4,
	Parts = supportParts,
}
RifleViewmodelSpec.Profiles.MARKSMAN = {
	Id = "MARKSMAN",
	WeaponName = "DMR-52 精确步枪",
	Silhouette = "LONG_SCOPE_DMR",
	BaseOffset = { 0.36, 0, -0.02 },
	MuzzleFlashParticles = 2,
	Parts = marksmanParts,
}

function RifleViewmodelSpec.ResolveProfile(profileId)
	return if typeof(profileId) == "string" then RifleViewmodelSpec.Profiles[profileId] else nil
end

RifleViewmodelSpec.Parts = RifleViewmodelSpec.Profiles[RifleViewmodelSpec.DefaultProfileId].Parts

return RifleViewmodelSpec
