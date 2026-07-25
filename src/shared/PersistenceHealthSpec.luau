--!strict

export type Resolution = {
	Ready: boolean,
	Code: string,
}

local PersistenceHealthSpec = {
	Version = 1,
	PolicyVersion = 1,
	MaximumDataStoreKeyLength = 50,
	MaximumProbeKeyPrefixLength = 24,
	DefaultProbeKeyPrefix = "_health:",
}

local function isPositiveInteger(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > 0
		and value < math.huge
		and value == math.floor(value)
end

function PersistenceHealthSpec.ValidateProbeKeyPrefix(value: unknown): (boolean, string)
	if typeof(value) ~= "string"
		or value == ""
		or #value > PersistenceHealthSpec.MaximumProbeKeyPrefixLength
		or string.find(value, "[^%w_:%-]") ~= nil
	then
		return false, "PROBE_KEY_PREFIX_INVALID"
	end
	return true, "OK"
end

function PersistenceHealthSpec.BuildProbeKey(
	prefix: unknown,
	universeId: unknown,
	placeId: unknown
): (string?, string)
	local prefixValid, prefixCode = PersistenceHealthSpec.ValidateProbeKeyPrefix(prefix)
	if not prefixValid then
		return nil, prefixCode
	end
	if not isPositiveInteger(universeId) or not isPositiveInteger(placeId) then
		return nil, "PROBE_IDENTITY_INVALID"
	end
	local key = (prefix :: string) .. tostring(universeId) .. ":" .. tostring(placeId)
	if #key > PersistenceHealthSpec.MaximumDataStoreKeyLength then
		return nil, "PROBE_KEY_TOO_LONG"
	end
	return key, "OK"
end

function PersistenceHealthSpec.Resolve(
	isStudio: unknown,
	environmentReady: unknown,
	serviceRunning: unknown,
	persistenceMode: unknown,
	lockMode: unknown,
	lockVerified: unknown,
	readVerified: unknown,
	writeVerified: unknown
): Resolution
	if isStudio ~= false then
		return {
			Ready = false,
			Code = "PERSISTENCE_CLOUD_STUDIO_BLOCKED",
		}
	end
	if environmentReady ~= true then
		return {
			Ready = false,
			Code = "PERSISTENCE_CLOUD_ENVIRONMENT_BLOCKED",
		}
	end
	if serviceRunning ~= true then
		return {
			Ready = false,
			Code = "PERSISTENCE_CLOUD_SERVICE_STOPPED",
		}
	end
	if persistenceMode ~= "DataStore" or lockMode ~= "MemoryStore" then
		return {
			Ready = false,
			Code = "PERSISTENCE_CLOUD_MODE_INVALID",
		}
	end
	if lockVerified ~= true then
		return {
			Ready = false,
			Code = "PERSISTENCE_CLOUD_LOCK_UNVERIFIED",
		}
	end
	if readVerified ~= true then
		return {
			Ready = false,
			Code = "PERSISTENCE_CLOUD_READ_UNVERIFIED",
		}
	end
	if writeVerified ~= true then
		return {
			Ready = false,
			Code = "PERSISTENCE_CLOUD_WRITE_UNVERIFIED",
		}
	end
	return {
		Ready = true,
		Code = "PERSISTENCE_CLOUD_READY",
	}
end

return PersistenceHealthSpec
