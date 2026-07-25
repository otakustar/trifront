local RifleViewmodelSpec = require("../src/shared/RifleViewmodelSpec")
local ViewmodelMotion = require("../src/shared/ViewmodelMotion")
local InfantryAimSpec = require("../src/shared/InfantryAimSpec")

local config = {
	BaseX = 0.64,
	BaseY = -0.72,
	BaseZ = -1.85,
	BobX = 0.025,
	BobY = 0.018,
	BobRoll = math.rad(0.7),
	BobFrequency = 9,
	BreathY = 0.006,
	BreathPitch = math.rad(0.18),
	BreathFrequency = 1.7,
	SwayPosition = 0.025,
	SwayAngle = math.rad(1.2),
	SwayResponse = 18,
	RecoilKick = 0.085,
	RecoilPitch = math.rad(2.4),
	RecoilYaw = math.rad(0.35),
	RecoilRoll = math.rad(0.5),
	RecoilMax = 1.3,
	RecoilReturnSpeed = 16,
	ReloadX = 0.06,
	ReloadY = 0.09,
	ReloadZ = 0.08,
	ReloadYaw = math.rad(-8),
	ReloadRoll = math.rad(-12),
}

local function assertFinite(value, name)
	assert(value == value and math.abs(value) < math.huge, name .. " is not finite")
end

local function assertFiniteState(state)
	for _, key in {
		"OffsetX",
		"OffsetY",
		"OffsetZ",
		"Pitch",
		"Yaw",
		"Roll",
		"MagazineDrop",
		"LeftHandDrop",
		"ReloadAlpha",
	} do
		assertFinite(state[key], key)
	end
end

local idle = ViewmodelMotion.newState()
for _ = 1, 600 do
	ViewmodelMotion.step(idle, config, 1 / 60, 0, 0, 0, false, 2.1)
	assertFiniteState(idle)
end
assert(math.abs(idle.OffsetX) < 0.0001, "idle horizontal drift")
assert(math.abs(idle.OffsetY) <= config.BreathY + 0.0001, "idle breathing escaped its bound")

local recoil = ViewmodelMotion.newState()
ViewmodelMotion.addRecoil(recoil, config)
ViewmodelMotion.step(recoil, config, 1 / 60, 0, 0, 0, false, 2.1)
assert(recoil.OffsetZ > 0.04, "recoil kick was not applied")
assert(recoil.Pitch > math.rad(1), "recoil pitch was not applied")
for _ = 1, 90 do
	ViewmodelMotion.step(recoil, config, 1 / 60, 0, 0, 0, false, 2.1)
end
assert(recoil.Recoil < 0.0001, "recoil did not recover")

local moving = ViewmodelMotion.newState()
local maxMoveX = 0
local maxMoveY = 0
for _ = 1, 180 do
	ViewmodelMotion.step(moving, config, 1 / 60, 0, 0, 1, false, 2.1)
	maxMoveX = math.max(maxMoveX, math.abs(moving.OffsetX))
	maxMoveY = math.max(maxMoveY, math.abs(moving.OffsetY))
	assertFiniteState(moving)
end
assert(maxMoveX > 0.02 and maxMoveX <= config.BobX + 0.0001, "movement bob X is missing or unbounded")
assert(maxMoveY > 0.014 and maxMoveY <= config.BobY + 0.0001, "movement bob Y is missing or unbounded")

local sway = ViewmodelMotion.newState()
for _ = 1, 90 do
	ViewmodelMotion.step(sway, config, 1 / 60, 9999, -9999, 0, false, 2.1)
end
assert(math.abs(sway.SwayX) <= 1 and math.abs(sway.SwayY) <= 1, "sway state escaped clamp")
assert(math.abs(sway.OffsetX) <= config.SwayPosition + 0.0001, "sway position escaped clamp")
assert(math.abs(sway.Yaw) <= config.SwayAngle + 0.0001, "sway angle escaped clamp")

local reload = ViewmodelMotion.newState()
local previousAlpha = 0
local maxMagazineDrop = 0
for _ = 1, 126 do
	ViewmodelMotion.step(reload, config, 1 / 60, 0, 0, 0, true, 2.1)
	assert(reload.ReloadAlpha + 0.000001 >= previousAlpha, "reload alpha moved backwards")
	previousAlpha = reload.ReloadAlpha
	maxMagazineDrop = math.max(maxMagazineDrop, reload.MagazineDrop)
	assertFiniteState(reload)
end
assert(math.abs(reload.ReloadAlpha - 1) < 0.0001, "reload did not reach its endpoint")
assert(maxMagazineDrop > 0.99, "magazine never reached the removal pose")
assert(reload.MagazineDrop == 0, "magazine did not return before reload completion")
assert(math.abs(reload.OffsetX) < 0.0001 and math.abs(reload.OffsetZ) < 0.0001, "reload endpoint jumps from neutral")
ViewmodelMotion.step(reload, config, 1 / 60, 0, 0, 0, false, 2.1)
assert(reload.ReloadAlpha == 0 and reload.MagazineDrop == 0, "reload state did not reset")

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
	x, y, z = rotateX(x, y, z, math.rad(rotation[1]))
	return x, y, z
end

local function assertTriple(actual, expected, name)
	for index = 1, 3 do
		assert(math.abs(actual[index] - expected[index]) <= 0.000001, name .. " component mismatch")
	end
end

local function assertPartSpec(part, expected, name)
	assert(part ~= nil, name .. " missing")
	assertTriple(part.Size, expected.Size, name .. " size")
	assertTriple(part.Position, expected.Position, name .. " position")
	assertTriple(part.Rotation, expected.Rotation, name .. " rotation")
	assert(part.Color == expected.Color, name .. " color mismatch")
	assert(part.Material == "Metal", name .. " material mismatch")
	assert(part.Shape == "Block", name .. " shape mismatch")
	assert(part.Role == "Static", name .. " role mismatch")
end

local armPartNames = {
	RightSleeve = true,
	RightGlove = true,
	LeftSleeve = true,
	LeftGlove = true,
}

local expectedGunBounds = {
	ASSAULT = {
		Minimum = { -0.195, -0.743367, -2.20 },
		Maximum = { 0.31, 0.6025, 1.125 },
	},
	SUPPORT = {
		Minimum = { -0.281101, -0.746728, -2.64 },
		Maximum = { 0.484330, 0.47, 1.135 },
	},
}

local function calculateGunBounds(parts)
	local minimum = { math.huge, math.huge, math.huge }
	local maximum = { -math.huge, -math.huge, -math.huge }
	for _, part in parts do
		if not armPartNames[part.Name] then
			for xSign = -1, 1, 2 do
				for ySign = -1, 1, 2 do
					for zSign = -1, 1, 2 do
						local x = part.Size[1] * 0.5 * xSign
						local y = part.Size[2] * 0.5 * ySign
						local z = part.Size[3] * 0.5 * zSign
						x, y, z = rotateCFrameAngles(x, y, z, part.Rotation)
						local coordinates = {
							x + part.Position[1],
							y + part.Position[2],
							z + part.Position[3],
						}
						for index = 1, 3 do
							minimum[index] = math.min(minimum[index], coordinates[index])
							maximum[index] = math.max(maximum[index], coordinates[index])
						end
					end
				end
			end
		end
	end
	return minimum, maximum
end

local aimAlphas = { 0, 0.25, 0.5, 0.75, 1 }
local aimAspects = { 4 / 3, 16 / 9, 21 / 9 }
local reticleMinimumX, reticleMaximumX = 0.465, 0.535
local reticleMinimumY, reticleMaximumY = 0.44, 0.56

local function assertDetailAvoidsAimReticle(profile, part, pose)
	for _, aimAlpha in aimAlphas do
		local aimOffset = InfantryAimSpec.ResolveViewmodelOffset(profile.Id, aimAlpha)
		local motionScale = InfantryAimSpec.ResolveMotionScale(aimAlpha)
		local fieldOfView = InfantryAimSpec.ResolveFieldOfView(aimAlpha)
		for _, aspect in aimAspects do
			local minimumX, minimumY = math.huge, math.huge
			local maximumX, maximumY = -math.huge, -math.huge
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
						x, y, z = rotateCFrameAngles(x, y, z, {
							pose.Pitch * motionScale,
							pose.Yaw * motionScale,
							pose.Roll * motionScale,
						})
						x += config.BaseX + profile.BaseOffset[1] + aimOffset.X + pose.X * motionScale
						y += config.BaseY + profile.BaseOffset[2] + aimOffset.Y + pose.Y * motionScale
						z += config.BaseZ + profile.BaseOffset[3] + aimOffset.Z + pose.Z * motionScale
						local depth = -z
						assert(depth > 0, profile.Id .. "/" .. part.Name .. " crossed behind the camera while aiming")
						local tangent = math.tan(math.rad(fieldOfView) * 0.5)
						local screenX = 0.5 + x / (2 * depth * tangent * aspect)
						local screenY = 0.5 - y / (2 * depth * tangent)
						minimumX, maximumX = math.min(minimumX, screenX), math.max(maximumX, screenX)
						minimumY, maximumY = math.min(minimumY, screenY), math.max(maximumY, screenY)
					end
				end
			end
			local overlapsReticle = maximumX >= reticleMinimumX
				and minimumX <= reticleMaximumX
				and maximumY >= reticleMinimumY
				and minimumY <= reticleMaximumY
			assert(not overlapsReticle, profile.Id .. "/" .. part.Name .. " entered the ADS reticle protection zone")
		end
	end
end

local poses = {
	{ X = 0, Y = 0, Z = 0, Pitch = 0, Yaw = 0, Roll = 0 },
	{ X = -0.03, Y = 0.03, Z = 0.11, Pitch = 3.2, Yaw = -1.2, Roll = 1.2 },
	{ X = 0.06, Y = -0.09, Z = 0.08, Pitch = 0, Yaw = -8, Roll = -12 },
}
local viewports = {
	{ Fov = 70, Aspect = 16 / 9 },
	{ Fov = 90, Aspect = 16 / 9 },
	{ Fov = 70, Aspect = 4 / 3 },
	{ Fov = 90, Aspect = 4 / 3 },
	{ Fov = 90, Aspect = 21 / 9 },
}

assert(RifleViewmodelSpec.Version == 5, "viewmodel spec version mismatch")
assert(RifleViewmodelSpec.PartBudget == 40, "viewmodel part budget mismatch")
assert(#RifleViewmodelSpec.ProfileOrder == 3, "viewmodel profile count mismatch")
assert(RifleViewmodelSpec.DefaultProfileId == "ASSAULT", "default viewmodel profile mismatch")

local nearestDepth = math.huge

local silhouettes = {}
local partCounts = {}
local expectedPartCounts = { ASSAULT = 40, SUPPORT = 40, MARKSMAN = 40 }
for _, profileId in RifleViewmodelSpec.ProfileOrder do
	local profile = RifleViewmodelSpec.ResolveProfile(profileId)
	assert(profile ~= nil and profile.Id == profileId, "viewmodel profile missing: " .. profileId)
	assert(type(profile.WeaponName) == "string" and profile.WeaponName ~= "", "viewmodel weapon name missing")
	assert(type(profile.Silhouette) == "string" and profile.Silhouette ~= "", "viewmodel silhouette missing")
	assert(not silhouettes[profile.Silhouette], "viewmodel silhouettes must be distinct")
	silhouettes[profile.Silhouette] = true
	assert(profile.MuzzleFlashParticles >= 1 and profile.MuzzleFlashParticles <= 6, "invalid muzzle flash count")
	assert(#profile.BaseOffset == 3, "viewmodel base offset mismatch")
	for index = 1, 3 do
		assertFinite(profile.BaseOffset[index], "viewmodel base offset")
	end
	assert(#profile.Parts <= RifleViewmodelSpec.PartBudget, "viewmodel exceeds the bounded part budget")
	assert(#profile.Parts == expectedPartCounts[profileId], "viewmodel exact part count mismatch")
	table.insert(partCounts, #profile.Parts)
	local names = {}
	local partsByName = {}
	local roleCounts = {}
	for _, part in profile.Parts do
		assert(type(part.Name) == "string" and part.Name ~= "", "viewmodel part name missing")
		assert(not names[part.Name], "duplicate viewmodel part: " .. profileId .. "/" .. part.Name)
		names[part.Name] = true
		partsByName[part.Name] = part
		roleCounts[part.Role] = (roleCounts[part.Role] or 0) + 1
		for index = 1, 3 do
			assertFinite(part.Size[index], part.Name .. " size")
			assertFinite(part.Position[index], part.Name .. " position")
			assertFinite(part.Rotation[index], part.Name .. " rotation")
			assert(part.Size[index] > 0, part.Name .. " has non-positive size")
		end
	end
	assert(roleCounts.Root == 1, profileId .. " needs one root")
	assert(roleCounts.Muzzle == 1, profileId .. " needs one muzzle")
	assert(roleCounts.Magazine == 1, profileId .. " needs one animated magazine")
	assert(roleCounts.LeftArm == 1 and roleCounts.LeftHand == 1, profileId .. " arm animation roles mismatch")
	local detailParts = {}
	if profileId == "ASSAULT" then
		assert(names.HoloGlass and names.Foregrip and names.GasBlock and names.HandguardSideRail, "assault silhouette details missing")
		assert(names.ReceiverAccentLeft and names.ReceiverAccentRight and names.HoloEmitter
			and names.StockCheekAccent and names.MuzzleBand, "assault close-detail pass missing")
		assert(names.ReceiverLowerBevel and names.HandguardTopBevel and names.StockTopBevel
			and names.HoloFrameLeft and names.HoloFrameRight and names.HoloFrameTop
			and names.MagazineBasePlate and names.FireSelector, "assault fine-model pass missing")
		assert(partsByName.ReceiverAccentLeft.Color == "SignalOrange"
			and partsByName.HoloEmitter.Color == "SignalCyan", "assault vivid color language missing")
		assert(partsByName.HandguardTopBevel.Shape == "Wedge"
			and partsByName.FireSelector.Material == "Neon", "assault wedge/neon detail missing")
		assertPartSpec(partsByName.GasBlock, {
			Size = { 0.28, 0.18, 0.18 },
			Position = { 0, 0.04, -1.17 },
			Rotation = { 0, 0, 0 },
			Color = "Gunmetal",
		}, "ASSAULT/GasBlock")
		assertPartSpec(partsByName.HandguardSideRail, {
			Size = { 0.045, 0.09, 0.58 },
			Position = { 0.19, 0.02, -0.72 },
			Rotation = { 0, 0, 0 },
			Color = "GunBlack",
		}, "ASSAULT/HandguardSideRail")
		table.insert(detailParts, partsByName.GasBlock)
		table.insert(detailParts, partsByName.HandguardSideRail)
	elseif profileId == "SUPPORT" then
		assert(names.AmmoBelt and names.BipodLeft and names.BipodRight and names.GasRegulator, "support silhouette details missing")
		assert(names.FeedCoverAccent and names.AmmoIndicator and names.CarryHandleGrip
			and names.BipodHingeLeft and names.BipodHingeRight, "support close-detail pass missing")
		assert(names.ReceiverLowerBevel and names.StockCombBevel and names.FeedHingeLeft
			and names.FeedHingeRight and names.BarrelCollar and names.HeatVentLeft
			and names.HeatVentRight and names.MagazineBasePlate, "support fine-model pass missing")
		assert(partsByName.FeedCoverAccent.Color == "SignalLime"
			and partsByName.AmmoIndicator.Color == "SignalOrange", "support vivid color language missing")
		assert(partsByName.StockCombBevel.Shape == "Wedge"
			and partsByName.HeatVentLeft.Material == "Neon", "support wedge/neon detail missing")
		assertPartSpec(partsByName.GasRegulator, {
			Size = { 0.10, 0.14, 0.24 },
			Position = { 0.24, -0.10, -1.34 },
			Rotation = { 0, 0, 0 },
			Color = "Steel",
		}, "SUPPORT/GasRegulator")
		table.insert(detailParts, partsByName.GasRegulator)
	elseif profileId == "MARKSMAN" then
		assert(names.ScopeTube and names.ScopeLens and names.CheekRest, "marksman silhouette details missing")
		assert(names.ScopeStatusRail and names.ScopeDialLeft and names.ScopeDialRight
			and names.HandguardAccentLeft and names.HandguardAccentRight, "marksman close-detail pass missing")
		assert(names.ReceiverLowerBevel and names.HandguardTopBevel and names.StockTopBevel
			and names.ScopeShadeFront and names.BoltHandleStem and names.BoltHandleKnob
			and names.MagazineBasePlate and names.ScopeReticleEmitter, "marksman fine-model pass missing")
		assert(partsByName.ScopeStatusRail.Color == "SignalCyan"
			and partsByName.MuzzleBand.Color == "SignalOrange", "marksman vivid color language missing")
		assert(partsByName.StockTopBevel.Shape == "Wedge"
			and partsByName.ScopeReticleEmitter.Material == "Neon", "marksman wedge/neon detail missing")
	end
	local expectedBounds = expectedGunBounds[profileId]
	if expectedBounds then
		local minimum, maximum = calculateGunBounds(profile.Parts)
		assertTriple(minimum, expectedBounds.Minimum, profileId .. " gun minimum bounds")
		assertTriple(maximum, expectedBounds.Maximum, profileId .. " gun maximum bounds")
	end
	for _, detailPart in detailParts do
		for _, pose in poses do
			assertDetailAvoidsAimReticle(profile, detailPart, pose)
		end
	end

	for _, pose in poses do
		for _, part in profile.Parts do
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
						x, y, z = rotateCFrameAngles(x, y, z, { pose.Pitch, pose.Yaw, pose.Roll })
						x += config.BaseX + profile.BaseOffset[1] + pose.X
						y += config.BaseY + profile.BaseOffset[2] + pose.Y
						z += config.BaseZ + profile.BaseOffset[3] + pose.Z
						local depth = -z
						nearestDepth = math.min(nearestDepth, depth)
						assert(depth > 0, profileId .. "/" .. part.Name .. " crossed behind the camera")
						for _, viewport in viewports do
							local tangent = math.tan(math.rad(viewport.Fov) * 0.5)
							local screenX = 0.5 + x / (2 * depth * tangent * viewport.Aspect)
							local screenY = 0.5 - y / (2 * depth * tangent)
							local crossesReticle = screenX >= 0.465 and screenX <= 0.535
								and screenY >= 0.44 and screenY <= 0.56
							assert(not crossesReticle, profileId .. "/" .. part.Name .. " entered the reticle protection zone")
						end
					end
				end
			end
		end
	end
end
assert(nearestDepth >= 0.58, string.format("viewmodel is too close to the camera near plane: %.3f", nearestDepth))

print(string.format(
	"VIEWMODEL_MOTION_OK profiles=%d parts=%s nearest_depth=%.3f bob_x=%.3f magazine=%.2f",
	#RifleViewmodelSpec.ProfileOrder,
	table.concat(partCounts, "/"),
	nearestDepth,
	maxMoveX,
	maxMagazineDrop
))
