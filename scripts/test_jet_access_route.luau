local BaseSectorLayout = require("../src/shared/BaseSectorLayout")
local JetVisualSpec = require("../src/shared/JetVisualSpec")
local WorldGeometrySpec = require("../src/shared/WorldGeometrySpec")

local EPSILON = 0.001

local function finite(value)
	return value == value and math.abs(value) < math.huge
end

local function baseBasis(position)
	local magnitude = math.sqrt(position[1] * position[1] + position[3] * position[3])
	assert(magnitude > 0, "base cannot face the battlefield origin")
	local lookX = -position[1] / magnitude
	local lookZ = -position[3] / magnitude
	return {
		Position = position,
		LookX = lookX,
		LookZ = lookZ,
		RightX = -lookZ,
		RightZ = lookX,
	}
end

local function baseToWorld(basis, point)
	return {
		basis.Position[1] + basis.RightX * point[1] - basis.LookX * point[3],
		basis.Position[2] + point[2],
		basis.Position[3] + basis.RightZ * point[1] - basis.LookZ * point[3],
	}
end

local function worldToBase(basis, point)
	local offsetX = point[1] - basis.Position[1]
	local offsetZ = point[3] - basis.Position[3]
	return {
		offsetX * basis.RightX + offsetZ * basis.RightZ,
		point[2] - basis.Position[2],
		-offsetX * basis.LookX - offsetZ * basis.LookZ,
	}
end

local function segmentIntersectsPart(startPoint: { number }, endPoint: { number }, part: any): boolean
	local routeMinimumY = math.min(startPoint[2], endPoint[2]) - BaseSectorLayout.JetAccessCharacterHalfHeight
	local routeMaximumY = math.max(startPoint[2], endPoint[2]) + BaseSectorLayout.JetAccessCharacterHalfHeight
	local partMinimumY = part.Position[2] - part.Size[2] * 0.5
	local partMaximumY = part.Position[2] + part.Size[2] * 0.5
	if partMaximumY <= routeMinimumY + EPSILON or partMinimumY >= routeMaximumY - EPSILON then
		return false
	end

	local angle = math.rad(-part.Rotation[2])
	local cosine = math.cos(angle)
	local sine = math.sin(angle)
	local function toPartSpace(point: { number }): (number, number)
		local offsetX = point[1] - part.Position[1]
		local offsetZ = point[3] - part.Position[3]
		return offsetX * cosine + offsetZ * sine, -offsetX * sine + offsetZ * cosine
	end
	local startX, startZ = toPartSpace(startPoint)
	local endX, endZ = toPartSpace(endPoint)
	local minimumT = 0
	local maximumT = 1
	local axes: { { Start: number, Delta: number, HalfSize: number } } = {
		{
			Start = startX,
			Delta = endX - startX,
			HalfSize = part.Size[1] * 0.5 + BaseSectorLayout.JetAccessCharacterRadius,
		},
		{
			Start = startZ,
			Delta = endZ - startZ,
			HalfSize = part.Size[3] * 0.5 + BaseSectorLayout.JetAccessCharacterRadius,
		},
	}
	for _, axis in axes do
		if math.abs(axis.Delta) <= 1e-6 then
			if axis.Start < -axis.HalfSize or axis.Start > axis.HalfSize then
				return false
			end
		else
			local first = (-axis.HalfSize - axis.Start) / axis.Delta
			local second = (axis.HalfSize - axis.Start) / axis.Delta
			if first > second then
				first, second = second, first
			end
			minimumT = math.max(minimumT, first)
			maximumT = math.min(maximumT, second)
			if minimumT > maximumT then
				return false
			end
		end
	end
	return true
end

local function worldRouteBlocker(basis, route)
	for index = 2, #route do
		local worldStart = baseToWorld(basis, route[index - 1])
		local worldEnd = baseToWorld(basis, route[index])
		local localStart = worldToBase(basis, worldStart)
		local localEnd = worldToBase(basis, worldEnd)
		for _, part in BaseSectorLayout.Parts do
			if part.CanCollide and segmentIntersectsPart(localStart, localEnd, part) then
				return part.Name, index - 1
			end
		end
	end
	return nil, nil
end

assert(BaseSectorLayout.Version == 18, "jet access requires base layout v18")
assert(JetVisualSpec.BoardingPolicyVersion == 3, "jet access requires boarding v3")
assert(JetVisualSpec.BoardingRoutePolicyVersion == 2, "jet access requires local route policy v2")
assert(BaseSectorLayout.JetAccessRoutePolicyVersion == 1, "base jet-access route policy changed")
assert(
	BaseSectorLayout.JetAccessCharacterRadius == JetVisualSpec.BoardingCharacterRadius,
	"base and parked-jet avatar radii diverged"
)

local route = BaseSectorLayout.JetAccessRoute
assert(#route >= 4, "jet access route has insufficient coverage")
for index, point in route do
	assert(#point == 3, "invalid route tuple: " .. tostring(index))
	for _, value in point do
		assert(finite(value), "non-finite route value: " .. tostring(index))
	end
end
local localReady, localCode = BaseSectorLayout.ValidateJetAccessRoute(route)
assert(localReady and localCode == "OK", "local jet access route blocked: " .. localCode)

local routeStart = route[1]
local routeEnd = route[#route]
local ownedSpawn = BaseSectorLayout.Anchors.OwnedSpawn
local jetSpawn = BaseSectorLayout.Anchors.JetSpawn
local expectedEnd = {
	jetSpawn[1] + JetVisualSpec.BoardingApproachOffset[1],
	jetSpawn[2] + JetVisualSpec.BoardingApproachOffset[2],
	jetSpawn[3] + JetVisualSpec.BoardingApproachOffset[3],
}
assert(
	math.abs(routeStart[1] - ownedSpawn[1]) <= EPSILON
		and math.abs(routeStart[3] - ownedSpawn[3]) <= EPSILON,
	"jet access route does not start at the owned spawn"
)
for axis = 1, 3 do
	assert(math.abs(routeEnd[axis] - expectedEnd[axis]) <= EPSILON, "jet access route endpoint mismatch")
end

local routeLength = 0
for index = 2, #route do
	local deltaX = route[index][1] - route[index - 1][1]
	local deltaY = route[index][2] - route[index - 1][2]
	local deltaZ = route[index][3] - route[index - 1][3]
	routeLength += math.sqrt(deltaX * deltaX + deltaY * deltaY + deltaZ * deltaZ)
end
assert(routeLength <= 60, "spawn-to-jet route is an unnecessary detour")

local worldEndpointSeparation = math.huge
local baseCount = 0
for _, baseId in { "ALPHA", "BRAVO", "CHARLIE" } do
	local position = WorldGeometrySpec.BasePositions[baseId]
	assert(position ~= nil and #position == 3, "missing world base position: " .. baseId)
	local basis = baseBasis(position)
	local blocker, segmentIndex = worldRouteBlocker(basis, route)
	assert(blocker == nil, string.format("%s world jet route blocked at %d by %s", baseId, segmentIndex or -1, blocker or "UNKNOWN"))

	local worldEnd = baseToWorld(basis, routeEnd)
	local expectedWorldEnd = baseToWorld(basis, expectedEnd)
	local endpointDeltaX = worldEnd[1] - expectedWorldEnd[1]
	local endpointDeltaY = worldEnd[2] - expectedWorldEnd[2]
	local endpointDeltaZ = worldEnd[3] - expectedWorldEnd[3]
	local endpointSeparation = math.sqrt(
		endpointDeltaX * endpointDeltaX + endpointDeltaY * endpointDeltaY + endpointDeltaZ * endpointDeltaZ
	)
	worldEndpointSeparation = math.min(worldEndpointSeparation, endpointSeparation)
	assert(endpointSeparation <= EPSILON, baseId .. " world route misses the boarding approach")
	baseCount += 1
end
assert(baseCount == 3, "jet access did not cover all three bases")

local blockedFixture = {
	{ 0, 6, 70 },
	{ 56.6, 5.4, 70 },
}
local fixtureBlocker = worldRouteBlocker(baseBasis(WorldGeometrySpec.BasePositions.ALPHA), blockedFixture)
assert(
	fixtureBlocker == "SupplyLeftWallSouth" or fixtureBlocker == "SupplyRightWallSouth",
	"negative fixture no longer proves supply walls can block an unsafe route"
)

print(string.format(
	"JET_ACCESS_ROUTE_OK policy=%d bases=%d points=%d length=%.1f radius=%.1f endpoint=%.3f",
	BaseSectorLayout.JetAccessRoutePolicyVersion,
	baseCount,
	#route,
	routeLength,
	BaseSectorLayout.JetAccessCharacterRadius,
	worldEndpointSeparation
))
