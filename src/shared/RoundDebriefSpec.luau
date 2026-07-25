--!strict

export type RawEntry = {
	UserId: number,
	UserName: string,
	DisplayName: string,
	TeamId: number,
	RoundScore: number,
	SessionScore: number,
	Credits: number,
	Kills: number,
	Deaths: number,
}

export type Entry = {
	UserId: number,
	UserName: string,
	DisplayName: string,
	TeamId: number,
	RoundScore: number,
	SessionScore: number,
	Credits: number,
	Kills: number,
	Deaths: number,
	Rank: number,
	Winner: boolean,
	Top: boolean,
}

export type Snapshot = {
	RoundNumber: number,
	WinnerTeamId: number,
	PlayerCount: number,
	TopCount: number,
	Entries: { Entry },
}

local RoundDebriefSpec = {
	Version = 2,
	FolderName = "RoundDebrief",
	EntryPrefix = "Player_",
	TeamCount = 3,
	MaxPlayers = 100,
	MaxLeaders = 3,
	MaxNameBytes = 96,
}

local function integerInRange(value: unknown, minimum: number, maximum: number): number?
	if typeof(value) ~= "number"
		or value ~= value
		or math.abs(value) == math.huge
		or value ~= math.floor(value)
		or value < minimum
		or value > maximum
	then
		return nil
	end
	return value
end

local function safeName(value: unknown): string?
	if typeof(value) ~= "string" or value == "" or #value > RoundDebriefSpec.MaxNameBytes then
		return nil
	end
	return value
end

local function safeUserId(value: unknown): number?
	local resolved = integerInRange(value, -9007199254740991, 9007199254740991)
	return if resolved ~= nil and resolved ~= 0 then resolved else nil
end

function RoundDebriefSpec.EntryName(userId: unknown): string?
	local resolvedUserId = safeUserId(userId)
	return if resolvedUserId then RoundDebriefSpec.EntryPrefix .. tostring(resolvedUserId) else nil
end

function RoundDebriefSpec.Build(roundNumber: unknown, winnerTeamId: unknown, rawEntries: unknown): Snapshot?
	local safeRound = integerInRange(roundNumber, 1, 9007199254740991)
	local safeWinner = integerInRange(winnerTeamId, 0, RoundDebriefSpec.TeamCount)
	if safeRound == nil or safeWinner == nil or typeof(rawEntries) ~= "table" then
		return nil
	end

	local count = #rawEntries
	if count < 1 or count > RoundDebriefSpec.MaxPlayers then
		return nil
	end

	local entries: { Entry } = {}
	local seenUserIds: { [number]: boolean } = {}
	for _, raw in rawEntries do
		if typeof(raw) ~= "table" then
			return nil
		end
		local rawEntry = raw :: { [string]: unknown }
		local userId = safeUserId(rawEntry.UserId)
		local userName = safeName(rawEntry.UserName)
		local displayName = safeName(rawEntry.DisplayName)
		local teamId = integerInRange(rawEntry.TeamId, 1, RoundDebriefSpec.TeamCount)
		local roundScore = integerInRange(rawEntry.RoundScore, 0, 9007199254740991)
		local sessionScore = integerInRange(rawEntry.SessionScore, 0, 9007199254740991)
		local credits = integerInRange(rawEntry.Credits, 0, 9007199254740991)
		local kills = integerInRange(rawEntry.Kills, 0, 9007199254740991)
		local deaths = integerInRange(rawEntry.Deaths, 0, 9007199254740991)
		if userId == nil
			or seenUserIds[userId]
			or userName == nil
			or displayName == nil
			or teamId == nil
			or roundScore == nil
			or sessionScore == nil
			or credits == nil
			or kills == nil
			or deaths == nil
		then
			return nil
		end
		seenUserIds[userId] = true
		table.insert(entries, {
			UserId = userId,
			UserName = userName,
			DisplayName = displayName,
			TeamId = teamId,
			RoundScore = roundScore,
			SessionScore = sessionScore,
			Credits = credits,
			Kills = kills,
			Deaths = deaths,
			Rank = 0,
			Winner = safeWinner ~= 0 and teamId == safeWinner,
			Top = false,
		})
	end

	table.sort(entries, function(left: Entry, right: Entry): boolean
		if left.RoundScore ~= right.RoundScore then
			return left.RoundScore > right.RoundScore
		end
		return left.UserId < right.UserId
	end)
	for rank, entry in entries do
		entry.Rank = rank
		entry.Top = rank <= RoundDebriefSpec.MaxLeaders
	end

	return {
		RoundNumber = safeRound,
		WinnerTeamId = safeWinner,
		PlayerCount = #entries,
		TopCount = math.min(#entries, RoundDebriefSpec.MaxLeaders),
		Entries = entries,
	}
end

function RoundDebriefSpec.FindEntry(snapshot: Snapshot?, userId: unknown): Entry?
	local resolvedUserId = safeUserId(userId)
	if typeof(snapshot) ~= "table" or resolvedUserId == nil or typeof(snapshot.Entries) ~= "table" then
		return nil
	end
	for _, entry in snapshot.Entries do
		if entry.UserId == resolvedUserId then
			return entry
		end
	end
	return nil
end

function RoundDebriefSpec.Outcome(winnerTeamId: unknown, localTeamId: unknown): string
	local winner = integerInRange(winnerTeamId, 0, RoundDebriefSpec.TeamCount)
	if winner == 0 then
		return "DRAW"
	end
	local localTeam = integerInRange(localTeamId, 1, RoundDebriefSpec.TeamCount)
	if winner == nil or localTeam == nil then
		return "OBSERVER"
	end
	return if winner == localTeam then "VICTORY" else "DEFEAT"
end

function RoundDebriefSpec.SecondsRemaining(endsAt: unknown, now: unknown): number
	if typeof(endsAt) ~= "number"
		or endsAt ~= endsAt
		or math.abs(endsAt) == math.huge
		or typeof(now) ~= "number"
		or now ~= now
		or math.abs(now) == math.huge
	then
		return 0
	end
	return math.max(0, math.ceil(endsAt - now))
end

return RoundDebriefSpec
