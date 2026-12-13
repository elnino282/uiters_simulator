#!/usr/bin/env python3
"""Sounds for UIT 8-Ball Pool (PD-102).

Writes one mono 16-bit WAV per sound to game/assets/audio/pool/. Two kinds:

- The table's own sounds (the cue's tip, ball on ball, the cushion, a ball dropping, balls rolling, the break) are
  cut from the recordings of game/art_source/pool_sfx_papapley_v01 (CC0, see its README.md): mono, trimmed to the
  sound, without offset, starting and ending at zero, at the recordings' 44.1 kHz. The recordings of one kind of hit
  are levelled to the same loudness (the energy of their first 30 ms), not to the same peak, so that the same hit is
  as loud whichever recording plays. The break is built from the ball recordings; the roll is the long rolling
  recording with its hiss filtered away, levelled and laid end to end into one long sound at 11 kHz.
- The foul is computed here from sines with the helpers of make_bb_sfx.py (22.05 kHz). The end of a game sounds
  through the shared game feel (make_gf_sfx.py).

No sound of the room: a constant sound under everything is heard as a hum.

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


# A sound comes in over this long and goes out over at most this long (seconds): no sound starts or ends off zero,
# which would be a click on every play.
ATTACK = 0.001
RELEASE = 0.01
# The loudness of a hit is the energy of its first part (seconds).
LOUDNESS_WINDOW = 0.03


def cut(signal: np.ndarray, level: float, lead: float = ATTACK, floor: float = 0.004, most: float = 1.2) -> np.ndarray:
    """The sound without the silence and the offset around it: from just before it starts to where it has died away,
    faded in over the lead and faded out, its peak at `level`."""
    signal = signal - float(np.mean(signal))
    peak = float(np.max(np.abs(signal)))
    loud = np.nonzero(np.abs(signal) > peak * 0.05)[0]
    start = max(int(loud[0]) - int(lead * SOURCE_RATE), 0)
    quiet = np.nonzero(np.abs(signal) > peak * floor)[0]
    end = min(int(quiet[-1]) + 1, start + int(most * SOURCE_RATE), signal.size)
    out = signal[start:end].copy()
    out -= float(np.mean(out))
    attack = min(int(ATTACK * SOURCE_RATE), out.size // 3)
    release = min(int(RELEASE * SOURCE_RATE), out.size // 3)
    out[:attack] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(attack) / attack)
    out[-release:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(1, release + 1) / release)
    return out / float(np.max(np.abs(out))) * level


def sample(name: str, level: float = bb.PEAK) -> np.ndarray:
    return cut(recording(name), level)


def loudness(signal: np.ndarray) -> float:
    """How loud a hit is: the root of the mean square of its first LOUDNESS_WINDOW seconds (a shorter sound counts
    as silent for the rest)."""
    window = int(LOUDNESS_WINDOW * SOURCE_RATE)
    return float(np.sqrt(np.sum(signal[:window] ** 2) / window))


def family(names: list[str]) -> list[np.ndarray]:
    """The recordings of one kind of hit, all as loud as the quietest of them is with its peak at PEAK."""
    cuts = [sample(name) for name in names]
    if not names[0].startswith("ball_collide_wall"):
        # Leave the first millisecond intact. Bring up the recorded resonance over the
        # next 6 ms without adding synthetic echoes or raising the original peak.
        for one in cuts:
            t = np.arange(one.size) / SOURCE_RATE
            rise = np.clip((t - 0.0015) / 0.006, 0.0, 1.0)
            one *= 1.0 + 0.85 * rise * np.exp(-t / 0.045)
            one *= bb.PEAK / np.max(np.abs(one))
    target = min(loudness(one) for one in cuts)
    return [one * (target / loudness(one)) for one in cuts]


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


# The roll keeps what lies between these (Hz): under it is rumble a small speaker turns into a buzz, over it the hiss
# of the recording. Each edge is a raised-cosine slope this wide.
ROLL_BAND = (60.0, 900.0)
ROLL_SLOPE = (40.0, 600.0)


def band_pass(signal: np.ndarray, rate: int) -> np.ndarray:
    """`signal` with only ROLL_BAND left, by its spectrum."""
    spectrum = np.fft.rfft(signal)
    freqs = np.fft.rfftfreq(signal.size, 1.0 / rate)
    rise = np.clip((freqs - (ROLL_BAND[0] - ROLL_SLOPE[0])) / ROLL_SLOPE[0], 0.0, 1.0)
    fall = np.clip((ROLL_BAND[1] + ROLL_SLOPE[1] - freqs) / ROLL_SLOPE[1], 0.0, 1.0)
    gain = (0.5 - 0.5 * np.cos(np.pi * rise)) * (0.5 - 0.5 * np.cos(np.pi * fall))
    return np.fft.irfft(spectrum * gain, signal.size)


# The roll is stored at a quarter of the recordings' rate: nothing of it lies over 1.5 kHz.
ROLL_RATE = SOURCE_RATE // 4
ROLL_SECONDS = 12.0


def roll(_variant: int) -> np.ndarray:
    """Balls rolling: the rolling part of the long recording, only its low rumble, at an even level, laid end to end
    with crossfades into one sound of ROLL_SECONDS that fades in and out. It is long instead of looping: the Web
    build repeats a loop by starting it again when the browser says it ended, which leaves a gap every time round.
    PoolAudio sets its level and starts it again if a shot outlasts it."""
    seconds, overlap = 3.6, 0.5
    long = band_pass(recording("ball_roll_in_hole"), SOURCE_RATE)
    piece = long[int(0.4 * SOURCE_RATE): int((0.4 + seconds + overlap) * SOURCE_RATE) + 1]
    # An even level: the recording swells and fades as the ball crosses the table.
    width = int(0.2 * SOURCE_RATE)
    level = np.sqrt(np.convolve(piece ** 2, np.ones(width) / width, mode="same"))
    piece = piece / np.maximum(level, float(np.max(level)) * 0.1)
    loop = bb.seamless(piece, int(seconds * SOURCE_RATE), int(overlap * SOURCE_RATE))
    out = np.tile(loop, int(np.ceil(ROLL_SECONDS / seconds)))[: int(ROLL_SECONDS * SOURCE_RATE): SOURCE_RATE // ROLL_RATE].copy()
    out -= float(np.mean(out))
    attack, release = int(0.05 * ROLL_RATE), int(0.5 * ROLL_RATE)
    out[:attack] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(attack) / attack)
    out[-release:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(1, release + 1) / release)
    return out / float(np.max(np.abs(out))) * 0.6


def pocket() -> np.ndarray:
    """Keep the drop and a softer first rebound, omitting the two later knocks."""
    drop = cut(recording("ball_dropped_in_hole"), bb.PEAK, most=0.37)
    drop[int(0.15 * SOURCE_RATE):] *= 0.45
    return drop


def foul(_variant: int) -> np.ndarray:
    """A single short muted descending tone."""
    t = bb.times(0.21)
    phase = bb.sweep(380, 196, t)
    note = (np.sin(phase) + 0.22 * np.sin(2 * phase)) * np.exp(-t / 0.055)
    return bb.normal(bb.fade(note, 0.004, 0.04), 0.45)


# File name -> (how its samples are built, its sample rate, whether it loops). The ball recordings are numbered as in
# the source; pool_sounds.tres says which of them a hard, an ordinary and a soft hit may use.
def sounds() -> dict[str, tuple[np.ndarray, int, bool]]:
    out: dict[str, tuple[np.ndarray, int, bool]] = {}
    for name, source, count in (("cue", "ball_shoot", 4), ("ball", "ball_collide_ball", 5), ("cushion", "ball_collide_wall", 3)):
        for index, samples in enumerate(family([f"{source}_{one}" for one in range(1, count + 1)]), 1):
            # Match the sustained cushion thud to the much shorter ball clicks.
            if name == "cushion":
                samples *= 10 ** (-3 / 20)
            out[f"{name}_{index}.wav"] = (samples, SOURCE_RATE, False)
    out["pocket_1.wav"] = (pocket(), SOURCE_RATE, False)
    for variant in (1, 2):
        out[f"break_{variant}.wav"] = (break_shot(variant), SOURCE_RATE, False)
    out["roll.wav"] = (roll(1), ROLL_RATE, False)
    out["foul.wav"] = (foul(1), bb.RATE, False)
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
