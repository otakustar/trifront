--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local ShopLedger = require(ReplicatedStorage.Shared.ShopLedger)
local VehicleDeploymentLedger = require(ReplicatedStorage.Shared.VehicleDeploymentLedger)

local ShopService = {}
ShopService.__index = ShopService
local activeStudioTestInstance = nil

local MUTATION_INTERVAL = 0.12

local function isMultiplayerSmokeTest()
	if not RunService:IsStudio() then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok and typeof(args) == "table" and args.Protocol == "TriFrontMultiplayerSmoke"
end

function ShopService.GetStudioTestInstance()
	return if isMultiplayerSmokeTest() then activeStudioTestInstance else nil
end

function ShopService.new(config, gameState, remotes, economyService)
	local self = setmetatable({}, ShopService)
	self.Config = config
	self.GameState = gameState
	self.Remotes = remotes
	self.EconomyService = economyService
	self.PlayerStates = {}
	self.Started = false
	self.PersistenceManaged = false
	self.RemoteGuard = nil
	self.CurrentRoundNumber = 1
	self.RoundOwnedByUserId = {}
	self.RoundDeploymentLedgersByUserId = {}
	if RunService:IsStudio() then
		activeStudioTestInstance = self
	end
	return self
end

function ShopService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function ShopService:SetPersistenceManaged(managed)
	self.PersistenceManaged = managed == true
end

function ShopService:_deploymentLedgerForUserId(userId)
	local ledger = self.RoundDeploymentLedgersByUserId[userId]
	if not ledger then
		ledger = VehicleDeploymentLedger.new(
			self.Config.Shop.VehicleLicenseMaxDeploymentsPerRound,
			self.Config.Shop.VehicleAccessByType
		)
		self.RoundDeploymentLedgersByUserId[userId] = ledger
	end
	return ledger
end

function ShopService:_mirrorDeployments(player, state)
	for vehicleType in pairs(self.Config.Shop.VehicleAccessByType) do
		local snapshot = state.DeploymentLedger:GetSnapshot(vehicleType)
		local used = if snapshot then snapshot.Used else 0
		local remaining = if snapshot then snapshot.Remaining else 0
		local limit = if snapshot then snapshot.Max else 0
		player:SetAttribute("VehicleDeploymentLimit_" .. vehicleType, limit)
		player:SetAttribute("VehicleDeploymentsUsed_" .. vehicleType, used)
		player:SetAttribute("VehicleDeploymentsRemaining_" .. vehicleType, remaining)
		player:SetAttribute("VehicleDeploymentAvailable_" .. vehicleType, remaining > 0)
	end
	player:SetAttribute("VehicleDeploymentRevision", state.DeploymentLedger.Revision)
end

function ShopService:_mirror(player, state)
	local snapshot = state.Ledger:Snapshot()
	player:SetAttribute("ShopCatalogVersion", self.Config.Shop.Version)
	player:SetAttribute("ShopRoundNumber", self.CurrentRoundNumber)
	player:SetAttribute("OwnedItemCount", #snapshot.OwnedItemIds)
	for _, itemId in self.Config.Shop.ItemOrder do
		player:SetAttribute("Owns_" .. itemId, state.Ledger:IsOwned(itemId))
	end
	for _, slot in self.Config.Shop.SlotOrder do
		player:SetAttribute("Equipped" .. slot .. "Id", snapshot.Equipped[slot] or "")
	end
	player:SetAttribute("ShopRevision", snapshot.Revision)
	player:SetAttribute("ShopReady", true)
	self:_mirrorDeployments(player, state)
end

function ShopService:_restoreRoundOwnership(player, state)
	local cached = self.RoundOwnedByUserId[player.UserId]
	if not cached then
		return 0
	end
	local restored = 0
	for _, itemId in self.Config.Shop.ItemOrder do
		local item = self.Config.Shop.Items[itemId]
		if cached[itemId] == true and item and item.OwnershipScope == "ROUND" and state.Ledger:Own(itemId) then
			restored += 1
		end
	end
	return restored
end

function ShopService:EnsurePlayer(player)
	local state = self.PlayerStates[player.UserId]
	if state then
		return state
	end
	state = {
		Ledger = ShopLedger.new(self.Config.Shop),
		DeploymentLedger = self:_deploymentLedgerForUserId(player.UserId),
		LastMutationAt = -math.huge,
	}
	self.PlayerStates[player.UserId] = state
	self:_restoreRoundOwnership(player, state)
	player:SetAttribute("LastShopCode", "READY")
	player:SetAttribute("LastShopItemId", "")
	self:_mirror(player, state)
	return state
end

function ShopService:_respond(player, state, success, code, itemId)
	local snapshot = state.Ledger:Snapshot()
	local economy = self.EconomyService:GetSnapshot(player)
	player:SetAttribute("LastShopCode", code)
	player:SetAttribute("LastShopItemId", itemId or "")
	return {
		Success = success,
		Code = code,
		ItemId = itemId or "",
		Credits = if economy then economy.Credits else 0,
		OwnedItemIds = snapshot.OwnedItemIds,
		Equipped = snapshot.Equipped,
		Revision = snapshot.Revision,
		VehicleDeployments = state.DeploymentLedger:SnapshotAll(),
		VehicleDeploymentRevision = state.DeploymentLedger.Revision,
	}
end

function ShopService:_canMutate(state)
	local now = os.clock()
	if now - state.LastMutationAt < MUTATION_INTERVAL then
		return false
	end
	state.LastMutationAt = now
	return true
end

function ShopService:_purchase(player, state, itemId)
	local item = self.Config.Shop.Items[itemId]
	if not item then
		return self:_respond(player, state, false, "UNKNOWN_ITEM", itemId)
	end
	if state.Ledger:IsOwned(itemId) then
		return self:_respond(player, state, true, "ALREADY_OWNED", itemId)
	end
	if item.Cost <= 0 then
		return self:_respond(player, state, false, "NOT_PURCHASABLE", itemId)
	end
	self.EconomyService:EnsurePlayer(player)
	local economy = self.EconomyService:GetSnapshot(player)
	if not economy or economy.Credits < item.Cost then
		return self:_respond(player, state, false, "INSUFFICIENT_CREDITS", itemId)
	end
	local purchaseScope = if item.OwnershipScope == "ROUND"
		then string.format("round:%d", self.CurrentRoundNumber)
		else "permanent"
	local purchaseKey = string.format("shop:v%d:%d:%s:%s", self.Config.Shop.Version, player.UserId, itemId, purchaseScope)
	if not self.EconomyService:TrySpendCredits(player, item.Cost, purchaseKey) then
		return self:_respond(player, state, false, "SPEND_REJECTED", itemId)
	end
	if not state.Ledger:Own(itemId) then
		return self:_respond(player, state, false, "OWNERSHIP_REJECTED", itemId)
	end
	if item.OwnershipScope == "ROUND" then
		local cached = self.RoundOwnedByUserId[player.UserId]
		if not cached then
			cached = {}
			self.RoundOwnedByUserId[player.UserId] = cached
		end
		cached[itemId] = true
	end
	self:_mirror(player, state)
	return self:_respond(player, state, true, "PURCHASED", itemId)
end

function ShopService:_equip(player, state, itemId)
	local equipped, code = state.Ledger:Equip(itemId)
	if not equipped then
		return self:_respond(player, state, code == "ALREADY_EQUIPPED", code, itemId)
	end
	self:_mirror(player, state)
	return self:_respond(player, state, true, code, itemId)
end

function ShopService:HandleRequest(player, payload)
	if not player or player.Parent ~= Players or typeof(payload) ~= "table" then
		return { Success = false, Code = "INVALID_REQUEST" }
	end
	local action = payload.Action
	local itemId = payload.ItemId
	local state = self:EnsurePlayer(player)
	if self.PersistenceManaged and player:GetAttribute("PersistenceReady") ~= true then
		return self:_respond(player, state, false, "PROFILE_LOADING", if typeof(itemId) == "string" then itemId else "")
	end
	if action == "GetState" then
		return self:_respond(player, state, true, "STATE", "")
	end
	if self.GameState:GetAttribute("RoundPhase") ~= "Active" then
		return self:_respond(player, state, false, "ROUND_INACTIVE", if typeof(itemId) == "string" then itemId else "")
	end
	if typeof(itemId) ~= "string" or itemId == "" or #itemId > 64 then
		return self:_respond(player, state, false, "INVALID_ITEM_ID", "")
	end
	if not self:_canMutate(state) then
		return self:_respond(player, state, false, "RATE_LIMITED", itemId)
	end
	if action == "Purchase" then
		return self:_purchase(player, state, itemId)
	elseif action == "Equip" then
		return self:_equip(player, state, itemId)
	end
	return self:_respond(player, state, false, "UNKNOWN_ACTION", itemId)
end

function ShopService:ResolvePlayerProfile(player, baseProfile)
	local state = self:EnsurePlayer(player)
	local armorId = state.Ledger:Snapshot().Equipped.Armor
	return self.Config.Shop.ResolvePlayerProfile(baseProfile, armorId)
end

function ShopService:GetEquippedItem(player, slot)
	local state = self:EnsurePlayer(player)
	local itemId = state.Ledger:Snapshot().Equipped[slot]
	return if itemId then self.Config.Shop.Items[itemId] else nil
end

function ShopService:IsItemOwned(player, itemId)
	if not player or player.Parent ~= Players or typeof(itemId) ~= "string" then
		return false
	end
	return self:EnsurePlayer(player).Ledger:IsOwned(itemId)
end

function ShopService:CanUseVehicle(player, vehicleType)
	local item = self.Config.Shop.ResolveVehicleAccess(vehicleType)
	if not item then
		return false, nil
	end
	return self:IsItemOwned(player, item.Id), item
end

function ShopService:CanDeployVehicle(player, vehicleType)
	local owned, item = self:CanUseVehicle(player, vehicleType)
	if not item then
		return false, "ACCESS_UNAVAILABLE", nil, nil
	end
	if not owned then
		return false, "LICENSE_REQUIRED", item, nil
	end
	local state = self:EnsurePlayer(player)
	local allowed, code, snapshot = state.DeploymentLedger:CanConsume(vehicleType)
	return allowed, code, item, snapshot
end

function ShopService:TryDeployVehicle(player, vehicleType)
	local allowed, code, item, snapshot = self:CanDeployVehicle(player, vehicleType)
	if not allowed then
		return false, code, item, snapshot
	end
	local state = self:EnsurePlayer(player)
	local consumed, consumeCode, consumedSnapshot = state.DeploymentLedger:TryConsume(vehicleType)
	if consumed then
		self:_mirrorDeployments(player, state)
	end
	return consumed, consumeCode, item, consumedSnapshot
end

function ShopService:GetVehicleDeploymentSnapshot(player, vehicleType)
	if not player or player.Parent ~= Players then
		return nil
	end
	return self:EnsurePlayer(player).DeploymentLedger:GetSnapshot(vehicleType)
end

function ShopService:ApplyPersistedState(player, profile)
	if not player or player.Parent ~= Players or typeof(profile) ~= "table" then
		return false
	end
	local state = self:EnsurePlayer(player)
	state.Ledger:Hydrate({
		OwnedItemIds = profile.OwnedItemIds,
		Equipped = profile.Equipped,
	})
	self:_restoreRoundOwnership(player, state)
	state.LastMutationAt = -math.huge
	self:_mirror(player, state)
	return true
end

function ShopService:BeginRound(roundNumber)
	if typeof(roundNumber) ~= "number" or roundNumber < 1 or roundNumber ~= math.floor(roundNumber) then
		return false, 0
	end
	self.CurrentRoundNumber = roundNumber
	table.clear(self.RoundOwnedByUserId)
	table.clear(self.RoundDeploymentLedgersByUserId)
	local removed = 0
	for _, player in Players:GetPlayers() do
		local state = self:EnsurePlayer(player)
		removed += state.Ledger:ResetRoundOwnership()
		state.DeploymentLedger = self:_deploymentLedgerForUserId(player.UserId)
		state.LastMutationAt = -math.huge
		self:_mirror(player, state)
	end
	return true, removed
end

function ShopService:GetPersistenceSnapshot(player)
	local state = self.PlayerStates[player.UserId]
	return state and state.Ledger:PersistenceSnapshot() or nil
end

function ShopService:ReleasePlayer(player)
	self.PlayerStates[player.UserId] = nil
end

function ShopService:Start()
	if self.Started then
		return
	end
	self.Started = true
	local remoteGuard = assert(self.RemoteGuard, "ShopService requires RemoteGuard")
	self.Remotes.ShopRequest.OnServerInvoke = function(player, payload)
		local allowed, retryAfter = remoteGuard:Allow(player, "ShopRequest")
		if not allowed then
			return { Success = false, Code = "RATE_LIMITED", RetryAfter = retryAfter }
		end
		local ok, result = pcall(function()
			return self:HandleRequest(player, payload)
		end)
		if ok then
			return result
		end
		warn("[TRI-FRONT][SHOP] request failed: " .. tostring(result))
		return { Success = false, Code = "INTERNAL_ERROR" }
	end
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
end

return ShopService
