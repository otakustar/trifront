local RifleViewmodelSpec = require("../src/shared/RifleViewmodelSpec")

print(string.format(
	"SPEC\t%d\t%s\t%d",
	RifleViewmodelSpec.Version,
	RifleViewmodelSpec.DefaultProfileId,
	RifleViewmodelSpec.PartBudget
))

for _, profileId in RifleViewmodelSpec.ProfileOrder do
	local profile = RifleViewmodelSpec.ResolveProfile(profileId)
	assert(profile ~= nil, "viewmodel profile missing: " .. profileId)
	print(table.concat({
		"PROFILE",
		profile.Id,
		profile.WeaponName,
		profile.Silhouette,
		tostring(profile.MuzzleFlashParticles),
		tostring(#profile.Parts),
	}, "\t"))
	for _, part in profile.Parts do
		print(table.concat({
			"PART",
			profile.Id,
			part.Name,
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
			part.Role,
			string.format("%.6f", part.Transparency or 0),
		}, "\t"))
	end
end
