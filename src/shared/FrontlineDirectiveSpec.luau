--!strict

export type Directive = {
	Id: string,
	DisplayName: string,
	ShortName: string,
	Description: string,
	Target: number,
	EventOrder: { string },
	EventSet: { [string]: boolean },
}

export type State = {
	RoundNumber: number,
	DirectiveId: string,
	Progress: number,
	Complete: boolean,
	ProcessedEvents: { [string]: boolean },
}

local FrontlineDirectiveSpec = {
	Version = 1,
	Order = { "ASSAULT", "OBJECTIVE", "RECON", "SUPPORT" },
	Reward = {
		Score = 100,
		Credits = 0,
		CounterAttribute = "DirectivesCompleted",
	},
}

local function directive(
	id: string,
	displayName: string,
	shortName: string,
	description: string,
	target: number,
	eventOrder: { string }
): Directive
	local eventSet: { [string]: boolean } = {}
	for _, eventId in eventOrder do
		eventSet[eventId] = true
	end
	return {
		Id = id,
		DisplayName = displayName,
		ShortName = shortName,
		Description = description,
		Target = target,
		EventOrder = eventOrder,
		EventSet = eventSet,
	}
end

local directives: { [string]: Directive } = {
	ASSAULT = directive("ASSAULT", "突击指令", "歼敌", "完成 5 次敌军击杀", 5, { "ELIMINATION" }),
	OBJECTIVE = directive(
		"OBJECTIVE",
		"目标指令",
		"占点",
		"参与 2 次基地或中央目标占领",
		2,
		{ "BASE_CAPTURE", "CENTRAL_CAPTURE" }
	),
	RECON = directive("RECON", "侦察指令", "侦察", "完成 3 次有效标记助攻", 3, { "SPOT_ASSIST" }),
	SUPPORT = directive(
		"SUPPORT",
		"支援指令",
		"支援",
		"完成 3 次救援或有效战地补给",
		3,
		{ "REVIVE", "FIELD_SUPPLY" }
	),
}

FrontlineDirectiveSpec.Directives = directives

local function finiteInteger(value: unknown, allowNegative: boolean): number?
	if typeof(value) ~= "number"
		or value ~= value
		or math.abs(value) == math.huge
		or math.abs(value) > 9007199254740991
		or value ~= math.floor(value)
		or (not allowNegative and value <= 0)
	then
		return nil
	end
	return value
end

function FrontlineDirectiveSpec.Resolve(directiveId: unknown): Directive?
	if typeof(directiveId) ~= "string" then
		return nil
	end
	return directives[directiveId]
end

function FrontlineDirectiveSpec.AssignId(userId: unknown, roundNumber: unknown): string?
	local safeUserId = finiteInteger(userId, true)
	local safeRound = finiteInteger(roundNumber, false)
	if safeUserId == nil or safeRound == nil then
		return nil
	end
	local count = #FrontlineDirectiveSpec.Order
	local index = ((safeUserId % count) + ((safeRound - 1) % count)) % count + 1
	return FrontlineDirectiveSpec.Order[index]
end

function FrontlineDirectiveSpec.NewState(userId: unknown, roundNumber: unknown, overrideDirectiveId: unknown?): State?
	local safeRound = finiteInteger(roundNumber, false)
	if safeRound == nil then
		return nil
	end
	local directiveId = if overrideDirectiveId == nil
		then FrontlineDirectiveSpec.AssignId(userId, safeRound)
		else if FrontlineDirectiveSpec.Resolve(overrideDirectiveId) then overrideDirectiveId :: string else nil
	if not directiveId then
		return nil
	end
	return {
		RoundNumber = safeRound,
		DirectiveId = directiveId,
		Progress = 0,
		Complete = false,
		ProcessedEvents = {},
	}
end

function FrontlineDirectiveSpec.Advance(state: State?, eventId: unknown, eventKey: unknown): (boolean, boolean)
	if typeof(state) ~= "table"
		or finiteInteger(state.RoundNumber, false) == nil
		or typeof(state.DirectiveId) ~= "string"
		or finiteInteger(state.Progress, true) == nil
		or state.Progress < 0
		or typeof(state.Complete) ~= "boolean"
		or typeof(state.ProcessedEvents) ~= "table"
		or typeof(eventId) ~= "string"
		or eventId == ""
		or #eventId > 64
		or typeof(eventKey) ~= "string"
		or eventKey == ""
		or #eventKey > 160
	then
		return false, false
	end
	local definition = directives[state.DirectiveId]
	if not definition
		or state.Progress > definition.Target
		or state.Complete
		or definition.EventSet[eventId] ~= true
		or state.ProcessedEvents[eventKey]
	then
		return false, false
	end
	state.ProcessedEvents[eventKey] = true
	state.Progress = math.min(definition.Target, state.Progress + 1)
	local completedNow = state.Progress >= definition.Target
	if completedNow then
		state.Complete = true
	end
	return true, completedNow
end

function FrontlineDirectiveSpec.Snapshot(state: State?): { [string]: any }?
	if typeof(state) ~= "table" or not directives[state.DirectiveId] then
		return nil
	end
	return {
		RoundNumber = state.RoundNumber,
		DirectiveId = state.DirectiveId,
		Progress = state.Progress,
		Target = directives[state.DirectiveId].Target,
		Complete = state.Complete,
	}
end

return FrontlineDirectiveSpec
