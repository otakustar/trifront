local Spec = require("../src/shared/PerformanceQualitySpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

check(Spec.Version == 3, "performance quality version mismatch")
check(#Spec.ProfileOrder == 3, "performance quality profile count mismatch")
check(Spec.DowngradeFps < Spec.UpgradeFps, "performance hysteresis missing")
check(Spec.DowngradeSampleCount < Spec.UpgradeSampleCount, "performance recovery must be slower")

local low = Spec.ResolveProfile("LOW")
local balanced = Spec.ResolveProfile("BALANCED")
local high = Spec.ResolveProfile("HIGH")
check(low ~= nil and balanced ~= nil and high ~= nil, "performance profile missing")
check(low.DustRateScale == 0.35 and balanced.DustRateScale == 0.65 and high.DustRateScale == 1, "dust scaling mismatch")
check(low.WorldEffectRateScale == 0.4
	and balanced.WorldEffectRateScale == 0.7
	and high.WorldEffectRateScale == 1, "world effect scaling mismatch")
check(Spec.WorldEffectScalableAttribute == "PerformanceScalable", "world effect scalable attribute mismatch")
check(Spec.WorldEffectBaseRateAttribute == "PerformanceBaseRate", "world effect base-rate attribute mismatch")
check(Spec.ResolveWorldEffectRate(120, "LOW") == 48, "low smoke rate mismatch")
check(Spec.ResolveWorldEffectRate(120, "BALANCED") == 84, "balanced smoke rate mismatch")
check(Spec.ResolveWorldEffectRate(120, "HIGH") == 120, "high smoke rate mismatch")
check(Spec.ResolveWorldEffectRate(-1, "LOW") == nil, "negative world effect rate accepted")
check(Spec.ResolveWorldEffectRate(0 / 0, "LOW") == nil, "invalid world effect rate accepted")
check(Spec.ResolveWorldEffectRate(120, "UNKNOWN") == nil, "unknown world effect profile accepted")
check(low.WorldWeaponMaxVisible == 6 and balanced.WorldWeaponMaxVisible == 10 and high.WorldWeaponMaxVisible == 16, "world weapon cap mismatch")
check(low.WorldWeaponMaxVisible * 20 == 120
	and balanced.WorldWeaponMaxVisible * 20 == 200
	and high.WorldWeaponMaxVisible * 36 == 576, "world weapon part ceilings mismatch")
check(low.WorldWeaponMaxDistance < balanced.WorldWeaponMaxDistance and balanced.WorldWeaponMaxDistance < high.WorldWeaponMaxDistance, "distance scaling mismatch")
check(low.WorldWeaponRefreshSeconds > balanced.WorldWeaponRefreshSeconds and balanced.WorldWeaponRefreshSeconds > high.WorldWeaponRefreshSeconds, "refresh scaling mismatch")
check(Spec.ResolveProfile("ULTRA") == nil, "unknown quality profile accepted")

check(Spec.ResolveInitialProfile("KEYBOARD_MOUSE", 1920, 1080).Id == "HIGH", "desktop initial profile mismatch")
check(Spec.ResolveInitialProfile("GAMEPAD", 1280, 720).Id == "HIGH", "gamepad initial profile mismatch")
check(Spec.ResolveInitialProfile("TOUCH", 1280, 720).Id == "BALANCED", "touch initial profile mismatch")
check(Spec.ResolveInitialProfile("KEYBOARD_MOUSE", 640, 360).Id == "BALANCED", "compact initial profile mismatch")

local state = Spec.Evaluate("HIGH", 30, 0, 0, 0)
check(not state.Changed and state.ProfileId == "HIGH" and state.LowSamples == 1, "first low sample changed quality")
state = Spec.Evaluate(state.ProfileId, 30, state.LowSamples, state.HighSamples, state.CooldownSeconds)
check(not state.Changed and state.LowSamples == 2, "second low sample changed quality")
state = Spec.Evaluate(state.ProfileId, 30, state.LowSamples, state.HighSamples, state.CooldownSeconds)
check(state.Changed and state.ProfileId == "BALANCED" and state.Reason == "LOW_FPS", "sustained low fps did not downgrade")
check(state.CooldownSeconds == Spec.SwitchCooldownSeconds, "downgrade cooldown missing")

local cooldownState = Spec.Evaluate(state.ProfileId, 30, 2, 0, state.CooldownSeconds)
check(not cooldownState.Changed and cooldownState.ProfileId == "BALANCED", "cooldown allowed immediate second downgrade")
local recovered = { ProfileId = "LOW", LowSamples = 0, HighSamples = 0, CooldownSeconds = 0 }
for _ = 1, Spec.UpgradeSampleCount - 1 do
	recovered = Spec.Evaluate(
		recovered.ProfileId,
		60,
		recovered.LowSamples,
		recovered.HighSamples,
		recovered.CooldownSeconds
	)
end
check(not recovered.Changed and recovered.ProfileId == "LOW", "quality recovered too early")
recovered = Spec.Evaluate(
	recovered.ProfileId,
	60,
	recovered.LowSamples,
	recovered.HighSamples,
	recovered.CooldownSeconds
)
check(recovered.Changed and recovered.ProfileId == "BALANCED" and recovered.Reason == "RECOVERED", "sustained healthy fps did not recover")

local neutral = Spec.Evaluate("BALANCED", 50, 2, 8, 0)
check(not neutral.Changed and neutral.LowSamples == 0 and neutral.HighSamples == 0, "neutral fps did not reset streaks")
for _, badFps in { 0 / 0, math.huge, 0, -1, 1001 } do
	local invalid = Spec.Evaluate("LOW", badFps, 2, 2, 1)
	check(not invalid.Changed and invalid.ProfileId == "LOW" and invalid.Reason == "INVALID", "invalid fps sample changed quality")
end
local fallback = Spec.Evaluate("UNKNOWN", 60, 0, 0, 0)
check(fallback.ProfileId == "HIGH", "unknown current profile did not use safe default")

local function repeatedFps(value, count)
	local samples = {}
	for _ = 1, count do
		table.insert(samples, value)
	end
	return samples
end

check(Spec.AcceptanceWindowSampleCount == 60, "performance acceptance window mismatch")
check(Spec.AcceptanceMaximumFrameDeltaSeconds == 1, "performance acceptance pause boundary mismatch")
check(Spec.AcceptanceMinimumAverageFps == 42, "performance acceptance average mismatch")
check(Spec.AcceptanceMinimumP10Fps == 30, "performance acceptance p10 mismatch")

local collecting = Spec.EvaluateAcceptance(repeatedFps(60, 59))
check(not collecting.Ready
	and not collecting.Passed
	and collecting.Code == "COLLECTING"
	and collecting.SampleCount == 59
	and collecting.WindowSeconds == 59, "incomplete performance window passed")
local accepted = Spec.EvaluateAcceptance(repeatedFps(60, 60))
check(accepted.Ready
	and accepted.Passed
	and accepted.Code == "PASS"
	and accepted.AverageFps == 60
	and accepted.P10Fps == 60
	and accepted.MinimumFps == 60, "healthy performance window rejected")
local averageLow = Spec.EvaluateAcceptance(repeatedFps(41, 60))
check(averageLow.Ready
	and not averageLow.Passed
	and averageLow.Code == "AVERAGE_FPS_LOW", "low average fps passed")
local p10LowSamples = repeatedFps(60, 60)
for index = 1, 6 do
	p10LowSamples[index] = 20
end
local p10Low = Spec.EvaluateAcceptance(p10LowSamples)
check(p10Low.Ready
	and not p10Low.Passed
	and p10Low.Code == "P10_FPS_LOW"
	and p10Low.AverageFps == 56
	and p10Low.P10Fps == 20, "low p10 fps passed")
local p10BoundarySamples = repeatedFps(60, 60)
for index = 1, 5 do
	p10BoundarySamples[index] = 20
end
local p10Boundary = Spec.EvaluateAcceptance(p10BoundarySamples)
check(p10Boundary.Passed and p10Boundary.P10Fps == 60, "p10 percentile boundary mismatch")
local invalidAcceptanceSamples = repeatedFps(60, 60)
invalidAcceptanceSamples[60] = 0 / 0
local invalidAcceptance = Spec.EvaluateAcceptance(invalidAcceptanceSamples)
check(not invalidAcceptance.Ready
	and not invalidAcceptance.Passed
	and invalidAcceptance.Code == "INVALID", "invalid acceptance sample passed")
local keyedAcceptanceSamples = repeatedFps(60, 60)
keyedAcceptanceSamples.EXTRA = 60
check(Spec.EvaluateAcceptance(keyedAcceptanceSamples).Code == "INVALID", "keyed acceptance sample passed")
check(Spec.EvaluateAcceptance(repeatedFps(60, 61)).Code == "INVALID", "oversized acceptance window passed")

print(string.format(
	"PERFORMANCE_QUALITY_SPEC_OK cases=%d version=%d profiles=%d fps=%d/%d samples=%d/%d acceptance=%ds_avg%d_p10%d parts=%d/%d/%d dust=%.2f/%.2f/%.2f effects=%.2f/%.2f/%.2f",
	cases,
	Spec.Version,
	#Spec.ProfileOrder,
	Spec.DowngradeFps,
	Spec.UpgradeFps,
	Spec.DowngradeSampleCount,
	Spec.UpgradeSampleCount,
	Spec.AcceptanceWindowSampleCount,
	Spec.AcceptanceMinimumAverageFps,
	Spec.AcceptanceMinimumP10Fps,
	low.WorldWeaponMaxVisible * 20,
	balanced.WorldWeaponMaxVisible * 20,
	high.WorldWeaponMaxVisible * 20,
	low.DustRateScale,
	balanced.DustRateScale,
	high.DustRateScale,
	low.WorldEffectRateScale,
	balanced.WorldEffectRateScale,
	high.WorldEffectRateScale
))
