--!strict

local WorldWeaponVisualSpec = {
	Version = 7,
	ModelName = "TriFrontWorldWeapon",
	GripMotorName = "TriFrontWorldWeaponGrip",
	MagazineMotorName = "TriFrontWorldWeaponMagazine",
	DefaultProfileId = "ASSAULT",
	PartBudget = 36,
	JointBudget = 36,
	MaxVisibleRemoteWeapons = 16,
	MaxRenderDistance = 260,
	VisibilityRefreshSeconds = 0.35,
	ProfileOrder = { "ASSAULT", "SUPPORT", "MARKSMAN" },
	ShotVisual = {
		ProtocolVersion = 1,
		AttachmentName = "MuzzleAttachment",
		EmitterName = "MuzzleFlash",
		LightName = "MuzzleLight",
		MaximumServerOriginOffset = 12,
		FlashSeconds = 0.045,
		LightRange = 10,
		ParticleCountByQuality = {
			LOW = 1,
			BALANCED = 2,
			HIGH = 3,
		},
		LightBrightnessByQuality = {
			LOW = 0,
			BALANCED = 1.4,
			HIGH = 2,
		},
	},
	Motion = {
		Version = 1,
		RecoilReturnSeconds = 0.16,
		ReloadBlendSeconds = 0.18,
		MinimumActiveAlpha = 0.001,
		RecoilByProfile = {
			ASSAULT = {
				Position = { 0, 0.015, 0.08 },
				Rotation = { -3.5, 0, 0 },
			},
			SUPPORT = {
				Position = { 0, 0.012, 0.06 },
				Rotation = { -2.8, 0, 0 },
			},
			MARKSMAN = {
				Position = { 0, 0.02, 0.12 },
				Rotation = { -5.5, 0, 0 },
			},
		},
		ReloadWeapon = {
			Position = { -0.12, -0.26, 0.10 },
			Rotation = { 32, 0, -22 },
		},
		ReloadMagazine = {
			Position = { 0, -0.52, 0.08 },
			Rotation = { 0, 0, 18 },
		},
	},
	SupportPose = {
		Version = 1,
		ControlName = "TriFrontWorldWeaponSupportIK",
		TargetAttachmentName = "SupportGripAttachment",
		Type = "Transform",
		SmoothTime = 0.08,
		Priority = 1,
		ReloadReleaseStartAlpha = 0.08,
		ReloadReleaseEndAlpha = 0.72,
		MinimumActiveWeight = 0.01,
		Rigs = {
			R15 = {
				ChainRootName = "LeftUpperArm",
				EndEffectorName = "LeftHand",
				Weight = 0.82,
				EndEffectorOffset = {
					Position = { 0, -0.12, 0 },
					Rotation = { 0, 0, 0 },
				},
			},
			R6 = {
				ChainRootName = "Torso",
				EndEffectorName = "Left Arm",
				Weight = 0.72,
				EndEffectorOffset = {
					Position = { 0, -1, 0 },
					Rotation = { 0, 0, 0 },
				},
			},
		},
		TargetsByProfile = {
			ASSAULT = {
				Position = { -0.19, -0.27, -0.64 },
				Rotation = { -5, 7, 12 },
			},
			SUPPORT = {
				Position = { -0.22, -0.27, -0.79 },
				Rotation = { -7, 7, 12 },
			},
			MARKSMAN = {
				Position = { -0.20, -0.27, -0.84 },
				Rotation = { -6, 7, 12 },
			},
		},
	},
	ExcludedSourcePartNames = {
		RightSleeve = true,
		RightGlove = true,
		LeftSleeve = true,
		LeftGlove = true,
	},
	Colors = {
		Invisible = { 255, 255, 255 },
		Gunmetal = { 57, 62, 68 },
		GunBlack = { 24, 27, 31 },
		Polymer = { 70, 76, 66 },
		Accent = { 121, 91, 44 },
		Steel = { 112, 120, 128 },
		Olive = { 86, 91, 63 },
		Tan = { 126, 109, 77 },
		Lens = { 70, 128, 142 },
		Brass = { 166, 121, 47 },
		SignalOrange = { 255, 112, 28 },
		SignalLime = { 158, 229, 58 },
		SignalCyan = { 30, 210, 255 },
	},
	Materials = {
		Metal = true,
		SmoothPlastic = true,
		Glass = true,
		Neon = true,
	},
	Shapes = {
		Block = true,
		Cylinder = true,
		Wedge = true,
	},
	Grips = {
		ASSAULT = {
			R15 = { PartName = "RightHand", AttachmentName = "RightGripAttachment", Position = { 0, 0.34, -0.27 }, Rotation = { 0, 0, 0 } },
			R6 = { PartName = "Right Arm", AttachmentName = "", Position = { 0, -0.66, -0.27 }, Rotation = { 0, 0, 0 } },
		},
		SUPPORT = {
			R15 = { PartName = "RightHand", AttachmentName = "RightGripAttachment", Position = { 0, 0.38, -0.32 }, Rotation = { 0, 0, 0 } },
			R6 = { PartName = "Right Arm", AttachmentName = "", Position = { 0, -0.62, -0.32 }, Rotation = { 0, 0, 0 } },
		},
		MARKSMAN = {
			R15 = { PartName = "RightHand", AttachmentName = "RightGripAttachment", Position = { 0, 0.34, -0.30 }, Rotation = { 0, 0, 0 } },
			R6 = { PartName = "Right Arm", AttachmentName = "", Position = { 0, -0.66, -0.30 }, Rotation = { 0, 0, 0 } },
		},
	},
}

export type VisibilityCandidate = {
	Distance: number,
	SortUserId: number,
}

local function cloneTriple(source)
	return { source[1], source[2], source[3] }
end

local function cloneTransform(source)
	return {
		Position = cloneTriple(source.Position),
		Rotation = cloneTriple(source.Rotation),
	}
end

local function clonePart(source)
	return {
		Name = source.Name,
		Size = cloneTriple(source.Size),
		Position = cloneTriple(source.Position),
		Rotation = cloneTriple(source.Rotation),
		Color = source.Color,
		Material = source.Material,
		Shape = source.Shape,
		Role = source.Role,
		Transparency = source.Transparency,
	}
end

local function finiteNumber(value)
	return typeof(value) == "number"
		and value == value
		and math.abs(value) < math.huge
end

local function clampAlpha(value)
	return if finiteNumber(value) then math.clamp(value, 0, 1) else 0
end

local function scaledTriple(primary, primaryAlpha, secondary, secondaryAlpha)
	return {
		primary[1] * primaryAlpha + secondary[1] * secondaryAlpha,
		primary[2] * primaryAlpha + secondary[2] * secondaryAlpha,
		primary[3] * primaryAlpha + secondary[3] * secondaryAlpha,
	}
end

local function moveAlpha(current, target, maximumDelta)
	if current < target then
		return math.min(current + maximumDelta, target)
	end
	return math.max(current - maximumDelta, target)
end

function WorldWeaponVisualSpec.Build(viewmodelSpec)
	assert(typeof(viewmodelSpec) == "table", "world weapon source spec missing")
	assert(typeof(viewmodelSpec.ResolveProfile) == "function", "world weapon source resolver missing")

	local profiles = {}
	for _, profileId in WorldWeaponVisualSpec.ProfileOrder do
		local source = viewmodelSpec.ResolveProfile(profileId)
		assert(source ~= nil, "world weapon source profile missing: " .. profileId)
		local parts = {}
		for _, part in source.Parts do
			if not WorldWeaponVisualSpec.ExcludedSourcePartNames[part.Name] then
				table.insert(parts, clonePart(part))
			end
		end
		assert(#parts <= WorldWeaponVisualSpec.PartBudget, "world weapon part budget exceeded: " .. profileId)
		local supportGrip = WorldWeaponVisualSpec.SupportPose.TargetsByProfile[profileId]
		assert(supportGrip ~= nil, "world weapon support grip missing: " .. profileId)
		profiles[profileId] = {
			Id = profileId,
			WeaponName = source.WeaponName,
			Silhouette = source.Silhouette,
			SourcePartCount = #source.Parts,
			Grip = WorldWeaponVisualSpec.Grips[profileId],
			SupportGrip = cloneTransform(supportGrip),
			Parts = parts,
		}
	end

	local configured = {
		Version = WorldWeaponVisualSpec.Version,
		SourceViewmodelVersion = viewmodelSpec.Version,
		ModelName = WorldWeaponVisualSpec.ModelName,
		GripMotorName = WorldWeaponVisualSpec.GripMotorName,
		MagazineMotorName = WorldWeaponVisualSpec.MagazineMotorName,
		DefaultProfileId = WorldWeaponVisualSpec.DefaultProfileId,
		PartBudget = WorldWeaponVisualSpec.PartBudget,
		JointBudget = WorldWeaponVisualSpec.JointBudget,
		MaxVisibleRemoteWeapons = WorldWeaponVisualSpec.MaxVisibleRemoteWeapons,
		MaxRenderDistance = WorldWeaponVisualSpec.MaxRenderDistance,
		VisibilityRefreshSeconds = WorldWeaponVisualSpec.VisibilityRefreshSeconds,
		ProfileOrder = WorldWeaponVisualSpec.ProfileOrder,
		ShotVisual = WorldWeaponVisualSpec.ShotVisual,
		Motion = WorldWeaponVisualSpec.Motion,
		SupportPose = WorldWeaponVisualSpec.SupportPose,
		ExcludedSourcePartNames = WorldWeaponVisualSpec.ExcludedSourcePartNames,
		Colors = WorldWeaponVisualSpec.Colors,
		Materials = WorldWeaponVisualSpec.Materials,
		Shapes = WorldWeaponVisualSpec.Shapes,
		Profiles = profiles,
	}

	function configured.ResolveProfile(profileId)
		return if typeof(profileId) == "string" then profiles[profileId] else nil
	end

	function configured.AcceptsShotIdentity(shooterUserId, ownerUserId, weaponType, modelProfileId)
		local validShooterId = typeof(shooterUserId) == "number"
			and shooterUserId == shooterUserId
			and math.abs(shooterUserId) < math.huge
			and shooterUserId ~= 0
			and shooterUserId == math.floor(shooterUserId)
		local validOwnerId = typeof(ownerUserId) == "number"
			and ownerUserId == ownerUserId
			and math.abs(ownerUserId) < math.huge
			and ownerUserId ~= 0
			and ownerUserId == math.floor(ownerUserId)
		return validShooterId
			and validOwnerId
			and shooterUserId == ownerUserId
			and typeof(weaponType) == "string"
			and profiles[weaponType] ~= nil
			and typeof(modelProfileId) == "string"
			and weaponType == modelProfileId
	end

	function configured.ShouldUseShotMuzzleOrigin(
		shooterUserId,
		ownerUserId,
		weaponType,
		modelProfileId,
		serverOriginOffset
	)
		return configured.AcceptsShotIdentity(shooterUserId, ownerUserId, weaponType, modelProfileId)
			and typeof(serverOriginOffset) == "number"
			and serverOriginOffset == serverOriginOffset
			and serverOriginOffset >= 0
			and serverOriginOffset <= configured.ShotVisual.MaximumServerOriginOffset
	end

	function configured.ResolveMotion(profileId, recoilAlpha, reloadAlpha)
		local recoil = if typeof(profileId) == "string"
			then configured.Motion.RecoilByProfile[profileId]
			else nil
		if not recoil or not profiles[profileId] then return nil end
		local resolvedRecoilAlpha = clampAlpha(recoilAlpha)
		local resolvedReloadAlpha = clampAlpha(reloadAlpha)
		return {
			Weapon = {
				Position = scaledTriple(
					recoil.Position,
					resolvedRecoilAlpha,
					configured.Motion.ReloadWeapon.Position,
					resolvedReloadAlpha
				),
				Rotation = scaledTriple(
					recoil.Rotation,
					resolvedRecoilAlpha,
					configured.Motion.ReloadWeapon.Rotation,
					resolvedReloadAlpha
				),
			},
			Magazine = {
				Position = scaledTriple(
					configured.Motion.ReloadMagazine.Position,
					resolvedReloadAlpha,
					{ 0, 0, 0 },
					0
				),
				Rotation = scaledTriple(
					configured.Motion.ReloadMagazine.Rotation,
					resolvedReloadAlpha,
					{ 0, 0, 0 },
					0
				),
			},
			RecoilAlpha = resolvedRecoilAlpha,
			ReloadAlpha = resolvedReloadAlpha,
			MagazineAlpha = resolvedReloadAlpha,
			Active = resolvedRecoilAlpha >= configured.Motion.MinimumActiveAlpha
				or resolvedReloadAlpha >= configured.Motion.MinimumActiveAlpha,
		}
	end

	function configured.StepMotion(profileId, currentRecoilAlpha, currentReloadAlpha, reloading, deltaTime)
		if not configured.ResolveProfile(profileId)
			or not finiteNumber(deltaTime)
			or deltaTime < 0
		then
			return nil
		end
		local recoilAlpha = clampAlpha(currentRecoilAlpha)
		local reloadAlpha = clampAlpha(currentReloadAlpha)
		return {
			RecoilAlpha = moveAlpha(
				recoilAlpha,
				0,
				deltaTime / configured.Motion.RecoilReturnSeconds
			),
			ReloadAlpha = moveAlpha(
				reloadAlpha,
				if reloading == true then 1 else 0,
				deltaTime / configured.Motion.ReloadBlendSeconds
			),
		}
	end

	function configured.ResolveSupportPose(profileId, rigType, reloadAlpha)
		local profile = if typeof(profileId) == "string" then profiles[profileId] else nil
		local rig = if typeof(rigType) == "string" then configured.SupportPose.Rigs[rigType] else nil
		if not profile or not rig then return nil end
		local resolvedReloadAlpha = clampAlpha(reloadAlpha)
		local releaseRange = configured.SupportPose.ReloadReleaseEndAlpha
			- configured.SupportPose.ReloadReleaseStartAlpha
		local releaseAlpha = math.clamp(
			(resolvedReloadAlpha - configured.SupportPose.ReloadReleaseStartAlpha) / releaseRange,
			0,
			1
		)
		local weight = rig.Weight * (1 - releaseAlpha)
		return {
			Target = cloneTransform(profile.SupportGrip),
			ChainRootName = rig.ChainRootName,
			EndEffectorName = rig.EndEffectorName,
			EndEffectorOffset = cloneTransform(rig.EndEffectorOffset),
			BaseWeight = rig.Weight,
			Weight = weight,
			ReloadAlpha = resolvedReloadAlpha,
			ReleaseAlpha = releaseAlpha,
			Active = weight >= configured.SupportPose.MinimumActiveWeight,
		}
	end

	function configured.ShouldRender(isLocalPlayer, health, downed, seated, distance, maximumDistanceOverride)
		local maximumDistance = if typeof(maximumDistanceOverride) == "number"
			and maximumDistanceOverride == maximumDistanceOverride
			and maximumDistanceOverride >= 0
		then math.min(configured.MaxRenderDistance, maximumDistanceOverride) else configured.MaxRenderDistance
		return isLocalPlayer ~= true
			and typeof(health) == "number"
			and health > 0
			and downed ~= true
			and seated ~= true
			and typeof(distance) == "number"
			and distance == distance
			and distance >= 0
			and distance <= maximumDistance
	end

	function configured.SelectVisibleCandidates(
		candidates: { VisibilityCandidate },
		maximumVisibleOverride: unknown?
	): { VisibilityCandidate }
		local maximumVisible = if typeof(maximumVisibleOverride) == "number"
			and maximumVisibleOverride == maximumVisibleOverride
			and maximumVisibleOverride >= 0
		then math.min(configured.MaxVisibleRemoteWeapons, math.floor(maximumVisibleOverride))
		else configured.MaxVisibleRemoteWeapons
		local selected: { VisibilityCandidate } = {}
		for _, candidate in candidates do table.insert(selected, candidate) end
		table.sort(selected, function(left: VisibilityCandidate, right: VisibilityCandidate)
			if left.Distance == right.Distance then
				return left.SortUserId < right.SortUserId
			end
			return left.Distance < right.Distance
		end)
		while #selected > maximumVisible do
			table.remove(selected)
		end
		return selected
	end

	return configured
end

return WorldWeaponVisualSpec
