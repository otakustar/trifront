--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ReviveMarkerController = {}
ReviveMarkerController.__index = ReviveMarkerController

local function round(instance, scale, offset)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, offset)
	corner.Parent = instance
end

function ReviveMarkerController.new(spec, localPlayer, hud)
	local self = setmetatable({}, ReviveMarkerController)
	self.Spec = spec
	self.LocalPlayer = localPlayer
	self.Markers = {}
	self.NextUpdateAt = 0
	local folder = hud:FindFirstChild("TriFrontReviveMarkers")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "TriFrontReviveMarkers"
		folder.Parent = hud
	end
	self.Folder = folder
	return self
end

function ReviveMarkerController:_destroy(targetPlayer)
	local marker = self.Markers[targetPlayer]
	if marker then
		marker:Destroy()
		self.Markers[targetPlayer] = nil
	end
end

function ReviveMarkerController:_create(targetPlayer, adornee)
	local marker = Instance.new("BillboardGui")
	marker.Name = "Revive_" .. tostring(targetPlayer.UserId)
	marker.Size = UDim2.fromOffset(150, 58)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 3.8, 0)
	marker.AlwaysOnTop = true
	marker.LightInfluence = 0
	marker.MaxDistance = self.Spec.MarkerMaxDistance
	marker.Adornee = adornee
	marker:SetAttribute("TargetUserId", targetPlayer.UserId)
	marker.Parent = self.Folder

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = Color3.fromRGB(12, 16, 23)
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Parent = marker
	round(panel, 0, 8)

	local stroke = Instance.new("UIStroke")
	stroke.Name = "Stroke"
	stroke.Color = Color3.fromRGB(244, 93, 86)
	stroke.Thickness = 1.5
	stroke.Transparency = 0.08
	stroke.Parent = panel

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.Position = UDim2.fromOffset(7, 5)
	icon.Size = UDim2.fromOffset(34, 34)
	icon.BackgroundColor3 = Color3.fromRGB(181, 49, 49)
	icon.BorderSizePixel = 0
	icon.Font = Enum.Font.GothamBold
	icon.Text = "+"
	icon.TextColor3 = Color3.fromRGB(255, 255, 255)
	icon.TextSize = 27
	icon.Parent = panel
	round(icon, 1, 0)

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.fromOffset(47, 4)
	title.Size = UDim2.new(1, -53, 0, 25)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.Text = "救援 " .. targetPlayer.DisplayName
	title.TextColor3 = Color3.fromRGB(248, 242, 242)
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Parent = panel

	local detail = Instance.new("TextLabel")
	detail.Name = "Detail"
	detail.Position = UDim2.fromOffset(47, 26)
	detail.Size = UDim2.new(1, -53, 0, 17)
	detail.BackgroundTransparency = 1
	detail.Font = Enum.Font.GothamMedium
	detail.TextColor3 = Color3.fromRGB(207, 214, 225)
	detail.TextSize = 11
	detail.TextXAlignment = Enum.TextXAlignment.Left
	detail.Parent = panel

	local track = Instance.new("Frame")
	track.Name = "ProgressTrack"
	track.Position = UDim2.new(0, 7, 1, -9)
	track.Size = UDim2.new(1, -14, 0, 4)
	track.BackgroundColor3 = Color3.fromRGB(58, 65, 77)
	track.BorderSizePixel = 0
	track.Parent = panel
	round(track, 1, 0)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(91, 214, 146)
	fill.BorderSizePixel = 0
	fill.Parent = track
	round(fill, 1, 0)

	self.Markers[targetPlayer] = marker
	return marker
end

function ReviveMarkerController:_update()
	local localCharacter = self.LocalPlayer.Character
	local localRoot = localCharacter and localCharacter:FindFirstChild("HumanoidRootPart")
	local localTeamId = self.LocalPlayer:GetAttribute("FactionId")
	local seen = {}
	for _, targetPlayer in Players:GetPlayers() do
		local targetCharacter = targetPlayer.Character
		local adornee = targetCharacter and (targetCharacter:FindFirstChild("Head") or targetCharacter:FindFirstChild("HumanoidRootPart"))
		local shouldShow = targetPlayer ~= self.LocalPlayer
			and localTeamId ~= nil
			and targetPlayer:GetAttribute("FactionId") == localTeamId
			and targetPlayer:GetAttribute("Downed") == true
			and adornee ~= nil
			and adornee:IsA("BasePart")
		if shouldShow then
			seen[targetPlayer] = true
			local marker = self.Markers[targetPlayer] or self:_create(targetPlayer, adornee)
			marker.Adornee = adornee
			local panel = marker:FindFirstChild("Panel")
			local detail = panel and panel:FindFirstChild("Detail")
			local stroke = panel and panel:FindFirstChild("Stroke")
			local icon = panel and panel:FindFirstChild("Icon")
			local track = panel and panel:FindFirstChild("ProgressTrack")
			local fill = track and track:FindFirstChild("Fill")
			local targetRoot = targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
			local distance = if localRoot and localRoot:IsA("BasePart") and targetRoot and targetRoot:IsA("BasePart")
				then (targetRoot.Position - localRoot.Position).Magnitude
				else 0
			local remaining = math.max(0, (tonumber(targetPlayer:GetAttribute("DownedUntil")) or 0) - Workspace:GetServerTimeNow())
			local progress = math.clamp(tonumber(targetPlayer:GetAttribute("ReviveProgress")) or 0, 0, 1)
			local active = progress > 0 or (tonumber(targetPlayer:GetAttribute("BeingRevivedBy")) or 0) ~= 0
			if detail and detail:IsA("TextLabel") then
				detail.Text = if active
					then string.format("救援中 %d%% · %.0f studs", math.floor(progress * 100 + 0.5), distance)
					else string.format("%.1fs · %.0f studs", remaining, distance)
			end
			if fill and fill:IsA("Frame") then
				fill.Size = UDim2.new(progress, 0, 1, 0)
			end
			local accent = if active then Color3.fromRGB(91, 214, 146) else Color3.fromRGB(244, 93, 86)
			if stroke and stroke:IsA("UIStroke") then
				stroke.Color = accent
			end
			if icon and icon:IsA("TextLabel") then
				icon.BackgroundColor3 = if active then Color3.fromRGB(38, 139, 91) else Color3.fromRGB(181, 49, 49)
			end
			marker:SetAttribute("Distance", distance)
			marker:SetAttribute("Remaining", remaining)
			marker:SetAttribute("Progress", progress)
			marker:SetAttribute("ActiveRevive", active)
		end
	end
	for targetPlayer in self.Markers do
		if not seen[targetPlayer] then
			self:_destroy(targetPlayer)
		end
	end
end

function ReviveMarkerController:Start()
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now >= self.NextUpdateAt then
			self.NextUpdateAt = now + 0.1
			self:_update()
		end
	end)
end

return ReviveMarkerController
