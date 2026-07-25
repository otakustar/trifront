--!strict

local Workspace = game:GetService("Workspace")

local InfantryShotRequest = {}
local sequence = 0

function InfantryShotRequest.Create(spec, direction, clientServerTime)
	if sequence >= spec.MaximumSequence then
		return nil
	end
	sequence += 1
	return {
		Version = spec.Version,
		Sequence = sequence,
		ClientServerTime = if clientServerTime ~= nil then clientServerTime else Workspace:GetServerTimeNow(),
		Direction = direction,
	}
end

function InfantryShotRequest.GetSequence()
	return sequence
end

return InfantryShotRequest
