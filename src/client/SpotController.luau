--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SpotController = {}
SpotController.__index = SpotController

local FEEDBACK = {
	SPOTTED = { Text = "目标已标记", Color = Color3.fromRGB(255, 190, 70) },
	COOLDOWN = { Text = "标记冷却中", Color = Color3.fromRGB(180, 188, 201) },
	ROUND_INACTIVE = { Text = "当前无法标记", Color = Color3.fromRGB(180, 188, 201) },
	NOT_ALIVE = { Text = "当前无法标记", Color = Color3.fromRGB(180, 188, 201) },
}

function SpotController.new(config, remotes, player, hud)
	local self = setmetatable({}, SpotController)
	self.Config = config
	self.Remotes = remotes
	self.Player = player
	self.Hud = hud
	self.Active = {}
	self.Started = false
	self.StatusToken = 0
	self.Layer = nil
	self.PlayerGui = nil
	self.StatusLabel = nil
	return self
end

function SpotController:_setLayerState(action, targetKey)
	local count = 0
	for _ in self.Active do
		count += 1
	end
	self.Layer:SetAttribute("ActiveCount", count)
	self.Layer:SetAttribute("LastAction", action)
	self.Layer:SetAttribute("LastTargetKey", targetKey or "")
	self.Layer:SetAttribute("Revision", (self.Layer:GetAttribute("Revision") or 0) + 1)
end

function SpotController:_remove(targetKey, expectedSerial)
	local record = self.Active[targetKey]
	if not record or (expectedSerial and record.Serial ~= expectedSerial) then
		return
	end
	self.Active[targetKey] = nil
	if record.Gui then
		record.Gui:Destroy()
	end
	self:_setLayerState("REMOVE", targetKey)
end

function SpotController:_clear()
	for _, record in self.Active do
		if record.Gui then
			record.Gui:Destroy()
		end
	end
	self.Active = {}
	self:_setLayerState("CLEAR", "")
end

function SpotController:_createMarker(payload)
	local rejectCode = nil
	if typeof(payload.TargetKey) ~= "string" or payload.TargetKey == "" then
		rejectCode = "TARGET_KEY"
	elseif payload.TargetType ~= self.Config.TargetTypes.PLAYER and payload.TargetType ~= self.Config.TargetTypes.VEHICLE then
		rejectCode = "TARGET_TYPE"
	elseif typeof(payload.SpotSerial) ~= "number" then
		rejectCode = "SPOT_SERIAL"
	elseif not payload.Target or not payload.Target:IsA("BasePart") then
		rejectCode = "TARGET_INSTANCE"
	elseif not payload.Target.Parent then
		rejectCode = "TARGET_PARENT"
	end
	if rejectCode then
		self.Layer:SetAttribute("LastMarkerReject", rejectCode)
		return
	end
	self.Layer:SetAttribute("LastMarkerReject", "")
	local duration = math.clamp(tonumber(payload.DurationSeconds) or self.Config.DurationSeconds, 0.1, self.Config.DurationSeconds)
	self:_remove(payload.TargetKey)

	local marker = Instance.new("BillboardGui")
	marker.Name = "Spot_" .. tostring(payload.SpotSerial)
	marker.Adornee = payload.Target
	marker.Size = UDim2.fromOffset(72, 62)
	marker.StudsOffsetWorldSpace = Vector3.new(0, if payload.TargetType == self.Config.TargetTypes.VEHICLE then 7 else 3.6, 0)
	marker.AlwaysOnTop = true
	marker.LightInfluence = 0
	marker.MaxDistance = self.Config.MarkerMaxDistance
	marker:SetAttribute("TargetKey", payload.TargetKey)
	marker:SetAttribute("TargetType", payload.TargetType)
	marker:SetAttribute("SpotSerial", payload.SpotSerial)
	marker:SetAttribute("TriFrontSpotMarker", true)
	marker.Parent = self.PlayerGui

	local diamond = Instance.new("Frame")
	diamond.Name = "Diamond"
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.34)
	diamond.Size = UDim2.fromOffset(18, 18)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = Color3.fromRGB(255, 78, 67)
	diamond.BackgroundTransparency = 0.22
	diamond.BorderSizePixel = 0
	diamond.Parent = marker
	local diamondStroke = Instance.new("UIStroke")
	diamondStroke.Color = Color3.fromRGB(255, 226, 205)
	diamondStroke.Thickness = 1.5
	diamondStroke.Transparency = 0.05
	diamondStroke.Parent = diamond

	local center = Instance.new("Frame")
	center.Name = "Center"
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.34)
	center.Size = UDim2.fromOffset(5, 5)
	center.BackgroundColor3 = Color3.fromRGB(255, 244, 229)
	center.BorderSizePixel = 0
	center.Parent = marker
	local centerCorner = Instance.new("UICorner")
	centerCorner.CornerRadius = UDim.new(1, 0)
	centerCorner.Parent = center

	local label = Instance.new("TextLabel")
	label.Name = "Distance"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.55)
	label.Size = UDim2.fromOffset(72, 20)
	label.BackgroundColor3 = Color3.fromRGB(8, 11, 17)
	label.BackgroundTransparency = 0.28
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = if payload.TargetType == self.Config.TargetTypes.VEHICLE then "载具" else "敌军"
	label.TextColor3 = Color3.fromRGB(255, 226, 205)
	label.TextSize = 11
	label.TextStrokeTransparency = 0.65
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = marker
	local labelCorner = Instance.new("UICorner")
	labelCorner.CornerRadius = UDim.new(0, 5)
	labelCorner.Parent = label

	self.Active[payload.TargetKey] = {
		Serial = payload.SpotSerial,
		Target = payload.Target,
		TargetType = payload.TargetType,
		ExpiresAt = os.clock() + duration,
		Gui = marker,
		DistanceLabel = label,
	}
	self:_setLayerState("UPSERT", payload.TargetKey)
end

function SpotController:_onUpdate(payload)
	if typeof(payload) ~= "table" or typeof(payload.Action) ~= "string" then
		return
	end
	self.Layer:SetAttribute("LastRemoteAction", payload.Action)
	self.Layer:SetAttribute("LastRemoteTargetKey", if typeof(payload.TargetKey) == "string" then payload.TargetKey else "")
	self.Layer:SetAttribute("LastRemoteTargetType", if typeof(payload.TargetType) == "string" then payload.TargetType else "")
	self.Layer:SetAttribute("LastRemoteTargetAvailable", payload.Target ~= nil)
	self.Layer:SetAttribute("RemoteRevision", (self.Layer:GetAttribute("RemoteRevision") or 0) + 1)
	if payload.Action == "RESULT" then
		self.Layer:SetAttribute("RequestSerial", payload.RequestSerial or 0)
		self.Layer:SetAttribute("LastResultCode", payload.Code or "")
		self.Layer:SetAttribute("LastResultTargetKey", payload.TargetKey or "")
		self.Layer:SetAttribute("LastResultTargetType", payload.TargetType or "")
		self.Layer:SetAttribute("CooldownRemaining", payload.CooldownRemaining or 0)
		self:_showFeedback(payload.Code)
	elseif payload.Action == "CLEAR" then
		self:_clear()
	elseif payload.Action == "REMOVE" and typeof(payload.TargetKey) == "string" then
		self:_remove(payload.TargetKey, payload.SpotSerial)
	elseif payload.Action == "UPSERT" then
		self:_createMarker(payload)
	end
end

function SpotController:_showFeedback(code)
	local feedback = FEEDBACK[code]
	if not feedback then
		return
	end
	self.StatusToken += 1
	local token = self.StatusToken
	self.StatusLabel.Text = feedback.Text
	self.StatusLabel.TextColor3 = feedback.Color
	self.StatusLabel.TextTransparency = 0
	self.StatusLabel.BackgroundTransparency = 0.35
	task.delay(0.9, function()
		if token == self.StatusToken and self.StatusLabel.Parent then
			self.StatusLabel.TextTransparency = 1
			self.StatusLabel.BackgroundTransparency = 1
		end
	end)
end

function SpotController:_updateMarkers()
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	local removals = {}
	for targetKey, record in self.Active do
		if now >= record.ExpiresAt or not record.Target or not record.Target.Parent then
			table.insert(removals, targetKey)
		elseif camera then
			local distance = math.floor((camera.CFrame.Position - record.Target.Position).Magnitude + 0.5)
			local prefix = if record.TargetType == self.Config.TargetTypes.VEHICLE then "载具" else "敌军"
			record.DistanceLabel.Text = string.format("%s  %dm", prefix, distance)
		end
	end
	for _, targetKey in removals do
		self:_remove(targetKey)
	end
end

function SpotController:Start()
	if self.Started then
		return
	end
	self.Started = true
	local playerGui = self.Player:WaitForChild("PlayerGui")
	self.PlayerGui = playerGui
	for _, child in playerGui:GetChildren() do
		if child:IsA("BillboardGui") and child:GetAttribute("TriFrontSpotMarker") == true then
			child:Destroy()
		end
	end
	local oldLayer = self.Hud:FindFirstChild("TriFrontSpotMarkers")
	if oldLayer then
		oldLayer:Destroy()
	end
	local layer = Instance.new("Folder")
	layer.Name = "TriFrontSpotMarkers"
	layer:SetAttribute("ActiveCount", 0)
	layer:SetAttribute("LastAction", "READY")
	layer:SetAttribute("LastTargetKey", "")
	layer:SetAttribute("Revision", 0)
	layer:SetAttribute("RequestSerial", 0)
	layer:SetAttribute("LastResultCode", "READY")
	layer:SetAttribute("LastResultTargetKey", "")
	layer:SetAttribute("LastResultTargetType", "")
	layer:SetAttribute("CooldownRemaining", 0)
	layer:SetAttribute("LastRemoteAction", "READY")
	layer:SetAttribute("LastRemoteTargetKey", "")
	layer:SetAttribute("LastRemoteTargetType", "")
	layer:SetAttribute("LastRemoteTargetAvailable", false)
	layer:SetAttribute("LastMarkerReject", "")
	layer:SetAttribute("RemoteRevision", 0)
	layer.Parent = self.Hud
	self.Layer = layer

	local status = Instance.new("TextLabel")
	status.Name = "SpotStatus"
	status.AnchorPoint = Vector2.new(0.5, 0.5)
	status.Position = UDim2.fromScale(0.5, 0.58)
	status.Size = UDim2.fromOffset(210, 28)
	status.BackgroundColor3 = Color3.fromRGB(8, 11, 17)
	status.BackgroundTransparency = 1
	status.BorderSizePixel = 0
	status.Font = Enum.Font.GothamBold
	status.Text = ""
	status.TextColor3 = Color3.fromRGB(255, 190, 70)
	status.TextSize = 14
	status.TextTransparency = 1
	status.ZIndex = 9
	status.Parent = self.Hud
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = status
	self.StatusLabel = status

	self.Remotes.SpotUpdate.OnClientEvent:Connect(function(payload)
		self:_onUpdate(payload)
	end)
	RunService.RenderStepped:Connect(function()
		self:_updateMarkers()
	end)
	self.Player.CharacterAdded:Connect(function()
		task.defer(function()
			if self.Layer and self.Layer.Parent then
				self:_clear()
				self.Remotes.SpotRequest:FireServer({ Action = "SYNC" })
			end
		end)
	end)
	self.Remotes.SpotRequest:FireServer({ Action = "SYNC" })
	self.Hud:SetAttribute("SpotHudReady", true)
end

return SpotController
