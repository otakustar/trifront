--!strict

export type Event = {
	Serial: number,
	AttackerUserId: number,
	AttackerDisplayName: string,
	AttackerTeamId: number,
	VictimUserId: number,
	VictimDisplayName: string,
	VictimTeamId: number,
	SourceId: string,
	SourceDisplayName: string,
	ServerTime: number,
}

local KillFeedSpec = {
	Version = 1,
	RemoteName = "KillFeed",
	TeamCount = 3,
	MaxVisible = 5,
	LifetimeSeconds = 6,
	MaxNameBytes = 96,
	SourceOrder = { "ASSAULT", "SUPPORT", "MARKSMAN", "TACTICAL_FRAG", "Tank", "Jet", "UNKNOWN" },
	SourceDisplayNames = {
		ASSAULT = "AR-27",
		SUPPORT = "MG-60",
		MARKSMAN = "DMR-52",
		TACTICAL_FRAG = "M67 FRAG",
		Tank = "TANK CANNON",
		Jet = "JET CANNON",
		UNKNOWN = "BATTLEFIELD",
	},
}

local function finiteNumber(value: unknown): number?
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	return value
end

local function safeInteger(value: unknown, minimum: number, maximum: number): number?
	local resolved = finiteNumber(value)
	if resolved == nil or resolved ~= math.floor(resolved) or resolved < minimum or resolved > maximum then
		return nil
	end
	return resolved
end

local function safeUserId(value: unknown): number?
	local resolved = safeInteger(value, -9007199254740991, 9007199254740991)
	return if resolved ~= nil and resolved ~= 0 then resolved else nil
end

local function safeName(value: unknown): string?
	if typeof(value) ~= "string" or value == "" or #value > KillFeedSpec.MaxNameBytes then
		return nil
	end
	return value
end

function KillFeedSpec.ResolveSource(sourceId: unknown): (string, string)
	if typeof(sourceId) == "string" and KillFeedSpec.SourceDisplayNames[sourceId] then
		return sourceId, KillFeedSpec.SourceDisplayNames[sourceId]
	end
	return "UNKNOWN", KillFeedSpec.SourceDisplayNames.UNKNOWN
end

function KillFeedSpec.BuildEvent(
	serial: unknown,
	attackerUserId: unknown,
	attackerDisplayName: unknown,
	attackerTeamId: unknown,
	victimUserId: unknown,
	victimDisplayName: unknown,
	victimTeamId: unknown,
	sourceId: unknown,
	serverTime: unknown
): Event?
	local safeSerial = safeInteger(serial, 1, 9007199254740991)
	local safeAttackerUserId = safeUserId(attackerUserId)
	local safeAttackerName = safeName(attackerDisplayName)
	local safeAttackerTeamId = safeInteger(attackerTeamId, 1, KillFeedSpec.TeamCount)
	local safeVictimUserId = safeUserId(victimUserId)
	local safeVictimName = safeName(victimDisplayName)
	local safeVictimTeamId = safeInteger(victimTeamId, 1, KillFeedSpec.TeamCount)
	local safeServerTime = finiteNumber(serverTime)
	if safeSerial == nil
		or safeAttackerUserId == nil
		or safeAttackerName == nil
		or safeAttackerTeamId == nil
		or safeVictimUserId == nil
		or safeVictimName == nil
		or safeVictimTeamId == nil
		or safeAttackerUserId == safeVictimUserId
		or safeAttackerTeamId == safeVictimTeamId
		or safeServerTime == nil
		or safeServerTime < 0
	then
		return nil
	end
	local resolvedSourceId, sourceDisplayName = KillFeedSpec.ResolveSource(sourceId)
	return {
		Serial = safeSerial,
		AttackerUserId = safeAttackerUserId,
		AttackerDisplayName = safeAttackerName,
		AttackerTeamId = safeAttackerTeamId,
		VictimUserId = safeVictimUserId,
		VictimDisplayName = safeVictimName,
		VictimTeamId = safeVictimTeamId,
		SourceId = resolvedSourceId,
		SourceDisplayName = sourceDisplayName,
		ServerTime = safeServerTime,
	}
end

function KillFeedSpec.ValidateEvent(rawEvent: unknown): Event?
	if typeof(rawEvent) ~= "table" then
		return nil
	end
	local raw = rawEvent :: { [string]: unknown }
	local event = KillFeedSpec.BuildEvent(
		raw.Serial,
		raw.AttackerUserId,
		raw.AttackerDisplayName,
		raw.AttackerTeamId,
		raw.VictimUserId,
		raw.VictimDisplayName,
		raw.VictimTeamId,
		raw.SourceId,
		raw.ServerTime
	)
	if event == nil or raw.SourceId ~= event.SourceId or raw.SourceDisplayName ~= event.SourceDisplayName then
		return nil
	end
	return event
end

function KillFeedSpec.Format(event: Event): string
	return string.format("%s  [%s]  %s", event.AttackerDisplayName, event.SourceDisplayName, event.VictimDisplayName)
end

return KillFeedSpec
