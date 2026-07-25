--!strict

local AudioService = {}
AudioService.__index = AudioService

function AudioService.new(config, gameState)
	local self = setmetatable({}, AudioService)
	self.Config = config
	self.GameState = gameState
	return self
end

function AudioService:Start()
	local total, valid = self.Config.Audio.CountAssets()
	local status = if valid == total then "CONFIGURED_IDS" else if valid > 0 then "PARTIAL_IDS" else "MISSING_ASSETS"
	local sourceMasters = self.Config.Audio.CountSourceMasters()
	local sourceAssets = self.Config.Audio.CountSourceAssets()
	local releaseStatus = self.Config.Audio.ResolveReleaseStatus(sourceAssets, valid, total)
	self.GameState:SetAttribute("AudioVersion", self.Config.Audio.Version)
	self.GameState:SetAttribute("AudioStyle", self.Config.Audio.Style)
	self.GameState:SetAttribute("AudioConfiguredAssetCount", total)
	self.GameState:SetAttribute("AudioValidAssetCount", valid)
	self.GameState:SetAttribute("AudioStatus", status)
	self.GameState:SetAttribute("AudioSourceManifestVersion", self.Config.Audio.SourceManifestVersion)
	self.GameState:SetAttribute("AudioSourceMasterCount", sourceMasters)
	self.GameState:SetAttribute("AudioBattlefieldSourceManifestVersion", self.Config.Audio.BattlefieldSourceManifestVersion)
	self.GameState:SetAttribute("AudioSourceAssetCount", sourceAssets)
	self.GameState:SetAttribute("AudioReleaseQualityVersion", self.Config.Audio.ReleaseQuality.Version)
	self.GameState:SetAttribute("AudioReleaseSourceGate", self.Config.Audio.ReleaseQuality.SourceGate)
	self.GameState:SetAttribute("AudioReleaseRequiredSourceAssetCount", self.Config.Audio.ReleaseQuality.RequiredSourceAssets)
	self.GameState:SetAttribute("AudioReleaseStatus", releaseStatus)
	self.GameState:SetAttribute("AudioServiceReady", true)
end

return AudioService
