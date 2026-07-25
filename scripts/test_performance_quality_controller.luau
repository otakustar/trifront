local renderCallback = nil
local disconnected = false
local runService = {
	IsStudio = function()
		return true
	end,
	RenderStepped = {
		Connect = function(_, callback)
			renderCallback = callback
			return {
				Disconnect = function()
					disconnected = true
				end,
			}
		end,
	},
}

local Spec = require("../src/shared/PerformanceQualitySpec")
local Controller = require("../src/client/PerformanceQualityController")

local attributes = {
	InputMode = "KEYBOARD_MOUSE",
}
local gui = {
	AbsoluteSize = {
		X = 1920,
		Y = 1080,
	},
	SetAttribute = function(_, name, value)
		attributes[name] = value
	end,
	GetAttribute = function(_, name)
		return attributes[name]
	end,
}

local controller = Controller.new(Spec, gui, runService)
controller:Start()
assert(type(renderCallback) == "function", "render sampler did not start")
assert(attributes.PerformanceAcceptanceReady == false, "empty acceptance window was ready")
assert(attributes.PerformanceAcceptanceCode == "COLLECTING", "empty acceptance code mismatch")
assert(attributes.PerformanceAcceptanceSampleCount == 0, "empty acceptance count mismatch")
assert(attributes.PerformanceAcceptanceProfile == "HIGH", "desktop acceptance profile mismatch")

for _ = 1, Spec.AcceptanceWindowSampleCount * 60 do
	renderCallback(1 / 60)
end
assert(attributes.PerformanceAcceptanceReady == true, "healthy acceptance window was not ready")
assert(attributes.PerformanceAcceptancePassed == true, "healthy acceptance window failed")
assert(attributes.PerformanceAcceptanceCode == "PASS", "healthy acceptance code mismatch")
assert(attributes.PerformanceAcceptanceSampleCount == 60, "healthy acceptance count mismatch")
assert(attributes.PerformanceAcceptanceWindowSeconds == 60, "healthy acceptance duration mismatch")
assert(attributes.PerformanceAcceptanceAverageFps == 60, "healthy acceptance average mismatch")
assert(attributes.PerformanceAcceptanceP10Fps == 60, "healthy acceptance p10 mismatch")
assert(attributes.PerformanceAcceptanceMinimumFps == 60, "healthy acceptance minimum mismatch")
assert(attributes.PerformanceAcceptanceInputMode == "KEYBOARD_MOUSE", "acceptance input metadata mismatch")
assert(attributes.PerformanceAcceptanceViewportWidth == 1920
	and attributes.PerformanceAcceptanceViewportHeight == 1080, "acceptance viewport metadata mismatch")

attributes.InputMode = "TOUCH"
renderCallback(1 / 60)
assert(controller.Acceptance.SampleCount == 0, "input-mode change did not reset acceptance")
assert(attributes.PerformanceAcceptanceReady == false
	and attributes.PerformanceAcceptancePassed == false
	and attributes.PerformanceAcceptanceCode == "COLLECTING"
	and attributes.PerformanceAcceptanceSampleCount == 0, "input-mode reset left stale acceptance attributes")
assert(string.find(controller.AcceptanceContext, "TOUCH", 1, true) ~= nil, "touch context was not recorded")

for _ = 1, 60 do
	renderCallback(1 / 60)
end
assert(controller.Acceptance.SampleCount == 1, "touch acceptance sample did not collect")
gui.AbsoluteSize.X = 360
gui.AbsoluteSize.Y = 640
renderCallback(1 / 60)
assert(controller.Acceptance.SampleCount == 0, "viewport change did not reset acceptance")
assert(attributes.PerformanceAcceptanceReady == false
	and attributes.PerformanceAcceptanceSampleCount == 0, "viewport reset left stale acceptance attributes")
assert(string.find(controller.AcceptanceContext, "360x640", 1, true) ~= nil, "viewport context was not recorded")

for _ = 1, 60 do
	renderCallback(1 / 60)
end
assert(controller.Acceptance.SampleCount == 1, "post-viewport acceptance did not restart")
renderCallback(Spec.AcceptanceMaximumFrameDeltaSeconds + 0.01)
assert(controller.Acceptance.SampleCount == 0, "pause-sized frame gap did not reset acceptance")
assert(controller.AcceptanceFrameCount == 0
	and controller.AcceptanceFrameElapsed == 0, "pause reset left partial acceptance frame state")
assert(attributes.PerformanceAcceptanceReady == false
	and attributes.PerformanceAcceptancePassed == false
	and attributes.PerformanceAcceptanceCode == "COLLECTING"
	and attributes.PerformanceAcceptanceSampleCount == 0, "pause reset left stale acceptance attributes")

for _ = 1, 60 do
	renderCallback(1 / 60)
end
assert(controller.Acceptance.SampleCount == 1, "post-pause acceptance did not restart")
renderCallback(0 / 0)
assert(controller.Acceptance.SampleCount == 0
	and attributes.PerformanceAcceptanceReady == false
	and attributes.PerformanceAcceptanceCode == "COLLECTING", "invalid frame delta left stale acceptance")

for _ = 1, 60 do
	renderCallback(1 / 60)
end
assert(controller.Acceptance.SampleCount == 1, "post-invalid acceptance did not restart")
assert(controller:SetStudioProfileOverride("LOW"), "Studio LOW override failed")
assert(controller.Acceptance.SampleCount == 0, "quality profile change did not reset acceptance")
assert(attributes.PerformanceAcceptanceProfile == "LOW", "LOW acceptance profile metadata mismatch")
assert(string.find(attributes.PerformanceAcceptanceContext, "|LOW|LOW|", 1, true) ~= nil,
	"forced LOW acceptance context mismatch")

controller:Destroy()
assert(disconnected, "render sampler did not disconnect")
assert(attributes.PerformanceQualityReady == false, "destroyed controller remained ready")

print("PERFORMANCE_QUALITY_CONTROLLER_OK window=60 input_reset=pass viewport_reset=pass pause_reset=pass profile_reset=pass")
