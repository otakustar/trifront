--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JetVisualSpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JetVisualSpec"))

local JetCockpitController = {}
JetCockpitController.__index = JetCockpitController

local HUD_COLOR = Color3.fromRGB(96, 255, 205)

local function makeLabel(parent: Instance, name: string, size: UDim2, position: UDim2, text: string, textSize: number, alignment)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = HUD_COLOR
	label.TextSize = textSize
	label.TextXAlignment = alignment or Enum.TextXAlignment.Center
	label.ZIndex = 7
	label.Parent = parent
	return label
end

function JetCockpitController.new(gui, player)
	local self = setmetatable({}, JetCockpitController)
	self.Player = player
	self.Spec = JetVisualSpec
	self.Mode = JetVisualSpec.DefaultCameraMode

	local root = Instance.new("Frame")
	root.Name = "JetFlightHUD"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 6
	root:SetAttribute("CockpitPresentationVersion", JetVisualSpec.CockpitPresentationVersion)
	root:SetAttribute("CameraMode", self.Mode)
	root:SetAttribute("CockpitActive", false)
	root.Parent = gui
	self.Root = root

	self.ModeLabel = makeLabel(
		root,
		"CameraMode",
		UDim2.fromOffset(210, 24),
		UDim2.new(0.5, -105, 0.19, 0),
		"CHASE  |  V / R3 COCKPIT",
		12,
		nil
	)
	self.ModeLabel.TextTransparency = 0.08
	self.SpeedTape = makeLabel(
		root,
		"SpeedTape",
		UDim2.fromOffset(88, 56),
		UDim2.new(0.5, -205, 0.5, -28),
		"SPD\n000",
		18,
		Enum.TextXAlignment.Right
	)
	self.AltitudeTape = makeLabel(
		root,
		"AltitudeTape",
		UDim2.fromOffset(88, 56),
		UDim2.new(0.5, 117, 0.5, -28),
		"ALT\n000",
		18,
		Enum.TextXAlignment.Left
	)
	self.StateLabel = makeLabel(
		root,
		"FlightState",
		UDim2.fromOffset(240, 22),
		UDim2.new(0.5, -120, 0.67, 0),
		"GROUNDED  |  THR 000%",
		12,
		nil
	)

	local horizon = Instance.new("Frame")
	horizon.Name = "ArtificialHorizon"
	horizon.AnchorPoint = Vector2.new(0.5, 0.5)
	horizon.Position = UDim2.fromScale(0.5, 0.5)
	horizon.Size = UDim2.fromOffset(230, 2)
	horizon.BackgroundColor3 = HUD_COLOR
	horizon.BackgroundTransparency = 0.18
	horizon.BorderSizePixel = 0
	horizon.ZIndex = 7
	horizon.Parent = root
	self.Horizon = horizon

	local leftWing = Instance.new("Frame")
	leftWing.Name = "LeftWing"
	leftWing.AnchorPoint = Vector2.new(1, 0.5)
	leftWing.Position = UDim2.fromOffset(91, 1)
	leftWing.Size = UDim2.fromOffset(26, 7)
	leftWing.BackgroundColor3 = HUD_COLOR
	leftWing.BorderSizePixel = 0
	leftWing.ZIndex = 7
	leftWing.Parent = horizon

	local rightWing = leftWing:Clone()
	rightWing.Name = "RightWing"
	rightWing.AnchorPoint = Vector2.new(0, 0.5)
	rightWing.Position = UDim2.fromOffset(139, 1)
	rightWing.Parent = horizon

	local pitchMarker = Instance.new("Frame")
	pitchMarker.Name = "PitchMarker"
	pitchMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	pitchMarker.Position = UDim2.fromScale(0.5, 0.5)
	pitchMarker.Size = UDim2.fromOffset(6, 6)
	pitchMarker.BackgroundColor3 = HUD_COLOR
	pitchMarker.BorderSizePixel = 0
	pitchMarker.Rotation = 45
	pitchMarker.ZIndex = 8
	pitchMarker.Parent = root

	return self
end

function JetCockpitController:_setCharacterHidden(hidden: boolean)
	local character = self.Player.Character
	if not character then return end
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

function JetCockpitController:_applyMode(mode: string)
	self.Mode = if mode == "COCKPIT" then "COCKPIT" else "CHASE"
	local cockpit = self.Root.Visible and self.Mode == "COCKPIT"
	self:_setCharacterHidden(cockpit)
	self.Root:SetAttribute("CameraMode", self.Mode)
	self.Root:SetAttribute("CockpitActive", cockpit)
	self.ModeLabel.Text = if cockpit then "COCKPIT  |  V / R3 CHASE" else "CHASE  |  V / R3 COCKPIT"
end

function JetCockpitController:Enter()
	self.Root.Visible = true
	self:_applyMode(self.Spec.DefaultCameraMode)
end

function JetCockpitController:Exit()
	self:_setCharacterHidden(false)
	self.Root.Visible = false
	self:_applyMode(self.Spec.DefaultCameraMode)
end

function JetCockpitController:Toggle()
	if not self.Root.Visible then return false end
	self:_applyMode(self.Spec.NextCameraMode(self.Mode))
	return true
end

function JetCockpitController:IsCockpit(): boolean
	return self.Mode == "COCKPIT"
end

function JetCockpitController:GetCockpitCameraPosition(pivot: CFrame): Vector3
	local offset = self.Spec.CockpitCameraOffset
	return pivot:PointToWorldSpace(Vector3.new(offset[1], offset[2], offset[3]))
end

function JetCockpitController:ResolveTargetFieldOfView(speed: number, boost: boolean, speedCap: number): number
	local speedRatio = math.clamp(speed / math.max(1, speedCap), 0, 1)
	return if self:IsCockpit()
		then self.Spec.CockpitFieldOfView
			+ speedRatio * self.Spec.CockpitSpeedFieldOfViewBonus
			+ (if boost then self.Spec.CockpitBoostFieldOfViewBonus else 0)
		else self.Spec.ChaseFieldOfView
			+ speedRatio * self.Spec.ChaseSpeedFieldOfViewBonus
			+ (if boost then self.Spec.ChaseBoostFieldOfViewBonus else 0)
end

function JetCockpitController:Update(vehicle, pivot: CFrame, targetFieldOfView: number)
	local speed = tonumber(vehicle:GetAttribute("Speed")) or 0
	local altitude = tonumber(vehicle:GetAttribute("Altitude")) or 0
	local flightState = tostring(vehicle:GetAttribute("FlightState") or "Grounded")
	local speedCap = math.max(1, tonumber(vehicle:GetAttribute("AbilitySpeedCap")) or 1)
	local throttle = math.clamp(speed / speedCap, 0, 1)
	local boost = vehicle:GetAttribute("AbilityActive") == true
	local horizonRoll = math.deg(math.atan2(pivot.RightVector.Y, pivot.UpVector.Y))

	self.SpeedTape.Text = string.format("SPD\n%03d", math.floor(speed + 0.5))
	self.AltitudeTape.Text = string.format("ALT\n%03d", math.floor(altitude + 0.5))
	self.StateLabel.Text = string.format(
		"%s  |  THR %03d%%%s",
		string.upper(flightState),
		math.floor(throttle * 100 + 0.5),
		if boost then "  |  A/B" else ""
	)
	self.Horizon.Rotation = math.clamp(-horizonRoll, -75, 75)
	self.Root:SetAttribute("Speed", speed)
	self.Root:SetAttribute("Altitude", altitude)
	self.Root:SetAttribute("FlightState", flightState)
	self.Root:SetAttribute("ThrottleRatio", throttle)
	self.Root:SetAttribute("Afterburner", boost)
	self.Root:SetAttribute("HorizonRoll", horizonRoll)
	self.Root:SetAttribute("TargetFieldOfView", targetFieldOfView)
	self.Root:SetAttribute(
		"TextFits",
		self.ModeLabel.TextFits and self.SpeedTape.TextFits and self.AltitudeTape.TextFits and self.StateLabel.TextFits
	)
end

return JetCockpitController
