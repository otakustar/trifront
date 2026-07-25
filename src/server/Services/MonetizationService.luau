--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local MonetizationService = {}
MonetizationService.__index = MonetizationService

local activeStudioTestInstance = nil

local function studioTestAllowed()
	if not RunService:IsStudio() then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok
		and typeof(args) == "table"
		and args.Protocol == "TriFrontMultiplayerSmoke"
		and typeof(args.Nonce) == "string"
		and args.Nonce ~= ""
end

local function catalogStatus(spec)
	local total, configured = spec.CountConfigured()
	if configured == 0 then
		return "MISSING_IDS"
	elseif configured < total then
		return "PARTIAL_IDS"
	end
	return "CONFIGURED_IDS"
end

local function productCatalogStatus(spec)
	local total, configured = spec.CountConfiguredProducts()
	if configured == 0 then
		return "MISSING_IDS"
	elseif configured < total then
		return "PARTIAL_IDS"
	end
	return "CONFIGURED_IDS"
end

function MonetizationService.new(config, gameState)
	local self = setmetatable({}, MonetizationService)
	self.Config = config
	self.Spec = config.Monetization
	self.GameState = gameState
	self.States = {}
	self.Started = false
	self.ExternalOwnershipQueryCount = 0
	self.PurchaseFinishedCount = 0
	self.ReceiptProcessedCount = 0
	self.ReceiptDeferredCount = 0
	self.ReceiptIngressBlockedCount = 0
	self.ReceiptHandlerInstalled = false
	self.LastReceiptCode = "NONE"
	self.PersistenceService = nil
	self.CatalogAuditRunCount = 0
	self.CatalogAuditRequestCount = 0
	self.CatalogAuditInProgress = false
	self.PassCatalogAuditCompleted = false
	self.PassCatalogAuditVerifiedCount = 0
	self.PassCatalogAuditFailureCount = 0
	self.PassCatalogAuditLastFailureKey = ""
	self.PassCatalogAuditLastFailureCode = "NONE"
	self.ProductCatalogAuditCompleted = false
	self.ProductCatalogAuditVerifiedCount = 0
	self.ProductCatalogAuditFailureCount = 0
	self.ProductCatalogAuditLastFailureKey = ""
	self.ProductCatalogAuditLastFailureCode = "NONE"
	self.ProductUniverseCatalogVerified = false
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
	local total, configured = self.Spec.CountConfigured()
	self.PassCount = total
	self.ConfiguredPassCount = configured
	self.CatalogStatus = catalogStatus(self.Spec)
	self.PassCatalogConfiguredReady = self.Spec.IsCosmeticCatalogReady()
	local productTotal, productConfigured = self.Spec.CountConfiguredProducts()
	self.ProductCount = productTotal
	self.ConfiguredProductCount = productConfigured
	self.ProductCatalogStatus = productCatalogStatus(self.Spec)
	self.ProductCatalogConfiguredReady = self.Spec.IsProductCatalogReady()
	self.LiveEnabled = false
	self.LiveProductsEnabled = false
	self.PassCatalogAuditCode = "CATALOG_AUDIT_UNCONFIGURED"
	self.ProductCatalogAuditCode = "CATALOG_AUDIT_UNCONFIGURED"
	self:_refreshCatalogAuditState()
	return self
end

function MonetizationService:SetPersistenceService(persistenceService)
	self.PersistenceService = persistenceService
	if persistenceService and typeof(persistenceService.SetHealthChangedCallback) == "function" then
		persistenceService:SetHealthChangedCallback(function()
			self:_refreshCatalogAuditState()
			if self.Started then
				self:_publishServiceState()
			end
		end)
	end
	if self.Started then
		self:_publishServiceState()
	end
end

function MonetizationService:_refreshCatalogAuditState()
	local passReady, passCode = self.Spec.ResolveMarketplaceCatalogAudit(
		self.PassCatalogConfiguredReady,
		RunService:IsStudio(),
		self.EnvironmentReady,
		self.PassCatalogAuditCompleted,
		self.PassCatalogAuditVerifiedCount,
		self.PassCount,
		self.PassCatalogAuditFailureCount
	)
	local productReady, productCode = self.Spec.ResolveMarketplaceCatalogAudit(
		self.ProductCatalogConfiguredReady,
		RunService:IsStudio(),
		self.EnvironmentReady,
		self.ProductCatalogAuditCompleted,
		self.ProductCatalogAuditVerifiedCount,
		self.ProductCount,
		self.ProductCatalogAuditFailureCount
	)
	self.LiveEnabled = passReady
	local productionCloudReady = self.PersistenceService ~= nil
		and self.PersistenceService.ProductionCloudReady == true
	self.LiveProductsEnabled = productReady
		and self.ProductUniverseCatalogVerified
		and productionCloudReady
	self.PassCatalogAuditCode = passCode
	self.ProductCatalogAuditCode = if productReady and not self.ProductUniverseCatalogVerified
		then "CATALOG_AUDIT_UNIVERSE_BINDING_FAILED"
		else productCode
end

function MonetizationService:_recordPassCatalogFailure(passKey, code)
	self.PassCatalogAuditFailureCount += 1
	if self.PassCatalogAuditLastFailureCode == "NONE" then
		self.PassCatalogAuditLastFailureKey = tostring(passKey)
		self.PassCatalogAuditLastFailureCode = tostring(code)
	end
end

function MonetizationService:_recordProductCatalogFailure(productKey, code)
	self.ProductCatalogAuditFailureCount += 1
	if self.ProductCatalogAuditLastFailureCode == "NONE" then
		self.ProductCatalogAuditLastFailureKey = tostring(productKey)
		self.ProductCatalogAuditLastFailureCode = tostring(code)
	end
end

function MonetizationService:_retryMarketplaceCall(callback)
	local attempts = self.Spec.CatalogAuditMaxAttempts
	for attempt = 1, attempts do
		self.CatalogAuditRequestCount += 1
		local ok, result = pcall(callback)
		if ok then
			return true, result
		end
		if attempt < attempts then
			task.wait(self.Spec.CatalogAuditRetrySeconds * attempt)
		end
	end
	return false, nil
end

function MonetizationService:_auditPassCatalog()
	self.PassCatalogAuditCompleted = false
	self.PassCatalogAuditVerifiedCount = 0
	self.PassCatalogAuditFailureCount = 0
	self.PassCatalogAuditLastFailureKey = ""
	self.PassCatalogAuditLastFailureCode = "NONE"
	for _, passKey in self.Spec.PassOrder do
		local pass = self.Spec.Passes[passKey]
		local queryOk, info = self:_retryMarketplaceCall(function()
			return MarketplaceService:GetProductInfoAsync(pass.PassId, Enum.InfoType.GamePass)
		end)
		if not queryOk then
			self:_recordPassCatalogFailure(passKey, "LISTING_QUERY_ERROR")
		else
			local listingValid, listingCode = self.Spec.ValidateMarketplaceListing(info, game.CreatorId)
			if listingValid then
				self.PassCatalogAuditVerifiedCount += 1
			else
				self:_recordPassCatalogFailure(passKey, listingCode)
			end
		end
	end
	self.PassCatalogAuditCompleted = true
end

function MonetizationService:_loadCurrentDeveloperProductIds()
	local queryOk, pages = self:_retryMarketplaceCall(function()
		return MarketplaceService:GetDeveloperProductsAsync()
	end)
	if not queryOk or not pages then
		return nil, "PRODUCT_UNIVERSE_QUERY_ERROR"
	end
	local productIds = {}
	for _pageIndex = 1, self.Spec.MaximumCatalogPages do
		local pageOk, page = pcall(function()
			return pages:GetCurrentPage()
		end)
		if not pageOk or typeof(page) ~= "table" then
			return nil, "PRODUCT_UNIVERSE_PAGE_INVALID"
		end
		for _, entry in page do
			local productId = self.Spec.ExtractDeveloperProductId(entry)
			if productId then
				productIds[productId] = true
			end
		end
		local finishedOk, isFinished = pcall(function()
			return pages.IsFinished
		end)
		if not finishedOk or typeof(isFinished) ~= "boolean" then
			return nil, "PRODUCT_UNIVERSE_PAGES_INVALID"
		end
		if isFinished then
			return productIds, "PRODUCT_UNIVERSE_LISTED"
		end
		local advanceOk = self:_retryMarketplaceCall(function()
			pages:AdvanceToNextPageAsync()
			return true
		end)
		if not advanceOk then
			return nil, "PRODUCT_UNIVERSE_ADVANCE_ERROR"
		end
	end
	return nil, "PRODUCT_UNIVERSE_PAGE_LIMIT"
end

function MonetizationService:_auditProductCatalog()
	self.ProductCatalogAuditCompleted = false
	self.ProductCatalogAuditVerifiedCount = 0
	self.ProductCatalogAuditFailureCount = 0
	self.ProductCatalogAuditLastFailureKey = ""
	self.ProductCatalogAuditLastFailureCode = "NONE"
	self.ProductUniverseCatalogVerified = false
	local universeProductIds, universeCode = self:_loadCurrentDeveloperProductIds()
	if not universeProductIds then
		self.ProductCatalogAuditFailureCount = self.ProductCount
		self.ProductCatalogAuditLastFailureKey = "*"
		self.ProductCatalogAuditLastFailureCode = universeCode
		self.ProductCatalogAuditCompleted = true
		return
	end
	local universeMembershipFailed = false
	for _, productKey in self.Spec.ProductOrder do
		local product = self.Spec.Products[productKey]
		if universeProductIds[product.ProductId] ~= true then
			universeMembershipFailed = true
			self:_recordProductCatalogFailure(productKey, "PRODUCT_NOT_IN_UNIVERSE")
		else
			local queryOk, info = self:_retryMarketplaceCall(function()
				return MarketplaceService:GetProductInfoAsync(product.ProductId, Enum.InfoType.Product)
			end)
			if not queryOk then
				self:_recordProductCatalogFailure(productKey, "LISTING_QUERY_ERROR")
			else
				local listingValid, listingCode = self.Spec.ValidateMarketplaceListing(info, game.CreatorId)
				if listingValid then
					self.ProductCatalogAuditVerifiedCount += 1
				else
					self:_recordProductCatalogFailure(productKey, listingCode)
				end
			end
		end
	end
	self.ProductUniverseCatalogVerified = not universeMembershipFailed
	self.ProductCatalogAuditCompleted = true
end

function MonetizationService:_runCatalogAudit()
	local auditPasses = self.PassCatalogConfiguredReady and not RunService:IsStudio() and self.EnvironmentReady
	local auditProducts = self.ProductCatalogConfiguredReady and not RunService:IsStudio() and self.EnvironmentReady
	if self.CatalogAuditInProgress or (not auditPasses and not auditProducts) then
		return
	end
	self.CatalogAuditInProgress = true
	self.CatalogAuditRunCount += 1
	self:_publishServiceState()
	if auditPasses then
		local ok = pcall(function()
			self:_auditPassCatalog()
		end)
		if not ok then
			self.PassCatalogAuditCompleted = true
			self.PassCatalogAuditVerifiedCount = 0
			self.PassCatalogAuditFailureCount = self.PassCount
			self.PassCatalogAuditLastFailureKey = "*"
			self.PassCatalogAuditLastFailureCode = "CATALOG_AUDIT_INTERNAL_ERROR"
		end
	end
	if auditProducts then
		local ok = pcall(function()
			self:_auditProductCatalog()
		end)
		if not ok then
			self.ProductCatalogAuditCompleted = true
			self.ProductCatalogAuditVerifiedCount = 0
			self.ProductCatalogAuditFailureCount = self.ProductCount
			self.ProductCatalogAuditLastFailureKey = "*"
			self.ProductCatalogAuditLastFailureCode = "CATALOG_AUDIT_INTERNAL_ERROR"
			self.ProductUniverseCatalogVerified = false
		end
	end
	self.CatalogAuditInProgress = false
	self:_refreshCatalogAuditState()
	self:_publishServiceState()
	if self.LiveEnabled then
		for _, player in Players:GetPlayers() do
			task.spawn(function()
				self:_refreshOwnership(player)
			end)
		end
	end
end

function MonetizationService:_resolveReceiptIngress(): (boolean, string, string, boolean, string)
	local persistenceMode = if self.PersistenceService and typeof(self.PersistenceService.Mode) == "string"
		then self.PersistenceService.Mode
		else ""
	local persistenceReady = self.PersistenceService ~= nil
		and self.PersistenceService.Running == true
		and self.PersistenceService.EnvironmentReady == true
	local productionCloudReady = self.PersistenceService ~= nil
		and self.PersistenceService.ProductionCloudReady == true
	local productionCloudCode = if self.PersistenceService
			and typeof(self.PersistenceService.CloudHealthCode) == "string"
		then self.PersistenceService.CloudHealthCode
		else "PERSISTENCE_CLOUD_UNAVAILABLE"
	local ready, code = self.Spec.ResolveReceiptIngress(
		RunService:IsStudio(),
		self.EnvironmentReady,
		persistenceMode,
		persistenceReady,
		productionCloudReady
	)
	return ready, code, persistenceMode, productionCloudReady, productionCloudCode
end

function MonetizationService:_deferReceipt(code: string, ingressBlocked: boolean?)
	self.ReceiptDeferredCount += 1
	if ingressBlocked == true then
		self.ReceiptIngressBlockedCount += 1
	end
	self.LastReceiptCode = code
	self:_publishServiceState()
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function MonetizationService:_publishServiceState()
	local receiptIngressReady, receiptIngressCode, persistenceMode, productionCloudReady, productionCloudCode =
		self:_resolveReceiptIngress()
	self.GameState:SetAttribute("MonetizationVersion", self.Spec.Version)
	self.GameState:SetAttribute("MonetizationPassCount", self.PassCount)
	self.GameState:SetAttribute("MonetizationConfiguredPassCount", self.ConfiguredPassCount)
	self.GameState:SetAttribute("MonetizationCatalogStatus", self.CatalogStatus)
	self.GameState:SetAttribute("MonetizationProductCount", self.ProductCount)
	self.GameState:SetAttribute("MonetizationConfiguredProductCount", self.ConfiguredProductCount)
	self.GameState:SetAttribute("MonetizationProductCatalogStatus", self.ProductCatalogStatus)
	self.GameState:SetAttribute("MonetizationEnvironmentReady", self.EnvironmentReady)
	self.GameState:SetAttribute("MonetizationEnvironmentCode", self.Environment.Code)
	self.GameState:SetAttribute("MonetizationEnvironmentUniverseId", self.Environment.UniverseId)
	self.GameState:SetAttribute("MonetizationEnvironmentPlaceId", self.Environment.PlaceId)
	self.GameState:SetAttribute("MarketplaceCatalogAuditPolicyVersion", self.Spec.CatalogAuditPolicyVersion)
	self.GameState:SetAttribute("MarketplaceCatalogAuditRunCount", self.CatalogAuditRunCount)
	self.GameState:SetAttribute("MarketplaceCatalogAuditRequestCount", self.CatalogAuditRequestCount)
	self.GameState:SetAttribute("MarketplaceCatalogAuditInProgress", self.CatalogAuditInProgress)
	self.GameState:SetAttribute("MarketplacePassCatalogAuditCompleted", self.PassCatalogAuditCompleted)
	self.GameState:SetAttribute("MarketplacePassCatalogAuditCode", self.PassCatalogAuditCode)
	self.GameState:SetAttribute("MarketplacePassCatalogAuditExpectedCount", self.PassCount)
	self.GameState:SetAttribute("MarketplacePassCatalogAuditVerifiedCount", self.PassCatalogAuditVerifiedCount)
	self.GameState:SetAttribute("MarketplacePassCatalogAuditFailureCount", self.PassCatalogAuditFailureCount)
	self.GameState:SetAttribute("MarketplacePassCatalogAuditLastFailureKey", self.PassCatalogAuditLastFailureKey)
	self.GameState:SetAttribute("MarketplacePassCatalogAuditLastFailureCode", self.PassCatalogAuditLastFailureCode)
	self.GameState:SetAttribute("MarketplaceProductCatalogAuditCompleted", self.ProductCatalogAuditCompleted)
	self.GameState:SetAttribute("MarketplaceProductCatalogAuditCode", self.ProductCatalogAuditCode)
	self.GameState:SetAttribute("MarketplaceProductCatalogAuditExpectedCount", self.ProductCount)
	self.GameState:SetAttribute("MarketplaceProductCatalogAuditVerifiedCount", self.ProductCatalogAuditVerifiedCount)
	self.GameState:SetAttribute("MarketplaceProductCatalogAuditFailureCount", self.ProductCatalogAuditFailureCount)
	self.GameState:SetAttribute("MarketplaceProductCatalogAuditLastFailureKey", self.ProductCatalogAuditLastFailureKey)
	self.GameState:SetAttribute("MarketplaceProductCatalogAuditLastFailureCode", self.ProductCatalogAuditLastFailureCode)
	self.GameState:SetAttribute("MarketplaceDeveloperProductUniverseCatalogVerified", self.ProductUniverseCatalogVerified)
	self.GameState:SetAttribute(
		"MonetizationMode",
		if RunService:IsStudio() then "STUDIO_DISABLED" else if self.LiveEnabled or self.LiveProductsEnabled then "LIVE" else "DISABLED"
	)
	self.GameState:SetAttribute("MonetizationEnabled", self.LiveEnabled)
	self.GameState:SetAttribute("DeveloperProductsEnabled", self.LiveProductsEnabled)
	self.GameState:SetAttribute("ExternalOwnershipQueryCount", self.ExternalOwnershipQueryCount)
	self.GameState:SetAttribute("PurchaseFinishedCount", self.PurchaseFinishedCount)
	self.GameState:SetAttribute("ReceiptProcessedCount", self.ReceiptProcessedCount)
	self.GameState:SetAttribute("ReceiptDeferredCount", self.ReceiptDeferredCount)
	self.GameState:SetAttribute("ReceiptIngressBlockedCount", self.ReceiptIngressBlockedCount)
	self.GameState:SetAttribute("LastReceiptCode", self.LastReceiptCode)
	self.GameState:SetAttribute("MarketplaceReceiptIngressPolicyVersion", self.Spec.ReceiptIngressPolicyVersion)
	self.GameState:SetAttribute("MarketplaceReceiptHandlerInstalled", self.ReceiptHandlerInstalled)
	self.GameState:SetAttribute("MarketplaceReceiptIngressReady", receiptIngressReady)
	self.GameState:SetAttribute("MarketplaceReceiptIngressCode", receiptIngressCode)
	self.GameState:SetAttribute("MarketplaceReceiptPersistenceMode", persistenceMode)
	self.GameState:SetAttribute("MarketplaceReceiptPersistenceCloudReady", productionCloudReady)
	self.GameState:SetAttribute("MarketplaceReceiptPersistenceCloudCode", productionCloudCode)
	self.GameState:SetAttribute("MonetizationServiceReady", true)
end

function MonetizationService:_mirror(player, state)
	local membership = self.Spec.ResolveMembership(state.Owned, state.OwnerGrant)
	for _, passKey in self.Spec.PassOrder do
		local pass = self.Spec.Passes[passKey]
		local configured = pass ~= nil and self.Spec.IsValidPassId(pass.PassId)
		local owned = membership.EffectiveOwned[passKey] == true
		player:SetAttribute("PassConfigured_" .. passKey, configured)
		player:SetAttribute("PassQueryStatus_" .. passKey, state.QueryStatus[passKey] or if configured then "UNCHECKED" else "UNCONFIGURED")
		player:SetAttribute("OwnsPass_" .. passKey, owned)
	end
	player:SetAttribute("MonetizationReady", state.Ready)
	player:SetAttribute("MonetizationRevision", state.Revision)
	player:SetAttribute("MonetizationOwnedPassCount", membership.OwnedPassCount)
	player:SetAttribute("LastMonetizationCode", state.LastCode)
	player:SetAttribute("LastMonetizationPassKey", state.LastPassKey)
	player:SetAttribute("MembershipTierKey", membership.TierKey)
	player:SetAttribute("MembershipTierDisplayName", membership.TierDisplayName)
	player:SetAttribute("MembershipIsHighest", membership.IsHighest)
	player:SetAttribute("MembershipOwnerGrant", membership.OwnerGrant)
	player:SetAttribute("MembershipSource", if membership.OwnerGrant then "OWNER_GRANT" else "MARKETPLACE")
end

function MonetizationService:EnsurePlayer(player)
	local state = self.States[player.UserId]
	if state then
		return state
	end
	local ownerGrant = self.Spec.IsOwnerUserId(player.UserId)
	state = {
		Owned = {},
		QueryStatus = {},
		OwnerGrant = ownerGrant,
		Ready = ownerGrant or not self.LiveEnabled,
		Revision = 0,
		LastCode = if ownerGrant then "OWNER_GRANTED_HIGHEST" else self.CatalogStatus,
		LastPassKey = if ownerGrant then self.Spec.OwnerHighestPassKey else "",
	}
	for _, passKey in self.Spec.PassOrder do
		local pass = self.Spec.Passes[passKey]
		state.Owned[passKey] = ownerGrant
		state.QueryStatus[passKey] = if ownerGrant
			then "OWNER_GRANTED"
			else if pass and self.Spec.IsValidPassId(pass.PassId)
			then if RunService:IsStudio() then "STUDIO_BLOCKED" else "UNCHECKED"
			else "UNCONFIGURED"
	end
	self.States[player.UserId] = state
	self:_mirror(player, state)
	if self.LiveEnabled and not ownerGrant then
		task.spawn(function()
			self:_refreshOwnership(player)
		end)
	end
	return state
end

function MonetizationService:_refreshOwnership(player)
	local state = self.States[player.UserId]
	if not state or player.Parent ~= Players or not self.LiveEnabled then
		return false
	end
	if state.OwnerGrant then
		state.Ready = true
		state.LastCode = "OWNER_GRANTED_HIGHEST"
		state.LastPassKey = self.Spec.OwnerHighestPassKey
		state.Revision += 1
		self:_mirror(player, state)
		return true
	end
	local queryFailed = false
	for _, passKey in self.Spec.PassOrder do
		local pass = self.Spec.Passes[passKey]
		if pass and self.Spec.IsValidPassId(pass.PassId) then
			state.QueryStatus[passKey] = "CHECKING"
			self.ExternalOwnershipQueryCount += 1
			self:_publishServiceState()
			local ok, owned = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.PassId)
			end)
			if ok then
				state.Owned[passKey] = owned == true or state.Owned[passKey] == true
				state.QueryStatus[passKey] = if state.Owned[passKey] then "OWNED" else "AVAILABLE"
			else
				queryFailed = true
				state.QueryStatus[passKey] = "QUERY_ERROR"
			end
		end
	end
	state.Ready = true
	state.Revision += 1
	state.LastCode = if queryFailed then "QUERY_ERROR" else "OWNERSHIP_SYNCED"
	self:_mirror(player, state)
	return not queryFailed
end

function MonetizationService:_handlePurchaseFinished(player, passId, purchaseSuccess)
	local pass = self.Spec.ResolveByPassId(passId)
	if not pass or not self.LiveEnabled or not player or player.Parent ~= Players then
		return
	end
	self.PurchaseFinishedCount += 1
	self:_publishServiceState()
	local state = self:EnsurePlayer(player)
	state.LastPassKey = pass.Key
	if purchaseSuccess == true then
		state.Owned[pass.Key] = true
		state.QueryStatus[pass.Key] = "OWNED"
		state.LastCode = "PURCHASED"
	else
		state.LastCode = "PROMPT_CANCELLED"
	end
	state.Revision += 1
	self:_mirror(player, state)
end

function MonetizationService:SetStudioTestOwnership(player, passKey, owned)
	if not studioTestAllowed()
		or not player
		or player.Parent ~= Players
		or typeof(passKey) ~= "string"
		or not self.Spec.Passes[passKey]
	then
		return false
	end
	local state = self:EnsurePlayer(player)
	state.Owned[passKey] = owned == true
	state.QueryStatus[passKey] = if owned == true then "STUDIO_OWNED" else "STUDIO_NOT_OWNED"
	state.Ready = true
	state.Revision += 1
	state.LastCode = "STUDIO_TEST_OWNERSHIP"
	state.LastPassKey = passKey
	self:_mirror(player, state)
	return true
end

function MonetizationService.GetStudioTestInstance()
	return if studioTestAllowed() then activeStudioTestInstance else nil
end

function MonetizationService:_processReceipt(receiptInfo)
	if typeof(receiptInfo) ~= "table"
		or typeof(receiptInfo.PlayerId) ~= "number"
		or receiptInfo.PlayerId ~= math.floor(receiptInfo.PlayerId)
		or typeof(receiptInfo.ProductId) ~= "number"
		or receiptInfo.ProductId ~= math.floor(receiptInfo.ProductId)
		or typeof(receiptInfo.PurchaseId) ~= "string"
		or receiptInfo.PurchaseId == ""
	then
		return self:_deferReceipt("RECEIPT_INVALID")
	end
	local receiptIngressReady, receiptIngressCode = self:_resolveReceiptIngress()
	if not receiptIngressReady then
		return self:_deferReceipt(receiptIngressCode, true)
	end
	local product = self.Spec.ResolveProductByProductId(receiptInfo.ProductId)
	if not product then
		return self:_deferReceipt("PRODUCT_UNKNOWN")
	end
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return self:_deferReceipt("PLAYER_OFFLINE")
	end
	if not self.PersistenceService then
		return self:_deferReceipt("PERSISTENCE_UNAVAILABLE")
	end
	local ok, processed, code = pcall(function()
		return self.PersistenceService:ProcessDeveloperProductReceipt(
			player,
			receiptInfo.PurchaseId,
			product.Key,
			product.CreditAmount
		)
	end)
	if not ok or processed ~= true then
		return self:_deferReceipt(if ok then tostring(code) else "RECEIPT_HANDLER_ERROR")
	end
	self.ReceiptProcessedCount += 1
	self.LastReceiptCode = tostring(code)
	self:_publishServiceState()
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService:ProcessStudioMarketplaceReceipt(receiptInfo)
	if not studioTestAllowed() then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return self:_processReceipt(receiptInfo)
end

function MonetizationService:ProcessStudioCreditReceipt(player, productKey, purchaseId)
	if not studioTestAllowed()
		or not self.PersistenceService
		or not player
		or player.Parent ~= Players
		or typeof(productKey) ~= "string"
		or typeof(purchaseId) ~= "string"
	then
		return false, "INVALID_TEST"
	end
	local product = self.Spec.Products[productKey]
	if not product then
		return false, "PRODUCT_UNKNOWN"
	end
	return self.PersistenceService:ProcessDeveloperProductReceipt(
		player,
		purchaseId,
		product.Key,
		product.CreditAmount
	)
end

function MonetizationService:Start()
	if self.Started then
		return
	end
	self.Started = true
	if studioTestAllowed() then
		activeStudioTestInstance = self
	end
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		return self:_processReceipt(receiptInfo)
	end
	self.ReceiptHandlerInstalled = true
	self:_publishServiceState()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchaseSuccess)
		self:_handlePurchaseFinished(player, passId, purchaseSuccess)
	end)
	Players.PlayerAdded:Connect(function(player)
		self:EnsurePlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.States[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		self:EnsurePlayer(player)
	end
	task.spawn(function()
		self:_runCatalogAudit()
	end)
end

return MonetizationService
