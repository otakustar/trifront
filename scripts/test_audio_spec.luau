local AudioSpec = require("../src/shared/AudioSpec")

assert(AudioSpec.Version == 2, "audio version mismatch")
assert(AudioSpec.Style == "CINEMATIC_MILITARY_ELECTRONIC", "audio style mismatch")
assert(AudioSpec.InteractionGroup == "TriFrontAudioV1", "audio interaction group mismatch")
assert(AudioSpec.MaxVoicesPerSlot == 6, "audio voice cap mismatch")
assert(AudioSpec.SourceManifestVersion == 1, "audio source manifest version mismatch")
assert(AudioSpec.BattlefieldSourceManifestVersion == 2, "battlefield audio source manifest version mismatch")
assert(AudioSpec.ReleaseQuality.Version == 2, "audio release quality version mismatch")
assert(AudioSpec.ReleaseQuality.SourceGate == "MASTERING_ACCEPTED", "audio source quality gate mismatch")
assert(AudioSpec.ReleaseQuality.ReportFile == "artifacts/audio/trifront_audio_release_report.json", "audio release report path mismatch")
assert(AudioSpec.ReleaseQuality.RequiredSourceAssets == 16, "audio release source count mismatch")
assert(AudioSpec.ReleaseQuality.MaxBytesExclusive == 20000000, "audio release byte gate mismatch")
assert(AudioSpec.ReleaseQuality.MaxDurationSecondsExclusive == 420, "audio release duration gate mismatch")
assert(AudioSpec.ReleaseQuality.MaxSampleRate == 48000, "audio release sample rate gate mismatch")
assert(AudioSpec.ReleaseQuality.RequiredBitDepth == 16, "audio release bit depth gate mismatch")
assert(table.concat(AudioSpec.ReleaseQuality.AcceptedSourceChannels, ",") == "1,2", "audio release channel gate mismatch")
assert(AudioSpec.IsValidAssetId("rbxassetid://12345"), "valid audio id rejected")
assert(not AudioSpec.IsValidAssetId(""), "empty audio id accepted")
assert(not AudioSpec.IsValidAssetId("12345"), "bare audio id accepted")
assert(not AudioSpec.IsValidAssetId("rbxassetid://12"), "short audio id accepted")
local total, valid = AudioSpec.CountAssets()
assert(total == 16, "audio slot count mismatch")
assert(valid == 0 or valid == total, "partial audio asset catalog accepted")
assert(AudioSpec.CountSourceMasters() == 3, "original music master count mismatch")
assert(AudioSpec.CountSourceAssets() == 16, "original audio source asset count mismatch")
local expectedCurrentStatus = if valid == 0 then "MASTERING_READY_UPLOAD_REQUIRED" else "CONFIGURED_IDS_RUNTIME_PENDING"
assert(AudioSpec.ResolveReleaseStatus() == expectedCurrentStatus, "current audio release status mismatch")
assert(AudioSpec.ResolveReleaseStatus(15, 0, 16) == "SOURCE_INCOMPLETE", "incomplete source release status mismatch")
assert(AudioSpec.ResolveReleaseStatus(17, 0, 16) == "SOURCE_COUNT_MISMATCH", "extra source release status mismatch")
assert(AudioSpec.ResolveReleaseStatus(16, 0, 15) == "SLOT_COUNT_MISMATCH", "slot mismatch release status mismatch")
assert(AudioSpec.ResolveReleaseStatus(16, 1, 16) == "PARTIAL_ASSET_IDS", "partial audio release status mismatch")
assert(AudioSpec.ResolveReleaseStatus(16, 16, 16) == "CONFIGURED_IDS_RUNTIME_PENDING", "configured audio release status mismatch")
assert(AudioSpec.ResolveReleaseStatus(16, 17, 16) == "INVALID_COUNTS", "invalid audio release counts accepted")
assert(AudioSpec.ResolveReleaseStatus(16, nil, 16) == "INVALID_COUNTS", "partial audio release override accepted")
local configuredAssetIds = {}
local function assertAssetState(slot, slotId)
	if valid == 0 then
		assert(slot.AssetId == "", "unuploaded source received a Roblox id: " .. slotId)
	else
		assert(AudioSpec.IsValidAssetId(slot.AssetId), "configured source has invalid Roblox id: " .. slotId)
		assert(configuredAssetIds[slot.AssetId] == nil, "configured sources share a Roblox id: " .. slotId)
		configuredAssetIds[slot.AssetId] = slotId
	end
end
for _, slotId in AudioSpec.MusicOrder do
	local slot = AudioSpec.Music[slotId]
	assert(AudioSpec.IsValidSourceMaster(slot), "invalid original music source: " .. slotId)
	assertAssetState(slot, slotId)
	assert(slot.Looping == true, "music master must be loopable: " .. slotId)
end
assert(AudioSpec.Music.AMBIENT.DurationSeconds == 24 and AudioSpec.Music.AMBIENT.Bpm == 80, "ambient master metadata mismatch")
assert(AudioSpec.Music.COMBAT.DurationSeconds == 24 and AudioSpec.Music.COMBAT.Bpm == 120, "combat master metadata mismatch")
assert(AudioSpec.Music.VICTORY.DurationSeconds == 12 and AudioSpec.Music.VICTORY.Bpm == 100, "victory master metadata mismatch")
assert(table.concat(AudioSpec.AmbienceOrder, ",") == "CLEAR,OVERCAST,DUST_FRONT", "weather ambience ids mismatch")
for _, slotId in AudioSpec.AmbienceOrder do
	local slot = AudioSpec.Ambience[slotId]
	assert(AudioSpec.IsValidSourceAsset(slot), "invalid original ambience source: " .. slotId)
	assertAssetState(slot, slotId)
	assert(slot.Looping == true and slot.DurationSeconds == 16, "weather ambience loop metadata mismatch: " .. slotId)
end
assert(table.concat(AudioSpec.VehicleLoopOrder, ",") == "TANK_ENGINE,JET_ENGINE,JET_AFTERBURNER", "vehicle loop ids mismatch")
assert(AudioSpec.VehicleLoopRuntime.RefreshSeconds == 0.1, "vehicle loop refresh mismatch")
assert(AudioSpec.VehicleLoopRuntime.FadeSeconds == 0.22, "vehicle loop fade mismatch")
assert(AudioSpec.VehicleLoopRuntime.MaxTrackedVehicles == 6, "vehicle loop cap mismatch")
assert(AudioSpec.VehicleLoopRuntime.TankReferenceSpeed == 62, "tank audio reference speed mismatch")
assert(AudioSpec.VehicleLoopRuntime.JetReferenceSpeed == 210, "jet audio reference speed mismatch")
for _, slotId in AudioSpec.VehicleLoopOrder do
	local slot = AudioSpec.VehicleLoops[slotId]
	assert(AudioSpec.IsValidSourceAsset(slot), "invalid original vehicle loop source: " .. slotId)
	assertAssetState(slot, slotId)
	assert(slot.Looping == true and slot.DurationSeconds == 8, "vehicle loop metadata mismatch: " .. slotId)
	assert(slot.MaxDistance > 0 and slot.Volume > 0, "vehicle loop spatial mix mismatch: " .. slotId)
end
local tankMoving = AudioSpec.ResolveVehicleLoopState("Tank", 0.5, true, false, 1)
assert(tankMoving.Valid and tankMoving.BaseSlotId == "TANK_ENGINE", "tank vehicle loop resolution failed")
assert(math.abs(tankMoving.BaseGain - 0.66) < 0.000001, "tank moving gain mismatch")
assert(math.abs(tankMoving.BasePlaybackSpeed - 1.02) < 0.000001, "tank moving pitch mismatch")
assert(tankMoving.BoostGain == 0 and tankMoving.BoostSlotId == "", "tank boost layer leaked")
local tankParked = AudioSpec.ResolveVehicleLoopState("Tank", 1, false, true, 1)
assert(tankParked.BaseGain == 0, "unoccupied tank engine remained audible")
local tankDamaged = AudioSpec.ResolveVehicleLoopState("Tank", 1, true, false, 0)
assert(math.abs(tankDamaged.BaseGain - 0.82) < 0.000001, "damaged tank gain mismatch")
local jetBoost = AudioSpec.ResolveVehicleLoopState("Jet", 1, true, true, 1)
assert(jetBoost.Valid and jetBoost.BaseSlotId == "JET_ENGINE", "jet vehicle loop resolution failed")
assert(jetBoost.BoostSlotId == "JET_AFTERBURNER" and jetBoost.BoostGain == 1, "jet afterburner gain mismatch")
assert(math.abs(jetBoost.BasePlaybackSpeed - 1.35) < 0.000001, "jet engine pitch mismatch")
assert(math.abs(jetBoost.BoostPlaybackSpeed - 1.25) < 0.000001, "jet afterburner pitch mismatch")
local jetNoBoost = AudioSpec.ResolveVehicleLoopState("Jet", 0.5, true, false, 1)
assert(jetNoBoost.BoostGain == 0, "inactive jet afterburner remained audible")
local clampedJet = AudioSpec.ResolveVehicleLoopState("Jet", 99, true, true, -10)
assert(clampedJet.SpeedRatio == 1 and math.abs(clampedJet.BaseGain - 0.82) < 0.000001, "vehicle loop clamping failed")
local invalidVehicle = AudioSpec.ResolveVehicleLoopState("Boat", 1, true, true, 1)
assert(not invalidVehicle.Valid and invalidVehicle.BaseGain == 0 and invalidVehicle.BoostGain == 0, "invalid vehicle loop accepted")
local expectedSfxDurations = {
	RIFLE_SHOT = 1.2,
	TANK_SHOT = 3,
	JET_SHOT = 1.8,
	FRAG_EXPLOSION = 2.5,
	VEHICLE_EXPLOSION = 4,
	REVIVE_COMPLETE = 0.9,
	BASE_CAPTURE = 1.4,
}
for _, slotId in AudioSpec.SfxOrder do
	local slot = AudioSpec.Sfx[slotId]
	assert(AudioSpec.IsValidSourceAsset(slot), "invalid original sfx source: " .. slotId)
	assertAssetState(slot, slotId)
	assert(slot.DurationSeconds == expectedSfxDurations[slotId], "sfx duration metadata mismatch: " .. slotId)
end
assert(AudioSpec.Sfx.REVIVE_COMPLETE.MaxDistance == 0 and AudioSpec.Sfx.BASE_CAPTURE.MaxDistance == 0, "private/global 2D sfx mismatch")
assert(AudioSpec.Mix.CALM.AMBIENT == 1 and AudioSpec.Mix.COMBAT.COMBAT == 1 and AudioSpec.Mix.VICTORY.VICTORY == 1, "audio mix mismatch")

print(string.format("AUDIO_SPEC_OK slots=%d valid_ids=%d source_masters=%d source_assets=%d quality=v%d status=%s style=%s", total, valid, AudioSpec.CountSourceMasters(), AudioSpec.CountSourceAssets(), AudioSpec.ReleaseQuality.Version, AudioSpec.ResolveReleaseStatus(), AudioSpec.Style))
