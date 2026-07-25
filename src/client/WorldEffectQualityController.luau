--!strict

local Workspace = game:GetService("Workspace")

local WorldEffectQualityController = {}
WorldEffectQualityController.__index = WorldEffectQualityController

local function disconnectAll(connections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

function WorldEffectQualityController.new(spec, gui, qualityController)
	local self = setmetatable({}, WorldEffectQualityController)
	self.Spec = spec
	self.Gui = gui
	self.ProfileId = spec.DefaultDesktopId
	self.RateScale = 1
	self.Tracked = {}
	self.Connections = {}
	self.Revision = 0
	self.Started = false

	local telemetry = Instance.new("Folder")
	telemetry.Name = "TriFrontWorldEffects"
	telemetry:SetAttribute("Ready", false)
	telemetry:SetAttribute("SpecVersion", spec.Version)
	telemetry:SetAttribute("QualityProfile", self.ProfileId)
	telemetry:SetAttribute("RateScale", self.RateScale)
	telemetry:SetAttribute("TrackedEmitterCount", 0)
	telemetry:SetAttribute("EnabledEmitterCount", 0)
	telemetry:SetAttribute("BaseRateTotal", 0)
	telemetry:SetAttribute("EffectiveRateTotal", 0)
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

function WorldEffectQualityController:_baseRate(emitter)
	local baseRate = emitter:GetAttribute(self.Spec.WorldEffectBaseRateAttribute)
	if not self.Spec.IsFiniteNumber(baseRate) or baseRate < 0 then
		return nil
	end
	return baseRate
end

function WorldEffectQualityController:_publish()
	local trackedCount = 0
	local enabledCount = 0
	local baseRateTotal = 0
	local effectiveRateTotal = 0
	for emitter in self.Tracked do
		if emitter.Parent and emitter:IsDescendantOf(Workspace) then
			local baseRate = self:_baseRate(emitter)
			if baseRate then
				trackedCount += 1
				baseRateTotal += baseRate
				effectiveRateTotal += emitter.Rate
				if emitter.Enabled and emitter.Rate > 0 then
					enabledCount += 1
				end
			end
		end
	end
	self.Telemetry:SetAttribute("Ready", self.Started)
	self.Telemetry:SetAttribute("SpecVersion", self.Spec.Version)
	self.Telemetry:SetAttribute("QualityProfile", self.ProfileId)
	self.Telemetry:SetAttribute("RateScale", self.RateScale)
	self.Telemetry:SetAttribute("TrackedEmitterCount", trackedCount)
	self.Telemetry:SetAttribute("EnabledEmitterCount", enabledCount)
	self.Telemetry:SetAttribute("BaseRateTotal", baseRateTotal)
	self.Telemetry:SetAttribute("EffectiveRateTotal", effectiveRateTotal)
	self.Telemetry:SetAttribute("Revision", self.Revision)
end

function WorldEffectQualityController:_applyEmitter(emitter)
	local baseRate = self:_baseRate(emitter)
	if not baseRate then
		return false
	end
	local effectiveRate = baseRate * self.RateScale
	if math.abs(emitter.Rate - effectiveRate) > 0.001 then
		emitter.Rate = effectiveRate
	end
	return true
end

function WorldEffectQualityController:_applyAll()
	for emitter in self.Tracked do
		self:_applyEmitter(emitter)
	end
	self.Revision += 1
	self:_publish()
end

function WorldEffectQualityController:_untrack(emitter)
	local record = self.Tracked[emitter]
	if not record then
		return
	end
	self.Tracked[emitter] = nil
	disconnectAll(record.Connections)
	self.Revision += 1
	self:_publish()
end

function WorldEffectQualityController:_scheduleApply(emitter)
	local record = self.Tracked[emitter]
	if not record then
		return
	end
	record.ApplyToken += 1
	local token = record.ApplyToken
	task.defer(function()
		local current = self.Tracked[emitter]
		if current ~= record or record.ApplyToken ~= token then
			return
		end
		if emitter:GetAttribute(self.Spec.WorldEffectScalableAttribute) ~= true
			or not emitter:IsDescendantOf(Workspace)
		then
			self:_untrack(emitter)
			return
		end
		self:_applyEmitter(emitter)
		self.Revision += 1
		self:_publish()
	end)
end

function WorldEffectQualityController:_track(emitter)
	if self.Tracked[emitter]
		or emitter:GetAttribute(self.Spec.WorldEffectScalableAttribute) ~= true
		or not self:_baseRate(emitter)
	then
		return
	end
	local record = {
		Connections = {},
		ApplyToken = 0,
	}
	self.Tracked[emitter] = record
	table.insert(record.Connections, emitter:GetAttributeChangedSignal(self.Spec.WorldEffectBaseRateAttribute):Connect(function()
		self:_scheduleApply(emitter)
	end))
	table.insert(record.Connections, emitter:GetAttributeChangedSignal(self.Spec.WorldEffectScalableAttribute):Connect(function()
		self:_scheduleApply(emitter)
	end))
	table.insert(record.Connections, emitter:GetPropertyChangedSignal("Enabled"):Connect(function()
		self:_publish()
	end))
	table.insert(record.Connections, emitter:GetPropertyChangedSignal("Rate"):Connect(function()
		local baseRate = self:_baseRate(emitter)
		if baseRate and math.abs(emitter.Rate - baseRate * self.RateScale) > 0.001 then
			self:_scheduleApply(emitter)
		end
	end))
	table.insert(record.Connections, emitter.AncestryChanged:Connect(function()
		task.defer(function()
			if self.Tracked[emitter] == record and not emitter:IsDescendantOf(Workspace) then
				self:_untrack(emitter)
			end
		end)
	end))
	self:_applyEmitter(emitter)
	self.Revision += 1
	self:_publish()
end

function WorldEffectQualityController:_consider(instance)
	if instance:IsA("ParticleEmitter") then
		self:_track(instance)
	end
end

function WorldEffectQualityController:_applyQuality(profile)
	self.ProfileId = profile.Id
	self.RateScale = math.clamp(profile.WorldEffectRateScale, 0, 1)
	self:_applyAll()
end

function WorldEffectQualityController:Start()
	if self.Started then
		return
	end
	self.Started = true
	table.insert(self.Connections, Workspace.DescendantAdded:Connect(function(instance)
		self:_consider(instance)
	end))
	for _, instance in Workspace:GetDescendants() do
		self:_consider(instance)
	end
	self.Revision += 1
	self:_publish()
end

function WorldEffectQualityController:Destroy()
	disconnectAll(self.Connections)
	local emitters = {}
	for emitter in self.Tracked do
		table.insert(emitters, emitter)
	end
	for _, emitter in emitters do
		self:_untrack(emitter)
	end
	self.Started = false
	self.Revision += 1
	self:_publish()
end

return WorldEffectQualityController
