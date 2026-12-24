#!/usr/bin/env python3
"""Synthesised sounds for the shell's UI (audit 2026-11-24; same approach as make_bb_sfx.py, PD-060).

Writes one mono 16-bit WAV per cue to game/assets/audio/ui/. No recording, no third-party sample and
nothing taken from another game: every sound is computed here from sines and seeded noise with the
helpers of make_bb_sfx.py, so the files are the project's own work.

    python tools/audio/make_ui_sfx.py            # rebuild the sounds
    python tools/audio/make_ui_sfx.py --check    # fail if a sound on disk is stale

The check allows a difference of one step per sample value: sin/exp may round differently on
another machine.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_bb_sfx as bb  # noqa: E402

OUT_DIR = bb.ROOT / "game" / "assets" / "audio" / "ui"


def notes(freqs: tuple[float, ...], step: float, ring: float, tau: float) -> np.ndarray:
    """Bell notes `step` seconds apart; the last one rings for `ring` seconds."""
    out = np.zeros(int((step * (len(freqs) - 1) + ring) * bb.RATE))
    for index, freq in enumerate(freqs):
        seconds = ring if index == len(freqs) - 1 else step * 1.6
        note = bb.bell((freq,), seconds, tau)
        begin = int(index * step * bb.RATE)
        end = min(begin + note.size, out.size)
        out[begin:end] += note[: end - begin]
    return out


def focus() -> np.ndarray:
    """The keyboard or the mouse moves to another button: a soft wooden tick."""
    t = bb.times(0.05)
    out = np.sin(2.0 * np.pi * 720.0 * t) * np.exp(-t / 0.008)
    return bb.normal(bb.fade(out, 0.001, 0.01), 0.3)


def confirm() -> np.ndarray:
    """A button is pressed: two quick rising notes, under 150 ms like every click of the UI."""
    return bb.normal(bb.fade(notes((659.3, 987.8), 0.045, 0.1, 0.035), 0.001, 0.03), 0.42)


def notice() -> np.ndarray:
    """A short notice shows in the corner: one small bell."""
    return bb.normal(bb.fade(bb.bell((987.8,), 0.28, 0.07), 0.001, 0.05), 0.4)


def item() -> np.ndarray:
    """An item is received: three rising notes."""
    return bb.normal(bb.fade(notes((1046.5, 1318.5, 1568.0), 0.07, 0.4, 0.09), 0.001, 0.06), 0.55)


def quest_done() -> np.ndarray:
    """A quest is complete: a four-note rise that ends on a chord."""
    rise = notes((784.0, 1046.5, 1318.5, 1568.0), 0.11, 0.7, 0.16)
    chord = bb.bell((1046.5, 1318.5), 0.7, 0.2)
    begin = int(0.33 * bb.RATE)
    end = min(begin + chord.size, rise.size)
    rise[begin:end] += 0.5 * chord[: end - begin]
    return bb.normal(bb.fade(rise, 0.001, 0.12), 0.6)


def door() -> np.ndarray:
    """Going through a door: a low thump and a breath of air."""
    t = bb.times(0.3)
    thump = np.sin(bb.sweep(170.0, 80.0, t)) * np.exp(-t / 0.05)
    air = bb.whoosh(0.3, 31, 60, 8) * 0.35
    return bb.normal(bb.fade(thump + air, 0.002, 0.06), 0.45)


CUES = {
    "focus": focus,
    "confirm": confirm,
    "notice": notice,
    "item": item,
    "quest_done": quest_done,
    "door": door,
}


def main(argv: list[str] | None = None) -> int:
    return bb.run(argv, __doc__, "UI", OUT_DIR, lambda: bb.cues(CUES))


if __name__ == "__main__":
    sys.exit(main())
