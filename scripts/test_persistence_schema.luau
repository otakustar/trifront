local ShopSpec = require("../src/shared/ShopSpec")
local PersistenceSchema = require("../src/shared/PersistenceSchema")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local defaultProfile, defaultInfo = PersistenceSchema.Normalize(nil, ShopSpec)
check(defaultInfo.IsNew and defaultInfo.Valid and not defaultInfo.Migrated, "new profile metadata mismatch")
check(defaultProfile.Credits == 0 and #defaultProfile.OwnedItemIds == 1, "new profile default mismatch")
check(defaultProfile.Equipped.Armor == "ARMOR_STANDARD" and defaultProfile.Equipped.Tactical == nil, "new equipped defaults mismatch")
check(defaultProfile.Version == 2 and #defaultProfile.ProcessedReceiptIds == 0, "new receipt ledger mismatch")

local filtered, filteredInfo = PersistenceSchema.Normalize({
	Version = 1,
	CatalogVersion = 4,
	Credits = 9_999_999,
	OwnedItemIds = { "ARMOR_STANDARD", "VEHICLE_TANK_LICENSE", "UNKNOWN", "VEHICLE_TANK_LICENSE" },
	Equipped = { Armor = "ARMOR_REINFORCED", Tactical = "TACTICAL_FRAG", Vehicle = "VEHICLE_TANK_LICENSE" },
}, ShopSpec)
check(filtered.Credits == PersistenceSchema.MaxCredits, "credits were not clamped")
check(filteredInfo.Migrated, "old catalog profile was not marked for migration")
check(#filtered.OwnedItemIds == 1 and filtered.OwnedItemIds[1] == "ARMOR_STANDARD", "round ownership was not stripped")
check(filtered.Equipped.Armor == "ARMOR_STANDARD" and filtered.Equipped.Tactical == nil and filtered.Equipped.Vehicle == nil, "invalid equipped state survived")

local valid = PersistenceSchema.Normalize({
	Version = 2,
	CatalogVersion = ShopSpec.Version,
	Credits = 85,
	OwnedItemIds = { "ARMOR_REINFORCED", "WEAPON_MG60", "TACTICAL_FRAG", "VEHICLE_JET_LICENSE" },
	Equipped = { Armor = "ARMOR_REINFORCED", Tactical = "TACTICAL_FRAG" },
	ProcessedReceiptIds = { "receipt-a", "receipt-b" },
}, ShopSpec)
check(valid.Credits == 85 and #valid.OwnedItemIds == 4 and valid.OwnedItemIds[3] == "WEAPON_MG60", "valid permanent profile ownership mismatch")
check(not table.find(valid.OwnedItemIds, "VEHICLE_JET_LICENSE"), "round jet license survived normalization")
check(valid.Equipped.Armor == "ARMOR_REINFORCED" and valid.Equipped.Tactical == "TACTICAL_FRAG", "valid equipped state mismatch")
check(#valid.ProcessedReceiptIds == 2 and valid.ProcessedReceiptIds[2] == "receipt-b",
	"valid receipt ledger was not preserved")

local migrated, migrationInfo = PersistenceSchema.Normalize({
	Version = 0,
	credits = 55,
	owned = { "VEHICLE_TANK_LICENSE" },
	equippedArmorId = "ARMOR_REINFORCED",
}, ShopSpec)
check(migrationInfo.Migrated and migrationInfo.SourceVersion == 0 and migrationInfo.Valid, "legacy migration metadata mismatch")
check(migrated.Credits == 55 and migrated.Equipped.Armor == "ARMOR_REINFORCED", "legacy profile did not migrate")
check(#migrated.OwnedItemIds == 2 and not table.find(migrated.OwnedItemIds, "VEHICLE_TANK_LICENSE"), "legacy round ownership was not stripped")

local versionOne, versionOneInfo = PersistenceSchema.Normalize({
	Version = 1,
	CatalogVersion = ShopSpec.Version,
	Credits = 45,
	OwnedItemIds = { "ARMOR_STANDARD" },
	Equipped = { Armor = "ARMOR_STANDARD" },
}, ShopSpec)
check(versionOneInfo.Valid and versionOneInfo.Migrated and versionOneInfo.SourceVersion == 1,
	"version one profile did not migrate")
check(versionOne.Version == 2 and #versionOne.ProcessedReceiptIds == 0,
	"version one receipt ledger migration mismatch")

local future, futureInfo = PersistenceSchema.Normalize({ Version = 99, Credits = 500 }, ShopSpec)
check(not futureInfo.Valid and futureInfo.SourceVersion == 99 and future.Credits == 0, "future schema was not isolated")

local duplicateReceipts, duplicateReceiptsInfo = PersistenceSchema.Normalize({
	Version = 2,
	CatalogVersion = ShopSpec.Version,
	Credits = 20,
	OwnedItemIds = {},
	Equipped = {},
	ProcessedReceiptIds = { "receipt-a", "receipt-a" },
}, ShopSpec)
check(not duplicateReceiptsInfo.Valid and #duplicateReceipts.ProcessedReceiptIds == 0,
	"duplicate receipt ledger was accepted")

local sparseReceipts = { [1] = "receipt-a", [3] = "receipt-c" }
local _, sparseReceiptsInfo = PersistenceSchema.Normalize({
	Version = 2,
	CatalogVersion = ShopSpec.Version,
	Credits = 20,
	OwnedItemIds = {},
	Equipped = {},
	ProcessedReceiptIds = sparseReceipts,
}, ShopSpec)
check(not sparseReceiptsInfo.Valid, "sparse receipt ledger was accepted")

local serialized = PersistenceSchema.Serialize(
	{ Credits = 87 },
	{
		OwnedItemIds = { "ARMOR_STANDARD", "WEAPON_DMR52", "TACTICAL_SMOKE", "VEHICLE_JET_LICENSE" },
		Equipped = { Armor = "ARMOR_STANDARD", Tactical = "TACTICAL_SMOKE", Vehicle = "VEHICLE_JET_LICENSE" },
	},
	ShopSpec,
	{ "receipt-serialized" }
)
check(serialized.Version == 2 and serialized.CatalogVersion == ShopSpec.Version and serialized.Credits == 87, "serialized header mismatch")
check(serialized.Equipped.Tactical == "TACTICAL_SMOKE" and serialized.Equipped.Vehicle == nil, "serialized slots mismatch")
check(#serialized.OwnedItemIds == 3 and serialized.OwnedItemIds[2] == "WEAPON_DMR52", "permanent unlock serialization mismatch")
check(not table.find(serialized.OwnedItemIds, "VEHICLE_JET_LICENSE"), "round jet license entered serialized profile")
check(#serialized.ProcessedReceiptIds == 1 and serialized.ProcessedReceiptIds[1] == "receipt-serialized",
	"receipt ledger did not serialize")

serialized.OwnedItemIds[1] = "CORRUPTED"
serialized.ProcessedReceiptIds[1] = "CORRUPTED"
local serializedAgain = PersistenceSchema.Serialize({ Credits = -10 }, { OwnedItemIds = {}, Equipped = {} }, ShopSpec)
check(serializedAgain.Credits == 0 and serializedAgain.OwnedItemIds[1] == "ARMOR_STANDARD", "serialization leaked mutable state")
check(#serializedAgain.ProcessedReceiptIds == 0, "receipt serialization leaked mutable state")

local receiptBase = PersistenceSchema.Serialize(
	{ Credits = 85 },
	{ OwnedItemIds = { "ARMOR_STANDARD" }, Equipped = { Armor = "ARMOR_STANDARD" } },
	ShopSpec,
	{ "receipt-old" }
)
local receiptGranted, didGrant, grantCode = PersistenceSchema.ApplyCreditReceipt(receiptBase, "receipt-new", 50)
check(receiptGranted ~= nil and didGrant and grantCode == "GRANTED", "valid credit receipt was not granted")
local grantedProfile = assert(receiptGranted)
check(grantedProfile.Credits == 135 and #grantedProfile.ProcessedReceiptIds == 2,
	"credit receipt grant values mismatch")
check(receiptBase.Credits == 85 and #receiptBase.ProcessedReceiptIds == 1,
	"credit receipt mutated the input profile")
check(PersistenceSchema.ContainsReceipt(grantedProfile.ProcessedReceiptIds, "receipt-new"),
	"granted receipt was not discoverable")

local duplicateGrant, duplicateDidGrant, duplicateCode =
	PersistenceSchema.ApplyCreditReceipt(grantedProfile, "receipt-new", 50)
check(duplicateGrant ~= nil and not duplicateDidGrant and duplicateCode == "ALREADY_PROCESSED",
	"duplicate receipt was not idempotent")
local duplicateProfile = assert(duplicateGrant)
check(duplicateProfile.Credits == 135 and #duplicateProfile.ProcessedReceiptIds == 2,
	"duplicate receipt changed persistent state")

local capBase = PersistenceSchema.Serialize(
	{ Credits = PersistenceSchema.MaxCredits - 25 },
	{ OwnedItemIds = {}, Equipped = {} },
	ShopSpec,
	{}
)
local capGrant, capDidGrant, capCode = PersistenceSchema.ApplyCreditReceipt(capBase, "receipt-cap", 50)
check(capGrant == nil and not capDidGrant and capCode == "CREDIT_CAP_EXCEEDED",
	"receipt exceeding the Credits cap was acknowledged")

for _, fixture in {
	{ Id = "", Credits = 50, Code = "PURCHASE_ID_INVALID" },
	{ Id = string.rep("x", PersistenceSchema.MaxReceiptIdLength + 1), Credits = 50, Code = "PURCHASE_ID_INVALID" },
	{ Id = "receipt-zero", Credits = 0, Code = "CREDIT_AMOUNT_INVALID" },
	{ Id = "receipt-fraction", Credits = 1.5, Code = "CREDIT_AMOUNT_INVALID" },
	{ Id = "receipt-large", Credits = PersistenceSchema.MaxReceiptCreditGrant + 1, Code = "CREDIT_AMOUNT_INVALID" },
} do
	local rejected, rejectedGrant, rejectedCode =
		PersistenceSchema.ApplyCreditReceipt(receiptBase, fixture.Id, fixture.Credits)
	check(rejected == nil and not rejectedGrant and rejectedCode == fixture.Code,
		"invalid receipt fixture was accepted: " .. fixture.Code)
end

local reconciledEarn, reconciledEarnCode = PersistenceSchema.ResolveReceiptBalance(85, 135, 95, 50)
check(reconciledEarn == 145 and reconciledEarnCode == "OK",
	"concurrent earning was not preserved during receipt reconciliation")
local reconciledSpend, reconciledSpendCode = PersistenceSchema.ResolveReceiptBalance(85, 135, 65, 50)
check(reconciledSpend == 115 and reconciledSpendCode == "OK",
	"concurrent spending was not preserved during receipt reconciliation")
local reconciledClamp, reconciledClampCode = PersistenceSchema.ResolveReceiptBalance(
	PersistenceSchema.MaxCredits - 50,
	PersistenceSchema.MaxCredits,
	PersistenceSchema.MaxCredits,
	50
)
check(reconciledClamp == PersistenceSchema.MaxCredits and reconciledClampCode == "CLAMPED",
	"receipt reconciliation did not enforce the Credits cap")
local reconciledMismatch, reconciledMismatchCode = PersistenceSchema.ResolveReceiptBalance(85, 134, 85, 50)
check(reconciledMismatch == nil and reconciledMismatchCode == "BALANCE_MISMATCH",
	"mismatched persisted receipt balance was accepted")

local fullLedger = {}
for index = 1, PersistenceSchema.MaxProcessedReceiptIds do
	fullLedger[index] = "receipt-" .. tostring(index)
end
local fullProfile = PersistenceSchema.Serialize(
	{ Credits = 0 },
	{ OwnedItemIds = {}, Equipped = {} },
	ShopSpec,
	fullLedger
)
local fullGrant, fullDidGrant, fullCode =
	PersistenceSchema.ApplyCreditReceipt(fullProfile, "receipt-overflow", 50)
check(fullGrant == nil and not fullDidGrant and fullCode == "RECEIPT_LEDGER_FULL",
	"full receipt ledger accepted another product")

print(string.format(
	"PERSISTENCE_SCHEMA_OK cases=%d version=%d max_credits=%d receipts=%d grant=%d",
	cases,
	PersistenceSchema.Version,
	PersistenceSchema.MaxCredits,
	PersistenceSchema.MaxProcessedReceiptIds,
	PersistenceSchema.MaxReceiptCreditGrant
))
