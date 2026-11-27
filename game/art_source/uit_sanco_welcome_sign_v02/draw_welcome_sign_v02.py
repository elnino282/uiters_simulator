"""Sân cờ welcome sign v02: free-standing gold letters on thin steel posts over a stone plinth, code-drawn.

    python game/art_source/uit_sanco_welcome_sign_v02/draw_welcome_sign_v02.py

Writes game/assets/campus/landscape/uit_sanco_welcome_sign_v02.png and review sheets (1x, 6x) next to this script.
Replaces PR 99's ~760 per-pixel Polygon2D sign. No image model. Palette upl_core_v1 (steel, stone, outline) plus
upl_gold_v1 (lettering). Binary alpha, 3/4 top-down: each letter's front face with its top face raised 1 px and lit,
light from the upper left. Layout after the owner's photos (docs/CAMPUS_REFERENCE.md, Sân cờ): a smaller WELCOME TO
left-aligned above UNIVERSITY OF INFORMATION TECHNOLOGY. Every letter is at least 5 px tall (STYLE_GUIDE).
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
NAME = "uit_sanco_welcome_sign_v02"

P = dict(up.P)
RGB = list(up.RGB)
for c in json.loads((ROOT / "game/art_source/palettes/upl_gold_v1.json").read_text(encoding="utf-8"))["colors"]:
    P[c["name"]] = len(RGB)
    h = c["hex"].lstrip("#")
    RGB.append(tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)))

# Main line: 6 px capitals, condensed so the 36 characters fit the sign.
BIG = {
    "U": ["#.#", "#.#", "#.#", "#.#", "#.#", "###"],
    "N": ["#..#", "##.#", "#.##", "#..#", "#..#", "#..#"],
    "I": ["###", ".#.", ".#.", ".#.", ".#.", "###"],
    "V": ["#.#", "#.#", "#.#", "#.#", "#.#", ".#."],
    "E": ["###", "#..", "##.", "#..", "#..", "###"],
    "R": ["##.", "#.#", "#.#", "##.", "#.#", "#.#"],
    "S": [".##", "#..", "#..", ".#.", "..#", "##."],
    "T": ["###", ".#.", ".#.", ".#.", ".#.", ".#."],
    "Y": ["#.#", "#.#", "#.#", ".#.", ".#.", ".#."],
    "O": [".##.", "#..#", "#..#", "#..#", "#..#", ".##."],
    "F": ["###", "#..", "##.", "#..", "#..", "#.."],
    "M": ["#...#", "##.##", "#.#.#", "#...#", "#...#", "#...#"],
    "A": [".#.", "#.#", "#.#", "###", "#.#", "#.#"],
    "C": [".##", "#..", "#..", "#..", "#..", ".##"],
    "H": ["#.#", "#.#", "###", "#.#", "#.#", "#.#"],
    "L": ["#..", "#..", "#..", "#..", "#..", "###"],
    "G": [".##.", "#...", "#...", "#.##", "#..#", ".##."],
}
# Upper line: 5 px capitals (the STYLE_GUIDE minimum), so it reads smaller than the main line.
SMALL = {
    "W": ["#...#", "#...#", "#.#.#", "##.##", "#...#"],
    "E": ["###", "#..", "##.", "#..", "###"],
    "L": ["#..", "#..", "#..", "#..", "###"],
    "C": [".##", "#..", "#..", "#..", ".##"],
    "O": [".##.", "#..#", "#..#", "#..#", ".##."],
    "M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
    "T": ["###", ".#.", ".#.", ".#.", ".#."],
}
LINE1, LINE2 = "WELCOME TO", "UNIVERSITY OF INFORMATION TECHNOLOGY"
SPACE = 3             # word gap (px)
POSTS = 7             # steel posts under the main line
POST_H = 7            # visible post height between the letters and the plinth


def text_mask(text: str, font: dict) -> np.ndarray:
    h = len(next(iter(font.values())))
    cols = []
    for ch in text:
        if ch == " ":
            cols.append(np.zeros((h, SPACE - 1), bool))
        else:
            cols.append(np.array([[c == "#" for c in row] for row in font[ch]]))
        cols.append(np.zeros((h, 1), bool))
    return np.concatenate(cols[:-1], axis=1)


def gold_letters(m: np.ndarray) -> np.ndarray:
    """Indexed gold letters: top edges catch the light, the lower rows and the bottom edge turn away from it."""
    h, w = m.shape
    a = np.zeros((h, w), np.uint8)
    up_open = np.ones_like(m)
    up_open[1:] = ~m[:-1]
    down_open = np.ones_like(m)
    down_open[:-1] = ~m[1:]
    yy = np.mgrid[0:h, 0:w][0]
    a[m] = P["gold_light"]
    a[m & up_open & (yy <= 1)] = P["gold_glint"]   # top faces of the strokes, lit from above
    a[m & (yy >= h - 2)] = P["gold_mid"]
    a[m & down_open & (yy == h - 1)] = P["gold_deep"]
    return a


def draw() -> np.ndarray:
    m1, m2 = text_mask(LINE1, SMALL), text_mask(LINE2, BIG)
    w = m2.shape[1]
    W = w + 4
    l1, l2 = gold_letters(m1), gold_letters(m2)
    x0 = 2
    y1 = 1
    y2 = y1 + l1.shape[0] + 1                      # one shared outline row between the two lines
    yp = y2 + l2.shape[0] + 1                      # first row under the main line's outline
    ys = yp + POST_H                               # plinth top
    H = ys + 4 + 1 + 1
    a = up.canvas(W, H)
    # plinth: lit top, stone front with joints
    a[ys, 1:W - 1] = P["n4"]
    a[ys + 1, 1:W - 1] = P["n3"]
    a[ys + 2:ys + 4, 1:W - 1] = P["n2"]
    for jx in range(10, W - 4, 19):
        a[ys + 2:ys + 4, jx] = P["n1"]
    for (y, l) in ((y1, l1), (y2, l2)):
        sub = a[y:y + l.shape[0], x0:x0 + l.shape[1]]
        sub[l > 0] = l[l > 0]
    out = up.outline(a)
    # thin steel posts between the letters and the plinth, drawn after the outline like the flagpoles:
    # lit left, mid, dark edge on the shaded side only
    feet = np.flatnonzero(m2[-1])                  # columns where a letter's foot can rest on a post
    for i in range(POSTS):
        want = 2 + round(i * (w - 6) / (POSTS - 1))
        px = x0 + int(feet[np.argmin(np.abs(feet - want))])
        out[yp:ys - 1, px] = P["n4"]
        out[yp:ys - 1, px + 1] = P["n2"]
        out[yp:ys - 1, px + 2] = P["ink2"]
    out[H - 1, 2:W - 2] = P["ink2"]                # contact shadow under the plinth
    return out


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
    assert (ok | (alpha == 0)).all(), "colour outside upl_core_v1 + upl_gold_v1"
    return arr.shape[1], arr.shape[0]


def main() -> None:
    a = draw()
    size = save(a, OUT / f"{NAME}.png")
    im = Image.new("RGBA", (size[0] + 16, size[1] + 16), RGB[P["n3"]] + (255,))
    im.alpha_composite(to_rgba(a), (8, 8))
    im.save(HERE / "review_1x.png")
    im.resize((im.width * 6, im.height * 6), Image.NEAREST).save(HERE / "review_6x.png")
    meta = {"size": size, "ground_anchor": [size[0] // 2, size[1] - 1]}
    (HERE / "welcome_sign_v02_meta.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(meta))


if __name__ == "__main__":
    main()
