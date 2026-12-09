"""Beat map of a song for the trailer edit (docs/TRAILER.md).

    .venv/bin/python tools/trailer/beatmap.py <song.mp3|wav> [--drums drums.wav] --out trailer_out/beatmap.json

Finds the tempo and the beat phase from the onset envelope (of the drum stem when there is one), then prints the
loudness of every bar so that the sections (verse, build, chorus) can be read off. ffmpeg decodes the audio.
"""
import argparse
import json
import subprocess

import numpy as np

RATE = 22050
HOP = 256


def decode(path: str) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32)


def envelope(samples: np.ndarray) -> np.ndarray:
    frames = len(samples) // HOP
    energy = (samples[:frames * HOP].reshape(frames, HOP) ** 2).sum(axis=1)
    flux = np.diff(np.log1p(1000.0 * energy), prepend=0.0)
    return np.maximum(flux, 0.0)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("song")
    parser.add_argument("--drums")
    parser.add_argument("--out", required=True)
    parser.add_argument("--bpm-range", default="100,170")
    args = parser.parse_args()
    song = decode(args.song)
    onset = envelope(decode(args.drums) if args.drums else song)
    step = HOP / RATE
    low, high = (float(x) for x in args.bpm_range.split(","))
    best = (0.0, 0.0, 0.0)
    for bpm in np.arange(low, high, 0.05):
        period = 60.0 / bpm / step
        for phase in np.linspace(0.0, period, 24, endpoint=False):
            index = np.round(np.arange(phase, len(onset) - 1, period)).astype(int)
            score = float(onset[index].mean())
            if score > best[0]:
                best = (score, bpm, phase * step)
    _, bpm, phase = best
    beat = 60.0 / bpm
    beats = np.arange(phase, len(song) / RATE, beat)
    bars = []
    for k in range(0, len(beats) - 4, 4):
        a, b = int(beats[k] * RATE), int(beats[k + 4] * RATE)
        rms = float(np.sqrt((song[a:b] ** 2).mean()))
        bars.append({"bar": k // 4, "t": round(float(beats[k]), 3), "db": round(20 * np.log10(max(rms, 1e-6)), 1)})
    with open(args.out, "w", encoding="utf-8") as out:
        json.dump({"bpm": round(float(bpm), 2), "beat_s": round(beat, 4), "first_beat_s": round(float(phase), 3),
                   "bars": bars}, out, indent=1)
    print(f"bpm {bpm:.2f} first beat {phase:.3f}s; {len(bars)} bars")
    for row in bars:
        print(f"{row['bar']:3d} {row['t']:7.2f}s {row['db']:6.1f} dB " + "#" * max(0, int(row["db"] + 40)))


if __name__ == "__main__":
    main()
