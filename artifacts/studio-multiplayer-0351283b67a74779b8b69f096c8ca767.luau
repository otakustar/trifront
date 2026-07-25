local StudioTestService = game:GetService("StudioTestService")
local HttpService = game:GetService("HttpService")

print("[TRI-FRONT][MULTI][CLI] starting 3-client Studio test")
local nonce = HttpService:GenerateGUID(false)
local result = StudioTestService:ExecuteMultiplayerTestAsync(3, {
	Protocol = "TriFrontMultiplayerSmoke",
	Nonce = nonce,
	ExpectedClients = 3,
	Scope = "ViewmodelOnly",
})
if typeof(result) ~= "table" then
	error("Studio multiplayer test returned an invalid result: " .. tostring(result))
end
if result.Status ~= "PASS" then
	error("Studio multiplayer smoke failed 0351283b67a74779b8b69f096c8ca767: " .. tostring(result.Failures))
end
if result.Nonce ~= nonce then
	error("Studio multiplayer smoke returned a mismatched nonce")
end

print("STUDIO_MULTIPLAYER_OK 0351283b67a74779b8b69f096c8ca767 " .. tostring(result.Summary))
