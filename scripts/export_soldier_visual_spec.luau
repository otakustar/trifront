local Spec = require("../src/shared/SoldierVisualSpec")

print(string.format("SPEC\t%d\t%d\t%d", Spec.Version, Spec.StandardPartCount, Spec.ReinforcedPartCount))
for _, factionKey in Spec.FactionOrder do
	local palette = Spec.ResolvePalette(factionKey)
	for _, colorKey in Spec.PaletteKeys do
		local color = palette[colorKey]
		print(string.format(
			"PALETTE\t%s\t%s\t%d\t%d\t%d",
			factionKey,
			colorKey,
			color[1],
			color[2],
			color[3]
		))
	end
end
for _, part in Spec.Parts do
	print(table.concat({
		"PART",
		part.Name,
		part.AnchorR15,
		part.AnchorR6,
		string.format("%.6f", part.Size[1]),
		string.format("%.6f", part.Size[2]),
		string.format("%.6f", part.Size[3]),
		string.format("%.6f", part.Position[1]),
		string.format("%.6f", part.Position[2]),
		string.format("%.6f", part.Position[3]),
		string.format("%.6f", part.Rotation[1]),
		string.format("%.6f", part.Rotation[2]),
		string.format("%.6f", part.Rotation[3]),
		part.Color,
		part.Material,
		part.Shape,
		part.MinimumArmorId,
	}, "\t"))
end
