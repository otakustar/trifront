--!strict

export type Lease = {
	Version: number,
	OwnerId: string,
	ExpiresAt: number,
	Revision: number,
}

local SessionLease = {
	Version = 1,
	DefaultLeaseSeconds = 90,
	DefaultRefreshSeconds = 30,
}

local function finiteInteger(value: any): number?
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge or value ~= math.floor(value) then
		return nil
	end
	return value
end

local function validOwner(ownerId: any): boolean
	return typeof(ownerId) == "string" and ownerId ~= "" and #ownerId <= 128
end

local function normalizedRevision(current: any): number
	local revision = typeof(current) == "table" and finiteInteger(current.Revision) or nil
	return if revision and revision >= 0 then revision else 0
end

function SessionLease.IsOwned(current: any, ownerId: any, now: any): boolean
	local safeNow = finiteInteger(now)
	return safeNow ~= nil
		and validOwner(ownerId)
		and typeof(current) == "table"
		and current.Version == SessionLease.Version
		and current.OwnerId == ownerId
		and typeof(current.ExpiresAt) == "number"
		and current.ExpiresAt > safeNow
end

function SessionLease.Claim(current: any, ownerId: any, now: any, leaseSeconds: any): (Lease?, boolean, string)
	local safeNow = finiteInteger(now)
	local safeLeaseSeconds = finiteInteger(leaseSeconds)
	if not validOwner(ownerId)
		or safeNow == nil
		or safeNow < 0
		or safeLeaseSeconds == nil
		or safeLeaseSeconds < 10
		or safeLeaseSeconds > 600
	then
		return nil, false, "INVALID"
	end

	if typeof(current) == "table"
		and current.Version == SessionLease.Version
		and validOwner(current.OwnerId)
		and typeof(current.ExpiresAt) == "number"
		and current.ExpiresAt > safeNow
		and current.OwnerId ~= ownerId
	then
		return nil, false, "CONFLICT"
	end

	local sameOwner = typeof(current) == "table" and current.OwnerId == ownerId
	return {
		Version = SessionLease.Version,
		OwnerId = ownerId,
		ExpiresAt = safeNow + safeLeaseSeconds,
		Revision = normalizedRevision(current) + 1,
	}, true, if sameOwner then "REFRESHED" else "ACQUIRED"
end

function SessionLease.Release(current: any, ownerId: any, now: any): (Lease?, boolean, string)
	local safeNow = finiteInteger(now)
	if safeNow == nil or safeNow < 0 or not validOwner(ownerId) then
		return nil, false, "INVALID"
	end
	if typeof(current) ~= "table" or current.OwnerId ~= ownerId then
		return nil, false, "NOT_OWNER"
	end
	return {
		Version = SessionLease.Version,
		OwnerId = "",
		ExpiresAt = safeNow,
		Revision = normalizedRevision(current) + 1,
	}, true, "RELEASED"
end

return SessionLease
