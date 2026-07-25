--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldWeaponController = {}
WorldWeaponController.__index = WorldWeaponController

local MATERIALS = {
	Metal = Enum.Material.Metal,
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Glass = Enum.Material.Glass,
	Neon = Enum.Material.Neon,
}

local function transformCFrame(transform)
	local position = transform.Position
	local rotation = transform.Rotation
	return CFrame.new(position[1], position[2], position[3])
		* CFrame.Angles(math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3]))
end

local function partOffset(partSpec)
	return CFrame.new(partSpec.Position[1], partSpec.Position[2], partSpec.Position[3])
		* CFrame.Angles(
			math.rad(partSpec.Rotation[1]),
			math.rad(partSpec.Rotation[2]),
			math.rad(partSpec.Rotation[3])
		)
end

local function disconnectAll(connections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

function WorldWeaponController.new(config, gui, qualityController)
	local self = setmetatable({}, WorldWeaponController)
	self.Config = config
	self.Spec = config.WorldWeaponVisual
	self.Gui = gui
	self.States = {}
	self.Connections = {}
	self.Accumulator = 0
	self.RefreshRequested = true
	self.Revision = 0
	self.Started = false
	self.QualityProfileId = "HIGH"
	self.MaxVisible = self.Spec.MaxVisibleRemoteWeapons
	self.MaxRenderDistance = self.Spec.MaxRenderDistance
	self.RefreshSeconds = self.Spec.VisibilityRefreshSeconds

	local telemetry = Instance.new("Folder")
	telemetry.Name = "TriFrontWorldWeapons"
	telemetry:SetAttribute("Ready", false)
	telemetry:SetAttribute("SpecVersion", self.Spec.Version)
	telemetry:SetAttribute("ProfileCount", #self.Spec.ProfileOrder)
	telemetry:SetAttribute("PartBudget", self.Spec.PartBudget)
	telemetry:SetAttribute("BaseMaxVisible", self.Spec.MaxVisibleRemoteWeapons)
	telemetry:SetAttribute("BaseMaxRenderDistance", self.Spec.MaxRenderDistance)
	telemetry:SetAttribute("MaxVisible", self.Spec.MaxVisibleRemoteWeapons)
	telemetry:SetAttribute("MaxRenderDistance", self.Spec.MaxRenderDistance)
	telemetry:SetAttribute("RefreshSeconds", self.Spec.VisibilityRefreshSeconds)
	telemetry:SetAttribute("QualityProfile", self.QualityProfileId)
	telemetry:SetAttribute("TrackedCount", 0)
	telemetry:SetAttribute("ActiveModelCount", 0)
	telemetry:SetAttribute("ActivePartCount", 0)
	telemetry:SetAttribute("ShotVisualVersion", self.Spec.ShotVisual.ProtocolVersion)
	telemetry:SetAttribute("AcceptedShotCount", 0)
	telemetry:SetAttribute("LastShotShooterUserId", 0)
	telemetry:SetAttribute("LastShotWeaponType", "")
	telemetry:SetAttribute("MotionVersion", self.Spec.Motion.Version)
	telemetry:SetAttribute("SupportPoseVersion", self.Spec.SupportPose.Version)
	telemetry:SetAttribute("RecoilAnimationCount", 0)
	telemetry:SetAttribute("ActiveMotionCount", 0)
	telemetry:SetAttribute("ActiveReloadCount", 0)
	telemetry:SetAttribute("ActiveSupportPoseCount", 0)
	telemetry:SetAttribute("Revision", 0)
	telemetry.Parent = gui
	self.Telemetry = telemetry
	if qualityController then
		qualityController:RegisterConsumer(function(profile)
			self:_applyQuality(profile)
		end)
	end
	return self
end

function WorldWeaponController:_applyQuality(profile)
	self.QualityProfileId = profile.Id
	self.MaxVisible = math.clamp(math.floor(profile.WorldWeaponMaxVisible), 0, self.Spec.MaxVisibleRemoteWeapons)
	self.MaxRenderDistance = math.clamp(profile.WorldWeaponMaxDistance, 0, self.Spec.MaxRenderDistance)
	self.RefreshSeconds = math.max(self.Spec.VisibilityRefreshSeconds, profile.WorldWeaponRefreshSeconds)
	self.Telemetry:SetAttribute("QualityProfile", self.QualityProfileId)
	self.Telemetry:SetAttribute("MaxVisible", self.MaxVisible)
	self.Telemetry:SetAttribute("MaxRenderDistance", self.MaxRenderDistance)
	self.Telemetry:SetAttribute("RefreshSeconds", self.RefreshSeconds)
	self.RefreshRequested = true
end

function WorldWeaponController:_state(target)
	local state = self.States[target]
	if not state then
		state = {
			Revision = 0,
			BuildToken = 0,
			PlayerConnections = {},
			CharacterConnections = {},
			Character = nil,
			Model = nil,
			SupportControl = nil,
			ProfileId = nil,
			FlashToken = 0,
			RecoilAlpha = 0,
			ReloadAlpha = 0,
			RecoilSerial = 0,
			Building = false,
			Desired = false,
		}
		self.States[target] = state
	end
	return state
end

function WorldWeaponController:_destroyModel(state)
	local model = state.Model
	local supportControl = state.SupportControl
	state.Model = nil
	state.SupportControl = nil
	state.ProfileId = nil
	state.FlashToken += 1
	state.RecoilAlpha = 0
	state.ReloadAlpha = 0
	state.RecoilSerial = 0
	if supportControl then
		supportControl:Destroy()
	end
	if model then
		model:Destroy()
	end
end

function WorldWeaponController:_invalidate(target, destroyModel)
	local state = self.States[target]
	if not state then return end
	state.Revision += 1
	state.BuildToken += 1
	state.Building = false
	if destroyModel then
		self:_destroyModel(state)
	end
	self.RefreshRequested = true
end

function WorldWeaponController:_clearCharacter(state)
	disconnectAll(state.CharacterConnections)
	state.Character = nil
	state.Desired = false
	state.Revision += 1
	state.BuildToken += 1
	state.Building = false
	self:_destroyModel(state)
end

function WorldWeaponController:_bindCharacter(target, character)
	local state = self:_state(target)
	self:_clearCharacter(state)
	state.Character = character
	state.Revision += 1
	table.insert(state.CharacterConnections, character.ChildAdded:Connect(function(child)
		if child.Name == "RightHand"
			or child.Name == "Right Arm"
			or child.Name == "LeftUpperArm"
			or child.Name == "LeftHand"
			or child.Name == "Left Arm"
			or child.Name == "Torso"
			or child:IsA("Humanoid")
		then
			self:_invalidate(target, false)
		end
	end))
	table.insert(state.CharacterConnections, character.ChildRemoved:Connect(function(child)
		if child.Name == "RightHand"
			or child.Name == "Right Arm"
			or child.Name == "LeftUpperArm"
			or child.Name == "LeftHand"
			or child.Name == "Left Arm"
			or child.Name == "Torso"
			or child:IsA("Humanoid")
		then
			self:_invalidate(target, true)
		end
	end))
	table.insert(state.CharacterConnections, character.AncestryChanged:Connect(function(_, parent)
		if state.Character == character then
			if parent == nil then
				state.Revision += 1
				state.BuildToken += 1
				state.Building = false
				self:_destroyModel(state)
			end
			self.RefreshRequested = true
		end
	end))
	self.RefreshRequested = true
end

function WorldWeaponController:_unbindPlayer(target)
	local state = self.States[target]
	if not state then return end
	disconnectAll(state.PlayerConnections)
	self:_clearCharacter(state)
	self.States[target] = nil
	self.RefreshRequested = true
end

function WorldWeaponController:_bindPlayer(target)
	if target == Players.LocalPlayer or self.States[target] then return end
	local state = self:_state(target)
	table.insert(state.PlayerConnections, target.CharacterAdded:Connect(function(character)
		self:_bindCharacter(target, character)
	end))
	table.insert(state.PlayerConnections, target.CharacterRemoving:Connect(function(character)
		if state.Character == character then
			self:_clearCharacter(state)
			self.RefreshRequested = true
		end
	end))
	table.insert(state.PlayerConnections, target:GetAttributeChangedSignal("LoadoutSpawnSerial"):Connect(function()
		self:_invalidate(target, true)
	end))
	table.insert(state.PlayerConnections, target:GetAttributeChangedSignal("Downed"):Connect(function()
		self.RefreshRequested = true
	end))
	if target.Character then
		self:_bindCharacter(target, target.Character)
	end
end

function WorldWeaponController:_candidate(target, state, cameraPosition)
	local character = target.Character
	if not character or character ~= state.Character or character.Parent == nil then return nil end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local rightHand = character:FindFirstChild("RightHand")
	local rightArm = character:FindFirstChild("Right Arm")
	local limb = if rightHand and rightHand:IsA("BasePart")
		then rightHand
		else if rightArm and rightArm:IsA("BasePart") then rightArm else nil
	if not humanoid or not root or not root:IsA("BasePart") or not limb then return nil end
	local distance = (root.Position - cameraPosition).Magnitude
	if not self.Spec.ShouldRender(
		false,
		humanoid.Health,
		target:GetAttribute("Downed"),
		humanoid.SeatPart ~= nil or humanoid.Sit,
		distance,
		self.MaxRenderDistance
	) then
		return nil
	end
	local loadoutId = target:GetAttribute("ActiveLoadoutId")
	local profile = self.Spec.ResolveProfile(loadoutId) or self.Spec.ResolveProfile(self.Spec.DefaultProfileId)
	if not profile then return nil end
	local rigType = if limb.Name == "RightHand" then "R15" else "R6"
	local grip = profile.Grip[rigType]
	if not grip or limb.Name ~= grip.PartName then return nil end
	local supportPose = self.Spec.ResolveSupportPose(profile.Id, rigType, 0)
	if not supportPose then return nil end
	local supportChainRoot = character:FindFirstChild(supportPose.ChainRootName)
	local supportEndEffector = character:FindFirstChild(supportPose.EndEffectorName)
	if not supportChainRoot
		or not supportChainRoot:IsA("BasePart")
		or not supportEndEffector
		or not supportEndEffector:IsA("BasePart")
	then
		return nil
	end
	local gripAttachment = nil
	if grip.AttachmentName ~= "" then
		local attachment = limb:FindFirstChild(grip.AttachmentName)
		if not attachment or not attachment:IsA("Attachment") then return nil end
		gripAttachment = attachment
	end
	return {
		Target = target,
		State = state,
		Character = character,
		Humanoid = humanoid,
		Limb = limb,
		RigType = rigType,
		Grip = grip,
		GripAttachment = gripAttachment,
		SupportPose = supportPose,
		SupportChainRoot = supportChainRoot,
		SupportEndEffector = supportEndEffector,
		SpawnSerial = target:GetAttribute("LoadoutSpawnSerial") or 0,
		Distance = distance,
		SortUserId = target.UserId,
		Profile = profile,
	}
end

function WorldWeaponController:_createPart(model, profileId, partSpec)
	local part: BasePart
	if partSpec.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local standardPart = Instance.new("Part")
		standardPart.Shape = if partSpec.Shape == "Cylinder" then Enum.PartType.Cylinder else Enum.PartType.Block
		part = standardPart
	end
	part.Name = partSpec.Name
	part.Size = Vector3.new(partSpec.Size[1], partSpec.Size[2], partSpec.Size[3])
	local rgb = self.Spec.Colors[partSpec.Color] or self.Spec.Colors.Gunmetal
	part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	part.Material = MATERIALS[partSpec.Material] or Enum.Material.SmoothPlastic
	part.Transparency = partSpec.Transparency or 0
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part:SetAttribute("WorldWeaponRole", partSpec.Role)
	part:SetAttribute("ProfileId", profileId)
	part.Parent = model
	return part
end

function WorldWeaponController:_buildModel(record)
	local profile = record.Profile
	local character = record.Character
	local limb = record.Limb
	local grip = record.Grip
	if not grip or limb.Name ~= grip.PartName then return nil end

	local model = Instance.new("Model")
	model.Name = self.Spec.ModelName
	model:SetAttribute("Ready", false)
	model:SetAttribute("SpecVersion", self.Spec.Version)
	model:SetAttribute("SourceViewmodelVersion", self.Spec.SourceViewmodelVersion)
	model:SetAttribute("OwnerUserId", record.Target.UserId)
	model:SetAttribute("ViewerUserId", Players.LocalPlayer.UserId)
	model:SetAttribute("ProfileId", profile.Id)
	model:SetAttribute("WeaponName", profile.WeaponName)
	model:SetAttribute("Silhouette", profile.Silhouette)
	model:SetAttribute("PartCount", #profile.Parts)
	model:SetAttribute("PartBudget", self.Spec.PartBudget)
	model:SetAttribute("JointCount", #profile.Parts)
	model:SetAttribute("JointBudget", self.Spec.JointBudget)
	model:SetAttribute("RigType", record.RigType)
	model:SetAttribute("GripPartName", limb.Name)
	model:SetAttribute("LoadoutSpawnSerial", record.SpawnSerial)
	model:SetAttribute("Visible", true)
	model:SetAttribute("ShotVisualVersion", self.Spec.ShotVisual.ProtocolVersion)
	model:SetAttribute("ShotSerial", 0)
	model:SetAttribute("LastShotShooterUserId", 0)
	model:SetAttribute("LastShotWeaponType", "")
	model:SetAttribute("LastShotOriginOffset", -1)
	model:SetAttribute("LastShotUsedMuzzleOrigin", false)
	model:SetAttribute("MotionVersion", self.Spec.Motion.Version)
	model:SetAttribute("SupportPoseVersion", self.Spec.SupportPose.Version)
	model:SetAttribute("SupportPoseReady", false)
	model:SetAttribute("SupportPoseRigType", record.RigType)
	model:SetAttribute("SupportPoseWeight", 0)
	model:SetAttribute("SupportPoseBaseWeight", record.SupportPose.BaseWeight)
	model:SetAttribute("SupportPoseActive", false)
	model:SetAttribute("RecoilSerial", 0)
	model:SetAttribute("Reloading", record.Target:GetAttribute("Reloading") == true)
	model:SetAttribute("MotionActive", false)
	model:SetAttribute("RecoilAlpha", 0)
	model:SetAttribute("ReloadAlpha", 0)
	model:SetAttribute("MagazineAlpha", 0)

	local parts = {}
	local rootPart = nil
	local muzzlePart = nil
	local magazinePart = nil
	for _, partSpec in profile.Parts do
		local part = self:_createPart(model, profile.Id, partSpec)
		parts[partSpec.Name] = part
		if partSpec.Role == "Root" then
			rootPart = part
		elseif partSpec.Role == "Muzzle" then
			muzzlePart = part
		elseif partSpec.Role == "Magazine" then
			magazinePart = part
		end
	end
	if not rootPart or not magazinePart then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = rootPart

	local attachmentOffset = if record.GripAttachment then record.GripAttachment.CFrame else CFrame.new()
	local gripOffset = attachmentOffset * transformCFrame(grip)
	local rootCFrame = limb.CFrame * gripOffset
	for _, partSpec in profile.Parts do
		local part = parts[partSpec.Name]
		part.CFrame = rootCFrame * partOffset(partSpec)
		if part ~= rootPart then
			if part == magazinePart then
				local magazineMotor = Instance.new("Motor6D")
				magazineMotor.Name = self.Spec.MagazineMotorName
				magazineMotor.Part0 = rootPart
				magazineMotor.Part1 = part
				magazineMotor.C0 = partOffset(partSpec)
				magazineMotor.C1 = CFrame.new()
				magazineMotor.Parent = part
			else
				local weld = Instance.new("WeldConstraint")
				weld.Name = "WorldWeld_" .. partSpec.Name
				weld.Part0 = rootPart
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end

	local gripMotor = Instance.new("Motor6D")
	gripMotor.Name = self.Spec.GripMotorName
	gripMotor.Part0 = limb
	gripMotor.Part1 = rootPart
	gripMotor.C0 = gripOffset
	gripMotor.C1 = CFrame.new()
	gripMotor.Parent = rootPart

	local supportTarget = Instance.new("Attachment")
	supportTarget.Name = self.Spec.SupportPose.TargetAttachmentName
	supportTarget.CFrame = transformCFrame(record.SupportPose.Target)
	supportTarget:SetAttribute("ProfileId", profile.Id)
	supportTarget:SetAttribute("OwnerUserId", record.Target.UserId)
	supportTarget.Parent = rootPart

	local supportControl = Instance.new("IKControl")
	supportControl.Name = self.Spec.SupportPose.ControlName
	supportControl.Type = Enum.IKControlType.Transform
	supportControl.ChainRoot = record.SupportChainRoot
	supportControl.EndEffector = record.SupportEndEffector
	supportControl.EndEffectorOffset = transformCFrame(record.SupportPose.EndEffectorOffset)
	supportControl.Target = supportTarget
	supportControl.Weight = record.SupportPose.Weight
	supportControl.SmoothTime = self.Spec.SupportPose.SmoothTime
	supportControl.Priority = self.Spec.SupportPose.Priority
	supportControl.Enabled = record.SupportPose.Active
	supportControl:SetAttribute("OwnerUserId", record.Target.UserId)
	supportControl:SetAttribute("ViewerUserId", Players.LocalPlayer.UserId)
	supportControl:SetAttribute("ProfileId", profile.Id)
	supportControl.Parent = record.Humanoid
	model:SetAttribute("SupportPoseReady", true)
	model:SetAttribute("SupportPoseWeight", record.SupportPose.Weight)
	model:SetAttribute("SupportPoseActive", record.SupportPose.Active)

	if muzzlePart then
		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = self.Spec.ShotVisual.AttachmentName
		muzzleAttachment.Position = Vector3.new(muzzlePart.Size.X * 0.5, 0, 0)
		muzzleAttachment.Parent = muzzlePart

		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = self.Spec.ShotVisual.EmitterName
		emitter.Enabled = false
		emitter.Rate = 0
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(
			Color3.fromRGB(255, 242, 181),
			Color3.fromRGB(255, 132, 45)
		)
		emitter.LightEmission = 1
		emitter.Lifetime = NumberRange.new(0.025, 0.05)
		emitter.Speed = NumberRange.new(0.8, 2.4)
		emitter.Drag = 8
		emitter.EmissionDirection = Enum.NormalId.Right
		emitter.SpreadAngle = Vector2.new(10, 10)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-90, 90)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.32),
			NumberSequenceKeypoint.new(0.25, 0.72),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.6, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.LockedToPart = true
		emitter.Parent = muzzleAttachment

		local light = Instance.new("PointLight")
		light.Name = self.Spec.ShotVisual.LightName
		light.Enabled = false
		light.Brightness = 0
		light.Color = Color3.fromRGB(255, 177, 82)
		light.Range = self.Spec.ShotVisual.LightRange
		light.Shadows = false
		light.Parent = muzzleAttachment
	end

	model:SetAttribute("Ready", true)
	model.Parent = character
	return model, supportControl
end

function WorldWeaponController:_scheduleBuild(record)
	local state = record.State
	if state.Building then return end
	state.BuildToken += 1
	local buildToken = state.BuildToken
	state.Building = true
	local revision = state.Revision
	local character = record.Character
	local profileId = record.Profile.Id
	local limb = record.Limb
	local spawnSerial = record.SpawnSerial
	task.defer(function()
		if state.BuildToken ~= buildToken
			or state.Revision ~= revision
			or not state.Desired
			or state.Character ~= character
			or record.Target.Character ~= character
			or limb.Parent ~= character
			or record.SupportChainRoot.Parent ~= character
			or record.SupportEndEffector.Parent ~= character
			or (record.Grip.AttachmentName ~= "" and (not record.GripAttachment or record.GripAttachment.Parent ~= limb))
			or record.Target:GetAttribute("LoadoutSpawnSerial") ~= spawnSerial
		then
			if state.BuildToken == buildToken then state.Building = false end
			return
		end
		local model, supportControl = self:_buildModel(record)
		if state.BuildToken == buildToken then state.Building = false end
		if not model then
			if supportControl then supportControl:Destroy() end
			return
		end
		if state.BuildToken ~= buildToken
			or state.Revision ~= revision
			or not state.Desired
			or state.Character ~= character
			or record.Target.Character ~= character
			or limb.Parent ~= character
			or record.SupportChainRoot.Parent ~= character
			or record.SupportEndEffector.Parent ~= character
			or (record.Grip.AttachmentName ~= "" and (not record.GripAttachment or record.GripAttachment.Parent ~= limb))
			or record.Target:GetAttribute("LoadoutSpawnSerial") ~= spawnSerial
		then
			if supportControl then supportControl:Destroy() end
			model:Destroy()
			return
		end
		self:_destroyModel(state)
		state.Model = model
		state.SupportControl = supportControl
		state.ProfileId = profileId
		self:_updateTelemetry()
	end)
end

function WorldWeaponController:_updateTelemetry()
	local trackedCount = 0
	local activeModelCount = 0
	local activePartCount = 0
	for _, state in self.States do
		trackedCount += 1
		local model = state.Model
		if model and model.Parent then
			activeModelCount += 1
			activePartCount += tonumber(model:GetAttribute("PartCount")) or 0
		end
	end
	if self.Telemetry:GetAttribute("TrackedCount") ~= trackedCount
		or self.Telemetry:GetAttribute("ActiveModelCount") ~= activeModelCount
		or self.Telemetry:GetAttribute("ActivePartCount") ~= activePartCount
	then
		self.Revision += 1
		self.Telemetry:SetAttribute("TrackedCount", trackedCount)
		self.Telemetry:SetAttribute("ActiveModelCount", activeModelCount)
		self.Telemetry:SetAttribute("ActivePartCount", activePartCount)
		self.Telemetry:SetAttribute("Revision", self.Revision)
	end
end

function WorldWeaponController:_updateMotion(deltaTime)
	local activeMotionCount = 0
	local activeReloadCount = 0
	local activeSupportPoseCount = 0
	for target, state in self.States do
		local model = state.Model
		if model and model.Parent and state.ProfileId then
			local step = self.Spec.StepMotion(
				state.ProfileId,
				state.RecoilAlpha,
				state.ReloadAlpha,
				target:GetAttribute("Reloading") == true,
				deltaTime
			)
			if step then
				state.RecoilAlpha = step.RecoilAlpha
				state.ReloadAlpha = step.ReloadAlpha
				local motion = self.Spec.ResolveMotion(
					state.ProfileId,
					state.RecoilAlpha,
					state.ReloadAlpha
				)
				local primaryPart = model.PrimaryPart
				local gripMotor = primaryPart and primaryPart:FindFirstChild(self.Spec.GripMotorName)
				local magazineMotor = model:FindFirstChild(self.Spec.MagazineMotorName, true)
				if motion
					and gripMotor
					and gripMotor:IsA("Motor6D")
					and magazineMotor
					and magazineMotor:IsA("Motor6D")
				then
					gripMotor.Transform = transformCFrame(motion.Weapon)
					magazineMotor.Transform = transformCFrame(motion.Magazine)
					model:SetAttribute("Reloading", target:GetAttribute("Reloading") == true)
					model:SetAttribute("MotionActive", motion.Active)
					model:SetAttribute("RecoilAlpha", motion.RecoilAlpha)
					model:SetAttribute("ReloadAlpha", motion.ReloadAlpha)
					model:SetAttribute("MagazineAlpha", motion.MagazineAlpha)
					if motion.Active then activeMotionCount += 1 end
					if motion.ReloadAlpha >= self.Spec.Motion.MinimumActiveAlpha then
						activeReloadCount += 1
					end
					local supportPose = self.Spec.ResolveSupportPose(
						state.ProfileId,
						model:GetAttribute("RigType"),
						state.ReloadAlpha
					)
					local supportControl = state.SupportControl
					if supportPose
						and supportControl
						and supportControl.Parent
						and supportControl.Target
						and supportControl.Target:IsDescendantOf(model)
					then
						supportControl.Weight = supportPose.Weight
						supportControl.Enabled = supportPose.Active
						model:SetAttribute("SupportPoseWeight", supportPose.Weight)
						model:SetAttribute("SupportPoseBaseWeight", supportPose.BaseWeight)
						model:SetAttribute("SupportPoseActive", supportPose.Active)
						if supportPose.Active then activeSupportPoseCount += 1 end
					else
						self.RefreshRequested = true
					end
				else
					self.RefreshRequested = true
				end
			end
		end
	end
	self.Telemetry:SetAttribute("ActiveMotionCount", activeMotionCount)
	self.Telemetry:SetAttribute("ActiveReloadCount", activeReloadCount)
	self.Telemetry:SetAttribute("ActiveSupportPoseCount", activeSupportPoseCount)
end

function WorldWeaponController:_refresh()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local candidates = {}
	for target, state in self.States do
		state.Desired = false
		if target.Character ~= state.Character then
			if target.Character then
				self:_bindCharacter(target, target.Character)
			elseif state.Character then
				self:_clearCharacter(state)
			end
		end
		local candidate = self:_candidate(target, state, camera.CFrame.Position)
		if candidate then table.insert(candidates, candidate) end
	end
	local selectedCandidates = self.Spec.SelectVisibleCandidates(candidates, self.MaxVisible)
	local selectedByState = {}
	for _, candidate in selectedCandidates do
		candidate.State.Desired = true
		selectedByState[candidate.State] = candidate
	end

	for _, state in self.States do
		local candidate = selectedByState[state]
		if not candidate then
			if state.Building then
				state.Revision += 1
				state.BuildToken += 1
			end
			state.Building = false
			self:_destroyModel(state)
		else
			local model = state.Model
			local primaryPart = model and model.PrimaryPart
			local gripMotor = primaryPart and primaryPart:FindFirstChild(self.Spec.GripMotorName)
			local magazineMotor = model and model:FindFirstChild(self.Spec.MagazineMotorName, true)
			local supportControl = state.SupportControl
			local validModel = model ~= nil
				and model.Parent == candidate.Character
				and state.ProfileId == candidate.Profile.Id
				and model:GetAttribute("GripPartName") == candidate.Limb.Name
				and model:GetAttribute("LoadoutSpawnSerial") == candidate.SpawnSerial
				and primaryPart ~= nil
				and gripMotor ~= nil
				and gripMotor:IsA("Motor6D")
				and gripMotor.Part0 == candidate.Limb
				and gripMotor.Part1 == primaryPart
				and magazineMotor ~= nil
				and magazineMotor:IsA("Motor6D")
				and magazineMotor.Part0 == primaryPart
				and magazineMotor.Part1 ~= nil
				and magazineMotor.Part1:GetAttribute("WorldWeaponRole") == "Magazine"
				and model:GetAttribute("SupportPoseReady") == true
				and model:GetAttribute("SupportPoseVersion") == self.Spec.SupportPose.Version
				and supportControl ~= nil
				and supportControl.Parent == candidate.Humanoid
				and supportControl.ChainRoot == candidate.SupportChainRoot
				and supportControl.EndEffector == candidate.SupportEndEffector
				and supportControl.Target ~= nil
				and supportControl.Target:IsDescendantOf(model)
			if not validModel then
				self:_destroyModel(state)
				self:_scheduleBuild(candidate)
			end
		end
	end
	self:_updateTelemetry()
end

function WorldWeaponController:PlayAcceptedShot(shooterUserId, weaponType, serverOrigin)
	if typeof(serverOrigin) ~= "Vector3" then return nil end
	local target = nil
	local state = nil
	for candidate, candidateState in self.States do
		if candidate.UserId == shooterUserId then
			target = candidate
			state = candidateState
			break
		end
	end
	if not target or not state then return nil end

	local model = state.Model
	if not model or model.Parent ~= state.Character then return nil end
	local ownerUserId = model:GetAttribute("OwnerUserId")
	local modelProfileId = model:GetAttribute("ProfileId")
	if not self.Spec.AcceptsShotIdentity(shooterUserId, ownerUserId, weaponType, modelProfileId) then
		return nil
	end

	local shotVisual = self.Spec.ShotVisual
	local attachment = model:FindFirstChild(shotVisual.AttachmentName, true)
	if not attachment or not attachment:IsA("Attachment") then return nil end
	local emitter = attachment:FindFirstChild(shotVisual.EmitterName)
	local light = attachment:FindFirstChild(shotVisual.LightName)
	if not emitter or not emitter:IsA("ParticleEmitter") or not light or not light:IsA("PointLight") then
		return nil
	end

	local muzzleOrigin = attachment.WorldPosition
	local originOffset = (muzzleOrigin - serverOrigin).Magnitude
	local useMuzzleOrigin = self.Spec.ShouldUseShotMuzzleOrigin(
		shooterUserId,
		ownerUserId,
		weaponType,
		modelProfileId,
		originOffset
	)
	local storedOffset = if originOffset == originOffset and originOffset < math.huge then originOffset else -1
	local shotSerial = (tonumber(model:GetAttribute("ShotSerial")) or 0) + 1
	model:SetAttribute("ShotSerial", shotSerial)
	model:SetAttribute("LastShotShooterUserId", shooterUserId)
	model:SetAttribute("LastShotWeaponType", weaponType)
	model:SetAttribute("LastShotOriginOffset", storedOffset)
	model:SetAttribute("LastShotUsedMuzzleOrigin", useMuzzleOrigin)
	state.RecoilAlpha = 1
	state.RecoilSerial += 1
	model:SetAttribute("RecoilAlpha", 1)
	model:SetAttribute("RecoilSerial", state.RecoilSerial)
	model:SetAttribute("MotionActive", true)

	local particleCount = shotVisual.ParticleCountByQuality[self.QualityProfileId]
		or shotVisual.ParticleCountByQuality.LOW
	emitter:Emit(particleCount)

	state.FlashToken += 1
	local flashToken = state.FlashToken
	local brightness = shotVisual.LightBrightnessByQuality[self.QualityProfileId]
		or shotVisual.LightBrightnessByQuality.LOW
	if brightness > 0 then
		light.Brightness = brightness
		light.Enabled = true
		task.delay(shotVisual.FlashSeconds, function()
			if state.FlashToken == flashToken and light.Parent then
				light.Enabled = false
				light.Brightness = 0
			end
		end)
	else
		light.Enabled = false
		light.Brightness = 0
	end

	self.Telemetry:SetAttribute(
		"AcceptedShotCount",
		(tonumber(self.Telemetry:GetAttribute("AcceptedShotCount")) or 0) + 1
	)
	self.Telemetry:SetAttribute("LastShotShooterUserId", shooterUserId)
	self.Telemetry:SetAttribute("LastShotWeaponType", weaponType)
	self.Telemetry:SetAttribute(
		"RecoilAnimationCount",
		(tonumber(self.Telemetry:GetAttribute("RecoilAnimationCount")) or 0) + 1
	)
	return if useMuzzleOrigin then muzzleOrigin else nil
end

function WorldWeaponController:Start()
	if self.Started then return end
	self.Started = true
	for _, target in Players:GetPlayers() do
		self:_bindPlayer(target)
	end
	table.insert(self.Connections, Players.PlayerAdded:Connect(function(target)
		self:_bindPlayer(target)
	end))
	table.insert(self.Connections, Players.PlayerRemoving:Connect(function(target)
		self:_unbindPlayer(target)
	end))
	table.insert(self.Connections, RunService.Heartbeat:Connect(function(deltaTime)
		self:_updateMotion(deltaTime)
		self.Accumulator += deltaTime
		if self.RefreshRequested or self.Accumulator >= self.RefreshSeconds then
			self.Accumulator = 0
			self.RefreshRequested = false
			self:_refresh()
		end
	end))
	self.Telemetry:SetAttribute("Ready", true)
	self:_updateTelemetry()
end

function WorldWeaponController:Destroy()
	if not self.Started then return end
	self.Started = false
	disconnectAll(self.Connections)
	local targets = {}
	for target in self.States do table.insert(targets, target) end
	for _, target in targets do self:_unbindPlayer(target) end
	self.Telemetry:Destroy()
end

return WorldWeaponController
