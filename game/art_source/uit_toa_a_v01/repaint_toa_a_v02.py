"""Tòa A v02: repaint the v01 walls light blue (CONFLICTS C-21), keeping every other pixel.

    python game/art_source/uit_toa_a_v01/repaint_toa_a_v02.py

The 2026 panorama "Đường vào tòa nhà A" (SOURCES S27) shows light-blue walls with darker blue bands at the floor
lines and the plinth, and white louvred window panels. The v01 sprite (hand-drawn in Pixelorama, 2026-11-07) has
cream walls. This script rewrites only the wall pixels of the published v01 PNG into a new _v02 file, so the
silhouette, the openings, the green roof and every pivot stay exactly as approved:

  neutral_4  (wall face)                      -> cool_3   light blue
  neutral_3  that is NOT part of a louvre     -> cool_2   darker blue floor lines, sills and bands
  neutral_3  that IS part of a louvre panel   -> unchanged (the white louvres of the panorama)

A louvre panel is a run of neutral_3 that touches the neutral_1 slat lines; a floor band is a run that does not.
Nothing else is touched: roof, glass, outlines and shadows keep their colours. Re-running gives identical bytes.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

SRC = ROOT / "game/assets/campus/buildings/uit_building_toa_a_v01.png"
DST = ROOT / "game/assets/campus/buildings/uit_building_toa_a_v02.png"
WALL, BAND, LOUVRE_LINE = "n4", "n3", "n1"
WALL_NEW, BAND_NEW = "cool3", "cool2"


def louvre_mask(a: np.ndarray) -> np.ndarray:
    """neutral_3 pixels in a run that touches a neutral_1 slat line (4-connected flood through neutral_3)."""
    band = a == up.P[BAND]
    seed = np.zeros_like(band)
    lines = a == up.P[LOUVRE_LINE]
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        seed |= band & np.roll(np.roll(lines, dy, 0), dx, 1)
    grown = seed
    for _ in range(400):
        nxt = grown.copy()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nxt |= band & np.roll(np.roll(grown, dy, 0), dx, 1)
        if np.array_equal(nxt, grown):
            break
        grown = nxt
    return grown


def main() -> None:
    a = up.from_rgba(Image.open(SRC))
    out = a.copy()
    louvres = louvre_mask(a)
    out[a == up.P[WALL]] = up.P[WALL_NEW]
    out[(a == up.P[BAND]) & ~louvres] = up.P[BAND_NEW]
    size = up.save(out, DST)
    changed = int((out != a).sum())
    print(f"{DST.name} {size}: {changed} pixels repainted "
          f"({int((a == up.P[WALL]).sum())} wall, {int(((a == up.P[BAND]) & ~louvres).sum())} band, "
          f"{int(louvres.sum())} louvre kept)")
    # Review sheets: v01 and v02 side by side on the campus lawn colour.
    pad, gap = 8, 12
    one, two = Image.open(SRC).convert("RGBA"), Image.open(DST).convert("RGBA")
    sheet = Image.new("RGBA", (pad * 2 + gap + one.width + two.width, pad * 2 + one.height), (82, 122, 73, 255))
    sheet.alpha_composite(one, (pad, pad))
    sheet.alpha_composite(two, (pad + one.width + gap, pad))
    sheet.save(HERE / "toa_a_v02_review_1x.png")
    crop = (430, 520, 790, 760)
    det = Image.new("RGBA", (pad * 2 + gap + (crop[2] - crop[0]) * 2, pad * 2 + crop[3] - crop[1]), (82, 122, 73, 255))
    det.alpha_composite(one.crop(crop), (pad, pad))
    det.alpha_composite(two.crop(crop), (pad + crop[2] - crop[0] + gap, pad))
    det.resize((det.width * 4, det.height * 4), Image.NEAREST).save(HERE / "toa_a_v02_review_4x.png")


if __name__ == "__main__":
    main()
