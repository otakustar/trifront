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
	error("Studio multiplayer smoke failed 6d382151ee6445c4aeb70dd7ef4fa5bc: " .. tostring(result.Failures))
end
if result.Nonce ~= nonce then
	error("Studio multiplayer smoke returned a mismatched nonce")
end

print("STUDIO_MULTIPLAYER_OK 6d382151ee6445c4aeb70dd7ef4fa5bc " .. tostring(result.Summary))
