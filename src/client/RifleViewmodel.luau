--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local RifleViewmodelSpec = require(shared:WaitForChild("RifleViewmodelSpec"))
local ViewmodelMotion = require(shared:WaitForChild("ViewmodelMotion"))

local RifleViewmodel = {}
RifleViewmodel.__index = RifleViewmodel

local COLORS = {
	Invisible = Color3.new(1, 1, 1),
	Gunmetal = Color3.fromRGB(57, 62, 68),
	GunBlack = Color3.fromRGB(24, 27, 31),
	Polymer = Color3.fromRGB(70, 76, 66),
	Accent = Color3.fromRGB(121, 91, 44),
	Steel = Color3.fromRGB(112, 120, 128),
	Olive = Color3.fromRGB(86, 91, 63),
	Tan = Color3.fromRGB(126, 109, 77),
	Lens = Color3.fromRGB(70, 128, 142),
	Brass = Color3.fromRGB(166, 121, 47),
	SignalOrange = Color3.fromRGB(255, 112, 28),
	SignalLime = Color3.fromRGB(158, 229, 58),
	SignalCyan = Color3.fromRGB(30, 210, 255),
	Uniform = Color3.fromRGB(74, 89, 68),
	Glove = Color3.fromRGB(38, 40, 36),
}

local MATERIALS = {
	Metal = Enum.Material.Metal,
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Fabric = Enum.Material.Fabric,
	Glass = Enum.Material.Glass,
	Neon = Enum.Material.Neon,
}

type PartRecord = {
	Part: BasePart,
	Offset: CFrame,
	Role: string,
}

type Viewmodel = typeof(setmetatable({} :: {
	Config: any,
	AimSpec: any,
	Model: Model,
	Parts: { PartRecord },
	Motion: ViewmodelMotion.State,
	Humanoid: Humanoid?,
	Equipped: boolean,
	Reloading: boolean,
	Aiming: boolean,
	AimAlpha: number,
	ReloadSeconds: number,
	ProfileId: string,
	ProfileBaseX: number,
	ProfileBaseY: number,
	ProfileBaseZ: number,
	MuzzleFlashParticles: number,
	RenderName: string,
	MuzzleEmitter: ParticleEmitter?,
	MuzzleLight: PointLight?,
	FlashToken: number,
	Destroyed: boolean,
}, RifleViewmodel))

local function makeOffset(spec): CFrame
	local position = spec.Position
	local rotation = spec.Rotation
	return CFrame.new(position[1], position[2], position[3])
		* CFrame.Angles(math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3]))
end

local function createPart(model: Model, spec): BasePart
	local part: BasePart
	if spec.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local standardPart = Instance.new("Part")
		if spec.Shape == "Cylinder" then
			standardPart.Shape = Enum.PartType.Cylinder
		end
		part = standardPart
	end
	part.Name = spec.Name
	part.Size = Vector3.new(spec.Size[1], spec.Size[2], spec.Size[3])
	part.Color = COLORS[spec.Color] or COLORS.Gunmetal
	part.Material = MATERIALS[spec.Material] or Enum.Material.SmoothPlastic
	part.Transparency = spec.Transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	part:SetAttribute("Role", spec.Role)
	part.Parent = model
	return part
end

local function attachMuzzleEffects(muzzle: BasePart): (ParticleEmitter, PointLight)
	local attachment = Instance.new("Attachment")
	attachment.Name = "MuzzleAttachment"
	attachment.Position = Vector3.new(muzzle.Size.X * 0.5, 0, 0)
	attachment.Parent = muzzle

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Flash"
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Texture = "rbxasset://textures/particles/fire_main.dds"
	emitter.Lifetime = NumberRange.new(0.025, 0.045)
	emitter.Speed = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.new(12, 12)
	emitter.LightEmission = 1
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 239, 164), Color3.fromRGB(255, 117, 30))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.35, 0.52),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = attachment

	local light = Instance.new("PointLight")
	light.Name = "FlashLight"
	light.Enabled = false
	light.Brightness = 2.8
	light.Range = 9
	light.Color = Color3.fromRGB(255, 190, 92)
	light.Shadows = false
	light.Parent = attachment

	return emitter, light
end

local function buildProfile(self: Viewmodel, profile)
	local previousParent = self.Model.Parent
	self.Model:Destroy()
	local model = Instance.new("Model")
	model.Name = "TriFrontRifleViewmodel"
	model:SetAttribute("SpecVersion", RifleViewmodelSpec.Version)
	model:SetAttribute("ProfileId", profile.Id)
	model:SetAttribute("WeaponName", profile.WeaponName)
	model:SetAttribute("Silhouette", profile.Silhouette)
	model:SetAttribute("BaseOffsetX", profile.BaseOffset[1])
	model:SetAttribute("BaseOffsetY", profile.BaseOffset[2])
	model:SetAttribute("BaseOffsetZ", profile.BaseOffset[3])
	model:SetAttribute("PartCount", #profile.Parts)
	model:SetAttribute("PartBudget", RifleViewmodelSpec.PartBudget)
	model:SetAttribute("MuzzleFlashParticles", profile.MuzzleFlashParticles)
	model:SetAttribute("AimSpecVersion", self.AimSpec.Version)
	model:SetAttribute("Aiming", self.Aiming)
	model:SetAttribute("AimAlpha", self.AimAlpha)
	self.Model = model
	self.Parts = {}
	self.MuzzleEmitter = nil
	self.MuzzleLight = nil
	self.ProfileId = profile.Id
	self.ProfileBaseX = profile.BaseOffset[1]
	self.ProfileBaseY = profile.BaseOffset[2]
	self.ProfileBaseZ = profile.BaseOffset[3]
	self.MuzzleFlashParticles = profile.MuzzleFlashParticles

	for _, spec in profile.Parts do
		local part = createPart(model, spec)
		table.insert(self.Parts, {
			Part = part,
			Offset = makeOffset(spec),
			Role = spec.Role,
		})
		if spec.Role == "Root" then
			model.PrimaryPart = part
		elseif spec.Role == "Muzzle" then
			self.MuzzleEmitter, self.MuzzleLight = attachMuzzleEffects(part)
		end
	end
	if previousParent then
		model.Parent = previousParent
	end
end

function RifleViewmodel.new(config, aimSpec): Viewmodel
	local model = Instance.new("Model")

	local self = setmetatable({
		Config = config,
		AimSpec = aimSpec,
		Model = model,
		Parts = {},
		Motion = ViewmodelMotion.newState(),
		Humanoid = nil,
		Equipped = false,
		Reloading = false,
		Aiming = false,
		AimAlpha = 0,
		ReloadSeconds = config.ReloadSeconds,
		ProfileId = "",
		ProfileBaseX = 0,
		ProfileBaseY = 0,
		ProfileBaseZ = 0,
		MuzzleFlashParticles = 3,
		RenderName = "TriFrontRifleViewmodel_" .. tostring(Players.LocalPlayer.UserId),
		MuzzleEmitter = nil,
		MuzzleLight = nil,
		FlashToken = 0,
		Destroyed = false,
	}, RifleViewmodel) :: Viewmodel
	local defaultProfile = RifleViewmodelSpec.ResolveProfile(RifleViewmodelSpec.DefaultProfileId)
	assert(defaultProfile ~= nil, "default rifle viewmodel profile missing")
	buildProfile(self, defaultProfile)

	RunService:BindToRenderStep(self.RenderName, Enum.RenderPriority.Camera.Value + 1, function(deltaTime)
		self:_step(deltaTime)
	end)
	return self
end

function RifleViewmodel:_isVisible(): boolean
	return self.Equipped and self.Humanoid ~= nil and self.Humanoid.Health > 0
end

function RifleViewmodel:_step(deltaTime: number)
	if self.Destroyed then
		return
	end

	local humanoid = self.Humanoid
	local moveMagnitude = if humanoid then humanoid.MoveDirection.Magnitude else 0
	local mouseDelta = UserInputService:GetMouseDelta()
	local motion = ViewmodelMotion.step(
		self.Motion,
		self.Config,
		deltaTime,
		mouseDelta.X,
		mouseDelta.Y,
		moveMagnitude,
		self.Reloading,
		self.ReloadSeconds
	)
	local aimAllowed = self.Aiming and not self.Reloading
	local aimTarget = self.AimSpec.TargetAlpha(self.Aiming, aimAllowed)
	self.AimAlpha = self.AimSpec.StepAlpha(self.AimAlpha, aimTarget, deltaTime)
	local aimOffset = self.AimSpec.ResolveViewmodelOffset(self.ProfileId, self.AimAlpha)
	local motionScale = self.AimSpec.ResolveMotionScale(self.AimAlpha)
	self.Model:SetAttribute("Aiming", aimAllowed)
	self.Model:SetAttribute("AimAlpha", self.AimAlpha)

	local camera = workspace.CurrentCamera
	if not camera or not self:_isVisible() then
		self.Model.Parent = nil
		return
	end
	if self.Model.Parent ~= camera then
		self.Model.Parent = camera
	end

	local root = camera.CFrame
		* CFrame.new(
			self.Config.BaseX + self.ProfileBaseX + aimOffset.X,
			self.Config.BaseY + self.ProfileBaseY + aimOffset.Y,
			self.Config.BaseZ + self.ProfileBaseZ + aimOffset.Z
		)
		* CFrame.new(motion.OffsetX * motionScale, motion.OffsetY * motionScale, motion.OffsetZ * motionScale)
		* CFrame.Angles(motion.Pitch * motionScale, motion.Yaw * motionScale, motion.Roll * motionScale)

	for _, record in self.Parts do
		local roleOffset = CFrame.new()
		if record.Role == "Magazine" then
			roleOffset = CFrame.new(0, -0.68 * motion.MagazineDrop, 0.05 * motion.MagazineDrop)
				* CFrame.Angles(math.rad(11) * motion.MagazineDrop, 0, math.rad(4) * motion.MagazineDrop)
		elseif record.Role == "LeftArm" then
			roleOffset = CFrame.new(0.04 * motion.LeftHandDrop, -0.25 * motion.LeftHandDrop, 0.12 * motion.LeftHandDrop)
				* CFrame.Angles(math.rad(16) * motion.LeftHandDrop, 0, math.rad(-10) * motion.LeftHandDrop)
		elseif record.Role == "LeftHand" then
			roleOffset = CFrame.new(0.03 * motion.LeftHandDrop, -0.42 * motion.LeftHandDrop, 0.10 * motion.LeftHandDrop)
				* CFrame.Angles(math.rad(22) * motion.LeftHandDrop, 0, math.rad(-12) * motion.LeftHandDrop)
		end
		record.Part.CFrame = root * roleOffset * record.Offset
	end
end

function RifleViewmodel:BindHumanoid(humanoid: Humanoid?)
	self.Humanoid = humanoid
	self.Motion = ViewmodelMotion.newState()
	self.Aiming = false
	self.AimAlpha = 0
end

function RifleViewmodel:SetEquipped(equipped: boolean)
	self.Equipped = equipped
	if not equipped then
		self.Aiming = false
		self.Model.Parent = nil
	end
end

function RifleViewmodel:SetAiming(aiming: boolean)
	self.Aiming = aiming == true and self.Equipped
end

function RifleViewmodel:SetReloading(reloading: boolean)
	self.Reloading = reloading
end

function RifleViewmodel:SetReloadSeconds(reloadSeconds: number)
	if reloadSeconds == reloadSeconds and reloadSeconds > 0 and reloadSeconds < 10 then
		self.ReloadSeconds = reloadSeconds
	end
end

function RifleViewmodel:SetWeaponProfile(profileId: string): boolean
	local profile = RifleViewmodelSpec.ResolveProfile(profileId)
	if not profile then
		return false
	end
	if self.ProfileId == profile.Id and #self.Parts == #profile.Parts then
		return true
	end
	buildProfile(self, profile)
	self.Motion = ViewmodelMotion.newState()
	return true
end

function RifleViewmodel:GetProfileId(): string
	return self.ProfileId
end

function RifleViewmodel:GetPartCount(): number
	return #self.Parts
end

function RifleViewmodel:PlayFire()
	if not self:_isVisible() then
		return
	end
	ViewmodelMotion.addRecoil(self.Motion, self.Config)
	if self.MuzzleEmitter then
		self.MuzzleEmitter:Emit(self.MuzzleFlashParticles)
	end
	if self.MuzzleLight then
		self.FlashToken += 1
		local token = self.FlashToken
		self.MuzzleLight.Enabled = true
		task.delay(self.Config.MuzzleFlashSeconds, function()
			if not self.Destroyed and token == self.FlashToken and self.MuzzleLight then
				self.MuzzleLight.Enabled = false
			end
		end)
	end
end

function RifleViewmodel:Destroy()
	if self.Destroyed then
		return
	end
	self.Destroyed = true
	RunService:UnbindFromRenderStep(self.RenderName)
	self.Model:Destroy()
end

return RifleViewmodel
