--!strict

export type OpponentContributionResult = {
	Code: string,
	Accepted: boolean,
	Reset: boolean,
	WindowStartedAt: number,
	WindowExpiresAt: number,
	RewardedEliminations: number,
	TrustedDamage: number,
	RemainingEliminations: number,
	RemainingDamage: number,
}

local trustedActivitySources = {
	DAMAGE = true,
	FIELD_SUPPLY = true,
	SPOT_ASSIST = true,
	ELIMINATION = true,
	REVIVE = true,
	VEHICLE_DESTROY = true,
	CAPTURE_PROGRESS = true,
	CAPTURE_COMPLETE = true,
}

local EconomySpec = {
	StartingCredits = 0,
	Salary = {
		IntervalSeconds = 120,
		ActivityGraceSeconds = 20,
		SampleSeconds = 5,
	},
	Activity = {
		Version = 1,
		MovementEligible = false,
		RoundRewardRequiresTrustedActivity = true,
		TelemetryIntervalSeconds = 1,
		TrustedSourceOrder = {
			"DAMAGE",
			"FIELD_SUPPLY",
			"SPOT_ASSIST",
			"ELIMINATION",
			"REVIVE",
			"VEHICLE_DESTROY",
			"CAPTURE_PROGRESS",
			"CAPTURE_COMPLETE",
		},
	},
	OpponentContribution = {
		Version = 1,
		Scope = "ATTACKER_VICTIM_ROUND",
		SuppressionMode = "ECONOMY_ONLY",
		WindowSeconds = 120,
		MaxRewardedEliminations = 2,
		MaxTrustedDamage = 250,
		TelemetryIntervalSeconds = 1,
	},
	ReserveStipend = {
		IntervalSeconds = 300,
		MaxPerRound = 3,
	},
	FieldSupplyRewardCapPerDeployment = 3,
	EventOrder = {
		"ELIMINATION",
		"TANK_DESTROY",
		"JET_DESTROY",
		"BASE_CAPTURE",
		"CENTRAL_CAPTURE",
		"ROUND_WIN",
		"SPOT_ASSIST",
		"REVIVE",
		"FIELD_SUPPLY",
		"RESERVE_STIPEND",
		"ACTIVE_STIPEND",
	},
	Events = {
		ELIMINATION = {
			Id = "ELIMINATION",
			Score = 100,
			Credits = 10,
			CounterAttribute = "Eliminations",
		},
		TANK_DESTROY = {
			Id = "TANK_DESTROY",
			Score = 150,
			Credits = 10,
			CounterAttribute = "TankDestroys",
		},
		JET_DESTROY = {
			Id = "JET_DESTROY",
			Score = 200,
			Credits = 20,
			CounterAttribute = "JetDestroys",
		},
		BASE_CAPTURE = {
			Id = "BASE_CAPTURE",
			Score = 250,
			Credits = 25,
			CounterAttribute = "BaseCaptures",
		},
		CENTRAL_CAPTURE = {
			Id = "CENTRAL_CAPTURE",
			Score = 150,
			Credits = 15,
			CounterAttribute = "ObjectiveCaptures",
		},
		ROUND_WIN = {
			Id = "ROUND_WIN",
			Score = 300,
			Credits = 10,
			CounterAttribute = "RoundWins",
		},
		SPOT_ASSIST = {
			Id = "SPOT_ASSIST",
			Score = 40,
			Credits = 4,
			CounterAttribute = "SpotAssists",
		},
		REVIVE = {
			Id = "REVIVE",
			Score = 75,
			Credits = 7,
			CounterAttribute = "Revives",
		},
		FIELD_SUPPLY = {
			Id = "FIELD_SUPPLY",
			Score = 50,
			Credits = 5,
			CounterAttribute = "FieldSupplies",
		},
		RESERVE_STIPEND = {
			Id = "RESERVE_STIPEND",
			Score = 0,
			Credits = 2,
			CounterAttribute = "ReserveStipends",
		},
		ACTIVE_STIPEND = {
			Id = "ACTIVE_STIPEND",
			Score = 0,
			Credits = 5,
			CounterAttribute = "Stipends",
		},
	},
	VehicleDestroyEventByType = {
		Tank = "TANK_DESTROY",
		Jet = "JET_DESTROY",
	},
}

local function isFiniteNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

function EconomySpec.IsTrustedActivitySource(source: unknown): boolean
	return typeof(source) == "string" and trustedActivitySources[source] == true
end

local function opponentContributionResult(
	code: string,
	accepted: boolean,
	reset: boolean,
	windowStartedAt: number,
	rewardedEliminations: number,
	trustedDamage: number
): OpponentContributionResult
	local expiresAt = if windowStartedAt >= 0
		then windowStartedAt + EconomySpec.OpponentContribution.WindowSeconds
		else -1
	return {
		Code = code,
		Accepted = accepted,
		Reset = reset,
		WindowStartedAt = windowStartedAt,
		WindowExpiresAt = expiresAt,
		RewardedEliminations = rewardedEliminations,
		TrustedDamage = trustedDamage,
		RemainingEliminations = math.max(
			0,
			EconomySpec.OpponentContribution.MaxRewardedEliminations - rewardedEliminations
		),
		RemainingDamage = math.max(0, EconomySpec.OpponentContribution.MaxTrustedDamage - trustedDamage),
	}
end

function EconomySpec.ResolveOpponentContribution(
	windowStartedAt: unknown,
	rewardedEliminations: unknown,
	trustedDamage: unknown,
	now: unknown,
	eventType: unknown,
	amount: unknown
): OpponentContributionResult
	if not isFiniteNumber(windowStartedAt)
		or not isFiniteNumber(rewardedEliminations)
		or not isFiniteNumber(trustedDamage)
		or not isFiniteNumber(now)
		or typeof(eventType) ~= "string"
		or not isFiniteNumber(amount)
	then
		return opponentContributionResult("INVALID", false, false, -1, 0, 0)
	end

	local startedAt = windowStartedAt :: number
	local eliminations = rewardedEliminations :: number
	local damage = trustedDamage :: number
	local currentTime = now :: number
	local contributionAmount = amount :: number
	local validEvent = eventType == "ELIMINATION" or eventType == "DAMAGE"
	if startedAt < -1
		or currentTime < 0
		or (startedAt >= 0 and currentTime < startedAt)
		or eliminations < 0
		or eliminations ~= math.floor(eliminations)
		or eliminations > EconomySpec.OpponentContribution.MaxRewardedEliminations
		or damage < 0
		or damage > EconomySpec.OpponentContribution.MaxTrustedDamage
		or contributionAmount < 0
		or not validEvent
		or (eventType == "DAMAGE" and contributionAmount <= 0)
	then
		return opponentContributionResult("INVALID", false, false, -1, 0, 0)
	end

	local reset = startedAt < 0
		or currentTime - startedAt >= EconomySpec.OpponentContribution.WindowSeconds
	if reset then
		startedAt = currentTime
		eliminations = 0
		damage = 0
	end
	if eventType == "ELIMINATION" then
		if eliminations >= EconomySpec.OpponentContribution.MaxRewardedEliminations then
			return opponentContributionResult(
				"ELIMINATION_SUPPRESSED",
				false,
				reset,
				startedAt,
				eliminations,
				damage
			)
		end
		return opponentContributionResult(
			"ELIMINATION_ACCEPTED",
			true,
			reset,
			startedAt,
			eliminations + 1,
			damage
		)
	end
	if damage >= EconomySpec.OpponentContribution.MaxTrustedDamage then
		return opponentContributionResult(
			"DAMAGE_SUPPRESSED",
			false,
			reset,
			startedAt,
			eliminations,
			damage
		)
	end
	return opponentContributionResult(
		"DAMAGE_ACCEPTED",
		true,
		reset,
		startedAt,
		eliminations,
		math.min(EconomySpec.OpponentContribution.MaxTrustedDamage, damage + contributionAmount)
	)
end

function EconomySpec.ResolveSalaryStatus(
	roundActive: unknown,
	salaryPaused: unknown,
	alive: unknown,
	activitySource: unknown,
	activityAgeSeconds: unknown,
	graceSeconds: unknown
): string
	if roundActive ~= true or salaryPaused == true then
		return "ROUND_PAUSED"
	end
	if alive ~= true or not EconomySpec.IsTrustedActivitySource(activitySource) then
		return "AFK"
	end
	if not isFiniteNumber(activityAgeSeconds) or not isFiniteNumber(graceSeconds) then
		return "AFK"
	end
	local activityAge = activityAgeSeconds :: number
	local grace = graceSeconds :: number
	if activityAge < 0 or grace <= 0 or activityAge > grace then
		return "AFK"
	end
	return "EARNING"
end

function EconomySpec.CanGrantReserveStipend(roundCount: unknown): boolean
	return typeof(roundCount) == "number"
		and roundCount == math.floor(roundCount)
		and roundCount >= 0
		and roundCount < EconomySpec.ReserveStipend.MaxPerRound
end

function EconomySpec.CanGrantFieldSupplyReward(deploymentCount: unknown): boolean
	return typeof(deploymentCount) == "number"
		and deploymentCount == math.floor(deploymentCount)
		and deploymentCount >= 0
		and deploymentCount < EconomySpec.FieldSupplyRewardCapPerDeployment
end

return EconomySpec
