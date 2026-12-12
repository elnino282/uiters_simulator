#!/usr/bin/env python3
"""Synthesised sounds of the shared game feel (GameFeel, ARCHITECTURE.md "Shared minigame feedback").

Writes one mono 16-bit WAV per cue to game/assets/audio/shared/: "tap" for a small tier (an answer picked), "chime"
for a medium tier (a pot, a point, a right answer; GameFeel raises its pitch with a streak), "jingle" for a big tier
(a match won, a top three: 2 s) and "soft" for a loss. No recording, no third-party sample and nothing taken from
another game: every sound is computed here from sines with the helpers of make_bb_sfx.py, so the files are the
project's own work.

    python tools/audio/make_gf_sfx.py            # rebuild the sounds
    python tools/audio/make_gf_sfx.py --check    # fail if a sound on disk is stale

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

OUT_DIR = bb.ROOT / "game" / "assets" / "audio" / "shared"


def tone(freq: float, seconds: float, tau: float) -> np.ndarray:
    """A soft mallet note: a sine with a little of its octave, dying in `tau` seconds."""
    t = bb.times(seconds)
    return (np.sin(2.0 * np.pi * freq * t) + 0.25 * np.sin(4.0 * np.pi * freq * t)) * np.exp(-t / tau)


def place(out: np.ndarray, note: np.ndarray, at: float) -> None:
    start = int(round(at * bb.RATE))
    end = min(out.size, start + note.size)
    out[start:end] += note[: end - start]


def tap() -> np.ndarray:
    """A small tier: a short wooden tap."""
    t = bb.times(0.07)
    body = np.sin(2.0 * np.pi * 1180.0 * t) * np.exp(-t / 0.012)
    knock = np.sin(2.0 * np.pi * 540.0 * t) * np.exp(-t / 0.018) * 0.5
    return bb.normal(bb.fade(body + knock, 0.0005, 0.02), 0.45)


def chime() -> np.ndarray:
    """A medium tier: a bright two-note rise (C6 then G6) that GameFeel pitches up with a streak."""
    out = np.zeros(int(round(0.42 * bb.RATE)))
    place(out, tone(1046.5, 0.3, 0.09), 0.0)
    place(out, tone(1568.0, 0.34, 0.11), 0.07)
    return bb.normal(bb.fade(out, 0.001, 0.06), 0.5)


def jingle() -> np.ndarray:
    """A big tier: a rising C major arpeggio, two passing notes, then a held bright chord; 2 s."""
    seconds = 2.0
    out = np.zeros(int(round(seconds * bb.RATE)))
    for index, freq in enumerate((523.3, 659.3, 784.0, 1046.5)):
        place(out, tone(freq, 0.5, 0.18), index * 0.13)
    place(out, tone(880.0, 0.4, 0.14) * 0.8, 0.62)
    place(out, tone(987.8, 0.4, 0.14) * 0.8, 0.74)
    for freq in (523.3, 659.3, 784.0, 1046.5, 1318.5):
        place(out, tone(freq, 1.1, 0.45) * 0.55, 0.9)
    t = bb.times(seconds)
    pad = (np.sin(2.0 * np.pi * 261.6 * t) + 0.5 * np.sin(2.0 * np.pi * 392.0 * t)) * 0.12
    pad *= np.minimum(t / 0.3, 1.0) * np.exp(-t / 1.2)
    return bb.normal(bb.fade(out + pad, 0.002, 0.35), 0.6)


def soft() -> np.ndarray:
    """A loss: two quiet falling notes, kind and short."""
    out = np.zeros(int(round(0.6 * bb.RATE)))
    place(out, tone(659.3, 0.35, 0.12), 0.0)
    place(out, tone(523.3, 0.45, 0.16), 0.16)
    return bb.normal(bb.fade(out, 0.002, 0.1), 0.35)


CUES = {
    "tap": tap,
    "chime": chime,
    "jingle": jingle,
    "soft": soft,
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
            print(f"Stale game feel sounds: {stale}; not built by this tool: {extra}", file=sys.stderr)
            return 1
        print(f"Game feel sounds up to date: {len(wanted)} files")
        return 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, pcm in wanted.items():
        bb.write_wav(OUT_DIR / name, pcm, False)
    total = sum(pcm.size * 2 for pcm in wanted.values())
    print(f"{len(wanted)} files, {total / 1_000:.0f} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
