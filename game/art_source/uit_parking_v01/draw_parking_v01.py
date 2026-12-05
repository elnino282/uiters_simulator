"""Motorbike parking kit v01 (nhà xe): roofs, posts, shade net, bikes, props, marks and the west bank, code-drawn.

    .venv/bin/python game/art_source/uit_parking_v01/draw_parking_v01.py

Writes game/assets/campus/parking/<id>.png and 1x / 4x review sheets next to this script. Palette upl_core_v1 plus
upl_paint_v1 (paint yellow: bay lines, arrows, the yellow trusses, speed bumps). Binary alpha, 3/4 top-down (height is
a straight vertical shift; only south faces show), 1 px #222034 outline on props, light from the upper left
(STYLE_GUIDE). After the owner's parking video (2026-12-03, stills in game/references/uit_parking_video_v01); nothing
traced. Draft art pending the owner's review.

Sizes (game px, about 10 px per metre like the existing bike shed and motorbikes):
- eave heights: gate shed 32, booth 28, lane and strip sheds 28, hall 32, shade net 40;
- roofs are drawn as their plan shifted up by the eave height; the scenes place them so.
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

OUT = ROOT / "game/assets/campus/parking"

P = dict(up.P)
RGB = list(up.RGB)
for c in json.loads((ROOT / "game/art_source/palettes/upl_paint_v1.json").read_text(encoding="utf-8"))["colors"]:
    P[c["name"]] = len(RGB)
    h = c["hex"].lstrip("#")
    RGB.append(tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)))

KEY = {
    "a": "ink", "s": "ink2", "1": "n1", "2": "n2", "3": "n3", "w": "n4",
    "g": "veg1", "G": "veg2", "l": "veg3", "L": "veg4",
    "e": "earth1", "E": "earth2", "t": "earth3", "T": "earth4",
    "d": "cool1", "C": "cool2", "c": "cool3", "r": "warm1", "R": "warm2", "o": "warm3",
    "y": "paint_deep", "Y": "paint_mid", "u": "paint_light",
}


def canvas(w: int, h: int) -> np.ndarray:
    return np.zeros((h, w), np.uint8)


def rect(a: np.ndarray, x0: int, y0: int, x1: int, y1: int, c: str) -> None:
    hh, ww = a.shape
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, ww - 1), min(y1, hh - 1)
    if x0 <= x1 and y0 <= y1:
        a[y0:y1 + 1, x0:x1 + 1] = P[c]


def px(a: np.ndarray, x: int, y: int, c: str) -> None:
    if 0 <= y < a.shape[0] and 0 <= x < a.shape[1]:
        a[y, x] = P[c]


def line(a: np.ndarray, x0: int, y0: int, x1: int, y1: int, c: str) -> None:
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(n + 1):
        px(a, round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), c)


def rows(text: list[str]) -> np.ndarray:
    w = max(len(r) for r in text)
    a = canvas(w, len(text))
    for j, r in enumerate(text):
        for i, ch in enumerate(r):
            if ch not in ". ":
                a[j, i] = P[KEY[ch]]
    return a


def outline(a: np.ndarray, c: str = "ink") -> np.ndarray:
    solid = a > 0
    ring = np.zeros_like(solid)
    ring[1:] |= solid[:-1]; ring[:-1] |= solid[1:]; ring[:, 1:] |= solid[:, :-1]; ring[:, :-1] |= solid[:, 1:]
    out = a.copy()
    out[ring & ~solid] = P[c]
    return out


def pad(a: np.ndarray, n: int = 1) -> np.ndarray:
    return np.pad(a, n)


def hash01(x, y, seed: int = 0):
    return up.hash01(x, y, seed)


def to_rgba(a: np.ndarray) -> Image.Image:
    lut = np.array([(r, g, b, 255) for r, g, b in RGB], np.uint8)
    lut[0] = (0, 0, 0, 0)
    return Image.fromarray(lut[a], "RGBA")


def save(a: np.ndarray, path: Path) -> tuple[int, int]:
    path.parent.mkdir(parents=True, exist_ok=True)
    to_rgba(a).save(path)
    arr = np.array(Image.open(path).convert("RGBA"))
    alpha = arr[:, :, 3]
    assert np.isin(alpha, (0, 255)).all(), "soft alpha"
    ok = np.zeros(alpha.shape, bool)
    for rgb in RGB[1:]:
        ok |= (arr[:, :, 0] == rgb[0]) & (arr[:, :, 1] == rgb[1]) & (arr[:, :, 2] == rgb[2])
    assert (ok | (alpha == 0)).all(), f"{path.name}: colour outside upl_core_v1 + upl_paint_v1"
    return arr.shape[1], arr.shape[0]


# ---------------------------------------------------------------------------------------------------------- roofs

def corrugated(a: np.ndarray, x0: int, y0: int, x1: int, y1: int, base: str, rib: str, vertical: bool, every: int = 3,
               light: str | None = None) -> None:
    """Corrugated sheet: ribs every `every` px running down the slope (vertical = ribs run up-down on screen)."""
    rect(a, x0, y0, x1, y1, base)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    inside = (xx >= x0) & (xx <= x1) & (yy >= y0) & (yy <= y1)
    k = xx if vertical else yy
    a[inside & (k % every == 0)] = P[rib]
    if light:
        a[inside & (k % every == 1)] = P[light]
    # a few weathering marks
    a[inside & (hash01(xx, yy, 7) < 0.015)] = P[rib]


def gate_roof() -> np.ndarray:
    """Checkpoint 1 shed (0:03-0:15): grey corrugated gable over the west road and its north footpath; ridge runs
    along the road (E-W). Plan 72 x 96 px, eave 32, ridge 8 higher. Teal eave beam and the coloured bunting under the
    south eave. Sprite top = plan north edge - 32 - 0 (north eave)."""
    w, d, r = 72, 96, 8
    a = canvas(w + 2, d + 8)
    ridge = d // 2 - r
    corrugated(a, 1, 1, w, ridge - 1, "n3", "n2", True, 3, "n4")        # north slope, lit
    corrugated(a, 1, ridge + 2, w, d, "n2", "n1", True, 3)               # south slope, facing the viewer, shaded
    rect(a, 1, ridge, w, ridge + 1, "n4")                                # ridge cap
    rect(a, 1, ridge + 1, w, ridge + 1, "n3")
    rect(a, 1, d - 1, w, d, "n1")                                        # south eave edge
    a = outline(a)
    # teal eave beam under the south edge
    rect(a, 0, d + 1, w + 1, d + 3, "ink")
    rect(a, 1, d + 2, w, d + 2, "cool2")
    # bunting: a sagging string with small triangular flags (0:12)
    flags = ["warm2", "paint_mid", "veg3", "cool3", "warm3", "uit3"]
    for i in range(0, w, 6):
        x = 2 + i
        sag = int(round(2 * np.sin(np.pi * (i / max(w - 1, 1)))))
        y = d + 4 + sag
        px(a, x, y, "ink2"); px(a, x + 1, y, "ink2"); px(a, x + 2, y, "ink2")
        if x + 4 <= w:
            c = flags[(i // 6) % len(flags)]
            px(a, x + 3, y, c); px(a, x + 4, y, c); px(a, x + 3, y + 1, c)
            px(a, x + 5, y, "ink2")
    return a


def booth_roof() -> np.ndarray:
    """Checkpoint 2 shed (0:45-0:53): flat sheet roof with a deep white fascia and a floodlight. Plan 56 x 44, eave 28."""
    w, d, f = 56, 44, 7
    a = canvas(w + 2, d + f + 2)
    corrugated(a, 1, 1, w, d, "n2", "n1", True, 4, "n3")
    rect(a, 1, 1, w, 2, "n4"); rect(a, 1, 1, 2, d, "n4"); rect(a, w - 1, 1, w, d, "n3")   # white rim
    rect(a, 1, d + 1, w, d + f, "n4")                                    # south fascia face
    rect(a, 1, d + f, w, d + f, "n3")
    rect(a, 1, d + 1, w, d + 1, "n3")
    cx = w // 2
    rect(a, cx - 3, d + 2, cx + 3, d + 5, "ink2"); rect(a, cx - 2, d + 3, cx + 2, d + 4, "n4")   # floodlight
    return outline(a)


def lane_roof() -> np.ndarray:
    """Lane shed sheet, a 64 x 16 module repeated north-south (Sprite2D region + repeat). Mono-pitch sloping down to
    the lane (west): lit, ribs run east-west down the slope."""
    w, h = 64, 16
    a = canvas(w, h)
    corrugated(a, 1, 0, w - 2, h - 1, "n3", "n2", False, 4, "n4")
    rect(a, 0, 0, 0, h - 1, "ink"); rect(a, w - 1, 0, w - 1, h - 1, "ink")
    rect(a, 1, 0, 1, h - 1, "n2")                                         # west eave lip
    rect(a, w - 3, 0, w - 2, h - 1, "n4")                                 # east ridge flashing
    return a


def lane_roof_top() -> np.ndarray:
    a = canvas(64, 2)
    rect(a, 0, 0, 63, 0, "ink"); rect(a, 1, 1, 62, 1, "n4"); px(a, 0, 1, "ink"); px(a, 63, 1, "ink")
    return a


def lane_roof_end() -> np.ndarray:
    """South end of a lane shed: the sheet edge and the yellow mono-pitch truss under it (0:54-1:42, kèo vàng)."""
    w = 64
    a = canvas(w, 10)
    rect(a, 0, 0, w - 1, 2, "ink"); rect(a, 1, 0, w - 2, 1, "n2")
    hi, lo = 7, 2                                                         # truss depth at the east and west ends
    for x in range(1, w - 1):
        depth = lo + (hi - lo) * x / (w - 2)
        yb = 2 + round(depth)
        px(a, x, yb, "paint_mid")                                        # bottom chord
        if yb + 1 < a.shape[0]:
            px(a, x, yb + 1, "paint_deep")
    for x in range(4, w - 2, 8):                                          # webs
        depth = round(lo + (hi - lo) * x / (w - 2))
        line(a, x, 3, x + 4, 2 + depth, "paint_mid")
    return a


def strip_roof() -> np.ndarray:
    """South strip shed, 192 x 48 plan, eave 28: mono-pitch sloping south to the viewer (shaded), ribs north-south,
    teal eave beam. One sprite per shed."""
    w, d = 192, 48
    a = canvas(w + 2, d + 6)
    corrugated(a, 1, 1, w, d, "n2", "n1", True, 4, "n3")
    rect(a, 1, 1, w, 2, "n4")                                             # high north edge
    rect(a, 1, d - 1, w, d, "n1")
    a = outline(a)
    rect(a, 0, d + 1, w + 1, d + 3, "ink"); rect(a, 1, d + 2, w, d + 2, "cool2")
    # yellow trusses showing under the eave every 32 px
    for x in range(8, w, 32):
        line(a, x, d + 3, x + 6, d + 5, "paint_mid")
    return a


def hall_roof() -> tuple[np.ndarray, dict]:
    """The big hall (2:39-3:00): gable over 138 x 183 px, ridge north-south, eave 32, ridge 10 higher; west slope lit,
    east slope shaded, ribs east-west down the slopes; an open south gable showing the steel truss; a hole where a tree
    grows through (game choice for its place)."""
    w, d, r = 138, 183, 10
    hw = w / 2
    a = canvas(w + 2, d + r + 3)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    pxp = xx - 1
    top = np.round(r * np.abs(pxp - hw) / hw).astype(int) + 1
    roof = (pxp >= 0) & (pxp < w) & (yy >= top) & (yy <= top + d - 1)
    west = roof & (pxp < hw)
    east = roof & (pxp >= hw)
    a[west] = P["n3"]; a[west & ((yy - top) % 6 == 0)] = P["n2"]
    a[east] = P["n2"]; a[east & ((yy - top) % 6 == 0)] = P["n1"]
    a[roof & (np.abs(pxp - hw) < 1.5)] = P["n4"]                          # ridge cap
    a[roof & (hash01(xx, yy, 11) < 0.012)] = P["n1"]
    # tree hole (owner's video 2:45: a tree grows through the roof)
    hx, hy = int(w * 0.30), int(d * 0.68)                                  # over the hall's cross aisle
    hole = (xx - hx) ** 2 / 64.0 + (yy - hy) ** 2 / 36.0 <= 1.0
    a[hole] = 0
    a = outline(a)
    # open south gable: bottom chord at eave level plus webs, steel teal
    base = d + r
    for x in range(1, w + 1):
        px(a, x, base, "cool2"); px(a, x, base + 1, "ink")
    for x in range(1, w + 1, 12):
        t = int(round(r * abs(x - 1 - hw) / hw)) + d
        line(a, x, t, x, base, "cool2")
    return a, {"hole": [hx, hy]}


# ------------------------------------------------------------------------------------------------ posts and net

def post(h: int) -> np.ndarray:
    """Teal steel post with a base plate; ground line = last row."""
    a = canvas(5, h + 1)
    rect(a, 1, 0, 3, h, "ink")
    px(a, 2, 0, "cool3")
    rect(a, 2, 1, 2, h - 1, "cool2")
    px(a, 2, 1, "cool3"); px(a, 2, 2, "cool3")
    rect(a, 0, h - 1, 4, h, "ink"); rect(a, 1, h - 1, 3, h - 1, "n2")
    return a


def net() -> np.ndarray:
    """Black shade net seen from above, 32 x 96 module repeating both ways: an even 25 % dither (the lane reads as
    shaded and stays see-through, under 30 % solid with the beam) and a steel cross-beam every 96 px, at the posts."""
    a = canvas(32, 96)
    yy, xx = np.mgrid[0:96, 0:32]
    a[(xx + 2 * yy) % 4 == 1] = P["ink2"]
    rect(a, 0, 0, 31, 0, "ink"); rect(a, 0, 1, 31, 1, "cool2")
    return a


def net_beam() -> np.ndarray:
    """Long side beam of the net frame, 3 x 16 module repeating north-south."""
    a = canvas(3, 16)
    rect(a, 0, 0, 0, 15, "ink"); rect(a, 1, 0, 1, 15, "cool2"); rect(a, 2, 0, 2, 15, "ink")
    return a


def shade() -> np.ndarray:
    """Cast shade of a roof on the ground: 25 % ordered dither in ink, 4 x 4 module repeating both ways. It belongs to
    its roof's prop (STYLE_GUIDE 'Outline, light and shadow'); the ground textures stay unshaded."""
    a = canvas(4, 4)
    yy, xx = np.mgrid[0:4, 0:4]
    a[(xx + 2 * yy) % 4 == 0] = P["ink"]
    return a


def tree_trunk() -> np.ndarray:
    """Trunk of the tree growing through the hall roof, 8 x 46 with its outline (the roof hides where it meets the
    crown, which is drawn on the roof); ground line = last row, light from the left."""
    h = 44
    a = canvas(6, h)
    rect(a, 1, 0, 4, h - 1, "earth1"); rect(a, 1, 0, 1, h - 1, "earth2"); px(a, 2, 9, "earth2"); px(a, 3, 23, "earth2")
    rect(a, 0, h - 2, 5, h - 1, "earth1"); px(a, 0, h - 2, "earth2")
    return outline(pad(a))


# ---------------------------------------------------------------------------------------------------------- bikes

BIKE_SRC = ROOT / "game/assets/campus/toa_b/uit_motorbike_v01.png"
BIKE_COLOURS = [  # (body, shade) after the colours parked in the video: black, white, red, grey, blue, dark red
    ("ink2", "ink"), ("n4", "n3"), ("warm2", "warm1"), ("n2", "n1"), ("cool2", "cool1"), ("warm1", "ink2"),
]


def bikes() -> tuple[np.ndarray, dict]:
    """Atlas of parked motorbikes recoloured from the Tòa B sheet: row 0 side views 20 x 14 (bikes square to a
    north-south lane), row 1 front views 12 x 14 (bikes square to an east-west row)."""
    src = up.from_rgba(Image.open(BIKE_SRC))
    side, front = src[:, 0:20], src[:, 43:55]
    n = len(BIKE_COLOURS)
    a = canvas(20 * n, 28)  # front views are 12 wide, left-aligned in their 20 px cell
    regions = {}
    for i, (body, sh) in enumerate(BIKE_COLOURS):
        s = side.copy()
        s[side == up.P["warm2"]] = P[body]
        s[side == up.P["warm1"]] = P[sh]
        a[0:14, i * 20:i * 20 + 20] = s
        f = front.copy()
        f[front == up.P["n4"]] = P[body]
        if body == "n4":
            f[front == up.P["n2"]] = P["n2"]
        a[14:28, i * 20:i * 20 + 12] = f
        regions[f"side_{i}"] = [i * 20, 0, 20, 14]
        regions[f"front_{i}"] = [i * 20, 14, 12, 14]
    return a, regions


# ---------------------------------------------------------------------------------------------------------- props

DESK = [  # guard desk with a white top (0:12)
    "aaaaaaaaaaaaaa",
    "awwwwwwwwwwwwa",
    "a333333333333a",
    "aaaaaaaaaaaaaa",
    ".a2a......a2a.",
    ".a2a......a2a.",
    ".a1a......a1a.",
    ".aaa......aaa.",
]
CABINET = [  # white cabinet (0:12)
    "aaaaaaaaaa",
    "awwwwwwwwa",
    "aaaaaaaaaa",
    "aw3ww3w3wa",
    "aw3ww3w3wa",
    "aw3wwaw3wa",
    "aw3ww3w3wa",
    "aw3ww3w3wa",
    "aw3ww3w3wa",
    "aw3ww3w3wa",
    "a33333333a",
    "aaaaaaaaaa",
]
FAN = [  # standing fan (0:12)
    ".aaaaa.",
    "a3s3s3a",
    "as3a3sa",
    "a3s3s3a",
    ".aaaaa.",
    "...a...",
    "..a2a..",
    "..a2a..",
    "..a2a..",
    "..a2a..",
    "..a2a..",
    ".aa2aa.",
    "a22222a",
    "aaaaaaa",
]
EXTINGUISHER = [  # red fire extinguisher (lane, guard post)
    "..aa..",
    ".a1aa.",
    ".aRRa.",
    "aRoRra",
    "aRoRra",
    "aRwwra",
    "aRwwra",
    "aRoRra",
    "aRRRra",
    ".aaaa.",
]
TRIANGLE = [  # red-bordered warning triangle on a short post (0:12)
    "....a....",
    "...aRa...",
    "..aRwRa..",
    "..aRsRa..",
    ".aRwswRa.",
    ".aRwwwRa.",
    "aRRRRRRRa",
    "aaaaaaaaa",
    "....a....",
    "...a2a...",
    "...a2a...",
    "...a2a...",
    "...a1a...",
    "..aaaaa..",
]
SIGN = [  # orange "KHU VỰC KHÔNG ĐẬU XE" board on a red pole (0:03); text only in the close-up
    "aaaaaaaaaaaaaaaa",
    "aooooooooooooooa",
    "aoRRRRRRRRRRRRRa",
    "aoRwwwRwwwwRwwRa",
    "aoRRRRRRRRRRRRRa",
    "aoRwwwwRwwwwwRRa",
    "aoRRRRRRRRRRRRRa",
    "arrrrrrrrrrrrrra",
    "aaaaaaaaaaaaaaaa",
    "......aRa.......",
    "......aRa.......",
    "......awa.......",
    "......aRa.......",
    "......aRa.......",
    "......awa.......",
    "......aRa.......",
    "......aRa.......",
    "......awa.......",
    "......aRa.......",
    "......ara.......",
    ".....aaaaa......",
]
CHAIR = [  # blue plastic stool (guard post 2:36)
    "aaaaaaa",
    "accccca",
    "aCCCCCa",
    "aaaaaaa",
    "aCa.aCa",
    "aCa.aCa",
    "ada.ada",
    "aaa.aaa",
]


def umbrella() -> np.ndarray:
    """Blue-and-white market umbrella of the guard post (2:36): 30 px canopy on a pole; ground line = last row."""
    w = 30
    a = canvas(w, 30)
    for y in range(0, 9):
        half = 4 + y * 11 // 8
        for x in range(w // 2 - half, w // 2 + half + 1):
            seg = ((x - w // 2) * 6 // (half + 1)) % 2
            c = "n4" if seg == 0 else "uit2"
            if y >= 7:
                c = "n3" if seg == 0 else "uit1"
            px(a, x, y, c)
    a = outline(a)
    rect(a, 14, 10, 15, 28, "ink"); px(a, 14, 11, "n2")
    rect(a, 12, 28, 17, 29, "ink"); rect(a, 13, 28, 16, 28, "n1")
    return a


def pipe_barrier() -> np.ndarray:
    """White pipe-frame barrier (0:12), swung open along the road edge: 34 x 12 side view."""
    a = canvas(34, 12)
    for x0, x1 in ((1, 32),):
        rect(a, x0, 1, x1, 1, "n4"); rect(a, x0, 6, x1, 6, "n4")
    for x in (1, 11, 22, 32):
        rect(a, x, 1, x, 9, "n4")
    for x in range(2, 32, 4):
        px(a, x, 3, "n3")
    a = outline(a)
    rect(a, 0, 10, 2, 11, "ink"); rect(a, 31, 10, 33, 11, "ink")
    return a


def rail_ew() -> np.ndarray:
    """Movable red-and-white barrier (rào đỏ-trắng), side view along an east-west line: 26 x 12."""
    a = canvas(26, 12)
    for x in range(1, 25):
        c = "warm2" if (x // 4) % 2 == 0 else "n4"
        px(a, x, 1, c); px(a, x, 2, "warm1" if c == "warm2" else "n3")
    for x in range(2, 24, 3):
        rect(a, x, 3, x, 7, "n4" if (x // 3) % 2 else "warm2")
    rect(a, 1, 1, 1, 9, "warm1"); rect(a, 24, 1, 24, 9, "warm1")
    a = outline(a)
    rect(a, 0, 10, 4, 11, "ink"); rect(a, 21, 10, 25, 11, "ink")
    return a


def rail_ns() -> np.ndarray:
    """The same barrier standing along a north-south line (plan 24 px long, 8 high): top rail shows as a vertical bar."""
    a = canvas(6, 34)
    for y in range(1, 25):
        c = "warm2" if (y // 4) % 2 == 0 else "n4"
        px(a, 2, y, c); px(a, 3, y, "warm1" if c == "warm2" else "n3")
    rect(a, 2, 25, 3, 31, "warm1")
    a = outline(a)
    rect(a, 0, 32, 5, 33, "ink")
    return a


def speed_bump() -> np.ndarray:
    """Yellow-and-black speed bump across the west road (0:15-0:28), slanted to the road's 7 degree tilt: 10 x 56."""
    h = 52
    a = canvas(12, h + 4)
    for y in range(h):
        x0 = 2 + round(6 * y / (h - 1))  # going south across the road x grows (tilt 0.123)
        c = "paint_mid" if (y // 5) % 2 == 0 else "ink"
        rect(a, x0, y + 2, x0 + 2, y + 2, c)
        px(a, x0 + 3, y + 2, "ink2")
    return a


def drain() -> np.ndarray:
    """Drain grate in the lane apron (1:44-1:53): 14 x 6 ground decal."""
    a = canvas(14, 6)
    rect(a, 0, 0, 13, 5, "n1")
    for x in range(1, 13, 2):
        rect(a, x, 1, x, 4, "ink")
    return a


def cabin() -> np.ndarray:
    """Guard cabin under checkpoint 2's roof: plan 18 x 14, walls 22 high; white walls, a glass window and a door."""
    w, d, h = 18, 14, 22
    a = canvas(w + 2, d + h + 2)
    rect(a, 1, 1, w, d, "n2"); rect(a, 1, 1, w, 1, "n3")                # roof top
    rect(a, 1, d + 1, w, d + h, "n4")                                    # south wall
    rect(a, 1, d + 1, w, d + 1, "n3")
    rect(a, 3, d + 4, 10, d + 11, "cool1"); rect(a, 3, d + 4, 10, d + 4, "cool3"); px(a, 4, d + 5, "cool3")
    rect(a, 12, d + 6, 16, d + h, "n3"); px(a, 13, d + 14, "ink2")
    rect(a, 1, d + h - 1, w, d + h, "n3")
    return outline(a)


def props() -> tuple[np.ndarray, dict]:
    items = {
        "desk": rows(DESK), "cabinet": rows(CABINET), "fan": rows(FAN), "extinguisher": rows(EXTINGUISHER),
        "triangle": rows(TRIANGLE), "chair": rows(CHAIR), "umbrella": umbrella(), "pipe_barrier": pipe_barrier(),
        "rail_ew": rail_ew(), "rail_ns": rail_ns(), "cabin": cabin(),
    }
    return pack(items)


def pack(items: dict) -> tuple[np.ndarray, dict]:
    """Shelf-pack named sprites into one atlas with a 1 px gap; returns the atlas and {name: [x, y, w, h]}."""
    width = 160
    x = y = shelf = 0
    regions = {}
    for name, a in items.items():
        h, w = a.shape
        if x + w > width:
            x, y, shelf = 0, y + shelf + 1, 0
        regions[name] = [x, y, w, h]
        x += w + 1
        shelf = max(shelf, h)
    atlas = canvas(width, y + shelf)
    for name, a in items.items():
        rx, ry, w, h = regions[name]
        atlas[ry:ry + h, rx:rx + w] = a
    return atlas, regions


def sign() -> np.ndarray:
    return rows(SIGN)


# Close-up lettering: 7 px capitals of building_kit/sign_font where they exist, the rest drawn here (K, V, X and the
# Vietnamese Ự, Ô, Ậ: base letter plus a 2-row mark above).
GLYPH = {
    "K": ["#..#", "#.#.", "##..", "#...", "##..", "#.#.", "#..#"],
    "H": ["#..#", "#..#", "#..#", "####", "#..#", "#..#", "#..#"],
    "U": ["#..#", "#..#", "#..#", "#..#", "#..#", "#..#", ".##."],
    "V": ["#...#", "#...#", "#...#", "#...#", ".#.#.", ".#.#.", "..#.."],
    "C": [".##.", "#..#", "#...", "#...", "#...", "#..#", ".##."],
    "O": [".##.", "#..#", "#..#", "#..#", "#..#", "#..#", ".##."],
    "N": ["#..#", "##.#", "##.#", "#.##", "#.##", "#..#", "#..#"],
    "G": [".##.", "#..#", "#...", "#.##", "#..#", "#..#", ".###"],
    "Đ": [".###.", ".#..#", ".#..#", "###.#", ".#..#", ".#..#", ".###."],
    "A": [".##.", "#..#", "#..#", "####", "#..#", "#..#", "#..#"],
    "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    "E": ["####", "#...", "#...", "###.", "#...", "#...", "####"],
}
def glyph(ch: str) -> list[str]:
    """Rows of one capital, 9 rows tall: 2 rows of room for the circumflex, 7 for the letter (plus a dot below for
    the Vietnamese nặng tone, which adds a row)."""
    if ch in ("Ô", "Ậ"):
        g = [".##.", "#..#"] + GLYPH["O" if ch == "Ô" else "A"]
    elif ch == "Ự":
        g = ["....."] * 2 + [r + ("#" if i == 0 else ".") for i, r in enumerate(GLYPH["U"])]
    else:
        g = ["." * len(GLYPH[ch][0])] * 2 + GLYPH[ch]
    if ch in ("Ự", "Ậ"):
        g = g + ["." * (len(g[0]) // 2 - 1) + "#" + "." * (len(g[0]) - len(g[0]) // 2)]
    return g


def text_mask(txt: str, scale: int) -> np.ndarray:
    glyphs = [glyph(c) if c != " " else ["..."] for c in txt]
    h = max(len(g) for g in glyphs)
    w = sum(max(len(r) for r in g) + 1 for g in glyphs) - 1
    m = np.zeros((h, w), bool)
    x = 0
    for g in glyphs:
        gw = max(len(r) for r in g)
        for j, r in enumerate(g):
            for i, c in enumerate(r):
                if c == "#":
                    m[j, x + i] = True
        x += gw + 1
    return np.kron(m, np.ones((scale, scale), bool))


def sign_closeup() -> np.ndarray:
    """The orange board read up close (ReadableSign): KHU VỰC / KHÔNG ĐẬU XE in white, 3x scaled pixel capitals."""
    l1, l2 = text_mask("KHU VỰC", 3), text_mask("KHÔNG ĐẬU XE", 3)
    w = max(l1.shape[1], l2.shape[1]) + 28
    h = l1.shape[0] + l2.shape[0] + 26
    a = canvas(w, h + 24)
    rect(a, 0, 0, w - 1, h - 1, "ink")
    rect(a, 2, 2, w - 3, h - 3, "warm2")
    rect(a, 2, 2, w - 3, 3, "warm3"); rect(a, 2, h - 5, w - 3, h - 3, "warm1")
    for m, y in ((l1, 9), (l2, 9 + l1.shape[0] + 4)):
        x = (w - m.shape[1]) // 2
        sub = a[y:y + m.shape[0], x:x + m.shape[1]]
        sub[m] = P["n4"]
        sh = np.zeros_like(m); sh[1:, 1:] = m[:-1, :-1]
        sub[sh & ~m] = P["warm1"]
    cx = w // 2
    rect(a, cx - 3, h, cx + 3, h + 23, "ink"); rect(a, cx - 2, h, cx + 2, h + 23, "warm2")
    for y in range(h + 4, h + 23, 8):
        rect(a, cx - 2, y, cx + 2, y + 3, "n4")
    return a


# ---------------------------------------------------------------------------------------------------------- marks

def marks() -> tuple[np.ndarray, dict]:
    items = {}
    d = canvas(2, 10); rect(d, 0, 0, 1, 9, "n4"); items["dash_ns"] = d                     # lane centre dash
    arrow = ["...ww...", "..wwww..", ".ww33ww.", "ww.33.ww", "...ww...", "...ww...", "...ww...", "...ww...",
             "...ww...", "...ww...", "...33..."]
    items["arrow_s_white"] = np.flipud(rows(arrow))                                     # points south (down)
    ya = [r.replace("w", "Y").replace("3", "y") for r in arrow]
    items["arrow_s_yellow"] = np.flipud(rows(ya))
    items["arrow_n_yellow"] = rows(ya)
    return pack(items)


def bay_row() -> np.ndarray:
    """Yellow painted bays for one front-view bike each, 12 x 26 module repeating east-west (hall floor, 2:52)."""
    a = canvas(12, 26)
    rect(a, 0, 0, 0, 25, "paint_mid"); rect(a, 0, 25, 11, 25, "paint_mid"); rect(a, 0, 0, 11, 0, "paint_deep")
    return a


def bay_row_ns() -> np.ndarray:
    """Yellow bay lines for side-view bikes along a north-south row: 24 x 8 module (the bikes' 8 px pitch) repeating
    north-south."""
    a = canvas(24, 8)
    rect(a, 0, 0, 23, 0, "paint_mid"); rect(a, 23, 0, 23, 7, "paint_deep")
    return a


# ---------------------------------------------------------------------------------------------------------- bank

def centre_dash() -> np.ndarray:
    """White centre line of the lane, 2 x 20 module repeating along it: a 10 px dash and a 10 px gap."""
    a = canvas(2, 20)
    rect(a, 0, 0, 1, 9, "n4")
    return a


def rail_line() -> np.ndarray:
    """Red and white pipe railing seen from above, 8 x 2 module repeating along a Line2D (texture x = along the
    line): 4 px red, 4 px white, the lower row shaded."""
    a = canvas(8, 2)
    rect(a, 0, 0, 3, 0, "warm2"); rect(a, 0, 1, 3, 1, "warm1"); rect(a, 4, 0, 7, 0, "n4"); rect(a, 4, 1, 7, 1, "n3")
    return a


def bank_slope() -> np.ndarray:
    """Grass-lattice embankment (ta-luy lưới cỏ, 0:28-0:45, 1:00-1:50) seen from above, rising to the west: 24 x 16
    module repeating north-south. Concrete lattice cells with grass; the lower east edge is darker."""
    w, h = 24, 16
    a = canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    a[:, :] = P["veg2"]
    a[(xx % 6 == 0) | (yy % 4 == 0)] = P["n2"]
    a[((xx % 6 == 0) | (yy % 4 == 0)) & (xx < 8)] = P["n3"]
    a[(hash01(xx, yy, 5) < 0.18) & (a == P["veg2"])] = P["veg3"]
    a[(hash01(xx, yy, 6) < 0.10) & (a == P["veg2"])] = P["veg1"]
    a[:, w - 3:] = np.where(a[:, w - 3:] == P["n2"], P["n1"], P["veg1"])
    return a


def wall_top() -> np.ndarray:
    """Top of the tall white wall (tường trắng cao) running north-south: 8 x 16 module. The wall's east face with its
    vents faces sideways and does not show in this projection; its shade band on the lane gives the height."""
    a = canvas(8, 16)
    rect(a, 0, 0, 0, 15, "ink"); rect(a, 7, 0, 7, 15, "ink")
    rect(a, 1, 0, 2, 15, "n4"); rect(a, 3, 0, 6, 15, "n3")
    for y in (5, 13):
        px(a, 4, y, "n2")
    return a


def wall_end() -> np.ndarray:
    """South end face of the tall white wall: 8 x 61 (wall about 6 m high), weathered, with two vent slots."""
    h = 60
    a = canvas(8, h + 1)
    rect(a, 0, 0, 7, h, "ink"); rect(a, 1, 1, 6, h - 1, "n3"); rect(a, 1, 1, 2, h - 1, "n4")
    yy, xx = np.mgrid[0:h + 1, 0:8]
    inner = (xx >= 1) & (xx <= 6) & (yy >= 1) & (yy < h)
    a[inner & (hash01(xx, yy, 21) < 0.08)] = P["n2"]
    a[inner & (yy > h - 12) & (hash01(xx, yy, 22) < 0.25)] = P["n2"]
    rect(a, 3, 8, 4, 10, "ink2"); rect(a, 3, 20, 4, 22, "ink2")
    return a


SPRITES = {
    "uit_parking_gate_roof_v01": gate_roof,
    "uit_parking_booth_roof_v01": booth_roof,
    "uit_parking_lane_roof_v01": lane_roof,
    "uit_parking_lane_roof_top_v01": lane_roof_top,
    "uit_parking_lane_roof_end_v01": lane_roof_end,
    "uit_parking_strip_roof_v01": strip_roof,
    "uit_parking_post_h28_v01": lambda: post(28),
    "uit_parking_post_h32_v01": lambda: post(32),
    "uit_parking_post_h40_v01": lambda: post(40),
    "uit_parking_net_v01": net,
    "uit_parking_net_beam_v01": net_beam,
    "uit_parking_shade_v01": shade,
    "uit_parking_tree_trunk_v01": tree_trunk,
    "uit_parking_sign_v01": sign,
    "uit_parking_sign_closeup_v01": sign_closeup,
    "uit_parking_speed_bump_v01": speed_bump,
    "uit_parking_drain_v01": drain,
    "uit_parking_bay_row_v01": bay_row,
    "uit_parking_bay_row_ns_v01": bay_row_ns,
    "uit_parking_bank_slope_v01": bank_slope,
    "uit_parking_wall_top_v01": wall_top,
    "uit_parking_wall_end_v01": wall_end,
    "uit_parking_centre_dash_v01": centre_dash,
    "uit_parking_rail_line_v01": rail_line,
}
ATLASES = {
    "uit_parking_bikes_v01": bikes,
    "uit_parking_props_v01": props,
    "uit_parking_marks_v01": marks,
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    images, meta = [], {}
    for name, draw in SPRITES.items():
        a = draw()
        size = save(a, OUT / f"{name}.png")
        images.append((name, to_rgba(a)))
        meta[name] = {"size": list(size)}
    hall, hall_meta = hall_roof()
    meta["uit_parking_hall_roof_v01"] = {"size": list(save(hall, OUT / "uit_parking_hall_roof_v01.png")), **hall_meta}
    images.append(("uit_parking_hall_roof_v01", to_rgba(hall)))
    for name, draw in ATLASES.items():
        a, regions = draw()
        meta[name] = {"size": list(save(a, OUT / f"{name}.png")), "regions": regions}
        images.append((name, to_rgba(a)))
    (HERE / "parking_v01_meta.json").write_text(json.dumps(meta, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    # review sheets: everything on concrete grey, wrapped to 640 px rows
    x = y = rowh = 0
    place = []
    for name, im in images:
        if x + im.width + 6 > 640:
            x, y, rowh = 0, y + rowh + 6, 0
        place.append((im, x + 6, y + 6))
        x += im.width + 6
        rowh = max(rowh, im.height)
    sheet = Image.new("RGBA", (652, y + rowh + 12), RGB[P["n2"]] + (255,))
    for im, sx, sy in place:
        sheet.alpha_composite(im, (sx, sy))
    sheet.save(HERE / "parking_v01_review_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(HERE / "parking_v01_review_4x.png")
    for name, m in meta.items():
        print(name, m["size"])


if __name__ == "__main__":
    main()
