--!strict

local Players = game:GetService("Players")

local SupporterBadgeController = {}
SupporterBadgeController.__index = SupporterBadgeController

local BADGE_STYLES = {
	GOLD = {
		Background = Color3.fromRGB(62, 43, 15),
		Text = Color3.fromRGB(255, 216, 112),
		Stroke = Color3.fromRGB(237, 177, 63),
	},
	STEEL = {
		Background = Color3.fromRGB(24, 47, 66),
		Text = Color3.fromRGB(159, 224, 255),
		Stroke = Color3.fromRGB(86, 185, 232),
	},
}

function SupporterBadgeController.new(spec, gui)
	local self = setmetatable({}, SupporterBadgeController)
	self.Spec = spec
	self.Gui = gui
	self.Connections = {}
	self.Revision = 0
	local telemetry = Instance.new("Folder")
	telemetry.Name = "TriFrontSupporterBadges"
	telemetry:SetAttribute("Ready", false)
	telemetry:SetAttribute("ActiveCount", 0)
	telemetry:SetAttribute("Revision", 0)
	telemetry.Parent = gui
	self.Telemetry = telemetry
	return self
end

function SupporterBadgeController:_displayPass(target)
	local ownedByKey = {}
	for _, passKey in self.Spec.PassOrder do
		ownedByKey[passKey] = target:GetAttribute("OwnsPass_" .. passKey) == true
	end
	return self.Spec.ResolveDisplayPass(ownedByKey)
end

function SupporterBadgeController:_recount()
	local count = 0
	for _, target in Players:GetPlayers() do
		local character = target.Character
		local head = character and character:FindFirstChild("Head")
		if head and head:FindFirstChild("TriFrontSupporterBadge") then
			count += 1
		end
	end
	self.Revision += 1
	self.Telemetry:SetAttribute("ActiveCount", count)
	self.Telemetry:SetAttribute("Revision", self.Revision)
end

function SupporterBadgeController:_refresh(target)
	local character = target.Character
	local head = character and character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local existing = head:FindFirstChild("TriFrontSupporterBadge")
	local displayPass = self:_displayPass(target)
	if not displayPass then
		if existing then
			existing:Destroy()
			self:_recount()
		end
		return
	end
	local billboard
	if existing and existing:IsA("BillboardGui") then
		billboard = existing
	elseif existing then
		existing:Destroy()
	end
	if not billboard then
		billboard = Instance.new("BillboardGui")
		billboard.Name = "TriFrontSupporterBadge"
		billboard.Size = UDim2.fromOffset(104, 22)
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.65, 0)
		billboard.AlwaysOnTop = true
		billboard.LightInfluence = 0
		billboard.MaxDistance = 130
		billboard.Parent = head
	end
	billboard:SetAttribute("OwnerUserId", target.UserId)
	billboard:SetAttribute("PassKey", displayPass.Key)
	billboard:SetAttribute("ThemeKey", displayPass.ThemeKey)
	local label = billboard:FindFirstChild("Label")
	if not label or not label:IsA("TextLabel") then
		if label then
			label:Destroy()
		end
		label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BorderSizePixel = 0
		label.Font = Enum.Font.GothamBold
		label.TextSize = 11
		label.Parent = billboard
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = label
		local stroke = Instance.new("UIStroke")
		stroke.Name = "BadgeStroke"
		stroke.Thickness = 1
		stroke.Transparency = 0.15
		stroke.Parent = label
	end
	local style = BADGE_STYLES[displayPass.ThemeKey] or BADGE_STYLES.GOLD
	label.BackgroundColor3 = style.Background
	label.BackgroundTransparency = 0.08
	label.Text = displayPass.BadgeText
	label.TextColor3 = style.Text
	local stroke = label:FindFirstChild("BadgeStroke")
	if stroke and stroke:IsA("UIStroke") then
		stroke.Color = style.Stroke
	end
	self:_recount()
end

function SupporterBadgeController:_bindPlayer(target)
	for _, passKey in self.Spec.PassOrder do
		table.insert(self.Connections, target:GetAttributeChangedSignal("OwnsPass_" .. passKey):Connect(function()
			self:_refresh(target)
		end))
	end
	table.insert(self.Connections, target.CharacterAdded:Connect(function()
		task.defer(function()
			self:_refresh(target)
		end)
	end))
	if target.Character then
		task.defer(function()
			self:_refresh(target)
		end)
	end
end

function SupporterBadgeController:Start()
	for _, target in Players:GetPlayers() do
		self:_bindPlayer(target)
	end
	table.insert(self.Connections, Players.PlayerAdded:Connect(function(target)
		self:_bindPlayer(target)
	end))
	self.Telemetry:SetAttribute("Ready", true)
	self:_recount()
end

return SupporterBadgeController
