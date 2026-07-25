--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local EconomyLedger = require(ReplicatedStorage.Shared.EconomyLedger)
local PersistenceSchema = require(ReplicatedStorage.Shared.PersistenceSchema)

local EconomyService = {}
EconomyService.__index = EconomyService
local activeStudioTestInstance = nil

local function isFiniteNumber(value)
	return typeof(value) == "number" and value == value and math.abs(value) < 1e7
end

local function newOpponentContributionTelemetry(roundNumber)
	return {
		RoundNumber = roundNumber,
		VictimUserId = 0,
		EventType = "NONE",
		Code = "NONE",
		WindowStartedAt = -1,
		RewardedEliminations = 0,
		TrustedDamage = 0,
		SuppressionCount = 0,
		Revision = 0,
		LastPublishedAt = -math.huge,
	}
end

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

function EconomyService.GetStudioTestInstance()
	return if isMultiplayerSmokeTest() then activeStudioTestInstance else nil
end

function EconomyService.new(config, teamService, gameState)
	local self = setmetatable({}, EconomyService)
	self.Config = config
	self.TeamService = teamService
	self.GameState = gameState
	self.DirectiveSpec = config.FrontlineDirective
	self.ActivitySpec = config.Economy.Activity
	self.PlayerStates = {}
	self.Running = false
	self.PersistenceManaged = false
	self.EventSerial = 0
	self.KillFeedSerial = 0
	self.KillFeedRemote = nil
	self.CurrentRound = 1
	self.KilledCharacters = setmetatable({}, { __mode = "k" })
	self.CountedDeathCharacters = setmetatable({}, { __mode = "k" })
	self.DestroyedVehicleKeys = {}
	self.ReserveRoundCounts = {}
	self.OpponentContributionPairs = {}
	self.OpponentContributionTelemetry = {}
	self.OpponentContributionEvaluationTotal = 0
	self.OpponentContributionSuppressedTotal = 0
	local accelerated = isMultiplayerSmokeTest()
	self.MultiplayerSmokeTest = accelerated
	if accelerated then
		activeStudioTestInstance = self
	end
	self.Timing = {
		SampleSeconds = if accelerated then 0.1 else config.Economy.Salary.SampleSeconds,
		SalaryIntervalSeconds = if accelerated then 0.6 else config.Economy.Salary.IntervalSeconds,
		ActivityGraceSeconds = if accelerated then 0.35 else config.Economy.Salary.ActivityGraceSeconds,
		ActivityTelemetrySeconds = if accelerated then 0.1 else config.Economy.Activity.TelemetryIntervalSeconds,
		ReserveIntervalSeconds = if accelerated then 0.5 else config.Economy.ReserveStipend.IntervalSeconds,
	}
	return self
end

function EconomyService:SetKillFeedRemote(remote)
	self.KillFeedRemote = remote
	self.GameState:SetAttribute("KillFeedReady", remote ~= nil)
	self.GameState:SetAttribute("KillFeedVersion", self.Config.KillFeed.Version)
	self.GameState:SetAttribute("KillFeedSourceCount", #self.Config.KillFeed.SourceOrder)
	self.GameState:SetAttribute("KillFeedLastSerial", self.KillFeedSerial)
end

function EconomyService:SetPersistenceManaged(managed)
	self.PersistenceManaged = managed == true
end

function EconomyService:ApplyPersistedCredits(player, credits, mergeCurrent)
	if not player
		or player.Parent ~= Players
		or not isFiniteNumber(credits)
		or credits < 0
		or credits ~= math.floor(credits)
	then
		return false
	end
	local state = self:EnsurePlayer(player)
	local current = state.Ledger:Snapshot().Credits
	local sessionDelta = if mergeCurrent
		then math.max(0, current - self.Config.Economy.StartingCredits)
		else 0
	local target = math.clamp(credits + sessionDelta, 0, PersistenceSchema.MaxCredits)
	if not state.Ledger:SetCredits(target) then
		return false
	end
	self:_syncPlayer(player, state)
	return true
end

function EconomyService:ReleasePlayer(player)
	self.PlayerStates[player.UserId] = nil
end

function EconomyService:_isRoundActive()
	return self.GameState:GetAttribute("RoundPhase") == "Active"
end

function EconomyService:_salaryPausedForStudioTest()
	if not self.MultiplayerSmokeTest then
		return false
	end
	local testFolder = ReplicatedStorage:FindFirstChild("MultiplayerTest")
	return testFolder ~= nil
		and testFolder:GetAttribute("Protocol") == "TriFrontMultiplayerSmoke"
		and testFolder:GetAttribute("PauseSalary") == true
end

function EconomyService:_reserveStipendPausedForStudioTest()
	if not self.MultiplayerSmokeTest then
		return false
	end
	local testFolder = ReplicatedStorage:FindFirstChild("MultiplayerTest")
	return testFolder ~= nil
		and testFolder:GetAttribute("Protocol") == "TriFrontMultiplayerSmoke"
		and testFolder:GetAttribute("PauseReserveStipend") == true
end

function EconomyService:_nextEventKey(prefix)
	self.EventSerial += 1
	return string.format("%s:%d", prefix, self.EventSerial)
end

function EconomyService:_ensureLeaderstats(player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats and not leaderstats:IsA("Folder") then
		leaderstats:Destroy()
		leaderstats = nil
	end
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	local scoreValue = leaderstats:FindFirstChild("Score")
	if scoreValue and not scoreValue:IsA("IntValue") then
		scoreValue:Destroy()
		scoreValue = nil
	end
	if not scoreValue then
		scoreValue = Instance.new("IntValue")
		scoreValue.Name = "Score"
		scoreValue.Parent = leaderstats
	end
	return scoreValue
end

function EconomyService:_syncPlayer(player, state)
	local snapshot = state.Ledger:Snapshot()
	player:SetAttribute("RoundScore", snapshot.RoundScore)
	player:SetAttribute("SessionScore", snapshot.SessionScore)
	player:SetAttribute("Credits", snapshot.Credits)
	player:SetAttribute("Kills", snapshot.Kills)
	player:SetAttribute("Deaths", snapshot.Deaths)
	for _, eventId in self.Config.Economy.EventOrder do
		local reward = self.Config.Economy.Events[eventId]
		player:SetAttribute(reward.CounterAttribute, snapshot.Counters[reward.CounterAttribute] or 0)
	end
	if not state.LeaderScore or not state.LeaderScore.Parent then
		state.LeaderScore = self:_ensureLeaderstats(player)
	end
	state.LeaderScore.Value = snapshot.SessionScore
	player:SetAttribute("EconomyReady", true)
end

function EconomyService:_syncSalary(player, state, status)
	local remaining = math.max(0, math.ceil(self.Timing.SalaryIntervalSeconds - state.SalaryProgress))
	local activityAge = os.clock() - state.LastMeaningfulAt
	local graceRemaining = if self.Config.Economy.IsTrustedActivitySource(state.LastActivitySource)
		and isFiniteNumber(activityAge)
		then math.max(0, math.ceil(self.Timing.ActivityGraceSeconds - activityAge))
		else 0
	player:SetAttribute("SalaryStatus", status)
	player:SetAttribute("SalaryRemaining", remaining)
	player:SetAttribute("SalaryRequired", math.ceil(self.Timing.SalaryIntervalSeconds))
	player:SetAttribute("SalaryActivitySource", state.LastActivitySource)
	player:SetAttribute("SalaryActivitySerial", state.ActivitySerial)
	player:SetAttribute("SalaryGraceRemaining", graceRemaining)
	player:SetAttribute("SalaryTrustedRequired", true)
	player:SetAttribute("RoundContributionEligible", state.RoundContributed)
end

function EconomyService:_syncReserveStipend(player, state, status)
	local capped = not self.Config.Economy.CanGrantReserveStipend(state.ReserveRoundCount)
	local remaining = if capped
		then 0
		else math.max(0, math.ceil(self.Timing.ReserveIntervalSeconds - state.ReserveProgress))
	player:SetAttribute("ReserveStipendStatus", if capped then "CAPPED" else status)
	player:SetAttribute("ReserveStipendRemaining", remaining)
	player:SetAttribute("ReserveStipendRequired", math.ceil(self.Timing.ReserveIntervalSeconds))
	player:SetAttribute("ReserveStipendRoundCount", state.ReserveRoundCount)
	player:SetAttribute("ReserveStipendRoundCap", self.Config.Economy.ReserveStipend.MaxPerRound)
	player:SetAttribute("ReserveStipendCredits", self.Config.Economy.Events.RESERVE_STIPEND.Credits)
end

function EconomyService:_syncFieldSupplyReward(player, deploymentSerial, deploymentCount)
	player:SetAttribute("FieldSupplyRewardDeploymentSerial", deploymentSerial)
	player:SetAttribute("FieldSupplyRewardCount", deploymentCount)
	player:SetAttribute("FieldSupplyRewardCap", self.Config.Economy.FieldSupplyRewardCapPerDeployment)
end

function EconomyService:_syncOpponentContribution(player, state)
	local telemetry = state.OpponentContribution
	local remaining = if telemetry.WindowStartedAt >= 0
		then math.max(
			0,
			math.ceil(
				telemetry.WindowStartedAt
					+ self.Config.Economy.OpponentContribution.WindowSeconds
					- os.clock()
			)
		)
		else 0
	player:SetAttribute("OpponentContributionRound", telemetry.RoundNumber)
	player:SetAttribute("OpponentContributionVictimUserId", telemetry.VictimUserId)
	player:SetAttribute("OpponentContributionEventType", telemetry.EventType)
	player:SetAttribute("OpponentContributionCode", telemetry.Code)
	player:SetAttribute("OpponentContributionWindowRemaining", remaining)
	player:SetAttribute("OpponentContributionRewardedEliminations", telemetry.RewardedEliminations)
	player:SetAttribute("OpponentContributionTrustedDamage", telemetry.TrustedDamage)
	player:SetAttribute("OpponentContributionSuppressionCount", telemetry.SuppressionCount)
	player:SetAttribute("OpponentContributionRevision", telemetry.Revision)
	player:SetAttribute("OpponentContributionRewardsAdjusted", true)
end

function EconomyService:_syncDirective(player, state)
	local directiveState = state.Directive
	local definition = directiveState and self.DirectiveSpec.Resolve(directiveState.DirectiveId) or nil
	if not directiveState or not definition then
		player:SetAttribute("DirectiveReady", false)
		player:SetAttribute("DirectiveRound", 0)
		player:SetAttribute("DirectiveId", "")
		player:SetAttribute("DirectiveDisplayName", "")
		player:SetAttribute("DirectiveDescription", "")
		player:SetAttribute("DirectiveProgress", 0)
		player:SetAttribute("DirectiveTarget", 0)
		player:SetAttribute("DirectiveComplete", false)
		player:SetAttribute("DirectiveRewardScore", self.DirectiveSpec.Reward.Score)
		player:SetAttribute("DirectiveRewardCredits", self.DirectiveSpec.Reward.Credits)
		player:SetAttribute("DirectiveRewardSerial", state.DirectiveRewardSerial)
		player:SetAttribute("DirectivesCompleted", state.Ledger:GetCounter(self.DirectiveSpec.Reward.CounterAttribute))
		player:SetAttribute("DirectiveRevision", state.DirectiveRevision)
		return
	end

	player:SetAttribute("DirectiveReady", true)
	player:SetAttribute("DirectiveRound", directiveState.RoundNumber)
	player:SetAttribute("DirectiveId", directiveState.DirectiveId)
	player:SetAttribute("DirectiveDisplayName", definition.DisplayName)
	player:SetAttribute("DirectiveDescription", definition.Description)
	player:SetAttribute("DirectiveProgress", directiveState.Progress)
	player:SetAttribute("DirectiveTarget", definition.Target)
	player:SetAttribute("DirectiveComplete", directiveState.Complete)
	player:SetAttribute("DirectiveRewardScore", self.DirectiveSpec.Reward.Score)
	player:SetAttribute("DirectiveRewardCredits", self.DirectiveSpec.Reward.Credits)
	player:SetAttribute("DirectiveRewardSerial", state.DirectiveRewardSerial)
	player:SetAttribute("DirectivesCompleted", state.Ledger:GetCounter(self.DirectiveSpec.Reward.CounterAttribute))
	player:SetAttribute("DirectiveRevision", state.DirectiveRevision)
end

function EconomyService:_assignDirective(player, state, roundNumber, overrideDirectiveId)
	local directiveState = self.DirectiveSpec.NewState(player.UserId, roundNumber, overrideDirectiveId)
	if not directiveState then
		return false
	end
	state.Directive = directiveState
	state.DirectiveRevision += 1
	self:_syncDirective(player, state)
	return true
end

function EconomyService:_advanceDirective(player, state, eventId, eventKey)
	local changed, completedNow = self.DirectiveSpec.Advance(state.Directive, eventId, eventKey)
	if not changed then
		return false
	end
	if completedNow then
		local directiveState = state.Directive
		local rewardKey = string.format(
			"directive:%d:%d:%s",
			directiveState.RoundNumber,
			player.UserId,
			directiveState.DirectiveId
		)
		if state.Ledger:Grant(rewardKey, self.DirectiveSpec.Reward) then
			state.DirectiveRewardSerial += 1
		end
	end
	state.DirectiveRevision += 1
	return true
end

function EconomyService:EnsurePlayer(player)
	local state = self.PlayerStates[player.UserId]
	if state then
		return state
	end
	local opponentContribution = self.OpponentContributionTelemetry[player.UserId]
	if not opponentContribution or opponentContribution.RoundNumber ~= self.CurrentRound then
		opponentContribution = newOpponentContributionTelemetry(self.CurrentRound)
		self.OpponentContributionTelemetry[player.UserId] = opponentContribution
	end
	state = {
		Ledger = EconomyLedger.new(self.Config.Economy.StartingCredits),
		LeaderScore = self:_ensureLeaderstats(player),
		LastMeaningfulAt = -math.huge,
		LastActivitySource = "NONE",
		LastActivityTelemetryAt = -math.huge,
		ActivitySerial = 0,
		SalaryProgress = 0,
		SalarySerial = 0,
		ReserveProgress = 0,
		ReserveSerial = 0,
		ReserveRoundCount = self.ReserveRoundCounts[player.UserId] or 0,
		RoundContributed = false,
		Directive = nil,
		DirectiveRevision = 0,
		DirectiveRewardSerial = 0,
		FieldSupplyRewardCounts = {},
		OpponentContribution = opponentContribution,
		AppliedDeveloperProductReceipts = {},
	}
	self.PlayerStates[player.UserId] = state
	player:SetAttribute("RewardSerial", 0)
	player:SetAttribute("LastRewardId", "")
	player:SetAttribute("LastRewardScore", 0)
	player:SetAttribute("LastRewardCredits", 0)
	player:SetAttribute("DeveloperProductGrantSerial", 0)
	player:SetAttribute("LastDeveloperProductKey", "")
	player:SetAttribute("LastDeveloperProductCredits", 0)
	self:_syncPlayer(player, state)
	self:_syncSalary(player, state, "AFK")
	self:_syncReserveStipend(player, state, "ROUND_PAUSED")
	self:_syncFieldSupplyReward(player, 0, 0)
	self:_syncOpponentContribution(player, state)
	self:_assignDirective(player, state, self.CurrentRound, nil)
	return state
end

function EconomyService:_opponentContributionKey(attackerUserId, victimUserId)
	return string.format("%d:%d:%d", self.CurrentRound, attackerUserId, victimUserId)
end

function EconomyService:_evaluateOpponentContribution(attacker, victimPlayer, eventType, amount)
	if not attacker
		or attacker.Parent ~= Players
		or not victimPlayer
		or victimPlayer.Parent ~= Players
		or attacker == victimPlayer
	then
		return nil
	end
	local attackerTeamId = self.TeamService:GetTeamId(attacker)
	local victimTeamId = self.TeamService:GetTeamId(victimPlayer)
	if not attackerTeamId or not victimTeamId or attackerTeamId == victimTeamId then
		return nil
	end

	local state = self:EnsurePlayer(attacker)
	local pairKey = self:_opponentContributionKey(attacker.UserId, victimPlayer.UserId)
	local previous = self.OpponentContributionPairs[pairKey]
	local now = os.clock()
	local result = self.Config.Economy.ResolveOpponentContribution(
		if previous then previous.WindowStartedAt else -1,
		if previous then previous.RewardedEliminations else 0,
		if previous then previous.TrustedDamage else 0,
		now,
		eventType,
		amount
	)
	if result.Code == "INVALID" then
		return result
	end
	self.OpponentContributionPairs[pairKey] = {
		WindowStartedAt = result.WindowStartedAt,
		RewardedEliminations = result.RewardedEliminations,
		TrustedDamage = result.TrustedDamage,
	}
	self.OpponentContributionEvaluationTotal += 1

	local telemetry = state.OpponentContribution
	telemetry.RoundNumber = self.CurrentRound
	telemetry.VictimUserId = victimPlayer.UserId
	telemetry.EventType = eventType
	telemetry.Code = result.Code
	telemetry.WindowStartedAt = result.WindowStartedAt
	telemetry.RewardedEliminations = result.RewardedEliminations
	telemetry.TrustedDamage = result.TrustedDamage
	if not result.Accepted then
		telemetry.SuppressionCount += 1
		self.OpponentContributionSuppressedTotal += 1
	end
	local shouldPublish = eventType == "ELIMINATION"
		or not result.Accepted
		or now - telemetry.LastPublishedAt
			>= self.Config.Economy.OpponentContribution.TelemetryIntervalSeconds
	if shouldPublish then
		telemetry.Revision += 1
		telemetry.LastPublishedAt = now
		self:_syncOpponentContribution(attacker, state)
		self.GameState:SetAttribute(
			"OpponentContributionEvaluationTotal",
			self.OpponentContributionEvaluationTotal
		)
		self.GameState:SetAttribute(
			"OpponentContributionSuppressedTotal",
			self.OpponentContributionSuppressedTotal
		)
	end
	return result
end

function EconomyService:GetOpponentContributionSnapshot(attacker, victimPlayer)
	if not attacker or not victimPlayer then
		return nil
	end
	local pair = self.OpponentContributionPairs[
		self:_opponentContributionKey(attacker.UserId, victimPlayer.UserId)
	]
	local telemetry = self.OpponentContributionTelemetry[attacker.UserId]
	return {
		WindowStartedAt = if pair then pair.WindowStartedAt else -1,
		RewardedEliminations = if pair then pair.RewardedEliminations else 0,
		TrustedDamage = if pair then pair.TrustedDamage else 0,
		SuppressionCount = if telemetry then telemetry.SuppressionCount else 0,
		Revision = if telemetry then telemetry.Revision else 0,
	}
end

function EconomyService:MarkTrustedActivity(player, source)
	if not self.Config.Economy.IsTrustedActivitySource(source)
		or not player
		or player.Parent ~= Players
		or not self:_isRoundActive()
	then
		return false
	end
	local state = self:EnsurePlayer(player)
	local now = os.clock()
	state.LastMeaningfulAt = now
	state.RoundContributed = true
	if state.LastActivitySource ~= source
		or now - state.LastActivityTelemetryAt >= self.Timing.ActivityTelemetrySeconds
	then
		state.LastActivitySource = source
		state.LastActivityTelemetryAt = now
		state.ActivitySerial += 1
		self:_syncSalary(player, state, if self:_salaryPausedForStudioTest() then "ROUND_PAUSED" else "EARNING")
	end
	return true
end

function EconomyService:RecordDamageActivity(player, damage, targetPlayer)
	if not isFiniteNumber(damage) or damage <= 0 then
		return false
	end
	if targetPlayer ~= nil then
		if typeof(targetPlayer) ~= "Instance"
			or not targetPlayer:IsA("Player")
			or targetPlayer.Parent ~= Players
		then
			return false
		end
		local contribution = self:_evaluateOpponentContribution(player, targetPlayer, "DAMAGE", damage)
		if not contribution or not contribution.Accepted then
			return false
		end
	end
	return self:MarkTrustedActivity(player, "DAMAGE")
end

function EconomyService:RecordFieldSupply(provider, deploymentSerial, targetPlayer, healthRestored, ammoRestored)
	if not self:_isRoundActive()
		or not provider
		or provider.Parent ~= Players
		or not targetPlayer
		or targetPlayer.Parent ~= Players
		or provider == targetPlayer
		or not isFiniteNumber(deploymentSerial)
		or deploymentSerial <= 0
		or deploymentSerial ~= math.floor(deploymentSerial)
		or (not isFiniteNumber(healthRestored) or healthRestored < 0)
		or (not isFiniteNumber(ammoRestored) or ammoRestored < 0)
		or healthRestored + ammoRestored <= 0
	then
		return false
	end
	local providerTeamId = self.TeamService:GetTeamId(provider)
	local targetTeamId = self.TeamService:GetTeamId(targetPlayer)
	if not providerTeamId or providerTeamId ~= targetTeamId then
		return false
	end
	self:MarkTrustedActivity(provider, "FIELD_SUPPLY")
	local state = self:EnsurePlayer(provider)
	local deploymentCount = state.FieldSupplyRewardCounts[deploymentSerial] or 0
	if not self.Config.Economy.CanGrantFieldSupplyReward(deploymentCount) then
		return false
	end
	local key = string.format(
		"field-supply:%d:%d:%d",
		self.CurrentRound,
		deploymentSerial,
		targetPlayer.UserId
	)
	if not self:_grant(provider, "FIELD_SUPPLY", key) then
		return false
	end
	deploymentCount += 1
	state.FieldSupplyRewardCounts[deploymentSerial] = deploymentCount
	self:_syncFieldSupplyReward(provider, deploymentSerial, deploymentCount)
	return true
end

function EconomyService:RecordSpotAssist(spotter, spotSerial, targetKey, killer)
	if not self:_isRoundActive()
		or not spotter
		or spotter.Parent ~= Players
		or not killer
		or killer.Parent ~= Players
		or spotter == killer
		or not isFiniteNumber(spotSerial)
		or spotSerial <= 0
		or spotSerial ~= math.floor(spotSerial)
		or typeof(targetKey) ~= "string"
		or targetKey == ""
		or #targetKey > 80
	then
		return false
	end
	local spotterTeamId = self.TeamService:GetTeamId(spotter)
	local killerTeamId = self.TeamService:GetTeamId(killer)
	if not spotterTeamId or spotterTeamId ~= killerTeamId then
		return false
	end
	local key = string.format("spot-assist:%d:%d:%s", self.CurrentRound, spotSerial, targetKey)
	local granted = self:_grant(spotter, "SPOT_ASSIST", key)
	if granted then
		self:MarkTrustedActivity(spotter, "SPOT_ASSIST")
	end
	return granted
end

function EconomyService:_grant(player, eventId, eventKey)
	if not player or player.Parent ~= Players or typeof(eventKey) ~= "string" or eventKey == "" then
		return false
	end
	local reward = self.Config.Economy.Events[eventId]
	if not reward then
		return false
	end
	local state = self:EnsurePlayer(player)
	if not state.Ledger:Grant(eventKey, reward) then
		return false
	end
	local directiveChanged = self:_advanceDirective(player, state, eventId, eventKey)
	player:SetAttribute("LastRewardId", eventId)
	player:SetAttribute("LastRewardScore", reward.Score)
	player:SetAttribute("LastRewardCredits", reward.Credits)
	player:SetAttribute("RewardSerial", (player:GetAttribute("RewardSerial") or 0) + 1)
	self:_syncPlayer(player, state)
	if directiveChanged then
		self:_syncDirective(player, state)
	end
	return true
end

function EconomyService:RecordElimination(attacker, victimPlayer, victimCharacter, sourceId)
	if not self:_isRoundActive()
		or not attacker
		or attacker.Parent ~= Players
		or not victimPlayer
		or victimPlayer.Parent ~= Players
		or attacker == victimPlayer
		or not victimCharacter
		or self.KilledCharacters[victimCharacter]
	then
		return false
	end
	local attackerTeamId = self.TeamService:GetTeamId(attacker)
	local victimTeamId = self.TeamService:GetTeamId(victimPlayer)
	if not attackerTeamId or not victimTeamId or attackerTeamId == victimTeamId then
		return false
	end
	self.KilledCharacters[victimCharacter] = true
	local state = self:EnsurePlayer(attacker)
	state.Ledger:AddKill()
	local contribution = self:_evaluateOpponentContribution(attacker, victimPlayer, "ELIMINATION", 0)
	local granted = false
	if contribution and contribution.Accepted then
		granted = self:_grant(attacker, "ELIMINATION", self:_nextEventKey("elimination"))
		if granted then
			self:MarkTrustedActivity(attacker, "ELIMINATION")
		end
	end
	self:_syncPlayer(attacker, state)
	if self.KillFeedRemote then
		self.KillFeedSerial += 1
		local event = self.Config.KillFeed.BuildEvent(
			self.KillFeedSerial,
			attacker.UserId,
			attacker.DisplayName,
			attackerTeamId,
			victimPlayer.UserId,
			victimPlayer.DisplayName,
			victimTeamId,
			sourceId,
			workspace:GetServerTimeNow()
		)
		if event then
			self.GameState:SetAttribute("KillFeedLastSerial", event.Serial)
			self.KillFeedRemote:FireAllClients(event)
		end
	end
	return granted, granted
end

function EconomyService:RecordRevive(reviver, targetPlayer, targetCharacter, reviveSerial)
	if not self:_isRoundActive()
		or not reviver
		or reviver.Parent ~= Players
		or not targetPlayer
		or targetPlayer.Parent ~= Players
		or reviver == targetPlayer
		or not targetCharacter
		or typeof(reviveSerial) ~= "number"
		or reviveSerial <= 0
	then
		return false
	end
	local reviverTeamId = self.TeamService:GetTeamId(reviver)
	local targetTeamId = self.TeamService:GetTeamId(targetPlayer)
	if not reviverTeamId or reviverTeamId ~= targetTeamId then
		return false
	end
	local granted = self:_grant(reviver, "REVIVE", string.format("revive:%d:%d", self.CurrentRound, reviveSerial))
	if granted then
		self:MarkTrustedActivity(reviver, "REVIVE")
	end
	return granted
end

function EconomyService:RecordDeath(player, character)
	if not self:_isRoundActive()
		or not player
		or player.Parent ~= Players
		or not character
		or self.CountedDeathCharacters[character]
	then
		return false
	end
	self.CountedDeathCharacters[character] = true
	local state = self:EnsurePlayer(player)
	state.Ledger:AddDeath()
	self:_syncPlayer(player, state)
	return true
end

function EconomyService:RecordVehicleDestroyed(attacker, vehicleId, vehicleType)
	if not self:_isRoundActive()
		or not attacker
		or attacker.Parent ~= Players
		or typeof(vehicleId) ~= "string"
		or vehicleId == ""
		or self.DestroyedVehicleKeys[vehicleId]
	then
		return false
	end
	local eventId = self.Config.Economy.VehicleDestroyEventByType[vehicleType]
	if not eventId then
		return false
	end
	self.DestroyedVehicleKeys[vehicleId] = true
	self:MarkTrustedActivity(attacker, "VEHICLE_DESTROY")
	return self:_grant(attacker, eventId, "vehicle:" .. vehicleId)
end

function EconomyService:RecordCaptureActivity(teamId, participants)
	local seen = {}
	for _, player in participants do
		if player
			and player.Parent == Players
			and not seen[player.UserId]
			and self.TeamService:GetTeamId(player) == teamId
		then
			seen[player.UserId] = true
			self:MarkTrustedActivity(player, "CAPTURE_PROGRESS")
		end
	end
end

function EconomyService:RecordCapture(eventId, objectiveId, captureSerial, teamId, participants)
	if not self:_isRoundActive()
		or (eventId ~= "BASE_CAPTURE" and eventId ~= "CENTRAL_CAPTURE")
		or typeof(objectiveId) ~= "string"
		or not isFiniteNumber(captureSerial)
	then
		return 0
	end
	local awarded = 0
	local seen = {}
	for _, player in participants do
		if player
			and player.Parent == Players
			and not seen[player.UserId]
			and self.TeamService:GetTeamId(player) == teamId
		then
			seen[player.UserId] = true
			local key = string.format("capture:%s:%d:%d", objectiveId, captureSerial, player.UserId)
			if self:_grant(player, eventId, key) then
				self:MarkTrustedActivity(player, "CAPTURE_COMPLETE")
				awarded += 1
			end
		end
	end
	return awarded
end

function EconomyService:RecordVictory(teamId, roundNumber)
	local awarded = 0
	for _, player in Players:GetPlayers() do
		local state = self.PlayerStates[player.UserId]
		if state and state.RoundContributed and self.TeamService:GetTeamId(player) == teamId then
			local key = string.format("victory:%d:%d:%d", roundNumber, teamId, player.UserId)
			if self:_grant(player, "ROUND_WIN", key) then
				awarded += 1
			end
		end
	end
	return awarded
end

function EconomyService:BeginRound(roundNumber)
	self.CurrentRound = roundNumber
	table.clear(self.ReserveRoundCounts)
	table.clear(self.OpponentContributionPairs)
	table.clear(self.OpponentContributionTelemetry)
	self.OpponentContributionEvaluationTotal = 0
	self.OpponentContributionSuppressedTotal = 0
	self.GameState:SetAttribute("OpponentContributionRound", roundNumber)
	self.GameState:SetAttribute("OpponentContributionEvaluationTotal", 0)
	self.GameState:SetAttribute("OpponentContributionSuppressedTotal", 0)
	for _, player in Players:GetPlayers() do
		local state = self:EnsurePlayer(player)
		local opponentContribution = newOpponentContributionTelemetry(roundNumber)
		self.OpponentContributionTelemetry[player.UserId] = opponentContribution
		state.OpponentContribution = opponentContribution
		state.Ledger:ResetRound()
		state.RoundContributed = false
		state.LastMeaningfulAt = -math.huge
		state.LastActivitySource = "NONE"
		state.LastActivityTelemetryAt = -math.huge
		state.ReserveProgress = 0
		state.ReserveRoundCount = 0
		table.clear(state.FieldSupplyRewardCounts)
		self:_syncPlayer(player, state)
		self:_syncSalary(player, state, "AFK")
		self:_syncReserveStipend(player, state, "ROUND_PAUSED")
		self:_syncFieldSupplyReward(player, 0, 0)
		self:_syncOpponentContribution(player, state)
		self:_assignDirective(player, state, roundNumber, nil)
	end
end

function EconomyService:TrySpendCredits(player, cost, purchaseKey)
	if not player
		or player.Parent ~= Players
		or not isFiniteNumber(cost)
		or cost <= 0
		or cost ~= math.floor(cost)
		or typeof(purchaseKey) ~= "string"
		or purchaseKey == ""
	then
		return false
	end
	local state = self:EnsurePlayer(player)
	if not state.Ledger:Spend(purchaseKey, cost) then
		return false
	end
	self:_syncPlayer(player, state)
	return true
end

function EconomyService:ApplyPurchasedCredits(
	player,
	purchaseId,
	productKey,
	creditAmount,
	baseCredits,
	persistedCredits
)
	if not player
		or player.Parent ~= Players
		or typeof(purchaseId) ~= "string"
		or purchaseId == ""
		or typeof(productKey) ~= "string"
		or productKey == ""
		or not isFiniteNumber(creditAmount)
		or creditAmount <= 0
		or creditAmount ~= math.floor(creditAmount)
		or not isFiniteNumber(baseCredits)
		or baseCredits < 0
		or baseCredits ~= math.floor(baseCredits)
		or not isFiniteNumber(persistedCredits)
		or persistedCredits < 0
		or persistedCredits ~= math.floor(persistedCredits)
		or persistedCredits ~= baseCredits + creditAmount
	then
		return false
	end
	local state = self:EnsurePlayer(player)
	if state.AppliedDeveloperProductReceipts[purchaseId] then
		return false
	end
	local current = state.Ledger:Snapshot().Credits
	local target = PersistenceSchema.ResolveReceiptBalance(
		baseCredits,
		persistedCredits,
		current,
		creditAmount
	)
	if not target then
		return false
	end
	if not state.Ledger:SetCredits(target) then
		return false
	end
	state.AppliedDeveloperProductReceipts[purchaseId] = true
	player:SetAttribute("DeveloperProductGrantSerial", (player:GetAttribute("DeveloperProductGrantSerial") or 0) + 1)
	player:SetAttribute("LastDeveloperProductKey", productKey)
	player:SetAttribute("LastDeveloperProductCredits", creditAmount)
	self:_syncPlayer(player, state)
	return true
end

function EconomyService:GetSnapshot(player)
	local state = self.PlayerStates[player.UserId]
	return state and state.Ledger:Snapshot() or nil
end

function EconomyService:GetDirectiveSnapshot(player)
	local state = self.PlayerStates[player.UserId]
	local snapshot = state and self.DirectiveSpec.Snapshot(state.Directive) or nil
	if not state or not snapshot then
		return nil
	end
	snapshot.Revision = state.DirectiveRevision
	snapshot.RewardSerial = state.DirectiveRewardSerial
	snapshot.DirectivesCompleted = state.Ledger:GetCounter(self.DirectiveSpec.Reward.CounterAttribute)
	return snapshot
end

function EconomyService:SetStudioDirective(player, directiveId)
	if not self.MultiplayerSmokeTest
		or not player
		or player.Parent ~= Players
		or not self.DirectiveSpec.Resolve(directiveId)
	then
		return false
	end
	local state = self:EnsurePlayer(player)
	return self:_assignDirective(player, state, self.CurrentRound, directiveId)
end

function EconomyService:SetStudioFieldSupplyRewardCount(player, deploymentSerial, count)
	if not self.MultiplayerSmokeTest
		or not player
		or player.Parent ~= Players
		or not isFiniteNumber(deploymentSerial)
		or deploymentSerial <= 0
		or deploymentSerial ~= math.floor(deploymentSerial)
		or not isFiniteNumber(count)
		or count < 0
		or count > self.Config.Economy.FieldSupplyRewardCapPerDeployment
		or count ~= math.floor(count)
	then
		return false
	end
	local state = self:EnsurePlayer(player)
	state.FieldSupplyRewardCounts[deploymentSerial] = count
	self:_syncFieldSupplyReward(player, deploymentSerial, count)
	return true
end

function EconomyService:ResetStudioOpponentContributionPair(attacker, victimPlayer)
	if not self.MultiplayerSmokeTest
		or not attacker
		or attacker.Parent ~= Players
		or not victimPlayer
		or victimPlayer.Parent ~= Players
		or attacker == victimPlayer
	then
		return false
	end
	local attackerTeamId = self.TeamService:GetTeamId(attacker)
	local victimTeamId = self.TeamService:GetTeamId(victimPlayer)
	if not attackerTeamId or not victimTeamId or attackerTeamId == victimTeamId then
		return false
	end

	self.OpponentContributionPairs[
		self:_opponentContributionKey(attacker.UserId, victimPlayer.UserId)
	] = nil
	local telemetry = newOpponentContributionTelemetry(self.CurrentRound)
	self.OpponentContributionTelemetry[attacker.UserId] = telemetry
	local state = self:EnsurePlayer(attacker)
	state.OpponentContribution = telemetry
	self:_syncOpponentContribution(attacker, state)
	return true
end

function EconomyService:SetStudioSalaryTestState(player, progress)
	if not self.MultiplayerSmokeTest
		or not player
		or player.Parent ~= Players
		or not isFiniteNumber(progress)
		or progress < 0
		or progress >= self.Timing.SalaryIntervalSeconds
	then
		return false
	end
	local state = self:EnsurePlayer(player)
	state.SalaryProgress = progress
	state.LastMeaningfulAt = -math.huge
	state.LastActivitySource = "NONE"
	state.LastActivityTelemetryAt = -math.huge
	state.RoundContributed = false
	self:_syncSalary(player, state, if self:_salaryPausedForStudioTest() then "ROUND_PAUSED" else "AFK")
	return true
end

function EconomyService:_samplePlayer(player, state, now)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local alive = humanoid ~= nil and humanoid.Health > 0 and root ~= nil and root:IsA("BasePart")

	local salaryPaused = self:_salaryPausedForStudioTest()
	local reservePaused = self:_reserveStipendPausedForStudioTest()
	local roundActive = self:_isRoundActive()
	local status = self.Config.Economy.ResolveSalaryStatus(
		roundActive,
		salaryPaused,
		alive,
		state.LastActivitySource,
		now - state.LastMeaningfulAt,
		self.Timing.ActivityGraceSeconds
	)
	if status == "EARNING" then
		state.SalaryProgress += self.Timing.SampleSeconds
		while state.SalaryProgress >= self.Timing.SalaryIntervalSeconds do
			state.SalarySerial += 1
			local key = string.format("salary:%d:%d", player.UserId, state.SalarySerial)
			if not self:_grant(player, "ACTIVE_STIPEND", key) then
				break
			end
			state.SalaryProgress -= self.Timing.SalaryIntervalSeconds
		end
	end
	self:_syncSalary(player, state, status)

	local reserveStatus = "RESPAWNING"
	if not roundActive or reservePaused then
		reserveStatus = "ROUND_PAUSED"
	elseif alive then
		reserveStatus = "EARNING"
		state.ReserveProgress += self.Timing.SampleSeconds
		while state.ReserveProgress >= self.Timing.ReserveIntervalSeconds
			and self.Config.Economy.CanGrantReserveStipend(state.ReserveRoundCount)
		do
			state.ReserveSerial += 1
			local key = string.format("reserve:%d:%d:%d", player.UserId, self.CurrentRound, state.ReserveSerial)
			if not self:_grant(player, "RESERVE_STIPEND", key) then
				break
			end
			state.ReserveRoundCount += 1
			self.ReserveRoundCounts[player.UserId] = state.ReserveRoundCount
			state.ReserveProgress -= self.Timing.ReserveIntervalSeconds
		end
		if not self.Config.Economy.CanGrantReserveStipend(state.ReserveRoundCount) then
			reserveStatus = "CAPPED"
			state.ReserveProgress = 0
		end
	end
	self:_syncReserveStipend(player, state, reserveStatus)
end

function EconomyService:Start()
	if self.Running then
		return
	end
	self.Running = true
	self.GameState:SetAttribute("FrontlineDirectiveVersion", self.DirectiveSpec.Version)
	self.GameState:SetAttribute("FrontlineDirectiveCount", #self.DirectiveSpec.Order)
	self.GameState:SetAttribute("FrontlineDirectiveReady", true)
	self.GameState:SetAttribute("SalaryActivityVersion", self.ActivitySpec.Version)
	self.GameState:SetAttribute("SalaryMovementEligible", self.ActivitySpec.MovementEligible)
	self.GameState:SetAttribute("SalaryTrustedSourceCount", #self.ActivitySpec.TrustedSourceOrder)
	self.GameState:SetAttribute("SalaryTrustedRequired", true)
	self.GameState:SetAttribute("RoundRewardTrustedRequired", self.ActivitySpec.RoundRewardRequiresTrustedActivity)
	self.GameState:SetAttribute("ReserveStipendReady", true)
	self.GameState:SetAttribute("ReserveStipendIntervalSeconds", self.Config.Economy.ReserveStipend.IntervalSeconds)
	self.GameState:SetAttribute("ReserveStipendRoundCap", self.Config.Economy.ReserveStipend.MaxPerRound)
	self.GameState:SetAttribute("FieldSupplyRewardCapPerDeployment", self.Config.Economy.FieldSupplyRewardCapPerDeployment)
	self.GameState:SetAttribute("OpponentContributionReady", true)
	self.GameState:SetAttribute(
		"OpponentContributionVersion",
		self.Config.Economy.OpponentContribution.Version
	)
	self.GameState:SetAttribute(
		"OpponentContributionWindowSeconds",
		self.Config.Economy.OpponentContribution.WindowSeconds
	)
	self.GameState:SetAttribute(
		"OpponentContributionMaxRewardedEliminations",
		self.Config.Economy.OpponentContribution.MaxRewardedEliminations
	)
	self.GameState:SetAttribute(
		"OpponentContributionMaxTrustedDamage",
		self.Config.Economy.OpponentContribution.MaxTrustedDamage
	)
	self.GameState:SetAttribute("OpponentContributionRewardsAdjusted", true)
	self.GameState:SetAttribute("OpponentContributionRound", self.CurrentRound)
	self.GameState:SetAttribute("OpponentContributionEvaluationTotal", 0)
	self.GameState:SetAttribute("OpponentContributionSuppressedTotal", 0)
	Players.PlayerAdded:Connect(function(player)
		self:EnsurePlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		if not self.PersistenceManaged then
			self:ReleasePlayer(player)
		end
	end)
	for _, player in Players:GetPlayers() do
		self:EnsurePlayer(player)
	end

	task.spawn(function()
		while self.Running do
			task.wait(self.Timing.SampleSeconds)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local state = self:EnsurePlayer(player)
				self:_samplePlayer(player, state, now)
			end
		end
	end)
end

return EconomyService
