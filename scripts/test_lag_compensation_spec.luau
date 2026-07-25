--!strict

local Spec = require("../src/shared/LagCompensationSpec")

local cases = 0
local function check(condition: boolean, message: string)
	cases += 1
	assert(condition, message)
end

local function close(left: number, right: number, tolerance: number?): boolean
	return math.abs(left - right) <= (tolerance or 0.0001)
end

local function optionalClose(left: number?, right: number, tolerance: number?): boolean
	return left ~= nil and close(left, right, tolerance)
end

local function vector(x: number, y: number, z: number): { X: number, Y: number, Z: number }
	return { X = x, Y = y, Z = z }
end

check(Spec.Version == 1, "lag compensation version mismatch")
check(Spec.Mode == "SHADOW_ONLY", "lag compensation must remain shadow-only")
check(Spec.SampleIntervalSeconds == 0.05, "sample interval mismatch")
check(Spec.HistorySeconds == 0.75 and Spec.MaximumSnapshots == 18, "history budget mismatch")
check(Spec.MaximumRewindSeconds == 0.5, "rewind boundary mismatch")
check(Spec.MaximumCoordinateMagnitude == 1e7, "coordinate boundary mismatch")
check(Spec.MaximumInterpolationGapSeconds == 0.125, "interpolation boundary mismatch")
check(Spec.NearestSampleToleranceSeconds == 0.075, "nearest boundary mismatch")
check(#Spec.CodeOrder == 20, "code catalog size mismatch")
local seenCodes = {}
for _, code in Spec.CodeOrder do
	check(not seenCodes[code] and Spec.Codes[code] == code, "duplicate or missing lag code")
	seenCodes[code] = true
end

for _, age in { 0, 0.35, 0.5 } do
	local result = Spec.ResolveAge(age)
	check(result.Eligible and result.Code == "ELIGIBLE" and result.AgeSeconds == age, "valid rewind age rejected")
end
for value, code in { [-0.001] = "FUTURE", [0.501] = "STALE" } do
	local result = Spec.ResolveAge(value)
	check(not result.Eligible and result.Code == code, "invalid rewind age accepted")
end
for _, value in { 0 / 0, math.huge, -math.huge, "0" } do
	local result = Spec.ResolveAge(value)
	check(not result.Eligible and result.Code == "INVALID_TIME", "non-finite rewind age accepted")
end

local history = {
	{ ServerTime = 10 },
	{ ServerTime = 10.05 },
	{ ServerTime = 10.1 },
}
local exact = Spec.ResolveHistoryWindow(history, 10.05)
check(exact.Eligible and exact.Code == "NEAREST" and exact.LowerIndex == 2 and exact.UpperIndex == 2, "exact history lookup failed")
local interpolated = Spec.ResolveHistoryWindow(history, 10.075)
check(interpolated.Eligible and interpolated.Code == "INTERPOLATED" and interpolated.LowerIndex == 2 and interpolated.UpperIndex == 3 and close(interpolated.Alpha, 0.5), "history interpolation failed")
local before = Spec.ResolveHistoryWindow(history, 9.925)
check(before.Eligible and before.Code == "NEAREST" and before.LowerIndex == 1, "history before-boundary lookup failed")
local after = Spec.ResolveHistoryWindow(history, 10.175)
check(after.Eligible and after.Code == "NEAREST" and after.LowerIndex == 3, "history after-boundary lookup failed")
for _, result in {
	Spec.ResolveHistoryWindow(history, 9.924),
	Spec.ResolveHistoryWindow(history, 10.176),
	Spec.ResolveHistoryWindow({}, 10),
	Spec.ResolveHistoryWindow(history, 0 / 0),
	Spec.ResolveHistoryWindow({ { ServerTime = 1 }, { ServerTime = 1 } }, 1),
	Spec.ResolveHistoryWindow({ { ServerTime = 2 }, { ServerTime = 1 } }, 1.5),
	Spec.ResolveHistoryWindow({ { ServerTime = 1 }, {} }, 1),
} do
	check(not result.Eligible, "invalid history result remained eligible")
end
check(Spec.ResolveHistoryWindow(history, 9.924).Code == "NO_HISTORY", "too-old nearest snapshot accepted")
check(Spec.ResolveHistoryWindow(history, 10.176).Code == "NO_HISTORY", "too-new nearest snapshot accepted")
check(Spec.ResolveHistoryWindow({}, 10).Code == "EMPTY_HISTORY", "empty history accepted")
check(Spec.ResolveHistoryWindow(history, 0 / 0).Code == "INVALID_TIME", "invalid history target time accepted")
check(Spec.ResolveHistoryWindow({ { ServerTime = 1 }, { ServerTime = 1 } }, 1).Code == "INVALID_HISTORY", "duplicate history time accepted")
check(Spec.ResolveHistoryWindow({ { ServerTime = 2 }, { ServerTime = 1 } }, 1.5).Code == "INVALID_HISTORY", "reversed history accepted")
check(Spec.ResolveHistoryWindow({ { ServerTime = 1 }, {} }, 1).Code == "INVALID_HISTORY", "malformed history accepted")
local wideHistory = { { ServerTime = 1 }, { ServerTime = 1.2 } }
check(Spec.ResolveHistoryWindow(wideHistory, 1.06).Code == "NEAREST", "wide-gap nearest snapshot rejected")
check(Spec.ResolveHistoryWindow(wideHistory, 1.1).Code == "NO_HISTORY", "wide-gap interpolation accepted")

local origin = vector(0, 0, 0)
local forward = vector(0, 0, -1)
check(optionalClose(Spec.RaySphereDistance(origin, forward, vector(0, 0, -10), 1, 20), 9), "sphere center hit failed")
check(optionalClose(Spec.RaySphereDistance(origin, forward, vector(1, 0, -10), 1, 20), 10), "sphere tangent hit failed")
check(Spec.RaySphereDistance(origin, forward, vector(1.01, 0, -10), 1, 20) == nil, "sphere miss accepted")
check(Spec.RaySphereDistance(origin, forward, origin, 1, 20) == 0, "sphere inside-origin failed")
check(Spec.RaySphereDistance(origin, forward, vector(0, 0, 10), 1, 20) == nil, "sphere behind-ray accepted")
check(Spec.RaySphereDistance(origin, forward, vector(0, 0, -10), 1, 8.99) == nil, "sphere beyond range accepted")
check(Spec.RaySphereDistance(origin, vector(0, 0, 0), vector(0, 0, -10), 1, 20) == nil, "zero sphere direction accepted")
check(Spec.RaySphereDistance(origin, forward, vector(0, 0, -10), -1, 20) == nil, "negative sphere radius accepted")
check(Spec.RaySphereDistance(vector(1e308, 0, 0), forward, vector(0, 0, -10), 1, 20) == nil, "overflowing sphere coordinate accepted")
check(Spec.RaySphereDistance(vector(0 / 0, 0, 0), forward, vector(0, 0, -10), 1, 20) == nil, "NaN sphere coordinate accepted")
check(Spec.RaySphereDistance(origin, vector(math.huge, 0, -1), vector(0, 0, -10), 1, 20) == nil, "infinite sphere direction accepted")
check(Spec.RaySphereDistance(origin, forward, vector(0, 0, -10), 1, -1) == nil, "negative sphere range accepted")
check(Spec.RaySphereDistance(origin, forward, vector(0, 0, -10), 1, Spec.MaximumRayDistanceStuds + 1) == nil, "oversized sphere range accepted")

local halfSize = vector(1, 2, 1)
check(optionalClose(Spec.RayAabbDistance(origin, forward, vector(0, 0, -10), halfSize, 20), 9), "AABB front hit failed")
check(Spec.RayAabbDistance(origin, vector(0, 0, 1), vector(0, 0, -10), halfSize, 20) == nil, "AABB behind-ray accepted")
check(Spec.RayAabbDistance(vector(0, 0, -10), forward, vector(0, 0, -10), halfSize, 20) == 0, "AABB inside-origin failed")
check(Spec.RayAabbDistance(vector(2, 0, 0), forward, vector(0, 0, -10), halfSize, 20) == nil, "parallel AABB miss accepted")
check(optionalClose(Spec.RayAabbDistance(vector(1, 0, 0), forward, vector(0, 0, -10), halfSize, 20), 9), "AABB boundary hit failed")
check(Spec.RayAabbDistance(origin, forward, vector(0, 0, -10), vector(-1, 2, 1), 20) == nil, "negative AABB half-size accepted")
check(Spec.RayAabbDistance(origin, forward, vector(0, 0, -10), halfSize, 8.99) == nil, "AABB beyond range accepted")
check(Spec.RayAabbDistance(origin, forward, vector(0, 0, -10), vector(0, 2, 1), 20) == nil, "zero AABB half-size accepted")
check(Spec.RayAabbDistance(vector(1e308, 0, 0), forward, vector(0, 0, -10), halfSize, 20) == nil, "overflowing AABB coordinate accepted")
check(Spec.RayAabbDistance(origin, forward, vector(0, -math.huge, -10), halfSize, 20) == nil, "infinite AABB center accepted")
check(Spec.RayAabbDistance(origin, vector(0 / 0, 0, -1), vector(0, 0, -10), halfSize, 20) == nil, "NaN AABB direction accepted")
check(Spec.RayAabbDistance(origin, forward, vector(0, 0, -10), halfSize, Spec.MaximumRayDistanceStuds + 1) == nil, "oversized AABB range accepted")

local observations = {
	Spec.ResolveObservation(0, 0, false, false),
	Spec.ResolveObservation(11, 0, false, false),
	Spec.ResolveObservation(11, 11, false, false),
	Spec.ResolveObservation(0, 12, false, false),
	Spec.ResolveObservation(11, 12, false, false),
	Spec.ResolveObservation(0, 12, true, false),
	Spec.ResolveObservation(0, 12, false, true),
}
local expectedCodes = { "MISS", "CURRENT_ONLY", "MATCH", "SHADOW_HIT", "DIVERGENT_TARGET", "FRIENDLY_BLOCKED", "OCCLUDED" }
for index, observation in observations do
	check(observation.Code == expectedCodes[index], "observation comparison mismatch")
	check(observation.MayApplyDamage == false, "shadow observation authorized damage")
end
check(observations[4].ShadowCandidate and observations[5].ShadowCandidate, "shadow divergence was not classified")
check(not observations[3].ShadowCandidate and not observations[6].ShadowCandidate, "blocked observation classified as shadow candidate")

print(string.format(
	"LAG_COMPENSATION_SPEC_OK cases=%d version=%d mode=%s sample_ms=%d history_ms=%d rewind_ms=%d snapshots=%d codes=%d",
	cases,
	Spec.Version,
	Spec.Mode,
	Spec.SampleIntervalSeconds * 1000,
	Spec.HistorySeconds * 1000,
	Spec.MaximumRewindSeconds * 1000,
	Spec.MaximumSnapshots,
	#Spec.CodeOrder
))
