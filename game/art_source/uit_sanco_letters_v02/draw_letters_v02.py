"""Sân cờ UIT letter sculpture v02: stainless-steel letters filled with teal glass fins, on posts, code-drawn.

    python game/art_source/uit_sanco_letters_v02/draw_letters_v02.py

Writes game/assets/campus/landscape/uit_sanco_letters_v02.png and review sheets (1x, 4x) next to this script.
No image model. Palette upl_core_v1 (steel, outline) plus upl_glass_v1 (glass). Binary alpha, 3/4 top-down: the
letters' front faces with their top faces extruded straight up, light from the upper left (STYLE_GUIDE).

Proportions follow the owner's photos (docs/CAMPUS_REFERENCE.md, Sân cờ): the letter block is about 0.53 of the welcome
sign's width, letters about 2.6 times wider (as a block) than tall; U and T almost square, the U with a round bottom,
the gap U-I wider than I-T, a thick steel frame around vertical glass fins, each letter on steel posts. The posts are
mostly hidden by the welcome sign placed in front (main.tscn).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

OUT = ROOT / "game/assets/campus/landscape"
NAME = "uit_sanco_letters_v02"

P = dict(up.P)
RGB = list(up.RGB)
for c in json.loads((ROOT / "game/art_source/palettes/upl_glass_v1.json").read_text(encoding="utf-8"))["colors"]:
    P[c["name"]] = len(RGB)
    h = c["hex"].lstrip("#")
    RGB.append(tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)))

FACE_H = 34           # letter face height
DEPTH = 3             # top face (letter thickness seen from above)
LEGS = 13             # posts under the letters (tall enough for WelcomeSign clearance while hiding post bases)
FRAME = 3             # steel frame width
U_W, I_W, T_W = 32, 10, 35
GAP_UI, GAP_IT = 7, 4
BLOCK_W = U_W + GAP_UI + I_W + GAP_IT + T_W   # 88


def mask_u(w: int, h: int) -> np.ndarray:
    yy, xx = np.mgrid[0:h, 0:w]
    cx = (w - 1) / 2
    r_o = w / 2
    cy_o = h - r_o
    outer = np.where(yy < cy_o, True, (xx - cx) ** 2 + (yy - cy_o) ** 2 <= r_o ** 2 + 0.5)
    g = 12                                    # inner opening
    r_i = g / 2
    cy_i = h - 9 - r_i                        # 9 px of steel and glass under the opening
    inner = np.where(yy < cy_i, np.abs(xx - cx) <= g / 2 - 0.5, (xx - cx) ** 2 + (yy - cy_i) ** 2 <= r_i ** 2 - 1)
    return outer & ~inner


def mask_i(w: int, h: int) -> np.ndarray:
    return np.ones((h, w), bool)


def mask_t(w: int, h: int) -> np.ndarray:
    m = np.zeros((h, w), bool)
    m[:10, :] = True                          # cross bar
    s0 = (w - 11) // 2
    m[:, s0:s0 + 11] = True                   # stem
    return m


def erode(m: np.ndarray, n: int) -> np.ndarray:
    e = m.copy()
    for _ in range(n):
        p = np.pad(e, 1)
        e = e & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
    return e


def letter_face(m: np.ndarray) -> np.ndarray:
    """Front face: 3 px steel frame (lit top/left edge, shaded bottom/right edge) around vertical glass fins."""
    h, w = m.shape
    a = np.zeros((h, w), np.uint8)
    e1, e2, e3 = erode(m, 1), erode(m, 2), erode(m, FRAME)
    p = np.pad(m, 1)
    lit = ~p[:-2, 1:-1] | ~p[1:-1, :-2]        # outside above or to the left
    ring1 = m & ~e1
    a[ring1] = P["n2"]
    a[ring1 & lit] = P["n4"]
    a[ring1 & (~p[2:, 1:-1] | ~p[1:-1, 2:]) & ~lit] = P["n1"]
    a[e1 & ~e2] = P["n3"]
    pe = np.pad(e2, 1)
    ring3 = e2 & ~e3                           # inner lip: shadow where the glass is below/right of the steel
    a[ring3] = P["n3"]
    a[ring3 & (~pe[:-2, 1:-1] | ~pe[1:-1, :-2])] = P["n1"]
    # glass: vertical fins, a diagonal sky reflection, darker toward the bottom
    yy, xx = np.mgrid[0:h, 0:w]
    fin = xx % 3
    tone = np.where(fin == 0, 1, np.where(fin == 1, 2, 0))           # 0 deep, 1 dark, 2 mid
    band = ((xx + yy) % 17 < 2) & (yy < h * 0.65)                      # thin diagonal reflection streaks
    tone = np.where(band, np.minimum(tone + 1, 3), tone)
    tone = np.where((yy > h * 0.8) & (tone > 0), tone - 1, tone)
    names = np.array([P["glass_deep"], P["glass_dark"], P["glass_mid"], P["glass_glint"]], np.uint8)
    a[e3] = names[tone[e3]]
    return a


def legs_for(kind: str, w: int) -> list[int]:
    """x offsets of the 2 px posts under a letter."""
    if kind == "U":
        return [5, w - 7]
    if kind == "I":
        return [w // 2 - 1]
    s0 = (w - 11) // 2
    return [s0 + 1, s0 + 8]


def draw() -> np.ndarray:
    W = BLOCK_W + 2
    H = DEPTH + FACE_H + LEGS + 2
    a = up.canvas(W, H)
    face_top = 1 + DEPTH
    plinth_top = face_top + FACE_H + 1
    # Continuous low stone plinth grounding U, I, T cleanly behind WelcomeSign (no exposed spindly posts).
    a[plinth_top, 1:W - 1] = P["n4"]
    a[plinth_top + 1:plinth_top + 3, 1:W - 1] = P["n3"]
    a[plinth_top + 3:H - 1, 1:W - 1] = P["n2"]
    for jx in range(12, W - 4, 18):
        a[plinth_top + 1:H - 1, jx] = P["n1"]
    x = 1
    for kind, w, mk in (("U", U_W, mask_u), ("I", I_W, mask_i), ("T", T_W, mask_t)):
        m = mk(w, FACE_H)
        # top face: the mask raised by the letter's thickness, lit steel with a darker back edge
        for d in range(DEPTH, 0, -1):
            sub = a[face_top - d:face_top - d + FACE_H, x:x + w]
            sub[m & (sub == 0)] = P["n3"] if d == DEPTH else P["n4"]
        # 1 px mounting shadow under each letter's bottom contact onto the plinth
        bottom_cols = np.where(m[-1])[0]
        if bottom_cols.size > 0:
            a[face_top + FACE_H, x + bottom_cols] = P["n1"]
        f = letter_face(m)
        sub = a[face_top:face_top + FACE_H, x:x + w]
        sub[m] = f[m]
        x += w + (GAP_UI if kind == "U" else GAP_IT)
    return up.outline(a)


def to_rgba(a: np.ndarray) -> Image.Image:
    lut = np.array([(r, g, b, 255) for r, g, b in RGB], np.uint8)
    lut[0] = (0, 0, 0, 0)
    return Image.fromarray(lut[a], "RGBA")


def save(a: np.ndarray, path: Path) -> tuple[int, int]:
    to_rgba(a).save(path)
    arr = np.array(Image.open(path).convert("RGBA"))
    alpha = arr[:, :, 3]
    assert np.isin(alpha, (0, 255)).all(), "soft alpha"
    ok = np.zeros(alpha.shape, bool)
    for rgb in RGB[1:]:
        ok |= (arr[:, :, 0] == rgb[0]) & (arr[:, :, 1] == rgb[1]) & (arr[:, :, 2] == rgb[2])
    assert (ok | (alpha == 0)).all(), "colour outside upl_core_v1 + upl_glass_v1"
    return arr.shape[1], arr.shape[0]


def main() -> None:
    a = draw()
    size = save(a, OUT / f"{NAME}.png")
    im = Image.new("RGBA", (size[0] + 16, size[1] + 16), RGB[P["n3"]] + (255,))
    im.alpha_composite(to_rgba(a), (8, 8))
    im.save(HERE / "review_1x.png")
    im.resize((im.width * 6, im.height * 6), Image.NEAREST).save(HERE / "review_6x.png")
    meta = {"size": size, "face_h": FACE_H, "depth": DEPTH, "legs": LEGS, "block_w": BLOCK_W,
            "ground_anchor": [size[0] // 2, size[1] - 1]}
    (HERE / "letters_v02_meta.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(meta))


if __name__ == "__main__":
    main()
