--!strict

export type Profile = {
	Version: number,
	CatalogVersion: number,
	Credits: number,
	OwnedItemIds: { string },
	Equipped: { [string]: string },
	ProcessedReceiptIds: { string },
}

export type NormalizeInfo = {
	SourceVersion: number,
	Migrated: boolean,
	IsNew: boolean,
	Valid: boolean,
}

local PersistenceSchema = {
	Version = 2,
	MaxCredits = 2_000_000,
	MaxProcessedReceiptIds = 4_096,
	MaxReceiptIdLength = 128,
	MaxReceiptCreditGrant = 10_000,
	PersistedSlots = { "Armor", "Tactical" },
}

local function safeCredits(value): number
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return 0
	end
	return math.clamp(math.floor(value), 0, PersistenceSchema.MaxCredits)
end

local function candidateFromLegacy(raw: any): any
	local equipped: any = if typeof(raw.Equipped) == "table" then raw.Equipped else {}
	return {
		Credits = raw.Credits or raw.credits,
		OwnedItemIds = raw.OwnedItemIds or raw.owned or raw.Owned,
		Equipped = {
			Armor = equipped.Armor or raw.EquippedArmorId or raw.equippedArmorId,
			Tactical = equipped.Tactical or raw.EquippedTacticalId or raw.equippedTacticalId,
		},
	}
end

local function normalizeReceiptIds(raw: any): ({ string }, boolean)
	if raw == nil then
		return {}, true
	end
	if typeof(raw) ~= "table" then
		return {}, false
	end
	local count = 0
	for index in pairs(raw) do
		if typeof(index) ~= "number"
			or index < 1
			or index ~= math.floor(index)
			or index > PersistenceSchema.MaxProcessedReceiptIds
		then
			return {}, false
		end
		count += 1
	end
	if count ~= #raw or count > PersistenceSchema.MaxProcessedReceiptIds then
		return {}, false
	end
	local result = {}
	local seen = {}
	for index = 1, count do
		local receiptId = raw[index]
		if typeof(receiptId) ~= "string"
			or receiptId == ""
			or #receiptId > PersistenceSchema.MaxReceiptIdLength
			or seen[receiptId]
		then
			return {}, false
		end
		seen[receiptId] = true
		table.insert(result, receiptId)
	end
	return result, true
end

local function defaultOwned(shopSpec: any): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for _, itemId in shopSpec.ItemOrder do
		local item = shopSpec.Items[itemId]
		if item and item.DefaultOwned == true and item.OwnershipScope == "PERMANENT" then
			owned[itemId] = true
		end
	end
	return owned
end

local function canonicalProfile(candidate: any, shopSpec: any, inferEquippedOwnership: boolean): (Profile, boolean)
	local owned = defaultOwned(shopSpec)
	local rawOwned = candidate.OwnedItemIds
	if typeof(rawOwned) == "table" then
		for _, itemId in rawOwned do
			local item = if typeof(itemId) == "string" then shopSpec.Items[itemId] else nil
			if item and item.OwnershipScope == "PERMANENT" then
				owned[itemId] = true
			end
		end
	end

	local rawEquipped: any = if typeof(candidate.Equipped) == "table" then candidate.Equipped else {}
	if inferEquippedOwnership then
		for _, slot in PersistenceSchema.PersistedSlots do
			local itemId = rawEquipped[slot]
			local item = typeof(itemId) == "string" and shopSpec.Items[itemId] or nil
			if item and item.OwnershipScope == "PERMANENT" and item.Slot == slot and item.Equipable ~= false then
				owned[itemId] = true
			end
		end
	end

	local ownedItemIds = {}
	for _, itemId in shopSpec.ItemOrder do
		if owned[itemId] then
			table.insert(ownedItemIds, itemId)
		end
	end

	local equipped = {}
	for _, slot in PersistenceSchema.PersistedSlots do
		local itemId = rawEquipped[slot]
		local item = typeof(itemId) == "string" and shopSpec.Items[itemId] or nil
		if item
			and item.OwnershipScope == "PERMANENT"
			and owned[itemId]
			and item.Slot == slot
			and item.Equipable ~= false
		then
			equipped[slot] = itemId
		else
			local defaultId = shopSpec.DefaultEquipped[slot]
			if defaultId and owned[defaultId] then
				equipped[slot] = defaultId
			end
		end
	end

	local processedReceiptIds, receiptsValid = normalizeReceiptIds(candidate.ProcessedReceiptIds)
	return {
		Version = PersistenceSchema.Version,
		CatalogVersion = tonumber(shopSpec.Version) or 0,
		Credits = safeCredits(candidate.Credits),
		OwnedItemIds = ownedItemIds,
		Equipped = equipped,
		ProcessedReceiptIds = processedReceiptIds,
	}, receiptsValid
end

function PersistenceSchema.Normalize(raw: any, shopSpec: any): (Profile, NormalizeInfo)
	local info: NormalizeInfo = {
		SourceVersion = 0,
		Migrated = false,
		IsNew = raw == nil,
		Valid = true,
	}
	local candidate: any = {}
	local inferEquippedOwnership = false
	if raw == nil then
		candidate = {}
	elseif typeof(raw) ~= "table" then
		info.Valid = false
	elseif raw.Version == PersistenceSchema.Version then
		info.SourceVersion = PersistenceSchema.Version
		candidate = raw
		if raw.CatalogVersion ~= shopSpec.Version then
			info.Migrated = true
		end
	elseif raw.Version == 1 then
		info.SourceVersion = 1
		info.Migrated = true
		candidate = raw
	elseif raw.Version == nil or raw.Version == 0 then
		info.SourceVersion = 0
		info.Migrated = true
		candidate = candidateFromLegacy(raw)
		inferEquippedOwnership = true
	else
		info.SourceVersion = if typeof(raw.Version) == "number" then raw.Version else -1
		info.Valid = false
	end
	local profile, receiptsValid = canonicalProfile(candidate, shopSpec, inferEquippedOwnership)
	if not receiptsValid then
		info.Valid = false
	end
	return profile, info
end

function PersistenceSchema.Serialize(
	economySnapshot: any,
	shopSnapshot: any,
	shopSpec: any,
	processedReceiptIds: any?
): Profile
	local profile = PersistenceSchema.Normalize({
		Version = PersistenceSchema.Version,
		Credits = economySnapshot and economySnapshot.Credits or 0,
		OwnedItemIds = shopSnapshot and shopSnapshot.OwnedItemIds or {},
		Equipped = shopSnapshot and shopSnapshot.Equipped or {},
		ProcessedReceiptIds = processedReceiptIds or {},
	}, shopSpec)
	return profile
end

function PersistenceSchema.ContainsReceipt(processedReceiptIds: any, purchaseId: any): boolean
	if typeof(purchaseId) ~= "string" or purchaseId == "" then
		return false
	end
	local normalized, valid = normalizeReceiptIds(processedReceiptIds)
	if not valid then
		return false
	end
	for _, receiptId in normalized do
		if receiptId == purchaseId then
			return true
		end
	end
	return false
end

local function cloneProfile(profile: Profile): Profile
	local ownedItemIds = {}
	for _, itemId in profile.OwnedItemIds do
		table.insert(ownedItemIds, itemId)
	end
	local equipped = {}
	for slot, itemId in profile.Equipped do
		equipped[slot] = itemId
	end
	local processedReceiptIds = {}
	for _, receiptId in profile.ProcessedReceiptIds do
		table.insert(processedReceiptIds, receiptId)
	end
	return {
		Version = profile.Version,
		CatalogVersion = profile.CatalogVersion,
		Credits = profile.Credits,
		OwnedItemIds = ownedItemIds,
		Equipped = equipped,
		ProcessedReceiptIds = processedReceiptIds,
	}
end

function PersistenceSchema.ApplyCreditReceipt(
	profile: any,
	purchaseId: any,
	creditAmount: any
): (Profile?, boolean, string)
	if typeof(profile) ~= "table"
		or profile.Version ~= PersistenceSchema.Version
		or typeof(profile.Credits) ~= "number"
		or profile.Credits ~= math.floor(profile.Credits)
		or profile.Credits < 0
		or profile.Credits > PersistenceSchema.MaxCredits
		or typeof(profile.OwnedItemIds) ~= "table"
		or typeof(profile.Equipped) ~= "table"
	then
		return nil, false, "PROFILE_INVALID"
	end
	if typeof(purchaseId) ~= "string"
		or purchaseId == ""
		or #purchaseId > PersistenceSchema.MaxReceiptIdLength
	then
		return nil, false, "PURCHASE_ID_INVALID"
	end
	if typeof(creditAmount) ~= "number"
		or creditAmount ~= creditAmount
		or math.abs(creditAmount) == math.huge
		or creditAmount ~= math.floor(creditAmount)
		or creditAmount <= 0
		or creditAmount > PersistenceSchema.MaxReceiptCreditGrant
	then
		return nil, false, "CREDIT_AMOUNT_INVALID"
	end

	local processedReceiptIds, receiptsValid = normalizeReceiptIds(profile.ProcessedReceiptIds)
	if not receiptsValid then
		return nil, false, "RECEIPT_LEDGER_INVALID"
	end
	local canonical = cloneProfile({
		Version = profile.Version,
		CatalogVersion = profile.CatalogVersion,
		Credits = profile.Credits,
		OwnedItemIds = profile.OwnedItemIds,
		Equipped = profile.Equipped,
		ProcessedReceiptIds = processedReceiptIds,
	})
	if PersistenceSchema.ContainsReceipt(processedReceiptIds, purchaseId) then
		return canonical, false, "ALREADY_PROCESSED"
	end
	if #processedReceiptIds >= PersistenceSchema.MaxProcessedReceiptIds then
		return nil, false, "RECEIPT_LEDGER_FULL"
	end
	if profile.Credits + creditAmount > PersistenceSchema.MaxCredits then
		return nil, false, "CREDIT_CAP_EXCEEDED"
	end
	canonical.Credits += creditAmount
	table.insert(canonical.ProcessedReceiptIds, purchaseId)
	return canonical, true, "GRANTED"
end

function PersistenceSchema.ResolveReceiptBalance(
	baseCredits: any,
	persistedCredits: any,
	currentCredits: any,
	creditAmount: any
): (number?, string)
	for _, value in { baseCredits, persistedCredits, currentCredits, creditAmount } do
		if typeof(value) ~= "number"
			or value ~= value
			or math.abs(value) == math.huge
			or value ~= math.floor(value)
		then
			return nil, "BALANCE_INVALID"
		end
	end
	if baseCredits < 0
		or baseCredits > PersistenceSchema.MaxCredits
		or persistedCredits < 0
		or persistedCredits > PersistenceSchema.MaxCredits
		or currentCredits < 0
		or currentCredits > PersistenceSchema.MaxCredits
		or creditAmount <= 0
		or creditAmount > PersistenceSchema.MaxReceiptCreditGrant
		or persistedCredits ~= baseCredits + creditAmount
	then
		return nil, "BALANCE_MISMATCH"
	end
	local target = persistedCredits + (currentCredits - baseCredits)
	if target > PersistenceSchema.MaxCredits then
		return PersistenceSchema.MaxCredits, "CLAMPED"
	end
	if target < 0 then
		return nil, "BALANCE_MISMATCH"
	end
	return target, "OK"
end

return PersistenceSchema
