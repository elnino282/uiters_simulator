"""Gate B art set v01 (F-07): the rear gate on Xa lộ Hà Nội, code-drawn with the building kit.

    python game/art_source/uit_gate_b_v01/draw_gate_b_v01.py

Writes game/assets/campus/uit_gate/uit_gate_b_*_v01.png and 1x / 4x review sheets next to this script.
Palette upl_core_v1 only, binary alpha, 3/4 top-down, 1 px ink outline, light from the upper left
(docs/art/STYLE_GUIDE.md). Nothing is traced and no image model is used; the Pixelorama bridge was not
running, so the kit's index canvases are the agreed fallback.

Appearance after panorama 53 "Cổng B" of cs.uitmap.site, recorded in docs/campus/APPEARANCE_EVIDENCE.md
(two tall tan piers, a yellow steel bar gate, a cream single-storey booth with a flat roof and yellow
grilles, a red parasol with plastic chairs) and CONFLICTS.md C-17 (brown stone sign on one pier).
C-17's older source (S01) calls the leaves orange and the booth yellow; the owner dates the campus to
August 2026, so panorama 53 wins and the disagreement is recorded in the manifests.

Sizes follow the layout scale of about 10.6 px per metre: a 3.2 m pier is 34 px, a 4.5 m gate leaf is
48 px wide, a 3 m booth is 32 px wide. No sprite is rotated and no text is drawn below 5 px: the sign
carries bars that read as lettering, not readable words.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

OUT = ROOT / "game/assets/campus/uit_gate"
KEY = {
    "a": "ink", "s": "ink2", "1": "n1", "2": "n2", "3": "n3", "w": "n4",
    "g": "veg1", "G": "veg2", "l": "veg3", "L": "veg4",
    "e": "earth1", "E": "earth2", "t": "earth3", "T": "earth4",
    "d": "cool1", "C": "cool2", "c": "cool3",
    "r": "warm1", "R": "warm2", "o": "warm3",
}


def sprite(rows: list[str]) -> np.ndarray:
    w = max(len(r) for r in rows)
    a = up.canvas(w, len(rows))
    up.draw_rows(a, 0, 0, [r.ljust(w, ".") for r in rows], KEY)
    return a


def pillar() -> np.ndarray:
    """Tan brick pier, 9 x 34: a lit cap, a shaft lit on the left and shaded on the right, brick courses."""
    a = up.canvas(9, 34)
    up.rect(a, 0, 0, 8, 3, "ink")            # cap block, outlined
    up.rect(a, 1, 1, 7, 1, "earth4")         # cap top face, lit from above
    up.rect(a, 1, 2, 6, 2, "earth3")
    up.px(a, 7, 2, "earth2")
    up.rect(a, 1, 4, 7, 32, "ink")           # shaft outline
    up.rect(a, 2, 4, 6, 31, "earth3")
    up.rect(a, 2, 4, 2, 31, "earth4")        # left highlight
    up.rect(a, 6, 4, 6, 31, "earth2")        # right shade
    for y in range(7, 31, 4):                # brick courses
        up.rect(a, 2, y, 6, y, "earth2")
        up.px(a, 2, y, "earth3")
    up.rect(a, 1, 32, 7, 32, "earth2")       # contact band
    up.rect(a, 1, 4, 7, 4, "earth1")         # under-cap overhang shadow
    up.rect(a, 1, 33, 7, 33, "ink")
    return a


def leaf() -> np.ndarray:
    """One closed half of the yellow steel bar gate, 48 x 24: a framed panel of 2 px vertical bars."""
    a = up.canvas(48, 24)
    up.rect(a, 0, 0, 47, 0, "ink")
    up.rect(a, 0, 1, 47, 1, "warm3")         # top rail
    up.rect(a, 0, 2, 47, 2, "warm2")
    up.rect(a, 0, 3, 47, 3, "ink")
    up.rect(a, 0, 19, 47, 19, "ink")         # bottom rail
    up.rect(a, 0, 20, 47, 20, "warm3")
    up.rect(a, 0, 21, 47, 21, "warm2")
    up.rect(a, 0, 22, 47, 23, "ink")
    for x in (0, 46):                        # stiles at both ends of the leaf
        up.rect(a, x, 4, x + 1, 18, "ink")
        up.rect(a, x, 4, x, 18, "warm3")
        up.px(a, x + 1, 4, "ink")
    up.rect(a, 46, 4, 47, 18, "ink")
    up.rect(a, 46, 4, 46, 18, "warm2")
    for x in range(4, 44, 6):                # bars
        up.rect(a, x, 4, x, 18, "warm3")
        up.rect(a, x + 1, 4, x + 1, 18, "warm2")
    return a


def booth() -> np.ndarray:
    """Cream guard booth, 32 x 42: flat roof seen from above, yellow window grilles, dark doorway."""
    a = up.canvas(32, 42)
    up.rect(a, 0, 0, 31, 14, "ink")          # roof slab
    up.rect(a, 1, 1, 30, 10, "n3")           # roof top face
    up.rect(a, 1, 1, 30, 2, "n4")            # lit front lip of the parapet
    up.rect(a, 2, 3, 29, 3, "n2")            # inner NW parapet shadow
    up.rect(a, 1, 11, 30, 13, "n2")          # roof fascia
    up.rect(a, 1, 15, 30, 40, "ink")         # wall block
    up.rect(a, 2, 15, 29, 39, "n4")
    up.rect(a, 26, 15, 29, 39, "n3")         # shaded right wall
    up.rect(a, 2, 15, 25, 16, "n2")          # roof eave overhang shadow on lit wall
    up.rect(a, 26, 15, 29, 16, "ink2")       # roof eave overhang shadow on shaded wall
    up.rect(a, 2, 36, 29, 39, "n2")          # plinth
    up.rect(a, 2, 39, 29, 39, "n1")          # bottom contact band
    for x0 in (4, 17):                       # two grilled windows
        up.rect(a, x0, 19, x0 + 9, 31, "ink")
        up.rect(a, x0 + 1, 20, x0 + 8, 30, "warm3")
        for x in range(x0 + 2, x0 + 8, 2):
            up.rect(a, x, 20, x, 30, "warm2")
        up.rect(a, x0 + 1, 20, x0 + 8, 20, "earth2")
    up.rect(a, 13, 24, 18, 39, "ink")        # doorway on the campus side
    up.rect(a, 14, 25, 17, 38, "cool1")
    up.px(a, 15, 28, "cool2"); up.px(a, 16, 27, "cool2")
    up.rect(a, 14, 25, 14, 38, "ink2")
    up.rect(a, 1, 41, 30, 41, "ink")
    return a


# Brown granite sign on the pier: two lines of gold lettering and an address line, drawn as bars.
SIGN = [
    "aaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    "aEEEEEEEEEEEEEEEEEEEEEEEEEEa",
    "aEeeeeeeeeeeeeeeeeeeeeeeeeEa",
    "aEe.www..www..wwww..www..eEa",
    "aEe.www..www..wwww..www..eEa",
    "aEeeeeeeeeeeeeeeeeeeeeeeeeEa",
    "aEe.ttt..tttt..ttt..ttttteEa",
    "aEe.ttt..tttt..ttt..ttttteEa",
    "aEeeeeeeeeeeeeeeeeeeeeeeeeEa",
    "aEe..33..33..333..33..33.eEa",
    "aEeeeeeeeeeeeeeeeeeeeeeeeeEa",
    "aEEEEEEEEEEEEEEEEEEEEEEEEEEa",
    "a22222222222222222222222222a",
    "aaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    ".aa......................aa.",
    ".aa......................aa.",
]

# White plastic stacking chair seen from the front quarter.
CHAIR = [
    ".aaaaaaa..",
    ".awwwwwa..",
    ".aw333wa..",
    ".aw333wa..",
    ".aw333wa..",
    ".a22222a..",
    "aaaaaaaaa.",
    "awwwwwwwa.",
    "a3333333a.",
    "a2222222a.",
    "aaaaaaaaa.",
    ".a.....a..",
    ".2.....2..",
    ".a.....a..",
]


def parasol() -> np.ndarray:
    """Red market parasol, 30 x 30: a round canopy with panel seams over a short pole."""
    a = up.canvas(30, 30)
    cx, cy, rx, ry = 14.5, 9.0, 14.0, 8.0
    ys, xs = np.mgrid[0:30, 0:30]
    d = ((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2
    a[d <= 1.0] = up.P["warm2"]
    a[(d <= 1.0) & (xs + ys < 20)] = up.P["warm3"]      # lit upper-left quarter
    a[(d <= 1.0) & (xs - ys > 11)] = up.P["warm1"]      # shaded right
    for k in (-10, -4, 2, 8):                           # panel seams
        for y in range(2, 17):
            x = int(cx + k * (y - cy + 9) / 18.0)
            if 0 <= x < 30 and a[y, x]:
                a[y, x] = up.P["warm1"]
    up.rect(a, 14, 17, 15, 28, "n2")                    # pole
    up.rect(a, 14, 17, 14, 28, "n3")
    up.rect(a, 14, 17, 15, 18, "n1")                    # under-canopy pole shadow
    out = up.outline(a, "ink")
    up.rect(out, 12, 29, 17, 29, "ink")                 # contact shadow line
    return out


SPRITES = {
    "uit_gate_b_pillar_v01": pillar,
    "uit_gate_b_leaf_v01": leaf,
    "uit_gate_b_booth_v01": booth,
    "uit_gate_b_sign_v01": lambda: sprite(SIGN),
    "uit_gate_b_parasol_v01": parasol,
    "uit_gate_b_chair_v01": lambda: sprite(CHAIR),
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    images = []
    for name, draw in SPRITES.items():
        a = draw()
        size = up.save(a, OUT / f"{name}.png")
        images.append(up.to_rgba(a))
        print(name, size)
    width = sum(im.width + 6 for im in images) + 6
    height = max(im.height for im in images) + 12
    sheet = Image.new("RGBA", (width, height), (82, 122, 73, 255))
    x = 6
    for im in images:
        sheet.alpha_composite(im, (x, height - 6 - im.height))
        x += im.width + 6
    sheet.save(HERE / "gate_b_v01_review_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(HERE / "gate_b_v01_review_4x.png")


if __name__ == "__main__":
    main()
