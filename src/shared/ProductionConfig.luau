--!strict

-- Replace the zero values only after the Roblox experience and Marketplace
-- items exist. Keep each matching enable flag false while staging IDs.
local ProductionConfig = {
	Version = 1,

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

local MAXIMUM_SAFE_INTEGER = 9007199254740991
local PASS_KEYS = { "FRONTLINE_SUPPORTER", "COMMANDER_INSIGNIA" }
local PRODUCT_KEYS = { "CREDITS_FIELD", "CREDITS_STRIKE", "CREDITS_COMMAND" }

local function isNonNegativeSafeInteger(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value >= 0
		and value <= MAXIMUM_SAFE_INTEGER
		and value == math.floor(value)
end

local function validateIdMap(source: unknown, keys: { string }, enabled: boolean, prefix: string): (boolean, string)
	if typeof(source) ~= "table" then
		return false, prefix .. "_MAP_INVALID"
	end
	local expected = {}
	local seenIds = {}
	for _, key in keys do
		expected[key] = true
		local id = source[key]
		if not isNonNegativeSafeInteger(id) then
			return false, prefix .. "_ID_INVALID"
		end
		if enabled and id == 0 then
			return false, prefix .. "_ID_MISSING"
		end
		if id > 0 then
			if seenIds[id] then
				return false, prefix .. "_ID_DUPLICATE"
			end
			seenIds[id] = true
		end
	end
	for key in pairs(source) do
		if not expected[key] then
			return false, prefix .. "_KEY_UNKNOWN"
		end
	end
	return true, "OK"
end

local function validatePlaceIds(source: unknown): (boolean, string)
	if typeof(source) ~= "table" then
		return false, "PLACE_ALLOWLIST_INVALID"
	end
	local seen = {}
	local count = 0
	for index, placeId in source do
		count += 1
		if typeof(index) ~= "number"
			or index < 1
			or index ~= math.floor(index)
			or not isNonNegativeSafeInteger(placeId)
			or placeId == 0
			or seen[placeId]
		then
			return false, "PLACE_ALLOWLIST_INVALID"
		end
		seen[placeId] = true
	end
	if count ~= #source then
		return false, "PLACE_ALLOWLIST_INVALID"
	end
	return true, "OK"
end

local function isValidStoreName(value: unknown): boolean
	return typeof(value) == "string"
		and #value > 0
		and #value <= 128
		and string.find(value, "%c") == nil
end

function ProductionConfig.Validate(config: any?): (boolean, string)
	local source = if config == nil then ProductionConfig else config
	if typeof(source) ~= "table" or source.Version ~= ProductionConfig.Version then
		return false, "VERSION_INVALID"
	end
	if typeof(source.EnvironmentEnabled) ~= "boolean"
		or typeof(source.GamePassesEnabled) ~= "boolean"
		or typeof(source.DeveloperProductsEnabled) ~= "boolean"
	then
		return false, "ENABLE_FLAG_INVALID"
	end
	if not isNonNegativeSafeInteger(source.ExpectedUniverseId) then
		return false, "UNIVERSE_ID_INVALID"
	end
	local placesValid, placesCode = validatePlaceIds(source.AllowedPlaceIds)
	if not placesValid then
		return false, placesCode
	end
	if source.EnvironmentEnabled then
		if source.ExpectedUniverseId == 0 then
			return false, "UNIVERSE_ID_MISSING"
		end
		if #source.AllowedPlaceIds == 0 then
			return false, "PLACE_ALLOWLIST_EMPTY"
		end
	end
	local passesValid, passesCode =
		validateIdMap(source.PassIds, PASS_KEYS, source.GamePassesEnabled, "PASS")
	if not passesValid then
		return false, passesCode
	end
	local productsValid, productsCode =
		validateIdMap(source.ProductIds, PRODUCT_KEYS, source.DeveloperProductsEnabled, "PRODUCT")
	if not productsValid then
		return false, productsCode
	end
	if not isValidStoreName(source.DataStoreName) then
		return false, "DATA_STORE_NAME_INVALID"
	end
	if not isValidStoreName(source.SessionLockMapName) then
		return false, "SESSION_LOCK_MAP_NAME_INVALID"
	end
	if source.DataStoreName == source.SessionLockMapName then
		return false, "PERSISTENCE_NAMES_COLLIDE"
	end
	return true, "OK"
end

function ProductionConfig.ApplyMonetization(spec: any, config: any?): (boolean, string)
	local source = if config == nil then ProductionConfig else config
	local configValid, configCode = ProductionConfig.Validate(source)
	if not configValid then
		return false, configCode
	end
	if typeof(spec) ~= "table"
		or typeof(spec.Passes) ~= "table"
		or typeof(spec.Products) ~= "table"
		or typeof(spec.ValidateCatalog) ~= "function"
	then
		return false, "MONETIZATION_SPEC_INVALID"
	end
	for _, key in PASS_KEYS do
		if typeof(spec.Passes[key]) ~= "table" then
			return false, "MONETIZATION_PASS_MISSING"
		end
	end
	for _, key in PRODUCT_KEYS do
		if typeof(spec.Products[key]) ~= "table" then
			return false, "MONETIZATION_PRODUCT_MISSING"
		end
	end

	local previousEnabled = spec.Enabled
	local previousProductsEnabled = spec.ProductsEnabled
	local previousPassIds = {}
	local previousProductIds = {}
	for _, key in PASS_KEYS do
		previousPassIds[key] = spec.Passes[key].PassId
		spec.Passes[key].PassId = source.PassIds[key]
	end
	for _, key in PRODUCT_KEYS do
		previousProductIds[key] = spec.Products[key].ProductId
		spec.Products[key].ProductId = source.ProductIds[key]
	end
	spec.Enabled = source.GamePassesEnabled
	spec.ProductsEnabled = source.DeveloperProductsEnabled

	local catalogValid, catalogCode = spec.ValidateCatalog(spec)
	if catalogValid then
		return true, "OK"
	end
	spec.Enabled = previousEnabled
	spec.ProductsEnabled = previousProductsEnabled
	for _, key in PASS_KEYS do
		spec.Passes[key].PassId = previousPassIds[key]
	end
	for _, key in PRODUCT_KEYS do
		spec.Products[key].ProductId = previousProductIds[key]
	end
	return false, catalogCode
end

function ProductionConfig.ResolveEnvironment(config: any?): (number, { number })
	local source = if config == nil then ProductionConfig else config
	if source.EnvironmentEnabled ~= true then
		return 0, {}
	end
	local allowedPlaceIds = {}
	for _, placeId in source.AllowedPlaceIds do
		table.insert(allowedPlaceIds, placeId)
	end
	return source.ExpectedUniverseId, allowedPlaceIds
end

return ProductionConfig
