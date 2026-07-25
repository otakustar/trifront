--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local RoundDebriefSpec = require(ReplicatedStorage.Shared.RoundDebriefSpec)

local RoundService = {}
RoundService.__index = RoundService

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

function RoundService.new(config, gameState, mapService, teamService, captureService, combatService, vehicleService, economyService, remotes)
	local self = setmetatable({}, RoundService)
	self.Config = config
	self.GameState = gameState
	self.MapService = mapService
	self.TeamService = teamService
	self.CaptureService = captureService
	self.CombatService = combatService
	self.VehicleService = vehicleService
	self.EconomyService = economyService
	self.RoundLimit = config.RoundLimit
	self.ShopService = nil
	self.DestructionService = nil
	self.Remotes = remotes
	self.RoundNumber = 1
	self.RoundToken = 0
	self.VictoryLocked = false
	local debriefFolder = gameState:FindFirstChild(RoundDebriefSpec.FolderName)
	if debriefFolder and not debriefFolder:IsA("Folder") then
		debriefFolder:Destroy()
		debriefFolder = nil
	end
	if not debriefFolder then
		debriefFolder = Instance.new("Folder")
		debriefFolder.Name = RoundDebriefSpec.FolderName
		debriefFolder.Parent = gameState
	end
	self.DebriefFolder = debriefFolder
	local accelerated = isMultiplayerSmokeTest()
	self.MultiplayerSmokeTest = accelerated
	local roundLimitValid, roundLimitCode = self.RoundLimit.Validate(config.Round.MaximumSeconds)
	assert(roundLimitValid, "Round limit rejected: " .. roundLimitCode)
	self.Timing = {
		MaximumSeconds = config.Round.MaximumSeconds,
		VictoryDisplaySeconds = if accelerated then 0.8 else config.Round.VictoryDisplaySeconds,
		ResetDelaySeconds = if accelerated then 0.4 else config.Round.ResetDelaySeconds,
	}
	return self
end

function RoundService:SetDestructionService(destructionService)
	self.DestructionService = destructionService
end

function RoundService:SetShopService(shopService)
	self.ShopService = shopService
end

function RoundService:_announce(message, duration)
	self.Remotes.Announcement:FireAllClients(message, duration or 3)
end

function RoundService:_safeEconomy(methodName, ...)
	local method = self.EconomyService and self.EconomyService[methodName]
	if typeof(method) ~= "function" then
		return nil
	end
	local ok, result = pcall(method, self.EconomyService, ...)
	if not ok then
		warn("[TRI-FRONT] economy event failed: " .. methodName .. " " .. tostring(result))
		return nil
	end
	return result
end

function RoundService:_safeShop(methodName, ...)
	local method = self.ShopService and self.ShopService[methodName]
	if typeof(method) ~= "function" then
		return nil
	end
	local ok, first, second = pcall(method, self.ShopService, ...)
	if not ok then
		warn("[TRI-FRONT] shop round event failed: " .. methodName .. " " .. tostring(first))
		return nil
	end
	return first, second
end

function RoundService:_waitForStudioRoundEndRelease(token)
	if not self.MultiplayerSmokeTest then
		return token == self.RoundToken
	end
	while token == self.RoundToken do
		local testFolder = ReplicatedStorage:FindFirstChild("MultiplayerTest")
		if not testFolder
			or testFolder:GetAttribute("Protocol") ~= "TriFrontMultiplayerSmoke"
			or testFolder:GetAttribute("HoldVictoryReset") ~= true
		then
			return true
		end
		task.wait(0.05)
	end
	return false
end

function RoundService:_findWinner()
	local ownerId = nil
	for _, baseRecord in self.MapService:GetBases() do
		if not ownerId then
			ownerId = baseRecord.OwnerTeamId
		elseif baseRecord.OwnerTeamId ~= ownerId then
			return nil
		end
	end
	return ownerId
end

function RoundService:_armRoundLimit()
	local startedAt = workspace:GetServerTimeNow()
	local endsAt = startedAt + self.Timing.MaximumSeconds
	local token = self.RoundToken
	local roundNumber = self.RoundNumber
	self.GameState:SetAttribute("RoundLimitVersion", self.RoundLimit.Version)
	self.GameState:SetAttribute("RoundMaximumSeconds", self.Timing.MaximumSeconds)
	self.GameState:SetAttribute("RoundStartedAt", startedAt)
	self.GameState:SetAttribute("RoundEndsAt", endsAt)
	self.GameState:SetAttribute("RoundResolution", "ACTIVE")

	task.delay(self.Timing.MaximumSeconds, function()
		if token ~= self.RoundToken
			or roundNumber ~= self.RoundNumber
			or self.VictoryLocked
			or self.GameState:GetAttribute("RoundPhase") ~= "Active"
		then
			return
		end

		local ownerTeamIds = {}
		local bases = self.MapService:GetBases()
		for _, baseData in self.Config.Bases do
			local baseRecord = bases[baseData.Id]
			if not baseRecord then
				warn("[TRI-FRONT] round timeout missing base state: " .. tostring(baseData.Id))
				self:_declareDraw("TIME_LIMIT_FAIL_CLOSED_DRAW")
				return
			end
			table.insert(ownerTeamIds, baseRecord.OwnerTeamId)
		end

		local resolution = self.RoundLimit.ResolveTimeout(ownerTeamIds)
		if not resolution then
			warn("[TRI-FRONT] round timeout rejected invalid ownership state")
			self:_declareDraw("TIME_LIMIT_FAIL_CLOSED_DRAW")
		elseif resolution.WinnerTeamId > 0 then
			self:_declareVictory(resolution.WinnerTeamId)
		else
			self:_declareDraw(resolution.Code)
		end
	end)
end

function RoundService:_clearDebrief(roundNumber)
	for _, child in self.DebriefFolder:GetChildren() do
		child:Destroy()
	end
	self.DebriefFolder:SetAttribute("Version", RoundDebriefSpec.Version)
	self.DebriefFolder:SetAttribute("Active", false)
	self.DebriefFolder:SetAttribute("RoundNumber", roundNumber)
	self.DebriefFolder:SetAttribute("WinnerTeamId", 0)
	self.DebriefFolder:SetAttribute("PlayerCount", 0)
	self.DebriefFolder:SetAttribute("TopCount", 0)
	self.DebriefFolder:SetAttribute("VictoryEndsAt", 0)
	self.DebriefFolder:SetAttribute("ResolutionCode", "ACTIVE")
	self.DebriefFolder:SetAttribute("Revision", (self.DebriefFolder:GetAttribute("Revision") or 0) + 1)
end

function RoundService:_publishDebrief(teamId, endsAt, resolutionCode)
	local rawEntries = {}
	for _, player in Players:GetPlayers() do
		local snapshot = self.EconomyService:GetSnapshot(player)
		local playerTeamId = self.TeamService:GetTeamId(player)
		if not snapshot or not playerTeamId then
			warn("[TRI-FRONT] round debrief missing economy/team state for " .. player.Name)
			return false
		end
		table.insert(rawEntries, {
			UserId = player.UserId,
			UserName = player.Name,
			DisplayName = player.DisplayName,
			TeamId = playerTeamId,
			RoundScore = snapshot.RoundScore,
			SessionScore = snapshot.SessionScore,
			Credits = snapshot.Credits,
			Kills = snapshot.Kills,
			Deaths = snapshot.Deaths,
		})
	end

	local snapshot = RoundDebriefSpec.Build(self.RoundNumber, teamId, rawEntries)
	if not snapshot then
		warn("[TRI-FRONT] round debrief snapshot rejected")
		return false
	end

	for _, child in self.DebriefFolder:GetChildren() do
		child:Destroy()
	end
	for _, entry in snapshot.Entries do
		local entryName = RoundDebriefSpec.EntryName(entry.UserId)
		if not entryName then
			warn("[TRI-FRONT] round debrief entry name rejected")
			return false
		end
		local entryFolder = Instance.new("Folder")
		entryFolder.Name = entryName
		entryFolder:SetAttribute("UserId", entry.UserId)
		entryFolder:SetAttribute("UserName", entry.UserName)
		entryFolder:SetAttribute("DisplayName", entry.DisplayName)
		entryFolder:SetAttribute("TeamId", entry.TeamId)
		entryFolder:SetAttribute("RoundScore", entry.RoundScore)
		entryFolder:SetAttribute("SessionScore", entry.SessionScore)
		entryFolder:SetAttribute("Credits", entry.Credits)
		entryFolder:SetAttribute("Kills", entry.Kills)
		entryFolder:SetAttribute("Deaths", entry.Deaths)
		entryFolder:SetAttribute("Rank", entry.Rank)
		entryFolder:SetAttribute("Winner", entry.Winner)
		entryFolder:SetAttribute("Top", entry.Top)
		entryFolder.Parent = self.DebriefFolder
	end

	self.DebriefFolder:SetAttribute("Version", RoundDebriefSpec.Version)
	self.DebriefFolder:SetAttribute("Active", true)
	self.DebriefFolder:SetAttribute("RoundNumber", snapshot.RoundNumber)
	self.DebriefFolder:SetAttribute("WinnerTeamId", snapshot.WinnerTeamId)
	self.DebriefFolder:SetAttribute("PlayerCount", snapshot.PlayerCount)
	self.DebriefFolder:SetAttribute("TopCount", snapshot.TopCount)
	self.DebriefFolder:SetAttribute("VictoryEndsAt", endsAt)
	self.DebriefFolder:SetAttribute("ResolutionCode", resolutionCode)
	self.DebriefFolder:SetAttribute("Revision", (self.DebriefFolder:GetAttribute("Revision") or 0) + 1)
	return true
end

function RoundService:_resetRound(token)
	if token ~= self.RoundToken then
		return
	end

	self.GameState:SetAttribute("RoundPhase", "Resetting")
	self:_safeShop("BeginRound", self.RoundNumber + 1)
	self:_clearDebrief(self.RoundNumber + 1)
	self.CaptureService:ResetRoundState()
	self.VehicleService:ResetAll()
	if self.DestructionService then self.DestructionService:ResetAll() end
	self.TeamService:RefreshAllSpawns()
	self.CombatService:ResetPlayers()

	for _, player in Players:GetPlayers() do
		self.TeamService:RefreshPlayerSpawn(player)
		task.spawn(function()
			if player.Parent then
				player:LoadCharacterAsync()
			end
		end)
	end

	task.wait(self.Timing.ResetDelaySeconds)
	if token ~= self.RoundToken then
		return
	end

	self.RoundNumber += 1
	self.GameState:SetAttribute("RoundNumber", self.RoundNumber)
	self.GameState:SetAttribute("WinnerTeamId", 0)
	self.GameState:SetAttribute("RoundPhase", "Active")
	self:_safeEconomy("BeginRound", self.RoundNumber)
	self.VictoryLocked = false
	self:_armRoundLimit()
	self.CaptureService:SetEnabled(true)
	self:_announce("新一轮开始：占领全部三座基地", 4)
end

function RoundService:_declareOutcome(teamId, phase, resolutionCode, message)
	if self.VictoryLocked then
		return
	end
	self.VictoryLocked = true
	self.RoundToken += 1
	local token = self.RoundToken

	local victoryEndsAt = workspace:GetServerTimeNow() + self.Timing.VictoryDisplaySeconds
	self.CaptureService:SetEnabled(false)
	self.GameState:SetAttribute("RoundEndsAt", 0)
	self.GameState:SetAttribute("RoundResolution", resolutionCode)
	self.GameState:SetAttribute("WinnerTeamId", teamId)
	if teamId > 0 then
		self:_safeEconomy("RecordVictory", teamId, self.RoundNumber)
	end
	self:_publishDebrief(teamId, victoryEndsAt, resolutionCode)
	self.GameState:SetAttribute("RoundPhase", phase)
	self:_announce(message, self.Timing.VictoryDisplaySeconds)

	task.delay(self.Timing.VictoryDisplaySeconds, function()
		if self:_waitForStudioRoundEndRelease(token) then
			self:_resetRound(token)
		end
	end)
end

function RoundService:_declareVictory(teamId)
	local teamData = self.Config.TeamById[teamId]
	if not teamData then
		return
	end
	self:_declareOutcome(
		teamId,
		"Victory",
		self.RoundLimit.Codes.TOTAL_CONTROL,
		teamData.Name .. " 控制了全部基地，取得胜利！"
	)
end

function RoundService:_declareDraw(resolutionCode)
	self:_declareOutcome(
		0,
		"Draw",
		resolutionCode or self.RoundLimit.Codes.TIME_LIMIT_DRAW,
		"时间耗尽：没有军团控制全部基地，本回合平局"
	)
end

function RoundService:OnBaseCaptured(baseId, teamId, participants, captureSerial)
	local baseRecord = self.MapService:GetBases()[baseId]
	local teamData = self.Config.TeamById[teamId]
	if not baseRecord or not teamData then
		return
	end

	self.VehicleService:SetBaseOwner(baseId, teamId)
	self.TeamService:RefreshAllSpawns()
	self:_announce(teamData.Name .. " 占领了 " .. baseRecord.DisplayName, 3)
	self.Remotes.AudioEvent:FireAllClients("BASE_CAPTURE", baseRecord.Position)
	self:_safeEconomy("RecordCapture", "BASE_CAPTURE", baseId, captureSerial, teamId, participants)

	local winnerId = self:_findWinner()
	if winnerId then
		self:_declareVictory(winnerId)
	end
end

function RoundService:OnObjectiveCaptured(objectiveId, teamId, participants, captureSerial)
	local objectiveRecord = self.MapService:GetObjectives()[objectiveId]
	local teamData = self.Config.TeamById[teamId]
	if not objectiveRecord or not teamData then
		return
	end
	self:_announce(teamData.Name .. " 占领了 " .. objectiveRecord.DisplayName .. "，区域补给正在稳定", 4)
	self:_safeEconomy("RecordCapture", "CENTRAL_CAPTURE", objectiveId, captureSerial, teamId, participants)
end

function RoundService:Start()
	self:_clearDebrief(self.RoundNumber)
	self.GameState:SetAttribute("RoundDebriefReady", true)
	self.GameState:SetAttribute("RoundDebriefVersion", RoundDebriefSpec.Version)
	self.GameState:SetAttribute("RoundNumber", self.RoundNumber)
	self.GameState:SetAttribute("WinnerTeamId", 0)
	self.GameState:SetAttribute("RoundPhase", "Active")
	self:_safeShop("BeginRound", self.RoundNumber)
	self:_safeEconomy("BeginRound", self.RoundNumber)
	self.CaptureService:SetCapturedCallback(function(baseId, teamId, participants, captureSerial)
		self:OnBaseCaptured(baseId, teamId, participants, captureSerial)
	end)
	self.CaptureService:SetObjectiveCapturedCallback(function(objectiveId, teamId, participants, captureSerial)
		self:OnObjectiveCaptured(objectiveId, teamId, participants, captureSerial)
	end)
	self:_armRoundLimit()
	self:_announce("占领全部三座基地即可获胜", 5)
end

return RoundService
