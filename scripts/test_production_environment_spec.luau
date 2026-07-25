local Spec = require("../src/shared/ProductionEnvironmentSpec")

assert(Spec.Version == 1, "production environment version mismatch")
assert(select(1, Spec.Validate(0, {})), "default unconfigured environment rejected")
assert(select(2, Spec.Validate(0, {})) == "UNCONFIGURED", "default environment code mismatch")

local unconfigured = Spec.Resolve(123, 456, 0, {})
assert(not unconfigured.Ready and unconfigured.Code == "UNCONFIGURED", "unconfigured environment became live")

local badUniverse = Spec.Resolve(123, 456, 999, { 456 })
assert(not badUniverse.Ready and badUniverse.Code == "UNIVERSE_MISMATCH", "wrong universe was accepted")

local badPlace = Spec.Resolve(999, 456, 999, { 789 })
assert(not badPlace.Ready and badPlace.Code == "PLACE_MISMATCH", "wrong place was accepted")

local ready = Spec.Resolve(999, 456, 999, { 123, 456 })
assert(ready.Ready and ready.Code == "READY", "exact production environment was rejected")

assert(not select(1, Spec.Validate(999, {})), "empty place allowlist was accepted")
assert(select(2, Spec.Validate(999, {})) == "PLACE_ALLOWLIST_EMPTY", "empty allowlist code mismatch")
assert(not select(1, Spec.Validate(999, { 456, 456 })), "duplicate place allowlist was accepted")
assert(select(2, Spec.Validate(999, { 0 })) == "PLACE_ALLOWLIST_INVALID", "invalid place id was accepted")
assert(not Spec.Resolve(999, 456, "999", { 456 }).Ready, "non-numeric universe was accepted")

print("PRODUCTION_ENVIRONMENT_SPEC_OK version=1 default=fail_closed mismatch=fail_closed exact=ready")
