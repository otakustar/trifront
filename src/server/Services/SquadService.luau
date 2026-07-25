--!strict

local Players = game:GetService("Players")

local SquadService = {}
SquadService.__index = SquadService

function SquadService.new(config, gameState, teamService)
	local self = setmetatable({}, SquadService)
	self.Config = config
	self.Spec = config.Squad
	self.GameState = gameState
	self.TeamService = teamService
	self.RebalanceQueued = false
	self.Revision = 0
	return self
end

function SquadService:_clearPlayer(player)
	player:SetAttribute("SquadKey", "")
	player:SetAttribute("SquadNumber", 0)
	player:SetAttribute("SquadSlot", 0)
	player:SetAttribute("SquadLeader", false)
end

function SquadService:_rebalance()
	self.RebalanceQueued = false
	local squadCount = 0
	local assigned = {}
	for _, teamData in self.Config.Teams do
		local members = {}
		local userIds = {}
		for _, player in Players:GetPlayers() do
			if self.TeamService:GetTeamId(player) == teamData.Id then
				members[player.UserId] = player
				table.insert(userIds, player.UserId)
			end
		end
		local assignments = self.Spec.BuildAssignments(teamData.Id, userIds)
		local highestSquad = 0
		for userId, assignment in assignments do
			local player = members[userId]
			if player then
				assigned[player] = true
				player:SetAttribute("SquadKey", assignment.Key)
				player:SetAttribute("SquadNumber", assignment.Number)
				player:SetAttribute("SquadSlot", assignment.Slot)
				player:SetAttribute("SquadLeader", assignment.Leader)
				highestSquad = math.max(highestSquad, assignment.Number)
			end
		end
		squadCount += highestSquad
	end
	for _, player in Players:GetPlayers() do
		if not assigned[player] then
			self:_clearPlayer(player)
		end
	end
	self.Revision += 1
	self.GameState:SetAttribute("SquadRevision", self.Revision)
	self.GameState:SetAttribute("SquadCount", squadCount)
end

function SquadService:QueueRebalance()
	if self.RebalanceQueued then
		return
	end
	self.RebalanceQueued = true
	task.defer(function()
		self:_rebalance()
	end)
end

function SquadService:_setupPlayer(player)
	self:_clearPlayer(player)
	player:GetPropertyChangedSignal("Team"):Connect(function()
		self:QueueRebalance()
	end)
	self:QueueRebalance()
end

function SquadService:Start()
	self.GameState:SetAttribute("SquadVersion", self.Spec.Version)
	self.GameState:SetAttribute("SquadServiceReady", true)
	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function()
		self:QueueRebalance()
	end)
	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end
	self:QueueRebalance()
end

return SquadService
