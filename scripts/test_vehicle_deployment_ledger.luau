local ShopSpec = require("../src/shared/ShopSpec")
local VehicleDeploymentLedger = require("../src/shared/VehicleDeploymentLedger")

local ledger = VehicleDeploymentLedger.new(
	ShopSpec.VehicleLicenseMaxDeploymentsPerRound,
	ShopSpec.VehicleAccessByType
)

local tank = ledger:GetSnapshot("Tank")
local jet = ledger:GetSnapshot("Jet")
assert(tank and tank.Max == 2 and tank.Used == 0 and tank.Remaining == 2 and tank.Revision == 0, "tank budget baseline mismatch")
assert(jet and jet.Max == 2 and jet.Used == 0 and jet.Remaining == 2 and jet.Revision == 0, "jet budget baseline mismatch")
assert(ledger:GetSnapshot("Boat") == nil, "unknown vehicle type resolved")

local consumed, code, snapshot = ledger:TryConsume("Tank")
assert(consumed and code == "DEPLOYMENT_CONSUMED", "first tank deployment rejected")
assert(snapshot and snapshot.Used == 1 and snapshot.Remaining == 1 and snapshot.Revision == 1, "first tank deployment mismatch")

consumed, code, snapshot = ledger:TryConsume("Tank")
assert(consumed and code == "DEPLOYMENT_CONSUMED", "second tank deployment rejected")
assert(snapshot and snapshot.Used == 2 and snapshot.Remaining == 0 and snapshot.Revision == 2, "second tank deployment mismatch")

consumed, code, snapshot = ledger:TryConsume("Tank")
assert(not consumed and code == "DEPLOYMENT_LIMIT_REACHED", "third tank deployment passed")
assert(snapshot and snapshot.Used == 2 and snapshot.Remaining == 0 and snapshot.Revision == 2, "rejected deployment mutated budget")

consumed, code, snapshot = ledger:TryConsume("Jet")
assert(consumed and code == "DEPLOYMENT_CONSUMED", "jet budget was not isolated from tank")
assert(snapshot and snapshot.Used == 1 and snapshot.Remaining == 1 and snapshot.Revision == 3, "jet deployment mismatch")

local all = ledger:SnapshotAll()
all.Tank.Used = 0
assert(ledger:GetSnapshot("Tank").Used == 2, "snapshot mutation changed ledger")

consumed, code, snapshot = ledger:TryConsume("Boat")
assert(not consumed and code == "UNKNOWN_VEHICLE_TYPE" and snapshot == nil, "unknown vehicle deployment passed")

assert(not pcall(function()
	VehicleDeploymentLedger.new(0, ShopSpec.VehicleAccessByType)
end), "zero deployment limit accepted")
assert(not pcall(function()
	VehicleDeploymentLedger.new(1.5, ShopSpec.VehicleAccessByType)
end), "fractional deployment limit accepted")
assert(not pcall(function()
	VehicleDeploymentLedger.new(2, {})
end), "empty vehicle mapping accepted")

print("VEHICLE_DEPLOYMENT_LEDGER_OK max=2 tank=2 jet=1 revision=3")
