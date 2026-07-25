--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SquadMarkerController = {}
SquadMarkerController.__index = SquadMarkerController

function SquadMarkerController.new(spec, localPlayer, hud)
	local self = setmetatable({}, SquadMarkerController)
	self.Spec = spec
	self.LocalPlayer = localPlayer
	self.Markers = {}
	self.NextUpdateAt = 0
	local folder = Instance.new("Folder")
	folder.Name = "TriFrontSquadMarkers"
	folder.Parent = hud
	self.Folder = folder
	return self
end

function SquadMarkerController:_destroy(targetPlayer)
	local marker = self.Markers[targetPlayer]
	if marker then marker:Destroy() end
	self.Markers[targetPlayer] = nil
end

function SquadMarkerController:_create(targetPlayer, adornee)
	local marker = Instance.new("BillboardGui")
	marker.Name = "Squad_" .. tostring(targetPlayer.UserId)
	marker.Size = UDim2.fromOffset(110, 33)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0)
	marker.AlwaysOnTop = true
	marker.LightInfluence = 0
	marker.MaxDistance = self.Spec.MarkerMaxDistance
	marker.Adornee = adornee
	marker:SetAttribute("TargetUserId", targetPlayer.UserId)
	marker.Parent = self.Folder
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(13, 23, 32)
	label.BackgroundTransparency = 0.18
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(105, 220, 255)
	label.TextSize = 11
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = marker
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(76, 181, 221)
	stroke.Thickness = 1
	stroke.Transparency = 0.25
	stroke.Parent = label
	self.Markers[targetPlayer] = marker
	return marker
end

function SquadMarkerController:_update()
	local squadKey = self.LocalPlayer:GetAttribute("SquadKey")
	local localCharacter = self.LocalPlayer.Character
	local localRoot = localCharacter and localCharacter:FindFirstChild("HumanoidRootPart")
	local seen = {}
	for _, targetPlayer in Players:GetPlayers() do
		local character = targetPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local head = character and character:FindFirstChild("Head")
		local show = targetPlayer ~= self.LocalPlayer
			and typeof(squadKey) == "string" and squadKey ~= ""
			and targetPlayer:GetAttribute("SquadKey") == squadKey
			and targetPlayer:GetAttribute("Downed") ~= true
			and humanoid ~= nil and humanoid.Health > 0
			and root ~= nil and root:IsA("BasePart")
			and head ~= nil and head:IsA("BasePart")
		if show then
			seen[targetPlayer] = true
			local marker = self.Markers[targetPlayer] or self:_create(targetPlayer, head)
			marker.Adornee = head
			local distance = if localRoot and localRoot:IsA("BasePart") then (root.Position - localRoot.Position).Magnitude else 0
			local healthRatio = if humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
			local leader = targetPlayer:GetAttribute("SquadLeader") == true
			local label = marker:FindFirstChild("Label")
			if label and label:IsA("TextLabel") then
				label.Text = string.format("%s%s · %.0f · %d%%", if leader then "★ " else "", targetPlayer.DisplayName, distance, math.floor(healthRatio * 100 + 0.5))
			end
			marker:SetAttribute("Distance", distance)
			marker:SetAttribute("HealthRatio", healthRatio)
			marker:SetAttribute("Leader", leader)
		end
	end
	for targetPlayer in self.Markers do
		if not seen[targetPlayer] then self:_destroy(targetPlayer) end
	end
end

function SquadMarkerController:Start()
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now >= self.NextUpdateAt then
			self.NextUpdateAt = now + 0.12
			self:_update()
		end
	end)
end

return SquadMarkerController
