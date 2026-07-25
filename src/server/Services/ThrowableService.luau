--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ThrowableMath = require(ReplicatedStorage.Shared.ThrowableMath)

local ThrowableService = {}
ThrowableService.__index = ThrowableService

local function finite(value)
	return typeof(value) == "number" and value == value and math.abs(value) < 1e7
end

local function validDirection(direction)
	return typeof(direction) == "Vector3"
		and finite(direction.X)
		and finite(direction.Y)
		and finite(direction.Z)
		and direction.Magnitude > 0.8
		and direction.Magnitude < 1.2
end

local function createSupplyPart(parent, name, size, cframe, color, material, canCollide)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = canCollide == true
	part.CanTouch = false
	part.CanQuery = canCollide == true
	part.CastShadow = true
	part.Parent = parent
	return part
end

local function isMultiplayerSmokeTest()
	if not RunService:IsStudio() then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok and typeof(args) == "table" and args.Protocol == "TriFrontMultiplayerSmoke"
end

function ThrowableService.new(config, gameState, teamService, shopService, combatService, remotes)
	local self = setmetatable({}, ThrowableService)
	self.Config = config
	self.GameState = gameState
	self.TeamService = teamService
	self.ShopService = shopService
	self.CombatService = combatService
	self.Remotes = remotes
	self.PlayerStates = {}
	self.ThrowSerial = 0
	self.Started = false
	self.MultiplayerSmokeTest = isMultiplayerSmokeTest()
	self.EconomyService = nil
	self.DestructionService = nil
	self.InfantryMovementService = nil
	self.MovementIntegrityService = nil
	self.RemoteGuard = nil
	return self
end

function ThrowableService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function ThrowableService:SetMovementIntegrityService(movementIntegrityService)
	self.MovementIntegrityService = movementIntegrityService
end

function ThrowableService:SetEconomyService(economyService)
	self.EconomyService = economyService
end

function ThrowableService:SetDestructionService(destructionService)
	self.DestructionService = destructionService
end

function ThrowableService:SetInfantryMovementService(infantryMovementService)
	self.InfantryMovementService = infantryMovementService
end

function ThrowableService:_ensureFolder()
	local runtime = Workspace:FindFirstChild("TriFrontRuntime")
	if not runtime then
		return nil
	end
	local folder = runtime:FindFirstChild("Throwables")
	if folder and not folder:IsA("Folder") then
		folder:Destroy()
		folder = nil
	end
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Throwables"
		folder.Parent = runtime
	end
	self.Folder = folder
	return folder
end

function ThrowableService:_state(player)
	local state = self.PlayerStates[player.UserId]
	if not state then
		state = {
			Character = nil,
			ActiveId = "",
			Charges = 0,
			MaxCharges = 0,
			LastThrowAt = -math.huge,
		}
		self.PlayerStates[player.UserId] = state
		player:SetAttribute("TacticalReady", true)
		player:SetAttribute("TacticalThrowSerial", 0)
		player:SetAttribute("LastTacticalId", "")
		player:SetAttribute("LastTacticalEffect", "")
		player:SetAttribute("LastTacticalDamageCount", 0)
		player:SetAttribute("LastTacticalKilledCount", 0)
		player:SetAttribute("LastTacticalCoverDamageCount", 0)
		player:SetAttribute("LastTacticalCoverDestroyedCount", 0)
		player:SetAttribute("LastSupplyTargetCount", 0)
		player:SetAttribute("LastSupplyRewardCount", 0)
		player:SetAttribute("LastSupplyHealthRestored", 0)
		player:SetAttribute("LastSupplyAmmoRestored", 0)
		player:SetAttribute("LastSupplyPulseSerial", 0)
		self:_mirror(player, state)
	end
	return state
end

function ThrowableService:_mirror(player, state)
	local item = self.Config.Shop.Items[state.ActiveId]
	player:SetAttribute("ActiveTacticalId", state.ActiveId)
	player:SetAttribute("TacticalDisplayName", if item then item.DisplayName else "无战术装备")
	player:SetAttribute("TacticalCharges", state.Charges)
	player:SetAttribute("TacticalMaxCharges", state.MaxCharges)
end

function ThrowableService:InitializeCommittedCharacter(player, character)
	local state = self:_state(player)
	state.Character = character
	state.LastThrowAt = -math.huge
	local item = self.ShopService:GetEquippedItem(player, "Tactical")
	if item and item.Slot == "Tactical" then
		state.ActiveId = item.Id
		state.MaxCharges = math.max(0, math.floor(item.Effects.MaxCharges or 0))
		state.Charges = state.MaxCharges
	else
		state.ActiveId = ""
		state.MaxCharges = 0
		state.Charges = 0
	end
	character:SetAttribute("TacticalId", state.ActiveId)
	self:_mirror(player, state)
end

function ThrowableService:_createProjectile(player, item, bodySpec, origin, direction, testPosition)
	local folder = self:_ensureFolder()
	if not folder then
		return nil
	end
	self.ThrowSerial += 1
	local serial = self.ThrowSerial
	local model = Instance.new("Model")
	model.Name = string.format("%s_%d", item.Id, serial)
	model:SetAttribute("TacticalId", item.Id)
	model:SetAttribute("ThrowSerial", serial)
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("TeamId", self.TeamService:GetTeamId(player) or 0)

	local body = Instance.new("Part")
	body.Name = "Body"
	local fieldSupply = item.Id == "TACTICAL_FIELD_SUPPLY"
	body.Shape = if bodySpec.Shape == "Block" then Enum.PartType.Block else Enum.PartType.Ball
	body.Size = Vector3.new(bodySpec.Size[1], bodySpec.Size[2], bodySpec.Size[3])
	body.Color = if fieldSupply
		then Color3.fromRGB(70, 91, 60)
		else if item.Id == "TACTICAL_FRAG" then Color3.fromRGB(61, 76, 47) else Color3.fromRGB(95, 105, 117)
	body.Material = Enum.Material.Metal
	body.CanCollide = true
	body.CanTouch = true
	body.CanQuery = true
	body.CustomPhysicalProperties = PhysicalProperties.new(1.1, 0.48, 0.42, 1, 1)
	body.Parent = model

	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = if fieldSupply then Enum.PartType.Block else Enum.PartType.Cylinder
	band.Size = if fieldSupply then Vector3.new(0.22, 1.32, 1.82) else Vector3.new(0.18, 1.11, 1.11)
	band.CFrame = CFrame.Angles(0, 0, math.rad(90))
	band.Color = if fieldSupply
		then Color3.fromRGB(205, 185, 95)
		else if item.Id == "TACTICAL_FRAG" then Color3.fromRGB(188, 164, 74) else Color3.fromRGB(85, 135, 168)
	band.Material = Enum.Material.Metal
	band.CanCollide = false
	band.CanTouch = false
	band.CanQuery = false
	band.Massless = true
	band.Parent = model
	local bandWeld = Instance.new("WeldConstraint")
	bandWeld.Part0 = body
	bandWeld.Part1 = band
	bandWeld.Parent = band

	local lever = Instance.new("Part")
	lever.Name = "Lever"
	lever.Size = if fieldSupply then Vector3.new(1.1, 0.18, 0.22) else Vector3.new(0.2, 0.16, 0.68)
	lever.CFrame = if fieldSupply then CFrame.new(0, 0.72, 0) else CFrame.new(0, 0.56, 0)
	lever.Color = Color3.fromRGB(45, 49, 54)
	lever.Material = Enum.Material.Metal
	lever.CanCollide = false
	lever.CanTouch = false
	lever.CanQuery = false
	lever.Massless = true
	lever.Parent = model
	local leverWeld = Instance.new("WeldConstraint")
	leverWeld.Part0 = body
	leverWeld.Part1 = lever
	leverWeld.Parent = lever

	model.PrimaryPart = body
	model.Parent = folder
	model:PivotTo(CFrame.new(if testPosition then testPosition else origin))
	if testPosition then
		body.Anchored = true
	else
		body.AssemblyLinearVelocity = direction * (item.Effects.ThrowSpeed or 60)
			+ Vector3.new(0, item.Effects.UpwardSpeed or 15, 0)
		body.AssemblyAngularVelocity = Vector3.new(8, 12, 5)
		pcall(function()
			body:SetNetworkOwner(nil)
		end)
	end
	return model, body, serial
end

function ThrowableService:_visibility(origin, character, root)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.Folder, character }
	params.IgnoreWater = true
	params.RespectCanCollide = false
	local visible = 0
	for _, offsetY in { -1.6, 0, 1.6 } do
		local direction = root.Position + Vector3.new(0, offsetY, 0) - origin
		if direction.Magnitude <= 0.5 or Workspace:Raycast(origin, direction, params) == nil then
			visible += 1
		end
	end
	return ThrowableMath.visibleFraction(visible, 3)
end

function ThrowableService:_detonateFrag(player, item, position)
	self.Remotes.AudioEvent:FireAllClients("FRAG_EXPLOSION", position)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastRadius = item.Effects.BlastRadius or 24
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.Parent = Workspace
	local coverDamageCount = 0
	local coverDestroyedCount = 0
	local damageCount = 0
	local killedCount = 0
	local attackerTeamId = self.TeamService:GetTeamId(player)
	for _, targetPlayer in Players:GetPlayers() do
		if targetPlayer ~= player and self.TeamService:GetTeamId(targetPlayer) ~= attackerTeamId then
			local character = targetPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local seat = humanoid and humanoid.SeatPart
			if humanoid
				and humanoid.Health > 0
				and root
				and root:IsA("BasePart")
				and not (seat and seat:GetAttribute("VehicleId") ~= nil)
			then
				local distance = (root.Position - position).Magnitude
				local radius = item.Effects.BlastRadius or 24
				if distance <= radius then
					local visibility = self:_visibility(position, character, root)
					local damage = ThrowableMath.damageAtDistance(
						item.Effects.MaxDamage or 0,
						item.Effects.MinDamage or 0,
						radius,
						distance,
						visibility
					)
					if damage > 0 then
						local hit, killed = self.CombatService:DamagePlayer(
							player,
							humanoid,
							damage,
							item.Id,
							position
						)
						if hit then
							damageCount += 1
						end
						if killed then
							killedCount += 1
						end
					end
				end
			end
		end
	end
	if self.DestructionService then
		coverDamageCount, coverDestroyedCount = self.DestructionService:DamageInRadius(
			position,
			item.Effects.BlastRadius or 24,
			(item.Effects.MaxDamage or 0) * self.Config.Destruction.FragDamageMultiplier,
			"FRAG"
		)
	end
	player:SetAttribute("LastTacticalEffect", "FRAG")
	player:SetAttribute("LastTacticalDamageCount", damageCount)
	player:SetAttribute("LastTacticalKilledCount", killedCount)
	player:SetAttribute("LastTacticalCoverDamageCount", coverDamageCount)
	player:SetAttribute("LastTacticalCoverDestroyedCount", coverDestroyedCount)
end

function ThrowableService:_detonateSmoke(player, item, position, serial)
	local folder = self:_ensureFolder()
	if not folder then
		return
	end
	local radius = item.Effects.SmokeRadius or 30
	local duration = if self.MultiplayerSmokeTest then 1.4 else (item.Effects.DurationSeconds or 14)
	local expandSeconds = if self.MultiplayerSmokeTest then 0.25 else (item.Effects.ExpandSeconds or 2.2)
	local cloud = Instance.new("Part")
	cloud.Name = "SmokeCloud_" .. tostring(serial)
	cloud.Shape = Enum.PartType.Ball
	cloud.Size = Vector3.new(3, 3, 3)
	cloud.Position = position + Vector3.new(0, radius * 0.42, 0)
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanTouch = false
	cloud.CanQuery = false
	cloud.CastShadow = false
	cloud.Material = Enum.Material.SmoothPlastic
	cloud.Color = Color3.fromRGB(126, 134, 142)
	cloud.Transparency = 0.48
	cloud:SetAttribute("TacticalId", item.Id)
	cloud:SetAttribute("OwnerUserId", player.UserId)
	cloud:SetAttribute("Radius", radius)
	cloud:SetAttribute("DurationSeconds", duration)
	cloud:SetAttribute("Active", true)
	cloud.Parent = folder

	local attachment = Instance.new("Attachment")
	attachment.Name = "SmokeEmitter"
	attachment.Parent = cloud
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "DenseSmoke"
	emitter.Rate = 120
	emitter:SetAttribute(self.Config.PerformanceQuality.WorldEffectScalableAttribute, true)
	emitter:SetAttribute(self.Config.PerformanceQuality.WorldEffectBaseRateAttribute, emitter.Rate)
	emitter.Lifetime = NumberRange.new(2.4, 3.8)
	emitter.Speed = NumberRange.new(2, 6)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-24, 24)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 5),
		NumberSequenceKeypoint.new(0.5, 10),
		NumberSequenceKeypoint.new(1, 14),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.75, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(Color3.fromRGB(150, 156, 162), Color3.fromRGB(91, 98, 105))
	emitter.Parent = attachment

	TweenService:Create(
		cloud,
		TweenInfo.new(expandSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(radius * 2, radius * 1.15, radius * 2) }
	):Play()
	player:SetAttribute("LastTacticalEffect", "SMOKE")
	player:SetAttribute("LastTacticalDamageCount", 0)
	player:SetAttribute("LastTacticalKilledCount", 0)
	player:SetAttribute("LastTacticalCoverDamageCount", 0)
	player:SetAttribute("LastTacticalCoverDestroyedCount", 0)
	task.delay(duration, function()
		if not cloud.Parent then
			return
		end
		cloud:SetAttribute("Active", false)
		emitter.Enabled = false
		local fade = TweenService:Create(cloud, TweenInfo.new(0.45), { Transparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		cloud:Destroy()
	end)
end

function ThrowableService:_groundPosition(position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excluded = { self.Folder }
	for _, targetPlayer in Players:GetPlayers() do
		if targetPlayer.Character then
			table.insert(excluded, targetPlayer.Character)
		end
	end
	params.FilterDescendantsInstances = excluded
	params.IgnoreWater = false
	params.RespectCanCollide = true
	local result = Workspace:Raycast(position + Vector3.new(0, 24, 0), Vector3.new(0, -100, 0), params)
	return if result then result.Position else position
end

function ThrowableService:_deployFieldSupply(player, item, position, serial)
	local folder = self:_ensureFolder()
	local teamId = self.TeamService:GetTeamId(player)
	if not folder or not teamId then
		return
	end
	local teamData = self.Config.TeamById[teamId]
	local teamColor = teamData and teamData.Color or Color3.fromRGB(110, 190, 120)
	local radius = item.Effects.SupplyRadius or 20
	local duration = if self.MultiplayerSmokeTest then 2.4 else (item.Effects.DurationSeconds or 20)
	local pulseSeconds = if self.MultiplayerSmokeTest then 0.25 else (item.Effects.PulseSeconds or 1)
	local groundPosition = self:_groundPosition(position)
	local baseCFrame = CFrame.new(groundPosition + Vector3.new(0, 1.2, 0))

	local model = Instance.new("Model")
	model.Name = "FieldSupply_" .. tostring(serial)
	model:SetAttribute("TacticalId", item.Id)
	model:SetAttribute("DeploymentSerial", serial)
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("TeamId", teamId)
	model:SetAttribute("Radius", radius)
	model:SetAttribute("DurationSeconds", duration)
	model:SetAttribute("PulseSeconds", pulseSeconds)
	model:SetAttribute("Active", true)
	model:SetAttribute("PulseSerial", 0)
	model:SetAttribute("SupplyCount", 0)
	model:SetAttribute("RewardCount", 0)
	model:SetAttribute("HealthRestored", 0)
	model:SetAttribute("AmmoRestored", 0)
	model.Parent = folder

	local body = createSupplyPart(
		model,
		"Body",
		Vector3.new(5, 2.35, 3.4),
		baseCFrame,
		Color3.fromRGB(63, 76, 57),
		Enum.Material.Metal,
		true
	)
	local lid = createSupplyPart(
		model,
		"Lid",
		Vector3.new(5.15, 0.62, 3.5),
		baseCFrame * CFrame.new(0, 1.38, 0),
		Color3.fromRGB(84, 101, 72),
		Enum.Material.Metal,
		false
	)
	local accent = createSupplyPart(
		model,
		"FactionAccent",
		Vector3.new(4.7, 0.16, 0.28),
		baseCFrame * CFrame.new(0, 0.25, -1.76),
		teamColor,
		Enum.Material.Neon,
		false
	)
	for index, x in { -1.75, 1.75 } do
		createSupplyPart(
			model,
			"Latch" .. tostring(index),
			Vector3.new(0.42, 0.9, 0.2),
			baseCFrame * CFrame.new(x, 0.45, -1.8),
			Color3.fromRGB(202, 179, 86),
			Enum.Material.Metal,
			false
		)
	end
	createSupplyPart(
		model,
		"Handle",
		Vector3.new(1.7, 0.22, 0.38),
		baseCFrame * CFrame.new(0, 1.9, 0),
		Color3.fromRGB(42, 47, 40),
		Enum.Material.Metal,
		false
	)
	createSupplyPart(
		model,
		"MedicalHorizontal",
		Vector3.new(1.45, 0.42, 0.12),
		baseCFrame * CFrame.new(0, 0.38, -1.83),
		Color3.fromRGB(226, 230, 215),
		Enum.Material.Neon,
		false
	)
	createSupplyPart(
		model,
		"MedicalVertical",
		Vector3.new(0.42, 1.45, 0.12),
		baseCFrame * CFrame.new(0, 0.38, -1.84),
		Color3.fromRGB(226, 230, 215),
		Enum.Material.Neon,
		false
	)

	local zone = createSupplyPart(
		model,
		"SupplyRadius",
		Vector3.new(0.12, radius * 2, radius * 2),
		CFrame.new(groundPosition + Vector3.new(0, 0.09, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		teamColor,
		Enum.Material.Neon,
		false
	)
	zone.Shape = Enum.PartType.Cylinder
	zone.Transparency = 0.86
	zone.CastShadow = false
	zone.CanQuery = false

	local light = Instance.new("PointLight")
	light.Name = "SupplyLight"
	light.Color = teamColor
	light.Brightness = 1.2
	light.Range = math.min(radius, 18)
	light.Shadows = false
	light.Parent = accent

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "SupplyLabel"
	billboard.Size = UDim2.fromOffset(130, 30)
	billboard.StudsOffset = Vector3.new(0, 2.8, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 85
	billboard.Parent = lid
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(12, 18, 15)
	label.BackgroundTransparency = 0.18
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = "战地补给"
	label.TextColor3 = Color3.fromRGB(223, 239, 218)
	label.TextSize = 13
	label.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label

	model.PrimaryPart = body
	player:SetAttribute("LastTacticalEffect", "FIELD_SUPPLY")
	player:SetAttribute("LastTacticalDamageCount", 0)
	player:SetAttribute("LastTacticalKilledCount", 0)
	player:SetAttribute("LastSupplyTargetCount", 0)
	player:SetAttribute("LastSupplyRewardCount", 0)
	player:SetAttribute("LastSupplyHealthRestored", 0)
	player:SetAttribute("LastSupplyAmmoRestored", 0)
	player:SetAttribute("LastSupplyPulseSerial", 0)

	task.spawn(function()
		local startedAt = os.clock()
		local pulseSerial = 0
		local supplyCount = 0
		local rewardCount = 0
		local totalHealth = 0
		local totalAmmo = 0
		while model.Parent
			and model:GetAttribute("Active") == true
			and self.GameState:GetAttribute("RoundPhase") == "Active"
			and os.clock() - startedAt < duration
		do
			pulseSerial += 1
			local pulseTargets = 0
			for _, targetPlayer in Players:GetPlayers() do
				if self.TeamService:GetTeamId(targetPlayer) == teamId then
					local character = targetPlayer.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					local root = character and character:FindFirstChild("HumanoidRootPart")
					local seat = humanoid and humanoid.SeatPart
					if humanoid
						and humanoid.Health > 0
						and root
						and root:IsA("BasePart")
						and not (seat and seat:GetAttribute("VehicleId") ~= nil)
						and (root.Position - groundPosition).Magnitude <= radius
					then
						local lastDamageAt = tonumber(targetPlayer:GetAttribute("LastDamageAt")) or -math.huge
						local allowHealing = os.clock() - lastDamageAt >= (item.Effects.HealthDamageDelaySeconds or 4)
						local healthRestored, ammoRestored = self.CombatService:SupplyPlayer(
							targetPlayer,
							item.Effects.HealthPerPulse or 0,
							item.Effects.AmmoPerPulse or 0,
							allowHealing
						)
						if healthRestored > 0 or ammoRestored > 0 then
							pulseTargets += 1
							supplyCount += 1
							totalHealth += healthRestored
							totalAmmo += ammoRestored
							targetPlayer:SetAttribute("LastFieldSupplyProviderUserId", player.UserId)
							targetPlayer:SetAttribute("LastFieldSupplyHealth", healthRestored)
							targetPlayer:SetAttribute("LastFieldSupplyAmmo", ammoRestored)
							targetPlayer:SetAttribute(
								"FieldSupplyReceiveSerial",
								(targetPlayer:GetAttribute("FieldSupplyReceiveSerial") or 0) + 1
							)
							if self.EconomyService
								and self.EconomyService:RecordFieldSupply(
									player,
									serial,
									targetPlayer,
									healthRestored,
									ammoRestored
								)
							then
								rewardCount += 1
							end
						end
					end
				end
			end
			model:SetAttribute("PulseSerial", pulseSerial)
			model:SetAttribute("LastPulseTargetCount", pulseTargets)
			model:SetAttribute("SupplyCount", supplyCount)
			model:SetAttribute("RewardCount", rewardCount)
			model:SetAttribute("HealthRestored", totalHealth)
			model:SetAttribute("AmmoRestored", totalAmmo)
			if player.Parent == Players then
				player:SetAttribute("LastSupplyTargetCount", supplyCount)
				player:SetAttribute("LastSupplyRewardCount", rewardCount)
				player:SetAttribute("LastSupplyHealthRestored", totalHealth)
				player:SetAttribute("LastSupplyAmmoRestored", totalAmmo)
				player:SetAttribute("LastSupplyPulseSerial", pulseSerial)
			end
			task.wait(pulseSeconds)
		end
		if not model.Parent then
			return
		end
		model:SetAttribute("Active", false)
		light.Enabled = false
		billboard.Enabled = false
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.CanCollide = false
				descendant.CanQuery = false
				TweenService:Create(descendant, TweenInfo.new(0.35), { Transparency = 1 }):Play()
			end
		end
		task.wait(0.4)
		if model.Parent then
			model:Destroy()
		end
	end)
end

function ThrowableService:_detonate(player, item, model, body, serial)
	if not model.Parent or not body.Parent then
		return
	end
	local position = body.Position
	model:Destroy()
	if not self.Config.CombatIntegrity.IsActiveRound(self.GameState:GetAttribute("RoundPhase")) then
		return
	end
	if item.Id == "TACTICAL_FRAG" then
		self:_detonateFrag(player, item, position)
	elseif item.Id == "TACTICAL_SMOKE" then
		self:_detonateSmoke(player, item, position, serial)
	elseif item.Id == "TACTICAL_FIELD_SUPPLY" then
		self:_deployFieldSupply(player, item, position, serial)
	end
end

function ThrowableService:_throw(player, payload)
	if not self.MovementIntegrityService
		or not self.MovementIntegrityService:ValidateGameplayAction(player, "THROW_TACTICAL")
	then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end
	local direction = payload.Direction
	if not validDirection(direction) then
		return
	end
	local state = self:_state(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if state.Character ~= character
		or state.ActiveId == ""
		or state.Charges <= 0
		or not humanoid
		or not self.Config.CombatIntegrity.CanAct(
			self.GameState:GetAttribute("RoundPhase"),
			humanoid.Health,
			player:GetAttribute("Downed")
		)
		or not head
		or not head:IsA("BasePart")
		or (humanoid.SeatPart and humanoid.SeatPart:GetAttribute("VehicleId") ~= nil)
	then
		return
	end
	local item = self.Config.Shop.ResolveTactical(state.ActiveId)
	if not item then
		return
	end
	local bodySpec = self.Config.CombatIntegrity.ResolveProjectileBody(item.Id)
	if not bodySpec then
		return
	end
	local unitDirection = direction.Unit
	local spawnOffset = self.Config.CombatIntegrity.ThrowableSpawnOffset
	local bodySize = Vector3.new(bodySpec.Size[1], bodySpec.Size[2], bodySpec.Size[3])
	local launchParams = RaycastParams.new()
	launchParams.FilterType = Enum.RaycastFilterType.Exclude
	launchParams.FilterDescendantsInstances = { character }
	launchParams.IgnoreWater = true
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { character }
	local initialOverlap = if bodySpec.Shape == "Sphere"
		then #Workspace:GetPartBoundsInRadius(head.Position, bodySize.X * 0.5, overlapParams) > 0
		else #Workspace:GetPartBoundsInBox(CFrame.new(head.Position), bodySize, overlapParams) > 0
	if initialOverlap then
		return
	end
	local launchVector = unitDirection * spawnOffset
	local obstruction = if bodySpec.Shape == "Sphere"
		then Workspace:Spherecast(head.Position, bodySize.X * 0.5, launchVector, launchParams)
		else Workspace:Blockcast(CFrame.new(head.Position), bodySize, launchVector, launchParams)
	local launchDistance = self.Config.CombatIntegrity.SafeLaunchDistance(
		spawnOffset,
		if obstruction then obstruction.Distance else nil
	)
	if launchDistance < self.Config.CombatIntegrity.MinimumThrowableLaunchDistance then
		return
	end
	local launchOrigin = head.Position + unitDirection * launchDistance
	local now = os.clock()
	if now - state.LastThrowAt < (item.Effects.CooldownSeconds or 0.8) then
		return
	end
	local movementService = assert(self.InfantryMovementService, "ThrowableService requires InfantryMovementService")
	movementService:CancelSprint(player, "TACTICAL")
	state.LastThrowAt = now
	state.Charges -= 1
	self:_mirror(player, state)
	player:SetAttribute("TacticalThrowSerial", (player:GetAttribute("TacticalThrowSerial") or 0) + 1)
	player:SetAttribute("LastTacticalId", item.Id)
	player:SetAttribute("LastTacticalEffect", "THROWN")
	player:SetAttribute("LastTacticalDamageCount", 0)
	player:SetAttribute("LastTacticalKilledCount", 0)
	local testPosition = nil
	if self.MultiplayerSmokeTest and typeof(payload.TestPosition) == "Vector3" then
		local candidate = payload.TestPosition
		if (candidate - head.Position).Magnitude <= 220 then
			testPosition = candidate
		end
	end
	local model, body, serial = self:_createProjectile(player, item, bodySpec, launchOrigin, unitDirection, testPosition)
	if not model or not body then
		state.Charges += 1
		self:_mirror(player, state)
		return
	end
	local fuse = if self.MultiplayerSmokeTest then 0.35 else (item.Effects.FuseSeconds or 1.5)
	task.delay(fuse, function()
		self:_detonate(player, item, model, body, serial)
	end)
end

function ThrowableService:Start()
	if self.Started then
		return
	end
	self.Started = true
	assert(self.InfantryMovementService, "ThrowableService requires InfantryMovementService")
	assert(self.MovementIntegrityService, "ThrowableService requires MovementIntegrityService")
	self:_ensureFolder()
	local remoteGuard = assert(self.RemoteGuard, "ThrowableService requires RemoteGuard")
	self.Remotes.ThrowTactical.OnServerEvent:Connect(function(player, payload)
		if not remoteGuard:Allow(player, "ThrowTactical") then
			return
		end
		self:_throw(player, payload)
	end)
	Players.PlayerAdded:Connect(function(player)
		self:_state(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.PlayerStates[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		self:_state(player)
	end
	self.GameState:GetAttributeChangedSignal("RoundNumber"):Connect(function()
		local folder = self:_ensureFolder()
		if folder then
			folder:ClearAllChildren()
		end
	end)
end

return ThrowableService
