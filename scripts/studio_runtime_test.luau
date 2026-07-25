local StudioTestService = game:GetService("StudioTestService")

print("[TRI-FRONT][CLI] starting Studio Run mode")
local result = StudioTestService:ExecuteRunModeAsync("TriFrontRuntimeSmoke")
if typeof(result) ~= "table" then
	error("Studio runtime test returned an invalid result: " .. tostring(result))
end
if result.Status ~= "PASS" then
	error("Studio runtime smoke failed: " .. tostring(result.Failures))
end

print("STUDIO_RUNTIME_OK " .. tostring(result.Summary))
