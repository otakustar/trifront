"""Generate deterministic, sample-free TriFront ambience and battlefield SFX.

The generator uses mathematical oscillators and seeded noise only. It does not
load recordings, model weights, network resources, or third-party samples.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import wave
from pathlib import Path

import numpy as np


SAMPLE_RATE = 32_000
BIT_DEPTH = 16
OUTPUT_DIR = Path(__file__).resolve().parents[1] / "artifacts" / "audio"
MANIFEST_PATH = OUTPUT_DIR / "trifront_battlefield_audio_manifest.json"
AUDIO_SPEC_PATH = OUTPUT_DIR.parents[1] / "src" / "shared" / "AudioSpec.luau"

TRACKS = {
    "CLEAR": {
        "group": "Ambience", "filename": "trifront_ambience_clear.wav",
        "title": "Open Frontline Air", "duration": 16.0, "channels": 2,
        "looping": True, "target_rms": -24.0, "generator": "clear",
        "direction": "open wind, distant machinery, sparse synthetic bird calls",
    },
    "OVERCAST": {
        "group": "Ambience", "filename": "trifront_ambience_overcast.wav",
        "title": "Low Storm Front", "duration": 16.0, "channels": 2,
        "looping": True, "target_rms": -22.0, "generator": "overcast",
        "direction": "heavy wind, low thunder, muted battlefield pressure",
    },
    "DUST_FRONT": {
        "group": "Ambience", "filename": "trifront_ambience_dust_front.wav",
        "title": "Dust Wall", "duration": 16.0, "channels": 2,
        "looping": True, "target_rms": -20.0, "generator": "dust",
        "direction": "sand gusts, filtered air pressure, synthetic metal rattles",
    },
    "TANK_ENGINE": {
        "group": "VehicleLoops", "filename": "trifront_vehicle_tank_engine.wav",
        "title": "Armored Diesel Powerpack", "duration": 8.0, "channels": 1,
        "looping": True, "target_rms": -17.0, "generator": "tank_engine",
        "direction": "low armored diesel pulse, track vibration, mechanical harmonics",
    },
    "JET_ENGINE": {
        "group": "VehicleLoops", "filename": "trifront_vehicle_jet_engine.wav",
        "title": "Tactical Turbofan", "duration": 8.0, "channels": 1,
        "looping": True, "target_rms": -16.0, "generator": "jet_engine",
        "direction": "layered turbine whine, compressed air and distant low thrust",
    },
    "JET_AFTERBURNER": {
        "group": "VehicleLoops", "filename": "trifront_vehicle_jet_afterburner.wav",
        "title": "Afterburner Roar", "duration": 8.0, "channels": 1,
        "looping": True, "target_rms": -14.0, "generator": "jet_afterburner",
        "direction": "wide synthetic thrust roar, low pressure and controlled crackle",
    },
    "RIFLE_SHOT": {
        "group": "Sfx", "filename": "trifront_sfx_rifle_shot.wav",
        "title": "AR-27 Rifle Shot", "duration": 1.2, "channels": 1,
        "looping": False, "peak": 0.82, "generator": "rifle",
        "direction": "sharp rifle crack, body pressure, short mechanical tail",
    },
    "TANK_SHOT": {
        "group": "Sfx", "filename": "trifront_sfx_tank_shot.wav",
        "title": "Main Cannon Report", "duration": 3.0, "channels": 1,
        "looping": False, "peak": 0.88, "generator": "tank",
        "direction": "heavy cannon pressure wave, low body, debris tail",
    },
    "JET_SHOT": {
        "group": "Sfx", "filename": "trifront_sfx_jet_shot.wav",
        "title": "Jet Cannon Burst", "duration": 1.8, "channels": 1,
        "looping": False, "peak": 0.84, "generator": "jet",
        "direction": "rapid aircraft cannon burst with compressed air tail",
    },
    "FRAG_EXPLOSION": {
        "group": "Sfx", "filename": "trifront_sfx_frag_explosion.wav",
        "title": "M67 Fragmentation", "duration": 2.5, "channels": 1,
        "looping": False, "peak": 0.86, "generator": "frag",
        "direction": "compact blast, pressure body, synthetic debris scatter",
    },
    "VEHICLE_EXPLOSION": {
        "group": "Sfx", "filename": "trifront_sfx_vehicle_explosion.wav",
        "title": "Vehicle Destruction", "duration": 4.0, "channels": 1,
        "looping": False, "peak": 0.88, "generator": "vehicle",
        "direction": "large fuel-metal blast, secondary burst, long low tail",
    },
    "REVIVE_COMPLETE": {
        "group": "Sfx", "filename": "trifront_sfx_revive_complete.wav",
        "title": "Revive Confirmed", "duration": 0.9, "channels": 2,
        "looping": False, "peak": 0.58, "generator": "revive",
        "direction": "clean rising medical-electronic confirmation",
    },
    "BASE_CAPTURE": {
        "group": "Sfx", "filename": "trifront_sfx_base_capture.wav",
        "title": "Base Secured", "duration": 1.4, "channels": 2,
        "looping": False, "peak": 0.66, "generator": "capture",
        "direction": "short faction-neutral objective resolve",
    },
}


def rng_for(slot: str) -> np.random.Generator:
    digest = hashlib.sha256(("TriFrontAudioV1:" + slot).encode("utf-8")).digest()
    return np.random.default_rng(int.from_bytes(digest[:8], "little"))


def periodic_noise(rng: np.random.Generator, frames: int, cutoff_hz: float, slope: float = 1.0) -> np.ndarray:
    frequencies = np.fft.rfftfreq(frames, 1 / SAMPLE_RATE)
    phases = rng.uniform(0, 2 * math.pi, frequencies.size)
    amplitudes = 1 / (1 + (frequencies / max(cutoff_hz, 1)) ** (2 * slope))
    amplitudes[0] = 0
    spectrum = amplitudes * np.exp(1j * phases)
    noise = np.fft.irfft(spectrum, n=frames)
    peak = float(np.max(np.abs(noise)))
    return noise / max(peak, 1e-12)


def filtered_noise(rng: np.random.Generator, frames: int, width: int) -> np.ndarray:
    source = rng.standard_normal(frames + width - 1)
    kernel = np.ones(width, dtype=np.float64) / width
    signal = np.convolve(source, kernel, mode="valid")
    peak = float(np.max(np.abs(signal)))
    return signal / max(peak, 1e-12)


def sweep(frequency_start: float, frequency_end: float, duration: float, phase: float = 0) -> np.ndarray:
    frames = max(1, int(round(duration * SAMPLE_RATE)))
    time = np.arange(frames, dtype=np.float64) / SAMPLE_RATE
    rate = (frequency_end - frequency_start) / max(duration, 1e-9)
    return np.sin(phase + 2 * math.pi * (frequency_start * time + 0.5 * rate * time**2))


def tone(frequency: float, duration: float, phase: float = 0) -> np.ndarray:
    frames = max(1, int(round(duration * SAMPLE_RATE)))
    time = np.arange(frames, dtype=np.float64) / SAMPLE_RATE
    return np.sin(phase + 2 * math.pi * frequency * time)


def envelope(frames: int, attack: float, release: float) -> np.ndarray:
    result = np.ones(frames, dtype=np.float64)
    attack_frames = min(max(1, int(round(attack * SAMPLE_RATE))), frames)
    release_frames = min(max(1, int(round(release * SAMPLE_RATE))), frames)
    result[:attack_frames] *= np.sin(np.linspace(0, math.pi / 2, attack_frames)) ** 2
    result[-release_frames:] *= np.sin(np.linspace(math.pi / 2, 0, release_frames)) ** 2
    return result


def decay(frames: int, rate: float) -> np.ndarray:
    return np.exp(-np.arange(frames, dtype=np.float64) / SAMPLE_RATE * rate)


def add(bus: np.ndarray, signal: np.ndarray, start: float = 0, amplitude: float = 1, pan: float = 0) -> None:
    first = max(0, int(round(start * SAMPLE_RATE)))
    count = min(signal.size, bus.shape[0] - first)
    if count <= 0:
        return
    signal = signal[:count] * amplitude
    if bus.ndim == 1:
        bus[first : first + count] += signal
        return
    angle = (float(np.clip(pan, -1, 1)) + 1) * math.pi / 4
    bus[first : first + count, 0] += signal * math.cos(angle)
    bus[first : first + count, 1] += signal * math.sin(angle)


def thunder(rng: np.random.Generator, duration: float) -> np.ndarray:
    frames = int(round(duration * SAMPLE_RATE))
    body = filtered_noise(rng, frames, 80) * decay(frames, 1.7)
    low = sweep(82, 27, duration) * decay(frames, 1.25)
    return body * 0.55 + low * 0.75


def explosion(rng: np.random.Generator, duration: float, weight: float = 1.0) -> np.ndarray:
    frames = int(round(duration * SAMPLE_RATE))
    crack = rng.standard_normal(frames) * decay(frames, 18)
    pressure = filtered_noise(rng, frames, 42) * decay(frames, 2.6)
    low = sweep(128 * weight, 30, duration) * decay(frames, 2.1)
    return crack * 0.28 + pressure * 0.68 + low * 0.75


def generate_clear(spec: dict) -> np.ndarray:
    frames = int(spec["duration"] * SAMPLE_RATE)
    left_rng, right_rng, detail_rng = rng_for("CLEAR_L"), rng_for("CLEAR_R"), rng_for("CLEAR_D")
    bus = np.zeros((frames, 2), dtype=np.float64)
    time = np.arange(frames) / SAMPLE_RATE
    gust = 0.65 + 0.2 * np.sin(2 * math.pi * time / 8) + 0.12 * np.sin(2 * math.pi * time / 3.2)
    bus[:, 0] = periodic_noise(left_rng, frames, 900, 1.1) * gust * 0.22
    bus[:, 1] = periodic_noise(right_rng, frames, 1050, 1.1) * np.roll(gust, frames // 9) * 0.22
    bus += (np.sin(2 * math.pi * 47 * time) * 0.025)[:, None]
    for start, pan in ((2.7, -0.7), (7.2, 0.65), (12.4, -0.25)):
        chirp = sweep(2100, 3250, 0.16) * envelope(int(0.16 * SAMPLE_RATE), 0.025, 0.08)
        add(bus, chirp, start, 0.055, pan)
        add(bus, chirp[::-1], start + 0.19, 0.035, pan * 0.8)
    for start in (1.0, 5.0, 9.0, 13.0):
        pulse = thunder(detail_rng, 0.55) * 0.05
        add(bus, pulse, start, 1, -0.2 if int(start) % 2 else 0.2)
    return bus


def generate_overcast(spec: dict) -> np.ndarray:
    frames = int(spec["duration"] * SAMPLE_RATE)
    left_rng, right_rng, thunder_rng = rng_for("OVERCAST_L"), rng_for("OVERCAST_R"), rng_for("OVERCAST_T")
    bus = np.zeros((frames, 2), dtype=np.float64)
    time = np.arange(frames) / SAMPLE_RATE
    gust = 0.72 + 0.25 * np.sin(2 * math.pi * time / 5.33) ** 2
    bus[:, 0] = periodic_noise(left_rng, frames, 1250, 0.95) * gust * 0.31
    bus[:, 1] = periodic_noise(right_rng, frames, 1150, 0.95) * np.roll(gust, frames // 6) * 0.31
    bus += (np.sin(2 * math.pi * 34 * time) * (0.04 + 0.02 * np.sin(2 * math.pi * time / 8)))[:, None]
    add(bus, thunder(thunder_rng, 4.2), 3.1, 0.30, -0.4)
    add(bus, thunder(thunder_rng, 3.4), 10.8, 0.23, 0.55)
    return bus


def generate_dust(spec: dict) -> np.ndarray:
    frames = int(spec["duration"] * SAMPLE_RATE)
    left_rng, right_rng, detail_rng = rng_for("DUST_L"), rng_for("DUST_R"), rng_for("DUST_D")
    bus = np.zeros((frames, 2), dtype=np.float64)
    time = np.arange(frames) / SAMPLE_RATE
    gust = 0.62 + 0.34 * np.sin(2 * math.pi * time / 4) ** 2
    bus[:, 0] = periodic_noise(left_rng, frames, 2400, 0.75) * gust * 0.35
    bus[:, 1] = periodic_noise(right_rng, frames, 2050, 0.75) * np.roll(gust, frames // 8) * 0.35
    pressure = periodic_noise(detail_rng, frames, 280, 1.4) * 0.15
    bus += pressure[:, None]
    for index, start in enumerate((1.8, 4.2, 7.9, 11.1, 14.0)):
        frames_hit = int(0.22 * SAMPLE_RATE)
        hit = detail_rng.standard_normal(frames_hit) * decay(frames_hit, 22)
        hit += sweep(780 + index * 60, 390, 0.22) * decay(frames_hit, 15) * 0.35
        add(bus, hit, start, 0.11, -0.75 + (index % 3) * 0.75)
    return bus


def generate_tank_engine(spec: dict) -> np.ndarray:
    frames = int(spec["duration"] * SAMPLE_RATE)
    time = np.arange(frames, dtype=np.float64) / SAMPLE_RATE
    rng = rng_for("TANK_ENGINE")
    combustion = (
        np.sin(2 * math.pi * 28 * time)
        + np.sin(2 * math.pi * 56 * time + 0.25) * 0.48
        + np.sin(2 * math.pi * 84 * time + 0.7) * 0.24
    )
    load = 0.72 + 0.14 * np.sin(2 * math.pi * time / 4) + 0.08 * np.sin(2 * math.pi * time / 2)
    drivetrain = np.sin(2 * math.pi * 168 * time + 0.4) * (0.12 + 0.05 * np.sin(2 * math.pi * time))
    track_vibration = periodic_noise(rng, frames, 1150, 1.05) * (
        0.18 + 0.06 * np.sin(2 * math.pi * 7 * time) ** 2
    )
    return combustion * load * 0.48 + drivetrain + track_vibration


def generate_jet_engine(spec: dict) -> np.ndarray:
    frames = int(spec["duration"] * SAMPLE_RATE)
    time = np.arange(frames, dtype=np.float64) / SAMPLE_RATE
    rng = rng_for("JET_ENGINE")
    turbine = (
        np.sin(2 * math.pi * 96 * time)
        + np.sin(2 * math.pi * 192 * time + 0.35) * 0.52
        + np.sin(2 * math.pi * 384 * time + 0.8) * 0.26
        + np.sin(2 * math.pi * 768 * time + 1.1) * 0.12
    )
    spool = 0.62 + 0.08 * np.sin(2 * math.pi * time / 4) + 0.04 * np.sin(2 * math.pi * time / 2)
    air = periodic_noise(rng, frames, 3400, 0.82) * (
        0.32 + 0.07 * np.sin(2 * math.pi * time / 4 + 0.5)
    )
    low_thrust = np.sin(2 * math.pi * 48 * time + 0.2) * 0.24
    return turbine * spool * 0.30 + air + low_thrust


def generate_jet_afterburner(spec: dict) -> np.ndarray:
    frames = int(spec["duration"] * SAMPLE_RATE)
    time = np.arange(frames, dtype=np.float64) / SAMPLE_RATE
    roar_rng = rng_for("JET_AFTERBURNER_ROAR")
    crackle_rng = rng_for("JET_AFTERBURNER_CRACKLE")
    pressure = (
        np.sin(2 * math.pi * 42 * time)
        + np.sin(2 * math.pi * 84 * time + 0.45) * 0.46
        + np.sin(2 * math.pi * 126 * time + 0.9) * 0.22
    )
    roar = periodic_noise(roar_rng, frames, 4300, 0.72) * (
        0.46 + 0.08 * np.sin(2 * math.pi * time / 2)
    )
    crackle = periodic_noise(crackle_rng, frames, 8200, 0.48) * (
        0.10 + 0.06 * np.sin(2 * math.pi * 6 * time) ** 2
    )
    return pressure * 0.38 + roar + crackle


def generate_rifle(spec: dict) -> np.ndarray:
    rng = rng_for("RIFLE_SHOT")
    frames = int(spec["duration"] * SAMPLE_RATE)
    bus = np.zeros(frames, dtype=np.float64)
    crack_frames = int(0.18 * SAMPLE_RATE)
    crack = rng.standard_normal(crack_frames) * decay(crack_frames, 42)
    body = sweep(190, 62, 0.38) * decay(int(0.38 * SAMPLE_RATE), 12)
    tail = filtered_noise(rng, frames, 16) * decay(frames, 5.2)
    add(bus, crack, 0.002, 1.0)
    add(bus, body, 0.003, 0.72)
    add(bus, tail, 0.015, 0.22)
    click = tone(1900, 0.035) * decay(int(0.035 * SAMPLE_RATE), 58)
    add(bus, click, 0.095, 0.18)
    return bus


def generate_tank(spec: dict) -> np.ndarray:
    rng = rng_for("TANK_SHOT")
    frames = int(spec["duration"] * SAMPLE_RATE)
    bus = np.zeros(frames, dtype=np.float64)
    add(bus, explosion(rng, 2.7, 1.2), 0.002, 1.0)
    pressure = sweep(72, 23, 2.2) * decay(int(2.2 * SAMPLE_RATE), 1.4)
    add(bus, pressure, 0.0, 0.78)
    for index, start in enumerate((0.16, 0.29, 0.46, 0.71)):
        debris = rng.standard_normal(int(0.12 * SAMPLE_RATE)) * decay(int(0.12 * SAMPLE_RATE), 24 + index * 3)
        add(bus, debris, start, 0.12 - index * 0.015)
    return bus


def generate_jet(spec: dict) -> np.ndarray:
    rng = rng_for("JET_SHOT")
    frames = int(spec["duration"] * SAMPLE_RATE)
    bus = np.zeros(frames, dtype=np.float64)
    for index in range(8):
        start = index * 0.062
        shot_frames = int(0.16 * SAMPLE_RATE)
        shot = rng.standard_normal(shot_frames) * decay(shot_frames, 35)
        shot += sweep(260, 88, 0.16) * decay(shot_frames, 18) * 0.45
        add(bus, shot, start, 0.65 - index * 0.025)
    tail = filtered_noise(rng, frames, 25) * decay(frames, 2.8)
    add(bus, tail, 0.08, 0.24)
    return bus


def generate_frag(spec: dict) -> np.ndarray:
    rng = rng_for("FRAG_EXPLOSION")
    frames = int(spec["duration"] * SAMPLE_RATE)
    bus = np.zeros(frames, dtype=np.float64)
    add(bus, explosion(rng, 2.2, 0.9), 0.001, 0.95)
    for index in range(14):
        start = 0.08 + float(rng.uniform(0, 1.15))
        duration = 0.035 + float(rng.uniform(0, 0.08))
        debris_frames = int(duration * SAMPLE_RATE)
        debris = rng.standard_normal(debris_frames) * decay(debris_frames, 35 + index)
        add(bus, debris, start, 0.045 + float(rng.uniform(0, 0.055)))
    return bus


def generate_vehicle(spec: dict) -> np.ndarray:
    rng = rng_for("VEHICLE_EXPLOSION")
    frames = int(spec["duration"] * SAMPLE_RATE)
    bus = np.zeros(frames, dtype=np.float64)
    add(bus, explosion(rng, 3.8, 1.3), 0.001, 1.0)
    add(bus, explosion(rng, 2.8, 0.85), 0.48, 0.48)
    rumble = sweep(54, 18, 3.7) * decay(int(3.7 * SAMPLE_RATE), 0.85)
    add(bus, rumble, 0.05, 0.72)
    for index in range(18):
        start = 0.18 + float(rng.uniform(0, 2.4))
        duration = 0.04 + float(rng.uniform(0, 0.14))
        debris_frames = int(duration * SAMPLE_RATE)
        debris = rng.standard_normal(debris_frames) * decay(debris_frames, 22 + index)
        add(bus, debris, start, 0.035 + float(rng.uniform(0, 0.06)))
    return bus


def generate_revive(spec: dict) -> np.ndarray:
    bus = np.zeros((int(spec["duration"] * SAMPLE_RATE), 2), dtype=np.float64)
    for index, frequency in enumerate((660, 880, 1100)):
        duration = 0.22
        signal = (tone(frequency, duration) + tone(frequency * 2, duration) * 0.16)
        signal *= envelope(signal.size, 0.012, 0.07)
        add(bus, signal, 0.08 + index * 0.19, 0.32, -0.35 + index * 0.35)
    return bus


def generate_capture(spec: dict) -> np.ndarray:
    bus = np.zeros((int(spec["duration"] * SAMPLE_RATE), 2), dtype=np.float64)
    notes = ((392, 0.05, -0.45), (494, 0.23, 0.0), (587, 0.41, 0.45))
    for frequency, start, pan in notes:
        duration = 0.72
        signal = tone(frequency, duration) + tone(frequency * 1.5, duration) * 0.13
        signal *= envelope(signal.size, 0.018, 0.28)
        add(bus, signal, start, 0.36, pan)
    low = sweep(122, 78, 0.9) * envelope(int(0.9 * SAMPLE_RATE), 0.012, 0.35)
    add(bus, low, 0.03, 0.22, 0)
    return bus


GENERATORS = {
    "clear": generate_clear, "overcast": generate_overcast, "dust": generate_dust,
    "tank_engine": generate_tank_engine, "jet_engine": generate_jet_engine,
    "jet_afterburner": generate_jet_afterburner,
    "rifle": generate_rifle, "tank": generate_tank, "jet": generate_jet,
    "frag": generate_frag, "vehicle": generate_vehicle,
    "revive": generate_revive, "capture": generate_capture,
}


def master(audio: np.ndarray, spec: dict) -> np.ndarray:
    audio = audio.astype(np.float64, copy=True)
    audio -= np.mean(audio, axis=0, keepdims=audio.ndim == 2)
    audio = np.tanh(audio * 1.15)
    if spec["looping"]:
        rms = float(np.sqrt(np.mean(audio**2)))
        audio *= (10 ** (spec["target_rms"] / 20)) / max(rms, 1e-12)
        peak = float(np.max(np.abs(audio)))
        if peak > 0.82:
            audio *= 0.82 / peak
        audio[-1] = audio[0]
    else:
        fade_in = min(int(0.0015 * SAMPLE_RATE), audio.shape[0])
        fade_out = min(int(0.08 * SAMPLE_RATE), audio.shape[0])
        audio[:fade_in] *= np.linspace(0, 1, fade_in).reshape((-1, 1) if audio.ndim == 2 else (-1,))
        audio[-fade_out:] *= np.linspace(1, 0, fade_out).reshape((-1, 1) if audio.ndim == 2 else (-1,))
        peak = float(np.max(np.abs(audio)))
        audio *= spec["peak"] / max(peak, 1e-12)
        audio[0] = 0
        audio[-1] = 0
    return audio


def write_wav(path: Path, audio: np.ndarray) -> None:
    channels = 1 if audio.ndim == 1 else audio.shape[1]
    pcm = np.clip(audio * 32767, -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as stream:
        stream.setnchannels(channels)
        stream.setsampwidth(BIT_DEPTH // 8)
        stream.setframerate(SAMPLE_RATE)
        stream.writeframes(pcm.tobytes())


def inspect_wav(path: Path, spec: dict) -> dict[str, float | int | str | bool | None]:
    with wave.open(str(path), "rb") as stream:
        channels = stream.getnchannels()
        sample_width = stream.getsampwidth()
        sample_rate = stream.getframerate()
        frame_count = stream.getnframes()
        raw = stream.readframes(frame_count)
    audio = np.frombuffer(raw, dtype="<i2").reshape(-1, channels).astype(np.float64) / 32768
    duration = frame_count / sample_rate
    peak = float(np.max(np.abs(audio)))
    rms = float(np.sqrt(np.mean(audio**2)))
    dc = float(np.max(np.abs(np.mean(audio, axis=0))))
    seam_jump = float(np.max(np.abs(audio[0] - audio[-1])))
    correlation = float(np.corrcoef(audio[:, 0], audio[:, 1])[0, 1]) if channels == 2 else None
    assert channels == spec["channels"] and sample_width == BIT_DEPTH // 8 and sample_rate == SAMPLE_RATE
    assert abs(duration - spec["duration"]) <= 1 / SAMPLE_RATE
    assert 0.15 <= peak <= 0.90
    assert -48 <= 20 * math.log10(max(rms, 1e-12)) <= -7
    assert dc < 0.003
    assert path.stat().st_size < 20 * 1024 * 1024
    if spec["looping"]:
        assert seam_jump <= 1 / 32768
    else:
        assert float(np.max(np.abs(audio[-1]))) <= 1 / 32768
    if correlation is not None:
        assert abs(correlation) < 0.9999
    return {
        "sampleRate": sample_rate,
        "bitDepth": sample_width * 8,
        "channels": channels,
        "frames": frame_count,
        "durationSeconds": duration,
        "bytes": path.stat().st_size,
        "peakDbfs": 20 * math.log10(max(peak, 1e-12)),
        "rmsDbfs": 20 * math.log10(max(rms, 1e-12)),
        "dcOffset": dc,
        "seamJumpDbfs": 20 * math.log10(max(seam_jump, 1e-12)),
        "stereoCorrelation": correlation,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest().upper(),
    }


def generate_all() -> dict:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest = {
        "version": 2,
        "authorship": "Original deterministic procedural ambience, vehicle loops, and SFX for TriFront",
        "thirdPartySamples": False,
        "generator": "scripts/generate_original_battlefield_audio.py",
        "sampleRate": SAMPLE_RATE,
        "bitDepth": BIT_DEPTH,
        "tracks": {},
    }
    for slot, spec in TRACKS.items():
        audio = master(GENERATORS[spec["generator"]](spec), spec)
        path = OUTPUT_DIR / spec["filename"]
        write_wav(path, audio)
        metrics = inspect_wav(path, spec)
        manifest["tracks"][slot] = {
            "group": spec["group"],
            "title": spec["title"],
            "file": path.relative_to(OUTPUT_DIR.parents[1]).as_posix(),
            "looping": spec["looping"],
            "styleDirection": spec["direction"],
            **metrics,
        }
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return manifest


def verify_existing() -> dict:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    assert manifest["version"] == 2
    assert manifest["thirdPartySamples"] is False
    assert manifest["generator"] == "scripts/generate_original_battlefield_audio.py"
    assert set(manifest["tracks"]) == set(TRACKS)
    for slot, spec in TRACKS.items():
        path = OUTPUT_DIR / spec["filename"]
        metrics = inspect_wav(path, spec)
        entry = manifest["tracks"][slot]
        assert entry["group"] == spec["group"]
        assert entry["file"] == path.relative_to(OUTPUT_DIR.parents[1]).as_posix()
        assert entry["durationSeconds"] == spec["duration"]
        assert entry["channels"] == spec["channels"]
        assert entry["looping"] == spec["looping"]
        assert entry["sha256"] == metrics["sha256"]
    verify_audio_spec_contract(manifest)
    return manifest


def verify_audio_spec_contract(manifest: dict) -> None:
    source = AUDIO_SPEC_PATH.read_text(encoding="utf-8")
    for slot, spec in TRACKS.items():
        match = re.search(rf"\n\t\t{re.escape(slot)} = \{{(.*?)\n\t\t\}},", source, re.DOTALL)
        assert match is not None, f"AudioSpec source block missing: {slot}"
        block = match.group(1)
        entry = manifest["tracks"][slot]
        duration = int(spec["duration"]) if float(spec["duration"]).is_integer() else spec["duration"]
        assert f'SourceFile = "{entry["file"]}"' in block
        assert f'SourceSha256 = "{entry["sha256"]}"' in block
        assert f"DurationSeconds = {duration}" in block
        assert "Original = true" in block


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    manifest = verify_existing() if args.verify_only else generate_all()
    ambience = sum(track["group"] == "Ambience" for track in manifest["tracks"].values())
    vehicle_loops = sum(track["group"] == "VehicleLoops" for track in manifest["tracks"].values())
    sfx = sum(track["group"] == "Sfx" for track in manifest["tracks"].values())
    total_bytes = sum(track["bytes"] for track in manifest["tracks"].values())
    print(
        "ORIGINAL_BATTLEFIELD_AUDIO_OK "
        f"tracks={len(manifest['tracks'])} ambience={ambience} "
        f"vehicle_loops={vehicle_loops} sfx={sfx} bytes={total_bytes}"
    )


if __name__ == "__main__":
    main()
