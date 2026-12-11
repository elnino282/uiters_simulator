#!/usr/bin/env python3
"""Sounds for the table-tennis minigame (PD-104).

Writes one mono 16-bit WAV per sound to game/assets/audio/pingpong/: the paddle on the ball and the ball on the
table, and nothing else (the owner keeps the match's sound to its core). They are cut from the recordings of
game/art_source/pingpong_sfx_cc0_v01 (CC0, see its README.md), each at its recording's rate: trimmed to the hit,
without offset, starting and ending at zero, the room's ring after the hit shortened. `paddle_1` is the Freesound
hit, `paddle_2` the OpenGameArt bat, levelled to the same loudness; `table_1` is the OpenGameArt board.

    python tools/audio/make_pp_sfx.py            # rebuild the sounds
    python tools/audio/make_pp_sfx.py --check    # fail if a sound on disk is stale

The check allows a difference of one step per sample value: rounding may differ on another machine.
"""
from __future__ import annotations

import argparse
import sys
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_bb_sfx as bb  # noqa: E402
import make_pl_sfx as pl  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "game" / "assets" / "audio" / "pingpong"
SOURCE_DIR = ROOT / "game" / "art_source" / "pingpong_sfx_cc0_v01"
HIT = "freesound_269718_michorvath_preview_hq"
BAT = "oga_aj_pingpongbat"
BOARD = "oga_aj_pingpongboard"

# A sound comes in over this long and goes out over this long (seconds): none starts or ends off zero.
ATTACK = 0.001
RELEASE = 0.01
# The loudness of a hit is the energy of its first part (seconds).
LOUDNESS_WINDOW = 0.03


def recording(name: str) -> tuple[np.ndarray, int]:
    """A source recording as mono floats, and its rate."""
    with wave.open(str(SOURCE_DIR / f"{name}.wav"), "rb") as source:
        if (source.getnchannels(), source.getsampwidth()) != (1, 2):
            raise SystemExit(f"{name}.wav is not mono 16 bit")
        rate = source.getframerate()
        values = np.frombuffer(source.readframes(source.getnframes()), dtype="<i2") / 32768.0
    return values, rate


def cut(signal: np.ndarray, rate: int, seconds: float, ring: float, level: float = bb.PEAK) -> np.ndarray:
    """The hit of `signal`: from just before it starts, `seconds` long, what follows the hit dying away with the
    time constant `ring`, faded in and out, its peak at `level`."""
    signal = signal - float(np.mean(signal))
    peak = float(np.max(np.abs(signal)))
    start = max(int(np.nonzero(np.abs(signal) > peak * 0.05)[0][0]) - int(ATTACK * rate), 0)
    out = signal[start: start + int(seconds * rate)].copy()
    out *= np.exp(-np.arange(out.size) / (ring * rate))
    out -= float(np.mean(out))
    attack = max(int(ATTACK * rate), 2)
    release = int(RELEASE * rate)
    out[:attack] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(attack) / attack)
    out[-release:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(1, release + 1) / release)
    return out / float(np.max(np.abs(out))) * level


def loudness(signal: np.ndarray, rate: int) -> float:
    window = int(LOUDNESS_WINDOW * rate)
    return float(np.sqrt(np.sum(signal[:window] ** 2) / window))


# File name -> (its samples, its sample rate).
def sounds() -> dict[str, tuple[np.ndarray, int]]:
    hit, hit_rate = recording(HIT)
    bat, low_rate = recording(BAT)
    board, board_rate = recording(BOARD)
    paddle_1 = cut(hit, hit_rate, 0.12, 0.04)
    paddle_2 = cut(bat, low_rate, 0.16, 0.035)
    target = min(loudness(paddle_1, hit_rate), loudness(paddle_2, low_rate))
    out = {
        "paddle_1.wav": (paddle_1 * (target / loudness(paddle_1, hit_rate)), hit_rate),
        "paddle_2.wav": (paddle_2 * (target / loudness(paddle_2, low_rate)), low_rate),
        "table_1.wav": (cut(board, board_rate, 0.16, 0.03), board_rate),
    }
    return {name: (bb.to_pcm(samples), rate) for name, (samples, rate) in out.items()}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a sound on disk differs from a fresh build")
    args = parser.parse_args(argv)
    wanted = sounds()
    if args.check:
        stale = []
        for name, (pcm, rate) in wanted.items():
            on_disk = pl.read_wav(OUT_DIR / name, rate)
            if on_disk is None or on_disk.size != pcm.size or np.max(np.abs(on_disk.astype(np.int32) - pcm)) > 1:
                stale.append(name)
        extra = sorted(path.name for path in OUT_DIR.glob("*.wav") if path.name not in wanted)
        if stale or extra:
            print(f"Stale table-tennis sounds: {stale}; not built by this tool: {extra}", file=sys.stderr)
            return 1
        print(f"Table-tennis sounds up to date: {len(wanted)} files")
        return 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, (pcm, rate) in wanted.items():
        pl.write_wav(OUT_DIR / name, pcm, rate, False)
    print(f"{len(wanted)} files, {sum(pcm.size * 2 for pcm, _ in wanted.values()) / 1000:.0f} kB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
