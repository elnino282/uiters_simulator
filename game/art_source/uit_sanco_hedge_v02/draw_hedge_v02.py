"""Sân cờ hedge v02: one continuous clipped hedge along the welcome sign's foot, code-drawn (no image model).

    python game/art_source/uit_sanco_hedge_v02/draw_hedge_v02.py

Writes game/assets/campus/landscape/uit_sanco_hedge_v02.png and review sheets (1x, 6x) next to this script.
Replaces the five 32 px uit_hedge_v01 segments that showed an outline seam every 32 px. Palette upl_core_v1 only,
binary alpha, 3/4 top-down: a lit top face over a front face, light from the upper left, a 1 px outline around the
whole hedge and a short contact shadow inside the canvas (STYLE_GUIDE).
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
NAME = "uit_sanco_hedge_v02"
P = up.P

LENGTH = 160          # hedge length; the welcome sign is 150 px wide (san_co_welcome_sign.tscn)
TOP = 4               # top face rows (clipped flat top seen from above)
FRONT = 8             # front face rows
SHADOW = 1            # contact shadow row under the hedge


def clumps(w: int) -> list[tuple[int, int]]:
    """(start, width) of the leaf clumps along the hedge: 7-11 px, varied so no spacing repeats."""
    out, x, k = [], 0, 0
    while x < w:
        span = 7 + int(up.hash01(np.array(k), 7, 11) * 5)
        span = min(span, w - x) if w - x - span >= 5 else w - x
        out.append((x, span))
        x += span
        k += 1
    return out


def draw() -> np.ndarray:
    w, h = LENGTH, TOP + FRONT
    W, H = w + 2, h + 2 + SHADOW
    a = up.canvas(W, H)
    yy, xx = np.mgrid[0:h, 0:w]
    # per column: the clump it belongs to and its position across that clump (0 left edge .. 1 right edge)
    u = np.zeros(w)
    cid = np.zeros(w, int)
    drop = np.zeros(w, int)
    for i, (x0, span) in enumerate(clumps(w)):
        u[x0:x0 + span] = (np.arange(span) + 0.5) / span
        cid[x0:x0 + span] = i
        drop[x0] = drop[x0 + span - 1] = 1          # scalloped top: clumps meet in a shallow 2 px dip
    drop[0] = drop[-1] = 2                            # rounded ends
    U, C = u[xx], cid[xx]
    body = yy >= drop[xx]
    body[h - 1, [0, w - 1]] = False
    top = body & (yy < TOP)
    front = body & (yy >= TOP)
    k = xx / (w - 1)                                  # 0 at the lit (left) end, 1 at the shaded end
    n = up.hash01(xx, yy, 21)

    m = np.zeros((h, w), np.uint8)
    # top face: each clump lit on its upper left, a few sprigs and darker gaps
    m[top] = P["veg3"]
    rim = body & (yy == drop[xx])
    m[top & (((U < 0.55) & (yy <= drop[xx] + 1) & (n < 0.75)) | (rim & (n < 0.45)))] = P["veg4"]
    m[top & ~rim & (U > 0.7) & (up.hash01(xx, yy, 22) < 0.30 + 0.2 * k)] = P["veg2"]
    m[top & (drop[xx] == 1) & (yy == TOP - 1)] = P["veg2"]   # the dip between clumps reads a touch deeper
    # front face: mid green; clump tops lit, lower right of each clump and the ground row in shade
    face = front
    m[face] = P["veg2"]
    lit = face & (yy <= TOP + 2) & (U < 0.6) & (up.hash01(xx, yy, 24) < 0.55 - 0.2 * k)
    m[lit] = P["veg3"]
    shade = face & (yy >= TOP + 3) & (U > 0.55) & (up.hash01(xx, yy, 25) < 0.45 + 0.2 * k)
    m[shade] = P["veg1"]
    # crevice where two clumps meet: lower half only, broken, never a full-height line
    seam = face & (U < 1.0 / 7) & (C > 0) & (yy >= TOP + 3) & (up.hash01(C, yy, 26) < 0.7)
    m[seam] = P["veg1"]
    m[face & (yy >= h - 2)] = P["veg1"]
    m[face & (yy == h - 2) & (up.hash01(xx, yy, 27) < 0.25)] = P["veg2"]
    # shaded right end, lit left end (light from the upper left)
    m[front & (xx >= w - 2)] = P["veg1"]
    m[face & (xx == 0) & (yy < h - 2)] = P["veg3"]

    a[1:1 + h, 1:1 + w] = m
    a = up.outline(a)
    # contact shadow right under the outline, inset at the rounded ends
    a[H - 1, 3:W - 3] = P["ink2"]
    return a


def main() -> None:
    a = draw()
    size = up.save(a, OUT / f"{NAME}.png")
    pave = up.RGB[P["n3"]]
    im = Image.new("RGBA", (size[0] + 16, size[1] + 16), pave + (255,))
    im.alpha_composite(up.to_rgba(a), (8, 8))
    im.save(HERE / "review_1x.png")
    im.resize((im.width * 6, im.height * 6), Image.NEAREST).save(HERE / "review_6x.png")
    meta = {"size": size, "length": LENGTH, "ground_anchor": [size[0] // 2, size[1] - 1]}
    (HERE / "hedge_v02_meta.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(meta))


if __name__ == "__main__":
    main()
