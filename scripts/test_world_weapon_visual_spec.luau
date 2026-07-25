local InfantryLoadoutSpec = require("../src/shared/InfantryLoadoutSpec")
local RifleViewmodelSpec = require("../src/shared/RifleViewmodelSpec")
local WorldWeaponVisualSpec = require("../src/shared/WorldWeaponVisualSpec")

local spec = WorldWeaponVisualSpec.Build(RifleViewmodelSpec)

local function finite(value)
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function sameTriple(left, right)
	return left[1] == right[1] and left[2] == right[2] and left[3] == right[3]
end

local function rotateX(x, y, z, angle)
	local cosine = math.cos(angle)
	local sine = math.sin(angle)
	return x, y * cosine - z * sine, y * sine + z * cosine
end

local function rotateY(x, y, z, angle)
	local cosine = math.cos(angle)
	local sine = math.sin(angle)
	return x * cosine + z * sine, y, -x * sine + z * cosine
end

local function rotateZ(x, y, z, angle)
	local cosine = math.cos(angle)
	local sine = math.sin(angle)
	return x * cosine - y * sine, x * sine + y * cosine, z
end

local function rotateCFrameAngles(x, y, z, rotation)
	x, y, z = rotateZ(x, y, z, math.rad(rotation[3]))
	x, y, z = rotateY(x, y, z, math.rad(rotation[2]))
	return rotateX(x, y, z, math.rad(rotation[1]))
end

assert(spec.Version == 7, "world weapon spec version mismatch")
assert(spec.SourceViewmodelVersion == RifleViewmodelSpec.Version, "world weapon source version mismatch")
assert(spec.DefaultProfileId == InfantryLoadoutSpec.DefaultId, "world weapon default profile mismatch")
assert(spec.PartBudget == 36 and spec.JointBudget == 36, "world weapon budget mismatch")
assert(spec.MaxVisibleRemoteWeapons == 16, "world weapon visible cap mismatch")
assert(spec.MaxRenderDistance == 260, "world weapon render distance mismatch")
assert(spec.VisibilityRefreshSeconds >= 0.25, "world weapon visibility refresh is too frequent")
assert(spec.ShotVisual.ProtocolVersion == 1, "world weapon shot visual protocol mismatch")
assert(spec.ShotVisual.AttachmentName == "MuzzleAttachment", "world weapon muzzle attachment name mismatch")
assert(spec.ShotVisual.EmitterName == "MuzzleFlash", "world weapon muzzle emitter name mismatch")
assert(spec.ShotVisual.LightName == "MuzzleLight", "world weapon muzzle light name mismatch")
assert(spec.ShotVisual.MaximumServerOriginOffset >= 8 and spec.ShotVisual.MaximumServerOriginOffset <= 16,
	"world weapon visual origin tolerance mismatch")
assert(spec.ShotVisual.FlashSeconds > 0 and spec.ShotVisual.FlashSeconds <= 0.06,
	"world weapon muzzle light duration is unbounded")
assert(spec.ShotVisual.ParticleCountByQuality.LOW == 1
	and spec.ShotVisual.ParticleCountByQuality.BALANCED == 2
	and spec.ShotVisual.ParticleCountByQuality.HIGH == 3,
	"world weapon quality particle budget mismatch")
assert(spec.ShotVisual.LightBrightnessByQuality.LOW == 0
	and spec.ShotVisual.LightBrightnessByQuality.BALANCED > 0
	and spec.ShotVisual.LightBrightnessByQuality.HIGH >= spec.ShotVisual.LightBrightnessByQuality.BALANCED,
	"world weapon quality light budget mismatch")
assert(spec.MagazineMotorName == "TriFrontWorldWeaponMagazine", "world weapon magazine motor name mismatch")
assert(spec.Motion.Version == 1, "world weapon motion version mismatch")
assert(spec.Motion.RecoilReturnSeconds == 0.16, "world weapon recoil return mismatch")
assert(spec.Motion.ReloadBlendSeconds == 0.18, "world weapon reload blend mismatch")
assert(spec.Motion.MinimumActiveAlpha > 0 and spec.Motion.MinimumActiveAlpha <= 0.01,
	"world weapon motion active threshold mismatch")
assert(spec.SupportPose.Version == 1, "world weapon support-pose version mismatch")
assert(spec.SupportPose.ControlName == "TriFrontWorldWeaponSupportIK", "world weapon support control name mismatch")
assert(spec.SupportPose.TargetAttachmentName == "SupportGripAttachment",
	"world weapon support target name mismatch")
assert(spec.SupportPose.Type == "Transform", "world weapon support IK type mismatch")
assert(spec.SupportPose.SmoothTime > 0 and spec.SupportPose.SmoothTime <= 0.1,
	"world weapon support smoothing is unbounded")
assert(spec.SupportPose.Priority >= 0, "world weapon support priority invalid")
assert(spec.SupportPose.ReloadReleaseStartAlpha >= 0
	and spec.SupportPose.ReloadReleaseStartAlpha < spec.SupportPose.ReloadReleaseEndAlpha
	and spec.SupportPose.ReloadReleaseEndAlpha <= 1,
	"world weapon support release window invalid")
assert(spec.SupportPose.MinimumActiveWeight > 0 and spec.SupportPose.MinimumActiveWeight <= 0.02,
	"world weapon support active threshold invalid")
assert(#spec.ProfileOrder == #InfantryLoadoutSpec.Loadouts, "world weapon/loadout count mismatch")
assert(spec.MaxVisibleRemoteWeapons * spec.PartBudget == 576, "world weapon visible part cap mismatch")
assert(spec.Materials.Neon == true and spec.Shapes.Wedge == true, "world weapon fine-model renderer contract missing")

local excludedCount = 0
for _ in spec.ExcludedSourcePartNames do excludedCount += 1 end
assert(excludedCount == 4, "world weapon source exclusion count mismatch")

local expectedCounts = { ASSAULT = 36, SUPPORT = 36, MARKSMAN = 36 }
local partCounts = {}
local silhouettes = {}
for _, loadout in InfantryLoadoutSpec.Loadouts do
	local profile = spec.ResolveProfile(loadout.Id)
	local source = RifleViewmodelSpec.ResolveProfile(loadout.ViewmodelProfile)
	assert(profile ~= nil and source ~= nil, "world weapon profile missing: " .. loadout.Id)
	assert(profile.Id == loadout.Id, "world weapon profile id mismatch")
	assert(profile.WeaponName == loadout.WeaponName, "world weapon/loadout name mismatch")
	assert(profile.WeaponName == source.WeaponName, "world weapon/viewmodel name mismatch")
	assert(profile.Silhouette == source.Silhouette, "world weapon/viewmodel silhouette mismatch")
	assert(not silhouettes[profile.Silhouette], "world weapon silhouettes must be unique")
	silhouettes[profile.Silhouette] = true
	assert(profile.SourcePartCount == #source.Parts, "world weapon source part count mismatch")
	assert(profile.SourcePartCount == RifleViewmodelSpec.PartBudget, "world weapon source must use the complete viewmodel budget")
	assert(#profile.Parts == expectedCounts[profile.Id], "world weapon exact part count mismatch")
	assert(#profile.Parts == #source.Parts - excludedCount, "world weapon arm exclusion mismatch")
	assert(#profile.Parts <= spec.PartBudget, "world weapon exceeds part budget")
	assert(profile.SupportGrip ~= nil, "world weapon support grip missing")
	table.insert(partCounts, #profile.Parts)

	local sourceByName = {}
	for _, part in source.Parts do sourceByName[part.Name] = part end
	local names = {}
	local roles = {}
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local muzzleMinZ = math.huge
	for _, part in profile.Parts do
		assert(type(part.Name) == "string" and part.Name ~= "", "world weapon part name missing")
		assert(not names[part.Name], "duplicate world weapon part: " .. part.Name)
		assert(not spec.ExcludedSourcePartNames[part.Name], "world weapon retained a viewmodel arm")
		names[part.Name] = true
		roles[part.Role] = (roles[part.Role] or 0) + 1
		assert(spec.Colors[part.Color] ~= nil, "world weapon color key missing: " .. part.Color)
		assert(spec.Materials[part.Material] == true, "world weapon material key missing: " .. part.Material)
		assert(spec.Shapes[part.Shape] == true, "world weapon shape key missing: " .. part.Shape)
		for index = 1, 3 do
			assert(finite(part.Size[index]) and part.Size[index] > 0, "world weapon part size invalid")
			assert(finite(part.Position[index]), "world weapon part position invalid")
			assert(finite(part.Rotation[index]), "world weapon part rotation invalid")
		end
		if part.Transparency ~= nil then
			assert(finite(part.Transparency) and part.Transparency >= 0 and part.Transparency <= 1, "world weapon transparency invalid")
		end
		local sourcePart = sourceByName[part.Name]
		assert(sourcePart ~= nil, "world weapon part not sourced from viewmodel: " .. part.Name)
		assert(sameTriple(part.Size, sourcePart.Size), "world weapon source size drift: " .. part.Name)
		assert(sameTriple(part.Position, sourcePart.Position), "world weapon source position drift: " .. part.Name)
		assert(sameTriple(part.Rotation, sourcePart.Rotation), "world weapon source rotation drift: " .. part.Name)
		assert(part.Color == sourcePart.Color and part.Material == sourcePart.Material, "world weapon source appearance drift: " .. part.Name)
		assert(part.Shape == sourcePart.Shape and part.Role == sourcePart.Role, "world weapon source semantic drift: " .. part.Name)
		assert(part.Transparency == sourcePart.Transparency, "world weapon source transparency drift: " .. part.Name)

		local partMinZ = math.huge
		for xSign = -1, 1, 2 do
			for ySign = -1, 1, 2 do
				for zSign = -1, 1, 2 do
					local x = part.Size[1] * 0.5 * xSign
					local y = part.Size[2] * 0.5 * ySign
					local z = part.Size[3] * 0.5 * zSign
					x, y, z = rotateCFrameAngles(x, y, z, part.Rotation)
					x += part.Position[1]
					y += part.Position[2]
					z += part.Position[3]
					minX, maxX = math.min(minX, x), math.max(maxX, x)
					minY, maxY = math.min(minY, y), math.max(maxY, y)
					minZ, maxZ = math.min(minZ, z), math.max(maxZ, z)
					partMinZ = math.min(partMinZ, z)
				end
			end
		end
		if part.Role == "Muzzle" then muzzleMinZ = partMinZ end
	end
	assert(roles.Root == 1 and roles.Muzzle == 1 and roles.Magazine == 1, "world weapon semantic role mismatch")
	local root = profile.Parts[1]
	assert(root.Name == "Root" and root.Transparency == 1, "world weapon transparent root mismatch")
	assert(sameTriple(root.Position, { 0, 0, 0 }), "world weapon root is not at origin")
	assert(names.Receiver and names.Barrel and names.Stock and names.PistolGrip, "world weapon core detail missing")
	if profile.Id == "ASSAULT" then
		assert(names.GasBlock and names.HandguardSideRail and names.HandguardTopBevel
			and names.HoloFrameTop and names.FireSelector, "assault world weapon mechanical details missing")
	elseif profile.Id == "SUPPORT" then
		assert(names.GasRegulator and names.StockCombBevel and names.FeedHingeLeft
			and names.HeatVentRight, "support world weapon mechanical detail missing")
	elseif profile.Id == "MARKSMAN" then
		assert(names.ScopeShadeFront and names.BoltHandleStem and names.ScopeReticleEmitter,
			"marksman world weapon mechanical detail missing")
	end
	assert(profile.Parts ~= source.Parts, "world weapon parts must be a separate table")
	assert(muzzleMinZ <= minZ + 0.0001, "world weapon muzzle is not the forward-most part")
	assert(sourceByName.Magazine.Position[2] < sourceByName.Receiver.Position[2], "world weapon magazine must sit below receiver")
	local width = maxX - minX
	local height = maxY - minY
	local length = maxZ - minZ
	assert(width >= 0.35 and width <= 1.0, "world weapon width outside avatar scale")
	assert(height >= 0.75 and height <= 1.4, "world weapon height outside avatar scale")
	assert(length >= 3.0 and length <= 4.4, "world weapon length outside avatar scale")

	for _, rigType in { "R15", "R6" } do
		local grip = profile.Grip[rigType]
		assert(grip ~= nil and type(grip.PartName) == "string" and grip.PartName ~= "", "world weapon grip missing")
		assert(type(grip.AttachmentName) == "string", "world weapon attachment name invalid")
		for index = 1, 3 do
			assert(finite(grip.Position[index]) and math.abs(grip.Position[index]) <= 1.25, "world weapon grip position invalid")
			assert(finite(grip.Rotation[index]) and math.abs(grip.Rotation[index]) <= 45, "world weapon grip rotation invalid")
		end
	end
	assert(profile.Grip.R15.PartName == "RightHand", "world weapon R15 limb mismatch")
	assert(profile.Grip.R15.AttachmentName == "RightGripAttachment", "world weapon R15 attachment mismatch")
	assert(profile.Grip.R6.PartName == "Right Arm" and profile.Grip.R6.AttachmentName == "", "world weapon R6 fallback mismatch")
	assert(sameTriple(profile.SupportGrip.Position, sourceByName.LeftGlove.Position),
		"world weapon support target drifted from the authored left hand")
	assert(sameTriple(profile.SupportGrip.Rotation, sourceByName.LeftGlove.Rotation),
		"world weapon support rotation drifted from the authored left hand")
	for _, rigType in { "R15", "R6" } do
		local rig = spec.SupportPose.Rigs[rigType]
		local idlePose = spec.ResolveSupportPose(profile.Id, rigType, 0)
		assert(rig ~= nil and idlePose ~= nil, "world weapon support rig failed to resolve: " .. rigType)
		assert(idlePose.ChainRootName == rig.ChainRootName
			and idlePose.EndEffectorName == rig.EndEffectorName,
			"world weapon support rig identity mismatch: " .. rigType)
		assert(idlePose.BaseWeight == rig.Weight
			and idlePose.Weight == rig.Weight
			and idlePose.ReleaseAlpha == 0
			and idlePose.Active,
			"world weapon idle support pose mismatch: " .. rigType)
		assert(sameTriple(idlePose.Target.Position, profile.SupportGrip.Position)
			and sameTriple(idlePose.Target.Rotation, profile.SupportGrip.Rotation),
			"world weapon support target mismatch: " .. rigType)
		for index = 1, 3 do
			assert(finite(idlePose.EndEffectorOffset.Position[index])
				and math.abs(idlePose.EndEffectorOffset.Position[index]) <= 1,
				"world weapon support end-effector position invalid: " .. rigType)
			assert(finite(idlePose.EndEffectorOffset.Rotation[index])
				and math.abs(idlePose.EndEffectorOffset.Rotation[index]) <= 45,
				"world weapon support end-effector rotation invalid: " .. rigType)
		end
	end

	local recoil = spec.Motion.RecoilByProfile[profile.Id]
	assert(recoil ~= nil, "world weapon recoil profile missing: " .. profile.Id)
	for index = 1, 3 do
		assert(finite(recoil.Position[index]) and math.abs(recoil.Position[index]) <= 0.15,
			"world weapon recoil position invalid")
		assert(finite(recoil.Rotation[index]) and math.abs(recoil.Rotation[index]) <= 6,
			"world weapon recoil rotation invalid")
	end
end

local function close(left, right)
	return math.abs(left - right) <= 0.000001
end

local assaultRecoil = spec.Motion.RecoilByProfile.ASSAULT
local recoilMotion = spec.ResolveMotion("ASSAULT", 1, 0)
assert(recoilMotion ~= nil and recoilMotion.Active, "world weapon recoil motion missing")
assert(sameTriple(recoilMotion.Weapon.Position, assaultRecoil.Position), "world weapon recoil position mismatch")
assert(sameTriple(recoilMotion.Weapon.Rotation, assaultRecoil.Rotation), "world weapon recoil rotation mismatch")
assert(sameTriple(recoilMotion.Magazine.Position, { 0, 0, 0 }), "recoil moved world weapon magazine independently")

local reloadMotion = spec.ResolveMotion("SUPPORT", 0, 1)
assert(reloadMotion ~= nil and reloadMotion.Active, "world weapon reload motion missing")
assert(sameTriple(reloadMotion.Weapon.Position, spec.Motion.ReloadWeapon.Position),
	"world weapon reload position mismatch")
assert(sameTriple(reloadMotion.Weapon.Rotation, spec.Motion.ReloadWeapon.Rotation),
	"world weapon reload rotation mismatch")
assert(sameTriple(reloadMotion.Magazine.Position, spec.Motion.ReloadMagazine.Position),
	"world weapon magazine drop position mismatch")
assert(sameTriple(reloadMotion.Magazine.Rotation, spec.Motion.ReloadMagazine.Rotation),
	"world weapon magazine drop rotation mismatch")

local combinedMotion = spec.ResolveMotion("MARKSMAN", 2, 2)
assert(combinedMotion ~= nil and combinedMotion.RecoilAlpha == 1 and combinedMotion.ReloadAlpha == 1,
	"world weapon motion alpha clamp mismatch")
for index = 1, 3 do
	assert(close(
		combinedMotion.Weapon.Position[index],
		spec.Motion.RecoilByProfile.MARKSMAN.Position[index] + spec.Motion.ReloadWeapon.Position[index]
	), "world weapon combined position mismatch")
	assert(close(
		combinedMotion.Weapon.Rotation[index],
		spec.Motion.RecoilByProfile.MARKSMAN.Rotation[index] + spec.Motion.ReloadWeapon.Rotation[index]
	), "world weapon combined rotation mismatch")
end
local idleMotion = spec.ResolveMotion("ASSAULT", 0 / 0, -1)
assert(idleMotion ~= nil and not idleMotion.Active and idleMotion.RecoilAlpha == 0 and idleMotion.ReloadAlpha == 0,
	"world weapon invalid motion alpha was not sanitized")
assert(spec.ResolveMotion("Tank", 1, 1) == nil, "vehicle profile resolved infantry weapon motion")

local recoilStep = spec.StepMotion("ASSAULT", 1, 0, false, 0.08)
assert(recoilStep ~= nil and close(recoilStep.RecoilAlpha, 0.5) and recoilStep.ReloadAlpha == 0,
	"world weapon recoil step mismatch")
local reloadStep = spec.StepMotion("SUPPORT", 0, 0, true, 0.09)
assert(reloadStep ~= nil and reloadStep.RecoilAlpha == 0 and close(reloadStep.ReloadAlpha, 0.5),
	"world weapon reload-in step mismatch")
local reloadReturnStep = spec.StepMotion("SUPPORT", 0, 1, false, 0.09)
assert(reloadReturnStep ~= nil and close(reloadReturnStep.ReloadAlpha, 0.5),
	"world weapon reload-out step mismatch")
assert(spec.StepMotion("Tank", 0, 0, false, 0.1) == nil, "invalid motion profile accepted")
assert(spec.StepMotion("ASSAULT", 0, 0, false, -0.1) == nil, "negative motion delta accepted")
assert(spec.StepMotion("ASSAULT", 0, 0, false, 0 / 0) == nil, "NaN motion delta accepted")
local supportReleaseMidpoint = (spec.SupportPose.ReloadReleaseStartAlpha
	+ spec.SupportPose.ReloadReleaseEndAlpha) * 0.5
local supportIdle = spec.ResolveSupportPose("ASSAULT", "R15", 0)
local supportMid = spec.ResolveSupportPose("ASSAULT", "R15", supportReleaseMidpoint)
local supportReleased = spec.ResolveSupportPose("ASSAULT", "R15", 1)
local supportSanitized = spec.ResolveSupportPose("ASSAULT", "R15", 0 / 0)
assert(supportIdle ~= nil and supportMid ~= nil and supportReleased ~= nil and supportSanitized ~= nil,
	"world weapon support release samples missing")
assert(close(supportMid.ReleaseAlpha, 0.5)
	and close(supportMid.Weight, supportIdle.BaseWeight * 0.5)
	and supportMid.Active,
	"world weapon support midpoint release mismatch")
assert(supportReleased.ReleaseAlpha == 1
	and supportReleased.Weight == 0
	and not supportReleased.Active,
	"world weapon support hand did not release for reload")
assert(supportSanitized.Weight == supportIdle.BaseWeight and supportSanitized.Active,
	"world weapon invalid support alpha was not sanitized")
assert(spec.ResolveSupportPose("Tank", "R15", 0) == nil, "vehicle profile resolved support pose")
assert(spec.ResolveSupportPose("ASSAULT", "Custom", 0) == nil, "unknown rig resolved support pose")

assert(spec.ShouldRender(false, 100, false, false, 0), "world weapon eligible state rejected")
assert(spec.ShouldRender(false, 1, false, false, spec.MaxRenderDistance), "world weapon distance boundary rejected")
assert(not spec.ShouldRender(true, 100, false, false, 5), "local player world weapon allowed")
assert(not spec.ShouldRender(false, 0, false, false, 5), "dead world weapon allowed")
assert(not spec.ShouldRender(false, 100, true, false, 5), "downed world weapon allowed")
assert(not spec.ShouldRender(false, 100, false, true, 5), "seated world weapon allowed")
assert(not spec.ShouldRender(false, 100, false, false, spec.MaxRenderDistance + 0.01), "far world weapon allowed")
assert(not spec.ShouldRender(false, 100, false, false, 0 / 0), "NaN world weapon distance allowed")
assert(spec.ShouldRender(false, 100, false, false, 160, 160), "quality distance boundary rejected")
assert(not spec.ShouldRender(false, 100, false, false, 160.01, 160), "quality distance override ignored")
assert(spec.ShouldRender(false, 100, false, false, 200, 0 / 0), "invalid quality distance override changed base behavior")

assert(spec.AcceptsShotIdentity(42, 42, "ASSAULT", "ASSAULT"), "valid shot identity rejected")
assert(spec.AcceptsShotIdentity(-1, -1, "SUPPORT", "SUPPORT"), "Studio shot identity rejected")
assert(not spec.AcceptsShotIdentity(0, 0, "ASSAULT", "ASSAULT"), "anonymous shot identity accepted")
assert(not spec.AcceptsShotIdentity(42, 41, "ASSAULT", "ASSAULT"), "mismatched shooter identity accepted")
assert(not spec.AcceptsShotIdentity(42.5, 42.5, "ASSAULT", "ASSAULT"), "fractional shooter identity accepted")
assert(not spec.AcceptsShotIdentity(42, 42, "Tank", "ASSAULT"), "vehicle shot bound to infantry model")
assert(not spec.AcceptsShotIdentity(42, 42, "ASSAULT", "SUPPORT"), "wrong world weapon profile accepted")
assert(spec.ShouldUseShotMuzzleOrigin(42, 42, "MARKSMAN", "MARKSMAN", 0),
	"exact world muzzle origin rejected")
assert(spec.ShouldUseShotMuzzleOrigin(
	42,
	42,
	"MARKSMAN",
	"MARKSMAN",
	spec.ShotVisual.MaximumServerOriginOffset
), "world muzzle origin boundary rejected")
assert(not spec.ShouldUseShotMuzzleOrigin(
	42,
	42,
	"MARKSMAN",
	"MARKSMAN",
	spec.ShotVisual.MaximumServerOriginOffset + 0.01
), "stale world muzzle origin accepted")
assert(not spec.ShouldUseShotMuzzleOrigin(42, 42, "MARKSMAN", "MARKSMAN", 0 / 0),
	"NaN world muzzle offset accepted")

local candidates = {}
for userId = 1, 20 do
	table.insert(candidates, { SortUserId = userId, Distance = 21 - userId })
end
local selected = spec.SelectVisibleCandidates(candidates)
assert(#selected == spec.MaxVisibleRemoteWeapons, "world weapon selector exceeded its cap")
assert(#candidates == 20, "world weapon selector mutated its input")
for index, candidate in selected do
	assert(candidate.Distance == index, "world weapon selector did not keep nearest candidates")
end
local lowSelected = spec.SelectVisibleCandidates(candidates, 6)
assert(#lowSelected == 6 and lowSelected[6].Distance == 6, "quality visible cap override ignored")
local invalidSelected = spec.SelectVisibleCandidates(candidates, 0 / 0)
assert(#invalidSelected == spec.MaxVisibleRemoteWeapons, "invalid quality cap changed base behavior")
local tied = spec.SelectVisibleCandidates({
	{ SortUserId = 30, Distance = 5 },
	{ SortUserId = 10, Distance = 5 },
	{ SortUserId = 20, Distance = 5 },
})
assert(tied[1].SortUserId == 10 and tied[2].SortUserId == 20 and tied[3].SortUserId == 30, "world weapon selector tie-break mismatch")

print(string.format(
	"WORLD_WEAPON_VISUAL_SPEC_OK profiles=%d parts=%s budget=%d visible_cap=%d max_distance=%d motion=v%d support=v%d",
	#spec.ProfileOrder,
	table.concat(partCounts, "/"),
	spec.PartBudget,
	spec.MaxVisibleRemoteWeapons,
	spec.MaxRenderDistance,
	spec.Motion.Version,
	spec.SupportPose.Version
))
