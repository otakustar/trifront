local Spec = require("../src/shared/PersistenceHealthSpec")

assert(Spec.Version == 1, "persistence health version mismatch")
assert(Spec.PolicyVersion == 1, "persistence health policy version mismatch")
assert(Spec.MaximumDataStoreKeyLength == 50, "data store key limit mismatch")
assert(Spec.DefaultProbeKeyPrefix == "_health:", "default probe prefix mismatch")

assert(select(1, Spec.ValidateProbeKeyPrefix("_health:")), "valid probe prefix rejected")
for _, prefix in { "", "health key:", string.rep("x", 25), false } do
	assert(not select(1, (Spec.ValidateProbeKeyPrefix :: any)(prefix)), "invalid probe prefix accepted")
end

local probeKey, probeCode = Spec.BuildProbeKey("_health:", 123, 456)
assert(probeKey == "_health:123:456" and probeCode == "OK", "probe key mismatch")
assert(select(2, Spec.BuildProbeKey("_health:", 0, 456)) == "PROBE_IDENTITY_INVALID",
	"invalid universe accepted")
assert(select(2, Spec.BuildProbeKey("_health:", 123, 0 / 0)) == "PROBE_IDENTITY_INVALID",
	"invalid place accepted")
assert(
	select(2, Spec.BuildProbeKey(string.rep("x", 20), 9007199254740991, 9007199254740991))
		== "PROBE_KEY_TOO_LONG",
	"oversized probe key accepted"
)

local cases = {
	{ true, true, true, "DataStore", "MemoryStore", true, true, true, false, "PERSISTENCE_CLOUD_STUDIO_BLOCKED" },
	{ nil, true, true, "DataStore", "MemoryStore", true, true, true, false, "PERSISTENCE_CLOUD_STUDIO_BLOCKED" },
	{ false, false, true, "DataStore", "MemoryStore", true, true, true, false, "PERSISTENCE_CLOUD_ENVIRONMENT_BLOCKED" },
	{ false, true, false, "DataStore", "MemoryStore", true, true, true, false, "PERSISTENCE_CLOUD_SERVICE_STOPPED" },
	{ false, true, true, "Memory", "MemoryStore", true, true, true, false, "PERSISTENCE_CLOUD_MODE_INVALID" },
	{ false, true, true, "DataStore", "Memory", true, true, true, false, "PERSISTENCE_CLOUD_MODE_INVALID" },
	{ false, true, true, "DataStore", "MemoryStore", false, true, true, false, "PERSISTENCE_CLOUD_LOCK_UNVERIFIED" },
	{ false, true, true, "DataStore", "MemoryStore", true, false, true, false, "PERSISTENCE_CLOUD_READ_UNVERIFIED" },
	{ false, true, true, "DataStore", "MemoryStore", true, true, false, false, "PERSISTENCE_CLOUD_WRITE_UNVERIFIED" },
	{ false, true, true, "DataStore", "MemoryStore", true, true, true, true, "PERSISTENCE_CLOUD_READY" },
}
for index, row in cases do
	local result = (Spec.Resolve :: any)(row[1], row[2], row[3], row[4], row[5], row[6], row[7], row[8])
	assert(result.Ready == row[9] and result.Code == row[10], "health resolution mismatch at row " .. tostring(index))
end

print(string.format(
	"PERSISTENCE_HEALTH_SPEC_OK version=%d policy=%d cases=%d key=%s",
	Spec.Version,
	Spec.PolicyVersion,
	#cases,
	probeKey
))
