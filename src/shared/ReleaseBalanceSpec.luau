--!strict

export type DuelMetric = {
	Shots: number,
	TTKSeconds: number,
}

export type DefenderProfile = {
	LoadoutId: string,
	ArmorId: string,
	BaseHealth: number,
	MaxHealth: number,
	BaseWalkSpeed: number,
	WalkSpeed: number,
	ArmorHealthBonus: number,
	ArmorWalkSpeedMultiplier: number,
}

export type InfantryMatchup = {
	AttackerId: string,
	DefenderId: string,
	ArmorId: string,
	Health: number,
	BodyShots: number,
	BodyTTKSeconds: number,
	HeadShots: number,
	HeadTTKSeconds: number,
	MagazineKillCapacity: number,
}

export type Evaluation = {
	Mode: string,
	Code: string,
	HardLimitsPassed: boolean,
	ProductionReady: boolean,
	ViolationCodes: { string },
	FindingCodes: { string },
	DefenderCount: number,
	InfantryMatchupCount: number,
	VehicleMatchupCount: number,
	InfantryMatchups: { InfantryMatchup },
	MinimumBaseHealth: number?,
	MinimumReinforcedHealth: number?,
	MinimumBaseDistance: number?,
	EconomyProgressionRowCount: number,
	EconomyFirstUpgradeActiveSeconds: number,
	EconomyMaximumPaidActiveSeconds: number,
	EconomyMaximumEliminations: number,
	EconomyReserveRoundCredits: number,
}

local thresholds = {
	MinimumBodyShots = 2,
	MaximumBodyShots = 7,
	MinimumReinforcedMagazineKills = 3,
	HeadshotMaximumBaseHealthFraction = 0.95,
	MaximumArmorBodyShotIncrease = 1,
	MaximumArmorTTKRatio = 1.75,
	MaximumReinforcedBodyTTKSeconds = 1.2,
	MaximumBaseHealthRatio = 1.12,
	MaximumBaseWalkSpeedRatio = 1.12,
	LargeArmorHealthFraction = 0.2,
	LargeArmorMaximumWalkSpeedMultiplier = 0.92,
	MaximumNoFalloffRangeFraction = 0.95,
	MinimumJetInfantryTTKSeconds = 0.6,
	MinimumInfantryTankTTKSeconds = 15,
	MinimumInfantryJetTTKSeconds = 8,
	MinimumVehicleRespawnSeconds = 25,
}

local vehicleTTKBands: { [string]: { Minimum: number, Maximum: number } } = {
	TANK_TANK = { Minimum = 5, Maximum = 9 },
	TANK_JET = { Minimum = 4, Maximum = 7 },
	JET_TANK = { Minimum = 4, Maximum = 6 },
	JET_JET = { Minimum = 2.5, Maximum = 4 },
}

local vehicleRuntimeBounds = {
	MinimumPositive = 1e-6,
	MaximumRespawnSeconds = 3600,
	MaximumHealth = 1e6,
	MaximumDamage = 1e6,
	MaximumSpeed = 10000,
	MaximumTurnRate = 100,
	MaximumFireIntervalSeconds = 300,
	MaximumRange = 15000,
	MaximumBlastRadius = 100,
	MaximumAbilitySeconds = 3600,
	MaximumEffectRate = 10000,
	MaximumEffectParts = 64,
	MaximumOffsetMagnitude = 1000,
	MaximumAfterburnerMultiplier = 4,
	MaximumSimulationStepSeconds = 0.1,
	MaximumBlockcastDistance = 1024,
}

local roleMinimumMagazineKills: { [string]: number } = {
	ASSAULT = 5,
	SUPPORT = 8,
	MARKSMAN = 3,
}

local requiredPositiveCreditEvents: { [string]: boolean } = {
	ELIMINATION = true,
	RESERVE_STIPEND = true,
	ACTIVE_STIPEND = true,
}

local ReleaseBalanceSpec = {
	Version = 1,
	Mode = "SOURCE_CONTRACT_ONLY",
	RequiredLiveMatches = 20,
	Thresholds = thresholds,
	VehicleRuntimeBounds = vehicleRuntimeBounds,
}

function ReleaseBalanceSpec.IsFiniteNumber(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function ReleaseBalanceSpec.ResolveDuel(damage: unknown, fireInterval: unknown, health: unknown): DuelMetric?
	if not ReleaseBalanceSpec.IsFiniteNumber(damage) or (damage :: number) <= 0
		or not ReleaseBalanceSpec.IsFiniteNumber(fireInterval) or (fireInterval :: number) <= 0
		or not ReleaseBalanceSpec.IsFiniteNumber(health) or (health :: number) <= 0
	then
		return nil
	end
	local shots = math.ceil((health :: number) / (damage :: number))
	local ttkSeconds = math.max(0, shots - 1) * (fireInterval :: number)
	if not ReleaseBalanceSpec.IsFiniteNumber(shots) or shots < 1
		or not ReleaseBalanceSpec.IsFiniteNumber(ttkSeconds)
	then
		return nil
	end
	return {
		Shots = shots,
		TTKSeconds = ttkSeconds,
	}
end

function ReleaseBalanceSpec.ResolveSustainedTime(
	shots: unknown,
	fireInterval: unknown,
	magazineSize: unknown,
	reloadSeconds: unknown
): number?
	if not ReleaseBalanceSpec.IsFiniteNumber(shots) or (shots :: number) < 1 or shots ~= math.floor(shots :: number)
		or not ReleaseBalanceSpec.IsFiniteNumber(fireInterval) or (fireInterval :: number) < 0
		or not ReleaseBalanceSpec.IsFiniteNumber(magazineSize) or (magazineSize :: number) < 1
		or magazineSize ~= math.floor(magazineSize :: number)
		or not ReleaseBalanceSpec.IsFiniteNumber(reloadSeconds) or (reloadSeconds :: number) < 0
	then
		return nil
	end
	local completedShots = (shots :: number) - 1
	local reloadCount = math.floor(completedShots / (magazineSize :: number))
	local sustainedTime = completedShots * (fireInterval :: number) + reloadCount * (reloadSeconds :: number)
	return if ReleaseBalanceSpec.IsFiniteNumber(sustainedTime) then sustainedTime else nil
end

function ReleaseBalanceSpec.BuildDefenderProfiles(loadouts: any, shop: any): { DefenderProfile }
	local profiles: { DefenderProfile } = {}
	if typeof(loadouts) ~= "table" or typeof(shop) ~= "table" or typeof(shop.Items) ~= "table" then
		return profiles
	end
	for _, loadout in loadouts do
		local player = loadout.Player
		if typeof(player) == "table"
			and ReleaseBalanceSpec.IsFiniteNumber(player.MaxHealth)
			and ReleaseBalanceSpec.IsFiniteNumber(player.WalkSpeed)
		then
			for _, armorId in { "ARMOR_STANDARD", "ARMOR_REINFORCED" } do
				local armor = shop.Items[armorId]
				local effects = if armor then armor.Effects else nil
				local healthBonus = if effects then effects.MaxHealthBonus else nil
				local speedMultiplier = if effects then effects.WalkSpeedMultiplier else nil
				if armor and typeof(armor.Id) == "string"
					and ReleaseBalanceSpec.IsFiniteNumber(healthBonus)
					and ReleaseBalanceSpec.IsFiniteNumber(speedMultiplier)
					and (speedMultiplier :: number) > 0
				then
					table.insert(profiles, {
						LoadoutId = loadout.Id,
						ArmorId = armor.Id,
						BaseHealth = player.MaxHealth,
						MaxHealth = player.MaxHealth + (healthBonus :: number),
						BaseWalkSpeed = player.WalkSpeed,
						WalkSpeed = player.WalkSpeed * (speedMultiplier :: number),
						ArmorHealthBonus = healthBonus :: number,
						ArmorWalkSpeedMultiplier = speedMultiplier :: number,
					})
				end
			end
		end
	end
	return profiles
end

local function addUnique(list: { string }, seen: { [string]: boolean }, code: string)
	if not seen[code] then
		seen[code] = true
		table.insert(list, code)
	end
end

local function validPositive(value: unknown): boolean
	return ReleaseBalanceSpec.IsFiniteNumber(value) and (value :: number) > 0
end

local function validPositiveAtMost(value: unknown, maximum: number): boolean
	return ReleaseBalanceSpec.IsFiniteNumber(value)
		and (value :: number) >= vehicleRuntimeBounds.MinimumPositive
		and (value :: number) <= maximum
end

local function validNonNegativeAtMost(value: unknown, maximum: number): boolean
	return ReleaseBalanceSpec.IsFiniteNumber(value)
		and (value :: number) >= 0
		and (value :: number) <= maximum
end

local function validPositiveIntegerAtMost(value: unknown, maximum: number): boolean
	return validPositiveAtMost(value, maximum) and value == math.floor(value :: number)
end

local function nonEmptyString(value: unknown): boolean
	return typeof(value) == "string" and value ~= ""
end

local function exactArray(value: unknown, expectedLength: number): boolean
	if typeof(value) ~= "table" then
		return false
	end
	local count = 0
	for key in value do
		if typeof(key) ~= "number" or key ~= math.floor(key) or key < 1 or key > expectedLength then
			return false
		end
		count += 1
	end
	return count == expectedLength
end

local function exactStringKeySet(value: unknown, expectedKeys: { string }): boolean
	if typeof(value) ~= "table" then
		return false
	end
	local expected = {}
	for _, key in expectedKeys do
		expected[key] = true
	end
	local count = 0
	for key in value do
		if typeof(key) ~= "string" or expected[key] ~= true then
			return false
		end
		count += 1
	end
	return count == #expectedKeys
end

local function validNonNegativeInteger(value: unknown): boolean
	return ReleaseBalanceSpec.IsFiniteNumber(value)
		and (value :: number) >= 0
		and value == math.floor(value :: number)
end

local function validPositiveInteger(value: unknown): boolean
	return validNonNegativeInteger(value) and (value :: number) > 0
end

local function validateEconomyConfig(economy: any): boolean
	if typeof(economy) ~= "table" or typeof(economy.EventOrder) ~= "table"
		or typeof(economy.Events) ~= "table" or typeof(economy.Salary) ~= "table"
		or typeof(economy.ReserveStipend) ~= "table" or typeof(economy.OpponentContribution) ~= "table"
	then
		return false
	end
	if not validNonNegativeInteger(economy.StartingCredits)
		or not validPositive(economy.Salary.IntervalSeconds)
		or not validPositive(economy.Salary.ActivityGraceSeconds)
		or not validPositive(economy.Salary.SampleSeconds)
		or not validPositive(economy.ReserveStipend.IntervalSeconds)
		or not validPositiveInteger(economy.ReserveStipend.MaxPerRound)
		or not validPositiveInteger(economy.FieldSupplyRewardCapPerDeployment)
		or not validPositive(economy.OpponentContribution.WindowSeconds)
		or not validPositiveInteger(economy.OpponentContribution.MaxRewardedEliminations)
		or not validPositive(economy.OpponentContribution.MaxTrustedDamage)
		or economy.OpponentContribution.SuppressionMode ~= "ECONOMY_ONLY"
	then
		return false
	end
	local seen = {}
	local orderCount = 0
	for index, eventId in pairs(economy.EventOrder) do
		if typeof(index) ~= "number" or index < 1 or index ~= math.floor(index)
			or typeof(eventId) ~= "string" or eventId == "" or seen[eventId]
		then
			return false
		end
		seen[eventId] = true
		orderCount += 1
		local event = economy.Events[eventId]
		if typeof(event) ~= "table" or event.Id ~= eventId
			or not validNonNegativeInteger(event.Score) or not validNonNegativeInteger(event.Credits)
			or (requiredPositiveCreditEvents[eventId] == true and event.Credits <= 0)
		then
			return false
		end
	end
	if orderCount == 0 or orderCount ~= #economy.EventOrder then
		return false
	end
	local eventCount = 0
	for eventId in pairs(economy.Events) do
		eventCount += 1
		if typeof(eventId) ~= "string" or eventId == "" or not seen[eventId] then
			return false
		end
	end
	return eventCount == orderCount
end

local function resolveVehicleDuel(attacker: any, defender: any): DuelMetric?
	if typeof(attacker) ~= "table" or typeof(defender) ~= "table" then
		return nil
	end
	return ReleaseBalanceSpec.ResolveDuel(attacker.VehicleDamage, attacker.FireInterval, defender.MaxHealth)
end

local damageStateIds = { "HEALTHY", "DAMAGED", "CRITICAL", "DESTROYED" }
local activeDamageStateIds = { "HEALTHY", "DAMAGED", "CRITICAL" }
local damageThresholdKeys = { "DamagedAtOrBelow", "CriticalAtOrBelow" }
local damageEffectNames = { "DamageSmoke", "DamageSparks", "DamageFlame" }
local abilityIds = { "TANK_SMOKE", "JET_AFTERBURNER" }

function ReleaseBalanceSpec.ValidateVehicleConfig(
	vehicles: any,
	vehicleDamageStates: any,
	vehicleAbilities: any
): (boolean, string)
	if typeof(vehicles) ~= "table" or typeof(vehicles.Tank) ~= "table" or typeof(vehicles.Jet) ~= "table"
		or vehicles.Version ~= 1
		or not validPositiveAtMost(vehicles.RespawnSeconds, vehicleRuntimeBounds.MaximumRespawnSeconds)
	then
		return false, "VEHICLE_CONFIG_INVALID"
	end

	local tank = vehicles.Tank
	local jet = vehicles.Jet
	local vehicleNumericsValid = validPositiveAtMost(tank.MaxHealth, vehicleRuntimeBounds.MaximumHealth)
		and validPositiveAtMost(tank.FireInterval, vehicleRuntimeBounds.MaximumFireIntervalSeconds)
		and validPositiveAtMost(tank.Damage, vehicleRuntimeBounds.MaximumDamage)
		and validPositiveAtMost(tank.VehicleDamage, vehicleRuntimeBounds.MaximumDamage)
		and validPositiveAtMost(tank.Speed, vehicleRuntimeBounds.MaximumSpeed)
		and validPositiveAtMost(tank.TurnRate, vehicleRuntimeBounds.MaximumTurnRate)
		and validPositiveAtMost(tank.Range, vehicleRuntimeBounds.MaximumRange)
		and validPositiveAtMost(tank.BlastRadius, vehicleRuntimeBounds.MaximumBlastRadius)
		and validPositiveAtMost(jet.MaxHealth, vehicleRuntimeBounds.MaximumHealth)
		and validPositiveAtMost(jet.FireInterval, vehicleRuntimeBounds.MaximumFireIntervalSeconds)
		and validPositiveAtMost(jet.Damage, vehicleRuntimeBounds.MaximumDamage)
		and validPositiveAtMost(jet.VehicleDamage, vehicleRuntimeBounds.MaximumDamage)
		and validPositiveAtMost(jet.MinSpeed, vehicleRuntimeBounds.MaximumSpeed)
		and validPositiveAtMost(jet.MaxSpeed, vehicleRuntimeBounds.MaximumSpeed)
		and validPositiveAtMost(jet.TurnResponsiveness, vehicleRuntimeBounds.MaximumTurnRate)
		and validPositiveAtMost(jet.Range, vehicleRuntimeBounds.MaximumRange)
		and jet.MaxSpeed >= jet.MinSpeed
	if not vehicleNumericsValid then
		return false, "VEHICLE_CONFIG_INVALID"
	end

	local tankTank = resolveVehicleDuel(tank, tank)
	local tankJet = resolveVehicleDuel(tank, jet)
	local jetTank = resolveVehicleDuel(jet, tank)
	local jetJet = resolveVehicleDuel(jet, jet)
	if not tankTank or not tankJet or not jetTank or not jetJet then
		return false, "VEHICLE_CONFIG_INVALID"
	end

	if typeof(vehicleDamageStates) ~= "table"
		or typeof(vehicleDamageStates.Order) ~= "table"
		or typeof(vehicleDamageStates.States) ~= "table"
		or typeof(vehicleDamageStates.Thresholds) ~= "table"
		or typeof(vehicleDamageStates.EffectNames) ~= "table"
		or typeof(vehicleDamageStates.Resolve) ~= "function"
		or typeof(vehicleDamageStates.EffectiveValue) ~= "function"
		or vehicleDamageStates.Version ~= 1
		or not validPositiveIntegerAtMost(
			vehicleDamageStates.EffectEmitterCount,
			vehicleRuntimeBounds.MaximumEffectParts
		)
		or vehicleDamageStates.EffectEmitterCount ~= #damageEffectNames
		or not exactArray(vehicleDamageStates.Order, #damageStateIds)
		or not exactArray(vehicleDamageStates.EffectNames, vehicleDamageStates.EffectEmitterCount)
		or not exactStringKeySet(vehicleDamageStates.States, damageStateIds)
		or not exactStringKeySet(vehicleDamageStates.Thresholds, damageThresholdKeys)
	then
		return false, "VEHICLE_CONFIG_INVALID"
	end
	for index, stateId in damageStateIds do
		if vehicleDamageStates.Order[index] ~= stateId then
			return false, "VEHICLE_CONFIG_INVALID"
		end
	end
	for index, effectName in damageEffectNames do
		if vehicleDamageStates.EffectNames[index] ~= effectName then
			return false, "VEHICLE_CONFIG_INVALID"
		end
	end
	local damagedThreshold = vehicleDamageStates.Thresholds.DamagedAtOrBelow
	local criticalThreshold = vehicleDamageStates.Thresholds.CriticalAtOrBelow
	if not validPositiveAtMost(damagedThreshold, 1)
		or not validPositiveAtMost(criticalThreshold, 1)
		or criticalThreshold >= damagedThreshold
		or damagedThreshold >= 1
	then
		return false, "VEHICLE_CONFIG_INVALID"
	end

	local states = vehicleDamageStates.States
	for _, stateId in damageStateIds do
		local state = states[stateId]
		if typeof(state) ~= "table"
			or state.Id ~= stateId
			or not nonEmptyString(state.DisplayName)
			or not nonEmptyString(state.HudColorKey)
			or not validNonNegativeAtMost(state.SmokeRate, vehicleRuntimeBounds.MaximumEffectRate)
			or not validNonNegativeAtMost(state.SparkRate, vehicleRuntimeBounds.MaximumEffectRate)
			or not validNonNegativeAtMost(state.FlameRate, vehicleRuntimeBounds.MaximumEffectRate)
		then
			return false, "VEHICLE_CONFIG_INVALID"
		end
		if stateId == "DESTROYED" then
			if state.SpeedMultiplier ~= 0 or state.TurnMultiplier ~= 0 then
				return false, "VEHICLE_CONFIG_INVALID"
			end
		elseif not validPositiveAtMost(state.SpeedMultiplier, 1)
			or not validPositiveAtMost(state.TurnMultiplier, 1)
		then
			return false, "VEHICLE_CONFIG_INVALID"
		end
	end
	local healthy = states.HEALTHY
	local damaged = states.DAMAGED
	local critical = states.CRITICAL
	if healthy.SpeedMultiplier ~= 1 or healthy.TurnMultiplier ~= 1
		or healthy.SpeedMultiplier <= damaged.SpeedMultiplier
		or damaged.SpeedMultiplier <= critical.SpeedMultiplier
		or healthy.TurnMultiplier <= damaged.TurnMultiplier
		or damaged.TurnMultiplier <= critical.TurnMultiplier
	then
		return false, "VEHICLE_CONFIG_INVALID"
	end

	if typeof(vehicleAbilities) ~= "table"
		or typeof(vehicleAbilities.AbilityOrder) ~= "table"
		or typeof(vehicleAbilities.Abilities) ~= "table"
		or typeof(vehicleAbilities.SmokeOffsets) ~= "table"
		or typeof(vehicleAbilities.Resolve) ~= "function"
		or typeof(vehicleAbilities.Evaluate) ~= "function"
		or typeof(vehicleAbilities.ActivationWindow) ~= "function"
		or typeof(vehicleAbilities.EffectiveJetMaxSpeed) ~= "function"
		or vehicleAbilities.Version ~= 1
		or not nonEmptyString(vehicleAbilities.SmokeModelName)
		or not validPositiveIntegerAtMost(
			vehicleAbilities.SmokePartBudget,
			vehicleRuntimeBounds.MaximumEffectParts
		)
		or not exactArray(vehicleAbilities.AbilityOrder, #abilityIds)
		or not exactArray(vehicleAbilities.SmokeOffsets, vehicleAbilities.SmokePartBudget)
		or not exactStringKeySet(vehicleAbilities.Abilities, abilityIds)
	then
		return false, "VEHICLE_CONFIG_INVALID"
	end
	for index, abilityId in abilityIds do
		if vehicleAbilities.AbilityOrder[index] ~= abilityId then
			return false, "VEHICLE_CONFIG_INVALID"
		end
	end
	for _, offset in vehicleAbilities.SmokeOffsets do
		if not exactArray(offset, 3) then
			return false, "VEHICLE_CONFIG_INVALID"
		end
		for coordinateIndex, coordinate in offset do
			if not ReleaseBalanceSpec.IsFiniteNumber(coordinate)
				or math.abs(coordinate) > vehicleRuntimeBounds.MaximumOffsetMagnitude
				or (coordinateIndex == 2 and coordinate < 0)
			then
				return false, "VEHICLE_CONFIG_INVALID"
			end
		end
	end
	local abilities = vehicleAbilities.Abilities
	for _, expectedId in abilityIds do
		local ability = abilities[expectedId]
		local expectedVehicleType = if expectedId == "TANK_SMOKE" then "Tank" else "Jet"
		if typeof(ability) ~= "table"
			or ability.Id ~= expectedId
			or ability.VehicleType ~= expectedVehicleType
			or not nonEmptyString(ability.DisplayName)
			or not validPositiveAtMost(ability.ActiveSeconds, vehicleRuntimeBounds.MaximumAbilitySeconds)
			or not validPositiveAtMost(ability.CooldownSeconds, vehicleRuntimeBounds.MaximumAbilitySeconds)
			or ability.CooldownSeconds < ability.ActiveSeconds
		then
			return false, "VEHICLE_CONFIG_INVALID"
		end
	end
	local afterburner = abilities.JET_AFTERBURNER
	if not validPositiveAtMost(afterburner.SpeedMultiplier, vehicleRuntimeBounds.MaximumAfterburnerMultiplier)
		or afterburner.SpeedMultiplier <= 1
	then
		return false, "VEHICLE_CONFIG_INVALID"
	end

	for _, stateId in activeDamageStateIds do
		local state = states[stateId]
		local tankSpeed = tank.Speed * state.SpeedMultiplier
		local tankTurnRate = tank.TurnRate * state.TurnMultiplier
		local damagedJetMaxSpeed = jet.MaxSpeed * state.SpeedMultiplier
		local damagedJetTurn = jet.TurnResponsiveness * state.TurnMultiplier
		local boostedJetMaxSpeed = damagedJetMaxSpeed * afterburner.SpeedMultiplier
		if not ReleaseBalanceSpec.IsFiniteNumber(tankSpeed)
			or not ReleaseBalanceSpec.IsFiniteNumber(tankTurnRate)
			or not ReleaseBalanceSpec.IsFiniteNumber(damagedJetMaxSpeed)
			or not ReleaseBalanceSpec.IsFiniteNumber(damagedJetTurn)
			or not ReleaseBalanceSpec.IsFiniteNumber(boostedJetMaxSpeed)
			or tankSpeed * vehicleRuntimeBounds.MaximumSimulationStepSeconds
				> vehicleRuntimeBounds.MaximumBlockcastDistance
			or boostedJetMaxSpeed > vehicleRuntimeBounds.MaximumSpeed
			or boostedJetMaxSpeed * vehicleRuntimeBounds.MaximumSimulationStepSeconds
				> vehicleRuntimeBounds.MaximumBlockcastDistance
			or damagedJetMaxSpeed < jet.MinSpeed
			or boostedJetMaxSpeed < jet.MinSpeed
		then
			return false, "VEHICLE_CONFIG_INVALID"
		end
	end

	return true, "OK"
end

function ReleaseBalanceSpec.Evaluate(input: any): Evaluation
	local violations: { string } = {}
	local violationSeen: { [string]: boolean } = {}
	local findings: { string } = {}
	local findingSeen: { [string]: boolean } = {}
	local matchups: { InfantryMatchup } = {}
	local vehicleMatchupCount = 0
	local function violate(code: string)
		addUnique(violations, violationSeen, code)
	end
	local function find(code: string)
		addUnique(findings, findingSeen, code)
	end

	if typeof(input) ~= "table" then
		violate("INPUT_INVALID")
		input = {}
	end
	local loadouts: any = if typeof(input.Loadouts) == "table" then input.Loadouts else {}
	local shop: any = input.Shop
	local vehicles: any = input.Vehicles
	local economy: any = input.Economy
	local economyProgression: any = input.EconomyProgression
	local monetization: any = input.Monetization
	local persistenceHealth: any = input.PersistenceHealth
	local movementIntegrity: any = input.MovementIntegrity
	local expectedLoadoutIds = { ASSAULT = true, SUPPORT = true, MARKSMAN = true }
	local seenLoadoutIds = {}
	if #loadouts ~= 3 then
		violate("LOADOUT_SET_INCOMPLETE")
	end
	for _, loadout in loadouts do
		local loadoutId = loadout.Id
		if expectedLoadoutIds[loadoutId] ~= true or seenLoadoutIds[loadoutId] then
			violate("LOADOUT_SET_INVALID")
		else
			seenLoadoutIds[loadoutId] = true
		end
		if typeof(shop) == "table" and typeof(shop.LoadoutUnlockById) == "table"
			and typeof(shop.Items) == "table"
		then
			if loadout.Free == true then
				if loadout.UnlockItemId ~= nil or shop.LoadoutUnlockById[loadoutId] ~= nil then
					violate("LOADOUT_UNLOCK_MAPPING_INVALID")
				end
			else
				local unlockItemId = shop.LoadoutUnlockById[loadoutId]
				local unlockItem = unlockItemId and shop.Items[unlockItemId]
				if loadout.UnlockItemId ~= unlockItemId or not unlockItem or unlockItem.LoadoutId ~= loadoutId then
					violate("LOADOUT_UNLOCK_MAPPING_INVALID")
				end
			end
		end
	end
	for expectedId in expectedLoadoutIds do
		if not seenLoadoutIds[expectedId] then
			violate("LOADOUT_SET_INVALID")
		end
	end

	if typeof(shop) ~= "table" or typeof(shop.ValidateCatalog) ~= "function" then
		violate("SHOP_CATALOG_VALIDATOR_MISSING")
	else
		local validateShop: any = shop.ValidateCatalog
		local shopValid = select(1, validateShop(shop))
		if shopValid ~= true then
			violate("SHOP_CATALOG_INVALID")
		end
	end
	if typeof(monetization) ~= "table" or typeof(monetization.ValidateCatalog) ~= "function" then
		violate("MONETIZATION_CATALOG_VALIDATOR_MISSING")
	else
		local validateMonetization: any = monetization.ValidateCatalog
		local monetizationValid = select(1, validateMonetization(monetization))
		if monetizationValid ~= true then
			violate("MONETIZATION_CATALOG_INVALID")
		end
		local resolveReceiptIngress: any = monetization.ResolveReceiptIngress
		local studioOk, studioReady, studioCode = pcall(resolveReceiptIngress, true, true, "DataStore", true, true)
		local environmentOk, environmentReady, environmentCode = pcall(
			resolveReceiptIngress,
			false,
			false,
			"DataStore",
			true,
			true
		)
		local persistenceOk, persistenceReady, persistenceCode = pcall(
			resolveReceiptIngress,
			false,
			true,
			"Memory",
			true,
			true
		)
		local unavailableOk, unavailableReady, unavailableCode = pcall(
			resolveReceiptIngress,
			false,
			true,
			"DataStore",
			false,
			true
		)
		local cloudOk, cloudReady, cloudCode = pcall(
			resolveReceiptIngress,
			false,
			true,
			"DataStore",
			true,
			false
		)
		local liveOk, liveReady, liveCode = pcall(resolveReceiptIngress, false, true, "DataStore", true, true)
		if monetization.Version ~= 8
			or monetization.ReceiptIngressPolicyVersion ~= 2
			or typeof(resolveReceiptIngress) ~= "function"
			or not studioOk
			or studioReady ~= false
			or studioCode ~= "RECEIPT_STUDIO_BLOCKED"
			or not environmentOk
			or environmentReady ~= false
			or environmentCode ~= "RECEIPT_ENVIRONMENT_BLOCKED"
			or not persistenceOk
			or persistenceReady ~= false
			or persistenceCode ~= "RECEIPT_PERSISTENCE_NOT_DURABLE"
			or not unavailableOk
			or unavailableReady ~= false
			or unavailableCode ~= "RECEIPT_PERSISTENCE_NOT_DURABLE"
			or not cloudOk
			or cloudReady ~= false
			or cloudCode ~= "RECEIPT_CLOUD_UNVERIFIED"
			or not liveOk
			or liveReady ~= true
			or liveCode ~= "RECEIPT_INGRESS_READY"
		then
			violate("RECEIPT_INGRESS_POLICY_INVALID")
		end
		local resolveCatalogAudit: any = monetization.ResolveMarketplaceCatalogAudit
		local validateMarketplaceListing: any = monetization.ValidateMarketplaceListing
		local extractDeveloperProductId: any = monetization.ExtractDeveloperProductId
		local unconfiguredOk, unconfiguredReady, unconfiguredCode = pcall(
			resolveCatalogAudit,
			false,
			false,
			true,
			false,
			0,
			2,
			0
		)
		local studioAuditOk, studioAuditReady, studioAuditCode = pcall(
			resolveCatalogAudit,
			true,
			true,
			true,
			false,
			0,
			2,
			0
		)
		local pendingAuditOk, pendingAuditReady, pendingAuditCode = pcall(
			resolveCatalogAudit,
			true,
			false,
			true,
			false,
			0,
			2,
			0
		)
		local failedAuditOk, failedAuditReady, failedAuditCode = pcall(
			resolveCatalogAudit,
			true,
			false,
			true,
			true,
			1,
			2,
			1
		)
		local readyAuditOk, readyAuditReady, readyAuditCode = pcall(
			resolveCatalogAudit,
			true,
			false,
			true,
			true,
			2,
			2,
			0
		)
		local listingOk, listingValid, listingCode, listingPrice = pcall(validateMarketplaceListing, {
			Name = "Release audit fixture",
			IsForSale = true,
			PriceInRobux = 10,
			Creator = { Id = 42 },
		}, 42)
		local extractOk, extractedProductId = pcall(extractDeveloperProductId, { ProductId = 42 })
		if monetization.CatalogAuditPolicyVersion ~= 1
			or typeof(resolveCatalogAudit) ~= "function"
			or typeof(validateMarketplaceListing) ~= "function"
			or typeof(extractDeveloperProductId) ~= "function"
			or not ReleaseBalanceSpec.IsFiniteNumber(monetization.CatalogAuditMaxAttempts)
			or monetization.CatalogAuditMaxAttempts < 1
			or monetization.CatalogAuditMaxAttempts > 5
			or monetization.CatalogAuditMaxAttempts ~= math.floor(monetization.CatalogAuditMaxAttempts)
			or not ReleaseBalanceSpec.IsFiniteNumber(monetization.CatalogAuditRetrySeconds)
			or monetization.CatalogAuditRetrySeconds < 0
			or monetization.CatalogAuditRetrySeconds > 10
			or not ReleaseBalanceSpec.IsFiniteNumber(monetization.MaximumCatalogPages)
			or monetization.MaximumCatalogPages < 1
			or monetization.MaximumCatalogPages > 100
			or monetization.MaximumCatalogPages ~= math.floor(monetization.MaximumCatalogPages)
			or not unconfiguredOk
			or unconfiguredReady ~= false
			or unconfiguredCode ~= "CATALOG_AUDIT_UNCONFIGURED"
			or not studioAuditOk
			or studioAuditReady ~= false
			or studioAuditCode ~= "CATALOG_AUDIT_STUDIO_BLOCKED"
			or not pendingAuditOk
			or pendingAuditReady ~= false
			or pendingAuditCode ~= "CATALOG_AUDIT_PENDING"
			or not failedAuditOk
			or failedAuditReady ~= false
			or failedAuditCode ~= "CATALOG_AUDIT_FAILED"
			or not readyAuditOk
			or readyAuditReady ~= true
			or readyAuditCode ~= "CATALOG_AUDIT_READY"
			or not listingOk
			or listingValid ~= true
			or listingCode ~= "LISTING_VERIFIED"
			or listingPrice ~= 10
			or not extractOk
			or extractedProductId ~= 42
		then
			violate("MARKETPLACE_CATALOG_AUDIT_POLICY_INVALID")
		end
	end
	if typeof(persistenceHealth) ~= "table"
		or typeof(persistenceHealth.Resolve) ~= "function"
		or typeof(persistenceHealth.BuildProbeKey) ~= "function"
		or typeof(persistenceHealth.ValidateProbeKeyPrefix) ~= "function"
	then
		violate("PERSISTENCE_CLOUD_HEALTH_POLICY_INVALID")
	else
		local resolvePersistenceHealth: any = persistenceHealth.Resolve
		local buildProbeKey: any = persistenceHealth.BuildProbeKey
		local studioOk, studioResolution = pcall(
			resolvePersistenceHealth,
			true,
			true,
			true,
			"DataStore",
			"MemoryStore",
			true,
			true,
			true
		)
		local lockOk, lockResolution = pcall(
			resolvePersistenceHealth,
			false,
			true,
			true,
			"DataStore",
			"MemoryStore",
			false,
			true,
			true
		)
		local readOk, readResolution = pcall(
			resolvePersistenceHealth,
			false,
			true,
			true,
			"DataStore",
			"MemoryStore",
			true,
			false,
			true
		)
		local writeOk, writeResolution = pcall(
			resolvePersistenceHealth,
			false,
			true,
			true,
			"DataStore",
			"MemoryStore",
			true,
			true,
			false
		)
		local readyOk, readyResolution = pcall(
			resolvePersistenceHealth,
			false,
			true,
			true,
			"DataStore",
			"MemoryStore",
			true,
			true,
			true
		)
		local probeOk, probeKey, probeCode = pcall(buildProbeKey, "_health:", 42, 84)
		if persistenceHealth.Version ~= 1
			or persistenceHealth.PolicyVersion ~= 1
			or persistenceHealth.MaximumDataStoreKeyLength ~= 50
			or not studioOk
			or typeof(studioResolution) ~= "table"
			or studioResolution.Ready ~= false
			or studioResolution.Code ~= "PERSISTENCE_CLOUD_STUDIO_BLOCKED"
			or not lockOk
			or typeof(lockResolution) ~= "table"
			or lockResolution.Ready ~= false
			or lockResolution.Code ~= "PERSISTENCE_CLOUD_LOCK_UNVERIFIED"
			or not readOk
			or typeof(readResolution) ~= "table"
			or readResolution.Ready ~= false
			or readResolution.Code ~= "PERSISTENCE_CLOUD_READ_UNVERIFIED"
			or not writeOk
			or typeof(writeResolution) ~= "table"
			or writeResolution.Ready ~= false
			or writeResolution.Code ~= "PERSISTENCE_CLOUD_WRITE_UNVERIFIED"
			or not readyOk
			or typeof(readyResolution) ~= "table"
			or readyResolution.Ready ~= true
			or readyResolution.Code ~= "PERSISTENCE_CLOUD_READY"
			or not probeOk
			or probeKey ~= "_health:42:84"
			or probeCode ~= "OK"
		then
			violate("PERSISTENCE_CLOUD_HEALTH_POLICY_INVALID")
		end
	end
	local movementActionGuardValid = typeof(movementIntegrity) == "table"
		and movementIntegrity.Version == 25
		and movementIntegrity.Mode == "SERVER_CORRECTION"
		and movementIntegrity.PenaltyMode == "NONE"
		and movementIntegrity.RootPhysicsPolicyVersion == 1
		and movementIntegrity.MaximumRootLinearVelocity == 350
		and movementIntegrity.MaximumRootAngularVelocity == 100
		and typeof(movementIntegrity.ResolveRootPhysicsState) == "function"
		and movementIntegrity.CorrectionLifecyclePolicyVersion == 1
		and typeof(movementIntegrity.CorrectionLifecycleEventOrder) == "table"
		and #movementIntegrity.CorrectionLifecycleEventOrder == 2
		and table.concat(movementIntegrity.CorrectionLifecycleEventOrder, ",")
			== "CHARACTER_RESET,ROUND_CHANGED"
		and typeof(movementIntegrity.ResolveCorrectionLifecycle) == "function"
		and movementIntegrity.NetworkOwnershipPolicyVersion == 1
		and typeof(movementIntegrity.NetworkOwnershipModeOrder) == "table"
		and #movementIntegrity.NetworkOwnershipModeOrder == 2
		and typeof(movementIntegrity.ResolveNetworkOwnershipLease) == "function"
		and movementIntegrity.HorizontalVelocityPolicyVersion == 1
		and movementIntegrity.HorizontalVelocityMultiplier == movementIntegrity.HorizontalSpeedMultiplier
		and movementIntegrity.HorizontalVelocitySlackStudsPerSecond == movementIntegrity.DistanceSlackStuds
		and typeof(movementIntegrity.ResolveHorizontalVelocitySample) == "function"
		and movementIntegrity.HorizontalBudgetPolicyVersion == 1
		and movementIntegrity.HorizontalBudgetMode == "TOKEN_BUCKET_SOFT3"
		and movementIntegrity.HorizontalBudgetMultiplier == movementIntegrity.HorizontalVelocityMultiplier
		and movementIntegrity.HorizontalBudgetSlackStudsPerSecond
			== movementIntegrity.HorizontalVelocitySlackStudsPerSecond
		and movementIntegrity.HorizontalBudgetCapacityStuds == movementIntegrity.DistanceSlackStuds
		and movementIntegrity.HorizontalBudgetEpsilonStuds == 0.05
		and typeof(movementIntegrity.ResolveHorizontalBudgetSample) == "function"
		and movementIntegrity.VerticalDownwardPolicyVersion == 1
		and movementIntegrity.DownwardCorrectionPolicyVersion == 1
		and movementIntegrity.DownwardGravityStudsPerSecondSquared == 196.2
		and movementIntegrity.DownwardDistanceSlackStuds == 6
		and movementIntegrity.HardDownwardDistanceStuds == 60
		and typeof(movementIntegrity.ResolveDownwardSample) == "function"
		and movementIntegrity.SlowWallProbePolicyVersion == 1
		and movementIntegrity.AccumulatedWallProbePolicyVersion == 1
		and movementIntegrity.BurstWallProbePolicyVersion == 1
		and movementIntegrity.AirborneBurstWallProbePolicyVersion == 1
		and movementIntegrity.WallBurstMaximumDistanceStuds == movementIntegrity.HardDistanceStuds
		and movementIntegrity.AirborneWallMinimumDistanceStuds == 6
		and movementIntegrity.AirborneWallMaximumVerticalDeltaStuds == 8
		and movementIntegrity.WallMinimumDistanceStuds == 1.25
		and movementIntegrity.WallAccumulationWindowSeconds == 4
		and movementIntegrity.WallAccumulationMinimumDirectionDot == 0.95
		and typeof(movementIntegrity.ResolveWallEligibility) == "function"
		and typeof(movementIntegrity.ResolveWallSample) == "function"
		and typeof(movementIntegrity.ResolveAccumulatedWallEligibility) == "function"
		and movementIntegrity.MixedChannelRequiredSamples == 4
		and movementIntegrity.MixedChannelObservationWindowSeconds == 1.25
		and typeof(movementIntegrity.MaximumCorrectionAnchorAgeSeconds) == "number"
		and movementIntegrity.MixedChannelObservationWindowSeconds
			< movementIntegrity.MaximumCorrectionAnchorAgeSeconds
		and movementIntegrity.MixedChannelMaskBoth == 3
		and movementIntegrity.IntermittentRequiredSuspiciousSamples == 3
		and movementIntegrity.IntermittentObservationWindowSeconds == 1.25
		and movementIntegrity.IntermittentObservationWindowSeconds
			< movementIntegrity.MaximumCorrectionAnchorAgeSeconds
		and movementIntegrity.HardLockCorrectionCount == 5
		and movementIntegrity.HardLockCorrectionCount > movementIntegrity.EscalatedCorrectionCount
		and movementIntegrity.HardLockCorrectionCount <= movementIntegrity.MaximumCorrectionsPerWindow
		and movementIntegrity.HardCorrectionWindowSeconds == 30
		and typeof(movementIntegrity.ActionOrder) == "table"
		and #movementIntegrity.ActionOrder == 6
		and typeof(movementIntegrity.IsActionId) == "function"
		and typeof(movementIntegrity.VehicleTypeOrder) == "table"
		and #movementIntegrity.VehicleTypeOrder == 2
		and typeof(movementIntegrity.IsManagedVehicleSeatIdentity) == "function"
		and typeof(movementIntegrity.ResolveVehicleExitPolicy) == "function"
		and typeof(movementIntegrity.ResolveActionPose) == "function"
		and typeof(movementIntegrity.ResolveMixedEvidence) == "function"
		and typeof(movementIntegrity.ResolveIntermittentEvidence) == "function"
		and typeof(movementIntegrity.ResolveEnforcementAction) == "function"
		and typeof(movementIntegrity.ResolveHardCorrectionWindow) == "function"
		and typeof(movementIntegrity.TraversalModeOrder) == "table"
		and #movementIntegrity.TraversalModeOrder == 3
		and typeof(movementIntegrity.ResolveTraversalExemption) == "function"
	if movementActionGuardValid then
		local resolveRootPhysics: any = movementIntegrity.ResolveRootPhysicsState
		local cleanOk, clean = pcall(resolveRootPhysics, false, 18, 2)
		local anchoredOk, anchored = pcall(resolveRootPhysics, true, 0, 0)
		local linearOk, linear = pcall(
			resolveRootPhysics,
			false,
			movementIntegrity.MaximumRootLinearVelocity + 0.01,
			0
		)
		local angularOk, angular = pcall(
			resolveRootPhysics,
			false,
			0,
			movementIntegrity.MaximumRootAngularVelocity + 0.01
		)
		movementActionGuardValid = cleanOk
			and typeof(clean) == "table"
			and clean.Valid == true
			and clean.Code == "ROOT_OK"
			and clean.RepairAnchored == false
			and anchoredOk
			and typeof(anchored) == "table"
			and anchored.Valid == false
			and anchored.Hard == true
			and anchored.RepairAnchored == true
			and anchored.Code == "ROOT_ANCHORED"
			and linearOk
			and typeof(linear) == "table"
			and linear.Valid == false
			and linear.Code == "ROOT_LINEAR_LIMIT"
			and linear.RepairAnchored == false
			and angularOk
			and typeof(angular) == "table"
			and angular.Valid == false
			and angular.Code == "ROOT_ANGULAR_LIMIT"
	end
	if movementActionGuardValid then
		local isActionId: any = movementIntegrity.IsActionId
		for _, actionId in {
			"FIRE_WEAPON",
			"RELOAD_WEAPON",
			"THROW_TACTICAL",
			"SPOT",
			"VEHICLE_ENTER",
			"REVIVE_BEGIN",
		} do
			local ok, accepted = pcall(isActionId, actionId)
			if not ok or accepted ~= true then
				movementActionGuardValid = false
				break
			end
		end
		local unknownOk, unknownAccepted = pcall(isActionId, "CLIENT_TELEPORT")
		if not unknownOk or unknownAccepted == true then
			movementActionGuardValid = false
		end
	end
	if movementActionGuardValid then
		local seatIdentity: any = movementIntegrity.IsManagedVehicleSeatIdentity
		local exitPolicy: any = movementIntegrity.ResolveVehicleExitPolicy
		local managedSeatOk, managedSeat = pcall(
			seatIdentity,
			"VEH-1",
			"Tank",
			"VEH-1",
			"Tank",
			true
		)
		local mismatchedSeatOk, mismatchedSeat = pcall(
			seatIdentity,
			"VEH-1",
			"Tank",
			"VEH-2",
			"Tank",
			true
		)
		local authorizedExitOk, authorizedExit = pcall(exitPolicy, true, true, true, false, false)
		local correctedExitOk, correctedExit = pcall(exitPolicy, false, false, false, true, false)
		local preservedExitOk, preservedExit = pcall(exitPolicy, false, false, false, false, true)
		local lockedExitOk, lockedExit = pcall(exitPolicy, false, false, false, false, false)
		movementActionGuardValid = movementIntegrity.VehicleTypeOrder[1] == "Tank"
			and movementIntegrity.VehicleTypeOrder[2] == "Jet"
			and managedSeatOk
			and managedSeat == true
			and mismatchedSeatOk
			and mismatchedSeat == false
			and authorizedExitOk
			and authorizedExit == "AUTHORIZE_RELOCATION"
			and correctedExitOk
			and correctedExit == "CORRECT_UNAUTHORIZED"
			and preservedExitOk
			and preservedExit == "PRESERVE_SERVER_TRANSITION"
			and lockedExitOk
			and lockedExit == "HARD_LOCK_UNAUTHORIZED"
	end
	if movementActionGuardValid then
		local resolveNetworkOwnershipLease: any = movementIntegrity.ResolveNetworkOwnershipLease
		local automaticOk, automatic = pcall(resolveNetworkOwnershipLease, false, false, false)
		local quarantineOk, quarantine = pcall(resolveNetworkOwnershipLease, true, false, false)
		local hardLockOk, hardLock = pcall(resolveNetworkOwnershipLease, false, false, true)
		local burstOk, burst = pcall(resolveNetworkOwnershipLease, true, true, true)
		movementActionGuardValid = movementIntegrity.NetworkOwnershipModeOrder[1] == "AUTO"
			and movementIntegrity.NetworkOwnershipModeOrder[2] == "SERVER"
			and automaticOk
			and typeof(automatic) == "table"
			and automatic.Valid == true
			and automatic.Mode == "AUTO"
			and automatic.ForceServer == false
			and quarantineOk
			and typeof(quarantine) == "table"
			and quarantine.Valid == true
			and quarantine.Code == "CORRECTION_QUARANTINE"
			and quarantine.Mode == "SERVER"
			and quarantine.ForceServer == true
			and hardLockOk
			and typeof(hardLock) == "table"
			and hardLock.Valid == true
			and hardLock.Code == "ENFORCEMENT_HARD_LOCK"
			and hardLock.Mode == "SERVER"
			and hardLock.ForceServer == true
			and burstOk
			and typeof(burst) == "table"
			and burst.Valid == true
			and burst.Code == "BURST_LOCK"
			and burst.Mode == "SERVER"
			and burst.ForceServer == true
	end
	if movementActionGuardValid then
		local resolveHorizontalVelocitySample: any = movementIntegrity.ResolveHorizontalVelocitySample
		local allowedSpeed = 18 * movementIntegrity.HorizontalVelocityMultiplier
			+ movementIntegrity.HorizontalVelocitySlackStudsPerSecond
		local cleanOk, clean = pcall(resolveHorizontalVelocitySample, allowedSpeed, 18, 0)
		local excessOk, excess = pcall(resolveHorizontalVelocitySample, allowedSpeed + 0.01, 18, 0)
		local graceOk, grace = pcall(resolveHorizontalVelocitySample, 100, 18, 0.1)
		movementActionGuardValid = cleanOk
			and typeof(clean) == "table"
			and clean.Eligible == true
			and clean.Code == "OK"
			and clean.Suspicious == false
			and clean.Hard == false
			and excessOk
			and typeof(excess) == "table"
			and excess.Eligible == true
			and excess.Code == "HORIZONTAL_VELOCITY"
			and excess.Suspicious == true
			and excess.Hard == false
			and graceOk
			and typeof(grace) == "table"
			and grace.Eligible == false
			and grace.Code == "GRACE"
	end
	if movementActionGuardValid then
		local traversalModes: any = movementIntegrity.TraversalModeOrder
		local resolveTraversalExemption: any = movementIntegrity.ResolveTraversalExemption
		local climbWithoutEnvironmentOk, climbWithoutEnvironment = pcall(
			resolveTraversalExemption,
			"CLIMBING",
			false
		)
		local climbWithEnvironmentOk, climbWithEnvironment = pcall(
			resolveTraversalExemption,
			"CLIMBING",
			true
		)
		local swimWithoutEnvironmentOk, swimWithoutEnvironment = pcall(
			resolveTraversalExemption,
			"SWIMMING",
			false
		)
		local swimWithEnvironmentOk, swimWithEnvironment = pcall(
			resolveTraversalExemption,
			"SWIMMING",
			true
		)
		movementActionGuardValid = traversalModes[1] == "NONE"
			and traversalModes[2] == "CLIMBING"
			and traversalModes[3] == "SWIMMING"
			and climbWithoutEnvironmentOk
			and typeof(climbWithoutEnvironment) == "table"
			and climbWithoutEnvironment.Code == "CLIMBING_UNCORROBORATED"
			and climbWithoutEnvironment.Exempt == false
			and climbWithEnvironmentOk
			and typeof(climbWithEnvironment) == "table"
			and climbWithEnvironment.Code == "CLIMBING_CORROBORATED"
			and climbWithEnvironment.Exempt == true
			and swimWithoutEnvironmentOk
			and typeof(swimWithoutEnvironment) == "table"
			and swimWithoutEnvironment.Code == "SWIMMING_UNCORROBORATED"
			and swimWithoutEnvironment.Exempt == false
			and swimWithEnvironmentOk
			and typeof(swimWithEnvironment) == "table"
			and swimWithEnvironment.Code == "SWIMMING_CORROBORATED"
			and swimWithEnvironment.Exempt == true
	end
	if movementActionGuardValid then
		local resolveActionPose: any = movementIntegrity.ResolveActionPose
		local cleanOk, clean = pcall(
			resolveActionPose,
			0.25,
			true,
			2.5,
			0.5,
			4,
			0,
			18,
			0,
			0,
			true,
			false
		)
		local hardOk, hard = pcall(
			resolveActionPose,
			0.25,
			true,
			2.5,
			0.5,
			80,
			0,
			18,
			0,
			0,
			true,
			false
		)
		movementActionGuardValid = cleanOk
			and typeof(clean) == "table"
			and clean.Eligible == true
			and clean.Code == "OK"
			and hardOk
			and typeof(hard) == "table"
			and hard.Eligible == false
			and hard.Hard == true
			and hard.Code == "HARD_SPEED"
			and hard.Channel == "HORIZONTAL"
	end
	if movementActionGuardValid then
		local resolveDownwardSample: any = movementIntegrity.ResolveDownwardSample
		local resolveEnforcementAction: any = movementIntegrity.ResolveEnforcementAction
		local resolveHardCorrectionWindow: any = movementIntegrity.ResolveHardCorrectionWindow
		local hardDownwardSampleOk, hardDownwardSample = pcall(
			resolveDownwardSample,
			-80,
			0.25,
			0,
			0,
			true,
			true,
			false,
			0
		)
		local hardDownwardOk = false
		local hardDownward = nil
		if hardDownwardSampleOk and typeof(hardDownwardSample) == "table" then
			hardDownwardOk, hardDownward = pcall(
				resolveEnforcementAction,
				"VERTICAL",
				hardDownwardSample.Code,
				hardDownwardSample.Suspicious,
				hardDownwardSample.Hard,
				true,
				0,
				31
			)
		end
		local softDownwardDistanceOk, softDownwardDistance = pcall(
			resolveEnforcementAction,
			"VERTICAL",
			"DOWNWARD_DISTANCE",
			true,
			false,
			true,
			2,
			10
		)
		local softDownwardVelocityOk, softDownwardVelocity = pcall(
			resolveEnforcementAction,
			"VERTICAL",
			"DOWNWARD_VELOCITY",
			true,
			false,
			true,
			2,
			10
		)
		local sustainedSpeedOk, sustainedSpeed = pcall(
			resolveEnforcementAction,
			"HORIZONTAL",
			"SPEED",
			true,
			false,
			true,
			0,
			31
		)
		local sustainedHoverOk, sustainedHover = pcall(
			resolveEnforcementAction,
			"VERTICAL",
			"HOVER",
			true,
			false,
			true,
			0,
			31
		)
		local singleSpeedOk, singleSpeed = pcall(
			resolveEnforcementAction,
			"HORIZONTAL",
			"SPEED",
			false,
			false,
			true,
			0,
			31
		)
		local unauthorizedVehicleOk, unauthorizedVehicle = pcall(
			resolveEnforcementAction,
			"INTEGRITY",
			"UNAUTHORIZED_VEHICLE_TRANSITION",
			true,
			true,
			true,
			0,
			31
		)
		local burstHardOk, burstHard = pcall(
			resolveHardCorrectionWindow,
			true,
			movementIntegrity.HardLockCorrectionCount - 1,
			1
		)
		local burstSoftOk, burstSoft = pcall(
			resolveHardCorrectionWindow,
			false,
			movementIntegrity.HardLockCorrectionCount - 1,
			1
		)
		movementActionGuardValid = hardDownwardSampleOk
			and typeof(hardDownwardSample) == "table"
			and hardDownwardSample.Eligible == true
			and hardDownwardSample.Suspicious == true
			and hardDownwardSample.Hard == true
			and hardDownwardSample.Code == "HARD_DOWNWARD_TELEPORT"
			and hardDownwardOk
			and typeof(hardDownward) == "table"
			and hardDownward.ShouldCorrect == true
			and hardDownward.Code == "CORRECT"
			and hardDownward.CommitWindow == true
			and softDownwardDistanceOk
			and typeof(softDownwardDistance) == "table"
			and softDownwardDistance.ShouldCorrect == false
			and softDownwardDistance.Code == "OBSERVE_ONLY"
			and softDownwardDistance.CommitWindow == false
			and softDownwardVelocityOk
			and typeof(softDownwardVelocity) == "table"
			and softDownwardVelocity.ShouldCorrect == false
			and softDownwardVelocity.Code == "OBSERVE_ONLY"
			and softDownwardVelocity.CommitWindow == false
			and sustainedSpeedOk
			and typeof(sustainedSpeed) == "table"
			and sustainedSpeed.ShouldCorrect == true
			and sustainedSpeed.Code == "CORRECT"
			and sustainedHoverOk
			and typeof(sustainedHover) == "table"
			and sustainedHover.ShouldCorrect == true
			and sustainedHover.Code == "CORRECT"
			and singleSpeedOk
			and typeof(singleSpeed) == "table"
			and singleSpeed.ShouldCorrect == false
			and singleSpeed.Code == "NO_NEW_INCIDENT"
			and unauthorizedVehicleOk
			and typeof(unauthorizedVehicle) == "table"
			and unauthorizedVehicle.ShouldCorrect == true
			and unauthorizedVehicle.Code == "CORRECT"
			and burstHardOk
			and typeof(burstHard) == "table"
			and burstHard.Eligible == true
			and burstHard.ShouldHardLock == true
			and burstHard.Code == "HARD_LOCK_CORRECT"
			and burstHard.NextWindowCount == movementIntegrity.HardLockCorrectionCount
			and burstSoftOk
			and typeof(burstSoft) == "table"
			and burstSoft.Eligible == true
			and burstSoft.ShouldHardLock == false
			and burstSoft.Code == "SOFT_IGNORED"
			and burstSoft.NextWindowCount == movementIntegrity.HardLockCorrectionCount - 1
			and burstSoft.CommitWindow == false
	end
	if not movementActionGuardValid then
		violate("MOVEMENT_ACTION_GUARD_INVALID")
	end

	local defenders = ReleaseBalanceSpec.BuildDefenderProfiles(loadouts, shop)
	if #defenders ~= #loadouts * 2 or #defenders ~= 6 then
		violate("DEFENDER_PROFILE_INCOMPLETE")
	end
	local minimumBaseHealth = math.huge
	local maximumBaseHealth = 0
	local minimumBaseWalkSpeed = math.huge
	local maximumBaseWalkSpeed = 0
	local minimumReinforcedHealth = math.huge
	for _, defender in defenders do
		if defender.ArmorId == "ARMOR_STANDARD" then
			minimumBaseHealth = math.min(minimumBaseHealth, defender.MaxHealth)
			maximumBaseHealth = math.max(maximumBaseHealth, defender.MaxHealth)
			minimumBaseWalkSpeed = math.min(minimumBaseWalkSpeed, defender.WalkSpeed)
			maximumBaseWalkSpeed = math.max(maximumBaseWalkSpeed, defender.WalkSpeed)
		elseif defender.ArmorId == "ARMOR_REINFORCED" then
			minimumReinforcedHealth = math.min(minimumReinforcedHealth, defender.MaxHealth)
			local healthFraction = defender.ArmorHealthBonus / defender.BaseHealth
			if healthFraction > thresholds.LargeArmorHealthFraction
				and defender.ArmorWalkSpeedMultiplier > thresholds.LargeArmorMaximumWalkSpeedMultiplier
			then
				find("ARMOR_SPEED_TRADEOFF_WEAK")
			end
		end
	end
	if minimumBaseHealth < math.huge then
		if maximumBaseHealth / minimumBaseHealth > thresholds.MaximumBaseHealthRatio then
			find("BASE_HEALTH_SPREAD_HIGH")
		end
		if maximumBaseWalkSpeed / minimumBaseWalkSpeed > thresholds.MaximumBaseWalkSpeedRatio then
			find("BASE_SPEED_SPREAD_HIGH")
		end
	end

	local matchupByKey: { [string]: InfantryMatchup } = {}
	local worstReinforcedCapacity: { [string]: number } = {}
	for _, loadout in loadouts do
		local player = loadout.Player
		local weapon = loadout.Weapon
		local weaponValid = typeof(loadout.Id) == "string" and typeof(player) == "table" and typeof(weapon) == "table"
			and validPositive(player.MaxHealth) and validPositive(player.WalkSpeed)
			and validPositive(weapon.Damage) and validPositive(weapon.HeadshotMultiplier)
			and validPositive(weapon.FireInterval) and validPositive(weapon.MagazineSize)
			and weapon.MagazineSize == math.floor(weapon.MagazineSize)
			and validPositive(weapon.ReloadSeconds) and validPositive(weapon.Range)
			and validPositive(weapon.VehicleDamageMultiplier)
		if not weaponValid then
			violate("INVALID_WEAPON_OR_PLAYER_NUMERIC")
		else
			if minimumBaseHealth < math.huge
				and weapon.Damage * weapon.HeadshotMultiplier
					> minimumBaseHealth * thresholds.HeadshotMaximumBaseHealthFraction
			then
				find("HEADSHOT_MARGIN_LOW")
			end
			for _, defender in defenders do
				local body = ReleaseBalanceSpec.ResolveDuel(weapon.Damage, weapon.FireInterval, defender.MaxHealth)
				local head = ReleaseBalanceSpec.ResolveDuel(
					weapon.Damage * weapon.HeadshotMultiplier,
					weapon.FireInterval,
					defender.MaxHealth
				)
				if not body or not head then
					violate("MATCHUP_RESOLUTION_FAILED")
				else
					local capacity = math.floor(weapon.MagazineSize / body.Shots)
					local metric: InfantryMatchup = {
						AttackerId = loadout.Id,
						DefenderId = defender.LoadoutId,
						ArmorId = defender.ArmorId,
						Health = defender.MaxHealth,
						BodyShots = body.Shots,
						BodyTTKSeconds = body.TTKSeconds,
						HeadShots = head.Shots,
						HeadTTKSeconds = head.TTKSeconds,
						MagazineKillCapacity = capacity,
					}
					table.insert(matchups, metric)
					matchupByKey[loadout.Id .. ":" .. defender.LoadoutId .. ":" .. defender.ArmorId] = metric
					if body.Shots < thresholds.MinimumBodyShots or body.Shots > thresholds.MaximumBodyShots then
						violate("BODY_STK_OUT_OF_HARD_RANGE")
					end
					if head.Shots < 2 then
						violate("HEADSHOT_ONE_SHOT")
					end
					if defender.ArmorId == "ARMOR_STANDARD" and head.Shots >= body.Shots then
						find("HEADSHOT_NO_STK_GAIN")
					end
					if defender.ArmorId == "ARMOR_REINFORCED" then
						if capacity < thresholds.MinimumReinforcedMagazineKills then
							violate("REINFORCED_MAGAZINE_CAPACITY_LOW")
						end
						worstReinforcedCapacity[loadout.Id] = math.min(
							worstReinforcedCapacity[loadout.Id] or math.huge,
							capacity
						)
					end
				end
			end
		end
	end

	for _, reinforced in matchups do
		if reinforced.ArmorId == "ARMOR_REINFORCED" then
			local standard = matchupByKey[
				reinforced.AttackerId .. ":" .. reinforced.DefenderId .. ":ARMOR_STANDARD"
			]
			if standard then
				if reinforced.BodyShots - standard.BodyShots > thresholds.MaximumArmorBodyShotIncrease then
					find("ARMOR_BODY_STK_SPIKE")
				end
				if standard.BodyTTKSeconds > 0
					and reinforced.BodyTTKSeconds / standard.BodyTTKSeconds > thresholds.MaximumArmorTTKRatio
				then
					find("ARMOR_TTK_SPIKE")
				end
				if reinforced.BodyTTKSeconds > thresholds.MaximumReinforcedBodyTTKSeconds then
					find("REINFORCED_TTK_HIGH")
				end
			end
		end
	end
	for loadoutId, requiredCapacity in roleMinimumMagazineKills do
		local actualCapacity = worstReinforcedCapacity[loadoutId]
		if actualCapacity and actualCapacity < requiredCapacity then
			find("ROLE_MAGAZINE_CAPACITY_LOW")
		end
	end

	local minimumBaseDistance = if ReleaseBalanceSpec.IsFiniteNumber(input.MinimumBaseDistance)
		then input.MinimumBaseDistance
		else nil
	if minimumBaseDistance and minimumBaseDistance > 0 then
		local falloff = input.InfantryDamageFalloff
		local falloffValid = false
		if typeof(falloff) == "table" and typeof(falloff.ValidateCatalog) == "function" then
			local validateCatalog: any = falloff.ValidateCatalog
			local ok, accepted = pcall(validateCatalog, loadouts)
			falloffValid = ok and accepted == true
		end
		if not falloffValid then
			for _, loadout in loadouts do
				if typeof(loadout.Weapon) == "table" and validPositive(loadout.Weapon.Range)
					and loadout.Weapon.Range > minimumBaseDistance * thresholds.MaximumNoFalloffRangeFraction
				then
					find("NO_FALLOFF_RANGE_EXCEEDS_BASELINE")
				end
			end
		end
	else
		find("MAP_RANGE_EVIDENCE_MISSING")
	end

	local vehicleConfigValid = ReleaseBalanceSpec.ValidateVehicleConfig(
		vehicles,
		input.VehicleDamageStates,
		input.VehicleAbilities
	)
	if not vehicleConfigValid then
		violate("VEHICLE_CONFIG_INVALID")
	else
		local tank = vehicles.Tank
		local jet = vehicles.Jet
		local vehicleDuels = {
			TANK_TANK = resolveVehicleDuel(tank, tank),
			TANK_JET = resolveVehicleDuel(tank, jet),
			JET_TANK = resolveVehicleDuel(jet, tank),
			JET_JET = resolveVehicleDuel(jet, jet),
		}
		for duelId, band in vehicleTTKBands do
			local duel = vehicleDuels[duelId]
			if not duel then
				violate("VEHICLE_DUEL_RESOLUTION_FAILED")
			else
				vehicleMatchupCount += 1
				if duel.TTKSeconds < band.Minimum then
					find(duelId .. "_TTK_LOW")
				elseif duel.TTKSeconds > band.Maximum then
					find(duelId .. "_TTK_HIGH")
				end
			end
		end
		if minimumReinforcedHealth < math.huge and tank.Damage >= minimumReinforcedHealth then
			find("TANK_REINFORCED_ONE_SHOT")
		end
		if minimumBaseHealth < math.huge then
			local jetInfantry = ReleaseBalanceSpec.ResolveDuel(jet.Damage, jet.FireInterval, minimumBaseHealth)
			if jetInfantry and jetInfantry.TTKSeconds < thresholds.MinimumJetInfantryTTKSeconds then
				find("JET_INFANTRY_TTK_LOW")
			end
		end
		if vehicles.RespawnSeconds < thresholds.MinimumVehicleRespawnSeconds then
			find("VEHICLE_RESPAWN_TOO_FAST")
		end
		for _, loadout in loadouts do
			local weapon = loadout.Weapon
			if typeof(weapon) == "table" and validPositive(weapon.Damage)
				and validPositive(weapon.VehicleDamageMultiplier) and validPositive(weapon.FireInterval)
				and validPositive(weapon.MagazineSize) and validPositive(weapon.ReloadSeconds)
			then
				local damage = weapon.Damage * weapon.VehicleDamageMultiplier
				local tankShots = math.ceil(tank.MaxHealth / damage)
				local jetShots = math.ceil(jet.MaxHealth / damage)
				local tankTime = ReleaseBalanceSpec.ResolveSustainedTime(
					tankShots,
					weapon.FireInterval,
					weapon.MagazineSize,
					weapon.ReloadSeconds
				)
				local jetTime = ReleaseBalanceSpec.ResolveSustainedTime(
					jetShots,
					weapon.FireInterval,
					weapon.MagazineSize,
					weapon.ReloadSeconds
				)
				if tankTime and tankTime < thresholds.MinimumInfantryTankTTKSeconds then
					find("INFANTRY_TANK_TTK_LOW")
				end
				if jetTime and jetTime < thresholds.MinimumInfantryJetTTKSeconds then
					find("INFANTRY_JET_TTK_LOW")
				end
			end
		end
	end

	local economyValid = validateEconomyConfig(economy)
	if not economyValid then
		violate("ECONOMY_CONFIG_INVALID")
	end
	local economyProgressionEvaluation: any = nil
	if typeof(economyProgression) ~= "table"
		or economyProgression.Version ~= 1
		or typeof(economyProgression.Evaluate) ~= "function"
	then
		violate("ECONOMY_PROGRESSION_INVALID")
	else
		local evaluateEconomyProgression: any = economyProgression.Evaluate
		economyProgressionEvaluation = evaluateEconomyProgression(economy, shop)
		if typeof(economyProgressionEvaluation) ~= "table"
			or economyProgressionEvaluation.Valid ~= true
			or economyProgressionEvaluation.Code ~= "OK"
			or economyProgressionEvaluation.RowCount ~= 8
		then
			violate("ECONOMY_PROGRESSION_INVALID")
		end
	end
	if typeof(shop) == "table" and typeof(shop.Items) == "table" and economyValid
	then
		local cheapestPaid = math.huge
		local cheapestPermanentWeapon = math.huge
		for _, itemId in shop.ItemOrder do
			local item = shop.Items[itemId]
			if item and item.Slot == "Vehicle" and not validPositiveInteger(item.Cost) then
				violate("VEHICLE_REQUISITION_FREE")
			end
			if item and validPositive(item.Cost) then
				cheapestPaid = math.min(cheapestPaid, item.Cost)
				if item.Slot == "Weapon" and item.OwnershipScope == "PERMANENT" then
					cheapestPermanentWeapon = math.min(cheapestPermanentWeapon, item.Cost)
				end
			end
		end
		local baseCapture = economy.Events.BASE_CAPTURE
		local roundWin = economy.Events.ROUND_WIN
		if baseCapture and roundWin and cheapestPermanentWeapon < math.huge
			and validPositive(baseCapture.Credits) and validPositive(roundWin.Credits)
			and baseCapture.Credits + roundWin.Credits > cheapestPermanentWeapon
		then
			find("FINAL_BASE_WIN_PAYOUT_TOO_HIGH")
		end
		local reserve = economy.Events.RESERVE_STIPEND
		if reserve and economy.ReserveStipend and cheapestPaid < math.huge
			and validPositive(reserve.Credits) and validPositive(economy.ReserveStipend.MaxPerRound)
			and reserve.Credits * economy.ReserveStipend.MaxPerRound >= cheapestPaid
		then
			find("RESERVE_STIPEND_BUYS_ITEM")
		end
		local elimination = economy.Events.ELIMINATION
		local vehicleEventIds: { [string]: string } = { Tank = "TANK_DESTROY", Jet = "JET_DESTROY" }
		for vehicleType, eventId in vehicleEventIds do
			local licenseId = shop.VehicleAccessByType[vehicleType]
			local license = licenseId and shop.Items[licenseId]
			local destroyEvent = economy.Events[eventId]
			if elimination and destroyEvent and license
				and validPositive(elimination.Credits) and validPositive(destroyEvent.Credits)
				and validPositive(license.Cost)
				and elimination.Credits + destroyEvent.Credits > license.Cost * 0.5
			then
				find("VEHICLE_REWARD_OVER_LICENSE_SHARE")
			end
		end
	end

	if not ReleaseBalanceSpec.IsFiniteNumber(input.VehicleLicenseMaxDeploymentsPerRound)
		or input.VehicleLicenseMaxDeploymentsPerRound < 1
	then
		find("VEHICLE_LICENSE_DEPLOYMENT_CAP_MISSING")
	end
	if not ReleaseBalanceSpec.IsFiniteNumber(input.RoundMaximumSeconds) or input.RoundMaximumSeconds <= 0 then
		find("ROUND_DURATION_CAP_MISSING")
	end
	if typeof(monetization) == "table" then
		if monetization.Enabled ~= true then
			find("MONETIZATION_DISABLED")
		end
		if monetization.ProductsEnabled ~= true then
			find("MONETIZATION_PRODUCTS_DISABLED")
		end
		local configured = 0
		if typeof(monetization.PassOrder) == "table" and typeof(monetization.Passes) == "table" then
			local isValidPassId: any = monetization.IsValidPassId
			for _, passKey in monetization.PassOrder do
				local pass = monetization.Passes[passKey]
				if pass and typeof(monetization.IsValidPassId) == "function"
					and isValidPassId(pass.PassId)
				then
					configured += 1
				end
			end
			if configured ~= #monetization.PassOrder then
				find("MONETIZATION_PASS_IDS_MISSING")
			end
		end
		local configuredProducts = 0
		if typeof(monetization.ProductOrder) == "table" and typeof(monetization.Products) == "table" then
			local isValidProductId: any = monetization.IsValidProductId
			for _, productKey in monetization.ProductOrder do
				local product = monetization.Products[productKey]
				if product and typeof(monetization.IsValidProductId) == "function"
					and isValidProductId(product.ProductId)
				then
					configuredProducts += 1
				end
			end
			if configuredProducts ~= #monetization.ProductOrder then
				find("MONETIZATION_PRODUCT_IDS_MISSING")
			end
		end
	end

	local evidence: any = if typeof(input.Evidence) == "table" then input.Evidence else {}
	if evidence.RuntimePassed ~= true or evidence.MultiplayerPassed ~= true then
		find("ENGINE_EVIDENCE_MISSING")
	end
	if evidence.MobilePassed ~= true or evidence.ControllerPassed ~= true or evidence.PerformancePassed ~= true then
		find("DEVICE_EVIDENCE_MISSING")
	end
	if evidence.HighLatencyPassed ~= true then
		find("NETWORK_EVIDENCE_MISSING")
	end
	if evidence.PublishedPersistencePassed ~= true or evidence.RealRobuxPassed ~= true then
		find("PRODUCTION_SERVICES_EVIDENCE_MISSING")
	end
	if not ReleaseBalanceSpec.IsFiniteNumber(evidence.LiveMatchCount)
		or evidence.LiveMatchCount < ReleaseBalanceSpec.RequiredLiveMatches
	then
		find("LIVE_MATCH_EVIDENCE_MISSING")
	end

	table.sort(violations)
	table.sort(findings)
	local hardLimitsPassed = #violations == 0
	local productionReady = false
	local code = if not hardLimitsPassed
		then "SOURCE_HARD_LIMIT_FAILED"
		else "SOURCE_PASS_REVIEW_REQUIRED"
	return {
		Mode = ReleaseBalanceSpec.Mode,
		Code = code,
		HardLimitsPassed = hardLimitsPassed,
		ProductionReady = productionReady,
		ViolationCodes = violations,
		FindingCodes = findings,
		DefenderCount = #defenders,
		InfantryMatchupCount = #matchups,
		VehicleMatchupCount = vehicleMatchupCount,
		InfantryMatchups = matchups,
		MinimumBaseHealth = if minimumBaseHealth < math.huge then minimumBaseHealth else nil,
		MinimumReinforcedHealth = if minimumReinforcedHealth < math.huge then minimumReinforcedHealth else nil,
		MinimumBaseDistance = minimumBaseDistance,
		EconomyProgressionRowCount = if economyProgressionEvaluation
			and economyProgressionEvaluation.Valid == true
			then economyProgressionEvaluation.RowCount else 0,
		EconomyFirstUpgradeActiveSeconds = if economyProgressionEvaluation
			and economyProgressionEvaluation.Valid == true
			then economyProgressionEvaluation.FirstUpgradeActiveSeconds else 0,
		EconomyMaximumPaidActiveSeconds = if economyProgressionEvaluation
			and economyProgressionEvaluation.Valid == true
			then economyProgressionEvaluation.MaximumPaidActiveSeconds else 0,
		EconomyMaximumEliminations = if economyProgressionEvaluation
			and economyProgressionEvaluation.Valid == true
			then economyProgressionEvaluation.MaximumEliminations else 0,
		EconomyReserveRoundCredits = if economyProgressionEvaluation
			and economyProgressionEvaluation.Valid == true
			then economyProgressionEvaluation.ReserveRoundCredits else 0,
	}
end

return ReleaseBalanceSpec
