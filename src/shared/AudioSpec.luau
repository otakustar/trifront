--!strict

local AudioSpec = {
	Version = 2,
	Style = "CINEMATIC_MILITARY_ELECTRONIC",
	MasterVolume = 1,
	CrossfadeSeconds = 2,
	CombatHoldSeconds = 8,
	MaxVoicesPerSlot = 6,
	InteractionGroup = "TriFrontAudioV1",
	SourceManifestVersion = 1,
	BattlefieldSourceManifestVersion = 2,
	ReleaseQuality = {
		Version = 2,
		SourceGate = "MASTERING_ACCEPTED",
		ReportFile = "artifacts/audio/trifront_audio_release_report.json",
		RequiredSourceAssets = 16,
		MaxBytesExclusive = 20000000,
		MaxDurationSecondsExclusive = 420,
		MaxSampleRate = 48000,
		RequiredBitDepth = 16,
		AcceptedSourceChannels = { 1, 2 },
	},
	MusicOrder = { "AMBIENT", "COMBAT", "VICTORY" },
	AmbienceOrder = { "CLEAR", "OVERCAST", "DUST_FRONT" },
	VehicleLoopOrder = { "TANK_ENGINE", "JET_ENGINE", "JET_AFTERBURNER" },
	SfxOrder = { "RIFLE_SHOT", "TANK_SHOT", "JET_SHOT", "FRAG_EXPLOSION", "VEHICLE_EXPLOSION", "REVIVE_COMPLETE", "BASE_CAPTURE" },
	VehicleLoopRuntime = {
		RefreshSeconds = 0.1,
		FadeSeconds = 0.22,
		MaxTrackedVehicles = 6,
		TankReferenceSpeed = 62,
		JetReferenceSpeed = 210,
	},
	Music = {
		AMBIENT = {
			AssetId = "", Volume = 0.24, Looping = true,
			SourceFile = "artifacts/audio/trifront_ambient_frontline.wav",
			SourceSha256 = "366BC6D625E1481951A747D59FB846C4F874A418F6CD048E9D38173D31D95A5D",
			DurationSeconds = 24, Bpm = 80, Original = true,
		},
		COMBAT = {
			AssetId = "", Volume = 0.34, Looping = true,
			SourceFile = "artifacts/audio/trifront_combat_vector.wav",
			SourceSha256 = "C84356845936BD92EE3AB1DE40415DDA1C15E6733045A2323F3BF497A708DC8A",
			DurationSeconds = 24, Bpm = 120, Original = true,
		},
		VICTORY = {
			AssetId = "", Volume = 0.42, Looping = true,
			SourceFile = "artifacts/audio/trifront_victory_signal.wav",
			SourceSha256 = "0FD4F730516B7182807EAE50F484FE7DFDC9D8F624F8E0907F0984DAB9447FCE",
			DurationSeconds = 12, Bpm = 100, Original = true,
		},
	},
	Ambience = {
		CLEAR = {
			AssetId = "", Volume = 0.12, Looping = true,
			SourceFile = "artifacts/audio/trifront_ambience_clear.wav",
			SourceSha256 = "77983F1332A00AA90927F7B27CC10F52A80479E39B2A10255CC30A3342C7AFFD",
			DurationSeconds = 16, Original = true,
		},
		OVERCAST = {
			AssetId = "", Volume = 0.16, Looping = true,
			SourceFile = "artifacts/audio/trifront_ambience_overcast.wav",
			SourceSha256 = "F5634CE75626916529C78AE093A5461EF19131F9F7D0299C5689A11502806F01",
			DurationSeconds = 16, Original = true,
		},
		DUST_FRONT = {
			AssetId = "", Volume = 0.22, Looping = true,
			SourceFile = "artifacts/audio/trifront_ambience_dust_front.wav",
			SourceSha256 = "710A225647A1F3FE588AA1E2586E447B32B21DD177CE5E19B7709B64CA17AB1A",
			DurationSeconds = 16, Original = true,
		},
	},
	VehicleLoops = {
		TANK_ENGINE = {
			AssetId = "", Volume = 0.46, MaxDistance = 420, Looping = true,
			SourceFile = "artifacts/audio/trifront_vehicle_tank_engine.wav",
			SourceSha256 = "34C7EF9B1A4F3FF97A90D6D5E74CC1F94307F8BF655B6560E7D8DAD7E4B4D2D6",
			DurationSeconds = 8, Original = true,
		},
		JET_ENGINE = {
			AssetId = "", Volume = 0.5, MaxDistance = 820, Looping = true,
			SourceFile = "artifacts/audio/trifront_vehicle_jet_engine.wav",
			SourceSha256 = "0E5B4A8097CC1B957E6242A905D4FEA73CD50F3F380A721B02ECB1E730BB8265",
			DurationSeconds = 8, Original = true,
		},
		JET_AFTERBURNER = {
			AssetId = "", Volume = 0.62, MaxDistance = 900, Looping = true,
			SourceFile = "artifacts/audio/trifront_vehicle_jet_afterburner.wav",
			SourceSha256 = "1A04DB24AC4F3A0B3CAF427536F9D53423F7EF9FC91FC306301E50F91E2E6541",
			DurationSeconds = 8, Original = true,
		},
	},
	Sfx = {
		RIFLE_SHOT = {
			AssetId = "", Volume = 0.55, MaxDistance = 180, Lifetime = 5,
			SourceFile = "artifacts/audio/trifront_sfx_rifle_shot.wav",
			SourceSha256 = "9AE7804C8D5A93B2E7031CE2F47F6E4798B5E4B7F546175BCEF5E949FE88CDE5",
			DurationSeconds = 1.2, Original = true,
		},
		TANK_SHOT = {
			AssetId = "", Volume = 0.9, MaxDistance = 520, Lifetime = 8,
			SourceFile = "artifacts/audio/trifront_sfx_tank_shot.wav",
			SourceSha256 = "B67C2CAF91475C79EAC022DAA1AA7714BBEB595DC4476D891356DB8231482C83",
			DurationSeconds = 3, Original = true,
		},
		JET_SHOT = {
			AssetId = "", Volume = 0.7, MaxDistance = 620, Lifetime = 6,
			SourceFile = "artifacts/audio/trifront_sfx_jet_shot.wav",
			SourceSha256 = "D46CEEA9853CF209502B593391B3F68116609BF4F2026E14C3A5CE52EF697E5C",
			DurationSeconds = 1.8, Original = true,
		},
		FRAG_EXPLOSION = {
			AssetId = "", Volume = 0.85, MaxDistance = 340, Lifetime = 8,
			SourceFile = "artifacts/audio/trifront_sfx_frag_explosion.wav",
			SourceSha256 = "CE19BC8005CC1827073BC2157B4D4EB643FCFE0F1A542F977F219DFA3E2BFBDC",
			DurationSeconds = 2.5, Original = true,
		},
		VEHICLE_EXPLOSION = {
			AssetId = "", Volume = 1, MaxDistance = 560, Lifetime = 10,
			SourceFile = "artifacts/audio/trifront_sfx_vehicle_explosion.wav",
			SourceSha256 = "AA1C2A8619FB4D2901BFBF26305327BF2A489DCEF734C0A4B1E55C0E1248FB34",
			DurationSeconds = 4, Original = true,
		},
		REVIVE_COMPLETE = {
			AssetId = "", Volume = 0.5, MaxDistance = 0, Lifetime = 5,
			SourceFile = "artifacts/audio/trifront_sfx_revive_complete.wav",
			SourceSha256 = "0A6D2F48C50A4761FC2209949F792522D32D8DAA7221618EDB67DEDC582386D5",
			DurationSeconds = 0.9, Original = true,
		},
		BASE_CAPTURE = {
			AssetId = "", Volume = 0.65, MaxDistance = 0, Lifetime = 6,
			SourceFile = "artifacts/audio/trifront_sfx_base_capture.wav",
			SourceSha256 = "F5F34ACE6638536B89A4A79EA9A2462E9AAD9F861A466F79C01ED9D900A9205D",
			DurationSeconds = 1.4, Original = true,
		},
	},
	Mix = {
		CALM = { AMBIENT = 1, COMBAT = 0, VICTORY = 0 },
		COMBAT = { AMBIENT = 0.28, COMBAT = 1, VICTORY = 0 },
		VICTORY = { AMBIENT = 0, COMBAT = 0, VICTORY = 1 },
	},
}

function AudioSpec.IsValidAssetId(value)
	if typeof(value) ~= "string" then
		return false
	end
	local digits = string.match(value, "^rbxassetid://(%d+)$")
	if digits == nil or #digits < 5 then
		return false
	end
	local numericId = tonumber(digits)
	return numericId ~= nil and numericId > 0
end

function AudioSpec.CountAssets()
	local total = 0
	local valid = 0
	for _, id in AudioSpec.MusicOrder do
		total += 1
		if AudioSpec.IsValidAssetId(AudioSpec.Music[id].AssetId) then
			valid += 1
		end
	end
	for _, id in AudioSpec.AmbienceOrder do
		total += 1
		if AudioSpec.IsValidAssetId(AudioSpec.Ambience[id].AssetId) then
			valid += 1
		end
	end
	for _, id in AudioSpec.VehicleLoopOrder do
		total += 1
		if AudioSpec.IsValidAssetId(AudioSpec.VehicleLoops[id].AssetId) then
			valid += 1
		end
	end
	for _, id in AudioSpec.SfxOrder do
		total += 1
		if AudioSpec.IsValidAssetId(AudioSpec.Sfx[id].AssetId) then
			valid += 1
		end
	end
	return total, valid
end

function AudioSpec.IsValidSourceAsset(slot)
	return typeof(slot) == "table"
		and slot.Original == true
		and typeof(slot.SourceFile) == "string"
		and string.match(slot.SourceFile, "^artifacts/audio/[%w_%-]+%.wav$") ~= nil
		and typeof(slot.SourceSha256) == "string"
		and string.match(slot.SourceSha256, "^[0-9A-F]+$") ~= nil
		and #slot.SourceSha256 == 64
		and typeof(slot.DurationSeconds) == "number"
		and slot.DurationSeconds > 0
		and slot.DurationSeconds < AudioSpec.ReleaseQuality.MaxDurationSecondsExclusive
	end

function AudioSpec.IsValidSourceMaster(slot)
	return AudioSpec.IsValidSourceAsset(slot)
		and typeof(slot.Bpm) == "number"
		and slot.Bpm >= 40
		and slot.Bpm <= 240
end

function AudioSpec.CountSourceMasters()
	local count = 0
	for _, id in AudioSpec.MusicOrder do
		if AudioSpec.IsValidSourceMaster(AudioSpec.Music[id]) then
			count += 1
		end
	end
	return count
end

function AudioSpec.CountSourceAssets()
	local count = AudioSpec.CountSourceMasters()
	for _, id in AudioSpec.AmbienceOrder do
		if AudioSpec.IsValidSourceAsset(AudioSpec.Ambience[id]) then
			count += 1
		end
	end
	for _, id in AudioSpec.VehicleLoopOrder do
		if AudioSpec.IsValidSourceAsset(AudioSpec.VehicleLoops[id]) then
			count += 1
		end
	end
	for _, id in AudioSpec.SfxOrder do
		if AudioSpec.IsValidSourceAsset(AudioSpec.Sfx[id]) then
			count += 1
		end
	end
	return count
end

local function isFiniteNumber(value)
	return typeof(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
end

function AudioSpec.ResolveVehicleLoopState(vehicleType, speedRatio, occupied, afterburnerActive, healthRatio)
	local ratio = if isFiniteNumber(speedRatio) then math.clamp(speedRatio, 0, 1) else 0
	local health = if isFiniteNumber(healthRatio) then math.clamp(healthRatio, 0, 1) else 1
	local running = occupied == true
	local damageGain = 0.82 + health * 0.18
	if vehicleType == "Tank" then
		return {
			Valid = true,
			BaseSlotId = "TANK_ENGINE",
			BaseGain = if running then (0.32 + ratio * 0.68) * damageGain else 0,
			BasePlaybackSpeed = 0.78 + ratio * 0.48,
			BoostSlotId = "",
			BoostGain = 0,
			BoostPlaybackSpeed = 1,
			SpeedRatio = ratio,
		}
	elseif vehicleType == "Jet" then
		return {
			Valid = true,
			BaseSlotId = "JET_ENGINE",
			BaseGain = if running then (0.4 + ratio * 0.6) * damageGain else 0,
			BasePlaybackSpeed = 0.9 + ratio * 0.45,
			BoostSlotId = "JET_AFTERBURNER",
			BoostGain = if running and afterburnerActive == true
				then (0.58 + ratio * 0.42) * damageGain
				else 0,
			BoostPlaybackSpeed = 1.02 + ratio * 0.23,
			SpeedRatio = ratio,
		}
	end
	return {
		Valid = false,
		BaseSlotId = "",
		BaseGain = 0,
		BasePlaybackSpeed = 1,
		BoostSlotId = "",
		BoostGain = 0,
		BoostPlaybackSpeed = 1,
		SpeedRatio = 0,
	}
end

local function isWholeNonNegative(value)
	return typeof(value) == "number"
		and value >= 0
		and value < math.huge
		and value == math.floor(value)
end

function AudioSpec.ResolveReleaseStatus(sourceAssetsOverride, validAssetsOverride, totalAssetsOverride)
	local sourceAssets
	local validAssets
	local totalAssets
	if sourceAssetsOverride == nil and validAssetsOverride == nil and totalAssetsOverride == nil then
		sourceAssets = AudioSpec.CountSourceAssets()
		totalAssets, validAssets = AudioSpec.CountAssets()
	elseif sourceAssetsOverride ~= nil and validAssetsOverride ~= nil and totalAssetsOverride ~= nil then
		sourceAssets = sourceAssetsOverride
		validAssets = validAssetsOverride
		totalAssets = totalAssetsOverride
	else
		return "INVALID_COUNTS"
	end

	if not isWholeNonNegative(sourceAssets)
		or not isWholeNonNegative(validAssets)
		or not isWholeNonNegative(totalAssets)
		or validAssets > totalAssets
	then
		return "INVALID_COUNTS"
	end
	if sourceAssets < AudioSpec.ReleaseQuality.RequiredSourceAssets then
		return "SOURCE_INCOMPLETE"
	end
	if sourceAssets > AudioSpec.ReleaseQuality.RequiredSourceAssets then
		return "SOURCE_COUNT_MISMATCH"
	end
	if totalAssets ~= AudioSpec.ReleaseQuality.RequiredSourceAssets then
		return "SLOT_COUNT_MISMATCH"
	end
	if validAssets == 0 then
		return "MASTERING_READY_UPLOAD_REQUIRED"
	end
	if validAssets < totalAssets then
		return "PARTIAL_ASSET_IDS"
	end
	return "CONFIGURED_IDS_RUNTIME_PENDING"
end

return AudioSpec
