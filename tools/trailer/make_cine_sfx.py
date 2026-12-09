"""The trailer's own transition sounds, synthesised (no recording, no third-party sample), as tools/audio/make_*_sfx.py.

    .venv/bin/python tools/trailer/make_cine_sfx.py trailer_out/sfx

Writes whoosh.wav, riser.wav and impact.wav (44.1 kHz, mono, 16 bit).
"""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100


def _save(path: Path, samples: np.ndarray) -> None:
    peak = float(np.abs(samples).max()) or 1.0
    data = (samples / peak * 0.89 * 32767).astype(np.int16)
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(data.tobytes())


def _noise(seconds: float, seed: int) -> np.ndarray:
    return np.random.default_rng(seed).standard_normal(int(seconds * RATE))


def _lowpass(samples: np.ndarray, cutoff: np.ndarray) -> np.ndarray:
    """One-pole low-pass whose cutoff (Hz) changes sample by sample."""
    out = np.zeros_like(samples)
    alpha = 1.0 - np.exp(-2.0 * np.pi * cutoff / RATE)
    last = 0.0
    for i in range(len(samples)):
        last += alpha[i] * (samples[i] - last)
        out[i] = last
    return out


def whoosh() -> np.ndarray:
    n = int(0.55 * RATE)
    t = np.linspace(0.0, 1.0, n)
    swept = _lowpass(_noise(0.55, 1), 300.0 + 5200.0 * np.sin(np.pi * t) ** 2)
    return swept * np.sin(np.pi * t) ** 1.5


def riser() -> np.ndarray:
    n = int(1.8 * RATE)
    t = np.linspace(0.0, 1.0, n)
    air = _lowpass(_noise(1.8, 2), 200.0 + 7000.0 * t ** 2)
    tone = np.sin(2.0 * np.pi * np.cumsum(180.0 * 2.0 ** (2.0 * t)) / RATE)
    return (air * 0.8 + tone * 0.25) * t ** 2


def impact() -> np.ndarray:
    n = int(1.1 * RATE)
    t = np.arange(n) / RATE
    thump = np.sin(2.0 * np.pi * np.cumsum(38.0 + 90.0 * np.exp(-t * 30.0)) / RATE) * np.exp(-t * 4.5)
    crack = _lowpass(_noise(1.1, 3), np.full(n, 2600.0)) * np.exp(-t * 22.0)
    return thump + crack * 0.5


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name, make in (("whoosh", whoosh), ("riser", riser), ("impact", impact)):
        _save(out / f"{name}.wav", make())
        print(out / f"{name}.wav")


if __name__ == "__main__":
    main()
