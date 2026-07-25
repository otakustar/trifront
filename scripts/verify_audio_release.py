from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import sys
import wave
from pathlib import Path
from typing import Any

import numpy as np


ROOT = Path(__file__).resolve().parents[1]
AUDIO_SPEC_PATH = ROOT / "src" / "shared" / "AudioSpec.luau"
MUSIC_MANIFEST_PATH = ROOT / "artifacts" / "audio" / "trifront_music_manifest.json"
BATTLEFIELD_MANIFEST_PATH = ROOT / "artifacts" / "audio" / "trifront_battlefield_audio_manifest.json"
REPORT_PATH = ROOT / "artifacts" / "audio" / "trifront_audio_release_report.json"

GROUPS = {
    "Music": ("AMBIENT", "COMBAT", "VICTORY"),
    "Ambience": ("CLEAR", "OVERCAST", "DUST_FRONT"),
    "VehicleLoops": ("TANK_ENGINE", "JET_ENGINE", "JET_AFTERBURNER"),
    "Sfx": (
        "RIFLE_SHOT",
        "TANK_SHOT",
        "JET_SHOT",
        "FRAG_EXPLOSION",
        "VEHICLE_EXPLOSION",
        "REVIVE_COMPLETE",
        "BASE_CAPTURE",
    ),
}
EXPECTED_CHANNELS = {
    "AMBIENT": 2,
    "COMBAT": 2,
    "VICTORY": 2,
    "CLEAR": 2,
    "OVERCAST": 2,
    "DUST_FRONT": 2,
    "TANK_ENGINE": 1,
    "JET_ENGINE": 1,
    "JET_AFTERBURNER": 1,
    "RIFLE_SHOT": 1,
    "TANK_SHOT": 1,
    "JET_SHOT": 1,
    "FRAG_EXPLOSION": 1,
    "VEHICLE_EXPLOSION": 1,
    "REVIVE_COMPLETE": 2,
    "BASE_CAPTURE": 2,
}

REQUIRED_SOURCE_ASSETS = 16
MAX_BYTES_EXCLUSIVE = 20_000_000
MAX_DURATION_SECONDS_EXCLUSIVE = 420
MAX_SAMPLE_RATE = 48_000
REQUIRED_BIT_DEPTH = 16
MAX_PEAK_DBFS = -1.0
MIN_RMS_DBFS = -48.0
MAX_RMS_DBFS = -7.0
MAX_DC_OFFSET = 0.003
MAX_SEAM_OR_TAIL_AMPLITUDE = 1 / 32768
MAX_ABS_STEREO_CORRELATION = 0.9999
OFFICIAL_REQUIREMENTS_URL = "https://create.roblox.com/docs/audio/assets"


class VerificationError(RuntimeError):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise VerificationError(message)


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest().upper()


def dbfs(amplitude: float) -> float:
    return 20 * math.log10(max(amplitude, 1e-12))


def rounded(value: float | None) -> float | None:
    return None if value is None else round(value, 9)


def load_manifest(path: Path, expected_version: int) -> dict[str, Any]:
    require(path.is_file(), f"manifest missing: {path.relative_to(ROOT)}")
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise VerificationError(f"manifest unreadable: {path.relative_to(ROOT)}: {error}") from error
    require(isinstance(data, dict), f"manifest root must be an object: {path.relative_to(ROOT)}")
    require(data.get("version") == expected_version, f"manifest version mismatch: {path.relative_to(ROOT)}")
    require(data.get("thirdPartySamples") is False, f"third-party sample flag must be false: {path.relative_to(ROOT)}")
    require(isinstance(data.get("tracks"), dict), f"manifest tracks missing: {path.relative_to(ROOT)}")
    return data


def extract_slot_block(source: str, slot: str) -> str:
    match = re.search(rf"\n\t\t{re.escape(slot)} = \{{(.*?)\n\t\t\}},", source, re.DOTALL)
    require(match is not None, f"AudioSpec slot block missing: {slot}")
    return match.group(1)


def extract_release_quality_block(source: str) -> str:
    match = re.search(r"\n\tReleaseQuality = \{(.*?)\n\t\},", source, re.DOTALL)
    require(match is not None, "AudioSpec ReleaseQuality block missing")
    return match.group(1)


def extract_luau_string(block: str, field: str, slot: str) -> str:
    match = re.search(rf"\b{re.escape(field)}\s*=\s*\"([^\"]*)\"", block)
    require(match is not None, f"AudioSpec {field} missing: {slot}")
    return match.group(1)


def extract_luau_number(block: str, field: str, slot: str) -> float:
    match = re.search(rf"\b{re.escape(field)}\s*=\s*(-?\d+(?:\.\d+)?)", block)
    require(match is not None, f"AudioSpec {field} missing: {slot}")
    return float(match.group(1))


def extract_luau_bool(block: str, field: str, slot: str) -> bool:
    match = re.search(rf"\b{re.escape(field)}\s*=\s*(true|false)", block)
    require(match is not None, f"AudioSpec {field} missing: {slot}")
    return match.group(1) == "true"


def is_valid_asset_id(value: str) -> bool:
    match = re.fullmatch(r"rbxassetid://(\d+)", value)
    return match is not None and len(match.group(1)) >= 5 and int(match.group(1)) > 0


def inspect_wav(path: Path) -> dict[str, Any]:
    require(path.is_file(), f"source WAV missing: {path.relative_to(ROOT)}")
    try:
        with wave.open(str(path), "rb") as stream:
            channels = stream.getnchannels()
            sample_width = stream.getsampwidth()
            sample_rate = stream.getframerate()
            frame_count = stream.getnframes()
            compression = stream.getcomptype()
            raw = stream.readframes(frame_count)
    except (OSError, wave.Error) as error:
        raise VerificationError(f"invalid WAV: {path.relative_to(ROOT)}: {error}") from error

    require(compression == "NONE", f"compressed WAV is not accepted: {path.relative_to(ROOT)}")
    require(sample_width == 2, f"WAV must be PCM16: {path.relative_to(ROOT)}")
    require(channels in (1, 2), f"WAV must be mono or stereo: {path.relative_to(ROOT)}")
    require(len(raw) == frame_count * channels * sample_width, f"WAV data length mismatch: {path.relative_to(ROOT)}")

    pcm = np.frombuffer(raw, dtype="<i2")
    require(pcm.size == frame_count * channels, f"WAV sample count mismatch: {path.relative_to(ROOT)}")
    audio = pcm.reshape(-1, channels).astype(np.float64) / 32768
    peak = float(np.max(np.abs(audio)))
    rms = float(np.sqrt(np.mean(audio**2)))
    dc_offset = float(np.max(np.abs(np.mean(audio, axis=0))))
    seam_jump = float(np.max(np.abs(audio[0] - audio[-1])))
    tail_amplitude = float(np.max(np.abs(audio[-1])))
    stereo_correlation = (
        float(np.corrcoef(audio[:, 0], audio[:, 1])[0, 1])
        if channels == 2
        else None
    )
    require(
        stereo_correlation is None or math.isfinite(stereo_correlation),
        f"invalid stereo correlation: {path.relative_to(ROOT)}",
    )

    return {
        "sampleRate": sample_rate,
        "bitDepth": sample_width * 8,
        "channels": channels,
        "frames": frame_count,
        "durationSeconds": frame_count / sample_rate,
        "bytes": path.stat().st_size,
        "peakDbfs": dbfs(peak),
        "rmsDbfs": dbfs(rms),
        "dcOffset": dc_offset,
        "seamJumpDbfs": dbfs(seam_jump),
        "seamJumpAmplitude": seam_jump,
        "tailSampleDbfs": dbfs(tail_amplitude),
        "tailSampleAmplitude": tail_amplitude,
        "stereoCorrelation": stereo_correlation,
        "clippedSampleCount": int(np.count_nonzero(np.abs(pcm.astype(np.int32)) >= 32767)),
        "sha256": sha256_file(path),
    }


def require_equal(actual: Any, expected: Any, label: str) -> None:
    require(actual == expected, f"{label}: expected {expected!r}, got {actual!r}")


def require_close(actual: float, expected: float, label: str, tolerance: float = 1e-9) -> None:
    require(
        math.isclose(actual, expected, rel_tol=0, abs_tol=tolerance),
        f"{label}: expected {expected!r}, got {actual!r}",
    )


def verify_manifest_metrics(slot: str, entry: dict[str, Any], measured: dict[str, Any]) -> None:
    for key in ("sampleRate", "bitDepth", "channels", "frames", "bytes", "sha256"):
        require_equal(measured[key], entry.get(key), f"{slot} manifest {key}")
    for key in ("durationSeconds", "peakDbfs", "rmsDbfs", "dcOffset", "seamJumpDbfs"):
        expected = entry.get(key)
        require(isinstance(expected, (int, float)), f"{slot} manifest {key} is not numeric")
        require_close(measured[key], float(expected), f"{slot} manifest {key}")
    expected_correlation = entry.get("stereoCorrelation")
    if expected_correlation is None:
        require(measured["stereoCorrelation"] is None, f"{slot} manifest stereoCorrelation mismatch")
    else:
        require(isinstance(expected_correlation, (int, float)), f"{slot} manifest stereoCorrelation is not numeric")
        require(measured["stereoCorrelation"] is not None, f"{slot} measured stereoCorrelation missing")
        require_close(
            measured["stereoCorrelation"],
            float(expected_correlation),
            f"{slot} manifest stereoCorrelation",
        )


def verify_mastering(slot: str, entry: dict[str, Any], measured: dict[str, Any]) -> None:
    require(measured["bytes"] < MAX_BYTES_EXCLUSIVE, f"{slot} exceeds the conservative 20 MB import gate")
    require(
        measured["durationSeconds"] < MAX_DURATION_SECONDS_EXCLUSIVE,
        f"{slot} reaches or exceeds the 7-minute import gate",
    )
    require(measured["sampleRate"] <= MAX_SAMPLE_RATE, f"{slot} exceeds 48 kHz")
    require(measured["bitDepth"] == REQUIRED_BIT_DEPTH, f"{slot} is not PCM16")
    require(measured["channels"] == EXPECTED_CHANNELS[slot], f"{slot} channel design mismatch")
    require(measured["peakDbfs"] <= MAX_PEAK_DBFS, f"{slot} peak exceeds -1 dBFS")
    require(MIN_RMS_DBFS <= measured["rmsDbfs"] <= MAX_RMS_DBFS, f"{slot} RMS is outside the source gate")
    require(measured["dcOffset"] < MAX_DC_OFFSET, f"{slot} DC offset exceeds the source gate")
    require(measured["clippedSampleCount"] == 0, f"{slot} contains clipped samples")
    if entry.get("looping") is True:
        require(
            measured["seamJumpAmplitude"] <= MAX_SEAM_OR_TAIL_AMPLITUDE,
            f"{slot} loop seam exceeds one PCM16 step",
        )
    else:
        require(
            measured["tailSampleAmplitude"] <= MAX_SEAM_OR_TAIL_AMPLITUDE,
            f"{slot} non-loop tail does not end at silence",
        )
    if measured["stereoCorrelation"] is not None:
        require(
            abs(measured["stereoCorrelation"]) < MAX_ABS_STEREO_CORRELATION,
            f"{slot} stereo channels are effectively identical",
        )


def resolve_release_status(source_assets: int, valid_asset_ids: int, total_assets: int) -> str:
    if source_assets < REQUIRED_SOURCE_ASSETS:
        return "SOURCE_INCOMPLETE"
    if source_assets > REQUIRED_SOURCE_ASSETS:
        return "SOURCE_COUNT_MISMATCH"
    if total_assets != REQUIRED_SOURCE_ASSETS:
        return "SLOT_COUNT_MISMATCH"
    if valid_asset_ids == 0:
        return "MASTERING_READY_UPLOAD_REQUIRED"
    if valid_asset_ids < total_assets:
        return "PARTIAL_ASSET_IDS"
    return "CONFIGURED_IDS_RUNTIME_PENDING"


def build_report() -> dict[str, Any]:
    music_manifest = load_manifest(MUSIC_MANIFEST_PATH, 1)
    battlefield_manifest = load_manifest(BATTLEFIELD_MANIFEST_PATH, 2)
    music_tracks = music_manifest["tracks"]
    battlefield_tracks = battlefield_manifest["tracks"]

    require(set(music_tracks) == set(GROUPS["Music"]), "music manifest slot set mismatch")
    require(
        set(battlefield_tracks)
        == set(GROUPS["Ambience"]) | set(GROUPS["VehicleLoops"]) | set(GROUPS["Sfx"]),
        "battlefield manifest slot set mismatch",
    )

    try:
        audio_spec_source = AUDIO_SPEC_PATH.read_text(encoding="utf-8")
    except OSError as error:
        raise VerificationError(f"AudioSpec unreadable: {error}") from error
    release_quality = extract_release_quality_block(audio_spec_source)
    require_equal(extract_luau_number(release_quality, "Version", "ReleaseQuality"), 2, "ReleaseQuality Version")
    require_equal(
        extract_luau_string(release_quality, "SourceGate", "ReleaseQuality"),
        "MASTERING_ACCEPTED",
        "ReleaseQuality SourceGate",
    )
    require_equal(
        extract_luau_string(release_quality, "ReportFile", "ReleaseQuality"),
        REPORT_PATH.relative_to(ROOT).as_posix(),
        "ReleaseQuality ReportFile",
    )
    quality_numbers = {
        "RequiredSourceAssets": REQUIRED_SOURCE_ASSETS,
        "MaxBytesExclusive": MAX_BYTES_EXCLUSIVE,
        "MaxDurationSecondsExclusive": MAX_DURATION_SECONDS_EXCLUSIVE,
        "MaxSampleRate": MAX_SAMPLE_RATE,
        "RequiredBitDepth": REQUIRED_BIT_DEPTH,
    }
    for field, expected in quality_numbers.items():
        require_equal(
            extract_luau_number(release_quality, field, "ReleaseQuality"),
            expected,
            f"ReleaseQuality {field}",
        )
    require(
        re.search(r"\bAcceptedSourceChannels\s*=\s*\{\s*1\s*,\s*2\s*\}", release_quality) is not None,
        "ReleaseQuality AcceptedSourceChannels mismatch",
    )

    report_assets: list[dict[str, Any]] = []
    source_hashes: set[str] = set()
    configured_ids: list[str] = []
    total_bytes = 0

    for group, slots in GROUPS.items():
        for slot in slots:
            entry = music_tracks[slot] if group == "Music" else battlefield_tracks[slot]
            require(isinstance(entry, dict), f"manifest entry must be an object: {slot}")
            if group != "Music":
                require_equal(entry.get("group"), group, f"{slot} manifest group")
            require(entry.get("looping") in (True, False), f"{slot} manifest looping flag missing")

            block = extract_slot_block(audio_spec_source, slot)
            source_file = extract_luau_string(block, "SourceFile", slot)
            source_sha = extract_luau_string(block, "SourceSha256", slot)
            source_duration = extract_luau_number(block, "DurationSeconds", slot)
            original = extract_luau_bool(block, "Original", slot)
            asset_id = extract_luau_string(block, "AssetId", slot)

            require(original, f"AudioSpec source is not marked original: {slot}")
            require_equal(source_file, entry.get("file"), f"{slot} AudioSpec SourceFile")
            require_equal(source_sha, entry.get("sha256"), f"{slot} AudioSpec SourceSha256")
            require_close(source_duration, float(entry.get("durationSeconds")), f"{slot} AudioSpec DurationSeconds")

            relative_path = Path(*Path(source_file.replace("\\", "/")).parts)
            source_path = (ROOT / relative_path).resolve()
            try:
                source_path.relative_to(ROOT.resolve())
            except ValueError as error:
                raise VerificationError(f"source path escapes repository: {slot}") from error

            measured = inspect_wav(source_path)
            verify_manifest_metrics(slot, entry, measured)
            verify_mastering(slot, entry, measured)
            require_equal(measured["sha256"], source_sha, f"{slot} AudioSpec source hash")
            require(measured["sha256"] not in source_hashes, f"duplicate source master hash: {slot}")
            source_hashes.add(measured["sha256"])

            if asset_id != "":
                require(is_valid_asset_id(asset_id), f"invalid Roblox asset ID format: {slot}")
                configured_ids.append(asset_id)

            total_bytes += measured["bytes"]
            report_assets.append(
                {
                    "group": group,
                    "slot": slot,
                    "sourceFile": source_file,
                    "sha256": measured["sha256"],
                    "durationSeconds": rounded(measured["durationSeconds"]),
                    "bytes": measured["bytes"],
                    "sampleRate": measured["sampleRate"],
                    "bitDepth": measured["bitDepth"],
                    "channels": measured["channels"],
                    "looping": entry["looping"],
                    "assetIdConfigured": asset_id != "",
                    "quality": {
                        "peakDbfs": rounded(measured["peakDbfs"]),
                        "rmsDbfs": rounded(measured["rmsDbfs"]),
                        "dcOffset": rounded(measured["dcOffset"]),
                        "seamJumpDbfs": rounded(measured["seamJumpDbfs"]),
                        "tailSampleDbfs": rounded(measured["tailSampleDbfs"]),
                        "stereoCorrelation": rounded(measured["stereoCorrelation"]),
                        "clippedSampleCount": measured["clippedSampleCount"],
                        "status": "PASS",
                    },
                }
            )

    require(len(report_assets) == REQUIRED_SOURCE_ASSETS, "source asset count mismatch")
    require(len(source_hashes) == REQUIRED_SOURCE_ASSETS, "source masters must have unique hashes")
    require(len(configured_ids) == len(set(configured_ids)), "configured Roblox asset IDs must be unique")

    valid_ids = len(configured_ids)
    release_status = resolve_release_status(len(report_assets), valid_ids, len(report_assets))
    id_gate = "MISSING" if valid_ids == 0 else "PARTIAL" if valid_ids < len(report_assets) else "CONFIGURED_FORMAT_ONLY"
    id_blocker = "ROBLOX_ASSET_IDS_MISSING" if valid_ids == 0 else "ROBLOX_ASSET_IDS_INCOMPLETE"
    blocking_gates = []
    if valid_ids < len(report_assets):
        blocking_gates.append(id_blocker)
    blocking_gates.extend(
        (
            "ROBLOX_PERMISSION_MODERATION_UNVERIFIED",
            "RUNTIME_LOAD_UNVERIFIED",
            "HUMAN_LISTEN_UNVERIFIED",
        )
    )

    return {
        "schemaVersion": 2,
        "status": release_status,
        "masteringReady": True,
        "releaseReady": False,
        "counts": {
            "slots": len(report_assets),
            "musicMasters": len(GROUPS["Music"]),
            "vehicleLoopMasters": len(GROUPS["VehicleLoops"]),
            "sourceAssets": len(report_assets),
            "uniqueSourceHashes": len(source_hashes),
            "configuredAssetIds": valid_ids,
            "totalBytes": total_bytes,
        },
        "constraints": {
            "source": OFFICIAL_REQUIREMENTS_URL,
            "maxBytesExclusive": MAX_BYTES_EXCLUSIVE,
            "maxDurationSecondsExclusive": MAX_DURATION_SECONDS_EXCLUSIVE,
            "maxSampleRate": MAX_SAMPLE_RATE,
            "requiredBitDepth": REQUIRED_BIT_DEPTH,
            "acceptedSourceChannels": [1, 2],
            "maxPeakDbfs": MAX_PEAK_DBFS,
            "rmsDbfsRangeInclusive": [MIN_RMS_DBFS, MAX_RMS_DBFS],
            "maxDcOffsetExclusive": MAX_DC_OFFSET,
            "maxLoopSeamOrTailAmplitude": MAX_SEAM_OR_TAIL_AMPLITUDE,
            "maxAbsoluteStereoCorrelationExclusive": MAX_ABS_STEREO_CORRELATION,
        },
        "manifests": {
            "music": {
                "file": MUSIC_MANIFEST_PATH.relative_to(ROOT).as_posix(),
                "version": music_manifest["version"],
                "sha256": sha256_file(MUSIC_MANIFEST_PATH),
            },
            "battlefield": {
                "file": BATTLEFIELD_MANIFEST_PATH.relative_to(ROOT).as_posix(),
                "version": battlefield_manifest["version"],
                "sha256": sha256_file(BATTLEFIELD_MANIFEST_PATH),
            },
        },
        "gates": {
            "localMastering": "PASS",
            "robloxAssetIds": id_gate,
            "permissionModeration": "UNVERIFIED",
            "runtimeLoad": "UNVERIFIED",
            "humanListening": "UNVERIFIED",
        },
        "blockingGates": blocking_gates,
        "assets": report_assets,
    }


def report_bytes(report: dict[str, Any]) -> bytes:
    return (json.dumps(report, indent=2, ensure_ascii=False) + "\n").encode("utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify TriFront's complete original-audio release source gate.")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--verify-only", action="store_true", help="Verify sources and require the committed report to match.")
    mode.add_argument("--write-report", action="store_true", help="Verify sources and update the deterministic report.")
    args = parser.parse_args()

    try:
        report = build_report()
        expected = report_bytes(report)
        if args.write_report:
            REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
            REPORT_PATH.write_bytes(expected)
            report_mode = "written"
        else:
            require(REPORT_PATH.is_file(), "release report missing; run with --write-report")
            require(REPORT_PATH.read_bytes() == expected, "release report is stale; run with --write-report")
            report_mode = "verified"
    except VerificationError as error:
        print(f"AUDIO_RELEASE_GATE_FAIL {error}", file=sys.stderr)
        return 1

    digest = hashlib.sha256(expected).hexdigest().upper()
    counts = report["counts"]
    print(
        "AUDIO_RELEASE_GATE_OK "
        f"slots={counts['slots']} mastering=pass "
        f"ids={counts['configuredAssetIds']}/{counts['slots']} "
        f"status={report['status']} release_ready=false "
        f"bytes={counts['totalBytes']} report={report_mode}/{digest}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
