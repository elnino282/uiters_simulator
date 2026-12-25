#!/usr/bin/env python3
"""Synthesised sounds for the basketball versus match (G8S S1, PD-060).

Writes one mono 16-bit WAV per cue to game/assets/audio/basketball/. No recording, no third-party
sample and nothing taken from another game: every sound is computed here from sines, square waves
and seeded noise, so the files are the project's own work. The crowd and the music loop: their
WAVs carry a `smpl` chunk with the loop points, which Godot's importer reads ("Detect From WAV"),
so the .import files keep their defaults.

    python tools/audio/make_bb_sfx.py            # rebuild the sounds
    python tools/audio/make_bb_sfx.py --check    # fail if a sound on disk is stale

The check allows a difference of one step per sample value: sin/exp may round differently on
another machine.
"""
from __future__ import annotations

import argparse
import struct
import sys
import wave
from collections.abc import Callable
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "game" / "assets" / "audio" / "basketball"
RATE = 22050
PEAK = 0.80
LOOPS = ("crowd_loop", "music_loop")


def times(seconds: float) -> np.ndarray:
    return np.arange(int(round(seconds * RATE))) / RATE


def smooth(signal: np.ndarray, width: int) -> np.ndarray:
    """A moving average: a cheap low-pass."""
    width = max(int(width), 1)
    return np.convolve(signal, np.ones(width) / width, mode="same")


def band(signal: np.ndarray, low_width: int, high_width: int) -> np.ndarray:
    """Roughly the band between two moving-average low-passes (`high_width` < `low_width`)."""
    return smooth(signal, high_width) - smooth(signal, low_width)


def fade(signal: np.ndarray, attack: float = 0.003, release: float = 0.02) -> np.ndarray:
    out = signal.copy()
    a = min(int(attack * RATE), out.size // 2)
    r = min(int(release * RATE), out.size // 2)
    if a > 0:
        out[:a] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    if r > 0:
        out[-r:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)
    return out


def normal(signal: np.ndarray, level: float = PEAK) -> np.ndarray:
    return signal * (level / np.max(np.abs(signal)))


def sweep(f_from: float, f_to: float, t: np.ndarray) -> np.ndarray:
    """The phase of a sine whose pitch glides exponentially from f_from to f_to over t."""
    duration = t[-1] if t[-1] > 0 else 1.0
    freq = f_from * (f_to / f_from) ** (t / duration)
    return 2.0 * np.pi * np.cumsum(freq) / RATE


def square(phase: np.ndarray) -> np.ndarray:
    return np.sign(np.sin(phase))


# ---- one-shot cues ------------------------------------------------------------------------------

def dribble() -> np.ndarray:
    """The ball on the court: a short low thump with a rubbery click."""
    t = times(0.14)
    rng = np.random.default_rng(11)
    body = np.sin(sweep(150.0, 70.0, t)) * np.exp(-t / 0.045)
    click = smooth(rng.standard_normal(t.size), 4) * np.exp(-t / 0.006)
    return normal(fade(body + 0.35 * click, 0.001, 0.02))


def swish() -> np.ndarray:
    """The net: a soft rush of noise that falls away."""
    t = times(0.42)
    rng = np.random.default_rng(12)
    noise = band(rng.standard_normal(t.size), 40, 3)
    env = (1.0 - np.exp(-t / 0.02)) * np.exp(-t / 0.12)
    return normal(fade(noise * env, 0.005, 0.05), 0.7)


def rim() -> np.ndarray:
    """The ball off the rim: a few inharmonic metal partials."""
    t = times(0.55)
    out = np.zeros_like(t)
    for freq, amp, tau in ((523.0, 1.0, 0.16), (1347.0, 0.6, 0.09), (2211.0, 0.35, 0.05), (3120.0, 0.2, 0.03)):
        out += amp * np.sin(2.0 * np.pi * freq * t) * np.exp(-t / tau)
    rng = np.random.default_rng(13)
    out += 0.3 * smooth(rng.standard_normal(t.size), 2) * np.exp(-t / 0.004)
    return normal(fade(out, 0.001, 0.05), 0.65)


def board() -> np.ndarray:
    """The ball off the backboard: a hollow woody knock."""
    t = times(0.18)
    rng = np.random.default_rng(14)
    out = np.sin(2.0 * np.pi * 190.0 * t) * np.exp(-t / 0.05) + 0.5 * np.sin(2.0 * np.pi * 410.0 * t) * np.exp(-t / 0.03)
    out += 0.4 * smooth(rng.standard_normal(t.size), 3) * np.exp(-t / 0.008)
    return normal(fade(out, 0.001, 0.03), 0.7)


def dunk() -> np.ndarray:
    """A dunk: a deep boom under a rattled rim."""
    t = times(0.7)
    boom = np.sin(sweep(110.0, 45.0, t)) * np.exp(-t / 0.18)
    metal = rim()
    out = boom.copy()
    out[: metal.size] += 0.55 * metal
    return normal(fade(out, 0.001, 0.08))


def block() -> np.ndarray:
    """A block: a sharp hand-on-ball slap."""
    t = times(0.16)
    rng = np.random.default_rng(15)
    slap = (rng.standard_normal(t.size) - smooth(rng.standard_normal(t.size), 6)) * np.exp(-t / 0.018)
    thump = np.sin(2.0 * np.pi * 240.0 * t) * np.exp(-t / 0.03)
    return normal(fade(slap + 0.8 * thump, 0.001, 0.03))


def whoosh(seconds: float, seed: int, low: int, high: int) -> np.ndarray:
    t = times(seconds)
    rng = np.random.default_rng(seed)
    noise = band(rng.standard_normal(t.size), low, high)
    env = np.sin(np.pi * t / t[-1]) ** 2
    return noise * env


def steal() -> np.ndarray:
    """A steal: a quick swipe of air."""
    return normal(fade(whoosh(0.24, 16, 18, 2), 0.002, 0.02), 0.6)


def dash() -> np.ndarray:
    """A dash: a lower, shorter push of air."""
    return normal(fade(whoosh(0.2, 17, 40, 6), 0.002, 0.02), 0.55)


def bell(freqs: tuple[float, ...], seconds: float, tau: float) -> np.ndarray:
    t = times(seconds)
    out = np.zeros_like(t)
    for index, freq in enumerate(freqs):
        out += (0.6 ** index) * (np.sin(2.0 * np.pi * freq * t) + 0.3 * np.sin(4.0 * np.pi * freq * t)) * np.exp(-t / tau)
    return out


def ding() -> np.ndarray:
    """The meter enters its green window: a small bright bell."""
    return normal(fade(bell((1318.5,), 0.3, 0.08), 0.001, 0.04), 0.5)


def perfect() -> np.ndarray:
    """A release in the green: two rising bell notes."""
    first = bell((1318.5,), 0.12, 0.05)
    second = bell((1760.0,), 0.4, 0.1)
    out = np.zeros(first.size + second.size)
    out[: first.size] += first
    out[first.size:] += second
    return normal(fade(out, 0.001, 0.05), 0.6)


def super_shot() -> np.ndarray:
    """A super shot winds up: a fast rising square sweep with a shimmer."""
    t = times(0.7)
    tone = square(sweep(220.0, 1100.0, t)) * (0.6 + 0.4 * np.sin(2.0 * np.pi * 18.0 * t))
    tone = smooth(tone, 3) * np.minimum(1.0, t / 0.05) * np.exp(-np.maximum(t - 0.5, 0.0) / 0.06)
    return normal(fade(tone, 0.002, 0.04), 0.55)


def whistle() -> np.ndarray:
    """The referee's whistle: two close tones with a trill."""
    t = times(0.55)
    trill = 1.0 + 0.012 * np.sin(2.0 * np.pi * 28.0 * t)
    out = np.sin(2.0 * np.pi * np.cumsum(2900.0 * trill) / RATE) + 0.6 * np.sin(2.0 * np.pi * np.cumsum(3080.0 * trill) / RATE)
    env = np.minimum(1.0, t / 0.02) * np.where(t > 0.45, np.exp(-(t - 0.45) / 0.03), 1.0)
    return normal(fade(out * env, 0.005, 0.03), 0.45)


def beep(freq: float, seconds: float) -> np.ndarray:
    t = times(seconds)
    return normal(fade(smooth(square(2.0 * np.pi * freq * t), 4) * np.exp(-t / (seconds * 0.8)), 0.002, 0.03), 0.45)


def buzzer() -> np.ndarray:
    """The end of a period: a harsh, flat horn."""
    t = times(1.0)
    out = square(2.0 * np.pi * 220.0 * t) + square(2.0 * np.pi * 233.1 * t) + 0.5 * square(2.0 * np.pi * 440.0 * t)
    return normal(fade(smooth(out, 5), 0.01, 0.12), 0.5)


def crowd_voices(seconds: float, seed: int, low: int, high: int) -> np.ndarray:
    """Many unvoiced voices: band noise with a fast, uneven amplitude."""
    t = times(seconds)
    rng = np.random.default_rng(seed)
    noise = band(rng.standard_normal(t.size), low, high)
    flutter = 1.0 + 0.35 * smooth(rng.standard_normal(t.size), 600) * 25.0
    return noise * np.clip(flutter, 0.3, 1.7)


def cheer() -> np.ndarray:
    """The crowd cheers: a swell of voices that fades."""
    t = times(1.6)
    out = crowd_voices(1.6, 18, 30, 4)
    env = np.minimum(1.0, t / 0.12) * np.exp(-np.maximum(t - 0.3, 0.0) / 0.45)
    return normal(fade(out * env, 0.01, 0.15), 0.6)


def ooh() -> np.ndarray:
    """The crowd goes "ooh": low voices that rise and fall."""
    t = times(1.0)
    out = crowd_voices(1.0, 19, 60, 14)
    vowel = np.sin(sweep(260.0, 330.0, t)) * 0.4
    env = np.sin(np.pi * np.minimum(t / 0.9, 1.0)) ** 1.5
    return normal(fade((out + vowel * np.abs(out).mean() * 3.0) * env, 0.01, 0.1), 0.5)


# ---- loops --------------------------------------------------------------------------------------

def seamless(long: np.ndarray, length: int, overlap: int) -> np.ndarray:
    """`length` samples whose end runs into their start: the tail past `length` crossfades over the head."""
    out = long[:length].copy()
    ramp = np.linspace(0.0, 1.0, overlap)
    out[:overlap] = long[:overlap] * ramp + long[length : length + overlap] * (1.0 - ramp)
    return out


def crowd_loop() -> np.ndarray:
    """The crowd's murmur under the whole match (loops)."""
    length = int(4.0 * RATE)
    overlap = int(0.5 * RATE)
    out = crowd_voices((length + overlap) / RATE, 20, 50, 6)
    return normal(seamless(out, length, overlap), 0.35)


def music_loop() -> np.ndarray:
    """A short original chiptune bed: Am F C G twice at 120 bpm, square bass, arpeggio and a hi-hat."""
    bpm = 120.0
    beat = 60.0 / bpm
    bars = 8
    length = int(round(bars * 4 * beat * RATE))
    out = np.zeros(length)
    rng = np.random.default_rng(21)
    chords = [(57, 60, 64), (53, 57, 60), (48, 52, 55), (55, 59, 62)] * 2  # Am F C G (MIDI)

    def note(midi: int, start: float, seconds: float, level: float, duty_square: bool) -> None:
        begin = int(round(start * RATE))
        t = times(seconds)
        freq = 440.0 * 2.0 ** ((midi - 69) / 12.0)
        wave_ = square(2.0 * np.pi * freq * t) if duty_square else 2.0 * np.abs(2.0 * ((freq * t) % 1.0) - 1.0) - 1.0
        tone = fade(smooth(wave_, 3) * np.exp(-t / (seconds * 0.9)), 0.002, min(0.03, seconds / 3))
        end = min(begin + tone.size, length)
        out[begin:end] += level * tone[: end - begin]

    for bar, chord in enumerate(chords):
        bar_start = bar * 4 * beat
        for eighth in range(8):
            note(chord[0] - 12, bar_start + eighth * beat / 2, beat / 2 * 0.9, 0.5, False)
        for sixteenth in range(16):
            pitch = chord[sixteenth % 3] + 12
            note(pitch, bar_start + sixteenth * beat / 4, beat / 4 * 0.8, 0.18, True)
        for eighth in range(8):
            if eighth % 2 == 1:
                begin = int(round((bar_start + eighth * beat / 2) * RATE))
                hat = times(0.04)
                click = (rng.standard_normal(hat.size) - smooth(rng.standard_normal(hat.size), 3)) * np.exp(-hat / 0.01)
                out[begin : begin + hat.size] += 0.12 * click
    return normal(out, 0.5)


CUES = {
    "dribble": dribble,
    "swish": swish,
    "rim": rim,
    "board": board,
    "dunk": dunk,
    "block": block,
    "steal": steal,
    "dash": dash,
    "ding": ding,
    "perfect": perfect,
    "super": super_shot,
    "whistle": whistle,
    "beep": lambda: beep(880.0, 0.14),
    "buzzer": buzzer,
    "cheer": cheer,
    "ooh": ooh,
    "crowd_loop": crowd_loop,
    "music_loop": music_loop,
}


# ---- files --------------------------------------------------------------------------------------

def to_pcm(samples: np.ndarray) -> np.ndarray:
    return np.round(np.clip(samples, -1.0, 1.0) * 32767.0).astype("<i2")


def smpl_chunk(frames: int) -> bytes:
    """A RIFF `smpl` chunk with one forward loop over the whole sound."""
    header = struct.pack("<9I", 0, 0, int(1e9 / RATE), 60, 0, 0, 0, 1, 0)
    loop = struct.pack("<6I", 0, 0, 0, frames, 0, 0)
    body = header + loop
    return b"smpl" + struct.pack("<I", len(body)) + body


def write_wav(path: Path, pcm: np.ndarray, looped: bool = False, rate: int = RATE) -> None:
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(rate)
        out.writeframes(pcm.tobytes())
    if looped:
        data = bytearray(path.read_bytes())
        data += smpl_chunk(pcm.size)
        data[4:8] = struct.pack("<I", len(data) - 8)
        path.write_bytes(bytes(data))


def read_wav(path: Path, rate: int = RATE) -> np.ndarray | None:
    if not path.exists():
        return None
    with wave.open(str(path), "rb") as source:
        if (source.getnchannels(), source.getsampwidth(), source.getframerate()) != (1, 2, rate):
            return None
        return np.frombuffer(source.readframes(source.getnframes()), dtype="<i2")


def has_loop(path: Path) -> bool:
    return b"smpl" in path.read_bytes()[-80:]


def cues(builders: dict[str, Callable[[], np.ndarray]], loops: tuple[str, ...] = ()) -> dict[str, tuple[np.ndarray, int, bool]]:
    """Every sound of a CUES table as run() takes them."""
    return {f"{name}.wav": (to_pcm(build()), RATE, name in loops) for name, build in builders.items()}


def run(argv: list[str] | None, doc: str, label: str, out_dir: Path,
        sounds: Callable[[], dict[str, tuple[np.ndarray, int, bool]]]) -> int:
    """The command line of a sound tool. `sounds()` returns file name -> (pcm, rate, looped)."""
    parser = argparse.ArgumentParser(description=doc.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a sound on disk differs from a fresh build")
    args = parser.parse_args(argv)
    wanted = sounds()
    if args.check:
        stale = []
        for name, (pcm, rate, looped) in wanted.items():
            on_disk = read_wav(out_dir / name, rate)
            if on_disk is None or on_disk.size != pcm.size or np.max(np.abs(on_disk.astype(np.int32) - pcm)) > 1:
                stale.append(name)
            elif has_loop(out_dir / name) != looped:
                stale.append(name)
        extra = sorted(path.name for path in out_dir.glob("*.wav") if path.name not in wanted)
        if stale or extra:
            print(f"Stale {label} sounds: {stale}; not built by this tool: {extra}", file=sys.stderr)
            return 1
        print(f"{label[0].upper()}{label[1:]} sounds up to date: {len(wanted)} files")
        return 0
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, (pcm, rate, looped) in wanted.items():
        write_wav(out_dir / name, pcm, looped, rate)
    print(f"{len(wanted)} files, {sum(pcm.size * 2 for pcm, _, _ in wanted.values()) / 1000:.0f} KB")
    return 0


def main(argv: list[str] | None = None) -> int:
    return run(argv, __doc__, "basketball", OUT_DIR, lambda: cues(CUES, LOOPS))


if __name__ == "__main__":
    sys.exit(main())
