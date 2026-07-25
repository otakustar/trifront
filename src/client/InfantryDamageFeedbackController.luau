--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local InfantryDamageFeedbackController = {}
InfantryDamageFeedbackController.__index = InfantryDamageFeedbackController

local function disconnectAll(connections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function close(left, right)
	return math.abs(left - right) <= 0.01
end

local function uniformDirection(spec)
	return spec.ResolveDirection(0, 0, 0, 0, 0, -1, 1, 0)
end

local function validDirectionSignal(spec, player, payload, previousSerial)
	if typeof(payload) ~= "table"
		or typeof(payload.SourcePosition) ~= "Vector3"
	then
		return false
	end
	local valid = spec.ValidateDirectionSignalFields(
		payload.Version,
		payload.Serial,
		payload.SourcePosition.X,
		payload.SourcePosition.Y,
		payload.SourcePosition.Z,
		payload.Damage,
		payload.HealthBefore,
		payload.HealthAfter,
		payload.SourceId,
		payload.AttackerUserId,
		if RunService:IsStudio() then math.max(1, math.abs(player.UserId)) else player.UserId
	)
	return valid and payload.Serial > previousSerial
end

local function createEdge(layer, name, size, position, anchorPoint, rotation, spec)
	local edge = Instance.new("Frame")
	edge.Name = name
	edge.Size = size
	edge.Position = position
	edge.AnchorPoint = anchorPoint
	edge.BackgroundColor3 = Color3.fromRGB(190, 18, 24)
	edge.BackgroundTransparency = 1
	edge.BorderSizePixel = 0
	edge.ZIndex = spec.LayerZIndex
	edge.Parent = layer

	local gradient = Instance.new("UIGradient")
	gradient.Name = "InwardFade"
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.38, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = edge
	return edge
end

function InfantryDamageFeedbackController.new(spec, gui, player, damageFeedbackRemote, runService)
	local self = setmetatable({}, InfantryDamageFeedbackController)
	self.Spec = spec
	self.Gui = gui
	self.Player = player or Players.LocalPlayer
	self.DamageFeedbackRemote = damageFeedbackRemote
	self.RunService = runService or RunService
	self.Started = false
	self.Humanoid = nil
	self.PreviousHealth = 0
	self.HasDamageEvent = false
	self.LastDamageAt = 0
	self.LastDamageAmount = 0
	self.LastDamageFraction = 0
	self.LastDamageHealthBefore = 0
	self.LastDamageHealthAfter = 0
	self.PeakFlashIntensity = 0
	self.EventSerial = 0
	self.DirectionSignalSerial = 0
	self.DirectionSignalAcceptedCount = 0
	self.DirectionSignalAppliedCount = 0
	self.DirectionSignalRejectedCount = 0
	self.DirectionSignalExpiredCount = 0
	self.DirectionEventSerial = 0
	self.DirectionSourcePosition = nil
	self.LastDirectionalSourceId = ""
	self.LastDirectionalAttackerUserId = 0
	self.LastDirectionalDamage = 0
	self.PendingDirectionSignal = nil
	self.Revision = 0
	self.BindToken = 0
	self.Connections = {}
	self.HumanoidConnections = {}
	self.TelemetryAccumulator = 0
	self.LastEdgeIntensities = { -1, -1, -1, -1 }
	self.LastContext = "UNBOUND"

	local layer = Instance.new("Frame")
	layer.Name = "InfantryDamageFeedback"
	layer.Size = UDim2.fromScale(1, 1)
	layer.Position = UDim2.fromScale(0, 0)
	layer.BackgroundTransparency = 1
	layer.BorderSizePixel = 0
	layer.Active = false
	layer.Visible = false
	layer.ZIndex = spec.LayerZIndex
	layer.Parent = gui
	self.Layer = layer

	local depth = spec.EdgeDepthScale
	self.Edges = {
		createEdge(
			layer,
			"TopEdge",
			UDim2.fromScale(1, depth),
			UDim2.fromScale(0, 0),
			Vector2.new(0, 0),
			90,
			spec
		),
		createEdge(
			layer,
			"BottomEdge",
			UDim2.fromScale(1, depth),
			UDim2.fromScale(0, 1),
			Vector2.new(0, 1),
			270,
			spec
		),
		createEdge(
			layer,
			"LeftEdge",
			UDim2.fromScale(depth, 1),
			UDim2.fromScale(0, 0),
			Vector2.new(0, 0),
			0,
			spec
		),
		createEdge(
			layer,
			"RightEdge",
			UDim2.fromScale(depth, 1),
			UDim2.fromScale(1, 0),
			Vector2.new(1, 0),
			180,
			spec
		),
	}

	local telemetry = Instance.new("Folder")
	telemetry.Name = "TriFrontInfantryDamageFeedback"
	telemetry:SetAttribute("Ready", false)
	telemetry:SetAttribute("SpecVersion", spec.Version)
	telemetry:SetAttribute("Mode", spec.Mode)
	telemetry:SetAttribute("DirectionReady", false)
	telemetry:SetAttribute("DirectionSignalVersion", spec.DirectionSignalVersion)
	telemetry:SetAttribute("DirectionSignalMode", spec.DirectionSignalMode)
	telemetry:SetAttribute("Bound", false)
	telemetry:SetAttribute("Active", false)
	telemetry:SetAttribute("Context", self.LastContext)
	telemetry:SetAttribute("EdgeFrameCount", #self.Edges)
	telemetry:SetAttribute("EventSerial", 0)
	telemetry:SetAttribute("LastDamageAmount", 0)
	telemetry:SetAttribute("LastDamageFraction", 0)
	telemetry:SetAttribute("PeakFlashIntensity", 0)
	telemetry:SetAttribute("DirectionSignalSerial", 0)
	telemetry:SetAttribute("DirectionSignalAcceptedCount", 0)
	telemetry:SetAttribute("DirectionSignalAppliedCount", 0)
	telemetry:SetAttribute("DirectionSignalRejectedCount", 0)
	telemetry:SetAttribute("DirectionSignalExpiredCount", 0)
	telemetry:SetAttribute("DirectionEventSerial", 0)
	telemetry:SetAttribute("DirectionActive", false)
	telemetry:SetAttribute("DirectionCode", "ALL")
	telemetry:SetAttribute("DominantEdge", "ALL")
	telemetry:SetAttribute("LastDirectionalSourceId", "")
	telemetry:SetAttribute("LastDirectionalAttackerUserId", 0)
	telemetry:SetAttribute("LastDirectionalDamage", 0)
	telemetry:SetAttribute("LastDirectionalSourcePosition", Vector3.zero)
	telemetry:SetAttribute("TopEdgeScale", 1)
	telemetry:SetAttribute("BottomEdgeScale", 1)
	telemetry:SetAttribute("LeftEdgeScale", 1)
	telemetry:SetAttribute("RightEdgeScale", 1)
	telemetry:SetAttribute("TopEdgeIntensity", 0)
	telemetry:SetAttribute("BottomEdgeIntensity", 0)
	telemetry:SetAttribute("LeftEdgeIntensity", 0)
	telemetry:SetAttribute("RightEdgeIntensity", 0)
	telemetry:SetAttribute("FlashIntensity", 0)
	telemetry:SetAttribute("LowHealthIntensity", 0)
	telemetry:SetAttribute("EdgeIntensity", 0)
	telemetry:SetAttribute("HealthRatio", 0)
	telemetry:SetAttribute("Downed", false)
	telemetry:SetAttribute("Dead", true)
	telemetry:SetAttribute("LayerVisible", false)
	telemetry:SetAttribute("Revision", 0)
	telemetry.Parent = gui
	self.Telemetry = telemetry

	return self
end

function InfantryDamageFeedbackController:_publish(visual, edges, direction, downed, dead)
	self.Telemetry:SetAttribute("Ready", self.Started)
	self.Telemetry:SetAttribute("SpecVersion", self.Spec.Version)
	self.Telemetry:SetAttribute("Mode", self.Spec.Mode)
	self.Telemetry:SetAttribute(
		"DirectionReady",
		self.Started
			and self.DamageFeedbackRemote ~= nil
			and self.DamageFeedbackRemote:IsA("RemoteEvent")
	)
	self.Telemetry:SetAttribute("DirectionSignalVersion", self.Spec.DirectionSignalVersion)
	self.Telemetry:SetAttribute("DirectionSignalMode", self.Spec.DirectionSignalMode)
	self.Telemetry:SetAttribute("Bound", self.Humanoid ~= nil)
	self.Telemetry:SetAttribute("Active", visual.Active)
	self.Telemetry:SetAttribute("Context", visual.Code)
	self.Telemetry:SetAttribute("EdgeFrameCount", #self.Edges)
	self.Telemetry:SetAttribute("EventSerial", self.EventSerial)
	self.Telemetry:SetAttribute("LastDamageAmount", self.LastDamageAmount)
	self.Telemetry:SetAttribute("LastDamageFraction", self.LastDamageFraction)
	self.Telemetry:SetAttribute("PeakFlashIntensity", self.PeakFlashIntensity)
	self.Telemetry:SetAttribute("DirectionSignalSerial", self.DirectionSignalSerial)
	self.Telemetry:SetAttribute(
		"DirectionSignalAcceptedCount",
		self.DirectionSignalAcceptedCount
	)
	self.Telemetry:SetAttribute(
		"DirectionSignalAppliedCount",
		self.DirectionSignalAppliedCount
	)
	self.Telemetry:SetAttribute(
		"DirectionSignalRejectedCount",
		self.DirectionSignalRejectedCount
	)
	self.Telemetry:SetAttribute(
		"DirectionSignalExpiredCount",
		self.DirectionSignalExpiredCount
	)
	self.Telemetry:SetAttribute("DirectionEventSerial", self.DirectionEventSerial)
	self.Telemetry:SetAttribute("DirectionActive", edges.Directional)
	self.Telemetry:SetAttribute("DirectionCode", edges.DirectionCode)
	self.Telemetry:SetAttribute("DominantEdge", edges.DominantEdge)
	self.Telemetry:SetAttribute("LastDirectionalSourceId", self.LastDirectionalSourceId)
	self.Telemetry:SetAttribute(
		"LastDirectionalAttackerUserId",
		self.LastDirectionalAttackerUserId
	)
	self.Telemetry:SetAttribute("LastDirectionalDamage", self.LastDirectionalDamage)
	self.Telemetry:SetAttribute(
		"LastDirectionalSourcePosition",
		self.DirectionSourcePosition or Vector3.zero
	)
	self.Telemetry:SetAttribute("TopEdgeScale", direction.TopScale)
	self.Telemetry:SetAttribute("BottomEdgeScale", direction.BottomScale)
	self.Telemetry:SetAttribute("LeftEdgeScale", direction.LeftScale)
	self.Telemetry:SetAttribute("RightEdgeScale", direction.RightScale)
	self.Telemetry:SetAttribute("TopEdgeIntensity", edges.TopIntensity)
	self.Telemetry:SetAttribute("BottomEdgeIntensity", edges.BottomIntensity)
	self.Telemetry:SetAttribute("LeftEdgeIntensity", edges.LeftIntensity)
	self.Telemetry:SetAttribute("RightEdgeIntensity", edges.RightIntensity)
	self.Telemetry:SetAttribute("FlashIntensity", visual.FlashIntensity)
	self.Telemetry:SetAttribute("LowHealthIntensity", visual.LowHealthIntensity)
	self.Telemetry:SetAttribute("EdgeIntensity", visual.EdgeIntensity)
	self.Telemetry:SetAttribute("HealthRatio", visual.HealthRatio)
	self.Telemetry:SetAttribute("Downed", downed)
	self.Telemetry:SetAttribute("Dead", dead)
	self.Telemetry:SetAttribute("LayerVisible", self.Layer.Visible)
	self.Telemetry:SetAttribute("Revision", self.Revision)
end

function InfantryDamageFeedbackController:_visual(now)
	local humanoid = self.Humanoid
	if not humanoid or not humanoid.Parent then
		return self.Spec.ResolveVisualState(0, 1, false, true, 0, 0, now), false, true
	end
	local downed = self.Player:GetAttribute("Downed") == true
	local dead = humanoid.Health <= 0
	local age = if self.HasDamageEvent
		then math.max(0, now - self.LastDamageAt)
		else self.Spec.FlashDurationSeconds + 1
	return self.Spec.ResolveVisualState(
		math.clamp(humanoid.Health, 0, math.max(1, humanoid.MaxHealth)),
		math.max(1, humanoid.MaxHealth),
		downed,
		dead,
		age,
		self.PeakFlashIntensity,
		now
	), downed, dead
end

function InfantryDamageFeedbackController:_signalMatches(
	signal,
	healthBefore,
	healthAfter,
	damage
)
	return close(signal.HealthBefore, healthBefore)
		and close(signal.HealthAfter, healthAfter)
		and close(signal.Damage, damage)
end

function InfantryDamageFeedbackController:_bindDirectionSignal(signal)
	self.DirectionEventSerial = self.EventSerial
	self.DirectionSourcePosition = signal.SourcePosition
	self.LastDirectionalSourceId = signal.SourceId
	self.LastDirectionalAttackerUserId = signal.AttackerUserId
	self.LastDirectionalDamage = signal.Damage
	self.PendingDirectionSignal = nil
	self.DirectionSignalAppliedCount += 1
	self.Revision += 1
end

function InfantryDamageFeedbackController:_tryMatchPendingDirection(now)
	local signal = self.PendingDirectionSignal
	if not signal then
		return false
	end
	if now - signal.ReceivedAt > self.Spec.DirectionSignalWindowSeconds then
		self.PendingDirectionSignal = nil
		self.DirectionSignalExpiredCount += 1
		self.Revision += 1
		return false
	end
	if self.HasDamageEvent
		and now - self.LastDamageAt <= self.Spec.DirectionSignalWindowSeconds
		and self:_signalMatches(
			signal,
			self.LastDamageHealthBefore,
			self.LastDamageHealthAfter,
			self.LastDamageAmount
		)
	then
		self:_bindDirectionSignal(signal)
		return true
	end
	return false
end

function InfantryDamageFeedbackController:_onDirectionSignal(payload)
	if not validDirectionSignal(
		self.Spec,
		self.Player,
		payload,
		self.DirectionSignalSerial
	) then
		self.DirectionSignalRejectedCount += 1
		self.Revision += 1
		self:_render(os.clock(), true)
		return
	end
	local now = os.clock()
	payload.ReceivedAt = now
	self.DirectionSignalSerial = payload.Serial
	self.DirectionSignalAcceptedCount += 1
	self.PendingDirectionSignal = payload
	self.Revision += 1
	self:_tryMatchPendingDirection(now)
	self:_render(now, true)
end

function InfantryDamageFeedbackController:_direction(now)
	if not self.HasDamageEvent
		or self.DirectionEventSerial ~= self.EventSerial
		or not self.DirectionSourcePosition
		or now - self.LastDamageAt >= self.Spec.FlashDurationSeconds
	then
		return uniformDirection(self.Spec)
	end
	local humanoid = self.Humanoid
	local character = humanoid and humanoid.Parent
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not root or not root:IsA("BasePart") or not camera then
		return uniformDirection(self.Spec)
	end
	local rootPosition = root.Position
	local sourcePosition = self.DirectionSourcePosition
	local look = camera.CFrame.LookVector
	local right = camera.CFrame.RightVector
	return self.Spec.ResolveDirection(
		rootPosition.X,
		rootPosition.Z,
		sourcePosition.X,
		sourcePosition.Z,
		look.X,
		look.Z,
		right.X,
		right.Z
	)
end

function InfantryDamageFeedbackController:_render(now, forcePublish)
	self:_tryMatchPendingDirection(now)
	local visual, downed, dead = self:_visual(now)
	local direction = self:_direction(now)
	local edges = self.Spec.ResolveEdgeState(visual, direction)
	local intensities = {
		edges.TopIntensity,
		edges.BottomIntensity,
		edges.LeftIntensity,
		edges.RightIntensity,
	}
	self.Layer.Visible = edges.Valid and edges.Active
	for index, edge in self.Edges do
		local intensity = if edges.Valid then intensities[index] else 0
		if forcePublish
			or math.abs(intensity - self.LastEdgeIntensities[index]) > 0.002
		then
			edge.BackgroundTransparency = 1 - math.clamp(intensity, 0, 1)
			self.LastEdgeIntensities[index] = intensity
		end
	end
	self.LastContext = if visual.Valid then visual.Code else "INVALID"
	if forcePublish or self.TelemetryAccumulator >= self.Spec.TelemetryIntervalSeconds then
		self.TelemetryAccumulator = 0
		self:_publish(visual, edges, direction, downed, dead)
	end
end

function InfantryDamageFeedbackController:_clearHumanoid()
	disconnectAll(self.HumanoidConnections)
	self.Humanoid = nil
	self.PreviousHealth = 0
	self.HasDamageEvent = false
	self.LastDamageAt = 0
	self.LastDamageAmount = 0
	self.LastDamageFraction = 0
	self.LastDamageHealthBefore = 0
	self.LastDamageHealthAfter = 0
	self.PeakFlashIntensity = 0
	self.DirectionEventSerial = 0
	self.DirectionSourcePosition = nil
	self.LastDirectionalSourceId = ""
	self.LastDirectionalAttackerUserId = 0
	self.LastDirectionalDamage = 0
	self.PendingDirectionSignal = nil
	self.Revision += 1
	self:_render(os.clock(), true)
end

function InfantryDamageFeedbackController:_bindHumanoid(humanoid)
	if self.Humanoid == humanoid then
		return
	end
	self:_clearHumanoid()
	self.Humanoid = humanoid
	self.PreviousHealth = humanoid.Health
	self.Revision += 1
	table.insert(self.HumanoidConnections, humanoid.HealthChanged:Connect(function(health)
		if self.Humanoid ~= humanoid then
			return
		end
		local healthBefore = self.PreviousHealth
		local event = self.Spec.ResolveDamageEvent(
			healthBefore,
			health,
			math.max(1, humanoid.MaxHealth)
		)
		self.PreviousHealth = health
		if event.Valid and event.Damaged then
			self.HasDamageEvent = true
			self.LastDamageAt = os.clock()
			self.LastDamageAmount = event.Damage
			self.LastDamageFraction = event.DamageFraction
			self.LastDamageHealthBefore = healthBefore
			self.LastDamageHealthAfter = health
			self.PeakFlashIntensity = event.FlashIntensity
			self.EventSerial += 1
			self.DirectionEventSerial = 0
			self.DirectionSourcePosition = nil
			self.LastDirectionalSourceId = ""
			self.LastDirectionalAttackerUserId = 0
			self.LastDirectionalDamage = 0
			self.Revision += 1
			self:_tryMatchPendingDirection(self.LastDamageAt)
		end
		self:_render(os.clock(), true)
	end))
	table.insert(self.HumanoidConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
		if self.Humanoid == humanoid then
			self.PreviousHealth = math.min(self.PreviousHealth, humanoid.MaxHealth)
			self.Revision += 1
			self:_render(os.clock(), true)
		end
	end))
	table.insert(self.HumanoidConnections, humanoid.Died:Connect(function()
		if self.Humanoid == humanoid then
			self.Revision += 1
			self:_render(os.clock(), true)
		end
	end))
	self:_render(os.clock(), true)
end

function InfantryDamageFeedbackController:_bindCharacter(character)
	self.BindToken += 1
	local token = self.BindToken
	task.defer(function()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
			or character:WaitForChild("Humanoid", 5)
		if self.Started
			and token == self.BindToken
			and self.Player.Character == character
			and humanoid
			and humanoid:IsA("Humanoid")
		then
			self:_bindHumanoid(humanoid)
		end
	end)
end

function InfantryDamageFeedbackController:Start()
	if self.Started then
		return
	end
	self.Started = true
	table.insert(self.Connections, self.Player.CharacterAdded:Connect(function(character)
		self:_bindCharacter(character)
	end))
	table.insert(self.Connections, self.Player.CharacterRemoving:Connect(function(character)
		if self.Humanoid and self.Humanoid:IsDescendantOf(character) then
			self.BindToken += 1
			self:_clearHumanoid()
		end
	end))
	table.insert(self.Connections, self.Player:GetAttributeChangedSignal("Downed"):Connect(function()
		self.Revision += 1
		self:_render(os.clock(), true)
	end))
	if self.DamageFeedbackRemote and self.DamageFeedbackRemote:IsA("RemoteEvent") then
		table.insert(self.Connections, self.DamageFeedbackRemote.OnClientEvent:Connect(function(payload)
			self:_onDirectionSignal(payload)
		end))
	end
	table.insert(self.Connections, self.RunService.RenderStepped:Connect(function(deltaTime)
		self.TelemetryAccumulator += math.max(0, deltaTime)
		self:_render(os.clock(), false)
	end))
	if self.Player.Character then
		self:_bindCharacter(self.Player.Character)
	end
	self.Revision += 1
	self:_render(os.clock(), true)
end

function InfantryDamageFeedbackController:Destroy()
	self.BindToken += 1
	disconnectAll(self.Connections)
	self:_clearHumanoid()
	self.Started = false
	self.Layer.Visible = false
	self.Revision += 1
	self:_render(os.clock(), true)
end

return InfantryDamageFeedbackController
