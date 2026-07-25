--!strict

local PerformanceQualityController = {}
PerformanceQualityController.__index = PerformanceQualityController

function PerformanceQualityController.new(spec, gui, runService)
	local self = setmetatable({}, PerformanceQualityController)
	self.Spec = spec
	self.Gui = gui
	self.RunService = runService or game:GetService("RunService")
	self.Profile = spec.ResolveProfile(spec.DefaultDesktopId)
	self.ProfileId = self.Profile.Id
	self.ForcedProfileId = nil
	self.LowSamples = 0
	self.HighSamples = 0
	self.CooldownSeconds = 0
	self.LastSampleFps = 0
	self.FrameCount = 0
	self.FrameElapsed = 0
	self.AcceptanceSamples = {}
	self.AcceptanceContext = ""
	self.AcceptanceFrameCount = 0
	self.AcceptanceFrameElapsed = 0
	self.Acceptance = spec.EvaluateAcceptance(self.AcceptanceSamples)
	self.Revision = 0
	self.Reason = "INITIAL"
	self.Consumers = {}
	self.Connections = {}
	self.Started = false
	self:_publish(false)
	return self
end

function PerformanceQualityController:_acceptanceContextKey()
	local size = self.Gui.AbsoluteSize
	local mode = self.Gui:GetAttribute("InputMode")
	local forced = self.ForcedProfileId or "AUTO"
	return string.format(
		"%s|%s|%s|%dx%d",
		if type(mode) == "string" then mode else "UNKNOWN",
		self.ProfileId,
		forced,
		math.max(0, math.floor(size.X + 0.5)),
		math.max(0, math.floor(size.Y + 0.5))
	)
end

function PerformanceQualityController:_resetAcceptance(contextKey)
	table.clear(self.AcceptanceSamples)
	self.AcceptanceContext = contextKey or self:_acceptanceContextKey()
	self.AcceptanceFrameCount = 0
	self.AcceptanceFrameElapsed = 0
	self.Acceptance = self.Spec.EvaluateAcceptance(self.AcceptanceSamples)
end

function PerformanceQualityController:_recordAcceptanceSample(fps)
	local contextKey = self:_acceptanceContextKey()
	if contextKey ~= self.AcceptanceContext then
		self:_resetAcceptance(contextKey)
	end
	table.insert(self.AcceptanceSamples, fps)
	while #self.AcceptanceSamples > self.Spec.AcceptanceWindowSampleCount do
		table.remove(self.AcceptanceSamples, 1)
	end
	self.Acceptance = self.Spec.EvaluateAcceptance(self.AcceptanceSamples)
end

function PerformanceQualityController:_trackAcceptanceFrame(deltaTime)
	local contextKey = self:_acceptanceContextKey()
	local contextReset = false
	if contextKey ~= self.AcceptanceContext then
		self:_resetAcceptance(contextKey)
		contextReset = true
	end
	if deltaTime > self.Spec.AcceptanceMaximumFrameDeltaSeconds then
		if not contextReset then
			self:_resetAcceptance(contextKey)
		end
		self:_publish(self.Started)
		return
	end
	if contextReset then
		self:_publish(self.Started)
	end
	self.AcceptanceFrameCount += 1
	self.AcceptanceFrameElapsed += deltaTime
	if self.AcceptanceFrameElapsed < self.Spec.SampleIntervalSeconds then
		return
	end
	local fps = self.AcceptanceFrameCount / math.max(0.001, self.AcceptanceFrameElapsed)
	self:_recordAcceptanceSample(math.floor(fps * 10 + 0.5) / 10)
	self.AcceptanceFrameCount = 0
	self.AcceptanceFrameElapsed = 0
end

function PerformanceQualityController:_publish(ready)
	local profile = self.Profile
	local contextKey = self:_acceptanceContextKey()
	if contextKey ~= self.AcceptanceContext then
		self:_resetAcceptance(contextKey)
	end
	local acceptance = self.Acceptance
	local size = self.Gui.AbsoluteSize
	self.Gui:SetAttribute("PerformanceQualityReady", ready == true)
	self.Gui:SetAttribute("PerformanceQualityVersion", self.Spec.Version)
	self.Gui:SetAttribute("PerformanceQualityProfile", profile.Id)
	self.Gui:SetAttribute("PerformanceQualityReason", self.Reason)
	self.Gui:SetAttribute("PerformanceQualityRevision", self.Revision)
	self.Gui:SetAttribute("PerformanceQualityForced", self.ForcedProfileId ~= nil)
	self.Gui:SetAttribute("PerformanceQualitySampleFps", self.LastSampleFps)
	self.Gui:SetAttribute("PerformanceQualityLowSamples", self.LowSamples)
	self.Gui:SetAttribute("PerformanceQualityHighSamples", self.HighSamples)
	self.Gui:SetAttribute("PerformanceQualityCooldown", self.CooldownSeconds)
	self.Gui:SetAttribute("PerformanceQualityDustRateScale", profile.DustRateScale)
	self.Gui:SetAttribute("PerformanceQualityWorldEffectRateScale", profile.WorldEffectRateScale)
	self.Gui:SetAttribute("PerformanceQualityWorldWeaponMaxVisible", profile.WorldWeaponMaxVisible)
	self.Gui:SetAttribute("PerformanceQualityWorldWeaponMaxDistance", profile.WorldWeaponMaxDistance)
	self.Gui:SetAttribute("PerformanceQualityWorldWeaponRefreshSeconds", profile.WorldWeaponRefreshSeconds)
	self.Gui:SetAttribute("PerformanceAcceptanceReady", acceptance.Ready)
	self.Gui:SetAttribute("PerformanceAcceptancePassed", acceptance.Passed)
	self.Gui:SetAttribute("PerformanceAcceptanceCode", acceptance.Code)
	self.Gui:SetAttribute("PerformanceAcceptanceSampleCount", acceptance.SampleCount)
	self.Gui:SetAttribute("PerformanceAcceptanceWindowSeconds", acceptance.WindowSeconds)
	self.Gui:SetAttribute("PerformanceAcceptanceAverageFps", acceptance.AverageFps)
	self.Gui:SetAttribute("PerformanceAcceptanceP10Fps", acceptance.P10Fps)
	self.Gui:SetAttribute("PerformanceAcceptanceMinimumFps", acceptance.MinimumFps)
	self.Gui:SetAttribute("PerformanceAcceptanceContext", self.AcceptanceContext)
	self.Gui:SetAttribute("PerformanceAcceptanceInputMode", self.Gui:GetAttribute("InputMode"))
	self.Gui:SetAttribute("PerformanceAcceptanceProfile", profile.Id)
	self.Gui:SetAttribute("PerformanceAcceptanceViewportWidth", math.max(0, math.floor(size.X + 0.5)))
	self.Gui:SetAttribute("PerformanceAcceptanceViewportHeight", math.max(0, math.floor(size.Y + 0.5)))
end

function PerformanceQualityController:_notify()
	for _, consumer in self.Consumers do
		local ok, message = pcall(consumer, self.Profile)
		if not ok then
			warn("[TRI-FRONT] performance quality consumer failed: " .. tostring(message))
		end
	end
end

function PerformanceQualityController:_setProfile(profileId, reason, forceRevision)
	local profile = self.Spec.ResolveProfile(profileId)
	if not profile then
		return false
	end
	local changed = profile.Id ~= self.ProfileId
	self.Profile = profile
	self.ProfileId = profile.Id
	self.Reason = reason
	if changed or forceRevision == true then
		self.Revision += 1
	end
	if changed then
		self:_notify()
	end
	self:_publish(self.Started)
	return true
end

function PerformanceQualityController:RegisterConsumer(consumer)
	if type(consumer) ~= "function" then
		return false
	end
	table.insert(self.Consumers, consumer)
	local ok, message = pcall(consumer, self.Profile)
	if not ok then
		warn("[TRI-FRONT] performance quality consumer failed: " .. tostring(message))
		return false
	end
	return true
end

function PerformanceQualityController:GetProfile()
	return self.Profile
end

function PerformanceQualityController:SetStudioProfileOverride(profileId)
	if not self.RunService:IsStudio() then
		return false
	end
	if profileId == "AUTO" then
		self.ForcedProfileId = nil
		self.LowSamples = 0
		self.HighSamples = 0
		self.CooldownSeconds = 0
		local initial = self.Spec.ResolveInitialProfile(
			self.Gui:GetAttribute("InputMode"),
			self.Gui.AbsoluteSize.X,
			self.Gui.AbsoluteSize.Y
		)
		return self:_setProfile(initial.Id, "STUDIO_AUTO", true)
	end
	local profile = self.Spec.ResolveProfile(profileId)
	if not profile then
		return false
	end
	self.ForcedProfileId = profile.Id
	self.LowSamples = 0
	self.HighSamples = 0
	self.CooldownSeconds = 0
	return self:_setProfile(profile.Id, "STUDIO_OVERRIDE", true)
end

function PerformanceQualityController:_sample(deltaTime)
	if not self.Spec.IsFiniteNumber(deltaTime) or deltaTime <= 0 then
		self:_resetAcceptance(self:_acceptanceContextKey())
		self:_publish(self.Started)
		return
	end
	self:_trackAcceptanceFrame(deltaTime)
	self.FrameCount += 1
	self.FrameElapsed += math.min(deltaTime, self.Spec.MaximumFrameDeltaSeconds)
	if self.FrameElapsed < self.Spec.SampleIntervalSeconds then
		return
	end
	local fps = self.FrameCount / math.max(0.001, self.FrameElapsed)
	self.LastSampleFps = math.floor(fps * 10 + 0.5) / 10
	self.FrameCount = 0
	self.FrameElapsed = 0
	if self.ForcedProfileId then
		self.Reason = "STUDIO_OVERRIDE"
		self:_publish(true)
		return
	end
	local evaluation = self.Spec.Evaluate(
		self.ProfileId,
		fps,
		self.LowSamples,
		self.HighSamples,
		self.CooldownSeconds
	)
	self.LowSamples = evaluation.LowSamples
	self.HighSamples = evaluation.HighSamples
	self.CooldownSeconds = evaluation.CooldownSeconds
	self.Reason = evaluation.Reason
	if evaluation.Changed then
		self:_setProfile(evaluation.ProfileId, evaluation.Reason, false)
	else
		self:_publish(true)
	end
end

function PerformanceQualityController:Start()
	if self.Started then
		return
	end
	self.Started = true
	local initial = self.Spec.ResolveInitialProfile(
		self.Gui:GetAttribute("InputMode"),
		self.Gui.AbsoluteSize.X,
		self.Gui.AbsoluteSize.Y
	)
	self:_setProfile(initial.Id, "DEVICE_INITIAL", true)
	table.insert(self.Connections, self.RunService.RenderStepped:Connect(function(deltaTime)
		self:_sample(deltaTime)
	end))
	self:_publish(true)
end

function PerformanceQualityController:Destroy()
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	table.clear(self.Connections)
	table.clear(self.Consumers)
	self.Started = false
	self:_publish(false)
end

return PerformanceQualityController
