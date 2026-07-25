--!strict

export type InterruptionPolicy = {
	Valid: boolean,
	Code: string,
	EventId: string,
	Mode: string,
	ReleaseScope: string,
	ResetGamepad: boolean,
	ResetTouch: boolean,
	InvalidateAcceptance: boolean,
}

local InputActionSpec = {}

InputActionSpec.Version = 6
InputActionSpec.Priority = 2600
InputActionSpec.GamepadDeadzone = 0.18
InputActionSpec.GamepadLookSpeed = 2.35
InputActionSpec.TouchLookSensitivity = 0.0026
InputActionSpec.TouchMinimumTarget = 44
InputActionSpec.TouchMaximumVisible = 6
InputActionSpec.ReleaseOnModeChange = true
InputActionSpec.ReleaseOnContextChange = true
InputActionSpec.ReleaseOnFocusLoss = true
InputActionSpec.ReleaseOnGamepadDisconnect = true

InputActionSpec.ModeOrder = {
	"KEYBOARD_MOUSE",
	"GAMEPAD",
	"TOUCH",
}

InputActionSpec.InterruptionOrder = {
	"WINDOW_FOCUS_RELEASED",
	"GAMEPAD_DISCONNECTED",
}

InputActionSpec.ContextOrder = {
	"INFANTRY",
	"VEHICLE_TANK",
	"VEHICLE_JET",
	"MENU",
	"DOWNED",
}

InputActionSpec.ActionOrder = {
	"FIRE",
	"AIM",
	"SPRINT",
	"RELOAD",
	"SPOT",
	"TACTICAL",
	"INTERACT",
	"EXIT_VEHICLE",
	"CAMERA_MODE",
	"SQUAD_DEPLOY",
	"SHOP_OPEN",
	"SHOP_CLOSE",
	"LOADOUT_NEXT",
	"LOADOUT_PREVIOUS",
	"LOADOUT_1",
	"LOADOUT_2",
	"LOADOUT_3",
	"MUTE",
}

InputActionSpec.TouchOrder = {
	"FIRE",
	"AIM",
	"RELOAD",
	"TACTICAL",
	"SPOT",
	"SQUAD_DEPLOY",
	"INTERACT",
	"EXIT_VEHICLE",
}

local function contexts(...)
	local result = {}
	for _, contextId in { ... } do
		result[contextId] = true
	end
	return result
end

local function binding(kind, name)
	return {
		Kind = kind,
		Name = name,
	}
end

local actions: { [string]: any } = {
	FIRE = {
		Id = "FIRE",
		Trigger = "HOLD",
		Contexts = contexts("INFANTRY", "VEHICLE_TANK", "VEHICLE_JET"),
		Bindings = { binding("KeyCode", "ButtonR2") },
		DirectBindings = { binding("UserInputType", "MouseButton1") },
		Labels = { KEYBOARD_MOUSE = "左键", GAMEPAD = "RT", TOUCH = "射击" },
		Touch = { Label = "射击", PositionKey = "FIRE", Group = "FIRE", Priority = 1 },
	},
	AIM = {
		Id = "AIM",
		Trigger = "HOLD",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "ButtonL2") },
		DirectBindings = { binding("UserInputType", "MouseButton2") },
		Labels = { KEYBOARD_MOUSE = "右键", GAMEPAD = "LT", TOUCH = "瞄准" },
		Touch = { Label = "瞄准", PositionKey = "AIM", Group = "AIM", Priority = 1 },
	},
	SPRINT = {
		Id = "SPRINT",
		Trigger = "HOLD",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "LeftShift"), binding("KeyCode", "ButtonL3") },
		Labels = { KEYBOARD_MOUSE = "Shift", GAMEPAD = "L3", TOUCH = "自动冲刺" },
	},
	RELOAD = {
		Id = "RELOAD",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "R"), binding("KeyCode", "ButtonX") },
		Labels = { KEYBOARD_MOUSE = "R", GAMEPAD = "X", TOUCH = "换弹" },
		Touch = { Label = "换弹", PositionKey = "RELOAD", Group = "RELOAD", Priority = 1 },
	},
	SPOT = {
		Id = "SPOT",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY", "VEHICLE_TANK", "VEHICLE_JET"),
		Bindings = { binding("KeyCode", "Q"), binding("KeyCode", "ButtonR1") },
		Labels = { KEYBOARD_MOUSE = "Q", GAMEPAD = "RB", TOUCH = "标记" },
		Touch = { Label = "标记", PositionKey = "SPOT", Group = "SPOT", Priority = 1 },
	},
	TACTICAL = {
		Id = "TACTICAL",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY", "VEHICLE_TANK", "VEHICLE_JET"),
		Bindings = { binding("KeyCode", "G"), binding("KeyCode", "ButtonL1") },
		Labels = { KEYBOARD_MOUSE = "G", GAMEPAD = "LB", TOUCH = "战术" },
		Touch = { Label = "战术", PositionKey = "TACTICAL", Group = "TACTICAL", Priority = 1 },
	},
	INTERACT = {
		Id = "INTERACT",
		Trigger = "HOLD",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "E"), binding("KeyCode", "ButtonY") },
		Labels = { KEYBOARD_MOUSE = "E", GAMEPAD = "Y", TOUCH = "救援" },
		Touch = { Label = "救援", PositionKey = "CONTEXT", Group = "CONTEXT", Priority = 2 },
		Dynamic = true,
	},
	EXIT_VEHICLE = {
		Id = "EXIT_VEHICLE",
		Trigger = "PRESS",
		Contexts = contexts("VEHICLE_TANK", "VEHICLE_JET"),
		Bindings = { binding("KeyCode", "X"), binding("KeyCode", "ButtonB") },
		Labels = { KEYBOARD_MOUSE = "X", GAMEPAD = "B", TOUCH = "离开" },
		Touch = { Label = "离开", PositionKey = "RELOAD", Group = "EXIT", Priority = 1 },
	},
	CAMERA_MODE = {
		Id = "CAMERA_MODE",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY", "VEHICLE_JET"),
		Bindings = { binding("KeyCode", "V"), binding("KeyCode", "ButtonR3") },
		Labels = { KEYBOARD_MOUSE = "V", GAMEPAD = "R3", TOUCH = "" },
	},
	SQUAD_DEPLOY = {
		Id = "SQUAD_DEPLOY",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY", "DOWNED"),
		Bindings = { binding("KeyCode", "T"), binding("KeyCode", "DPadUp") },
		Labels = { KEYBOARD_MOUSE = "T", GAMEPAD = "十字键↑", TOUCH = "部署" },
		Touch = { Label = "部署", PositionKey = "CONTEXT", Group = "CONTEXT", Priority = 1 },
	},
	SHOP_OPEN = {
		Id = "SHOP_OPEN",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY", "DOWNED"),
		Bindings = { binding("KeyCode", "B"), binding("KeyCode", "DPadDown") },
		Labels = { KEYBOARD_MOUSE = "B", GAMEPAD = "十字键↓", TOUCH = "商店" },
	},
	SHOP_CLOSE = {
		Id = "SHOP_CLOSE",
		Trigger = "PRESS",
		Contexts = contexts("MENU"),
		Bindings = { binding("KeyCode", "B"), binding("KeyCode", "ButtonB") },
		Labels = { KEYBOARD_MOUSE = "B", GAMEPAD = "B", TOUCH = "关闭" },
	},
	LOADOUT_NEXT = {
		Id = "LOADOUT_NEXT",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "DPadRight") },
		Labels = { KEYBOARD_MOUSE = "", GAMEPAD = "十字键→", TOUCH = "换装" },
	},
	LOADOUT_PREVIOUS = {
		Id = "LOADOUT_PREVIOUS",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "DPadLeft") },
		Labels = { KEYBOARD_MOUSE = "", GAMEPAD = "十字键←", TOUCH = "换装" },
	},
	LOADOUT_1 = {
		Id = "LOADOUT_1",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "One") },
		Labels = { KEYBOARD_MOUSE = "1", GAMEPAD = "", TOUCH = "" },
	},
	LOADOUT_2 = {
		Id = "LOADOUT_2",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "Two") },
		Labels = { KEYBOARD_MOUSE = "2", GAMEPAD = "", TOUCH = "" },
	},
	LOADOUT_3 = {
		Id = "LOADOUT_3",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY"),
		Bindings = { binding("KeyCode", "Three") },
		Labels = { KEYBOARD_MOUSE = "3", GAMEPAD = "", TOUCH = "" },
	},
	MUTE = {
		Id = "MUTE",
		Trigger = "PRESS",
		Contexts = contexts("INFANTRY", "VEHICLE_TANK", "VEHICLE_JET", "MENU", "DOWNED"),
		Bindings = { binding("KeyCode", "M") },
		Labels = { KEYBOARD_MOUSE = "M", GAMEPAD = "", TOUCH = "" },
	},
}
InputActionSpec.Actions = actions

local modeById = {}
for _, modeId in InputActionSpec.ModeOrder do
	modeById[modeId] = true
end
InputActionSpec.ModeById = modeById

local interruptionById = {}
for _, eventId in InputActionSpec.InterruptionOrder do
	interruptionById[eventId] = true
end
InputActionSpec.InterruptionById = interruptionById

local contextById = {}
for _, contextId in InputActionSpec.ContextOrder do
	contextById[contextId] = true
end
InputActionSpec.ContextById = contextById

function InputActionSpec.Resolve(actionId: any): any?
	return if type(actionId) == "string" then InputActionSpec.Actions[actionId] else nil
end

function InputActionSpec.ModeForPreferredInput(preferredInputName)
	if preferredInputName == "Touch" then
		return "TOUCH"
	elseif preferredInputName == "Gamepad" then
		return "GAMEPAD"
	end
	return "KEYBOARD_MOUSE"
end

function InputActionSpec.ModeForInputType(inputTypeName)
	if inputTypeName == "Touch" then
		return "TOUCH"
	elseif type(inputTypeName) == "string" and string.sub(inputTypeName, 1, 7) == "Gamepad" then
		return "GAMEPAD"
	end
	return "KEYBOARD_MOUSE"
end

function InputActionSpec.ResolveInterruption(eventId: any, modeId: any): InterruptionPolicy
	if type(eventId) ~= "string"
		or InputActionSpec.InterruptionById[eventId] ~= true
		or type(modeId) ~= "string"
		or InputActionSpec.ModeById[modeId] ~= true
	then
		return {
			Valid = false,
			Code = "INVALID",
			EventId = "",
			Mode = "",
			ReleaseScope = "NONE",
			ResetGamepad = false,
			ResetTouch = false,
			InvalidateAcceptance = false,
		}
	end
	if eventId == "WINDOW_FOCUS_RELEASED" then
		return {
			Valid = true,
			Code = "FOCUS_RELEASE_ALL",
			EventId = eventId,
			Mode = modeId,
			ReleaseScope = "ALL",
			ResetGamepad = true,
			ResetTouch = true,
			InvalidateAcceptance = true,
		}
	end
	return {
		Valid = true,
		Code = if modeId == "GAMEPAD"
			then "GAMEPAD_DISCONNECT_ACTIVE"
			else "GAMEPAD_DISCONNECT_PASSIVE",
		EventId = eventId,
		Mode = modeId,
		ReleaseScope = "GAMEPAD",
		ResetGamepad = true,
		ResetTouch = false,
		InvalidateAcceptance = modeId == "GAMEPAD",
	}
end

function InputActionSpec.ShouldReleaseHeldSource(
	releaseScope: any,
	heldSource: any,
	interruptionSource: any
): boolean
	if type(releaseScope) ~= "string"
		or type(heldSource) ~= "string"
		or type(interruptionSource) ~= "string"
	then
		return false
	end
	if releaseScope == "ALL" then
		return true
	end
	if releaseScope ~= "GAMEPAD" or string.sub(heldSource, 1, 7) ~= "Gamepad" then
		return false
	end
	return interruptionSource == "" or heldSource == interruptionSource
end

function InputActionSpec.NormalizeAxis(value, deadzone)
	local axis = tonumber(value) or 0
	if axis ~= axis or math.abs(axis) == math.huge then
		return 0
	end
	local threshold = math.clamp(tonumber(deadzone) or InputActionSpec.GamepadDeadzone, 0, 0.95)
	local magnitude = math.abs(axis)
	if magnitude <= threshold then
		return 0
	end
	local normalized = math.clamp((magnitude - threshold) / (1 - threshold), 0, 1)
	return if axis < 0 then -normalized else normalized
end

function InputActionSpec.VehicleAxes(localMoveX, localMoveZ)
	return {
		Throttle = -InputActionSpec.NormalizeAxis(localMoveZ, InputActionSpec.GamepadDeadzone),
		Steer = InputActionSpec.NormalizeAxis(localMoveX, InputActionSpec.GamepadDeadzone),
	}
end

function InputActionSpec.GamepadLookDelta(stickX, stickY, deltaTime)
	local dt = math.clamp(tonumber(deltaTime) or 0, 0, 0.1)
	return {
		Yaw = -InputActionSpec.NormalizeAxis(stickX, InputActionSpec.GamepadDeadzone) * InputActionSpec.GamepadLookSpeed * dt,
		Pitch = InputActionSpec.NormalizeAxis(stickY, InputActionSpec.GamepadDeadzone) * InputActionSpec.GamepadLookSpeed * dt,
	}
end

function InputActionSpec.TouchLookDelta(deltaX, deltaY)
	local x = tonumber(deltaX) or 0
	local y = tonumber(deltaY) or 0
	if x ~= x or math.abs(x) == math.huge then x = 0 end
	if y ~= y or math.abs(y) == math.huge then y = 0 end
	return {
		Yaw = -x * InputActionSpec.TouchLookSensitivity,
		Pitch = -y * InputActionSpec.TouchLookSensitivity,
	}
end

function InputActionSpec.ActionsForContext(contextId, enabledActions)
	local result = {}
	for _, actionId in InputActionSpec.ActionOrder do
		local action = InputActionSpec.Actions[actionId]
		local enabled = enabledActions == nil or enabledActions[actionId] ~= false
		if action.Contexts[contextId] == true and enabled then
			table.insert(result, actionId)
		end
	end
	return result
end

function InputActionSpec.VisibleTouchActions(contextId, enabledActions)
	local selectedByGroup: { [string]: { ActionId: string, Priority: number } } = {}
	for _, actionId in InputActionSpec.TouchOrder do
		local action = InputActionSpec.Actions[actionId]
		local touch = action.Touch
		local enabled = enabledActions == nil or enabledActions[actionId] ~= false
		if touch and action.Contexts[contextId] == true and enabled then
			local current = selectedByGroup[touch.Group]
			if not current or touch.Priority > current.Priority then
				selectedByGroup[touch.Group] = {
					ActionId = actionId,
					Priority = touch.Priority,
				}
			end
		end
	end

	local result = {}
	for _, actionId in InputActionSpec.TouchOrder do
		local action = InputActionSpec.Actions[actionId]
		local touch = action.Touch
		local selected = touch and selectedByGroup[touch.Group]
		if selected and selected.ActionId == actionId then
			table.insert(result, actionId)
		end
	end
	return result
end

local function normalizeDimension(value, minimum)
	local number = tonumber(value) or minimum
	if number ~= number or math.abs(number) == math.huge then
		return minimum
	end
	return math.max(minimum, math.floor(number + 0.5))
end

function InputActionSpec.TouchLayout(width, height, reservedBottom)
	local safeWidth = normalizeDimension(width, 280)
	local safeHeight = normalizeDimension(height, 320)
	local short = safeHeight < 500
	local compact = short or safeWidth < 600
	local mainSize = if short then 54 else (if compact then 64 else 68)
	local secondarySize = if compact then 44 else 50
	local gap = if compact then 6 else 8
	local margin = if compact then 8 else 14
	local topReserved = 98
	local bottomReserved = math.max(0, math.floor(tonumber(reservedBottom) or 0))
	local buttons = {}

	if short then
		local fireX = safeWidth - margin - mainSize
		local rowY = math.max(topReserved, safeHeight - bottomReserved - mainSize - 4)
		buttons.FIRE = { X = fireX, Y = rowY, Size = mainSize }
		local x = fireX
		for _, actionId in { "AIM", "RELOAD", "TACTICAL", "SPOT", "CONTEXT" } do
			x -= secondarySize + gap
			buttons[actionId] = { X = x, Y = rowY + mainSize - secondarySize, Size = secondarySize }
		end
	else
		local fireX = safeWidth - margin - mainSize
		local fireY = math.max(topReserved + secondarySize + gap, safeHeight - bottomReserved - mainSize - 8)
		buttons.FIRE = { X = fireX, Y = fireY, Size = mainSize }
		buttons.SPOT = { X = fireX + mainSize - secondarySize, Y = fireY - gap - secondarySize, Size = secondarySize }
		buttons.AIM = { X = fireX + mainSize - secondarySize, Y = fireY - 2 * (gap + secondarySize), Size = secondarySize }
		local secondX = fireX - gap - secondarySize
		buttons.RELOAD = { X = secondX, Y = fireY + mainSize - secondarySize, Size = secondarySize }
		buttons.TACTICAL = { X = secondX, Y = fireY - gap - secondarySize, Size = secondarySize }
		buttons.CONTEXT = { X = secondX - gap - secondarySize, Y = fireY + mainSize - secondarySize, Size = secondarySize }
	end

	buttons.INTERACT = buttons.CONTEXT
	buttons.SQUAD_DEPLOY = buttons.CONTEXT
	buttons.EXIT_VEHICLE = buttons.RELOAD

	return {
		Width = safeWidth,
		Height = safeHeight,
		Compact = compact,
		Short = short,
		TopReserved = topReserved,
		BottomReserved = bottomReserved,
		Buttons = buttons,
	}
end

function InputActionSpec.GetBindingLabel(modeId: string, actionId: any): string
	local action = InputActionSpec.Resolve(actionId)
	if not action then
		return ""
	end
	return action.Labels[modeId] or action.Labels.KEYBOARD_MOUSE or ""
end

function InputActionSpec.GetControlHint(modeId, contextId)
	if contextId == "VEHICLE_TANK" then
		if modeId == "GAMEPAD" then return "LB烟幕 · RT炮 · 双摇杆 · B" end
		if modeId == "TOUCH" then return "烟幕 · 射击 · 摇杆/拖动" end
		return "G烟幕 · 左键炮 · WASD · X"
	elseif contextId == "VEHICLE_JET" then
		if modeId == "GAMEPAD" then return "LB加力 · RT炮 · 双摇杆 · B" end
		if modeId == "TOUCH" then return "加力 · 射击 · 摇杆/拖动" end
		return "G加力 · 左键炮 · W/S · X"
	elseif contextId == "DOWNED" then
		return if modeId == "TOUCH" then "等待救援 · 可选择部署点" else "等待救援"
	elseif contextId == "MENU" then
		return if modeId == "GAMEPAD" then "方向键选择 · A 确认 · B 关闭" else "选择商品并由服务器确认"
	end
	if modeId == "GAMEPAD" then return "L3 冲刺 · LT 瞄准 · RT 射击 · X 换弹" end
	if modeId == "TOUCH" then return "前推自动冲刺 · 瞄准/射击" end
	return "Shift 冲刺 · 右键瞄准 · 左键射击 · R 换弹"
end

return InputActionSpec
