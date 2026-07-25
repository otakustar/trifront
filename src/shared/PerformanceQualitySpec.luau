--!strict

export type Profile = {
	Id: string,
	DustRateScale: number,
	WorldEffectRateScale: number,
	WorldWeaponMaxVisible: number,
	WorldWeaponMaxDistance: number,
	WorldWeaponRefreshSeconds: number,
}

export type Evaluation = {
	ProfileId: string,
	LowSamples: number,
	HighSamples: number,
	CooldownSeconds: number,
	Changed: boolean,
	Reason: string,
}

export type Acceptance = {
	Ready: boolean,
	Passed: boolean,
	Code: string,
	SampleCount: number,
	WindowSeconds: number,
	AverageFps: number,
	P10Fps: number,
	MinimumFps: number,
}

local profileOrder = { "LOW", "BALANCED", "HIGH" }
local profiles: { [string]: Profile } = {
	LOW = {
		Id = "LOW",
		DustRateScale = 0.35,
		WorldEffectRateScale = 0.4,
		WorldWeaponMaxVisible = 6,
		WorldWeaponMaxDistance = 160,
		WorldWeaponRefreshSeconds = 0.65,
	},
	BALANCED = {
		Id = "BALANCED",
		DustRateScale = 0.65,
		WorldEffectRateScale = 0.7,
		WorldWeaponMaxVisible = 10,
		WorldWeaponMaxDistance = 220,
		WorldWeaponRefreshSeconds = 0.5,
	},
	HIGH = {
		Id = "HIGH",
		DustRateScale = 1,
		WorldEffectRateScale = 1,
		WorldWeaponMaxVisible = 16,
		WorldWeaponMaxDistance = 260,
		WorldWeaponRefreshSeconds = 0.35,
	},
}

local rankById = {}
for rank, profileId in profileOrder do
	rankById[profileId] = rank
end

local PerformanceQualitySpec = {
	Version = 3,
	ProfileOrder = profileOrder,
	Profiles = profiles,
	DefaultDesktopId = "HIGH",
	DefaultTouchId = "BALANCED",
	CompactDimensionPixels = 480,
	SampleIntervalSeconds = 1,
	DowngradeFps = 42,
	UpgradeFps = 56,
	DowngradeSampleCount = 3,
	UpgradeSampleCount = 12,
	SwitchCooldownSeconds = 8,
	MaximumFrameDeltaSeconds = 0.5,
	AcceptanceWindowSampleCount = 60,
	AcceptanceMaximumFrameDeltaSeconds = 1,
	AcceptanceMinimumAverageFps = 42,
	AcceptanceMinimumP10Fps = 30,
	WorldEffectScalableAttribute = "PerformanceScalable",
	WorldEffectBaseRateAttribute = "PerformanceBaseRate",
}

function PerformanceQualitySpec.IsFiniteNumber(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function PerformanceQualitySpec.ResolveProfile(profileId: unknown): Profile?
	return if type(profileId) == "string" then profiles[profileId] else nil
end

function PerformanceQualitySpec.ResolveWorldEffectRate(baseRate: unknown, profileId: unknown): number?
	if not PerformanceQualitySpec.IsFiniteNumber(baseRate) or (baseRate :: number) < 0 then
		return nil
	end
	local profile = PerformanceQualitySpec.ResolveProfile(profileId)
	if not profile then
		return nil
	end
	return (baseRate :: number) * profile.WorldEffectRateScale
end

function PerformanceQualitySpec.ResolveInitialProfile(inputMode: unknown, width: unknown, height: unknown): Profile
	local compact = PerformanceQualitySpec.IsFiniteNumber(width)
		and PerformanceQualitySpec.IsFiniteNumber(height)
		and (width :: number) > 0
		and (height :: number) > 0
		and math.min(width :: number, height :: number) <= PerformanceQualitySpec.CompactDimensionPixels
	if inputMode == "TOUCH" or compact then
		return profiles[PerformanceQualitySpec.DefaultTouchId]
	end
	return profiles[PerformanceQualitySpec.DefaultDesktopId]
end

local function roundedTenth(value: number): number
	return math.floor(value * 10 + 0.5) / 10
end

function PerformanceQualitySpec.EvaluateAcceptance(samples: unknown): Acceptance
	local invalid = {
		Ready = false,
		Passed = false,
		Code = "INVALID",
		SampleCount = 0,
		WindowSeconds = 0,
		AverageFps = 0,
		P10Fps = 0,
		MinimumFps = 0,
	}
	if type(samples) ~= "table" then
		return invalid
	end

	local source = samples :: { [any]: any }
	local sampleCount = #source
	if sampleCount > PerformanceQualitySpec.AcceptanceWindowSampleCount then
		return invalid
	end
	for key in source do
		if type(key) ~= "number"
			or key % 1 ~= 0
			or key < 1
			or key > sampleCount
		then
			return invalid
		end
	end

	local sorted = {}
	local total = 0
	for index = 1, sampleCount do
		local sample = source[index]
		if not PerformanceQualitySpec.IsFiniteNumber(sample)
			or sample <= 0
			or sample > 1000
		then
			return invalid
		end
		total += sample
		table.insert(sorted, sample)
	end
	table.sort(sorted)

	local averageFps = if sampleCount > 0 then roundedTenth(total / sampleCount) else 0
	local p10Index = math.max(1, math.ceil(sampleCount * 0.1))
	local p10Fps = if sampleCount > 0 then roundedTenth(sorted[p10Index]) else 0
	local minimumFps = if sampleCount > 0 then roundedTenth(sorted[1]) else 0
	if sampleCount < PerformanceQualitySpec.AcceptanceWindowSampleCount then
		return {
			Ready = false,
			Passed = false,
			Code = "COLLECTING",
			SampleCount = sampleCount,
			WindowSeconds = sampleCount * PerformanceQualitySpec.SampleIntervalSeconds,
			AverageFps = averageFps,
			P10Fps = p10Fps,
			MinimumFps = minimumFps,
		}
	end

	local code = "PASS"
	if averageFps < PerformanceQualitySpec.AcceptanceMinimumAverageFps then
		code = "AVERAGE_FPS_LOW"
	elseif p10Fps < PerformanceQualitySpec.AcceptanceMinimumP10Fps then
		code = "P10_FPS_LOW"
	end
	return {
		Ready = true,
		Passed = code == "PASS",
		Code = code,
		SampleCount = sampleCount,
		WindowSeconds = sampleCount * PerformanceQualitySpec.SampleIntervalSeconds,
		AverageFps = averageFps,
		P10Fps = p10Fps,
		MinimumFps = minimumFps,
	}
end

function PerformanceQualitySpec.Evaluate(
	currentProfileId: unknown,
	sampleFps: unknown,
	previousLowSamples: unknown,
	previousHighSamples: unknown,
	previousCooldownSeconds: unknown
): Evaluation
	local profile = PerformanceQualitySpec.ResolveProfile(currentProfileId) or profiles[PerformanceQualitySpec.DefaultDesktopId]
	local rank = rankById[profile.Id]
	local lowSamples = if PerformanceQualitySpec.IsFiniteNumber(previousLowSamples)
		then math.clamp(math.floor(previousLowSamples :: number), 0, PerformanceQualitySpec.DowngradeSampleCount)
		else 0
	local highSamples = if PerformanceQualitySpec.IsFiniteNumber(previousHighSamples)
		then math.clamp(math.floor(previousHighSamples :: number), 0, PerformanceQualitySpec.UpgradeSampleCount)
		else 0
	local cooldown = if PerformanceQualitySpec.IsFiniteNumber(previousCooldownSeconds)
		then math.max(0, previousCooldownSeconds :: number)
		else 0
	local fpsValid = PerformanceQualitySpec.IsFiniteNumber(sampleFps)
		and (sampleFps :: number) > 0
		and (sampleFps :: number) <= 1000
	if not fpsValid then
		return {
			ProfileId = profile.Id,
			LowSamples = 0,
			HighSamples = 0,
			CooldownSeconds = math.max(0, cooldown - PerformanceQualitySpec.SampleIntervalSeconds),
			Changed = false,
			Reason = "INVALID",
		}
	end

	local fps = sampleFps :: number
	if fps < PerformanceQualitySpec.DowngradeFps then
		lowSamples = math.min(PerformanceQualitySpec.DowngradeSampleCount, lowSamples + 1)
		highSamples = 0
	elseif fps >= PerformanceQualitySpec.UpgradeFps then
		highSamples = math.min(PerformanceQualitySpec.UpgradeSampleCount, highSamples + 1)
		lowSamples = 0
	else
		lowSamples = 0
		highSamples = 0
	end
	cooldown = math.max(0, cooldown - PerformanceQualitySpec.SampleIntervalSeconds)

	local nextRank = rank
	local reason = "STABLE"
	if cooldown <= 0 and lowSamples >= PerformanceQualitySpec.DowngradeSampleCount and rank > 1 then
		nextRank = rank - 1
		reason = "LOW_FPS"
	elseif cooldown <= 0 and highSamples >= PerformanceQualitySpec.UpgradeSampleCount and rank < #profileOrder then
		nextRank = rank + 1
		reason = "RECOVERED"
	end
	if nextRank ~= rank then
		return {
			ProfileId = profileOrder[nextRank],
			LowSamples = 0,
			HighSamples = 0,
			CooldownSeconds = PerformanceQualitySpec.SwitchCooldownSeconds,
			Changed = true,
			Reason = reason,
		}
	end
	return {
		ProfileId = profile.Id,
		LowSamples = lowSamples,
		HighSamples = highSamples,
		CooldownSeconds = cooldown,
		Changed = false,
		Reason = reason,
	}
end

return PerformanceQualitySpec
