--!strict

local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local InputController = {}
InputController.__index = InputController

local ACTION_PREFIX = "TriFront_"

local function addCorner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = instance
end

local function addStroke(instance, color)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1.5
	stroke.Transparency = 0.18
	stroke.Parent = instance
end

local function resolveBinding(input)
	if input.Kind == "KeyCode" then
		return Enum.KeyCode[input.Name]
	elseif input.Kind == "UserInputType" then
		return Enum.UserInputType[input.Name]
	end
	return nil
end

local function rectanglesOverlap(left, right)
	return not (
		left.X + left.Size <= right.X
		or right.X + right.Size <= left.X
		or left.Y + left.Size <= right.Y
		or right.Y + right.Size <= left.Y
	)
end

local function inputTypeName(inputObject)
	if inputObject == nil or inputObject.UserInputType == nil then
		return ""
	end
	return inputObject.UserInputType.Name
end

local function platformName()
	local ok, platform = pcall(function()
		return UserInputService:GetPlatform()
	end)
	return if ok and platform then platform.Name else "Unknown"
end

local function connectedGamepadCount()
	local ok, gamepads = pcall(function()
		return UserInputService:GetConnectedGamepads()
	end)
	return if ok and type(gamepads) == "table" then #gamepads else 0
end

function InputController.new(spec, gui, acceptanceSpec)
	local self = setmetatable({}, InputController)
	self.Spec = spec
	self.Gui = gui
	self.Context = "INFANTRY"
	self.ModeOverride = nil
	self.Mode = "KEYBOARD_MOUSE"
	self.PreferredInputName = "KeyboardAndMouse"
	self.ActionEnabled = {}
	self.TouchActionEnabled = {}
	self.Handlers = {}
	self.HeldActions = {}
	self.TouchButtons = {}
	self.GamepadMove = Vector2.zero
	self.GamepadLook = Vector2.zero
	self.GamepadMoveSource = ""
	self.GamepadLookSource = ""
	self.TouchLook = Vector2.zero
	self.MoveTouch = nil
	self.LookTouch = nil
	self.Layout = nil
	self.Revision = 0
	self.LayoutRevision = 0
	self.StateChangedCallback = nil
	self.AcceptanceSpec = acceptanceSpec
	self.AcceptanceSuite = if acceptanceSpec then acceptanceSpec.CreateSuite() else nil
	self.AcceptanceCapture = nil
	self.AcceptanceLastResult = nil
	self.AcceptanceArmed = false
	self.AcceptanceRevision = 0
	self.PlatformName = platformName()
	self.ConnectedGamepadCount = connectedGamepadCount()
	self.InterruptionSerial = 0
	self.LastInterruptionEvent = "NONE"
	self.LastInterruptionCode = "NONE"
	self.LastInterruptionSource = ""

	for _, actionId in spec.ActionOrder do
		local action = spec.Actions[actionId]
		self.ActionEnabled[actionId] = true
		self.TouchActionEnabled[actionId] = action.Dynamic ~= true
	end

	local touchRoot = Instance.new("Frame")
	touchRoot.Name = "TouchControls"
	touchRoot.Size = UDim2.fromScale(1, 1)
	touchRoot.BackgroundTransparency = 1
	touchRoot.BorderSizePixel = 0
	touchRoot.Active = false
	touchRoot.Visible = false
	touchRoot.ZIndex = 30
	touchRoot.Parent = gui
	self.TouchRoot = touchRoot

	for _, actionId in spec.TouchOrder do
		local action = spec.Actions[actionId]
		local touch = action.Touch
		if touch then
			local button = Instance.new("TextButton")
			button.Name = actionId
			button.AnchorPoint = Vector2.zero
			button.BackgroundColor3 = if actionId == "FIRE"
				then Color3.fromRGB(134, 52, 43)
				else if actionId == "INTERACT" then Color3.fromRGB(36, 112, 76) else Color3.fromRGB(24, 31, 42)
			button.BackgroundTransparency = 0.08
			button.BorderSizePixel = 0
			button.AutoButtonColor = false
			button.Active = true
			button.Selectable = false
			button.Font = Enum.Font.GothamBold
			button.Text = touch.Label
			button.TextColor3 = Color3.fromRGB(246, 248, 252)
			button.TextScaled = true
			button.Visible = false
			button.ZIndex = 31
			button:SetAttribute("ActionId", actionId)
			button:SetAttribute("Trigger", action.Trigger)
			button.Parent = touchRoot
			addCorner(button, 999)
			addStroke(button, if actionId == "FIRE" then Color3.fromRGB(255, 139, 105) else Color3.fromRGB(150, 169, 198))
			local constraint = Instance.new("UITextSizeConstraint")
			constraint.MinTextSize = 10
			constraint.MaxTextSize = 16
			constraint.Parent = button

			button.InputBegan:Connect(function(input)
				if not button.Visible then return end
				if input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				then
					self:_dispatch(actionId, "Begin", input)
				end
			end)
			button.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				then
					self:_dispatch(actionId, "End", input)
				end
			end)

			self.TouchButtons[actionId] = button
		end
	end

	self:_bindActions()
	self:_refreshPreferredMode()

	local preferredSignalOk = pcall(function()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			self:_refreshPreferredMode()
		end)
	end)
	if not preferredSignalOk then
		UserInputService.LastInputTypeChanged:Connect(function()
			self:_refreshPreferredMode()
		end)
	else
		UserInputService.LastInputTypeChanged:Connect(function()
			self:_refreshPreferredMode()
		end)
	end
	UserInputService.GamepadConnected:Connect(function()
		self.ConnectedGamepadCount = connectedGamepadCount()
		self:_syncTelemetry()
	end)
	UserInputService.GamepadDisconnected:Connect(function(gamepad)
		self.ConnectedGamepadCount = connectedGamepadCount()
		self:_handleInterruption("GAMEPAD_DISCONNECTED", gamepad.Name)
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		self:_handleInterruption("WINDOW_FOCUS_RELEASED", "")
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			self.GamepadMove = Vector2.new(input.Position.X, input.Position.Y)
			self.GamepadMoveSource = input.UserInputType.Name
		end
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			self.GamepadLook = Vector2.new(input.Position.X, input.Position.Y)
			self.GamepadLookSource = input.UserInputType.Name
		end
		if self.Mode ~= "GAMEPAD" then
			return
		end
		local stick = Vector2.new(input.Position.X, input.Position.Y)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 and stick.Magnitude >= self.Spec.GamepadDeadzone then
			if self.Context == "INFANTRY" then
				self:_recordAcceptanceSignal("INFANTRY_MOVE_STICK")
			elseif self:_isVehicleContext() then
				self:_recordAcceptanceSignal("VEHICLE_MOVE_STICK")
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2
			and self:_isVehicleContext()
			and stick.Magnitude >= self.Spec.GamepadDeadzone
		then
			self:_recordAcceptanceSignal("VEHICLE_LOOK_STICK")
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local sourceName = input.UserInputType.Name
		if input.KeyCode == Enum.KeyCode.Thumbstick1 and self.GamepadMoveSource == sourceName then
			self.GamepadMove = Vector2.zero
			self.GamepadMoveSource = ""
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 and self.GamepadLookSource == sourceName then
			self.GamepadLook = Vector2.zero
			self.GamepadLookSource = ""
		end
	end)
	UserInputService.TouchStarted:Connect(function(touch)
		if self.Mode ~= "TOUCH" or (self.Context ~= "INFANTRY" and not self:_isVehicleContext()) then
			return
		end
		local width = math.max(1, self.Gui.AbsoluteSize.X)
		if touch.Position.X < width * 0.38 and not self:_touchHitsVisibleButton(touch.Position) then
			self.MoveTouch = touch
			if self.Context == "INFANTRY" then
				self:_recordAcceptanceSignal("INFANTRY_MOVE_TOUCH")
			elseif self:_isVehicleContext() then
				self:_recordAcceptanceSignal("VEHICLE_MOVE_TOUCH")
			end
		elseif self:_isVehicleContext() and not self:_touchHitsVisibleButton(touch.Position) then
			self.LookTouch = touch
		end
	end)
	UserInputService.TouchMoved:Connect(function(touch)
		if touch == self.LookTouch then
			self.TouchLook += Vector2.new(touch.Delta.X, touch.Delta.Y)
			if Vector2.new(touch.Delta.X, touch.Delta.Y).Magnitude > 0 then
				self:_recordAcceptanceSignal("VEHICLE_LOOK_TOUCH")
			end
		end
	end)
	UserInputService.TouchEnded:Connect(function(touch)
		if touch == self.MoveTouch then
			self.MoveTouch = nil
		elseif touch == self.LookTouch then
			self.LookTouch = nil
		end
	end)

	self:_syncTelemetry()
	return self
end

function InputController:_bindActions()
	for _, actionId in self.Spec.ActionOrder do
		local action = self.Spec.Actions[actionId]
		local actionName = ACTION_PREFIX .. actionId
		ContextActionService:UnbindAction(actionName)
		local inputs = {}
		for _, input in action.Bindings do
			local resolved = resolveBinding(input)
			if resolved then
				table.insert(inputs, resolved)
			end
		end
		if #inputs > 0 and action.Contexts[self.Context] == true then
			ContextActionService:BindActionAtPriority(
				actionName,
				function(_, inputState, inputObject)
					if UserInputService:GetFocusedTextBox() then
						return Enum.ContextActionResult.Pass
					end
					local phase = if inputState == Enum.UserInputState.Begin
						then "Begin"
						else if inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then "End" else "Change"
					local consumed = self:_dispatch(actionId, phase, inputObject)
					return if consumed then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
				end,
				false,
				self.Spec.Priority,
				table.unpack(inputs)
			)
		end
	end
end

function InputController:_preferredMode()
	local ok, preferred = pcall(function()
		return UserInputService.PreferredInput
	end)
	if ok and preferred then
		self.PreferredInputName = preferred.Name
		return self.Spec.ModeForPreferredInput(preferred.Name)
	end
	local inputType = UserInputService:GetLastInputType()
	self.PreferredInputName = inputType.Name
	return self.Spec.ModeForInputType(inputType.Name)
end

function InputController:_refreshPreferredMode()
	local previousPreferred = self.PreferredInputName
	local actual = self:_preferredMode()
	local target = self.ModeOverride or actual
	if target ~= self.Mode then
		self:_invalidateAcceptance("MODE_CHANGED")
		self:_releaseAll()
		self.Mode = target
		self.GamepadMove = Vector2.zero
		self.GamepadLook = Vector2.zero
		self.GamepadMoveSource = ""
		self.GamepadLookSource = ""
		self.TouchLook = Vector2.zero
		self.MoveTouch = nil
		self.LookTouch = nil
		self.Revision += 1
		self:_updateTouchVisibility()
		self:_syncTelemetry()
		self:_notifyStateChanged()
		self:_maybeStartAcceptance()
	elseif previousPreferred ~= self.PreferredInputName then
		self:_invalidateAcceptance("PREFERRED_INPUT_CHANGED")
		self.Revision += 1
		self:_syncTelemetry()
		self:_maybeStartAcceptance()
	end
end

function InputController:_isVehicleContext()
	return self.Context == "VEHICLE_TANK" or self.Context == "VEHICLE_JET"
end

function InputController:_isAllowed(actionId)
	local action = self.Spec.Actions[actionId]
	return action ~= nil
		and action.Contexts[self.Context] == true
		and self.ActionEnabled[actionId] ~= false
end

function InputController:_dispatch(actionId, phase, inputObject, sourceNameOverride)
	local action = self.Spec.Actions[actionId]
	if not action then
		return false
	end
	if phase == "End" then
		local held = self.HeldActions[actionId]
		if not held then
			return false
		end
		local endingSource = sourceNameOverride or inputTypeName(inputObject)
		if inputObject ~= nil
			and held.SourceName ~= ""
			and held.SourceName ~= endingSource
		then
			return false
		end
		if inputObject ~= nil
			and endingSource == "Touch"
			and held.InputObject ~= nil
			and held.InputObject ~= inputObject
		then
			return false
		end
		self.HeldActions[actionId] = nil
		local handler = self.Handlers[actionId]
		if handler then
			local ok, consumed = pcall(handler, "End", inputObject)
			if not ok then warn("[TRI-FRONT] input release failed " .. actionId .. ": " .. tostring(consumed)) end
			if ok and consumed == true then
				self:_recordAcceptanceAction(actionId, "End", endingSource)
			end
		end
		return true
	elseif phase ~= "Begin" or not self:_isAllowed(actionId) then
		return false
	end

	local sourceName = sourceNameOverride or inputTypeName(inputObject)
	if action.Trigger == "HOLD" and self.HeldActions[actionId] then
		return false
	end
	local handler = self.Handlers[actionId]
	if not handler then
		return false
	end
	local exitPrepared = actionId == "EXIT_VEHICLE" and self.AcceptanceCapture ~= nil
	if exitPrepared then
		self:_recordAcceptanceAction(actionId, "Begin", sourceName)
	end
	local ok, consumed = pcall(handler, "Begin", inputObject)
	if not ok then
		warn("[TRI-FRONT] input action failed " .. actionId .. ": " .. tostring(consumed))
		if exitPrepared and self.AcceptanceCapture then
			self:_invalidateAcceptance("ACTION_REJECTED")
		end
		return false
	end
	local accepted = consumed == true
	if not accepted and exitPrepared and self.AcceptanceCapture then
		self:_invalidateAcceptance("ACTION_REJECTED")
	end
	if accepted and action.Trigger == "HOLD" then
		self.HeldActions[actionId] = {
			InputObject = inputObject,
			SourceName = sourceName,
		}
	end
	if accepted and not exitPrepared then
		self:_recordAcceptanceAction(actionId, "Begin", sourceName)
	end
	return accepted
end

function InputController:_releaseAll()
	local held = {}
	for actionId in self.HeldActions do
		table.insert(held, actionId)
	end
	for _, actionId in held do
		self:_dispatch(actionId, "End", nil)
	end
end

function InputController:_releaseGamepadSource(sourceName)
	local held = {}
	for actionId, record in self.HeldActions do
		if type(record) == "table"
			and type(record.SourceName) == "string"
			and self.Spec.ShouldReleaseHeldSource("GAMEPAD", record.SourceName, sourceName)
		then
			table.insert(held, actionId)
		end
	end
	for _, actionId in held do
		self:_dispatch(actionId, "End", nil)
	end
end

function InputController:_heldActionCount()
	local count = 0
	for _ in self.HeldActions do
		count += 1
	end
	return count
end

function InputController:_handleInterruption(eventId, sourceName)
	local policy = self.Spec.ResolveInterruption(eventId, self.Mode)
	if not policy.Valid then
		return false
	end
	if policy.InvalidateAcceptance then
		self:_invalidateAcceptance("INPUT_INTERRUPTED_" .. eventId)
	end
	if policy.ReleaseScope == "ALL" then
		self:_releaseAll()
	elseif policy.ReleaseScope == "GAMEPAD" then
		self:_releaseGamepadSource(sourceName)
	end
	if policy.ResetGamepad then
		if policy.ReleaseScope == "ALL" or sourceName == "" or self.GamepadMoveSource == sourceName then
			self.GamepadMove = Vector2.zero
			self.GamepadMoveSource = ""
		end
		if policy.ReleaseScope == "ALL" or sourceName == "" or self.GamepadLookSource == sourceName then
			self.GamepadLook = Vector2.zero
			self.GamepadLookSource = ""
		end
	end
	if policy.ResetTouch then
		self.TouchLook = Vector2.zero
		self.MoveTouch = nil
		self.LookTouch = nil
	end
	self.InterruptionSerial += 1
	self.LastInterruptionEvent = policy.EventId
	self.LastInterruptionCode = policy.Code
	self.LastInterruptionSource = sourceName
	self.Revision += 1
	self:_syncTelemetry()
	return true
end

function InputController:_notifyStateChanged()
	local callback = self.StateChangedCallback
	if callback then
		local ok, message = pcall(callback, self.Mode, self.Context)
		if not ok then warn("[TRI-FRONT] input state callback failed: " .. tostring(message)) end
	end
end

function InputController:_touchLayoutEvidence()
	return {
		VisibleButtonCount = self.TouchRoot:GetAttribute("VisibleButtonCount") or 0,
		NoOverlap = self.TouchRoot:GetAttribute("NoOverlap") == true,
		WithinViewport = self.TouchRoot:GetAttribute("WithinViewport") == true,
		MinimumTarget = self.TouchRoot:GetAttribute("MinimumTarget") or 0,
		TextFits = self.TouchRoot:GetAttribute("TextFits") == true,
	}
end

function InputController:_touchHitsVisibleButton(position)
	for _, button in self.TouchButtons do
		if button.Visible then
			local topLeft = button.AbsolutePosition
			local size = button.AbsoluteSize
			if position.X >= topLeft.X
				and position.X <= topLeft.X + size.X
				and position.Y >= topLeft.Y
				and position.Y <= topLeft.Y + size.Y
			then
				return true
			end
		end
	end
	return false
end

function InputController:_acceptanceSnapshot()
	local spec = self.AcceptanceSpec
	local suite = self.AcceptanceSuite
	if not spec or not suite then
		return {
			ServiceReady = false,
			Version = 0,
			Armed = false,
			Ready = false,
			Passed = false,
			Code = "UNAVAILABLE",
			CompletedScenarios = 0,
			RequiredScenarios = 0,
			PendingScenario = "",
			Active = false,
			Scenario = "",
			ScenarioReady = false,
			ScenarioPassed = false,
			ScenarioCode = "INACTIVE",
			RequiredCount = 0,
			CompletedCount = 0,
			MissingCount = 0,
			EventCount = 0,
			SourceMismatchCount = 0,
			TouchLayoutPassed = false,
			Mode = "",
			Context = "",
			PreferredInputName = self.PreferredInputName,
			PlatformName = self.PlatformName,
			ViewportWidth = 0,
			ViewportHeight = 0,
			LayoutRevision = self.LayoutRevision,
			Revision = self.AcceptanceRevision,
		}
	end
	local suiteResult = spec.EvaluateSuite(suite)
	local scenarioResult = if self.AcceptanceCapture
		then spec.EvaluateCapture(self.AcceptanceCapture)
		else self.AcceptanceLastResult
	return {
		ServiceReady = true,
		Version = spec.Version,
		Armed = self.AcceptanceArmed,
		Ready = suiteResult.Ready,
		Passed = suiteResult.Passed,
		Code = suiteResult.Code,
		CompletedScenarios = suiteResult.CompletedScenarios,
		RequiredScenarios = suiteResult.RequiredScenarios,
		PendingScenario = suiteResult.PendingScenarioId,
		Active = self.AcceptanceCapture ~= nil and self.AcceptanceCapture.Active == true,
		Scenario = if scenarioResult then scenarioResult.ScenarioId else "",
		ScenarioReady = if scenarioResult then scenarioResult.Ready else false,
		ScenarioPassed = if scenarioResult then scenarioResult.Passed else false,
		ScenarioCode = if scenarioResult then scenarioResult.Code else "INACTIVE",
		RequiredCount = if scenarioResult then scenarioResult.RequiredCount else 0,
		CompletedCount = if scenarioResult then scenarioResult.CompletedCount else 0,
		MissingCount = if scenarioResult then scenarioResult.MissingCount else 0,
		EventCount = if scenarioResult then scenarioResult.EventCount else 0,
		SourceMismatchCount = if scenarioResult then scenarioResult.SourceMismatchCount else 0,
		TouchLayoutPassed = if scenarioResult then scenarioResult.TouchLayoutPassed else false,
		Mode = if scenarioResult then scenarioResult.Mode else "",
		Context = if scenarioResult then scenarioResult.Context else "",
		PreferredInputName = if scenarioResult then scenarioResult.PreferredInputName else self.PreferredInputName,
		PlatformName = if scenarioResult then scenarioResult.PlatformName else self.PlatformName,
		ViewportWidth = if scenarioResult then scenarioResult.ViewportWidth else 0,
		ViewportHeight = if scenarioResult then scenarioResult.ViewportHeight else 0,
		LayoutRevision = if scenarioResult then scenarioResult.LayoutRevision else self.LayoutRevision,
		Revision = self.AcceptanceRevision,
	}
end

function InputController:_maybeStartAcceptance()
	local spec = self.AcceptanceSpec
	local suite = self.AcceptanceSuite
	if not spec
		or not suite
		or not self.AcceptanceArmed
		or self.AcceptanceCapture ~= nil
		or self.ModeOverride ~= nil
		or self.Layout == nil
		or not spec.PreferredInputMatches(self.Mode, self.PreferredInputName)
	then
		return false
	end
	local scenario = spec.ScenarioFor(self.Mode, self.Context)
	if not scenario then
		return false
	end
	local existing = suite.Results[scenario.Id]
	if existing and existing.Passed == true then
		return false
	end
	local layoutEvidence = self:_touchLayoutEvidence()
	if scenario.RequiresTouchLayout and not spec.TouchLayoutPasses(scenario.Id, layoutEvidence) then
		return false
	end
	local width = math.floor(self.Gui.AbsoluteSize.X)
	local height = math.floor(self.Gui.AbsoluteSize.Y)
	local capture = spec.CreateCapture(
		scenario.Id,
		self.Mode,
		self.Context,
		self.PreferredInputName,
		self.PlatformName,
		width,
		height,
		self.LayoutRevision,
		layoutEvidence
	)
	if not capture then
		return false
	end
	self.AcceptanceCapture = capture
	self.AcceptanceLastResult = nil
	self.AcceptanceRevision += 1
	self:_syncTelemetry()
	return true
end

function InputController:_invalidateAcceptance(code)
	local spec = self.AcceptanceSpec
	local suite = self.AcceptanceSuite
	local capture = self.AcceptanceCapture
	if not spec or not suite or not capture then
		return false
	end
	spec.Invalidate(capture, code)
	local result = spec.FinalizeCapture(capture)
	spec.ApplyResult(suite, result)
	self.AcceptanceCapture = nil
	self.AcceptanceLastResult = result
	self.AcceptanceRevision += 1
	self:_syncTelemetry()
	return true
end

function InputController:_tryFinalizeAcceptance()
	local spec = self.AcceptanceSpec
	local suite = self.AcceptanceSuite
	local capture = self.AcceptanceCapture
	if not spec or not suite or not capture or not spec.IsCoverageComplete(capture) then
		return false
	end
	local result = spec.FinalizeCapture(capture)
	spec.ApplyResult(suite, result)
	self.AcceptanceCapture = nil
	self.AcceptanceLastResult = result
	self.AcceptanceRevision += 1
	self:_syncTelemetry()
	return true
end

function InputController:_recordAcceptanceAction(actionId, phase, sourceName)
	local spec = self.AcceptanceSpec
	local capture = self.AcceptanceCapture
	if not spec or not capture then
		return false
	end
	local previousEvents = capture.EventCount
	local previousMismatches = capture.SourceMismatchCount
	local recorded = spec.RecordAction(capture, actionId, phase, sourceName)
	if capture.EventCount ~= previousEvents or capture.SourceMismatchCount ~= previousMismatches then
		self.AcceptanceRevision += 1
		if not self:_tryFinalizeAcceptance() then
			self:_syncTelemetry()
		end
	end
	return recorded
end

function InputController:_recordAcceptanceSignal(signalId)
	local spec = self.AcceptanceSpec
	local capture = self.AcceptanceCapture
	if not spec or not capture then
		return false
	end
	local previousEvents = capture.EventCount
	local recorded = spec.RecordSignal(capture, signalId, self.Mode)
	if capture.EventCount ~= previousEvents then
		self.AcceptanceRevision += 1
		if not self:_tryFinalizeAcceptance() then
			self:_syncTelemetry()
		end
	end
	return recorded
end

function InputController:_recordAcceptanceExitTransition(fromContext, toContext)
	local spec = self.AcceptanceSpec
	local capture = self.AcceptanceCapture
	if not spec or not capture then
		return false
	end
	local previousEvents = capture.EventCount
	local recorded = spec.RecordExitTransition(capture, fromContext, toContext)
	if capture.EventCount ~= previousEvents then
		self.AcceptanceRevision += 1
		if not self:_tryFinalizeAcceptance() then
			self:_syncTelemetry()
		end
	end
	return recorded
end

function InputController:_syncTelemetry()
	local values = {
		InputReady = true,
		InputVersion = self.Spec.Version,
		InputMode = self.Mode,
		InputContext = self.Context,
		InputRevision = self.Revision,
		InputActionCount = #self.Spec.ActionOrder,
		InputTouchActionCount = #self.Spec.TouchOrder,
		InputPreferredName = self.PreferredInputName,
		InputInterruptionReady = true,
		InputInterruptionSerial = self.InterruptionSerial,
		InputLastInterruptionEvent = self.LastInterruptionEvent,
		InputLastInterruptionCode = self.LastInterruptionCode,
		InputLastInterruptionSource = self.LastInterruptionSource,
		InputHeldActionCount = self:_heldActionCount(),
		InputConnectedGamepadCount = self.ConnectedGamepadCount,
		TouchControlsVisible = self.TouchRoot.Visible,
		TouchVisibleButtonCount = self.TouchRoot:GetAttribute("VisibleButtonCount") or 0,
		TouchNoOverlap = self.TouchRoot:GetAttribute("NoOverlap") ~= false,
		TouchWithinViewport = self.TouchRoot:GetAttribute("WithinViewport") ~= false,
		TouchMinimumTarget = self.TouchRoot:GetAttribute("MinimumTarget") or 0,
		TouchTextFits = self.TouchRoot:GetAttribute("TextFits") ~= false,
		TouchLayoutRevision = self.LayoutRevision,
	}
	for name, value in self:_acceptanceSnapshot() do
		values["CombatInputAcceptance" .. name] = value
	end
	for name, value in values do
		self.Gui:SetAttribute(name, value)
		self.TouchRoot:SetAttribute(name, value)
	end
end

function InputController:_updateTouchVisibility()
	local touchEnabled = {}
	for _, actionId in self.Spec.ActionOrder do
		touchEnabled[actionId] = self.ActionEnabled[actionId] ~= false
			and self.TouchActionEnabled[actionId] ~= false
	end
	local visibleActions = self.Spec.VisibleTouchActions(self.Context, touchEnabled)
	local visibleById = {}
	for _, actionId in visibleActions do visibleById[actionId] = true end
	local touchVisible = self.Mode == "TOUCH" and #visibleActions > 0
	self.TouchRoot.Visible = touchVisible
	for actionId, button in self.TouchButtons do
		button.Visible = touchVisible and visibleById[actionId] == true
	end
	self:_updateGeometryTelemetry(if touchVisible then visibleActions else {})
end

function InputController:_updateGeometryTelemetry(visibleActions)
	local noOverlap = true
	local withinViewport = true
	local textFits = true
	local minimumTarget = math.huge
	local rectangles = {}
	local layout = self.Layout
	if layout then
		for _, actionId in visibleActions do
			local action = self.Spec.Actions[actionId]
			local rect = action.Touch and layout.Buttons[action.Touch.PositionKey] or nil
			local button = self.TouchButtons[actionId]
			if not rect or not button then
				withinViewport = false
			else
				minimumTarget = math.min(minimumTarget, rect.Size)
				withinViewport = withinViewport
					and rect.X >= 0
					and rect.Y >= layout.TopReserved
					and rect.X + rect.Size <= layout.Width
					and rect.Y + rect.Size <= layout.Height - layout.BottomReserved
				for _, other in rectangles do
					if rectanglesOverlap(rect, other) then noOverlap = false end
				end
				table.insert(rectangles, rect)
				if button.Visible and not button.TextFits then textFits = false end
			end
		end
	end
	if minimumTarget == math.huge then minimumTarget = 0 end
	self.TouchRoot:SetAttribute("VisibleButtonCount", #visibleActions)
	self.TouchRoot:SetAttribute("NoOverlap", noOverlap)
	self.TouchRoot:SetAttribute("WithinViewport", withinViewport)
	self.TouchRoot:SetAttribute("MinimumTarget", minimumTarget)
	self.TouchRoot:SetAttribute("TextFits", textFits)
	self.TouchRoot:SetAttribute("Mode", self.Mode)
	self.TouchRoot:SetAttribute("Context", self.Context)
	self.TouchRoot:SetAttribute("Revision", self.Revision)
	self.TouchRoot:SetAttribute("LayoutRevision", self.LayoutRevision)
	self:_syncTelemetry()
end

function InputController:SetHandler(actionId, handler)
	if self.Spec.Actions[actionId] then
		self.Handlers[actionId] = handler
		return true
	end
	return false
end

function InputController:SetStateChangedCallback(callback)
	self.StateChangedCallback = callback
end

function InputController:SetContext(contextId)
	if not self.Spec.ContextById[contextId] or contextId == self.Context then
		return contextId == self.Context
	end
	local previousContext = self.Context
	if self.AcceptanceCapture and self:_isVehicleContext() and contextId == "INFANTRY" then
		self:_recordAcceptanceExitTransition(previousContext, contextId)
	end
	if self.AcceptanceCapture then
		self:_invalidateAcceptance("CONTEXT_CHANGED")
	end
	self:_releaseAll()
	self.Context = contextId
	self:_bindActions()
	self.GamepadMove = Vector2.zero
	self.GamepadLook = Vector2.zero
	self.GamepadMoveSource = ""
	self.GamepadLookSource = ""
	self.TouchLook = Vector2.zero
	self.MoveTouch = nil
	self.LookTouch = nil
	self.Revision += 1
	self:_updateTouchVisibility()
	self:_syncTelemetry()
	self:_notifyStateChanged()
	self:_maybeStartAcceptance()
	return true
end

function InputController:SetActionEnabled(actionId, enabled)
	if not self.Spec.Actions[actionId] then return false end
	local nextValue = enabled == true
	if self.ActionEnabled[actionId] == nextValue then return true end
	self:_invalidateAcceptance("ACTION_STATE_CHANGED")
	if not nextValue and self.HeldActions[actionId] then
		self:_dispatch(actionId, "End", nil)
	end
	self.ActionEnabled[actionId] = nextValue
	self.Revision += 1
	self:_updateTouchVisibility()
	self:_syncTelemetry()
	self:_maybeStartAcceptance()
	return true
end

function InputController:SetTouchActionEnabled(actionId, enabled)
	if not self.Spec.Actions[actionId] then return false end
	local nextValue = enabled == true
	if self.TouchActionEnabled[actionId] == nextValue then return true end
	self:_invalidateAcceptance("TOUCH_ACTION_STATE_CHANGED")
	if not nextValue and self.Mode == "TOUCH" and self.HeldActions[actionId] then
		self:_dispatch(actionId, "End", nil)
	end
	self.TouchActionEnabled[actionId] = nextValue
	self.Revision += 1
	self:_updateTouchVisibility()
	self:_syncTelemetry()
	self:_maybeStartAcceptance()
	return true
end

function InputController:SetStudioModeOverride(modeId)
	local previousOverride = self.ModeOverride
	local previousRevision = self.Revision
	local nextOverride
	if modeId == nil or modeId == "AUTO" then
		nextOverride = nil
	elseif not self.Spec.ModeById[modeId] then
		return false
	else
		nextOverride = modeId
	end
	if previousOverride ~= nextOverride then
		self:_invalidateAcceptance("MODE_OVERRIDE_CHANGED")
	end
	self.ModeOverride = nextOverride
	self:_refreshPreferredMode()
	if previousOverride ~= self.ModeOverride and self.Revision == previousRevision then
		self.Revision += 1
		self:_updateTouchVisibility()
		self:_syncTelemetry()
		self:_notifyStateChanged()
		self:_maybeStartAcceptance()
	end
	return true
end

function InputController:DispatchDirect(actionId, phase, inputObject, sourceName)
	return self:_dispatch(actionId, phase, inputObject, sourceName)
end

function InputController:HandleInterruption(eventId, sourceName)
	if type(sourceName) ~= "string" then
		return false
	end
	return self:_handleInterruption(eventId, sourceName)
end

function InputController:GetMode()
	return self.Mode
end

function InputController:GetContext()
	return self.Context
end

function InputController:GetCombatInputAcceptance()
	return self:_acceptanceSnapshot()
end

function InputController:ArmCombatInputAcceptance()
	if not self.AcceptanceSpec or self.AcceptanceArmed then
		return self.AcceptanceArmed
	end
	self.AcceptanceArmed = true
	self.AcceptanceRevision += 1
	self:_syncTelemetry()
	self:_maybeStartAcceptance()
	return true
end

function InputController:ResetCombatInputAcceptance()
	local spec = self.AcceptanceSpec
	if not spec then
		return false
	end
	self.AcceptanceSuite = spec.CreateSuite()
	self.AcceptanceCapture = nil
	self.AcceptanceLastResult = nil
	self.AcceptanceRevision += 1
	self:_syncTelemetry()
	self:_maybeStartAcceptance()
	return true
end

function InputController:ApplyLayout(width, height, reservedBottom)
	self:_invalidateAcceptance("LAYOUT_CHANGED")
	local layout = self.Spec.TouchLayout(width, height, reservedBottom)
	self.Layout = layout
	for actionId, button in self.TouchButtons do
		local action = self.Spec.Actions[actionId]
		local rect = action.Touch and layout.Buttons[action.Touch.PositionKey] or nil
		if rect then
			button.Position = UDim2.fromOffset(rect.X, rect.Y)
			button.Size = UDim2.fromOffset(rect.Size, rect.Size)
		end
	end
	self.LayoutRevision += 1
	self:_updateTouchVisibility()
	self:_syncTelemetry()
	task.defer(function()
		if self.Layout == layout then
			self:_updateTouchVisibility()
			self:_maybeStartAcceptance()
		end
	end)
	return layout
end

function InputController:ObserveInfantryMovement(magnitude, forwardIntent)
	local spec = self.AcceptanceSpec
	local capture = self.AcceptanceCapture
	if not spec
		or not capture
		or self.Context ~= "INFANTRY"
		or magnitude < spec.MinimumMovementMagnitude
		or forwardIntent < spec.MinimumForwardIntent
	then
		return false
	end
	local rawSignal = if self.Mode == "TOUCH" then "INFANTRY_MOVE_TOUCH" else "INFANTRY_MOVE_STICK"
	local sourceStillActive = if self.Mode == "TOUCH"
		then self.MoveTouch ~= nil
		else self.GamepadMove.Magnitude >= self.Spec.GamepadDeadzone
	if capture.Events[rawSignal] ~= true or not sourceStillActive then
		return false
	end
	return self:_recordAcceptanceSignal("INFANTRY_MOVE")
end

function InputController:GetVehicleAxes(humanoid, vehicleCFrame)
	local throttle = 0
	local steer = 0
	local seat = humanoid and humanoid.SeatPart
	if seat and seat:IsA("VehicleSeat") then
		throttle = self.Spec.NormalizeAxis(seat.ThrottleFloat, self.Spec.GamepadDeadzone)
		steer = self.Spec.NormalizeAxis(seat.SteerFloat, self.Spec.GamepadDeadzone)
	end
	if humanoid and (math.abs(throttle) <= 0.01 or math.abs(steer) <= 0.01) then
		local moveDirection = humanoid.MoveDirection
		if moveDirection.Magnitude > 0.01 then
			local localMove = vehicleCFrame:VectorToObjectSpace(moveDirection)
			local axes = self.Spec.VehicleAxes(localMove.X, localMove.Z)
			if math.abs(throttle) <= 0.01 then throttle = axes.Throttle end
			if math.abs(steer) <= 0.01 then steer = axes.Steer end
		end
	end
	if self.Mode == "KEYBOARD_MOUSE" and math.abs(throttle) <= 0.01 and math.abs(steer) <= 0.01 then
		if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then throttle += 1 end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then throttle -= 1 end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then steer += 1 end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then steer -= 1 end
	end
	throttle = math.clamp(throttle, -1, 1)
	steer = math.clamp(steer, -1, 1)
	local acceptanceSpec = self.AcceptanceSpec
	local capture = self.AcceptanceCapture
	if acceptanceSpec and capture and math.max(math.abs(throttle), math.abs(steer)) >= acceptanceSpec.MinimumMovementMagnitude then
		local rawSignal = if self.Mode == "TOUCH" then "VEHICLE_MOVE_TOUCH" else "VEHICLE_MOVE_STICK"
		local sourceStillActive = if self.Mode == "TOUCH"
			then self.MoveTouch ~= nil
			else self.GamepadMove.Magnitude >= self.Spec.GamepadDeadzone
		if capture.Events[rawSignal] == true and sourceStillActive then
			self:_recordAcceptanceSignal("VEHICLE_MOVE")
		end
	end
	return throttle, steer
end

function InputController:ConsumeVehicleLook(deltaTime)
	if not self:_isVehicleContext() then
		self.TouchLook = Vector2.zero
		return 0, 0
	end
	if self.Mode == "GAMEPAD" then
		local result = self.Spec.GamepadLookDelta(self.GamepadLook.X, self.GamepadLook.Y, deltaTime)
		local acceptanceSpec = self.AcceptanceSpec
		local capture = self.AcceptanceCapture
		if acceptanceSpec
			and capture
			and capture.Events.VEHICLE_LOOK_STICK == true
			and math.max(math.abs(result.Yaw), math.abs(result.Pitch)) >= acceptanceSpec.MinimumLookDelta
		then
			self:_recordAcceptanceSignal("VEHICLE_LOOK")
		end
		return result.Yaw, result.Pitch
	elseif self.Mode == "TOUCH" then
		local delta = self.TouchLook
		self.TouchLook = Vector2.zero
		local result = self.Spec.TouchLookDelta(delta.X, delta.Y)
		local acceptanceSpec = self.AcceptanceSpec
		local capture = self.AcceptanceCapture
		if acceptanceSpec
			and capture
			and capture.Events.VEHICLE_LOOK_TOUCH == true
			and math.max(math.abs(result.Yaw), math.abs(result.Pitch)) >= acceptanceSpec.MinimumLookDelta
		then
			self:_recordAcceptanceSignal("VEHICLE_LOOK")
		end
		return result.Yaw, result.Pitch
	end
	return 0, 0
end

return InputController
