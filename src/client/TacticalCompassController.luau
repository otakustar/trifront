--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TacticalCompassController = {}
TacticalCompassController.__index = TacticalCompassController

local BACKGROUND = Color3.fromRGB(8, 12, 19)
local BORDER = Color3.fromRGB(121, 134, 153)
local TEXT = Color3.fromRGB(232, 238, 246)
local MUTED = Color3.fromRGB(141, 153, 171)
local GOLD = Color3.fromRGB(232, 194, 81)
local NEUTRAL = Color3.fromRGB(115, 124, 138)

local function addCorner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
	return corner
end

local function addStroke(instance, color, thickness, transparency)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.Parent = instance
	return stroke
end

local function makeLabel(parent, name, size, position, text, textSize)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = TEXT
	label.TextSize = textSize
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Parent = parent
	return label
end

function TacticalCompassController.new(spec, config, gameState, localPlayer, hud)
	local self = setmetatable({}, TacticalCompassController)
	self.Spec = spec
	self.Config = config
	self.GameState = gameState
	self.LocalPlayer = localPlayer
	self.Hud = hud
	self.NextUpdateAt = 0
	self.Started = false
	self.MarkerPadding = spec.MarkerEdgePadding

	local frame = Instance.new("Frame")
	frame.Name = "TacticalCompass"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 104)
	frame.Size = UDim2.fromOffset(spec.MaxWidth, spec.Height)
	frame.BackgroundColor3 = BACKGROUND
	frame.BackgroundTransparency = 0.16
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = false
	frame.Visible = false
	frame.ZIndex = 7
	frame:SetAttribute("Version", spec.Version)
	frame:SetAttribute("MarkerCount", #config.Bases)
	frame:SetAttribute("TickStepDegrees", spec.TickStepDegrees)
	frame:SetAttribute("FieldOfViewDegrees", spec.FieldOfViewDegrees)
	frame:SetAttribute("UpdateIntervalSeconds", spec.UpdateIntervalSeconds)
	frame:SetAttribute("Ready", false)
	frame:SetAttribute("Visible", false)
	frame:SetAttribute("HeadingDegrees", 0)
	frame:SetAttribute("ActiveTickCount", 0)
	frame.Parent = hud
	addCorner(frame, 8)
	addStroke(frame, BORDER, 1, 0.62)
	self.Frame = frame

	local heading = makeLabel(frame, "Heading", UDim2.fromOffset(118, 14), UDim2.new(0.5, -59, 0, 0), "N  000°", 11)
	heading.TextColor3 = GOLD
	heading.ZIndex = 10
	self.Heading = heading

	local tickStrip = Instance.new("Frame")
	tickStrip.Name = "TickStrip"
	tickStrip.Position = UDim2.fromOffset(0, 13)
	tickStrip.Size = UDim2.new(1, 0, 0, 15)
	tickStrip.BackgroundTransparency = 1
	tickStrip.BorderSizePixel = 0
	tickStrip.ZIndex = 8
	tickStrip.Parent = frame
	self.TickStrip = tickStrip

	local tickCapacity = math.ceil(spec.FieldOfViewDegrees / spec.TickStepDegrees) + 2
	self.Ticks = {}
	for index = 1, tickCapacity do
		local tickRoot = Instance.new("Frame")
		tickRoot.Name = "Tick" .. tostring(index)
		tickRoot.AnchorPoint = Vector2.new(0.5, 0)
		tickRoot.Size = UDim2.fromOffset(1, 15)
		tickRoot.BackgroundTransparency = 1
		tickRoot.BorderSizePixel = 0
		tickRoot.Visible = false
		tickRoot.ZIndex = 8
		tickRoot.Parent = tickStrip
		local label = makeLabel(tickRoot, "Label", UDim2.fromOffset(34, 10), UDim2.fromOffset(-17, 0), "", 8)
		label.TextColor3 = MUTED
		label.ZIndex = 9
		local line = Instance.new("Frame")
		line.Name = "Line"
		line.AnchorPoint = Vector2.new(0.5, 1)
		line.Position = UDim2.new(0.5, 0, 1, 0)
		line.Size = UDim2.fromOffset(1, 3)
		line.BackgroundColor3 = MUTED
		line.BackgroundTransparency = 0.15
		line.BorderSizePixel = 0
		line.ZIndex = 8
		line.Parent = tickRoot
		table.insert(self.Ticks, { Root = tickRoot, Label = label, Line = line })
	end

	local centerNotch = Instance.new("Frame")
	centerNotch.Name = "CenterNotch"
	centerNotch.AnchorPoint = Vector2.new(0.5, 0)
	centerNotch.Position = UDim2.new(0.5, 0, 0, 13)
	centerNotch.Size = UDim2.fromOffset(2, 15)
	centerNotch.BackgroundColor3 = GOLD
	centerNotch.BackgroundTransparency = 0.08
	centerNotch.BorderSizePixel = 0
	centerNotch.ZIndex = 9
	centerNotch.Parent = frame

	local markerStrip = Instance.new("Frame")
	markerStrip.Name = "MarkerStrip"
	markerStrip.Position = UDim2.fromOffset(0, 22)
	markerStrip.Size = UDim2.new(1, 0, 0, 18)
	markerStrip.BackgroundTransparency = 1
	markerStrip.BorderSizePixel = 0
	markerStrip.ZIndex = 11
	markerStrip.Parent = frame
	self.MarkerStrip = markerStrip

	local basesState = gameState:WaitForChild("Bases")
	self.Markers = {}
	for _, baseData in config.Bases do
		local marker = makeLabel(markerStrip, baseData.Id, UDim2.fromOffset(70, 17), UDim2.new(0.5, 0, 0, 0), baseData.Id:sub(1, 1), 10)
		marker.AnchorPoint = Vector2.new(0.5, 0)
		marker.BackgroundColor3 = NEUTRAL
		marker.BackgroundTransparency = 0.14
		marker.TextStrokeColor3 = BACKGROUND
		marker.TextStrokeTransparency = 0.5
		marker.ZIndex = 12
		marker:SetAttribute("BaseId", baseData.Id)
		marker:SetAttribute("OwnerTeamId", 0)
		marker:SetAttribute("BearingDegrees", 0)
		marker:SetAttribute("DistanceStuds", 0)
		marker:SetAttribute("OffscreenSide", 0)
		addCorner(marker, 5)
		local stroke = addStroke(marker, NEUTRAL, 1, 0.2)
		table.insert(self.Markers, {
			Base = baseData,
			State = basesState:WaitForChild(baseData.Id),
			Label = marker,
			Stroke = stroke,
		})
	end

	return self
end

function TacticalCompassController:ApplyLayout(layout)
	local available = layout.TopBarWidth - (if layout.VeryCompact then 16 else 40)
	local width = math.clamp(available, self.Spec.MinWidth, self.Spec.MaxWidth)
	self.Frame.Position = UDim2.new(0.5, 0, 0, layout.TopMargin + 92)
	self.Frame.Size = UDim2.fromOffset(width, self.Spec.Height)
	self.MarkerPadding = math.max(self.Spec.MarkerEdgePadding, 36 / width)
	for _, entry in self.Markers do
		entry.Label.Size = UDim2.fromOffset(if layout.VeryCompact then 60 else 70, 17)
		entry.Label.TextSize = if layout.VeryCompact then 9 else 10
	end
	self.Frame:SetAttribute("Width", width)
	self.Frame:SetAttribute("Top", layout.TopMargin + 92)
	self.Frame:SetAttribute("Compact", layout.Compact)
end

function TacticalCompassController:_setVisible(visible)
	self.Frame.Visible = visible
	self.Frame:SetAttribute("Visible", visible)
end

function TacticalCompassController:_updateTicks(facingDegrees)
	local ticks = self.Spec.BuildTicks(facingDegrees)
	for index, widget in self.Ticks do
		local tick = ticks[index]
		widget.Root.Visible = tick ~= nil
		if tick then
			widget.Root.Position = UDim2.new(tick.XScale, 0, 0, 0)
			widget.Label.Text = tick.Label
			widget.Label.TextColor3 = if tick.Major then TEXT else MUTED
			widget.Line.Size = UDim2.fromOffset(if tick.Major then 2 else 1, if tick.Major then 6 else 3)
			widget.Line.BackgroundColor3 = if tick.Major then TEXT else MUTED
		end
	end
	self.Frame:SetAttribute("ActiveTickCount", #ticks)
end

function TacticalCompassController:_updateMarker(entry, origin, facingDegrees)
	local basePosition = entry.Base.Position
	local bearing = self.Spec.BearingDegrees(origin.X, origin.Z, basePosition.X, basePosition.Z)
	if bearing == nil then
		bearing = facingDegrees
	end
	local projection = self.Spec.ProjectBearing(bearing, facingDegrees)
	local paddedX = self.MarkerPadding + projection.XScale * (1 - self.MarkerPadding * 2)
	local deltaX = basePosition.X - origin.X
	local deltaZ = basePosition.Z - origin.Z
	local distance = math.floor(math.sqrt(deltaX * deltaX + deltaZ * deltaZ) + 0.5)
	local ownerTeamId = entry.State:GetAttribute("OwnerTeamId")
	if typeof(ownerTeamId) ~= "number" then
		ownerTeamId = 0
	end
	local teamData = self.Config.TeamById[ownerTeamId]
	local ownerColor = if teamData then teamData.Color else NEUTRAL
	local background = ownerColor:Lerp(BACKGROUND, 0.38)
	local shortId = entry.Base.Id:sub(1, 1)
	local boundedDistance = math.min(distance, 9999)
	local markerText = string.format("%s %d", shortId, boundedDistance)
	if projection.OffscreenSide < 0 then
		markerText = "◀ " .. markerText
	elseif projection.OffscreenSide > 0 then
		markerText ..= " ▶"
	end
	entry.Label.Position = UDim2.new(paddedX, 0, 0, 0)
	entry.Label.Text = markerText
	entry.Label.BackgroundColor3 = background
	entry.Stroke.Color = ownerColor
	entry.Label:SetAttribute("OwnerTeamId", ownerTeamId)
	entry.Label:SetAttribute("BearingDegrees", bearing)
	entry.Label:SetAttribute("DistanceStuds", distance)
	entry.Label:SetAttribute("OffscreenSide", projection.OffscreenSide)
end

function TacticalCompassController:_update()
	local camera = Workspace.CurrentCamera
	local character = self.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hasPose = camera ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and root ~= nil
		and root:IsA("BasePart")
	local visible = self.GameState:GetAttribute("RoundPhase") == "Active" and hasPose
	self:_setVisible(visible)
	if not hasPose or not camera or not root or not root:IsA("BasePart") then
		return
	end

	local look = camera.CFrame.LookVector
	local facing = self.Spec.BearingDegrees(0, 0, look.X, look.Z)
	if facing == nil then
		local rootLook = root.CFrame.LookVector
		facing = self.Spec.BearingDegrees(0, 0, rootLook.X, rootLook.Z) or 0
	end
	self.Heading.Text = self.Spec.FormatHeading(facing)
	self.Frame:SetAttribute("HeadingDegrees", facing)
	self:_updateTicks(facing)
	for _, entry in self.Markers do
		self:_updateMarker(entry, root.Position, facing)
	end
end

function TacticalCompassController:Start()
	if self.Started then
		return
	end
	self.Started = true
	self.Frame:SetAttribute("Ready", true)
	self:_update()
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now >= self.NextUpdateAt then
			self.NextUpdateAt = now + self.Spec.UpdateIntervalSeconds
			self:_update()
		end
	end)
end

return TacticalCompassController
