local Spec = require("../src/shared/RemoteGuardSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

check(Spec.Version == 2, "remote guard version mismatch")
check(Spec.Mode == "THROTTLE_ONLY", "remote guard mode mismatch")
check(Spec.TelemetryFlushSeconds > 0 and Spec.TelemetryFlushSeconds <= 0.5, "telemetry flush budget mismatch")
check(Spec.AggregatePolicy.Rate == 48, "aggregate rate mismatch")
check(Spec.AggregatePolicy.Burst == 32, "aggregate burst mismatch")
check(Spec.AggregatePolicy.Rate >= Spec.AggregatePolicy.ExpectedMaxRate * 1.5, "aggregate margin too small")

local policyCount, ingressCount = Spec.CountPolicies()
check(policyCount == 14, "remote guard policy count mismatch")
check(ingressCount == 13, "remote guard ingress count mismatch")

local seenIngress = {}
for _, ingressId in Spec.IngressOrder do
	check(not seenIngress[ingressId], "duplicate ingress: " .. ingressId)
	check(Spec.ResolvePolicy(ingressId) ~= nil, "ingress policy missing: " .. ingressId)
	seenIngress[ingressId] = true
end
check(not seenIngress.ReviveCancel, "revive cancel exposed as a physical ingress")

local seen = {}
for _, policyId in Spec.PolicyOrder do
	local policy = Spec.ResolvePolicy(policyId)
	check(policy ~= nil, "policy missing: " .. policyId)
	assert(policy)
	check(not seen[policyId], "duplicate policy: " .. policyId)
	check(policy.Rate >= policy.ExpectedMaxRate * 1.15, "policy lacks normal-input margin: " .. policyId)
	check(policy.Burst >= 3 and policy.Burst <= 8, "policy burst outside bounded range: " .. policyId)
	seen[policyId] = true
end
check(seen.ReviveCancel == true, "independent revive cancel budget missing")
check(seen.VehicleAbility == true, "vehicle ability ingress budget missing")
check(seen.MovementStateRequest == true, "movement ingress budget missing")
check(Spec.ResolvePolicy("UNKNOWN") == nil, "unknown policy accepted")

local firePolicy = Spec.ResolvePolicy("FireWeapon")
assert(firePolicy)
local fireBucket = Spec.NewBucket("FireWeapon", 100)
assert(fireBucket)
for _ = 1, firePolicy.Burst do
	local allowed, retryAfter = Spec.Consume("FireWeapon", fireBucket, 100)
	check(allowed and retryAfter == 0, "initial fire burst rejected")
end
local burstAllowed, burstRetry = Spec.Consume("FireWeapon", fireBucket, 100)
check(not burstAllowed, "fire burst overflow accepted")
check(math.abs(burstRetry - 1 / firePolicy.Rate) < 0.0001, "fire retry interval mismatch")

local refilled, refillRetry = Spec.Consume("FireWeapon", fireBucket, 100 + 1 / firePolicy.Rate)
check(refilled and refillRetry == 0, "single token refill failed")
local backwardsAllowed = Spec.Consume("FireWeapon", fireBucket, 90)
check(not backwardsAllowed, "backwards clock refilled bucket")

local aimPolicy = Spec.ResolvePolicy("VehicleAim")
assert(aimPolicy)
local aimBucket = Spec.NewBucket("VehicleAim", 10)
assert(aimBucket)
Spec.Consume("VehicleAim", aimBucket, 10)
Spec.Consume("VehicleAim", aimBucket, 20)
check(math.abs(aimBucket.Tokens - (aimPolicy.Burst - 1)) < 0.0001, "vehicle aim refill did not cap at burst")

check(Spec.NewBucket("UNKNOWN", 0) == nil, "unknown bucket created")
check(Spec.NewBucket("FireWeapon", 0 / 0) == nil, "NaN bucket time accepted")
local invalidAllowed, invalidRetry = Spec.Consume("UNKNOWN", nil, 0)
check(not invalidAllowed and invalidRetry > 0, "invalid consume failed open")

local aggregateBuckets = {}
for _, policyId in Spec.IngressOrder do
	local bucket = Spec.NewBucket(policyId, 200)
	assert(bucket)
	aggregateBuckets[policyId] = bucket
end
local aggregateBucket = Spec.NewAggregateBucket(200)
assert(aggregateBucket)
local aggregateAllowed = 0
local aggregateRejected = 0
for _ = 1, 3 do
	for _, policyId in Spec.IngressOrder do
		local allowed, retryAfter, scope = Spec.ConsumeRequest(
			policyId,
			aggregateBuckets[policyId],
			aggregateBucket,
			200
		)
		if allowed then
			aggregateAllowed += 1
			check(retryAfter == 0 and scope == "ALLOW", "aggregate allow decision mismatch")
		else
			aggregateRejected += 1
			check(retryAfter > 0 and scope == "AGGREGATE", "cross-policy overflow used wrong scope")
		end
	end
end
check(aggregateAllowed == Spec.AggregatePolicy.Burst, "aggregate burst allowance mismatch")
check(aggregateRejected == #Spec.IngressOrder * 3 - Spec.AggregatePolicy.Burst, "aggregate rejection count mismatch")
check(aggregateBucket.Tokens == 0, "aggregate bucket did not drain exactly")

local aggregateRefillAllowed, aggregateRefillRetry, aggregateRefillScope = Spec.ConsumeRequest(
	"FireWeapon",
	aggregateBuckets.FireWeapon,
	aggregateBucket,
	200 + 1 / Spec.AggregatePolicy.Rate
)
check(
	aggregateRefillAllowed and aggregateRefillRetry == 0 and aggregateRefillScope == "ALLOW",
	"aggregate single-token recovery failed"
)

local policyLimitedBucket = Spec.NewBucket("FireWeapon", 300)
local policyAggregateBucket = Spec.NewAggregateBucket(300)
assert(policyLimitedBucket and policyAggregateBucket)
for _ = 1, Spec.Policies.FireWeapon.Burst do
	local allowed = Spec.ConsumeRequest("FireWeapon", policyLimitedBucket, policyAggregateBucket, 300)
	check(allowed, "policy setup burst rejected")
end
local aggregateTokensBeforePolicyReject = policyAggregateBucket.Tokens
local policyAllowed, policyRetry, policyScope =
	Spec.ConsumeRequest("FireWeapon", policyLimitedBucket, policyAggregateBucket, 300)
check(not policyAllowed and policyRetry > 0 and policyScope == "POLICY", "policy overflow used wrong scope")
check(
	policyAggregateBucket.Tokens == aggregateTokensBeforePolicyReject,
	"policy rejection consumed aggregate capacity"
)

local aggregateLimitedBucket = Spec.NewAggregateBucket(400)
local aggregateLimitedPolicyBucket = Spec.NewBucket("FireWeapon", 400)
assert(aggregateLimitedBucket and aggregateLimitedPolicyBucket)
aggregateLimitedBucket.Tokens = 0
local policyTokensBeforeAggregateReject = aggregateLimitedPolicyBucket.Tokens
local aggregateLimitAllowed, aggregateLimitRetry, aggregateLimitScope =
	Spec.ConsumeRequest("FireWeapon", aggregateLimitedPolicyBucket, aggregateLimitedBucket, 400)
check(
	not aggregateLimitAllowed and aggregateLimitRetry > 0 and aggregateLimitScope == "AGGREGATE",
	"aggregate overflow failed open"
)
check(
	aggregateLimitedPolicyBucket.Tokens == policyTokensBeforeAggregateReject,
	"aggregate rejection consumed policy capacity"
)

local invalidAggregateAllowed, invalidAggregateRetry, invalidAggregateScope =
	Spec.ConsumeRequest("FireWeapon", Spec.NewBucket("FireWeapon", 0), nil, 0)
check(
	not invalidAggregateAllowed and invalidAggregateRetry > 0 and invalidAggregateScope == "INVALID",
	"invalid aggregate request failed open"
)

print(string.format(
	"REMOTE_GUARD_SPEC_OK cases=%d version=%d policies=%d ingress=%d max_rate=%d max_burst=%d aggregate=%d/%d rejected=%d",
	cases,
	Spec.Version,
	policyCount,
	ingressCount,
	Spec.Policies.VehicleAim.Rate,
	Spec.Policies.VehicleAim.Burst,
	Spec.AggregatePolicy.Rate,
	Spec.AggregatePolicy.Burst,
	aggregateRejected
))
