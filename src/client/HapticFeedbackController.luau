--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HapticFeedbackController = {}
HapticFeedbackController.__index = HapticFeedbackController

local function studioAutomationAllowed()
	if not RunService:IsStudio() then
		return false
	end
	local folder = ReplicatedStorage:FindFirstChild("MultiplayerTest")
	return folder ~= nil and folder:GetAttribute("Protocol") == "TriFrontMultiplayerSmoke"
end

local function finite(value)
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function HapticFeedbackController.new(spec, remotes, player, gui, inputController)
	local self = setmetatable({}, HapticFeedbackController)
	self.Spec = spec
	self.Remotes = remotes
	self.Player = player
	self.Gui = gui
	self.InputController = inputController
	self.Root = nil
	self.Automation = nil
	self.Connections = {}
	self.ActiveEffects = {}
	self.LastPlayedAt = {}
	self.Started = false
	self.ApiAvailable = false
	self.AttemptSerial = 0
	self.PlaySerial = 0
	self.SuppressedCount = 0
	self.ModeSuppressedCount = 0
	self.CooldownCount = 0
	self.ActiveCapCount = 0
	self.ErrorCount = 0
	self.Revision = 0
	self.LastEventId = ""
	self.LastEffectType = ""
	self.LastCode = "INITIAL"
	self.LastSource = ""
	self.LastPosition = Vector3.zero
	self.LastRadius = 0
	return self
end

function HapticFeedbackController:_activeCount()
	local count = 0
	for effect in self.ActiveEffects do
		if effect.Parent then
			count += 1
		end
	end
	return count
end

function HapticFeedbackController:_writeAttributes()
	local root = self.Root
	if not root then
		return
	end
	root:SetAttribute("Ready", self.Started)
	root:SetAttribute("SpecVersion", self.Spec.Version)
	root:SetAttribute("FeedbackMode", self.Spec.Mode)
	root:SetAttribute("InputMode", self.InputController:GetMode())
	root:SetAttribute("ApiClass", self.Spec.ApiClass)
	root:SetAttribute("ApiAvailable", self.ApiAvailable)
	root:SetAttribute("MaxActiveEffects", self.Spec.MaxActiveEffects)
	root:SetAttribute("ActiveCount", self:_activeCount())
	root:SetAttribute("AttemptSerial", self.AttemptSerial)
	root:SetAttribute("PlaySerial", self.PlaySerial)
	root:SetAttribute("SuppressedCount", self.SuppressedCount)
	root:SetAttribute("ModeSuppressedCount", self.ModeSuppressedCount)
	root:SetAttribute("CooldownCount", self.CooldownCount)
	root:SetAttribute("ActiveCapCount", self.ActiveCapCount)
	root:SetAttribute("ErrorCount", self.ErrorCount)
	root:SetAttribute("LastEventId", self.LastEventId)
	root:SetAttribute("LastEffectType", self.LastEffectType)
	root:SetAttribute("LastCode", self.LastCode)
	root:SetAttribute("LastSource", self.LastSource)
	root:SetAttribute("LastPosition", self.LastPosition)
	root:SetAttribute("LastRadius", self.LastRadius)
	root:SetAttribute("Revision", self.Revision)
end

function HapticFeedbackController:_readState()
	self:_writeAttributes()
	return {
		Ready = self.Started,
		SpecVersion = self.Spec.Version,
		FeedbackMode = self.Spec.Mode,
		InputMode = self.InputController:GetMode(),
		ApiClass = self.Spec.ApiClass,
		ApiAvailable = self.ApiAvailable,
		MaxActiveEffects = self.Spec.MaxActiveEffects,
		ActiveCount = self:_activeCount(),
		AttemptSerial = self.AttemptSerial,
		PlaySerial = self.PlaySerial,
		SuppressedCount = self.SuppressedCount,
		ModeSuppressedCount = self.ModeSuppressedCount,
		CooldownCount = self.CooldownCount,
		ActiveCapCount = self.ActiveCapCount,
		ErrorCount = self.ErrorCount,
		LastEventId = self.LastEventId,
		LastEffectType = self.LastEffectType,
		LastCode = self.LastCode,
		LastSource = self.LastSource,
		LastPosition = self.LastPosition,
		LastRadius = self.LastRadius,
		Revision = self.Revision,
	}
end

function HapticFeedbackController:_record(
	eventId,
	effectType,
	code,
	source,
	position,
	radius
)
	self.LastEventId = eventId
	self.LastEffectType = effectType
	self.LastCode = code
	self.LastSource = source
	self.LastPosition = if typeof(position) == "Vector3" then position else Vector3.zero
	self.LastRadius = if finite(radius) then math.max(0, radius) else 0
	self.Revision += 1
	self:_writeAttributes()
end

function HapticFeedbackController:_removeEffect(effect)
	local record = self.ActiveEffects[effect]
	if not record then
		return
	end
	self.ActiveEffects[effect] = nil
	if record.Ended then
		record.Ended:Disconnect()
	end
	if record.Ancestry then
		record.Ancestry:Disconnect()
	end
	if effect.Parent then
		effect:Destroy()
	end
	self.Revision += 1
	self:_writeAttributes()
end

function HapticFeedbackController:_probeApi()
	local ok, probe = pcall(function()
		return Instance.new(self.Spec.ApiClass)
	end)
	if ok and probe then
		self.ApiAvailable = probe.ClassName == self.Spec.ApiClass
		probe:Destroy()
	else
		self.ApiAvailable = false
	end
end

function HapticFeedbackController:Trigger(eventId, position, source)
	local now = os.clock()
	local definition = self.Spec.Resolve(eventId)
	local request = self.Spec.ResolveRequest(
		eventId,
		self.InputController:GetMode(),
		now,
		if definition then self.LastPlayedAt[definition.Id] else nil,
		self:_activeCount()
	)
	self.AttemptSerial += 1
	local resolvedId = if definition then definition.Id else ""
	local resolvedType = if definition then definition.EffectType else ""
	local resolvedSource = if typeof(source) == "string" then source else ""
	local resolvedPosition = if typeof(position) == "Vector3" then position else Vector3.zero
	local resolvedRadius = if definition then definition.Radius else 0

	if not request.Accepted then
		self.SuppressedCount += 1
		if request.Code == "MODE_DISABLED" then
			self.ModeSuppressedCount += 1
		elseif request.Code == "COOLDOWN" then
			self.CooldownCount += 1
		elseif request.Code == "ACTIVE_CAP" then
			self.ActiveCapCount += 1
		end
		self:_record(resolvedId, resolvedType, request.Code, resolvedSource, resolvedPosition, resolvedRadius)
		return self:_readState()
	end
	if definition.Spatial and typeof(position) ~= "Vector3" then
		self.SuppressedCount += 1
		self:_record(definition.Id, definition.EffectType, "INVALID_POSITION", resolvedSource, nil, definition.Radius)
		return self:_readState()
	end
	if not self.ApiAvailable or not self.Root then
		self.SuppressedCount += 1
		self:_record(definition.Id, definition.EffectType, "API_UNAVAILABLE", resolvedSource, position, definition.Radius)
		return self:_readState()
	end

	local effectType = (Enum.HapticEffectType :: any)[definition.EffectType]
	if effectType == nil then
		self.ErrorCount += 1
		self:_record(definition.Id, definition.EffectType, "EFFECT_TYPE_UNAVAILABLE", resolvedSource, position, definition.Radius)
		return self:_readState()
	end

	local createdOk, created = pcall(function()
		local effect = Instance.new(self.Spec.ApiClass)
		local hapticEffect = effect :: any
		effect.Name = "Haptic_" .. definition.Id
		hapticEffect.Looped = false
		hapticEffect.Type = effectType
		if definition.Spatial then
			hapticEffect.Position = position
			hapticEffect.Radius = definition.Radius
		end
		effect.Parent = self.Root
		return effect
	end)
	if not createdOk or not created then
		self.ErrorCount += 1
		self:_record(definition.Id, definition.EffectType, "CREATE_FAILED", resolvedSource, position, definition.Radius)
		return self:_readState()
	end

	local effect = created
	local hapticEffect = effect :: any
	local record = {
		Ended = nil,
		Ancestry = nil,
	}
	self.ActiveEffects[effect] = record
	local connectedOk = pcall(function()
		record.Ended = hapticEffect.Ended:Connect(function()
			self:_removeEffect(effect)
		end)
		record.Ancestry = effect.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				self:_removeEffect(effect)
			end
		end)
	end)
	if not connectedOk then
		self.ActiveEffects[effect] = nil
		effect:Destroy()
		self.ErrorCount += 1
		self:_record(definition.Id, definition.EffectType, "CONNECT_FAILED", resolvedSource, position, definition.Radius)
		return self:_readState()
	end

	local playedOk = pcall(function()
		hapticEffect:Play()
	end)
	if not playedOk then
		self:_removeEffect(effect)
		self.ErrorCount += 1
		self:_record(definition.Id, definition.EffectType, "PLAY_FAILED", resolvedSource, position, definition.Radius)
		return self:_readState()
	end

	Debris:AddItem(effect, definition.LifetimeSeconds)
	self.LastPlayedAt[definition.Id] = now
	self.PlaySerial += 1
	self:_record(definition.Id, definition.EffectType, "PLAYED", resolvedSource, position, definition.Radius)
	return self:_readState()
end

function HapticFeedbackController:_createAutomation()
	if not studioAutomationAllowed() then
		return
	end
	local existing = self.Gui:FindFirstChild("HapticFeedbackAutomation")
	if existing then
		existing:Destroy()
	end
	local automation = Instance.new("BindableFunction")
	automation.Name = "HapticFeedbackAutomation"
	automation.OnInvoke = function(action, value)
		if action == "Read" then
			return self:_readState()
		elseif action == "Trigger" and typeof(value) == "table" then
			return self:Trigger(value.EventId, value.Position, "STUDIO_AUTOMATION")
		end
		error("Unknown haptic feedback automation action: " .. tostring(action))
	end
	automation.Parent = self.Gui
	self.Automation = automation
end

function HapticFeedbackController:Start()
	if self.Started then
		return
	end
	self.Started = true
	local oldRoot = Workspace:FindFirstChild("TriFrontHapticFeedback_" .. tostring(self.Player.UserId))
	if oldRoot then
		oldRoot:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "TriFrontHapticFeedback_" .. tostring(self.Player.UserId)
	root.Parent = Workspace
	self.Root = root
	self:_probeApi()
	self:_createAutomation()

	table.insert(self.Connections, self.Gui:GetAttributeChangedSignal("InputMode"):Connect(function()
		self.Revision += 1
		self:_writeAttributes()
	end))
	table.insert(self.Connections, self.Remotes.ShotFX.OnClientEvent:Connect(function(
		_origin,
		_hitPosition,
		_teamId,
		weaponType,
		shooterUserId
	)
		if shooterUserId == self.Player.UserId then
			local eventId = self.Spec.ShotEventId(weaponType)
			if eventId then
				self:Trigger(eventId, nil, "SHOT_FX")
			end
		end
	end))
	table.insert(self.Connections, self.Remotes.HitConfirm.OnClientEvent:Connect(function(killed)
		self:Trigger(if killed == true then "KILL_CONFIRM" else "HIT_CONFIRM", nil, "HIT_CONFIRM")
	end))
	table.insert(self.Connections, self.Remotes.DamageFeedback.OnClientEvent:Connect(function()
		self:Trigger("DAMAGE_RECEIVED", nil, "DAMAGE_FEEDBACK")
	end))
	table.insert(self.Connections, self.Remotes.AudioEvent.OnClientEvent:Connect(function(slotId, position)
		local eventId = self.Spec.AudioEventId(slotId)
		if eventId then
			self:Trigger(eventId, position, "AUDIO_EVENT")
		end
	end))
	self:_writeAttributes()
end

function HapticFeedbackController:Destroy()
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	table.clear(self.Connections)
	local effects = {}
	for effect in self.ActiveEffects do
		table.insert(effects, effect)
	end
	for _, effect in effects do
		self:_removeEffect(effect)
	end
	table.clear(self.LastPlayedAt)
	if self.Automation then
		self.Automation:Destroy()
		self.Automation = nil
	end
	if self.Root then
		self.Root:Destroy()
		self.Root = nil
	end
	self.Started = false
end

return HapticFeedbackController
