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
    """A hard ball ringing: a tone and two partials that are not its harmonics."""
    return (
        np.sin(2.0 * np.pi * freq * t)
        + 0.45 * np.sin(2.0 * np.pi * freq * 2.37 * t)
        + 0.2 * np.sin(2.0 * np.pi * freq * 3.31 * t + 0.7)
    ) * np.exp(-t / tau)


def knock(t: np.ndarray, freq: float, tau: float) -> np.ndarray:
    """The low body under a hit: what makes it a ball and not a click."""
    return np.sin(2.0 * np.pi * freq * t) * np.exp(-t / tau)


def clack(variant: int, seed: int, freq: float, tau: float, bite: float, body: float, level: float) -> np.ndarray:
    """Ball on ball: a click, a short high ring and a little body. Each variant rings a little higher or lower."""
    t = bb.times(0.11)
    rng = np.random.default_rng(seed + 100 * variant)
    freq *= 1.0 + float(rng.uniform(-0.07, 0.07))
    tau *= 1.0 + float(rng.uniform(-0.2, 0.2))
    hit = bite * tick(t, seed + variant, 0.0022) + ring(t, freq, tau) + body * knock(t, freq * 0.31, tau * 1.6)
    return bb.normal(bb.fade(hit, 0.0003, 0.02), level)


def ball_hard(variant: int) -> np.ndarray:
    """A full hit: a ball driven into another."""
    return clack(variant, 51, 2350.0, 0.012, 1.4, 0.55, bb.PEAK)


def ball(variant: int) -> np.ndarray:
    """An ordinary hit."""
    return clack(variant, 52, 2650.0, 0.008, 0.9, 0.3, 0.7)


def ball_soft(variant: int) -> np.ndarray:
    """Two balls that barely meet: a small tick."""
    return clack(variant, 53, 3000.0, 0.005, 0.5, 0.1, 0.5)


def break_shot(variant: int) -> np.ndarray:
    """The rack bursting: the cue ball's hit, then the balls of the rack clattering against each other."""
    t = bb.times(0.34)
    rng = np.random.default_rng(60 + variant)
    out = 1.2 * tick(t, 61 + variant, 0.003) + ring(t, 2200.0, 0.014) + 0.8 * knock(t, 520.0, 0.03)
    for _ in range(9):
        delay = float(rng.uniform(0.004, 0.11))
        later = np.maximum(t - delay, 0.0)
        level = float(rng.uniform(0.25, 0.7)) * np.exp(-delay / 0.07)
        freq = float(rng.uniform(2300.0, 3100.0))
        hit = np.sin(2.0 * np.pi * freq * later) * np.exp(-later / 0.007) + 0.3 * knock(later, freq * 0.3, 0.012)
        out += level * np.where(t >= delay, hit, 0.0)
    return bb.normal(bb.fade(out, 0.0003, 0.08), bb.PEAK)


def cue(variant: int) -> np.ndarray:
    """The tip on the cue ball: a dull knock of leather and wood, with a little of the ball."""
    t = bb.times(0.13)
    low = 420.0 * (1.0 + 0.06 * (variant - 1))
    wood = knock(t, low, 0.012) + 0.5 * knock(t, low * 1.81, 0.008) + 0.25 * knock(t, 170.0, 0.03)
    return bb.normal(bb.fade(wood + 0.5 * tick(t, 54 + variant, 0.003) + 0.25 * ring(t, 2200.0, 0.006), 0.0004, 0.03), 0.75)


def cushion(variant: int) -> np.ndarray:
    """A ball into the rubber: a soft, low thump."""
    t = bb.times(0.15)
    rng = np.random.default_rng(55 + variant)
    top = 210.0 * (1.0 + 0.08 * (variant - 1))
    thump = np.sin(bb.sweep(top, top * 0.57, t)) * np.exp(-t / 0.03)
    cloth = bb.band(rng.standard_normal(t.size), 16, 4) * np.exp(-t / 0.012)
    return bb.normal(bb.fade(thump + 0.6 * cloth, 0.0008, 0.04), 0.65)


def pocket(variant: int) -> np.ndarray:
    """A ball drops: the knock on the pocket's edge, then rolls into the hollow below."""
    t = bb.times(0.46)
    rng = np.random.default_rng(56 + variant)
    out = np.zeros_like(t)
    delay = 0.0
    for index in range(3 + variant % 2):
        freq = float(rng.uniform(190.0, 320.0))
        later = np.maximum(t - delay, 0.0)
        out += (0.62 ** index) * np.where(t >= delay, np.sin(2.0 * np.pi * freq * later) * np.exp(-later / 0.03), 0.0)
        delay += float(rng.uniform(0.07, 0.12))
    rumble = bb.band(rng.standard_normal(t.size), 40, 8) * np.exp(-t / 0.12)
    return bb.normal(bb.fade(out + 0.5 * rumble, 0.0008, 0.08), 0.7)


def roll_loop(_variant: int) -> np.ndarray:
    """Balls rolling on the cloth: a low, soft rumble that loops. PoolAudio sets how loud and how high it is."""
    seconds, overlap = 1.2, 0.2
    rng = np.random.default_rng(57)
    long = bb.band(rng.standard_normal(int((seconds + overlap + 0.2) * bb.RATE)), 70, 10)
    t = np.arange(long.size) / bb.RATE
    long *= 1.0 + 0.25 * np.sin(2.0 * np.pi * 7.0 * t) + 0.15 * np.sin(2.0 * np.pi * 11.3 * t + 1.0)
    return bb.normal(bb.seamless(long, int(seconds * bb.RATE), int(overlap * bb.RATE)), 0.5)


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


# Cue name -> (how it is built, how many variants). One variant: <name>.wav; several: <name>_1.wav, <name>_2.wav, ...
CUES = {
    "cue": (cue, 3),
    "break": (break_shot, 2),
    "ball_hard": (ball_hard, 4),
    "ball": (ball, 4),
    "ball_soft": (ball_soft, 4),
    "cushion": (cushion, 3),
    "pocket": (pocket, 3),
    "foul": (foul, 1),
    "win": (win, 1),
    "lose": (lose, 1),
}
LOOPS = {"roll_loop": roll_loop, "room_loop": room_loop}


def sounds() -> dict[str, tuple[np.ndarray, bool]]:
    """File name -> (samples, whether it loops)."""
    out: dict[str, tuple[np.ndarray, bool]] = {}
    for name, (build, count) in CUES.items():
        for variant in range(1, count + 1):
            out[f"{name}.wav" if count == 1 else f"{name}_{variant}.wav"] = (bb.to_pcm(build(variant)), False)
    for name, build in LOOPS.items():
        out[f"{name}.wav"] = (bb.to_pcm(build(1)), True)
    return out


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a sound on disk differs from a fresh build")
    args = parser.parse_args(argv)
    wanted = sounds()
    if args.check:
        stale = []
        for name, (pcm, looped) in wanted.items():
            on_disk = bb.read_wav(OUT_DIR / name)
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
    for name, (pcm, looped) in wanted.items():
        bb.write_wav(OUT_DIR / name, pcm, looped)
    total = sum(pcm.size * 2 for pcm, _ in wanted.values())
    print(f"{len(wanted)} files, {total / 1_000_000:.2f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
