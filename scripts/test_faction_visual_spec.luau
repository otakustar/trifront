local Spec = require("../src/shared/FactionVisualSpec")
local BaseSectorLayout = require("../src/shared/BaseSectorLayout")
local TankVisualSpec = require("../src/shared/TankVisualSpec")
local JetVisualSpec = require("../src/shared/JetVisualSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function finiteInteger(value)
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
		and value == math.floor(value)
end

local function validRgb(value)
	return type(value) == "table"
		and #value == 3
		and finiteInteger(value[1])
		and finiteInteger(value[2])
		and finiteInteger(value[3])
		and value[1] >= 0
		and value[1] <= 255
		and value[2] >= 0
		and value[2] <= 255
		and value[3] >= 0
		and value[3] <= 255
end

local function luminance(value)
	return value[1] * 0.2126 + value[2] * 0.7152 + value[3] * 0.0722
end

local function chroma(value)
	return math.max(value[1], value[2], value[3]) - math.min(value[1], value[2], value[3])
end

local function value(valueRgb)
	return math.max(valueRgb[1], valueRgb[2], valueRgb[3])
end

local function distance(left, right)
	local red = left[1] - right[1]
	local green = left[2] - right[2]
	local blue = left[3] - right[3]
	return math.sqrt(red * red + green * green + blue * blue)
end

local function sameRgb(left, right)
	return left[1] == right[1] and left[2] == right[2] and left[3] == right[3]
end

check(Spec.Version == 5, "faction visual version mismatch")
check(Spec.IdentityPolicyVersion == 1, "faction identity policy version mismatch")
check(Spec.DefaultChromaMinimum >= 80, "faction structural colors are allowed to become muted")
check(Spec.DefaultValueMinimum >= 180, "faction structural colors are allowed to become too dark")
check(Spec.DefaultSeparationMinimum >= 50, "faction structural colors are allowed to converge")
check(#Spec.FactionOrder == 3, "faction visual faction count mismatch")
check(#Spec.DomainOrder == 3, "faction visual domain count mismatch")
check(Spec.ResolvePaletteKey("UNKNOWN") == "Neutral", "unknown faction did not use neutral fallback")
check(Spec.ResolvePaletteKey(nil) == "Neutral", "nil faction did not use neutral fallback")
check(Spec.ResolveColor("Vanguard", "Tank", "Team") == nil, "dynamic team color resolved as structural color")
check(Spec.ResolveColor("Vanguard", "Tank", "TeamDark") == nil, "dynamic dark team color resolved as structural color")
check(Spec.ResolveColor("Vanguard", "Unknown", "ArmorBase") == nil, "unknown domain resolved")

local totalColors = 0
local seenFactions = {}
for _, factionKey in Spec.FactionOrder do
	check(not seenFactions[factionKey], "duplicate faction: " .. factionKey)
	seenFactions[factionKey] = true
	local factionColorCount = 0
	for _, domain in Spec.DomainOrder do
		local palette = Spec.ResolvePalette(factionKey, domain)
		check(palette ~= nil, string.format("palette missing: %s/%s", factionKey, domain))
		local keys = Spec.DomainColorKeys[domain]
		check(type(keys) == "table" and #keys > 0, "domain color keys missing: " .. domain)
		for _, colorKey in keys do
			local configuredColor = palette[colorKey]
			check(validRgb(configuredColor), string.format("configured RGB missing: %s/%s/%s", factionKey, domain, colorKey))
			check(
				sameRgb(Spec.ResolveColor(factionKey, domain, colorKey), configuredColor),
				string.format("resolved RGB mismatch: %s/%s/%s", factionKey, domain, colorKey)
			)
			factionColorCount += 1
		end
	end
	check(Spec.CountConfiguredColors(factionKey) == factionColorCount, "configured color count mismatch: " .. factionKey)
	check(factionColorCount == 36, "faction visual palette count changed: " .. factionKey)
	totalColors = factionColorCount
end

local usedKeys = { Base = {}, Tank = {}, Jet = {} }
local function record(domain, colorKey)
	if not Spec.DynamicColorKeys[colorKey] then
		usedKeys[domain][colorKey] = true
	end
end

record("Base", "Concrete")
record("Base", "Asphalt")
for _, part in BaseSectorLayout.Parts do
	record("Base", part.Color)
	if part.Light then
		record("Base", part.Light.Color)
	end
end
for _, variant in BaseSectorLayout.Variants do
	for _, part in variant do
		record("Base", part.Color)
	end
end
for _, part in TankVisualSpec.BodyParts do
	record("Tank", part.Color)
	if part.Light then
		record("Tank", part.Light.Color)
	end
end
for _, part in TankVisualSpec.TurretParts do
	record("Tank", part.Color)
	if part.Light then
		record("Tank", part.Light.Color)
	end
end
for _, part in TankVisualSpec.GunParts do
	record("Tank", part.Color)
	if part.Light then
		record("Tank", part.Light.Color)
	end
end
for _, part in JetVisualSpec.Parts do
	record("Jet", part.Color)
end

for domain, keys in usedKeys do
	for colorKey in keys do
		for _, factionKey in Spec.FactionOrder do
			local palette = Spec.ResolvePalette(factionKey, domain)
			check(
				palette ~= nil and validRgb(palette[colorKey]),
				string.format("layout color not covered: %s/%s/%s", factionKey, domain, colorKey)
			)
		end
	end
end

local defaults = { Base = "Concrete", Tank = "ArmorBase", Jet = "Airframe" }
local teamColors = {
	Vanguard = { 220, 55, 55 },
	Aegis = { 50, 125, 235 },
	Nomad = { 80, 190, 90 },
}
for domain, colorKey in defaults do
	local first = Spec.ResolveColor("Vanguard", domain, colorKey)
	local second = Spec.ResolveColor("Aegis", domain, colorKey)
	local third = Spec.ResolveColor("Nomad", domain, colorKey)
	check(not sameRgb(first, second), "Vanguard and Aegis share " .. domain .. " default color")
	check(not sameRgb(first, third), "Vanguard and Nomad share " .. domain .. " default color")
	check(not sameRgb(second, third), "Aegis and Nomad share " .. domain .. " default color")
	check(
		distance(first, second) >= Spec.DefaultSeparationMinimum
			and distance(first, third) >= Spec.DefaultSeparationMinimum
			and distance(second, third) >= Spec.DefaultSeparationMinimum,
		"faction structural identity is too similar: " .. domain
	)
	for _, factionKey in Spec.FactionOrder do
		local baseColor = Spec.ResolveColor(factionKey, domain, colorKey)
		check(
			chroma(baseColor) >= Spec.DefaultChromaMinimum,
			string.format("structural color is too muted: %s/%s", factionKey, domain)
		)
		check(
			value(baseColor) >= Spec.DefaultValueMinimum,
			string.format("structural color is too dark: %s/%s", factionKey, domain)
		)
		check(distance(baseColor, teamColors[factionKey]) >= 55, string.format("highlight contrast too low: %s/%s", factionKey, domain))
	end
end

for _, factionKey in Spec.FactionOrder do
	check(
		luminance(Spec.ResolveColor(factionKey, "Base", "ConcreteDark"))
			< luminance(Spec.ResolveColor(factionKey, "Base", "Concrete")),
		"base concrete hierarchy mismatch: " .. factionKey
	)
	check(
		luminance(Spec.ResolveColor(factionKey, "Base", "MetalDark"))
			< luminance(Spec.ResolveColor(factionKey, "Base", "Metal")),
		"base metal hierarchy mismatch: " .. factionKey
	)
	check(
		luminance(Spec.ResolveColor(factionKey, "Tank", "ArmorDark"))
			< luminance(Spec.ResolveColor(factionKey, "Tank", "ArmorBase")),
		"tank armor hierarchy mismatch: " .. factionKey
	)
	check(
		luminance(Spec.ResolveColor(factionKey, "Jet", "AirframeDark"))
			< luminance(Spec.ResolveColor(factionKey, "Jet", "Airframe")),
		"jet airframe hierarchy mismatch: " .. factionKey
	)
end

local neutralConcrete = Spec.ResolveColor("Neutral", "Base", "Concrete")
check(sameRgb(Spec.ResolveColor("UNKNOWN", "Base", "Concrete"), neutralConcrete), "unknown faction fallback mismatch")
check(sameRgb(Spec.ResolveColor("UNKNOWN", "Base", "UNKNOWN"), neutralConcrete), "unknown color fallback mismatch")

print(string.format(
	"FACTION_VISUAL_SPEC_OK cases=%d factions=%d domains=%d colors_per_faction=%d",
	cases,
	#Spec.FactionOrder,
	#Spec.DomainOrder,
	totalColors
))
