--!strict

local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local WeatherService = {}
WeatherService.__index = WeatherService
local activeStudioTestInstance = nil

local function isMultiplayerSmokeTest()
	if not RunService:IsStudio() then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok and typeof(args) == "table" and args.Protocol == "TriFrontMultiplayerSmoke"
end

function WeatherService.GetStudioTestInstance()
	return if isMultiplayerSmokeTest() then activeStudioTestInstance else nil
end

function WeatherService.new(config, gameState, remotes)
	local self = setmetatable({}, WeatherService)
	self.Config = config
	self.GameState = gameState
	self.Remotes = remotes
	self.Running = false
	self.CurrentId = ""
	self.EndsAt = 0
	self.HoldUntil = 0
	self.MultiplayerSmokeTest = isMultiplayerSmokeTest()
	if self.MultiplayerSmokeTest then
		activeStudioTestInstance = self
	end
	return self
end

function WeatherService:_commit(weatherId, transitionSeconds, announce)
	local profile = self.Config.Weather.ProfileById[weatherId]
	if not profile then
		return false
	end
	local now = os.time()
	self.CurrentId = weatherId
	self.EndsAt = now + profile.DurationSeconds
	self.GameState:SetAttribute("WeatherId", profile.Id)
	self.GameState:SetAttribute("WeatherDisplayName", profile.DisplayName)
	self.GameState:SetAttribute("WeatherStartedAt", now)
	self.GameState:SetAttribute("WeatherEndsAt", self.EndsAt)
	self.GameState:SetAttribute("WeatherTransitionSeconds", math.max(0, transitionSeconds))
	self.GameState:SetAttribute("WeatherCycleSerial", (self.GameState:GetAttribute("WeatherCycleSerial") or 0) + 1)
	self.GameState:SetAttribute("WeatherRevision", (self.GameState:GetAttribute("WeatherRevision") or 0) + 1)
	if announce and self.Remotes.Announcement then
		self.Remotes.Announcement:FireAllClients(profile.Announcement, 3)
	end
	return true
end

function WeatherService:ForceStudioWeather(weatherId)
	if not self.MultiplayerSmokeTest or not self.Config.Weather.ProfileById[weatherId] then
		return false
	end
	self.HoldUntil = os.time() + 600
	local committed = self:_commit(weatherId, self.Config.Weather.StudioTransitionSeconds, true)
	if committed then
		self.GameState:SetAttribute("WeatherStudioForceSerial", (self.GameState:GetAttribute("WeatherStudioForceSerial") or 0) + 1)
	end
	return committed
end

function WeatherService:Start()
	if self.Running then
		return
	end
	self.Running = true
	self.GameState:SetAttribute("WeatherServiceReady", false)
	self.GameState:SetAttribute("WeatherVersion", self.Config.Weather.Version)
	self.GameState:SetAttribute("WeatherMode", "Dynamic")
	self.GameState:SetAttribute("WeatherCycleSerial", 0)
	self.GameState:SetAttribute("WeatherRevision", 0)
	self.GameState:SetAttribute("WeatherStudioForceSerial", 0)
	self:_commit(self.Config.Weather.DefaultId, 0, false)
	self.GameState:SetAttribute("WeatherServiceReady", true)

	task.spawn(function()
		while self.Running do
			task.wait(1)
			local now = os.time()
			if now >= self.EndsAt and now >= self.HoldUntil then
				local nextId = self.Config.Weather.NextId(self.CurrentId)
				self:_commit(nextId, self.Config.Weather.TransitionSeconds, true)
			end
		end
	end)
end

return WeatherService
