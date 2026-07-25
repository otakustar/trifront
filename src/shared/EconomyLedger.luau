--!strict

export type Reward = {
	Score: number,
	Credits: number,
	CounterAttribute: string?,
}

export type Snapshot = {
	RoundScore: number,
	SessionScore: number,
	Credits: number,
	Kills: number,
	Deaths: number,
	Counters: { [string]: number },
}

export type Ledger = {
	RoundScore: number,
	SessionScore: number,
	Credits: number,
	Kills: number,
	Deaths: number,
	Counters: { [string]: number },
	ProcessedGrants: { [string]: boolean },
	ProcessedSpends: { [string]: boolean },
	Grant: (self: Ledger, eventKey: string, reward: Reward) -> boolean,
	Spend: (self: Ledger, purchaseKey: string, cost: number) -> boolean,
	SetCredits: (self: Ledger, credits: number) -> boolean,
	AddKill: (self: Ledger) -> (),
	AddDeath: (self: Ledger) -> (),
	ResetRound: (self: Ledger) -> (),
	GetCounter: (self: Ledger, attributeName: string) -> number,
	Snapshot: (self: Ledger) -> Snapshot,
}

local EconomyLedger = {}
EconomyLedger.__index = EconomyLedger

local function nonNegativeInteger(value: unknown): number?
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	local integer = math.floor(value)
	if integer < 0 or integer ~= value then
		return nil
	end
	return integer
end

function EconomyLedger.new(startingCredits: number): Ledger
	local safeStartingCredits = nonNegativeInteger(startingCredits) or 0
	local ledger = {
		RoundScore = 0,
		SessionScore = 0,
		Credits = safeStartingCredits,
		Kills = 0,
		Deaths = 0,
		Counters = {},
		ProcessedGrants = {},
		ProcessedSpends = {},
	}
	return setmetatable(ledger, EconomyLedger) :: any
end

function EconomyLedger.Grant(self: Ledger, eventKey: string, reward: Reward): boolean
	if eventKey == "" or self.ProcessedGrants[eventKey] then
		return false
	end
	local score = nonNegativeInteger(reward.Score)
	local credits = nonNegativeInteger(reward.Credits)
	if score == nil or credits == nil then
		return false
	end

	self.ProcessedGrants[eventKey] = true
	self.RoundScore += score
	self.SessionScore += score
	self.Credits += credits
	local counterAttribute = reward.CounterAttribute
	if typeof(counterAttribute) == "string" and counterAttribute ~= "" then
		self.Counters[counterAttribute] = (self.Counters[counterAttribute] or 0) + 1
	end
	return true
end

function EconomyLedger.Spend(self: Ledger, purchaseKey: string, cost: number): boolean
	if purchaseKey == "" or self.ProcessedSpends[purchaseKey] then
		return false
	end
	local safeCost = nonNegativeInteger(cost)
	if safeCost == nil or safeCost <= 0 or self.Credits < safeCost then
		return false
	end
	self.ProcessedSpends[purchaseKey] = true
	self.Credits -= safeCost
	return true
end

function EconomyLedger.SetCredits(self: Ledger, credits: number): boolean
	local safeCredits = nonNegativeInteger(credits)
	if safeCredits == nil then
		return false
	end
	self.Credits = safeCredits
	return true
end

function EconomyLedger.AddKill(self: Ledger)
	self.Kills += 1
end

function EconomyLedger.AddDeath(self: Ledger)
	self.Deaths += 1
end

function EconomyLedger.ResetRound(self: Ledger)
	self.RoundScore = 0
end

function EconomyLedger.GetCounter(self: Ledger, attributeName: string): number
	return self.Counters[attributeName] or 0
end

function EconomyLedger.Snapshot(self: Ledger): Snapshot
	local counters = {}
	for key, value in self.Counters do
		counters[key] = value
	end
	return {
		RoundScore = self.RoundScore,
		SessionScore = self.SessionScore,
		Credits = self.Credits,
		Kills = self.Kills,
		Deaths = self.Deaths,
		Counters = counters,
	}
end

return EconomyLedger
