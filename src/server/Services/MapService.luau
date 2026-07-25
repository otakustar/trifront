--!strict

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseSectorLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BaseSectorLayout"))
local BattlefieldLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BattlefieldLayout"))
local FactionVisualSpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FactionVisualSpec"))
local WorldGeometrySpec = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WorldGeometrySpec"))

local MapService = {}
MapService.__index = MapService

local function configureBasePart(part, parent, name, size, cframe, color, material)
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function createPart(parent, name, size, cframe, color, material)
	return configureBasePart(Instance.new("Part"), parent, name, size, cframe, color, material)
end

local function createShapedPart(parent, name, size, cframe, color, material, shape)
	if shape == "Wedge" then
		return configureBasePart(Instance.new("WedgePart"), parent, name, size, cframe, color, material)
	elseif shape == "CornerWedge" then
		return configureBasePart(Instance.new("CornerWedgePart"), parent, name, size, cframe, color, material)
	end
	local part = createPart(parent, name, size, cframe, color, material)
	if shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	end
	return part
end

local function createBillboard(parent, text, color, offset)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "WorldLabel"
	billboard.Size = UDim2.fromOffset(330, 68)
	billboard.StudsOffsetWorldSpace = offset or Vector3.new(0, 12, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 550
	billboard.Parent = parent

	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
	label.BackgroundTransparency = 0.18
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	return label
end

local MATERIALS = {
	Concrete = Enum.Material.Concrete,
	Metal = Enum.Material.Metal,
	DiamondPlate = Enum.Material.DiamondPlate,
	Glass = Enum.Material.Glass,
	Fabric = Enum.Material.Fabric,
	Wood = Enum.Material.WoodPlanks,
	Ground = Enum.Material.Ground,
	Neon = Enum.Material.Neon,
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Asphalt = Enum.Material.Asphalt,
	Grass = Enum.Material.Grass,
}

local COLORS = {
	Concrete = Color3.fromRGB(104, 106, 106),
	ConcreteDark = Color3.fromRGB(62, 66, 69),
	Metal = Color3.fromRGB(88, 94, 99),
	MetalDark = Color3.fromRGB(31, 35, 39),
	Glass = Color3.fromRGB(107, 187, 210),
	Sandbag = Color3.fromRGB(127, 113, 78),
	Crate = Color3.fromRGB(105, 76, 45),
	Earth = Color3.fromRGB(91, 76, 55),
	EarthDark = Color3.fromRGB(52, 45, 37),
	BurntMetal = Color3.fromRGB(55, 50, 47),
	Asphalt = Color3.fromRGB(58, 59, 61),
	Marking = Color3.fromRGB(235, 229, 200),
	WarmLight = Color3.fromRGB(255, 221, 164),
	WarningRed = Color3.fromRGB(234, 62, 53),
}

local function paletteColor(factionKey, domain, colorKey, fallback)
	local values = FactionVisualSpec.ResolveColor(factionKey, domain, colorKey)
	if values then
		return Color3.fromRGB(values[1], values[2], values[3])
	end
	return fallback
end

local function sectorColor(colorKey, teamColor, factionKey)
	if colorKey == "Team" then
		return teamColor
	elseif colorKey == "TeamDark" then
		return teamColor:Lerp(Color3.new(0, 0, 0), 0.22)
	end
	return paletteColor(factionKey, "Base", colorKey, COLORS[colorKey] or COLORS.Concrete)
end

local function createSectorPart(parent, baseCFrame, spec, teamColor, factionKey)
	local size = spec.Size
	local position = spec.Position
	local rotation = spec.Rotation
	local part = createShapedPart(
		parent,
		spec.Name,
		Vector3.new(size[1], size[2], size[3]),
		baseCFrame
			* CFrame.new(position[1], position[2], position[3])
			* CFrame.Angles(math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3])),
		sectorColor(spec.Color, teamColor, factionKey),
		MATERIALS[spec.Material] or Enum.Material.SmoothPlastic,
		spec.Shape
	)
	part.CanCollide = spec.CanCollide
	part.CanTouch = false
	part.CanQuery = spec.CanQuery
	part.CastShadow = spec.CastShadow
	part.Transparency = spec.Transparency
	part:SetAttribute("SectorRole", spec.Role)
	part:SetAttribute("VisualColorKey", spec.Color)
	part:SetAttribute("VisualPaletteDomain", "Base")
	if spec.Color == "Team" then
		part:SetAttribute("FactionAccent", true)
	end
	if spec.Light then
		local light = Instance.new("PointLight")
		light.Name = "SectorLight"
		light.Brightness = spec.Light.Brightness
		light.Range = spec.Light.Range
		light.Color = sectorColor(spec.Light.Color, teamColor, factionKey)
		light.Shadows = spec.Light.Shadows
		light.Parent = part
	end
	return part
end

local function createBattlefieldPart(parent, originCFrame, spec, teamColor)
	local size = spec.Size
	local position = spec.Position
	local rotation = spec.Rotation
	local color = if spec.Color == "Team" and teamColor then teamColor else COLORS[spec.Color] or COLORS.Concrete
	local part = createShapedPart(
		parent,
		spec.Name,
		Vector3.new(size[1], size[2], size[3]),
		originCFrame
			* CFrame.new(position[1], position[2], position[3])
			* CFrame.Angles(math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3])),
		color,
		MATERIALS[spec.Material] or Enum.Material.Concrete,
		spec.Shape
	)
	part.CanCollide = spec.CanCollide
	part.CanTouch = false
	part.CanQuery = spec.CanQuery
	part.CastShadow = spec.CastShadow
	part.Transparency = spec.Transparency
	part:SetAttribute("BattlefieldRole", spec.Role)
	part:SetAttribute("VisualColorKey", spec.Color)
	if spec.Color == "Team" then
		part:SetAttribute("FactionAccent", true)
	end
	if spec.Light then
		local light = Instance.new("PointLight")
		light.Name = "BattlefieldLight"
		light.Brightness = spec.Light.Brightness
		light.Range = spec.Light.Range
		light.Color = if spec.Light.Color == "Team" and teamColor
			then teamColor
			else COLORS[spec.Light.Color] or COLORS.WarmLight
		light.Shadows = spec.Light.Shadows
		light.Parent = part
	end
	return part
end

local function buildBaseSector(baseModel, baseCFrame, teamData)
	local sector = Instance.new("Folder")
	sector.Name = "BaseSector"
	sector.Parent = baseModel

	local accentParts = {}
	local function addSpecs(specs)
		for _, spec in specs do
			local part = createSectorPart(sector, baseCFrame, spec, teamData.Color, teamData.Key)
			if spec.Color == "Team" then
				table.insert(accentParts, part)
			end
		end
	end

	addSpecs(BaseSectorLayout.Parts)
	local variantParts = BaseSectorLayout.Variants[teamData.Key] or {}
	addSpecs(variantParts)
	baseModel:SetAttribute("SectorTheme", teamData.Key)
	baseModel:SetAttribute("VisualPaletteKey", FactionVisualSpec.ResolvePaletteKey(teamData.Key))
	baseModel:SetAttribute("VisualPaletteVersion", FactionVisualSpec.Version)
	baseModel:SetAttribute("VisualPaletteOwnerMode", "INITIAL_FACTION")
	baseModel:SetAttribute("SectorLayoutVersion", BaseSectorLayout.Version)
	baseModel:SetAttribute("SectorPartCount", #BaseSectorLayout.Parts + #variantParts)
	baseModel:SetAttribute("JetAccessRoutePolicyVersion", BaseSectorLayout.JetAccessRoutePolicyVersion)
	baseModel:SetAttribute("JetAccessRoutePointCount", #BaseSectorLayout.JetAccessRoute)
	baseModel:SetAttribute("JetAccessGuidePartCount", #BaseSectorLayout.JetAccessGuideNames)
	return accentParts
end

function MapService.new(config, gameState)
	local self = setmetatable({}, MapService)
	self.Config = config
	self.GameState = gameState
	self.Bases = {}
	self.Objectives = {}
	self.ReinforcementSpawns = {}
	self.ApproachAccents = {}
	self.Runtime = nil
	return self
end

function MapService:_buildCenter(runtime, objectivesState)
	local center = Instance.new("Folder")
	center.Name = "CentralFort"
	center.Parent = runtime
	center:SetAttribute("LayoutVersion", BattlefieldLayout.Version)
	center:SetAttribute("SectorCopies", BattlefieldLayout.SectorCopies)

	local core = Instance.new("Folder")
	core.Name = "Core"
	core.Parent = center
	local partCount = 0
	local collidableCount = 0
	local queryableCount = 0
	local shadowCasterCount = 0
	local lightCount = 0
	local objectiveZone = nil
	local supplyPerimeter = nil
	local function addSpecs(parent, originCFrame, specs, teamColor, approachAccentParts)
		for _, spec in specs do
			local part = createBattlefieldPart(parent, originCFrame, spec, teamColor)
			partCount += 1
			if spec.CanCollide then
				collidableCount += 1
			end
			if spec.CanQuery then
				queryableCount += 1
			end
			if spec.CastShadow then
				shadowCasterCount += 1
			end
			if spec.Light then
				lightCount += 1
			end
			if spec.Name == "CentralSupplyZone" then
				objectiveZone = part
			elseif spec.Name == "CentralSupplyPerimeter" then
				supplyPerimeter = part
			end
			if spec.Role == "ApproachAccent" and approachAccentParts then
				table.insert(approachAccentParts, part)
			end
		end
	end
	addSpecs(core, CFrame.new(), BattlefieldLayout.CoreParts)

	for _, baseData in self.Config.Bases do
		local approach = Instance.new("Folder")
		approach.Name = "Approach_" .. baseData.Id
		approach:SetAttribute("BaseId", baseData.Id)
		approach.Parent = center
		local flatTarget = Vector3.new(baseData.Position.X, 0, baseData.Position.Z)
		local sectorCFrame = CFrame.lookAt(Vector3.zero, flatTarget)
		local teamData = self.Config.TeamById[baseData.InitialTeamId]
		local approachAccentParts = {}
		addSpecs(
			approach,
			sectorCFrame,
			BattlefieldLayout.SectorParts,
			if teamData then teamData.Color else COLORS.Marking,
			approachAccentParts
		)
		approach:SetAttribute("AccentOwnerTeamId", baseData.InitialTeamId)
		approach:SetAttribute("AccentPartCount", #approachAccentParts)
		approach:SetAttribute("AccentOwnerMode", "CURRENT_BASE_OWNER")
		self.ApproachAccents[baseData.Id] = {
			Folder = approach,
			Parts = approachAccentParts,
		}
	end

	center:SetAttribute("PartCount", partCount)
	center:SetAttribute("CollidablePartCount", collidableCount)
	center:SetAttribute("QueryablePartCount", queryableCount)
	center:SetAttribute("ShadowCasterCount", shadowCasterCount)
	center:SetAttribute("LightCount", lightCount)
	if objectiveZone then
		objectiveZone:SetAttribute("ObjectiveId", self.Config.CentralObjective.Id)
		if supplyPerimeter then
			supplyPerimeter:SetAttribute("ObjectiveId", self.Config.CentralObjective.Id)
		end
		local worldLabel = createBillboard(
			objectiveZone,
			self.Config.CentralObjective.DisplayName,
			Color3.fromRGB(205, 210, 220),
			Vector3.new(0, 18, 0)
		)
		local stateFolder = Instance.new("Folder")
		stateFolder.Name = self.Config.CentralObjective.Id
		stateFolder:SetAttribute("DisplayName", self.Config.CentralObjective.DisplayName)
		stateFolder:SetAttribute("ObjectiveType", self.Config.CentralObjective.ObjectiveType)
		stateFolder:SetAttribute("OwnerTeamId", self.Config.CentralObjective.InitialOwnerTeamId)
		stateFolder:SetAttribute("CaptureTeamId", 0)
		stateFolder:SetAttribute("CaptureProgress", 0)
		stateFolder:SetAttribute("Contested", false)
		stateFolder:SetAttribute("Active", false)
		stateFolder.Parent = objectivesState
		self.Objectives[self.Config.CentralObjective.Id] = {
			Id = self.Config.CentralObjective.Id,
			DisplayName = self.Config.CentralObjective.DisplayName,
			ObjectiveType = self.Config.CentralObjective.ObjectiveType,
			InitialOwnerTeamId = self.Config.CentralObjective.InitialOwnerTeamId,
			OwnerTeamId = self.Config.CentralObjective.InitialOwnerTeamId,
			Position = self.Config.CentralObjective.Position,
			CaptureRadius = self.Config.CentralObjective.CaptureRadius,
			Zone = objectiveZone,
			SupplyPerimeter = supplyPerimeter,
			WorldLabel = worldLabel,
			StateFolder = stateFolder,
			Active = false,
		}
		self:SetObjectiveOwner(self.Config.CentralObjective.Id, self.Config.CentralObjective.InitialOwnerTeamId)
		self:SetObjectiveCaptureState(self.Config.CentralObjective.Id, 0, 0, false, false)
	end
end

function MapService:_buildRoad(runtime, basePosition)
	local roadSpec = WorldGeometrySpec.Road
	local center = Vector3.new(0, roadSpec.CenterY, 0)
	local start = Vector3.new(basePosition.X, roadSpec.CenterY, basePosition.Z)
	local midpoint = (start + center) / 2
	local distance = (center - start).Magnitude
	createPart(
		runtime,
		"Road",
		Vector3.new(roadSpec.Width, roadSpec.Thickness, distance),
		CFrame.lookAt(midpoint, center),
		COLORS.Asphalt,
		Enum.Material.Asphalt
	)
end

function MapService:_buildBase(runtime, baseData, basesState)
	local teamData = self.Config.TeamById[baseData.InitialTeamId]
	local baseModel = Instance.new("Model")
	baseModel.Name = baseData.Id
	baseModel:SetAttribute("BaseId", baseData.Id)
	baseModel:SetAttribute("InitialTeamId", baseData.InitialTeamId)
	baseModel:SetAttribute("OwnerTeamId", baseData.InitialTeamId)
	baseModel.Parent = runtime

	local baseCFrame = CFrame.lookAt(baseData.Position, Vector3.new(0, 0, 0))
	local padSpec = BaseSectorLayout.BasePad
	local pad = createPart(
		baseModel,
		"BasePad",
		Vector3.new(padSpec.Size[1], padSpec.Size[2], padSpec.Size[3]),
		baseCFrame * CFrame.new(padSpec.Position[1], padSpec.Position[2], padSpec.Position[3]),
		paletteColor(teamData.Key, "Base", padSpec.Color, COLORS[padSpec.Color] or Color3.fromRGB(62, 66, 69)),
		MATERIALS[padSpec.Material] or Enum.Material.Concrete
	)
	baseModel.PrimaryPart = pad

	local captureZone = createPart(
		baseModel,
		"CaptureZone",
		Vector3.new(0.24, self.Config.Map.CaptureRadius * 2, self.Config.Map.CaptureRadius * 2),
		CFrame.new(baseData.Position + Vector3.new(0, 2.42, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		teamData.Color,
		Enum.Material.Neon
	)
	captureZone.Shape = Enum.PartType.Cylinder
	captureZone.CanCollide = false
	captureZone.CanTouch = false
	captureZone.CanQuery = false
	captureZone.CastShadow = false
	captureZone.Transparency = 0.9

	local pole = createPart(baseModel, "FlagPole", Vector3.new(1, 34, 1), baseCFrame * CFrame.new(0, 19, 0), Color3.fromRGB(210, 210, 210), Enum.Material.Metal)
	local flag = createPart(baseModel, "Flag", Vector3.new(1, 10, 18), baseCFrame * CFrame.new(0, 29, -8.5), teamData.Color, Enum.Material.Fabric)
	flag.CanCollide = false
	local worldLabel = createBillboard(pole, baseData.DisplayName, teamData.Color, Vector3.new(0, 27, 0))
	local anchors = BaseSectorLayout.Anchors

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "OwnedSpawn"
	spawnLocation.Size = Vector3.new(18, 1, 18)
	spawnLocation.CFrame = baseCFrame
		* CFrame.new(anchors.OwnedSpawn[1], anchors.OwnedSpawn[2], anchors.OwnedSpawn[3])
		* CFrame.Angles(0, math.rad(BaseSectorLayout.OwnedSpawnYawDegrees), 0)
	spawnLocation.Anchored = true
	spawnLocation.CanCollide = true
	spawnLocation.Neutral = false
	spawnLocation.TeamColor = BrickColor.new(teamData.BrickColor)
	spawnLocation.Duration = self.Config.Player.SpawnProtectionSeconds
	spawnLocation.Color = teamData.Color
	spawnLocation.Transparency = BaseSectorLayout.SpawnLocationTransparency
	spawnLocation.Material = Enum.Material.SmoothPlastic
	spawnLocation.CanCollide = false
	spawnLocation.CanTouch = false
	spawnLocation.CanQuery = false
	spawnLocation.CastShadow = false
	spawnLocation:SetAttribute("SpawnFacingPolicyVersion", BaseSectorLayout.OwnedSpawnFacingPolicyVersion)
	spawnLocation:SetAttribute("SpawnFacingYawDegrees", BaseSectorLayout.OwnedSpawnYawDegrees)
	spawnLocation:SetAttribute("SpawnVisualPolicyVersion", BaseSectorLayout.SpawnVisualPolicyVersion)
	spawnLocation.Parent = baseModel

	local reinforcement = Instance.new("SpawnLocation")
	reinforcement.Name = "ReinforcementSpawn"
	reinforcement.Size = Vector3.new(18, 1, 18)
	reinforcement.CFrame = baseCFrame
		* CFrame.new(anchors.ReinforcementSpawn[1], anchors.ReinforcementSpawn[2], anchors.ReinforcementSpawn[3])
	reinforcement.Anchored = true
	reinforcement.Neutral = true
	reinforcement.Duration = self.Config.Player.SpawnProtectionSeconds
	reinforcement.Color = teamData.Color
	reinforcement.Transparency = BaseSectorLayout.SpawnLocationTransparency
	reinforcement.Material = Enum.Material.SmoothPlastic
	reinforcement.CanCollide = false
	reinforcement.CanTouch = false
	reinforcement.CanQuery = false
	reinforcement.CastShadow = false
	reinforcement:SetAttribute("SpawnVisualPolicyVersion", BaseSectorLayout.SpawnVisualPolicyVersion)
	reinforcement.Parent = baseModel
	self.ReinforcementSpawns[baseData.InitialTeamId] = reinforcement

	local runwaySpec = BaseSectorLayout.Runway
	local runway = createPart(
		baseModel,
		"Runway",
		Vector3.new(runwaySpec.Size[1], runwaySpec.Size[2], runwaySpec.Size[3]),
		baseCFrame * CFrame.new(runwaySpec.Position[1], runwaySpec.Position[2], runwaySpec.Position[3]),
		paletteColor(teamData.Key, "Base", "Asphalt", Color3.fromRGB(46, 48, 52)),
		Enum.Material.Asphalt
	)
	runway:SetAttribute("Runway", true)
	local accentParts = buildBaseSector(baseModel, baseCFrame, teamData)
	local approachAccentRecord = self.ApproachAccents[baseData.Id]

	local baseState = Instance.new("Folder")
	baseState.Name = baseData.Id
	baseState:SetAttribute("DisplayName", baseData.DisplayName)
	baseState:SetAttribute("OwnerTeamId", baseData.InitialTeamId)
	baseState:SetAttribute("CaptureTeamId", 0)
	baseState:SetAttribute("CaptureProgress", 0)
	baseState:SetAttribute("Contested", false)
	baseState:SetAttribute("LeadingTeamId", 0)
	baseState:SetAttribute("LeadAdvantage", 0)
	baseState:SetAttribute("CaptureMultiplier", 1)
	baseState:SetAttribute("CaptureRevision", 0)
	baseState:SetAttribute("VisualPaletteKey", FactionVisualSpec.ResolvePaletteKey(teamData.Key))
	baseState:SetAttribute("VisualPaletteVersion", FactionVisualSpec.Version)
	baseState.Parent = basesState

	local baseRecord = {
		Id = baseData.Id,
		DisplayName = baseData.DisplayName,
		InitialTeamId = baseData.InitialTeamId,
		OwnerTeamId = baseData.InitialTeamId,
		Position = baseData.Position,
		Model = baseModel,
		CaptureZone = captureZone,
		Flag = flag,
		WorldLabel = worldLabel,
		SpawnLocation = spawnLocation,
		ReinforcementSpawn = reinforcement,
		TankSpawnCFrame = baseCFrame * CFrame.new(anchors.TankSpawn[1], anchors.TankSpawn[2], anchors.TankSpawn[3]),
		JetSpawnCFrame = baseCFrame * CFrame.new(anchors.JetSpawn[1], anchors.JetSpawn[2], anchors.JetSpawn[3]),
		AccentParts = accentParts,
		ApproachAccentFolder = if approachAccentRecord then approachAccentRecord.Folder else nil,
		ApproachAccentParts = if approachAccentRecord then approachAccentRecord.Parts else {},
		StateFolder = baseState,
		CaptureStateDirty = false,
	}

	self.Bases[baseData.Id] = baseRecord
	return baseRecord
end

function MapService:Build()
	local oldRuntime = Workspace:FindFirstChild("TriFrontRuntime")
	if oldRuntime then
		oldRuntime:Destroy()
	end

	local runtime = Instance.new("Folder")
	runtime.Name = "TriFrontRuntime"
	runtime.Parent = Workspace
	self.Runtime = runtime
	self.Bases = {}
	self.Objectives = {}
	self.ReinforcementSpawns = {}
	self.ApproachAccents = {}

	local oldBasesState = self.GameState:FindFirstChild("Bases")
	if oldBasesState then
		oldBasesState:Destroy()
	end

	local basesState = Instance.new("Folder")
	basesState.Name = "Bases"
	basesState.Parent = self.GameState
	local oldObjectivesState = self.GameState:FindFirstChild("Objectives")
	if oldObjectivesState then
		oldObjectivesState:Destroy()
	end
	local objectivesState = Instance.new("Folder")
	objectivesState.Name = "Objectives"
	objectivesState.Parent = self.GameState

	local groundSpec = WorldGeometrySpec.Ground
	local ground = createPart(
		runtime,
		"Ground",
		Vector3.new(self.Config.Map.HalfSize * 2, self.Config.Map.GroundThickness, self.Config.Map.HalfSize * 2),
		CFrame.new(0, -self.Config.Map.GroundThickness / 2, 0),
		Color3.fromRGB(groundSpec.Color[1], groundSpec.Color[2], groundSpec.Color[3]),
		MATERIALS[groundSpec.Material] or Enum.Material.Grass
	)
	ground.Locked = true

	self:_buildCenter(runtime, objectivesState)
	for _, baseData in self.Config.Bases do
		self:_buildRoad(runtime, baseData.Position)
		self:_buildBase(runtime, baseData, basesState)
	end

end

function MapService:GetBases()
	return self.Bases
end

function MapService:GetObjectives()
	return self.Objectives
end

function MapService:GetSpawnForTeam(teamId)
	local owned = {}
	for _, baseRecord in self.Bases do
		if baseRecord.OwnerTeamId == teamId then
			table.insert(owned, baseRecord.SpawnLocation)
		end
	end

	if #owned > 0 then
		return owned[math.random(1, #owned)]
	end

	return self.ReinforcementSpawns[teamId]
end

function MapService:SetBaseOwner(baseId, teamId)
	local baseRecord = self.Bases[baseId]
	local teamData = self.Config.TeamById[teamId]
	if not baseRecord or not teamData then
		return
	end

	baseRecord.OwnerTeamId = teamId
	baseRecord.CaptureStateDirty = true
	baseRecord.Model:SetAttribute("OwnerTeamId", teamId)
	baseRecord.StateFolder:SetAttribute("OwnerTeamId", teamId)
	baseRecord.CaptureZone.Color = teamData.Color
	baseRecord.Flag.Color = teamData.Color
	baseRecord.WorldLabel.TextColor3 = teamData.Color
	baseRecord.SpawnLocation.TeamColor = BrickColor.new(teamData.BrickColor)
	baseRecord.SpawnLocation.Color = teamData.Color
	for _, accentPart in baseRecord.AccentParts do
		if accentPart.Parent then
			accentPart.Color = teamData.Color
		end
	end
	if baseRecord.ApproachAccentFolder and baseRecord.ApproachAccentFolder.Parent then
		baseRecord.ApproachAccentFolder:SetAttribute("AccentOwnerTeamId", teamId)
	end
	for _, accentPart in baseRecord.ApproachAccentParts do
		if accentPart.Parent then
			accentPart.Color = teamData.Color
		end
	end
end

function MapService:SetCaptureState(baseId, captureTeamId, progress, contested, leadingTeamId, leadAdvantage, captureMultiplier)
	local baseRecord = self.Bases[baseId]
	if not baseRecord then
		return
	end
	local safeLeadingTeamId = if typeof(leadingTeamId) == "number" and self.Config.TeamById[leadingTeamId]
		then leadingTeamId
		else 0
	local safeLeadAdvantage = if safeLeadingTeamId ~= 0 and typeof(leadAdvantage) == "number"
		then math.max(0, math.floor(leadAdvantage))
		else 0
	local safeMultiplier = if typeof(captureMultiplier) == "number"
		and captureMultiplier == captureMultiplier
		and math.abs(captureMultiplier) < 100
		then math.max(0.01, captureMultiplier)
		else 1
	local progressPercent = math.floor(math.clamp(progress, 0, 1) * 100 + 0.5)
	local safeContested = contested == true
	local stateFolder = baseRecord.StateFolder
	local changed = baseRecord.CaptureStateDirty == true
		or stateFolder:GetAttribute("CaptureTeamId") ~= captureTeamId
		or stateFolder:GetAttribute("CaptureProgress") ~= progressPercent
		or stateFolder:GetAttribute("Contested") ~= safeContested
		or stateFolder:GetAttribute("LeadingTeamId") ~= safeLeadingTeamId
		or stateFolder:GetAttribute("LeadAdvantage") ~= safeLeadAdvantage
		or stateFolder:GetAttribute("CaptureMultiplier") ~= safeMultiplier
	if not changed then
		return
	end

	stateFolder:SetAttribute("CaptureTeamId", captureTeamId)
	stateFolder:SetAttribute("CaptureProgress", progressPercent)
	stateFolder:SetAttribute("Contested", safeContested)
	stateFolder:SetAttribute("LeadingTeamId", safeLeadingTeamId)
	stateFolder:SetAttribute("LeadAdvantage", safeLeadAdvantage)
	stateFolder:SetAttribute("CaptureMultiplier", safeMultiplier)
	baseRecord.CaptureStateDirty = false
	stateFolder:SetAttribute("CaptureRevision", (stateFolder:GetAttribute("CaptureRevision") or 0) + 1)
end

function MapService:_updateObjectiveVisual(record)
	local ownerData = self.Config.TeamById[record.OwnerTeamId]
	local captureTeamId = record.StateFolder:GetAttribute("CaptureTeamId") or 0
	local captureData = self.Config.TeamById[captureTeamId]
	local progress = record.StateFolder:GetAttribute("CaptureProgress") or 0
	local contested = record.StateFolder:GetAttribute("Contested") == true
	local active = record.StateFolder:GetAttribute("Active") == true
	local neutralColor = Color3.fromRGB(158, 165, 178)
	local displayColor = if contested
		then Color3.fromRGB(245, 204, 76)
		else if progress > 0 and captureData then captureData.Color else if ownerData then ownerData.Color else neutralColor
	record.Zone.Color = displayColor
	record.Zone.Transparency = if active then 0.72 else if contested or progress > 0 then 0.8 else 0.88
	if record.SupplyPerimeter then
		record.SupplyPerimeter.Color = displayColor
		record.SupplyPerimeter.Transparency = if active then 0.9 else if contested then 0.91 else 0.95
	end
	record.WorldLabel.TextColor3 = displayColor
	if contested then
		record.WorldLabel.Text = record.DisplayName .. "\n争夺中"
	elseif progress > 0 and captureData then
		record.WorldLabel.Text = string.format("%s\n%s %d%%", record.DisplayName, captureData.Name, progress)
	elseif ownerData and active then
		record.WorldLabel.Text = record.DisplayName .. "\n" .. ownerData.Name .. " 补给启用"
	elseif ownerData then
		record.WorldLabel.Text = record.DisplayName .. "\n" .. ownerData.Name .. " 稳定中"
	else
		record.WorldLabel.Text = record.DisplayName .. "\n中立"
	end
end

function MapService:SetObjectiveOwner(objectiveId, teamId)
	local record = self.Objectives[objectiveId]
	if not record or (teamId ~= 0 and not self.Config.TeamById[teamId]) then
		return
	end
	record.OwnerTeamId = teamId
	record.StateFolder:SetAttribute("OwnerTeamId", teamId)
	self:_updateObjectiveVisual(record)
end

function MapService:SetObjectiveCaptureState(objectiveId, captureTeamId, progress, contested, active)
	local record = self.Objectives[objectiveId]
	if not record then
		return
	end
	record.Active = active == true
	record.StateFolder:SetAttribute("CaptureTeamId", captureTeamId)
	record.StateFolder:SetAttribute("CaptureProgress", math.floor(math.clamp(progress, 0, 1) * 100 + 0.5))
	record.StateFolder:SetAttribute("Contested", contested == true)
	record.StateFolder:SetAttribute("Active", active == true)
	self:_updateObjectiveVisual(record)
end

return MapService
