--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = {}
CombatService.__index = CombatService

local activeStudioTestInstance = nil

local function isFiniteNumber(value)
	return typeof(value) == "number" and value == value and math.abs(value) < 1e7
end

local function isValidDirection(direction)
	return typeof(direction) == "Vector3"
		and isFiniteNumber(direction.X)
		and isFiniteNumber(direction.Y)
		and isFiniteNumber(direction.Z)
		and direction.Magnitude > 0.8
		and direction.Magnitude < 1.2
end

function CombatService.GetStudioTestInstance()
	return if RunService:IsStudio() then activeStudioTestInstance else nil
end

function CombatService.new(config, gameState, teamService, loadoutService, remotes)
	local self = setmetatable({}, CombatService)
	self.Config = config
	self.GameState = gameState
	self.TeamService = teamService
	self.LoadoutService = loadoutService
	self.Remotes = remotes
	self.PlayerState = {}
	self.SetupPlayers = {}
	self.VehicleService = nil
	self.EconomyService = nil
	self.SpotService = nil
	self.ReviveService = nil
	self.InfantryMovementService = nil
	self.LagCompensationService = nil
	self.MovementIntegrityService = nil
	self.DamageFeedbackService = nil
	self.RemoteGuard = nil
	if RunService:IsStudio() then
		activeStudioTestInstance = self
	end
	return self
end

function CombatService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function CombatService:SetEconomyService(economyService)
	self.EconomyService = economyService
end

function CombatService:SetVehicleService(vehicleService)
	self.VehicleService = vehicleService
end

function CombatService:SetSpotService(spotService)
	self.SpotService = spotService
end

function CombatService:SetReviveService(reviveService)
	self.ReviveService = reviveService
end

function CombatService:SetInfantryMovementService(infantryMovementService)
	self.InfantryMovementService = infantryMovementService
end

function CombatService:SetLagCompensationService(lagCompensationService)
	self.LagCompensationService = lagCompensationService
end

function CombatService:SetMovementIntegrityService(movementIntegrityService)
	self.MovementIntegrityService = movementIntegrityService
end

function CombatService:SetDamageFeedbackService(damageFeedbackService)
	self.DamageFeedbackService = damageFeedbackService
end

function CombatService:_getState(player)
	local state = self.PlayerState[player.UserId]
	if not state then
		state = {
			LastShotAt = 0,
			ReloadSerial = 0,
			InitializedCharacter = nil,
			LastRequestSequence = 0,
			ShotRequestAcceptedCount = 0,
			ShotRequestRejectedCount = 0,
			ShotRequestRevision = 0,
			ShotRequestCode = "INITIAL",
			ShotRequestAgeSeconds = 0,
			NetworkAcceptanceSuite = self.Config.NetworkAcceptance.CreateSuite(),
			NetworkAcceptanceCapture = nil,
			NetworkAcceptanceLastResult = nil,
			NetworkAcceptanceRevision = 0,
			NetworkAcceptanceBeginCode = "INITIAL",
			NetworkAcceptanceGameplayLastCode = "NONE",
		}
		self.PlayerState[player.UserId] = state
	end
	return state
end

function CombatService:_publishNetworkAcceptance(player, state)
	local spec = self.Config.NetworkAcceptance
	local suiteResult = spec.EvaluateSuite(state.NetworkAcceptanceSuite)
	local capture = state.NetworkAcceptanceCapture
	local scenarioResult = if capture
		then spec.EvaluateCapture(capture)
		else state.NetworkAcceptanceLastResult

	player:SetAttribute("NetworkAcceptanceVersion", spec.Version)
	player:SetAttribute("NetworkAcceptanceReady", suiteResult.Ready)
	player:SetAttribute("NetworkAcceptancePassed", suiteResult.Passed)
	player:SetAttribute("NetworkAcceptanceCode", suiteResult.Code)
	player:SetAttribute("NetworkAcceptanceCompletedScenarios", suiteResult.CompletedScenarios)
	player:SetAttribute("NetworkAcceptanceRequiredScenarios", suiteResult.RequiredScenarios)
	player:SetAttribute("NetworkAcceptancePendingScenario", suiteResult.PendingScenarioId)
	player:SetAttribute("NetworkAcceptanceActive", capture ~= nil and capture.Active == true)
	player:SetAttribute("NetworkAcceptanceScenario", if scenarioResult then scenarioResult.ScenarioId else "")
	player:SetAttribute("NetworkAcceptanceScenarioReady", if scenarioResult then scenarioResult.Ready else false)
	player:SetAttribute("NetworkAcceptanceScenarioPassed", if scenarioResult then scenarioResult.Passed else false)
	player:SetAttribute("NetworkAcceptanceScenarioCode", if scenarioResult then scenarioResult.Code else "INACTIVE")
	player:SetAttribute("NetworkAcceptanceExpectedCount", if scenarioResult then scenarioResult.ExpectedCount else 0)
	player:SetAttribute("NetworkAcceptanceObservedCount", if scenarioResult then scenarioResult.ObservedCount else 0)
	player:SetAttribute("NetworkAcceptanceReceivedCount", if scenarioResult then scenarioResult.ReceivedCount else 0)
	player:SetAttribute("NetworkAcceptanceAcceptedCount", if scenarioResult then scenarioResult.AcceptedCount else 0)
	player:SetAttribute("NetworkAcceptanceRejectedCount", if scenarioResult then scenarioResult.RejectedCount else 0)
	player:SetAttribute("NetworkAcceptanceInTargetCount", if scenarioResult then scenarioResult.InTargetCount else 0)
	player:SetAttribute("NetworkAcceptanceSequenceGapCount", if scenarioResult then scenarioResult.SequenceGapCount else 0)
	player:SetAttribute(
		"NetworkAcceptanceSequenceViolationCount",
		if scenarioResult then scenarioResult.SequenceViolationCount else 0
	)
	player:SetAttribute("NetworkAcceptanceAcceptancePercent", if scenarioResult then scenarioResult.AcceptancePercent else 0)
	player:SetAttribute("NetworkAcceptanceInTargetPercent", if scenarioResult then scenarioResult.InTargetPercent else 0)
	player:SetAttribute("NetworkAcceptanceAverageAgeMs", if scenarioResult then scenarioResult.AverageAgeMs else 0)
	player:SetAttribute("NetworkAcceptanceP95AgeMs", if scenarioResult then scenarioResult.P95AgeMs else 0)
	player:SetAttribute("NetworkAcceptanceMaximumAgeMs", if scenarioResult then scenarioResult.MaximumAgeMs else 0)
	player:SetAttribute("NetworkAcceptancePacketLossPercent", if scenarioResult then scenarioResult.PacketLossPercent else 0)
	player:SetAttribute("NetworkAcceptanceContextLoadoutId", if scenarioResult then scenarioResult.ContextLoadoutId else "")
	player:SetAttribute("NetworkAcceptanceContextStartAmmo", if scenarioResult then scenarioResult.ContextStartAmmo else 0)
	player:SetAttribute(
		"NetworkAcceptanceContextMagazineSize",
		if scenarioResult then scenarioResult.ContextMagazineSize else 0
	)
	player:SetAttribute(
		"NetworkAcceptanceContextFireIntervalMs",
		if scenarioResult then scenarioResult.ContextFireIntervalMs else 0
	)
	player:SetAttribute(
		"NetworkAcceptanceGameplayObservedCount",
		if scenarioResult then scenarioResult.GameplayObservedCount else 0
	)
	player:SetAttribute(
		"NetworkAcceptanceGameplayAppliedCount",
		if scenarioResult then scenarioResult.GameplayAppliedCount else 0
	)
	player:SetAttribute(
		"NetworkAcceptanceGameplayRejectedCount",
		if scenarioResult then scenarioResult.GameplayRejectedCount else 0
	)
	player:SetAttribute(
		"NetworkAcceptanceGameplayMissingCount",
		if scenarioResult then scenarioResult.GameplayMissingCount else 0
	)
	player:SetAttribute(
		"NetworkAcceptanceGameplayViolationCount",
		if scenarioResult then scenarioResult.GameplayViolationCount else 0
	)
	player:SetAttribute(
		"NetworkAcceptanceGameplayApplicationPercent",
		if scenarioResult then scenarioResult.GameplayApplicationPercent else 0
	)
	player:SetAttribute("NetworkAcceptanceBeginCode", state.NetworkAcceptanceBeginCode)
	player:SetAttribute("NetworkAcceptanceGameplayLastCode", state.NetworkAcceptanceGameplayLastCode)
	player:SetAttribute("NetworkAcceptanceRevision", state.NetworkAcceptanceRevision)
end

function CombatService:_publishNetworkAcceptanceGameState(player, state, scenarioId)
	local suiteResult = self.Config.NetworkAcceptance.EvaluateSuite(state.NetworkAcceptanceSuite)
	self.GameState:SetAttribute("NetworkAcceptanceReady", suiteResult.Ready)
	self.GameState:SetAttribute("NetworkAcceptancePassed", suiteResult.Passed)
	self.GameState:SetAttribute("NetworkAcceptanceCode", suiteResult.Code)
	self.GameState:SetAttribute("NetworkAcceptanceLastUserId", player.UserId)
	self.GameState:SetAttribute("NetworkAcceptanceLastScenario", scenarioId)
	self.GameState:SetAttribute(
		"NetworkAcceptanceRevision",
		(tonumber(self.GameState:GetAttribute("NetworkAcceptanceRevision")) or 0) + 1
	)
end

function CombatService:_publishShotRequest(player, state)
	local spec = self.Config.InfantryShotRequest
	player:SetAttribute("ShotRequestReady", true)
	player:SetAttribute("ShotRequestVersion", spec.Version)
	player:SetAttribute("ShotRequestSequence", state.LastRequestSequence)
	player:SetAttribute("ShotRequestAgeMs", math.round(state.ShotRequestAgeSeconds * 1000))
	player:SetAttribute("ShotRequestCode", state.ShotRequestCode)
	player:SetAttribute("ShotRequestAcceptedCount", state.ShotRequestAcceptedCount)
	player:SetAttribute("ShotRequestRejectedCount", state.ShotRequestRejectedCount)
	player:SetAttribute("ShotRequestRevision", state.ShotRequestRevision)
	self:_publishNetworkAcceptance(player, state)
end

function CombatService:_recordShotRequest(player, state, code, ageSeconds, accepted, requestSequence)
	state.ShotRequestCode = code
	state.ShotRequestAgeSeconds = ageSeconds
	state.ShotRequestRevision += 1
	if accepted then
		state.ShotRequestAcceptedCount += 1
	else
		state.ShotRequestRejectedCount += 1
	end
	local capture = state.NetworkAcceptanceCapture
	if capture and capture.Active == true then
		self.Config.NetworkAcceptance.Record(capture, requestSequence, ageSeconds, code, accepted)
		state.NetworkAcceptanceRevision += 1
		self:_publishNetworkAcceptanceGameState(player, state, capture.ScenarioId)
	end
	self:_publishShotRequest(player, state)

	local totalAttribute = if accepted then "ShotRequestAcceptedTotal" else "ShotRequestRejectedTotal"
	self.GameState:SetAttribute(totalAttribute, (tonumber(self.GameState:GetAttribute(totalAttribute)) or 0) + 1)
	self.GameState:SetAttribute("ShotRequestLastUserId", player.UserId)
	self.GameState:SetAttribute("ShotRequestLastCode", code)
	self.GameState:SetAttribute("ShotRequestRevision", (tonumber(self.GameState:GetAttribute("ShotRequestRevision")) or 0) + 1)
end

function CombatService:_recordNetworkGameplay(player, state, requestSequence, applied, outcomeCode)
	local capture = state.NetworkAcceptanceCapture
	if not capture or capture.Active ~= true then
		return false
	end
	local activeLoadout = self:_activeLoadout(player)
	if not activeLoadout or activeLoadout.Id ~= capture.Context.LoadoutId then
		applied = false
		outcomeCode = "CONTEXT_CHANGED"
	end
	local recorded = self.Config.NetworkAcceptance.RecordGameplay(
		capture,
		requestSequence,
		applied,
		outcomeCode
	)
	state.NetworkAcceptanceGameplayLastCode = outcomeCode
	state.NetworkAcceptanceRevision += 1
	self:_publishNetworkAcceptanceGameState(player, state, capture.ScenarioId)
	self:_publishNetworkAcceptance(player, state)
	return recorded
end

function CombatService:_validateShotRequest(player, request)
	local state = self:_getState(player)
	local spec = self.Config.InfantryShotRequest
	if typeof(request) ~= "table" then
		self:_recordShotRequest(player, state, spec.Codes.MALFORMED, 0, false, nil)
		return nil
	end

	local decision = spec.Evaluate(
		request.Version,
		request.Sequence,
		request.ClientServerTime,
		Workspace:GetServerTimeNow(),
		state.LastRequestSequence
	)
	state.LastRequestSequence = decision.NextSequence
	if not decision.Accepted then
		self:_recordShotRequest(player, state, decision.Code, decision.AgeSeconds, false, request.Sequence)
		return nil
	end
	if not isValidDirection(request.Direction) then
		self:_recordShotRequest(player, state, spec.Codes.DIRECTION, decision.AgeSeconds, false, request.Sequence)
		return nil
	end
	self:_recordShotRequest(player, state, spec.Codes.ACCEPTED, decision.AgeSeconds, true, request.Sequence)
	return request.Direction, {
		Sequence = request.Sequence,
		AgeSeconds = decision.AgeSeconds,
	}
end

function CombatService:ResetNetworkAcceptance(player)
	if not RunService:IsStudio() or not player or player.Parent ~= Players then
		return false
	end
	local state = self:_getState(player)
	state.NetworkAcceptanceSuite = self.Config.NetworkAcceptance.CreateSuite()
	state.NetworkAcceptanceCapture = nil
	state.NetworkAcceptanceLastResult = nil
	state.NetworkAcceptanceBeginCode = "RESET"
	state.NetworkAcceptanceGameplayLastCode = "NONE"
	state.NetworkAcceptanceRevision += 1
	self:_publishNetworkAcceptance(player, state)
	self:_publishNetworkAcceptanceGameState(player, state, "")
	return true
end

function CombatService:BeginNetworkAcceptanceScenario(player, scenarioId, expectedCount, packetLossPercent)
	if not RunService:IsStudio() or not player or player.Parent ~= Players then
		return false
	end
	local state = self:_getState(player)
	local function reject(code)
		state.NetworkAcceptanceBeginCode = code
		state.NetworkAcceptanceRevision += 1
		self:_publishNetworkAcceptance(player, state)
		self:_publishNetworkAcceptanceGameState(player, state, tostring(scenarioId or ""))
		return false
	end
	if state.NetworkAcceptanceCapture and state.NetworkAcceptanceCapture.Active == true then
		return reject("CAPTURE_ACTIVE")
	end
	if typeof(expectedCount) ~= "number" then
		return reject("INVALID_REQUEST")
	end
	local humanoid = self:_getAliveHumanoid(player)
	if not humanoid then
		return reject("INFANTRY_NOT_READY")
	end
	if self:_isDrivingVehicle(humanoid) then
		return reject("VEHICLE_ACTIVE")
	end
	if player:GetAttribute("Reloading") == true then
		return reject("RELOADING")
	end
	local loadout = self:_activeLoadout(player)
	local weapon = loadout and loadout.Weapon
	local ammo = player:GetAttribute("Ammo")
	if not loadout or not weapon or typeof(ammo) ~= "number" or ammo < expectedCount then
		return reject("AMMO_CONTEXT_INVALID")
	end
	if os.clock() - state.LastShotAt < weapon.FireInterval then
		return reject("FIRE_COOLDOWN")
	end
	local capture = self.Config.NetworkAcceptance.CreateCapture(
		scenarioId,
		state.LastRequestSequence,
		expectedCount,
		packetLossPercent,
		{
			LoadoutId = loadout.Id,
			StartAmmo = ammo,
			MagazineSize = weapon.MagazineSize,
			FireIntervalSeconds = weapon.FireInterval,
			RoundPhase = self.GameState:GetAttribute("RoundPhase"),
			InfantryReady = true,
		}
	)
	if not capture then
		return reject("SPEC_REJECTED")
	end
	state.NetworkAcceptanceCapture = capture
	state.NetworkAcceptanceLastResult = nil
	state.NetworkAcceptanceBeginCode = "STARTED"
	state.NetworkAcceptanceGameplayLastCode = "NONE"
	state.NetworkAcceptanceRevision += 1
	self:_publishNetworkAcceptance(player, state)
	self:_publishNetworkAcceptanceGameState(player, state, capture.ScenarioId)
	return true
end

function CombatService:FinalizeNetworkAcceptanceScenario(player)
	if not RunService:IsStudio() or not player or player.Parent ~= Players then
		return nil
	end
	local state = self:_getState(player)
	local capture = state.NetworkAcceptanceCapture
	if not capture or capture.Active ~= true then
		return nil
	end
	local result = self.Config.NetworkAcceptance.FinalizeCapture(capture)
	self.Config.NetworkAcceptance.ApplyResult(state.NetworkAcceptanceSuite, result)
	state.NetworkAcceptanceCapture = nil
	state.NetworkAcceptanceLastResult = result
	state.NetworkAcceptanceRevision += 1
	self:_publishNetworkAcceptance(player, state)
	self:_publishNetworkAcceptanceGameState(player, state, result.ScenarioId)
	return result
end

function CombatService:GetNetworkAcceptanceSnapshot(player)
	local state = player and self.PlayerState[player.UserId]
	if not state then
		return nil
	end
	return {
		Suite = self.Config.NetworkAcceptance.EvaluateSuite(state.NetworkAcceptanceSuite),
		Scenario = if state.NetworkAcceptanceCapture
			then self.Config.NetworkAcceptance.EvaluateCapture(state.NetworkAcceptanceCapture)
			else state.NetworkAcceptanceLastResult,
		Revision = state.NetworkAcceptanceRevision,
	}
end

function CombatService:_activeLoadout(player)
	return self.LoadoutService:GetActiveLoadout(player)
end

function CombatService:_resetAmmo(player, character)
	local loadout = nil
	if character then
		local committedLoadout, spawnSerial = self.LoadoutService:CommitForCharacter(player, character)
		if not committedLoadout or not self.LoadoutService:IsCurrentCharacter(player, character, spawnSerial) then
			return false
		end
		loadout = committedLoadout
	else
		loadout = self.LoadoutService:GetActiveLoadout(player)
	end
	local state = self:_getState(player)
	state.ReloadSerial += 1
	state.LastShotAt = 0
	local weapon = loadout.Weapon
	player:SetAttribute("Ammo", weapon.MagazineSize)
	player:SetAttribute("MaxAmmo", weapon.MagazineSize)
	player:SetAttribute("ReserveAmmo", weapon.StartingReserveAmmo)
	player:SetAttribute("MaxReserveAmmo", weapon.MaxReserveAmmo)
	player:SetAttribute("AmmoLoadoutId", loadout.Id)
	player:SetAttribute("Reloading", false)
	player:SetAttribute("LastDamageAt", 0)
	return true
end

function CombatService:_getAliveHumanoid(player, actionId)
	if not self.MovementIntegrityService then
		return nil, nil
	end
	local poseAllowed = if actionId
		then self.MovementIntegrityService:ValidateGameplayAction(player, actionId)
		else self.MovementIntegrityService:ValidateGameplayPose(player)
	if not poseAllowed then
		return nil, nil
	end
	local character = player.Character
	if not character then
		return nil, nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	if not humanoid
		or not self.Config.CombatIntegrity.CanAct(
			self.GameState:GetAttribute("RoundPhase"),
			humanoid.Health,
			player:GetAttribute("Downed")
		)
		or not head
		or not head:IsA("BasePart")
	then
		return nil, nil
	end

	return humanoid, head
end

function CombatService:_isDrivingVehicle(humanoid)
	local seat = humanoid.SeatPart
	return seat ~= nil and seat:GetAttribute("VehicleId") ~= nil
end

function CombatService:_publishDamageFeedback(
	attacker,
	targetPlayer,
	targetHumanoid,
	healthBefore,
	sourceId,
	sourcePosition
)
	if self.DamageFeedbackService and targetHumanoid.Health < healthBefore then
		self.DamageFeedbackService:Publish(
			attacker,
			targetPlayer,
			healthBefore,
			targetHumanoid.Health,
			sourcePosition,
			sourceId
		)
	end
end

function CombatService:DamagePlayer(attacker, targetHumanoid, damage, sourceId, sourcePosition)
	if not self.Config.CombatIntegrity.IsActiveRound(self.GameState:GetAttribute("RoundPhase")) then
		return false, false
	end
	local targetCharacter = targetHumanoid.Parent
	if not targetCharacter or not targetCharacter:IsA("Model") then
		return false, false
	end

	local targetPlayer = Players:GetPlayerFromCharacter(targetCharacter)
	if not targetPlayer or targetPlayer == attacker or targetPlayer.Character ~= targetCharacter then
		return false, false
	end

	local attackerTeamId = self.TeamService:GetTeamId(attacker)
	local targetTeamId = self.TeamService:GetTeamId(targetPlayer)
	if not attackerTeamId or not targetTeamId or attackerTeamId == targetTeamId then
		return false, false
	end

	local healthBefore = targetHumanoid.Health
	if healthBefore <= 0 or not isFiniteNumber(damage) or damage <= 0 then
		return false, false
	end

	if targetPlayer:GetAttribute("Downed") == true and self.ReviveService then
		local finished = self.ReviveService:FinishDowned(targetPlayer, attacker, sourceId)
		if finished then
			self:_publishDamageFeedback(
				attacker,
				targetPlayer,
				targetHumanoid,
				healthBefore,
				sourceId,
				sourcePosition
			)
		end
		return finished, finished
	end
	if damage >= healthBefore and self.ReviveService and self.ReviveService:TryInterceptLethal(attacker, targetPlayer, targetHumanoid, damage, sourceId) then
		targetPlayer:SetAttribute("LastDamageAt", os.clock())
		self:_publishDamageFeedback(
			attacker,
			targetPlayer,
			targetHumanoid,
			healthBefore,
			sourceId,
			sourcePosition
		)
		if self.EconomyService then
			self.EconomyService:RecordDamageActivity(attacker, healthBefore, targetPlayer)
		end
		return true, false
	end
	targetHumanoid:TakeDamage(damage)
	local dealtDamage = targetHumanoid.Health < healthBefore
	if dealtDamage then
		targetPlayer:SetAttribute("LastDamageAt", os.clock())
		self:_publishDamageFeedback(
			attacker,
			targetPlayer,
			targetHumanoid,
			healthBefore,
			sourceId,
			sourcePosition
		)
		if self.EconomyService then
			self.EconomyService:RecordDamageActivity(attacker, healthBefore - targetHumanoid.Health, targetPlayer)
		end
	end
	local killed = dealtDamage and targetHumanoid.Health <= 0
	if killed then
		if self.EconomyService then
			local _, rewardEligible = self.EconomyService:RecordElimination(
				attacker,
				targetPlayer,
				targetCharacter,
				sourceId
			)
			if self.SpotService then
				self.SpotService:RecordPlayerEliminated(attacker, targetPlayer, rewardEligible)
			end
		elseif self.SpotService then
			self.SpotService:RecordPlayerEliminated(attacker, targetPlayer, true)
		end
	end
	return dealtDamage, killed
end

function CombatService:_damageHumanoid(attacker, targetHumanoid, hitPart, weapon, sourceId, hitDistance)
	local damage, damageMultiplier = self.Config.InfantryDamageFalloff.ResolveDamage(
		sourceId,
		weapon.Damage,
		weapon.HeadshotMultiplier,
		hitPart.Name == "Head",
		hitDistance
	)
	if not damage or not damageMultiplier then
		return false, false, 0, 0
	end
	local hitConfirmed, killed = self:DamagePlayer(attacker, targetHumanoid, damage, sourceId)
	return hitConfirmed, killed, damage, damageMultiplier
end

function CombatService:_publishDamageFalloff(player, loadoutId, distance, multiplier, resolvedDamage, targetKind)
	player:SetAttribute("DamageFalloffVersion", self.Config.InfantryDamageFalloff.Version)
	player:SetAttribute("LastRifleFalloffLoadoutId", loadoutId)
	player:SetAttribute("LastRifleHitDistance", distance)
	player:SetAttribute("LastRifleDamageMultiplier", multiplier)
	player:SetAttribute("LastRifleResolvedDamage", resolvedDamage)
	player:SetAttribute("LastRifleTargetKind", targetKind)
	player:SetAttribute(
		"DamageFalloffRevision",
		(tonumber(player:GetAttribute("DamageFalloffRevision")) or 0) + 1
	)
end

function CombatService:_fireWeapon(player, direction, requestContext)
	if not isValidDirection(direction) then
		return false, "DIRECTION"
	end

	local humanoid, head = self:_getAliveHumanoid(player, "FIRE_WEAPON")
	if not humanoid or not head or self:_isDrivingVehicle(humanoid) then
		return false, "ACTION_OR_POSE"
	end

	local state = self:_getState(player)
	local loadout = self:_activeLoadout(player)
	local weapon = loadout.Weapon
	local now = os.clock()
	if now - state.LastShotAt < weapon.FireInterval then
		return false, "FIRE_INTERVAL"
	end
	if player:GetAttribute("Reloading") == true then
		return false, "RELOADING"
	end

	local ammo = player:GetAttribute("Ammo")
	if typeof(ammo) ~= "number" or ammo <= 0 then
		return false, "NO_AMMO"
	end

	local movementService = assert(self.InfantryMovementService, "CombatService requires InfantryMovementService")
	movementService:CancelSprint(player, "FIRE")
	state.LastShotAt = now
	player:SetAttribute("Ammo", ammo - 1)

	local unitDirection = direction.Unit
	local rayOrigin = head.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	params.IgnoreWater = true

	local result = Workspace:Raycast(rayOrigin, unitDirection * weapon.Range, params)
	local hitPosition = rayOrigin + unitDirection * weapon.Range
	local obstructionDistance = nil
	if result then
		obstructionDistance = (result.Position - rayOrigin).Magnitude
	end
	local origin = rayOrigin + unitDirection * self.Config.CombatIntegrity.SafeLaunchDistance(
		self.Config.CombatIntegrity.RifleVisualOffset,
		obstructionDistance
	)
	local hitConfirmed = false
	local killed = false
	local targetHumanoid = nil
	local currentHitUserId = 0
	local targetKind = if result then "WORLD" else "MISS"
	if result then
		local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
		targetHumanoid = hitModel and hitModel:FindFirstChildOfClass("Humanoid")
		local targetPlayer = hitModel and Players:GetPlayerFromCharacter(hitModel)
		currentHitUserId = if targetPlayer then targetPlayer.UserId else 0
	end
	local lagCompensationService = assert(self.LagCompensationService, "CombatService requires LagCompensationService")
	local observationOk, observationFailure = pcall(function()
		lagCompensationService:ObserveInfantryShot(
			player,
			rayOrigin,
			unitDirection,
			weapon.Range,
			requestContext,
			currentHitUserId
		)
	end)
	if not observationOk then
		pcall(warn, string.format("[CombatService] lag shadow bypassed after error: %s", tostring(observationFailure)))
	end

	if result then
		hitPosition = result.Position
	end

	local hitDistance = obstructionDistance or weapon.Range
	local damageMultiplier = self.Config.InfantryDamageFalloff.ResolveMultiplier(loadout.Id, hitDistance)
	local resolvedDamage = 0
	if result and damageMultiplier then
		if targetHumanoid then
			targetKind = "PLAYER"
			hitConfirmed, killed, resolvedDamage, damageMultiplier = self:_damageHumanoid(
				player,
				targetHumanoid,
				result.Instance,
				weapon,
				loadout.Id,
				hitDistance
			)
		elseif self.VehicleService then
			local attackerTeamId = self.TeamService:GetTeamId(player)
			if attackerTeamId then
				local vehicleDamage = weapon.Damage * weapon.VehicleDamageMultiplier * damageMultiplier
				hitConfirmed, killed = self.VehicleService:DamageFromPart(
					result.Instance,
					vehicleDamage,
					attackerTeamId,
					player,
					loadout.Id
				)
				if hitConfirmed then
					targetKind = "VEHICLE"
					resolvedDamage = vehicleDamage
				end
			end
		end
	end
	self:_publishDamageFalloff(
		player,
		loadout.Id,
		hitDistance,
		damageMultiplier or 0,
		resolvedDamage,
		targetKind
	)

	local teamId = self.TeamService:GetTeamId(player) or 0
	self.Remotes.ShotFX:FireAllClients(origin, hitPosition, teamId, loadout.Id, player.UserId)
	if hitConfirmed then
		self.Remotes.HitConfirm:FireClient(player, killed)
	end
	return true, "APPLIED"
end

function CombatService:_reloadWeapon(player)
	local humanoid = self:_getAliveHumanoid(player, "RELOAD_WEAPON")
	if not humanoid or self:_isDrivingVehicle(humanoid) then
		return
	end

	local loadout = self:_activeLoadout(player)
	local weapon = loadout.Weapon
	local ammo = player:GetAttribute("Ammo")
	if typeof(ammo) ~= "number" or ammo >= weapon.MagazineSize then
		return
	end
	local reserveAmmo = player:GetAttribute("ReserveAmmo")
	if typeof(reserveAmmo) ~= "number" or reserveAmmo <= 0 then
		return
	end
	if player:GetAttribute("Reloading") == true then
		return
	end

	local state = self:_getState(player)
	state.ReloadSerial += 1
	local reloadSerial = state.ReloadSerial
	local reloadCharacter = player.Character
	local reloadSpawnSerial = self.LoadoutService:GetSpawnSerial(player)
	local movementService = assert(self.InfantryMovementService, "CombatService requires InfantryMovementService")
	movementService:CancelSprint(player, "RELOAD")
	player:SetAttribute("Reloading", true)

	task.delay(weapon.ReloadSeconds, function()
		if not player.Parent then
			return
		end
		local currentState = self:_getState(player)
		if currentState.ReloadSerial ~= reloadSerial
			or not reloadCharacter
			or not self.LoadoutService:IsCurrentCharacter(player, reloadCharacter, reloadSpawnSerial)
		then
			return
		end
		local aliveHumanoid = self:_getAliveHumanoid(player)
		if aliveHumanoid then
			local currentAmmo = player:GetAttribute("Ammo") or 0
			local currentReserve = player:GetAttribute("ReserveAmmo") or 0
			local needed = math.max(0, weapon.MagazineSize - currentAmmo)
			local loaded = math.min(needed, currentReserve)
			player:SetAttribute("Ammo", currentAmmo + loaded)
			player:SetAttribute("ReserveAmmo", currentReserve - loaded)
		end
		player:SetAttribute("Reloading", false)
	end)
end

function CombatService:ResupplyPlayer(player, amount)
	local resolvedAmount = amount
	if resolvedAmount == nil then
		resolvedAmount = self:_activeLoadout(player).Weapon.ReserveAmmoPerSupplyPulse
	end
	if typeof(resolvedAmount) ~= "number" or resolvedAmount <= 0 then
		return 0
	end
	local reserveAmmo = player:GetAttribute("ReserveAmmo")
	local maxReserveAmmo = player:GetAttribute("MaxReserveAmmo")
	if typeof(reserveAmmo) ~= "number" or typeof(maxReserveAmmo) ~= "number" then
		return 0
	end
	local nextReserve = math.min(maxReserveAmmo, reserveAmmo + math.floor(resolvedAmount + 0.5))
	player:SetAttribute("ReserveAmmo", nextReserve)
	return nextReserve - reserveAmmo
end

function CombatService:SupplyPlayer(player, healthAmount, ammoAmount, allowHealing)
	if not player or player.Parent ~= Players then
		return 0, 0
	end
	local humanoid = self:_getAliveHumanoid(player)
	if not humanoid or self:_isDrivingVehicle(humanoid) then
		return 0, 0
	end
	local healthRestored = 0
	if allowHealing == true and typeof(healthAmount) == "number" and healthAmount > 0 then
		local healthBefore = humanoid.Health
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + healthAmount)
		healthRestored = humanoid.Health - healthBefore
	end
	local ammoRestored = self:ResupplyPlayer(player, ammoAmount)
	return healthRestored, ammoRestored
end

function CombatService:_trackCharacterDamage(player, character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		local candidate = character:WaitForChild("Humanoid", 8)
		if not candidate or not candidate:IsA("Humanoid") then
			return
		end
		humanoid = candidate
	end
	if player.Character ~= character then
		return
	end
	local lastHealth = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if player.Character == character and health < lastHealth then
			player:SetAttribute("LastDamageAt", os.clock())
		end
		lastHealth = health
	end)
end

function CombatService:_initializeCharacter(player, character)
	if player.Character ~= character then
		return
	end
	local state = self:_getState(player)
	if state.InitializedCharacter == character then
		return
	end
	state.InitializedCharacter = character
	if not self:_resetAmmo(player, character) then
		if state.InitializedCharacter == character then
			state.InitializedCharacter = nil
		end
		return
	end
	self:_trackCharacterDamage(player, character)
end

function CombatService:InitializeCommittedCharacter(player, character)
	self:_initializeCharacter(player, character)
end

function CombatService:_setupPlayer(player)
	if self.SetupPlayers[player.UserId] then
		return
	end
	self.SetupPlayers[player.UserId] = true
	local state = self:_getState(player)
	player:SetAttribute("DamageFalloffVersion", self.Config.InfantryDamageFalloff.Version)
	player:SetAttribute("LastRifleFalloffLoadoutId", "")
	player:SetAttribute("LastRifleHitDistance", 0)
	player:SetAttribute("LastRifleDamageMultiplier", 0)
	player:SetAttribute("LastRifleResolvedDamage", 0)
	player:SetAttribute("LastRifleTargetKind", "NONE")
	player:SetAttribute("DamageFalloffRevision", 0)
	self:_publishShotRequest(player, state)
	player.CharacterAdded:Connect(function(character)
		task.defer(function()
			if player.Parent and player.Character == character then
				self:_initializeCharacter(player, character)
			end
		end)
	end)
	local currentCharacter = player.Character
	if currentCharacter then
		self:_initializeCharacter(player, currentCharacter)
	else
		self:_resetAmmo(player, nil)
	end
end

function CombatService:ResetPlayers()
	if self.LagCompensationService then
		self.LagCompensationService:ResetRound()
	end
	if self.ReviveService then
		self.ReviveService:ResetPlayers()
	end
	for _, player in Players:GetPlayers() do
		local state = self:_getState(player)
		state.ReloadSerial += 1
		state.LastShotAt = 0
		player:SetAttribute("Reloading", false)
		player:SetAttribute("LastDamageAt", 0)
	end
end

function CombatService:Start()
	assert(self.InfantryMovementService, "CombatService requires InfantryMovementService")
	assert(self.LagCompensationService, "CombatService requires LagCompensationService")
	assert(self.MovementIntegrityService, "CombatService requires MovementIntegrityService")
	local remoteGuard = assert(self.RemoteGuard, "CombatService requires RemoteGuard")
	local requestSpec = self.Config.InfantryShotRequest
	local networkAcceptanceSpec = self.Config.NetworkAcceptance
	local damageFalloffSpec = self.Config.InfantryDamageFalloff
	local damageFalloffValid, damageFalloffCode = damageFalloffSpec.ValidateCatalog(self.Config.Loadouts)
	assert(damageFalloffValid, "Infantry damage falloff rejected: " .. damageFalloffCode)
	self.GameState:SetAttribute("DamageFalloffReady", true)
	self.GameState:SetAttribute("DamageFalloffVersion", damageFalloffSpec.Version)
	self.GameState:SetAttribute("DamageFalloffCurve", damageFalloffSpec.Curve)
	self.GameState:SetAttribute("DamageFalloffProfileCount", #damageFalloffSpec.ProfileOrder)
	self.GameState:SetAttribute("ShotRequestReady", true)
	self.GameState:SetAttribute("ShotRequestVersion", requestSpec.Version)
	self.GameState:SetAttribute("ShotRequestMaximumAgeMs", requestSpec.MaximumAgeSeconds * 1000)
	self.GameState:SetAttribute("ShotRequestMaximumFutureMs", requestSpec.MaximumFutureLeadSeconds * 1000)
	self.GameState:SetAttribute("ShotRequestAcceptedTotal", 0)
	self.GameState:SetAttribute("ShotRequestRejectedTotal", 0)
	self.GameState:SetAttribute("ShotRequestLastUserId", 0)
	self.GameState:SetAttribute("ShotRequestLastCode", requestSpec.Codes.INITIAL)
	self.GameState:SetAttribute("ShotRequestRevision", 0)
	self.GameState:SetAttribute("NetworkAcceptanceServiceReady", true)
	self.GameState:SetAttribute("NetworkAcceptanceVersion", networkAcceptanceSpec.Version)
	self.GameState:SetAttribute("NetworkAcceptanceReady", false)
	self.GameState:SetAttribute("NetworkAcceptancePassed", false)
	self.GameState:SetAttribute("NetworkAcceptanceCode", "SCENARIO_PENDING")
	self.GameState:SetAttribute("NetworkAcceptanceLastUserId", 0)
	self.GameState:SetAttribute("NetworkAcceptanceLastScenario", "")
	self.GameState:SetAttribute("NetworkAcceptanceRevision", 0)
	self.Remotes.FireWeapon.OnServerEvent:Connect(function(player, request)
		if not remoteGuard:Allow(player, "FireWeapon") then
			return
		end
		local direction, requestContext = self:_validateShotRequest(player, request)
		if not direction then
			return
		end
		local applied, outcomeCode = self:_fireWeapon(player, direction, requestContext)
		if RunService:IsStudio() then
			player:SetAttribute("StudioLastFireApplied", applied)
			player:SetAttribute("StudioLastFireOutcomeCode", outcomeCode)
			player:SetAttribute(
				"StudioLastFireOutcomeRevision",
				(tonumber(player:GetAttribute("StudioLastFireOutcomeRevision")) or 0) + 1
			)
		end
		self:_recordNetworkGameplay(
			player,
			self:_getState(player),
			requestContext.Sequence,
			applied,
			outcomeCode
		)
	end)

	self.Remotes.ReloadWeapon.OnServerEvent:Connect(function(player)
		if not remoteGuard:Allow(player, "ReloadWeapon") then
			return
		end
		self:_reloadWeapon(player)
	end)

	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		self.PlayerState[player.UserId] = nil
		self.SetupPlayers[player.UserId] = nil
	end)

	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end
end

return CombatService
