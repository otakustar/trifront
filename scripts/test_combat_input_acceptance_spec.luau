local Spec = require("../src/shared/CombatInputAcceptanceSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local healthyLayout = {
	VisibleButtonCount = 6,
	NoOverlap = true,
	WithinViewport = true,
	MinimumTarget = 48,
	TextFits = true,
}

local function preferredFor(mode)
	return if mode == "TOUCH" then "Touch" else "Gamepad"
end

local function inputTypeFor(mode)
	return if mode == "TOUCH" then "Touch" else "Gamepad1"
end

local function create(scenarioId, layout)
	local scenario = assert(Spec.GetScenario(scenarioId))
	return assert(Spec.CreateCapture(
		scenarioId,
		scenario.Mode,
		scenario.Context,
		preferredFor(scenario.Mode),
		"Windows",
		1280,
		720,
		3,
		layout or healthyLayout
	))
end

local function recordRequired(capture)
	local scenario = assert(Spec.GetScenario(capture.ScenarioId))
	for _, eventId in scenario.RequiredEvents do
		local actionId, phase = string.match(eventId, "^(.+)_(BEGIN)$")
		if not actionId then
			actionId, phase = string.match(eventId, "^(.+)_(END)$")
		end
		if eventId == "EXIT_TRANSITION" then
			check(Spec.RecordExitTransition(capture, capture.Context, "INFANTRY"),
				capture.ScenarioId .. " exit transition was not recorded")
		elseif actionId and phase then
			check(Spec.RecordAction(
				capture,
				actionId,
				if phase == "BEGIN" then "Begin" else "End",
				inputTypeFor(capture.Mode)
			), eventId .. " action was not recorded")
		else
			check(Spec.RecordSignal(capture, eventId, capture.Mode), eventId .. " signal was not recorded")
		end
	end
end

check(Spec.Version == 1, "combat input acceptance version mismatch")
check(#Spec.ScenarioOrder == 6, "combat input scenario count mismatch")
check(Spec.TouchMinimumTarget == 44 and Spec.TouchMaximumVisible == 6, "touch limits mismatch")
check(Spec.ScenarioFor("TOUCH", "INFANTRY").Id == "TOUCH_INFANTRY", "touch infantry resolution failed")
check(Spec.ScenarioFor("GAMEPAD", "VEHICLE_TANK").Id == "GAMEPAD_TANK", "gamepad tank resolution failed")
check(Spec.ScenarioFor("KEYBOARD_MOUSE", "INFANTRY") == nil, "keyboard scenario unexpectedly exists")
check(Spec.PreferredInputMatches("TOUCH", "Touch"), "touch preferred input rejected")
check(Spec.PreferredInputMatches("GAMEPAD", "Gamepad1"), "gamepad preferred input rejected")
check(not Spec.PreferredInputMatches("GAMEPAD", "KeyboardAndMouse"), "keyboard preferred input accepted for gamepad")

for _, invalid in {
	Spec.CreateCapture("UNKNOWN", "TOUCH", "INFANTRY", "Touch", "Windows", 1280, 720, 0, healthyLayout),
	Spec.CreateCapture("TOUCH_INFANTRY", "GAMEPAD", "INFANTRY", "Gamepad", "Windows", 1280, 720, 0, healthyLayout),
	Spec.CreateCapture("TOUCH_INFANTRY", "TOUCH", "INFANTRY", "KeyboardAndMouse", "Windows", 1280, 720, 0, healthyLayout),
	Spec.CreateCapture("TOUCH_INFANTRY", "TOUCH", "INFANTRY", "Touch", "", 1280, 720, 0, healthyLayout),
	Spec.CreateCapture("TOUCH_INFANTRY", "TOUCH", "INFANTRY", "Touch", "Windows", 0, 720, 0, healthyLayout),
	Spec.CreateCapture("TOUCH_INFANTRY", "TOUCH", "INFANTRY", "Touch", "Windows", 1280, 720, -1, healthyLayout),
} do
	check(invalid == nil, "invalid capture context accepted")
end

local collecting = create("TOUCH_INFANTRY")
local collectingResult = Spec.EvaluateCapture(collecting)
check(not collectingResult.Ready and not collectingResult.Passed and collectingResult.Code == "COLLECTING",
	"active capture did not fail closed")
check(collectingResult.MissingCount == collectingResult.RequiredCount, "empty capture missing count mismatch")
check(not Spec.RecordAction(collecting, "FIRE", "Begin", "Gamepad1"), "wrong source action counted")
check(collecting.SourceMismatchCount == 1, "wrong source mismatch was not retained")
check(Spec.RecordAction(collecting, "FIRE", "Begin", "Touch"), "touch fire begin rejected")
check(Spec.RecordAction(collecting, "FIRE", "Begin", "Touch"), "repeated expected event rejected")
check(collecting.CompletedCount == 1 and collecting.EventCount == 2, "event uniqueness/count mismatch")
local collectingFailed = Spec.FinalizeCapture(collecting)
check(not collectingFailed.Passed and collectingFailed.Code == "INPUT_SOURCE_MISMATCH",
	"source mismatch capture passed")

local suite = Spec.CreateSuite()
local sequence = 0
for _, scenarioId in Spec.ScenarioOrder do
	local capture = create(scenarioId)
	recordRequired(capture)
	check(Spec.IsCoverageComplete(capture), scenarioId .. " coverage did not complete")
	local result = Spec.FinalizeCapture(capture)
	check(result.Ready and result.Passed and result.Code == "PASS", scenarioId .. " healthy capture failed")
	check(result.CompletedCount == result.RequiredCount and result.MissingCount == 0,
		scenarioId .. " completion metrics mismatch")
	check(result.TouchLayoutPassed == true, scenarioId .. " layout evidence mismatch")
	check(Spec.ApplyResult(suite, result), scenarioId .. " result was not applied")
	sequence += 1
	local partialSuite = Spec.EvaluateSuite(suite)
	if sequence < #Spec.ScenarioOrder then
		check(not partialSuite.Ready and not partialSuite.Passed and partialSuite.Code == "SCENARIO_PENDING",
			"partial suite became ready")
	end
end

local suiteResult = Spec.EvaluateSuite(suite)
check(suiteResult.Ready and suiteResult.Passed and suiteResult.Code == "PASS",
	"complete healthy suite failed")
check(suiteResult.CompletedScenarios == 6 and suiteResult.RequiredScenarios == 6,
	"suite completion metrics mismatch")

local missing = create("GAMEPAD_INFANTRY")
check(Spec.RecordAction(missing, "FIRE", "Begin", "Gamepad1"), "missing fixture did not record")
local missingResult = Spec.FinalizeCapture(missing)
check(not missingResult.Passed and missingResult.Code == "COVERAGE_INCOMPLETE",
	"incomplete coverage passed")

local invalidated = create("TOUCH_TANK")
check(Spec.Invalidate(invalidated, "MODE_CHANGED"), "capture invalidation rejected")
check(Spec.Invalidate(invalidated, "CONTEXT_CHANGED"), "repeat invalidation rejected")
local invalidatedResult = Spec.FinalizeCapture(invalidated)
check(not invalidatedResult.Passed and invalidatedResult.Code == "MODE_CHANGED",
	"first invalidation code was not preserved")

local badLayout = {
	VisibleButtonCount = 7,
	NoOverlap = false,
	WithinViewport = true,
	MinimumTarget = 40,
	TextFits = true,
}
check(not Spec.TouchLayoutPasses("TOUCH_INFANTRY", badLayout), "bad touch layout accepted")
local badLayoutCapture = create("TOUCH_INFANTRY", badLayout)
recordRequired(badLayoutCapture)
local badLayoutResult = Spec.FinalizeCapture(badLayoutCapture)
check(not badLayoutResult.Passed and badLayoutResult.Code == "TOUCH_LAYOUT_INVALID",
	"bad touch layout capture passed")

local exitOrder = create("GAMEPAD_JET")
check(not Spec.RecordExitTransition(exitOrder, "VEHICLE_JET", "INFANTRY"),
	"exit transition recorded before exit action")
check(Spec.RecordAction(exitOrder, "EXIT_VEHICLE", "Begin", "Gamepad1"),
	"exit action rejected")
check(Spec.RecordExitTransition(exitOrder, "VEHICLE_JET", "INFANTRY"),
	"valid exit transition rejected")

print(string.format(
	"COMBAT_INPUT_ACCEPTANCE_SPEC_OK cases=%d version=%d scenarios=%d touch=%d gamepad=%d target=%d visible=%d",
	cases,
	Spec.Version,
	#Spec.ScenarioOrder,
	3,
	3,
	Spec.TouchMinimumTarget,
	Spec.TouchMaximumVisible
))
