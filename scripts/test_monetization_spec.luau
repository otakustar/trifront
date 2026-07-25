local MonetizationSpec = require("../src/shared/MonetizationSpec")

assert(MonetizationSpec.Version == 8, "monetization version mismatch")
assert(MonetizationSpec.ReceiptIngressPolicyVersion == 2, "receipt ingress policy version mismatch")
assert(MonetizationSpec.CatalogAuditPolicyVersion == 1, "catalog audit policy version mismatch")
assert(MonetizationSpec.OwnerGrantPolicyVersion == 1, "owner grant policy version mismatch")
assert(MonetizationSpec.CatalogAuditMaxAttempts == 3, "catalog audit retry count mismatch")
assert(MonetizationSpec.CatalogAuditRetrySeconds == 2, "catalog audit retry delay mismatch")
assert(MonetizationSpec.MaximumCatalogPages == 25, "catalog audit page cap mismatch")
assert(#MonetizationSpec.PassOrder == 2, "monetization pass count mismatch")
assert(#MonetizationSpec.ProductOrder == 3, "developer product count mismatch")
assert(MonetizationSpec.PassOrder[1] == "FRONTLINE_SUPPORTER", "supporter pass order mismatch")
assert(MonetizationSpec.PassOrder[2] == "COMMANDER_INSIGNIA", "commander pass order mismatch")
assert(#MonetizationSpec.OwnerUserIds == 1, "owner allowlist count mismatch")
assert(MonetizationSpec.IsOwnerUserId(MonetizationSpec.OwnerUserIds[1]), "configured owner rejected")
assert(not MonetizationSpec.IsOwnerUserId(42), "unknown user received owner grant")
assert(not (MonetizationSpec.IsOwnerUserId :: any)(0), "invalid owner user id accepted")
assert(select(1, MonetizationSpec.ValidateOwnerGrant()), "owner grant config rejected")
local catalogValid, catalogCode = MonetizationSpec.ValidateCosmeticCatalog()
assert(catalogValid and catalogCode == "OK", "cosmetic catalog validator rejected production catalog")
local productCatalogValid, productCatalogCode = MonetizationSpec.ValidateProductCatalog()
assert(productCatalogValid and productCatalogCode == "OK", "product catalog validator rejected production catalog")
assert(select(1, MonetizationSpec.ValidateCatalog()), "combined monetization catalog rejected")
assert(not MonetizationSpec.ValidateCosmeticCatalog(false), "false paid catalog fell back to production catalog")
assert(not MonetizationSpec.ValidateProductCatalog(false), "false product catalog fell back to production catalog")

local receiptIngressCases = {
	{ true, true, "DataStore", true, true, false, "RECEIPT_STUDIO_BLOCKED" },
	{ nil, true, "DataStore", true, true, false, "RECEIPT_STUDIO_BLOCKED" },
	{ false, false, "DataStore", true, true, false, "RECEIPT_ENVIRONMENT_BLOCKED" },
	{ false, nil, "DataStore", true, true, false, "RECEIPT_ENVIRONMENT_BLOCKED" },
	{ false, true, "Memory", true, true, false, "RECEIPT_PERSISTENCE_NOT_DURABLE" },
	{ false, true, "SessionOnly", true, true, false, "RECEIPT_PERSISTENCE_NOT_DURABLE" },
	{ false, true, nil, true, true, false, "RECEIPT_PERSISTENCE_NOT_DURABLE" },
	{ false, true, "DataStore", false, true, false, "RECEIPT_PERSISTENCE_NOT_DURABLE" },
	{ false, true, "DataStore", nil, true, false, "RECEIPT_PERSISTENCE_NOT_DURABLE" },
	{ false, true, "DataStore", true, false, false, "RECEIPT_CLOUD_UNVERIFIED" },
	{ false, true, "DataStore", true, nil, false, "RECEIPT_CLOUD_UNVERIFIED" },
	{ false, true, "DataStore", true, true, true, "RECEIPT_INGRESS_READY" },
}
for index, row in receiptIngressCases do
	local ready, code = (MonetizationSpec.ResolveReceiptIngress :: any)(row[1], row[2], row[3], row[4], row[5])
	assert(ready == row[6] and code == row[7], "receipt ingress policy mismatch at row " .. tostring(index))
end
local historicalReceiptReady, historicalReceiptCode = MonetizationSpec.ResolveReceiptIngress(
	false,
	true,
	"DataStore",
	true,
	true
)
assert(
	MonetizationSpec.ProductsEnabled == false
		and historicalReceiptReady
		and historicalReceiptCode == "RECEIPT_INGRESS_READY",
	"disabled sales catalog incorrectly blocked a durable historical receipt"
)

local catalogAuditCases = {
	{ false, false, true, false, 0, 2, 0, false, "CATALOG_AUDIT_UNCONFIGURED" },
	{ true, true, true, false, 0, 2, 0, false, "CATALOG_AUDIT_STUDIO_BLOCKED" },
	{ true, false, false, false, 0, 2, 0, false, "CATALOG_AUDIT_ENVIRONMENT_BLOCKED" },
	{ true, false, true, false, 0, 2, 0, false, "CATALOG_AUDIT_PENDING" },
	{ true, false, true, true, 1, 2, 1, false, "CATALOG_AUDIT_FAILED" },
	{ true, false, true, true, 2, 2, 0, true, "CATALOG_AUDIT_READY" },
	{ true, false, true, true, 1, 2, 0, false, "CATALOG_AUDIT_RESULT_INVALID" },
	{ true, false, true, true, 2, 0, 0, false, "CATALOG_AUDIT_RESULT_INVALID" },
	{ true, false, true, true, 0 / 0, 2, 0, false, "CATALOG_AUDIT_RESULT_INVALID" },
}
for index, row in catalogAuditCases do
	local ready, code = (MonetizationSpec.ResolveMarketplaceCatalogAudit :: any)(
		row[1],
		row[2],
		row[3],
		row[4],
		row[5],
		row[6],
		row[7]
	)
	assert(ready == row[8] and code == row[9], "catalog audit policy mismatch at row " .. tostring(index))
end

local validListing = {
	Name = "Field Credits",
	IsForSale = true,
	PriceInRobux = 10,
	Creator = { CreatorTargetId = 42 },
}
local listingValid, listingCode, listingPrice = MonetizationSpec.ValidateMarketplaceListing(validListing, 42)
assert(listingValid and listingCode == "LISTING_VERIFIED" and listingPrice == 10, "valid marketplace listing rejected")
assert(MonetizationSpec.ExtractMarketplaceCreatorId({ Creator = { Id = 43 } }) == 43,
	"legacy marketplace creator id was not extracted")
assert(MonetizationSpec.ExtractMarketplaceCreatorId({ Creator = { CreatorId = 44 } }) == 44,
	"alternate marketplace creator id was not extracted")
assert(MonetizationSpec.ExtractMarketplaceCreatorId({}) == nil, "missing marketplace creator was accepted")

local listingFailures = {
	{ false, 42, "LISTING_INFO_INVALID" },
	{ { Name = "", IsForSale = true, PriceInRobux = 10, Creator = { Id = 42 } }, 42, "LISTING_NAME_MISSING" },
	{ { Name = "X", IsForSale = false, PriceInRobux = 10, Creator = { Id = 42 } }, 42, "LISTING_NOT_FOR_SALE" },
	{ { Name = "X", IsForSale = true, PriceInRobux = 0, Creator = { Id = 42 } }, 42, "LISTING_PRICE_INVALID" },
	{ { Name = "X", IsForSale = true, PriceInRobux = 1.5, Creator = { Id = 42 } }, 42, "LISTING_PRICE_INVALID" },
	{ { Name = "X", IsForSale = true, PriceInRobux = 10 }, 42, "LISTING_CREATOR_MISSING" },
	{ { Name = "X", IsForSale = true, PriceInRobux = 10, Creator = { Id = 41 } }, 42, "LISTING_CREATOR_MISMATCH" },
	{ validListing, 0, "LISTING_CREATOR_EXPECTATION_INVALID" },
}
for index, row in listingFailures do
	local ready, code = (MonetizationSpec.ValidateMarketplaceListing :: any)(row[1], row[2])
	assert(not ready and code == row[3], "marketplace listing failure mismatch at row " .. tostring(index))
end

assert(MonetizationSpec.ExtractDeveloperProductId({ ProductId = 101 }) == 101,
	"developer product ProductId was not extracted")
assert(MonetizationSpec.ExtractDeveloperProductId({ DeveloperProductId = 102 }) == 102,
	"developer product alternate id was not extracted")
assert(MonetizationSpec.ExtractDeveloperProductId({ Id = 103 }) == 103,
	"developer product fallback id was not extracted")
assert(MonetizationSpec.ExtractDeveloperProductId({ ProductId = 0 }) == nil,
	"unconfigured developer product id was extracted")
assert(MonetizationSpec.ExtractDeveloperProductId(false) == nil, "invalid developer product row was extracted")

local function clone(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy: any = {}
	for key, nested in value do
		copy[key] = clone(nested)
	end
	return copy
end

local function catalogSnapshot(): any
	return {
		Enabled = MonetizationSpec.Enabled,
		ProductsEnabled = MonetizationSpec.ProductsEnabled,
		PassOrder = clone(MonetizationSpec.PassOrder),
		Passes = clone(MonetizationSpec.Passes),
		ProductOrder = clone(MonetizationSpec.ProductOrder),
		Products = clone(MonetizationSpec.Products),
	}
end

local hiddenField = catalogSnapshot()
hiddenField.Passes.FRONTLINE_SUPPORTER.DamageMultiplier = 2
assert(select(2, MonetizationSpec.ValidateCosmeticCatalog(hiddenField)) == "PASS_FIELD_FORBIDDEN", "unknown paid field accepted")
local gameplayImpact = catalogSnapshot()
gameplayImpact.Passes.FRONTLINE_SUPPORTER.GameplayImpact = "DAMAGE"
assert(select(2, MonetizationSpec.ValidateCosmeticCatalog(gameplayImpact)) == "PASS_GAMEPLAY_IMPACT", "paid gameplay impact accepted")
local enabledUnconfigured = catalogSnapshot()
enabledUnconfigured.Enabled = true
assert(select(2, MonetizationSpec.ValidateCosmeticCatalog(enabledUnconfigured)) == "ENABLED_PASS_ID_MISSING", "enabled unconfigured pass accepted")
local duplicatePriority = catalogSnapshot()
duplicatePriority.Passes.COMMANDER_INSIGNIA.DisplayPriority = 1
assert(select(2, MonetizationSpec.ValidateCosmeticCatalog(duplicatePriority)) == "PASS_PRIORITY_DUPLICATE", "duplicate priority accepted")
local hiddenPass = catalogSnapshot()
hiddenPass.Passes.HIDDEN = clone(hiddenPass.Passes.FRONTLINE_SUPPORTER)
hiddenPass.Passes.HIDDEN.Key = "HIDDEN"
assert(select(2, MonetizationSpec.ValidateCosmeticCatalog(hiddenPass)) == "PASS_NOT_ORDERED", "hidden pass accepted")
local oversizedPassIds = catalogSnapshot()
oversizedPassIds.Enabled = true
oversizedPassIds.Passes.FRONTLINE_SUPPORTER.PassId = 1e100
oversizedPassIds.Passes.COMMANDER_INSIGNIA.PassId = 2e100
assert(select(2, MonetizationSpec.ValidateCosmeticCatalog(oversizedPassIds)) == "PASS_ID_INVALID", "oversized pass ids accepted")

local hiddenProductField = catalogSnapshot()
hiddenProductField.Products.CREDITS_FIELD.Damage = 10
assert(select(2, MonetizationSpec.ValidateProductCatalog(hiddenProductField)) == "PRODUCT_FIELD_FORBIDDEN",
	"unknown product field accepted")
local invalidProductBenefit = catalogSnapshot()
invalidProductBenefit.Products.CREDITS_FIELD.GameplayImpact = "DAMAGE"
assert(select(2, MonetizationSpec.ValidateProductCatalog(invalidProductBenefit)) == "PRODUCT_BENEFIT_INVALID",
	"invalid product benefit accepted")
local enabledUnconfiguredProducts = catalogSnapshot()
enabledUnconfiguredProducts.ProductsEnabled = true
assert(select(2, MonetizationSpec.ValidateProductCatalog(enabledUnconfiguredProducts)) == "ENABLED_PRODUCT_ID_MISSING",
	"enabled unconfigured product accepted")
local duplicateProductPriority = catalogSnapshot()
duplicateProductPriority.Products.CREDITS_STRIKE.DisplayPriority = 1
assert(select(2, MonetizationSpec.ValidateProductCatalog(duplicateProductPriority)) == "PRODUCT_PRIORITY_DUPLICATE",
	"duplicate product priority accepted")
local unorderedCreditAmounts = catalogSnapshot()
unorderedCreditAmounts.Products.CREDITS_STRIKE.CreditAmount = 40
assert(select(2, MonetizationSpec.ValidateProductCatalog(unorderedCreditAmounts)) == "PRODUCT_CREDIT_ORDER_INVALID",
	"descending product credit amount accepted")
local oversizedCreditGrant = catalogSnapshot()
oversizedCreditGrant.Products.CREDITS_COMMAND.CreditAmount = MonetizationSpec.MaximumCreditGrant + 1
assert(select(2, MonetizationSpec.ValidateProductCatalog(oversizedCreditGrant)) == "PRODUCT_CREDIT_AMOUNT_INVALID",
	"oversized product credit grant accepted")
local hiddenProduct = catalogSnapshot()
hiddenProduct.Products.HIDDEN = clone(hiddenProduct.Products.CREDITS_FIELD)
hiddenProduct.Products.HIDDEN.Key = "HIDDEN"
assert(select(2, MonetizationSpec.ValidateProductCatalog(hiddenProduct)) == "PRODUCT_NOT_ORDERED",
	"hidden developer product accepted")

for _, value in { 0, -1, 1.5, "123", 0 / 0, math.huge, -math.huge } do
	assert(not (MonetizationSpec.IsValidPassId :: any)(value), "invalid pass id accepted")
	assert(not (MonetizationSpec.IsValidProductId :: any)(value), "invalid product id accepted")
end
assert(MonetizationSpec.IsValidPassId(1), "valid pass id rejected")
assert(MonetizationSpec.IsValidProductId(1), "valid product id rejected")
assert(MonetizationSpec.IsValidPassId(MonetizationSpec.MaximumSafeInteger), "maximum safe pass id rejected")
assert(not MonetizationSpec.IsValidPassId(MonetizationSpec.MaximumSafeInteger + 1), "unsafe integer pass id accepted")
assert(not MonetizationSpec.IsValidPassId(1e100), "oversized pass id accepted")

local forbiddenFields = {
	"Credits",
	"CreditMultiplier",
	"Damage",
	"Health",
	"WalkSpeed",
	"Ammo",
	"VehicleAccess",
	"SalaryMultiplier",
	"CaptureMultiplier",
	"CooldownReduction",
	"RespawnReduction",
}

local seenIds = {}
local seenPriorities = {}
for _, passKey in MonetizationSpec.PassOrder do
	local pass: any = assert(MonetizationSpec.Passes[passKey], "monetization pass definition missing")
	assert(pass.Key == passKey, "monetization pass key mismatch")
	assert(pass.BenefitKind == "COSMETIC", "paid pass must remain cosmetic")
	assert(pass.GameplayImpact == "NONE", "paid pass grants gameplay impact")
	assert(type(pass.BadgeText) == "string" and pass.BadgeText ~= "", "paid pass badge text missing")
	assert(type(pass.ThemeKey) == "string" and pass.ThemeKey ~= "", "paid pass theme key missing")
	assert(type(pass.DisplayPriority) == "number" and pass.DisplayPriority > 0, "paid pass priority invalid")
	assert(seenPriorities[pass.DisplayPriority] == nil, "duplicate paid pass priority")
	seenPriorities[pass.DisplayPriority] = passKey
	for _, field in forbiddenFields do
		assert(pass[field] == nil, "paid pass contains forbidden gameplay field " .. field)
	end
	if MonetizationSpec.IsValidPassId(pass.PassId) then
		assert(seenIds[pass.PassId] == nil, "duplicate configured pass id")
		seenIds[pass.PassId] = passKey
		assert(MonetizationSpec.ResolveByPassId(pass.PassId) == pass, "configured pass resolver mismatch")
	else
		assert(MonetizationSpec.ResolveByPassId(pass.PassId) == nil, "invalid pass id resolved")
	end
end

local total: any, configured: any = MonetizationSpec.CountConfigured()
assert(total == #MonetizationSpec.PassOrder, "configured count total mismatch")
assert(MonetizationSpec.Enabled ~= true or configured == total, "enabled monetization has missing pass ids")
local productTotal: any, productConfigured: any = MonetizationSpec.CountConfiguredProducts()
assert(productTotal == #MonetizationSpec.ProductOrder, "configured product total mismatch")
assert(productConfigured == 0 and MonetizationSpec.ProductsEnabled == false, "disabled product baseline mismatch")
assert(not MonetizationSpec.IsCosmeticCatalogReady(), "disabled cosmetic catalog reported ready")
assert(not MonetizationSpec.IsProductCatalogReady(), "disabled developer product catalog reported ready")

local configuredCatalog = catalogSnapshot()
configuredCatalog.Enabled = true
configuredCatalog.ProductsEnabled = true
for index, passKey in configuredCatalog.PassOrder do
	configuredCatalog.Passes[passKey].PassId = 10_000 + index
end
for index, productKey in configuredCatalog.ProductOrder do
	configuredCatalog.Products[productKey].ProductId = 20_000 + index
end
assert(MonetizationSpec.IsCosmeticCatalogReady(configuredCatalog), "valid configured cosmetic catalog did not report ready")
assert(MonetizationSpec.IsProductCatalogReady(configuredCatalog), "valid configured product catalog did not report ready")
assert(select(2, MonetizationSpec.CountConfigured(configuredCatalog)) == #configuredCatalog.PassOrder,
	"configured cosmetic count rejected")
assert(select(2, MonetizationSpec.CountConfiguredProducts(configuredCatalog)) == #configuredCatalog.ProductOrder,
	"configured product count rejected")
configuredCatalog.Products.CREDITS_COMMAND.ProductId = configuredCatalog.Products.CREDITS_STRIKE.ProductId
assert(not MonetizationSpec.IsProductCatalogReady(configuredCatalog), "duplicate product id reported ready")
assert(select(1, MonetizationSpec.CountConfiguredProducts(false)) == 0, "invalid product catalog count was nonzero")

local previousCreditAmount = 0
local productPriorities = {}
for _, productKey in MonetizationSpec.ProductOrder do
	local product: any = assert(MonetizationSpec.Products[productKey], "developer product missing")
	assert(product.Key == productKey, "developer product key mismatch")
	assert(product.BenefitKind == "CONSUMABLE" and product.GameplayImpact == "CREDITS",
		"developer product benefit mismatch")
	assert(product.CreditAmount > previousCreditAmount and product.CreditAmount <= MonetizationSpec.MaximumCreditGrant,
		"developer product Credits ordering mismatch")
	assert(not productPriorities[product.DisplayPriority], "duplicate developer product priority")
	productPriorities[product.DisplayPriority] = true
	previousCreditAmount = product.CreditAmount
	assert(MonetizationSpec.ResolveProductByProductId(product.ProductId) == nil,
		"unconfigured developer product id resolved")
end

assert((MonetizationSpec.ResolveDisplayPass :: any)(nil) == nil, "invalid ownership table resolved")
assert(MonetizationSpec.ResolveDisplayPass({}) == nil, "empty ownership table resolved")
assert(
	MonetizationSpec.ResolveDisplayPass({ FRONTLINE_SUPPORTER = true }) == MonetizationSpec.Passes.FRONTLINE_SUPPORTER,
	"supporter display pass mismatch"
)
assert(
	MonetizationSpec.ResolveDisplayPass({ COMMANDER_INSIGNIA = true }) == MonetizationSpec.Passes.COMMANDER_INSIGNIA,
	"commander display pass mismatch"
)
assert(
	MonetizationSpec.ResolveDisplayPass({ FRONTLINE_SUPPORTER = true, COMMANDER_INSIGNIA = true })
		== MonetizationSpec.Passes.COMMANDER_INSIGNIA,
	"highest priority display pass mismatch"
)
local ownerMembership = MonetizationSpec.ResolveMembership({}, true)
assert(ownerMembership.OwnerGrant == true, "owner membership grant missing")
assert(ownerMembership.OwnedPassCount == #MonetizationSpec.PassOrder, "owner did not receive all passes")
assert(ownerMembership.TierKey == "COMMANDER_INSIGNIA", "owner highest membership tier mismatch")
assert(ownerMembership.IsHighest == true, "owner highest membership flag missing")
assert(ownerMembership.EffectiveOwned.FRONTLINE_SUPPORTER == true, "owner supporter entitlement missing")
assert(ownerMembership.EffectiveOwned.COMMANDER_INSIGNIA == true, "owner commander entitlement missing")
local freeMembership = MonetizationSpec.ResolveMembership({}, false)
assert(freeMembership.TierKey == "NONE" and freeMembership.IsHighest == false,
	"free player received premium membership")

local firstProduct: any = assert(MonetizationSpec.Products[MonetizationSpec.ProductOrder[1]])
local lastProduct: any = assert(MonetizationSpec.Products[MonetizationSpec.ProductOrder[#MonetizationSpec.ProductOrder]])
local displayPass: any = assert(MonetizationSpec.ResolveDisplayPass({
	FRONTLINE_SUPPORTER = true,
	COMMANDER_INSIGNIA = true,
}))
print(string.format(
	"MONETIZATION_SPEC_OK version=%d receipt_policy=%d audit_policy=%d owner_policy=%d receipt_cases=%d audit_cases=%d passes=%d/%d products=%d/%d credits=%d-%d display=%s impact=%s",
	(MonetizationSpec.Version :: any),
	(MonetizationSpec.ReceiptIngressPolicyVersion :: any),
	(MonetizationSpec.CatalogAuditPolicyVersion :: any),
	(MonetizationSpec.OwnerGrantPolicyVersion :: any),
	#receiptIngressCases,
	#catalogAuditCases,
	(total :: any),
	(configured :: any),
	(productTotal :: any),
	(productConfigured :: any),
	firstProduct.CreditAmount,
	lastProduct.CreditAmount,
	displayPass.Key,
	tostring(MonetizationSpec.Passes.FRONTLINE_SUPPORTER.GameplayImpact)
))
