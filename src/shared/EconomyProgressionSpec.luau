--!strict

export type ProgressionRow = {
	ItemId: string,
	Slot: string,
	OwnershipScope: string,
	Cost: number,
	ActiveStipends: number,
	ActiveSeconds: number,
	Eliminations: number,
	CentralCaptures: number,
	FinalBaseWins: number,
	ReserveStipends: number,
	ReservePurchasableThisRound: boolean,
}

export type Evaluation = {
	Valid: boolean,
	Code: string,
	Rows: { ProgressionRow },
	RowCount: number,
	CheapestPaidCost: number,
	HighestPaidCost: number,
	FirstUpgradeActiveSeconds: number,
	MaximumPermanentActiveSeconds: number,
	MaximumPaidActiveSeconds: number,
	MaximumEliminations: number,
	MaximumCentralCaptures: number,
	MaximumFinalBaseWins: number,
	ActiveHourlyCredits: number,
	ReserveHourlyCredits: number,
	ReserveRoundCredits: number,
}

local expectedPaidSlotCounts: { [string]: number } = {
	Armor = 1,
	Weapon = 2,
	Tactical = 3,
	Vehicle = 2,
}

local EconomyProgressionSpec = {
	Version = 1,
	Thresholds = {
		ExpectedPaidItemCount = 8,
		MaximumFirstUpgradeActiveSeconds = 360,
		MaximumPermanentActiveSeconds = 1080,
		MaximumPaidActiveSeconds = 1440,
		MaximumEliminations = 6,
		MaximumCentralCaptures = 4,
		MaximumFinalBaseWins = 2,
		MinimumActiveToReserveHourlyRatio = 6,
	},
}

local function isFiniteNumber(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function isNonNegativeInteger(value: unknown): boolean
	return isFiniteNumber(value)
		and (value :: number) >= 0
		and value == math.floor(value :: number)
end

local function isPositiveInteger(value: unknown): boolean
	return isNonNegativeInteger(value) and (value :: number) > 0
end

local function emptyEvaluation(code: string): Evaluation
	return {
		Valid = false,
		Code = code,
		Rows = {},
		RowCount = 0,
		CheapestPaidCost = 0,
		HighestPaidCost = 0,
		FirstUpgradeActiveSeconds = 0,
		MaximumPermanentActiveSeconds = 0,
		MaximumPaidActiveSeconds = 0,
		MaximumEliminations = 0,
		MaximumCentralCaptures = 0,
		MaximumFinalBaseWins = 0,
		ActiveHourlyCredits = 0,
		ReserveHourlyCredits = 0,
		ReserveRoundCredits = 0,
	}
end

function EconomyProgressionSpec.EventsToAfford(cost: unknown, creditsPerEvent: unknown): number?
	if not isNonNegativeInteger(cost) or not isPositiveInteger(creditsPerEvent) then
		return nil
	end
	if cost == 0 then
		return 0
	end
	return math.ceil((cost :: number) / (creditsPerEvent :: number))
end

function EconomyProgressionSpec.Evaluate(economy: any, shop: any): Evaluation
	if typeof(economy) ~= "table"
		or typeof(economy.Events) ~= "table"
		or typeof(economy.Salary) ~= "table"
		or typeof(economy.ReserveStipend) ~= "table"
		or typeof(shop) ~= "table"
		or typeof(shop.ItemOrder) ~= "table"
		or typeof(shop.Items) ~= "table"
	then
		return emptyEvaluation("INPUT_INVALID")
	end

	local active = economy.Events.ACTIVE_STIPEND
	local reserve = economy.Events.RESERVE_STIPEND
	local elimination = economy.Events.ELIMINATION
	local centralCapture = economy.Events.CENTRAL_CAPTURE
	local baseCapture = economy.Events.BASE_CAPTURE
	local roundWin = economy.Events.ROUND_WIN
	if typeof(active) ~= "table"
		or typeof(reserve) ~= "table"
		or typeof(elimination) ~= "table"
		or typeof(centralCapture) ~= "table"
		or typeof(baseCapture) ~= "table"
		or typeof(roundWin) ~= "table"
		or not isPositiveInteger(active.Credits)
		or not isPositiveInteger(reserve.Credits)
		or not isPositiveInteger(elimination.Credits)
		or not isPositiveInteger(centralCapture.Credits)
		or not isPositiveInteger(baseCapture.Credits)
		or not isPositiveInteger(roundWin.Credits)
		or not isPositiveInteger(economy.Salary.IntervalSeconds)
		or not isPositiveInteger(economy.ReserveStipend.IntervalSeconds)
		or not isPositiveInteger(economy.ReserveStipend.MaxPerRound)
	then
		return emptyEvaluation("ECONOMY_INPUT_INVALID")
	end

	local activeCredits = active.Credits :: number
	local reserveCredits = reserve.Credits :: number
	local eliminationCredits = elimination.Credits :: number
	local centralCaptureCredits = centralCapture.Credits :: number
	local finalBaseWinCredits = (baseCapture.Credits :: number) + (roundWin.Credits :: number)
	local activeIntervalSeconds = economy.Salary.IntervalSeconds :: number
	local reserveIntervalSeconds = economy.ReserveStipend.IntervalSeconds :: number
	local reserveMaxPerRound = economy.ReserveStipend.MaxPerRound :: number
	local activeHourlyCredits = activeCredits * 3600 / activeIntervalSeconds
	local reserveHourlyCredits = reserveCredits * 3600 / reserveIntervalSeconds
	local reserveRoundCredits = reserveCredits * reserveMaxPerRound
	if not isFiniteNumber(activeHourlyCredits)
		or not isFiniteNumber(reserveHourlyCredits)
		or activeHourlyCredits / reserveHourlyCredits
			< EconomyProgressionSpec.Thresholds.MinimumActiveToReserveHourlyRatio
	then
		return emptyEvaluation("ACTIVE_RATE_NOT_DOMINANT")
	end

	local orderedCount = 0
	local orderedIds = {}
	for index, itemId in pairs(shop.ItemOrder) do
		if typeof(index) ~= "number"
			or index < 1
			or index ~= math.floor(index)
			or typeof(itemId) ~= "string"
			or itemId == ""
			or orderedIds[itemId]
		then
			return emptyEvaluation("SHOP_ORDER_INVALID")
		end
		orderedCount += 1
		orderedIds[itemId] = true
	end
	if orderedCount == 0 or orderedCount ~= #shop.ItemOrder then
		return emptyEvaluation("SHOP_ORDER_INVALID")
	end

	local rows: { ProgressionRow } = {}
	local paidSlotCounts: { [string]: number } = {
		Armor = 0,
		Weapon = 0,
		Tactical = 0,
		Vehicle = 0,
	}
	local cheapestPaidCost = math.huge
	local highestPaidCost = 0
	local firstUpgradeActiveSeconds = math.huge
	local maximumPermanentActiveSeconds = 0
	local maximumPaidActiveSeconds = 0
	local maximumEliminations = 0
	local maximumCentralCaptures = 0
	local maximumFinalBaseWins = 0

	for _, itemId in shop.ItemOrder do
		local item = shop.Items[itemId]
		local slot = if typeof(item) == "table" then item.Slot else nil
		if typeof(item) ~= "table"
			or item.Id ~= itemId
			or not isNonNegativeInteger(item.Cost)
			or typeof(slot) ~= "string"
			or paidSlotCounts[slot] == nil
			or (item.OwnershipScope ~= "PERMANENT" and item.OwnershipScope ~= "ROUND")
		then
			return emptyEvaluation("SHOP_ITEM_INVALID")
		end
		local cost = item.Cost :: number
		if cost > 0 then
			local activeStipends = EconomyProgressionSpec.EventsToAfford(cost, activeCredits)
			local eliminations = EconomyProgressionSpec.EventsToAfford(cost, eliminationCredits)
			local centralCaptures = EconomyProgressionSpec.EventsToAfford(cost, centralCaptureCredits)
			local finalBaseWins = EconomyProgressionSpec.EventsToAfford(cost, finalBaseWinCredits)
			local reserveStipends = EconomyProgressionSpec.EventsToAfford(cost, reserveCredits)
			if not activeStipends
				or not eliminations
				or not centralCaptures
				or not finalBaseWins
				or not reserveStipends
			then
				return emptyEvaluation("MATRIX_RESOLUTION_FAILED")
			end
			local activeSeconds = activeStipends * activeIntervalSeconds
			if not isFiniteNumber(activeSeconds) then
				return emptyEvaluation("MATRIX_RESOLUTION_FAILED")
			end
			local reservePurchasableThisRound = reserveStipends <= reserveMaxPerRound
			table.insert(rows, {
				ItemId = itemId,
				Slot = slot,
				OwnershipScope = item.OwnershipScope,
				Cost = cost,
				ActiveStipends = activeStipends,
				ActiveSeconds = activeSeconds,
				Eliminations = eliminations,
				CentralCaptures = centralCaptures,
				FinalBaseWins = finalBaseWins,
				ReserveStipends = reserveStipends,
				ReservePurchasableThisRound = reservePurchasableThisRound,
			})
			paidSlotCounts[slot] = (paidSlotCounts[slot] or 0) + 1
			cheapestPaidCost = math.min(cheapestPaidCost, cost)
			highestPaidCost = math.max(highestPaidCost, cost)
			firstUpgradeActiveSeconds = math.min(firstUpgradeActiveSeconds, activeSeconds)
			maximumPaidActiveSeconds = math.max(maximumPaidActiveSeconds, activeSeconds)
			maximumEliminations = math.max(maximumEliminations, eliminations)
			maximumCentralCaptures = math.max(maximumCentralCaptures, centralCaptures)
			maximumFinalBaseWins = math.max(maximumFinalBaseWins, finalBaseWins)
			if item.OwnershipScope == "PERMANENT" then
				maximumPermanentActiveSeconds = math.max(maximumPermanentActiveSeconds, activeSeconds)
			end
			if reservePurchasableThisRound then
				return emptyEvaluation("RESERVE_PURCHASES_ITEM")
			end
		end
	end

	if #rows ~= EconomyProgressionSpec.Thresholds.ExpectedPaidItemCount then
		return emptyEvaluation("PAID_ITEM_COUNT_INVALID")
	end
	for slot, expectedCount in expectedPaidSlotCounts do
		if paidSlotCounts[slot] ~= expectedCount then
			return emptyEvaluation("PAID_SLOT_COUNT_INVALID")
		end
	end
	if firstUpgradeActiveSeconds > EconomyProgressionSpec.Thresholds.MaximumFirstUpgradeActiveSeconds then
		return emptyEvaluation("FIRST_UPGRADE_TOO_SLOW")
	end
	if maximumPermanentActiveSeconds > EconomyProgressionSpec.Thresholds.MaximumPermanentActiveSeconds then
		return emptyEvaluation("PERMANENT_PROGRESSION_TOO_SLOW")
	end
	if maximumPaidActiveSeconds > EconomyProgressionSpec.Thresholds.MaximumPaidActiveSeconds then
		return emptyEvaluation("PAID_PROGRESSION_TOO_SLOW")
	end
	if maximumEliminations > EconomyProgressionSpec.Thresholds.MaximumEliminations then
		return emptyEvaluation("ELIMINATION_PROGRESSION_TOO_SLOW")
	end
	if maximumCentralCaptures > EconomyProgressionSpec.Thresholds.MaximumCentralCaptures then
		return emptyEvaluation("OBJECTIVE_PROGRESSION_TOO_SLOW")
	end
	if maximumFinalBaseWins > EconomyProgressionSpec.Thresholds.MaximumFinalBaseWins then
		return emptyEvaluation("VICTORY_PROGRESSION_TOO_SLOW")
	end

	return {
		Valid = true,
		Code = "OK",
		Rows = rows,
		RowCount = #rows,
		CheapestPaidCost = cheapestPaidCost,
		HighestPaidCost = highestPaidCost,
		FirstUpgradeActiveSeconds = firstUpgradeActiveSeconds,
		MaximumPermanentActiveSeconds = maximumPermanentActiveSeconds,
		MaximumPaidActiveSeconds = maximumPaidActiveSeconds,
		MaximumEliminations = maximumEliminations,
		MaximumCentralCaptures = maximumCentralCaptures,
		MaximumFinalBaseWins = maximumFinalBaseWins,
		ActiveHourlyCredits = activeHourlyCredits,
		ReserveHourlyCredits = reserveHourlyCredits,
		ReserveRoundCredits = reserveRoundCredits,
	}
end

function EconomyProgressionSpec.Validate(economy: any, shop: any): (boolean, string)
	local evaluation = EconomyProgressionSpec.Evaluate(economy, shop)
	return evaluation.Valid, evaluation.Code
end

return EconomyProgressionSpec
