#!/usr/bin/env python3
"""Synthesised sounds of the shared game feel (GameFeel, ARCHITECTURE.md "Shared minigame feedback").

Writes one mono 16-bit WAV per cue to game/assets/audio/shared/: "tap" for a small tier (an answer picked), "chime"
for a medium tier (a table-tennis point; GameFeel raises its pitch with a streak), "jingle" for a big tier
(a match won: 1.1 s, so it ends before the result takes the screen) and "soft" for a loss. No recording, no third-party
sample and nothing taken from another game: every sound is computed here from sines and seeded noise with the helpers of
make_bb_sfx.py, so the files are the project's own work.

    python tools/audio/make_gf_sfx.py            # rebuild the sounds
    python tools/audio/make_gf_sfx.py --check    # fail if a sound on disk is stale

The check allows a difference of one step per sample value: sin/exp may round differently on
another machine.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_bb_sfx as bb  # noqa: E402

OUT_DIR = bb.ROOT / "game" / "assets" / "audio" / "shared"


def mallet(freq: float, seconds: float, tau: float) -> np.ndarray:
    """Rounded wooden fundamental, a quieter, faster-decaying bar resonance and a felt attack."""
    t = bb.times(seconds)
    phase = 2 * np.pi * freq * t
    body = np.sin(phase) * np.exp(-t / tau)
    ring = 0.19 * np.sin(phase * 3.96) * np.exp(-3 * t / tau)
    strike = bb.band(np.random.default_rng(31).standard_normal(t.size), 14, 3)
    return bb.fade(body + ring + strike * 0.32 * np.exp(-t / 0.005), 0.0015, 0.025)


def tap() -> np.ndarray:
    return bb.normal(mallet(490, 0.065, 0.012), 0.45)


def chime() -> np.ndarray:
    # Leave the first contact clear even at the highest streak pitch.
    note = bb.normal(mallet(784, 0.155, 0.037), 0.45)
    return np.pad(note, (round(0.06 * bb.RATE), 0))


def jingle() -> np.ndarray:
    """Four strokes, the last sustained over a quiet open fifth. Must end within the match end's sequence."""
    out = np.zeros(round(1.1 * bb.RATE))
    for at, freq, gain in [(0, 392, 0.85), (0.11, 523.25, 1), (0.20, 659.25, 0.78), (0.36, 784, 0.9)]:
        start = round(at * bb.RATE)
        note = mallet(freq, 0.62, 0.135)
        out[start:start + note.size] += gain * note
    start = round(0.36 * bb.RATE)
    for freq in (261.63, 392):
        out[start:] += 0.36 * mallet(freq, 0.74, 0.26)
    return bb.normal(bb.fade(out, 0.001, 0.22), 0.55)


def soft() -> np.ndarray:
    return bb.normal(mallet(329.63, 0.30, 0.07), 0.4)


CUES = {
    "tap": tap,
    "chime": chime,
    "jingle": jingle,
    "soft": soft,
}


def main(argv: list[str] | None = None) -> int:
    return bb.run(argv, __doc__, "game feel", OUT_DIR, lambda: bb.cues(CUES))


if __name__ == "__main__":
    sys.exit(main())
