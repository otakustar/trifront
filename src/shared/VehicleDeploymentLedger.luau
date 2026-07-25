--!strict

export type Snapshot = {
	Max: number,
	Used: number,
	Remaining: number,
	Revision: number,
}

export type Ledger = {
	MaxPerRound: number,
	VehicleTypes: { [string]: boolean },
	UsedByType: { [string]: number },
	Revision: number,
	_snapshot: (self: Ledger, vehicleType: string) -> Snapshot,
	GetSnapshot: (self: Ledger, vehicleType: any) -> Snapshot?,
	SnapshotAll: (self: Ledger) -> { [string]: Snapshot },
	CanConsume: (self: Ledger, vehicleType: any) -> (boolean, string, Snapshot?),
	TryConsume: (self: Ledger, vehicleType: any) -> (boolean, string, Snapshot?),
}

local VehicleDeploymentLedger = {}
VehicleDeploymentLedger.__index = VehicleDeploymentLedger

local function isPositiveInteger(value: any): boolean
	return typeof(value) == "number"
		and value == value
		and value > 0
		and value < math.huge
		and value == math.floor(value)
end

local function isNonEmptyString(value: any): boolean
	return typeof(value) == "string" and value ~= ""
end

function VehicleDeploymentLedger.new(maxPerRound: number, vehicleAccessByType: { [string]: string }): Ledger
	assert(isPositiveInteger(maxPerRound), "Vehicle deployment limit must be a positive integer")
	assert(typeof(vehicleAccessByType) == "table", "Vehicle access mapping must be a table")

	local vehicleTypes: { [string]: boolean } = {}
	for vehicleType, itemId in pairs(vehicleAccessByType) do
		assert(isNonEmptyString(vehicleType) and isNonEmptyString(itemId), "Vehicle access mapping is invalid")
		vehicleTypes[vehicleType] = true
	end
	assert(next(vehicleTypes) ~= nil, "Vehicle access mapping cannot be empty")

	return setmetatable({
		MaxPerRound = maxPerRound,
		VehicleTypes = vehicleTypes,
		UsedByType = {},
		Revision = 0,
	}, VehicleDeploymentLedger) :: any
end

function VehicleDeploymentLedger._snapshot(self: Ledger, vehicleType: string): Snapshot
	local used = self.UsedByType[vehicleType] or 0
	return {
		Max = self.MaxPerRound,
		Used = used,
		Remaining = math.max(0, self.MaxPerRound - used),
		Revision = self.Revision,
	}
end

function VehicleDeploymentLedger.GetSnapshot(self: Ledger, vehicleType: any): Snapshot?
	if typeof(vehicleType) ~= "string" or vehicleType == "" or self.VehicleTypes[vehicleType] ~= true then
		return nil
	end
	return self:_snapshot(vehicleType)
end

function VehicleDeploymentLedger.SnapshotAll(self: Ledger): { [string]: Snapshot }
	local snapshots: { [string]: Snapshot } = {}
	for vehicleType in pairs(self.VehicleTypes) do
		snapshots[vehicleType] = self:_snapshot(vehicleType)
	end
	return snapshots
end

function VehicleDeploymentLedger.CanConsume(self: Ledger, vehicleType: any): (boolean, string, Snapshot?)
	local snapshot = self:GetSnapshot(vehicleType)
	if not snapshot then
		return false, "UNKNOWN_VEHICLE_TYPE", nil
	end
	if snapshot.Remaining <= 0 then
		return false, "DEPLOYMENT_LIMIT_REACHED", snapshot
	end
	return true, "DEPLOYMENT_AVAILABLE", snapshot
end

function VehicleDeploymentLedger.TryConsume(self: Ledger, vehicleType: any): (boolean, string, Snapshot?)
	local allowed, code, snapshot = self:CanConsume(vehicleType)
	if not allowed then
		return false, code, snapshot
	end
	if typeof(vehicleType) ~= "string" or snapshot == nil then
		return false, "UNKNOWN_VEHICLE_TYPE", nil
	end

	self.UsedByType[vehicleType] = snapshot.Used + 1
	self.Revision += 1
	return true, "DEPLOYMENT_CONSUMED", self:_snapshot(vehicleType)
end

return VehicleDeploymentLedger
