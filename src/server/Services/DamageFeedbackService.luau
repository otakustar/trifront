--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DamageFeedbackService = {}
DamageFeedbackService.__index = DamageFeedbackService

local function isFiniteNumber(value)
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

local function isFinitePosition(value)
	return typeof(value) == "Vector3"
		and isFiniteNumber(value.X)
		and isFiniteNumber(value.Y)
		and isFiniteNumber(value.Z)
end

local function studioSafeUserId(userId)
	if RunService:IsStudio() then
		return math.max(1, math.abs(userId))
	end
	return userId
end

function DamageFeedbackService.new(config, gameState, remotes)
	local self = setmetatable({}, DamageFeedbackService)
	self.Config = config
	self.GameState = gameState
	self.Remote = remotes.DamageFeedback
	self.SerialByUserId = {}
	self.Connection = nil
	self.Started = false
	self.SignalsSent = 0
	return self
end

function DamageFeedbackService:_resolveSourcePosition(attacker, sourcePosition)
	if isFinitePosition(sourcePosition) then
		return sourcePosition
	end
	local character = attacker and attacker.Character
	local source = character and (
		character:FindFirstChild("Head")
		or character:FindFirstChild("HumanoidRootPart")
	)
	if source and source:IsA("BasePart") and isFinitePosition(source.Position) then
		return source.Position
	end
	return nil
end

function DamageFeedbackService:Publish(
	attacker,
	targetPlayer,
	healthBefore,
	healthAfter,
	sourcePosition,
	sourceId
)
	if not self.Started
		or not self.Remote
		or not self.Remote:IsA("RemoteEvent")
		or not targetPlayer
		or targetPlayer.Parent ~= Players
		or not attacker
		or attacker.Parent ~= Players
		or targetPlayer == attacker
		or not isFiniteNumber(healthBefore)
		or not isFiniteNumber(healthAfter)
		or healthBefore <= healthAfter
		or healthAfter < 0
		or typeof(sourceId) ~= "string"
		or #sourceId < 1
		or #sourceId
			> self.Config.InfantryDamageFeedback.DirectionSourceIdMaximumLength
	then
		return false
	end

	local resolvedSource = self:_resolveSourcePosition(attacker, sourcePosition)
	if not resolvedSource then
		return false
	end
	local targetCharacter = targetPlayer.Character
	local targetRoot = targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
	if targetRoot
		and targetRoot:IsA("BasePart")
		and (resolvedSource - targetRoot.Position).Magnitude
			> self.Config.InfantryDamageFeedback.DirectionMaximumSourceDistance
	then
		return false
	end

	local serial = (self.SerialByUserId[targetPlayer.UserId] or 0) + 1
	local attackerUserId = studioSafeUserId(attacker.UserId)
	local targetUserId = studioSafeUserId(targetPlayer.UserId)
	local signalValid = self.Config.InfantryDamageFeedback.ValidateDirectionSignalFields(
		self.Config.InfantryDamageFeedback.DirectionSignalVersion,
		serial,
		resolvedSource.X,
		resolvedSource.Y,
		resolvedSource.Z,
		healthBefore - healthAfter,
		healthBefore,
		healthAfter,
		sourceId,
		attackerUserId,
		targetUserId
	)
	if not signalValid then
		return false
	end
	self.SerialByUserId[targetPlayer.UserId] = serial
	self.SignalsSent += 1
	self.GameState:SetAttribute("DamageFeedbackSignalsSent", self.SignalsSent)
	self.Remote:FireClient(targetPlayer, {
		Version = self.Config.InfantryDamageFeedback.DirectionSignalVersion,
		Serial = serial,
		SourcePosition = resolvedSource,
		Damage = healthBefore - healthAfter,
		HealthBefore = healthBefore,
		HealthAfter = healthAfter,
		SourceId = sourceId,
		AttackerUserId = attackerUserId,
	})
	return true
end

function DamageFeedbackService:Start()
	if self.Started then
		return
	end
	self.Started = true
	self.GameState:SetAttribute("DamageFeedbackSignalReady", true)
	self.GameState:SetAttribute(
		"DamageFeedbackSignalVersion",
		self.Config.InfantryDamageFeedback.DirectionSignalVersion
	)
	self.GameState:SetAttribute(
		"DamageFeedbackSignalMode",
		self.Config.InfantryDamageFeedback.DirectionSignalMode
	)
	self.GameState:SetAttribute("DamageFeedbackSignalsSent", 0)
	self.Connection = Players.PlayerRemoving:Connect(function(player)
		self.SerialByUserId[player.UserId] = nil
	end)
end

function DamageFeedbackService:Destroy()
	if self.Connection then
		self.Connection:Disconnect()
		self.Connection = nil
	end
	self.Started = false
	table.clear(self.SerialByUserId)
end

return DamageFeedbackService
