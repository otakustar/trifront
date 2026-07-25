--!strict

export type Policy = {
	Rate: number,
	Burst: number,
	ExpectedMaxRate: number,
}

export type Bucket = {
	Tokens: number,
	UpdatedAt: number,
}

local IngressOrder = {
	"FireWeapon",
	"ReloadWeapon",
	"MovementStateRequest",
	"SelectLoadout",
	"VehicleAim",
	"VehicleFire",
	"VehicleAbility",
	"ExitVehicle",
	"ThrowTactical",
	"SpotRequest",
	"ReviveRequest",
	"SquadDeployRequest",
	"ShopRequest",
}

local PolicyOrder = {
	"FireWeapon",
	"ReloadWeapon",
	"MovementStateRequest",
	"SelectLoadout",
	"VehicleAim",
	"VehicleFire",
	"VehicleAbility",
	"ExitVehicle",
	"ThrowTactical",
	"SpotRequest",
	"ReviveRequest",
	"ReviveCancel",
	"SquadDeployRequest",
	"ShopRequest",
}

local Policies: { [string]: Policy } = {
	FireWeapon = { Rate = 16, Burst = 6, ExpectedMaxRate = 11.2 },
	ReloadWeapon = { Rate = 16, Burst = 6, ExpectedMaxRate = 11.2 },
	MovementStateRequest = { Rate = 8, Burst = 5, ExpectedMaxRate = 4 },
	SelectLoadout = { Rate = 6, Burst = 4, ExpectedMaxRate = 4 },
	VehicleAim = { Rate = 20, Burst = 8, ExpectedMaxRate = 12.5 },
	VehicleFire = { Rate = 10, Burst = 4, ExpectedMaxRate = 6.25 },
	VehicleAbility = { Rate = 4, Burst = 3, ExpectedMaxRate = 2 },
	ExitVehicle = { Rate = 3, Burst = 3, ExpectedMaxRate = 1 },
	ThrowTactical = { Rate = 3, Burst = 3, ExpectedMaxRate = 1.5 },
	SpotRequest = { Rate = 4, Burst = 4, ExpectedMaxRate = 2 },
	ReviveRequest = { Rate = 12, Burst = 6, ExpectedMaxRate = 6.67 },
	ReviveCancel = { Rate = 12, Burst = 6, ExpectedMaxRate = 6.67 },
	SquadDeployRequest = { Rate = 8, Burst = 5, ExpectedMaxRate = 5 },
	ShopRequest = { Rate = 10, Burst = 4, ExpectedMaxRate = 8.34 },
}

local AggregatePolicy: Policy = {
	Rate = 48,
	Burst = 32,
	ExpectedMaxRate = 24,
}

local RemoteGuardSpec = {
	Version = 2,
	Mode = "THROTTLE_ONLY",
	TelemetryFlushSeconds = 0.25,
	IngressOrder = IngressOrder,
	PolicyOrder = PolicyOrder,
	Policies = Policies,
	AggregatePolicy = AggregatePolicy,
}

local function finite(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function RemoteGuardSpec.ResolvePolicy(policyId: unknown): Policy?
	if typeof(policyId) ~= "string" then
		return nil
	end
	return Policies[policyId]
end

function RemoteGuardSpec.CountPolicies(): (number, number)
	return #PolicyOrder, #IngressOrder
end

local function newBucket(policy: Policy, now: unknown): Bucket?
	if not finite(now) then
		return nil
	end
	return {
		Tokens = policy.Burst,
		UpdatedAt = now :: number,
	}
end

function RemoteGuardSpec.NewBucket(policyId: unknown, now: unknown): Bucket?
	local policy = RemoteGuardSpec.ResolvePolicy(policyId)
	if not policy then
		return nil
	end
	return newBucket(policy, now)
end

function RemoteGuardSpec.NewAggregateBucket(now: unknown): Bucket?
	return newBucket(AggregatePolicy, now)
end

local function refill(policy: Policy, bucket: Bucket, now: number): number
	local effectiveNow = math.max(bucket.UpdatedAt, now)
	local elapsed = effectiveNow - bucket.UpdatedAt
	local available = math.min(policy.Burst, math.max(0, bucket.Tokens) + elapsed * policy.Rate)
	bucket.UpdatedAt = effectiveNow
	bucket.Tokens = available
	return available
end

function RemoteGuardSpec.Consume(policyId: unknown, bucket: Bucket?, now: unknown): (boolean, number)
	local policy = RemoteGuardSpec.ResolvePolicy(policyId)
	if not policy
		or not bucket
		or not finite(bucket.Tokens)
		or not finite(bucket.UpdatedAt)
		or not finite(now)
	then
		return false, 1
	end

	local available = refill(policy, bucket, now :: number)
	if available >= 1 then
		bucket.Tokens = available - 1
		return true, 0
	end

	return false, math.max(0, (1 - available) / policy.Rate)
end

function RemoteGuardSpec.ConsumeRequest(
	policyId: unknown,
	policyBucket: Bucket?,
	aggregateBucket: Bucket?,
	now: unknown
): (boolean, number, string)
	local policy = RemoteGuardSpec.ResolvePolicy(policyId)
	if not policy
		or not policyBucket
		or not aggregateBucket
		or not finite(policyBucket.Tokens)
		or not finite(policyBucket.UpdatedAt)
		or not finite(aggregateBucket.Tokens)
		or not finite(aggregateBucket.UpdatedAt)
		or not finite(now)
	then
		return false, 1, "INVALID"
	end

	local safeNow = now :: number
	local policyAvailable = refill(policy, policyBucket, safeNow)
	local aggregateAvailable = refill(AggregatePolicy, aggregateBucket, safeNow)
	if policyAvailable < 1 then
		return false, math.max(0, (1 - policyAvailable) / policy.Rate), "POLICY"
	end
	if aggregateAvailable < 1 then
		return false, math.max(0, (1 - aggregateAvailable) / AggregatePolicy.Rate), "AGGREGATE"
	end

	policyBucket.Tokens = policyAvailable - 1
	aggregateBucket.Tokens = aggregateAvailable - 1
	return true, 0, "ALLOW"
end

return RemoteGuardSpec
