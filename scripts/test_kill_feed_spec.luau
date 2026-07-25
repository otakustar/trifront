local Spec = require("../src/shared/KillFeedSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function build(overrides)
	local values = {
		Serial = 1,
		AttackerUserId = -2,
		AttackerDisplayName = "Vanguard",
		AttackerTeamId = 1,
		VictimUserId = -3,
		VictimDisplayName = "Sentinel",
		VictimTeamId = 2,
		SourceId = "SUPPORT",
		ServerTime = 12.5,
	}
	for key, value in overrides or {} do
		values[key] = value
	end
	return Spec.BuildEvent(
		values.Serial,
		values.AttackerUserId,
		values.AttackerDisplayName,
		values.AttackerTeamId,
		values.VictimUserId,
		values.VictimDisplayName,
		values.VictimTeamId,
		values.SourceId,
		values.ServerTime
	)
end

check(Spec.Version == 1, "version mismatch")
check(Spec.RemoteName == "KillFeed", "remote mismatch")
check(Spec.TeamCount == 3, "team count mismatch")
check(Spec.MaxVisible == 5, "visible cap mismatch")
check(Spec.LifetimeSeconds == 6, "lifetime mismatch")
check(#Spec.SourceOrder == 7, "source count mismatch")
for _, sourceId in Spec.SourceOrder do
	local resolvedId, displayName = Spec.ResolveSource(sourceId)
	check(resolvedId == sourceId and displayName == Spec.SourceDisplayNames[sourceId], "source map mismatch")
end

local event = build()
check(event ~= nil, "valid event rejected")
check(event.SourceDisplayName == "MG-60", "source display mismatch")
check(Spec.Format(event) == "Vanguard  [MG-60]  Sentinel", "format mismatch")
check(Spec.ValidateEvent(event) ~= nil, "valid event validation failed")
local unknown = build({ SourceId = "LASER" })
check(unknown ~= nil and unknown.SourceId == "UNKNOWN", "unknown source fallback failed")
check(build({ AttackerDisplayName = string.rep("x", Spec.MaxNameBytes) }) ~= nil, "boundary name rejected")
check(build({ AttackerDisplayName = string.rep("x", Spec.MaxNameBytes + 1) }) == nil, "long name accepted")
check(build({ Serial = 0 }) == nil, "zero serial accepted")
check(build({ AttackerUserId = 0 }) == nil, "zero user id accepted")
check(build({ VictimUserId = -2 }) == nil, "self elimination accepted")
check(build({ VictimTeamId = 1 }) == nil, "same-team elimination accepted")
check(build({ AttackerTeamId = 4 }) == nil, "invalid team accepted")
check(build({ ServerTime = -1 }) == nil, "negative server time accepted")
check(build({ ServerTime = 0 / 0 }) == nil, "NaN server time accepted")
local spoofed = table.clone(event)
spoofed.SourceDisplayName = "SPOOFED"
check(Spec.ValidateEvent(spoofed) == nil, "spoofed source display accepted")
local unnormalized = table.clone(event)
unnormalized.SourceId = "LASER"
check(Spec.ValidateEvent(unnormalized) == nil, "unnormalized source accepted")

print(string.format("KILL_FEED_SPEC_OK cases=%d sources=%d max_visible=%d", cases, #Spec.SourceOrder, Spec.MaxVisible))
