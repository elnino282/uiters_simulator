"""upl_core_v1 palette, indexed canvases and checks shared by the building codeart scripts.

Images are numpy index arrays (H, W) of uint8: 0 = transparent, 1..27 = palette entry in upl_core_v1 order.
`to_rgba()` turns them into binary-alpha RGBA PIL images, so every export is palette-exact by construction.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[5]                     # repository root
PALETTE_JSON = ROOT / "game/art_source/palettes/upl_core_v1.json"
_hex = [c["hex"].lstrip("#") for c in json.loads(PALETTE_JSON.read_text(encoding="utf-8"))["colors"]]
RGB = [(0, 0, 0)] + [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in _hex]

# short names, in upl_core_v1 order (index = position + 1)
NAMES = ["ink", "ink2", "n1", "n2", "n3", "n4", "veg1", "veg2", "veg3", "veg4", "earth1", "earth2", "earth3", "earth4",
         "cool1", "cool2", "cool3", "warm1", "warm2", "warm3", "skin1", "skin2", "skin3", "skin4",
         "uit1", "uit2", "uit3"]  # UIT brand ramp (2026-11-11): UIT-branded items only
assert len(NAMES) == len(_hex), "upl_core_v1 changed: update NAMES"
P = {n: i + 1 for i, n in enumerate(NAMES)}
P["none"] = 0


def canvas(w: int, h: int) -> np.ndarray:
    return np.zeros((h, w), np.uint8)


def rect(a: np.ndarray, x0: int, y0: int, x1: int, y1: int, c: str) -> None:
    """Fill the inclusive rectangle, clipped to the canvas."""
    h, w = a.shape
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, w - 1), min(y1, h - 1)
    if x0 <= x1 and y0 <= y1:
        a[y0:y1 + 1, x0:x1 + 1] = P[c]


def px(a: np.ndarray, x: int, y: int, c: str) -> None:
    if 0 <= y < a.shape[0] and 0 <= x < a.shape[1]:
        a[y, x] = P[c]


def draw_rows(a: np.ndarray, x: int, y: int, rows: list[str], key: dict[str, str]) -> None:
    """Stamp a small hand-drawn sprite: rows of characters, `key` maps a character to a colour name ('.' = skip)."""
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != "." and ch != " ":
                px(a, x + i, y + j, key[ch])


def outline(a: np.ndarray, c: str = "ink") -> np.ndarray:
    """Return a copy with a 1 px 4-connected outline around every opaque region (canvas must have a 1 px margin)."""
    solid = a > 0
    ring = np.zeros_like(solid)
    ring[1:] |= solid[:-1]; ring[:-1] |= solid[1:]; ring[:, 1:] |= solid[:, :-1]; ring[:, :-1] |= solid[:, 1:]
    out = a.copy()
    out[ring & ~solid] = P[c]
    return out


def crop(a: np.ndarray, pad: int = 0) -> tuple[np.ndarray, tuple[int, int]]:
    """Crop to the opaque bbox plus `pad`; returns (array, (x0, y0)) of the crop in the source canvas."""
    ys, xs = np.nonzero(a)
    x0, y0 = max(xs.min() - pad, 0), max(ys.min() - pad, 0)
    x1, y1 = min(xs.max() + pad, a.shape[1] - 1), min(ys.max() + pad, a.shape[0] - 1)
    return a[y0:y1 + 1, x0:x1 + 1].copy(), (int(x0), int(y0))


def to_rgba(a: np.ndarray) -> Image.Image:
    lut = np.array([(r, g, b, 255) for r, g, b in RGB], np.uint8)
    lut[0] = (0, 0, 0, 0)
    return Image.fromarray(lut[a], "RGBA")


def from_rgba(im: Image.Image) -> np.ndarray:
    """Read an existing upl_core_v1 sprite back into indices (raises on off-palette or soft-alpha pixels)."""
    arr = np.array(im.convert("RGBA"))
    out = np.zeros(arr.shape[:2], np.uint8)
    alpha = arr[:, :, 3]
    if not np.isin(alpha, (0, 255)).all():
        raise ValueError("non-binary alpha")
    for i, rgb in enumerate(RGB[1:], start=1):
        m = (arr[:, :, 0] == rgb[0]) & (arr[:, :, 1] == rgb[1]) & (arr[:, :, 2] == rgb[2]) & (alpha == 255)
        out[m] = i
    if ((alpha == 255) & (out == 0)).any():
        raise ValueError("pixel outside upl_core_v1")
    return out


def check_png(path: Path) -> tuple[int, int]:
    """Fail loudly if a written PNG has soft alpha or a colour outside upl_core_v1; return its size."""
    im = Image.open(path)
    from_rgba(im)
    return im.size


def save(a: np.ndarray, path: Path) -> tuple[int, int]:
    path.parent.mkdir(parents=True, exist_ok=True)
    to_rgba(a).save(path)
    return check_png(path)


def hash01(x, y, seed: int = 0):
    """Deterministic per-pixel noise in [0, 1) for sparse texture marks (works on numpy arrays)."""
    v = (np.asarray(x, np.int64) * 73856093) ^ (np.asarray(y, np.int64) * 19349663) ^ (seed * 83492791)
    v = (v ^ (v >> 13)) * 1274126177
    return ((v ^ (v >> 16)) & 0xFFFF) / 65536.0
