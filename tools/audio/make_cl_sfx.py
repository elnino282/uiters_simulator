#!/usr/bin/env python3
"""Synthesised sounds for the classroom (PD-067, CLASSROOM.md §9; audit AUD-01, same approach as make_ui_sfx.py).

Writes one mono 16-bit WAV per cue to game/assets/audio/classroom/: the projector switching on when a lesson starts,
the tick of the last three seconds, "ting" for a right answer and "bụp" for a wrong one. No recording, no third-party
sample and nothing taken from another game: every sound is computed here from sines and seeded noise with the
helpers of make_bb_sfx.py, so the files are the project's own work.

    python tools/audio/make_cl_sfx.py            # rebuild the sounds
    python tools/audio/make_cl_sfx.py --check    # fail if a sound on disk is stale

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

OUT_DIR = bb.ROOT / "game" / "assets" / "audio" / "classroom"


def projector() -> np.ndarray:
    """The projector switches on: a switch's click, then its fan spins up under a low mains hum."""
    t = bb.times(1.1)
    rng = np.random.default_rng(41)
    click = np.sin(2.0 * np.pi * 1400.0 * t) * np.exp(-t / 0.006)
    spin = 1.0 - np.exp(-t / 0.35)
    fan = bb.band(rng.standard_normal(t.size), 40, 6) * spin * 0.5
    whirr = np.sin(bb.sweep(90.0, 240.0, t)) * spin * 0.35
    hum = (np.sin(2.0 * np.pi * 100.0 * t) + 0.4 * np.sin(2.0 * np.pi * 200.0 * t)) * spin * 0.15
    return bb.normal(bb.fade(click + fan + whirr + hum, 0.001, 0.35), 0.4)


def tick() -> np.ndarray:
    """One of the last three seconds: a dry wooden clock tick."""
    t = bb.times(0.06)
    rng = np.random.default_rng(43)
    body = np.sin(2.0 * np.pi * 1900.0 * t) * np.exp(-t / 0.007)
    knock = np.sin(2.0 * np.pi * 620.0 * t) * np.exp(-t / 0.012) * 0.5
    grain = bb.band(rng.standard_normal(t.size), 6, 1) * np.exp(-t / 0.003) * 0.4
    return bb.normal(bb.fade(body + knock + grain, 0.0005, 0.02), 0.45)


def ting() -> np.ndarray:
    """A small bell with a short upper partial, even at the highest streak pitch."""
    t = bb.times(0.24)
    body = np.sin(2 * np.pi * 880 * t) * np.exp(-t / 0.053)
    ring = np.sin(2 * np.pi * 2110 * t) * np.exp(-t / 0.023)
    return bb.normal(bb.fade(body + 0.18 * ring, 0.002, 0.04), 0.48)


def bup() -> np.ndarray:
    """Falling knock with enough midrange for phone speakers."""
    t = bb.times(0.18)
    phase = bb.sweep(325, 155, t)
    body = (np.sin(phase) + 0.32 * np.sin(2 * phase)) * np.exp(-t / 0.04)
    puff = bb.smooth(np.random.default_rng(47).standard_normal(t.size), 9) * np.exp(-t / 0.012)
    return bb.normal(bb.fade(body + puff * 0.6, 0.002, 0.03), 0.48)


CUES = {
    "projector": projector,
    "tick": tick,
    "ting": ting,
    "bup": bup,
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
            print(f"Stale classroom sounds: {stale}; not built by this tool: {extra}", file=sys.stderr)
            return 1
        print(f"Classroom sounds up to date: {len(wanted)} files")
        return 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, pcm in wanted.items():
        bb.write_wav(OUT_DIR / name, pcm, False)
    total = sum(pcm.size * 2 for pcm in wanted.values())
    print(f"{len(wanted)} files, {total / 1_000:.0f} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
