--!strict

export type PassDefinition = {
	Key: string,
	PassId: number,
	DisplayName: string,
	Description: string,
	BenefitSummary: string,
	BenefitKind: string,
	GameplayImpact: string,
	BadgeText: string,
	ThemeKey: string,
	DisplayPriority: number,
}

export type ProductDefinition = {
	Key: string,
	ProductId: number,
	DisplayName: string,
	Description: string,
	CreditAmount: number,
	BenefitKind: string,
	GameplayImpact: string,
	DisplayPriority: number,
}

local MonetizationSpec = {
	Version = 8,
	ReceiptIngressPolicyVersion = 2,
	CatalogAuditPolicyVersion = 1,
	OwnerGrantPolicyVersion = 1,
	MaximumSafeInteger = 9007199254740991,
	MaximumCreditGrant = 10_000,
	MaximumRobuxPrice = 1_000_000_000,
	CatalogAuditMaxAttempts = 3,
	CatalogAuditRetrySeconds = 2,
	MaximumCatalogPages = 25,
	Enabled = false,
	ProductsEnabled = false,
	OwnerUserIds = { 2235071306 },
	OwnerHighestPassKey = "COMMANDER_INSIGNIA",
	PassOrder = { "FRONTLINE_SUPPORTER", "COMMANDER_INSIGNIA" },
	Passes = {
		FRONTLINE_SUPPORTER = {
			Key = "FRONTLINE_SUPPORTER",
			PassId = 0,
			DisplayName = "前线支援者",
			Description = "永久金色军牌、HUD 主题与胜利展示；不会提高任何战斗数值。",
			BenefitSummary = "金色 HUD + SUPPORTER 军牌 · 纯外观",
			BenefitKind = "COSMETIC",
			GameplayImpact = "NONE",
			BadgeText = "SUPPORTER",
			ThemeKey = "GOLD",
			DisplayPriority = 1,
		},
		COMMANDER_INSIGNIA = {
			Key = "COMMANDER_INSIGNIA",
			PassId = 0,
			DisplayName = "指挥官徽记",
			Description = "永久蓝钢军牌、HUD 主题与指挥官身份展示；不会提高任何战斗数值。",
			BenefitSummary = "蓝钢 HUD + COMMANDER 军牌 · 纯外观",
			BenefitKind = "COSMETIC",
			GameplayImpact = "NONE",
			BadgeText = "COMMANDER",
			ThemeKey = "STEEL",
			DisplayPriority = 2,
		},
	},
	ProductOrder = { "CREDITS_FIELD", "CREDITS_STRIKE", "CREDITS_COMMAND" },
	Products = {
		CREDITS_FIELD = {
			Key = "CREDITS_FIELD",
			ProductId = 0,
			DisplayName = "Field Credits",
			Description = "Adds C50 to the persistent Credits wallet after server receipt confirmation.",
			CreditAmount = 50,
			BenefitKind = "CONSUMABLE",
			GameplayImpact = "CREDITS",
			DisplayPriority = 1,
		},
		CREDITS_STRIKE = {
			Key = "CREDITS_STRIKE",
			ProductId = 0,
			DisplayName = "Strike Credits",
			Description = "Adds C150 to the persistent Credits wallet after server receipt confirmation.",
			CreditAmount = 150,
			BenefitKind = "CONSUMABLE",
			GameplayImpact = "CREDITS",
			DisplayPriority = 2,
		},
		CREDITS_COMMAND = {
			Key = "CREDITS_COMMAND",
			ProductId = 0,
			DisplayName = "Command Credits",
			Description = "Adds C400 to the persistent Credits wallet after server receipt confirmation.",
			CreditAmount = 400,
			BenefitKind = "CONSUMABLE",
			GameplayImpact = "CREDITS",
			DisplayPriority = 3,
		},
	},
}

local allowedPassFields = {
	Key = true,
	PassId = true,
	DisplayName = true,
	Description = true,
	BenefitSummary = true,
	BenefitKind = true,
	GameplayImpact = true,
	BadgeText = true,
	ThemeKey = true,
	DisplayPriority = true,
}

local requiredTextFields = {
	"Key",
	"DisplayName",
	"Description",
	"BenefitSummary",
	"BenefitKind",
	"GameplayImpact",
	"BadgeText",
	"ThemeKey",
}

local allowedProductFields = {
	Key = true,
	ProductId = true,
	DisplayName = true,
	Description = true,
	CreditAmount = true,
	BenefitKind = true,
	GameplayImpact = true,
	DisplayPriority = true,
}

local requiredProductTextFields = {
	"Key",
	"DisplayName",
	"Description",
	"BenefitKind",
	"GameplayImpact",
}

local function isFiniteInteger(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
		and value == math.floor(value)
end

local function isSafeInteger(value: unknown): boolean
	return isFiniteInteger(value) and math.abs(value :: number) <= MonetizationSpec.MaximumSafeInteger
end

function MonetizationSpec.IsValidPassId(value)
	return isSafeInteger(value) and value > 0
end

function MonetizationSpec.IsValidProductId(value)
	return isSafeInteger(value) and value > 0
end

function MonetizationSpec.IsOwnerUserId(userId: unknown, ownerUserIds: unknown?): boolean
	if not isSafeInteger(userId) or (userId :: number) <= 0 then
		return false
	end
	local source = if ownerUserIds == nil then MonetizationSpec.OwnerUserIds else ownerUserIds
	if typeof(source) ~= "table" then
		return false
	end
	return table.find(source, userId) ~= nil
end

function MonetizationSpec.ValidateOwnerGrant(catalog: any?): (boolean, string)
	local source = if catalog == nil then MonetizationSpec else catalog
	if typeof(source) ~= "table"
		or typeof(source.OwnerUserIds) ~= "table"
		or typeof(source.OwnerHighestPassKey) ~= "string"
	then
		return false, "OWNER_GRANT_CONFIG_INVALID"
	end
	local seen = {}
	for index, userId in source.OwnerUserIds do
		if typeof(index) ~= "number"
			or index < 1
			or index ~= math.floor(index)
			or not isSafeInteger(userId)
			or userId <= 0
			or seen[userId]
		then
			return false, "OWNER_USER_IDS_INVALID"
		end
		seen[userId] = true
	end
	if #source.OwnerUserIds == 0 then
		return false, "OWNER_USER_IDS_EMPTY"
	end
	local highestPass = source.Passes and source.Passes[source.OwnerHighestPassKey]
	if not highestPass then
		return false, "OWNER_HIGHEST_PASS_MISSING"
	end
	for _, passKey in source.PassOrder do
		local pass = source.Passes[passKey]
		if pass and pass.DisplayPriority > highestPass.DisplayPriority then
			return false, "OWNER_HIGHEST_PASS_NOT_HIGHEST"
		end
	end
	return true, "OK"
end

function MonetizationSpec.ExtractMarketplaceCreatorId(info: any): number?
	if typeof(info) ~= "table" or typeof(info.Creator) ~= "table" then
		return nil
	end
	local creator = info.Creator
	for _, fieldName in { "CreatorTargetId", "Id", "CreatorId" } do
		local candidate = creator[fieldName]
		if isSafeInteger(candidate) and candidate > 0 then
			return candidate
		end
	end
	return nil
end

function MonetizationSpec.ValidateMarketplaceListing(
	info: any,
	expectedCreatorId: unknown
): (boolean, string, number?)
	if not isSafeInteger(expectedCreatorId) then
		return false, "LISTING_CREATOR_EXPECTATION_INVALID", nil
	end
	local expectedCreator = expectedCreatorId :: number
	if expectedCreator <= 0 then
		return false, "LISTING_CREATOR_EXPECTATION_INVALID", nil
	end
	if typeof(info) ~= "table" then
		return false, "LISTING_INFO_INVALID", nil
	end
	if typeof(info.Name) ~= "string" or info.Name == "" then
		return false, "LISTING_NAME_MISSING", nil
	end
	if info.IsForSale ~= true then
		return false, "LISTING_NOT_FOR_SALE", nil
	end
	if not isSafeInteger(info.PriceInRobux)
		or info.PriceInRobux < 1
		or info.PriceInRobux > MonetizationSpec.MaximumRobuxPrice
	then
		return false, "LISTING_PRICE_INVALID", nil
	end
	local creatorId = MonetizationSpec.ExtractMarketplaceCreatorId(info)
	if not creatorId then
		return false, "LISTING_CREATOR_MISSING", nil
	end
	if creatorId ~= expectedCreator then
		return false, "LISTING_CREATOR_MISMATCH", nil
	end
	return true, "LISTING_VERIFIED", info.PriceInRobux
end

function MonetizationSpec.ExtractDeveloperProductId(entry: any): number?
	if typeof(entry) ~= "table" then
		return nil
	end
	for _, fieldName in { "ProductId", "DeveloperProductId", "Id" } do
		local candidate = entry[fieldName]
		if MonetizationSpec.IsValidProductId(candidate) then
			return candidate
		end
	end
	return nil
end

function MonetizationSpec.ResolveMarketplaceCatalogAudit(
	catalogReady: unknown,
	isStudio: unknown,
	environmentReady: unknown,
	auditCompleted: unknown,
	verifiedCount: unknown,
	expectedCount: unknown,
	failureCount: unknown
): (boolean, string)
	if catalogReady ~= true then
		return false, "CATALOG_AUDIT_UNCONFIGURED"
	end
	if isStudio ~= false then
		return false, "CATALOG_AUDIT_STUDIO_BLOCKED"
	end
	if environmentReady ~= true then
		return false, "CATALOG_AUDIT_ENVIRONMENT_BLOCKED"
	end
	if auditCompleted ~= true then
		return false, "CATALOG_AUDIT_PENDING"
	end
	if not isFiniteInteger(verifiedCount)
		or not isFiniteInteger(expectedCount)
		or not isFiniteInteger(failureCount)
	then
		return false, "CATALOG_AUDIT_RESULT_INVALID"
	end
	local verified = verifiedCount :: number
	local expected = expectedCount :: number
	local failures = failureCount :: number
	if expected <= 0 or verified < 0 or failures < 0 or verified + failures ~= expected then
		return false, "CATALOG_AUDIT_RESULT_INVALID"
	end
	if failures > 0 then
		return false, "CATALOG_AUDIT_FAILED"
	end
	if verified ~= expected then
		return false, "CATALOG_AUDIT_INCOMPLETE"
	end
	return true, "CATALOG_AUDIT_READY"
end

function MonetizationSpec.ResolveReceiptIngress(
	isStudio: unknown,
	environmentReady: unknown,
	persistenceMode: unknown,
	persistenceReady: unknown,
	productionCloudReady: unknown
): (boolean, string)
	if isStudio ~= false then
		return false, "RECEIPT_STUDIO_BLOCKED"
	end
	if environmentReady ~= true then
		return false, "RECEIPT_ENVIRONMENT_BLOCKED"
	end
	if persistenceReady ~= true or persistenceMode ~= "DataStore" then
		return false, "RECEIPT_PERSISTENCE_NOT_DURABLE"
	end
	if productionCloudReady ~= true then
		return false, "RECEIPT_CLOUD_UNVERIFIED"
	end
	return true, "RECEIPT_INGRESS_READY"
end

function MonetizationSpec.ValidateCosmeticCatalog(catalog: any?): (boolean, string)
	local source = if catalog == nil then MonetizationSpec else catalog
	if typeof(source) ~= "table" or typeof(source.PassOrder) ~= "table" or typeof(source.Passes) ~= "table" then
		return false, "CATALOG_NOT_TABLE"
	end
	if typeof(source.Enabled) ~= "boolean" then
		return false, "ENABLED_FLAG_INVALID"
	end
	local orderCount = 0
	for index in pairs(source.PassOrder) do
		if typeof(index) ~= "number" or index < 1 or index ~= math.floor(index) then
			return false, "PASS_ORDER_NOT_DENSE"
		end
		orderCount += 1
	end
	if orderCount ~= #source.PassOrder or orderCount == 0 then
		return false, "PASS_ORDER_NOT_DENSE"
	end

	local seenKeys = {}
	local seenIds = {}
	local seenPriorities = {}
	for index = 1, orderCount do
		local passKey = source.PassOrder[index]
		if typeof(passKey) ~= "string" or passKey == "" then
			return false, "PASS_KEY_INVALID"
		end
		if seenKeys[passKey] then
			return false, "PASS_ORDER_DUPLICATE"
		end
		seenKeys[passKey] = true
		local pass = source.Passes[passKey]
		if typeof(pass) ~= "table" or pass.Key ~= passKey then
			return false, "PASS_KEY_MISMATCH"
		end
		for fieldName in pairs(pass) do
			if allowedPassFields[fieldName] ~= true then
				return false, "PASS_FIELD_FORBIDDEN"
			end
		end
		for _, fieldName in requiredTextFields do
			if typeof(pass[fieldName]) ~= "string" or pass[fieldName] == "" then
				return false, "PASS_TEXT_MISSING"
			end
		end
		if pass.BenefitKind ~= "COSMETIC" or pass.GameplayImpact ~= "NONE" then
			return false, "PASS_GAMEPLAY_IMPACT"
		end
		if not isSafeInteger(pass.DisplayPriority) or pass.DisplayPriority <= 0 then
			return false, "PASS_PRIORITY_INVALID"
		end
		if seenPriorities[pass.DisplayPriority] then
			return false, "PASS_PRIORITY_DUPLICATE"
		end
		seenPriorities[pass.DisplayPriority] = passKey
		if pass.PassId ~= 0 and not MonetizationSpec.IsValidPassId(pass.PassId) then
			return false, "PASS_ID_INVALID"
		end
		if MonetizationSpec.IsValidPassId(pass.PassId) then
			if seenIds[pass.PassId] then
				return false, "PASS_ID_DUPLICATE"
			end
			seenIds[pass.PassId] = passKey
		elseif source.Enabled then
			return false, "ENABLED_PASS_ID_MISSING"
		end
	end

	local passCount = 0
	for passKey in pairs(source.Passes) do
		passCount += 1
		if not seenKeys[passKey] then
			return false, "PASS_NOT_ORDERED"
		end
	end
	if passCount ~= orderCount then
		return false, "PASS_COUNT_MISMATCH"
	end
	return true, "OK"
end

function MonetizationSpec.ValidateProductCatalog(catalog: any?): (boolean, string)
	local source = if catalog == nil then MonetizationSpec else catalog
	if typeof(source) ~= "table"
		or typeof(source.ProductOrder) ~= "table"
		or typeof(source.Products) ~= "table"
	then
		return false, "PRODUCT_CATALOG_NOT_TABLE"
	end
	if typeof(source.ProductsEnabled) ~= "boolean" then
		return false, "PRODUCT_ENABLED_FLAG_INVALID"
	end

	local orderCount = 0
	for index in pairs(source.ProductOrder) do
		if typeof(index) ~= "number" or index < 1 or index ~= math.floor(index) then
			return false, "PRODUCT_ORDER_NOT_DENSE"
		end
		orderCount += 1
	end
	if orderCount ~= #source.ProductOrder or orderCount == 0 then
		return false, "PRODUCT_ORDER_NOT_DENSE"
	end

	local seenKeys = {}
	local seenIds = {}
	local seenPriorities = {}
	local previousCreditAmount = 0
	for index = 1, orderCount do
		local productKey = source.ProductOrder[index]
		if typeof(productKey) ~= "string" or productKey == "" then
			return false, "PRODUCT_KEY_INVALID"
		end
		if seenKeys[productKey] then
			return false, "PRODUCT_ORDER_DUPLICATE"
		end
		seenKeys[productKey] = true
		local product = source.Products[productKey]
		if typeof(product) ~= "table" or product.Key ~= productKey then
			return false, "PRODUCT_KEY_MISMATCH"
		end
		for fieldName in pairs(product) do
			if allowedProductFields[fieldName] ~= true then
				return false, "PRODUCT_FIELD_FORBIDDEN"
			end
		end
		for _, fieldName in requiredProductTextFields do
			if typeof(product[fieldName]) ~= "string" or product[fieldName] == "" then
				return false, "PRODUCT_TEXT_MISSING"
			end
		end
		if product.BenefitKind ~= "CONSUMABLE" or product.GameplayImpact ~= "CREDITS" then
			return false, "PRODUCT_BENEFIT_INVALID"
		end
		if not isSafeInteger(product.CreditAmount)
			or product.CreditAmount <= 0
			or product.CreditAmount > MonetizationSpec.MaximumCreditGrant
		then
			return false, "PRODUCT_CREDIT_AMOUNT_INVALID"
		end
		if product.CreditAmount <= previousCreditAmount then
			return false, "PRODUCT_CREDIT_ORDER_INVALID"
		end
		previousCreditAmount = product.CreditAmount
		if not isSafeInteger(product.DisplayPriority) or product.DisplayPriority <= 0 then
			return false, "PRODUCT_PRIORITY_INVALID"
		end
		if seenPriorities[product.DisplayPriority] then
			return false, "PRODUCT_PRIORITY_DUPLICATE"
		end
		seenPriorities[product.DisplayPriority] = productKey
		if product.ProductId ~= 0 and not MonetizationSpec.IsValidProductId(product.ProductId) then
			return false, "PRODUCT_ID_INVALID"
		end
		if MonetizationSpec.IsValidProductId(product.ProductId) then
			if seenIds[product.ProductId] then
				return false, "PRODUCT_ID_DUPLICATE"
			end
			seenIds[product.ProductId] = productKey
		elseif source.ProductsEnabled then
			return false, "ENABLED_PRODUCT_ID_MISSING"
		end
	end

	local productCount = 0
	for productKey in pairs(source.Products) do
		productCount += 1
		if not seenKeys[productKey] then
			return false, "PRODUCT_NOT_ORDERED"
		end
	end
	if productCount ~= orderCount then
		return false, "PRODUCT_COUNT_MISMATCH"
	end
	return true, "OK"
end

function MonetizationSpec.ValidateCatalog(catalog: any?): (boolean, string)
	local passValid, passCode = MonetizationSpec.ValidateCosmeticCatalog(catalog)
	if not passValid then
		return false, passCode
	end
	local productValid, productCode = MonetizationSpec.ValidateProductCatalog(catalog)
	if not productValid then
		return false, productCode
	end
	return MonetizationSpec.ValidateOwnerGrant(catalog)
end

function MonetizationSpec.CountConfigured(catalog: any?)
	local source = if catalog == nil then MonetizationSpec else catalog
	if typeof(source) ~= "table"
		or typeof(source.PassOrder) ~= "table"
		or typeof(source.Passes) ~= "table"
	then
		return 0, 0
	end
	local configured = 0
	for _, passKey in source.PassOrder do
		local pass = source.Passes[passKey]
		if pass and MonetizationSpec.IsValidPassId(pass.PassId) then
			configured += 1
		end
	end
	return #source.PassOrder, configured
end

function MonetizationSpec.CountConfiguredProducts(catalog: any?)
	local source = if catalog == nil then MonetizationSpec else catalog
	if typeof(source) ~= "table"
		or typeof(source.ProductOrder) ~= "table"
		or typeof(source.Products) ~= "table"
	then
		return 0, 0
	end
	local configured = 0
	for _, productKey in source.ProductOrder do
		local product = source.Products[productKey]
		if product and MonetizationSpec.IsValidProductId(product.ProductId) then
			configured += 1
		end
	end
	return #source.ProductOrder, configured
end

function MonetizationSpec.IsCosmeticCatalogReady(catalog: any?): boolean
	local source = if catalog == nil then MonetizationSpec else catalog
	local valid = select(1, MonetizationSpec.ValidateCosmeticCatalog(source))
	local total, configured = MonetizationSpec.CountConfigured(source)
	return valid and source.Enabled == true and total > 0 and configured == total
end

function MonetizationSpec.IsProductCatalogReady(catalog: any?): boolean
	local source = if catalog == nil then MonetizationSpec else catalog
	local valid = select(1, MonetizationSpec.ValidateProductCatalog(source))
	local total, configured = MonetizationSpec.CountConfiguredProducts(source)
	return valid and source.ProductsEnabled == true and total > 0 and configured == total
end

function MonetizationSpec.ResolveByPassId(passId)
	if not MonetizationSpec.IsValidPassId(passId) then
		return nil
	end
	for _, passKey in MonetizationSpec.PassOrder do
		local pass = MonetizationSpec.Passes[passKey]
		if pass and pass.PassId == passId then
			return pass
		end
	end
	return nil
end

function MonetizationSpec.ResolveProductByProductId(productId)
	if not MonetizationSpec.IsValidProductId(productId) then
		return nil
	end
	for _, productKey in MonetizationSpec.ProductOrder do
		local product = MonetizationSpec.Products[productKey]
		if product and product.ProductId == productId then
			return product
		end
	end
	return nil
end

function MonetizationSpec.ResolveDisplayPass(ownedByKey)
	if typeof(ownedByKey) ~= "table" then
		return nil
	end
	local selected = nil
	for _, passKey in MonetizationSpec.PassOrder do
		local pass = MonetizationSpec.Passes[passKey]
		if ownedByKey[passKey] == true
			and pass
			and (not selected or pass.DisplayPriority > selected.DisplayPriority)
		then
			selected = pass
		end
	end
	return selected
end

function MonetizationSpec.ResolveMembership(ownedByKey: unknown, ownerGrant: unknown)
	local effectiveOwned = {}
	local ownedCount = 0
	for _, passKey in MonetizationSpec.PassOrder do
		local owned = ownerGrant == true or (typeof(ownedByKey) == "table" and ownedByKey[passKey] == true)
		effectiveOwned[passKey] = owned
		if owned then
			ownedCount += 1
		end
	end
	local displayPass = MonetizationSpec.ResolveDisplayPass(effectiveOwned)
	return {
		OwnerGrant = ownerGrant == true,
		OwnedPassCount = ownedCount,
		TierKey = if displayPass then displayPass.Key else "NONE",
		TierDisplayName = if displayPass then displayPass.DisplayName else "",
		IsHighest = displayPass ~= nil and displayPass.Key == MonetizationSpec.OwnerHighestPassKey,
		EffectiveOwned = effectiveOwned,
	}
end

return MonetizationSpec
