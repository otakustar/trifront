--!strict

local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local Debris = game:GetService("Debris")

local TeamService = {}
TeamService.__index = TeamService

function TeamService.new(config)
	local self = setmetatable({}, TeamService)
	self.Config = config
	self.TeamsById = {}
	self.SpawnProvider = nil
	self.JoinSequence = 0
	self.SetupPlayers = {}
	self.SetupCharacters = {}
	self.EconomyService = nil
	return self
end

function TeamService:SetEconomyService(economyService)
	self.EconomyService = economyService
end

function TeamService:CreateTeams()
	for _, teamData in self.Config.Teams do
		local team = Teams:FindFirstChild(teamData.Key)
		if not team or not team:IsA("Team") then
			team = Instance.new("Team")
			team.Name = teamData.Key
			team.Parent = Teams
		end

		team.AutoAssignable = false
		team.TeamColor = BrickColor.new(teamData.BrickColor)
		team:SetAttribute("FactionId", teamData.Id)
		team:SetAttribute("DisplayName", teamData.Name)
		self.TeamsById[teamData.Id] = team
	end
end

function TeamService:GetTeamId(player)
	local team = player.Team
	if not team then
		return nil
	end

	local factionId = team:GetAttribute("FactionId")
	if typeof(factionId) == "number" then
		return factionId
	end

	return nil
end

function TeamService:GetTeamById(teamId)
	return self.TeamsById[teamId]
end

function TeamService:AssignBalancedTeam(player)
	local counts = {}
	local smallest = math.huge
	for _, teamData in self.Config.Teams do
		local team = self.TeamsById[teamData.Id]
		local count = #team:GetPlayers()
		counts[teamData.Id] = count
		smallest = math.min(smallest, count)
	end

	local candidates = {}
	for _, teamData in self.Config.Teams do
		if counts[teamData.Id] == smallest then
			table.insert(candidates, teamData.Id)
		end
	end

	self.JoinSequence += 1
	local selectedId = candidates[((self.JoinSequence - 1) % #candidates) + 1]
	player.Team = self.TeamsById[selectedId]
	player.Neutral = false
	player:SetAttribute("FactionId", selectedId)
	self:RefreshPlayerSpawn(player)
end

function TeamService:SetSpawnProvider(provider)
	self.SpawnProvider = provider
	self:RefreshAllSpawns()
end

function TeamService:RefreshPlayerSpawn(player)
	if not self.SpawnProvider then
		return
	end

	local teamId = self:GetTeamId(player)
	if not teamId then
		return
	end

	local spawnLocation = self.SpawnProvider(teamId)
	if spawnLocation and spawnLocation:IsA("SpawnLocation") then
		player.RespawnLocation = spawnLocation
	end
end

function TeamService:RefreshAllSpawns()
	for _, player in Players:GetPlayers() do
		self:RefreshPlayerSpawn(player)
	end
end

function TeamService:_applySpawnFacing(player, character)
	local spawnLocation = player.RespawnLocation
	local root = character:FindFirstChild("HumanoidRootPart")
	if not spawnLocation
		or not spawnLocation:IsA("SpawnLocation")
		or not root
		or not root:IsA("BasePart")
	then
		return false
	end

	local spawnLook = spawnLocation.CFrame.LookVector
	local flatLook = Vector3.new(spawnLook.X, 0, spawnLook.Z)
	if flatLook.Magnitude <= 0.001 then
		return false
	end

	local currentPivot = character:GetPivot()
	local facingPivot = CFrame.lookAt(currentPivot.Position, currentPivot.Position + flatLook.Unit)
	character:PivotTo(facingPivot)
	character:SetAttribute(
		"SpawnFacingPolicyVersion",
		spawnLocation:GetAttribute("SpawnFacingPolicyVersion") or 0
	)
	character:SetAttribute("SpawnFacingApplied", true)
	character:SetAttribute("SpawnFacingSpawnName", spawnLocation.Name)
	character:SetAttribute("SpawnFacingDot", facingPivot.LookVector:Dot(flatLook.Unit))
	return true
end

function TeamService:_setupCharacter(player, character)
	if self.SetupCharacters[player.UserId] == character then
		return
	end
	self.SetupCharacters[player.UserId] = character
	self:RefreshPlayerSpawn(player)

	local humanoid = character:WaitForChild("Humanoid", 8)
	character:WaitForChild("HumanoidRootPart", 8)
	if player.Character ~= character then
		return
	end
	self:_applySpawnFacing(player, character)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Once(function()
			if player.Character == character then
				if self.EconomyService then
					self.EconomyService:RecordDeath(player, character)
				end
				self:RefreshPlayerSpawn(player)
			end
		end)
	end

	if player.Character ~= character then
		return
	end
	local forceField = Instance.new("ForceField")
	forceField.Visible = false
	forceField.Parent = character
	Debris:AddItem(forceField, self.Config.Player.SpawnProtectionSeconds)
end

function TeamService:_setupPlayer(player)
	if self.SetupPlayers[player.UserId] then
		return
	end
	self.SetupPlayers[player.UserId] = true
	if not self:GetTeamId(player) then
		self:AssignBalancedTeam(player)
	else
		self:RefreshPlayerSpawn(player)
	end

	player.CharacterAdded:Connect(function(character)
		self:_setupCharacter(player, character)
	end)

	local currentCharacter = player.Character
	if currentCharacter then
		task.defer(function()
			if player.Parent and player.Character == currentCharacter then
				self:_setupCharacter(player, currentCharacter)
			end
		end)
	end
end

function TeamService:Start()
	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.SetupPlayers[player.UserId] = nil
		self.SetupCharacters[player.UserId] = nil
	end)

	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end
end

return TeamService
