--!strict

export type Rgb = { number }
export type Profile = {
	Id: string,
	DisplayName: string,
	Announcement: string,
	DurationSeconds: number,
	Lighting: {
		Brightness: number,
		ClockTime: number,
		ExposureCompensation: number,
		Ambient: Rgb,
		OutdoorAmbient: Rgb,
	},
	Atmosphere: {
		Density: number,
		Offset: number,
		Haze: number,
		Glare: number,
		Color: Rgb,
		Decay: Rgb,
	},
	Clouds: {
		Cover: number,
		Density: number,
		Color: Rgb,
	},
	ColorCorrection: {
		Brightness: number,
		Contrast: number,
		Saturation: number,
		TintColor: Rgb,
	},
	Bloom: {
		Intensity: number,
		Size: number,
		Threshold: number,
	},
	SunRays: {
		Intensity: number,
		Spread: number,
	},
	Dust: {
		Rate: number,
		Color: Rgb,
	},
}

local order = { "CLEAR", "OVERCAST", "DUST_FRONT" }

local profiles: { [string]: Profile } = {
	CLEAR = {
		Id = "CLEAR",
		DisplayName = "晴朗",
		Announcement = "天气转晴，远距离视野恢复",
		DurationSeconds = 180,
		Lighting = {
			Brightness = 2.35,
			ClockTime = 14.2,
			ExposureCompensation = 0.05,
			Ambient = { 105, 112, 126 },
			OutdoorAmbient = { 132, 140, 154 },
		},
		Atmosphere = {
			Density = 0.22,
			Offset = 0.12,
			Haze = 0.75,
			Glare = 0.12,
			Color = { 205, 222, 239 },
			Decay = { 113, 132, 157 },
		},
		Clouds = {
			Cover = 0.24,
			Density = 0.34,
			Color = { 238, 243, 249 },
		},
		ColorCorrection = {
			Brightness = 0.025,
			Contrast = 0.075,
			Saturation = 0.1,
			TintColor = { 255, 252, 245 },
		},
		Bloom = {
			Intensity = 0.18,
			Size = 24,
			Threshold = 1.1,
		},
		SunRays = {
			Intensity = 0.035,
			Spread = 0.78,
		},
		Dust = {
			Rate = 0,
			Color = { 204, 183, 145 },
		},
	},
	OVERCAST = {
		Id = "OVERCAST",
		DisplayName = "阴云",
		Announcement = "阴云压境，战场能见度下降",
		DurationSeconds = 140,
		Lighting = {
			Brightness = 1.75,
			ClockTime = 15.1,
			ExposureCompensation = -0.08,
			Ambient = { 82, 91, 106 },
			OutdoorAmbient = { 103, 113, 128 },
		},
		Atmosphere = {
			Density = 0.31,
			Offset = 0.08,
			Haze = 1.65,
			Glare = 0.04,
			Color = { 174, 188, 205 },
			Decay = { 90, 101, 118 },
		},
		Clouds = {
			Cover = 0.68,
			Density = 0.58,
			Color = { 158, 167, 180 },
		},
		ColorCorrection = {
			Brightness = -0.03,
			Contrast = 0.09,
			Saturation = -0.04,
			TintColor = { 222, 232, 243 },
		},
		Bloom = {
			Intensity = 0.12,
			Size = 20,
			Threshold = 1.3,
		},
		SunRays = {
			Intensity = 0.012,
			Spread = 0.72,
		},
		Dust = {
			Rate = 0,
			Color = { 190, 182, 166 },
		},
	},
	DUST_FRONT = {
		Id = "DUST_FRONT",
		DisplayName = "沙尘前线",
		Announcement = "沙尘前线进入战区，注意近距离交火",
		DurationSeconds = 95,
		Lighting = {
			Brightness = 1.45,
			ClockTime = 16.4,
			ExposureCompensation = -0.17,
			Ambient = { 103, 83, 61 },
			OutdoorAmbient = { 129, 103, 75 },
		},
		Atmosphere = {
			Density = 0.47,
			Offset = 0.03,
			Haze = 3.15,
			Glare = 0.02,
			Color = { 210, 170, 118 },
			Decay = { 112, 76, 48 },
		},
		Clouds = {
			Cover = 0.82,
			Density = 0.72,
			Color = { 142, 119, 91 },
		},
		ColorCorrection = {
			Brightness = -0.06,
			Contrast = 0.14,
			Saturation = -0.06,
			TintColor = { 242, 196, 139 },
		},
		Bloom = {
			Intensity = 0.1,
			Size = 18,
			Threshold = 1.35,
		},
		SunRays = {
			Intensity = 0.015,
			Spread = 0.65,
		},
		Dust = {
			Rate = 115,
			Color = { 211, 178, 126 },
		},
	},
}

local WeatherSpec = {
	Version = 2,
	DefaultId = "CLEAR",
	TransitionSeconds = 6,
	StudioTransitionSeconds = 0.2,
	Order = order,
	Profiles = profiles,
}

function WeatherSpec.Resolve(weatherId: any): Profile
	return profiles[weatherId] or profiles[WeatherSpec.DefaultId]
end

function WeatherSpec.NextId(weatherId: any): string
	for index, id in order do
		if id == weatherId then
			return order[(index % #order) + 1]
		end
	end
	return WeatherSpec.DefaultId
end

return WeatherSpec
