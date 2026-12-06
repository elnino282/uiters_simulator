#!/usr/bin/env python3
"""Synthesised piano samples for the piano minigame (G7, PD-051).

Writes one mono 16-bit WAV per MIDI pitch that any chart in
game/data/minigames/piano/songs/ or the Đàn dạo loop (jam_loop.tres) uses, plus the calibration tick, to
game/assets/audio/piano/. No recording and no third-party sample is involved: every sound is
computed here (additive synthesis of slightly inharmonic, detuned strings with a two-stage
decay and a short hammer noise), so the files are the project's own work.

    python tools/audio/make_piano_samples.py            # rebuild the samples
    python tools/audio/make_piano_samples.py --check    # fail if a sample on disk is stale

The check allows a difference of one step per sample value: sin/exp may round differently on
another machine.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SONG_DIR = ROOT / "game" / "data" / "minigames" / "piano" / "songs"
JAM_LOOP = ROOT / "game" / "data" / "minigames" / "piano" / "jam_loop.tres"
OUT_DIR = ROOT / "game" / "assets" / "audio" / "piano"
RATE = 22050
PEAK = 0.80
TICK_NAME = "tick.wav"


def used_pitches() -> list[int]:
    pitches: set[int] = set()
    for path in sorted(SONG_DIR.glob("*.json")):
        chart = json.loads(path.read_text(encoding="utf-8"))
        for data in chart["difficulties"].values():
            pitches.update(note[2] for note in data["notes"])
            pitches.update(note[1] for note in data["backing"])
    pitches.update(jam_pitches())
    return sorted(pitches)


def jam_pitches() -> set[int]:
    """The pitches of the Đàn dạo loop ([step, midi, velocity, ...]) and of its keys."""
    text = JAM_LOOP.read_text(encoding="utf-8")
    flat = [int(value) for value in re.search(r"^notes = PackedInt32Array\(([^)]*)\)", text, re.M).group(1).split(",")]
    keys = [int(value) for value in re.search(r"^keys = PackedInt32Array\(([^)]*)\)", text, re.M).group(1).split(",")]
    return set(flat[1::3]) | set(keys)


def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def piano_note(midi: int) -> np.ndarray:
    """One struck string group at pitch `midi`, as floats in -1..1."""
    f0 = 440.0 * 2.0 ** ((midi - 69) / 12.0)
    seconds = clamp(3.0 - (midi - 33) * 0.03, 1.0, 3.0)  # low strings ring longer
    t = np.arange(int(seconds * RATE)) / RATE
    inharmonicity = 0.00012 * 2.0 ** ((midi - 60) / 14.0)
    tau0 = clamp(2.0 - (midi - 33) * 0.022, 0.4, 2.0)
    cents = (-1.5, 0.0, 1.5) if midi >= 48 else (-0.6, 0.6)  # two or three strings per key
    out = np.zeros_like(t)
    for k in range(1, 33):
        fk = k * f0 * np.sqrt(1.0 + inharmonicity * k * k)
        if fk > RATE * 0.45:
            break
        # A hammer one eighth along the string weakens every eighth partial; never to silence.
        strike = 0.15 + 0.85 * abs(np.sin(np.pi * k / 8.0))
        amp = strike / k ** 1.2
        tau = tau0 / (1.0 + 0.3 * (k - 1))
        env = 0.72 * np.exp(-t / tau) + 0.28 * np.exp(-t / (tau * 3.5))
        # The strings of a key are struck together (same phase) and drift apart as they ring.
        for cent in cents:
            out += (amp / len(cents)) * env * np.sin(2.0 * np.pi * fk * 2.0 ** (cent / 1200.0) * t)
    # Hammer: a few milliseconds of smoothed noise, the same for a given key every run.
    rng = np.random.default_rng(1000 + midi)
    noise = np.convolve(rng.standard_normal(t.size), np.ones(6) / 6.0, mode="same")
    out += 0.05 * noise * np.exp(-t / 0.010)
    attack = int(0.003 * RATE)
    out[:attack] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(attack) / attack)
    release = int(0.08 * RATE)
    out[-release:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(release) / release)
    # The top octaves are thinner; keep them from sounding louder than the middle.
    level = PEAK * clamp(1.0 - (midi - 72) * 0.012, 0.7, 1.0)
    return out * (level / np.max(np.abs(out)))


def tick() -> np.ndarray:
    """The calibration click: a short woody knock."""
    t = np.arange(int(0.06 * RATE)) / RATE
    out = np.sin(2.0 * np.pi * 1200.0 * t) * np.exp(-t / 0.008) + 0.5 * np.sin(2.0 * np.pi * 2400.0 * t) * np.exp(-t / 0.004)
    return out * (PEAK / np.max(np.abs(out)))


def to_pcm(samples: np.ndarray) -> np.ndarray:
    return np.round(samples * 32767.0).astype("<i2")


def write_wav(path: Path, pcm: np.ndarray) -> None:
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(pcm.tobytes())


def read_wav(path: Path) -> np.ndarray | None:
    if not path.exists():
        return None
    with wave.open(str(path), "rb") as source:
        if (source.getnchannels(), source.getsampwidth(), source.getframerate()) != (1, 2, RATE):
            return None
        return np.frombuffer(source.readframes(source.getnframes()), dtype="<i2")


def sample_name(midi: int) -> str:
    return f"piano_{midi:03d}.wav"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a sample on disk differs from a fresh build")
    args = parser.parse_args(argv)
    wanted = {sample_name(midi): to_pcm(piano_note(midi)) for midi in used_pitches()}
    wanted[TICK_NAME] = to_pcm(tick())
    if args.check:
        stale = []
        for name, pcm in wanted.items():
            on_disk = read_wav(OUT_DIR / name)
            if on_disk is None or on_disk.size != pcm.size or np.max(np.abs(on_disk.astype(np.int32) - pcm)) > 1:
                stale.append(name)
        extra = sorted(path.name for path in OUT_DIR.glob("*.wav") if path.name not in wanted)
        if stale or extra:
            print(f"Stale piano samples: {stale}; not used by any chart: {extra}", file=sys.stderr)
            return 1
        print(f"Piano samples up to date: {len(wanted)} files")
        return 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, pcm in wanted.items():
        write_wav(OUT_DIR / name, pcm)
    total = sum(pcm.size * 2 for pcm in wanted.values())
    print(f"{len(wanted)} files, {total / 1_000_000:.2f} MB, pitches {used_pitches()[0]}..{used_pitches()[-1]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
