local ProductionConfig = require("../src/shared/ProductionConfig")
local MonetizationSpec = require("../src/shared/MonetizationSpec")

local function makeConfig()
	return {
		Version = ProductionConfig.Version,
		EnvironmentEnabled = false,
		ExpectedUniverseId = 0,
		AllowedPlaceIds = {},
		GamePassesEnabled = false,
		DeveloperProductsEnabled = false,
		PassIds = {
			FRONTLINE_SUPPORTER = 0,
			COMMANDER_INSIGNIA = 0,
		},
		ProductIds = {
			CREDITS_FIELD = 0,
			CREDITS_STRIKE = 0,
			CREDITS_COMMAND = 0,
		},
		DataStoreName = "TriFrontPlayerProfiles_v1",
		SessionLockMapName = "TriFrontProfileSessionLocks_v1",
	}
end

assert(ProductionConfig.Version == 1, "production config version mismatch")
local defaultValid, defaultCode = ProductionConfig.Validate()
assert(defaultValid and defaultCode == "OK", "default production config rejected")
local defaultUniverseId, defaultPlaceIds = ProductionConfig.ResolveEnvironment()
assert(defaultUniverseId == 0 and #defaultPlaceIds == 0, "disabled environment did not fail closed")

local staged = makeConfig()
staged.ExpectedUniverseId = 101
staged.AllowedPlaceIds = { 201 }
staged.PassIds.FRONTLINE_SUPPORTER = 301
staged.ProductIds.CREDITS_FIELD = 401
assert(select(1, ProductionConfig.Validate(staged)), "disabled staged identifiers were rejected")
local stagedUniverseId, stagedPlaceIds = ProductionConfig.ResolveEnvironment(staged)
assert(stagedUniverseId == 0 and #stagedPlaceIds == 0, "staged environment became live before enable")

local missingPass = makeConfig()
missingPass.GamePassesEnabled = true
assert(
	not select(1, ProductionConfig.Validate(missingPass))
		and select(2, ProductionConfig.Validate(missingPass)) == "PASS_ID_MISSING",
	"enabled pass catalog accepted missing identifiers"
)

local duplicateProduct = makeConfig()
duplicateProduct.ProductIds.CREDITS_FIELD = 401
duplicateProduct.ProductIds.CREDITS_STRIKE = 401
assert(
	not select(1, ProductionConfig.Validate(duplicateProduct))
		and select(2, ProductionConfig.Validate(duplicateProduct)) == "PRODUCT_ID_DUPLICATE",
	"duplicate developer product identifiers were accepted"
)

local live = makeConfig()
live.EnvironmentEnabled = true
live.ExpectedUniverseId = 101
live.AllowedPlaceIds = { 201, 202 }
live.GamePassesEnabled = true
live.DeveloperProductsEnabled = true
live.PassIds.FRONTLINE_SUPPORTER = 301
live.PassIds.COMMANDER_INSIGNIA = 302
live.ProductIds.CREDITS_FIELD = 401
live.ProductIds.CREDITS_STRIKE = 402
live.ProductIds.CREDITS_COMMAND = 403
assert(select(1, ProductionConfig.Validate(live)), "complete production config rejected")
local liveUniverseId, livePlaceIds = ProductionConfig.ResolveEnvironment(live)
assert(liveUniverseId == 101 and #livePlaceIds == 2 and livePlaceIds[2] == 202,
	"enabled environment resolution mismatch")

local applied, applyCode = ProductionConfig.ApplyMonetization(MonetizationSpec, live)
assert(applied and applyCode == "OK", "valid monetization identifiers were not applied")
assert(MonetizationSpec.Enabled and MonetizationSpec.ProductsEnabled, "monetization flags were not applied")
assert(MonetizationSpec.IsCosmeticCatalogReady(), "configured cosmetic catalog not ready")
assert(MonetizationSpec.IsProductCatalogReady(), "configured developer product catalog not ready")
assert(MonetizationSpec.ResolveByPassId(302) == MonetizationSpec.Passes.COMMANDER_INSIGNIA,
	"configured pass id did not resolve through runtime module")
assert(MonetizationSpec.ResolveProductByProductId(403) == MonetizationSpec.Products.CREDITS_COMMAND,
	"configured product id did not resolve through runtime module")

print("PRODUCTION_CONFIG_OK version=1 default=fail_closed staged=disabled live=validated runtime_ids=resolved")
