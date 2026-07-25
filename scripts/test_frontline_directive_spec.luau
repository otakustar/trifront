local Spec = require("../src/shared/FrontlineDirectiveSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

check(Spec.Version == 1, "directive version mismatch")
check(#Spec.Order == 4, "directive order count mismatch")
check(Spec.Reward.Score == 100, "directive reward score mismatch")
check(Spec.Reward.Credits == 0, "directive reward must not grant credits")
check(Spec.Reward.CounterAttribute == "DirectivesCompleted", "directive completion counter mismatch")

local expectedTargets = {
	ASSAULT = 5,
	OBJECTIVE = 2,
	RECON = 3,
	SUPPORT = 3,
}
local seen = {}
for _, directiveId in Spec.Order do
	local definition = Spec.Resolve(directiveId)
	check(definition ~= nil, "directive missing: " .. directiveId)
	check(not seen[directiveId], "duplicate directive: " .. directiveId)
	check(definition.Id == directiveId, "directive id mismatch: " .. directiveId)
	check(definition.Target == expectedTargets[directiveId], "directive target mismatch: " .. directiveId)
	check(type(definition.DisplayName) == "string" and definition.DisplayName ~= "", "directive display name missing")
	check(type(definition.ShortName) == "string" and definition.ShortName ~= "", "directive short name missing")
	check(type(definition.Description) == "string" and definition.Description ~= "", "directive description missing")
	check(#definition.EventOrder >= 1, "directive event list empty: " .. directiveId)
	local eventSeen = {}
	for _, eventId in definition.EventOrder do
		check(not eventSeen[eventId], "duplicate directive event: " .. directiveId .. "/" .. eventId)
		check(definition.EventSet[eventId] == true, "directive event set mismatch: " .. directiveId .. "/" .. eventId)
		eventSeen[eventId] = true
	end
	seen[directiveId] = true
end
check(Spec.Resolve("UNKNOWN") == nil, "unknown directive resolved")

for _, userId in { 1, 42, -1, -99, 9007199254740991 } do
	local assigned = {}
	for roundNumber = 1, 4 do
		local directiveId = Spec.AssignId(userId, roundNumber)
		check(Spec.Resolve(directiveId) ~= nil, "assigned directive invalid")
		check(not assigned[directiveId], "four-round rotation repeated early: " .. tostring(userId))
		assigned[directiveId] = true
	end
	check(next(assigned) ~= nil, "rotation assignment empty")
end
check(Spec.AssignId(0 / 0, 1) == nil, "NaN user id assigned")
check(Spec.AssignId(1, 0) == nil, "zero round assigned")
check(Spec.AssignId(1.5, 1) == nil, "fractional user id assigned")
check(Spec.NewState(1, 1, "UNKNOWN") == nil, "unknown override state created")

local assault = Spec.NewState(1, 1, "ASSAULT")
check(assault ~= nil, "assault state missing")
local wrongChanged, wrongComplete = Spec.Advance(assault, "REVIVE", "wrong:1")
check(not wrongChanged and not wrongComplete and assault.Progress == 0, "non-matching event advanced assault")
for index = 1, 5 do
	local changed, completedNow = Spec.Advance(assault, "ELIMINATION", "kill:" .. tostring(index))
	check(changed, "assault event did not advance")
	check(completedNow == (index == 5), "assault completion boundary mismatch")
	check(assault.Progress == index, "assault progress mismatch")
end
local lockedChanged = Spec.Advance(assault, "ELIMINATION", "kill:6")
check(not lockedChanged and assault.Progress == 5, "completed assault did not lock")

local objective = Spec.NewState(-7, 2, "OBJECTIVE")
check(objective ~= nil, "objective state missing")
local baseChanged, baseComplete = Spec.Advance(objective, "BASE_CAPTURE", "capture:base")
check(baseChanged and not baseComplete and objective.Progress == 1, "base capture did not advance objective")
local duplicateChanged = Spec.Advance(objective, "CENTRAL_CAPTURE", "capture:base")
check(not duplicateChanged and objective.Progress == 1, "duplicate event key advanced objective")
local centralChanged, centralComplete = Spec.Advance(objective, "CENTRAL_CAPTURE", "capture:central")
check(centralChanged and centralComplete and objective.Progress == 2, "central capture did not complete objective")

local support = Spec.NewState(8, 3, "SUPPORT")
check(support ~= nil, "support state missing")
check(select(1, Spec.Advance(support, "REVIVE", "support:1")), "revive did not advance support")
check(select(1, Spec.Advance(support, "FIELD_SUPPLY", "support:2")), "field supply did not advance support")
local supportChanged, supportComplete = Spec.Advance(support, "REVIVE", "support:3")
check(supportChanged and supportComplete and support.Progress == 3, "mixed support events did not complete")

local recon = Spec.NewState(12, 4, "RECON")
check(recon ~= nil, "recon state missing")
check(not select(1, Spec.Advance(recon, "SPOT_ASSIST", "")), "empty event key advanced")
check(not select(1, Spec.Advance(recon, "", "spot:1")), "empty event id advanced")
check(not select(1, Spec.Advance(nil, "SPOT_ASSIST", "spot:1")), "nil state advanced")
check(not select(1, Spec.Advance(recon, "SPOT_ASSIST", string.rep("x", 161))), "oversized event key advanced")

local snapshot = Spec.Snapshot(objective)
check(snapshot ~= nil, "directive snapshot missing")
check(snapshot.RoundNumber == 2, "snapshot round mismatch")
check(snapshot.DirectiveId == "OBJECTIVE", "snapshot id mismatch")
check(snapshot.Progress == 2 and snapshot.Target == 2 and snapshot.Complete == true, "snapshot progress mismatch")

local nextRound = Spec.NewState(-7, 3)
check(nextRound ~= nil and nextRound.RoundNumber == 3 and nextRound.Progress == 0 and not nextRound.Complete, "new round did not reset state")
check(nextRound.DirectiveId ~= objective.DirectiveId, "new round did not rotate directive")

print(string.format(
	"FRONTLINE_DIRECTIVE_SPEC_OK cases=%d directives=%d reward=%d/%d",
	cases,
	#Spec.Order,
	Spec.Reward.Score,
	Spec.Reward.Credits
))
