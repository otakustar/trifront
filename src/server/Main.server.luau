--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.GameConfig)
local servicesFolder = script.Parent.Services
local TeamService = require(servicesFolder.TeamService)
local MapService = require(servicesFolder.MapService)
local CaptureService = require(servicesFolder.CaptureService)
local CombatService = require(servicesFolder.CombatService)
local LoadoutService = require(servicesFolder.LoadoutService)
local InfantryMovementService = require(servicesFolder.InfantryMovementService)
local MovementIntegrityService = require(servicesFolder.MovementIntegrityService)
local LagCompensationService = require(servicesFolder.LagCompensationService)
local EconomyService = require(servicesFolder.EconomyService)
local ShopService = require(servicesFolder.ShopService)
local PersistenceService = require(servicesFolder.PersistenceService)
local ThrowableService = require(servicesFolder.ThrowableService)
local VehicleService = require(servicesFolder.VehicleService)
local SpotService = require(servicesFolder.SpotService)
local ReviveService = require(servicesFolder.ReviveService)
local SquadService = require(servicesFolder.SquadService)
local SquadDeployService = require(servicesFolder.SquadDeployService)
local DestructionService = require(servicesFolder.DestructionService)
local RoundService = require(servicesFolder.RoundService)
local WeatherService = require(servicesFolder.WeatherService)
local AudioService = require(servicesFolder.AudioService)
local MonetizationService = require(servicesFolder.MonetizationService)
local RemoteGuardService = require(servicesFolder.RemoteGuardService)
local DamageFeedbackService = require(servicesFolder.DamageFeedbackService)

Players.RespawnTime = 4

local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end

local remotes = {}
for _, remoteName in Config.RemoteNames do
	local remote = remotesFolder:FindFirstChild(remoteName)
	if not remote or not remote:IsA("RemoteEvent") then
		if remote then
			remote:Destroy()
		end
		remote = Instance.new("RemoteEvent")
		remote.Name = remoteName
		remote.Parent = remotesFolder
	end
	remotes[remoteName] = remote
end

for _, remoteName in Config.RemoteFunctionNames do
	local remote = remotesFolder:FindFirstChild(remoteName)
	if not remote or not remote:IsA("RemoteFunction") then
		if remote then
			remote:Destroy()
		end
		remote = Instance.new("RemoteFunction")
		remote.Name = remoteName
		remote.Parent = remotesFolder
	end
	remotes[remoteName] = remote
end

local gameState = ReplicatedStorage:FindFirstChild("GameState")
if not gameState then
	gameState = Instance.new("Folder")
	gameState.Name = "GameState"
	gameState.Parent = ReplicatedStorage
end

local teamService = TeamService.new(Config)
teamService:CreateTeams()

local mapService = MapService.new(Config, gameState)
mapService:Build()
teamService:SetSpawnProvider(function(teamId)
	return mapService:GetSpawnForTeam(teamId)
end)

local weatherService = WeatherService.new(Config, gameState, remotes)
local destructionService = DestructionService.new(Config, gameState, mapService)
local audioService = AudioService.new(Config, gameState)
local monetizationService = MonetizationService.new(Config, gameState)
local remoteGuardService = RemoteGuardService.new(Config, gameState)
local damageFeedbackService = DamageFeedbackService.new(Config, gameState, remotes)

local economyService = EconomyService.new(Config, teamService, gameState)
economyService:SetKillFeedRemote(remotes.KillFeed)
teamService:SetEconomyService(economyService)
local shopService = ShopService.new(Config, gameState, remotes, economyService)
local persistenceService = PersistenceService.new(Config, gameState, economyService, shopService)
monetizationService:SetPersistenceService(persistenceService)
local vehicleService = VehicleService.new(Config, gameState, mapService, teamService, remotes)
vehicleService:SetEconomyService(economyService)
vehicleService:SetShopService(shopService)
local loadoutService = LoadoutService.new(Config, remotes)
loadoutService:SetShopService(shopService)
local infantryMovementService = InfantryMovementService.new(Config, gameState, remotes)
local movementIntegrityService = MovementIntegrityService.new(Config, gameState)
local lagCompensationService = LagCompensationService.new(Config, gameState, teamService, loadoutService)
loadoutService:SetInfantryMovementService(infantryMovementService)
local combatService = CombatService.new(Config, gameState, teamService, loadoutService, remotes)
local reviveService = ReviveService.new(Config, gameState, teamService, economyService, remotes)
local squadService = SquadService.new(Config, gameState, teamService)
local squadDeployService = SquadDeployService.new(Config, gameState, teamService, remotes)
local spotService = SpotService.new(Config, gameState, teamService, economyService, remotes)
local throwableService = ThrowableService.new(Config, gameState, teamService, shopService, combatService, remotes)
squadDeployService:SetMovementIntegrityService(movementIntegrityService)
combatService:SetMovementIntegrityService(movementIntegrityService)
vehicleService:SetMovementIntegrityService(movementIntegrityService)
throwableService:SetMovementIntegrityService(movementIntegrityService)
spotService:SetMovementIntegrityService(movementIntegrityService)
throwableService:SetEconomyService(economyService)
throwableService:SetDestructionService(destructionService)
throwableService:SetInfantryMovementService(infantryMovementService)
loadoutService:SetCharacterCommittedCallback(function(player, character)
	combatService:InitializeCommittedCharacter(player, character)
	throwableService:InitializeCommittedCharacter(player, character)
end)
combatService:SetEconomyService(economyService)
combatService:SetDamageFeedbackService(damageFeedbackService)
combatService:SetVehicleService(vehicleService)
combatService:SetSpotService(spotService)
combatService:SetReviveService(reviveService)
combatService:SetInfantryMovementService(infantryMovementService)
combatService:SetLagCompensationService(lagCompensationService)
reviveService:SetInfantryMovementService(infantryMovementService)
reviveService:SetMovementIntegrityService(movementIntegrityService)
reviveService:SetSpotService(spotService)
vehicleService:SetSpotService(spotService)
vehicleService:SetDestructionService(destructionService)
vehicleService:SetDamageFeedbackService(damageFeedbackService)
for _, guardedService in {
	shopService,
	vehicleService,
	loadoutService,
	combatService,
	reviveService,
	squadDeployService,
	spotService,
	throwableService,
	infantryMovementService,
} do
	guardedService:SetRemoteGuard(remoteGuardService)
end
local captureService = CaptureService.new(Config, mapService, teamService, combatService, vehicleService)
captureService:SetEconomyService(economyService)
captureService:SetMovementIntegrityService(movementIntegrityService)
local roundService = RoundService.new(
	Config,
	gameState,
	mapService,
	teamService,
	captureService,
	combatService,
	vehicleService,
	economyService,
	remotes
)
roundService:SetDestructionService(destructionService)
roundService:SetShopService(shopService)

remoteGuardService:Start()
damageFeedbackService:Start()
persistenceService:Start()
audioService:Start()
monetizationService:Start()
destructionService:Start()
weatherService:Start()
economyService:Start()
shopService:Start()
infantryMovementService:Start()
teamService:Start()
movementIntegrityService:Start()
throwableService:Start()
loadoutService:Start()
lagCompensationService:Start()
squadService:Start()
squadDeployService:Start()
spotService:Start()
reviveService:Start()
combatService:Start()
vehicleService:Start()
roundService:Start()
captureService:Start()

print(string.format("[%s] Server vertical slice started", Config.GameName))
