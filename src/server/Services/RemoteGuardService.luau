--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RemoteGuardService = {}
RemoteGuardService.__index = RemoteGuardService

local activeStudioTestInstance = nil

function RemoteGuardService.GetStudioTestInstance()
	return if RunService:IsStudio() then activeStudioTestInstance else nil
end

function RemoteGuardService.new(config, gameState)
	local self = setmetatable({}, RemoteGuardService)
	self.Spec = config.RemoteGuard
	self.GameState = gameState
	self.PlayerStates = {}
	self.RejectedTotal = 0
	self.AggregateRejectedTotal = 0
	self.UnknownPolicyCount = 0
	self.WarnedPolicies = {}
	self.Started = false
	if RunService:IsStudio() then
		activeStudioTestInstance = self
	end
	return self
end

function RemoteGuardService:_state(player)
	local state = self.PlayerStates[player.UserId]
	if not state then
		local aggregateBucket = assert(
			self.Spec.NewAggregateBucket(os.clock()),
			"RemoteGuard aggregate bucket configuration invalid"
		)
		aggregateBucket.AllowedCount = 0
		aggregateBucket.RejectedCount = 0
		state = {
			Buckets = {},
			AggregateBucket = aggregateBucket,
			RejectedCount = 0,
			AggregateRejectedCount = 0,
			LastRejectedRemote = "",
			LastRejectScope = "",
			LastRetryAfter = 0,
			Revision = 0,
			FlushScheduled = false,
		}
		self.PlayerStates[player.UserId] = state
	end
	return state
end

function RemoteGuardService:_flush(player, state)
	state.FlushScheduled = false
	if player.Parent ~= Players or self.PlayerStates[player.UserId] ~= state then
		return
	end
	player:SetAttribute("RemoteGuardRejectCount", state.RejectedCount)
	player:SetAttribute("RemoteGuardAggregateRejectCount", state.AggregateRejectedCount)
	player:SetAttribute("RemoteGuardLastRejected", state.LastRejectedRemote)
	player:SetAttribute("RemoteGuardLastRejectScope", state.LastRejectScope)
	player:SetAttribute("RemoteGuardRetryAfter", state.LastRetryAfter)
	player:SetAttribute("RemoteGuardRevision", state.Revision)
	self.GameState:SetAttribute("RemoteGuardRejectedTotal", self.RejectedTotal)
	self.GameState:SetAttribute("RemoteGuardAggregateRejectedTotal", self.AggregateRejectedTotal)
	self.GameState:SetAttribute("RemoteGuardUnknownPolicyCount", self.UnknownPolicyCount)
end

function RemoteGuardService:_scheduleFlush(player, state)
	if state.FlushScheduled then
		return
	end
	state.FlushScheduled = true
	task.delay(self.Spec.TelemetryFlushSeconds, function()
		self:_flush(player, state)
	end)
end

function RemoteGuardService:_recordRejected(player, state, policyId, retryAfter, scope)
	state.RejectedCount += 1
	if scope == "AGGREGATE" then
		state.AggregateRejectedCount += 1
		self.AggregateRejectedTotal += 1
	end
	state.LastRejectedRemote = policyId
	state.LastRejectScope = scope
	state.LastRetryAfter = retryAfter
	state.Revision += 1
	self.RejectedTotal += 1
	self:_scheduleFlush(player, state)
end

function RemoteGuardService:Allow(player, policyId)
	if not self.Started or not player or player.Parent ~= Players then
		return false, 1
	end
	local policy = self.Spec.ResolvePolicy(policyId)
	if not policy then
		self.UnknownPolicyCount += 1
		self.GameState:SetAttribute("RemoteGuardUnknownPolicyCount", self.UnknownPolicyCount)
		local policyKey = tostring(policyId)
		if not self.WarnedPolicies[policyKey] then
			self.WarnedPolicies[policyKey] = true
			warn("[TRI-FRONT][REMOTE_GUARD] unknown policy: " .. tostring(policyId))
		end
		return false, 1
	end

	local state = self:_state(player)
	local bucket = state.Buckets[policyId]
	if not bucket then
		bucket = self.Spec.NewBucket(policyId, os.clock())
		if not bucket then
			return false, 1
		end
		bucket.AllowedCount = 0
		bucket.RejectedCount = 0
		state.Buckets[policyId] = bucket
	end

	local aggregateBucket = state.AggregateBucket
	local allowed, retryAfter, scope = self.Spec.ConsumeRequest(policyId, bucket, aggregateBucket, os.clock())
	if allowed then
		bucket.AllowedCount += 1
		aggregateBucket.AllowedCount += 1
	else
		if scope == "AGGREGATE" then
			aggregateBucket.RejectedCount += 1
		else
			bucket.RejectedCount += 1
		end
		self:_recordRejected(player, state, policyId, retryAfter, scope)
	end
	return allowed, retryAfter
end

function RemoteGuardService:GetSnapshot(player)
	local state = player and self.PlayerStates[player.UserId]
	if not state then
		return nil
	end
	local buckets = {}
	for policyId, bucket in state.Buckets do
		buckets[policyId] = {
			Tokens = bucket.Tokens,
			UpdatedAt = bucket.UpdatedAt,
			AllowedCount = bucket.AllowedCount,
			RejectedCount = bucket.RejectedCount,
		}
	end
	return {
		RejectedCount = state.RejectedCount,
		AggregateRejectedCount = state.AggregateRejectedCount,
		LastRejectedRemote = state.LastRejectedRemote,
		LastRejectScope = state.LastRejectScope,
		LastRetryAfter = state.LastRetryAfter,
		Revision = state.Revision,
		Buckets = buckets,
		Aggregate = {
			Tokens = state.AggregateBucket.Tokens,
			UpdatedAt = state.AggregateBucket.UpdatedAt,
			AllowedCount = state.AggregateBucket.AllowedCount,
			RejectedCount = state.AggregateBucket.RejectedCount,
		},
	}
end

function RemoteGuardService:_setupPlayer(player)
	local state = self:_state(player)
	player:SetAttribute("RemoteGuardReady", true)
	player:SetAttribute("RemoteGuardRejectCount", state.RejectedCount)
	player:SetAttribute("RemoteGuardAggregateRejectCount", state.AggregateRejectedCount)
	player:SetAttribute("RemoteGuardLastRejected", state.LastRejectedRemote)
	player:SetAttribute("RemoteGuardLastRejectScope", state.LastRejectScope)
	player:SetAttribute("RemoteGuardRetryAfter", state.LastRetryAfter)
	player:SetAttribute("RemoteGuardRevision", state.Revision)
end

function RemoteGuardService:Start()
	if self.Started then
		return
	end
	self.Started = true
	local policyCount, ingressCount = self.Spec.CountPolicies()
	self.GameState:SetAttribute("RemoteGuardServiceReady", true)
	self.GameState:SetAttribute("RemoteGuardVersion", self.Spec.Version)
	self.GameState:SetAttribute("RemoteGuardMode", self.Spec.Mode)
	self.GameState:SetAttribute("RemoteGuardPolicyCount", policyCount)
	self.GameState:SetAttribute("RemoteGuardIngressCount", ingressCount)
	self.GameState:SetAttribute("RemoteGuardAggregateRate", self.Spec.AggregatePolicy.Rate)
	self.GameState:SetAttribute("RemoteGuardAggregateBurst", self.Spec.AggregatePolicy.Burst)
	self.GameState:SetAttribute("RemoteGuardRejectedTotal", 0)
	self.GameState:SetAttribute("RemoteGuardAggregateRejectedTotal", 0)
	self.GameState:SetAttribute("RemoteGuardUnknownPolicyCount", 0)
	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.PlayerStates[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end
end

return RemoteGuardService
