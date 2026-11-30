#!/usr/bin/env python3
"""Synthesised sounds for UIT Badminton (PD-074).

Writes one mono 16-bit WAV per cue to game/assets/audio/badminton/. No recording, no third-party
sample and nothing taken from another game: every sound is computed here from sines and seeded
noise with the helpers of make_bb_sfx.py, so the files are the project's own work. The crowd, the
whistle, the count and the music stay the basketball set's.

    python tools/audio/make_bd_sfx.py            # rebuild the sounds
    python tools/audio/make_bd_sfx.py --check    # fail if a sound on disk is stale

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
OUT_DIR = ROOT / "game" / "assets" / "audio" / "badminton"


def click(t: np.ndarray, seed: int, tau: float) -> np.ndarray:
    """A burst of bright noise that dies in `tau` seconds."""
    rng = np.random.default_rng(seed)
    noise = rng.standard_normal(t.size)
    return (noise - bb.smooth(noise, 5)) * np.exp(-t / tau)


def ping(t: np.ndarray, freq: float, tau: float) -> np.ndarray:
    """The strings: a tone with a touch of its octave, dying in `tau` seconds."""
    return (np.sin(2.0 * np.pi * freq * t) + 0.35 * np.sin(2.0 * np.pi * freq * 2.01 * t)) * np.exp(-t / tau)


def hit() -> np.ndarray:
    """The strings on the cork: a dry, bright pock."""
    t = bb.times(0.12)
    return bb.normal(bb.fade(click(t, 31, 0.006) + 0.9 * ping(t, 1350.0, 0.022), 0.0005, 0.03))


def smash() -> np.ndarray:
    """A smash: a crack with weight under it."""
    t = bb.times(0.2)
    crack = click(t, 32, 0.009) + 0.8 * ping(t, 980.0, 0.03)
    weight = np.sin(2.0 * np.pi * 170.0 * t) * np.exp(-t / 0.045)
    return bb.normal(bb.fade(crack + 0.9 * weight, 0.0005, 0.04))


def soft() -> np.ndarray:
    """A lift, a drop or a save: the same pock, rounder and quieter."""
    t = bb.times(0.12)
    return bb.normal(bb.fade(0.4 * click(t, 33, 0.008) + ping(t, 860.0, 0.03), 0.001, 0.03), 0.6)


def swing() -> np.ndarray:
    """The racket through the air: a thin, quick whistle of wind."""
    return bb.normal(bb.fade(bb.whoosh(0.14, 34, 10, 2), 0.002, 0.02), 0.5)


def whiff() -> np.ndarray:
    """A swing that meets nothing: longer and hollower."""
    return bb.normal(bb.fade(bb.whoosh(0.24, 35, 26, 4), 0.002, 0.03), 0.55)


def floor() -> np.ndarray:
    """The cork on the mat: a small dull tap."""
    t = bb.times(0.08)
    tap = np.sin(2.0 * np.pi * 320.0 * t) * np.exp(-t / 0.012) + 0.3 * click(t, 36, 0.004)
    return bb.normal(bb.fade(tap, 0.0005, 0.02), 0.6)


def net() -> np.ndarray:
    """The shuttle in the mesh: a short rustle."""
    t = bb.times(0.2)
    rng = np.random.default_rng(37)
    cords = bb.band(rng.standard_normal(t.size), 14, 3) * np.exp(-t / 0.06)
    flutter = 0.6 + 0.4 * np.sin(2.0 * np.pi * 38.0 * t)
    return bb.normal(bb.fade(cords * flutter, 0.001, 0.04), 0.6)


def slide() -> np.ndarray:
    """A slide along the mat: shoes and cloth scraping, falling away."""
    t = bb.times(0.38)
    rng = np.random.default_rng(38)
    scrape = bb.band(rng.standard_normal(t.size), 30, 5) * np.exp(-t / 0.14)
    grit = 0.7 + 0.3 * np.sign(np.sin(2.0 * np.pi * 55.0 * t))
    return bb.normal(bb.fade(scrape * grit, 0.004, 0.06), 0.65)


def tired() -> np.ndarray:
    """Out of breath: two short puffs of air."""
    t = bb.times(0.42)
    rng = np.random.default_rng(39)
    air = bb.band(rng.standard_normal(t.size), 22, 6)
    puffs = np.exp(-((t - 0.07) / 0.045) ** 2) + 0.8 * np.exp(-((t - 0.27) / 0.055) ** 2)
    return bb.normal(bb.fade(air * puffs, 0.004, 0.05), 0.5)


CUES = {
    "hit": hit,
    "smash": smash,
    "soft": soft,
    "swing": swing,
    "whiff": whiff,
    "floor": floor,
    "net": net,
    "slide": slide,
    "tired": tired,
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
            print(f"Stale badminton sounds: {stale}; not built by this tool: {extra}", file=sys.stderr)
            return 1
        print(f"Badminton sounds up to date: {len(wanted)} files")
        return 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, pcm in wanted.items():
        bb.write_wav(OUT_DIR / name, pcm, False)
    total = sum(pcm.size * 2 for pcm in wanted.values())
    print(f"{len(wanted)} files, {total / 1_000_000:.2f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
