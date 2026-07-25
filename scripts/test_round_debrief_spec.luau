local Spec = require("../src/shared/RoundDebriefSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function entry(userId, teamId, score)
	return {
		UserId = userId,
		UserName = "user" .. tostring(userId),
		DisplayName = "Player " .. tostring(userId),
		TeamId = teamId,
		RoundScore = score,
		SessionScore = score + 100,
		Credits = 500 + userId,
		Kills = userId % 7,
		Deaths = userId % 3,
	}
end

check(Spec.Version == 2, "debrief version mismatch")
check(Spec.FolderName == "RoundDebrief", "debrief folder mismatch")
check(Spec.TeamCount == 3, "debrief team count mismatch")
check(Spec.MaxLeaders == 3, "debrief leader cap mismatch")
check(Spec.EntryName(42) == "Player_42", "entry name mismatch")
check(Spec.EntryName(-2) == "Player_-2", "Studio user entry name mismatch")
check(Spec.EntryName(0) == nil, "zero user id accepted")
check(Spec.EntryName(1.5) == nil, "fractional user id accepted")
local studioSnapshot = Spec.Build(1, 1, { entry(-2, 1, 5) })
check(studioSnapshot ~= nil and studioSnapshot.Entries[1].UserId == -2, "Studio user debrief rejected")

local raw = {
	entry(30, 3, 50),
	entry(20, 2, 200),
	entry(10, 1, 200),
	entry(40, 1, 10),
}
local snapshot = Spec.Build(7, 1, raw)
check(snapshot ~= nil, "valid debrief rejected")
check(snapshot.RoundNumber == 7 and snapshot.WinnerTeamId == 1, "debrief identity mismatch")
check(snapshot.PlayerCount == 4 and snapshot.TopCount == 3, "debrief counts mismatch")
check(snapshot.Entries[1].UserId == 10, "score tie did not use stable user id order")
check(snapshot.Entries[2].UserId == 20, "second rank mismatch")
check(snapshot.Entries[3].UserId == 30, "third rank mismatch")
check(snapshot.Entries[4].UserId == 40, "fourth rank mismatch")
for rank, ranked in snapshot.Entries do
	check(ranked.Rank == rank, "rank field mismatch")
	check(ranked.Top == (rank <= 3), "top field mismatch")
	check(ranked.Winner == (ranked.TeamId == 1), "winner field mismatch")
end
check(raw[1].Rank == nil and raw[1].Top == nil, "build mutated raw input")
check(Spec.FindEntry(snapshot, 30).Rank == 3, "find entry mismatch")
check(Spec.FindEntry(snapshot, 999) == nil, "unknown user resolved")
check(Spec.FindEntry(nil, 10) == nil, "nil snapshot resolved")

check(Spec.Outcome(1, 1) == "VICTORY", "victory outcome mismatch")
check(Spec.Outcome(1, 2) == "DEFEAT", "defeat outcome mismatch")
check(Spec.Outcome(0, 1) == "DRAW", "draw outcome mismatch")
check(Spec.Outcome(0, nil) == "DRAW", "draw observer outcome mismatch")
check(Spec.Outcome(4, 2) == "OBSERVER", "invalid winner outcome mismatch")
check(Spec.Outcome(1, nil) == "OBSERVER", "missing local team outcome mismatch")
check(Spec.SecondsRemaining(20, 10) == 10, "countdown whole seconds mismatch")
check(Spec.SecondsRemaining(20.1, 10) == 11, "countdown ceiling mismatch")
check(Spec.SecondsRemaining(5, 10) == 0, "expired countdown mismatch")
check(Spec.SecondsRemaining(0 / 0, 0) == 0, "NaN countdown accepted")

check(Spec.Build(0, 1, raw) == nil, "zero round accepted")
local drawSnapshot = Spec.Build(1, 0, raw)
check(drawSnapshot ~= nil and drawSnapshot.WinnerTeamId == 0, "draw debrief rejected")
for _, ranked in drawSnapshot.Entries do
	check(ranked.Winner == false, "draw debrief marked a winning player")
end
check(Spec.Build(1, 4, raw) == nil, "unknown winner accepted")
check(Spec.Build(1, 1, {}) == nil, "empty debrief accepted")
check(Spec.Build(1, 1, "bad") == nil, "non-table entries accepted")

local duplicate = { entry(1, 1, 10), entry(1, 2, 20) }
check(Spec.Build(1, 1, duplicate) == nil, "duplicate user accepted")
local invalidTeam = { entry(1, 4, 10) }
check(Spec.Build(1, 1, invalidTeam) == nil, "invalid team accepted")
local invalidScore = { entry(1, 1, -1) }
check(Spec.Build(1, 1, invalidScore) == nil, "negative score accepted")
local invalidName = { entry(1, 1, 10) }
invalidName[1].DisplayName = ""
check(Spec.Build(1, 1, invalidName) == nil, "empty display name accepted")
local tooLongName = { entry(1, 1, 10) }
tooLongName[1].UserName = string.rep("x", Spec.MaxNameBytes + 1)
check(Spec.Build(1, 1, tooLongName) == nil, "oversized user name accepted")
local boundaryName = { entry(1, 1, 10) }
boundaryName[1].DisplayName = string.rep("x", Spec.MaxNameBytes)
check(Spec.Build(1, 1, boundaryName) ~= nil, "maximum display name rejected")

print(string.format(
	"ROUND_DEBRIEF_SPEC_OK cases=%d leaders=%d teams=%d players=%d",
	cases,
	Spec.MaxLeaders,
	Spec.TeamCount,
	snapshot.PlayerCount
))
