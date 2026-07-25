--!strict

export type Scenario = {
	Id: string,
	Mode: string,
	Context: string,
	RequiredEvents: { string },
	RequiresTouchLayout: boolean,
}

export type TouchLayoutEvidence = {
	VisibleButtonCount: number,
	NoOverlap: boolean,
	WithinViewport: boolean,
	MinimumTarget: number,
	TextFits: boolean,
}

export type Capture = {
	ScenarioId: string,
	Mode: string,
	Context: string,
	PreferredInputName: string,
	PlatformName: string,
	ViewportWidth: number,
	ViewportHeight: number,
	LayoutRevision: number,
	TouchLayoutPassed: boolean,
	Active: boolean,
	InvalidCode: string,
	EventCount: number,
	CompletedCount: number,
	SourceMismatchCount: number,
	Events: { [string]: boolean },
}

export type ScenarioResult = {
	Ready: boolean,
	Passed: boolean,
	Code: string,
	ScenarioId: string,
	Mode: string,
	Context: string,
	PreferredInputName: string,
	PlatformName: string,
	ViewportWidth: number,
	ViewportHeight: number,
	LayoutRevision: number,
	TouchLayoutPassed: boolean,
	RequiredCount: number,
	CompletedCount: number,
	MissingCount: number,
	EventCount: number,
	SourceMismatchCount: number,
}

export type Suite = {
	Results: { [string]: ScenarioResult },
}

export type SuiteResult = {
	Ready: boolean,
	Passed: boolean,
	Code: string,
	CompletedScenarios: number,
	RequiredScenarios: number,
	PendingScenarioId: string,
}

local touchVehicleEvents = {
	"FIRE_BEGIN",
	"FIRE_END",
	"SPOT_BEGIN",
	"TACTICAL_BEGIN",
	"VEHICLE_MOVE_TOUCH",
	"VEHICLE_MOVE",
	"VEHICLE_LOOK_TOUCH",
	"VEHICLE_LOOK",
	"EXIT_VEHICLE_BEGIN",
	"EXIT_TRANSITION",
}

local gamepadVehicleEvents = {
	"FIRE_BEGIN",
	"FIRE_END",
	"SPOT_BEGIN",
	"TACTICAL_BEGIN",
	"VEHICLE_MOVE_STICK",
	"VEHICLE_MOVE",
	"VEHICLE_LOOK_STICK",
	"VEHICLE_LOOK",
	"EXIT_VEHICLE_BEGIN",
	"EXIT_TRANSITION",
}

local scenarioOrder = {
	"TOUCH_INFANTRY",
	"TOUCH_TANK",
	"TOUCH_JET",
	"GAMEPAD_INFANTRY",
	"GAMEPAD_TANK",
	"GAMEPAD_JET",
}

local scenarios: { [string]: Scenario } = {
	TOUCH_INFANTRY = {
		Id = "TOUCH_INFANTRY",
		Mode = "TOUCH",
		Context = "INFANTRY",
		RequiredEvents = {
			"FIRE_BEGIN",
			"FIRE_END",
			"AIM_BEGIN",
			"AIM_END",
			"RELOAD_BEGIN",
			"SPOT_BEGIN",
			"TACTICAL_BEGIN",
			"INFANTRY_MOVE_TOUCH",
			"INFANTRY_MOVE",
		},
		RequiresTouchLayout = true,
	},
	TOUCH_TANK = {
		Id = "TOUCH_TANK",
		Mode = "TOUCH",
		Context = "VEHICLE_TANK",
		RequiredEvents = touchVehicleEvents,
		RequiresTouchLayout = true,
	},
	TOUCH_JET = {
		Id = "TOUCH_JET",
		Mode = "TOUCH",
		Context = "VEHICLE_JET",
		RequiredEvents = touchVehicleEvents,
		RequiresTouchLayout = true,
	},
	GAMEPAD_INFANTRY = {
		Id = "GAMEPAD_INFANTRY",
		Mode = "GAMEPAD",
		Context = "INFANTRY",
		RequiredEvents = {
			"FIRE_BEGIN",
			"FIRE_END",
			"AIM_BEGIN",
			"AIM_END",
			"SPRINT_BEGIN",
			"SPRINT_END",
			"RELOAD_BEGIN",
			"SPOT_BEGIN",
			"TACTICAL_BEGIN",
			"INFANTRY_MOVE_STICK",
			"INFANTRY_MOVE",
		},
		RequiresTouchLayout = false,
	},
	GAMEPAD_TANK = {
		Id = "GAMEPAD_TANK",
		Mode = "GAMEPAD",
		Context = "VEHICLE_TANK",
		RequiredEvents = gamepadVehicleEvents,
		RequiresTouchLayout = false,
	},
	GAMEPAD_JET = {
		Id = "GAMEPAD_JET",
		Mode = "GAMEPAD",
		Context = "VEHICLE_JET",
		RequiredEvents = gamepadVehicleEvents,
		RequiresTouchLayout = false,
	},
}

local requiredByScenario: { [string]: { [string]: boolean } } = {}
for scenarioId, scenario in scenarios do
	local required = {}
	for _, eventId in scenario.RequiredEvents do
		required[eventId] = true
	end
	requiredByScenario[scenarioId] = required
end

local CombatInputAcceptanceSpec = {
	Version = 1,
	ScenarioOrder = scenarioOrder,
	Scenarios = scenarios,
	TouchMinimumTarget = 44,
	TouchMaximumVisible = 6,
	MinimumMovementMagnitude = 0.35,
	MinimumForwardIntent = 0.35,
	MinimumLookDelta = 0.0001,
}

local function finite(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function positiveInteger(value: unknown): boolean
	return finite(value) and (value :: number) >= 1 and (value :: number) == math.floor(value :: number)
end

local function inputMatches(mode: string, inputTypeName: unknown): boolean
	if type(inputTypeName) ~= "string" then
		return false
	end
	if mode == "TOUCH" then
		return inputTypeName == "Touch"
	end
	return mode == "GAMEPAD" and string.sub(inputTypeName, 1, 7) == "Gamepad"
end

local function preferredMatches(mode: string, preferredInputName: unknown): boolean
	if type(preferredInputName) ~= "string" then
		return false
	end
	if mode == "TOUCH" then
		return preferredInputName == "Touch"
	end
	return mode == "GAMEPAD" and string.sub(preferredInputName, 1, 7) == "Gamepad"
end

local function layoutPassed(scenario: Scenario, layoutEvidence: unknown): boolean
	if not scenario.RequiresTouchLayout then
		return true
	end
	if type(layoutEvidence) ~= "table" then
		return false
	end
	local evidence = layoutEvidence :: { [string]: any }
	return positiveInteger(evidence.VisibleButtonCount)
		and evidence.VisibleButtonCount <= CombatInputAcceptanceSpec.TouchMaximumVisible
		and evidence.NoOverlap == true
		and evidence.WithinViewport == true
		and finite(evidence.MinimumTarget)
		and evidence.MinimumTarget >= CombatInputAcceptanceSpec.TouchMinimumTarget
		and evidence.TextFits == true
end

function CombatInputAcceptanceSpec.GetScenario(scenarioId: unknown): Scenario?
	return if type(scenarioId) == "string" then scenarios[scenarioId] else nil
end

function CombatInputAcceptanceSpec.ScenarioFor(mode: unknown, context: unknown): Scenario?
	if type(mode) ~= "string" or type(context) ~= "string" then
		return nil
	end
	return scenarios[mode .. "_" .. (if context == "VEHICLE_TANK" then "TANK" else if context == "VEHICLE_JET" then "JET" else context)]
end

function CombatInputAcceptanceSpec.PreferredInputMatches(mode: unknown, preferredInputName: unknown): boolean
	return type(mode) == "string" and preferredMatches(mode, preferredInputName)
end

function CombatInputAcceptanceSpec.TouchLayoutPasses(scenarioId: unknown, layoutEvidence: unknown): boolean
	local scenario = CombatInputAcceptanceSpec.GetScenario(scenarioId)
	return scenario ~= nil and layoutPassed(scenario, layoutEvidence)
end

function CombatInputAcceptanceSpec.CreateCapture(
	scenarioId: unknown,
	mode: unknown,
	context: unknown,
	preferredInputName: unknown,
	platformName: unknown,
	viewportWidth: unknown,
	viewportHeight: unknown,
	layoutRevision: unknown,
	layoutEvidence: unknown
): Capture?
	local scenario = CombatInputAcceptanceSpec.GetScenario(scenarioId)
	if not scenario
		or mode ~= scenario.Mode
		or context ~= scenario.Context
		or not preferredMatches(scenario.Mode, preferredInputName)
		or type(platformName) ~= "string"
		or platformName == ""
		or not positiveInteger(viewportWidth)
		or not positiveInteger(viewportHeight)
		or not finite(layoutRevision)
		or (layoutRevision :: number) < 0
		or (layoutRevision :: number) ~= math.floor(layoutRevision :: number)
	then
		return nil
	end
	return {
		ScenarioId = scenario.Id,
		Mode = scenario.Mode,
		Context = scenario.Context,
		PreferredInputName = preferredInputName :: string,
		PlatformName = platformName :: string,
		ViewportWidth = viewportWidth :: number,
		ViewportHeight = viewportHeight :: number,
		LayoutRevision = layoutRevision :: number,
		TouchLayoutPassed = layoutPassed(scenario, layoutEvidence),
		Active = true,
		InvalidCode = "",
		EventCount = 0,
		CompletedCount = 0,
		SourceMismatchCount = 0,
		Events = {},
	}
end

local function recordEvent(capture: Capture, eventId: string): boolean
	if requiredByScenario[capture.ScenarioId][eventId] ~= true then
		return false
	end
	capture.EventCount += 1
	if capture.Events[eventId] ~= true then
		capture.Events[eventId] = true
		capture.CompletedCount += 1
	end
	return true
end

function CombatInputAcceptanceSpec.RecordAction(
	capture: Capture,
	actionId: unknown,
	phase: unknown,
	inputTypeName: unknown
): boolean
	if capture.Active ~= true or type(actionId) ~= "string" or (phase ~= "Begin" and phase ~= "End") then
		return false
	end
	if not inputMatches(capture.Mode, inputTypeName) then
		capture.SourceMismatchCount += 1
		return false
	end
	return recordEvent(capture, actionId .. "_" .. string.upper(phase :: string))
end

function CombatInputAcceptanceSpec.RecordSignal(capture: Capture, signalId: unknown, mode: unknown): boolean
	if capture.Active ~= true or type(signalId) ~= "string" or mode ~= capture.Mode then
		return false
	end
	return recordEvent(capture, signalId)
end

function CombatInputAcceptanceSpec.RecordExitTransition(
	capture: Capture,
	fromContext: unknown,
	toContext: unknown
): boolean
	if capture.Active ~= true
		or fromContext ~= capture.Context
		or toContext ~= "INFANTRY"
		or capture.Events.EXIT_VEHICLE_BEGIN ~= true
	then
		return false
	end
	return recordEvent(capture, "EXIT_TRANSITION")
end

function CombatInputAcceptanceSpec.Invalidate(capture: Capture, code: unknown): boolean
	if capture.Active ~= true or type(code) ~= "string" or code == "" then
		return false
	end
	if capture.InvalidCode == "" then
		capture.InvalidCode = code
	end
	return true
end

function CombatInputAcceptanceSpec.IsCoverageComplete(capture: Capture): boolean
	local scenario = scenarios[capture.ScenarioId]
	return scenario ~= nil and capture.CompletedCount == #scenario.RequiredEvents
end

function CombatInputAcceptanceSpec.EvaluateCapture(capture: Capture): ScenarioResult
	local scenario = scenarios[capture.ScenarioId]
	local requiredCount = if scenario then #scenario.RequiredEvents else 0
	local result = {
		Ready = capture.Active ~= true,
		Passed = false,
		Code = if capture.Active then "COLLECTING" else "INVALID_CONTEXT",
		ScenarioId = capture.ScenarioId,
		Mode = capture.Mode,
		Context = capture.Context,
		PreferredInputName = capture.PreferredInputName,
		PlatformName = capture.PlatformName,
		ViewportWidth = capture.ViewportWidth,
		ViewportHeight = capture.ViewportHeight,
		LayoutRevision = capture.LayoutRevision,
		TouchLayoutPassed = capture.TouchLayoutPassed,
		RequiredCount = requiredCount,
		CompletedCount = capture.CompletedCount,
		MissingCount = math.max(0, requiredCount - capture.CompletedCount),
		EventCount = capture.EventCount,
		SourceMismatchCount = capture.SourceMismatchCount,
	}
	if capture.Active then
		return result
	end
	if not scenario then
		return result
	elseif capture.InvalidCode ~= "" then
		result.Code = capture.InvalidCode
	elseif capture.SourceMismatchCount > 0 then
		result.Code = "INPUT_SOURCE_MISMATCH"
	elseif scenario.RequiresTouchLayout and capture.TouchLayoutPassed ~= true then
		result.Code = "TOUCH_LAYOUT_INVALID"
	elseif result.MissingCount > 0 then
		result.Code = "COVERAGE_INCOMPLETE"
	else
		result.Code = "PASS"
		result.Passed = true
	end
	return result
end

function CombatInputAcceptanceSpec.FinalizeCapture(capture: Capture): ScenarioResult
	capture.Active = false
	return CombatInputAcceptanceSpec.EvaluateCapture(capture)
end

function CombatInputAcceptanceSpec.CreateSuite(): Suite
	return {
		Results = {},
	}
end

function CombatInputAcceptanceSpec.ApplyResult(suite: Suite, result: ScenarioResult): boolean
	if result.Ready ~= true or not scenarios[result.ScenarioId] then
		return false
	end
	suite.Results[result.ScenarioId] = result
	return true
end

function CombatInputAcceptanceSpec.EvaluateSuite(suite: Suite): SuiteResult
	local completed = 0
	local firstFailure = nil
	for _, scenarioId in scenarioOrder do
		local result = suite.Results[scenarioId]
		if not result then
			return {
				Ready = false,
				Passed = false,
				Code = "SCENARIO_PENDING",
				CompletedScenarios = completed,
				RequiredScenarios = #scenarioOrder,
				PendingScenarioId = scenarioId,
			}
		end
		completed += 1
		if result.Passed ~= true and firstFailure == nil then
			firstFailure = scenarioId .. "_" .. result.Code
		end
	end
	return {
		Ready = true,
		Passed = firstFailure == nil,
		Code = firstFailure or "PASS",
		CompletedScenarios = completed,
		RequiredScenarios = #scenarioOrder,
		PendingScenarioId = "",
	}
end

return CombatInputAcceptanceSpec
