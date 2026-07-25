--!strict

export type RGB = { number }
export type Palette = { [string]: RGB }

local FactionVisualSpec = {
	Version = 5,
	IdentityPolicyVersion = 1,
	DefaultChromaMinimum = 80,
	DefaultValueMinimum = 180,
	DefaultSeparationMinimum = 50,
	FallbackFactionKey = "Neutral",
	FactionOrder = { "Vanguard", "Aegis", "Nomad" },
	DomainOrder = { "Base", "Tank", "Jet" },
	DomainDefaults = {
		Base = "Concrete",
		Tank = "ArmorBase",
		Jet = "Airframe",
	},
	DomainColorKeys = {
		Base = {
			"Concrete",
			"ConcreteDark",
			"Metal",
			"MetalDark",
			"Glass",
			"Sandbag",
			"Crate",
			"Earth",
			"EarthDark",
			"BurntMetal",
			"Asphalt",
			"Marking",
			"WarmLight",
			"WarningRed",
		},
		Tank = {
			"ArmorBase",
			"ArmorDark",
			"Track",
			"Wheel",
			"Exhaust",
			"Glass",
			"LightWhite",
			"LightRed",
			"Gunmetal",
		},
		Jet = {
			"Airframe",
			"AirframeDark",
			"Cockpit",
			"Canopy",
			"Intake",
			"Engine",
			"Afterburner",
			"Gunmetal",
			"NavRed",
			"NavGreen",
			"NavWhite",
			"Gear",
			"Wheel",
		},
	},
	DynamicColorKeys = {
		Team = true,
		TeamDark = true,
	},
}

local function rgb(red: number, green: number, blue: number): RGB
	return { red, green, blue }
end

local function clonePalette(source: Palette): Palette
	local result: Palette = {}
	for colorKey, value in source do
		result[colorKey] = rgb(value[1], value[2], value[3])
	end
	return result
end

local function themedPalette(source: Palette, overrides: Palette): Palette
	local result = clonePalette(source)
	for colorKey, value in overrides do
		result[colorKey] = rgb(value[1], value[2], value[3])
	end
	return result
end

local neutralBase: Palette = {
	Concrete = rgb(104, 106, 106),
	ConcreteDark = rgb(62, 66, 69),
	Metal = rgb(88, 94, 99),
	MetalDark = rgb(31, 35, 39),
	Glass = rgb(107, 187, 210),
	Sandbag = rgb(127, 113, 78),
	Crate = rgb(105, 76, 45),
	Earth = rgb(91, 76, 55),
	EarthDark = rgb(52, 45, 37),
	BurntMetal = rgb(55, 50, 47),
	Asphalt = rgb(58, 59, 61),
	Marking = rgb(235, 229, 200),
	WarmLight = rgb(255, 221, 164),
	WarningRed = rgb(234, 62, 53),
}

local neutralTank: Palette = {
	ArmorBase = rgb(73, 78, 72),
	ArmorDark = rgb(46, 50, 49),
	Track = rgb(27, 29, 31),
	Wheel = rgb(48, 51, 52),
	Exhaust = rgb(41, 43, 43),
	Glass = rgb(75, 145, 178),
	LightWhite = rgb(255, 238, 187),
	LightRed = rgb(212, 42, 35),
	Gunmetal = rgb(58, 62, 62),
}

local neutralJet: Palette = {
	Airframe = rgb(115, 121, 122),
	AirframeDark = rgb(54, 60, 63),
	Cockpit = rgb(30, 34, 38),
	Canopy = rgb(72, 145, 184),
	Intake = rgb(18, 22, 25),
	Engine = rgb(35, 37, 39),
	Afterburner = rgb(255, 149, 75),
	Gunmetal = rgb(58, 62, 62),
	NavRed = rgb(226, 52, 47),
	NavGreen = rgb(53, 226, 126),
	NavWhite = rgb(238, 244, 255),
	Gear = rgb(105, 110, 112),
	Wheel = rgb(28, 30, 32),
}

local palettes: { [string]: { [string]: Palette } } = {
	Neutral = {
		Base = clonePalette(neutralBase),
		Tank = clonePalette(neutralTank),
		Jet = clonePalette(neutralJet),
	},
	Vanguard = {
		Base = themedPalette(neutralBase, {
			Concrete = rgb(198, 104, 78),
			ConcreteDark = rgb(72, 38, 38),
			Metal = rgb(194, 86, 72),
			MetalDark = rgb(48, 24, 29),
			Glass = rgb(96, 194, 220),
			Sandbag = rgb(153, 103, 63),
			Crate = rgb(136, 64, 38),
			Earth = rgb(120, 59, 46),
			EarthDark = rgb(65, 31, 29),
			BurntMetal = rgb(72, 38, 39),
			Asphalt = rgb(68, 43, 47),
			Marking = rgb(255, 222, 186),
		}),
		Tank = themedPalette(neutralTank, {
			ArmorBase = rgb(224, 112, 48),
			ArmorDark = rgb(84, 28, 36),
			Glass = rgb(52, 202, 238),
			Gunmetal = rgb(92, 40, 48),
		}),
		Jet = themedPalette(neutralJet, {
			Airframe = rgb(230, 120, 46),
			AirframeDark = rgb(84, 28, 38),
			Canopy = rgb(52, 198, 244),
			Engine = rgb(48, 29, 33),
			Afterburner = rgb(255, 88, 36),
			Gunmetal = rgb(90, 42, 50),
			Gear = rgb(132, 78, 76),
		}),
	},
	Aegis = {
		Base = themedPalette(neutralBase, {
			Concrete = rgb(94, 150, 198),
			ConcreteDark = rgb(36, 58, 86),
			Metal = rgb(66, 132, 210),
			MetalDark = rgb(19, 38, 70),
			Glass = rgb(55, 188, 235),
			Sandbag = rgb(105, 120, 95),
			Crate = rgb(70, 86, 74),
			Earth = rgb(66, 87, 79),
			EarthDark = rgb(33, 50, 54),
			BurntMetal = rgb(39, 57, 75),
			Asphalt = rgb(39, 55, 75),
			Marking = rgb(214, 238, 255),
		}),
		Tank = themedPalette(neutralTank, {
			ArmorBase = rgb(60, 184, 226),
			ArmorDark = rgb(20, 52, 110),
			Glass = rgb(32, 212, 255),
			Gunmetal = rgb(30, 70, 126),
		}),
		Jet = themedPalette(neutralJet, {
			Airframe = rgb(72, 190, 220),
			AirframeDark = rgb(22, 54, 108),
			Canopy = rgb(38, 210, 255),
			Engine = rgb(25, 46, 82),
			Afterburner = rgb(76, 220, 255),
			Gunmetal = rgb(35, 70, 118),
			Gear = rgb(76, 122, 162),
		}),
	},
	Nomad = {
		Base = themedPalette(neutralBase, {
			Concrete = rgb(148, 184, 52),
			ConcreteDark = rgb(49, 70, 35),
			Metal = rgb(108, 177, 48),
			MetalDark = rgb(31, 55, 27),
			Glass = rgb(66, 191, 169),
			Sandbag = rgb(161, 132, 60),
			Crate = rgb(132, 94, 36),
			Earth = rgb(119, 101, 47),
			EarthDark = rgb(62, 55, 27),
			BurntMetal = rgb(58, 68, 35),
			Asphalt = rgb(55, 69, 40),
			Marking = rgb(245, 228, 149),
		}),
		Tank = themedPalette(neutralTank, {
			ArmorBase = rgb(170, 220, 34),
			ArmorDark = rgb(40, 82, 26),
			Glass = rgb(40, 220, 172),
			Gunmetal = rgb(52, 92, 30),
		}),
		Jet = themedPalette(neutralJet, {
			Airframe = rgb(170, 220, 38),
			AirframeDark = rgb(42, 82, 30),
			Canopy = rgb(42, 220, 176),
			Engine = rgb(37, 61, 31),
			Afterburner = rgb(194, 255, 56),
			Gunmetal = rgb(56, 88, 36),
			Gear = rgb(112, 132, 70),
		}),
	},
}

FactionVisualSpec.Palettes = palettes

function FactionVisualSpec.ResolvePaletteKey(factionKey: unknown): string
	if typeof(factionKey) == "string" and palettes[factionKey] then
		return factionKey
	end
	return FactionVisualSpec.FallbackFactionKey
end

function FactionVisualSpec.ResolvePalette(factionKey: unknown, domain: unknown): Palette?
	if typeof(domain) ~= "string" then
		return nil
	end
	local paletteKey = FactionVisualSpec.ResolvePaletteKey(factionKey)
	return palettes[paletteKey][domain]
end

function FactionVisualSpec.ResolveColor(factionKey: unknown, domain: unknown, colorKey: unknown): RGB?
	if typeof(domain) ~= "string"
		or typeof(colorKey) ~= "string"
		or FactionVisualSpec.DynamicColorKeys[colorKey] == true
	then
		return nil
	end
	local palette = FactionVisualSpec.ResolvePalette(factionKey, domain)
	local defaultKey = FactionVisualSpec.DomainDefaults[domain]
	if not palette or not defaultKey then
		return nil
	end
	return palette[colorKey] or palette[defaultKey]
end

function FactionVisualSpec.CountConfiguredColors(factionKey: unknown): number
	local count = 0
	for _, domain in FactionVisualSpec.DomainOrder do
		local palette = FactionVisualSpec.ResolvePalette(factionKey, domain)
		if palette then
			for _ in palette do
				count += 1
			end
		end
	end
	return count
end

return FactionVisualSpec
