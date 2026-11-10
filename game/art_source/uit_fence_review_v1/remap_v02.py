"""Fence v02 (audit F-13): the approved v01 fence and pillar, remapped onto upl_core_v1.

    python game/art_source/uit_fence_review_v1/remap_v02.py

The v01 runtime copies (game/assets/campus/fence/uit_fence_{fence,pillar}_v01.png) use a 20-colour pastel palette
that is not upl_core_v1. This keeps every pixel where it is and replaces each opaque colour with the nearest
upl_core_v1 colour in OKLab, so the design the owner approved stays the same and only the colours snap to the
project palette. MANUAL overrides a mapping where the nearest colour loses a highlight or a shadow (checked at 4x).
Writes uit_fence_{fence,pillar}_v02.png next to the v01 files, plus 1x / 4x review sheets (v01 above, v02 below)
next to this script. The v01 files are read, never changed.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

FENCE = ROOT / "game/assets/campus/fence"
PAIRS = [("uit_fence_fence_v01", "uit_fence_fence_v02"), ("uit_fence_pillar_v01", "uit_fence_pillar_v02")]
# source hex -> upl_core_v1 short name, where the nearest colour is not the right one (checked at 4x):
# two greys snap to blue and leave blue specks on the white pickets and the stone base; the yellow pillar snaps to a
# skin tone, so its body uses the sand ramp (earth4 lit and mid, earth3 shade) instead.
MANUAL: dict[str, str] = {
    "#aeb1c5": "n3",
    "#575560": "n1",
    "#fbd983": "earth4",
    "#f6d481": "earth4",
    "#e3bd66": "earth3",
}


def _lin(c: np.ndarray) -> np.ndarray:
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def oklab(rgb: np.ndarray) -> np.ndarray:
    r, g, b = np.moveaxis(_lin(np.asarray(rgb, float)), -1, 0)
    l = np.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    m = np.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    s = np.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return np.stack([0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                     1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                     0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s], -1)


PALETTE = np.array(up.RGB[1:], float)
PAL_LAB = oklab(PALETTE)


def nearest(rgb: tuple[int, int, int]) -> int:
    key = "#%02x%02x%02x" % rgb
    if key in MANUAL:
        return up.P[MANUAL[key]]
    d = ((PAL_LAB - oklab(np.array(rgb, float))) ** 2).sum(-1)
    return int(d.argmin()) + 1


def remap(src: Path) -> tuple[np.ndarray, list[str]]:
    arr = np.array(Image.open(src).convert("RGBA"))
    if not np.isin(arr[:, :, 3], (0, 255)).all():
        raise ValueError(f"{src.name}: soft alpha in the source")
    out = np.zeros(arr.shape[:2], np.uint8)
    log = []
    opaque = arr[:, :, 3] == 255
    for rgb in sorted({tuple(int(v) for v in p) for p in arr[opaque][:, :3]}):
        idx = nearest(rgb)
        out[opaque & (arr[:, :, :3] == rgb).all(-1)] = idx
        log.append("#%02x%02x%02x -> %s" % (*rgb, up.NAMES[idx - 1]))
    return out, log


def main() -> None:
    before, after = [], []
    for old, new in PAIRS:
        a, log = remap(FENCE / f"{old}.png")
        size = up.save(a, FENCE / f"{new}.png")
        before.append(Image.open(FENCE / f"{old}.png").convert("RGBA"))
        after.append(up.to_rgba(a))
        print(new, size)
        for line in log:
            print("  ", line)
    width = sum(im.width + 6 for im in before) + 6
    height = max(im.height for im in before) * 2 + 18
    sheet = Image.new("RGBA", (width, height), (82, 122, 73, 255))
    x = 6
    for b, a in zip(before, after):
        sheet.alpha_composite(b, (x, 6))
        sheet.alpha_composite(a, (x, 12 + max(im.height for im in before)))
        x += b.width + 6
    sheet.save(HERE / "fence_v02_review_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(HERE / "fence_v02_review_4x.png")


if __name__ == "__main__":
    main()
