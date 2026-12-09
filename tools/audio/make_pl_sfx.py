#!/usr/bin/env python3
"""Sounds for UIT 8-Ball Pool (PD-102).

Writes one mono 16-bit WAV per sound to game/assets/audio/pool/. Two kinds:

- The table's own sounds (the cue's tip, ball on ball, the cushion, a ball dropping, balls rolling, the break) are
  cut from the recordings of game/art_source/pool_sfx_papapley_v01 (CC0, see its README.md): mono, trimmed to the
  sound, levelled, at the recordings' 44.1 kHz. The break is built from the ball recordings; the roll is a seamless
  piece of the long rolling recording.
- The room, the foul and the two endings are computed here from sines and seeded noise with the helpers of
  make_bb_sfx.py (22.05 kHz).

    python tools/audio/make_pl_sfx.py            # rebuild the sounds
    python tools/audio/make_pl_sfx.py --check    # fail if a sound on disk is stale

The check allows a difference of one step per sample value: sin/exp may round differently on another machine.
"""
from __future__ import annotations

import argparse
import struct
import sys
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_bb_sfx as bb  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "game" / "assets" / "audio" / "pool"


SOURCE_DIR = ROOT / "game" / "art_source" / "pool_sfx_papapley_v01"
SOURCE_RATE = 44100


def recording(name: str) -> np.ndarray:
    """A source recording as mono floats (the sources are stereo, 24 bit, 44.1 kHz)."""
    with wave.open(str(SOURCE_DIR / f"{name}.wav"), "rb") as source:
        channels, width, rate = source.getnchannels(), source.getsampwidth(), source.getframerate()
        raw = np.frombuffer(source.readframes(source.getnframes()), dtype=np.uint8)
    if (width, rate) != (3, SOURCE_RATE):
        raise SystemExit(f"{name}.wav is not 24 bit at {SOURCE_RATE} Hz")
    parts = raw.reshape(-1, 3).astype(np.int32)
    values = parts[:, 0] | (parts[:, 1] << 8) | (parts[:, 2] << 16)
    values = np.where(values >= 1 << 23, values - (1 << 24), values) / float(1 << 23)
    return values.reshape(-1, channels).mean(axis=1)


def cut(signal: np.ndarray, level: float, lead: float = 0.001, floor: float = 0.004, most: float = 1.2) -> np.ndarray:
    """The sound without the silence around it: from just before it starts to where it has died away, faded out."""
    peak = float(np.max(np.abs(signal)))
    loud = np.nonzero(np.abs(signal) > peak * 0.05)[0]
    start = max(int(loud[0]) - int(lead * SOURCE_RATE), 0)
    quiet = np.nonzero(np.abs(signal) > peak * floor)[0]
    end = min(int(quiet[-1]) + 1, start + int(most * SOURCE_RATE), signal.size)
    out = signal[start:end].copy()
    release = min(int(0.01 * SOURCE_RATE), out.size // 3)
    out[-release:] *= np.linspace(1.0, 0.0, release)
    return out / float(np.max(np.abs(out))) * level


def sample(name: str, level: float = bb.PEAK) -> np.ndarray:
    return cut(recording(name), level)


def break_shot(variant: int) -> np.ndarray:
    """The rack bursting: one full hit, then the balls of the rack against each other, from the ball recordings."""
    rng = np.random.default_rng(60 + variant)
    balls = [sample(f"ball_collide_ball_{index}", 1.0) for index in (1, 2, 3, 4, 5)]
    out = np.zeros(int(0.4 * SOURCE_RATE))
    first = balls[(1, 3)[variant - 1]]
    out[: first.size] += first
    thump = sample("ball_collide_wall_1", 0.5)
    out[: thump.size] += thump
    for _ in range(10):
        delay = float(rng.uniform(0.006, 0.13))
        hit = balls[int(rng.integers(0, len(balls)))] * float(rng.uniform(0.25, 0.7)) * np.exp(-delay / 0.08)
        start = int(delay * SOURCE_RATE)
        out[start: start + hit.size] += hit[: out.size - start]
    return cut(out, bb.PEAK)


def roll_loop(_variant: int) -> np.ndarray:
    """Balls rolling: a seamless piece from the middle of the long rolling recording. PoolAudio sets its level and
    pitch."""
    seconds, overlap = 1.5, 0.25
    long = recording("ball_roll_in_hole")
    start = int(1.0 * SOURCE_RATE)
    piece = long[start: start + int((seconds + overlap) * SOURCE_RATE) + 1]
    loop = bb.seamless(piece, int(seconds * SOURCE_RATE), int(overlap * SOURCE_RATE))
    return loop / float(np.max(np.abs(loop))) * 0.6


def room_loop(_variant: int) -> np.ndarray:
    """The room around the table: air and a faint hum, very quiet, looping."""
    seconds, overlap = 4.0, 0.5
    rng = np.random.default_rng(58)
    long = bb.band(rng.standard_normal(int((seconds + overlap + 0.2) * bb.RATE)), 120, 30)
    t = np.arange(long.size) / bb.RATE
    long = long / np.max(np.abs(long)) + 0.12 * np.sin(2.0 * np.pi * 100.0 * t) + 0.05 * np.sin(2.0 * np.pi * 200.0 * t)
    return bb.normal(bb.seamless(long, int(seconds * bb.RATE), int(overlap * bb.RATE)), 0.35)


def foul(_variant: int) -> np.ndarray:
    """A foul: two low, flat notes, the second lower."""
    first = bb.beep(311.1, 0.13)
    second = bb.beep(233.1, 0.24)
    out = np.zeros(first.size + int(0.03 * bb.RATE) + second.size)
    out[: first.size] += first
    out[-second.size:] += second
    return bb.normal(bb.fade(out, 0.002, 0.05), 0.5)


def notes(freqs: tuple[float, ...], step: float, last: float, tau: float) -> np.ndarray:
    """Bell notes one after the other, `step` seconds apart; the last one rings for `last` seconds."""
    out = np.zeros(int(round((step * (len(freqs) - 1) + last) * bb.RATE)))
    for index, freq in enumerate(freqs):
        note = bb.bell((freq,), last if index == len(freqs) - 1 else step * 2.0, tau)
        start = int(round(index * step * bb.RATE))
        out[start: start + note.size] += note[: out.size - start]
    return out


def win(_variant: int) -> np.ndarray:
    """The 8 ball is down for the player: three rising bell notes."""
    return bb.normal(bb.fade(notes((784.0, 987.8, 1318.5), 0.11, 0.55, 0.14), 0.001, 0.08), 0.6)


def lose(_variant: int) -> np.ndarray:
    """The game is lost: two falling notes."""
    return bb.normal(bb.fade(notes((523.3, 392.0), 0.16, 0.5, 0.16), 0.001, 0.08), 0.5)


# File name -> (how its samples are built, its sample rate, whether it loops). The ball recordings are numbered as in
# the source; pool_sounds.tres says which of them a hard, an ordinary and a soft hit may use.
def sounds() -> dict[str, tuple[np.ndarray, int, bool]]:
    out: dict[str, tuple[np.ndarray, int, bool]] = {}
    for index in (1, 2, 3, 4):
        out[f"cue_{index}.wav"] = (sample(f"ball_shoot_{index}"), SOURCE_RATE, False)
    for index in (1, 2, 3, 4, 5):
        out[f"ball_{index}.wav"] = (sample(f"ball_collide_ball_{index}"), SOURCE_RATE, False)
    for index in (1, 2, 3):
        out[f"cushion_{index}.wav"] = (sample(f"ball_collide_wall_{index}"), SOURCE_RATE, False)
    out["pocket_1.wav"] = (sample("ball_dropped_in_hole"), SOURCE_RATE, False)
    for variant in (1, 2):
        out[f"break_{variant}.wav"] = (break_shot(variant), SOURCE_RATE, False)
    out["roll_loop.wav"] = (roll_loop(1), SOURCE_RATE, True)
    out["room_loop.wav"] = (room_loop(1), bb.RATE, True)
    for name, build in (("foul", foul), ("win", win), ("lose", lose)):
        out[f"{name}.wav"] = (build(1), bb.RATE, False)
    return {name: (bb.to_pcm(samples), rate, looped) for name, (samples, rate, looped) in out.items()}


def write_wav(path: Path, pcm: np.ndarray, rate: int, looped: bool) -> None:
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(rate)
        out.writeframes(pcm.tobytes())
    if looped:
        data = bytearray(path.read_bytes())
        data += bb.smpl_chunk(pcm.size)
        data[4:8] = struct.pack("<I", len(data) - 8)
        path.write_bytes(bytes(data))


def read_wav(path: Path, rate: int) -> np.ndarray | None:
    if not path.exists():
        return None
    with wave.open(str(path), "rb") as source:
        if (source.getnchannels(), source.getsampwidth(), source.getframerate()) != (1, 2, rate):
            return None
        return np.frombuffer(source.readframes(source.getnframes()), dtype="<i2")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a sound on disk differs from a fresh build")
    args = parser.parse_args(argv)
    wanted = sounds()
    if args.check:
        stale = []
        for name, (pcm, rate, looped) in wanted.items():
            on_disk = read_wav(OUT_DIR / name, rate)
            if on_disk is None or on_disk.size != pcm.size or np.max(np.abs(on_disk.astype(np.int32) - pcm)) > 1:
                stale.append(name)
            elif bb.has_loop(OUT_DIR / name) != looped:
                stale.append(name)
        extra = sorted(path.name for path in OUT_DIR.glob("*.wav") if path.name not in wanted)
        if stale or extra:
            print(f"Stale pool sounds: {stale}; not built by this tool: {extra}", file=sys.stderr)
            return 1
        print(f"Pool sounds up to date: {len(wanted)} files")
        return 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, (pcm, rate, looped) in wanted.items():
        write_wav(OUT_DIR / name, pcm, rate, looped)
    total = sum(pcm.size * 2 for pcm, _, _ in wanted.values())
    print(f"{len(wanted)} files, {total / 1_000_000:.2f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
