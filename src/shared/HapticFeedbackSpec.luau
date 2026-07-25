--!strict

export type EventDefinition = {
	Id: string,
	EffectType: string,
	CooldownSeconds: number,
	LifetimeSeconds: number,
	Spatial: boolean,
	Radius: number,
}

export type RequestResult = {
	Accepted: boolean,
	Code: string,
	EventId: string,
	EffectType: string,
	CooldownRemaining: number,
	LifetimeSeconds: number,
	Spatial: boolean,
	Radius: number,
}

local eventOrder = {
	"LOCAL_RIFLE_SHOT",
	"LOCAL_TANK_SHOT",
	"LOCAL_JET_SHOT",
	"HIT_CONFIRM",
	"KILL_CONFIRM",
	"DAMAGE_RECEIVED",
	"FRAG_EXPLOSION",
	"VEHICLE_EXPLOSION",
	"REVIVE_COMPLETE",
	"BASE_CAPTURE",
}

local events: { [string]: EventDefinition } = {
	LOCAL_RIFLE_SHOT = {
		Id = "LOCAL_RIFLE_SHOT",
		EffectType = "GameplayCollision",
		CooldownSeconds = 0.11,
		LifetimeSeconds = 1.5,
		Spatial = false,
		Radius = 0,
	},
	LOCAL_TANK_SHOT = {
		Id = "LOCAL_TANK_SHOT",
		EffectType = "GameplayExplosion",
		CooldownSeconds = 0.5,
		LifetimeSeconds = 2.5,
		Spatial = false,
		Radius = 0,
	},
	LOCAL_JET_SHOT = {
		Id = "LOCAL_JET_SHOT",
		EffectType = "GameplayCollision",
		CooldownSeconds = 0.12,
		LifetimeSeconds = 1.5,
		Spatial = false,
		Radius = 0,
	},
	HIT_CONFIRM = {
		Id = "HIT_CONFIRM",
		EffectType = "UIClick",
		CooldownSeconds = 0.08,
		LifetimeSeconds = 1,
		Spatial = false,
		Radius = 0,
	},
	KILL_CONFIRM = {
		Id = "KILL_CONFIRM",
		EffectType = "UINotification",
		CooldownSeconds = 0.3,
		LifetimeSeconds = 1.5,
		Spatial = false,
		Radius = 0,
	},
	DAMAGE_RECEIVED = {
		Id = "DAMAGE_RECEIVED",
		EffectType = "GameplayCollision",
		CooldownSeconds = 0.15,
		LifetimeSeconds = 1.5,
		Spatial = false,
		Radius = 0,
	},
	FRAG_EXPLOSION = {
		Id = "FRAG_EXPLOSION",
		EffectType = "GameplayExplosion",
		CooldownSeconds = 0.35,
		LifetimeSeconds = 2.5,
		Spatial = true,
		Radius = 220,
	},
	VEHICLE_EXPLOSION = {
		Id = "VEHICLE_EXPLOSION",
		EffectType = "GameplayExplosion",
		CooldownSeconds = 0.6,
		LifetimeSeconds = 3,
		Spatial = true,
		Radius = 420,
	},
	REVIVE_COMPLETE = {
		Id = "REVIVE_COMPLETE",
		EffectType = "UINotification",
		CooldownSeconds = 0.5,
		LifetimeSeconds = 1.5,
		Spatial = false,
		Radius = 0,
	},
	BASE_CAPTURE = {
		Id = "BASE_CAPTURE",
		EffectType = "UINotification",
		CooldownSeconds = 1,
		LifetimeSeconds = 2,
		Spatial = false,
		Radius = 0,
	},
}

local allowedEffectTypes = {
	GameplayCollision = true,
	GameplayExplosion = true,
	UIClick = true,
	UINotification = true,
}

local HapticFeedbackSpec = {
	Version = 1,
	Mode = "GAMEPAD_HAPTIC_EFFECT_V1",
	ApiClass = "HapticEffect",
	MaxActiveEffects = 4,
	EventOrder = eventOrder,
	Events = events,
}

local function finite(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function result(definition: EventDefinition?, accepted: boolean, code: string, remaining: number): RequestResult
	return {
		Accepted = accepted,
		Code = code,
		EventId = if definition then definition.Id else "",
		EffectType = if definition then definition.EffectType else "",
		CooldownRemaining = math.max(0, remaining),
		LifetimeSeconds = if definition then definition.LifetimeSeconds else 0,
		Spatial = if definition then definition.Spatial else false,
		Radius = if definition then definition.Radius else 0,
	}
end

function HapticFeedbackSpec.Resolve(eventId: unknown): EventDefinition?
	if typeof(eventId) ~= "string" then
		return nil
	end
	return events[eventId]
end

function HapticFeedbackSpec.ShotEventId(weaponType: unknown): string?
	if weaponType == "Tank" then
		return "LOCAL_TANK_SHOT"
	elseif weaponType == "Jet" then
		return "LOCAL_JET_SHOT"
	elseif typeof(weaponType) == "string" and weaponType ~= "" then
		return "LOCAL_RIFLE_SHOT"
	end
	return nil
end

function HapticFeedbackSpec.AudioEventId(slotId: unknown): string?
	if slotId == "FRAG_EXPLOSION"
		or slotId == "VEHICLE_EXPLOSION"
		or slotId == "REVIVE_COMPLETE"
		or slotId == "BASE_CAPTURE"
	then
		return slotId :: string
	end
	return nil
end

function HapticFeedbackSpec.ResolveRequest(
	eventId: unknown,
	inputMode: unknown,
	now: unknown,
	lastPlayedAt: unknown,
	activeCount: unknown
): RequestResult
	local definition = HapticFeedbackSpec.Resolve(eventId)
	if not definition then
		return result(nil, false, "UNKNOWN_EVENT", 0)
	end
	if inputMode ~= "GAMEPAD" then
		return result(definition, false, "MODE_DISABLED", 0)
	end
	if not finite(now) or (now :: number) < 0 then
		return result(definition, false, "INVALID_TIME", 0)
	end
	if not finite(activeCount)
		or (activeCount :: number) < 0
		or (activeCount :: number) ~= math.floor(activeCount :: number)
	then
		return result(definition, false, "ACTIVE_CAP", 0)
	end
	if (activeCount :: number) >= HapticFeedbackSpec.MaxActiveEffects then
		return result(definition, false, "ACTIVE_CAP", 0)
	end
	if lastPlayedAt ~= nil then
		if not finite(lastPlayedAt)
			or (lastPlayedAt :: number) < 0
			or (lastPlayedAt :: number) > (now :: number)
		then
			return result(definition, false, "INVALID_TIME", 0)
		end
		local elapsed = (now :: number) - (lastPlayedAt :: number)
		local remaining = definition.CooldownSeconds - elapsed
		if remaining > 0.000001 then
			return result(definition, false, "COOLDOWN", remaining)
		end
	end
	return result(definition, true, "ACCEPTED", 0)
end

function HapticFeedbackSpec.ValidateCatalog(): (boolean, string)
	if HapticFeedbackSpec.Version ~= 1
		or HapticFeedbackSpec.Mode ~= "GAMEPAD_HAPTIC_EFFECT_V1"
		or HapticFeedbackSpec.ApiClass ~= "HapticEffect"
		or HapticFeedbackSpec.MaxActiveEffects ~= 4
	then
		return false, "HEADER"
	end
	local seen = {}
	for _, eventId in eventOrder do
		if seen[eventId] then
			return false, "DUPLICATE_EVENT"
		end
		seen[eventId] = true
		local definition = events[eventId]
		if not definition or definition.Id ~= eventId then
			return false, "MISSING_EVENT"
		end
		if not allowedEffectTypes[definition.EffectType] then
			return false, "EFFECT_TYPE"
		end
		if not finite(definition.CooldownSeconds)
			or definition.CooldownSeconds < 0
			or not finite(definition.LifetimeSeconds)
			or definition.LifetimeSeconds <= 0
			or not finite(definition.Radius)
			or definition.Radius < 0
			or (definition.Spatial and definition.Radius <= 0)
			or (not definition.Spatial and definition.Radius ~= 0)
		then
			return false, "BOUNDS"
		end
	end
	local count = 0
	for eventId in events do
		count += 1
		if not seen[eventId] then
			return false, "UNORDERED_EVENT"
		end
	end
	if count ~= #eventOrder then
		return false, "COUNT"
	end
	return true, "READY"
end

return HapticFeedbackSpec
