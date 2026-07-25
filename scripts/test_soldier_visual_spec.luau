local Spec = require("../src/shared/SoldierVisualSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function validRgb(value)
	return type(value) == "table"
		and #value == 3
		and type(value[1]) == "number"
		and type(value[2]) == "number"
		and type(value[3]) == "number"
		and value[1] >= 0 and value[1] <= 255
		and value[2] >= 0 and value[2] <= 255
		and value[3] >= 0 and value[3] <= 255
end

local function chroma(value)
	return math.max(value[1], value[2], value[3]) - math.min(value[1], value[2], value[3])
end

local function distance(left, right)
	local red = left[1] - right[1]
	local green = left[2] - right[2]
	local blue = left[3] - right[3]
	return math.sqrt(red * red + green * green + blue * blue)
end

check(Spec.Version == 2, "soldier visual version mismatch")
check(Spec.ModelName == "TriFrontSoldierVisual", "soldier visual model name mismatch")
check(Spec.StandardPartCount == 32, "standard soldier part count mismatch")
check(Spec.ReinforcedPartCount == 40, "reinforced soldier part count mismatch")
check(#Spec.Parts == Spec.ReinforcedPartCount, "soldier part catalog mismatch")
check(#Spec.FactionOrder == 3, "soldier faction count mismatch")
check(Spec.ResolveFactionKey("UNKNOWN") == "Neutral", "soldier fallback faction mismatch")

local names = {}
local standardCount = 0
local reinforcedCount = 0
local wedgeCount = 0
local emissiveCount = 0
for _, part in Spec.Parts do
	check(type(part.Name) == "string" and part.Name ~= "", "soldier part name missing")
	check(not names[part.Name], "duplicate soldier visual part: " .. part.Name)
	names[part.Name] = true
	check(type(part.AnchorR15) == "string" and part.AnchorR15 ~= "", part.Name .. " R15 anchor missing")
	check(type(part.AnchorR6) == "string" and part.AnchorR6 ~= "", part.Name .. " R6 anchor missing")
	check(#part.Size == 3 and #part.Position == 3 and #part.Rotation == 3, part.Name .. " transform mismatch")
	for index = 1, 3 do
		check(part.Size[index] > 0, part.Name .. " size is not positive")
	end
	check(part.Material == "Metal"
		or part.Material == "SmoothPlastic"
		or part.Material == "Fabric"
		or part.Material == "Glass"
		or part.Material == "Neon", part.Name .. " material mismatch")
	check(part.Shape == "Block" or part.Shape == "Cylinder" or part.Shape == "Wedge", part.Name .. " shape mismatch")
	if part.Shape == "Wedge" then
		wedgeCount += 1
	end
	if part.Color == "Emissive" then
		emissiveCount += 1
	end
	if Spec.ShouldIncludePart(part, "ARMOR_STANDARD") then
		standardCount += 1
	end
	if Spec.ShouldIncludePart(part, "ARMOR_REINFORCED") then
		reinforcedCount += 1
	end
end
check(standardCount == Spec.StandardPartCount, "standard resolved soldier part count mismatch")
check(reinforcedCount == Spec.ReinforcedPartCount, "reinforced resolved soldier part count mismatch")
check(Spec.ResolveProfile("ARMOR_STANDARD").PartCount == standardCount, "standard profile count mismatch")
check(Spec.ResolveProfile("ARMOR_REINFORCED").PartCount == reinforcedCount, "reinforced profile count mismatch")
check(Spec.ResolveProfile("UNKNOWN").ArmorId == "ARMOR_STANDARD", "unknown armor fallback mismatch")

local armorColors = {}
for _, factionKey in Spec.FactionOrder do
	local palette = Spec.ResolvePalette(factionKey)
	check(type(palette) == "table", "soldier palette missing: " .. factionKey)
	for _, colorKey in Spec.PaletteKeys do
		check(validRgb(palette[colorKey]), string.format("soldier color missing: %s/%s", factionKey, colorKey))
	end
	check(chroma(palette.Armor) >= 100, "soldier armor is too muted: " .. factionKey)
	check(chroma(palette.Emissive) >= 100, "soldier emissive identity is too muted: " .. factionKey)
	armorColors[factionKey] = palette.Armor
end
check(distance(armorColors.Vanguard, armorColors.Aegis) >= 100, "Vanguard/Aegis soldier identity too similar")
check(distance(armorColors.Vanguard, armorColors.Nomad) >= 100, "Vanguard/Nomad soldier identity too similar")
check(distance(armorColors.Aegis, armorColors.Nomad) >= 100, "Aegis/Nomad soldier identity too similar")

check(names.HelmetShell and names.TacticalVisor and names.ChestPlate, "soldier head/chest silhouette missing")
check(names.LeftShoulderPad and names.RightShoulderPad, "soldier shoulder silhouette missing")
check(names.TacticalBackpack and names.RadioAntenna, "soldier field equipment missing")
check(names.HelmetRailLeft and names.HelmetRailRight, "soldier helmet rail detail missing")
check(names.ChestPouchLeft and names.ChestPouchRight, "soldier chest equipment missing")
check(names.LeftKneePad and names.RightKneePad, "soldier knee protection missing")
check(names.LeftThighPlate and names.RightThighPlate, "reinforced soldier thigh plates missing")
check(names.LeftForearmPlate and names.RightForearmPlate, "reinforced soldier forearm plates missing")
check(names.HelmetSlantLeft and names.HelmetSlantRight, "soldier helmet bevel silhouette missing")
check(names.ChestBevelLeft and names.ChestBevelRight, "soldier chest bevel silhouette missing")
check(names.BackpackCanisterLeft and names.BackpackCanisterRight, "soldier backpack canisters missing")
check(names.LeftBootGuard and names.RightBootGuard, "soldier boot protection missing")
check(names.ReinforcedForearmSignalLeft and names.ReinforcedForearmSignalRight,
	"reinforced soldier signal detail missing")
check(wedgeCount >= 6, "soldier angled armor budget too low")
check(emissiveCount >= 6, "soldier luminous identity budget too low")

print(string.format(
	"SOLDIER_VISUAL_SPEC_OK cases=%d factions=%d parts=%d/%d",
	cases,
	#Spec.FactionOrder,
	standardCount,
	reinforcedCount
))
