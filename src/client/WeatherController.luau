--!strict

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local WeatherController = {}
WeatherController.__index = WeatherController

local function applyProperties(instance, properties)
	for property, value in properties do
		(instance :: any)[property] = value
	end
end

local function makeCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeStroke(parent)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(132, 151, 171)
	stroke.Thickness = 1
	stroke.Transparency = 0.45
	stroke.Parent = parent
end

local function findOrCreate(parent, className, name)
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	local instance = Instance.new(className)
	instance.Name = name
	instance.Parent = parent
	return instance
end

function WeatherController.new(config, gameState, gui, topBar, qualityController)
	local self = setmetatable({}, WeatherController)
	self.Config = config
	self.GameState = gameState
	self.Gui = gui
	self.TopBar = topBar
	self.ApplyToken = 0
	self.ActiveTweens = {}
	self.Connections = {}
	self.ActiveProfile = nil
	self.QualityProfileId = "HIGH"
	self.DustRateScale = 1

	local badge = Instance.new("TextLabel")
	badge.Name = "Weather"
	badge.Position = UDim2.fromOffset(14, 59)
	badge.Size = UDim2.fromOffset(104, 19)
	badge.BackgroundColor3 = Color3.fromRGB(34, 45, 56)
	badge.BackgroundTransparency = 0.12
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.GothamBold
	badge.Text = "天气同步中"
	badge.TextColor3 = Color3.fromRGB(194, 214, 233)
	badge.TextSize = 10
	badge.TextTruncate = Enum.TextTruncate.AtEnd
	badge.ZIndex = 4
	badge.Parent = topBar
	makeCorner(badge, 6)
	makeStroke(badge)
	self.Badge = badge

	self.Atmosphere = findOrCreate(Lighting, "Atmosphere", "TriFrontClientAtmosphere")
	self.ColorCorrection = findOrCreate(Lighting, "ColorCorrectionEffect", "TriFrontWeatherColor")
	self.Bloom = findOrCreate(Lighting, "BloomEffect", "TriFrontWeatherBloom")
	self.SunRays = findOrCreate(Lighting, "SunRaysEffect", "TriFrontWeatherSunRays")
	self.Clouds = findOrCreate(Workspace.Terrain, "Clouds", "TriFrontClientClouds")
	self.Clouds.Enabled = true

	local dustPart = Instance.new("Part")
	dustPart.Name = "TriFrontWeatherDust"
	dustPart.Size = Vector3.new(110, 48, 12)
	dustPart.Anchored = true
	dustPart.CanCollide = false
	dustPart.CanTouch = false
	dustPart.CanQuery = false
	dustPart.CastShadow = false
	dustPart.Transparency = 1
	dustPart.Parent = Workspace
	self.DustPart = dustPart

	local dustEmitter = Instance.new("ParticleEmitter")
	dustEmitter.Name = "Dust"
	dustEmitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dustEmitter.Enabled = false
	dustEmitter.Rate = 0
	dustEmitter.Lifetime = NumberRange.new(1.4, 2.2)
	dustEmitter.Speed = NumberRange.new(18, 30)
	dustEmitter.Drag = 1.2
	dustEmitter.EmissionDirection = Enum.NormalId.Back
	dustEmitter.SpreadAngle = Vector2.new(18, 24)
	dustEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2),
		NumberSequenceKeypoint.new(0.65, 4.8),
		NumberSequenceKeypoint.new(1, 6.2),
	})
	dustEmitter.Squash = NumberSequence.new(0.35)
	dustEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.58),
		NumberSequenceKeypoint.new(0.72, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	dustEmitter.LightEmission = 0
	dustEmitter.LightInfluence = 0.85
	dustEmitter.WindAffectsDrag = true
	dustEmitter.Parent = dustPart
	self.DustEmitter = dustEmitter
	if qualityController then
		qualityController:RegisterConsumer(function(profile)
			self:_applyQuality(profile)
		end)
	end

	return self
end

function WeatherController:_applyDust(profile)
	local baseRate = profile.Dust.Rate
	local effectiveRate = math.max(0, baseRate * self.DustRateScale)
	self.DustEmitter.Enabled = effectiveRate > 0
	self.DustEmitter.Rate = effectiveRate
	self.DustEmitter.Color = ColorSequence.new(profile.Dust.Color)
	self.DustPart:SetAttribute("BaseDustRate", baseRate)
	self.DustPart:SetAttribute("EffectiveDustRate", effectiveRate)
	self.DustPart:SetAttribute("QualityProfile", self.QualityProfileId)
	self.DustPart:SetAttribute("QualityRateScale", self.DustRateScale)
	self.Badge:SetAttribute("DustEnabled", effectiveRate > 0)
	self.Badge:SetAttribute("BaseDustRate", baseRate)
	self.Badge:SetAttribute("EffectiveDustRate", effectiveRate)
	self.Badge:SetAttribute("QualityProfile", self.QualityProfileId)
end

function WeatherController:_applyQuality(profile)
	self.QualityProfileId = profile.Id
	self.DustRateScale = math.clamp(profile.DustRateScale, 0, 1)
	if self.ActiveProfile then
		self:_applyDust(self.ActiveProfile)
	else
		self.DustPart:SetAttribute("QualityProfile", self.QualityProfileId)
		self.DustPart:SetAttribute("QualityRateScale", self.DustRateScale)
	end
end

function WeatherController:_cancelTweens()
	for _, tween in self.ActiveTweens do
		tween:Cancel()
	end
	table.clear(self.ActiveTweens)
end

function WeatherController:_tween(instance, duration, goals)
	if duration <= 0 then
		applyProperties(instance, goals)
		return
	end
	local tween = TweenService:Create(
		instance,
		TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		goals
	)
	table.insert(self.ActiveTweens, tween)
	tween:Play()
end

function WeatherController:_completeApply(token, revision, profile)
	if token ~= self.ApplyToken then
		return
	end
	self:_cancelTweens()
	applyProperties(Lighting, profile.Lighting)
	applyProperties(self.Atmosphere, profile.Atmosphere)
	applyProperties(self.Clouds, profile.Clouds)
	applyProperties(self.ColorCorrection, profile.ColorCorrection)
	applyProperties(self.Bloom, profile.Bloom)
	applyProperties(self.SunRays, profile.SunRays)
	self.Clouds.Enabled = true
	self.ActiveProfile = profile
	self:_applyDust(profile)
	self.Badge:SetAttribute("VisualRevision", revision)
	self.Badge:SetAttribute("AtmosphereDensity", profile.Atmosphere.Density)
	self.Badge:SetAttribute("CloudCover", profile.Clouds.Cover)
	self.Badge:SetAttribute("BloomIntensity", profile.Bloom.Intensity)
	self.Badge:SetAttribute("SunRaysIntensity", profile.SunRays.Intensity)
	self.Badge:SetAttribute("TextFits", self.Badge.TextFits)
	self.DustPart:SetAttribute("VisualRevision", revision)
	self.Gui:SetAttribute("WeatherReady", true)
end

function WeatherController:_applyCurrent()
	local weatherId = self.GameState:GetAttribute("WeatherId")
	local revision = self.GameState:GetAttribute("WeatherRevision")
	if typeof(weatherId) ~= "string" or typeof(revision) ~= "number" then
		return
	end
	local profile = self.Config.ProfileById[weatherId] or self.Config.ProfileById[self.Config.DefaultId]
	if not profile then
		return
	end
	self.ActiveProfile = profile
	local transitionSeconds = math.max(0, tonumber(self.GameState:GetAttribute("WeatherTransitionSeconds")) or 0)
	self.ApplyToken += 1
	local token = self.ApplyToken
	self.Gui:SetAttribute("WeatherReady", false)
	self:_cancelTweens()

	self.Badge.Text = "天气 · " .. profile.DisplayName
	self.Badge.TextColor3 = if profile.Id == "DUST_FRONT"
		then Color3.fromRGB(255, 210, 141)
		else if profile.Id == "OVERCAST" then Color3.fromRGB(190, 205, 222) else Color3.fromRGB(199, 229, 255)
	self.Badge.BackgroundColor3 = if profile.Id == "DUST_FRONT"
		then Color3.fromRGB(91, 62, 31)
		else if profile.Id == "OVERCAST" then Color3.fromRGB(40, 50, 63) else Color3.fromRGB(30, 57, 76)
	self.Badge:SetAttribute("WeatherId", profile.Id)
	self.Badge:SetAttribute("DisplayName", profile.DisplayName)
	self.Badge:SetAttribute("WeatherRevision", revision)
	self.Badge:SetAttribute("TransitionSeconds", transitionSeconds)

	self:_applyDust(profile)
	self.DustPart:SetAttribute("WeatherId", profile.Id)
	self.DustPart:SetAttribute("DustRate", profile.Dust.Rate)

	self:_tween(Lighting, transitionSeconds, {
		Brightness = profile.Lighting.Brightness,
		ClockTime = profile.Lighting.ClockTime,
		ExposureCompensation = profile.Lighting.ExposureCompensation,
		Ambient = profile.Lighting.Ambient,
		OutdoorAmbient = profile.Lighting.OutdoorAmbient,
	})
	self:_tween(self.Atmosphere, transitionSeconds, profile.Atmosphere)
	self:_tween(self.Clouds, transitionSeconds, profile.Clouds)
	self:_tween(self.ColorCorrection, transitionSeconds, profile.ColorCorrection)
	self:_tween(self.Bloom, transitionSeconds, profile.Bloom)
	self:_tween(self.SunRays, transitionSeconds, profile.SunRays)

	if transitionSeconds <= 0 then
		self:_completeApply(token, revision, profile)
	else
		task.delay(transitionSeconds + 0.05, function()
			self:_completeApply(token, revision, profile)
		end)
	end
end

function WeatherController:ApplyLayout(layout)
	self.Badge.Visible = not layout.Compact
	self.Badge.TextSize = if layout.VeryCompact then 9 else 10
	self.Badge:SetAttribute("CompactHidden", layout.Compact)
end

function WeatherController:Start()
	self.Gui:SetAttribute("WeatherReady", false)
	table.insert(self.Connections, self.GameState:GetAttributeChangedSignal("WeatherRevision"):Connect(function()
		self:_applyCurrent()
	end))
	table.insert(self.Connections, RunService.RenderStepped:Connect(function()
		if not self.DustEmitter.Enabled then
			return
		end
		local camera = Workspace.CurrentCamera
		if camera then
			self.DustPart.CFrame = camera.CFrame * CFrame.new(0, 7, -42)
		end
	end))
	self:_applyCurrent()
end

return WeatherController
