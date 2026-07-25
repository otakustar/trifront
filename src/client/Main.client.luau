--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local InfantryShotRequest = require(script.Parent:WaitForChild("InfantryShotRequest"))
local PerformanceQualityController = require(script.Parent:WaitForChild("PerformanceQualityController"))
local WorldEffectQualityController = require(script.Parent:WaitForChild("WorldEffectQualityController"))
local RifleViewmodel = require(script.Parent:WaitForChild("RifleViewmodel"))
local SpotController = require(script.Parent:WaitForChild("SpotController"))
local WeatherController = require(script.Parent:WaitForChild("WeatherController"))
local ReviveMarkerController = require(script.Parent:WaitForChild("ReviveMarkerController"))
local SquadMarkerController = require(script.Parent:WaitForChild("SquadMarkerController"))
local AudioController = require(script.Parent:WaitForChild("AudioController"))
local SupporterBadgeController = require(script.Parent:WaitForChild("SupporterBadgeController"))
local WorldWeaponController = require(script.Parent:WaitForChild("WorldWeaponController"))
local TacticalCompassController = require(script.Parent:WaitForChild("TacticalCompassController"))
local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local gameState = ReplicatedStorage:WaitForChild("GameState")
local basesState = gameState:WaitForChild("Bases")
local objectivesState = gameState:WaitForChild("Objectives")
local centralObjectiveState = objectivesState:WaitForChild(Config.CentralObjective.Id)
local roundDebriefState = gameState:WaitForChild(Config.RoundDebrief.FolderName)

local remotes = {}
for _, remoteName in Config.RemoteNames do
	remotes[remoteName] = remotesFolder:WaitForChild(remoteName)
end
for _, remoteName in Config.RemoteFunctionNames do
	remotes[remoteName] = remotesFolder:WaitForChild(remoteName)
end

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

local function makeLabel(parent, name, size, position, text, textSize, alignment)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = Color3.fromRGB(240, 243, 248)
	label.TextSize = textSize
	label.TextXAlignment = alignment or Enum.TextXAlignment.Center
	label.Parent = parent
	return label
end

local function addCorner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function addStroke(instance, color, thickness, transparency)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	stroke.Parent = instance
end

local gui = Instance.new("ScreenGui")
gui.Name = "TriFrontHUD"
gui.IgnoreGuiInset = false
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 12)
topBar.Size = UDim2.fromOffset(680, 86)
topBar.BackgroundColor3 = Color3.fromRGB(10, 14, 21)
topBar.BackgroundTransparency = 0.16
topBar.BorderSizePixel = 0
topBar.Parent = gui
addCorner(topBar, 10)
addStroke(topBar, Color3.fromRGB(120, 130, 148), 1, 0.58)
local performanceQualityController = PerformanceQualityController.new(Config.PerformanceQuality, gui)
local worldEffectQualityController = WorldEffectQualityController.new(Config.PerformanceQuality, gui, performanceQualityController)
performanceQualityController.VehicleVisualLod = require(
	script.Parent:WaitForChild("VehicleVisualLodController")
).new(
	Config.VehicleVisualLod,
	gui,
	performanceQualityController
)
performanceQualityController.InfantryDamageFeedback = require(
	script.Parent:WaitForChild("InfantryDamageFeedbackController")
).new(
	Config.InfantryDamageFeedback,
	gui,
	player,
	remotes.DamageFeedback
)
local weatherController = WeatherController.new(Config.Weather, gameState, gui, topBar, performanceQualityController)
local spotController = SpotController.new(Config.Spotting, remotes, player, gui)
local reviveMarkerController = ReviveMarkerController.new(Config.Revive, player, gui)
local squadMarkerController = SquadMarkerController.new(Config.Squad, player, gui)
local audioController = AudioController.new(Config.Audio, gameState, remotes, player, gui)
local supporterBadgeController = SupporterBadgeController.new(Config.Monetization, gui)
local worldWeaponController = WorldWeaponController.new(Config, gui, performanceQualityController)
local tacticalCompassController = TacticalCompassController.new(Config.TacticalCompass, Config, gameState, player, gui)

local titleLabel = makeLabel(topBar, "Title", UDim2.fromOffset(180, 28), UDim2.fromOffset(14, 8), Config.GameName, 21, Enum.TextXAlignment.Left)
titleLabel.TextColor3 = Color3.fromRGB(232, 194, 81)
local supporterHudBadge = makeLabel(topBar, "SupporterBadge", UDim2.fromOffset(92, 20), UDim2.fromOffset(116, 10), "SUPPORTER", 10, Enum.TextXAlignment.Center)
supporterHudBadge.BackgroundColor3 = Color3.fromRGB(65, 45, 15)
supporterHudBadge.BackgroundTransparency = 0.08
supporterHudBadge.TextColor3 = Color3.fromRGB(255, 219, 119)
supporterHudBadge.Visible = false
supporterHudBadge.ZIndex = 5
addCorner(supporterHudBadge, 6)
addStroke(supporterHudBadge, Color3.fromRGB(232, 172, 58), 1, 0.15)
local teamLabel = makeLabel(topBar, "Team", UDim2.fromOffset(245, 26), UDim2.new(1, -259, 0, 8), "正在分配军团", 16, Enum.TextXAlignment.Right)
local roundLabel = makeLabel(topBar, "Round", UDim2.fromOffset(180, 22), UDim2.fromOffset(14, 34), "ROUND 1", 13, Enum.TextXAlignment.Left)
roundLabel.TextColor3 = Color3.fromRGB(166, 175, 190)
local squadLabel = makeLabel(topBar, "Squad", UDim2.fromOffset(245, 20), UDim2.new(1, -259, 0, 35), "小队分配中", 12, Enum.TextXAlignment.Right)
squadLabel.TextColor3 = Color3.fromRGB(105, 220, 255)

local baseStrip = Instance.new("Frame")
baseStrip.Name = "BaseStrip"
baseStrip.AnchorPoint = Vector2.new(0.5, 0)
baseStrip.Position = UDim2.new(0.5, 0, 0, 35)
baseStrip.Size = UDim2.fromOffset(430, 43)
baseStrip.BackgroundTransparency = 1
baseStrip.Parent = topBar

local baseLayout = Instance.new("UIListLayout")
baseLayout.FillDirection = Enum.FillDirection.Horizontal
baseLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
baseLayout.Padding = UDim.new(0, 8)
baseLayout.Parent = baseStrip

local baseWidgets = {}
for _, baseData in Config.Bases do
	local card = Instance.new("Frame")
	card.Name = baseData.Id
	card.Size = UDim2.fromOffset(132, 42)
	card.BackgroundColor3 = Color3.fromRGB(34, 38, 46)
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.Parent = baseStrip
	addCorner(card, 7)

	local ownerBar = Instance.new("Frame")
	ownerBar.Name = "OwnerBar"
	ownerBar.Size = UDim2.new(1, 0, 0, 4)
	ownerBar.BackgroundColor3 = Color3.fromRGB(150, 150, 150)
	ownerBar.BorderSizePixel = 0
	ownerBar.Parent = card
	addCorner(ownerBar, 7)

	local label = makeLabel(card, "Label", UDim2.new(1, -8, 1, -7), UDim2.fromOffset(4, 5), baseData.Id, 12)
	label.TextWrapped = true
	label.TextScaled = true
	local labelSizeConstraint = Instance.new("UITextSizeConstraint")
	labelSizeConstraint.MinTextSize = 8
	labelSizeConstraint.MaxTextSize = 12
	labelSizeConstraint.Parent = label

	local progress = Instance.new("Frame")
	progress.Name = "Progress"
	progress.AnchorPoint = Vector2.new(0, 1)
	progress.Position = UDim2.new(0, 0, 1, 0)
	progress.Size = UDim2.new(0, 0, 0, 4)
	progress.BackgroundColor3 = Color3.new(1, 1, 1)
	progress.BorderSizePixel = 0
	progress.Parent = card
	addCorner(progress, 7)

	baseWidgets[baseData.Id] = {
		Card = card,
		OwnerBar = ownerBar,
		Label = label,
		Progress = progress,
	}
end

local statusPanel = Instance.new("Frame")
statusPanel.Name = "StatusPanel"
statusPanel.AnchorPoint = Vector2.new(0, 1)
statusPanel.Position = UDim2.new(0, 20, 1, -20)
statusPanel.Size = UDim2.fromOffset(280, 92)
statusPanel.BackgroundColor3 = Color3.fromRGB(10, 14, 21)
statusPanel.BackgroundTransparency = 0.17
statusPanel.BorderSizePixel = 0
statusPanel.Parent = gui
addCorner(statusPanel, 9)

local healthLabel = makeLabel(statusPanel, "Health", UDim2.new(0.54, -10, 0, 34), UDim2.fromOffset(10, 7), "生命 100", 22, Enum.TextXAlignment.Left)
local walletLabel = makeLabel(statusPanel, "Wallet", UDim2.new(0.46, -10, 0, 34), UDim2.new(0.54, 0, 0, 7), "C0 · 暂停", 14, Enum.TextXAlignment.Right)
walletLabel.TextColor3 = Color3.fromRGB(232, 194, 81)
walletLabel.TextTruncate = Enum.TextTruncate.AtEnd
local scoreLabel = makeLabel(statusPanel, "Score", UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 40), "功勋 0 · K0/D0", 14, Enum.TextXAlignment.Left)
scoreLabel.TextColor3 = Color3.fromRGB(180, 188, 201)
scoreLabel.TextTruncate = Enum.TextTruncate.AtEnd
local objectiveLabel = makeLabel(statusPanel, "Objective", UDim2.new(1, -20, 0, 14), UDim2.fromOffset(10, 64), "中央补给 · 中立", 10, Enum.TextXAlignment.Left)
objectiveLabel.TextColor3 = Color3.fromRGB(232, 194, 81)
objectiveLabel.TextTruncate = Enum.TextTruncate.AtEnd
local directiveLabel = makeLabel(statusPanel, "Directive", UDim2.new(1, -20, 0, 13), UDim2.fromOffset(10, 78), "前线指令 · 等待分配", 10, Enum.TextXAlignment.Left)
directiveLabel.TextColor3 = Color3.fromRGB(180, 188, 201)
directiveLabel.TextTruncate = Enum.TextTruncate.AtEnd

local reviveLabel = makeLabel(gui, "RevivePrompt", UDim2.fromOffset(420, 44), UDim2.new(0.5, -210, 1, -145), "", 18)
reviveLabel.BackgroundColor3 = Color3.fromRGB(10, 14, 21)
reviveLabel.BackgroundTransparency = 0.16
reviveLabel.Visible = false
reviveLabel.ZIndex = 20
addCorner(reviveLabel, 8)
addStroke(reviveLabel, Color3.fromRGB(91, 214, 146), 1, 0.25)

local loadoutRail = Instance.new("Frame")
loadoutRail.Name = "LoadoutRail"
loadoutRail.Position = UDim2.fromOffset(0, -58)
loadoutRail.Size = UDim2.fromOffset(280, 52)
loadoutRail.BackgroundColor3 = Color3.fromRGB(10, 14, 21)
loadoutRail.BackgroundTransparency = 0.17
loadoutRail.BorderSizePixel = 0
loadoutRail.Parent = statusPanel
addCorner(loadoutRail, 8)
addStroke(loadoutRail, Color3.fromRGB(96, 106, 122), 1, 0.68)

local loadoutStateLabel = makeLabel(
	loadoutRail,
	"State",
	UDim2.new(1, -12, 0, 17),
	UDim2.fromOffset(6, 2),
	"当前 突击兵",
	10,
	Enum.TextXAlignment.Left
)
loadoutStateLabel.TextColor3 = Color3.fromRGB(185, 194, 208)
loadoutStateLabel.TextTruncate = Enum.TextTruncate.AtEnd
loadoutStateLabel.ZIndex = 2

local loadoutCycleButton = Instance.new("TextButton")
loadoutCycleButton.Name = "Cycle"
loadoutCycleButton.Size = UDim2.fromScale(1, 1)
loadoutCycleButton.BackgroundTransparency = 1
loadoutCycleButton.BorderSizePixel = 0
loadoutCycleButton.Text = ""
loadoutCycleButton.Active = true
loadoutCycleButton.AutoButtonColor = false
loadoutCycleButton.Visible = false
loadoutCycleButton.ZIndex = 3
loadoutCycleButton:SetAttribute("Enabled", true)
loadoutCycleButton.Parent = loadoutRail
local function isLoadoutOwned(loadout)
	return loadout.Free == true
		or (typeof(loadout.UnlockItemId) == "string" and player:GetAttribute("Owns_" .. loadout.UnlockItemId) == true)
end
local function cyclePendingLoadout(direction)
	local pending = Config.LoadoutById[player:GetAttribute("PendingLoadoutId")]
	local currentHotkey = if pending then pending.Hotkey else 1
	local count = #Config.Loadouts
	for offset = 1, count do
		local nextHotkey = ((currentHotkey - 1 + direction * offset) % count) + 1
		local nextLoadout = Config.LoadoutByHotkey[nextHotkey]
		if nextLoadout and isLoadoutOwned(nextLoadout) then
			remotes.SelectLoadout:FireServer(nextLoadout.Id)
			return true
		end
	end
	return false
end
loadoutCycleButton.Activated:Connect(function()
	cyclePendingLoadout(1)
end)

local loadoutButtonRow = Instance.new("Frame")
loadoutButtonRow.Name = "Buttons"
loadoutButtonRow.Position = UDim2.fromOffset(0, 20)
loadoutButtonRow.Size = UDim2.new(1, 0, 1, -20)
loadoutButtonRow.BackgroundTransparency = 1
loadoutButtonRow.Parent = loadoutRail

local loadoutButtonLayout = Instance.new("UIListLayout")
loadoutButtonLayout.FillDirection = Enum.FillDirection.Horizontal
loadoutButtonLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
loadoutButtonLayout.VerticalAlignment = Enum.VerticalAlignment.Center
loadoutButtonLayout.Padding = UDim.new(0, 5)
loadoutButtonLayout.Parent = loadoutButtonRow

local loadoutWidgets = {}
for _, loadout in Config.Loadouts do
	local button = Instance.new("TextButton")
	button.Name = "Slot" .. tostring(loadout.Hotkey)
	button.Size = UDim2.fromOffset(90, 30)
	button.BackgroundColor3 = Color3.fromRGB(28, 34, 44)
	button.BackgroundTransparency = 0.08
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Active = true
	button.Font = Enum.Font.GothamBold
	button.Text = string.format("%d  %s", loadout.Hotkey, loadout.ShortName)
	button.TextColor3 = Color3.fromRGB(190, 198, 211)
	button.TextSize = 11
	button.TextTruncate = Enum.TextTruncate.AtEnd
	button:SetAttribute("LoadoutId", loadout.Id)
	button:SetAttribute("Slot", loadout.Hotkey)
	button:SetAttribute("IsActive", false)
	button:SetAttribute("IsPending", false)
	button:SetAttribute("Enabled", loadout.Free == true)
	button.Parent = loadoutButtonRow
	addCorner(button, 6)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(96, 106, 122)
	stroke.Thickness = 1
	stroke.Transparency = 0.55
	stroke.Parent = button
	button.Activated:Connect(function()
		if button:GetAttribute("Enabled") == true then
			remotes.SelectLoadout:FireServer(loadout.Id)
		end
	end)
	loadoutWidgets[loadout.Id] = {
		Button = button,
		Stroke = stroke,
		Loadout = loadout,
	}
end

local ammoPanel = Instance.new("Frame")
ammoPanel.Name = "AmmoPanel"
ammoPanel.AnchorPoint = Vector2.new(1, 1)
ammoPanel.Position = UDim2.new(1, -20, 1, -20)
ammoPanel.Size = UDim2.fromOffset(260, 92)
ammoPanel.BackgroundColor3 = Color3.fromRGB(10, 14, 21)
ammoPanel.BackgroundTransparency = 0.17
ammoPanel.BorderSizePixel = 0
ammoPanel.Parent = gui
addCorner(ammoPanel, 9)

local ammoLabel = makeLabel(ammoPanel, "Ammo", UDim2.new(1, -20, 0, 42), UDim2.fromOffset(10, 5), "30 / 30", 30, Enum.TextXAlignment.Right)
local vehicleLabel = makeLabel(ammoPanel, "Vehicle", UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 45), "步枪", 14, Enum.TextXAlignment.Right)
vehicleLabel.TextColor3 = Color3.fromRGB(180, 188, 201)
local abilityLabel = makeLabel(ammoPanel, "VehicleAbility", UDim2.new(1, -20, 0, 14), UDim2.fromOffset(10, 59), "", 10, Enum.TextXAlignment.Right)
abilityLabel.TextColor3 = Color3.fromRGB(105, 220, 255)
abilityLabel.Visible = false
local controlLabel = makeLabel(ammoPanel, "Controls", UDim2.new(1, -20, 0, 14), UDim2.fromOffset(10, 74), "左键射击  ·  R 换弹", 9, Enum.TextXAlignment.Right)
controlLabel.TextColor3 = Color3.fromRGB(142, 151, 165)

local shopOpenButton = Instance.new("TextButton")
shopOpenButton.Name = "ShopOpenButton"
shopOpenButton.AnchorPoint = Vector2.new(1, 1)
shopOpenButton.Position = UDim2.new(1, -20, 1, -120)
shopOpenButton.Size = UDim2.fromOffset(122, 32)
shopOpenButton.BackgroundColor3 = Color3.fromRGB(92, 66, 24)
shopOpenButton.BackgroundTransparency = 0.06
shopOpenButton.BorderSizePixel = 0
shopOpenButton.AutoButtonColor = false
shopOpenButton.Active = true
shopOpenButton.Font = Enum.Font.GothamBold
shopOpenButton.Text = "军需商店  B"
shopOpenButton.TextColor3 = Color3.fromRGB(255, 221, 132)
shopOpenButton.TextSize = 13
shopOpenButton.ZIndex = 6
shopOpenButton.Parent = gui
addCorner(shopOpenButton, 7)
addStroke(shopOpenButton, Color3.fromRGB(235, 177, 60), 1, 0.2)

local persistenceWarning = makeLabel(
	gui,
	"PersistenceWarning",
	UDim2.new(1, -40, 0, 28),
	UDim2.new(0.5, 0, 0, 104),
	"",
	12,
	Enum.TextXAlignment.Center
)
persistenceWarning.AnchorPoint = Vector2.new(0.5, 0)
persistenceWarning.BackgroundColor3 = Color3.fromRGB(107, 37, 33)
persistenceWarning.BackgroundTransparency = 0.08
persistenceWarning.TextColor3 = Color3.fromRGB(255, 230, 218)
persistenceWarning.TextWrapped = true
persistenceWarning.Visible = false
persistenceWarning.ZIndex = 7
addCorner(persistenceWarning, 7)
addStroke(persistenceWarning, Color3.fromRGB(245, 120, 88), 1, 0.2)
local persistenceWarningSizeConstraint = Instance.new("UISizeConstraint")
persistenceWarningSizeConstraint.MaxSize = Vector2.new(680, 32)
persistenceWarningSizeConstraint.MinSize = Vector2.new(260, 24)
persistenceWarningSizeConstraint.Parent = persistenceWarning
gui:SetAttribute("PersistenceWarningVisible", false)

local shopOverlay = Instance.new("Frame")
shopOverlay.Name = "ShopOverlay"
shopOverlay.Size = UDim2.fromScale(1, 1)
shopOverlay.BackgroundTransparency = 1
shopOverlay.BorderSizePixel = 0
shopOverlay.Visible = false
shopOverlay.ZIndex = 19
shopOverlay.Parent = gui

local shopDismiss = Instance.new("TextButton")
shopDismiss.Name = "Dismiss"
shopDismiss.Size = UDim2.fromScale(1, 1)
shopDismiss.BackgroundColor3 = Color3.fromRGB(2, 4, 7)
shopDismiss.BackgroundTransparency = 0.35
shopDismiss.BorderSizePixel = 0
shopDismiss.Text = ""
shopDismiss.AutoButtonColor = false
shopDismiss.Active = true
shopDismiss.ZIndex = 20
shopDismiss.Parent = shopOverlay

local shopPanel = Instance.new("Frame")
shopPanel.Name = "ShopPanel"
shopPanel.AnchorPoint = Vector2.new(0.5, 0.5)
shopPanel.Position = UDim2.fromScale(0.5, 0.5)
shopPanel.Size = UDim2.fromOffset(620, 390)
shopPanel.BackgroundColor3 = Color3.fromRGB(12, 17, 25)
shopPanel.BackgroundTransparency = 0.03
shopPanel.BorderSizePixel = 0
shopPanel.Active = true
shopPanel.ZIndex = 21
shopPanel.Parent = shopOverlay
addCorner(shopPanel, 12)
addStroke(shopPanel, Color3.fromRGB(208, 156, 57), 1.5, 0.18)

local shopAccent = Instance.new("Frame")
shopAccent.Name = "Accent"
shopAccent.Size = UDim2.new(1, 0, 0, 5)
shopAccent.BackgroundColor3 = Color3.fromRGB(224, 166, 58)
shopAccent.BorderSizePixel = 0
shopAccent.ZIndex = 22
shopAccent.Parent = shopPanel
addCorner(shopAccent, 12)

local shopTitleLabel = makeLabel(shopPanel, "Title", UDim2.new(0.58, -12, 0, 28), UDim2.fromOffset(14, 11), "前线军需 · 装甲", 21, Enum.TextXAlignment.Left)
shopTitleLabel.TextColor3 = Color3.fromRGB(247, 230, 188)
shopTitleLabel.ZIndex = 22
local shopSubtitleLabel = makeLabel(shopPanel, "Subtitle", UDim2.new(0.66, -12, 0, 20), UDim2.fromOffset(14, 39), "会话库存 · 装备将在下次出生生效", 11, Enum.TextXAlignment.Left)
shopSubtitleLabel.TextColor3 = Color3.fromRGB(151, 162, 180)
shopSubtitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
shopSubtitleLabel.ZIndex = 22
local shopWalletLabel = makeLabel(shopPanel, "Wallet", UDim2.new(0.31, -48, 0, 26), UDim2.new(0.69, 0, 0, 13), "可用 C0", 15, Enum.TextXAlignment.Right)
shopWalletLabel.TextColor3 = Color3.fromRGB(255, 211, 104)
shopWalletLabel.TextTruncate = Enum.TextTruncate.AtEnd
shopWalletLabel.ZIndex = 22

local shopCloseButton = Instance.new("TextButton")
shopCloseButton.Name = "Close"
shopCloseButton.AnchorPoint = Vector2.new(1, 0)
shopCloseButton.Position = UDim2.new(1, -10, 0, 10)
shopCloseButton.Size = UDim2.fromOffset(30, 30)
shopCloseButton.BackgroundColor3 = Color3.fromRGB(45, 51, 61)
shopCloseButton.BackgroundTransparency = 0.2
shopCloseButton.BorderSizePixel = 0
shopCloseButton.AutoButtonColor = false
shopCloseButton.Font = Enum.Font.GothamBold
shopCloseButton.Text = "×"
shopCloseButton.TextColor3 = Color3.fromRGB(215, 220, 230)
shopCloseButton.TextSize = 21
shopCloseButton.ZIndex = 23
shopCloseButton.Parent = shopPanel
addCorner(shopCloseButton, 7)

local function makeShopTab(name, position, text)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = position
	button.Size = UDim2.fromOffset(138, 25)
	button.BackgroundColor3 = Color3.fromRGB(43, 49, 60)
	button.BackgroundTransparency = 0.08
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Active = true
	button.Font = Enum.Font.GothamBold
	button.Text = text
	button.TextColor3 = Color3.fromRGB(174, 183, 199)
	button.TextSize = 11
	button.ZIndex = 23
	button.Parent = shopPanel
	addCorner(button, 6)
	return button
end

local shopCreditsTab = makeShopTab("CreditsTab", UDim2.fromOffset(14, 64), "CREDITS 军需")
local shopRobuxTab = makeShopTab("RobuxTab", UDim2.fromOffset(158, 64), "ROBUX 支持")

local shopCards = Instance.new("ScrollingFrame")
shopCards.Name = "Cards"
shopCards.Position = UDim2.fromOffset(12, 94)
shopCards.Size = UDim2.new(1, -24, 1, -132)
shopCards.BackgroundTransparency = 1
shopCards.BorderSizePixel = 0
shopCards.CanvasSize = UDim2.fromOffset(0, 0)
shopCards.AutomaticCanvasSize = Enum.AutomaticSize.None
shopCards.ScrollBarThickness = 4
shopCards.ScrollBarImageColor3 = Color3.fromRGB(188, 143, 55)
shopCards.ZIndex = 22
shopCards.Parent = shopPanel

local shopCardLayout = Instance.new("UIListLayout")
shopCardLayout.FillDirection = Enum.FillDirection.Horizontal
shopCardLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
shopCardLayout.VerticalAlignment = Enum.VerticalAlignment.Top
shopCardLayout.Padding = UDim.new(0, 12)
shopCardLayout.Parent = shopCards

local premiumCards = Instance.new("ScrollingFrame")
premiumCards.Name = "PremiumCards"
premiumCards.Position = shopCards.Position
premiumCards.Size = shopCards.Size
premiumCards.BackgroundTransparency = 1
premiumCards.BorderSizePixel = 0
premiumCards.CanvasSize = UDim2.fromOffset(0, 0)
premiumCards.AutomaticCanvasSize = Enum.AutomaticSize.None
premiumCards.ScrollBarThickness = 4
premiumCards.ScrollBarImageColor3 = Color3.fromRGB(188, 143, 55)
premiumCards.Visible = false
premiumCards.ZIndex = 22
premiumCards.Parent = shopPanel

local premiumCardLayout = Instance.new("UIListLayout")
premiumCardLayout.FillDirection = Enum.FillDirection.Horizontal
premiumCardLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
premiumCardLayout.VerticalAlignment = Enum.VerticalAlignment.Top
premiumCardLayout.Padding = UDim.new(0, 12)
premiumCardLayout.Parent = premiumCards

local shopWidgets = {}
for _, itemId in Config.Shop.ItemOrder do
	local item = Config.Shop.Items[itemId]
	local card = Instance.new("Frame")
	card.Name = item.Id
	card.Size = UDim2.fromOffset(286, 264)
	card.BackgroundColor3 = Color3.fromRGB(25, 31, 41)
	card.BackgroundTransparency = 0.04
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = shopCards
	addCorner(card, 9)
	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = Color3.fromRGB(92, 103, 122)
	cardStroke.Thickness = 1
	cardStroke.Transparency = 0.48
	cardStroke.Parent = card

	local nameLabel = makeLabel(card, "Name", UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 10), item.DisplayName, 16, Enum.TextXAlignment.Left)
	nameLabel.TextColor3 = Color3.fromRGB(239, 242, 248)
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.ZIndex = 23
	local descriptionLabel = makeLabel(card, "Description", UDim2.new(1, -20, 0, 42), UDim2.fromOffset(10, 39), item.Description, 11, Enum.TextXAlignment.Left)
	descriptionLabel.TextColor3 = Color3.fromRGB(157, 168, 186)
	descriptionLabel.TextWrapped = true
	descriptionLabel.TextYAlignment = Enum.TextYAlignment.Top
	descriptionLabel.ZIndex = 23
	local statsText
	if item.Slot == "Armor" then
		statsText = string.format("生命 %+d   ·   移速 ×%.2f", item.Effects.MaxHealthBonus or 0, item.Effects.WalkSpeedMultiplier or 1)
	elseif item.Slot == "Weapon" then
		local loadout = item.LoadoutId and Config.LoadoutById[item.LoadoutId]
		statsText = if loadout
			then string.format(
				"伤害 %d   ·   弹匣 %d   ·   射速 %d RPM",
				loadout.Weapon.Damage,
				loadout.Weapon.MagazineSize,
				math.floor(60 / loadout.Weapon.FireInterval + 0.5)
			)
			else "武器许可配置缺失"
		if loadout then
			local falloff = Config.InfantryDamageFalloff.ResolveProfile(loadout.Id)
			if falloff then
				statsText ..= string.format(
					"\n满伤害 ≤%d studs   ·   最低 %.0f%% @%d+",
					falloff.StartDistance,
					falloff.MinimumMultiplier * 100,
					falloff.EndDistance
				)
			end
		end
	elseif item.Slot == "Tactical" then
		statsText = if item.Id == "TACTICAL_FRAG"
			then string.format("每次出生 %d 枚   ·   伤害 %d   ·   半径 %d", item.Effects.MaxCharges or 0, item.Effects.MaxDamage or 0, item.Effects.BlastRadius or 0)
			else if item.Id == "TACTICAL_SMOKE"
				then string.format("每次出生 %d 枚   ·   烟幕 %ds   ·   半径 %d", item.Effects.MaxCharges or 0, item.Effects.DurationSeconds or 0, item.Effects.SmokeRadius or 0)
				else string.format("持续 %ds   ·   治疗 +%d   ·   补弹 +%d", item.Effects.DurationSeconds or 0, item.Effects.HealthPerPulse or 0, item.Effects.AmmoPerPulse or 0)
	else
		local vehicle = Config.Vehicles[item.VehicleType]
		statsText = if item.VehicleType == "Tank"
			then string.format("生命 %d   ·   速度 %d   ·   主炮 %d", vehicle.MaxHealth, vehicle.Speed, vehicle.Damage)
			else string.format("生命 %d   ·   极速 %d   ·   机炮 %d", vehicle.MaxHealth, vehicle.MaxSpeed, vehicle.Damage)
	end
	if item.Slot == "Vehicle" then
		statsText ..= string.format("  |  DEPLOY %d/ROUND", Config.Shop.VehicleLicenseMaxDeploymentsPerRound)
	end
	local statsLabel = makeLabel(
		card,
		"Stats",
		UDim2.new(1, -20, 0, 34),
		UDim2.fromOffset(10, 88),
		statsText,
		12,
		Enum.TextXAlignment.Left
	)
	statsLabel.TextColor3 = Color3.fromRGB(194, 207, 225)
	statsLabel.TextWrapped = true
	statsLabel.TextScaled = true
	statsLabel.ZIndex = 23
	local statsSizeConstraint = Instance.new("UITextSizeConstraint")
	statsSizeConstraint.MinTextSize = 9
	statsSizeConstraint.MaxTextSize = 12
	statsSizeConstraint.Parent = statsLabel
	local priceLabel = makeLabel(card, "Price", UDim2.new(0.48, -10, 0, 24), UDim2.fromOffset(10, 129), if item.Cost == 0 then "制式配发" else "价格 C" .. tostring(item.Cost), 13, Enum.TextXAlignment.Left)
	priceLabel.TextColor3 = Color3.fromRGB(255, 207, 92)
	priceLabel.ZIndex = 23
	local statusLabel = makeLabel(card, "Status", UDim2.new(0.52, -10, 0, 24), UDim2.new(0.48, 0, 0, 129), "未拥有", 12, Enum.TextXAlignment.Right)
	statusLabel.TextColor3 = Color3.fromRGB(144, 155, 174)
	statusLabel.TextTruncate = Enum.TextTruncate.AtEnd
	statusLabel.ZIndex = 23

	local actionButton = Instance.new("TextButton")
	actionButton.Name = "Action"
	actionButton.AnchorPoint = Vector2.new(0, 1)
	actionButton.Position = UDim2.new(0, 10, 1, -10)
	actionButton.Size = UDim2.new(1, -20, 0, 38)
	actionButton.BackgroundColor3 = Color3.fromRGB(92, 66, 24)
	actionButton.BackgroundTransparency = 0.04
	actionButton.BorderSizePixel = 0
	actionButton.AutoButtonColor = false
	actionButton.Active = true
	actionButton.Font = Enum.Font.GothamBold
	actionButton.Text = "检查状态"
	actionButton.TextColor3 = Color3.fromRGB(255, 222, 135)
	actionButton.TextSize = 13
	actionButton.TextTruncate = Enum.TextTruncate.AtEnd
	actionButton.ZIndex = 23
	actionButton:SetAttribute("ItemId", item.Id)
	actionButton.Parent = card
	addCorner(actionButton, 7)

	shopWidgets[item.Id] = {
		Item = item,
		Card = card,
		Stroke = cardStroke,
		Name = nameLabel,
		Description = descriptionLabel,
		Stats = statsLabel,
		Price = priceLabel,
		Status = statusLabel,
		Action = actionButton,
	}
end

local PREMIUM_PALETTES = {
	GOLD = {
		Card = Color3.fromRGB(43, 31, 16),
		Stroke = Color3.fromRGB(230, 172, 59),
		Name = Color3.fromRGB(255, 229, 157),
		Description = Color3.fromRGB(207, 196, 174),
		Benefit = Color3.fromRGB(255, 207, 92),
		Price = Color3.fromRGB(255, 214, 112),
		HudBackground = Color3.fromRGB(65, 45, 15),
		HudText = Color3.fromRGB(255, 219, 119),
		Crosshair = Color3.fromRGB(255, 220, 124),
		Accent = Color3.fromRGB(255, 190, 66),
		Button = Color3.fromRGB(105, 72, 20),
	},
	STEEL = {
		Card = Color3.fromRGB(18, 35, 50),
		Stroke = Color3.fromRGB(79, 176, 221),
		Name = Color3.fromRGB(176, 229, 255),
		Description = Color3.fromRGB(181, 202, 216),
		Benefit = Color3.fromRGB(113, 210, 255),
		Price = Color3.fromRGB(149, 222, 255),
		HudBackground = Color3.fromRGB(22, 48, 67),
		HudText = Color3.fromRGB(161, 226, 255),
		Crosshair = Color3.fromRGB(126, 218, 255),
		Accent = Color3.fromRGB(77, 188, 237),
		Button = Color3.fromRGB(28, 79, 105),
	},
}

local premiumWidgets = {}
for layoutOrder, passKey in Config.Monetization.PassOrder do
	local pass = Config.Monetization.Passes[passKey]
	local palette = PREMIUM_PALETTES[pass.ThemeKey] or PREMIUM_PALETTES.GOLD
	local card = Instance.new("Frame")
	card.Name = pass.Key
	card.LayoutOrder = layoutOrder
	card.Size = UDim2.fromOffset(286, 240)
	card.BackgroundColor3 = palette.Card
	card.BackgroundTransparency = 0.02
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = premiumCards
	addCorner(card, 10)
	addStroke(card, palette.Stroke, 1.5, 0.12)

	local nameLabel = makeLabel(card, "Name", UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 11), pass.DisplayName, 18, Enum.TextXAlignment.Left)
	nameLabel.TextColor3 = palette.Name
	nameLabel.ZIndex = 23
	local descriptionLabel = makeLabel(card, "Description", UDim2.new(1, -20, 0, 54), UDim2.fromOffset(10, 43), pass.Description, 12, Enum.TextXAlignment.Left)
	descriptionLabel.TextColor3 = palette.Description
	descriptionLabel.TextWrapped = true
	descriptionLabel.TextYAlignment = Enum.TextYAlignment.Top
	descriptionLabel.ZIndex = 23
	local benefitLabel = makeLabel(card, "Benefit", UDim2.new(1, -20, 0, 27), UDim2.fromOffset(10, 105), pass.BenefitSummary, 13, Enum.TextXAlignment.Left)
	benefitLabel.TextColor3 = palette.Benefit
	benefitLabel.ZIndex = 23
	local priceLabel = makeLabel(card, "Price", UDim2.new(0.52, -10, 0, 24), UDim2.fromOffset(10, 140), "尚未上架", 13, Enum.TextXAlignment.Left)
	priceLabel.TextColor3 = palette.Price
	priceLabel.ZIndex = 23
	local statusLabel = makeLabel(card, "Status", UDim2.new(0.48, -10, 0, 24), UDim2.new(0.52, 0, 0, 140), "未拥有", 12, Enum.TextXAlignment.Right)
	statusLabel.TextColor3 = Color3.fromRGB(164, 174, 190)
	statusLabel.ZIndex = 23
	local actionButton = Instance.new("TextButton")
	actionButton.Name = "Action"
	actionButton.AnchorPoint = Vector2.new(0, 1)
	actionButton.Position = UDim2.new(0, 10, 1, -10)
	actionButton.Size = UDim2.new(1, -20, 0, 38)
	actionButton.BackgroundColor3 = Color3.fromRGB(56, 53, 48)
	actionButton.BackgroundTransparency = 0.04
	actionButton.BorderSizePixel = 0
	actionButton.AutoButtonColor = false
	actionButton.Active = false
	actionButton.Font = Enum.Font.GothamBold
	actionButton.Text = "尚未上架"
	actionButton.TextColor3 = Color3.fromRGB(156, 157, 158)
	actionButton.TextSize = 13
	actionButton.ZIndex = 23
	actionButton.Parent = card
	addCorner(actionButton, 7)
	card:SetAttribute("PassKey", pass.Key)
	card:SetAttribute("GameplayImpact", pass.GameplayImpact)
	card:SetAttribute("ThemeKey", pass.ThemeKey)
	premiumWidgets[passKey] = {
		Pass = pass,
		Palette = palette,
		Card = card,
		Name = nameLabel,
		Description = descriptionLabel,
		Benefit = benefitLabel,
		Price = priceLabel,
		Status = statusLabel,
		Action = actionButton,
	}
end

local developerProductUi = {
	Palette = {
		Card = Color3.fromRGB(21, 43, 34),
		Stroke = Color3.fromRGB(83, 203, 143),
		Name = Color3.fromRGB(177, 244, 208),
		Description = Color3.fromRGB(184, 211, 198),
		Benefit = Color3.fromRGB(109, 225, 150),
		Price = Color3.fromRGB(168, 239, 198),
		Button = Color3.fromRGB(28, 96, 64),
	},
	Widgets = {},
	BusyKey = nil,
	InfoStatus = {},
	PriceInRobux = {},
	PromptAttemptSerial = 0,
	ExternalPromptCount = 0,
	ExternalInfoQueryCount = 0,
}

for layoutOrder, productKey in Config.Monetization.ProductOrder do
	local product = Config.Monetization.Products[productKey]
	local card = Instance.new("Frame")
	card.Name = product.Key
	card.LayoutOrder = #Config.Monetization.PassOrder + layoutOrder
	card.Size = UDim2.fromOffset(286, 240)
	card.BackgroundColor3 = developerProductUi.Palette.Card
	card.BackgroundTransparency = 0.02
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = premiumCards
	addCorner(card, 10)
	addStroke(card, developerProductUi.Palette.Stroke, 1.5, 0.12)

	local nameLabel = makeLabel(card, "Name", UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 11), product.DisplayName, 18, Enum.TextXAlignment.Left)
	nameLabel.TextColor3 = developerProductUi.Palette.Name
	nameLabel.ZIndex = 23
	local descriptionLabel = makeLabel(card, "Description", UDim2.new(1, -20, 0, 54), UDim2.fromOffset(10, 43), product.Description, 12, Enum.TextXAlignment.Left)
	descriptionLabel.TextColor3 = developerProductUi.Palette.Description
	descriptionLabel.TextWrapped = true
	descriptionLabel.TextYAlignment = Enum.TextYAlignment.Top
	descriptionLabel.ZIndex = 23
	local benefitLabel = makeLabel(
		card,
		"Benefit",
		UDim2.new(1, -20, 0, 27),
		UDim2.fromOffset(10, 105),
		"到账 C" .. tostring(product.CreditAmount) .. " · 仅服务器收据发放",
		13,
		Enum.TextXAlignment.Left
	)
	benefitLabel.TextColor3 = developerProductUi.Palette.Benefit
	benefitLabel.ZIndex = 23
	local priceLabel = makeLabel(card, "Price", UDim2.new(0.52, -10, 0, 24), UDim2.fromOffset(10, 140), "尚未上架", 13, Enum.TextXAlignment.Left)
	priceLabel.TextColor3 = developerProductUi.Palette.Price
	priceLabel.ZIndex = 23
	local statusLabel = makeLabel(card, "Status", UDim2.new(0.48, -10, 0, 24), UDim2.new(0.52, 0, 0, 140), "未配置", 12, Enum.TextXAlignment.Right)
	statusLabel.TextColor3 = Color3.fromRGB(164, 174, 190)
	statusLabel.ZIndex = 23
	local actionButton = Instance.new("TextButton")
	actionButton.Name = "Action"
	actionButton.AnchorPoint = Vector2.new(0, 1)
	actionButton.Position = UDim2.new(0, 10, 1, -10)
	actionButton.Size = UDim2.new(1, -20, 0, 38)
	actionButton.BackgroundColor3 = Color3.fromRGB(56, 53, 48)
	actionButton.BackgroundTransparency = 0.04
	actionButton.BorderSizePixel = 0
	actionButton.AutoButtonColor = false
	actionButton.Active = false
	actionButton.Font = Enum.Font.GothamBold
	actionButton.Text = "尚未上架"
	actionButton.TextColor3 = Color3.fromRGB(156, 157, 158)
	actionButton.TextSize = 13
	actionButton.ZIndex = 23
	actionButton.Parent = card
	addCorner(actionButton, 7)
	card:SetAttribute("ProductKey", product.Key)
	card:SetAttribute("ProductId", product.ProductId)
	card:SetAttribute("CreditAmount", product.CreditAmount)
	card:SetAttribute("GameplayImpact", product.GameplayImpact)
	developerProductUi.Widgets[productKey] = {
		Product = product,
		Card = card,
		Name = nameLabel,
		Description = descriptionLabel,
		Benefit = benefitLabel,
		Price = priceLabel,
		Status = statusLabel,
		Action = actionButton,
	}
end

local shopFeedbackLabel = makeLabel(shopPanel, "Feedback", UDim2.new(1, -24, 0, 24), UDim2.new(0, 12, 1, -29), "按 B 或点击外部关闭", 11, Enum.TextXAlignment.Left)
shopFeedbackLabel.TextColor3 = Color3.fromRGB(151, 162, 180)
shopFeedbackLabel.TextTruncate = Enum.TextTruncate.AtEnd
shopFeedbackLabel.ZIndex = 22

shopOverlay:SetAttribute("Open", false)
shopPanel:SetAttribute("CardCount", #Config.Shop.ItemOrder)
shopPanel:SetAttribute("PremiumCardCount", #Config.Monetization.PassOrder)
shopPanel:SetAttribute("DeveloperProductCardCount", #Config.Monetization.ProductOrder)

local debriefOverlay = Instance.new("Frame")
debriefOverlay.Name = "RoundDebrief"
debriefOverlay.Size = UDim2.fromScale(1, 1)
debriefOverlay.BackgroundColor3 = Color3.fromRGB(3, 5, 9)
debriefOverlay.BackgroundTransparency = 0.38
debriefOverlay.BorderSizePixel = 0
debriefOverlay.Visible = false
debriefOverlay.Active = false
debriefOverlay.ZIndex = 30
debriefOverlay.Parent = gui

local debriefPanel = Instance.new("Frame")
debriefPanel.Name = "Panel"
debriefPanel.AnchorPoint = Vector2.new(0.5, 0.5)
debriefPanel.Position = UDim2.fromScale(0.5, 0.5)
debriefPanel.BackgroundColor3 = Color3.fromRGB(10, 14, 21)
debriefPanel.BackgroundTransparency = 0.05
debriefPanel.BorderSizePixel = 0
debriefPanel.ZIndex = 31
debriefPanel.Parent = debriefOverlay
addCorner(debriefPanel, 12)
addStroke(debriefPanel, Color3.fromRGB(232, 194, 81), 2, 0.18)

local debriefTitle = makeLabel(debriefPanel, "Title", UDim2.new(1, -24, 0, 38), UDim2.fromOffset(12, 12), "回合结算", 30)
debriefTitle.ZIndex = 32
local debriefOutcome = makeLabel(debriefPanel, "Outcome", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 54), "", 14)
debriefOutcome.ZIndex = 32
local debriefPersonal = makeLabel(debriefPanel, "Personal", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 84), "", 14)
debriefPersonal.TextWrapped = true
debriefPersonal.ZIndex = 32
local debriefHeader = makeLabel(debriefPanel, "LeadersHeader", UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 130), "本轮前三名", 12, Enum.TextXAlignment.Left)
debriefHeader.TextColor3 = Color3.fromRGB(173, 183, 199)
debriefHeader.ZIndex = 32

local debriefRows = {}
for index = 1, Config.RoundDebrief.MaxLeaders do
	local row = makeLabel(debriefPanel, "Rank" .. tostring(index), UDim2.new(1, -24, 0, 36), UDim2.fromOffset(12, 156 + (index - 1) * 42), "", 14, Enum.TextXAlignment.Left)
	row.BackgroundTransparency = 0.28
	row.TextTruncate = Enum.TextTruncate.AtEnd
	row.ZIndex = 32
	addCorner(row, 7)
	table.insert(debriefRows, row)
end

local debriefFooter = makeLabel(debriefPanel, "Footer", UDim2.new(1, -24, 0, 24), UDim2.new(0, 12, 1, -36), "", 12)
debriefFooter.TextColor3 = Color3.fromRGB(173, 183, 199)
debriefFooter.ZIndex = 32
debriefOverlay:SetAttribute("Ready", true)
debriefOverlay:SetAttribute("Version", Config.RoundDebrief.Version)
debriefOverlay:SetAttribute("Visible", false)

local killFeed = Instance.new("Frame")
killFeed.Name = "KillFeed"
killFeed.AnchorPoint = Vector2.new(1, 0)
killFeed.Position = UDim2.new(1, -12, 0, 104)
killFeed.Size = UDim2.fromOffset(320, Config.KillFeed.MaxVisible * 30)
killFeed.BackgroundTransparency = 1
killFeed.BorderSizePixel = 0
killFeed.ZIndex = 7
killFeed.Parent = gui

local killFeedLayout = Instance.new("UIListLayout")
killFeedLayout.FillDirection = Enum.FillDirection.Vertical
killFeedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
killFeedLayout.SortOrder = Enum.SortOrder.LayoutOrder
killFeedLayout.Padding = UDim.new(0, 4)
killFeedLayout.Parent = killFeed

local killFeedRows = {}
local function syncKillFeedAttributes(lastEvent)
	killFeed:SetAttribute("Ready", true)
	killFeed:SetAttribute("Version", Config.KillFeed.Version)
	killFeed:SetAttribute("EntryCount", #killFeedRows)
	killFeed:SetAttribute("NoOverflow", #killFeedRows <= Config.KillFeed.MaxVisible)
	if lastEvent then
		killFeed:SetAttribute("LastSerial", lastEvent.Serial)
		killFeed:SetAttribute("LastSourceId", lastEvent.SourceId)
		killFeed:SetAttribute("LastAttackerUserId", lastEvent.AttackerUserId)
		killFeed:SetAttribute("LastVictimUserId", lastEvent.VictimUserId)
	end
end

local function removeKillFeedRow(row)
	local index = table.find(killFeedRows, row)
	if index then
		table.remove(killFeedRows, index)
	end
	if row.Parent then
		row:Destroy()
	end
	syncKillFeedAttributes(nil)
end

local function clearKillFeed()
	for _, row in killFeedRows do
		row:Destroy()
	end
	table.clear(killFeedRows)
	killFeed:SetAttribute("LastSerial", 0)
	killFeed:SetAttribute("LastSourceId", "")
	killFeed:SetAttribute("LastAttackerUserId", 0)
	killFeed:SetAttribute("LastVictimUserId", 0)
	syncKillFeedAttributes(nil)
end

local function addKillFeedEvent(rawEvent)
	local event = Config.KillFeed.ValidateEvent(rawEvent)
	if not event then
		return
	end
	for _, existing in killFeedRows do
		if existing:GetAttribute("Serial") == event.Serial then
			return
		end
	end

	local row = Instance.new("TextLabel")
	row.Name = "Entry_" .. tostring(event.Serial)
	row.Size = UDim2.new(1, 0, 0, 26)
	row.BackgroundColor3 = Color3.fromRGB(8, 12, 18)
	row.BackgroundTransparency = 0.16
	row.BorderSizePixel = 0
	row.Font = Enum.Font.GothamBold
	row.Text = Config.KillFeed.Format(event)
	row.TextColor3 = Color3.fromRGB(239, 243, 249)
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextScaled = true
	row.TextTruncate = Enum.TextTruncate.AtEnd
	row.LayoutOrder = event.Serial
	row.ZIndex = 7
	row:SetAttribute("Serial", event.Serial)
	row:SetAttribute("SourceId", event.SourceId)
	row.Parent = killFeed
	addCorner(row, 5)
	local teamData = Config.TeamById[event.AttackerTeamId]
	addStroke(row, if teamData then teamData.Color else Color3.fromRGB(150, 158, 170), 1, 0.2)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = row
	local sizeConstraint = Instance.new("UITextSizeConstraint")
	sizeConstraint.MinTextSize = 8
	sizeConstraint.MaxTextSize = 12
	sizeConstraint.Parent = row
	table.insert(killFeedRows, row)
	while #killFeedRows > Config.KillFeed.MaxVisible do
		removeKillFeedRow(killFeedRows[1])
	end
	syncKillFeedAttributes(event)
	task.defer(function()
		if row.Parent then
			killFeed:SetAttribute("TextFits", row.TextFits)
		end
	end)
	task.delay(Config.KillFeed.LifetimeSeconds, function()
		removeKillFeedRow(row)
	end)
end

clearKillFeed()

teamLabel.TextTruncate = Enum.TextTruncate.AtEnd

local inputController = InputController.new(Config.InputActions, gui, Config.CombatInputAcceptance)
inputController.HapticFeedback = require(
	script.Parent:WaitForChild("HapticFeedbackController")
).new(Config.HapticFeedback, remotes, player, gui, inputController)

local function activePremiumPass()
	local ownedByKey = {}
	for _, passKey in Config.Monetization.PassOrder do
		ownedByKey[passKey] = player:GetAttribute("OwnsPass_" .. passKey) == true
	end
	return Config.Monetization.ResolveDisplayPass(ownedByKey)
end

local function applyHudLayout()
	local layout = HudLayout.forViewport(gui.AbsoluteSize.X, gui.AbsoluteSize.Y, inputController:GetMode())
	topBar.Size = UDim2.fromOffset(layout.TopBarWidth, 86)
	topBar.Position = UDim2.new(0.5, 0, 0, layout.TopMargin)
	persistenceWarning.Position = UDim2.new(0.5, 0, 0, layout.TopMargin + 92)
	persistenceWarning.Size = UDim2.new(1, -math.max(24, layout.BottomMargin * 2), 0, if layout.VeryCompact then 24 else 28)
	persistenceWarning.TextSize = if layout.VeryCompact then 10 else 12
	titleLabel.Visible = layout.TitleVisible
	supporterHudBadge.Visible = layout.TitleVisible and activePremiumPass() ~= nil
	roundLabel.Position = UDim2.fromOffset(layout.RoundX, 8)
	roundLabel.Size = UDim2.fromOffset(layout.RoundWidth, if layout.VeryCompact then 22 else 24)
	roundLabel.TextSize = layout.RoundTextSize
	roundLabel.TextXAlignment = if layout.Compact then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	teamLabel.Position = UDim2.fromOffset(layout.TeamX, 8)
	teamLabel.Size = UDim2.fromOffset(layout.TeamWidth, if layout.VeryCompact then 22 else 26)
	teamLabel.TextSize = layout.TeamTextSize
	weatherController:ApplyLayout(layout)
	tacticalCompassController:ApplyLayout(layout)
	local killFeedWidth = math.max(110, math.min(320, math.floor(gui.AbsoluteSize.X * 0.46)))
	local killFeedTop = layout.TopMargin + (if layout.Compact then 140 else 94)
	killFeed.Position = UDim2.new(1, -layout.BottomMargin, 0, killFeedTop)
	killFeed.Size = UDim2.fromOffset(killFeedWidth, Config.KillFeed.MaxVisible * 30)
	killFeed:SetAttribute("Width", killFeedWidth)
	killFeed:SetAttribute("RightMargin", layout.BottomMargin)
	killFeed:SetAttribute("Top", killFeedTop)
	killFeed:SetAttribute("CenterSafe", killFeedWidth + layout.BottomMargin <= gui.AbsoluteSize.X * 0.5)

	baseStrip.Size = UDim2.fromOffset(layout.BaseStripWidth, 43)
	baseLayout.Padding = UDim.new(0, layout.BasePadding)
	for _, widget in baseWidgets do
		widget.Card.Size = UDim2.fromOffset(layout.BaseCardWidth, 42)
		widget.Label.TextSize = if layout.VeryCompact then 10 else 12
	end

	statusPanel.Position = UDim2.new(0, layout.BottomMargin, 1, -layout.BottomVerticalInset)
	statusPanel.Size = UDim2.fromOffset(layout.StatusPanelWidth, layout.BottomPanelHeight)
	statusPanel:SetAttribute("EconomyCompact", layout.VeryCompact or layout.Short)
	ammoPanel.Position = UDim2.new(1, -layout.BottomMargin, 1, -layout.BottomVerticalInset)
	ammoPanel.Size = UDim2.fromOffset(layout.AmmoPanelWidth, layout.BottomPanelHeight)
	objectiveLabel.Visible = layout.ShowObjective
	directiveLabel.Visible = layout.ShowDirective
	objectiveLabel.Position = UDim2.fromOffset(if layout.VeryCompact or layout.Short then 8 else 10, layout.ObjectiveY)
	objectiveLabel.Size = UDim2.new(1, if layout.VeryCompact or layout.Short then -16 else -20, 0, layout.ObjectiveHeight)
	objectiveLabel.TextSize = layout.BottomStatusTextSize
	directiveLabel.Position = UDim2.fromOffset(if layout.VeryCompact or layout.Short then 8 else 10, layout.DirectiveY)
	directiveLabel.Size = UDim2.new(1, if layout.VeryCompact or layout.Short then -16 else -20, 0, layout.DirectiveHeight)
	directiveLabel.TextSize = layout.BottomStatusTextSize
	loadoutRail.Position = UDim2.fromOffset(0, -layout.LoadoutRailHeight - 6)
	loadoutRail.Size = UDim2.fromOffset(layout.LoadoutRailWidth, layout.LoadoutRailHeight)
	loadoutStateLabel.Position = UDim2.fromOffset(6, if layout.LoadoutCollapsed then 4 else 2)
	loadoutStateLabel.Size = UDim2.new(1, -12, 0, if layout.LoadoutCollapsed then 18 else 16)
	loadoutStateLabel.TextSize = if layout.LoadoutCollapsed then 10 else layout.LoadoutTextSize
	loadoutButtonRow.Visible = not layout.LoadoutCollapsed
	loadoutCycleButton.Visible = layout.LoadoutCollapsed
	loadoutButtonRow.Position = UDim2.fromOffset(0, if layout.VeryCompact or layout.Short then 15 else 20)
	loadoutButtonRow.Size = UDim2.new(1, 0, 1, if layout.VeryCompact or layout.Short then -15 else -20)
	loadoutButtonLayout.Padding = UDim.new(0, layout.LoadoutGap)
	for _, widget in loadoutWidgets do
		widget.Button.Size = UDim2.fromOffset(
			layout.LoadoutButtonWidth,
			layout.LoadoutButtonHeight
		)
		widget.Button.TextSize = layout.LoadoutTextSize
	end

	shopOpenButton.Size = UDim2.fromOffset(layout.ShopOpenButtonWidth, layout.ShopOpenButtonHeight)
	shopOpenButton.Position = UDim2.new(
		1,
		-layout.BottomMargin,
		1,
		-layout.BottomVerticalInset - layout.BottomPanelHeight - 8
	)
	shopOpenButton.TextSize = layout.ShopActionTextSize
	shopPanel.Size = UDim2.fromOffset(layout.ShopPanelWidth, layout.ShopPanelHeight)
	shopCloseButton.Size = UDim2.fromOffset(layout.ShopCloseSize, layout.ShopCloseSize)
	shopCloseButton.Position = UDim2.new(1, -10, 0, 10)
	shopWalletLabel.Size = UDim2.new(0.31, -layout.ShopWalletRightReserve, 0, 26)
	shopCreditsTab.Size = UDim2.fromOffset(138, layout.ShopTabHeight)
	shopRobuxTab.Size = UDim2.fromOffset(138, layout.ShopTabHeight)
	local shopCardsY = if layout.TouchMode then 114 else 94
	local shopCardsBottom = if layout.TouchMode then 152 else 132
	shopCards.Position = UDim2.fromOffset(12, shopCardsY)
	shopCards.Size = UDim2.new(1, -24, 1, -shopCardsBottom)
	premiumCards.Position = shopCards.Position
	premiumCards.Size = shopCards.Size
	shopTitleLabel.TextSize = layout.ShopTitleTextSize
	shopSubtitleLabel.TextSize = layout.ShopBodyTextSize
	shopWalletLabel.TextSize = layout.ShopActionTextSize
	shopFeedbackLabel.TextSize = layout.ShopBodyTextSize
	shopCreditsTab.TextSize = layout.ShopBodyTextSize
	shopRobuxTab.TextSize = layout.ShopBodyTextSize
	shopCardLayout.FillDirection = if layout.ShopCardsVertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
	shopCardLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	shopCardLayout.Padding = UDim.new(0, layout.ShopCardGap)
	shopCards.AutomaticCanvasSize = if layout.ShopCardsVertical then Enum.AutomaticSize.Y else Enum.AutomaticSize.X
	shopCards.ScrollingDirection = if layout.ShopCardsVertical then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X
	shopCards.CanvasSize = UDim2.fromOffset(0, 0)
	premiumCardLayout.FillDirection = if layout.ShopCardsVertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
	premiumCardLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	premiumCardLayout.Padding = UDim.new(0, layout.ShopCardGap)
	premiumCards.AutomaticCanvasSize = if layout.ShopCardsVertical then Enum.AutomaticSize.Y else Enum.AutomaticSize.X
	premiumCards.ScrollingDirection = if layout.ShopCardsVertical then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X
	premiumCards.CanvasSize = UDim2.fromOffset(0, 0)
	for _, widget in shopWidgets do
		widget.Card.Size = UDim2.fromOffset(layout.ShopCardWidth, layout.ShopCardHeight)
		widget.Name.TextSize = layout.ShopActionTextSize + 3
		widget.Description.TextSize = layout.ShopBodyTextSize
		widget.Stats.TextSize = layout.ShopBodyTextSize
		widget.Price.TextSize = layout.ShopActionTextSize
		widget.Status.TextSize = layout.ShopBodyTextSize
		widget.Action.TextSize = layout.ShopActionTextSize
		widget.Action.Size = UDim2.new(1, -20, 0, layout.ShopActionHeight)
	end
	for _, widget in premiumWidgets do
		widget.Card.Size = UDim2.fromOffset(
			layout.ShopCardWidth,
			layout.ShopCardHeight
		)
		widget.Name.TextSize = layout.ShopActionTextSize + 3
		widget.Description.TextSize = layout.ShopBodyTextSize
		widget.Benefit.TextSize = layout.ShopActionTextSize
		widget.Price.TextSize = layout.ShopActionTextSize
		widget.Status.TextSize = layout.ShopBodyTextSize
		widget.Action.TextSize = layout.ShopActionTextSize
		widget.Action.Size = UDim2.new(1, -20, 0, layout.ShopActionHeight)
	end
	for _, widget in developerProductUi.Widgets do
		widget.Card.Size = UDim2.fromOffset(
			layout.ShopCardWidth,
			layout.ShopCardHeight
		)
		widget.Name.TextSize = layout.ShopActionTextSize + 3
		widget.Description.TextSize = layout.ShopBodyTextSize
		widget.Benefit.TextSize = layout.ShopActionTextSize
		widget.Price.TextSize = layout.ShopActionTextSize
		widget.Status.TextSize = layout.ShopBodyTextSize
		widget.Action.TextSize = layout.ShopActionTextSize
		widget.Action.Size = UDim2.new(1, -20, 0, layout.ShopActionHeight)
	end
	shopPanel:SetAttribute("Compact", layout.VeryCompact or layout.Short)
	shopPanel:SetAttribute("CardsVertical", layout.ShopCardsVertical)
	shopPanel:SetAttribute("PanelWidth", layout.ShopPanelWidth)
	shopPanel:SetAttribute("PanelHeight", layout.ShopPanelHeight)
	shopPanel:SetAttribute("TouchMode", layout.TouchMode)
	loadoutRail:SetAttribute("Compact", layout.VeryCompact or layout.Short)
	loadoutRail:SetAttribute("Expanded", not layout.LoadoutCollapsed)
	loadoutRail:SetAttribute("CycleEnabled", layout.LoadoutCollapsed)
	reviveLabel.Size = UDim2.fromOffset(layout.RevivePromptWidth, layout.RevivePromptHeight)
	if layout.TouchMode then
		reviveLabel.AnchorPoint = Vector2.new(0, 1)
		reviveLabel.Position = UDim2.new(0, layout.BottomMargin, 1, -layout.RevivePromptBottomOffset)
	else
		reviveLabel.AnchorPoint = Vector2.zero
		reviveLabel.Position = UDim2.new(0.5, -layout.RevivePromptWidth / 2, 1, -145)
	end
	reviveLabel.TextSize = layout.RevivePromptTextSize
	debriefPanel.Size = UDim2.fromOffset(layout.DebriefPanelWidth, layout.DebriefPanelHeight)
	debriefPanel:SetAttribute("PanelWidth", layout.DebriefPanelWidth)
	debriefPanel:SetAttribute("PanelHeight", layout.DebriefPanelHeight)
	debriefPanel:SetAttribute("Compact", layout.DebriefBodyTextSize <= 11)
	local debriefY = layout.DebriefPadding
	local debriefWidthOffset = -layout.DebriefPadding * 2
	local function placeDebriefLabel(label, height, textSize)
		label.Position = UDim2.fromOffset(layout.DebriefPadding, debriefY)
		label.Size = UDim2.new(1, debriefWidthOffset, 0, height)
		label.TextSize = textSize
		debriefY += height + layout.DebriefGap
	end
	placeDebriefLabel(debriefTitle, layout.DebriefTitleHeight, layout.DebriefTitleTextSize)
	placeDebriefLabel(debriefOutcome, layout.DebriefOutcomeHeight, layout.DebriefBodyTextSize)
	placeDebriefLabel(debriefPersonal, layout.DebriefPersonalHeight, layout.DebriefBodyTextSize)
	placeDebriefLabel(debriefHeader, layout.DebriefHeaderHeight, layout.DebriefSmallTextSize)
	for _, row in debriefRows do
		placeDebriefLabel(row, layout.DebriefRowHeight, layout.DebriefBodyTextSize)
	end
	placeDebriefLabel(debriefFooter, layout.DebriefFooterHeight, layout.DebriefSmallTextSize)
	inputController:ApplyLayout(
		gui.AbsoluteSize.X,
		gui.AbsoluteSize.Y,
		layout.BottomVerticalInset + layout.BottomPanelHeight + layout.ShopOpenButtonHeight + 12
	)
	ammoLabel.Position = UDim2.fromOffset(if layout.VeryCompact or layout.Short then 8 else 10, layout.AmmoY)
	ammoLabel.Size = UDim2.new(1, if layout.VeryCompact or layout.Short then -16 else -20, 0, layout.AmmoHeight)
	ammoLabel.TextSize = layout.AmmoTextSize
	vehicleLabel.Position = UDim2.fromOffset(if layout.VeryCompact or layout.Short then 8 else 10, layout.VehicleY)
	vehicleLabel.Size = UDim2.new(1, if layout.VeryCompact or layout.Short then -16 else -20, 0, layout.VehicleHeight)
	vehicleLabel.TextSize = layout.VehicleTextSize
	abilityLabel.Position = UDim2.fromOffset(if layout.VeryCompact or layout.Short then 8 else 10, layout.AbilityY)
	abilityLabel.Size = UDim2.new(1, if layout.VeryCompact or layout.Short then -16 else -20, 0, layout.AbilityHeight)
	abilityLabel.TextSize = layout.AbilityTextSize
	controlLabel.Position = UDim2.fromOffset(if layout.VeryCompact or layout.Short then 8 else 10, layout.ControlY)
	controlLabel.Size = UDim2.new(1, if layout.VeryCompact or layout.Short then -16 else -20, 0, layout.ControlHeight)
	controlLabel.TextSize = layout.ControlTextSize

	if layout.VeryCompact or layout.Short then
		healthLabel.Position = UDim2.fromOffset(8, 4)
		healthLabel.Size = UDim2.new(0.54, -8, 0, 29)
		healthLabel.TextSize = 18
		walletLabel.Position = UDim2.new(0.54, 0, 0, 4)
		walletLabel.Size = UDim2.new(0.46, -8, 0, 29)
		walletLabel.TextSize = 11
		scoreLabel.Position = UDim2.fromOffset(8, 33)
		scoreLabel.Size = UDim2.new(1, -16, 0, 20)
		scoreLabel.TextSize = 11
	elseif layout.BottomCompact then
		healthLabel.Position = UDim2.fromOffset(10, 6)
		healthLabel.Size = UDim2.new(0.54, -10, 0, 31)
		healthLabel.TextSize = 20
		walletLabel.Position = UDim2.new(0.54, 0, 0, 6)
		walletLabel.Size = UDim2.new(0.46, -10, 0, 31)
		walletLabel.TextSize = 12
		scoreLabel.Position = UDim2.fromOffset(10, 38)
		scoreLabel.Size = UDim2.new(1, -20, 0, 22)
		scoreLabel.TextSize = 13
	else
		healthLabel.Position = UDim2.fromOffset(10, 7)
		healthLabel.Size = UDim2.new(0.54, -10, 0, 33)
		healthLabel.TextSize = 22
		walletLabel.Position = UDim2.new(0.54, 0, 0, 7)
		walletLabel.Size = UDim2.new(0.46, -10, 0, 33)
		walletLabel.TextSize = 14
		scoreLabel.Position = UDim2.fromOffset(10, 40)
		scoreLabel.Size = UDim2.new(1, -20, 0, 24)
		scoreLabel.TextSize = 14
	end
end

applyHudLayout()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyHudLayout)

local announcement = makeLabel(gui, "Announcement", UDim2.new(0.7, 0, 0, 64), UDim2.new(0.15, 0, 0.36, 0), "", 29)
announcement.BackgroundColor3 = Color3.fromRGB(8, 11, 17)
announcement.BackgroundTransparency = 1
announcement.TextTransparency = 1
announcement.TextWrapped = true
announcement.ZIndex = 8
addCorner(announcement, 10)

local crosshair = Instance.new("Frame")
crosshair.Name = "Crosshair"
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Position = UDim2.fromScale(0.5, 0.5)
crosshair.Size = UDim2.fromOffset(34, 34)
crosshair.BackgroundTransparency = 1
crosshair.Parent = gui
local crosshairScale = Instance.new("UIScale")
crosshairScale.Name = "AimScale"
crosshairScale.Scale = 1
crosshairScale.Parent = crosshair

local crosshairParts = {}
local crosshairBaseColor = Color3.fromRGB(245, 245, 245)
local crosshairSpecs = {
	{ UDim2.fromOffset(14, 2), UDim2.fromOffset(0, 16) },
	{ UDim2.fromOffset(14, 2), UDim2.fromOffset(20, 16) },
	{ UDim2.fromOffset(2, 14), UDim2.fromOffset(16, 0) },
	{ UDim2.fromOffset(2, 14), UDim2.fromOffset(16, 20) },
}
for index, spec in crosshairSpecs do
	local line = Instance.new("Frame")
	line.Name = "Line" .. index
	line.Size = spec[1]
	line.Position = spec[2]
	line.BackgroundColor3 = crosshairBaseColor
	line.BorderSizePixel = 0
	line.Parent = crosshair
	table.insert(crosshairParts, line)
end

local gunReticle = Instance.new("Frame")
gunReticle.Name = "JetGunReticle"
gunReticle.AnchorPoint = Vector2.new(0.5, 0.5)
gunReticle.Size = UDim2.fromOffset(20, 20)
gunReticle.BackgroundTransparency = 1
gunReticle.Visible = false
gunReticle.ZIndex = 7
gunReticle.Parent = gui
local reticleStroke = Instance.new("UIStroke")
local jetReticleColor = Color3.fromRGB(255, 184, 72)
reticleStroke.Color = jetReticleColor
reticleStroke.Thickness = 2
reticleStroke.Transparency = 0.08
reticleStroke.Parent = gunReticle
local reticleCorner = Instance.new("UICorner")
reticleCorner.CornerRadius = UDim.new(1, 0)
reticleCorner.Parent = gunReticle

local jetCockpitController = require(script.Parent:WaitForChild("JetCockpitController")).new(gui, player)

local currentHumanoid = nil
local currentVehicle = nil
local currentVehicleType = nil
local fireHeld = false
local aimHeld = false
local sprintRequested = false
local sprintSource = ""
local sprintRevision = 0
local touchSprintHeldSeconds = 0
local aimAlpha = 0
local aimRevision = 0
local lastLocalFireAt = 0
local lastAimSentAt = 0
local cameraYaw = 0
local cameraPitch = 0
local aimDirection = Vector3.new(0, 0, -1)
local announcementToken = 0
local shopOpen = false
local shopBusy = false
local shopMode = "CREDITS"
local premiumBusyPassKey: string? = nil
local premiumProductInfoStatus = {}
local premiumPriceInRobux = {}
for _, passKey in Config.Monetization.PassOrder do
	premiumProductInfoStatus[passKey] = "UNCONFIGURED"
end
local premiumPromptAttemptSerial = 0
local premiumExternalPromptCount = 0
local premiumExternalProductInfoQueryCount = 0
for _, productKey in Config.Monetization.ProductOrder do
	developerProductUi.InfoStatus[productKey] = "UNCONFIGURED"
end
local reviveTargetUserId = 0
local nextReviveScanAt = 0
local nextDebriefCountdownAt = 0
local DEFAULT_SHOP_FEEDBACK = "按 B 或点击外部关闭"
local shopFeedback = DEFAULT_SHOP_FEEDBACK
local rifleViewmodel = RifleViewmodel.new(Config.WeaponViewmodel, Config.InfantryAim)
inputController.InfantryCameraMode = Config.InfantryCamera.DefaultMode
inputController.InfantryCameraRevision = 0

inputController.InfantryViewmodelShouldEquip = function()
	return Config.InfantryCamera.Resolve(inputController.InfantryCameraMode).ShowViewmodel
		and gameState:GetAttribute("RoundPhase") == "Active"
		and currentVehicle == nil
		and currentHumanoid ~= nil
		and currentHumanoid.Health > 0
		and not shopOpen
		and player:GetAttribute("Downed") ~= true
end

inputController.SyncInfantryCameraTelemetry = function()
	local profile = Config.InfantryCamera.Resolve(inputController.InfantryCameraMode)
	gui:SetAttribute("InfantryCameraReady", true)
	gui:SetAttribute("InfantryCameraVersion", Config.InfantryCamera.Version)
	gui:SetAttribute("InfantryCameraMode", profile.Mode)
	gui:SetAttribute("InfantryCameraMinZoom", profile.MinZoomDistance)
	gui:SetAttribute("InfantryCameraMaxZoom", profile.MaxZoomDistance)
	gui:SetAttribute("InfantryCameraRevision", inputController.InfantryCameraRevision)
end

inputController.ApplyInfantryCameraMode = function()
	if currentVehicle ~= nil then
		return false
	end
	local profile = Config.InfantryCamera.Resolve(inputController.InfantryCameraMode)
	inputController.InfantryCameraMode = profile.Mode
	player.CameraMode = if profile.LockFirstPerson
		then Enum.CameraMode.LockFirstPerson
		else Enum.CameraMode.Classic
	if profile.LockFirstPerson then
		player.CameraMinZoomDistance = profile.MinZoomDistance
		player.CameraMaxZoomDistance = profile.MaxZoomDistance
	else
		player.CameraMaxZoomDistance = profile.MaxZoomDistance
		player.CameraMinZoomDistance = profile.MinZoomDistance
	end
	camera.CameraType = Enum.CameraType.Custom
	if currentHumanoid then
		camera.CameraSubject = currentHumanoid
	end
	rifleViewmodel:SetEquipped(inputController.InfantryViewmodelShouldEquip())
	inputController.SyncInfantryCameraTelemetry()
	return true
end

local function infantrySprintAllowed()
	return gameState:GetAttribute("RoundPhase") == "Active"
		and currentVehicle == nil
		and currentHumanoid ~= nil
		and currentHumanoid.Health > 0
		and not shopOpen
		and not aimHeld
		and player:GetAttribute("Downed") ~= true
		and player:GetAttribute("Reloading") ~= true
end

local function syncSprintTelemetry()
	gui:SetAttribute("SprintReady", true)
	gui:SetAttribute("SprintVersion", Config.InfantryMovement.Version)
	gui:SetAttribute("SprintRequested", sprintRequested)
	gui:SetAttribute("SprintInputSource", sprintSource)
	gui:SetAttribute("SprintTouchAuto", sprintSource == "TOUCH")
	gui:SetAttribute("SprintTouchHoldSeconds", touchSprintHeldSeconds)
	gui:SetAttribute("SprintRevision", sprintRevision)
end

local function setSprintRequested(requested, source)
	local nextValue = requested == true
	local nextSource = if nextValue then (source or "INPUT") else ""
	if sprintRequested == nextValue and sprintSource == nextSource then
		return
	end
	sprintRequested = nextValue
	sprintSource = nextSource
	sprintRevision += 1
	remotes.MovementStateRequest:FireServer(nextValue)
	syncSprintTelemetry()
end

local function infantryAimAllowed()
	return Config.InfantryAim.IsAllowed(
		gameState:GetAttribute("RoundPhase") == "Active",
		currentVehicle == nil,
		currentHumanoid ~= nil and currentHumanoid.Health > 0,
		shopOpen,
		player:GetAttribute("Downed") == true,
		player:GetAttribute("Reloading") == true
	)
end

local function syncAimTelemetry(active)
	local fieldOfView = Config.InfantryAim.ResolveFieldOfView(aimAlpha)
	gui:SetAttribute("AimReady", true)
	gui:SetAttribute("AimVersion", Config.InfantryAim.Version)
	gui:SetAttribute("AimRequested", aimHeld)
	gui:SetAttribute("AimActive", active == true)
	gui:SetAttribute("AimAlpha", aimAlpha)
	gui:SetAttribute("AimFieldOfView", fieldOfView)
	gui:SetAttribute("AimProfileId", rifleViewmodel:GetProfileId())
	gui:SetAttribute("AimRevision", aimRevision)
	crosshair:SetAttribute("AimAlpha", aimAlpha)
	crosshair:SetAttribute("AimActive", active == true)
end

local function setAimHeld(held)
	local nextValue = held == true
	if nextValue then
		setSprintRequested(false, "AIM")
	end
	if aimHeld ~= nextValue then
		aimHeld = nextValue
		aimRevision += 1
	end
	local active = aimHeld and infantryAimAllowed()
	rifleViewmodel:SetAiming(active)
	syncAimTelemetry(active)
end

local function updateAimPresentation(deltaTime)
	local active = aimHeld and infantryAimAllowed()
	local target = Config.InfantryAim.TargetAlpha(aimHeld, active)
	aimAlpha = Config.InfantryAim.StepAlpha(aimAlpha, target, deltaTime)
	rifleViewmodel:SetAiming(active)
	local presentation = Config.InfantryAim.ResolveCrosshair(aimAlpha)
	crosshairScale.Scale = presentation.Scale
	for _, line in crosshairParts do
		line.BackgroundTransparency = presentation.Transparency
	end
	if currentVehicle == nil then
		camera.FieldOfView = Config.InfantryAim.ResolveFieldOfView(aimAlpha)
	end
	syncAimTelemetry(active)
end

syncAimTelemetry(false)
syncSprintTelemetry()
inputController.SyncInfantryCameraTelemetry()

local function refreshInputContext()
	local contextId
	if gameState:GetAttribute("RoundPhase") ~= "Active" or shopOpen then
		contextId = "MENU"
	elseif currentVehicleType == "Tank" then
		contextId = "VEHICLE_TANK"
	elseif currentVehicleType == "Jet" then
		contextId = "VEHICLE_JET"
	elseif player:GetAttribute("Downed") == true then
		contextId = "DOWNED"
	else
		contextId = "INFANTRY"
	end
	inputController:SetContext(contextId)
end

local function loadoutForId(loadoutId)
	return if typeof(loadoutId) == "string" then Config.LoadoutById[loadoutId] else nil
end

local function activeLoadout()
	return loadoutForId(player:GetAttribute("ActiveLoadoutId")) or Config.LoadoutById[Config.DefaultLoadoutId]
end

local function teamColor(teamId)
	local data = Config.TeamById[teamId]
	return data and data.Color or Color3.fromRGB(160, 165, 175)
end

local function updatePremiumTheme()
	local pass = activePremiumPass()
	local palette = pass and (PREMIUM_PALETTES[pass.ThemeKey] or PREMIUM_PALETTES.GOLD) or nil
	local active = pass ~= nil and palette ~= nil
	gui:SetAttribute("SupporterTheme", pass ~= nil and pass.Key == "FRONTLINE_SUPPORTER")
	gui:SetAttribute("PremiumThemeActive", active)
	gui:SetAttribute("PremiumPassKey", if pass then pass.Key else "")
	gui:SetAttribute("PremiumThemeKey", if pass then pass.ThemeKey else "NONE")
	supporterHudBadge.Visible = active and titleLabel.Visible
	supporterHudBadge.Text = if pass
		then if gameState:GetAttribute("RoundPhase") == "Victory" then pass.BadgeText .. " · WIN" else pass.BadgeText
		else ""
	supporterHudBadge.BackgroundColor3 = if palette then palette.HudBackground else Color3.fromRGB(65, 45, 15)
	supporterHudBadge.TextColor3 = if palette then palette.HudText else Color3.fromRGB(255, 219, 119)
	crosshairBaseColor = if palette then palette.Crosshair else Color3.fromRGB(245, 245, 245)
	for _, line in crosshairParts do
		line.BackgroundColor3 = crosshairBaseColor
	end
	shopAccent.BackgroundColor3 = if palette then palette.Accent else Color3.fromRGB(224, 166, 58)
	shopOpenButton.BackgroundColor3 = if palette then palette.Button else Color3.fromRGB(92, 66, 24)
end

local function updateTeam()
	local teamId = player:GetAttribute("FactionId")
	local data = Config.TeamById[teamId]
	if data then
		teamLabel.Text = data.Name
		teamLabel.TextColor3 = data.Color
	else
		teamLabel.Text = "正在分配军团"
		teamLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
	end
end

local function updateSquad()
	local squadKey = player:GetAttribute("SquadKey")
	local slot = math.max(0, math.floor(tonumber(player:GetAttribute("SquadSlot")) or 0))
	local leader = player:GetAttribute("SquadLeader") == true
	if typeof(squadKey) == "string" and squadKey ~= "" then
		squadLabel.Text = string.format("%s%s · SLOT %d", if leader then "★ " else "", squadKey, slot)
	else
		squadLabel.Text = "小队分配中"
	end
end

local function updateSquadDeploy()
	updateSquad()
	local squadKey = player:GetAttribute("SquadKey")
	if typeof(squadKey) ~= "string" or squadKey == "" then return end
	local slot = math.max(0, math.floor(tonumber(player:GetAttribute("SquadSlot")) or 0))
	local leader = player:GetAttribute("SquadLeader") == true
	local targetUserId = tonumber(player:GetAttribute("SquadDeployTargetUserId")) or 0
	local target = if targetUserId ~= 0 then Players:GetPlayerByUserId(targetUserId) else nil
	local status = tostring(player:GetAttribute("SquadDeployStatus") or "BASE")
	local deployKey = Config.InputActions.GetBindingLabel(inputController:GetMode(), "SQUAD_DEPLOY")
	local deployPrefix = if inputController:GetMode() == "TOUCH" then "部署→" else deployKey .. "→"
	local deployText = if target then deployPrefix .. target.DisplayName else if status == "BASE" or string.find(status, "FALLBACK", 1, true) then deployPrefix .. "BASE" else deployPrefix .. status
	squadLabel.Text = string.format("%s%s · %d · %s", if leader then "★ " else "", squadKey, slot, deployText)
end

local function cycleSquadDeployTarget()
	local squadKey = player:GetAttribute("SquadKey")
	if typeof(squadKey) ~= "string" or squadKey == "" then return end
	local candidates = {}
	for _, candidate in Players:GetPlayers() do
		local character = candidate.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if candidate ~= player
			and candidate:GetAttribute("SquadKey") == squadKey
			and candidate:GetAttribute("Downed") ~= true
			and humanoid and humanoid.Health > 0 and not humanoid.SeatPart
		then
			table.insert(candidates, candidate)
		end
	end
	table.sort(candidates, function(left, right) return left.UserId < right.UserId end)
	local current = tonumber(player:GetAttribute("SquadDeployTargetUserId")) or 0
	local nextTarget = nil
	if current == 0 then
		nextTarget = candidates[1]
	else
		for index, candidate in candidates do
			if candidate.UserId == current then nextTarget = candidates[index + 1] break end
		end
	end
	remotes.SquadDeployRequest:FireServer({ TargetUserId = if nextTarget then nextTarget.UserId else 0 })
end

local function formatCompactNumber(value)
	local amount = math.max(0, math.floor(tonumber(value) or 0))
	if amount >= 1000000 then
		return string.format("%.1fM", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("%.1fK", amount / 1000)
	end
	return tostring(amount)
end

local function updateDebriefCountdown()
	if not debriefOverlay.Visible then
		return
	end
	local remaining = Config.RoundDebrief.SecondsRemaining(
		roundDebriefState:GetAttribute("VictoryEndsAt"),
		workspace:GetServerTimeNow()
	)
	debriefFooter.Text = if remaining > 0 then string.format("下一回合将在 %d 秒后开始", remaining) else "下一回合正在准备"
	debriefOverlay:SetAttribute("CountdownSeconds", remaining)
	debriefOverlay:SetAttribute("FooterTextFits", debriefFooter.TextFits)
end

local function updateRoundDebrief()
	local phase = gameState:GetAttribute("RoundPhase")
	local active = (phase == "Victory" or phase == "Draw")
		and roundDebriefState:GetAttribute("Active") == true
	debriefOverlay.Visible = active
	debriefOverlay:SetAttribute("Visible", active)
	debriefOverlay:SetAttribute("Revision", roundDebriefState:GetAttribute("Revision") or 0)
	if not active then
		debriefOverlay:SetAttribute("Outcome", "HIDDEN")
		debriefOverlay:SetAttribute("RoundNumber", roundDebriefState:GetAttribute("RoundNumber") or 0)
		debriefOverlay:SetAttribute("WinnerTeamId", roundDebriefState:GetAttribute("WinnerTeamId") or 0)
		debriefOverlay:SetAttribute("PlayerCount", roundDebriefState:GetAttribute("PlayerCount") or 0)
		debriefOverlay:SetAttribute("TopCount", roundDebriefState:GetAttribute("TopCount") or 0)
		debriefOverlay:SetAttribute("LocalRank", 0)
		debriefOverlay:SetAttribute("LocalRoundScore", 0)
		debriefOverlay:SetAttribute("CountdownSeconds", 0)
		for _, row in debriefRows do
			row.Visible = false
		end
		if phase == "Active" then
			shopOpenButton.Visible = currentVehicle == nil
			loadoutRail.Visible = not shopOpen and currentVehicle == nil
			crosshair.Visible = not shopOpen and currentVehicleType ~= "Jet"
		end
		return
	end

	fireHeld = false
	shopOpenButton.Visible = false
	loadoutRail.Visible = false
	crosshair.Visible = false
	gunReticle.Visible = false
	rifleViewmodel:SetEquipped(false)
	local roundNumber = math.max(1, math.floor(tonumber(roundDebriefState:GetAttribute("RoundNumber")) or 1))
	local winnerTeamId = math.max(0, math.floor(tonumber(roundDebriefState:GetAttribute("WinnerTeamId")) or 0))
	local winnerTeam = Config.TeamById[winnerTeamId]
	local localTeamId = player:GetAttribute("FactionId")
	local outcome = Config.RoundDebrief.Outcome(winnerTeamId, localTeamId)
	debriefTitle.Text = if outcome == "VICTORY"
		then "胜利"
		else if outcome == "DEFEAT" then "战败" else if outcome == "DRAW" then "平局" else "回合结束"
	debriefTitle.TextColor3 = if outcome == "VICTORY"
		then Color3.fromRGB(255, 216, 104)
		else if outcome == "DRAW" then Color3.fromRGB(190, 201, 218) else Color3.fromRGB(222, 226, 234)
	debriefOutcome.Text = if outcome == "DRAW"
		then string.format("ROUND %d · 时间耗尽，无军团控制全部基地", roundNumber)
		else string.format("ROUND %d · %s控制全部基地", roundNumber, winnerTeam and winnerTeam.Name or "未知军团")
	debriefOutcome.TextColor3 = if outcome == "DRAW" then Color3.fromRGB(190, 201, 218) else teamColor(winnerTeamId)

	local localEntryName = Config.RoundDebrief.EntryName(player.UserId)
	local localEntry = if localEntryName then roundDebriefState:FindFirstChild(localEntryName) else nil
	local localRank = 0
	local localRoundScore = 0
	if localEntry and localEntry:IsA("Folder") then
		localRank = math.max(0, math.floor(tonumber(localEntry:GetAttribute("Rank")) or 0))
		localRoundScore = math.max(0, math.floor(tonumber(localEntry:GetAttribute("RoundScore")) or 0))
		local kills = math.max(0, math.floor(tonumber(localEntry:GetAttribute("Kills")) or 0))
		local deaths = math.max(0, math.floor(tonumber(localEntry:GetAttribute("Deaths")) or 0))
		local credits = math.max(0, math.floor(tonumber(localEntry:GetAttribute("Credits")) or 0))
		debriefPersonal.Text = string.format("本轮功勋 %d · 排名 #%d\n会话 K%d/D%d · Credits %d", localRoundScore, localRank, kills, deaths, credits)
	else
		debriefPersonal.Text = "本轮观战 · 未参与排名"
	end

	local leaders = {}
	for _, child in roundDebriefState:GetChildren() do
		if child:IsA("Folder") and child:GetAttribute("Top") == true then
			table.insert(leaders, child)
		end
	end
	table.sort(leaders, function(left, right)
		return (tonumber(left:GetAttribute("Rank")) or math.huge) < (tonumber(right:GetAttribute("Rank")) or math.huge)
	end)
	for index, row in debriefRows do
		local entry = leaders[index]
		row.Visible = entry ~= nil
		if entry then
			local rank = math.max(0, math.floor(tonumber(entry:GetAttribute("Rank")) or 0))
			local entryUserId = math.max(0, math.floor(tonumber(entry:GetAttribute("UserId")) or 0))
			local entryTeamId = math.max(0, math.floor(tonumber(entry:GetAttribute("TeamId")) or 0))
			local score = math.max(0, math.floor(tonumber(entry:GetAttribute("RoundScore")) or 0))
			local displayName = tostring(entry:GetAttribute("DisplayName") or entry:GetAttribute("UserName") or "Player")
			row.Text = string.format("  #%d  %s   ·   %d 功勋", rank, displayName, score)
			row.TextColor3 = if entryUserId == player.UserId then Color3.fromRGB(255, 226, 139) else Color3.fromRGB(239, 242, 247)
			row.BackgroundColor3 = teamColor(entryTeamId)
			row:SetAttribute("Rank", rank)
			row:SetAttribute("UserId", entryUserId)
			row:SetAttribute("TeamId", entryTeamId)
			row:SetAttribute("RoundScore", score)
		else
			row.Text = ""
			row:SetAttribute("Rank", 0)
			row:SetAttribute("UserId", 0)
			row:SetAttribute("TeamId", 0)
			row:SetAttribute("RoundScore", 0)
		end
	end

	debriefOverlay:SetAttribute("RoundNumber", roundNumber)
	debriefOverlay:SetAttribute("WinnerTeamId", winnerTeamId)
	debriefOverlay:SetAttribute("Outcome", outcome)
	debriefOverlay:SetAttribute("PlayerCount", roundDebriefState:GetAttribute("PlayerCount") or 0)
	debriefOverlay:SetAttribute("TopCount", roundDebriefState:GetAttribute("TopCount") or 0)
	debriefOverlay:SetAttribute("LocalRank", localRank)
	debriefOverlay:SetAttribute("LocalRoundScore", localRoundScore)
	updateDebriefCountdown()
	local revision = roundDebriefState:GetAttribute("Revision") or 0
	task.defer(function()
		if debriefOverlay.Visible and roundDebriefState:GetAttribute("Revision") == revision then
			local textFits = debriefTitle.TextFits and debriefOutcome.TextFits and debriefPersonal.TextFits and debriefFooter.TextFits
			for _, row in debriefRows do
				textFits = textFits and (not row.Visible or row.TextFits)
			end
			debriefOverlay:SetAttribute("TextFits", textFits)
		end
	end)
end

local function updateScore()
	local roundScore = math.max(0, math.floor(tonumber(player:GetAttribute("RoundScore")) or 0))
	local sessionScore = math.max(0, math.floor(tonumber(player:GetAttribute("SessionScore")) or 0))
	local credits = math.max(0, math.floor(tonumber(player:GetAttribute("Credits")) or 0))
	local kills = math.max(0, math.floor(tonumber(player:GetAttribute("Kills")) or 0))
	local deaths = math.max(0, math.floor(tonumber(player:GetAttribute("Deaths")) or 0))
	local salaryStatus = player:GetAttribute("SalaryStatus")
	if salaryStatus ~= "EARNING" and salaryStatus ~= "AFK" and salaryStatus ~= "ROUND_PAUSED" then
		salaryStatus = "AFK"
	end
	local salaryRemaining = math.max(0, math.ceil(tonumber(player:GetAttribute("SalaryRemaining")) or 0))
	local salaryRequired = math.max(0, math.ceil(tonumber(player:GetAttribute("SalaryRequired")) or 0))
	local salaryActivitySource = player:GetAttribute("SalaryActivitySource")
	if not Config.Economy.IsTrustedActivitySource(salaryActivitySource) then
		salaryActivitySource = "NONE"
	end
	local salaryActivitySerial = math.max(0, math.floor(tonumber(player:GetAttribute("SalaryActivitySerial")) or 0))
	local salaryGraceRemaining = math.max(0, math.ceil(tonumber(player:GetAttribute("SalaryGraceRemaining")) or 0))
	local reserveStatus = player:GetAttribute("ReserveStipendStatus")
	if reserveStatus ~= "EARNING" and reserveStatus ~= "CAPPED" and reserveStatus ~= "RESPAWNING" and reserveStatus ~= "ROUND_PAUSED" then
		reserveStatus = "ROUND_PAUSED"
	end
	local reserveRemaining = math.max(0, math.ceil(tonumber(player:GetAttribute("ReserveStipendRemaining")) or 0))
	local reserveCount = math.max(0, math.floor(tonumber(player:GetAttribute("ReserveStipendRoundCount")) or 0))
	local reserveCap = math.max(0, math.floor(tonumber(player:GetAttribute("ReserveStipendRoundCap")) or 0))
	local compact = statusPanel:GetAttribute("EconomyCompact") == true

	scoreLabel.Text = if compact
		then string.format("功%d · K%d/D%d", roundScore, kills, deaths)
		else string.format("功勋 %d · K%d/D%d", roundScore, kills, deaths)
	local salaryText = if salaryStatus == "EARNING"
		then (if compact then "勤" else "活跃 ") .. tostring(salaryRemaining) .. "s"
		else if reserveStatus == "EARNING"
			then (if compact then "备" else "后备 ") .. tostring(reserveRemaining) .. "s"
		else if reserveStatus == "CAPPED"
			then (if compact then "备" else "后备 ") .. tostring(reserveCount) .. "/" .. tostring(reserveCap)
		else if salaryStatus == "AFK" then "等待" else "暂停"
	walletLabel.Text = string.format("C%s%s%s", formatCompactNumber(credits), if compact then "·" else " · ", salaryText)
	walletLabel.TextColor3 = if salaryStatus == "EARNING"
		then Color3.fromRGB(105, 225, 145)
		else if reserveStatus == "EARNING" then Color3.fromRGB(232, 194, 81)
		else if reserveStatus == "CAPPED" then Color3.fromRGB(150, 190, 236) else Color3.fromRGB(160, 168, 180)

	statusPanel:SetAttribute("EconomyReady", player:GetAttribute("EconomyReady") == true)
	statusPanel:SetAttribute("RoundScore", roundScore)
	statusPanel:SetAttribute("SessionScore", sessionScore)
	statusPanel:SetAttribute("Credits", credits)
	statusPanel:SetAttribute("Kills", kills)
	statusPanel:SetAttribute("Deaths", deaths)
	statusPanel:SetAttribute("SalaryStatus", salaryStatus)
	statusPanel:SetAttribute("SalaryRemaining", salaryRemaining)
	statusPanel:SetAttribute("SalaryRequired", salaryRequired)
	statusPanel:SetAttribute("SalaryActivitySource", salaryActivitySource)
	statusPanel:SetAttribute("SalaryActivitySerial", salaryActivitySerial)
	statusPanel:SetAttribute("SalaryGraceRemaining", salaryGraceRemaining)
	statusPanel:SetAttribute("SalaryTrustedRequired", player:GetAttribute("SalaryTrustedRequired") == true)
	statusPanel:SetAttribute("ReserveStipendStatus", reserveStatus)
	statusPanel:SetAttribute("ReserveStipendRemaining", reserveRemaining)
	statusPanel:SetAttribute("ReserveStipendRoundCount", reserveCount)
	statusPanel:SetAttribute("ReserveStipendRoundCap", reserveCap)
end

local function updatePersistenceWarning()
	local status = player:GetAttribute("PersistenceStatus") or "LOADING"
	local errorCode = player:GetAttribute("LastPersistenceError") or ""
	local visible = false
	local text = ""
	local background = Color3.fromRGB(107, 37, 33)
	local foreground = Color3.fromRGB(255, 230, 218)

	if status == "LOCK_LOST" then
		visible = true
		text = "存档会话保护已失效：本局后续进度不会保存"
	elseif status == "SAVE_RETRY" then
		visible = true
		text = "存档保存失败：服务器将在后台继续重试"
		background = Color3.fromRGB(104, 67, 22)
		foreground = Color3.fromRGB(255, 232, 174)
	elseif status == "INCOMPATIBLE" then
		visible = true
		text = "档案版本不兼容：本局进度不会保存"
	elseif status == "SESSION_CONFLICT" then
		visible = true
		text = "档案已在另一台服务器中使用"
	elseif status == "SESSION_ONLY" or errorCode == "LOCK_UNAVAILABLE" then
		visible = true
		text = "存档服务暂不可用：本局进度不会保存"
	end

	persistenceWarning.Text = text
	persistenceWarning.BackgroundColor3 = background
	persistenceWarning.TextColor3 = foreground
	persistenceWarning.Visible = visible
	persistenceWarning:SetAttribute("Status", status)
	persistenceWarning:SetAttribute("ErrorCode", errorCode)
	gui:SetAttribute("PersistenceWarningVisible", visible)
end

local function updateShop()
	local credits = math.max(0, math.floor(tonumber(player:GetAttribute("Credits")) or 0))
	local persistenceReady = player:GetAttribute("PersistenceReady") == true
	local persistenceStatus = player:GetAttribute("PersistenceStatus") or "LOADING"
	local persistenceDurable = persistenceReady and persistenceStatus == "READY"
	local persistenceCloudVerified = player:GetAttribute("PersistenceCloudVerified") == true
	local persistenceCloudHealthCode = player:GetAttribute("PersistenceCloudHealthCode")
		or gameState:GetAttribute("PersistenceCloudHealthCode")
		or "PERSISTENCE_CLOUD_UNAVAILABLE"
	local shopReady = player:GetAttribute("ShopReady") == true and persistenceReady
	local monetizationReady = player:GetAttribute("MonetizationReady") == true
	local premiumConfiguredCount = 0
	local premiumOwnedCount = 0
	for _, passKey in Config.Monetization.PassOrder do
		local pass = Config.Monetization.Passes[passKey]
		if player:GetAttribute("PassConfigured_" .. passKey) == true
			and Config.Monetization.IsValidPassId(pass.PassId)
		then
			premiumConfiguredCount += 1
		end
		if player:GetAttribute("OwnsPass_" .. passKey) == true then
			premiumOwnedCount += 1
		end
	end
	local monetizationEnabled = Config.Monetization.IsCosmeticCatalogReady()
		and premiumConfiguredCount == #Config.Monetization.PassOrder
		and gameState:GetAttribute("MonetizationEnabled") == true
	local developerProductTotal, developerProductConfiguredCount = Config.Monetization.CountConfiguredProducts()
	local developerProductsEnabled = Config.Monetization.IsProductCatalogReady()
		and developerProductConfiguredCount == developerProductTotal
		and gameState:GetAttribute("DeveloperProductsEnabled") == true
		and persistenceCloudVerified
	local equippedArmorId = player:GetAttribute("EquippedArmorId")
	local activeArmorId = player:GetAttribute("ActiveArmorId")
	local equippedTacticalId = player:GetAttribute("EquippedTacticalId")
	local activeTacticalId = player:GetAttribute("ActiveTacticalId")
	local equippedVehicleId = player:GetAttribute("EquippedVehicleId")
	local creditsSelected = shopMode == "CREDITS"
	shopCards.Visible = creditsSelected
	premiumCards.Visible = not creditsSelected
	shopCreditsTab.BackgroundColor3 = if creditsSelected then Color3.fromRGB(92, 66, 24) else Color3.fromRGB(43, 49, 60)
	shopCreditsTab.TextColor3 = if creditsSelected then Color3.fromRGB(255, 222, 135) else Color3.fromRGB(174, 183, 199)
	shopRobuxTab.BackgroundColor3 = if creditsSelected then Color3.fromRGB(43, 49, 60) else Color3.fromRGB(92, 66, 24)
	shopRobuxTab.TextColor3 = if creditsSelected then Color3.fromRGB(174, 183, 199) else Color3.fromRGB(255, 222, 135)
	shopTitleLabel.Text = if creditsSelected then "前线军需 · CREDITS" else "战地支持 · ROBUX"
	shopSubtitleLabel.Text = if creditsSelected
		then "战斗收入购买 · 装备将在下次出生生效"
		else "Credits 充值与永久外观 · 价格由 Roblox 显示"
	shopWalletLabel.Text = if creditsSelected
		then "可用 C" .. formatCompactNumber(credits)
		else "余额 C" .. formatCompactNumber(credits)
	local inputMode = inputController:GetMode()
	local defaultFeedback = if inputMode == "TOUCH"
		then "点击外部或 × 关闭"
		else if inputMode == "GAMEPAD" then "方向键选择 · A 确认 · B 关闭" else DEFAULT_SHOP_FEEDBACK
	shopFeedbackLabel.Text = if shopFeedback == DEFAULT_SHOP_FEEDBACK then defaultFeedback else shopFeedback
	local shopBinding = Config.InputActions.GetBindingLabel(inputMode, "SHOP_OPEN")
	shopOpenButton.Text = if inputMode == "TOUCH" then "军需商店" else "军需商店  " .. shopBinding
	shopOpenButton:SetAttribute("Credits", credits)
	shopOpenButton:SetAttribute("Ready", shopReady)
	shopOpenButton:SetAttribute("Open", shopOpen)
	shopPanel:SetAttribute("Ready", shopReady)
	shopPanel:SetAttribute("PersistenceReady", persistenceReady)
	shopPanel:SetAttribute("PersistenceStatus", persistenceStatus)
	shopPanel:SetAttribute("PersistenceDurable", persistenceDurable)
	shopPanel:SetAttribute("PersistenceMode", player:GetAttribute("PersistenceMode") or "")
	shopPanel:SetAttribute("PersistenceCloudVerified", persistenceCloudVerified)
	shopPanel:SetAttribute("PersistenceCloudHealthCode", persistenceCloudHealthCode)
	shopPanel:SetAttribute("Open", shopOpen)
	shopPanel:SetAttribute("Busy", shopBusy)
	shopPanel:SetAttribute("Credits", credits)
	shopPanel:SetAttribute("EquippedArmorId", equippedArmorId or "")
	shopPanel:SetAttribute("ActiveArmorId", activeArmorId or "")
	shopPanel:SetAttribute("EquippedTacticalId", equippedTacticalId or "")
	shopPanel:SetAttribute("ActiveTacticalId", activeTacticalId or "")
	shopPanel:SetAttribute("EquippedVehicleId", equippedVehicleId or "")
	shopPanel:SetAttribute("Feedback", shopFeedback)
	shopPanel:SetAttribute("Mode", shopMode)
	shopPanel:SetAttribute("MonetizationReady", monetizationReady)
	shopPanel:SetAttribute("MonetizationEnabled", monetizationEnabled)
	shopPanel:SetAttribute("MonetizationCatalogStatus", gameState:GetAttribute("MonetizationCatalogStatus") or "MISSING_IDS")
	shopPanel:SetAttribute(
		"MarketplacePassCatalogAuditCode",
		gameState:GetAttribute("MarketplacePassCatalogAuditCode") or "CATALOG_AUDIT_UNCONFIGURED"
	)
	shopPanel:SetAttribute("PremiumPromptAttemptSerial", premiumPromptAttemptSerial)
	shopPanel:SetAttribute("PremiumExternalPromptCount", premiumExternalPromptCount)
	shopPanel:SetAttribute("PremiumExternalProductInfoQueryCount", premiumExternalProductInfoQueryCount)
	shopPanel:SetAttribute("DeveloperProductsEnabled", developerProductsEnabled)
	shopPanel:SetAttribute(
		"DeveloperProductCatalogStatus",
		gameState:GetAttribute("MonetizationProductCatalogStatus") or "MISSING_IDS"
	)
	shopPanel:SetAttribute(
		"MarketplaceProductCatalogAuditCode",
		gameState:GetAttribute("MarketplaceProductCatalogAuditCode") or "CATALOG_AUDIT_UNCONFIGURED"
	)
	shopPanel:SetAttribute(
		"MarketplaceDeveloperProductUniverseCatalogVerified",
		gameState:GetAttribute("MarketplaceDeveloperProductUniverseCatalogVerified") == true
	)
	shopPanel:SetAttribute(
		"MarketplaceReceiptPersistenceCloudReady",
		gameState:GetAttribute("MarketplaceReceiptPersistenceCloudReady") == true
	)
	shopPanel:SetAttribute(
		"MarketplaceReceiptPersistenceCloudCode",
		gameState:GetAttribute("MarketplaceReceiptPersistenceCloudCode") or "PERSISTENCE_CLOUD_UNAVAILABLE"
	)
	shopPanel:SetAttribute("DeveloperProductConfiguredCount", developerProductConfiguredCount)
	shopPanel:SetAttribute("DeveloperProductBusyKey", developerProductUi.BusyKey or "")
	shopPanel:SetAttribute("DeveloperProductPromptAttemptSerial", developerProductUi.PromptAttemptSerial)
	shopPanel:SetAttribute("DeveloperProductExternalPromptCount", developerProductUi.ExternalPromptCount)
	shopPanel:SetAttribute("DeveloperProductExternalInfoQueryCount", developerProductUi.ExternalInfoQueryCount)

	local allTextFits = shopTitleLabel.TextFits and shopSubtitleLabel.TextFits and shopWalletLabel.TextFits
	for itemId, widget in shopWidgets do
		local item = widget.Item
		local owned = player:GetAttribute("Owns_" .. itemId) == true
		local equipped = if item.Slot == "Armor"
			then equippedArmorId == itemId
			else if item.Slot == "Tactical" then equippedTacticalId == itemId else false
		local active = if item.Slot == "Armor"
			then activeArmorId == itemId
			else if item.Slot == "Tactical" then activeTacticalId == itemId else false
		local unlockOnly = item.Equipable == false
		local deploymentLimit = if item.Slot == "Vehicle"
			then tonumber(player:GetAttribute("VehicleDeploymentLimit_" .. item.VehicleType)) or 0
			else 0
		local deploymentsUsed = if item.Slot == "Vehicle"
			then tonumber(player:GetAttribute("VehicleDeploymentsUsed_" .. item.VehicleType)) or 0
			else 0
		local deploymentsRemaining = if item.Slot == "Vehicle"
			then tonumber(player:GetAttribute("VehicleDeploymentsRemaining_" .. item.VehicleType)) or 0
			else 0
		widget.Card:SetAttribute("ItemId", itemId)
		widget.Card:SetAttribute("Owned", owned)
		widget.Card:SetAttribute("Equipped", equipped)
		widget.Card:SetAttribute("ActiveArmor", active)
		widget.Card:SetAttribute("AccessUnlocked", unlockOnly and owned)
		widget.Card:SetAttribute("VehicleType", item.VehicleType or "")
		widget.Card:SetAttribute("LoadoutId", item.LoadoutId or "")
		widget.Card:SetAttribute("Cost", item.Cost)
		widget.Card:SetAttribute("DeploymentLimit", deploymentLimit)
		widget.Card:SetAttribute("DeploymentsUsed", deploymentsUsed)
		widget.Card:SetAttribute("DeploymentsRemaining", deploymentsRemaining)
		widget.Card:SetAttribute("DeploymentAvailable", owned and deploymentsRemaining > 0)

		if item.Slot == "Vehicle" and owned then
			widget.Status.Text = if deploymentsRemaining > 0
				then string.format("DEPLOY %d/%d", deploymentsRemaining, deploymentLimit)
				else "ROUND LIMIT"
			widget.Status.TextColor3 = if deploymentsRemaining > 0
				then Color3.fromRGB(109, 225, 150)
				else Color3.fromRGB(238, 116, 103)
			widget.Stroke.Color = if deploymentsRemaining > 0
				then Color3.fromRGB(103, 207, 143)
				else Color3.fromRGB(201, 88, 78)
			widget.Stroke.Transparency = 0.12
		elseif unlockOnly and owned then
			widget.Status.Text = "已解锁"
			widget.Status.TextColor3 = Color3.fromRGB(109, 225, 150)
			widget.Stroke.Color = Color3.fromRGB(103, 207, 143)
			widget.Stroke.Transparency = 0.12
		elseif active then
			widget.Status.Text = "当前生效"
			widget.Status.TextColor3 = Color3.fromRGB(109, 225, 150)
			widget.Stroke.Color = Color3.fromRGB(103, 207, 143)
			widget.Stroke.Transparency = 0.12
		elseif equipped then
			widget.Status.Text = "下次出生"
			widget.Status.TextColor3 = Color3.fromRGB(255, 207, 92)
			widget.Stroke.Color = Color3.fromRGB(224, 166, 58)
			widget.Stroke.Transparency = 0.1
		elseif owned then
			widget.Status.Text = "已拥有"
			widget.Status.TextColor3 = Color3.fromRGB(150, 190, 236)
			widget.Stroke.Color = Color3.fromRGB(92, 126, 166)
			widget.Stroke.Transparency = 0.3
		else
			widget.Status.Text = "未拥有"
			widget.Status.TextColor3 = Color3.fromRGB(144, 155, 174)
			widget.Stroke.Color = Color3.fromRGB(92, 103, 122)
			widget.Stroke.Transparency = 0.48
		end

		local action = "NONE"
		local enabled = false
		if shopBusy then
			widget.Action.Text = "处理中…"
		elseif not shopReady then
			widget.Action.Text = "同步中…"
		elseif not owned then
			if credits >= item.Cost then
				widget.Action.Text = "购买  C" .. tostring(item.Cost)
				action = "Purchase"
				enabled = true
			else
				widget.Action.Text = "还差 C" .. tostring(item.Cost - credits)
			end
		elseif unlockOnly then
			widget.Action.Text = "已解锁"
		elseif not equipped then
			widget.Action.Text = "装备"
			action = "Equip"
			enabled = true
		else
			widget.Action.Text = "已选择"
		end
		widget.Action.Active = enabled
		widget.Action:SetAttribute("Enabled", enabled)
		widget.Action:SetAttribute("Action", action)
		widget.Action.BackgroundColor3 = if enabled then Color3.fromRGB(92, 66, 24) else Color3.fromRGB(48, 53, 63)
		widget.Action.TextColor3 = if enabled then Color3.fromRGB(255, 222, 135) else Color3.fromRGB(145, 153, 166)
		allTextFits = allTextFits
			and widget.Name.TextFits
			and widget.Stats.TextFits
			and widget.Price.TextFits
			and widget.Status.TextFits
			and widget.Action.TextFits
	end

	local primaryState = nil
	local premiumCardsReady = true
	local premiumAllCosmetic = true
	for _, passKey in Config.Monetization.PassOrder do
		local widget = premiumWidgets[passKey]
		local pass = Config.Monetization.Passes[passKey]
		if not widget or not pass then
			premiumCardsReady = false
			premiumAllCosmetic = false
			continue
		end
		local passConfigured = player:GetAttribute("PassConfigured_" .. passKey) == true
			and Config.Monetization.IsValidPassId(pass.PassId)
		local owned = player:GetAttribute("OwnsPass_" .. passKey) == true
		local queryStatus = player:GetAttribute("PassQueryStatus_" .. passKey) or "UNCONFIGURED"
		local productInfoStatus = premiumProductInfoStatus[passKey] or "UNCONFIGURED"
		local priceInRobux = premiumPriceInRobux[passKey]
		local premiumAction = "NONE"
		local premiumActionEnabled = false
		if owned then
			widget.Price.Text = "永久拥有"
			widget.Status.Text = "已拥有"
			widget.Status.TextColor3 = Color3.fromRGB(109, 225, 150)
			widget.Action.Text = "已启用 " .. pass.BadgeText .. " 外观"
		elseif not monetizationEnabled then
			widget.Price.Text = "尚未上架"
			widget.Status.Text = if passConfigured then "目录未启用" else "未配置"
			widget.Status.TextColor3 = Color3.fromRGB(164, 174, 190)
			widget.Action.Text = "尚未上架"
		elseif RunService:IsStudio() then
			widget.Price.Text = "Studio 不连接支付"
			widget.Status.Text = "安全模式"
			widget.Status.TextColor3 = Color3.fromRGB(255, 207, 92)
			widget.Action.Text = "Studio 中不可购买"
		elseif not monetizationReady then
			widget.Price.Text = "正在同步所有权…"
			widget.Status.Text = "同步中"
			widget.Status.TextColor3 = Color3.fromRGB(164, 174, 190)
			widget.Action.Text = "请稍候"
		elseif premiumBusyPassKey == passKey then
			widget.Price.Text = if priceInRobux then "价格 R$" .. tostring(priceInRobux) else "平台处理中"
			widget.Status.Text = "等待平台"
			widget.Status.TextColor3 = Color3.fromRGB(255, 207, 92)
			widget.Action.Text = "购买窗口已打开…"
		elseif premiumBusyPassKey ~= nil or developerProductUi.BusyKey ~= nil then
			widget.Price.Text = if priceInRobux then "价格 R$" .. tostring(priceInRobux) else "平台处理中"
			widget.Status.Text = "另一项购买处理中"
			widget.Status.TextColor3 = Color3.fromRGB(164, 174, 190)
			widget.Action.Text = "请先完成当前购买"
		elseif productInfoStatus == "LOADING" then
			widget.Price.Text = "正在读取当前价格…"
			widget.Status.Text = "价格同步中"
			widget.Status.TextColor3 = Color3.fromRGB(164, 174, 190)
			widget.Action.Text = "请稍候"
		elseif productInfoStatus == "READY" and priceInRobux then
			widget.Price.Text = "价格 R$" .. tostring(priceInRobux)
			widget.Status.Text = if queryStatus == "QUERY_ERROR" then "所有权查询失败" else "可购买"
			widget.Status.TextColor3 = if queryStatus == "QUERY_ERROR"
				then Color3.fromRGB(245, 132, 111)
				else Color3.fromRGB(150, 190, 236)
			widget.Action.Text = "通过 Roblox 购买"
			premiumAction = "PromptPass"
			premiumActionEnabled = queryStatus ~= "QUERY_ERROR"
		else
			widget.Price.Text = "价格暂不可用"
			widget.Status.Text = "平台信息失败"
			widget.Status.TextColor3 = Color3.fromRGB(245, 132, 111)
			widget.Action.Text = "暂不可购买"
		end
		widget.Action.Active = premiumActionEnabled
		widget.Action:SetAttribute("Enabled", premiumActionEnabled)
		widget.Action:SetAttribute("Action", premiumAction)
		widget.Action.BackgroundColor3 = if premiumActionEnabled then widget.Palette.Button else Color3.fromRGB(56, 53, 48)
		widget.Action.TextColor3 = if premiumActionEnabled then widget.Palette.HudText else Color3.fromRGB(156, 157, 158)
		widget.Card:SetAttribute("Configured", passConfigured)
		widget.Card:SetAttribute("CatalogEnabled", monetizationEnabled)
		widget.Card:SetAttribute("Owned", owned)
		widget.Card:SetAttribute("QueryStatus", queryStatus)
		widget.Card:SetAttribute("ProductInfoStatus", productInfoStatus)
		widget.Card:SetAttribute("PriceInRobux", priceInRobux or 0)
		premiumAllCosmetic = premiumAllCosmetic
			and pass.BenefitKind == "COSMETIC"
			and pass.GameplayImpact == "NONE"
		allTextFits = allTextFits
			and widget.Name.TextFits
			and widget.Description.TextFits
			and widget.Benefit.TextFits
			and widget.Price.TextFits
			and widget.Status.TextFits
			and widget.Action.TextFits
		if passKey == Config.Monetization.PassOrder[1] then
			primaryState = {
				Configured = passConfigured,
				Owned = owned,
				QueryStatus = queryStatus,
				ProductInfoStatus = productInfoStatus,
				Action = premiumAction,
				ActionEnabled = premiumActionEnabled,
				GameplayImpact = pass.GameplayImpact,
			}
		end
	end

	local developerProductCardsReady = true
	local developerProductsAllCredits = true
	for _, productKey in Config.Monetization.ProductOrder do
		local widget = developerProductUi.Widgets[productKey]
		local product = Config.Monetization.Products[productKey]
		if not widget or not product then
			developerProductCardsReady = false
			developerProductsAllCredits = false
			continue
		end
		local configured = Config.Monetization.IsValidProductId(product.ProductId)
		local productInfoStatus = developerProductUi.InfoStatus[productKey] or "UNCONFIGURED"
		local priceInRobux = developerProductUi.PriceInRobux[productKey]
		local action = "NONE"
		local actionEnabled = false
		if not developerProductsEnabled then
			widget.Price.Text = "尚未上架"
			widget.Status.Text = if configured then "目录未启用" else "未配置"
			widget.Status.TextColor3 = Color3.fromRGB(164, 174, 190)
			widget.Action.Text = "尚未上架"
		elseif RunService:IsStudio() then
			widget.Price.Text = "Studio 不连接支付"
			widget.Status.Text = "安全模式"
			widget.Status.TextColor3 = Color3.fromRGB(255, 207, 92)
			widget.Action.Text = "Studio 中不可购买"
		elseif not persistenceDurable then
			widget.Price.Text = if priceInRobux then "价格 R$" .. tostring(priceInRobux) else "等待存档"
			widget.Status.Text = "存档不可用"
			widget.Status.TextColor3 = Color3.fromRGB(245, 132, 111)
			widget.Action.Text = "暂不接受充值"
		elseif developerProductUi.BusyKey == productKey then
			widget.Price.Text = if priceInRobux then "价格 R$" .. tostring(priceInRobux) else "平台处理中"
			widget.Status.Text = "等待服务器收据"
			widget.Status.TextColor3 = Color3.fromRGB(255, 207, 92)
			widget.Action.Text = "购买窗口已打开…"
		elseif developerProductUi.BusyKey ~= nil or premiumBusyPassKey ~= nil then
			widget.Price.Text = if priceInRobux then "价格 R$" .. tostring(priceInRobux) else "平台处理中"
			widget.Status.Text = "另一项购买处理中"
			widget.Status.TextColor3 = Color3.fromRGB(164, 174, 190)
			widget.Action.Text = "请先完成当前购买"
		elseif productInfoStatus == "LOADING" then
			widget.Price.Text = "正在读取当前价格…"
			widget.Status.Text = "价格同步中"
			widget.Status.TextColor3 = Color3.fromRGB(164, 174, 190)
			widget.Action.Text = "请稍候"
		elseif productInfoStatus == "READY" and priceInRobux then
			widget.Price.Text = "价格 R$" .. tostring(priceInRobux)
			widget.Status.Text = "到账 C" .. tostring(product.CreditAmount)
			widget.Status.TextColor3 = Color3.fromRGB(109, 225, 150)
			widget.Action.Text = "通过 Roblox 充值"
			action = "PromptProduct"
			actionEnabled = true
		else
			widget.Price.Text = "价格暂不可用"
			widget.Status.Text = "平台信息失败"
			widget.Status.TextColor3 = Color3.fromRGB(245, 132, 111)
			widget.Action.Text = "暂不可购买"
		end
		widget.Action.Active = actionEnabled
		widget.Action:SetAttribute("Enabled", actionEnabled)
		widget.Action:SetAttribute("Action", action)
		widget.Action.BackgroundColor3 = if actionEnabled
			then developerProductUi.Palette.Button
			else Color3.fromRGB(56, 53, 48)
		widget.Action.TextColor3 = if actionEnabled
			then developerProductUi.Palette.Name
			else Color3.fromRGB(156, 157, 158)
		widget.Card:SetAttribute("Configured", configured)
		widget.Card:SetAttribute("CatalogEnabled", developerProductsEnabled)
		widget.Card:SetAttribute("ProductInfoStatus", productInfoStatus)
		widget.Card:SetAttribute("PriceInRobux", priceInRobux or 0)
		widget.Card:SetAttribute("PersistenceDurable", persistenceDurable)
		developerProductsAllCredits = developerProductsAllCredits
			and product.BenefitKind == "CONSUMABLE"
			and product.GameplayImpact == "CREDITS"
			and product.CreditAmount > 0
		allTextFits = allTextFits
			and widget.Name.TextFits
			and widget.Description.TextFits
			and widget.Benefit.TextFits
			and widget.Price.TextFits
			and widget.Status.TextFits
			and widget.Action.TextFits
	end
	shopPanel:SetAttribute("PremiumCardsReady", premiumCardsReady)
	shopPanel:SetAttribute("PremiumConfiguredCount", premiumConfiguredCount)
	shopPanel:SetAttribute("PremiumOwnedCount", premiumOwnedCount)
	shopPanel:SetAttribute("PremiumBusyPassKey", premiumBusyPassKey or "")
	shopPanel:SetAttribute("PremiumAllCosmetic", premiumAllCosmetic)
	shopPanel:SetAttribute("PremiumConfigured", primaryState and primaryState.Configured or false)
	shopPanel:SetAttribute("PremiumOwned", primaryState and primaryState.Owned or false)
	shopPanel:SetAttribute("PremiumQueryStatus", primaryState and primaryState.QueryStatus or "MISSING")
	shopPanel:SetAttribute("PremiumProductInfoStatus", primaryState and primaryState.ProductInfoStatus or "MISSING")
	shopPanel:SetAttribute("PremiumAction", primaryState and primaryState.Action or "NONE")
	shopPanel:SetAttribute("PremiumActionEnabled", primaryState and primaryState.ActionEnabled or false)
	shopPanel:SetAttribute("PremiumGameplayImpact", primaryState and primaryState.GameplayImpact or "UNKNOWN")
	shopPanel:SetAttribute("DeveloperProductCardsReady", developerProductCardsReady)
	shopPanel:SetAttribute("DeveloperProductsAllCredits", developerProductsAllCredits)
	allTextFits = allTextFits and shopCreditsTab.TextFits and shopRobuxTab.TextFits
	shopPanel:SetAttribute("TextFits", allTextFits)
end

local function setShopMode(mode)
	if mode ~= "CREDITS" and mode ~= "ROBUX" then
		return false
	end
	shopMode = mode
	updateShop()
	if shopOpen and inputController:GetMode() == "GAMEPAD" then
		GuiService.SelectedObject = if mode == "ROBUX" then shopRobuxTab else shopCreditsTab
	end
	return true
end

local function refreshPremiumProductInfo()
	local catalogReady = Config.Monetization.IsCosmeticCatalogReady()
		and gameState:GetAttribute("MonetizationEnabled") == true
	for _, passKey in Config.Monetization.PassOrder do
		premiumPriceInRobux[passKey] = nil
		premiumProductInfoStatus[passKey] = if not catalogReady
			then "UNCONFIGURED"
			else if RunService:IsStudio() then "STUDIO_BLOCKED" else "LOADING"
	end
	updateShop()
	if not catalogReady or RunService:IsStudio() then
		return
	end
	for _, passKey in Config.Monetization.PassOrder do
		local targetPassKey = passKey
		local pass = Config.Monetization.Passes[targetPassKey]
		task.spawn(function()
			premiumExternalProductInfoQueryCount += 1
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(pass.PassId, Enum.InfoType.GamePass)
			end)
			if not ok or typeof(info) ~= "table" then
				premiumProductInfoStatus[targetPassKey] = "QUERY_ERROR"
				updateShop()
				return
			end
			local price = tonumber(info.PriceInRobux)
			if info.IsForSale ~= true or not price or price <= 0 then
				premiumProductInfoStatus[targetPassKey] = "NOT_FOR_SALE"
				updateShop()
				return
			end
			premiumPriceInRobux[targetPassKey] = math.floor(price)
			premiumProductInfoStatus[targetPassKey] = "READY"
			updateShop()
		end)
	end
end

function developerProductUi.RefreshInfo()
	local catalogReady = Config.Monetization.IsProductCatalogReady()
		and gameState:GetAttribute("DeveloperProductsEnabled") == true
		and player:GetAttribute("PersistenceCloudVerified") == true
	for _, productKey in Config.Monetization.ProductOrder do
		developerProductUi.PriceInRobux[productKey] = nil
		developerProductUi.InfoStatus[productKey] = if not catalogReady
			then "UNCONFIGURED"
			else if RunService:IsStudio() then "STUDIO_BLOCKED" else "LOADING"
	end
	updateShop()
	if not catalogReady or RunService:IsStudio() then
		return
	end
	for _, productKey in Config.Monetization.ProductOrder do
		local targetProductKey = productKey
		local product = Config.Monetization.Products[targetProductKey]
		task.spawn(function()
			developerProductUi.ExternalInfoQueryCount += 1
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(product.ProductId, Enum.InfoType.Product)
			end)
			if not ok or typeof(info) ~= "table" then
				developerProductUi.InfoStatus[targetProductKey] = "QUERY_ERROR"
				updateShop()
				return
			end
			local price = tonumber(info.PriceInRobux)
			if info.IsForSale ~= true or not price or price <= 0 then
				developerProductUi.InfoStatus[targetProductKey] = "NOT_FOR_SALE"
				updateShop()
				return
			end
			developerProductUi.PriceInRobux[targetProductKey] = math.floor(price)
			developerProductUi.InfoStatus[targetProductKey] = "READY"
			updateShop()
		end)
	end
end

local function requestPremiumPass(passKey)
	local pass = Config.Monetization.Passes[passKey]
	if not pass then
		return "PASS_UNKNOWN"
	end
	premiumPromptAttemptSerial += 1
	if not Config.Monetization.IsCosmeticCatalogReady()
		or gameState:GetAttribute("MonetizationEnabled") ~= true
		or not Config.Monetization.IsValidPassId(pass.PassId)
	then
		shopFeedback = pass.DisplayName .. "尚未上架，不会发起 Robux 支付"
		updateShop()
		return "PASS_UNCONFIGURED"
	end
	if RunService:IsStudio() then
		shopFeedback = "Studio 安全模式不会发起真实 Robux 购买"
		updateShop()
		return "STUDIO_BLOCKED"
	end
	if player:GetAttribute("OwnsPass_" .. passKey) == true then
		shopFeedback = "你已经拥有" .. pass.DisplayName
		updateShop()
		return "ALREADY_OWNED"
	end
	if premiumProductInfoStatus[passKey] ~= "READY" or not premiumPriceInRobux[passKey] then
		shopFeedback = "当前价格不可用，已阻止购买请求"
		updateShop()
		return "PRODUCT_INFO_UNAVAILABLE"
	end
	if premiumBusyPassKey ~= nil or developerProductUi.BusyKey ~= nil then
		return "PROMPT_BUSY"
	end
	premiumBusyPassKey = passKey
	local ok = pcall(function()
		MarketplaceService:PromptGamePassPurchase(player, pass.PassId)
	end)
	if not ok then
		premiumBusyPassKey = nil
		shopFeedback = "Roblox 购买窗口暂时不可用"
		updateShop()
		return "PROMPT_ERROR"
	end
	premiumExternalPromptCount += 1
	shopFeedback = "已打开 Roblox 安全购买窗口；权益由服务器确认"
	updateShop()
	return "PROMPT_OPENED"
end

function developerProductUi.Request(productKey)
	local product = Config.Monetization.Products[productKey]
	if not product then
		return "PRODUCT_UNKNOWN"
	end
	developerProductUi.PromptAttemptSerial += 1
	if not Config.Monetization.IsProductCatalogReady()
		or not Config.Monetization.IsValidProductId(product.ProductId)
	then
		shopFeedback = product.DisplayName .. "尚未上架，不会发起 Robux 支付"
		updateShop()
		return "PRODUCT_UNCONFIGURED"
	end
	if RunService:IsStudio() then
		shopFeedback = "Studio 安全模式不会发起真实 Robux 购买"
		updateShop()
		return "STUDIO_BLOCKED"
	end
	if gameState:GetAttribute("MarketplaceProductCatalogAuditCode") ~= "CATALOG_AUDIT_READY"
		or gameState:GetAttribute("MarketplaceDeveloperProductUniverseCatalogVerified") ~= true
	then
		shopFeedback = "Roblox 商品目录尚未通过服务器核验，已阻止购买"
		updateShop()
		return "PRODUCT_CATALOG_UNVERIFIED"
	end
	if gameState:GetAttribute("PersistenceCloudHealthReady") ~= true
		or player:GetAttribute("PersistenceCloudVerified") ~= true
	then
		shopFeedback = "正式云存档尚未完成锁、读取和写入验证，已阻止充值"
		updateShop()
		return "PERSISTENCE_CLOUD_UNVERIFIED"
	end
	if gameState:GetAttribute("DeveloperProductsEnabled") ~= true then
		shopFeedback = "开发者商品当前不可用，已阻止 Robux 支付"
		updateShop()
		return "PRODUCT_UNAVAILABLE"
	end
	if player:GetAttribute("PersistenceReady") ~= true
		or player:GetAttribute("PersistenceStatus") ~= "READY"
	then
		shopFeedback = "持久存档当前不可用，已阻止充值以避免延迟到账"
		updateShop()
		return "PERSISTENCE_NOT_DURABLE"
	end
	if developerProductUi.InfoStatus[productKey] ~= "READY"
		or not developerProductUi.PriceInRobux[productKey]
	then
		shopFeedback = "当前价格不可用，已阻止购买请求"
		updateShop()
		return "PRODUCT_INFO_UNAVAILABLE"
	end
	if developerProductUi.BusyKey ~= nil or premiumBusyPassKey ~= nil then
		return "PROMPT_BUSY"
	end
	developerProductUi.BusyKey = productKey
	local ok = pcall(function()
		MarketplaceService:PromptProductPurchase(player, product.ProductId)
	end)
	if not ok then
		developerProductUi.BusyKey = nil
		shopFeedback = "Roblox 购买窗口暂时不可用"
		updateShop()
		return "PROMPT_ERROR"
	end
	developerProductUi.ExternalPromptCount += 1
	shopFeedback = "已打开 Roblox 购买窗口；Credits 只会在服务器确认收据后到账"
	updateShop()
	return "PROMPT_OPENED"
end

local function setShopOpen(open)
	if open and gameState:GetAttribute("RoundPhase") ~= "Active" then
		shopFeedback = "回合结算期间商店暂停"
		updateShop()
		return
	end
	if open and currentVehicle then
		shopFeedback = "载具中无法打开军需商店"
		updateShop()
		return
	end
	shopOpen = open == true
	shopOverlay.Visible = shopOpen
	shopOverlay:SetAttribute("Open", shopOpen)
	gui:SetAttribute("ShopOpen", shopOpen)
	fireHeld = false
	setSprintRequested(false, "SHOP")
	setAimHeld(false)
	refreshInputContext()
	loadoutRail.Visible = not shopOpen and currentVehicle == nil
	if shopOpen then
		crosshair.Visible = false
		gunReticle.Visible = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		rifleViewmodel:SetEquipped(false)
		if inputController:GetMode() == "GAMEPAD" then
			GuiService.SelectedObject = if shopMode == "ROBUX" then shopRobuxTab else shopCreditsTab
		end
	else
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(shopPanel) then GuiService.SelectedObject = nil end
		if gameState:GetAttribute("RoundPhase") ~= "Active" then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			crosshair.Visible = false
			gunReticle.Visible = false
			rifleViewmodel:SetEquipped(false)
		elseif currentVehicle then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
			crosshair.Visible = currentVehicleType ~= "Jet"
		else
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			crosshair.Visible = true
			rifleViewmodel:SetEquipped(inputController.InfantryViewmodelShouldEquip())
		end
	end
	updateShop()
end

local shopResultMessages = {
	PURCHASED = "购买成功，可立即选择装备",
	ALREADY_OWNED = "该装备已经拥有",
	EQUIPPED = "已选择，将在下一次出生生效",
	ALREADY_EQUIPPED = "该装备已经选择",
	NOT_EQUIPPABLE = "该商品无需装备",
	INSUFFICIENT_CREDITS = "Credits 不足",
	NOT_OWNED = "尚未拥有该装备",
	UNKNOWN_ITEM = "商品不存在",
	RATE_LIMITED = "操作过快，请稍后重试",
	PROFILE_LOADING = "玩家存档仍在同步，请稍后重试",
	ROUND_INACTIVE = "回合结算期间不能购买或更换装备",
}

local function requestShop(action, itemId)
	if shopBusy then
		return
	end
	shopBusy = true
	shopFeedback = "正在由服务器验证…"
	updateShop()
	task.spawn(function()
		local ok, result = pcall(function()
			return remotes.ShopRequest:InvokeServer({
				Action = action,
				ItemId = itemId,
			})
		end)
		shopBusy = false
		if not ok or typeof(result) ~= "table" then
			shopFeedback = "军需服务器暂时无响应"
		else
			local item = Config.Shop.Items[itemId]
			local prefix = if item then item.DisplayName .. "：" else ""
			local message = shopResultMessages[result.Code] or tostring(result.Code or "操作失败")
			if result.Code == "PURCHASED" and item and item.Equipable == false then
				if item.OwnershipScope == "ROUND" and item.Slot == "Vehicle" then
					message = "本回合征用许可已解锁，可立即驾驶己方载具"
				elseif item.OwnershipScope == "PERMANENT" and item.Slot == "Weapon" then
					message = "兵种与武器已永久解锁，下次出生可选择"
				else
					message = "商品已解锁，无需装备"
				end
			end
			shopFeedback = prefix .. message
		end
		updateShop()
	end)
end

shopOpenButton.Activated:Connect(function()
	setShopOpen(not shopOpen)
end)
shopDismiss.Activated:Connect(function()
	setShopOpen(false)
end)
shopCloseButton.Activated:Connect(function()
	setShopOpen(false)
end)
shopCreditsTab.Activated:Connect(function()
	setShopMode("CREDITS")
end)
shopRobuxTab.Activated:Connect(function()
	setShopMode("ROBUX")
end)
for passKey, widget in premiumWidgets do
	local targetPassKey = passKey
	widget.Action.Activated:Connect(function()
		if widget.Action:GetAttribute("Action") == "PromptPass" then
			requestPremiumPass(targetPassKey)
		end
	end)
end
for productKey, widget in developerProductUi.Widgets do
	local targetProductKey = productKey
	widget.Action.Activated:Connect(function()
		if widget.Action:GetAttribute("Action") == "PromptProduct" then
			developerProductUi.Request(targetProductKey)
		end
	end)
end
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(finishedPlayer, passId, wasPurchased)
	local pass = Config.Monetization.ResolveByPassId(passId)
	if finishedPlayer ~= player or not pass then
		return
	end
	if premiumBusyPassKey == pass.Key then
		premiumBusyPassKey = nil
	end
	shopFeedback = if wasPurchased
		then "平台购买已完成，正在等待服务器确认权益…"
		else "已取消购买，未扣除 Robux"
	updateShop()
end)
MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, isPurchased)
	local product = Config.Monetization.ResolveProductByProductId(productId)
	if userId ~= player.UserId or not product then
		return
	end
	if developerProductUi.BusyKey == product.Key then
		developerProductUi.BusyKey = nil
	end
	shopFeedback = if isPurchased
		then "购买窗口已完成，正在等待服务器收据确认到账"
		else "已关闭购买窗口；未确认的收据不会发放 Credits"
	updateShop()
end)
for itemId, widget in shopWidgets do
	widget.Action.Activated:Connect(function()
		local action = widget.Action:GetAttribute("Action")
		if action == "Purchase" or action == "Equip" then
			requestShop(action, itemId)
		end
	end)
end
if RunService:IsStudio() then
	local multiplayerTest = ReplicatedStorage:FindFirstChild("MultiplayerTest")
	if multiplayerTest and multiplayerTest:GetAttribute("Protocol") == "TriFrontMultiplayerSmoke" then
		local automation = Instance.new("BindableFunction")
		automation.Name = "ShopUiAutomation"
		automation.OnInvoke = function(action, itemId)
			if action == "SetOpen" then
				setShopOpen(itemId == true)
				return true
			elseif action == "SetMode" and typeof(itemId) == "string" then
				return setShopMode(itemId)
			elseif action == "ActivatePass" and typeof(itemId) == "string" and premiumWidgets[itemId] then
				return requestPremiumPass(itemId)
			elseif action == "ActivateProduct"
				and typeof(itemId) == "string"
				and developerProductUi.Widgets[itemId]
			then
				return developerProductUi.Request(itemId)
			elseif action == "ActivateItem" and typeof(itemId) == "string" then
				local widget = shopWidgets[itemId]
				local requestAction = widget and widget.Action:GetAttribute("Action")
				if requestAction == "Purchase" or requestAction == "Equip" then
					requestShop(requestAction, itemId)
					return true
				end
			end
			return false
		end
		automation.Parent = gui
		local inputAutomation = Instance.new("BindableFunction")
		inputAutomation.Name = "InputUiAutomation"
		inputAutomation.OnInvoke = function(action, value)
			if action == "SetMode" and (value == "AUTO" or Config.InputActions.ModeById[value]) then
				return inputController:SetStudioModeOverride(value)
			elseif action == "Read" then
				return {
					Mode = inputController:GetMode(),
					Context = inputController:GetContext(),
				}
			elseif action == "Dispatch" and typeof(value) == "table" then
				local actionId = value.ActionId
				local phase = value.Phase
				local sourceName = value.SourceName
				if typeof(actionId) == "string"
					and (phase == "Begin" or phase == "End")
					and (sourceName == nil or typeof(sourceName) == "string")
				then
					return inputController:DispatchDirect(actionId, phase, nil, sourceName)
				end
			elseif action == "Interrupt" and typeof(value) == "table" then
				local eventId = value.EventId
				local sourceName = value.SourceName
				if typeof(eventId) == "string" and typeof(sourceName) == "string" then
					return inputController:HandleInterruption(eventId, sourceName)
				end
			end
			return false
		end
		inputAutomation.Parent = gui
		local performanceAutomation = Instance.new("BindableFunction")
		performanceAutomation.Name = "PerformanceQualityAutomation"
		performanceAutomation.OnInvoke = function(action, value)
			if action == "SetProfile" and typeof(value) == "string" then
				return performanceQualityController:SetStudioProfileOverride(value)
			elseif action == "Read" then
				return performanceQualityController:GetProfile()
			end
			return false
		end
		performanceAutomation.Parent = gui
	end
	inputController.AcceptanceControl = Instance.new("BindableFunction")
	inputController.AcceptanceControl.Name = "CombatInputAcceptanceControl"
	inputController.AcceptanceControl.OnInvoke = function(action)
		if action == "Read" then
			return inputController:GetCombatInputAcceptance()
		elseif action == "Reset" then
			return inputController:ResetCombatInputAcceptance()
		elseif action == "Arm" then
			return inputController:ArmCombatInputAcceptance()
		end
		return false
	end
	inputController.AcceptanceControl.Parent = gui
end
refreshPremiumProductInfo()
developerProductUi.RefreshInfo()

local function updateLoadout()
	local active = activeLoadout()
	local pending = loadoutForId(player:GetAttribute("PendingLoadoutId")) or active
	local alive = currentHumanoid ~= nil and currentHumanoid.Health > 0
	local selectionState = if not alive then "Respawning" else if active.Id ~= pending.Id then "Queued" else "Current"
	local lastCode = player:GetAttribute("LastLoadoutCode")
	local lastTarget = loadoutForId(player:GetAttribute("LastLoadoutId"))
	local lockedTarget = if lastCode == "LOCKED" and lastTarget and not isLoadoutOwned(lastTarget) then lastTarget else nil
	if lockedTarget then
		local unlock = Config.Shop.ResolveLoadoutUnlock(lockedTarget.Id)
		loadoutStateLabel.Text = string.format("%s 未解锁 · 商店 C%d", lockedTarget.WeaponName, if unlock then unlock.Cost else 0)
	elseif selectionState == "Respawning" then
		loadoutStateLabel.Text = "即将部署 " .. pending.DisplayName
	elseif selectionState == "Queued" then
		loadoutStateLabel.Text = string.format("当前 %s  ·  下次 %s", active.DisplayName, pending.DisplayName)
	else
		loadoutStateLabel.Text = "当前 " .. active.DisplayName .. "  ·  1/2/3 换装"
	end
	if loadoutRail:GetAttribute("Expanded") == false then
		loadoutStateLabel.Text ..= "  ·  点击切换"
	end
	loadoutRail:SetAttribute("ActiveLoadoutId", active.Id)
	loadoutRail:SetAttribute("PendingLoadoutId", pending.Id)
	loadoutRail:SetAttribute("SelectionState", selectionState)
	loadoutRail:SetAttribute("CardCount", #Config.Loadouts)
	loadoutRail:SetAttribute("LastLoadoutCode", lastCode or "")
	loadoutRail:SetAttribute("LastLoadoutId", player:GetAttribute("LastLoadoutId") or "")
	loadoutRail:SetAttribute("SelectionSerial", player:GetAttribute("LoadoutSelectionSerial") or 0)
	local ownedCount = 0
	local lockedCount = 0
	for loadoutId, widget in loadoutWidgets do
		local isActive = loadoutId == active.Id
		local isPending = loadoutId == pending.Id
		local owned = isLoadoutOwned(widget.Loadout)
		local unlock = Config.Shop.ResolveLoadoutUnlock(loadoutId)
		if owned then ownedCount += 1 else lockedCount += 1 end
		widget.Button:SetAttribute("IsActive", isActive)
		widget.Button:SetAttribute("IsPending", isPending)
		widget.Button:SetAttribute("Enabled", owned)
		widget.Button:SetAttribute("Locked", not owned)
		widget.Button:SetAttribute("UnlockItemId", widget.Loadout.UnlockItemId or "")
		widget.Button:SetAttribute("UnlockCost", if unlock then unlock.Cost else 0)
		widget.Button.Active = owned
		widget.Button.Text = if owned
			then string.format("%d  %s", widget.Loadout.Hotkey, widget.Loadout.ShortName)
			else string.format("%d  🔒 C%d", widget.Loadout.Hotkey, if unlock then unlock.Cost else 0)
		if not owned then
			widget.Button.BackgroundColor3 = Color3.fromRGB(23, 27, 34)
			widget.Button.TextColor3 = Color3.fromRGB(118, 126, 140)
			widget.Stroke.Color = Color3.fromRGB(72, 78, 89)
			widget.Stroke.Transparency = 0.62
		elseif isPending and not isActive then
			widget.Button.BackgroundColor3 = Color3.fromRGB(79, 60, 25)
			widget.Button.TextColor3 = Color3.fromRGB(255, 211, 104)
			widget.Stroke.Color = Color3.fromRGB(235, 177, 60)
			widget.Stroke.Transparency = 0.05
		elseif isActive then
			widget.Button.BackgroundColor3 = Color3.fromRGB(48, 56, 70)
			widget.Button.TextColor3 = Color3.fromRGB(244, 247, 251)
			widget.Stroke.Color = Color3.fromRGB(224, 230, 240)
			widget.Stroke.Transparency = 0.15
		else
			widget.Button.BackgroundColor3 = Color3.fromRGB(28, 34, 44)
			widget.Button.TextColor3 = Color3.fromRGB(164, 174, 190)
			widget.Stroke.Color = Color3.fromRGB(96, 106, 122)
			widget.Stroke.Transparency = 0.55
		end
	end
	loadoutRail:SetAttribute("OwnedCount", ownedCount)
	loadoutRail:SetAttribute("LockedCount", lockedCount)
	if not rifleViewmodel:SetWeaponProfile(active.ViewmodelProfile) then
		warn("[TRI-FRONT] Unknown weapon viewmodel profile: " .. tostring(active.ViewmodelProfile))
	end
	rifleViewmodel:SetReloadSeconds(active.Weapon.ReloadSeconds)
	gui:SetAttribute("ViewmodelProfileId", rifleViewmodel:GetProfileId())
	gui:SetAttribute("ViewmodelPartCount", rifleViewmodel:GetPartCount())
	gui:SetAttribute("ViewmodelWeaponName", active.WeaponName)
end

local VEHICLE_DAMAGE_HUD_COLORS = {
	HEALTHY = Color3.fromRGB(240, 243, 248),
	DAMAGED = Color3.fromRGB(255, 190, 78),
	CRITICAL = Color3.fromRGB(255, 92, 72),
	DESTROYED = Color3.fromRGB(151, 157, 168),
}

local function updateAmmo()
	local inputMode = inputController:GetMode()
	local inputContext = inputController:GetContext()
	if currentVehicle then
		local serverNow = workspace:GetServerTimeNow()
		local abilityId = currentVehicle:GetAttribute("AbilityId") or ""
		local abilityName = currentVehicle:GetAttribute("AbilityDisplayName") or ""
		local abilityActive = currentVehicle:GetAttribute("AbilityActive") == true
		local abilityStatus = currentVehicle:GetAttribute("AbilityStatus") or ""
		local activeRemaining = math.max(0, math.ceil((tonumber(currentVehicle:GetAttribute("AbilityActiveUntil")) or 0) - serverNow))
		local cooldownRemaining = math.max(0, math.ceil((tonumber(currentVehicle:GetAttribute("AbilityCooldownEndsAt")) or 0) - serverNow))
		local abilityText = if abilityStatus == "ROUND_INACTIVE"
			then abilityName .. " · 回合暂停"
			else if abilityStatus == "DRIVER_REQUIRED" or abilityStatus == "VEHICLE_INACTIVE"
				then abilityName .. " · 不可用"
			else if abilityActive
			then string.format("%s %ds", abilityName, activeRemaining)
			else if cooldownRemaining > 0 then string.format("%s · 冷却 %ds", abilityName, cooldownRemaining) else abilityName .. " · 就绪"
		local health = currentVehicle:GetAttribute("Health") or 0
		local maxHealth = currentVehicle:GetAttribute("MaxHealth") or 0
		local damageState = currentVehicle:GetAttribute("DamageState") or "HEALTHY"
		local damageDisplayName = currentVehicle:GetAttribute("DamageDisplayName") or ""
		local damageSuffix = if damageState ~= "HEALTHY" and damageDisplayName ~= ""
			then "  ·  " .. damageDisplayName
			else ""
		ammoLabel.Text = string.format(
			"%d / %d HP%s",
			math.floor(health + 0.5),
			math.floor(maxHealth + 0.5),
			damageSuffix
		)
		ammoLabel.TextColor3 = VEHICLE_DAMAGE_HUD_COLORS[damageState] or VEHICLE_DAMAGE_HUD_COLORS.HEALTHY
		if currentVehicleType == "Jet" then
			local speed = currentVehicle:GetAttribute("Speed") or 0
			local altitude = currentVehicle:GetAttribute("Altitude") or 0
			local flightState = currentVehicle:GetAttribute("FlightState") or "Grounded"
			local stateText = if flightState == "Grounded" then "地面" elseif flightState == "Takeoff" then "起飞" else "空中"
			vehicleLabel.Text = string.format("战机 · %03d  高度 %03d  %s", speed, altitude, stateText)
			controlLabel.Text = Config.InputActions.GetControlHint(inputMode, "VEHICLE_JET")
		else
			vehicleLabel.Text = "坦克 · 主炮"
			controlLabel.Text = Config.InputActions.GetControlHint(inputMode, "VEHICLE_TANK")
		end
		abilityLabel.Text = abilityText
		abilityLabel.Visible = true
		ammoPanel:SetAttribute("VehicleAbilityVisible", true)
		ammoPanel:SetAttribute("VehicleAbilityId", abilityId)
		ammoPanel:SetAttribute("VehicleAbilityActive", abilityActive)
		ammoPanel:SetAttribute("VehicleAbilityActiveRemaining", activeRemaining)
		ammoPanel:SetAttribute("VehicleAbilityCooldownRemaining", cooldownRemaining)
		ammoPanel:SetAttribute("VehicleAbilityStatus", currentVehicle:GetAttribute("AbilityStatus") or "")
		ammoPanel:SetAttribute("VehicleAbilityRevision", currentVehicle:GetAttribute("AbilityRevision") or 0)
		ammoPanel:SetAttribute("VehicleAbilityTextFits", abilityLabel.TextFits)
		ammoPanel:SetAttribute("VehicleControlTextFits", controlLabel.TextFits)
		ammoPanel:SetAttribute("VehicleDamageState", damageState)
		ammoPanel:SetAttribute("VehicleDamageHealthRatio", currentVehicle:GetAttribute("DamageHealthRatio") or 1)
		ammoPanel:SetAttribute("VehicleDamageSpeedMultiplier", currentVehicle:GetAttribute("DamageSpeedMultiplier") or 1)
		ammoPanel:SetAttribute("VehicleDamageTurnMultiplier", currentVehicle:GetAttribute("DamageTurnMultiplier") or 1)
		ammoPanel:SetAttribute("VehicleDamageRevision", currentVehicle:GetAttribute("DamageRevision") or 0)
		ammoPanel:SetAttribute("VehicleDamageTextFits", ammoLabel.TextFits)
	else
		ammoLabel.TextColor3 = VEHICLE_DAMAGE_HUD_COLORS.HEALTHY
		abilityLabel.Text = ""
		abilityLabel.Visible = false
		ammoPanel:SetAttribute("VehicleAbilityVisible", false)
		ammoPanel:SetAttribute("VehicleAbilityId", "")
		ammoPanel:SetAttribute("VehicleAbilityActive", false)
		ammoPanel:SetAttribute("VehicleAbilityActiveRemaining", 0)
		ammoPanel:SetAttribute("VehicleAbilityCooldownRemaining", 0)
		ammoPanel:SetAttribute("VehicleAbilityStatus", "")
		ammoPanel:SetAttribute("VehicleAbilityRevision", 0)
		ammoPanel:SetAttribute("VehicleAbilityTextFits", true)
		ammoPanel:SetAttribute("VehicleControlTextFits", controlLabel.TextFits)
		ammoPanel:SetAttribute("VehicleDamageState", "")
		ammoPanel:SetAttribute("VehicleDamageHealthRatio", 0)
		ammoPanel:SetAttribute("VehicleDamageSpeedMultiplier", 1)
		ammoPanel:SetAttribute("VehicleDamageTurnMultiplier", 1)
		ammoPanel:SetAttribute("VehicleDamageRevision", 0)
		ammoPanel:SetAttribute("VehicleDamageTextFits", true)
		local loadout = activeLoadout()
		local weapon = loadout.Weapon
		local ammo = player:GetAttribute("Ammo") or 0
		local maxAmmo = player:GetAttribute("MaxAmmo") or weapon.MagazineSize
		local reserveAmmo = player:GetAttribute("ReserveAmmo") or 0
		if player:GetAttribute("Reloading") then
			ammoLabel.Text = "换弹中…"
		else
			ammoLabel.Text = string.format("%d / %d  ·  备弹 %d", ammo, maxAmmo, reserveAmmo)
		end
		vehicleLabel.Text = loadout.WeaponName
		local tacticalId = player:GetAttribute("ActiveTacticalId")
		local charges = math.max(0, math.floor(tonumber(player:GetAttribute("TacticalCharges")) or 0))
		local tacticalText = if tacticalId == "TACTICAL_FRAG"
			then "  ·  手雷×" .. tostring(charges)
			else if tacticalId == "TACTICAL_SMOKE"
				then "  ·  烟雾×" .. tostring(charges)
				else if tacticalId == "TACTICAL_FIELD_SUPPLY" then "  ·  补给×" .. tostring(charges) else ""
		controlLabel.Text = Config.InputActions.GetControlHint(inputMode, inputContext) .. tacticalText
	end
end

local function updateCentralObjective()
	local ownerId = centralObjectiveState:GetAttribute("OwnerTeamId") or 0
	local captureId = centralObjectiveState:GetAttribute("CaptureTeamId") or 0
	local progress = centralObjectiveState:GetAttribute("CaptureProgress") or 0
	local contested = centralObjectiveState:GetAttribute("Contested") == true
	local active = centralObjectiveState:GetAttribute("Active") == true
	local ownerData = Config.TeamById[ownerId]
	local captureData = Config.TeamById[captureId]
	objectiveLabel:SetAttribute("ObjectiveId", Config.CentralObjective.Id)
	objectiveLabel:SetAttribute("OwnerTeamId", ownerId)
	objectiveLabel:SetAttribute("CaptureTeamId", captureId)
	objectiveLabel:SetAttribute("CaptureProgress", progress)
	objectiveLabel:SetAttribute("Contested", contested)
	objectiveLabel:SetAttribute("Active", active)
	if contested then
		objectiveLabel.Text = "中央补给 · 争夺中"
		objectiveLabel.TextColor3 = Color3.fromRGB(245, 204, 76)
	elseif progress > 0 and captureData then
		objectiveLabel.Text = string.format("中央补给 · %s %d%%", captureData.Name, progress)
		objectiveLabel.TextColor3 = captureData.Color
	elseif ownerData and active then
		objectiveLabel.Text = "中央补给 · " .. ownerData.Name .. " 控制"
		objectiveLabel.TextColor3 = ownerData.Color
	elseif ownerData then
		objectiveLabel.Text = "中央补给 · " .. ownerData.Name .. " 稳定中"
		objectiveLabel.TextColor3 = ownerData.Color
	else
		objectiveLabel.Text = "中央补给 · 中立"
		objectiveLabel.TextColor3 = Color3.fromRGB(180, 188, 201)
	end
end

local function updateDirective()
	local ready = player:GetAttribute("DirectiveReady") == true
	local directiveId = player:GetAttribute("DirectiveId")
	local definition = Config.FrontlineDirective.Resolve(directiveId)
	local progress = math.max(0, math.floor(tonumber(player:GetAttribute("DirectiveProgress")) or 0))
	local target = math.max(0, math.floor(tonumber(player:GetAttribute("DirectiveTarget")) or (definition and definition.Target or 0)))
	local complete = player:GetAttribute("DirectiveComplete") == true
	local revision = math.max(0, math.floor(tonumber(player:GetAttribute("DirectiveRevision")) or 0))
	local rewardSerial = math.max(0, math.floor(tonumber(player:GetAttribute("DirectiveRewardSerial")) or 0))
	local completedCount = math.max(0, math.floor(tonumber(player:GetAttribute("DirectivesCompleted")) or 0))

	directiveLabel:SetAttribute("Ready", ready)
	directiveLabel:SetAttribute("DirectiveRound", player:GetAttribute("DirectiveRound") or 0)
	directiveLabel:SetAttribute("DirectiveId", if definition then definition.Id else "")
	directiveLabel:SetAttribute("Progress", progress)
	directiveLabel:SetAttribute("Target", target)
	directiveLabel:SetAttribute("Complete", complete)
	directiveLabel:SetAttribute("Revision", revision)
	directiveLabel:SetAttribute("RewardSerial", rewardSerial)
	directiveLabel:SetAttribute("CompletedCount", completedCount)

	if not ready or not definition then
		directiveLabel.Text = "前线指令 · 等待分配"
		directiveLabel.TextColor3 = Color3.fromRGB(180, 188, 201)
	elseif complete then
		directiveLabel.Text = string.format(
			"指令完成 · %s +%d功勋",
			definition.ShortName,
			Config.FrontlineDirective.Reward.Score
		)
		directiveLabel.TextColor3 = Color3.fromRGB(109, 225, 150)
	else
		directiveLabel.Text = string.format("前线指令 · %s %d/%d", definition.ShortName, progress, target)
		directiveLabel.TextColor3 = Color3.fromRGB(232, 194, 81)
	end
end

local function updateReloadState()
	if player:GetAttribute("Reloading") == true then
		setSprintRequested(false, "RELOAD")
	end
	updateAmmo()
	rifleViewmodel:SetReloading(player:GetAttribute("Reloading") == true)
end

local function updateHealth()
	local health = currentHumanoid and currentHumanoid.Health or 0
	local prefix = if statusPanel:GetAttribute("EconomyCompact") == true then "HP " else "生命 "
	healthLabel.Text = prefix .. tostring(math.max(0, math.floor(health + 0.5)))
	local ratio = if currentHumanoid and currentHumanoid.MaxHealth > 0 then health / currentHumanoid.MaxHealth else 0
	healthLabel.TextColor3 = if ratio < 0.3 then Color3.fromRGB(244, 76, 76) else Color3.fromRGB(240, 243, 248)
end

local function nearestDownedTeammate()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local teamId = player:GetAttribute("FactionId")
	if not root or not root:IsA("BasePart") or not teamId or player:GetAttribute("Downed") == true then
		return nil
	end
	local best = nil
	local bestDistance = Config.Revive.InteractionRange + 0.01
	for _, candidate in Players:GetPlayers() do
		if candidate ~= player and candidate:GetAttribute("FactionId") == teamId and candidate:GetAttribute("Downed") == true then
			local candidateCharacter = candidate.Character
			local candidateRoot = candidateCharacter and candidateCharacter:FindFirstChild("HumanoidRootPart")
			if candidateRoot and candidateRoot:IsA("BasePart") then
				local distance = (candidateRoot.Position - root.Position).Magnitude
				if distance < bestDistance then
					best = candidate
					bestDistance = distance
				end
			end
		end
	end
	return best
end

local function updateReviveHud()
	if player:GetAttribute("Downed") == true then
		inputController:SetTouchActionEnabled("INTERACT", false)
		local remaining = math.max(0, (tonumber(player:GetAttribute("DownedUntil")) or 0) - workspace:GetServerTimeNow())
		reviveLabel.Text = string.format("已倒地 · 等待盟友救援 · %.1fs", remaining)
		reviveLabel.TextColor3 = Color3.fromRGB(245, 113, 104)
		reviveLabel.Visible = true
		return
	end
	local progress = math.clamp(tonumber(player:GetAttribute("ReviveProgress")) or 0, 0, 1)
	local interactLabel = Config.InputActions.GetBindingLabel(inputController:GetMode(), "INTERACT")
	local holdText = if inputController:GetMode() == "TOUCH" then "按住救援键" else "按住 " .. interactLabel
	if reviveTargetUserId ~= 0 and progress > 0 then
		inputController:SetTouchActionEnabled("INTERACT", true)
		reviveLabel.Text = string.format("救援中 %d%% · %s", math.floor(progress * 100 + 0.5), holdText)
		reviveLabel.TextColor3 = Color3.fromRGB(91, 214, 146)
		reviveLabel.Visible = true
		return
	end
	local target = nearestDownedTeammate()
	inputController:SetTouchActionEnabled("INTERACT", target ~= nil)
	if target then
		reviveLabel.Text = holdText .. " 救援 " .. target.DisplayName
		reviveLabel.TextColor3 = Color3.fromRGB(91, 214, 146)
		reviveLabel.Visible = true
	else
		reviveLabel.Visible = false
	end
end

local function updateBase(baseId)
	local stateFolder = basesState:FindFirstChild(baseId)
	local widget = baseWidgets[baseId]
	if not stateFolder or not widget then
		return
	end

	local ownerId = stateFolder:GetAttribute("OwnerTeamId") or 0
	local captureId = stateFolder:GetAttribute("CaptureTeamId") or 0
	local progress = stateFolder:GetAttribute("CaptureProgress") or 0
	local contested = stateFolder:GetAttribute("Contested") == true
	local leadingId = stateFolder:GetAttribute("LeadingTeamId") or 0
	local leadAdvantage = stateFolder:GetAttribute("LeadAdvantage") or 0
	local captureMultiplier = stateFolder:GetAttribute("CaptureMultiplier") or 1
	local captureRevision = stateFolder:GetAttribute("CaptureRevision") or 0
	local ownerData = Config.TeamById[ownerId]
	widget.Card:SetAttribute("OwnerTeamId", ownerId)
	widget.Card:SetAttribute("CaptureTeamId", captureId)
	widget.Card:SetAttribute("CaptureProgress", progress)
	widget.Card:SetAttribute("Contested", contested)
	widget.Card:SetAttribute("LeadingTeamId", leadingId)
	widget.Card:SetAttribute("LeadAdvantage", leadAdvantage)
	widget.Card:SetAttribute("CaptureMultiplier", captureMultiplier)
	widget.Card:SetAttribute("CaptureRevision", captureRevision)
	widget.OwnerBar.BackgroundColor3 = teamColor(ownerId)
	widget.Progress.BackgroundColor3 = teamColor(captureId)
	widget.Progress.Size = UDim2.new(math.clamp(progress / 100, 0, 1), 0, 0, 4)

	if contested then
		widget.Label.Text = baseId .. "\n争夺中"
		widget.Label.TextColor3 = Color3.fromRGB(245, 204, 76)
	elseif progress > 0 then
		local action = if leadingId == 0
			then "衰减"
			else if leadingId == ownerId
			then "回防"
			else if leadingId ~= 0 and leadingId ~= captureId then "反攻" else "占领"
		local advantage = if leadAdvantage > 0 then string.format(" · +%d", leadAdvantage) else ""
		widget.Label.Text = string.format("%s\n%s %d%%%s", baseId, action, progress, advantage)
		widget.Label.TextColor3 = teamColor(if leadingId ~= 0 then leadingId else captureId)
	else
		widget.Label.Text = baseId .. "\n" .. (ownerData and ownerData.Name or "中立")
		widget.Label.TextColor3 = Color3.fromRGB(236, 239, 244)
	end
end

local function updateRound()
	local roundNumber = gameState:GetAttribute("RoundNumber") or 1
	local phase = gameState:GetAttribute("RoundPhase") or "Active"
	local remaining = if phase == "Active"
		then Config.RoundLimit.SecondsRemaining(
			gameState:GetAttribute("RoundEndsAt"),
			workspace:GetServerTimeNow()
		)
		else 0
	local phaseText = if phase == "Active"
		then Config.RoundLimit.FormatClock(remaining)
		else if phase == "Victory" then "胜利" else if phase == "Draw" then "平局" else "重置中"
	roundLabel.Text = string.format("ROUND %d  ·  %s", roundNumber, phaseText)
	roundLabel:SetAttribute("RoundLimitVersion", Config.RoundLimit.Version)
	roundLabel:SetAttribute("Phase", phase)
	roundLabel:SetAttribute("CountdownSeconds", remaining)
end

inputController.ClientShowAnnouncement = function(message, duration)
	announcementToken += 1
	local token = announcementToken
	announcement.Text = tostring(message)
	announcement.TextTransparency = 0
	announcement.BackgroundTransparency = 0.18
	task.delay(duration or 3, function()
		if token == announcementToken then
			announcement.TextTransparency = 1
			announcement.BackgroundTransparency = 1
		end
	end)
end

inputController.ClientFindVehicleModel = function(seat)
	local current = seat
	while current and current ~= workspace do
		if current:IsA("Model") and typeof(current:GetAttribute("VehicleId")) == "string" then
			return current
		end
		current = current.Parent
	end
	return nil
end

inputController.ClientSetFootCamera = function()
	jetCockpitController:Exit()
	currentVehicle = nil
	currentVehicleType = nil
	setSprintRequested(false, "VEHICLE")
	setAimHeld(false)
	aimAlpha = 0
	shopOpenButton.Visible = true
	loadoutRail.Visible = not shopOpen
	crosshair.Visible = not shopOpen
	gunReticle.Visible = false
	inputController.ApplyInfantryCameraMode()
	camera.FieldOfView = Config.InfantryAim.HipFieldOfView
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	rifleViewmodel:SetReloading(player:GetAttribute("Reloading") == true)
	rifleViewmodel:SetEquipped(inputController.InfantryViewmodelShouldEquip())
	refreshInputContext()
	updateLoadout()
	updateAmmo()
end

inputController.ClientSetVehicleCamera = function(vehicleModel)
	setShopOpen(false)
	setSprintRequested(false, "VEHICLE")
	setAimHeld(false)
	aimAlpha = 0
	currentVehicle = vehicleModel
	currentVehicleType = vehicleModel:GetAttribute("VehicleType")
	if currentVehicleType == "Jet" then
		jetCockpitController:Enter()
	else
		jetCockpitController:Exit()
	end
	refreshInputContext()
	shopOpenButton.Visible = false
	loadoutRail.Visible = false
	crosshair.Visible = currentVehicleType ~= "Jet"
	rifleViewmodel:SetEquipped(false)
	player.CameraMode = Enum.CameraMode.Classic
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Config.InfantryAim.HipFieldOfView
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = false

	local look = vehicleModel:GetPivot().LookVector
	cameraYaw = math.atan2(-look.X, -look.Z)
	cameraPitch = math.asin(math.clamp(look.Y, -1, 1))
	aimDirection = look
	updateAmmo()
end

inputController.ClientBindCharacter = function(character)
	setShopOpen(false)
	local humanoid = character:WaitForChild("Humanoid", 8)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	currentHumanoid = humanoid
	rifleViewmodel:BindHumanoid(humanoid)
	inputController.ClientSetFootCamera()
	humanoid.HealthChanged:Connect(function()
		updateHealth()
		updateLoadout()
	end)
	humanoid.Died:Connect(function()
		if currentHumanoid == humanoid then
			fireHeld = false
			setSprintRequested(false, "DEAD")
			setAimHeld(false)
			refreshInputContext()
			rifleViewmodel:SetEquipped(false)
			updateHealth()
			updateLoadout()
		end
	end)
	humanoid.Seated:Connect(function(active, seat)
		if active and seat and typeof(seat:GetAttribute("VehicleId")) == "string" then
			local model = inputController.ClientFindVehicleModel(seat)
			if model then
				inputController.ClientSetVehicleCamera(model)
			end
		else
			inputController.ClientSetFootCamera()
		end
	end)
	updateHealth()
	updateLoadout()
end

inputController.ClientFlashCrosshair = function(killed)
	local color = if killed then Color3.fromRGB(255, 205, 67) else Color3.fromRGB(244, 75, 75)
	if currentVehicleType == "Jet" then
		reticleStroke.Color = color
		task.delay(0.12, function()
			reticleStroke.Color = jetReticleColor
		end)
		return
	end
	for _, line in crosshairParts do
		line.BackgroundColor3 = color
	end
	task.delay(0.12, function()
		for _, line in crosshairParts do
			line.BackgroundColor3 = crosshairBaseColor
		end
	end)
end

inputController.ClientCreateTracer = function(origin, hitPosition, teamId, weaponType, shooterUserId)
	if typeof(origin) ~= "Vector3" or typeof(hitPosition) ~= "Vector3" then
		return
	end
	local visualOrigin = worldWeaponController:PlayAcceptedShot(shooterUserId, weaponType, origin) or origin
	local distance = (hitPosition - visualOrigin).Magnitude
	if distance <= 0.1 then
		return
	end
	local tracer = Instance.new("Part")
	tracer.Name = "Tracer"
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanTouch = false
	tracer.CanQuery = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = weaponType == "Tank" and Color3.fromRGB(255, 181, 68) or teamColor(teamId)
	local thickness = weaponType == "Tank" and 0.35 or (weaponType == "Jet" and 0.18 or 0.08)
	tracer.Size = Vector3.new(thickness, thickness, distance)
	tracer.CFrame = CFrame.lookAt((visualOrigin + hitPosition) / 2, hitPosition)
	tracer.Parent = workspace
	Debris:AddItem(tracer, weaponType == "Tank" and 0.16 or 0.08)
end

inputController.ClientFireCurrentWeapon = function()
	if shopOpen or player:GetAttribute("Downed") == true then
		return
	end
	local now = os.clock()
	if currentVehicle then
		local interval = if currentVehicleType == "Tank" then Config.Vehicles.Tank.FireInterval else Config.Vehicles.Jet.FireInterval
		if now - lastLocalFireAt >= interval then
			lastLocalFireAt = now
			remotes.VehicleFire:FireServer(aimDirection)
		end
	else
		local weapon = activeLoadout().Weapon
		if now - lastLocalFireAt >= weapon.FireInterval then
			lastLocalFireAt = now
			local ammo = player:GetAttribute("Ammo") or 0
			if ammo > 0 then
				local request = InfantryShotRequest.Create(Config.InfantryShotRequest, camera.CFrame.LookVector, nil)
				if request then
					remotes.FireWeapon:FireServer(request)
					rifleViewmodel:PlayFire()
				end
			elseif player:GetAttribute("Reloading") ~= true then
				remotes.ReloadWeapon:FireServer()
			end
		end
	end
end

inputController:SetHandler("FIRE", function(phase)
	if phase == "End" then
		fireHeld = false
		return true
	end
	if shopOpen or player:GetAttribute("Downed") == true then return false end
	setSprintRequested(false, "FIRE")
	fireHeld = true
	inputController.ClientFireCurrentWeapon()
	return true
end)
inputController:SetHandler("AIM", function(phase)
	if phase == "End" then
		setAimHeld(false)
		return true
	end
	if not infantryAimAllowed() then return false end
	setAimHeld(true)
	return true
end)
inputController:SetHandler("SPRINT", function(phase)
	if phase == "End" then
		if sprintSource == "INPUT" then
			setSprintRequested(false, "INPUT")
		end
		return true
	end
	if not infantrySprintAllowed() then return false end
	setSprintRequested(true, "INPUT")
	return true
end)
inputController:SetHandler("RELOAD", function()
	if currentVehicle or shopOpen or player:GetAttribute("Downed") == true then return false end
	setSprintRequested(false, "RELOAD")
	remotes.ReloadWeapon:FireServer()
	return true
end)
inputController:SetHandler("SPOT", function()
	if shopOpen or player:GetAttribute("Downed") == true then return false end
	remotes.SpotRequest:FireServer({ Direction = camera.CFrame.LookVector })
	return true
end)
inputController:SetHandler("TACTICAL", function()
	if shopOpen or player:GetAttribute("Downed") == true or gameState:GetAttribute("RoundPhase") ~= "Active" then return false end
	if currentVehicle then
		remotes.VehicleAbility:FireServer()
	else
		setSprintRequested(false, "TACTICAL")
		remotes.ThrowTactical:FireServer({ Direction = camera.CFrame.LookVector })
	end
	return true
end)
inputController:SetHandler("INTERACT", function(phase)
	if phase == "End" then
		if reviveTargetUserId ~= 0 then
			remotes.ReviveRequest:FireServer({ Action = "Cancel" })
			reviveTargetUserId = 0
		end
		return true
	end
	if currentVehicle or shopOpen or player:GetAttribute("Downed") == true then return false end
	local target = nearestDownedTeammate()
	if not target then return false end
	setSprintRequested(false, "REVIVE")
	reviveTargetUserId = target.UserId
	remotes.ReviveRequest:FireServer({ Action = "Begin", TargetUserId = target.UserId })
	return true
end)
inputController:SetHandler("EXIT_VEHICLE", function()
	if not currentVehicle or not currentHumanoid then return false end
	remotes.ExitVehicle:FireServer()
	currentHumanoid.Sit = false
	return true
end)
inputController:SetHandler("CAMERA_MODE", function()
	if currentVehicleType == "Jet" then
		return jetCockpitController:Toggle()
	end
	if not Config.InfantryCamera.CanToggle(
		gameState:GetAttribute("RoundPhase") == "Active",
		currentVehicle == nil,
		currentHumanoid ~= nil and currentHumanoid.Health > 0,
		shopOpen,
		player:GetAttribute("Downed") == true
	) then
		return false
	end
	inputController.InfantryCameraMode = Config.InfantryCamera.NextMode(inputController.InfantryCameraMode)
	inputController.InfantryCameraRevision += 1
	return inputController.ApplyInfantryCameraMode()
end)
inputController:SetHandler("SQUAD_DEPLOY", function()
	if currentVehicle or shopOpen then return false end
	cycleSquadDeployTarget()
	return true
end)
inputController:SetHandler("SHOP_OPEN", function()
	if currentVehicle then return false end
	setShopOpen(true)
	return true
end)
inputController:SetHandler("SHOP_CLOSE", function()
	if not shopOpen then return false end
	setShopOpen(false)
	return true
end)
inputController:SetHandler("LOADOUT_NEXT", function()
	return cyclePendingLoadout(1)
end)
inputController:SetHandler("LOADOUT_PREVIOUS", function()
	return cyclePendingLoadout(-1)
end)
for hotkey = 1, 3 do
	local slot = hotkey
	inputController:SetHandler("LOADOUT_" .. tostring(slot), function()
		local loadout = Config.LoadoutByHotkey[slot]
		if not loadout then return false end
		remotes.SelectLoadout:FireServer(loadout.Id)
		return true
	end)
end
inputController:SetHandler("MUTE", function()
	audioController:ToggleMute()
	return true
end)

inputController:SetStateChangedCallback(function(mode, context)
	if sprintSource == "TOUCH" and (mode ~= "TOUCH" or context ~= "INFANTRY") then
		setSprintRequested(false, "MODE")
	end
	touchSprintHeldSeconds = 0
	applyHudLayout()
	if shopOpen and mode == "GAMEPAD" then
		GuiService.SelectedObject = if shopMode == "ROBUX" then shopRobuxTab else shopCreditsTab
	end
	updateSquadDeploy()
	updateShop()
	updateAmmo()
	updateReviveHud()
end)
refreshInputContext()
inputController:ArmCombatInputAcceptance()

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		inputController:DispatchDirect("FIRE", "Begin", input)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		inputController:DispatchDirect("AIM", "Begin", input)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		inputController:DispatchDirect("FIRE", "End", input)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		inputController:DispatchDirect("AIM", "End", input)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if currentVehicle and input.UserInputType == Enum.UserInputType.MouseMovement then
		cameraYaw -= input.Delta.X * 0.0026
		cameraPitch = math.clamp(cameraPitch - input.Delta.Y * 0.0026, -1.05, 1.05)
	end
end)

inputController.ClientInfantryMovementEvidence = function()
	local humanoid = currentHumanoid
	local character = humanoid and humanoid.Parent
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local moveDirection = if humanoid then humanoid.MoveDirection else Vector3.zero
	local magnitude = math.clamp(moveDirection.Magnitude, 0, 1)
	local forwardIntent = 0
	if magnitude > 0.001 and root and root:IsA("BasePart") then
		local moveHorizontal = Vector3.new(moveDirection.X, 0, moveDirection.Z)
		local look = root.CFrame.LookVector
		local lookHorizontal = Vector3.new(look.X, 0, look.Z)
		if moveHorizontal.Magnitude > 0.001 and lookHorizontal.Magnitude > 0.001 then
			forwardIntent = moveHorizontal.Unit:Dot(lookHorizontal.Unit)
		end
	end
	return magnitude, forwardIntent
end

inputController.ClientUpdateTouchAutoSprint = function(deltaTime, magnitude, forwardIntent)
	if inputController:GetMode() ~= "TOUCH"
		or inputController:GetContext() ~= "INFANTRY"
		or not infantrySprintAllowed()
	then
		touchSprintHeldSeconds = 0
		if sprintSource == "TOUCH" then
			setSprintRequested(false, "TOUCH")
		end
		return
	end
	local engageCandidate = magnitude >= Config.InfantryMovement.TouchEngageMagnitude
		and forwardIntent >= Config.InfantryMovement.MinimumForwardIntent
	if engageCandidate then
		touchSprintHeldSeconds = math.min(
			Config.InfantryMovement.TouchEngageSeconds + 0.1,
			touchSprintHeldSeconds + math.min(deltaTime, 0.1)
		)
	elseif sprintSource ~= "TOUCH" then
		touchSprintHeldSeconds = 0
	end
	local active = sprintSource == "TOUCH" and sprintRequested
	local shouldSprint = Config.InfantryMovement.TouchShouldSprint(
		active,
		magnitude,
		forwardIntent,
		touchSprintHeldSeconds
	)
	if shouldSprint ~= active then
		setSprintRequested(shouldSprint, "TOUCH")
		if not shouldSprint then
			touchSprintHeldSeconds = 0
		end
	end
end

RunService.RenderStepped:Connect(function(deltaTime)
	if gameState:GetAttribute("RoundPhase") == "Active"
		and os.clock() >= (tonumber(roundLabel:GetAttribute("NextCountdownAt")) or 0)
	then
		roundLabel:SetAttribute("NextCountdownAt", os.clock() + 0.25)
		updateRound()
	end
	if debriefOverlay.Visible and os.clock() >= nextDebriefCountdownAt then
		nextDebriefCountdownAt = os.clock() + 0.1
		updateDebriefCountdown()
	end
	if os.clock() >= nextReviveScanAt then
		nextReviveScanAt = os.clock() + 0.1
		updateReviveHud()
	end
	local movementMagnitude, movementForwardIntent = inputController.ClientInfantryMovementEvidence()
	inputController:ObserveInfantryMovement(movementMagnitude, movementForwardIntent)
	inputController.ClientUpdateTouchAutoSprint(deltaTime, movementMagnitude, movementForwardIntent)
	if currentVehicle and currentVehicle.Parent then
		local yawDelta, pitchDelta = inputController:ConsumeVehicleLook(deltaTime)
		cameraYaw += yawDelta
		cameraPitch = math.clamp(cameraPitch + pitchDelta, -1.05, 1.05)
		aimDirection = CFrame.fromOrientation(cameraPitch, cameraYaw, 0).LookVector
		local pivot = currentVehicle:GetPivot()
		local target = pivot.Position + Vector3.new(0, currentVehicleType == "Tank" and 4 or 2, 0)
		local cameraPosition
		if currentVehicleType == "Tank" then
			local flatAim = Vector3.new(aimDirection.X, 0, aimDirection.Z)
			if flatAim.Magnitude < 0.1 then
				flatAim = Vector3.new(pivot.LookVector.X, 0, pivot.LookVector.Z)
			end
			cameraPosition = target - flatAim.Unit * 28 + Vector3.new(0, 9, 0)
		elseif jetCockpitController:IsCockpit() then
			cameraPosition = jetCockpitController:GetCockpitCameraPosition(pivot)
		else
			cameraPosition = target - pivot.LookVector * 43 + Vector3.new(0, 12, 0)
		end
		local targetFov = 70
		if currentVehicleType == "Jet" then
			local speed = currentVehicle:GetAttribute("Speed") or 0
			local boost = currentVehicle:GetAttribute("AbilityActive") == true
			local speedCap = currentVehicle:GetAttribute("AbilitySpeedCap") or Config.Vehicles.Jet.MaxSpeed
			targetFov = jetCockpitController:ResolveTargetFieldOfView(speed, boost, speedCap)
		end
		camera.FieldOfView += (targetFov - camera.FieldOfView) * (1 - math.exp(-8 * deltaTime))
		camera.CFrame = if currentVehicleType == "Jet" and jetCockpitController:IsCockpit()
			then CFrame.lookAt(cameraPosition, cameraPosition + aimDirection * 90, pivot.UpVector)
			else CFrame.lookAt(cameraPosition, target + aimDirection * 90)

		if currentVehicleType == "Jet" then
			jetCockpitController:Update(currentVehicle, pivot, targetFov)
			local muzzle = currentVehicle:FindFirstChild("Muzzle")
			local gunOrigin = if muzzle and muzzle:IsA("BasePart") then muzzle.Position else pivot.Position
			local point, onScreen = camera:WorldToScreenPoint(gunOrigin + pivot.LookVector * 600)
			gunReticle.Visible = onScreen and point.Z > 0
			gunReticle.Position = UDim2.fromOffset(point.X, point.Y)
		else
			gunReticle.Visible = false
		end

		local automationOwnsInput = RunService:IsStudio()
			and ReplicatedStorage:FindFirstChild("MultiplayerTest") ~= nil
			and player:GetAttribute("StudioAutomationInput") == true
		local now = os.clock()
		if not automationOwnsInput and now - lastAimSentAt >= 0.08 then
			lastAimSentAt = now
			local throttle, steer = inputController:GetVehicleAxes(currentHumanoid, pivot)
			remotes.VehicleAim:FireServer(aimDirection, throttle, steer)
		end
		updateAmmo()
	elseif currentVehicle then
		inputController.ClientSetFootCamera()
	else
		updateAimPresentation(deltaTime)
	end

	if fireHeld and (currentVehicle ~= nil or activeLoadout().Weapon.FireMode == "Auto") then
		inputController.ClientFireCurrentWeapon()
	end
end)

remotes.ShotFX.OnClientEvent:Connect(inputController.ClientCreateTracer)
remotes.HitConfirm.OnClientEvent:Connect(inputController.ClientFlashCrosshair)
remotes.Announcement.OnClientEvent:Connect(inputController.ClientShowAnnouncement)
remotes.KillFeed.OnClientEvent:Connect(addKillFeedEvent)

player:GetAttributeChangedSignal("FactionId"):Connect(updateTeam)
for _, attribute in { "SquadKey", "SquadNumber", "SquadSlot", "SquadLeader" } do
	player:GetAttributeChangedSignal(attribute):Connect(updateSquadDeploy)
end
for _, attribute in { "SquadDeployTargetUserId", "SquadDeployStatus", "SquadDeployRevision" } do
	player:GetAttributeChangedSignal(attribute):Connect(updateSquadDeploy)
end
for _, attribute in {
	"EconomyReady",
	"RoundScore",
	"SessionScore",
	"Credits",
	"Kills",
	"Deaths",
	"SalaryStatus",
	"SalaryRemaining",
	"SalaryRequired",
	"SalaryActivitySource",
	"SalaryActivitySerial",
	"SalaryGraceRemaining",
	"SalaryTrustedRequired",
	"ReserveStipendStatus",
	"ReserveStipendRemaining",
	"ReserveStipendRoundCount",
	"ReserveStipendRoundCap",
	"RewardSerial",
} do
	player:GetAttributeChangedSignal(attribute):Connect(updateScore)
end
player:GetAttributeChangedSignal("DirectiveRevision"):Connect(updateDirective)
for _, attribute in {
	"ShopReady",
	"PersistenceReady",
	"PersistenceStatus",
	"PersistenceMode",
	"PersistenceCloudVerified",
	"PersistenceCloudHealthCode",
	"LastPersistenceError",
	"PersistenceLockStatus",
	"ShopRevision",
	"VehicleDeploymentRevision",
	"OwnedItemCount",
	"EquippedArmorId",
	"ActiveArmorId",
	"LastShopCode",
	"LastShopItemId",
	"EquippedTacticalId",
	"ActiveTacticalId",
	"EquippedVehicleId",
	"TacticalCharges",
	"TacticalMaxCharges",
} do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		updateShop()
		updatePersistenceWarning()
		if attribute == "PersistenceCloudVerified" then
			developerProductUi.RefreshInfo()
		end
	end)
end
for _, itemId in Config.Shop.ItemOrder do
	player:GetAttributeChangedSignal("Owns_" .. itemId):Connect(function()
		updateShop()
		updateLoadout()
	end)
end
for _, attribute in { "MonetizationReady", "MonetizationRevision" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		updateShop()
		updatePremiumTheme()
	end)
end
for _, passKey in Config.Monetization.PassOrder do
	player:GetAttributeChangedSignal("PassConfigured_" .. passKey):Connect(function()
		updateShop()
		updatePremiumTheme()
	end)
	player:GetAttributeChangedSignal("PassQueryStatus_" .. passKey):Connect(function()
		updateShop()
		updatePremiumTheme()
	end)
	player:GetAttributeChangedSignal("OwnsPass_" .. passKey):Connect(function()
		updateShop()
		updatePremiumTheme()
	end)
end
for _, attribute in {
	"MonetizationCatalogStatus",
	"MonetizationProductCatalogStatus",
	"MonetizationMode",
	"MonetizationEnabled",
	"DeveloperProductsEnabled",
	"MarketplacePassCatalogAuditCode",
	"MarketplaceProductCatalogAuditCode",
	"MarketplaceDeveloperProductUniverseCatalogVerified",
	"PersistenceCloudHealthReady",
	"PersistenceCloudHealthCode",
	"MarketplaceReceiptPersistenceCloudReady",
	"MarketplaceReceiptPersistenceCloudCode",
} do
	gameState:GetAttributeChangedSignal(attribute):Connect(function()
		updateShop()
		if attribute == "MonetizationEnabled" then
			refreshPremiumProductInfo()
		elseif attribute == "DeveloperProductsEnabled" then
			developerProductUi.RefreshInfo()
		end
	end)
end
player:GetAttributeChangedSignal("Credits"):Connect(updateShop)
player:GetAttributeChangedSignal("DeveloperProductGrantSerial"):Connect(function()
	local amount = math.max(0, math.floor(tonumber(player:GetAttribute("LastDeveloperProductCredits")) or 0))
	local productKey = player:GetAttribute("LastDeveloperProductKey")
	if amount > 0 and typeof(productKey) == "string" and Config.Monetization.Products[productKey] then
		shopFeedback = "服务器收据已确认：C" .. tostring(amount) .. " 已到账"
	end
	updateShop()
end)
player:GetAttributeChangedSignal("ActiveTacticalId"):Connect(updateAmmo)
player:GetAttributeChangedSignal("TacticalCharges"):Connect(updateAmmo)
statusPanel:GetAttributeChangedSignal("EconomyCompact"):Connect(function()
	updateHealth()
	updateScore()
end)
player:GetAttributeChangedSignal("Ammo"):Connect(updateAmmo)
player:GetAttributeChangedSignal("MaxAmmo"):Connect(updateAmmo)
player:GetAttributeChangedSignal("ReserveAmmo"):Connect(updateAmmo)
player:GetAttributeChangedSignal("MaxReserveAmmo"):Connect(updateAmmo)
player:GetAttributeChangedSignal("Reloading"):Connect(updateReloadState)
for _, attribute in { "Downed", "DownedUntil", "ReviveProgress", "ReviveTargetUserId" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if player:GetAttribute("Downed") == true then
			fireHeld = false
			setSprintRequested(false, "DOWNED")
			setAimHeld(false)
			rifleViewmodel:SetEquipped(false)
		elseif currentHumanoid and currentHumanoid.Health > 0 and not currentVehicle and not shopOpen then
			rifleViewmodel:SetEquipped(inputController.InfantryViewmodelShouldEquip())
		end
		refreshInputContext()
		updateReviveHud()
	end)
end
player:GetAttributeChangedSignal("ActiveLoadoutId"):Connect(function()
	updateLoadout()
	updateAmmo()
end)
player:GetAttributeChangedSignal("PendingLoadoutId"):Connect(updateLoadout)
for _, attribute in { "LastLoadoutCode", "LastLoadoutId", "LoadoutSelectionSerial" } do
	player:GetAttributeChangedSignal(attribute):Connect(updateLoadout)
end
loadoutRail:GetAttributeChangedSignal("Expanded"):Connect(updateLoadout)

for _, baseData in Config.Bases do
	basesState:WaitForChild(baseData.Id):GetAttributeChangedSignal("CaptureRevision"):Connect(function()
		updateBase(baseData.Id)
	end)
	updateBase(baseData.Id)
end

for _, attribute in { "OwnerTeamId", "CaptureTeamId", "CaptureProgress", "Contested", "Active" } do
	centralObjectiveState:GetAttributeChangedSignal(attribute):Connect(updateCentralObjective)
end

gameState:GetAttributeChangedSignal("RoundNumber"):Connect(updateRound)
gameState:GetAttributeChangedSignal("RoundEndsAt"):Connect(updateRound)
gameState:GetAttributeChangedSignal("RoundNumber"):Connect(clearKillFeed)
gameState:GetAttributeChangedSignal("RoundPhase"):Connect(function()
	local phase = gameState:GetAttribute("RoundPhase")
	killFeed.Visible = phase == "Active"
	if phase == "Resetting" then
		clearKillFeed()
	end
	if gameState:GetAttribute("RoundPhase") ~= "Active" and shopOpen then
		setShopOpen(false)
	end
	if gameState:GetAttribute("RoundPhase") ~= "Active" then
		setSprintRequested(false, "ROUND")
	end
	refreshInputContext()
	updateRound()
	updateRoundDebrief()
	updatePremiumTheme()
end)
roundDebriefState:GetAttributeChangedSignal("Revision"):Connect(updateRoundDebrief)

player.CharacterAdded:Connect(inputController.ClientBindCharacter)
if player.Character then
	task.defer(inputController.ClientBindCharacter, player.Character)
end

updateTeam()
updateSquad()
updateSquadDeploy()
updateScore()
updateShop()
updatePersistenceWarning()
updateLoadout()
updateReloadState()
updateRound()
updateRoundDebrief()
updatePremiumTheme()
updateCentralObjective()
updateDirective()
spotController:Start()
reviveMarkerController:Start()
squadMarkerController:Start()
performanceQualityController:Start()
worldEffectQualityController:Start()
performanceQualityController.VehicleVisualLod:Start()
performanceQualityController.InfantryDamageFeedback:Start()
weatherController:Start()
tacticalCompassController:Start()
audioController:Start()
inputController.HapticFeedback:Start()
supporterBadgeController:Start()
worldWeaponController:Start()
gui:SetAttribute("Ready", true)
