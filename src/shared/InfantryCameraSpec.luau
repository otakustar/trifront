--!strict

export type CameraProfile = {
	Mode: string,
	LockFirstPerson: boolean,
	ShowViewmodel: boolean,
	MinZoomDistance: number,
	MaxZoomDistance: number,
}

local InfantryCameraSpec = {
	Version = 1,
	DefaultMode = "FIRST_PERSON",
	ModeOrder = { "FIRST_PERSON", "THIRD_PERSON" },
	FirstPersonZoomDistance = 0.5,
	ThirdPersonMinZoomDistance = 6,
	ThirdPersonMaxZoomDistance = 14,
}

local modeById = {
	FIRST_PERSON = true,
	THIRD_PERSON = true,
}

function InfantryCameraSpec.NormalizeMode(modeId: unknown): string
	return if type(modeId) == "string" and modeById[modeId]
		then modeId
		else InfantryCameraSpec.DefaultMode
end

function InfantryCameraSpec.NextMode(modeId: unknown): string
	return if InfantryCameraSpec.NormalizeMode(modeId) == "FIRST_PERSON"
		then "THIRD_PERSON"
		else "FIRST_PERSON"
end

function InfantryCameraSpec.Resolve(modeId: unknown): CameraProfile
	local mode = InfantryCameraSpec.NormalizeMode(modeId)
	if mode == "THIRD_PERSON" then
		return {
			Mode = mode,
			LockFirstPerson = false,
			ShowViewmodel = false,
			MinZoomDistance = InfantryCameraSpec.ThirdPersonMinZoomDistance,
			MaxZoomDistance = InfantryCameraSpec.ThirdPersonMaxZoomDistance,
		}
	end
	return {
		Mode = mode,
		LockFirstPerson = true,
		ShowViewmodel = true,
		MinZoomDistance = InfantryCameraSpec.FirstPersonZoomDistance,
		MaxZoomDistance = InfantryCameraSpec.FirstPersonZoomDistance,
	}
end

function InfantryCameraSpec.CanToggle(roundActive, infantry, alive, menuOpen, downed): boolean
	return roundActive == true
		and infantry == true
		and alive == true
		and menuOpen ~= true
		and downed ~= true
end

return InfantryCameraSpec
