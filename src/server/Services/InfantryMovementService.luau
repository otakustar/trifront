--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local InfantryMovementSpec = require(ReplicatedStorage.Shared.InfantryMovementSpec)

local InfantryMovementService = {}
InfantryMovementService.__index = InfantryMovementService

local function disconnectAll(connections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function close(left, right)
	return math.abs(left - right) <= 0.001
end

function InfantryMovementService.new(config, gameState, remotes)
	local self = setmetatable({}, InfantryMovementService)
	self.Config = config
	self.Spec = config.InfantryMovement
	self.GameState = gameState
	self.Remotes = remotes
	self.States = {}
	self.RemoteGuard = nil
	self.Accumulator = 0
	self.Started = false
	return self
end

function InfantryMovementService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function InfantryMovementService:_state(player)
	local state = self.States[player.UserId]
	if state then
		return state
	end
	state = {
		Character = nil,
		Humanoid = nil,
		BaseWalkSpeed = self.Config.Player.WalkSpeed,
		BaseJumpPower = self.Config.Player.JumpPower,
		DesiredSprint = false,
		StateId = self.Spec.DefaultState,
		EffectiveWalkSpeed = 0,
		Revision = 0,
		LastReason = "INITIAL",
		Connections = {},
		CharacterConnections = {},
		Setup = false,
	}
	self.States[player.UserId] = state
	player:SetAttribute("MovementReady", true)
	player:SetAttribute("MovementVersion", self.Spec.Version)
	player:SetAttribute("MovementState", self.Spec.DefaultState)
	player:SetAttribute("MovementDesiredSprint", false)
	player:SetAttribute("MovementRevision", 0)
	player:SetAttribute("MovementRequestRevision", 0)
	player:SetAttribute("MovementLastRequestCode", "READY")
	player:SetAttribute("MovementCancelReason", "INITIAL")
	player:SetAttribute("BaseWalkSpeed", state.BaseWalkSpeed)
	player:SetAttribute("EffectiveWalkSpeed", 0)
	return state
end

function InfantryMovementService:_publish(player, state, stateId, effectiveWalkSpeed, reason, force)
	local changed = state.StateId ~= stateId
		or not close(state.EffectiveWalkSpeed, effectiveWalkSpeed)
		or state.LastReason ~= reason
		or force == true
	state.StateId = stateId
	state.EffectiveWalkSpeed = effectiveWalkSpeed
	state.LastReason = reason
	if not changed then
		return
	end
	state.Revision += 1
	player:SetAttribute("MovementReady", true)
	player:SetAttribute("MovementVersion", self.Spec.Version)
	player:SetAttribute("MovementState", state.StateId)
	player:SetAttribute("MovementDesiredSprint", state.DesiredSprint)
	player:SetAttribute("MovementCancelReason", reason)
	player:SetAttribute("BaseWalkSpeed", state.BaseWalkSpeed)
	player:SetAttribute("EffectiveWalkSpeed", state.EffectiveWalkSpeed)
	player:SetAttribute("MovementRevision", state.Revision)
end

function InfantryMovementService:_ownsCurrentCharacter(player, state)
	local humanoid = state.Humanoid
	return state.Character ~= nil
		and player.Character == state.Character
		and humanoid ~= nil
		and humanoid.Parent == state.Character
		and humanoid.Health > 0
		and humanoid.PlatformStand ~= true
		and player:GetAttribute("Downed") ~= true
		and humanoid.SeatPart == nil
end

function InfantryMovementService:_movementConditions(player, state)
	local humanoid = state.Humanoid
	local movementMagnitude = 0
	local forwardIntent = 0
	if humanoid then
		local moveDirection = humanoid.MoveDirection
		movementMagnitude = math.clamp(moveDirection.Magnitude, 0, 1)
		local root = state.Character and state.Character:FindFirstChild("HumanoidRootPart")
		if movementMagnitude > 0.001 and root and root:IsA("BasePart") then
			local moveHorizontal = Vector3.new(moveDirection.X, 0, moveDirection.Z)
			local look = root.CFrame.LookVector
			local lookHorizontal = Vector3.new(look.X, 0, look.Z)
			if moveHorizontal.Magnitude > 0.001 and lookHorizontal.Magnitude > 0.001 then
				forwardIntent = moveHorizontal.Unit:Dot(lookHorizontal.Unit)
			end
		end
	end
	return {
		RoundActive = self.GameState:GetAttribute("RoundPhase") == "Active",
		Infantry = humanoid ~= nil and humanoid.SeatPart == nil,
		Alive = humanoid ~= nil and humanoid.Health > 0 and humanoid.PlatformStand ~= true,
		Downed = player:GetAttribute("Downed") == true,
		Seated = humanoid ~= nil and humanoid.SeatPart ~= nil,
		Reloading = player:GetAttribute("Reloading") == true,
		MovementMagnitude = movementMagnitude,
		ForwardIntent = forwardIntent,
	}
end

function InfantryMovementService:_applyHumanoid(state, effectiveWalkSpeed)
	local humanoid = state.Humanoid
	if not humanoid or humanoid.Parent ~= state.Character or humanoid.PlatformStand then
		return
	end
	if not close(humanoid.WalkSpeed, effectiveWalkSpeed) then
		humanoid.WalkSpeed = effectiveWalkSpeed
	end
	if not close(humanoid.JumpPower, state.BaseJumpPower) then
		humanoid.JumpPower = state.BaseJumpPower
	end
end

function InfantryMovementService:_refresh(player, state)
	if not self:_ownsCurrentCharacter(player, state) then
		self:_publish(player, state, "WALK", 0, state.LastReason, false)
		return
	end
	local conditions = self:_movementConditions(player, state)
	local nextState = self.Spec.ResolveState(state.DesiredSprint, conditions)
	local effective = self.Spec.ResolveEffectiveWalkSpeed(state.BaseWalkSpeed, nextState)
	if not effective then
		state.DesiredSprint = false
		nextState = "WALK"
		effective = self.Config.Player.WalkSpeed
	end
	self:_applyHumanoid(state, effective)
	local reason = state.LastReason
	if nextState == "SPRINT" then
		reason = "SPRINT"
	elseif state.DesiredSprint then
		reason = "FORWARD"
	end
	self:_publish(player, state, nextState, effective, reason, false)
end

function InfantryMovementService:ApplyBaseProfile(player, character, humanoid, baseWalkSpeed, baseJumpPower)
	if player.Parent ~= Players
		or player.Character ~= character
		or not humanoid
		or humanoid.Parent ~= character
		or not self.Spec.IsFiniteNumber(baseWalkSpeed)
		or not self.Spec.ResolveEffectiveWalkSpeed(baseWalkSpeed, "WALK")
		or not self.Spec.IsFiniteNumber(baseJumpPower)
		or baseJumpPower < 0
		or baseJumpPower > 200
	then
		return false
	end
	local state = self:_state(player)
	local newCharacter = state.Character ~= character or state.Humanoid ~= humanoid
	if newCharacter then
		disconnectAll(state.CharacterConnections)
		state.Character = character
		state.Humanoid = humanoid
		table.insert(state.CharacterConnections, humanoid.Died:Connect(function()
			if state.Humanoid == humanoid then
				self:CancelSprint(player, "DEAD")
			end
		end))
		table.insert(state.CharacterConnections, humanoid.Seated:Connect(function(active)
			if active and state.Humanoid == humanoid then
				self:CancelSprint(player, "VEHICLE")
			end
		end))
	end
	state.BaseWalkSpeed = baseWalkSpeed
	state.BaseJumpPower = baseJumpPower
	state.DesiredSprint = false
	self:_applyHumanoid(state, baseWalkSpeed)
	self:_publish(player, state, "WALK", baseWalkSpeed, if newCharacter then "CHARACTER" else "LOADOUT", true)
	self:_refresh(player, state)
	return true
end

function InfantryMovementService:CancelSprint(player, reason)
	local state = self.States[player.UserId]
	if not state then
		return false
	end
	state.DesiredSprint = false
	local effective = if self:_ownsCurrentCharacter(player, state) then state.BaseWalkSpeed else 0
	if effective > 0 then
		self:_applyHumanoid(state, effective)
	end
	self:_publish(player, state, "WALK", effective, reason or "CANCELLED", true)
	return true
end

function InfantryMovementService:RestoreCanonicalWalk(player, reason)
	local state = self.States[player.UserId]
	if not state then
		return false
	end
	state.DesiredSprint = false
	self:_refresh(player, state)
	if self:_ownsCurrentCharacter(player, state) then
		self:_applyHumanoid(state, state.BaseWalkSpeed)
		self:_publish(player, state, "WALK", state.BaseWalkSpeed, reason or "RESTORED", true)
		return true
	end
	return false
end

function InfantryMovementService:_recordRequest(player, code)
	player:SetAttribute("MovementLastRequestCode", code)
	player:SetAttribute("MovementRequestRevision", (player:GetAttribute("MovementRequestRevision") or 0) + 1)
end

function InfantryMovementService:_request(player, desiredSprint)
	if typeof(desiredSprint) ~= "boolean" then
		self:_recordRequest(player, "INVALID_PAYLOAD")
		return
	end
	local state = self:_state(player)
	state.DesiredSprint = desiredSprint
	state.LastReason = if desiredSprint then "REQUEST" else "RELEASE"
	self:_recordRequest(player, if desiredSprint then "SPRINT_REQUESTED" else "WALK_REQUESTED")
	self:_refresh(player, state)
end

function InfantryMovementService:_setupPlayer(player)
	local state = self:_state(player)
	if state.Setup then
		return
	end
	state.Setup = true
	table.insert(state.Connections, player:GetAttributeChangedSignal("Downed"):Connect(function()
		if player:GetAttribute("Downed") == true then
			self:CancelSprint(player, "DOWNED")
		end
	end))
	table.insert(state.Connections, player:GetAttributeChangedSignal("Reloading"):Connect(function()
		if player:GetAttribute("Reloading") == true then
			self:CancelSprint(player, "RELOAD")
		end
	end))
	table.insert(state.Connections, player.CharacterRemoving:Connect(function(character)
		if state.Character == character then
			state.DesiredSprint = false
			disconnectAll(state.CharacterConnections)
			state.Character = nil
			state.Humanoid = nil
			self:_publish(player, state, "WALK", 0, "CHARACTER", true)
		end
	end))
end

function InfantryMovementService:CancelAll(reason)
	for _, player in Players:GetPlayers() do
		self:CancelSprint(player, reason)
	end
end

function InfantryMovementService:Start()
	if self.Started then
		return
	end
	self.Started = true
	assert(self.Spec == InfantryMovementSpec, "InfantryMovementService config mismatch")
	local remoteGuard = assert(self.RemoteGuard, "InfantryMovementService requires RemoteGuard")
	self.GameState:SetAttribute("MovementServiceReady", true)
	self.GameState:SetAttribute("MovementVersion", self.Spec.Version)
	self.GameState:SetAttribute("MovementSprintMultiplier", self.Spec.SprintMultiplier)
	self.GameState:SetAttribute("MovementMinimumForwardIntent", self.Spec.MinimumForwardIntent)
	self.Remotes.MovementStateRequest.OnServerEvent:Connect(function(player, desiredSprint)
		if not remoteGuard:Allow(player, "MovementStateRequest") then
			return
		end
		self:_request(player, desiredSprint)
	end)
	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local state = self.States[player.UserId]
		if state then
			disconnectAll(state.CharacterConnections)
			disconnectAll(state.Connections)
			self.States[player.UserId] = nil
		end
	end)
	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end
	self.GameState:GetAttributeChangedSignal("RoundPhase"):Connect(function()
		if self.GameState:GetAttribute("RoundPhase") ~= "Active" then
			self:CancelAll("ROUND")
		end
	end)
	RunService.Heartbeat:Connect(function(deltaTime)
		self.Accumulator += math.min(deltaTime, 0.25)
		if self.Accumulator < self.Spec.ValidationIntervalSeconds then
			return
		end
		self.Accumulator %= self.Spec.ValidationIntervalSeconds
		for _, player in Players:GetPlayers() do
			local state = self.States[player.UserId]
			if state then
				self:_refresh(player, state)
			end
		end
	end)
end

return InfantryMovementService
