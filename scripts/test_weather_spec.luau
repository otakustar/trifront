local WeatherSpec = require("../src/shared/WeatherSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local seen = {}
check(WeatherSpec.Version == 2, "weather version mismatch")
check(WeatherSpec.DefaultId == "CLEAR", "default weather mismatch")
check(#WeatherSpec.Order == 3, "weather profile count mismatch")
check(WeatherSpec.TransitionSeconds > 0, "weather transition must be positive")
check(WeatherSpec.StudioTransitionSeconds > 0, "Studio transition must be positive")
check(WeatherSpec.StudioTransitionSeconds < WeatherSpec.TransitionSeconds, "Studio transition must be faster")

for _, weatherId in WeatherSpec.Order do
	local profile = WeatherSpec.Profiles[weatherId]
	check(profile ~= nil and profile.Id == weatherId, "missing weather profile: " .. weatherId)
	assert(profile)
	check(not seen[weatherId], "duplicate weather id: " .. weatherId)
	seen[weatherId] = true
	check(profile.DisplayName ~= "" and profile.Announcement ~= "", "weather text missing: " .. weatherId)
	check(profile.DurationSeconds >= 60 and profile.DurationSeconds <= 300, "unsafe weather duration: " .. weatherId)
	check(profile.Lighting.Brightness >= 0 and profile.Lighting.Brightness <= 5, "brightness out of range: " .. weatherId)
	check(profile.Lighting.ClockTime >= 0 and profile.Lighting.ClockTime < 24, "clock time out of range: " .. weatherId)
	check(profile.Lighting.ExposureCompensation >= -1 and profile.Lighting.ExposureCompensation <= 1, "exposure out of range: " .. weatherId)
	check(profile.Atmosphere.Density >= 0 and profile.Atmosphere.Density <= 1, "atmosphere density out of range: " .. weatherId)
	check(profile.Atmosphere.Offset >= -1 and profile.Atmosphere.Offset <= 1, "atmosphere offset out of range: " .. weatherId)
	check(profile.Atmosphere.Haze >= 0 and profile.Atmosphere.Haze <= 10, "haze out of range: " .. weatherId)
	check(profile.Atmosphere.Glare >= 0 and profile.Atmosphere.Glare <= 10, "glare out of range: " .. weatherId)
	check(profile.Clouds.Cover >= 0 and profile.Clouds.Cover <= 1, "cloud cover out of range: " .. weatherId)
	check(profile.Clouds.Density >= 0 and profile.Clouds.Density <= 1, "cloud density out of range: " .. weatherId)
	check(profile.ColorCorrection.Brightness >= -1 and profile.ColorCorrection.Brightness <= 1, "color brightness out of range: " .. weatherId)
	check(profile.ColorCorrection.Contrast >= -1 and profile.ColorCorrection.Contrast <= 1, "contrast out of range: " .. weatherId)
	check(profile.ColorCorrection.Saturation >= -1 and profile.ColorCorrection.Saturation <= 1, "saturation out of range: " .. weatherId)
	check(profile.Bloom.Intensity >= 0 and profile.Bloom.Intensity <= 1, "bloom intensity out of range: " .. weatherId)
	check(profile.Bloom.Size >= 0 and profile.Bloom.Size <= 56, "bloom size out of range: " .. weatherId)
	check(profile.Bloom.Threshold >= 0 and profile.Bloom.Threshold <= 2, "bloom threshold out of range: " .. weatherId)
	check(profile.SunRays.Intensity >= 0 and profile.SunRays.Intensity <= 0.2, "sun-rays intensity out of range: " .. weatherId)
	check(profile.SunRays.Spread >= 0 and profile.SunRays.Spread <= 1, "sun-rays spread out of range: " .. weatherId)
	check(profile.Dust.Rate >= 0 and profile.Dust.Rate <= 300, "dust rate out of range: " .. weatherId)
	for _, rgb in {
		profile.Lighting.Ambient,
		profile.Lighting.OutdoorAmbient,
		profile.Atmosphere.Color,
		profile.Atmosphere.Decay,
		profile.Clouds.Color,
		profile.ColorCorrection.TintColor,
		profile.Dust.Color,
	} do
		check(#rgb == 3, "RGB channel count mismatch: " .. weatherId)
		for _, channel in rgb do
			check(channel >= 0 and channel <= 255 and channel == math.floor(channel), "RGB channel out of range: " .. weatherId)
		end
	end
end

check(WeatherSpec.NextId("CLEAR") == "OVERCAST", "clear weather cycle mismatch")
check(WeatherSpec.NextId("OVERCAST") == "DUST_FRONT", "overcast weather cycle mismatch")
check(WeatherSpec.NextId("DUST_FRONT") == "CLEAR", "dust weather cycle mismatch")
check(WeatherSpec.NextId("UNKNOWN") == "CLEAR", "unknown weather fallback mismatch")
check(WeatherSpec.Resolve("UNKNOWN").Id == "CLEAR", "unknown weather resolution mismatch")
check(WeatherSpec.Profiles.CLEAR.Dust.Rate == 0, "clear weather emitted dust")
check(WeatherSpec.Profiles.OVERCAST.Dust.Rate == 0, "overcast weather emitted dust")
check(WeatherSpec.Profiles.DUST_FRONT.Dust.Rate > 0, "dust front emitted no dust")
check(WeatherSpec.Profiles.DUST_FRONT.Atmosphere.Density > WeatherSpec.Profiles.CLEAR.Atmosphere.Density, "dust front did not reduce visibility")
check(WeatherSpec.Profiles.DUST_FRONT.Clouds.Cover > WeatherSpec.Profiles.OVERCAST.Clouds.Cover, "dust front cloud cover mismatch")
check(WeatherSpec.Profiles.CLEAR.ColorCorrection.Saturation >= 0.1, "clear weather is not vivid enough")
check(WeatherSpec.Profiles.OVERCAST.ColorCorrection.Saturation >= -0.05, "overcast washes faction colors out")
check(WeatherSpec.Profiles.DUST_FRONT.ColorCorrection.Saturation >= -0.08, "dust front washes faction colors out")
check(WeatherSpec.Profiles.CLEAR.Bloom.Intensity > WeatherSpec.Profiles.DUST_FRONT.Bloom.Intensity, "clear-weather neon separation mismatch")

print(string.format(
	"WEATHER_SPEC_OK cases=%d profiles=%d cycle=%s>%s>%s",
	cases,
	#WeatherSpec.Order,
	WeatherSpec.Order[1],
	WeatherSpec.Order[2],
	WeatherSpec.Order[3]
))
