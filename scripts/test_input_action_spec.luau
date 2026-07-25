local Spec = require("../src/shared/InputActionSpec")

assert(Spec.Version == 6, "input action version mismatch")
assert(#Spec.ModeOrder == 3, "input mode count mismatch")
assert(#Spec.InterruptionOrder == 2, "input interruption count mismatch")
assert(#Spec.ContextOrder == 5, "input context count mismatch")
assert(#Spec.ActionOrder == 18, "input action count mismatch")
assert(#Spec.TouchOrder == 8, "touch candidate count mismatch")
assert(Spec.TouchMinimumTarget == 44, "touch target minimum mismatch")
assert(Spec.TouchMaximumVisible == 6, "touch visibility budget mismatch")
assert(Spec.ReleaseOnModeChange == true and Spec.ReleaseOnContextChange == true, "held-action release policy mismatch")
assert(
	Spec.ReleaseOnFocusLoss == true and Spec.ReleaseOnGamepadDisconnect == true,
	"input interruption release policy mismatch"
)

for _, modeId in Spec.ModeOrder do
	local focus = Spec.ResolveInterruption("WINDOW_FOCUS_RELEASED", modeId)
	assert(
		focus.Valid
			and focus.Code == "FOCUS_RELEASE_ALL"
			and focus.ReleaseScope == "ALL"
			and focus.ResetGamepad
			and focus.ResetTouch
			and focus.InvalidateAcceptance,
		"focus interruption policy mismatch: " .. modeId
	)
	local disconnected = Spec.ResolveInterruption("GAMEPAD_DISCONNECTED", modeId)
	assert(
		disconnected.Valid
			and disconnected.ReleaseScope == "GAMEPAD"
			and disconnected.ResetGamepad
			and not disconnected.ResetTouch
			and disconnected.InvalidateAcceptance == (modeId == "GAMEPAD"),
		"gamepad interruption policy mismatch: " .. modeId
	)
end
local invalidInterruption = Spec.ResolveInterruption("APP_BACKGROUND", "TOUCH")
assert(
	not invalidInterruption.Valid and invalidInterruption.ReleaseScope == "NONE",
	"unknown interruption event accepted"
)
assert(Spec.ShouldReleaseHeldSource("ALL", "Touch", ""), "focus release missed touch hold")
assert(
	Spec.ShouldReleaseHeldSource("GAMEPAD", "Gamepad1", "Gamepad1"),
	"matching gamepad hold was not released"
)
assert(
	not Spec.ShouldReleaseHeldSource("GAMEPAD", "Gamepad2", "Gamepad1"),
	"unrelated gamepad hold was released"
)
assert(
	not Spec.ShouldReleaseHeldSource("GAMEPAD", "Touch", "Gamepad1")
		and not Spec.ShouldReleaseHeldSource("GAMEPAD", "Keyboard", "Gamepad1"),
	"non-gamepad hold was released"
)
assert(
	Spec.ShouldReleaseHeldSource("GAMEPAD", "Gamepad2", ""),
	"unknown disconnected gamepad did not fail safe for gamepad holds"
)
assert(
	not Spec.ShouldReleaseHeldSource("INVALID", "Gamepad1", "Gamepad1")
		and not Spec.ShouldReleaseHeldSource("GAMEPAD", nil, "Gamepad1"),
	"invalid held-source policy accepted"
)

assert(Spec.ModeForPreferredInput("Touch") == "TOUCH", "touch preferred input mismatch")
assert(Spec.ModeForPreferredInput("Gamepad") == "GAMEPAD", "gamepad preferred input mismatch")
assert(Spec.ModeForPreferredInput("KeyboardAndMouse") == "KEYBOARD_MOUSE", "keyboard preferred input mismatch")
assert(Spec.ModeForInputType("Gamepad1") == "GAMEPAD", "gamepad input type mismatch")
assert(Spec.ModeForInputType("MouseMovement") == "KEYBOARD_MOUSE", "mouse input type mismatch")

assert(Spec.NormalizeAxis(0.17) == 0, "deadzone lower bound mismatch")
assert(Spec.NormalizeAxis(-0.17) == 0, "negative deadzone lower bound mismatch")
assert(Spec.NormalizeAxis(1) == 1, "positive axis normalization mismatch")
assert(Spec.NormalizeAxis(-1) == -1, "negative axis normalization mismatch")
assert(Spec.NormalizeAxis(0 / 0) == 0, "nan axis must be rejected")

local forward = Spec.VehicleAxes(0, -1)
assert(forward.Throttle == 1 and forward.Steer == 0, "forward vehicle axes mismatch")
local reverseRight = Spec.VehicleAxes(1, 1)
assert(reverseRight.Throttle == -1 and reverseRight.Steer == 1, "reverse/right vehicle axes mismatch")

local look = Spec.GamepadLookDelta(1, 1, 0.1)
assert(look.Yaw < 0 and look.Pitch > 0, "gamepad look direction mismatch")
local touchLook = Spec.TouchLookDelta(10, -10)
assert(touchLook.Yaw < 0 and touchLook.Pitch > 0, "touch look direction mismatch")

local requiredActions = {
	FIRE = { "INFANTRY", "VEHICLE_TANK", "VEHICLE_JET" },
	AIM = { "INFANTRY" },
	SPRINT = { "INFANTRY" },
	RELOAD = { "INFANTRY" },
	SPOT = { "INFANTRY", "VEHICLE_TANK", "VEHICLE_JET" },
	TACTICAL = { "INFANTRY", "VEHICLE_TANK", "VEHICLE_JET" },
	INTERACT = { "INFANTRY" },
	EXIT_VEHICLE = { "VEHICLE_TANK", "VEHICLE_JET" },
	CAMERA_MODE = { "INFANTRY", "VEHICLE_JET" },
}
for actionId, expectedContexts in requiredActions do
	local action = Spec.Resolve(actionId)
	assert(action ~= nil, "missing required action " .. actionId)
	for _, contextId in expectedContexts do
		assert(action.Contexts[contextId] == true, actionId .. " missing context " .. contextId)
	end
end
assert(Spec.Actions.FIRE.Trigger == "HOLD", "fire must be a hold action")
assert(Spec.Actions.AIM.Trigger == "HOLD", "aim must be a hold action")
assert(Spec.Actions.SPRINT.Trigger == "HOLD", "sprint must be a hold action")
assert(Spec.Actions.INTERACT.Trigger == "HOLD", "interact must be a hold action")
assert(Spec.Actions.INTERACT.Dynamic == true, "interact must be dynamic")
assert(Spec.Actions.AIM.Bindings[1].Name == "ButtonL2", "gamepad aim binding mismatch")
assert(Spec.Actions.AIM.DirectBindings[1].Name == "MouseButton2", "mouse aim binding mismatch")
assert(Spec.Actions.SPRINT.Bindings[1].Name == "LeftShift", "keyboard sprint binding mismatch")
assert(Spec.Actions.SPRINT.Bindings[2].Name == "ButtonL3", "gamepad sprint binding mismatch")
assert(Spec.Actions.SPRINT.Touch == nil, "sprint must not consume a seventh touch button")
assert(Spec.Actions.CAMERA_MODE.Trigger == "PRESS", "camera mode must be a press action")
assert(Spec.Actions.CAMERA_MODE.Bindings[1].Name == "V", "keyboard camera-mode binding mismatch")
assert(Spec.Actions.CAMERA_MODE.Bindings[2].Name == "ButtonR3", "gamepad camera-mode binding mismatch")
assert(Spec.Actions.CAMERA_MODE.Touch == nil, "camera mode must not consume a touch combat slot")

local usedBindings = {}
for _, contextId in Spec.ContextOrder do
	usedBindings[contextId] = {}
	for _, actionId in Spec.ActionOrder do
		local action = Spec.Actions[actionId]
		if action.Contexts[contextId] then
			for _, input in action.Bindings do
				local key = input.Kind .. ":" .. input.Name
				assert(usedBindings[contextId][key] == nil, string.format("binding conflict %s %s/%s", contextId, key, actionId))
				usedBindings[contextId][key] = actionId
				assert(input.Name ~= "ButtonA", "ButtonA must remain reserved")
				assert(input.Name ~= "ButtonStart", "ButtonStart must remain reserved")
			end
		end
	end
end

local enabled = {}
for _, actionId in Spec.ActionOrder do enabled[actionId] = true end
enabled.INTERACT = false
local touchInfantry = Spec.VisibleTouchActions("INFANTRY", enabled)
assert(#touchInfantry == 6, "infantry touch action budget mismatch")
assert(touchInfantry[#touchInfantry] == "SQUAD_DEPLOY", "squad action should own the context slot without revive")
enabled.INTERACT = true
local touchRevive = Spec.VisibleTouchActions("INFANTRY", enabled)
assert(#touchRevive == 6, "revive touch action budget mismatch")
assert(touchRevive[#touchRevive] == "INTERACT", "revive action should replace squad context slot")
local touchTank = Spec.VisibleTouchActions("VEHICLE_TANK", enabled)
assert(#touchTank == 4 and touchTank[2] == "TACTICAL", "tank touch action count mismatch")
local touchJet = Spec.VisibleTouchActions("VEHICLE_JET", enabled)
assert(#touchJet == 4 and touchJet[2] == "TACTICAL", "jet touch action count mismatch")

local viewports = {
	{ 360, 640, 238 },
	{ 640, 360, 206 },
	{ 844, 390, 206 },
	{ 1024, 768, 250 },
}

local layoutCases = 0
for _, viewport in viewports do
	local layout = Spec.TouchLayout(viewport[1], viewport[2], viewport[3])
	for _, contextId in { "INFANTRY", "VEHICLE_TANK", "VEHICLE_JET" } do
		local visible = Spec.VisibleTouchActions(contextId, enabled)
		local rectangles = {}
		for _, actionId in visible do
			local positionKey = Spec.Actions[actionId].Touch.PositionKey
			local rect = layout.Buttons[positionKey]
			assert(rect ~= nil, "touch position missing for " .. actionId)
			assert(rect.Size >= Spec.TouchMinimumTarget, "touch target below minimum for " .. actionId)
			assert(rect.X >= 0 and rect.Y >= layout.TopReserved, "touch target crosses top/left bounds")
			assert(rect.X + rect.Size <= layout.Width, "touch target crosses right bound")
			assert(rect.Y + rect.Size <= layout.Height - layout.BottomReserved, "touch target crosses bottom reserve")
			for _, other in rectangles do
				local separated = rect.X + rect.Size <= other.X
					or other.X + other.Size <= rect.X
					or rect.Y + rect.Size <= other.Y
					or other.Y + other.Size <= rect.Y
				assert(separated, "visible touch targets overlap")
			end
			table.insert(rectangles, rect)
		end
		layoutCases += 1
	end
end

assert(Spec.GetBindingLabel("GAMEPAD", "FIRE") == "RT", "gamepad fire label mismatch")
assert(Spec.GetBindingLabel("GAMEPAD", "AIM") == "LT", "gamepad aim label mismatch")
assert(string.find(Spec.GetControlHint("KEYBOARD_MOUSE", "INFANTRY"), "右键瞄准", 1, true) ~= nil, "keyboard aim hint mismatch")
assert(string.find(Spec.GetControlHint("TOUCH", "VEHICLE_JET"), "拖动", 1, true) ~= nil, "touch jet hint mismatch")
assert(string.find(Spec.GetControlHint("GAMEPAD", "VEHICLE_TANK"), "LB", 1, true) ~= nil, "tank ability hint mismatch")
for _, modeId in Spec.ModeOrder do
	for _, contextId in { "VEHICLE_TANK", "VEHICLE_JET" } do
		local length = utf8.len(Spec.GetControlHint(modeId, contextId)) or math.huge
		assert(length <= 24, "vehicle control hint exceeds compact HUD budget")
	end
end

print(string.format(
	"INPUT_ACTION_SPEC_OK actions=%d modes=%d interruptions=%d contexts=%d layouts=%d touch_max=%d release=focus+disconnect",
	#Spec.ActionOrder,
	#Spec.ModeOrder,
	#Spec.InterruptionOrder,
	#Spec.ContextOrder,
	layoutCases,
	Spec.TouchMaximumVisible
))
