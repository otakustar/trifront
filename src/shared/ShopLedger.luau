--!strict

export type Snapshot = {
	OwnedItemIds: { string },
	Equipped: { [string]: string },
	Revision: number,
}

export type Hydration = {
	OwnedItemIds: { string },
	Equipped: { [string]: string },
}

export type LedgerItem = {
	DefaultOwned: boolean,
	Slot: string,
	Equipable: boolean?,
	OwnershipScope: string,
}

export type LedgerSpec = {
	ItemOrder: { string },
	DefaultEquipped: { [string]: string },
	Items: { [string]: LedgerItem },
}

export type Ledger = {
	Spec: LedgerSpec,
	Owned: { [string]: boolean },
	Equipped: { [string]: string },
	Revision: number,
	IsOwned: (self: Ledger, itemId: string) -> boolean,
	Own: (self: Ledger, itemId: string) -> boolean,
	Equip: (self: Ledger, itemId: string) -> (boolean, string),
	Hydrate: (self: Ledger, snapshot: Hydration) -> (),
	ResetRoundOwnership: (self: Ledger) -> number,
	Snapshot: (self: Ledger) -> Snapshot,
	PersistenceSnapshot: (self: Ledger) -> Snapshot,
}

local ShopLedger = {}
ShopLedger.__index = ShopLedger

function ShopLedger.new(shopSpec: LedgerSpec): Ledger
	local owned = {}
	for _, itemId in shopSpec.ItemOrder do
		local item = shopSpec.Items[itemId]
		if item and item.DefaultOwned == true then
			owned[itemId] = true
		end
	end
	local equipped = {}
	for slot, itemId in shopSpec.DefaultEquipped do
		if owned[itemId] then
			equipped[slot] = itemId
		end
	end
	return setmetatable({
		Spec = shopSpec,
		Owned = owned,
		Equipped = equipped,
		Revision = 0,
	}, ShopLedger) :: any
end

function ShopLedger.IsOwned(self: Ledger, itemId: string): boolean
	return self.Owned[itemId] == true
end

function ShopLedger.Own(self: Ledger, itemId: string): boolean
	if not self.Spec.Items[itemId] or self.Owned[itemId] then
		return false
	end
	self.Owned[itemId] = true
	self.Revision += 1
	return true
end

function ShopLedger.Equip(self: Ledger, itemId: string): (boolean, string)
	local item = self.Spec.Items[itemId]
	if not item then
		return false, "UNKNOWN_ITEM"
	end
	if not self.Owned[itemId] then
		return false, "NOT_OWNED"
	end
	if item.Equipable == false then
		return false, "NOT_EQUIPPABLE"
	end
	if self.Equipped[item.Slot] == itemId then
		return false, "ALREADY_EQUIPPED"
	end
	self.Equipped[item.Slot] = itemId
	self.Revision += 1
	return true, "EQUIPPED"
end

function ShopLedger.Hydrate(self: Ledger, snapshot: Hydration)
	local owned = {}
	for _, itemId in self.Spec.ItemOrder do
		local item = self.Spec.Items[itemId]
		if item and item.DefaultOwned == true then
			owned[itemId] = true
		end
	end
	if typeof(snapshot) == "table" and typeof(snapshot.OwnedItemIds) == "table" then
		for _, itemId in snapshot.OwnedItemIds do
			local item = if typeof(itemId) == "string" then self.Spec.Items[itemId] else nil
			if item and item.OwnershipScope == "PERMANENT" then
				owned[itemId] = true
			end
		end
	end
	local equipped = {}
	for slot, defaultId in self.Spec.DefaultEquipped do
		if owned[defaultId] then
			equipped[slot] = defaultId
		end
	end
	if typeof(snapshot) == "table" and typeof(snapshot.Equipped) == "table" then
		for slot, itemId in snapshot.Equipped do
			local item = typeof(itemId) == "string" and self.Spec.Items[itemId] or nil
			if item and item.Slot == slot and item.Equipable ~= false and owned[itemId] then
				equipped[slot] = itemId
			end
		end
	end
	self.Owned = owned
	self.Equipped = equipped
	self.Revision = 0
end

function ShopLedger.ResetRoundOwnership(self: Ledger): number
	local removed = 0
	for _, itemId in self.Spec.ItemOrder do
		local item = self.Spec.Items[itemId]
		if item and item.OwnershipScope == "ROUND" and self.Owned[itemId] then
			self.Owned[itemId] = nil
			removed += 1
		end
	end
	if removed == 0 then
		return 0
	end
	for slot, itemId in self.Equipped do
		if not self.Owned[itemId] then
			self.Equipped[slot] = nil
			local defaultId = self.Spec.DefaultEquipped[slot]
			if defaultId and self.Owned[defaultId] then
				self.Equipped[slot] = defaultId
			end
		end
	end
	self.Revision += 1
	return removed
end

function ShopLedger.Snapshot(self: Ledger): Snapshot
	local ownedItemIds = {}
	for _, itemId in self.Spec.ItemOrder do
		if self.Owned[itemId] then
			table.insert(ownedItemIds, itemId)
		end
	end
	local equipped = {}
	for slot, itemId in self.Equipped do
		equipped[slot] = itemId
	end
	return {
		OwnedItemIds = ownedItemIds,
		Equipped = equipped,
		Revision = self.Revision,
	}
end

function ShopLedger.PersistenceSnapshot(self: Ledger): Snapshot
	local ownedItemIds = {}
	for _, itemId in self.Spec.ItemOrder do
		local item = self.Spec.Items[itemId]
		if item and item.OwnershipScope == "PERMANENT" and self.Owned[itemId] then
			table.insert(ownedItemIds, itemId)
		end
	end
	local equipped = {}
	for slot, itemId in self.Equipped do
		local item = self.Spec.Items[itemId]
		if item and item.OwnershipScope == "PERMANENT" then
			equipped[slot] = itemId
		end
	end
	return {
		OwnedItemIds = ownedItemIds,
		Equipped = equipped,
		Revision = self.Revision,
	}
end

return ShopLedger
