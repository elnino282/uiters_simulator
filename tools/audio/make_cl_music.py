#!/usr/bin/env python3
"""Synthesised music of Ghế nóng UITERS (PD-112, CLASSROOM.md §9): the beds under a question and the stings of a turn.

Makes four looping beds that grow with the ladder (questions 1-5, 6-10, 11-14 and 15), a looping bed for a lifeline
that waits, and the stings (into the seat, 50:50, locked in, right, a safe step, wrong, the top step, a turn's end with
points and at zero). The stings are mono 16-bit WAV files in game/assets/audio/classroom/hotseat/, which answer at
once. A bed is long and only fades in, so the game carries it as Ogg Vorbis (PX-47: about 60 % of its size as an
imported WAV) and its WAV master stays in game/art_source/classroom_hotseat_v01/. No recording, no
third-party sample and no tune of a television show: the four-note motif (D A G B flat) and the chord row are written
for this game, and every sound is computed here from sines, saws and seeded noise, so the files are the project's own.

    python tools/audio/make_cl_music.py            # rebuild the sounds (a changed bed needs ffmpeg with libvorbis)
    python tools/audio/make_cl_music.py --check    # fail if a sound on disk is stale

The check allows a difference of two steps per sample value: the FFT may round differently on another machine. Each
Ogg file names the SHA-256 of the master it was encoded from in a comment and has as many samples as it (a bed one
sample short would click at the join), so the check needs no encoder.
"""
from __future__ import annotations

import argparse
import hashlib
import struct
import subprocess
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_bb_sfx as bb  # noqa: E402

OUT_DIR = bb.ROOT / "game" / "assets" / "audio" / "classroom" / "hotseat"
MASTER_DIR = bb.ROOT / "game" / "art_source" / "classroom_hotseat_v01"
VORBIS_QUALITY = "4"
MASTER_TAG = b"MASTER_SHA256="
SR = bb.RATE
# Saws are computed at this many times the rate and filtered down, so their overtones do not fold back.
OVER = 4
# The game's own motif (steps 1, 5, 4 and flat 6 of D minor) and its bright form for a happy end.
MOTIF = (62, 69, 67, 70)
MOTIF_MAJOR = (62, 69, 67, 71)
# D minor, B flat, G minor, A: one chord a bar, over a held low D.
ROW = ((50, 57, 62, 65), (46, 58, 62, 65), (43, 58, 62, 67), (45, 57, 61, 64))
# Seconds of hall after a sound.
TAIL = 0.9


def hz(midi: float) -> float:
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def count(seconds: float) -> int:
    return int(round(seconds * SR))


def times(seconds: float) -> np.ndarray:
    return np.arange(count(seconds)) / SR


def shaped(x: np.ndarray, gain) -> np.ndarray:
    """`x` with each frequency scaled by gain(frequency): a filter without a phase shift."""
    spectrum = np.fft.rfft(x)
    return np.fft.irfft(spectrum * gain(np.fft.rfftfreq(x.size, 1.0 / SR)), x.size)


def lowpass(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    return shaped(x, lambda f: 1.0 / np.sqrt(1.0 + (f / cutoff) ** (2 * order)))


def highpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    return shaped(x, lambda f: 1.0 / np.sqrt(1.0 + (cutoff / np.maximum(f, 1e-6)) ** 4))


def envelope(n: int, attack: float, release: float) -> np.ndarray:
    env = np.ones(n)
    a = min(int(attack * SR), n)
    r = min(int(release * SR), n)
    if a:
        env[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    if r:
        env[-r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    return env


def saws(freq, n: int, seed: int, voices: int = 3, cents: float = 8.0) -> np.ndarray:
    """Detuned saw voices at `freq` (a number, or one value per sample)."""
    rng = np.random.default_rng(seed)
    freq = np.repeat(np.broadcast_to(np.asarray(freq, dtype=float), (n,)), OVER)
    out = np.zeros(n * OVER)
    for voice in range(voices):
        detune = 2.0 ** ((voice - (voices - 1) / 2) * cents / 1200.0)
        phase = np.cumsum(freq * detune) / (SR * OVER) + rng.random()
        out += 2.0 * (phase % 1.0) - 1.0
    spectrum = np.fft.rfft(out)
    spectrum[np.fft.rfftfreq(out.size, 1.0 / (SR * OVER)) > SR * 0.45] = 0.0
    return np.fft.irfft(spectrum, out.size)[::OVER] / voices


def pad(chord: tuple[int, ...], seconds: float, bright: float, seed: int) -> np.ndarray:
    """Sustained strings: detuned saws under a low-pass, slow in and out."""
    n = count(seconds)
    out = np.zeros(n)
    for index, midi in enumerate(chord):
        out += saws(hz(midi), n, seed + index)
    tremolo = 1.0 + 0.06 * np.sin(2 * np.pi * 5.3 * np.arange(n) / SR)
    return lowpass(out / len(chord), bright) * envelope(n, 0.45, 0.6) * tremolo


def brass(midi, seconds: float, seed: int, bright: float = 1800.0) -> np.ndarray:
    """A horn-like note: saws whose brightness opens with the attack. `midi` may glide (one value per sample)."""
    n = count(seconds)
    freq = hz(midi) if np.isscalar(midi) else 440.0 * 2.0 ** ((np.asarray(midi)[:n] - 69) / 12.0)
    raw = saws(freq, n, seed, voices=4, cents=6.0)
    open_ = np.exp(-np.arange(n) / SR / 0.5) * 0.7 + 0.3
    dark, lit = lowpass(raw, 500.0), lowpass(raw, bright)
    return (dark * (1 - open_) + lit * open_) * envelope(n, 0.03, min(0.25, seconds / 2))


def thump(pitch: float, seconds: float, drop: float = 0.75) -> np.ndarray:
    t = times(seconds)
    freq = pitch * (drop + (1 - drop) * np.exp(-t / 0.03))
    return np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t / (seconds / 4.5)) * envelope(t.size, 0.002, 0.02)


def knock(pitch: float, seconds: float) -> np.ndarray:
    """A thump with two overtones, so a phone's speaker plays it too."""
    return thump(pitch, seconds) + 0.35 * thump(pitch * 2, seconds) + 0.2 * thump(pitch * 4, seconds)


def heartbeat(beat: float) -> np.ndarray:
    """Lub-dub inside one beat."""
    out = np.zeros(count(beat))
    lub, dub = knock(62.0, 0.26), knock(54.0, 0.22) * 0.7
    out[: lub.size] += lub
    at = int(min(0.3, beat * 0.32) * SR)
    out[at: at + dub.size] += dub
    return out


def timpani(midi: int, seconds: float = 1.1, seed: int = 7) -> np.ndarray:
    t = times(seconds)
    f = hz(midi)
    body = sum(np.sin(2 * np.pi * f * ratio * t) * amp for ratio, amp in ((1, 1.0), (1.5, 0.5), (1.99, 0.3), (2.44, 0.15)))
    skin = lowpass(np.random.default_rng(seed).standard_normal(t.size), 900.0) * np.exp(-t / 0.03)
    return (body * np.exp(-t / (seconds / 4)) + skin * 1.5) * envelope(t.size, 0.002, 0.05) * 0.5


def pluck(midi: int, seconds: float = 0.4) -> np.ndarray:
    """A soft mallet note for the repeating figure."""
    t = times(seconds)
    f = hz(midi)
    tone = (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t / 0.05)
            + 0.12 * np.sin(2 * np.pi * 3 * f * t) * np.exp(-t / 0.03))
    return tone * np.exp(-t / (seconds / 3.5)) * envelope(t.size, 0.003, 0.03)


def bell(midi: int, seconds: float = 1.0) -> np.ndarray:
    t = times(seconds)
    f = hz(midi)
    tone = sum(np.sin(2 * np.pi * f * ratio * t) * amp * np.exp(-t / tau)
               for ratio, amp, tau in ((1, 1.0, seconds / 3), (2.76, 0.35, seconds / 8), (5.4, 0.15, seconds / 14))
               if f * ratio < SR * 0.45)
    return tone * envelope(t.size, 0.002, 0.05)


def tick(high: bool) -> np.ndarray:
    t = times(0.05)
    return (np.sin(2 * np.pi * (2100 if high else 1700) * t) * np.exp(-t / 0.006)
            + 0.4 * np.sin(2 * np.pi * 650 * t) * np.exp(-t / 0.012))


def put(buffer: np.ndarray, at: float, sound: np.ndarray, gain: float = 1.0) -> None:
    start = count(at)
    end = min(start + sound.size, buffer.size)
    if end > start:
        buffer[start:end] += sound[: end - start] * gain


def room(x: np.ndarray, wet: float = 0.22) -> np.ndarray:
    """A hall: the dry sound plus a decaying noise tail. The result is TAIL seconds longer."""
    t = times(TAIL)
    echo = np.random.default_rng(900).standard_normal(t.size) * np.exp(-t / (TAIL / 5))
    echo[: int(0.012 * SR)] = 0.0
    echo = lowpass(echo, 4500.0) / 20.0
    n = x.size + echo.size - 1
    tail = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(echo, n), n)
    out = wet * tail
    out[: x.size] += x
    return out * envelope(n, 0.0, 0.25)


def fold(sound: np.ndarray, length: int) -> np.ndarray:
    """Wraps what runs past `length` samples back to the start, so the result loops without a seam."""
    out = sound[:length].copy()
    rest = sound[length:]
    while rest.size:
        part = rest[:length]
        out[: part.size] += part
        rest = rest[length:]
    return out


# ---- beds ----------------------------------------------------------------------------------------------------------

def bed(bpm: float, tier: int) -> np.ndarray:
    """Four bars over ROW: a heartbeat and strings; kettledrums from tier 2, a mallet figure from 3, low horns at 4."""
    beat = 60.0 / bpm
    bar = beat * 4
    length = count(bar * 4)
    mix = np.zeros(length + count(1.5))
    for index, chord in enumerate(ROW):
        put(mix, index * bar, pad(chord, bar + 0.5, 700.0 + 350.0 * tier, 100 * tier + index), 0.5 + 0.08 * tier)
        drone = count(bar + 0.4)
        put(mix, index * bar, lowpass(saws(hz(38), drone, 60 + index, 2, 4.0), 160.0) * envelope(drone, 0.3, 0.4), 0.28)
    pulse = heartbeat(beat)
    for index in range(16):
        if tier >= 2 or index % 2 == 0:
            put(mix, index * beat, pulse, 0.95 if index % 4 == 0 else 0.7)
    if tier >= 2:
        for index in range(4):
            put(mix, index * bar, timpani(38), 0.5)
            if index % 2 == 1:
                put(mix, index * bar + beat * 3.5, timpani(33, 0.7), 0.35)
    if tier >= 3:
        for index, chord in enumerate(ROW):
            last = MOTIF[3] + 12 if index % 2 else chord[3] + 12
            figure = (chord[2] + 12, chord[1] + 12, chord[3] + 12, chord[1] + 12, chord[2] + 12, chord[1] + 12, MOTIF[2] + 12, last)
            for step, midi in enumerate(figure):
                put(mix, index * bar + step * beat / 2, pluck(midi), 0.16 if step % 2 else 0.22)
    if tier >= 4:
        for index in (0, 2):
            for step, midi in enumerate(MOTIF):
                put(mix, index * bar + step * beat * 2, brass(midi - 24, beat * 2.1, 300 + step), 0.5)
        for index in range(4):
            put(mix, index * bar + beat * 2.5, timpani(38, 0.6), 0.3)
    # The loop is filtered after it is folded: a filter over the whole loop treats its two ends as neighbours.
    return bb.normal(highpass(fold(room(mix, 0.25), length), 28.0), 0.7)


def help_bed() -> np.ndarray:
    """A lifeline waits: a clock at two ticks a second over one held chord. 8 s."""
    length = count(8.0)
    mix = np.zeros(length + count(1.0))
    put(mix, 0.0, pad((50, 57, 64), 8.4, 800.0, 501), 0.45)
    for index in range(16):
        put(mix, index * 0.5, tick(index % 2 == 0), 0.5)
    for index in range(4):
        put(mix, index * 2.0, knock(58.0, 0.3), 0.55)
    return bb.normal(fold(room(mix, 0.2), length), 0.6)


# ---- stings --------------------------------------------------------------------------------------------------------

def intro() -> np.ndarray:
    """Into the seat: the lights sweep down, one orchestral hit, then the motif."""
    mix = np.zeros(count(2.4))
    t = times(0.7)
    glide = 1300.0 * (80.0 / 1300.0) ** (t / 0.7)
    sweep = np.sin(2 * np.pi * np.cumsum(glide) / SR) * envelope(t.size, 0.05, 0.05) * 0.4
    hiss = lowpass(np.random.default_rng(3).standard_normal(t.size), 3000.0) * np.linspace(0.0, 0.3, t.size) ** 2 * 3
    put(mix, 0.0, sweep + hiss)
    put(mix, 0.7, timpani(38, 1.4), 1.2)
    for index, midi in enumerate((38, 50, 57, 62, 65)):
        put(mix, 0.7, brass(midi, 0.55, 20 + index), 0.35)
    for index, midi in enumerate(MOTIF):
        put(mix, 0.95 + index * 0.17, brass(midi, 0.9 if index == 3 else 0.2, 30 + index, 2600.0), 0.6)
        put(mix, 0.95 + index * 0.17, bell(midi + 12, 0.5), 0.12)
    return bb.normal(room(mix, 0.3), 0.8)


def fifty() -> np.ndarray:
    """50:50: a quick zap, then two notes for the two answers left."""
    mix = np.zeros(count(0.55))
    t = times(0.12)
    glide = 1500.0 * (600.0 / 1500.0) ** (t / 0.12)
    put(mix, 0.0, lowpass(np.sign(np.sin(2 * np.pi * np.cumsum(glide) / SR)), 5000.0) * envelope(t.size, 0.002, 0.03) * 0.25)
    put(mix, 0.12, bell(81, 0.35), 0.6)
    put(mix, 0.24, bell(74, 0.3), 0.6)
    return bb.normal(room(mix, 0.15), 0.6)


def final() -> np.ndarray:
    """Locked in: everything drops to one low note."""
    mix = np.zeros(count(1.0))
    put(mix, 0.0, brass(np.linspace(50.0, 38.0, count(0.9)), 0.9, 41, 900.0), 0.9)
    put(mix, 0.0, timpani(38, 1.0), 0.9)
    put(mix, 0.0, bell(62, 0.5), 0.15)
    return bb.normal(room(mix, 0.25), 0.75)


def correct(safe: bool) -> np.ndarray:
    """Right: a bright major chord jumps up; a safe step adds a drum roll and a second, higher chord."""
    seconds = 2.0 if safe else 1.3
    mix = np.zeros(count(seconds))
    for index, midi in enumerate((50, 62, 66, 69, 74)):
        put(mix, 0.0, brass(midi, seconds - 0.2, 50 + index, 3000.0), 0.4)
    for index, midi in enumerate((74, 78, 81, 86) + ((90,) if safe else ())):
        put(mix, 0.02 + index * 0.07, bell(midi, 0.9), 0.3)
    put(mix, 0.0, timpani(38, 1.0), 0.7)
    if safe:
        for index in range(10):
            put(mix, 0.5 + index * 0.07, timpani(50, 0.3, 70 + index), 0.15 + 0.03 * index)
        for index, midi in enumerate((62, 66, 69, 74, 78)):
            put(mix, 1.2, brass(midi, 0.7, 80 + index, 3200.0), 0.4)
    return bb.normal(room(mix, 0.28), 0.8)


def wrong() -> np.ndarray:
    """Wrong: a dissonant chord sinks."""
    mix = np.zeros(count(1.7))
    sink = -3.0 * (1 - np.exp(-times(1.6) / 0.5))
    for index, midi in enumerate((38, 50, 51, 56)):
        put(mix, 0.0, brass(midi + sink, 1.6, 90 + index, 1400.0), 0.5)
    put(mix, 0.0, timpani(33, 1.4), 1.0)
    put(mix, 0.0, knock(48.0, 0.5), 0.8)
    return bb.normal(room(mix, 0.3), 0.8)


def ending(major: bool, grand: bool) -> np.ndarray:
    """A turn ends on the motif: slow and minor at zero, major with points, a fanfare for the top step."""
    step = 0.28 if grand else 0.5
    hold = 2.6 if grand else 1.6
    notes = MOTIF_MAJOR if major else MOTIF
    mix = np.zeros(count(step * 4 + hold + 0.3))
    for index, midi in enumerate(notes):
        put(mix, index * step, brass(midi, step * 1.15, 110 + index, 2600.0 if major else 1500.0), 0.7)
        put(mix, index * step, brass(midi - 12, step * 1.15, 120 + index, 1500.0), 0.45)
        if grand:
            put(mix, index * step, timpani(38 if index % 2 == 0 else 45, 0.6), 0.6)
    at = step * 4
    chord = (38, 50, 57, 62, 66, 69, 74) if major else (38, 50, 57, 62, 65)
    for index, midi in enumerate(chord):
        put(mix, at, brass(midi, hold, 130 + index, 3000.0 if major else 1300.0), 0.4)
    put(mix, at, timpani(38, 1.6), 1.0)
    if major:
        for index, midi in enumerate((74, 78, 81, 86, 90, 93) if grand else (74, 78, 81)):
            put(mix, at + 0.05 + index * 0.09, bell(midi, 1.2), 0.25)
    if grand:
        for index in range(14):
            put(mix, at + 0.9 + index * 0.08, timpani(50, 0.3, 140 + index), 0.12 + 0.02 * index)
        for index, midi in enumerate((50, 62, 66, 69, 74, 78)):
            put(mix, at + 2.0, brass(midi, 0.6, 150 + index, 3200.0), 0.45)
        put(mix, at + 2.0, timpani(38, 1.0), 1.0)
    return bb.normal(room(mix, 0.3), 0.8)


LOOPS = {
    "bed_1": lambda: bed(60.0, 1),
    "bed_2": lambda: bed(72.0, 2),
    "bed_3": lambda: bed(84.0, 3),
    "bed_4": lambda: bed(96.0, 4),
    "bed_help": help_bed,
}
STINGS = {
    "intro": intro,
    "fifty": fifty,
    "final": final,
    "correct": lambda: correct(False),
    "safe": lambda: correct(True),
    "wrong": wrong,
    "win": lambda: ending(True, True),
    "end_points": lambda: ending(True, False),
    "end_zero": lambda: ending(False, False),
}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def encode(master: Path, target: Path) -> None:
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(master), "-map_metadata", "-1", "-c:a", "libvorbis",
                    "-q:a", VORBIS_QUALITY, "-metadata", MASTER_TAG.decode() + digest(master),
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", str(target)], check=True)


def read_ogg(path: Path) -> tuple[str, int]:
    """The master's SHA-256 a Vorbis file names and its number of samples; ("", 0) without them."""
    data = path.read_bytes() if path.exists() else b""
    tag, last_page = data.find(MASTER_TAG), data.rfind(b"OggS")
    if tag < 0 or last_page < 0:
        return "", 0
    named = data[tag + len(MASTER_TAG):][:64].decode("ascii", "replace")
    return named, struct.unpack_from("<q", data, last_page + 6)[0]


def is_stale(path: Path, pcm: np.ndarray, looped: bool) -> bool:
    on_disk = bb.read_wav(path)
    return (on_disk is None or on_disk.size != pcm.size or np.max(np.abs(on_disk.astype(np.int32) - pcm)) > 2
            or bb.has_loop(path) != looped)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a sound on disk differs from a fresh build")
    args = parser.parse_args(argv)
    beds = {name: bb.to_pcm(build()) for name, build in LOOPS.items()}
    stings = {name: bb.to_pcm(build()) for name, build in STINGS.items()}
    # A master within the tolerance is kept as it is, so its Ogg file is not encoded again for nothing.
    stale_masters = [name for name, pcm in beds.items() if is_stale(MASTER_DIR / f"{name}.wav", pcm, True)]
    if args.check:
        stale = [f"{name}.wav" for name, pcm in stings.items() if is_stale(OUT_DIR / f"{name}.wav", pcm, False)]
        stale += [f"{name}.wav (master)" for name in stale_masters]
        stale += [f"{name}.ogg" for name, pcm in beds.items() if name not in stale_masters
                  and read_ogg(OUT_DIR / f"{name}.ogg") != (digest(MASTER_DIR / f"{name}.wav"), pcm.size)]
        wanted = {f"{name}.wav" for name in stings} | {f"{name}.ogg" for name in beds}
        extra = sorted(path.name for path in OUT_DIR.iterdir() if path.suffix in (".wav", ".ogg") and path.name not in wanted)
        if stale or extra:
            print(f"Stale hot seat music: {stale}; not built by this tool: {extra}", file=sys.stderr)
            return 1
        print(f"Hot seat music up to date: {len(wanted)} files")
        return 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    MASTER_DIR.mkdir(parents=True, exist_ok=True)
    for name, pcm in stings.items():
        bb.write_wav(OUT_DIR / f"{name}.wav", pcm, False)
    for name, pcm in beds.items():
        master, target = MASTER_DIR / f"{name}.wav", OUT_DIR / f"{name}.ogg"
        if name in stale_masters:
            bb.write_wav(master, pcm, True)
        if read_ogg(target) != (digest(master), pcm.size):
            encode(master, target)
    files = [path for path in OUT_DIR.iterdir() if path.suffix in (".wav", ".ogg")]
    print(f"{len(files)} files, {sum(path.stat().st_size for path in files) / 1_000:.0f} KB, "
          f"{sum(pcm.size for pcm in [*beds.values(), *stings.values()]) / SR:.1f} s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
