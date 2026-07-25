--!strict

local SquadSpec = {
	Version = 1,
	MaxMembers = 4,
	MarkerMaxDistance = 240,
	MaxSafeUserIdMagnitude = 9007199254740991,
	Deploy = {
		UnderFireSeconds = 6,
		EnemyRadius = 42,
		RequestCooldownSeconds = 0.2,
		SpawnOffsets = {
			{ 7, 7 },
			{ -7, 7 },
			{ 7, -7 },
			{ -7, -7 },
		},
	},
}

export type Assignment = {
	Key: string?,
	Number: number,
	Slot: number,
	Leader: boolean,
}

function SquadSpec.IsValidUserId(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
		and value ~= 0
		and value == math.floor(value)
		and math.abs(value) <= SquadSpec.MaxSafeUserIdMagnitude
end

function SquadSpec.Key(teamId: unknown, squadNumber: unknown): string?
	if typeof(teamId) ~= "number" or teamId <= 0 or teamId ~= math.floor(teamId) then
		return nil
	end
	if typeof(squadNumber) ~= "number" or squadNumber <= 0 or squadNumber ~= math.floor(squadNumber) then
		return nil
	end
	return string.format("T%d-S%d", teamId, squadNumber)
end

function SquadSpec.BuildAssignments(teamId: number, userIds: { number }): { [number]: Assignment }
	local assignments: { [number]: Assignment } = {}
	local sorted = table.clone(userIds)
	table.sort(sorted, function(left: number, right: number): boolean
		return left < right
	end)
	for index, userId in sorted do
		local squadNumber = math.floor((index - 1) / SquadSpec.MaxMembers) + 1
		local slot = ((index - 1) % SquadSpec.MaxMembers) + 1
		assignments[userId] = {
			Key = SquadSpec.Key(teamId, squadNumber),
			Number = squadNumber,
			Slot = slot,
			Leader = slot == 1,
		}
	end
	return assignments
end

function SquadSpec.IsUnderFire(lastDamageAt: unknown, now: unknown): boolean
	return typeof(lastDamageAt) == "number"
		and typeof(now) == "number"
		and lastDamageAt > 0
		and now >= lastDamageAt
		and now - lastDamageAt < SquadSpec.Deploy.UnderFireSeconds
end

return SquadSpec
