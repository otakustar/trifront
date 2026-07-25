"""Generate deterministic, sample-free TriFront music masters.

The output is original procedural synthesis. It uses no external recordings,
models, network access, or third-party musical material.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import wave
from pathlib import Path

import numpy as np


SAMPLE_RATE = 32_000
BIT_DEPTH = 16
CHANNELS = 2
OUTPUT_DIR = Path(__file__).resolve().parents[1] / "artifacts" / "audio"
MANIFEST_PATH = OUTPUT_DIR / "trifront_music_manifest.json"
RNG = np.random.default_rng(0x54524946)


TRACKS = {
    "AMBIENT": {
        "filename": "trifront_ambient_frontline.wav",
        "title": "Quiet Frontline",
        "duration": 24.0,
        "bpm": 80,
        "looping": True,
        "target_rms": -17.0,
        "generator": "ambient",
        "direction": "restrained military-electronic pulse with distant brass",
    },
    "COMBAT": {
        "filename": "trifront_combat_vector.wav",
        "title": "Three-Way Vector",
        "duration": 24.0,
        "bpm": 120,
        "looping": True,
        "target_rms": -15.0,
        "generator": "combat",
        "direction": "hybrid percussion, distorted pulse, short brass stabs",
    },
    "VICTORY": {
        "filename": "trifront_victory_signal.wav",
        "title": "All Bases Signal",
        "duration": 12.0,
        "bpm": 100,
        "looping": True,
        "target_rms": -12.0,
        "generator": "victory",
        "direction": "concise triumphant military-electronic resolve",
    },
}


def midi_frequency(note: int) -> float:
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def envelope(length: int, attack: int, release: int) -> np.ndarray:
    env = np.ones(length, dtype=np.float64)
    attack = min(max(1, attack), length)
    release = min(max(1, release), length)
    env[:attack] = np.sin(np.linspace(0, math.pi / 2, attack, endpoint=True)) ** 2
    env[-release:] *= np.sin(np.linspace(math.pi / 2, 0, release, endpoint=True)) ** 2
    return env


def waveform(kind: str, frequency: float, time: np.ndarray) -> np.ndarray:
    phase = 2 * math.pi * frequency * time
    if kind == "bass":
        return np.sin(phase) + 0.26 * np.sin(2 * phase) + 0.08 * np.sin(3 * phase)
    if kind == "brass":
        return sum(np.sin(h * phase) / (h ** 1.25) for h in range(1, 7))
    if kind == "pulse":
        return np.sin(phase) + 0.36 * np.sin(3 * phase) + 0.15 * np.sin(5 * phase)
    return np.sin(phase) + 0.12 * np.sin(2 * phase)


def add_tone(
    bus: np.ndarray,
    start: float,
    duration: float,
    note: int,
    amplitude: float,
    pan: float,
    kind: str = "soft",
    attack: float = 0.04,
    release: float = 0.08,
) -> None:
    first = max(0, int(round(start * SAMPLE_RATE)))
    count = min(int(round(duration * SAMPLE_RATE)), bus.shape[0] - first)
    if count <= 1:
        return
    time = np.arange(count, dtype=np.float64) / SAMPLE_RATE
    signal = waveform(kind, midi_frequency(note), time)
    signal *= envelope(count, int(attack * SAMPLE_RATE), int(release * SAMPLE_RATE))
    signal *= amplitude / max(1.0, np.max(np.abs(signal)))
    angle = (np.clip(pan, -1, 1) + 1) * math.pi / 4
    bus[first : first + count, 0] += signal * math.cos(angle)
    bus[first : first + count, 1] += signal * math.sin(angle)


def add_kick(bus: np.ndarray, start: float, amplitude: float = 0.34) -> None:
    count = int(0.34 * SAMPLE_RATE)
    first = int(round(start * SAMPLE_RATE))
    count = min(count, bus.shape[0] - first)
    if count <= 1:
        return
    t = np.arange(count) / SAMPLE_RATE
    frequency = 42 + 72 * np.exp(-t * 18)
    phase = 2 * math.pi * np.cumsum(frequency) / SAMPLE_RATE
    signal = np.sin(phase) * np.exp(-t * 11) * amplitude
    bus[first : first + count, 0] += signal * 0.76
    bus[first : first + count, 1] += signal * 0.76


def add_noise_hit(bus: np.ndarray, start: float, duration: float, amplitude: float, pan: float) -> None:
    first = int(round(start * SAMPLE_RATE))
    count = min(int(round(duration * SAMPLE_RATE)), bus.shape[0] - first)
    if count <= 2:
        return
    noise = RNG.standard_normal(count)
    smooth = np.convolve(noise, np.ones(18) / 18, mode="same")
    high = noise - smooth
    t = np.arange(count) / SAMPLE_RATE
    signal = high * np.exp(-t * (18 if duration < 0.12 else 9)) * amplitude
    angle = (np.clip(pan, -1, 1) + 1) * math.pi / 4
    bus[first : first + count, 0] += signal * math.cos(angle)
    bus[first : first + count, 1] += signal * math.sin(angle)


def add_chord(bus: np.ndarray, start: float, duration: float, notes: tuple[int, ...], amplitude: float) -> None:
    pans = np.linspace(-0.68, 0.68, len(notes))
    for note, pan in zip(notes, pans):
        add_tone(bus, start, duration, note, amplitude, float(pan), "soft", 0.34, 0.42)


def generate_ambient(duration: float, bpm: int) -> np.ndarray:
    bus = np.zeros((int(duration * SAMPLE_RATE), CHANNELS), dtype=np.float64)
    beat = 60 / bpm
    bar = beat * 4
    chords = ((45, 52, 57), (41, 48, 53), (48, 55, 60), (43, 50, 55)) * 2
    roots = (33, 29, 36, 31) * 2
    for index, chord in enumerate(chords):
        start = index * bar
        add_chord(bus, start, bar, chord, 0.095)
        for half in range(2):
            add_tone(bus, start + half * bar / 2, bar / 2, roots[index], 0.12, -0.08, "bass", 0.08, 0.20)
        for step, note in enumerate((chord[0] + 12, chord[1] + 12, chord[2] + 12, chord[1] + 12) * 2):
            add_tone(bus, start + step * beat / 2, beat * 0.42, note, 0.028, -0.5 + (step % 4) / 3, "soft")
        add_kick(bus, start, 0.16)
        add_kick(bus, start + beat * 2, 0.11)
        for step in range(4):
            add_noise_hit(bus, start + step * beat, 0.07, 0.018, (-1) ** step * 0.45)
        if index in (3, 7):
            add_tone(bus, start + beat * 2, beat * 1.6, chord[2] + 12, 0.075, 0.2, "brass", 0.08, 0.25)
    return bus


def generate_combat(duration: float, bpm: int) -> np.ndarray:
    bus = np.zeros((int(duration * SAMPLE_RATE), CHANNELS), dtype=np.float64)
    beat = 60 / bpm
    bar = beat * 4
    roots = (38, 38, 41, 36, 38, 43, 38, 41, 36, 38, 43, 41)
    for bar_index, root in enumerate(roots):
        start = bar_index * bar
        add_chord(bus, start, bar, (root + 12, root + 19, root + 24), 0.055)
        ostinato = (root, root, root + 7, root, root + 3, root, root + 7, root + 10)
        for step, note in enumerate(ostinato):
            add_tone(bus, start + step * beat / 2, beat * 0.38, note, 0.105, -0.22 if step % 2 else 0.22, "pulse", 0.008, 0.045)
        for step in range(8):
            add_noise_hit(bus, start + step * beat / 2, 0.055, 0.034, -0.62 if step % 2 else 0.62)
        for step in (0, 2):
            add_kick(bus, start + step * beat, 0.40)
        add_kick(bus, start + beat * 2.5, 0.24)
        for step in (1, 3):
            add_noise_hit(bus, start + step * beat, 0.23, 0.14, 0.08)
        if bar_index % 2 == 1:
            add_tone(bus, start + beat * 2.75, beat * 0.9, root + 24, 0.15, 0.25, "brass", 0.025, 0.13)
    return bus


def generate_victory(duration: float, bpm: int) -> np.ndarray:
    bus = np.zeros((int(duration * SAMPLE_RATE), CHANNELS), dtype=np.float64)
    beat = 60 / bpm
    bar = beat * 4
    chords = ((48, 55, 60), (53, 60, 65), (55, 62, 67), (45, 52, 57), (48, 55, 60))
    for index, chord in enumerate(chords):
        start = index * bar
        add_chord(bus, start, bar, chord, 0.10)
        add_tone(bus, start, bar, chord[0] - 12, 0.13, 0, "bass", 0.04, 0.24)
        for beat_index in range(4):
            add_tone(bus, start + beat_index * beat, beat * 0.72, chord[(beat_index + index) % 3] + 12, 0.10, -0.45 + beat_index * 0.3, "brass", 0.025, 0.16)
            add_noise_hit(bus, start + beat_index * beat, 0.06, 0.025, (-1) ** beat_index * 0.4)
        add_kick(bus, start, 0.30)
        add_kick(bus, start + beat * 2, 0.22)
        add_noise_hit(bus, start + beat, 0.20, 0.10, 0.05)
        add_noise_hit(bus, start + beat * 3, 0.20, 0.10, -0.05)
    return bus


def master(bus: np.ndarray, target_rms_dbfs: float) -> np.ndarray:
    bus -= np.mean(bus, axis=0, keepdims=True)
    bus = np.tanh(bus * 1.35)
    fade = min(int(0.08 * SAMPLE_RATE), bus.shape[0] // 4)
    seam = np.sin(np.linspace(0, math.pi / 2, fade)) ** 2
    bus[:fade] *= seam[:, None]
    bus[-fade:] *= seam[::-1, None]
    rms = float(np.sqrt(np.mean(bus**2)))
    if rms > 0:
        bus *= (10 ** (target_rms_dbfs / 20)) / rms
    peak = float(np.max(np.abs(bus)))
    if peak > 0.88:
        bus *= 0.88 / peak
    bus[0] = 0
    bus[-1] = 0
    return bus


def write_wav(path: Path, audio: np.ndarray) -> None:
    pcm = np.clip(audio * 32767, -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as stream:
        stream.setnchannels(CHANNELS)
        stream.setsampwidth(BIT_DEPTH // 8)
        stream.setframerate(SAMPLE_RATE)
        stream.writeframes(pcm.tobytes())


def inspect_wav(path: Path, expected_duration: float) -> dict[str, float | int | str]:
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
    jump = float(np.max(np.abs(audio[0] - audio[-1])))
    correlation = float(np.corrcoef(audio[:, 0], audio[:, 1])[0, 1])
    size = path.stat().st_size
    assert channels == CHANNELS and sample_width == BIT_DEPTH // 8 and sample_rate == SAMPLE_RATE
    assert abs(duration - expected_duration) <= 1 / SAMPLE_RATE
    assert 0.35 <= peak <= 0.90
    assert -32 <= 20 * math.log10(max(rms, 1e-12)) <= -8
    assert dc < 0.002
    assert jump <= 1 / 32768
    assert abs(correlation) < 0.9999
    assert size < 20 * 1024 * 1024
    return {
        "sampleRate": sample_rate,
        "bitDepth": sample_width * 8,
        "channels": channels,
        "frames": frame_count,
        "durationSeconds": duration,
        "bytes": size,
        "peakDbfs": 20 * math.log10(max(peak, 1e-12)),
        "rmsDbfs": 20 * math.log10(max(rms, 1e-12)),
        "dcOffset": dc,
        "seamJumpDbfs": 20 * math.log10(max(jump, 1e-12)),
        "stereoCorrelation": correlation,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest().upper(),
    }


def generate_all() -> dict:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    generators = {"ambient": generate_ambient, "combat": generate_combat, "victory": generate_victory}
    manifest = {
        "version": 1,
        "authorship": "Original deterministic procedural composition for TriFront",
        "thirdPartySamples": False,
        "generator": "scripts/generate_original_music.py",
        "sampleRate": SAMPLE_RATE,
        "bitDepth": BIT_DEPTH,
        "channels": CHANNELS,
        "tracks": {},
    }
    for slot, spec in TRACKS.items():
        audio = master(
            generators[spec["generator"]](spec["duration"], spec["bpm"]),
            spec["target_rms"],
        )
        path = OUTPUT_DIR / spec["filename"]
        write_wav(path, audio)
        metrics = inspect_wav(path, spec["duration"])
        manifest["tracks"][slot] = {
            "title": spec["title"],
            "file": path.relative_to(OUTPUT_DIR.parents[1]).as_posix(),
            "bpm": spec["bpm"],
            "looping": spec["looping"],
            "styleDirection": spec["direction"],
            "targetRmsDbfs": spec["target_rms"],
            **metrics,
        }
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return manifest


def verify_existing() -> dict:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    for slot, spec in TRACKS.items():
        path = OUTPUT_DIR / spec["filename"]
        metrics = inspect_wav(path, spec["duration"])
        assert manifest["tracks"][slot]["sha256"] == metrics["sha256"]
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    manifest = verify_existing() if args.verify_only else generate_all()
    summary = " ".join(
        f"{slot.lower()}={track['durationSeconds']:.1f}s/{track['bytes']}B/{track['rmsDbfs']:.1f}dB"
        for slot, track in manifest["tracks"].items()
    )
    print(f"ORIGINAL_MUSIC_OK tracks={len(manifest['tracks'])} {summary}")


if __name__ == "__main__":
    main()
