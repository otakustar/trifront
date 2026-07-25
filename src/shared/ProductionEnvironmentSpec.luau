--!strict

export type Resolution = {
	Code: string,
	Ready: boolean,
	UniverseId: number,
	PlaceId: number,
}

local ProductionEnvironmentSpec = {
	Version = 1,
	UnconfiguredUniverseId = 0,
}

local function isPositiveInteger(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > 0
		and value < math.huge
		and value == math.floor(value)
end

function ProductionEnvironmentSpec.Validate(expectedUniverseId: unknown, allowedPlaceIds: unknown): (boolean, string)
	if typeof(expectedUniverseId) ~= "number"
		or expectedUniverseId < 0
		or expectedUniverseId ~= math.floor(expectedUniverseId)
	then
		return false, "UNIVERSE_ID_INVALID"
	end
	if typeof(allowedPlaceIds) ~= "table" then
		return false, "PLACE_ALLOWLIST_INVALID"
	end
	local seen = {}
	for index, placeId in allowedPlaceIds do
		if typeof(index) ~= "number"
			or index < 1
			or index ~= math.floor(index)
			or not isPositiveInteger(placeId)
			or seen[placeId :: number]
		then
			return false, "PLACE_ALLOWLIST_INVALID"
		end
		seen[placeId :: number] = true
	end
	if expectedUniverseId == 0 then
		return true, "UNCONFIGURED"
	end
	if #allowedPlaceIds == 0 then
		return false, "PLACE_ALLOWLIST_EMPTY"
	end
	return true, "OK"
end

function ProductionEnvironmentSpec.Resolve(
	universeId: unknown,
	placeId: unknown,
	expectedUniverseId: unknown,
	allowedPlaceIds: unknown
): Resolution
	local resolvedUniverseId = if isPositiveInteger(universeId) then universeId :: number else 0
	local resolvedPlaceId = if isPositiveInteger(placeId) then placeId :: number else 0
	local configValid, configCode = ProductionEnvironmentSpec.Validate(expectedUniverseId, allowedPlaceIds)
	if not configValid then
		return {
			Code = configCode,
			Ready = false,
			UniverseId = resolvedUniverseId,
			PlaceId = resolvedPlaceId,
		}
	end
	local expected = expectedUniverseId :: number
	if expected == 0 then
		return {
			Code = "UNCONFIGURED",
			Ready = false,
			UniverseId = resolvedUniverseId,
			PlaceId = resolvedPlaceId,
		}
	end
	if resolvedUniverseId ~= expected then
		return {
			Code = "UNIVERSE_MISMATCH",
			Ready = false,
			UniverseId = resolvedUniverseId,
			PlaceId = resolvedPlaceId,
		}
	end
	local placeAllowed = false
	for _, allowedPlaceId in allowedPlaceIds :: { number } do
		if allowedPlaceId == resolvedPlaceId then
			placeAllowed = true
			break
		end
	end
	if not placeAllowed then
		return {
			Code = "PLACE_MISMATCH",
			Ready = false,
			UniverseId = resolvedUniverseId,
			PlaceId = resolvedPlaceId,
		}
	end
	return {
		Code = "READY",
		Ready = true,
		UniverseId = resolvedUniverseId,
		PlaceId = resolvedPlaceId,
	}
end

return ProductionEnvironmentSpec
