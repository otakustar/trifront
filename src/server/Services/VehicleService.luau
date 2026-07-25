--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

local JetVisualSpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JetVisualSpec"))
local TankVisualSpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TankVisualSpec"))
local FactionVisualSpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FactionVisualSpec"))
local VehicleDamageStateSpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleDamageStateSpec"))
local VehicleVisualLodSpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleVisualLodSpec"))

local VehicleService = {}
VehicleService.__index = VehicleService

local activeStudioTestInstance = nil

local function isMultiplayerSmokeTest()
	if not RunService:IsStudio() then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok and (
		args == "TriFrontMultiplayerSmoke"
		or (typeof(args) == "table" and args.Protocol == "TriFrontMultiplayerSmoke")
	)
end

function VehicleService.GetStudioTestInstance()
	if not RunService:IsStudio() then
		return nil
	end
	return activeStudioTestInstance
end

local function isFiniteNumber(value)
	return typeof(value) == "number" and value == value and math.abs(value) < 1e7
end

local function isValidDirection(direction)
	return typeof(direction) == "Vector3"
		and isFiniteNumber(direction.X)
		and isFiniteNumber(direction.Y)
		and isFiniteNumber(direction.Z)
		and direction.Magnitude > 0.8
		and direction.Magnitude < 1.2
end

local function createPart(parent, name, size, cframe, color, material, canCollide)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.Metal
	part.Anchored = true
	part.CanCollide = canCollide ~= false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function createVehicleShapePart(parent, name, size, cframe, color, material, canCollide, shape)
	if shape == "Wedge" then
		local part = Instance.new("WedgePart")
		part.Name = name
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = material or Enum.Material.Metal
		part.Anchored = true
		part.CanCollide = canCollide ~= false
		part.Parent = parent
		return part
	elseif shape == "CornerWedge" then
		local part = Instance.new("CornerWedgePart")
		part.Name = name
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = material or Enum.Material.Metal
		part.Anchored = true
		part.CanCollide = canCollide ~= false
		part.Parent = parent
		return part
	end

	local part = createPart(parent, name, size, cframe, color, material, canCollide)
	if shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	end
	return part
end

local function createMuzzle(parent, cframe)
	local muzzle = createPart(parent, "Muzzle", Vector3.new(0.4, 0.4, 0.4), cframe, Color3.new(1, 1, 1), Enum.Material.Neon, false)
	muzzle.Transparency = 1
	muzzle.CanTouch = false
	muzzle.CanQuery = false
	return muzzle
end

local VEHICLE_MATERIALS = {
	Metal = Enum.Material.Metal,
	DiamondPlate = Enum.Material.DiamondPlate,
	Glass = Enum.Material.Glass,
	Neon = Enum.Material.Neon,
	SmoothPlastic = Enum.Material.SmoothPlastic,
}

local TANK_COLORS = {
	ArmorBase = Color3.fromRGB(73, 78, 72),
	ArmorDark = Color3.fromRGB(46, 50, 49),
	Track = Color3.fromRGB(27, 29, 31),
	Wheel = Color3.fromRGB(48, 51, 52),
	Exhaust = Color3.fromRGB(41, 43, 43),
	Glass = Color3.fromRGB(75, 145, 178),
	LightWhite = Color3.fromRGB(255, 238, 187),
	LightRed = Color3.fromRGB(212, 42, 35),
	Gunmetal = Color3.fromRGB(58, 62, 62),
}

local JET_COLORS = {
	Airframe = Color3.fromRGB(115, 121, 122),
	AirframeDark = Color3.fromRGB(54, 60, 63),
	Cockpit = Color3.fromRGB(30, 34, 38),
	Canopy = Color3.fromRGB(72, 145, 184),
	Intake = Color3.fromRGB(18, 22, 25),
	Engine = Color3.fromRGB(35, 37, 39),
	Gunmetal = Color3.fromRGB(58, 62, 62),
	NavRed = Color3.fromRGB(226, 52, 47),
	NavGreen = Color3.fromRGB(53, 226, 126),
	NavWhite = Color3.fromRGB(238, 244, 255),
	Gear = Color3.fromRGB(105, 110, 112),
	Wheel = Color3.fromRGB(28, 30, 32),
}

local function paletteColor(factionKey, domain, colorKey, fallback)
	local values = FactionVisualSpec.ResolveColor(factionKey, domain, colorKey)
	if values then
		return Color3.fromRGB(values[1], values[2], values[3])
	end
	return fallback
end

local function tankColor(colorKey, factionKey, teamColor)
	if colorKey == "Team" then
		return teamColor
	elseif colorKey == "TeamDark" then
		return teamColor:Lerp(Color3.new(0, 0, 0), 0.22)
	end
	return paletteColor(factionKey, "Tank", colorKey, TANK_COLORS[colorKey] or TANK_COLORS.ArmorBase)
end

local function createTankVisualPart(parent, originCFrame, spec, teamColor, factionKey)
	local size = spec.Size
	local position = spec.Position
	local rotation = spec.Rotation
	local part = createVehicleShapePart(
		parent,
		spec.Name,
		Vector3.new(size[1], size[2], size[3]),
		originCFrame
			* CFrame.new(position[1], position[2], position[3])
			* CFrame.Angles(math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3])),
		tankColor(spec.Color, factionKey, teamColor),
		VEHICLE_MATERIALS[spec.Material] or Enum.Material.Metal,
		spec.CanCollide,
		spec.Shape
	)
	part.CanTouch = false
	part.CanQuery = spec.CanQuery
	part.CastShadow = spec.CastShadow
	part.Transparency = spec.Transparency
	part:SetAttribute("VehicleVisualRole", spec.Role)
	part:SetAttribute(VehicleVisualLodSpec.VersionAttribute, VehicleVisualLodSpec.Version)
	part:SetAttribute(
		VehicleVisualLodSpec.TierAttribute,
		VehicleVisualLodSpec.ResolveTier(
			"Tank",
			spec.Role,
			spec.CanCollide,
			spec.CanQuery,
			spec.FactionTint
		)
	)
	part:SetAttribute("VisualColorKey", spec.Color)
	part:SetAttribute("VisualPaletteDomain", "Tank")
	if spec.FactionTint then
		part:SetAttribute("FactionTint", true)
	end
	if spec.Light then
		local light = Instance.new("PointLight")
		light.Name = "VehicleLight"
		light.Brightness = spec.Light.Brightness
		light.Range = spec.Light.Range
		light.Color = tankColor(spec.Light.Color, factionKey, teamColor)
		light.Shadows = false
		light.Parent = part
	end
	return part
end

local function jetColor(colorKey, factionKey, teamColor)
	if colorKey == "Team" then
		return teamColor
	elseif colorKey == "TeamDark" then
		return teamColor:Lerp(Color3.new(0, 0, 0), 0.22)
	end
	return paletteColor(factionKey, "Jet", colorKey, JET_COLORS[colorKey] or JET_COLORS.Airframe)
end

local function createJetVisualPart(parent, originCFrame, spec, teamColor, factionKey)
	local size = spec.Size
	local position = spec.Position
	local rotation = spec.Rotation
	local part = createVehicleShapePart(
		parent,
		spec.Name,
		Vector3.new(size[1], size[2], size[3]),
		originCFrame
			* CFrame.new(position[1], position[2], position[3])
			* CFrame.Angles(math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3])),
		jetColor(spec.Color, factionKey, teamColor),
		VEHICLE_MATERIALS[spec.Material] or Enum.Material.Metal,
		spec.CanCollide,
		spec.Shape
	)
	part.CanTouch = false
	part.CanQuery = spec.CanQuery
	part.CastShadow = spec.CastShadow
	part.Transparency = spec.Transparency
	part:SetAttribute("VehicleVisualRole", spec.Role)
	part:SetAttribute(VehicleVisualLodSpec.VersionAttribute, VehicleVisualLodSpec.Version)
	part:SetAttribute(
		VehicleVisualLodSpec.TierAttribute,
		VehicleVisualLodSpec.ResolveTier(
			"Jet",
			spec.Role,
			spec.CanCollide,
			spec.CanQuery,
			spec.FactionTint
		)
	)
	part:SetAttribute("VisualColorKey", spec.Color)
	part:SetAttribute("VisualPaletteDomain", "Jet")
	if spec.FactionTint then
		part:SetAttribute("FactionTint", true)
	end
	return part
end

local function createTankMuzzleEffects(muzzle)
	local attachment = Instance.new("Attachment")
	attachment.Name = "MuzzleFX"
	attachment.Parent = muzzle

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "MuzzleFlash"
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Texture = "rbxasset://textures/particles/fire_main.dds"
	emitter.Lifetime = NumberRange.new(0.035, 0.065)
	emitter.Speed = NumberRange.new(0)
	emitter.LightEmission = 1
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 239, 170), Color3.fromRGB(255, 92, 28))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.32, 2.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = attachment

	local light = Instance.new("PointLight")
	light.Name = "MuzzleLight"
	light.Enabled = false
	light.Brightness = 5
	light.Range = 20
	light.Color = Color3.fromRGB(255, 179, 81)
	light.Shadows = false
	light.Parent = attachment
	return emitter, light
end

local function createJetExhaustEffects(nozzle)
	local attachment = Instance.new("Attachment")
	attachment.Name = "EngineExhaust"
	attachment.Position = Vector3.new(-nozzle.Size.X * 0.5, 0, 0)
	attachment.Parent = nozzle

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "ExhaustFlame"
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Texture = "rbxasset://textures/particles/fire_main.dds"
	emitter.Lifetime = NumberRange.new(0.08, 0.14)
	emitter.Speed = NumberRange.new(5, 9)
	emitter.EmissionDirection = Enum.NormalId.Left
	emitter.LightEmission = 0.9
	emitter.LockedToPart = false
	emitter.Color = ColorSequence.new(Color3.fromRGB(155, 221, 255), Color3.fromRGB(255, 119, 45))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(0.55, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = attachment
	return emitter
end

local function createJetMuzzleEffects(muzzle)
	local attachment = Instance.new("Attachment")
	attachment.Name = "MuzzleFX"
	attachment.Parent = muzzle

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "MuzzleFlash"
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Texture = "rbxasset://textures/particles/fire_main.dds"
	emitter.Lifetime = NumberRange.new(0.025, 0.05)
	emitter.Speed = NumberRange.new(0)
	emitter.LightEmission = 1
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 247, 196), Color3.fromRGB(255, 116, 35))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.35, 1.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = attachment

	local light = Instance.new("PointLight")
	light.Name = "MuzzleLight"
	light.Enabled = false
	light.Brightness = 3.5
	light.Range = 14
	light.Color = Color3.fromRGB(255, 180, 85)
	light.Shadows = false
	light.Parent = attachment
	return emitter, light
end

local function tagPerformanceScalableEmitter(emitter, qualitySpec, baseRate)
	emitter:SetAttribute(qualitySpec.WorldEffectScalableAttribute, true)
	emitter:SetAttribute(qualitySpec.WorldEffectBaseRateAttribute, baseRate)
end

local function syncPerformanceScalableEmitter(emitter, qualitySpec, enabled, baseRate)
	emitter.Enabled = enabled
	if emitter:GetAttribute(qualitySpec.WorldEffectBaseRateAttribute) ~= baseRate then
		emitter.Rate = baseRate
		emitter:SetAttribute(qualitySpec.WorldEffectBaseRateAttribute, baseRate)
	end
end

local function createVehicleDamageEffects(root, vehicleType, qualitySpec)
	local attachment = Instance.new("Attachment")
	attachment.Name = "DamageFX"
	attachment.Position = if vehicleType == "Tank" then Vector3.new(0, 2.8, 2.4) else Vector3.new(-3.8, 1.1, 0)
	attachment.Parent = root

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "DamageSmoke"
	smoke.Enabled = false
	smoke.Rate = 0
	tagPerformanceScalableEmitter(smoke, qualitySpec, 0)
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Lifetime = NumberRange.new(1.2, 2)
	smoke.Speed = NumberRange.new(1.4, 3)
	smoke.Rotation = NumberRange.new(-180, 180)
	smoke.RotSpeed = NumberRange.new(-18, 18)
	smoke.Color = ColorSequence.new(Color3.fromRGB(74, 78, 82), Color3.fromRGB(27, 29, 32))
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.72, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(0.55, 2.2),
		NumberSequenceKeypoint.new(1, 3.1),
	})
	smoke.Parent = attachment

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "DamageSparks"
	sparks.Enabled = false
	sparks.Rate = 0
	tagPerformanceScalableEmitter(sparks, qualitySpec, 0)
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Lifetime = NumberRange.new(0.18, 0.42)
	sparks.Speed = NumberRange.new(5, 11)
	sparks.SpreadAngle = Vector2.new(35, 35)
	sparks.Acceleration = Vector3.new(0, -14, 0)
	sparks.LightEmission = 1
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 229, 137), Color3.fromRGB(255, 91, 32))
	sparks.Size = NumberSequence.new(0.22)
	sparks.Parent = attachment

	local flame = Instance.new("ParticleEmitter")
	flame.Name = "DamageFlame"
	flame.Enabled = false
	flame.Rate = 0
	tagPerformanceScalableEmitter(flame, qualitySpec, 0)
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Lifetime = NumberRange.new(0.18, 0.34)
	flame.Speed = NumberRange.new(1.5, 3)
	flame.LightEmission = 0.8
	flame.Color = ColorSequence.new(Color3.fromRGB(255, 226, 111), Color3.fromRGB(237, 59, 19))
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.55, 1.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	flame.Parent = attachment

	return {
		Attachment = attachment,
		Smoke = smoke,
		Sparks = sparks,
		Flame = flame,
	}
end

function VehicleService.new(config, gameState, mapService, teamService, remotes)
	local self = setmetatable({}, VehicleService)
	self.Config = config
	self.GameState = gameState
	self.MapService = mapService
	self.TeamService = teamService
	self.Remotes = remotes
	self.Vehicles = {}
	self.SlotVehicles = {}
	self.NextVehicleId = 0
	self.Generation = 0
	self.Started = false
	self.EconomyService = nil
	self.ShopService = nil
	self.SpotService = nil
	self.DestructionService = nil
	self.MovementIntegrityService = nil
	self.DamageFeedbackService = nil
	self.RemoteGuard = nil
	self.AbilityEffects = {}
	self.AbilityTimingScale = if isMultiplayerSmokeTest() then 0.1 else 1
	if RunService:IsStudio() then
		activeStudioTestInstance = self
	end
	return self
end

function VehicleService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function VehicleService:SetEconomyService(economyService)
	self.EconomyService = economyService
end

function VehicleService:SetShopService(shopService)
	self.ShopService = shopService
end

function VehicleService:SetSpotService(spotService)
	self.SpotService = spotService
end

function VehicleService:SetDestructionService(destructionService)
	self.DestructionService = destructionService
end

function VehicleService:SetMovementIntegrityService(movementIntegrityService)
	self.MovementIntegrityService = movementIntegrityService
end

function VehicleService:SetDamageFeedbackService(damageFeedbackService)
	self.DamageFeedbackService = damageFeedbackService
end

function VehicleService:_accessItem(vehicleType)
	return self.Config.Shop.ResolveVehicleAccess(vehicleType)
end

function VehicleService:_canPlayerDrive(player, state)
	if not player or player.Parent ~= Players then
		return false, "INVALID_DRIVER", nil
	end
	if player:GetAttribute("MovementIntegrityVehicleEntryAuthorized") ~= true
		and (not self.MovementIntegrityService
			or not self.MovementIntegrityService:ValidateGameplayPose(player))
	then
		return false, "MOVEMENT_INTEGRITY_LOCKED", self:_accessItem(state.Type)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid
		or not self.Config.CombatIntegrity.CanAct(
			self.GameState:GetAttribute("RoundPhase"),
			humanoid.Health,
			player:GetAttribute("Downed")
		)
	then
		return false, "DRIVER_INACTIVE", self:_accessItem(state.Type)
	end
	if self.TeamService:GetTeamId(player) ~= state.TeamId then
		return false, "WRONG_FACTION", self:_accessItem(state.Type)
	end
	if not self.ShopService then
		return false, "ACCESS_UNAVAILABLE", self:_accessItem(state.Type)
	end
	local owned, item = self.ShopService:CanUseVehicle(player, state.Type)
	if not item then
		return false, "ACCESS_UNAVAILABLE", nil
	end
	if not owned then
		return false, "LICENSE_REQUIRED", item
	end
	if state.DeploymentClaimsByUserId[player.UserId] ~= true then
		local deployable, deploymentCode, deploymentItem = self.ShopService:CanDeployVehicle(player, state.Type)
		if not deployable then
			return false, deploymentCode, deploymentItem or item
		end
	end
	return true, "ACCESS_GRANTED", item
end

function VehicleService:_recordAccess(player, state, code)
	player:SetAttribute("LastVehicleAccessCode", code)
	player:SetAttribute("LastVehicleAccessType", state.Type)
	player:SetAttribute("VehicleAccessSerial", (player:GetAttribute("VehicleAccessSerial") or 0) + 1)
end

function VehicleService:_rejectAccess(player, state, code, item)
	self:_recordAccess(player, state, code)
	local message
	if code == "DEPLOYMENT_LIMIT_REACHED" then
		message = "本回合该载具的部署次数已用完"
	elseif code == "MOVEMENT_INTEGRITY_LOCKED" then
		message = "Movement check in progress; try the vehicle again."
	elseif code == "WRONG_FACTION" then
		message = "该载具属于敌方基地"
	elseif code == "LICENSE_REQUIRED" and item then
		message = string.format("需要先购买%s（C%d），按 B 打开军需商店", item.DisplayName, item.Cost)
	else
		message = "载具征用服务暂不可用"
	end
	self.Remotes.Announcement:FireClient(player, message, 2.5)
end

function VehicleService:SetStudioTestVehicleState(vehicleId, cframe, health)
	if not RunService:IsStudio()
		or typeof(vehicleId) ~= "string"
		or typeof(cframe) ~= "CFrame"
		or (health ~= nil and (not isFiniteNumber(health) or health <= 0))
	then
		return false
	end
	local state = self.Vehicles[vehicleId]
	if not state or not state.Alive or state.Type ~= "Tank" or state.Seat.Occupant ~= nil then
		return false
	end
	state.CFrame = cframe
	state.GroundY = cframe.Position.Y
	state.AimDirection = cframe.LookVector
	state.GunDirection = cframe.LookVector
	state.ControlThrottle = 0
	state.ControlSteer = 0
	state.LastInputAt = -math.huge
	state.Model:PivotTo(cframe)
	if health ~= nil then
		state.Health = math.clamp(health, 1, state.MaxHealth)
		state.Model:SetAttribute("Health", state.Health)
		self:_syncDamageState(state, false)
		self:_updateLabel(state)
	end
	self:_aimTankTurret(state)
	return true
end

function VehicleService:SetStudioTestVehicleHealth(vehicleId, health)
	if not RunService:IsStudio()
		or typeof(vehicleId) ~= "string"
		or not isFiniteNumber(health)
		or health <= 0
	then
		return false
	end
	local state = self.Vehicles[vehicleId]
	if not state or not state.Alive then
		return false
	end
	state.Health = math.clamp(health, 1, state.MaxHealth)
	state.Model:SetAttribute("Health", state.Health)
	self:_syncDamageState(state, false)
	self:_updateLabel(state)
	return true
end

function VehicleService:RespawnStudioTestVehicle(vehicleId)
	if not isMultiplayerSmokeTest() or typeof(vehicleId) ~= "string" then
		return nil
	end
	local state = self.Vehicles[vehicleId]
	if not state or not state.Alive or state.Seat.Occupant ~= nil then
		return nil
	end
	local baseId = state.BaseId
	local vehicleType = state.Type
	self:_destroyVehicle(state, false)
	self:_spawnSlot(baseId, vehicleType)
	local slots = self.SlotVehicles[baseId]
	return slots and slots[vehicleType] or nil
end

function VehicleService:_nextId()
	self.NextVehicleId += 1
	return "VEH-" .. tostring(self.NextVehicleId)
end

function VehicleService:_createSeat(model, cframe, vehicleType, vehicleId, teamId)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(3.4, 1.2, 4.2)
	seat.CFrame = cframe
	seat.Anchored = true
	seat.CanCollide = true
	seat.CanTouch = false
	seat.Material = Enum.Material.SmoothPlastic
	seat.Color = self.Config.TeamById[teamId].Color
	seat:SetAttribute("FactionTint", true)
	seat:SetAttribute("VehicleId", vehicleId)
	seat:SetAttribute("VehicleType", vehicleType)
	seat:SetAttribute("TeamId", teamId)
	local accessItem = self:_accessItem(vehicleType)
	seat:SetAttribute("AccessRequired", true)
	seat:SetAttribute("RequisitionItemId", if accessItem then accessItem.Id else "")
	seat:SetAttribute("RequisitionCost", if accessItem then accessItem.Cost else 0)
	seat:SetAttribute("RequisitionDeploymentLimit", self.Config.Shop.VehicleLicenseMaxDeploymentsPerRound)
	seat.Parent = model
	return seat
end

function VehicleService:_createVehicleLabel(root, vehicleType, teamId, health)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "VehicleLabel"
	billboard.Size = UDim2.fromOffset(230, 42)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 170
	billboard.Parent = root

	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = Color3.fromRGB(10, 14, 20)
	label.BackgroundTransparency = 0.28
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = self.Config.TeamById[teamId].Color
	label.TextScaled = true
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label

	local accessItem = self:_accessItem(vehicleType)
	label.Text = string.format(
		"%s  %d HP  ·  C%d许可",
		vehicleType == "Tank" and "坦克" or "战斗机",
		health,
		if accessItem then accessItem.Cost else 0
	)
	return label
end

function VehicleService:_createJetBoardingMarker(anchor, teamId)
	local teamColor = self.Config.TeamById[teamId].Color
	local marker = Instance.new("BillboardGui")
	marker.Name = "JetBoardingMarker"
	marker.Size = UDim2.fromOffset(176, 38)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0)
	marker.AlwaysOnTop = true
	marker.MaxDistance = JetVisualSpec.BoardingMarkerMaxDistance
	marker.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundColor3 = Color3.fromRGB(8, 13, 19)
	label.BackgroundTransparency = 0.18
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.Text = JetVisualSpec.BoardingMarkerText
	label.TextColor3 = teamColor
	label.TextScaled = true
	label.Parent = marker

	local stroke = Instance.new("UIStroke")
	stroke.Color = teamColor
	stroke.Thickness = 1.5
	stroke.Transparency = 0.12
	stroke.Parent = label

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = label

	local light = Instance.new("PointLight")
	light.Name = "JetBoardingBeaconLight"
	light.Brightness = JetVisualSpec.BoardingMarkerLightBrightness
	light.Range = JetVisualSpec.BoardingMarkerLightRange
	light.Color = teamColor
	light.Shadows = false
	light.Parent = anchor
	return marker, label, light
end

function VehicleService:_tagParts(model, vehicleId)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant:SetAttribute("VehicleId", vehicleId)
		end
	end
end

function VehicleService:_makePrompt(state)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EnterVehicle"
	prompt.ActionText = state.Type == "Tank" and "征用坦克" or "征用战斗机"
	local accessItem = self:_accessItem(state.Type)
	prompt.ObjectText = string.format(
		"%s · 许可 C%d",
		self.Config.TeamById[state.TeamId].Name,
		if accessItem then accessItem.Cost else 0
	)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.ClickablePrompt = true
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = if state.Type == "Jet" then JetVisualSpec.BoardingPromptMaxDistance else 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = state.PromptAnchor or state.Seat
	state.Prompt = prompt

	prompt.Triggered:Connect(function(player)
		if not state.Alive or state.Seat.Occupant then
			return
		end
		local allowed, code, item = self:_canPlayerDrive(player, state)
		if not allowed then
			self:_rejectAccess(player, state, code, item)
			return
		end

		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			state.Seat:Sit(humanoid)
		end
	end)
end

function VehicleService:_watchSeat(state)
	state.Seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if not state.Alive then
			return
		end
		local occupant = state.Seat.Occupant
		local boardingAvailable = occupant == nil
		if state.BoardingMarker then
			state.BoardingMarker.Enabled = boardingAvailable
		end
		if state.BoardingBeaconLight then
			state.BoardingBeaconLight.Enabled = boardingAvailable
		end
		if not occupant then
			state.Model:SetAttribute("DriverUserId", 0)
			self:_cancelJetAbility(state, "DRIVER_EXITED")
			self:_syncAbilityState(state, Workspace:GetServerTimeNow())
			return
		end
		local player = Players:GetPlayerFromCharacter(occupant.Parent)
		local allowed, code, item = self:_canPlayerDrive(player, state)
		if not allowed then
			if player then
				self:_rejectAccess(player, state, code, item)
			end
			task.defer(function()
				if state.Alive and state.Seat.Occupant == occupant then
					occupant.Sit = false
				end
			end)
			return
		end
		local alreadyClaimed = state.DeploymentClaimsByUserId[player.UserId] == true
		if not alreadyClaimed then
			local consumed, deploymentCode, deploymentItem = self.ShopService:TryDeployVehicle(player, state.Type)
			if not consumed then
				self:_rejectAccess(player, state, deploymentCode, deploymentItem or item)
				task.defer(function()
					if state.Alive and state.Seat.Occupant == occupant then
						occupant.Sit = false
					end
				end)
				return
			end
			state.DeploymentClaimsByUserId[player.UserId] = true
			state.DeploymentClaimCount += 1
			state.Model:SetAttribute("DeploymentClaimCount", state.DeploymentClaimCount)
		end
		state.Model:SetAttribute("DriverUserId", player.UserId)
		self:_recordAccess(player, state, "ACCESS_GRANTED")
		self:_syncAbilityState(state, Workspace:GetServerTimeNow())
	end)
end

function VehicleService:_initializeAbilityState(state)
	local ability = self.Config.VehicleAbilities.Resolve(state.Type)
	state.Ability = ability
	state.AbilityActive = false
	state.AbilityActiveUntil = 0
	state.AbilityCooldownEndsAt = 0
	state.AbilityActivationSerial = 0
	state.AbilityRevision = 0
	state.AbilityStatus = "DRIVER_REQUIRED"
	state.Model:SetAttribute("AbilityVersion", self.Config.VehicleAbilities.Version)
	state.Model:SetAttribute("AbilityId", if ability then ability.Id else "")
	state.Model:SetAttribute("AbilityDisplayName", if ability then ability.DisplayName else "")
	state.Model:SetAttribute("AbilityActive", false)
	state.Model:SetAttribute("AbilityActiveUntil", 0)
	state.Model:SetAttribute("AbilityCooldownEndsAt", 0)
	state.Model:SetAttribute("AbilityActivationSerial", 0)
	state.Model:SetAttribute("AbilityRevision", 0)
	state.Model:SetAttribute("AbilityStatus", "DRIVER_REQUIRED")
	state.Model:SetAttribute("AbilityEffectPartCount", 0)
	state.Model:SetAttribute("AbilitySpeedMultiplier", 1)
	state.Model:SetAttribute(
		"AbilitySpeedCap",
		if state.Type == "Jet"
			then self.Config.Vehicles.Jet.MaxSpeed * (state.DamageSpeedMultiplier or 1)
			else 0
	)
	state.Model:SetAttribute("AbilityLastUserId", 0)
end

function VehicleService:_syncAbilityState(state, now)
	local occupant = state.Seat and state.Seat.Occupant
	local driver = occupant and Players:GetPlayerFromCharacter(occupant.Parent) or nil
	local snapshot = self.Config.VehicleAbilities.Evaluate(
		state.Type,
		now,
		state.AbilityActiveUntil,
		state.AbilityCooldownEndsAt,
		self.GameState:GetAttribute("RoundPhase") == "Active",
		state.Alive,
		driver ~= nil
	)
	if state.AbilityActive ~= snapshot.Active or state.AbilityStatus ~= snapshot.Code then
		state.AbilityRevision += 1
	end
	state.AbilityActive = snapshot.Active
	state.AbilityStatus = snapshot.Code
	state.Model:SetAttribute("AbilityActive", snapshot.Active)
	state.Model:SetAttribute("AbilityActiveUntil", state.AbilityActiveUntil)
	state.Model:SetAttribute("AbilityCooldownEndsAt", state.AbilityCooldownEndsAt)
	state.Model:SetAttribute("AbilityActivationSerial", state.AbilityActivationSerial)
	state.Model:SetAttribute("AbilityRevision", state.AbilityRevision)
	state.Model:SetAttribute("AbilityStatus", snapshot.Code)
	local multiplier = if state.Type == "Jet" and snapshot.Active
		then self.Config.VehicleAbilities.Abilities.JET_AFTERBURNER.SpeedMultiplier
		else 1
	state.Model:SetAttribute("AbilitySpeedMultiplier", multiplier)
	state.Model:SetAttribute(
		"AbilitySpeedCap",
		if state.Type == "Jet"
			then self.Config.VehicleAbilities.EffectiveJetMaxSpeed(
				self.Config.Vehicles.Jet.MaxSpeed * (state.DamageSpeedMultiplier or 1),
				now,
				state.AbilityActiveUntil
			)
			else 0
	)
	return snapshot
end

function VehicleService:_initializeDamageState(state, damageEffects)
	state.DamageEffects = damageEffects
	state.DamageStateId = ""
	state.DamageDisplayName = ""
	state.DamageHealth = -1
	state.DamageHealthRatio = 1
	state.DamageSpeedMultiplier = 1
	state.DamageTurnMultiplier = 1
	state.DamageRevision = 0
	self:_syncDamageState(state, true)
end

function VehicleService:_syncDamageState(state, force)
	local snapshot = self.Config.VehicleDamageStates.Resolve(state.Health, state.MaxHealth)
	if not snapshot then
		return nil
	end
	local changed = force == true
		or state.DamageStateId ~= snapshot.Id
		or state.DamageHealth ~= snapshot.Health
	if changed then
		state.DamageRevision += 1
	end
	state.DamageStateId = snapshot.Id
	state.DamageDisplayName = snapshot.DisplayName
	state.DamageHealth = snapshot.Health
	state.DamageHealthRatio = snapshot.HealthRatio
	state.DamageSpeedMultiplier = snapshot.SpeedMultiplier
	state.DamageTurnMultiplier = snapshot.TurnMultiplier
	local effects = state.DamageEffects
	if effects then
		syncPerformanceScalableEmitter(
			effects.Smoke,
			self.Config.PerformanceQuality,
			snapshot.SmokeRate > 0,
			snapshot.SmokeRate
		)
		syncPerformanceScalableEmitter(
			effects.Sparks,
			self.Config.PerformanceQuality,
			snapshot.SparkRate > 0,
			snapshot.SparkRate
		)
		syncPerformanceScalableEmitter(
			effects.Flame,
			self.Config.PerformanceQuality,
			snapshot.FlameRate > 0,
			snapshot.FlameRate
		)
	end
	state.Model:SetAttribute("DamageVersion", self.Config.VehicleDamageStates.Version)
	state.Model:SetAttribute("DamageState", snapshot.Id)
	state.Model:SetAttribute("DamageDisplayName", snapshot.DisplayName)
	state.Model:SetAttribute("DamageHealthRatio", snapshot.HealthRatio)
	state.Model:SetAttribute("DamageSpeedMultiplier", snapshot.SpeedMultiplier)
	state.Model:SetAttribute("DamageTurnMultiplier", snapshot.TurnMultiplier)
	state.Model:SetAttribute("DamageRevision", state.DamageRevision)
	state.Model:SetAttribute("DamageEffectEmitterCount", self.Config.VehicleDamageStates.EffectEmitterCount)
	if state.Type == "Jet" then
		local now = Workspace:GetServerTimeNow()
		local damagedBaseMax = self.Config.Vehicles.Jet.MaxSpeed * snapshot.SpeedMultiplier
		local effectiveMaxSpeed = self.Config.VehicleAbilities.EffectiveJetMaxSpeed(
			damagedBaseMax,
			now,
			state.AbilityActiveUntil or 0
		)
		if state.Speed then
			state.Speed = math.min(state.Speed, effectiveMaxSpeed)
			state.Model:SetAttribute("Speed", state.Speed)
		end
		state.Model:SetAttribute("AbilitySpeedCap", effectiveMaxSpeed)
	end
	return snapshot
end

function VehicleService:_recordAbilityRequest(player, state, code)
	player:SetAttribute("VehicleAbilityVersion", self.Config.VehicleAbilities.Version)
	player:SetAttribute("LastVehicleAbilityCode", code)
	player:SetAttribute("LastVehicleAbilityId", if state and state.Ability then state.Ability.Id else "")
	player:SetAttribute("LastVehicleAbilityVehicleId", if state then state.Id else "")
	player:SetAttribute("VehicleAbilityRequestSerial", (player:GetAttribute("VehicleAbilityRequestSerial") or 0) + 1)
end

function VehicleService:_clearAbilityEffects()
	local effects = {}
	for effect in self.AbilityEffects do
		table.insert(effects, effect)
	end
	for _, effect in effects do
		self.AbilityEffects[effect] = nil
		if effect.Parent then effect:Destroy() end
	end
end

function VehicleService:_deployTankSmoke(player, state, activeUntil)
	local effect = Instance.new("Model")
	effect.Name = self.Config.VehicleAbilities.SmokeModelName
	effect:SetAttribute("AbilityVersion", self.Config.VehicleAbilities.Version)
	effect:SetAttribute("AbilityId", state.Ability.Id)
	effect:SetAttribute("SourceVehicleId", state.Id)
	effect:SetAttribute("OwnerUserId", player.UserId)
	effect:SetAttribute("ActivationSerial", state.AbilityActivationSerial)
	effect:SetAttribute("ExpiresAt", activeUntil)
	effect:SetAttribute("PartCount", self.Config.VehicleAbilities.SmokePartBudget)
	effect:SetAttribute("SafeVisualOnly", true)
	for index, offset in self.Config.VehicleAbilities.SmokeOffsets do
		local cloud = Instance.new("Part")
		cloud.Name = "SmokeCloud" .. tostring(index)
		cloud.Size = Vector3.new(0.5, 0.5, 0.5)
		cloud.CFrame = state.CFrame * CFrame.new(offset[1], offset[2], offset[3])
		cloud.Anchored = true
		cloud.Transparency = 1
		cloud.CanCollide = false
		cloud.CanTouch = false
		cloud.CanQuery = false
		cloud.CastShadow = false
		cloud:SetAttribute("VehicleAbilityRole", "SmokeEmitter")
		cloud.Parent = effect

		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "TacticalSmoke"
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(92, 98, 105), Color3.fromRGB(52, 57, 63))
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.72, 0.42),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 7),
			NumberSequenceKeypoint.new(0.35, 15),
			NumberSequenceKeypoint.new(1, 21),
		})
		emitter.Lifetime = NumberRange.new(3.5, 5.5)
		emitter.Rate = 6
		tagPerformanceScalableEmitter(emitter, self.Config.PerformanceQuality, emitter.Rate)
		emitter.Speed = NumberRange.new(1.5, 3.5)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-20, 20)
		emitter.LightInfluence = 0.55
		emitter.LockedToPart = false
		emitter.Parent = cloud
		emitter:Emit(10)
	end
	effect.Parent = self.MapService.Runtime
	self.AbilityEffects[effect] = true
	state.Model:SetAttribute("AbilityEffectPartCount", self.Config.VehicleAbilities.SmokePartBudget)
	local activationSerial = state.AbilityActivationSerial
	local remaining = math.max(0.05, activeUntil - Workspace:GetServerTimeNow())
	task.delay(remaining, function()
		self.AbilityEffects[effect] = nil
		if effect.Parent then effect:Destroy() end
		if state.Alive and state.Model.Parent and state.AbilityActivationSerial == activationSerial then
			state.Model:SetAttribute("AbilityEffectPartCount", 0)
			self:_syncAbilityState(state, Workspace:GetServerTimeNow())
		end
	end)
end

function VehicleService:_cancelJetAbility(state, code)
	if state.Type ~= "Jet" or not state.AbilityActive or not state.Alive then
		return false
	end
	state.AbilityActiveUntil = 0
	self:_syncAbilityState(state, Workspace:GetServerTimeNow())
	state.Model:SetAttribute("AbilityCancelCode", code)
	return true
end

function VehicleService:_onAbility(player)
	local state = self:_stateForPlayer(player)
	if not state then
		self:_recordAbilityRequest(player, nil, "DRIVER_REQUIRED")
		return
	end
	local now = Workspace:GetServerTimeNow()
	local snapshot = self.Config.VehicleAbilities.Evaluate(
		state.Type,
		now,
		state.AbilityActiveUntil,
		state.AbilityCooldownEndsAt,
		self.GameState:GetAttribute("RoundPhase") == "Active",
		state.Alive,
		true
	)
	if not snapshot.CanActivate then
		self:_recordAbilityRequest(player, state, snapshot.Code)
		return
	end
	local activeUntil, cooldownEndsAt = self.Config.VehicleAbilities.ActivationWindow(
		state.Type,
		now,
		self.AbilityTimingScale
	)
	if not activeUntil or not cooldownEndsAt then
		self:_recordAbilityRequest(player, state, "INVALID_TIME")
		return
	end
	state.AbilityActiveUntil = activeUntil
	state.AbilityCooldownEndsAt = cooldownEndsAt
	state.AbilityActivationSerial += 1
	state.Model:SetAttribute("AbilityLastUserId", player.UserId)
	self:_syncAbilityState(state, now)
	self:_recordAbilityRequest(player, state, "ACTIVATED")
	if state.Type == "Tank" then
		self:_deployTankSmoke(player, state, activeUntil)
	else
		self:_updateJetPresentation(state, true, true)
	end
end

function VehicleService:_buildTank(baseRecord, teamId)
	local vehicleId = self:_nextId()
	local spawnCFrame = baseRecord.TankSpawnCFrame
	local teamData = self.Config.TeamById[teamId]
	local color = teamData.Color
	local model = Instance.new("Model")
	model.Name = vehicleId .. "_Tank"
	model:SetAttribute("VehicleId", vehicleId)
	model:SetAttribute("VehicleType", "Tank")
	model:SetAttribute("BaseId", baseRecord.Id)
	model:SetAttribute("TeamId", teamId)
	model:SetAttribute("VisualPaletteKey", FactionVisualSpec.ResolvePaletteKey(teamData.Key))
	model:SetAttribute("VisualPaletteVersion", FactionVisualSpec.Version)
	model:SetAttribute("TankDetailRevision", TankVisualSpec.DetailRevision)
	local accessItem = self:_accessItem("Tank")
	model:SetAttribute("AccessRequired", true)
	model:SetAttribute("RequisitionItemId", if accessItem then accessItem.Id else "")
	model:SetAttribute("RequisitionCost", if accessItem then accessItem.Cost else 0)
	model:SetAttribute("RequisitionDeploymentLimit", self.Config.Shop.VehicleLicenseMaxDeploymentsPerRound)
	model:SetAttribute("DeploymentClaimCount", 0)
	model:SetAttribute("DriverUserId", 0)
	model.Parent = self.MapService.Runtime

	local root = nil
	for _, spec in TankVisualSpec.BodyParts do
		local part = createTankVisualPart(model, spawnCFrame, spec, color, teamData.Key)
		if spec.Role == "Root" then
			root = part
		end
	end
	if not root then
		error("Tank visual spec is missing its Chassis root")
	end
	model.PrimaryPart = root
	local damageEffects = createVehicleDamageEffects(root, "Tank", self.Config.PerformanceQuality)
	local seatOffset = TankVisualSpec.SeatOffset
	local seat = self:_createSeat(
		model,
		spawnCFrame * CFrame.new(seatOffset[1], seatOffset[2], seatOffset[3]),
		"Tank",
		vehicleId,
		teamId
	)
	seat.Transparency = TankVisualSpec.SeatTransparency
	seat.CanCollide = TankVisualSpec.SeatCanCollide
	seat.CanQuery = false
	seat.CastShadow = false

	local turret = Instance.new("Model")
	turret.Name = "Turret"
	turret.Parent = model
	local turretOffset = TankVisualSpec.TurretPivot
	local turretBaseCFrame = spawnCFrame * CFrame.new(turretOffset[1], turretOffset[2], turretOffset[3])
	local turretBase = nil
	for _, spec in TankVisualSpec.TurretParts do
		local part = createTankVisualPart(turret, turretBaseCFrame, spec, color, teamData.Key)
		if spec.Role == "TurretRoot" then
			turretBase = part
		end
	end
	if not turretBase then
		error("Tank visual spec is missing its TurretBase root")
	end
	turret.PrimaryPart = turretBase

	local gun = Instance.new("Model")
	gun.Name = "GunAssembly"
	gun.Parent = turret
	local gunOffset = TankVisualSpec.GunPivot
	local gunBaseCFrame = turretBaseCFrame * CFrame.new(gunOffset[1], gunOffset[2], gunOffset[3])
	local gunPivot = nil
	for _, spec in TankVisualSpec.GunParts do
		local part = createTankVisualPart(gun, gunBaseCFrame, spec, color, teamData.Key)
		if spec.Role == "GunRoot" then
			gunPivot = part
		end
	end
	if not gunPivot then
		error("Tank visual spec is missing its GunPivot root")
	end
	gun.PrimaryPart = gunPivot
	local muzzleOffset = TankVisualSpec.MuzzleOffset
	local muzzle = createMuzzle(gun, gunBaseCFrame * CFrame.new(muzzleOffset[1], muzzleOffset[2], muzzleOffset[3]))
	local muzzleEmitter, muzzleLight = createTankMuzzleEffects(muzzle)
	model:SetAttribute(
		"VisualPartCount",
		#TankVisualSpec.BodyParts + #TankVisualSpec.TurretParts + #TankVisualSpec.GunParts + 2
	)

	local maxHealth = self.Config.Vehicles.Tank.MaxHealth
	model:SetAttribute("Health", maxHealth)
	model:SetAttribute("MaxHealth", maxHealth)
	self:_tagParts(model, vehicleId)

	local state = {
		Id = vehicleId,
		Type = "Tank",
		BaseId = baseRecord.Id,
		TeamId = teamId,
		Model = model,
		Root = root,
		Seat = seat,
		Turret = turret,
		Gun = gun,
		Muzzle = muzzle,
		MuzzleEmitter = muzzleEmitter,
		MuzzleLight = muzzleLight,
		MuzzleFlashToken = 0,
		CFrame = spawnCFrame,
		SpawnCFrame = spawnCFrame,
		GroundY = spawnCFrame.Position.Y,
		AimDirection = spawnCFrame.LookVector,
		GunDirection = spawnCFrame.LookVector,
		GunRecoil = 0,
		Health = maxHealth,
		MaxHealth = maxHealth,
		LastDamagedAt = -math.huge,
		LastFireAt = -math.huge,
		LastAimAt = 0,
		LastInputAt = 0,
		ControlThrottle = 0,
		ControlSteer = 0,
		DeploymentClaimsByUserId = {},
		DeploymentClaimCount = 0,
		Alive = true,
	}
	self:_initializeDamageState(state, damageEffects)
	self:_initializeAbilityState(state)
	self:_aimTankTurret(state)
	state.Label = self:_createVehicleLabel(root, "Tank", teamId, maxHealth)
	self:_updateLabel(state)
	self:_makePrompt(state)
	self:_watchSeat(state)
	return state
end

function VehicleService:_aimTankTurret(state)
	local aim = if isValidDirection(state.AimDirection) then state.AimDirection.Unit else state.CFrame.LookVector
	local horizontal = Vector3.new(aim.X, 0, aim.Z)
	if horizontal.Magnitude < 0.05 then
		horizontal = Vector3.new(state.CFrame.LookVector.X, 0, state.CFrame.LookVector.Z)
	end
	if horizontal.Magnitude < 0.05 then
		horizontal = Vector3.new(0, 0, -1)
	end
	horizontal = horizontal.Unit

	local turretOffset = TankVisualSpec.TurretPivot
	local turretPosition = (state.CFrame * CFrame.new(turretOffset[1], turretOffset[2], turretOffset[3])).Position
	local turretCFrame = CFrame.lookAt(turretPosition, turretPosition + horizontal)
	state.Turret:PivotTo(turretCFrame)

	local gunOffset = TankVisualSpec.GunPivot
	local horizontalMagnitude = math.sqrt(aim.X * aim.X + aim.Z * aim.Z)
	local elevation = math.clamp(
		math.atan2(aim.Y, horizontalMagnitude),
		TankVisualSpec.MinimumGunElevation,
		TankVisualSpec.MaximumGunElevation
	)
	local gunCFrame = turretCFrame
		* CFrame.new(gunOffset[1], gunOffset[2], gunOffset[3])
		* CFrame.Angles(elevation, 0, 0)
		* CFrame.new(0, 0, state.GunRecoil or 0)
	state.Gun:PivotTo(gunCFrame)
	state.GunDirection = gunCFrame.LookVector
end

function VehicleService:_buildJet(baseRecord, teamId)
	local vehicleId = self:_nextId()
	local spawnCFrame = baseRecord.JetSpawnCFrame
	local teamData = self.Config.TeamById[teamId]
	local color = teamData.Color
	local model = Instance.new("Model")
	model.Name = vehicleId .. "_Jet"
	model:SetAttribute("VehicleId", vehicleId)
	model:SetAttribute("VehicleType", "Jet")
	model:SetAttribute("BaseId", baseRecord.Id)
	model:SetAttribute("TeamId", teamId)
	model:SetAttribute("VisualPaletteKey", FactionVisualSpec.ResolvePaletteKey(teamData.Key))
	model:SetAttribute("VisualPaletteVersion", FactionVisualSpec.Version)
	model:SetAttribute("JetDetailRevision", JetVisualSpec.DetailRevision)
	local accessItem = self:_accessItem("Jet")
	model:SetAttribute("AccessRequired", true)
	model:SetAttribute("RequisitionItemId", if accessItem then accessItem.Id else "")
	model:SetAttribute("RequisitionCost", if accessItem then accessItem.Cost else 0)
	model:SetAttribute("RequisitionDeploymentLimit", self.Config.Shop.VehicleLicenseMaxDeploymentsPerRound)
	model:SetAttribute("DeploymentClaimCount", 0)
	model:SetAttribute("DriverUserId", 0)
	model.Parent = self.MapService.Runtime

	local root = nil
	local landingGearParts = {}
	local exhaustEmitters = {}
	local controlSurfaces = {}
	local boardingPromptAnchor: BasePart? = nil
	local foundLeftElevon = false
	local foundRightElevon = false
	for _, spec in JetVisualSpec.Parts do
		local part = createJetVisualPart(model, spawnCFrame, spec, color, teamData.Key)
		if spec.Name == JetVisualSpec.BoardingPromptAnchorName then
			boardingPromptAnchor = part
		end
		if spec.Role == "Root" then
			root = part
		elseif spec.Role == "LandingGear" then
			table.insert(landingGearParts, part)
		elseif spec.Role == "EngineNozzle" then
			table.insert(exhaustEmitters, createJetExhaustEffects(part))
		elseif spec.Role == "ControlSurface" then
			local side
			if spec.Name == JetVisualSpec.ControlSurfaceNames.Left then
				side = "LEFT"
				foundLeftElevon = true
			elseif spec.Name == JetVisualSpec.ControlSurfaceNames.Right then
				side = "RIGHT"
				foundRightElevon = true
			else
				error("Jet visual spec contains an unknown control surface: " .. spec.Name)
			end
			part:SetAttribute("JetControlSurfaceDynamic", true)
			part:SetAttribute("JetControlSurfaceSide", side)
			part:SetAttribute("JetControlSurfacePolicyVersion", JetVisualSpec.ControlSurfacePolicyVersion)
			part:SetAttribute("JetControlSurfaceHinge", "FORWARD_EDGE")
			table.insert(controlSurfaces, {
				Part = part,
				Side = side,
				BaseCFrame = spawnCFrame:ToObjectSpace(part.CFrame),
				HingeOffsetZ = -part.Size.Z * 0.5,
			})
		end
	end
	if not root then
		error("Jet visual spec is missing its Fuselage root")
	end
	if not boardingPromptAnchor then
		error("Jet visual spec is missing its boarding prompt anchor")
	end
	if #controlSurfaces ~= JetVisualSpec.ControlSurfaceCount or not foundLeftElevon or not foundRightElevon then
		error("Jet visual spec must provide exactly one LeftElevon and one RightElevon")
	end
	model.PrimaryPart = root
	local damageEffects = createVehicleDamageEffects(root, "Jet", self.Config.PerformanceQuality)
	local seatOffset = JetVisualSpec.SeatOffset
	local seat = self:_createSeat(
		model,
		spawnCFrame * CFrame.new(seatOffset[1], seatOffset[2], seatOffset[3]),
		"Jet",
		vehicleId,
		teamId
	)
	seat.Transparency = JetVisualSpec.SeatTransparency
	seat.CanCollide = JetVisualSpec.SeatCanCollide
	seat.CanQuery = false
	seat.CastShadow = false
	local muzzleOffset = JetVisualSpec.MuzzleOffset
	local muzzle = createMuzzle(model, spawnCFrame * CFrame.new(muzzleOffset[1], muzzleOffset[2], muzzleOffset[3]))
	local muzzleEmitter, muzzleLight = createJetMuzzleEffects(muzzle)
	model:SetAttribute("VisualPartCount", #JetVisualSpec.Parts + 2)
	model:SetAttribute("JetControlSurfacePolicyVersion", JetVisualSpec.ControlSurfacePolicyVersion)
	model:SetAttribute("JetCockpitPresentationVersion", JetVisualSpec.CockpitPresentationVersion)
	model:SetAttribute("JetControlSurfaceMode", JetVisualSpec.ControlSurfaceMode)
	model:SetAttribute("JetControlSurfaceCount", #controlSurfaces)
	model:SetAttribute("JetControlSurfaceReady", true)
	model:SetAttribute("JetControlSurfaceInputFresh", false)
	model:SetAttribute("JetControlSurfaceLastCode", "OK")
	model:SetAttribute("LeftElevonDegrees", 0)
	model:SetAttribute("RightElevonDegrees", 0)
	model:SetAttribute("LeftElevonTargetDegrees", 0)
	model:SetAttribute("RightElevonTargetDegrees", 0)
	model:SetAttribute("JetBoardingPolicyVersion", JetVisualSpec.BoardingPolicyVersion)
	model:SetAttribute("JetBoardingPromptAnchorName", JetVisualSpec.BoardingPromptAnchorName)
	model:SetAttribute("JetBoardingPromptMaxDistance", JetVisualSpec.BoardingPromptMaxDistance)
	model:SetAttribute("JetBoardingMarkerPolicyVersion", JetVisualSpec.BoardingMarkerPolicyVersion)
	model:SetAttribute("JetBoardingMarkerMaxDistance", JetVisualSpec.BoardingMarkerMaxDistance)
	model:SetAttribute("JetBoardingMarkerLightRange", JetVisualSpec.BoardingMarkerLightRange)
	model:SetAttribute("JetBoardingRoutePolicyVersion", JetVisualSpec.BoardingRoutePolicyVersion)
	model:SetAttribute("JetBoardingRouteCount", #JetVisualSpec.BoardingRouteOrder)
	model:SetAttribute("JetBoardingApproachX", JetVisualSpec.BoardingApproachOffset[1])
	model:SetAttribute("JetBoardingApproachY", JetVisualSpec.BoardingApproachOffset[2])
	model:SetAttribute("JetBoardingApproachZ", JetVisualSpec.BoardingApproachOffset[3])
	model:SetAttribute("JetParkedCollisionMode", "FUSELAGE_ONLY")
	model:SetAttribute("JetFlightSweepMode", "FULL_SILHOUETTE")
	model:SetAttribute("JetTakeoffClearancePolicyVersion", JetVisualSpec.TakeoffClearancePolicyVersion)
	model:SetAttribute("JetMinimumTakeoffSweepClearance", JetVisualSpec.MinimumTakeoffSweepClearance)

	local maxHealth = self.Config.Vehicles.Jet.MaxHealth
	model:SetAttribute("Health", maxHealth)
	model:SetAttribute("MaxHealth", maxHealth)
	model:SetAttribute("Speed", 0)
	model:SetAttribute("Altitude", spawnCFrame.Position.Y)
	model:SetAttribute("FlightState", "Grounded")
	local boardingMarker = nil
	local boardingMarkerLabel = nil
	local boardingBeaconLight = nil
	if boardingPromptAnchor then
		boardingMarker, boardingMarkerLabel, boardingBeaconLight =
			self:_createJetBoardingMarker(boardingPromptAnchor, teamId)
	end
	self:_tagParts(model, vehicleId)

	local state = {
		Id = vehicleId,
		Type = "Jet",
		BaseId = baseRecord.Id,
		TeamId = teamId,
		Model = model,
		Root = root,
		Seat = seat,
		PromptAnchor = boardingPromptAnchor,
		BoardingMarker = boardingMarker,
		BoardingMarkerLabel = boardingMarkerLabel,
		BoardingBeaconLight = boardingBeaconLight,
		Muzzle = muzzle,
		MuzzleEmitter = muzzleEmitter,
		MuzzleLight = muzzleLight,
		MuzzleFlashToken = 0,
		LandingGearParts = landingGearParts,
		ExhaustEmitters = exhaustEmitters,
		ControlSurfaces = controlSurfaces,
		LeftElevonDegrees = 0,
		RightElevonDegrees = 0,
		EngineActive = false,
		LastVisualAt = 0,
		CFrame = spawnCFrame,
		SpawnCFrame = spawnCFrame,
		RunwayY = spawnCFrame.Position.Y,
		Airborne = false,
		FlightState = "Grounded",
		AimDirection = spawnCFrame.LookVector,
		Speed = 0,
		Health = maxHealth,
		MaxHealth = maxHealth,
		LastDamagedAt = -math.huge,
		LastFireAt = -math.huge,
		LastAimAt = 0,
		LastInputAt = 0,
		ControlThrottle = 0,
		ControlSteer = 0,
		DeploymentClaimsByUserId = {},
		DeploymentClaimCount = 0,
		Alive = true,
	}
	self:_initializeDamageState(state, damageEffects)
	self:_initializeAbilityState(state)
	state.Label = self:_createVehicleLabel(root, "Jet", teamId, maxHealth)
	self:_updateLabel(state)
	self:_makePrompt(state)
	self:_watchSeat(state)
	return state
end

function VehicleService:_spawnSlot(baseId, vehicleType)
	local baseRecord = self.MapService:GetBases()[baseId]
	if not baseRecord then
		return
	end

	self.SlotVehicles[baseId] = self.SlotVehicles[baseId] or {}
	local currentId = self.SlotVehicles[baseId][vehicleType]
	if currentId and self.Vehicles[currentId] then
		return
	end

	local state = if vehicleType == "Tank"
		then self:_buildTank(baseRecord, baseRecord.OwnerTeamId)
		else self:_buildJet(baseRecord, baseRecord.OwnerTeamId)
	self.Vehicles[state.Id] = state
	self.SlotVehicles[baseId][vehicleType] = state.Id
end

function VehicleService:_setStateTeam(state, teamId)
	state.TeamId = teamId
	state.Model:SetAttribute("TeamId", teamId)
	state.Seat:SetAttribute("TeamId", teamId)
	local teamData = self.Config.TeamById[teamId]
	state.Model:SetAttribute("VisualPaletteKey", FactionVisualSpec.ResolvePaletteKey(teamData.Key))
	state.Model:SetAttribute("VisualPaletteVersion", FactionVisualSpec.Version)
	for _, descendant in state.Model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local colorKey = descendant:GetAttribute("VisualColorKey")
			if typeof(colorKey) == "string" then
				descendant.Color = if state.Type == "Tank"
					then tankColor(colorKey, teamData.Key, teamData.Color)
					else jetColor(colorKey, teamData.Key, teamData.Color)
			elseif descendant:GetAttribute("FactionTint") == true then
				descendant.Color = teamData.Color
			end
		end
	end
	state.Label.TextColor3 = teamData.Color
	if state.BoardingMarkerLabel then
		state.BoardingMarkerLabel.TextColor3 = teamData.Color
		local stroke = state.BoardingMarkerLabel:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = teamData.Color
		end
	end
	if state.BoardingBeaconLight then
		state.BoardingBeaconLight.Color = teamData.Color
	end
	local accessItem = self:_accessItem(state.Type)
	state.Prompt.ObjectText = string.format("%s · 许可 C%d", teamData.Name, if accessItem then accessItem.Cost else 0)

	local occupant = state.Seat.Occupant
	if occupant then
		local player = Players:GetPlayerFromCharacter(occupant.Parent)
		if player and self.TeamService:GetTeamId(player) ~= teamId then
			occupant.Sit = false
		end
	end
end

function VehicleService:SetBaseOwner(baseId, teamId)
	for _, state in self.Vehicles do
		if state.BaseId == baseId and state.Alive then
			self:_setStateTeam(state, teamId)
		end
	end
end

function VehicleService:RepairTeamVehiclesInRadius(
	teamId,
	position,
	radius,
	verticalTolerance,
	repairFraction,
	capFraction,
	damageDelaySeconds,
	fireDelaySeconds
)
	if typeof(teamId) ~= "number"
		or typeof(position) ~= "Vector3"
		or not isFiniteNumber(radius)
		or radius <= 0
		or not isFiniteNumber(verticalTolerance)
		or verticalTolerance <= 0
		or not isFiniteNumber(repairFraction)
		or repairFraction <= 0
		or not isFiniteNumber(capFraction)
		or capFraction <= 0
		or capFraction > 1
		or not isFiniteNumber(damageDelaySeconds)
		or damageDelaySeconds < 0
		or not isFiniteNumber(fireDelaySeconds)
		or fireDelaySeconds < 0
	then
		return 0
	end
	local repairedVehicles = 0
	local now = os.clock()
	for _, state in self.Vehicles do
		local occupant = state.Seat.Occupant
		local occupantPlayer = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
		local offset = state.CFrame.Position - position
		local horizontalDistance = Vector2.new(offset.X, offset.Z).Magnitude
		local inputFresh = now - state.LastInputAt <= 0.35
		local stationary = if state.Type == "Jet"
			then state.FlightState == "Grounded" and state.Speed <= 3
			else not inputFresh or math.abs(state.ControlThrottle) <= 0.05
		local repairCap = state.MaxHealth * capFraction
		if state.Alive
			and state.TeamId == teamId
			and occupantPlayer ~= nil
			and self.TeamService:GetTeamId(occupantPlayer) == teamId
			and stationary
			and math.abs(offset.Y) <= verticalTolerance
			and horizontalDistance <= radius
			and now - state.LastDamagedAt >= damageDelaySeconds
			and now - state.LastFireAt >= fireDelaySeconds
			and state.Health < repairCap
		then
			state.Health = math.min(repairCap, state.Health + state.MaxHealth * repairFraction)
			state.Model:SetAttribute("Health", state.Health)
			self:_syncDamageState(state, false)
			self:_updateLabel(state)
			repairedVehicles += 1
		end
	end
	return repairedVehicles
end

function VehicleService:_stateForPlayer(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not humanoid or not seat then
		return nil
	end

	local vehicleId = seat:GetAttribute("VehicleId")
	if typeof(vehicleId) ~= "string" then
		return nil
	end

	local state = self.Vehicles[vehicleId]
	if not state or not state.Alive or state.Seat ~= seat or state.Seat.Occupant ~= humanoid then
		return nil
	end
	local allowed = self:_canPlayerDrive(player, state)
	if not allowed then
		humanoid.Sit = false
		return nil
	end
	return state
end

function VehicleService:_updateTank(state, deltaTime)
	deltaTime = math.clamp(
		deltaTime,
		0,
		self.Config.ReleaseBalance.VehicleRuntimeBounds.MaximumSimulationStepSeconds
	)
	self:_syncAbilityState(state, Workspace:GetServerTimeNow())
	state.GunRecoil = math.max(0, (state.GunRecoil or 0) - deltaTime * 5.4)
	local occupant = state.Seat.Occupant
	if occupant then
		local player = Players:GetPlayerFromCharacter(occupant.Parent)
		local allowed = player and self:_canPlayerDrive(player, state)
		if not allowed then
			occupant.Sit = false
		else
			local inputFresh = os.clock() - state.LastInputAt <= 0.35
			local throttle = if inputFresh then state.ControlThrottle else 0
			local steer = if inputFresh then state.ControlSteer else 0
			local turnMultiplier = state.DamageTurnMultiplier or 1
			local speedMultiplier = state.DamageSpeedMultiplier or 1
			local rotated = state.CFrame
				* CFrame.Angles(0, -steer * self.Config.Vehicles.Tank.TurnRate * turnMultiplier * deltaTime, 0)
			local displacement = rotated.LookVector
				* throttle
				* self.Config.Vehicles.Tank.Speed
				* speedMultiplier
				* deltaTime
			if displacement.Magnitude > 0.01 then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { state.Model }
				params.RespectCanCollide = true
				local envelope = TankVisualSpec.CollisionEnvelope
				local envelopeOffset = TankVisualSpec.CollisionEnvelopeOffset
				local collisionCFrame = rotated * CFrame.new(envelopeOffset[1], envelopeOffset[2], envelopeOffset[3])
				local blocked = Workspace:Blockcast(
					collisionCFrame,
					Vector3.new(envelope[1], envelope[2], envelope[3]),
					displacement,
					params
				)
				if blocked then
					displacement = Vector3.zero
				end
			end
			local newPosition = rotated.Position + displacement
			local boundary = self.Config.Map.WorldBoundary
			newPosition = Vector3.new(
				math.clamp(newPosition.X, -boundary, boundary),
				state.CFrame.Position.Y,
				math.clamp(newPosition.Z, -boundary, boundary)
			)
			local groundParams = RaycastParams.new()
			groundParams.FilterType = Enum.RaycastFilterType.Exclude
			groundParams.FilterDescendantsInstances = { state.Model }
			groundParams.RespectCanCollide = true
			local groundOrigin = Vector3.new(newPosition.X, state.CFrame.Position.Y + 24, newPosition.Z)
			local groundResult = Workspace:Raycast(groundOrigin, Vector3.new(0, -64, 0), groundParams)
			local targetGroundY = if groundResult
				then groundResult.Position.Y + TankVisualSpec.GroundClearance
				else state.GroundY
			local groundBlend = 1 - math.exp(-12 * deltaTime)
			local groundedY = state.CFrame.Position.Y + (targetGroundY - state.CFrame.Position.Y) * groundBlend
			state.GroundY = groundedY
			newPosition = Vector3.new(newPosition.X, groundedY, newPosition.Z)
			local _, yaw = rotated:ToOrientation()
			state.CFrame = CFrame.new(newPosition) * CFrame.Angles(0, yaw, 0)
			state.Model:PivotTo(state.CFrame)
		end
	end

	self:_aimTankTurret(state)
end

function VehicleService:_updateJetControlSurfaces(state, steerInput, pitchInput, deltaTime, inputFresh)
	local nextLeft, nextRight, targetLeft, targetRight, code = JetVisualSpec.stepControlSurfaces(
		state.LeftElevonDegrees,
		state.RightElevonDegrees,
		steerInput,
		pitchInput,
		deltaTime
	)
	state.LeftElevonDegrees = nextLeft
	state.RightElevonDegrees = nextRight
	state.Model:SetAttribute("JetControlSurfaceInputFresh", inputFresh == true)
	state.Model:SetAttribute("JetControlSurfaceLastCode", code)
	state.Model:SetAttribute("LeftElevonDegrees", nextLeft)
	state.Model:SetAttribute("RightElevonDegrees", nextRight)
	state.Model:SetAttribute("LeftElevonTargetDegrees", targetLeft)
	state.Model:SetAttribute("RightElevonTargetDegrees", targetRight)

	for _, record in state.ControlSurfaces do
		local part = record.Part
		if part.Parent then
			local degrees = if record.Side == "LEFT" then nextLeft else nextRight
			local hingeOffsetZ = record.HingeOffsetZ
			part.CFrame = state.CFrame
				* record.BaseCFrame
				* CFrame.new(0, 0, hingeOffsetZ)
				* CFrame.Angles(math.rad(degrees), 0, 0)
				* CFrame.new(0, 0, -hingeOffsetZ)
		end
	end
end

function VehicleService:_updateJetPresentation(state, active, force)
	local now = os.clock()
	local activeChanged = active ~= state.EngineActive
	if not force and not activeChanged and now - state.LastVisualAt < 0.1 then
		return
	end
	state.LastVisualAt = now
	state.EngineActive = active

	local boostActive = state.AbilityActive == true
	local effectiveMaxSpeed = self.Config.VehicleAbilities.EffectiveJetMaxSpeed(
		self.Config.Vehicles.Jet.MaxSpeed * (state.DamageSpeedMultiplier or 1),
		Workspace:GetServerTimeNow(),
		state.AbilityActiveUntil
	)
	local speedRatio = math.clamp(state.Speed / math.max(1, effectiveMaxSpeed), 0, 1)
	for _, emitter in state.ExhaustEmitters do
		emitter.Enabled = active
		emitter.Rate = if active then (18 + speedRatio * 42) * (if boostActive then 1.55 else 1) else 0
	end
	state.Model:SetAttribute("AfterburnerActive", boostActive)

	local altitude = state.CFrame.Position.Y
	local gearVisible = not state.Airborne
		or (altitude < JetVisualSpec.GearHideAltitude and state.Speed < JetVisualSpec.GearHideSpeed)
	for _, part in state.LandingGearParts do
		part.Transparency = if gearVisible then 0 else 1
	end
	state.Model:SetAttribute("Speed", state.Speed)
	state.Model:SetAttribute("Altitude", altitude)
	state.Model:SetAttribute("FlightState", state.FlightState)
end

function VehicleService:_updateJet(state, deltaTime)
	deltaTime = math.clamp(
		deltaTime,
		0,
		self.Config.ReleaseBalance.VehicleRuntimeBounds.MaximumSimulationStepSeconds
	)
	local now = Workspace:GetServerTimeNow()
	self:_syncAbilityState(state, now)
	local occupant = state.Seat.Occupant
	if not occupant then
		self:_cancelJetAbility(state, "DRIVER_EXITED")
		self:_updateJetControlSurfaces(state, 0, 0, deltaTime, false)
		self:_updateJetPresentation(state, false, false)
		return
	end

	local player = Players:GetPlayerFromCharacter(occupant.Parent)
	local allowed = player and self:_canPlayerDrive(player, state)
	if not allowed then
		occupant.Sit = false
		self:_cancelJetAbility(state, "DRIVER_INVALID")
		self:_updateJetControlSurfaces(state, 0, 0, deltaTime, false)
		self:_updateJetPresentation(state, false, true)
		return
	end

	local config = self.Config.Vehicles.Jet
	local effectiveMaxSpeed = self.Config.VehicleAbilities.EffectiveJetMaxSpeed(
		config.MaxSpeed * (state.DamageSpeedMultiplier or 1),
		now,
		state.AbilityActiveUntil
	)
	local desired = if isValidDirection(state.AimDirection) then state.AimDirection.Unit else state.CFrame.LookVector
	desired = Vector3.new(desired.X, math.clamp(desired.Y, -0.72, 0.78), desired.Z).Unit
	local requestedPitch = math.clamp(desired.Y / 0.78, -1, 1)

	local position = state.CFrame.Position
	local horizontalDistance = Vector2.new(position.X, position.Z).Magnitude
	if horizontalDistance > self.Config.Map.WorldBoundary * 0.9 then
		local inward = Vector3.new(-position.X, desired.Y * 400, -position.Z)
		if inward.Magnitude > 1 then
			desired = inward.Unit
		end
	end

	local inputFresh = os.clock() - state.LastInputAt <= 0.35
	local throttle = if inputFresh then state.ControlThrottle else 0
	local steer = if inputFresh then state.ControlSteer else 0
	local surfacePitch = if inputFresh then requestedPitch else 0
	local look
	local roll = 0
	local displacement
	local targetOrientation

	if not state.Airborne then
		local desiredFlat = Vector3.new(desired.X, 0, desired.Z)
		if desiredFlat.Magnitude < 0.05 then
			desiredFlat = Vector3.new(state.CFrame.LookVector.X, 0, state.CFrame.LookVector.Z)
		end
		if desiredFlat.Magnitude < 0.05 then
			desiredFlat = Vector3.new(0, 0, -1)
		end
		desiredFlat = desiredFlat.Unit

		local currentFlat = Vector3.new(state.CFrame.LookVector.X, 0, state.CFrame.LookVector.Z)
		if currentFlat.Magnitude < 0.05 then
			currentFlat = desiredFlat
		else
			currentFlat = currentFlat.Unit
		end
		local turnAlpha = 1
			- math.exp(-config.TurnResponsiveness * 0.55 * (state.DamageTurnMultiplier or 1) * deltaTime)
		local flatBlend = currentFlat:Lerp(desiredFlat, turnAlpha)
		local flatLook = if flatBlend.Magnitude > 0.1 then flatBlend.Unit else desiredFlat

		local nextSpeed, intendedY, liftAlpha, flightState = JetVisualSpec.stepGroundMotion(
			state.Speed,
			throttle,
			position.Y,
			state.RunwayY,
			effectiveMaxSpeed,
			deltaTime
		)
		state.Speed = nextSpeed
		state.FlightState = flightState
		local pitchRatio = math.min(JetVisualSpec.TakeoffPitch, liftAlpha * JetVisualSpec.TakeoffPitch)
		look = (flatLook + Vector3.yAxis * pitchRatio).Unit
		displacement = flatLook * state.Speed * deltaTime + Vector3.yAxis * (intendedY - position.Y)
		targetOrientation = CFrame.lookAt(position, position + look)
	else
		local currentLook = state.CFrame.LookVector
		local alpha = 1 - math.exp(-config.TurnResponsiveness * (state.DamageTurnMultiplier or 1) * deltaTime)
		local blended = currentLook:Lerp(desired, alpha)
		look = if blended.Magnitude > 0.1 then blended.Unit else desired
		local speedAlpha = (throttle + 1) * 0.5
		local targetSpeed = config.MinSpeed + (effectiveMaxSpeed - config.MinSpeed) * speedAlpha
		state.Speed += (targetSpeed - state.Speed) * math.min(1, deltaTime * 1.8)
		state.Speed = math.min(state.Speed, effectiveMaxSpeed)
		roll = -steer * math.rad(24)
		displacement = look * state.Speed * deltaTime
		targetOrientation = CFrame.lookAt(position, position + look) * CFrame.Angles(0, 0, roll)
		state.FlightState = "Airborne"
	end

	local collisionParams = RaycastParams.new()
	collisionParams.FilterType = Enum.RaycastFilterType.Exclude
	collisionParams.FilterDescendantsInstances = { state.Model, occupant.Parent }
	collisionParams.RespectCanCollide = true
	local envelope = JetVisualSpec.CollisionEnvelope
	local envelopeOffset = JetVisualSpec.CollisionEnvelopeOffset
	local envelopeSize = Vector3.new(envelope[1], envelope[2], envelope[3])
	local offsetCFrame = CFrame.new(envelopeOffset[1], envelopeOffset[2], envelopeOffset[3])
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { state.Model, occupant.Parent }
	overlapParams.RespectCanCollide = true
	local _, angularDistance = state.CFrame:ToObjectSpace(targetOrientation):ToAxisAngle()
	local sweepSegments = math.max(1, math.ceil(math.abs(angularDistance) / math.rad(8)))
	local blocked = #Workspace:GetPartBoundsInBox(state.CFrame * offsetCFrame, envelopeSize, overlapParams) > 0
	for segmentIndex = 1, sweepSegments do
		if blocked then
			break
		end
		local startAlpha = (segmentIndex - 1) / sweepSegments
		local endAlpha = segmentIndex / sweepSegments
		local startOrientation = state.CFrame:Lerp(targetOrientation, startAlpha)
		local endOrientation = state.CFrame:Lerp(targetOrientation, endAlpha)
		local segmentStart = startOrientation + displacement * startAlpha
		local segmentDisplacement = displacement * (endAlpha - startAlpha)
		if segmentDisplacement.Magnitude > 0.001
			and Workspace:Blockcast(segmentStart * offsetCFrame, envelopeSize, segmentDisplacement, collisionParams)
		then
			blocked = true
			break
		end
		local segmentEnd = endOrientation + displacement * endAlpha
		if #Workspace:GetPartBoundsInBox(segmentEnd * offsetCFrame, envelopeSize, overlapParams) > 0 then
			blocked = true
			break
		end
	end
	if blocked then
		self:_eliminateVehicleOccupant(state, nil)
		self:_destroyVehicle(state, true)
		return
	end

	local newPosition = position + displacement
	local boundary = self.Config.Map.WorldBoundary
	local minimumAltitude = if state.Airborne then self.Config.Map.JetMinAltitude else state.RunwayY
	newPosition = Vector3.new(
		math.clamp(newPosition.X, -boundary, boundary),
		math.clamp(newPosition.Y, minimumAltitude, self.Config.Map.JetMaxAltitude),
		math.clamp(newPosition.Z, -boundary, boundary)
	)
	if not state.Airborne and newPosition.Y >= self.Config.Map.JetMinAltitude then
		state.Airborne = true
		state.FlightState = "Airborne"
	end
	state.CFrame = CFrame.lookAt(newPosition, newPosition + look) * CFrame.Angles(0, 0, roll)
	state.Model:PivotTo(state.CFrame)
	self:_updateJetControlSurfaces(state, steer, surfacePitch, deltaTime, inputFresh)
	self:_updateJetPresentation(state, true, false)
end

function VehicleService:_updateLabel(state)
	if state.Label and state.Label.Parent then
		local accessItem = self:_accessItem(state.Type)
		state.Label.Text = string.format(
			"%s  %d HP  ·  C%d许可",
			state.Type == "Tank" and "坦克" or "战斗机",
			math.max(0, math.floor(state.Health + 0.5)),
			if accessItem then accessItem.Cost else 0
		)
		if state.DamageStateId and state.DamageStateId ~= "HEALTHY" then
			state.Label.Text ..= "  ·  " .. tostring(state.DamageDisplayName)
		end
	end
end

function VehicleService:_createExplosion(position, radius)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastRadius = radius
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.Parent = Workspace
end

function VehicleService:_destroyVehicle(state, shouldRespawn)
	if not state.Alive then
		return
	end
	state.Alive = false
	if state.Type == "Jet" then
		state.AbilityActiveUntil = 0
	end

	local occupant = state.Seat.Occupant
	if occupant then
		occupant.Sit = false
	end
	self.Remotes.AudioEvent:FireAllClients("VEHICLE_EXPLOSION", state.CFrame.Position)
	self:_createExplosion(state.CFrame.Position, state.Type == "Tank" and 18 or 14)

	self.Vehicles[state.Id] = nil
	local slots = self.SlotVehicles[state.BaseId]
	if slots and slots[state.Type] == state.Id then
		slots[state.Type] = nil
	end
	state.Model:Destroy()

	if shouldRespawn then
		local generation = self.Generation
		local baseId = state.BaseId
		local vehicleType = state.Type
		task.delay(self.Config.Vehicles.RespawnSeconds, function()
			if self.Generation == generation and self.MapService.Runtime and self.MapService.Runtime.Parent then
				self:_spawnSlot(baseId, vehicleType)
			end
		end)
	end
end

function VehicleService:_eliminateVehicleOccupant(state, attackerPlayer, sourceId)
	local occupant = state.Seat.Occupant
	if not occupant or occupant.Health <= 0 then
		return false, false, false
	end
	local occupantPlayer = Players:GetPlayerFromCharacter(occupant.Parent)
	local eligibleEnemyOccupant = false
	if occupantPlayer and attackerPlayer and occupantPlayer ~= attackerPlayer then
		local occupantTeamId = self.TeamService:GetTeamId(occupantPlayer)
		local attackerTeamId = self.TeamService:GetTeamId(attackerPlayer)
		eligibleEnemyOccupant = occupantTeamId ~= nil and attackerTeamId ~= nil and occupantTeamId ~= attackerTeamId
	end
	local occupantCharacter = occupant.Parent
	occupant.Health = 0
	local rewardEligible = false
	if eligibleEnemyOccupant and self.EconomyService then
		local _, granted = self.EconomyService:RecordElimination(
			attackerPlayer,
			occupantPlayer,
			occupantCharacter,
			sourceId
		)
		rewardEligible = granted == true
	end
	if eligibleEnemyOccupant and self.SpotService then
		self.SpotService:RecordPlayerEliminated(attackerPlayer, occupantPlayer, rewardEligible)
	end
	return true, eligibleEnemyOccupant, rewardEligible
end

function VehicleService:_damageState(state, damage, attackerPlayer, sourceId)
	if not state.Alive or not isFiniteNumber(damage) or damage <= 0 then
		return false, false
	end
	state.LastDamagedAt = os.clock()
	local healthBefore = state.Health
	state.Health = math.max(0, state.Health - damage)
	state.Model:SetAttribute("Health", state.Health)
	self:_syncDamageState(state, false)
	self:_updateLabel(state)
	if attackerPlayer and self.EconomyService and state.Health < healthBefore then
		local occupant = state.Seat.Occupant
		local occupantPlayer = occupant and Players:GetPlayerFromCharacter(occupant.Parent) or nil
		if occupantPlayer then
			self.EconomyService:RecordDamageActivity(
				attackerPlayer,
				healthBefore - state.Health,
				occupantPlayer
			)
		end
	end
	local destroyed = state.Health <= 0
	if destroyed then
		local _, eligibleEnemyOccupant, occupantRewardEligible = self:_eliminateVehicleOccupant(
			state,
			attackerPlayer,
			sourceId
		)
		if eligibleEnemyOccupant and occupantRewardEligible and attackerPlayer and self.EconomyService then
			self.EconomyService:RecordVehicleDestroyed(attackerPlayer, state.Id, state.Type)
		end
		if self.SpotService then
			self.SpotService:RecordVehicleDestroyed(
				attackerPlayer,
				state.Id,
				eligibleEnemyOccupant and occupantRewardEligible
			)
		end
		self:_destroyVehicle(state, true)
	end
	return true, destroyed
end

function VehicleService:DamageFromPart(part, damage, attackerTeamId, attackerPlayer, sourceId)
	local current = part
	local vehicleId = nil
	while current and current ~= Workspace do
		local candidate = current:GetAttribute("VehicleId")
		if typeof(candidate) == "string" then
			vehicleId = candidate
			break
		end
		current = current.Parent
	end

	if not vehicleId then
		return false, false
	end
	local state = self.Vehicles[vehicleId]
	if not state or state.TeamId == attackerTeamId then
		return false, false
	end
	return self:_damageState(state, damage, attackerPlayer, sourceId)
end

function VehicleService:_damagePlayer(attacker, targetHumanoid, damage, sourceId, sourcePosition)
	if not self.Config.CombatIntegrity.IsActiveRound(self.GameState:GetAttribute("RoundPhase")) then
		return false, false
	end
	local targetCharacter = targetHumanoid.Parent
	local targetPlayer = targetCharacter and Players:GetPlayerFromCharacter(targetCharacter)
	if not targetPlayer or targetPlayer == attacker then
		return false, false
	end
	local targetTeamId = self.TeamService:GetTeamId(targetPlayer)
	local attackerTeamId = self.TeamService:GetTeamId(attacker)
	if not targetTeamId or not attackerTeamId or targetTeamId == attackerTeamId then
		return false, false
	end
	local healthBefore = targetHumanoid.Health
	if healthBefore <= 0 then
		return false, false
	end
	targetHumanoid:TakeDamage(damage)
	local hit = targetHumanoid.Health < healthBefore
	if hit and targetPlayer then
		targetPlayer:SetAttribute("LastDamageAt", os.clock())
		if self.DamageFeedbackService then
			self.DamageFeedbackService:Publish(
				attacker,
				targetPlayer,
				healthBefore,
				targetHumanoid.Health,
				sourcePosition,
				sourceId
			)
		end
		if self.EconomyService then
			self.EconomyService:RecordDamageActivity(
				attacker,
				healthBefore - targetHumanoid.Health,
				targetPlayer
			)
		end
	end
	local killed = hit and targetHumanoid.Health <= 0
	if killed then
		if self.EconomyService then
			local _, rewardEligible = self.EconomyService:RecordElimination(
				attacker,
				targetPlayer,
				targetCharacter,
				sourceId
			)
			if self.SpotService then
				self.SpotService:RecordPlayerEliminated(attacker, targetPlayer, rewardEligible)
			end
		elseif self.SpotService then
			self.SpotService:RecordPlayerEliminated(attacker, targetPlayer, true)
		end
	end
	return hit, killed
end

function VehicleService:_raycast(state, direction, range)
	local origin = state.Muzzle.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { state.Model }
	params.IgnoreWater = true
	local result = Workspace:Raycast(origin, direction.Unit * range, params)
	return origin, result, if result then result.Position else origin + direction.Unit * range
end

function VehicleService:_blastVisibility(origin, targetPosition, verticalRadius, exclusions)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclusions
	params.IgnoreWater = true
	params.RespectCanCollide = false
	local visibleSamples = 0
	for _, offsetY in { -verticalRadius, 0, verticalRadius } do
		local direction = targetPosition + Vector3.new(0, offsetY, 0) - origin
		if direction.Magnitude <= 0.5 or Workspace:Raycast(origin, direction, params) == nil then
			visibleSamples += 1
		end
	end
	return visibleSamples / 3
end

function VehicleService:_fireTank(player, state)
	local config = self.Config.Vehicles.Tank
	local direction = state.GunDirection
	state.GunRecoil = 0.85
	if state.MuzzleEmitter then
		state.MuzzleEmitter:Emit(8)
	end
	if state.MuzzleLight then
		state.MuzzleFlashToken += 1
		local token = state.MuzzleFlashToken
		state.MuzzleLight.Enabled = true
		task.delay(0.065, function()
			if state.Alive and token == state.MuzzleFlashToken and state.MuzzleLight.Parent then
				state.MuzzleLight.Enabled = false
			end
		end)
	end
	local origin, result, hitPosition = self:_raycast(state, direction, config.Range)
	local blastOrigin = if result then hitPosition + result.Normal * 0.25 else hitPosition
	self:_createExplosion(hitPosition, config.BlastRadius)
	local confirmed = false
	local killedAny = false
	local attackerTeamId = state.TeamId
	for _, targetPlayer in Players:GetPlayers() do
		if targetPlayer ~= player and self.TeamService:GetTeamId(targetPlayer) ~= attackerTeamId then
			local character = targetPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local seatPart = humanoid and humanoid.SeatPart
			local protectedByVehicle = seatPart and typeof(seatPart:GetAttribute("VehicleId")) == "string"
			if humanoid
				and root
				and root:IsA("BasePart")
				and humanoid.Health > 0
				and not protectedByVehicle
			then
				local distance = (root.Position - hitPosition).Magnitude
				local visibility = if distance <= config.BlastRadius
					then self:_blastVisibility(blastOrigin, root.Position, 1.8, { state.Model, character })
					else 0
				if visibility > 0 then
					local falloff = 1 - (distance / config.BlastRadius) * 0.45
					local hit, killed = self:_damagePlayer(
						player,
						humanoid,
						config.Damage * falloff * visibility,
						"Tank",
						hitPosition
					)
					confirmed = confirmed or hit
					killedAny = killedAny or killed
				end
			end
		end
	end

	local vehicleTargets = {}
	for _, otherState in self.Vehicles do
		if otherState ~= state
			and otherState.TeamId ~= attackerTeamId
			and otherState.Alive
			and (otherState.CFrame.Position - hitPosition).Magnitude <= config.BlastRadius
		then
			local visibility = self:_blastVisibility(
				blastOrigin,
				otherState.CFrame.Position,
				2.2,
				{ state.Model, otherState.Model }
			)
			if visibility > 0 then
				table.insert(vehicleTargets, { State = otherState, Visibility = visibility })
			end
		end
	end
	for _, target in vehicleTargets do
		local hit, destroyed = self:_damageState(target.State, config.VehicleDamage * target.Visibility, player, "Tank")
		confirmed = hit or confirmed
		killedAny = destroyed or killedAny
	end
	if self.DestructionService then
		local damagedCovers, _destroyedCovers = self.DestructionService:DamageInRadius(
			blastOrigin,
			config.BlastRadius,
			config.Damage * self.Config.Destruction.TankDamageMultiplier,
			"TANK"
		)
		confirmed = damagedCovers > 0 or confirmed
	end

	self.Remotes.ShotFX:FireAllClients(origin, hitPosition, attackerTeamId, "Tank", player.UserId)
	if confirmed then
		self.Remotes.HitConfirm:FireClient(player, killedAny)
	end
	return result
end

function VehicleService:_fireJet(player, state)
	local config = self.Config.Vehicles.Jet
	local direction = state.CFrame.LookVector
	if state.MuzzleEmitter then
		state.MuzzleEmitter:Emit(3)
	end
	if state.MuzzleLight then
		state.MuzzleFlashToken += 1
		local token = state.MuzzleFlashToken
		state.MuzzleLight.Enabled = true
		task.delay(0.035, function()
			if state.Alive and token == state.MuzzleFlashToken and state.MuzzleLight.Parent then
				state.MuzzleLight.Enabled = false
			end
		end)
	end
	local origin, result, hitPosition = self:_raycast(state, direction, config.Range)
	local confirmed = false
	local killed = false
	if result then
		local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
		local targetHumanoid = hitModel and hitModel:FindFirstChildOfClass("Humanoid")
		if targetHumanoid then
			confirmed, killed = self:_damagePlayer(
				player,
				targetHumanoid,
				config.Damage,
				"Jet",
				origin
			)
		else
			confirmed, killed = self:DamageFromPart(result.Instance, config.VehicleDamage, state.TeamId, player, "Jet")
		end
	end
	self.Remotes.ShotFX:FireAllClients(origin, hitPosition, state.TeamId, "Jet", player.UserId)
	if confirmed then
		self.Remotes.HitConfirm:FireClient(player, killed)
	end
end

function VehicleService:_onAim(player, direction, throttle, steer)
	if not isValidDirection(direction) then
		return
	end
	if not isFiniteNumber(throttle) or not isFiniteNumber(steer) then
		return
	end
	local state = self:_stateForPlayer(player)
	if state then
		local now = os.clock()
		if now - state.LastAimAt < 0.02 then
			return
		end
		state.LastAimAt = now
		state.LastInputAt = now
		state.AimDirection = direction.Unit
		state.ControlThrottle = math.clamp(throttle, -1, 1)
		state.ControlSteer = math.clamp(steer, -1, 1)
	end
end

function VehicleService:_onFire(player, direction)
	if not isValidDirection(direction) then
		return
	end
	local state = self:_stateForPlayer(player)
	if not state then
		return
	end
	state.AimDirection = direction.Unit

	local now = os.clock()
	local interval = if state.Type == "Tank" then self.Config.Vehicles.Tank.FireInterval else self.Config.Vehicles.Jet.FireInterval
	if now - state.LastFireAt < interval then
		return
	end
	state.LastFireAt = now
	if state.Type == "Tank" then
		self:_aimTankTurret(state)
		self:_fireTank(player, state)
	else
		self:_fireJet(player, state)
	end
end

function VehicleService:ResetAll()
	self.Generation += 1
	self:_clearAbilityEffects()
	local existing = {}
	for _, state in self.Vehicles do
		table.insert(existing, state)
	end
	for _, state in existing do
		self:_destroyVehicle(state, false)
	end
	self.Vehicles = {}
	self.SlotVehicles = {}

	for baseId in self.MapService:GetBases() do
		self:_spawnSlot(baseId, "Tank")
		self:_spawnSlot(baseId, "Jet")
	end
end

function VehicleService:Start()
	if self.Started then
		return
	end
	self.Started = true
	assert(self.MovementIntegrityService, "VehicleService requires MovementIntegrityService")
	self:ResetAll()
	local remoteGuard = assert(self.RemoteGuard, "VehicleService requires RemoteGuard")
	self.GameState:SetAttribute("VehicleAbilityReady", true)
	self.GameState:SetAttribute("VehicleAbilityVersion", self.Config.VehicleAbilities.Version)
	self.GameState:SetAttribute("VehicleAbilityCount", #self.Config.VehicleAbilities.AbilityOrder)
	self.GameState:SetAttribute("VehicleDamageStateReady", true)
	self.GameState:SetAttribute("VehicleDamageStateVersion", self.Config.VehicleDamageStates.Version)
	self.GameState:SetAttribute("VehicleDamageStateCount", #self.Config.VehicleDamageStates.Order)
	self.GameState:SetAttribute("VehicleDamageEffectEmitterCount", self.Config.VehicleDamageStates.EffectEmitterCount)
	self.GameState:SetAttribute("JetControlSurfaceReady", true)
	self.GameState:SetAttribute("JetControlSurfacePolicyVersion", JetVisualSpec.ControlSurfacePolicyVersion)
	self.GameState:SetAttribute("JetControlSurfaceMode", JetVisualSpec.ControlSurfaceMode)
	self.GameState:SetAttribute("JetControlSurfaceCount", JetVisualSpec.ControlSurfaceCount)

	self.Remotes.VehicleAim.OnServerEvent:Connect(function(player, direction, throttle, steer)
		if not remoteGuard:Allow(player, "VehicleAim") then
			return
		end
		self:_onAim(player, direction, throttle, steer)
	end)
	self.Remotes.VehicleFire.OnServerEvent:Connect(function(player, direction)
		if not remoteGuard:Allow(player, "VehicleFire") then
			return
		end
		self:_onFire(player, direction)
	end)
	self.Remotes.VehicleAbility.OnServerEvent:Connect(function(player)
		if not remoteGuard:Allow(player, "VehicleAbility") then
			return
		end
		self:_onAbility(player)
	end)
	self.Remotes.ExitVehicle.OnServerEvent:Connect(function(player)
		if not remoteGuard:Allow(player, "ExitVehicle") then
			return
		end
		local state = self:_stateForPlayer(player)
		if state and state.Seat.Occupant then
			state.Seat.Occupant.Sit = false
		end
	end)

	RunService.Heartbeat:Connect(function(deltaTime)
		for _, state in self.Vehicles do
			if state.Alive then
				if state.Type == "Tank" then
					self:_updateTank(state, deltaTime)
				else
					self:_updateJet(state, deltaTime)
				end
			end
		end
	end)
end

return VehicleService
