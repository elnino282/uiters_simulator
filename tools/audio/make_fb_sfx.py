#!/usr/bin/env python3
"""Synthesised sounds for head football (PD-066, PX-43).

Writes one mono 16-bit WAV per cue to game/assets/audio/football/: "kick" (a foot through the ball), "ground" (the
ball on the grass), "crossbar" (the ball on the frame of the goal) and "net" (the ball in the net). No recording, no
third-party sample and nothing taken from another game: every sound is computed here from sines and seeded noise with
the helpers of make_bb_sfx.py, so the files are the project's own work. The other cues of football_sounds.tres, the
crowd and the music stay the basketball set's.

    python tools/audio/make_fb_sfx.py            # rebuild the sounds
    python tools/audio/make_fb_sfx.py --check    # fail if a sound on disk is stale

The check allows a difference of one step per sample value: sin/exp may round differently on
another machine.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_bb_sfx as bb  # noqa: E402

OUT_DIR = bb.ROOT / "game" / "assets" / "audio" / "football"


def noise(t: np.ndarray, seed: int) -> np.ndarray:
    return np.random.default_rng(seed).standard_normal(t.size)


def kick() -> np.ndarray:
    """A foot through the ball: a round leather thump that drops in pitch, with a short slap on top."""
    t = bb.times(0.18)
    thump = np.sin(bb.sweep(230.0, 72.0, t)) * np.exp(-t / 0.045)
    slap = bb.band(noise(t, 41), 14, 3) * np.exp(-t / 0.007)
    return bb.normal(bb.fade(thump + 0.9 * slap, 0.0008, 0.04))


def ground() -> np.ndarray:
    """The ball on the grass: lower and duller than on a wooden court, with a brush of turf and no click."""
    t = bb.times(0.15)
    body = np.sin(bb.sweep(118.0, 58.0, t)) * np.exp(-t / 0.032)
    turf = bb.band(noise(t, 42), 30, 8) * np.exp(-t / 0.022)
    return bb.normal(bb.fade(body + 0.8 * turf, 0.003, 0.03), 0.75)


def crossbar() -> np.ndarray:
    """The ball on the bar: a steel tube struck by something soft (the partials of a free bar), ringing on."""
    t = bb.times(0.9)
    out = 0.5 * np.sin(bb.sweep(210.0, 90.0, t)) * np.exp(-t / 0.03)
    for ratio, amp, tau in ((1.0, 1.0, 0.26), (2.757, 0.55, 0.16), (5.404, 0.28, 0.08), (8.933, 0.12, 0.04)):
        # Two walls of the tube a hair apart: the ring beats slowly.
        for detune in (0.997, 1.003):
            out += 0.5 * amp * np.sin(2.0 * np.pi * 415.0 * ratio * detune * t) * np.exp(-t / tau)
    out += 0.25 * bb.band(noise(t, 43), 12, 2) * np.exp(-t / 0.005)
    return bb.normal(bb.fade(out, 0.0008, 0.12), 0.7)


def net() -> np.ndarray:
    """The ball in the net: cords caught in a rush, then a flutter as the mesh swings back."""
    t = bb.times(0.55)
    rush = (1.0 - np.exp(-t / 0.012)) * np.exp(-t / 0.09)
    flutter = 0.45 * np.exp(-((t - 0.24) / 0.09) ** 2) * (0.6 + 0.4 * np.sin(2.0 * np.pi * 21.0 * t))
    cords = bb.band(noise(t, 44), 26, 4)
    catch = 0.5 * np.sin(bb.sweep(130.0, 70.0, t)) * np.exp(-t / 0.035)
    return bb.normal(bb.fade(cords / np.max(np.abs(cords)) * (rush + flutter) + 0.6 * catch, 0.003, 0.08), 0.7)


CUES = {
    "kick": kick,
    "ground": ground,
    "crossbar": crossbar,
    "net": net,
}


def main(argv: list[str] | None = None) -> int:
    return bb.run(argv, __doc__, "football", OUT_DIR, lambda: bb.cues(CUES))


if __name__ == "__main__":
    sys.exit(main())
