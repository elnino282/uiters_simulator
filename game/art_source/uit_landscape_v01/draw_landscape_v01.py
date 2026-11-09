"""Landscape kit v01 (P3c-1): small outdoor props, code-drawn with the building kit.

    python game/art_source/uit_landscape_v01/draw_landscape_v01.py

Writes game/assets/campus/landscape/<id>.png and 1x / 4x review sheets next to this script. Palette
upl_core_v1 only, binary alpha, 3/4 top-down, dark outline, light from the upper left (STYLE_GUIDE).
The palm and the flagpole are the Tòa E drafts republished as stand-alone runtime files, unchanged.
After the 2026 panoramas described in docs/campus/APPEARANCE_EVIDENCE.md; nothing traced.
"""
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

OUT = ROOT / "game/assets/campus/landscape"
KEY = {
    "a": "ink", "s": "ink2", "1": "n1", "2": "n2", "3": "n3", "w": "n4",
    "g": "veg1", "G": "veg2", "l": "veg3", "L": "veg4",
    "e": "earth1", "E": "earth2", "t": "earth3",
    "d": "cool1", "C": "cool2", "c": "cool3", "r": "warm1", "R": "warm2", "o": "warm3",
}


def sprite(rows: list[str]) -> np.ndarray:
    w = max(len(r) for r in rows)
    a = up.canvas(w, len(rows))
    up.draw_rows(a, 0, 0, [r.ljust(w, ".") for r in rows], KEY)
    return a


# White concrete bench with blue lettering on the backrest ("UIT JOB FAIR" benches, panoramas 03, 24, 25).
BENCH = [
    ".aaaaaaaaaaaaaaaaaaaaaaaa.",
    ".awwwwwwwwwwwwwwwwwwwwwwa.",
    ".awCwCwCwCCCwwCwCCwCCwwwa.",
    ".awCCCwCwwCwwwCwCwwCwCwwa.",
    ".a3333333333333333333333a.",
    ".aaaaaaaaaaaaaaaaaaaaaaaa.",
    "aaaaaaaaaaaaaaaaaaaaaaaaaa",
    "awwwwwwwwwwwwwwwwwwwwwwwwa",
    "awwwwwwwwwwwwwwwwwwwwwwwwa",
    "a222222222222222222222222a",
    "aaaaaaaaaaaaaaaaaaaaaaaaaa",
    "...a33a............a33a...",
    "...a33a............a33a...",
    "...a22a............a22a...",
    "...aaaa............aaaa...",
]

# Blue-and-white dolphin-shaped litter bin (panoramas 07, 25, 29, 53).
DOLPHIN_BIN = [
    "....aaaa......",
    "...acCCCa.....",
    "..acCCCCCa.aa.",
    "..aCCCCCCCaCa.",
    ".aCCaCCCCCCda.",
    ".aCCCCCCCCda..",
    ".aCwwwwCCCa...",
    ".awwaaaawCa...",
    ".awassssaCa...",
    ".awassssaCa...",
    ".awwaaaawCa...",
    ".aCwwwwwCda...",
    ".aCCwwwCCda...",
    "..aCCCCCda....",
    "..aCCCCCda....",
    "...adddda.....",
    "..a222222a....",
    "..aaaaaaaa....",
]

# White bowl planter with a clipped ball shrub (Sân cờ, panorama 02).
PLANTER = [
    "......aaaaaa......",
    "....aalllLllaa....",
    "...alGlGlllGlGa...",
    "..aGlGGlGlGGlGGa..",
    "..aGGlGGGGlGGGga..",
    "..aGGGGGlGGGGgga..",
    "..agGGGGGGGGggga..",
    "...agGGgGGgggga...",
    "....aaggggggaa....",
    ".aaaaaaaaaaaaaaaa.",
    "awwwwwwwwwwwwwww3a",
    "aw333333333333322a",
    ".a33333333333322a.",
    ".a3333333333322a..",
    "..a22222222222a...",
    "...a222222222a....",
    "....aaaaaaaaa.....",
]

# Direction sign: blue board with white lines on a grey pole.
SIGN = [
    "aaaaaaaaaaaaaa",
    "adddddddddddda",
    "adwwwwwwwwCCda",
    "adCCCCCCCCCCda",
    "adwwwwwwCCCCda",
    "adCCCCCCCCCCda",
    "adwwwwwwwwwCda",
    "adddddddddddda",
    "aaaaaaaaaaaaaa",
    ".....a22a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    ".....a21a.....",
    "....aa21aa....",
    "....a2221a....",
    "....aaaaaa....",
]


def hedge() -> np.ndarray:
    """Clipped hedge segment, 32 px wide; segments placed every 32 px read as one hedge."""
    w, h = 32, 14
    a = up.canvas(w, h)
    up.rect(a, 0, 1, w - 1, h - 1, "ink")
    up.rect(a, 1, 0, w - 2, 0, "ink")
    up.rect(a, 1, 1, w - 2, h - 2, "veg2")
    up.rect(a, 1, 1, w - 2, 2, "veg3")
    up.rect(a, 1, h - 5, w - 2, h - 2, "veg1")
    yy, xx = np.mgrid[0:h, 0:w]
    body = (xx >= 1) & (xx <= w - 2)
    a[(up.hash01(xx, yy, 41) < 0.10) & body & (yy >= 3) & (yy <= h - 6)] = up.P["veg3"]
    a[(up.hash01(xx, yy, 42) < 0.08) & body & (yy >= 1) & (yy <= 2)] = up.P["veg4"]
    a[(up.hash01(xx, yy, 43) < 0.12) & body & (yy >= 3) & (yy <= h - 6)] = up.P["veg1"]
    return a


def shed_roof() -> np.ndarray:
    """Motorbike shed roof, 96x30: dark corrugated sheet seen from above, lighter front edge."""
    w, h = 96, 30
    a = up.canvas(w, h)
    up.rect(a, 0, 0, w - 1, h - 1, "ink")
    up.rect(a, 1, 1, w - 2, h - 4, "cool1")
    yy, xx = np.mgrid[0:h, 0:w]
    a[(xx % 4 == 2) & (xx >= 1) & (xx <= w - 2) & (yy >= 1) & (yy <= h - 4)] = up.P["ink2"]
    up.rect(a, 1, 1, w - 2, 1, "cool2")
    up.rect(a, 1, h - 3, w - 2, h - 2, "n2")
    return a


def shed_posts() -> np.ndarray:
    """Four steel posts of the shed, 96x26; the roof sprite sits on their tops."""
    w, h = 96, 26
    a = up.canvas(w, h)
    for x in (2, 32, 61, 91):
        up.rect(a, x, 0, x + 2, h - 1, "ink")
        up.rect(a, x + 1, 0, x + 1, h - 2, "n2")
    return a


SPRITES = {
    "uit_bench_lettered_v01": lambda: sprite(BENCH),
    "uit_dolphin_bin_v01": lambda: sprite(DOLPHIN_BIN),
    "uit_planter_round_v01": lambda: sprite(PLANTER),
    "uit_sign_post_v01": lambda: sprite(SIGN),
    "uit_hedge_v01": hedge,
    "uit_bike_shed_roof_v01": shed_roof,
    "uit_bike_shed_posts_v01": shed_posts,
}
REPUBLISHED = {
    "uit_palm_v01": ROOT / "game/art_source/uit_building_e_v01/export_draft/uit_palm_v01.png",
    "uit_flagpole_v01": ROOT / "game/art_source/uit_building_e_v01/export_draft/uit_flagpole_v01.png",
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    images = []
    for name, draw in SPRITES.items():
        a = draw()
        size = up.save(a, OUT / f"{name}.png")
        images.append(up.to_rgba(a))
        print(name, size)
    for name, src in REPUBLISHED.items():
        up.check_png(src)
        shutil.copyfile(src, OUT / f"{name}.png")
        images.append(Image.open(src).convert("RGBA"))
        print(name, images[-1].size, "(republished)")
    # Red and blue parked motorbikes: the first two 20x14 frames of the Tòa B sheet, as stand-alone files.
    sheet_src = Image.open(ROOT / "game/assets/campus/toa_b/uit_motorbike_v01.png").convert("RGBA")
    for k, name in enumerate(("uit_motorbike_red_v01", "uit_motorbike_blue_v01")):
        frame = sheet_src.crop((k * 20, 0, k * 20 + 20, 14))
        frame.save(OUT / f"{name}.png")
        up.check_png(OUT / f"{name}.png")
        images.append(frame)
        print(name, frame.size, "(republished)")
    width = sum(im.width + 6 for im in images) + 6
    height = max(im.height for im in images) + 12
    sheet = Image.new("RGBA", (width, height), (82, 122, 73, 255))
    x = 6
    for im in images:
        sheet.alpha_composite(im, (x, height - 6 - im.height))
        x += im.width + 6
    sheet.save(HERE / "landscape_v01_review_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(HERE / "landscape_v01_review_4x.png")


if __name__ == "__main__":
    main()
