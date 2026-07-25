--!strict

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local PersistenceSchema = require(ReplicatedStorage.Shared.PersistenceSchema)
local PersistenceHealthSpec = require(ReplicatedStorage.Shared.PersistenceHealthSpec)
local SessionLease = require(ReplicatedStorage.Shared.SessionLease)

local PersistenceService = {}
PersistenceService.__index = PersistenceService
local activeStudioTestInstance = nil

local function resolveUpdate(current, valueOrTransform)
	if typeof(valueOrTransform) == "function" then
		return valueOrTransform(current)
	end
	return valueOrTransform
end

local function isMultiplayerSmokeTest()
	if not RunService:IsStudio() then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok and typeof(args) == "table" and args.Protocol == "TriFrontMultiplayerSmoke"
end

local function newMemoryAdapter()
	local values = {}
	return {
		Values = values,
		Get = function(_self, key)
			return values[key]
		end,
		Update = function(_self, key, valueOrTransform)
			local nextValue = resolveUpdate(values[key], valueOrTransform)
			if nextValue ~= nil then
				values[key] = nextValue
			end
			return values[key]
		end,
	}
end

local function newDataStoreAdapter(dataStoreName)
	local store = DataStoreService:GetDataStore(dataStoreName)
	return {
		Get = function(_self, key)
			return store:GetAsync(key)
		end,
		Update = function(_self, key, valueOrTransform)
			return store:UpdateAsync(key, function(current)
				return resolveUpdate(current, valueOrTransform)
			end)
		end,
	}
end

local function newMemoryLockAdapter()
	local values = {}
	return {
		Values = values,
		Update = function(_self, key, transformFunction, _expiration)
			local nextValue = transformFunction(values[key])
			if nextValue ~= nil then
				values[key] = nextValue
			end
			return values[key]
		end,
	}
end

local function newMemoryStoreLockAdapter(mapName)
	local hashMap = MemoryStoreService:GetHashMap(mapName)
	return {
		Update = function(_self, key, transformFunction, expiration)
			return hashMap:UpdateAsync(key, transformFunction, expiration)
		end,
	}
end

function PersistenceService.GetStudioTestInstance()
	return if isMultiplayerSmokeTest() then activeStudioTestInstance else nil
end

function PersistenceService.new(config, gameState, economyService, shopService)
	local self = setmetatable({}, PersistenceService)
	self.Config = config
	self.GameState = gameState
	self.EconomyService = economyService
	self.ShopService = shopService
	self.PlayerStates = {}
	self.Running = false
	self.HealthSpec = config.PersistenceHealth or PersistenceHealthSpec
	self.CloudLockVerified = false
	self.CloudReadVerified = false
	self.CloudWriteVerified = false
	self.ProductionCloudReady = false
	self.CloudHealthCode = "PERSISTENCE_CLOUD_SERVICE_STOPPED"
	self.CloudHealthRevision = 0
	self.CloudLockSuccessCount = 0
	self.CloudReadSuccessCount = 0
	self.CloudWriteSuccessCount = 0
	self.CloudOperationFailureCount = 0
	self.CloudLastFailureOperation = "NONE"
	self.CloudLastFailureCode = "NONE"
	self.CloudProbeAttempted = false
	self.CloudProbeInProgress = false
	self.CloudProbeRunCount = 0
	self.CloudProbeRequestCount = 0
	self.CloudProbeLastCode = "NOT_RUN"
	self.HealthChangedCallback = nil
	self.MultiplayerSmokeTest = isMultiplayerSmokeTest()
	local environmentConfig = config.ProductionEnvironment
	self.Environment = if environmentConfig and typeof(environmentConfig.Resolve) == "function"
		then environmentConfig.Resolve(
			game.GameId,
			game.PlaceId,
			environmentConfig.ExpectedUniverseId,
			environmentConfig.AllowedPlaceIds
		)
		else {
			Code = "CONFIG_INVALID",
			Ready = false,
			UniverseId = game.GameId,
			PlaceId = game.PlaceId,
		}
	self.EnvironmentReady = self.Environment.Ready == true
	local liveAuthorized = not RunService:IsStudio() and self.EnvironmentReady
	self.Mode = if RunService:IsStudio() then "Memory" else if liveAuthorized then "DataStore" else "SessionOnly"
	self.LockMode = if RunService:IsStudio() then "Memory" else if liveAuthorized then "MemoryStore" else "Memory"
	self.SessionId = if game.JobId ~= ""
		then game.JobId
		else "studio:" .. HttpService:GenerateGUID(false)
	self.Adapter = if self.Mode ~= "DataStore"
		then newMemoryAdapter()
		else newDataStoreAdapter(config.Persistence.DataStoreName)
	self.LockAdapter = if self.LockMode == "Memory"
		then newMemoryLockAdapter()
		else newMemoryStoreLockAdapter(config.Persistence.SessionLockMapName)
	local initialHealth = self.HealthSpec.Resolve(
		RunService:IsStudio(),
		self.EnvironmentReady,
		self.Running,
		self.Mode,
		self.LockMode,
		self.CloudLockVerified,
		self.CloudReadVerified,
		self.CloudWriteVerified
	)
	self.ProductionCloudReady = initialHealth.Ready
	self.CloudHealthCode = initialHealth.Code
	economyService:SetPersistenceManaged(true)
	shopService:SetPersistenceManaged(true)
	if self.MultiplayerSmokeTest then
		activeStudioTestInstance = self
	end
	return self
end

function PersistenceService:_key(player)
	return self.Config.Persistence.KeyPrefix .. tostring(player.UserId)
end

function PersistenceService:_lockKey(player)
	return "session:" .. tostring(player.UserId)
end

function PersistenceService:SetHealthChangedCallback(callback)
	self.HealthChangedCallback = if typeof(callback) == "function" then callback else nil
	if self.HealthChangedCallback then
		local ok, callbackError = pcall(
			self.HealthChangedCallback,
			self.ProductionCloudReady,
			self.CloudHealthCode
		)
		if not ok then
			warn("[TRI-FRONT][PERSISTENCE] health callback failed: " .. tostring(callbackError))
		end
	end
end

function PersistenceService:_mirrorPlayerCloudHealth(player)
	local state = self.PlayerStates[player.UserId]
	local verified = self.ProductionCloudReady
		and self.Mode == "DataStore"
		and state ~= nil
		and state.Loaded == true
		and state.CanSave == true
		and state.LockHeld == true
		and state.Releasing ~= true
		and player:GetAttribute("PersistenceReady") == true
		and player:GetAttribute("PersistenceStatus") == "READY"
		and player:GetAttribute("PersistenceMode") == "DataStore"
	player:SetAttribute("PersistenceCloudVerified", verified)
	player:SetAttribute(
		"PersistenceCloudHealthCode",
		if verified
			then "PERSISTENCE_CLOUD_READY"
			else if not self.ProductionCloudReady then self.CloudHealthCode else "PERSISTENCE_PLAYER_NOT_DURABLE"
	)
end

function PersistenceService:_publishCloudHealth()
	local previousReady = self.ProductionCloudReady
	local previousCode = self.CloudHealthCode
	local resolution = self.HealthSpec.Resolve(
		RunService:IsStudio(),
		self.EnvironmentReady,
		self.Running,
		self.Mode,
		self.LockMode,
		self.CloudLockVerified,
		self.CloudReadVerified,
		self.CloudWriteVerified
	)
	self.ProductionCloudReady = resolution.Ready
	self.CloudHealthCode = resolution.Code
	self.CloudHealthRevision += 1
	self.GameState:SetAttribute("PersistenceCloudHealthVersion", self.HealthSpec.Version)
	self.GameState:SetAttribute("PersistenceCloudHealthPolicyVersion", self.HealthSpec.PolicyVersion)
	self.GameState:SetAttribute("PersistenceCloudHealthReady", self.ProductionCloudReady)
	self.GameState:SetAttribute("PersistenceCloudHealthCode", self.CloudHealthCode)
	self.GameState:SetAttribute("PersistenceCloudHealthRevision", self.CloudHealthRevision)
	self.GameState:SetAttribute("PersistenceCloudLockVerified", self.CloudLockVerified)
	self.GameState:SetAttribute("PersistenceCloudReadVerified", self.CloudReadVerified)
	self.GameState:SetAttribute("PersistenceCloudWriteVerified", self.CloudWriteVerified)
	self.GameState:SetAttribute("PersistenceCloudLockSuccessCount", self.CloudLockSuccessCount)
	self.GameState:SetAttribute("PersistenceCloudReadSuccessCount", self.CloudReadSuccessCount)
	self.GameState:SetAttribute("PersistenceCloudWriteSuccessCount", self.CloudWriteSuccessCount)
	self.GameState:SetAttribute("PersistenceCloudOperationFailureCount", self.CloudOperationFailureCount)
	self.GameState:SetAttribute("PersistenceCloudLastFailureOperation", self.CloudLastFailureOperation)
	self.GameState:SetAttribute("PersistenceCloudLastFailureCode", self.CloudLastFailureCode)
	self.GameState:SetAttribute("PersistenceCloudProbeAttempted", self.CloudProbeAttempted)
	self.GameState:SetAttribute("PersistenceCloudProbeInProgress", self.CloudProbeInProgress)
	self.GameState:SetAttribute("PersistenceCloudProbeRunCount", self.CloudProbeRunCount)
	self.GameState:SetAttribute("PersistenceCloudProbeRequestCount", self.CloudProbeRequestCount)
	self.GameState:SetAttribute("PersistenceCloudProbeLastCode", self.CloudProbeLastCode)
	for _, player in Players:GetPlayers() do
		self:_mirrorPlayerCloudHealth(player)
	end
	if self.HealthChangedCallback
		and (previousReady ~= self.ProductionCloudReady or previousCode ~= self.CloudHealthCode)
	then
		local ok, callbackError = pcall(
			self.HealthChangedCallback,
			self.ProductionCloudReady,
			self.CloudHealthCode
		)
		if not ok then
			warn("[TRI-FRONT][PERSISTENCE] health callback failed: " .. tostring(callbackError))
		end
	end
end

function PersistenceService:_recordCloudOperation(operation, success, code)
	local expectedMode = if operation == "LOCK" then self.LockMode == "MemoryStore" else self.Mode == "DataStore"
	if not expectedMode then
		return
	end
	if success == true then
		if operation == "LOCK" then
			self.CloudLockVerified = true
			self.CloudLockSuccessCount += 1
		elseif operation == "READ" then
			self.CloudReadVerified = true
			self.CloudReadSuccessCount += 1
		elseif operation == "WRITE" then
			self.CloudWriteVerified = true
			self.CloudWriteSuccessCount += 1
		else
			return
		end
	else
		if operation == "LOCK" then
			self.CloudLockVerified = false
		elseif operation == "READ" then
			self.CloudReadVerified = false
		elseif operation == "WRITE" then
			self.CloudWriteVerified = false
		else
			return
		end
		self.CloudOperationFailureCount += 1
		self.CloudLastFailureOperation = operation
		self.CloudLastFailureCode = tostring(code)
	end
	self:_publishCloudHealth()
end

function PersistenceService:_runCloudWriteProbe()
	if self.Mode ~= "DataStore" or self.CloudWriteVerified then
		return self.CloudWriteVerified, if self.CloudWriteVerified then "PROBE_NOT_REQUIRED" else "PROBE_MODE_BLOCKED"
	end
	if self.CloudProbeAttempted or self.CloudProbeInProgress then
		return false, "PROBE_ALREADY_ATTEMPTED"
	end
	self.CloudProbeAttempted = true
	self.CloudProbeInProgress = true
	self.CloudProbeRunCount += 1
	self.CloudProbeLastCode = "PROBE_RUNNING"
	self:_publishCloudHealth()
	local key, keyCode = self.HealthSpec.BuildProbeKey(
		self.Config.Persistence.CloudHealthKeyPrefix,
		self.Environment.UniverseId,
		self.Environment.PlaceId
	)
	if not key then
		self.CloudProbeInProgress = false
		self.CloudProbeLastCode = keyCode
		self:_recordCloudOperation("WRITE", false, keyCode)
		return false, keyCode
	end
	local token = HttpService:GenerateGUID(false)
	local updatedAt = os.time()
	local ok, result = self:_retry("cloud health probe", function()
		self.CloudProbeRequestCount += 1
		return self.Adapter:Update(key, function(current)
			local revision = if typeof(current) == "table"
					and typeof(current.Revision) == "number"
					and current.Revision >= 0
					and current.Revision == math.floor(current.Revision)
				then current.Revision + 1
				else 1
			return {
				Version = self.HealthSpec.Version,
				UniverseId = self.Environment.UniverseId,
				PlaceId = self.Environment.PlaceId,
				UpdatedAt = updatedAt,
				Revision = revision,
				Token = token,
			}
		end)
	end)
	local verified = ok
		and typeof(result) == "table"
		and result.Version == self.HealthSpec.Version
		and result.UniverseId == self.Environment.UniverseId
		and result.PlaceId == self.Environment.PlaceId
		and result.Token == token
	self.CloudProbeInProgress = false
	self.CloudProbeLastCode = if verified
		then "PROBE_WRITE_VERIFIED"
		else if ok then "PROBE_RESULT_INVALID" else "PROBE_UPDATE_FAILED"
	self:_recordCloudOperation("WRITE", verified, self.CloudProbeLastCode)
	return verified, self.CloudProbeLastCode
end

function PersistenceService:_lockRetry(label, callback)
	local lastError = ""
	for attempt = 1, self.Config.Persistence.LockMaxAttempts do
		local ok, result = pcall(callback)
		if ok then
			return true, result, ""
		end
		lastError = tostring(result)
		if attempt < self.Config.Persistence.LockMaxAttempts then
			task.wait(self.Config.Persistence.LockRetryBaseSeconds * (2 ^ (attempt - 1)))
		end
	end
	warn(string.format("[TRI-FRONT][PERSISTENCE] %s failed: %s", label, lastError))
	return false, nil, lastError
end

function PersistenceService:_claimLockKey(key, ownerId)
	local now = os.time()
	local decision = "CONFLICT"
	local ok, result = self:_lockRetry("claim lock " .. key, function()
		return self.LockAdapter:Update(key, function(current)
			local lease, claimed, code = SessionLease.Claim(
				current,
				ownerId,
				now,
				self.Config.Persistence.SessionLeaseSeconds
			)
			decision = code
			return if claimed then lease else nil
		end, self.Config.Persistence.SessionLeaseSeconds)
	end)
	if not ok then
		self:_recordCloudOperation("LOCK", false, "LOCK_UPDATE_FAILED")
		return false, "LOCK_UNAVAILABLE", nil
	end
	if SessionLease.IsOwned(result, ownerId, now) then
		self:_recordCloudOperation("LOCK", true, "LOCK_OWNED")
		return true, decision, result
	end
	return false, if decision == "INVALID" then "LOCK_UNAVAILABLE" else "SESSION_CONFLICT", result
end

function PersistenceService:_releaseLockKey(key, ownerId)
	local now = os.time()
	local released = false
	local ok = self:_lockRetry("release lock " .. key, function()
		return self.LockAdapter:Update(key, function(current)
			local tombstone, didRelease = SessionLease.Release(current, ownerId, now)
			released = didRelease
			return if didRelease then tombstone else nil
		end, 1)
	end)
	if not ok then
		self:_recordCloudOperation("LOCK", false, "LOCK_RELEASE_FAILED")
	end
	return ok == true and released
end

function PersistenceService:_acquireLockMutex(state)
	local deadline = os.clock() + 5
	while state.LockBusy and os.clock() < deadline do
		task.wait(0.05)
	end
	if state.LockBusy then
		return false
	end
	state.LockBusy = true
	return true
end

function PersistenceService:_setLockStatus(player, status)
	player:SetAttribute("PersistenceLockStatus", status)
	player:SetAttribute("PersistenceLockMode", self.LockMode)
	player:SetAttribute("PersistenceLockRevision", (player:GetAttribute("PersistenceLockRevision") or 0) + 1)
	self:_mirrorPlayerCloudHealth(player)
end

function PersistenceService:_acquireSessionLock(player, state)
	if state.Releasing then
		return false, "RELEASING"
	end
	if not self:_acquireLockMutex(state) then
		return false, "LOCK_BUSY"
	end
	local ok, code, lease = self:_claimLockKey(self:_lockKey(player), self.SessionId)
	if state.Releasing or player.Parent ~= Players then
		if ok then
			self:_releaseLockKey(self:_lockKey(player), self.SessionId)
		end
		state.LockHeld = false
		state.LockExpiresAt = 0
		state.LockBusy = false
		return false, "RELEASING"
	end
	state.LockBusy = false
	state.LockHeld = ok
	state.LockExpiresAt = if ok and lease then lease.ExpiresAt else 0
	self:_setLockStatus(player, if ok then "HELD" else if code == "SESSION_CONFLICT" then "CONFLICT" else "UNAVAILABLE")
	return ok, code
end

function PersistenceService:_refreshSessionLock(player, state)
	if state.Releasing or not state.LockHeld or not self:_acquireLockMutex(state) then
		return false, "NOT_REFRESHABLE"
	end
	local ok, code, lease = self:_claimLockKey(self:_lockKey(player), self.SessionId)
	state.LockBusy = false
	if not ok then
		state.LockHeld = false
		state.LockExpiresAt = 0
		state.CanSave = false
		self:_setLockStatus(player, "LOST")
		self:_setStatus(player, "LOCK_LOST", true, "SessionOnly", code)
		return false, code
	end
	state.LockExpiresAt = lease and lease.ExpiresAt or 0
	player:SetAttribute(
		"PersistenceLockRefreshSerial",
		(player:GetAttribute("PersistenceLockRefreshSerial") or 0) + 1
	)
	return true, code
end

function PersistenceService:_releaseSessionLock(player, state)
	state.Releasing = true
	local saveDeadline = os.clock() + 5
	while state.Saving and os.clock() < saveDeadline do
		task.wait(0.05)
	end
	if state.Saving then
		return false
	end
	if not self:_acquireLockMutex(state) then
		return false
	end
	local released = true
	if state.LockHeld then
		released = self:_releaseLockKey(self:_lockKey(player), self.SessionId)
	end
	state.LockHeld = false
	state.LockExpiresAt = 0
	state.LockBusy = false
	return released
end

function PersistenceService:_retry(label, callback)
	local lastError = ""
	for attempt = 1, self.Config.Persistence.MaxAttempts do
		local ok, result = pcall(callback)
		if ok then
			return true, result, ""
		end
		lastError = tostring(result)
		if attempt < self.Config.Persistence.MaxAttempts then
			task.wait(self.Config.Persistence.RetryBaseSeconds * (2 ^ (attempt - 1)))
		end
	end
	warn(string.format("[TRI-FRONT][PERSISTENCE] %s failed: %s", label, lastError))
	return false, nil, lastError
end

function PersistenceService:_read(player)
	local ok, result, readError = self:_retry("load " .. tostring(player.UserId), function()
		return self.Adapter:Get(self:_key(player))
	end)
	self:_recordCloudOperation("READ", ok, if ok then "READ_VERIFIED" else "READ_FAILED")
	return ok, result, readError
end

function PersistenceService:_write(player, profile)
	local ok, result, writeError = self:_retry("save " .. tostring(player.UserId), function()
		return self.Adapter:Update(self:_key(player), profile)
	end)
	self:_recordCloudOperation("WRITE", ok, if ok then "WRITE_VERIFIED" else "WRITE_FAILED")
	return ok, result, writeError
end

function PersistenceService:_update(player, label, transform)
	local ok, result, writeError = self:_retry(label .. " " .. tostring(player.UserId), function()
		return self.Adapter:Update(self:_key(player), transform)
	end)
	self:_recordCloudOperation("WRITE", ok, if ok then "WRITE_VERIFIED" else "WRITE_FAILED")
	return ok, result, writeError
end

function PersistenceService:_setStatus(player, status, ready, mode, errorCode)
	player:SetAttribute("PersistenceReady", ready == true)
	player:SetAttribute("PersistenceStatus", status)
	player:SetAttribute("PersistenceMode", mode or self.Mode)
	player:SetAttribute("PersistenceSchemaVersion", PersistenceSchema.Version)
	player:SetAttribute("LastPersistenceError", errorCode or "")
	self:_mirrorPlayerCloudHealth(player)
end

function PersistenceService:_markDirty(player)
	local state = self.PlayerStates[player.UserId]
	if state and state.Loaded then
		state.Dirty = true
		state.ChangeSerial += 1
	end
end

function PersistenceService:_connectDirtySignals(player, state)
	table.insert(state.Connections, player:GetAttributeChangedSignal("Credits"):Connect(function()
		self:_markDirty(player)
	end))
	table.insert(state.Connections, player:GetAttributeChangedSignal("ShopRevision"):Connect(function()
		self:_markDirty(player)
	end))
end

function PersistenceService:_refreshCharacterIfNeeded(player, profile)
	task.defer(function()
		local deadline = os.clock() + 5
		while player.Parent == Players and player.Character and os.clock() < deadline do
			local activeArmor = player:GetAttribute("ActiveArmorId")
			local activeTactical = player:GetAttribute("ActiveTacticalId")
			if typeof(activeArmor) == "string" and typeof(activeTactical) == "string" then
				local desiredArmor = profile.Equipped.Armor or ""
				local desiredTactical = profile.Equipped.Tactical or ""
				if activeArmor ~= desiredArmor or activeTactical ~= desiredTactical then
					pcall(function()
						player:LoadCharacterAsync()
					end)
				end
				return
			end
			task.wait(0.1)
		end
	end)
end

function PersistenceService:_applyProfile(player, state, profile, mergeCurrent, refreshCharacter)
	if not self.EconomyService:ApplyPersistedCredits(player, profile.Credits, mergeCurrent) then
		return false
	end
	if not self.ShopService:ApplyPersistedState(player, profile) then
		return false
	end
	state.Loaded = true
	state.ProfileVersion = profile.Version
	state.ProcessedReceiptIds = table.clone(profile.ProcessedReceiptIds)
	player:SetAttribute("ProcessedReceiptCount", #state.ProcessedReceiptIds)
	player:SetAttribute("ReceiptLedgerCapacity", PersistenceSchema.MaxProcessedReceiptIds)
	player:SetAttribute("PersistenceLoadSerial", (player:GetAttribute("PersistenceLoadSerial") or 0) + 1)
	if refreshCharacter then
		self:_refreshCharacterIfNeeded(player, profile)
	end
	return true
end

function PersistenceService:_beginLoad(player)
	if self.PlayerStates[player.UserId] then
		return
	end
	local state = {
		Loaded = false,
		CanSave = false,
		Dirty = false,
		Saving = false,
		ChangeSerial = 0,
		SaveSerial = 0,
		ProfileVersion = PersistenceSchema.Version,
		ProcessedReceiptIds = {},
		Connections = {},
		LockHeld = false,
		LockBusy = false,
		LockExpiresAt = 0,
		Releasing = false,
	}
	self.PlayerStates[player.UserId] = state
	self:_setStatus(player, "LOADING", false, self.Mode, "")
	player:SetAttribute("PersistenceLoadSerial", 0)
	player:SetAttribute("PersistenceSaveSerial", 0)
	player:SetAttribute("PersistenceLockStatus", "PENDING")
	player:SetAttribute("PersistenceLockMode", self.LockMode)
	player:SetAttribute("PersistenceLockRevision", 0)
	player:SetAttribute("PersistenceLockRefreshSerial", 0)
	player:SetAttribute("PersistenceCloudVerified", false)
	player:SetAttribute("PersistenceCloudHealthCode", self.CloudHealthCode)
	player:SetAttribute("ProcessedReceiptCount", 0)
	player:SetAttribute("ReceiptLedgerCapacity", PersistenceSchema.MaxProcessedReceiptIds)
	player:SetAttribute("ReceiptRevision", 0)
	player:SetAttribute("LastReceiptCode", "NONE")
	self:_connectDirtySignals(player, state)
	if not RunService:IsStudio() and not self.EnvironmentReady then
		local fallbackProfile = PersistenceSchema.Normalize(nil, self.Config.Shop)
		state.CanSave = false
		if self:_applyProfile(player, state, fallbackProfile, true, true) then
			state.Dirty = false
			state.ChangeSerial = 0
			self:_setStatus(player, "SESSION_ONLY", true, "SessionOnly", "ENVIRONMENT_" .. self.Environment.Code)
		else
			self:_setStatus(player, "SESSION_ONLY", false, "SessionOnly", "ENVIRONMENT_APPLY_FAILED")
		end
		return
	end
	task.spawn(function()
		local lockOk, lockCode = self:_acquireSessionLock(player, state)
		if player.Parent ~= Players or self.PlayerStates[player.UserId] ~= state then
			self:_releaseSessionLock(player, state)
			return
		end
		if not lockOk then
			if lockCode == "RELEASING" then
				return
			end
			if lockCode == "SESSION_CONFLICT" then
				self:_setStatus(player, "SESSION_CONFLICT", false, "SessionOnly", "SESSION_CONFLICT")
				task.defer(function()
					if player.Parent == Players then
						player:Kick("你的档案已在另一台服务器中使用，请稍后重新加入。")
					end
				end)
				return
			end
			local fallbackProfile = PersistenceSchema.Normalize(nil, self.Config.Shop)
			state.CanSave = false
			if not self:_applyProfile(player, state, fallbackProfile, true, true) then
				self:_setStatus(player, "SESSION_ONLY", true, "SessionOnly", "APPLY_FAILED")
				return
			end
			state.Dirty = false
			state.ChangeSerial = 0
			self:_setStatus(player, "SESSION_ONLY", true, "SessionOnly", "LOCK_UNAVAILABLE")
			return
		end
		local readOk, raw, readError = self:_read(player)
		if player.Parent ~= Players or self.PlayerStates[player.UserId] ~= state then
			self:_releaseSessionLock(player, state)
			return
		end
		local profile, info = PersistenceSchema.Normalize(if readOk then raw else nil, self.Config.Shop)
		state.CanSave = readOk and info.Valid and state.LockHeld
		local status = "READY"
		local mode = self.Mode
		local errorCode = ""
		if not state.LockHeld then
			status = "LOCK_LOST"
			mode = "SessionOnly"
			errorCode = player:GetAttribute("LastPersistenceError") or "LOCK_LOST_DURING_LOAD"
		elseif not readOk then
			status = "SESSION_ONLY"
			mode = "SessionOnly"
			errorCode = "LOAD_FAILED"
		elseif not info.Valid then
			status = "INCOMPATIBLE"
			mode = "SessionOnly"
			errorCode = "SCHEMA_UNSUPPORTED"
			state.CanSave = false
		elseif info.Migrated then
			status = "MIGRATED"
		end
		if not self:_applyProfile(player, state, profile, true, true) then
			state.CanSave = false
			status = "SESSION_ONLY"
			mode = "SessionOnly"
			errorCode = "APPLY_FAILED"
		end
		state.Dirty = info.Migrated and state.CanSave
		state.ChangeSerial = if state.Dirty then 1 else 0
		self:_setStatus(player, status, true, mode, errorCode)
		if readError ~= "" then
			warn("[TRI-FRONT][PERSISTENCE] player fallback enabled: " .. tostring(player.UserId))
		end
		if state.Dirty then
			task.defer(function()
				self:SavePlayer(player, false)
			end)
		end
		if state.CanSave and self.Mode == "DataStore" and not self.CloudWriteVerified then
			task.defer(function()
				self:_runCloudWriteProbe()
			end)
		end
	end)
end

function PersistenceService:SavePlayer(player, force)
	local state = self.PlayerStates[player.UserId]
	if not state or not state.Loaded or not state.CanSave or not state.LockHeld then
		return false, "NOT_SAVEABLE"
	end
	if state.Releasing and not force then
		return false, "RELEASING"
	end
	if os.time() >= state.LockExpiresAt then
		state.LockHeld = false
		state.CanSave = false
		self:_setLockStatus(player, "LOST")
		self:_setStatus(player, "LOCK_LOST", true, "SessionOnly", "LOCK_EXPIRED")
		return false, "LOCK_EXPIRED"
	end
	local waitDeadline = os.clock() + 5
	while state.Saving and os.clock() < waitDeadline do
		task.wait(0.05)
	end
	if state.Saving then
		return false, "SAVE_BUSY"
	end
	if not force and not state.Dirty then
		return true, "CLEAN"
	end
	local economy = self.EconomyService:GetSnapshot(player)
	local shop = self.ShopService:GetPersistenceSnapshot(player)
	if not economy or not shop then
		return false, "STATE_MISSING"
	end
	local profile = PersistenceSchema.Serialize(economy, shop, self.Config.Shop, state.ProcessedReceiptIds)
	local changeSerial = state.ChangeSerial
	state.Saving = true
	local writeOk = self:_write(player, profile)
	state.Saving = false
	if not writeOk then
		state.Dirty = true
		self:_setStatus(player, "SAVE_RETRY", true, self.Mode, "SAVE_FAILED")
		return false, "SAVE_FAILED"
	end
	state.SaveSerial += 1
	if state.ChangeSerial == changeSerial then
		state.Dirty = false
	end
	player:SetAttribute("PersistenceSaveSerial", state.SaveSerial)
	self:_setStatus(player, "READY", true, self.Mode, "")
	return true, "SAVED"
end

function PersistenceService:ProcessDeveloperProductReceipt(player, purchaseId, productKey, creditAmount)
	if not player
		or player.Parent ~= Players
		or typeof(purchaseId) ~= "string"
		or purchaseId == ""
		or #purchaseId > PersistenceSchema.MaxReceiptIdLength
		or typeof(productKey) ~= "string"
		or productKey == ""
		or typeof(creditAmount) ~= "number"
		or creditAmount ~= math.floor(creditAmount)
		or creditAmount <= 0
		or creditAmount > PersistenceSchema.MaxReceiptCreditGrant
	then
		return false, "RECEIPT_INVALID"
	end
	local state = self.PlayerStates[player.UserId]
	if not state or not state.Loaded or not state.CanSave or not state.LockHeld or state.Releasing then
		return false, "PROFILE_NOT_SAVEABLE"
	end
	if os.time() >= state.LockExpiresAt then
		state.LockHeld = false
		state.CanSave = false
		self:_setLockStatus(player, "LOST")
		self:_setStatus(player, "LOCK_LOST", true, "SessionOnly", "LOCK_EXPIRED")
		return false, "LOCK_EXPIRED"
	end

	local waitDeadline = os.clock() + 5
	while state.Saving and os.clock() < waitDeadline do
		task.wait(0.05)
	end
	if state.Saving then
		return false, "SAVE_BUSY"
	end
	local economy = self.EconomyService:GetSnapshot(player)
	local shop = self.ShopService:GetPersistenceSnapshot(player)
	if not economy or not shop then
		return false, "STATE_MISSING"
	end
	local sessionProfile = PersistenceSchema.Serialize(
		economy,
		shop,
		self.Config.Shop,
		state.ProcessedReceiptIds
	)
	local baseCredits = sessionProfile.Credits
	local resultCode = "UPDATE_FAILED"
	local newlyGranted = false
	state.Saving = true
	local updateOk, updatedProfile = self:_update(player, "receipt", function(raw)
		local storedProfile, info = PersistenceSchema.Normalize(raw, self.Config.Shop)
		if not info.Valid then
			error("RECEIPT_PROFILE_INVALID")
		end
		if PersistenceSchema.ContainsReceipt(storedProfile.ProcessedReceiptIds, purchaseId) then
			resultCode = "ALREADY_PROCESSED"
			newlyGranted = false
			return storedProfile
		end

		local receiptIds = {}
		local seenReceiptIds = {}
		for _, receiptId in storedProfile.ProcessedReceiptIds do
			if not seenReceiptIds[receiptId] then
				seenReceiptIds[receiptId] = true
				table.insert(receiptIds, receiptId)
			end
		end
		for _, receiptId in sessionProfile.ProcessedReceiptIds do
			if not seenReceiptIds[receiptId] then
				seenReceiptIds[receiptId] = true
				table.insert(receiptIds, receiptId)
			end
		end
		sessionProfile.ProcessedReceiptIds = receiptIds
		local nextProfile, didGrant, code = PersistenceSchema.ApplyCreditReceipt(
			sessionProfile,
			purchaseId,
			creditAmount
		)
		if not nextProfile then
			error(code)
		end
		resultCode = code
		newlyGranted = didGrant
		return nextProfile
	end)
	state.Saving = false
	if not updateOk or typeof(updatedProfile) ~= "table" then
		player:SetAttribute("LastReceiptCode", "UPDATE_FAILED")
		return false, "UPDATE_FAILED"
	end
	if not PersistenceSchema.ContainsReceipt(updatedProfile.ProcessedReceiptIds, purchaseId) then
		player:SetAttribute("LastReceiptCode", "RECEIPT_NOT_PERSISTED")
		return false, "RECEIPT_NOT_PERSISTED"
	end

	state.ProcessedReceiptIds = table.clone(updatedProfile.ProcessedReceiptIds)
	player:SetAttribute("ProcessedReceiptCount", #state.ProcessedReceiptIds)
	player:SetAttribute("ReceiptRevision", (player:GetAttribute("ReceiptRevision") or 0) + 1)
	player:SetAttribute("LastReceiptCode", resultCode)
	if newlyGranted then
		local applied = self.EconomyService:ApplyPurchasedCredits(
			player,
			purchaseId,
			productKey,
			creditAmount,
			baseCredits,
			updatedProfile.Credits
		)
		if not applied then
			state.CanSave = false
			state.Dirty = false
			self:_setStatus(player, "SESSION_ONLY", true, "SessionOnly", "RECEIPT_LOCAL_APPLY_FAILED")
			return true, "GRANTED_RECONNECT_REQUIRED"
		end
		state.Dirty = true
	end
	state.SaveSerial += 1
	player:SetAttribute("PersistenceSaveSerial", state.SaveSerial)
	self:_setStatus(player, "READY", true, self.Mode, "")
	return true, if newlyGranted then "GRANTED" else "ALREADY_PROCESSED"
end

function PersistenceService:_releasePlayer(player)
	local state = self.PlayerStates[player.UserId]
	if state then
		for _, connection in state.Connections do
			connection:Disconnect()
		end
	end
	self.PlayerStates[player.UserId] = nil
	self.EconomyService:ReleasePlayer(player)
	self.ShopService:ReleasePlayer(player)
end

function PersistenceService:ApplyStudioProfile(player, raw)
	if not self.MultiplayerSmokeTest or player.Parent ~= Players then
		return nil, nil
	end
	local state = self.PlayerStates[player.UserId]
	if not state then
		return nil, nil
	end
	local profile, info = PersistenceSchema.Normalize(raw, self.Config.Shop)
	state.CanSave = info.Valid and state.LockHeld
	if not info.Valid or not self:_applyProfile(player, state, profile, false, false) then
		return nil, info
	end
	state.Dirty = true
	state.ChangeSerial += 1
	self:_setStatus(player, "STUDIO_APPLIED", true, "Memory", "")
	return profile, info
end

function PersistenceService:TryStudioCompetingLock(player, ownerId)
	if not self.MultiplayerSmokeTest
		or player.Parent ~= Players
		or typeof(ownerId) ~= "string"
		or ownerId == ""
		or ownerId == self.SessionId
	then
		return false, "INVALID_TEST"
	end
	local state = self.PlayerStates[player.UserId]
	if not state or not state.LockHeld then
		return false, "LOCK_NOT_HELD"
	end
	local ok, code = self:_claimLockKey(self:_lockKey(player), ownerId)
	return ok, code
end

function PersistenceService:RefreshStudioPlayerLock(player)
	if not self.MultiplayerSmokeTest or player.Parent ~= Players then
		return false, "INVALID_TEST"
	end
	local state = self.PlayerStates[player.UserId]
	if not state then
		return false, "STATE_MISSING"
	end
	return self:_refreshSessionLock(player, state)
end

function PersistenceService:SaveStudioPlayer(player)
	if not self.MultiplayerSmokeTest then
		return false, nil
	end
	local ok = self:SavePlayer(player, true)
	local raw = self.Adapter.Values and self.Adapter.Values[self:_key(player)] or nil
	local profile = if raw then PersistenceSchema.Normalize(raw, self.Config.Shop) else nil
	return ok == true, profile
end

function PersistenceService:Start()
	if self.Running then
		return
	end
	self.Running = true
	self.GameState:SetAttribute("PersistenceServiceReady", true)
	self.GameState:SetAttribute("PersistenceEnvironmentReady", self.EnvironmentReady)
	self.GameState:SetAttribute("PersistenceEnvironmentCode", self.Environment.Code)
	self.GameState:SetAttribute("PersistenceEnvironmentUniverseId", self.Environment.UniverseId)
	self.GameState:SetAttribute("PersistenceEnvironmentPlaceId", self.Environment.PlaceId)
	self.GameState:SetAttribute("PersistenceSchemaVersion", PersistenceSchema.Version)
	self.GameState:SetAttribute("PersistenceMode", self.Mode)
	self.GameState:SetAttribute("PersistenceLockMode", self.LockMode)
	self.GameState:SetAttribute("PersistenceSessionLeaseSeconds", self.Config.Persistence.SessionLeaseSeconds)
	self.GameState:SetAttribute("PersistenceSessionRefreshSeconds", self.Config.Persistence.SessionRefreshSeconds)
	self:_publishCloudHealth()
	Players.PlayerAdded:Connect(function(player)
		self:_beginLoad(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local state = self.PlayerStates[player.UserId]
		if state then
			state.Releasing = true
		end
		self:SavePlayer(player, true)
		if state then
			self:_releaseSessionLock(player, state)
		end
		self:_releasePlayer(player)
	end)
	for _, player in Players:GetPlayers() do
		self:_beginLoad(player)
	end

	task.spawn(function()
		while self.Running do
			task.wait(self.Config.Persistence.AutosaveSeconds)
			for _, player in Players:GetPlayers() do
				self:SavePlayer(player, false)
			end
		end
	end)

	task.spawn(function()
		while self.Running do
			task.wait(self.Config.Persistence.SessionRefreshSeconds)
			for _, player in Players:GetPlayers() do
				local state = self.PlayerStates[player.UserId]
				if state and state.LockHeld and not state.Releasing then
					self:_refreshSessionLock(player, state)
				end
			end
		end
	end)

	game:BindToClose(function()
		self.Running = false
		self:_publishCloudHealth()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				local state = self.PlayerStates[player.UserId]
				if state then
					state.Releasing = true
				end
				self:SavePlayer(player, true)
				if state then
					self:_releaseSessionLock(player, state)
				end
				pending -= 1
			end)
		end
		local deadline = os.clock() + self.Config.Persistence.ShutdownTimeoutSeconds
		while pending > 0 and os.clock() < deadline do
			task.wait(0.05)
		end
	end)
end

return PersistenceService
