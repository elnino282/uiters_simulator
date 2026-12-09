#!/usr/bin/env python3
"""Synthesised sounds for UIT 8-Ball Pool (PD-102).

Writes one mono 16-bit WAV per cue to game/assets/audio/pool/. No recording, no third-party
sample and nothing taken from another game: every sound is computed here from sines and seeded
noise with the helpers of make_bb_sfx.py, so the files are the project's own work.

    python tools/audio/make_pl_sfx.py            # rebuild the sounds
    python tools/audio/make_pl_sfx.py --check    # fail if a sound on disk is stale

The check allows a difference of one step per sample value: sin/exp may round differently on
another machine.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_bb_sfx as bb  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "game" / "assets" / "audio" / "pool"


def tick(t: np.ndarray, seed: int, tau: float) -> np.ndarray:
    """A burst of bright noise that dies in `tau` seconds: the instant two hard things meet."""
    rng = np.random.default_rng(seed)
    noise = rng.standard_normal(t.size)
    return (noise - bb.smooth(noise, 4)) * np.exp(-t / tau)


def ring(t: np.ndarray, freq: float, tau: float) -> np.ndarray:
    """A hard ball ringing: a tone and a partial that is not quite its octave."""
    return (np.sin(2.0 * np.pi * freq * t) + 0.45 * np.sin(2.0 * np.pi * freq * 2.37 * t)) * np.exp(-t / tau)


def clack(seed: int, freq: float, tau: float, bite: float, level: float) -> np.ndarray:
    """Ball on ball: a click with a short, high ring."""
    t = bb.times(0.09)
    return bb.normal(bb.fade(bite * tick(t, seed, 0.0025) + ring(t, freq, tau), 0.0003, 0.02), level)


def ball_hard() -> np.ndarray:
    """A full hit: the break, or a ball driven into another."""
    return clack(51, 2350.0, 0.011, 1.3, bb.PEAK)


def ball() -> np.ndarray:
    """An ordinary hit."""
    return clack(52, 2600.0, 0.008, 0.9, 0.7)


def ball_soft() -> np.ndarray:
    """Two balls that barely meet: a small tick."""
    return clack(53, 2900.0, 0.005, 0.5, 0.5)


def cue() -> np.ndarray:
    """The tip on the cue ball: a dull knock of leather and wood, with a little of the ball."""
    t = bb.times(0.12)
    knock = np.sin(2.0 * np.pi * 420.0 * t) * np.exp(-t / 0.012) + 0.5 * np.sin(2.0 * np.pi * 760.0 * t) * np.exp(-t / 0.008)
    return bb.normal(bb.fade(knock + 0.5 * tick(t, 54, 0.003) + 0.25 * ring(t, 2200.0, 0.006), 0.0004, 0.03), 0.75)


def cushion() -> np.ndarray:
    """A ball into the rubber: a soft, low thump."""
    t = bb.times(0.14)
    rng = np.random.default_rng(55)
    thump = np.sin(bb.sweep(210.0, 120.0, t)) * np.exp(-t / 0.03)
    cloth = bb.band(rng.standard_normal(t.size), 16, 4) * np.exp(-t / 0.012)
    return bb.normal(bb.fade(thump + 0.6 * cloth, 0.0008, 0.04), 0.65)


def pocket() -> np.ndarray:
    """A ball drops: the knock on the pocket's edge, then two rolls into the hollow below."""
    t = bb.times(0.42)
    rng = np.random.default_rng(56)
    out = np.zeros_like(t)
    for delay, freq, level in ((0.0, 310.0, 1.0), (0.11, 240.0, 0.65), (0.2, 200.0, 0.4)):
        later = np.maximum(t - delay, 0.0)
        out += level * np.where(t >= delay, np.sin(2.0 * np.pi * freq * later) * np.exp(-later / 0.03), 0.0)
    rumble = bb.band(rng.standard_normal(t.size), 40, 8) * np.exp(-t / 0.12)
    return bb.normal(bb.fade(out + 0.5 * rumble, 0.0008, 0.08), 0.7)


def foul() -> np.ndarray:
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


def win() -> np.ndarray:
    """The 8 ball is down for the player: three rising bell notes."""
    return bb.normal(bb.fade(notes((784.0, 987.8, 1318.5), 0.11, 0.55, 0.14), 0.001, 0.08), 0.6)


def lose() -> np.ndarray:
    """The game is lost: two falling notes."""
    return bb.normal(bb.fade(notes((523.3, 392.0), 0.16, 0.5, 0.16), 0.001, 0.08), 0.5)


CUES = {
    "cue": cue,
    "ball_hard": ball_hard,
    "ball": ball,
    "ball_soft": ball_soft,
    "cushion": cushion,
    "pocket": pocket,
    "foul": foul,
    "win": win,
    "lose": lose,
}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a sound on disk differs from a fresh build")
    args = parser.parse_args(argv)
    wanted = {f"{name}.wav": bb.to_pcm(build()) for name, build in CUES.items()}
    if args.check:
        stale = []
        for name, pcm in wanted.items():
            on_disk = bb.read_wav(OUT_DIR / name)
            if on_disk is None or on_disk.size != pcm.size or np.max(np.abs(on_disk.astype(np.int32) - pcm)) > 1:
                stale.append(name)
        extra = sorted(path.name for path in OUT_DIR.glob("*.wav") if path.name not in wanted)
        if stale or extra:
            print(f"Stale pool sounds: {stale}; not built by this tool: {extra}", file=sys.stderr)
            return 1
        print(f"Pool sounds up to date: {len(wanted)} files")
        return 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, pcm in wanted.items():
        bb.write_wav(OUT_DIR / name, pcm, False)
    total = sum(pcm.size * 2 for pcm in wanted.values())
    print(f"{len(wanted)} files, {total / 1_000_000:.2f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
