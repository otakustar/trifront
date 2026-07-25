--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioController = {}
AudioController.__index = AudioController

local function studioAutomationAllowed()
	if not RunService:IsStudio() then
		return false
	end
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("MultiplayerTest")
	return folder ~= nil and folder:GetAttribute("Protocol") == "TriFrontMultiplayerSmoke"
end

local function setAcousticSimulation(instance)
	pcall(function()
		(instance :: any).AcousticSimulationEnabled = true
	end)
end

local function setInteractionGroup(instance, groupName)
	pcall(function()
		(instance :: any).AudioInteractionGroup = groupName
	end)
end

local function isFiniteNumber(value)
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function AudioController.new(spec, gameState, remotes, player, gui)
	local self = setmetatable({}, AudioController)
	self.Spec = spec
	self.GameState = gameState
	self.Remotes = remotes
	self.Player = player
	self.Gui = gui
	self.Root = nil
	self.Output = nil
	self.Listener = nil
	self.ListenerWire = nil
	self.MusicPlayers = {}
	self.AmbiencePlayers = {}
	self.ActiveSfx = {}
	self.VehicleLoopRecords = {}
	self.VehicleLoopAccumulator = 0
	self.VehicleLoopRevision = 0
	self.Connections = {}
	self.Automation = nil
	self.Started = false
	self.Muted = false
	self.ForcedMix = nil
	self.CurrentMix = "CALM"
	self.CombatUntil = 0
	return self
end

function AudioController:_ensureListener()
	if not self.Root or not self.Output then
		return false
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		self.Root:SetAttribute("GraphReady", false)
		self:_refreshGraphMetrics()
		return false
	end
	if not self.Listener or not self.Listener.Parent then
		if self.ListenerWire then
			self.ListenerWire:Destroy()
			self.ListenerWire = nil
		end
		local listener = Instance.new("AudioListener")
		listener.Name = "TriFrontAudioListener"
		setAcousticSimulation(listener)
		setInteractionGroup(listener, self.Spec.InteractionGroup)
		listener.Parent = camera
		self.Listener = listener
		self.ListenerWire = self:_makeWire(listener, self.Output, self.Root, "ListenerOutputWire")
	else
		self.Listener.Parent = camera
	end
	self.Root:SetAttribute("GraphReady", self.ListenerWire ~= nil and self.ListenerWire.Parent ~= nil)
	self:_refreshGraphMetrics()
	return true
end

function AudioController:_makeWire(source, target, parent, name)
	local wire = Instance.new("Wire")
	wire.Name = name
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = parent
	return wire
end

function AudioController:_vehicleModelFromInstance(instance)
	local current = if instance:IsA("Model") then instance else instance.Parent
	while current and current ~= Workspace do
		if current:IsA("Model") then
			local vehicleType = current:GetAttribute("VehicleType")
			local vehicleId = current:GetAttribute("VehicleId")
			if (vehicleType == "Tank" or vehicleType == "Jet")
				and typeof(vehicleId) == "string"
				and vehicleId ~= ""
			then
				return current
			end
		end
		current = current.Parent
	end
	return nil
end

function AudioController:_makeVehicleLoopPlayer(container, emitter, slotId)
	local slot = self.Spec.VehicleLoops[slotId]
	if not slot then
		return nil
	end
	local audioPlayer = Instance.new("AudioPlayer")
	audioPlayer.Name = "VehicleLoop_" .. slotId
	audioPlayer.AutoLoad = true
	audioPlayer.Looping = true
	audioPlayer.PlaybackSpeed = 1
	audioPlayer.Volume = 0
	audioPlayer.Parent = container
	self:_makeWire(audioPlayer, emitter, audioPlayer, "EmitterWire")
	if self.Spec.IsValidAssetId(slot.AssetId) then
		audioPlayer.Asset = slot.AssetId
		pcall(function()
			audioPlayer:Play()
		end)
	end
	return audioPlayer
end

function AudioController:_trackedVehicleLoopCount()
	local count = 0
	for _ in self.VehicleLoopRecords do
		count += 1
	end
	return count
end

function AudioController:_untrackVehicleLoop(model)
	local record = self.VehicleLoopRecords[model]
	if not record then
		return
	end
	self.VehicleLoopRecords[model] = nil
	for _, connection in record.Connections do
		connection:Disconnect()
	end
	table.clear(record.Connections)
	if record.Container.Parent then
		record.Container:Destroy()
	end
	self.VehicleLoopRevision += 1
	self:_refreshGraphMetrics()
end

function AudioController:_trackVehicleLoop(model)
	if self.VehicleLoopRecords[model] or not self.Root then
		return
	end
	local vehicleType = model:GetAttribute("VehicleType")
	local vehicleId = model:GetAttribute("VehicleId")
	local rootPart = model.PrimaryPart
	if (vehicleType ~= "Tank" and vehicleType ~= "Jet")
		or typeof(vehicleId) ~= "string"
		or vehicleId == ""
		or not rootPart
		or not rootPart:IsDescendantOf(Workspace)
	then
		return
	end
	local runtime = self.Spec.VehicleLoopRuntime
	local maximum = math.max(1, math.floor(tonumber(runtime.MaxTrackedVehicles) or 6))
	if self:_trackedVehicleLoopCount() >= maximum then
		return
	end

	local container = Instance.new("Folder")
	container.Name = "VehicleLoop_" .. vehicleId
	container:SetAttribute("VehicleId", vehicleId)
	container:SetAttribute("VehicleType", vehicleType)
	container.Parent = self.Root

	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "VehicleEmitter"
	setAcousticSimulation(emitter)
	setInteractionGroup(emitter, self.Spec.InteractionGroup)
	emitter.PositionType = Enum.EmitterPositionType.Instance
	emitter.PositionInstance = rootPart
	local baseSlotId = if vehicleType == "Tank" then "TANK_ENGINE" else "JET_ENGINE"
	local boostSlotId = if vehicleType == "Jet" then "JET_AFTERBURNER" else nil
	local baseSlot = self.Spec.VehicleLoops[baseSlotId]
	local boostSlot = if boostSlotId then self.Spec.VehicleLoops[boostSlotId] else nil
	local maxDistance = math.max(
		1,
		tonumber(baseSlot.MaxDistance) or 1,
		if boostSlot then tonumber(boostSlot.MaxDistance) or 1 else 1
	)
	pcall(function()
		emitter:SetDistanceAttenuation({
			[0] = 1,
			[maxDistance * 0.35] = 0.72,
			[maxDistance] = 0,
		})
	end)
	emitter.Parent = container

	local basePlayer = self:_makeVehicleLoopPlayer(container, emitter, baseSlotId)
	local boostPlayer = if boostSlotId
		then self:_makeVehicleLoopPlayer(container, emitter, boostSlotId)
		else nil
	if not basePlayer then
		container:Destroy()
		return
	end
	local record = {
		Model = model,
		VehicleType = vehicleType,
		Container = container,
		Emitter = emitter,
		BaseSlotId = baseSlotId,
		BasePlayer = basePlayer,
		BoostSlotId = boostSlotId,
		BoostPlayer = boostPlayer,
		LastPosition = rootPart.Position,
		TargetBaseVolume = 0,
		TargetBoostVolume = 0,
		SpeedRatio = 0,
		Occupied = false,
		AfterburnerActive = false,
		Connections = {},
	}
	self.VehicleLoopRecords[model] = record
	table.insert(record.Connections, model.AncestryChanged:Connect(function()
		if not model.Parent or not model:IsDescendantOf(Workspace) then
			self:_untrackVehicleLoop(model)
		end
	end))
	self.VehicleLoopRevision += 1
	self:_refreshGraphMetrics()
end

function AudioController:_considerVehicleLoopInstance(instance)
	local model = self:_vehicleModelFromInstance(instance)
	if model then
		self:_trackVehicleLoop(model)
	end
end

function AudioController:_makeLoopPlayer(groupName, slotId, slot)
	if not self.Output then
		return nil
	end
	local audioPlayer = Instance.new("AudioPlayer")
	audioPlayer.Name = groupName .. "_" .. slotId
	audioPlayer.AutoLoad = true
	audioPlayer.Looping = slot.Looping == true
	audioPlayer.Volume = 0
	audioPlayer.Parent = self.Root
	self:_makeWire(audioPlayer, self.Output, audioPlayer, "OutputWire")
	if self.Spec.IsValidAssetId(slot.AssetId) then
		audioPlayer.Asset = slot.AssetId
		pcall(function()
			audioPlayer:Play()
		end)
	end
	return audioPlayer
end

function AudioController:_refreshGraphMetrics()
	local root = self.Root
	if not root then
		return
	end
	local outputCount = 0
	local wireCount = 0
	local playerCount = 0
	local emitterCount = 0
	local legacySoundCount = 0
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("AudioDeviceOutput") then
			outputCount += 1
		elseif descendant:IsA("Wire") then
			wireCount += 1
		elseif descendant:IsA("AudioPlayer") then
			playerCount += 1
		elseif descendant:IsA("AudioEmitter") then
			emitterCount += 1
		elseif descendant:IsA("Sound") then
			legacySoundCount += 1
		end
	end
	local musicCount = 0
	for _ in self.MusicPlayers do
		musicCount += 1
	end
	local ambienceCount = 0
	for _ in self.AmbiencePlayers do
		ambienceCount += 1
	end
	local listenerCount = if self.Listener and self.Listener.Parent then 1 else 0
	local activeSfxCount = 0
	for _, voices in self.ActiveSfx do
		for _, owner in voices do
			if owner.Parent then
				activeSfxCount += 1
			end
		end
	end
	local vehicleLoopTrackedCount = 0
	local vehicleLoopPlayerCount = 0
	local vehicleLoopEmitterCount = 0
	local vehicleLoopOccupiedCount = 0
	local vehicleLoopAudibleLayerCount = 0
	local vehicleLoopTankCount = 0
	local vehicleLoopJetCount = 0
	local vehicleLoopAfterburnerCount = 0
	local vehicleLoopPeakVolume = 0
	for _, record in self.VehicleLoopRecords do
		if record.Container.Parent then
			vehicleLoopTrackedCount += 1
			vehicleLoopEmitterCount += 1
			vehicleLoopPlayerCount += 1
			vehicleLoopPeakVolume = math.max(vehicleLoopPeakVolume, record.BasePlayer.Volume)
			if record.BoostPlayer then
				vehicleLoopPlayerCount += 1
				vehicleLoopPeakVolume = math.max(vehicleLoopPeakVolume, record.BoostPlayer.Volume)
			end
			if record.Occupied then
				vehicleLoopOccupiedCount += 1
			end
			if record.TargetBaseVolume > 0 then
				vehicleLoopAudibleLayerCount += 1
			end
			if record.TargetBoostVolume > 0 then
				vehicleLoopAudibleLayerCount += 1
			end
			if record.VehicleType == "Tank" then
				vehicleLoopTankCount += 1
			elseif record.VehicleType == "Jet" then
				vehicleLoopJetCount += 1
				if record.AfterburnerActive then
					vehicleLoopAfterburnerCount += 1
				end
			end
		end
	end
	root:SetAttribute("DeviceOutputCount", outputCount)
	root:SetAttribute("ListenerCount", listenerCount)
	root:SetAttribute("WireCount", wireCount)
	root:SetAttribute("AudioPlayerCount", playerCount)
	root:SetAttribute("EmitterCount", emitterCount)
	root:SetAttribute("LegacySoundCount", legacySoundCount)
	root:SetAttribute("MusicPlayerCount", musicCount)
	root:SetAttribute("AmbiencePlayerCount", ambienceCount)
	root:SetAttribute("ActiveSfxCount", activeSfxCount)
	root:SetAttribute("VehicleLoopTrackedCount", vehicleLoopTrackedCount)
	root:SetAttribute("VehicleLoopPlayerCount", vehicleLoopPlayerCount)
	root:SetAttribute("VehicleLoopEmitterCount", vehicleLoopEmitterCount)
	root:SetAttribute("VehicleLoopOccupiedCount", vehicleLoopOccupiedCount)
	root:SetAttribute("VehicleLoopAudibleLayerCount", vehicleLoopAudibleLayerCount)
	root:SetAttribute("VehicleLoopTankCount", vehicleLoopTankCount)
	root:SetAttribute("VehicleLoopJetCount", vehicleLoopJetCount)
	root:SetAttribute("VehicleLoopAfterburnerCount", vehicleLoopAfterburnerCount)
	root:SetAttribute("VehicleLoopPeakVolume", vehicleLoopPeakVolume)
	root:SetAttribute("VehicleLoopRevision", self.VehicleLoopRevision)
	root:SetAttribute("GraphObjectCount", outputCount + listenerCount + wireCount + playerCount + emitterCount)
end

function AudioController:_readState()
	self:_refreshGraphMetrics()
	local root = self.Root
	if not root then
		return { GraphReady = false }
	end
	local listenerInteractionGroupMatches = false
	if self.Listener then
		local ok, value = pcall(function()
			return (self.Listener :: any).AudioInteractionGroup
		end)
		listenerInteractionGroupMatches = ok and value == self.Spec.InteractionGroup
	end
	return {
		ModernAudio = root:GetAttribute("ModernAudio"),
		GraphReady = root:GetAttribute("GraphReady"),
		Status = root:GetAttribute("Status"),
		ConfiguredAssetCount = root:GetAttribute("ConfiguredAssetCount"),
		ValidAssetCount = root:GetAttribute("ValidAssetCount"),
		SourceMasterCount = root:GetAttribute("SourceMasterCount"),
		SourceAssetCount = root:GetAttribute("SourceAssetCount"),
		DeviceOutputCount = root:GetAttribute("DeviceOutputCount"),
		ListenerCount = root:GetAttribute("ListenerCount"),
		WireCount = root:GetAttribute("WireCount"),
		AudioPlayerCount = root:GetAttribute("AudioPlayerCount"),
		EmitterCount = root:GetAttribute("EmitterCount"),
		LegacySoundCount = root:GetAttribute("LegacySoundCount"),
		MusicPlayerCount = root:GetAttribute("MusicPlayerCount"),
		AmbiencePlayerCount = root:GetAttribute("AmbiencePlayerCount"),
		ActiveSfxCount = root:GetAttribute("ActiveSfxCount"),
		VehicleLoopTrackedCount = root:GetAttribute("VehicleLoopTrackedCount"),
		VehicleLoopPlayerCount = root:GetAttribute("VehicleLoopPlayerCount"),
		VehicleLoopEmitterCount = root:GetAttribute("VehicleLoopEmitterCount"),
		VehicleLoopOccupiedCount = root:GetAttribute("VehicleLoopOccupiedCount"),
		VehicleLoopAudibleLayerCount = root:GetAttribute("VehicleLoopAudibleLayerCount"),
		VehicleLoopTankCount = root:GetAttribute("VehicleLoopTankCount"),
		VehicleLoopJetCount = root:GetAttribute("VehicleLoopJetCount"),
		VehicleLoopAfterburnerCount = root:GetAttribute("VehicleLoopAfterburnerCount"),
		VehicleLoopPeakVolume = root:GetAttribute("VehicleLoopPeakVolume"),
		VehicleLoopRevision = root:GetAttribute("VehicleLoopRevision"),
		VehicleLoopSpecVersion = root:GetAttribute("VehicleLoopSpecVersion"),
		VehicleLoopMaximumTracked = root:GetAttribute("VehicleLoopMaximumTracked"),
		VehicleLoopRefreshSeconds = root:GetAttribute("VehicleLoopRefreshSeconds"),
		VehicleLoopFadeSeconds = root:GetAttribute("VehicleLoopFadeSeconds"),
		GraphObjectCount = root:GetAttribute("GraphObjectCount"),
		RootClass = root.ClassName,
		DeviceOutputClass = if self.Output then self.Output.ClassName else "",
		ListenerClass = if self.Listener then self.Listener.ClassName else "",
		ListenerWireClass = if self.ListenerWire then self.ListenerWire.ClassName else "",
		ListenerWireSourceMatches = self.ListenerWire ~= nil and self.ListenerWire.SourceInstance == self.Listener,
		ListenerWireTargetMatches = self.ListenerWire ~= nil and self.ListenerWire.TargetInstance == self.Output,
		OutputPlayerMatches = self.Output ~= nil and self.Output.Player == self.Player,
		ListenerInteractionGroupMatches = listenerInteractionGroupMatches,
		Muted = root:GetAttribute("Muted"),
		Mix = root:GetAttribute("Mix"),
		ForcedMix = root:GetAttribute("ForcedMix"),
		ActiveWeatherId = root:GetAttribute("ActiveWeatherId"),
		LastSfxId = root:GetAttribute("LastSfxId"),
		SfxEventSerial = root:GetAttribute("SfxEventSerial"),
		PlayedSfxSerial = root:GetAttribute("PlayedSfxSerial"),
		EffectiveMasterVolume = root:GetAttribute("EffectiveMasterVolume"),
		AmbientMusicVolume = root:GetAttribute("AmbientMusicVolume"),
		CombatMusicVolume = root:GetAttribute("CombatMusicVolume"),
		VictoryMusicVolume = root:GetAttribute("VictoryMusicVolume"),
		WeatherAmbienceVolume = root:GetAttribute("WeatherAmbienceVolume"),
	}
end

function AudioController:_inspectSpatialGraph()
	if not studioAutomationAllowed() then
		error("Spatial audio inspection is Studio-only")
	end
	local anchor = Instance.new("Part")
	anchor.Name = "TriFrontAudioInspection"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Parent = Workspace
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "InspectionEmitter"
	setAcousticSimulation(emitter)
	setInteractionGroup(emitter, self.Spec.InteractionGroup)
	emitter.Parent = anchor
	local audioPlayer = Instance.new("AudioPlayer")
	audioPlayer.Name = "InspectionPlayer"
	audioPlayer.Volume = 0
	audioPlayer.Parent = anchor
	local wire = self:_makeWire(audioPlayer, emitter, anchor, "InspectionWire")
	local groupOk, interactionGroup = pcall(function()
		return (emitter :: any).AudioInteractionGroup
	end)
	local result = {
		AnchorClass = anchor.ClassName,
		PlayerClass = audioPlayer.ClassName,
		EmitterClass = emitter.ClassName,
		WireClass = wire.ClassName,
		SourceMatches = wire.SourceInstance == audioPlayer,
		TargetMatches = wire.TargetInstance == emitter,
		InteractionGroupMatches = groupOk and interactionGroup == self.Spec.InteractionGroup,
	}
	anchor:Destroy()
	return result
end

function AudioController:_positionAudible(position, maxDistance)
	if maxDistance <= 0 then
		return true
	end
	if typeof(position) ~= "Vector3" then
		return false
	end
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= maxDistance
end

function AudioController:_claimVoice(slotId, owner)
	local voices = self.ActiveSfx[slotId]
	if not voices then
		voices = {}
		self.ActiveSfx[slotId] = voices
	end
	for index = #voices, 1, -1 do
		if not voices[index].Parent then
			table.remove(voices, index)
		end
	end
	local limit = math.max(1, math.floor(tonumber(self.Spec.MaxVoicesPerSlot) or 6))
	while #voices >= limit do
		local oldest = table.remove(voices, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end
	table.insert(voices, owner)
end

function AudioController:_releaseVoice(slotId, owner)
	local voices = self.ActiveSfx[slotId]
	if voices then
		for index = #voices, 1, -1 do
			if voices[index] == owner or not voices[index].Parent then
				table.remove(voices, index)
			end
		end
	end
	if owner.Parent then
		owner:Destroy()
	end
end

function AudioController:_setMix(mixId)
	if self.CurrentMix == mixId then
		return
	end
	self.CurrentMix = mixId
	if self.Root then
		self.Root:SetAttribute("Mix", mixId)
	end
end

function AudioController:_desiredMix()
	if self.ForcedMix then
		return self.ForcedMix
	end
	if self.GameState:GetAttribute("RoundPhase") == "Victory" then
		return "VICTORY"
	end
	if os.clock() < self.CombatUntil then
		return "COMBAT"
	end
	return "CALM"
end

function AudioController:_updateVehicleLoopTargets(sampleSeconds)
	local sampleWindow = math.max(0.001, tonumber(sampleSeconds) or 0.1)
	local runtime = self.Spec.VehicleLoopRuntime
	local stale = {}
	for model, record in self.VehicleLoopRecords do
		local rootPart = model.PrimaryPart
		if not model.Parent
			or not model:IsDescendantOf(Workspace)
			or not rootPart
			or not rootPart:IsDescendantOf(Workspace)
		then
			table.insert(stale, model)
		else
			if record.Emitter.PositionInstance ~= rootPart then
				record.Emitter.PositionInstance = rootPart
			end
			local currentPosition = rootPart.Position
			local derivedSpeed = (currentPosition - record.LastPosition).Magnitude / sampleWindow
			record.LastPosition = currentPosition

			local vehicleType = model:GetAttribute("VehicleType")
			local speed = derivedSpeed
			local referenceSpeed = tonumber(runtime.TankReferenceSpeed) or 62
			if vehicleType == "Jet" then
				local replicatedSpeed = model:GetAttribute("Speed")
				if isFiniteNumber(replicatedSpeed) and replicatedSpeed >= 0 then
					speed = replicatedSpeed
				end
				referenceSpeed = tonumber(runtime.JetReferenceSpeed) or 210
			end
			local driverUserId = model:GetAttribute("DriverUserId")
			local occupied = isFiniteNumber(driverUserId) and driverUserId > 0
			local afterburnerActive = occupied and model:GetAttribute("AfterburnerActive") == true
			local health = model:GetAttribute("Health")
			local maxHealth = model:GetAttribute("MaxHealth")
			local healthRatio = 1
			if isFiniteNumber(health) and isFiniteNumber(maxHealth) and maxHealth > 0 then
				healthRatio = math.clamp(health / maxHealth, 0, 1)
			end
			local resolved = self.Spec.ResolveVehicleLoopState(
				vehicleType,
				speed / math.max(1, referenceSpeed),
				occupied,
				afterburnerActive,
				healthRatio
			)
			local baseSlot = self.Spec.VehicleLoops[record.BaseSlotId]
			record.TargetBaseVolume = math.clamp(
				(tonumber(baseSlot.Volume) or 0) * resolved.BaseGain,
				0,
				1
			)
			record.BasePlayer.PlaybackSpeed = resolved.BasePlaybackSpeed
			if record.BoostPlayer and record.BoostSlotId then
				local boostSlot = self.Spec.VehicleLoops[record.BoostSlotId]
				record.TargetBoostVolume = math.clamp(
					(tonumber(boostSlot.Volume) or 0) * resolved.BoostGain,
					0,
					1
				)
				record.BoostPlayer.PlaybackSpeed = resolved.BoostPlaybackSpeed
			else
				record.TargetBoostVolume = 0
			end
			record.VehicleType = vehicleType
			record.SpeedRatio = resolved.SpeedRatio
			record.Occupied = occupied
			record.AfterburnerActive = afterburnerActive
			record.Container:SetAttribute("SpeedRatio", resolved.SpeedRatio)
			record.Container:SetAttribute("Occupied", occupied)
			record.Container:SetAttribute("AfterburnerActive", afterburnerActive)
			record.Container:SetAttribute("BaseTargetVolume", record.TargetBaseVolume)
			record.Container:SetAttribute("BoostTargetVolume", record.TargetBoostVolume)
			record.Container:SetAttribute("BasePlaybackSpeed", resolved.BasePlaybackSpeed)
			record.Container:SetAttribute("BoostPlaybackSpeed", resolved.BoostPlaybackSpeed)
		end
	end
	for _, model in stale do
		self:_untrackVehicleLoop(model)
	end
	self.VehicleLoopRevision += 1
end

function AudioController:_mixVehicleLoops(dt, master)
	local fadeSeconds = math.max(0.05, tonumber(self.Spec.VehicleLoopRuntime.FadeSeconds) or 0.22)
	local alpha = 1 - math.exp(-math.max(0, dt) / fadeSeconds)
	for _, record in self.VehicleLoopRecords do
		local baseTarget = master * record.TargetBaseVolume
		record.BasePlayer.Volume += (baseTarget - record.BasePlayer.Volume) * alpha
		if record.BoostPlayer then
			local boostTarget = master * record.TargetBoostVolume
			record.BoostPlayer.Volume += (boostTarget - record.BoostPlayer.Volume) * alpha
		end
	end
end

function AudioController:_update(dt)
	local mixId = self:_desiredMix()
	self:_setMix(mixId)
	local mix = self.Spec.Mix[mixId] or self.Spec.Mix.CALM
	local fadeSeconds = math.max(0.05, tonumber(self.Spec.CrossfadeSeconds) or 2)
	local alpha = 1 - math.exp(-math.max(0, dt) / fadeSeconds)
	local master = if self.Muted then 0 else math.clamp(tonumber(self.Spec.MasterVolume) or 1, 0, 1)
	local refreshSeconds = math.max(
		0.05,
		tonumber(self.Spec.VehicleLoopRuntime.RefreshSeconds) or 0.1
	)
	self.VehicleLoopAccumulator += math.max(0, dt)
	local vehicleLoopsRefreshed = false
	if self.VehicleLoopAccumulator >= refreshSeconds then
		local sampleSeconds = self.VehicleLoopAccumulator
		self.VehicleLoopAccumulator %= refreshSeconds
		self:_updateVehicleLoopTargets(sampleSeconds)
		vehicleLoopsRefreshed = true
	end
	self:_mixVehicleLoops(dt, master)
	if self.Root then
		self.Root:SetAttribute("EffectiveMasterVolume", master)
	end
	for slotId, audioPlayer in self.MusicPlayers do
		local slot = self.Spec.Music[slotId]
		local target = master * slot.Volume * (mix[slotId] or 0)
		audioPlayer.Volume += (target - audioPlayer.Volume) * alpha
	end
	local weatherId = self.GameState:GetAttribute("WeatherId")
	if typeof(weatherId) ~= "string" or not self.Spec.Ambience[weatherId] then
		weatherId = "CLEAR"
	end
	if self.Root then
		self.Root:SetAttribute("ActiveWeatherId", weatherId)
	end
	for slotId, audioPlayer in self.AmbiencePlayers do
		local slot = self.Spec.Ambience[slotId]
		local target = if slotId == weatherId then master * slot.Volume else 0
		audioPlayer.Volume += (target - audioPlayer.Volume) * alpha
	end
	if self.Root then
		self.Root:SetAttribute("AmbientMusicVolume", self.MusicPlayers.AMBIENT and self.MusicPlayers.AMBIENT.Volume or 0)
		self.Root:SetAttribute("CombatMusicVolume", self.MusicPlayers.COMBAT and self.MusicPlayers.COMBAT.Volume or 0)
		self.Root:SetAttribute("VictoryMusicVolume", self.MusicPlayers.VICTORY and self.MusicPlayers.VICTORY.Volume or 0)
		self.Root:SetAttribute("WeatherAmbienceVolume", self.AmbiencePlayers[weatherId] and self.AmbiencePlayers[weatherId].Volume or 0)
	end
	if vehicleLoopsRefreshed then
		self:_refreshGraphMetrics()
	end
end

function AudioController:BumpCombat()
	self.CombatUntil = math.max(self.CombatUntil, os.clock() + (tonumber(self.Spec.CombatHoldSeconds) or 8))
end

function AudioController:ToggleMute()
	self.Muted = not self.Muted
	if self.Root then
		self.Root:SetAttribute("Muted", self.Muted)
	end
	if self.Muted then
		for _, audioPlayer in self.MusicPlayers do
			audioPlayer.Volume = 0
		end
		for _, audioPlayer in self.AmbiencePlayers do
			audioPlayer.Volume = 0
		end
		for _, record in self.VehicleLoopRecords do
			record.BasePlayer.Volume = 0
			if record.BoostPlayer then
				record.BoostPlayer.Volume = 0
			end
		end
		for slotId, voices in self.ActiveSfx do
			for _, owner in voices do
				if owner.Parent then
					owner:Destroy()
				end
			end
			table.clear(voices)
			self.ActiveSfx[slotId] = voices
		end
		self.Root:SetAttribute("EffectiveMasterVolume", 0)
		self.Root:SetAttribute("AmbientMusicVolume", 0)
		self.Root:SetAttribute("CombatMusicVolume", 0)
		self.Root:SetAttribute("VictoryMusicVolume", 0)
		self.Root:SetAttribute("WeatherAmbienceVolume", 0)
		self.Root:SetAttribute("VehicleLoopPeakVolume", 0)
	end
	return self.Muted
end

function AudioController:ForceMix(mixId)
	if not studioAutomationAllowed() then
		return false
	end
	if mixId == "AUTO" then
		self.ForcedMix = nil
	elseif self.Spec.Mix[mixId] then
		self.ForcedMix = mixId
	else
		return false
	end
	if self.Root then
		self.Root:SetAttribute("ForcedMix", self.ForcedMix or "AUTO")
	end
	self:_setMix(self:_desiredMix())
	return true
end

function AudioController:_recordSfx(slotId, position)
	local root = self.Root
	if not root then
		return
	end
	root:SetAttribute("LastSfxId", slotId)
	root:SetAttribute("LastSfxPosition", if typeof(position) == "Vector3" then position else Vector3.zero)
	root:SetAttribute("SfxEventSerial", (root:GetAttribute("SfxEventSerial") or 0) + 1)
end

function AudioController:_playSfx(slotId, position)
	local slot = self.Spec.Sfx[slotId]
	if not slot then
		return
	end
	self:_recordSfx(slotId, position)
	local maxDistance = tonumber(slot.MaxDistance) or 0
	local audible = self:_positionAudible(position, maxDistance)
	if audible and slotId ~= "REVIVE_COMPLETE" and slotId ~= "BASE_CAPTURE" then
		self:BumpCombat()
	end
	if not audible or self.Muted or not self.Output or not self.Spec.IsValidAssetId(slot.AssetId) then
		return
	end

	local lifetime = math.max(1, tonumber(slot.Lifetime) or 6)
	local audioPlayer = Instance.new("AudioPlayer")
	audioPlayer.Name = "SFX_" .. slotId
	audioPlayer.Asset = slot.AssetId
	audioPlayer.AutoLoad = true
	audioPlayer.Looping = false
	audioPlayer.Volume = math.clamp((tonumber(slot.Volume) or 1) * (tonumber(self.Spec.MasterVolume) or 1), 0, 1)

	local owner
	if maxDistance > 0 and typeof(position) == "Vector3" then
		local anchor = Instance.new("Part")
		anchor.Name = "TriFrontAudioEmitter"
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Position = position
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.CastShadow = false
		anchor.Transparency = 1
		anchor.Parent = Workspace
		local emitter = Instance.new("AudioEmitter")
		emitter.Name = "Emitter"
		setAcousticSimulation(emitter)
		setInteractionGroup(emitter, self.Spec.InteractionGroup)
		pcall(function()
			emitter:SetDistanceAttenuation({
				[0] = 1,
				[maxDistance * 0.35] = 0.72,
				[maxDistance] = 0,
			})
		end)
		emitter.Parent = anchor
		audioPlayer.Parent = anchor
		self:_makeWire(audioPlayer, emitter, anchor, "EmitterWire")
		owner = anchor
	else
		audioPlayer.Parent = self.Root
		self:_makeWire(audioPlayer, self.Output, audioPlayer, "OutputWire")
		owner = audioPlayer
	end
	self:_claimVoice(slotId, owner)
	Debris:AddItem(owner, lifetime)
	local endedConnection
	endedConnection = audioPlayer.Ended:Connect(function()
		if endedConnection then
			endedConnection:Disconnect()
		end
		self:_releaseVoice(slotId, owner)
	end)
	if self.Root then
		self.Root:SetAttribute("PlayedSfxSerial", (self.Root:GetAttribute("PlayedSfxSerial") or 0) + 1)
	end
	pcall(function()
		audioPlayer:Play()
	end)
end

function AudioController:_buildGraph()
	local oldRoot = SoundService:FindFirstChild("TriFrontAudio")
	if oldRoot then
		oldRoot:Destroy()
	end
	local camera = Workspace.CurrentCamera
	if camera then
		local oldListener = camera:FindFirstChild("TriFrontAudioListener")
		if oldListener then
			oldListener:Destroy()
		end
	end

	local root = Instance.new("Folder")
	root.Name = "TriFrontAudio"
	root.Parent = SoundService
	self.Root = root
	local total, valid = self.Spec.CountAssets()
	local sourceMasters = self.Spec.CountSourceMasters()
	local sourceAssets = self.Spec.CountSourceAssets()
	root:SetAttribute("ModernAudio", true)
	root:SetAttribute("Status", self.GameState:GetAttribute("AudioStatus") or "MISSING_ASSETS")
	root:SetAttribute("ConfiguredAssetCount", total)
	root:SetAttribute("ValidAssetCount", valid)
	root:SetAttribute("SourceMasterCount", sourceMasters)
	root:SetAttribute("SourceAssetCount", sourceAssets)
	root:SetAttribute("Muted", self.Muted)
	root:SetAttribute("Mix", self.CurrentMix)
	root:SetAttribute("ForcedMix", "AUTO")
	root:SetAttribute("ActiveWeatherId", self.GameState:GetAttribute("WeatherId") or "CLEAR")
	root:SetAttribute("LastSfxId", "")
	root:SetAttribute("LastSfxPosition", Vector3.zero)
	root:SetAttribute("SfxEventSerial", 0)
	root:SetAttribute("PlayedSfxSerial", 0)
	root:SetAttribute("EffectiveMasterVolume", 0)
	root:SetAttribute("AmbientMusicVolume", 0)
	root:SetAttribute("CombatMusicVolume", 0)
	root:SetAttribute("VictoryMusicVolume", 0)
	root:SetAttribute("WeatherAmbienceVolume", 0)
	root:SetAttribute("VehicleLoopSpecVersion", self.Spec.Version)
	root:SetAttribute("VehicleLoopMaximumTracked", self.Spec.VehicleLoopRuntime.MaxTrackedVehicles)
	root:SetAttribute("VehicleLoopRefreshSeconds", self.Spec.VehicleLoopRuntime.RefreshSeconds)
	root:SetAttribute("VehicleLoopFadeSeconds", self.Spec.VehicleLoopRuntime.FadeSeconds)

	local output = Instance.new("AudioDeviceOutput")
	output.Name = "DeviceOutput"
	output.Player = self.Player
	output.Parent = root
	self.Output = output
	self:_ensureListener()

	for _, slotId in self.Spec.MusicOrder do
		local player = self:_makeLoopPlayer("Music", slotId, self.Spec.Music[slotId])
		if player then
			self.MusicPlayers[slotId] = player
		end
	end
	for _, slotId in self.Spec.AmbienceOrder do
		local player = self:_makeLoopPlayer("Ambience", slotId, self.Spec.Ambience[slotId])
		if player then
			self.AmbiencePlayers[slotId] = player
		end
	end
	root:SetAttribute("GraphReady", self.Output ~= nil and self.Listener ~= nil and self.ListenerWire ~= nil)
	self:_refreshGraphMetrics()
end

function AudioController:Start()
	if self.Started then
		return
	end
	self.Started = true
	self:_buildGraph()

	table.insert(self.Connections, Workspace.DescendantAdded:Connect(function(instance)
		task.defer(function()
			if self.Started and instance.Parent then
				self:_considerVehicleLoopInstance(instance)
			end
		end)
	end))
	for _, instance in Workspace:GetDescendants() do
		if instance:IsA("Model") then
			self:_considerVehicleLoopInstance(instance)
		end
	end

	local automation = self.Gui:FindFirstChild("AudioAutomation")
	if automation then
		automation:Destroy()
	end
	automation = Instance.new("BindableFunction")
	automation.Name = "AudioAutomation"
	(automation :: BindableFunction).OnInvoke = function(action, value)
		if action == "Read" then
			return self:_readState()
		elseif action == "ToggleMute" then
			self:ToggleMute()
			return self:_readState()
		elseif action == "ForceMix" then
			if typeof(value) ~= "string" or not self:ForceMix(value) then
				error("Audio ForceMix rejected")
			end
			return self:_readState()
		elseif action == "InspectSpatialGraph" then
			return self:_inspectSpatialGraph()
		end
		error("Unknown audio automation action: " .. tostring(action))
	end
	automation.Parent = self.Gui
	self.Automation = automation

	table.insert(self.Connections, RunService.RenderStepped:Connect(function(dt)
		self:_update(dt)
	end))
	table.insert(self.Connections, self.Player:GetAttributeChangedSignal("LastDamageAt"):Connect(function()
		self:BumpCombat()
	end))
	table.insert(self.Connections, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		self:_ensureListener()
	end))
	table.insert(self.Connections, self.Remotes.ShotFX.OnClientEvent:Connect(function(origin, _hitPosition, _teamId, weaponType)
		local slotId = if weaponType == "Tank" then "TANK_SHOT" else if weaponType == "Jet" then "JET_SHOT" else "RIFLE_SHOT"
		self:_playSfx(slotId, origin)
	end))
	table.insert(self.Connections, self.Remotes.AudioEvent.OnClientEvent:Connect(function(slotId, position)
		if typeof(slotId) == "string" then
			self:_playSfx(slotId, position)
		end
	end))
	self:_update(1)
end

function AudioController:Destroy()
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	table.clear(self.Connections)
	for slotId, voices in self.ActiveSfx do
		for _, owner in voices do
			if owner.Parent then
				owner:Destroy()
			end
		end
		self.ActiveSfx[slotId] = nil
	end
	local vehicleModels = {}
	for model in self.VehicleLoopRecords do
		table.insert(vehicleModels, model)
	end
	for _, model in vehicleModels do
		self:_untrackVehicleLoop(model)
	end
	self.VehicleLoopAccumulator = 0
	if self.Automation then
		self.Automation:Destroy()
		self.Automation = nil
	end
	if self.Listener then
		self.Listener:Destroy()
		self.Listener = nil
	end
	if self.Root then
		self.Root:Destroy()
		self.Root = nil
	end
	self.Output = nil
	self.ListenerWire = nil
	self.Started = false
end

return AudioController
