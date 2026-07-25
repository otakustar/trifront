--!strict

export type ItemEffects = {
	MaxHealthBonus: number?,
	WalkSpeedMultiplier: number?,
	MaxCharges: number?,
	FuseSeconds: number?,
	ThrowSpeed: number?,
	UpwardSpeed: number?,
	CooldownSeconds: number?,
	BlastRadius: number?,
	MaxDamage: number?,
	MinDamage: number?,
	SmokeRadius: number?,
	DurationSeconds: number?,
	ExpandSeconds: number?,
	SupplyRadius: number?,
	PulseSeconds: number?,
	HealthPerPulse: number?,
	AmmoPerPulse: number?,
	HealthDamageDelaySeconds: number?,
}

export type ShopItem = {
	Id: string,
	DisplayName: string,
	Description: string,
	Category: string,
	Slot: string,
	OwnershipScope: "PERMANENT" | "ROUND",
	Cost: number,
	DefaultOwned: boolean,
	Equipable: boolean,
	VehicleType: string?,
	LoadoutId: string?,
	Effects: ItemEffects,
}

local ShopSpec = {
	Version = 6,
	VehicleLicenseMaxDeploymentsPerRound = 2,
	OwnershipScopes = {
		Permanent = "PERMANENT",
		Round = "ROUND",
	},
	SlotOrder = { "Armor", "Tactical", "Vehicle" },
	ItemOrder = {
		"ARMOR_STANDARD",
		"ARMOR_REINFORCED",
		"WEAPON_MG60",
		"WEAPON_DMR52",
		"TACTICAL_FRAG",
		"TACTICAL_SMOKE",
		"TACTICAL_FIELD_SUPPLY",
		"VEHICLE_TANK_LICENSE",
		"VEHICLE_JET_LICENSE",
	},
	DefaultEquipped = {
		Armor = "ARMOR_STANDARD",
	},
	VehicleAccessByType = {
		Tank = "VEHICLE_TANK_LICENSE",
		Jet = "VEHICLE_JET_LICENSE",
	},
	LoadoutUnlockById = {
		SUPPORT = "WEAPON_MG60",
		MARKSMAN = "WEAPON_DMR52",
	},
	Items = {
		ARMOR_STANDARD = {
			Id = "ARMOR_STANDARD",
			DisplayName = "标准战斗装甲",
			Description = "制式防护，不影响机动",
			Category = "Armor",
			Slot = "Armor",
			OwnershipScope = "PERMANENT",
			Cost = 0,
			DefaultOwned = true,
			Equipable = true,
			Effects = {
				MaxHealthBonus = 0,
				WalkSpeedMultiplier = 1,
			},
		},
		ARMOR_REINFORCED = {
			Id = "ARMOR_REINFORCED",
			DisplayName = "强化突击装甲",
			Description = "提高 25 点生命上限，但略微降低移动速度",
			Category = "Armor",
			Slot = "Armor",
			OwnershipScope = "PERMANENT",
			Cost = 25,
			DefaultOwned = false,
			Equipable = true,
			Effects = {
				MaxHealthBonus = 25,
				WalkSpeedMultiplier = 0.92,
			},
		},
		WEAPON_MG60 = {
			Id = "WEAPON_MG60",
			DisplayName = "MG-60 支援武器许可",
			Description = "永久解锁支援兵与大弹匣轻机枪；以机动和单发伤害换取持续火力",
			Category = "Weapon",
			Slot = "Weapon",
			OwnershipScope = "PERMANENT",
			Cost = 35,
			DefaultOwned = false,
			Equipable = false,
			LoadoutId = "SUPPORT",
			Effects = {},
		},
		WEAPON_DMR52 = {
			Id = "WEAPON_DMR52",
			DisplayName = "DMR-52 射手武器许可",
			Description = "永久解锁精确射手与半自动步枪；以弹匣和射速换取远距威力",
			Category = "Weapon",
			Slot = "Weapon",
			OwnershipScope = "PERMANENT",
			Cost = 45,
			DefaultOwned = false,
			Equipable = false,
			LoadoutId = "MARKSMAN",
			Effects = {},
		},
		TACTICAL_FRAG = {
			Id = "TACTICAL_FRAG",
			DisplayName = "M67 破片手雷",
			Description = "高爆破片杀伤，掩体可显著降低伤害",
			Category = "Tactical",
			Slot = "Tactical",
			OwnershipScope = "PERMANENT",
			Cost = 20,
			DefaultOwned = false,
			Equipable = true,
			Effects = {
				MaxCharges = 1,
				FuseSeconds = 2.4,
				ThrowSpeed = 72,
				UpwardSpeed = 18,
				CooldownSeconds = 0.8,
				BlastRadius = 24,
				MaxDamage = 95,
				MinDamage = 20,
			},
		},
		TACTICAL_SMOKE = {
			Id = "TACTICAL_SMOKE",
			DisplayName = "M18 烟雾弹",
			Description = "快速展开浓密烟幕，掩护推进与救援",
			Category = "Tactical",
			Slot = "Tactical",
			OwnershipScope = "PERMANENT",
			Cost = 15,
			DefaultOwned = false,
			Equipable = true,
			Effects = {
				MaxCharges = 2,
				FuseSeconds = 1.4,
				ThrowSpeed = 65,
				UpwardSpeed = 16,
				CooldownSeconds = 0.7,
				SmokeRadius = 30,
				DurationSeconds = 14,
				ExpandSeconds = 2.2,
			},
		},
		TACTICAL_FIELD_SUPPLY = {
			Id = "TACTICAL_FIELD_SUPPLY",
			DisplayName = "M3 战地补给箱",
			Description = "部署后持续为附近友军恢复生命与步枪备弹",
			Category = "Tactical",
			Slot = "Tactical",
			OwnershipScope = "PERMANENT",
			Cost = 30,
			DefaultOwned = false,
			Equipable = true,
			Effects = {
				MaxCharges = 1,
				FuseSeconds = 0.8,
				ThrowSpeed = 48,
				UpwardSpeed = 9,
				CooldownSeconds = 1,
				SupplyRadius = 20,
				DurationSeconds = 20,
				PulseSeconds = 1,
				HealthPerPulse = 8,
				AmmoPerPulse = 14,
				HealthDamageDelaySeconds = 4,
			},
		},
		VEHICLE_TANK_LICENSE = {
			Id = "VEHICLE_TANK_LICENSE",
			DisplayName = "M1A2 主战坦克征用许可",
			Description = "本回合解锁己方主战坦克驾驶权限；新回合需重新购买",
			Category = "Vehicle",
			Slot = "Vehicle",
			OwnershipScope = "ROUND",
			Cost = 40,
			DefaultOwned = false,
			Equipable = false,
			VehicleType = "Tank",
			Effects = {},
		},
		VEHICLE_JET_LICENSE = {
			Id = "VEHICLE_JET_LICENSE",
			DisplayName = "F-35 战斗机征用许可",
			Description = "本回合解锁己方战斗机驾驶权限；新回合需重新购买",
			Category = "Vehicle",
			Slot = "Vehicle",
			OwnershipScope = "ROUND",
			Cost = 60,
			DefaultOwned = false,
			Equipable = false,
			VehicleType = "Jet",
			Effects = {},
		},
	},
}

local allowedEffectFields = {
	MaxHealthBonus = true,
	WalkSpeedMultiplier = true,
	MaxCharges = true,
	FuseSeconds = true,
	ThrowSpeed = true,
	UpwardSpeed = true,
	CooldownSeconds = true,
	BlastRadius = true,
	MaxDamage = true,
	MinDamage = true,
	SmokeRadius = true,
	DurationSeconds = true,
	ExpandSeconds = true,
	SupplyRadius = true,
	PulseSeconds = true,
	HealthPerPulse = true,
	AmmoPerPulse = true,
	HealthDamageDelaySeconds = true,
}

local function isFiniteNumber(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function isNonEmptyString(value: unknown): boolean
	return typeof(value) == "string" and value ~= ""
end

local function validateDenseIdOrder(value: any): (boolean, string, any)
	if typeof(value) ~= "table" then
		return false, "ITEM_ORDER_NOT_TABLE", nil
	end
	local count = 0
	for index in pairs(value) do
		if typeof(index) ~= "number" or index < 1 or index ~= math.floor(index) then
			return false, "ITEM_ORDER_NOT_DENSE", nil
		end
		count += 1
	end
	if count ~= #value or count == 0 then
		return false, "ITEM_ORDER_NOT_DENSE", nil
	end
	local seen = {}
	for index = 1, count do
		local itemId = value[index]
		if not isNonEmptyString(itemId) then
			return false, "ITEM_ORDER_ID_INVALID", nil
		end
		if seen[itemId] then
			return false, "ITEM_ORDER_DUPLICATE", nil
		end
		seen[itemId] = true
	end
	return true, "OK", seen
end

function ShopSpec.ValidateCatalog(catalog: any?): (boolean, string)
	local source = if catalog == nil then ShopSpec else catalog
	if typeof(source) ~= "table" or typeof(source.Items) ~= "table" then
		return false, "CATALOG_NOT_TABLE"
	end
	if not isFiniteNumber(source.VehicleLicenseMaxDeploymentsPerRound)
		or source.VehicleLicenseMaxDeploymentsPerRound < 1
		or source.VehicleLicenseMaxDeploymentsPerRound ~= math.floor(source.VehicleLicenseMaxDeploymentsPerRound)
	then
		return false, "VEHICLE_DEPLOYMENT_CAP_INVALID"
	end
	local orderValid, orderCode, orderedIds = validateDenseIdOrder(source.ItemOrder)
	if not orderValid then
		return false, orderCode
	end

	local itemCount = 0
	local weaponByLoadout = {}
	local vehicleByType = {}
	for itemId, item in pairs(source.Items) do
		itemCount += 1
		if not orderedIds[itemId] then
			return false, "ITEM_NOT_ORDERED"
		end
		if typeof(item) ~= "table" or item.Id ~= itemId then
			return false, "ITEM_ID_MISMATCH"
		end
		if not isNonEmptyString(item.DisplayName) or not isNonEmptyString(item.Description) then
			return false, "ITEM_TEXT_MISSING"
		end
		if not isFiniteNumber(item.Cost) or item.Cost < 0 or item.Cost ~= math.floor(item.Cost) then
			return false, "ITEM_COST_INVALID"
		end
		if typeof(item.DefaultOwned) ~= "boolean" or typeof(item.Equipable) ~= "boolean" then
			return false, "ITEM_FLAG_INVALID"
		end
		if typeof(item.Effects) ~= "table" then
			return false, "ITEM_EFFECTS_INVALID"
		end
		for effectName, effectValue in pairs(item.Effects) do
			if allowedEffectFields[effectName] ~= true or not isFiniteNumber(effectValue) then
				return false, "ITEM_EFFECT_INVALID"
			end
		end

		local slotValid = item.Category == item.Slot
			and (item.Slot == "Armor" or item.Slot == "Weapon" or item.Slot == "Tactical" or item.Slot == "Vehicle")
		if not slotValid then
			return false, "ITEM_SLOT_INVALID"
		end
		if item.Slot == "Armor" then
			if item.OwnershipScope ~= "PERMANENT" or item.Equipable ~= true
				or item.LoadoutId ~= nil or item.VehicleType ~= nil
			then
				return false, "ARMOR_CONTRACT_INVALID"
			end
			local healthBonus = item.Effects.MaxHealthBonus
			local speedMultiplier = item.Effects.WalkSpeedMultiplier
			if not isFiniteNumber(healthBonus) or healthBonus < 0
				or not isFiniteNumber(speedMultiplier) or speedMultiplier <= 0 or speedMultiplier > 1
			then
				return false, "ARMOR_EFFECT_INVALID"
			end
		elseif item.Slot == "Weapon" then
			if item.OwnershipScope ~= "PERMANENT" or item.Equipable ~= false
				or not isNonEmptyString(item.LoadoutId) or item.VehicleType ~= nil
			then
				return false, "WEAPON_CONTRACT_INVALID"
			end
			if weaponByLoadout[item.LoadoutId] ~= nil then
				return false, "LOADOUT_MAPPING_DUPLICATE"
			end
			weaponByLoadout[item.LoadoutId] = itemId
		elseif item.Slot == "Tactical" then
			if item.OwnershipScope ~= "PERMANENT" or item.Equipable ~= true
				or item.LoadoutId ~= nil or item.VehicleType ~= nil
			then
				return false, "TACTICAL_CONTRACT_INVALID"
			end
		elseif item.Slot == "Vehicle" then
			if item.OwnershipScope ~= "ROUND" or item.Equipable ~= false
				or not isNonEmptyString(item.VehicleType) or item.LoadoutId ~= nil
			then
				return false, "VEHICLE_CONTRACT_INVALID"
			end
			if vehicleByType[item.VehicleType] ~= nil then
				return false, "VEHICLE_MAPPING_DUPLICATE"
			end
			vehicleByType[item.VehicleType] = itemId
		end
	end
	if itemCount ~= #source.ItemOrder then
		return false, "ITEM_COUNT_MISMATCH"
	end

	if typeof(source.LoadoutUnlockById) ~= "table" or typeof(source.VehicleAccessByType) ~= "table" then
		return false, "ACCESS_MAPPING_INVALID"
	end
	for loadoutId, itemId in pairs(weaponByLoadout) do
		if source.LoadoutUnlockById[loadoutId] ~= itemId then
			return false, "LOADOUT_MAPPING_MISSING"
		end
	end
	for loadoutId, itemId in pairs(source.LoadoutUnlockById) do
		if weaponByLoadout[loadoutId] ~= itemId then
			return false, "LOADOUT_MAPPING_EXTRA"
		end
	end
	for vehicleType, itemId in pairs(vehicleByType) do
		if source.VehicleAccessByType[vehicleType] ~= itemId then
			return false, "VEHICLE_MAPPING_MISSING"
		end
	end
	for vehicleType, itemId in pairs(source.VehicleAccessByType) do
		if vehicleByType[vehicleType] ~= itemId then
			return false, "VEHICLE_MAPPING_EXTRA"
		end
	end

	if typeof(source.DefaultEquipped) ~= "table" then
		return false, "DEFAULT_EQUIPPED_INVALID"
	end
	if source.DefaultEquipped.Armor == nil then
		return false, "DEFAULT_EQUIPPED_INVALID"
	end
	for slot, itemId in pairs(source.DefaultEquipped) do
		local item = source.Items[itemId]
		if not item or item.Slot ~= slot or item.DefaultOwned ~= true
			or item.Equipable ~= true or item.OwnershipScope ~= "PERMANENT"
		then
			return false, "DEFAULT_EQUIPPED_INVALID"
		end
	end
	return true, "OK"
end

function ShopSpec.ResolvePlayerProfile(baseProfile, armorId)
	local armor = ShopSpec.Items[armorId]
	if not armor or armor.Slot ~= "Armor" then
		armor = ShopSpec.Items[ShopSpec.DefaultEquipped.Armor]
	end
	return {
		MaxHealth = baseProfile.MaxHealth + (armor.Effects.MaxHealthBonus or 0),
		WalkSpeed = baseProfile.WalkSpeed * (armor.Effects.WalkSpeedMultiplier or 1),
		JumpPower = baseProfile.JumpPower,
		ArmorId = armor.Id,
		ArmorDisplayName = armor.DisplayName,
		ArmorMaxHealthBonus = armor.Effects.MaxHealthBonus or 0,
		ArmorWalkSpeedMultiplier = armor.Effects.WalkSpeedMultiplier or 1,
	}
end

function ShopSpec.ResolveTactical(itemId)
	local item = ShopSpec.Items[itemId]
	return if item and item.Slot == "Tactical" then item else nil
end

function ShopSpec.ResolveVehicleAccess(vehicleType)
	local itemId = ShopSpec.VehicleAccessByType[vehicleType]
	local item = itemId and ShopSpec.Items[itemId]
	return if item and item.Slot == "Vehicle" and item.VehicleType == vehicleType then item else nil
end

function ShopSpec.ResolveLoadoutUnlock(loadoutId)
	local itemId = ShopSpec.LoadoutUnlockById[loadoutId]
	local item = itemId and ShopSpec.Items[itemId]
	return if item and item.Slot == "Weapon" and item.LoadoutId == loadoutId then item else nil
end

return ShopSpec
