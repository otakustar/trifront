local StudioTestService = game:GetService("StudioTestService")
local HttpService = game:GetService("HttpService")

print("[TRI-FRONT][MULTI][CLI] starting 3-client Studio test")
local nonce = HttpService:GenerateGUID(false)
local result = StudioTestService:ExecuteMultiplayerTestAsync(3, {
	Protocol = "TriFrontMultiplayerSmoke",
	Nonce = nonce,
	ExpectedClients = 3,
	Scope = "Full",
})
if typeof(result) ~= "table" then
	error("Studio multiplayer test returned an invalid result: " .. tostring(result))
end
if result.Status ~= "PASS" then
	error("Studio multiplayer smoke failed fa7c792672e24470b9d262b82b10306d: " .. tostring(result.Failures))
end
if result.Nonce ~= nonce then
	error("Studio multiplayer smoke returned a mismatched nonce")
end

print("STUDIO_MULTIPLAYER_OK fa7c792672e24470b9d262b82b10306d " .. tostring(result.Summary))
