--!strict

local Players = game:GetService("Players")

local LoadoutService = {}
LoadoutService.__index = LoadoutService

local MATERIALS = {
	Metal = Enum.Material.Metal,
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Fabric = Enum.Material.Fabric,
	Glass = Enum.Material.Glass,
	Neon = Enum.Material.Neon,
}

local function offsetCFrame(partSpec)
	return CFrame.new(partSpec.Position[1], partSpec.Position[2], partSpec.Position[3])
		* CFrame.Angles(
			math.rad(partSpec.Rotation[1]),
			math.rad(partSpec.Rotation[2]),
			math.rad(partSpec.Rotation[3])
		)
end

function LoadoutService.new(config, remotes)
	local self = setmetatable({}, LoadoutService)
	self.Config = config
	self.Remotes = remotes
	self.States = {}
	self.ShopService = nil
	self.InfantryMovementService = nil
	self.CharacterCommittedCallback = nil
	self.RemoteGuard = nil
	self.Started = false
	return self
end

function LoadoutService:SetRemoteGuard(remoteGuard)
	self.RemoteGuard = remoteGuard
end

function LoadoutService:SetShopService(shopService)
	self.ShopService = shopService
end

function LoadoutService:SetInfantryMovementService(infantryMovementService)
	self.InfantryMovementService = infantryMovementService
end

function LoadoutService:SetCharacterCommittedCallback(callback)
	self.CharacterCommittedCallback = callback
end

function LoadoutService:_resolvePlayerProfile(player, loadout)
	if self.ShopService then
		return self.ShopService:ResolvePlayerProfile(player, loadout.Player)
	end
	return self.Config.Shop.ResolvePlayerProfile(loadout.Player, self.Config.Shop.DefaultEquipped.Armor)
end

function LoadoutService:_applySoldierVisual(player, character, armorId)
	local spec = self.Config.SoldierVisual
	local existing = character:FindFirstChild(spec.ModelName)
	if existing then
		existing:Destroy()
	end
	local team = player.Team
	local factionKey = if team then team.Name else spec.DefaultFactionKey
	local palette = spec.ResolvePalette(factionKey)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rigType = if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then "R15" else "R6"
	local model = Instance.new("Model")
	model.Name = spec.ModelName
	model:SetAttribute("SoldierVisualVersion", spec.Version)
	model:SetAttribute("FactionKey", spec.ResolveFactionKey(factionKey))
	model:SetAttribute("ArmorId", spec.ResolveProfile(armorId).ArmorId)
	model:SetAttribute("RigType", rigType)
	local partCount = 0
	for _, partSpec in spec.Parts do
		if not spec.ShouldIncludePart(partSpec, armorId) then
			continue
		end
		local anchorName = if rigType == "R15" then partSpec.AnchorR15 else partSpec.AnchorR6
		local anchor = character:FindFirstChild(anchorName)
		if not anchor or not anchor:IsA("BasePart") then
			continue
		end
		local rgb = palette[partSpec.Color]
		local part = if partSpec.Shape == "Wedge"
			then Instance.new("WedgePart")
			else Instance.new("Part")
		part.Name = partSpec.Name
		part.Size = Vector3.new(partSpec.Size[1], partSpec.Size[2], partSpec.Size[3])
		part.CFrame = anchor.CFrame * offsetCFrame(partSpec)
		part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		part.Material = MATERIALS[partSpec.Material] or Enum.Material.SmoothPlastic
		if part:IsA("Part") then
			part.Shape = if partSpec.Shape == "Cylinder" then Enum.PartType.Cylinder else Enum.PartType.Block
		end
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = true
		part.Massless = true
		part:SetAttribute("SoldierVisualRole", partSpec.Name)
		part:SetAttribute("SoldierColorKey", partSpec.Color)
		part.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Name = "SoldierVisualWeld"
		weld.Part0 = anchor
		weld.Part1 = part
		weld.Parent = part
		partCount += 1
	end
	model:SetAttribute("PartCount", partCount)
	model.Parent = character
	character:SetAttribute("SoldierVisualReady", partCount == spec.ResolveProfile(armorId).PartCount)
	character:SetAttribute("SoldierVisualVersion", spec.Version)
	character:SetAttribute("SoldierVisualPartCount", partCount)
	player:SetAttribute("SoldierVisualReady", character:GetAttribute("SoldierVisualReady"))
	player:SetAttribute("SoldierVisualVersion", spec.Version)
	player:SetAttribute("SoldierVisualPartCount", partCount)
end

function LoadoutService:_applyPlayerProfile(player, character, state, loadout, humanoid)
	local spawnSerial = state.SpawnSerial
	if not self:IsCurrentCharacter(player, character, spawnSerial) then
		return
	end
	local profile = state.ActiveProfile
	if not profile then
		profile = self:_resolvePlayerProfile(player, loadout)
		state.ActiveProfile = profile
	end
	if state.ProfileCharacter ~= character then
		humanoid.MaxHealth = profile.MaxHealth
		humanoid.Health = profile.MaxHealth
		state.ProfileCharacter = character
		player:SetAttribute("ActiveArmorId", profile.ArmorId)
		player:SetAttribute("ActiveArmorDisplayName", profile.ArmorDisplayName)
		player:SetAttribute("ArmorMaxHealthBonus", profile.ArmorMaxHealthBonus)
		player:SetAttribute("ArmorWalkSpeedMultiplier", profile.ArmorWalkSpeedMultiplier)
		character:SetAttribute("ArmorId", profile.ArmorId)
		self:_applySoldierVisual(player, character, profile.ArmorId)
	end
	local movementService = assert(self.InfantryMovementService, "LoadoutService requires InfantryMovementService")
	movementService:ApplyBaseProfile(player, character, humanoid, profile.WalkSpeed, profile.JumpPower)
end

function LoadoutService:_mirror(player, state)
	local active = self.Config.LoadoutById[state.ActiveId]
	player:SetAttribute("ActiveLoadoutId", state.ActiveId)
	player:SetAttribute("PendingLoadoutId", state.PendingId)
	player:SetAttribute("LoadoutDisplayName", active.DisplayName)
	player:SetAttribute("WeaponDisplayName", active.WeaponName)
	player:SetAttribute("LoadoutSpawnSerial", state.SpawnSerial)
end

function LoadoutService:_state(player)
	local state = self.States[player.UserId]
	if not state then
		state = {
			ActiveId = self.Config.DefaultLoadoutId,
			PendingId = self.Config.DefaultLoadoutId,
			Character = nil,
			ProfileCharacter = nil,
			ProfileWaitCharacter = nil,
			ActiveProfile = nil,
			SpawnSerial = 0,
			LastSelectAt = -math.huge,
			SetupConnected = false,
		}
		self.States[player.UserId] = state
		self:_mirror(player, state)
	end
	return state
end

function LoadoutService:GetActiveLoadout(player)
	local state = self:_state(player)
	return self.Config.LoadoutById[state.ActiveId]
end

function LoadoutService:GetPendingLoadout(player)
	local state = self:_state(player)
	return self.Config.LoadoutById[state.PendingId]
end

function LoadoutService:GetSpawnSerial(player)
	return self:_state(player).SpawnSerial
end

function LoadoutService:IsCurrentCharacter(player, character, spawnSerial)
	local state = self.States[player.UserId]
	return state ~= nil
		and player.Character == character
		and state.Character == character
		and state.SpawnSerial == spawnSerial
end

function LoadoutService:_setSelectionResult(player, code, loadoutId)
	player:SetAttribute("LastLoadoutCode", code)
	player:SetAttribute("LastLoadoutId", loadoutId or "")
	player:SetAttribute("LoadoutSelectionSerial", (player:GetAttribute("LoadoutSelectionSerial") or 0) + 1)
end

function LoadoutService:_canUseLoadout(player, loadout)
	if loadout.Free == true then
		return true
	end
	local unlockItemId = loadout.UnlockItemId
	local unlock = self.Config.Shop.ResolveLoadoutUnlock(loadout.Id)
	return self.ShopService ~= nil
		and typeof(unlockItemId) == "string"
		and unlock ~= nil
		and unlock.Id == unlockItemId
		and self.ShopService:IsItemOwned(player, unlockItemId)
end

function LoadoutService:QueueSelection(player, loadoutId)
	if typeof(loadoutId) ~= "string" or loadoutId == "" or #loadoutId > 64 then
		self:_setSelectionResult(player, "INVALID_LOADOUT", "")
		return false
	end
	local loadout = self.Config.LoadoutById[loadoutId]
	if not loadout then
		self:_setSelectionResult(player, "INVALID_LOADOUT", loadoutId)
		return false
	end
	if not self:_canUseLoadout(player, loadout) then
		self:_setSelectionResult(player, "LOCKED", loadout.Id)
		return false
	end
	local state = self:_state(player)
	local now = os.clock()
	if now - state.LastSelectAt < 0.25 then
		self:_setSelectionResult(player, "RATE_LIMITED", loadout.Id)
		return false
	end
	state.LastSelectAt = now
	state.PendingId = loadout.Id
	self:_mirror(player, state)
	self:_setSelectionResult(player, "QUEUED", loadout.Id)
	return true
end

function LoadoutService:CommitForCharacter(player, character)
	local state = self:_state(player)
	local committedNewCharacter = false
	if player.Character ~= character then
		return nil, nil
	end
	if state.Character ~= character then
		state.Character = character
		state.ProfileCharacter = nil
		state.ProfileWaitCharacter = nil
		state.ActiveProfile = nil
		local pending = self.Config.LoadoutById[state.PendingId]
		state.ActiveId = if pending and self:_canUseLoadout(player, pending)
			then pending.Id
			else self.Config.DefaultLoadoutId
		state.PendingId = state.ActiveId
		state.SpawnSerial += 1
		committedNewCharacter = true
		self:_mirror(player, state)
	end

	local loadout = self.Config.LoadoutById[state.ActiveId]
	local spawnSerial = state.SpawnSerial
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		self:_applyPlayerProfile(player, character, state, loadout, humanoid)
	elseif state.ProfileWaitCharacter ~= character then
		state.ProfileWaitCharacter = character
		task.spawn(function()
			local candidate = character:WaitForChild("Humanoid", 8)
			if state.ProfileWaitCharacter == character then
				state.ProfileWaitCharacter = nil
			end
			if candidate
				and candidate:IsA("Humanoid")
				and self:IsCurrentCharacter(player, character, spawnSerial)
			then
				self:_applyPlayerProfile(player, character, state, loadout, candidate)
			end
		end)
	end
	if committedNewCharacter and self.CharacterCommittedCallback then
		local callback = self.CharacterCommittedCallback
		task.defer(function()
			if self:IsCurrentCharacter(player, character, state.SpawnSerial) then
				callback(player, character)
			end
		end)
	end
	return loadout, spawnSerial
end

function LoadoutService:_setupPlayer(player)
	local state = self:_state(player)
	if state.SetupConnected then
		return
	end
	state.SetupConnected = true
	player:SetAttribute("LastLoadoutCode", "READY")
	player:SetAttribute("LastLoadoutId", "")
	player:SetAttribute("LoadoutSelectionSerial", 0)
	player.CharacterAdded:Connect(function(character)
		task.defer(function()
			if player.Parent and player.Character == character then
				self:CommitForCharacter(player, character)
			end
		end)
	end)
	if player.Character then
		task.defer(function()
			if player.Parent and player.Character then
				self:CommitForCharacter(player, player.Character)
			end
		end)
	end
end

function LoadoutService:Start()
	if self.Started then
		return
	end
	self.Started = true
	assert(self.InfantryMovementService, "LoadoutService requires InfantryMovementService")
	local remoteGuard = assert(self.RemoteGuard, "LoadoutService requires RemoteGuard")
	self.Remotes.SelectLoadout.OnServerEvent:Connect(function(player, loadoutId)
		if not remoteGuard:Allow(player, "SelectLoadout") then
			return
		end
		self:QueueSelection(player, loadoutId)
	end)
	Players.PlayerAdded:Connect(function(player)
		self:_setupPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.States[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		self:_setupPlayer(player)
	end
end

return LoadoutService
