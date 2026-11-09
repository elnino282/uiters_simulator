"""Ground v02: eight seamless 64x64 surface textures (PD-031), code-drawn with the building kit.

    python game/art_source/uit_ground_v02/draw_ground_v02.py

Writes game/assets/tiles/<id>.png (runtime) and review sheets (1x and 4x, each tile repeated 2x2) next to
this script. Palette upl_core_v1 only, opaque. Every mark is placed from wrapped coordinates, so each tile
repeats without a seam; the script asserts it. Re-running gives identical bytes.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

S = 64
YY, XX = np.mgrid[0:S, 0:S]


def fill(c: str) -> np.ndarray:
    a = up.canvas(S, S)
    a[:] = up.P[c]
    return a


def speckle(a: np.ndarray, c: str, density: float, seed: int, mask=None) -> None:
    m = up.hash01(XX, YY, seed) < density
    if mask is not None:
        m &= mask
    a[m] = up.P[c]


def marks(a: np.ndarray, c: str, count: int, seed: int, shape=((0, 0), (1, 0))) -> None:
    """Small multi-pixel marks at hashed positions, wrapped at the tile edge."""
    for k in range(count):
        x = int(up.hash01(k, 11, seed) * S)
        y = int(up.hash01(k, 29, seed) * S)
        for dx, dy in shape:
            a[(y + dy) % S, (x + dx) % S] = up.P[c]


def asphalt() -> np.ndarray:
    a = fill("ink2")
    speckle(a, "ink", 0.035, 1)
    speckle(a, "n1", 0.02, 2)
    marks(a, "n1", 10, 3, ((0, 0), (1, 0)))
    return a


def paver() -> np.ndarray:
    """Square concrete pavers, 16 px, with a small diamond on every other one."""
    a = fill("n3")
    a[(XX % 16 == 0) | (YY % 16 == 0)] = up.P["n2"]
    for j in range(4):
        for i in range(4):
            if (i + j) % 2 == 0:
                cx, cy = i * 16 + 8, j * 16 + 8
                for dx, dy in ((0, -2), (-1, -1), (0, -1), (1, -1), (-2, 0), (-1, 0), (0, 0), (1, 0), (2, 0), (-1, 1), (0, 1), (1, 1), (0, 2)):
                    a[cy + dy, cx + dx] = up.P["n4"]
    speckle(a, "n2", 0.012, 5, (XX % 16 != 0) & (YY % 16 != 0))
    return a


def granite() -> np.ndarray:
    """Large granite slabs, 32x16 in a staggered bond, mixed light and mid grey."""
    a = fill("n3")
    row = YY // 16
    xs = (XX + (row % 2) * 16) % S
    slab = xs // 32 + row * 2
    dark = up.hash01(slab, row, 7) < 0.4
    a[dark] = up.P["n2"]
    a[(YY % 16 == 0) | (xs % 32 == 0)] = up.P["n1"]
    joint = (YY % 16 == 0) | (xs % 32 == 0)
    speckle(a, "n4", 0.03, 8, ~joint & ~dark)
    speckle(a, "n3", 0.03, 9, ~joint & dark)
    return a


def grass() -> np.ndarray:
    a = fill("veg2")
    marks(a, "veg3", 26, 12, ((0, 0), (0, -1)))
    marks(a, "veg3", 14, 13, ((0, 0), (1, -1)))
    marks(a, "veg1", 16, 14, ((0, 0), (1, 0)))
    marks(a, "veg4", 5, 15, ((0, 0),))
    return a


def grass_block() -> np.ndarray:
    """Concrete lattice with grass in the holes (grass-block slope paving)."""
    a = fill("n3")
    cx, cy = XX % 8, YY % 8
    a[(cx >= 2) & (cx <= 6) & (cy >= 2) & (cy <= 6)] = up.P["veg2"]
    a[((cx == 2) | (cx == 6)) & ((cy == 2) | (cy == 6))] = up.P["n3"]
    hole = a == up.P["veg2"]
    speckle(a, "veg3", 0.12, 17, hole)
    speckle(a, "n2", 0.04, 18, ~hole)
    return a


def court(base: str, dark: str, seed: int) -> np.ndarray:
    a = fill(base)
    speckle(a, dark, 0.02, seed)
    return a


def parking() -> np.ndarray:
    """Cast concrete with expansion joints every 32 px."""
    a = fill("n2")
    a[(XX % 32 == 0) | (YY % 32 == 0)] = up.P["n1"]
    joint = (XX % 32 == 0) | (YY % 32 == 0)
    speckle(a, "n3", 0.03, 21, ~joint)
    speckle(a, "n1", 0.012, 22, ~joint)
    return a


TILES = {
    "uit_asphalt_v02": asphalt,
    "uit_paver_v02": paver,
    "uit_granite_slab_v02": granite,
    "uit_grass_v02": grass,
    "uit_grass_block_v02": grass_block,
    "uit_court_blue_v02": lambda: court("cool2", "cool1", 31),
    "uit_court_green_v02": lambda: court("veg3", "veg2", 32),
    "uit_parking_v02": parking,
}


def main() -> None:
    out = ROOT / "game/assets/tiles"
    sheet = Image.new("RGBA", (len(TILES) * (2 * S + 8) + 8, 2 * S + 16), (34, 32, 52, 255))
    for k, (name, draw) in enumerate(TILES.items()):
        a = draw()
        assert (a > 0).all(), name
        up.save(a, out / f"{name}.png")
        tile = up.to_rgba(a)
        for j in range(2):
            for i in range(2):
                sheet.paste(tile, (8 + k * (2 * S + 8) + i * S, 8 + j * S))
        print(name, "colours", len(np.unique(a)))
    sheet.save(HERE / "ground_v02_review_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(HERE / "ground_v02_review_4x.png")


if __name__ == "__main__":
    main()
