--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local VehicleVisualLodController = {}
VehicleVisualLodController.__index = VehicleVisualLodController

local function disconnectAll(connections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

function VehicleVisualLodController.new(spec, gui, qualityController, services)
	local resolvedServices = if typeof(services) == "table" then services else {}
	local self = setmetatable({}, VehicleVisualLodController)
	self.Spec = spec
	self.Gui = gui
	self.Workspace = resolvedServices.Workspace or Workspace
	self.RunService = resolvedServices.RunService or RunService
	self.LocalPlayer = resolvedServices.LocalPlayer or Players.LocalPlayer
	self.ProfileId = "HIGH"
	self.RefreshSeconds = spec.ResolveProfile("HIGH").RefreshSeconds
	self.Accumulator = 0
	self.Tracked = {}
	self.Connections = {}
	self.Revision = 0
	self.Started = false

	local telemetry = Instance.new("Folder")
	telemetry.Name = "TriFrontVehicleVisualLod"
	telemetry:SetAttribute("Ready", false)
	telemetry:SetAttribute("SpecVersion", spec.Version)
	telemetry:SetAttribute("Mode", spec.Mode)
	telemetry:SetAttribute("QualityProfile", self.ProfileId)
	telemetry:SetAttribute("RefreshSeconds", self.RefreshSeconds)
	telemetry:SetAttribute("TrackedVehicleCount", 0)
	telemetry:SetAttribute("TrackedPartCount", 0)
	telemetry:SetAttribute("CorePartCount", 0)
	telemetry:SetAttribute("SecondaryPartCount", 0)
	telemetry:SetAttribute("DetailPartCount", 0)
	telemetry:SetAttribute("VisibleScalablePartCount", 0)
	telemetry:SetAttribute("CulledScalablePartCount", 0)
	telemetry:SetAttribute("LocalOccupiedVehicleCount", 0)
	telemetry:SetAttribute("CameraAvailable", false)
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

function VehicleVisualLodController:_vehicleModel(part)
	local current = part.Parent
	while current and current ~= self.Workspace do
		if current:IsA("Model")
			and self.Spec.IsVehicleType(
				current:GetAttribute(self.Spec.VehicleTypeAttribute)
			)
			and typeof(current:GetAttribute(self.Spec.VehicleIdAttribute)) == "string"
		then
			return current
		end
		current = current.Parent
	end
	return nil
end

function VehicleVisualLodController:_effectiveTier(part)
	local tier = part:GetAttribute(self.Spec.TierAttribute)
	if not self.Spec.IsTier(tier)
		or part:GetAttribute(self.Spec.VersionAttribute) ~= self.Spec.Version
	then
		return "CORE"
	end
	if tier ~= "CORE"
		and (
			part.CanCollide
			or part.CanQuery
			or part:GetAttribute("FactionTint") == true
		)
	then
		return "CORE"
	end
	return tier
end

function VehicleVisualLodController:_setVisible(record, visible)
	local modifier = if visible then record.BaselineLocalTransparencyModifier else 1
	if record.Part.LocalTransparencyModifier ~= modifier then
		record.Part.LocalTransparencyModifier = modifier
	end
	record.Visible = visible
end

function VehicleVisualLodController:_publish(cameraAvailable)
	local vehicles = {}
	local occupiedVehicles = {}
	local trackedPartCount = 0
	local corePartCount = 0
	local secondaryPartCount = 0
	local detailPartCount = 0
	local visibleScalablePartCount = 0
	local culledScalablePartCount = 0
	for part, record in self.Tracked do
		if part.Parent and part:IsDescendantOf(self.Workspace) then
			trackedPartCount += 1
			vehicles[record.Model] = true
			if record.LocalOccupied then
				occupiedVehicles[record.Model] = true
			end
			local tier = record.Tier
			if tier == "CORE" then
				corePartCount += 1
			elseif tier == "SECONDARY" then
				secondaryPartCount += 1
				if record.Visible then
					visibleScalablePartCount += 1
				else
					culledScalablePartCount += 1
				end
			elseif tier == "DETAIL" then
				detailPartCount += 1
				if record.Visible then
					visibleScalablePartCount += 1
				else
					culledScalablePartCount += 1
				end
			end
		end
	end
	local trackedVehicleCount = 0
	for _ in vehicles do
		trackedVehicleCount += 1
	end
	local localOccupiedVehicleCount = 0
	for _ in occupiedVehicles do
		localOccupiedVehicleCount += 1
	end
	self.Telemetry:SetAttribute("Ready", self.Started)
	self.Telemetry:SetAttribute("SpecVersion", self.Spec.Version)
	self.Telemetry:SetAttribute("Mode", self.Spec.Mode)
	self.Telemetry:SetAttribute("QualityProfile", self.ProfileId)
	self.Telemetry:SetAttribute("RefreshSeconds", self.RefreshSeconds)
	self.Telemetry:SetAttribute("TrackedVehicleCount", trackedVehicleCount)
	self.Telemetry:SetAttribute("TrackedPartCount", trackedPartCount)
	self.Telemetry:SetAttribute("CorePartCount", corePartCount)
	self.Telemetry:SetAttribute("SecondaryPartCount", secondaryPartCount)
	self.Telemetry:SetAttribute("DetailPartCount", detailPartCount)
	self.Telemetry:SetAttribute("VisibleScalablePartCount", visibleScalablePartCount)
	self.Telemetry:SetAttribute("CulledScalablePartCount", culledScalablePartCount)
	self.Telemetry:SetAttribute("LocalOccupiedVehicleCount", localOccupiedVehicleCount)
	self.Telemetry:SetAttribute("CameraAvailable", cameraAvailable == true)
	self.Telemetry:SetAttribute("Revision", self.Revision)
end

function VehicleVisualLodController:_applyAll()
	local camera = self.Workspace.CurrentCamera
	local cameraAvailable = camera ~= nil
	local cameraPosition = if camera then camera.CFrame.Position else nil
	local localUserId = if self.LocalPlayer then self.LocalPlayer.UserId else 0
	local stale = {}
	for part, record in self.Tracked do
		if not part.Parent or not part:IsDescendantOf(self.Workspace) then
			table.insert(stale, part)
		else
			local tier = self:_effectiveTier(part)
			local model = record.Model
			local root = model.PrimaryPart
			local localOccupied = localUserId > 0
				and model:GetAttribute(self.Spec.DriverUserIdAttribute) == localUserId
			local visible = true
			if cameraPosition and root and root:IsDescendantOf(self.Workspace) then
				local distance = (cameraPosition - root.Position).Magnitude
				local decision = self.Spec.ResolveVisibility(
					self.ProfileId,
					tier,
					distance,
					localOccupied,
					record.Visible
				)
				visible = decision.Visible
			end
			record.Tier = tier
			record.LocalOccupied = localOccupied
			self:_setVisible(record, visible)
		end
	end
	for _, part in stale do
		self:_untrack(part)
	end
	self.Revision += 1
	self:_publish(cameraAvailable)
end

function VehicleVisualLodController:_untrack(part)
	local record = self.Tracked[part]
	if not record then
		return
	end
	self.Tracked[part] = nil
	disconnectAll(record.Connections)
	if part.Parent then
		part.LocalTransparencyModifier = record.BaselineLocalTransparencyModifier
	end
end

function VehicleVisualLodController:_track(part)
	if self.Tracked[part]
		or part:GetAttribute(self.Spec.VersionAttribute) ~= self.Spec.Version
		or not self.Spec.IsTier(part:GetAttribute(self.Spec.TierAttribute))
	then
		return
	end
	local trackedCount = 0
	for _ in self.Tracked do
		trackedCount += 1
	end
	if trackedCount >= self.Spec.MaximumTrackedParts then
		return
	end
	local model = self:_vehicleModel(part)
	if not model then
		return
	end
	local record = {
		Part = part,
		Model = model,
		Tier = self:_effectiveTier(part),
		BaselineLocalTransparencyModifier = part.LocalTransparencyModifier,
		Visible = nil,
		LocalOccupied = false,
		Connections = {},
	}
	self.Tracked[part] = record
	table.insert(record.Connections, part.AncestryChanged:Connect(function()
		task.defer(function()
			if self.Tracked[part] == record
				and (not part.Parent or not part:IsDescendantOf(self.Workspace))
			then
				self:_untrack(part)
				self.Revision += 1
				self:_publish(self.Workspace.CurrentCamera ~= nil)
			end
		end)
	end))
	self:_setVisible(record, true)
end

function VehicleVisualLodController:_consider(instance)
	if instance:IsA("BasePart") then
		self:_track(instance)
	end
end

function VehicleVisualLodController:_applyQuality(profile)
	local lodProfile = profile and self.Spec.ResolveProfile(profile.Id)
		or self.Spec.ResolveProfile("HIGH")
	self.ProfileId = lodProfile.Id
	self.RefreshSeconds = lodProfile.RefreshSeconds
	self.Accumulator = 0
	self:_applyAll()
end

function VehicleVisualLodController:Start()
	if self.Started then
		return
	end
	self.Started = true
	table.insert(self.Connections, self.Workspace.DescendantAdded:Connect(function(instance)
		task.defer(function()
			if self.Started and instance.Parent then
				self:_consider(instance)
			end
		end)
	end))
	for _, instance in self.Workspace:GetDescendants() do
		self:_consider(instance)
	end
	table.insert(self.Connections, self.RunService.RenderStepped:Connect(function(deltaTime)
		self.Accumulator += math.max(0, deltaTime)
		if self.Accumulator >= self.RefreshSeconds then
			self.Accumulator %= self.RefreshSeconds
			self:_applyAll()
		end
	end))
	self:_applyAll()
end

function VehicleVisualLodController:Destroy()
	disconnectAll(self.Connections)
	local parts = {}
	for part in self.Tracked do
		table.insert(parts, part)
	end
	for _, part in parts do
		self:_untrack(part)
	end
	self.Started = false
	self.Revision += 1
	self:_publish(self.Workspace.CurrentCamera ~= nil)
end

return VehicleVisualLodController
