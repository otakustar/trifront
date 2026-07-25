--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

local DestructionService = {}
DestructionService.__index = DestructionService

local activeStudioTestInstance = nil

function DestructionService.GetStudioTestInstance()
	if not RunService:IsStudio() then return nil end
	return activeStudioTestInstance
end

local function multiplayerSmokeGate()
	if not RunService:IsStudio() then return false end
	local ok, args = pcall(function() return StudioTestService:GetTestArgs() end)
	return ok and typeof(args) == "table" and args.Protocol == "TriFrontMultiplayerSmoke"
end

local function createPart(model, name, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = true
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

function DestructionService.new(config, gameState, mapService)
	local self = setmetatable({}, DestructionService)
	self.Config = config
	self.Spec = config.Destruction
	self.GameState = gameState
	self.MapService = mapService
	self.Covers = {}
	self.Folder = nil
	self.StateFolder = nil
	self.Revision = 0
	return self
end

function DestructionService:_commit(record, source)
	self.Revision += 1
	record.Model:SetAttribute("Health", record.Health)
	record.Model:SetAttribute("Destroyed", record.Destroyed)
	record.Model:SetAttribute("LastDamageSource", source or "")
	record.Model:SetAttribute("Revision", self.Revision)
	record.State:SetAttribute("Health", record.Health)
	record.State:SetAttribute("Destroyed", record.Destroyed)
	record.State:SetAttribute("LastDamageSource", source or "")
	record.State:SetAttribute("Revision", self.Revision)
	self.GameState:SetAttribute("DestructionRevision", self.Revision)
end

function DestructionService:_setDestroyedVisual(record)
	for index, partRecord in record.Parts do
		local part = partRecord.Part
		local sideways = ((index % 3) - 1) * 0.8
		part.CFrame = partRecord.CFrame
			* CFrame.new(sideways, -1.2 - (index % 2) * 0.55, (index % 2 == 0) and 0.8 or -0.6)
			* CFrame.Angles(math.rad(18 + index * 3), math.rad((index % 2 == 0) and 12 or -14), math.rad(sideways * 9))
		part.CanCollide = false
		part.CanQuery = false
		part.Transparency = math.min(0.55, partRecord.Transparency + 0.18)
	end
end

function DestructionService:_restoreVisual(record)
	for _, partRecord in record.Parts do
		local part = partRecord.Part
		part.CFrame = partRecord.CFrame
		part.CanCollide = partRecord.CanCollide
		part.CanQuery = partRecord.CanQuery
		part.Transparency = partRecord.Transparency
	end
end

function DestructionService:_buildCover(parent, stateParent, id, cframe)
	local model = Instance.new("Model")
	model.Name = id
	model:SetAttribute("DestructibleId", id)
	model:SetAttribute("MaxHealth", self.Spec.MaxHealth)
	model.Parent = parent
	local concrete = Color3.fromRGB(112, 112, 105)
	local dark = Color3.fromRGB(62, 66, 65)
	local sand = Color3.fromRGB(130, 112, 76)
	local parts = {
		createPart(model, "ConcreteCore", Vector3.new(15, 4.6, 2.8), cframe * CFrame.new(0, 2.3, 0), concrete, Enum.Material.Concrete),
		createPart(model, "LeftBrace", Vector3.new(1.2, 5.4, 4.2), cframe * CFrame.new(-6.5, 2.7, 0), dark, Enum.Material.Metal),
		createPart(model, "RightBrace", Vector3.new(1.2, 5.4, 4.2), cframe * CFrame.new(6.5, 2.7, 0), dark, Enum.Material.Metal),
		createPart(model, "TopCap", Vector3.new(13.2, 0.55, 3.1), cframe * CFrame.new(0, 4.85, 0), dark, Enum.Material.DiamondPlate),
	}
	for index = -1, 1 do
		table.insert(parts, createPart(model, "Sandbag_" .. tostring(index + 2), Vector3.new(3.4, 1.15, 2.1), cframe * CFrame.new(index * 3.25, 5.65, 0), sand, Enum.Material.Fabric))
	end
	model.PrimaryPart = parts[1]
	local partRecords = {}
	for _, part in parts do
		part:SetAttribute("DestructibleId", id)
		table.insert(partRecords, { Part = part, CFrame = part.CFrame, CanCollide = part.CanCollide, CanQuery = part.CanQuery, Transparency = part.Transparency })
	end
	local state = Instance.new("Folder")
	state.Name = id
	state:SetAttribute("MaxHealth", self.Spec.MaxHealth)
	state.Parent = stateParent
	local record = { Id = id, Model = model, Core = parts[1], Parts = partRecords, State = state, Health = self.Spec.MaxHealth, Destroyed = false }
	self.Covers[id] = record
	self:_commit(record, "")
	return record
end

function DestructionService:_build()
	local runtime = self.MapService.Runtime or Workspace:FindFirstChild("TriFrontRuntime")
	local center = runtime and runtime:FindFirstChild("CentralFort")
	if not center then error("CentralFort missing for destruction service") end
	local old = center:FindFirstChild("DestructibleCover")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "DestructibleCover"
	folder.Parent = center
	self.Folder = folder
	local oldState = self.GameState:FindFirstChild("Destructibles")
	if oldState then oldState:Destroy() end
	local stateFolder = Instance.new("Folder")
	stateFolder.Name = "Destructibles"
	stateFolder.Parent = self.GameState
	self.StateFolder = stateFolder
	self.Covers = {}
	for _, baseData in self.Config.Bases do
		local flatTarget = Vector3.new(baseData.Position.X, 0, baseData.Position.Z)
		local sector = CFrame.lookAt(Vector3.zero, flatTarget)
		for _, offset in self.Spec.ApproachOffsets do
			local id = baseData.Id .. "_" .. offset.Id
			local cframe = sector * CFrame.new(offset.X, 0, offset.Z) * CFrame.Angles(0, math.rad(offset.Yaw), 0)
			self:_buildCover(folder, stateFolder, id, cframe)
		end
	end
	self.GameState:SetAttribute("DestructionVersion", self.Spec.Version)
	self.GameState:SetAttribute("DestructionCoverCount", self:Count())
	self.GameState:SetAttribute("DestructionServiceReady", true)
end

function DestructionService:Count()
	local count = 0
	for _ in self.Covers do count += 1 end
	return count
end

function DestructionService:DamageCover(record, damage, source)
	if not record or record.Destroyed or typeof(damage) ~= "number" or damage <= 0 then return false, false end
	local nextHealth = self.Spec.NextHealth(record.Health, damage)
	if nextHealth == record.Health then return false, false end
	record.Health = nextHealth
	if nextHealth <= 0 then
		record.Destroyed = true
		self:_setDestroyedVisual(record)
	end
	self:_commit(record, source)
	return true, record.Destroyed
end

function DestructionService:DamageFromPart(part, damage, source)
	local current = part
	while current and current ~= Workspace do
		local id = current:GetAttribute("DestructibleId")
		if typeof(id) == "string" and self.Covers[id] then return self:DamageCover(self.Covers[id], damage, source) end
		current = current.Parent
	end
	return false, false
end

function DestructionService:DamageInRadius(origin, radius, maxDamage, source)
	local damaged = 0
	local destroyed = 0
	for _, record in self.Covers do
		if not record.Destroyed then
			local distance = (record.Core.Position - origin).Magnitude
			local damage = self.Spec.DamageAtDistance(maxDamage, radius, distance)
			if damage > 0 then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = {}
				params.IgnoreWater = true
				params.RespectCanCollide = false
				local result = Workspace:Raycast(origin, record.Core.Position - origin, params)
				if not result or result.Instance:IsDescendantOf(record.Model) then
					local hit, killed = self:DamageCover(record, damage, source)
					if hit then damaged += 1 end
					if killed then destroyed += 1 end
				end
			end
		end
	end
	return damaged, destroyed
end

function DestructionService:ResetAll()
	for _, record in self.Covers do
		record.Health = self.Spec.MaxHealth
		record.Destroyed = false
		self:_restoreVisual(record)
		self:_commit(record, "RESET")
	end
end

function DestructionService:SetStudioTestCoverCFrame(id, cframe)
	if not multiplayerSmokeGate() or typeof(id) ~= "string" or typeof(cframe) ~= "CFrame" then return false end
	local record = self.Covers[id]
	if not record then return false end
	record.Health = self.Spec.MaxHealth
	record.Destroyed = false
	self:_restoreVisual(record)
	local delta = cframe * record.Core.CFrame:Inverse()
	for _, partRecord in record.Parts do
		partRecord.CFrame = delta * partRecord.CFrame
		partRecord.Part.CFrame = partRecord.CFrame
	end
	self:_commit(record, "STUDIO_STAGE")
	return true
end

function DestructionService:GetFirstCover()
	for _, record in self.Covers do return record end
	return nil
end

function DestructionService:Start()
	self:_build()
	if RunService:IsStudio() then activeStudioTestInstance = self end
end

return DestructionService
