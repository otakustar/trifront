local Spec = require("../src/shared/InfantryDamageFeedbackSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local function close(left, right, epsilon)
	return math.abs(left - right) <= (epsilon or 0.000001)
end

check(Spec.Version == 2, "damage feedback version mismatch")
check(Spec.Mode == "SERVER_DIRECTION_CLIENT_COSMETIC", "damage feedback mode mismatch")
check(Spec.EdgeFrameCount == 4, "damage feedback edge count mismatch")
check(Spec.EdgeDepthScale > 0 and Spec.EdgeDepthScale < 0.5, "damage feedback edge depth invalid")
check(Spec.LayerZIndex > 0, "damage feedback layer order invalid")
check(Spec.FlashDurationSeconds == 0.9, "damage feedback flash duration changed")
check(
	Spec.FlashMinimumDamageFraction < Spec.FlashMaximumDamageFraction,
	"damage feedback fraction range invalid"
)
check(
	Spec.FlashMinimumIntensity < Spec.FlashMaximumIntensity,
	"damage feedback intensity range invalid"
)
check(Spec.LowHealthThreshold == 0.3, "low-health threshold changed")
check(
	Spec.LowHealthMinimumIntensity < Spec.LowHealthMaximumIntensity,
	"low-health intensity range invalid"
)
check(Spec.LowHealthPulseHz > 0, "low-health pulse frequency invalid")
check(
	Spec.LowHealthPulseMinimumScale > 0 and Spec.LowHealthPulseMinimumScale < 1,
	"low-health pulse scale invalid"
)
check(Spec.TelemetryIntervalSeconds >= 0.05, "damage feedback telemetry is too frequent")
check(Spec.DirectionSignalVersion == 1, "direction signal version mismatch")
check(Spec.DirectionSignalMode == "SERVER_TO_TARGET_ONLY", "direction signal mode mismatch")
check(
	Spec.DirectionSignalWindowSeconds > 0
		and Spec.DirectionSignalWindowSeconds <= Spec.FlashDurationSeconds,
	"direction signal window invalid"
)
check(
	Spec.DirectionMinimumHorizontalMagnitude > 0
		and Spec.DirectionMaximumSourceDistance >= 15000,
	"direction distance bounds invalid"
)
check(
	Spec.DirectionLeakScale > 0 and Spec.DirectionLeakScale < 0.25,
	"direction leak scale invalid"
)
check(
	Spec.DirectionBasisMaximumDot > 0 and Spec.DirectionBasisMaximumDot < 0.5,
	"direction basis tolerance invalid"
)

local signalValid, signalCode = Spec.ValidateDirectionSignalFields(
	Spec.DirectionSignalVersion,
	1,
	10,
	4,
	-8,
	22,
	100,
	78,
	"SUPPORT",
	101,
	202
)
check(signalValid and signalCode == "VALID", "valid direction signal fields rejected")

for _, signalCase in {
	{ { 99, 1, 10, 4, -8, 22, 100, 78, "SUPPORT", 101, 202 }, "VERSION" },
	{ { 1, 0, 10, 4, -8, 22, 100, 78, "SUPPORT", 101, 202 }, "SERIAL" },
	{ { 1, 1.5, 10, 4, -8, 22, 100, 78, "SUPPORT", 101, 202 }, "SERIAL" },
	{ { 1, 1, 0 / 0, 4, -8, 22, 100, 78, "SUPPORT", 101, 202 }, "NUMBER" },
	{ { 1, 1, 10, 4, -8, 0, 100, 78, "SUPPORT", 101, 202 }, "DAMAGE" },
	{ { 1, 1, 10, 4, -8, 21, 100, 78, "SUPPORT", 101, 202 }, "DAMAGE" },
	{ { 1, 1, 10, 4, -8, 22, 78, 100, "SUPPORT", 101, 202 }, "DAMAGE" },
	{ { 1, 1, 10, 4, -8, 101, 100, -1, "SUPPORT", 101, 202 }, "DAMAGE" },
	{ { 1, 1, 10, 4, -8, 22, 100, 78, "", 101, 202 }, "SOURCE" },
	{ {
		1,
		1,
		10,
		4,
		-8,
		22,
		100,
		78,
		string.rep("X", Spec.DirectionSourceIdMaximumLength + 1),
		101,
		202,
	}, "SOURCE" },
	{ { 1, 1, 10, 4, -8, 22, 100, 78, "SUPPORT", 0, 202 }, "PLAYER" },
	{ { 1, 1, 10, 4, -8, 22, 100, 78, "SUPPORT", 101.5, 202 }, "PLAYER" },
	{ { 1, 1, 10, 4, -8, 22, 100, 78, "SUPPORT", 101, 101 }, "PLAYER" },
	{ { 1, 1, 10, 4, -8, 22, 100, 78, "SUPPORT", 101, 0 }, "PLAYER" },
} do
	local valid, code = Spec.ValidateDirectionSignalFields(table.unpack(signalCase[1]))
	check(not valid and code == signalCase[2], "invalid direction signal fields mismatch")
end

local unchanged = Spec.ResolveDamageEvent(100, 100, 100)
check(unchanged.Valid and unchanged.Code == "UNCHANGED", "unchanged health was rejected")
check(not unchanged.Damaged and unchanged.Damage == 0, "unchanged health created damage")

local healed = Spec.ResolveDamageEvent(40, 60, 100)
check(healed.Valid and healed.Code == "HEALED", "healing was not classified")
check(not healed.Damaged and healed.FlashIntensity == 0, "healing created a flash")

local minimum = Spec.ResolveDamageEvent(100, 99, 100)
check(minimum.Valid and minimum.Damaged and minimum.Code == "DAMAGED", "minimum damage rejected")
check(close(minimum.Damage, 1) and close(minimum.DamageFraction, 0.01), "minimum damage values mismatch")
check(close(minimum.FlashIntensity, Spec.FlashMinimumIntensity), "minimum flash intensity mismatch")

local medium = Spec.ResolveDamageEvent(100, 75, 100)
check(medium.Damaged and close(medium.DamageFraction, 0.25), "medium damage fraction mismatch")
check(
	medium.FlashIntensity > Spec.FlashMinimumIntensity
		and medium.FlashIntensity < Spec.FlashMaximumIntensity,
	"medium damage intensity did not interpolate"
)

local maximum = Spec.ResolveDamageEvent(100, 0, 100)
check(maximum.Damaged and maximum.Damage == 100, "lethal damage mismatch")
check(close(maximum.FlashIntensity, Spec.FlashMaximumIntensity), "maximum flash did not clamp")

local lastIntensity = 0
for damage = 1, 100 do
	local event = Spec.ResolveDamageEvent(100, 100 - damage, 100)
	check(event.Valid and event.Damaged, "valid damage sweep rejected")
	check(event.Damage == damage, "damage sweep amount mismatch")
	check(event.DamageFraction > 0 and event.DamageFraction <= 1, "damage sweep fraction invalid")
	check(
		event.FlashIntensity >= Spec.FlashMinimumIntensity
			and event.FlashIntensity <= Spec.FlashMaximumIntensity,
		"damage sweep intensity outside bounds"
	)
	check(event.FlashIntensity >= lastIntensity, "damage intensity was not monotonic")
	lastIntensity = event.FlashIntensity
end

for _, invalid in {
	Spec.ResolveDamageEvent(0 / 0, 10, 100),
	Spec.ResolveDamageEvent(100, math.huge, 100),
	Spec.ResolveDamageEvent(100, 50, 0),
	Spec.ResolveDamageEvent(-1, 0, 100),
	Spec.ResolveDamageEvent(101, 50, 100),
	Spec.ResolveDamageEvent(50, -1, 100),
	Spec.ResolveDamageEvent(50, 101, 100),
} do
	check(not invalid.Valid and invalid.Code == "INVALID", "invalid damage event was accepted")
	check(not invalid.Damaged and invalid.FlashIntensity == 0, "invalid damage event was visible")
end

local clear = Spec.ResolveVisualState(100, 100, false, false, 1, 0, 0)
check(clear.Valid and clear.Code == "CLEAR", "healthy visual state mismatch")
check(not clear.Active and clear.EdgeIntensity == 0, "healthy state remained visible")
check(close(clear.HealthRatio, 1), "healthy ratio mismatch")

local flashStart = Spec.ResolveVisualState(75, 100, false, false, 0, medium.FlashIntensity, 0)
local flashHalf = Spec.ResolveVisualState(
	75,
	100,
	false,
	false,
	Spec.FlashDurationSeconds * 0.5,
	medium.FlashIntensity,
	0
)
local flashExpired = Spec.ResolveVisualState(
	75,
	100,
	false,
	false,
	Spec.FlashDurationSeconds,
	medium.FlashIntensity,
	0
)
check(flashStart.Active and flashStart.Code == "FLASH", "damage flash did not activate")
check(close(flashStart.FlashIntensity, medium.FlashIntensity), "initial flash intensity mismatch")
check(
	flashHalf.FlashIntensity > 0 and flashHalf.FlashIntensity < flashStart.FlashIntensity,
	"damage flash did not decay"
)
check(not flashExpired.Active and flashExpired.FlashIntensity == 0, "expired flash remained visible")

for health = 0, 29 do
	for _, pulseClock in { 0, 0.25, 0.5, 0.75, 1 } do
		local state = Spec.ResolveVisualState(
			health,
			100,
			false,
			false,
			Spec.FlashDurationSeconds + 1,
			0,
			pulseClock
		)
		check(state.Valid and state.Active, "low-health state was inactive")
		check(state.Code == "LOW_HEALTH", "low-health state code mismatch")
		check(state.LowHealthIntensity > 0, "low-health pulse had zero intensity")
		check(
			state.LowHealthIntensity <= Spec.LowHealthMaximumIntensity,
			"low-health pulse exceeded maximum"
		)
		check(close(state.EdgeIntensity, state.LowHealthIntensity), "low-health edge mismatch")
	end
end

local threshold = Spec.ResolveVisualState(
	30,
	100,
	false,
	false,
	Spec.FlashDurationSeconds + 1,
	0,
	0
)
check(not threshold.Active and threshold.Code == "CLEAR", "low-health threshold boundary was inclusive")

local downed = Spec.ResolveVisualState(1, 100, true, false, 2, 0, 0.25)
check(downed.Valid and downed.Active and downed.Code == "DOWNED", "downed feedback missing")
check(downed.LowHealthIntensity > 0, "downed feedback intensity missing")

local dead = Spec.ResolveVisualState(0, 100, false, true, 0, maximum.FlashIntensity, 0)
check(dead.Valid and dead.Code == "DEAD", "dead feedback state mismatch")
check(not dead.Active and dead.EdgeIntensity == 0, "dead feedback remained visible")

local combined = Spec.ResolveVisualState(10, 100, false, false, 0, medium.FlashIntensity, 0.25)
check(combined.Active, "combined feedback did not activate")
check(
	close(combined.EdgeIntensity, math.max(combined.FlashIntensity, combined.LowHealthIntensity)),
	"combined feedback was additive"
)

for _, invalid in {
	Spec.ResolveVisualState(0 / 0, 100, false, false, 0, 0, 0),
	Spec.ResolveVisualState(50, 0, false, false, 0, 0, 0),
	Spec.ResolveVisualState(-1, 100, false, false, 0, 0, 0),
	Spec.ResolveVisualState(101, 100, false, false, 0, 0, 0),
	Spec.ResolveVisualState(50, 100, "false", false, 0, 0, 0),
	Spec.ResolveVisualState(50, 100, false, false, -1, 0, 0),
	Spec.ResolveVisualState(50, 100, false, false, 0, -0.1, 0),
	Spec.ResolveVisualState(50, 100, false, false, 0, 1.1, 0),
	Spec.ResolveVisualState(50, 100, false, false, 0, 0, -1),
} do
	check(not invalid.Valid and invalid.Code == "INVALID", "invalid visual state was accepted")
	check(not invalid.Active and invalid.EdgeIntensity == 0, "invalid visual state failed visible")
end

local function direction(sourceX, sourceZ)
	return Spec.ResolveDirection(0, 0, sourceX, sourceZ, 0, -1, 1, 0)
end

local front = direction(0, -10)
check(front.Valid and front.Directional and front.Code == "FRONT", "front direction mismatch")
check(front.DominantEdge == "TOP", "front dominant edge mismatch")
check(close(front.TopScale, 1), "front top scale mismatch")
check(
	close(front.BottomScale, Spec.DirectionLeakScale)
		and close(front.LeftScale, Spec.DirectionLeakScale)
		and close(front.RightScale, Spec.DirectionLeakScale),
	"front direction leaked incorrectly"
)

local back = direction(0, 10)
check(back.Valid and back.Code == "BACK" and back.DominantEdge == "BOTTOM", "back direction mismatch")
check(close(back.BottomScale, 1), "back bottom scale mismatch")

local left = direction(-10, 0)
check(left.Valid and left.Code == "LEFT" and left.DominantEdge == "LEFT", "left direction mismatch")
check(close(left.LeftScale, 1), "left scale mismatch")

local right = direction(10, 0)
check(right.Valid and right.Code == "RIGHT" and right.DominantEdge == "RIGHT", "right direction mismatch")
check(close(right.RightScale, 1), "right scale mismatch")

for _, sample in {
	{ 10, -10, "FRONT_RIGHT" },
	{ -10, -10, "FRONT_LEFT" },
	{ 10, 10, "BACK_RIGHT" },
	{ -10, 10, "BACK_LEFT" },
} do
	local resolved = direction(sample[1], sample[2])
	check(resolved.Valid and resolved.Directional, "diagonal direction rejected")
	check(resolved.Code == sample[3], "diagonal direction code mismatch")
	check(
		close(math.max(
			resolved.TopScale,
			resolved.BottomScale,
			resolved.LeftScale,
			resolved.RightScale
		), 1),
		"diagonal maximum scale mismatch"
	)
end

for degrees = 0, 359 do
	local radians = math.rad(degrees)
	local resolved = direction(math.sin(radians) * 100, -math.cos(radians) * 100)
	check(resolved.Valid and resolved.Directional, "direction sweep rejected")
	check(resolved.Code ~= "", "direction sweep code missing")
	check(
		resolved.TopScale >= Spec.DirectionLeakScale and resolved.TopScale <= 1,
		"direction sweep top scale invalid"
	)
	check(
		resolved.BottomScale >= Spec.DirectionLeakScale and resolved.BottomScale <= 1,
		"direction sweep bottom scale invalid"
	)
	check(
		resolved.LeftScale >= Spec.DirectionLeakScale and resolved.LeftScale <= 1,
		"direction sweep left scale invalid"
	)
	check(
		resolved.RightScale >= Spec.DirectionLeakScale and resolved.RightScale <= 1,
		"direction sweep right scale invalid"
	)
	check(
		close(math.max(
			resolved.TopScale,
			resolved.BottomScale,
			resolved.LeftScale,
			resolved.RightScale
		), 1),
		"direction sweep maximum scale mismatch"
	)
end

for offset = -100, 100 do
	local translated = Spec.ResolveDirection(
		offset,
		offset * 2,
		offset + 15,
		offset * 2,
		0,
		-2,
		3,
		0
	)
	check(translated.Valid and translated.Code == "RIGHT", "translated direction mismatch")
	check(translated.DominantEdge == "RIGHT", "translated dominant edge mismatch")
end

local near = Spec.ResolveDirection(5, 5, 5, 5, 0, -1, 1, 0)
check(near.Valid and not near.Directional and near.Code == "NEAR_FALLBACK", "near fallback mismatch")
check(
	near.TopScale == 1
		and near.BottomScale == 1
		and near.LeftScale == 1
		and near.RightScale == 1,
	"near fallback was not uniform"
)

local far = Spec.ResolveDirection(
	0,
	0,
	Spec.DirectionMaximumSourceDistance + 1,
	0,
	0,
	-1,
	1,
	0
)
check(not far.Valid and not far.Directional and far.Code == "DISTANCE_FALLBACK", "far fallback mismatch")

local badBasis = Spec.ResolveDirection(0, 0, 10, 0, 1, 0, 1, 0)
check(not badBasis.Valid and badBasis.Code == "BASIS_FALLBACK", "parallel basis was accepted")
check(badBasis.TopScale == 1 and badBasis.RightScale == 1, "basis fallback was not uniform")

for _, invalid in {
	Spec.ResolveDirection(0 / 0, 0, 10, 0, 0, -1, 1, 0),
	Spec.ResolveDirection(0, math.huge, 10, 0, 0, -1, 1, 0),
	Spec.ResolveDirection(0, 0, "10", 0, 0, -1, 1, 0),
	Spec.ResolveDirection(0, 0, 10, 0, 0, 0, 1, 0),
	Spec.ResolveDirection(0, 0, 10, 0, 0, -1, 0, 0),
} do
	check(not invalid.Valid and not invalid.Directional, "invalid direction was accepted")
	check(
		invalid.TopScale == 1
			and invalid.BottomScale == 1
			and invalid.LeftScale == 1
			and invalid.RightScale == 1,
		"invalid direction did not fail uniform"
	)
end

local directionalEdges = Spec.ResolveEdgeState(flashStart, front)
check(directionalEdges.Valid and directionalEdges.Active, "directional edge state rejected")
check(directionalEdges.Directional and directionalEdges.DirectionCode == "FRONT", "directional edge identity missing")
check(directionalEdges.DominantEdge == "TOP", "directional dominant edge missing")
check(close(directionalEdges.TopIntensity, flashStart.FlashIntensity), "directional top intensity mismatch")
check(
	close(
		directionalEdges.BottomIntensity,
		flashStart.FlashIntensity * Spec.DirectionLeakScale
	),
	"directional opposite-edge intensity mismatch"
)
check(
	close(directionalEdges.MaximumIntensity, directionalEdges.TopIntensity),
	"directional maximum intensity mismatch"
)

local lowOnly = Spec.ResolveVisualState(10, 100, false, false, 2, 0, 0.25)
local lowEdges = Spec.ResolveEdgeState(lowOnly, front)
check(lowEdges.Valid and lowEdges.Active and not lowEdges.Directional, "low-health edge state mismatch")
check(
	close(lowEdges.TopIntensity, lowOnly.LowHealthIntensity)
		and close(lowEdges.BottomIntensity, lowOnly.LowHealthIntensity)
		and close(lowEdges.LeftIntensity, lowOnly.LowHealthIntensity)
		and close(lowEdges.RightIntensity, lowOnly.LowHealthIntensity),
	"low-health pulse was not uniform"
)

local combinedEdges = Spec.ResolveEdgeState(combined, right)
check(combinedEdges.Valid and combinedEdges.Directional, "combined directional state missing")
check(
	close(
		combinedEdges.RightIntensity,
		math.max(combined.FlashIntensity, combined.LowHealthIntensity)
	),
	"combined dominant edge mismatch"
)
check(
	close(
		combinedEdges.LeftIntensity,
		math.max(
			combined.LowHealthIntensity,
			combined.FlashIntensity * Spec.DirectionLeakScale
		)
	),
	"combined opposite edge mismatch"
)

local fallbackEdges = Spec.ResolveEdgeState(flashStart, badBasis)
check(fallbackEdges.Valid and fallbackEdges.Active, "fallback edge state rejected")
check(not fallbackEdges.Directional and fallbackEdges.DirectionCode == "ALL", "fallback remained directional")
check(
	close(fallbackEdges.TopIntensity, flashStart.FlashIntensity)
		and close(fallbackEdges.BottomIntensity, flashStart.FlashIntensity)
		and close(fallbackEdges.LeftIntensity, flashStart.FlashIntensity)
		and close(fallbackEdges.RightIntensity, flashStart.FlashIntensity),
	"fallback flash was not uniform"
)

local clearEdges = Spec.ResolveEdgeState(clear, front)
check(clearEdges.Valid and not clearEdges.Active, "clear edge state remained active")
check(clearEdges.MaximumIntensity == 0, "clear edge intensity remained visible")

for _, invalid in {
	Spec.ResolveEdgeState(nil, front),
	Spec.ResolveEdgeState(flashStart, nil),
	Spec.ResolveEdgeState({ Valid = true, Active = true, FlashIntensity = 2, LowHealthIntensity = 0 }, front),
	Spec.ResolveEdgeState(flashStart, {
		Valid = true,
		Directional = true,
		TopScale = -1,
		BottomScale = 1,
		LeftScale = 1,
		RightScale = 1,
	}),
} do
	check(not invalid.Valid and not invalid.Active, "invalid edge state was accepted")
	check(invalid.MaximumIntensity == 0, "invalid edge state failed visible")
end

print(string.format(
	"INFANTRY_DAMAGE_FEEDBACK_SPEC_OK cases=%d version=%d mode=%s signal=v%d/%s flash=%.1fs low=%.0f%% edges=%d",
	cases,
	Spec.Version,
	Spec.Mode,
	Spec.DirectionSignalVersion,
	Spec.DirectionSignalMode,
	Spec.FlashDurationSeconds,
	Spec.LowHealthThreshold * 100,
	Spec.EdgeFrameCount
))
