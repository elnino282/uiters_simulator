"""Motorbike parking kit v01 (nhà xe): roofs, posts, shade net, bikes, props, marks and the west bank, code-drawn.

    .venv/bin/python game/art_source/uit_parking_v01/draw_parking_v01.py

Writes game/assets/campus/parking/<id>.png and 1x / 4x review sheets next to this script. Palette upl_core_v1 plus
upl_paint_v1 (paint yellow: bay lines, arrows, the yellow trusses, speed bumps). Binary alpha, 3/4 top-down (height is
a straight vertical shift; only south faces show), 1 px #222034 outline on props, light from the upper left
(STYLE_GUIDE). After the owner's parking video (2026-12-03, stills in game/references/uit_parking_video_v01); nothing
traced. Draft art pending the owner's review.

Sizes: plans follow the layout (about 10-12.5 px per metre); what people stand next to or walk under follows the
character scale (the player is ~29 px = 1.7 m, ~17 px/m; STYLE_GUIDE, Building and character ratio):
- motorbikes 32 px long (owner's reference photos, 2026-12-05);
- eave heights: every roof people walk under 48 (about 1.65 x the player), shade net 60;
- props at their real size: guard desk 1.0 m high, cabinet 1.2 m, standing fan 1.25 m, umbrella 2.4 m, guard cabin
  walls 2.35 m, sign board up to 2.1 m, fee machine 1.5 m, barriers 1 m, the tall white wall about 6 m (102 px);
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


def line(a: np.ndarray, x0: float, y0: float, x1: float, y1: float, c: str) -> None:
    x0, y0, x1, y1 = round(x0), round(y0), round(x1), round(y1)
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

def corrugated(a: np.ndarray, x0: int, y0: int, x1: int, y1: int, base: str, rib: str, vertical: bool, every: int = 6,
               light: str | None = None) -> None:
    """Calm standing-seam / corrugated sheet: clean ribs spaced evenly without high-frequency Moiré shimmer or noise."""
    rect(a, x0, y0, x1, y1, base)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    inside = (xx >= x0) & (xx <= x1) & (yy >= y0) & (yy <= y1)
    k = xx if vertical else yy
    a[inside & (k % every == 0)] = P[rib]
    if light:
        a[inside & (k % every == 1)] = P[light]


def gate_roof() -> np.ndarray:
    """Checkpoint 1 shed (0:03-0:15): grey corrugated gable over the west road and its north footpath; ridge runs
    along the road (E-W). Plan 72 x 96 px, eave 48, ridge 8 higher. Teal eave beam and the coloured bunting under the
    south eave. Sprite top = plan north edge - 48 - 0 (north eave)."""
    w, d, r = 72, 96, 8
    a = canvas(w + 2, d + 8)
    ridge = d // 2 - r
    corrugated(a, 1, 1, w, ridge - 1, "n3", "n2", True, 6, "n4")        # north slope, lit (clean 6 px ribs)
    corrugated(a, 1, ridge + 2, w, d, "n2", "n1", True, 6)               # south slope, shaded (calm 6 px ribs)
    rect(a, 1, ridge, w, ridge + 1, "n4")                                # ridge cap
    rect(a, 1, ridge + 1, w, ridge + 1, "n3")
    rect(a, 1, ridge + 2, w, ridge + 2, "n1")                            # under-ridge slope shadow
    rect(a, 1, d - 1, w, d, "n1")                                        # south eave edge
    a = outline(a)
    # teal eave beam under the south edge with subtle lit top highlight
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
    """Checkpoint 2 shed (0:45-0:53): flat sheet roof with a deep white fascia and a floodlight. Plan 56 x 44, eave 48."""
    w, d, f = 56, 44, 7
    a = canvas(w + 2, d + f + 2)
    corrugated(a, 1, 1, w, d, "n2", "n1", True, 6, None)
    rect(a, 1, 1, w, 2, "n4"); rect(a, 1, 1, 2, d, "n4"); rect(a, w - 1, 1, w, d, "n3")   # white rim
    rect(a, 3, 3, w - 2, 3, "n1")                                                         # NW inner parapet shadow
    rect(a, 1, d + 1, w, d + f, "n4")                                    # south fascia face
    rect(a, 1, d + f, w, d + f, "n3")
    rect(a, 1, d + 1, w, d + 1, "n3")
    cx = w // 2
    rect(a, cx - 3, d + 2, cx + 3, d + 5, "ink2"); rect(a, cx - 2, d + 3, cx + 2, d + 4, "n4")   # floodlight
    return outline(a)


def lane_roof() -> np.ndarray:
    """Lane shed sheet, a 64 x 16 module repeated north-south (Sprite2D region + repeat). Mono-pitch sloping down to
    the lane (west): lit, clean 8 px standing-seam ribs without shimmer."""
    w, h = 64, 16
    a = canvas(w, h)
    corrugated(a, 1, 0, w - 2, h - 1, "n3", "n2", False, 8, None)
    # Crisp 1 px lit edge on upper side of each 8 px standing seam
    for y in range(0, h, 8):
        if y - 1 >= 0:
            rect(a, 2, y - 1, w - 4, y - 1, "n4")
    rect(a, 0, 0, 0, h - 1, "ink"); rect(a, w - 1, 0, w - 1, h - 1, "ink")
    rect(a, 1, 0, 2, h - 1, "n2")                                         # west eave lip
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


STRIP_DEPTH = 110                                                         # plan depth of the south strip roof


def strip_roof() -> np.ndarray:
    """South strip shed roof, a 64 px module repeated east-west (Sprite2D region + repeat) so the strip reads as one
    long roof: plan 110 deep, eave 48, calm 8 px standing-seam corrugated slope, teal eave beam and yellow truss."""
    w, d = 64, STRIP_DEPTH
    a = canvas(w, d + 6)
    corrugated(a, 0, 1, w - 1, d, "n2", "n1", True, 8, None)
    # Crisp 1 px subtle mid-grey ridge highlight on sunlit left side of each 8 px seam + purlin horizontal bands
    yy, xx = np.mgrid[0:a.shape[0], 0:w]
    in_s = (yy >= 4) & (yy <= d - 2)
    a[in_s & (xx % 8 == 1)] = P["n3"]
    rect(a, 0, 1, w - 1, 2, "n4")                                         # high north edge
    rect(a, 0, 3, w - 1, 3, "n3")
    rect(a, 0, d - 1, w - 1, d, "n1")
    rect(a, 0, 0, w - 1, 0, "ink")
    rect(a, 0, d + 1, w - 1, d + 3, "ink"); rect(a, 0, d + 2, w - 1, d + 2, "cool2")
    for x in range(8, w, 32):
        line(a, x, d + 3, x + 6, d + 5, "paint_mid")
    return a


def strip_roof_end() -> np.ndarray:
    """Outline column closing the west and the east end of the strip roof, as tall as the sheet and its eave beam."""
    a = canvas(1, STRIP_DEPTH + 4)
    rect(a, 0, 0, 0, STRIP_DEPTH + 3, "ink")
    return a


def hall_roof() -> tuple[np.ndarray, dict]:
    """The big hall (2:39-3:00): gable over 138 x 183 px, ridge north-south, eave 48, ridge 10 higher; west slope lit,
    east slope shaded, clean 6 px standing seams down the slopes without random pixel speckles."""
    w, d, r = 138, 183, 10
    hw = w / 2
    a = canvas(w + 2, d + r + 3)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    pxp = xx - 1
    top = np.round(r * np.abs(pxp - hw) / hw).astype(int) + 1
    roof = (pxp >= 0) & (pxp < w) & (yy >= top) & (yy <= top + d - 1)
    west = roof & (pxp < hw)
    east = roof & (pxp >= hw)
    a[west] = P["n3"]
    a[west & ((yy - top) % 6 == 0)] = P["n2"]
    a[west & ((yy - top) % 6 == 1)] = P["n4"]
    a[east] = P["n2"]
    a[east & ((yy - top) % 6 == 0)] = P["n1"]
    a[roof & (np.abs(pxp - hw) < 1.5)] = P["n4"]                          # ridge cap
    a[east & (pxp - hw >= 1.5) & (pxp - hw < 3.0)] = P["n1"]             # ridge shadow onto east slope
    # Subtle purlin lap joints running north-south every 46 px across each slope
    a[west & (np.mod(np.floor(pxp), 28) == 0) & ((yy - top) % 6 != 0)] = P["n2"]
    a[east & (np.mod(np.floor(pxp - hw), 28) == 0) & ((yy - top) % 6 != 0)] = P["n1"]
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
    """Cast shade of a roof on the ground: calmer cool-slate 25% ordered dither in ink2 (instead of harsh ink black),
    eliminating abrasive screen-door glitter over pale pavement while keeping consistent binary alpha footprint."""
    a = canvas(4, 4)
    yy, xx = np.mgrid[0:4, 0:4]
    a[(xx + 2 * yy) % 4 == 0] = P["ink2"]
    return a


def tree_trunk() -> np.ndarray:
    """Trunk of the tree growing through the hall roof, 8 x 62 with its outline (up to the 48 px eave and the roof
    above it, which hides where it meets the crown drawn on the roof); ground line = last row, light from the left."""
    h = 60
    a = canvas(6, h)
    rect(a, 1, 0, 4, h - 1, "earth1"); rect(a, 1, 0, 1, h - 1, "earth2")
    px(a, 2, 12, "earth2"); px(a, 3, 31, "earth2"); px(a, 2, 44, "earth2")
    rect(a, 0, h - 2, 5, h - 1, "earth1"); px(a, 0, h - 2, "earth2")
    return outline(pad(a))


# ---------------------------------------------------------------------------------------------------------- bikes

# Character-scale motorbikes after the owner's five reference photos (chat 2026-12-05; manufacturers' studio shots,
# not of UIT): the player is ~29 px tall = 1.7 m, so ~17 px/m, and every reference bike is ~1.9 x 0.7 x 1.1 m:
# 32 px long, 12 px across the handlebar, mirrors ~20 px up, wheels 10 px (underbones) or 9 px (scooters). Generic
# shapes of the five kinds, no logos or names. 3/4 projection of STYLE_GUIDE: row = ground - north - height, the
# plan is not foreshortened, so a bike whose length runs north-south is a tall 14 x 46 sprite.
# colourways: body, body shade, body light, accent, accent shade
WAYS = {
    "black": ("ink2", "ink", "n1", "n3", "n2"),
    "white": ("n4", "n3", "n4", "warm2", "warm1"),
    "red": ("warm2", "warm1", "warm3", "n3", "n2"),
    "grey": ("n2", "n1", "n3", "ink2", "ink"),
    "blue": ("cool2", "cool1", "cool3", "n4", "n3"),
    "darkred": ("warm1", "ink2", "warm2", "n3", "n2"),
}
# model -> (kind, colourways: photo colour first)
MODELS = {
    "a": ("underbone_spoke", ("black", "red", "blue")),
    "b": ("underbone_cast", ("black", "darkred", "grey")),
    "c": ("underbone_sport", ("white", "blue", "grey")),
    "d": ("scooter_step", ("darkred", "white", "grey")),
    "e": ("scooter_sport", ("black", "grey", "red")),
}
# accent per model and colourway (c: the red panel; b: the silver stripe)
ACCENT = {("c", "white"): ("warm2", "warm1"), ("c", "blue"): ("n4", "n3"), ("c", "grey"): ("warm2", "warm1")}


def poly(a: np.ndarray, pts, c: str) -> None:
    """Fill the pixels whose centres lie inside the polygon (even-odd)."""
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    xs, ys = xx + 0.5, yy + 0.5
    inside = np.zeros((h, w), bool)
    n = len(pts)
    for i in range(n):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % n]
        if y0 == y1:
            continue
        cond = (ys >= min(y0, y1)) & (ys < max(y0, y1))
        xint = x0 + (ys - y0) * (x1 - x0) / (y1 - y0)
        inside ^= cond & (xs < xint)
    a[inside] = P[c]


def disc(a: np.ndarray, cx: float, cy: float, r: float, c: str, ring: float = 0.0) -> None:
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.hypot(xx + 0.5 - cx, yy + 0.5 - cy)
    m = d <= r if ring == 0 else (d <= r) & (d > r - ring)
    a[m] = P[c]


def wheel(a: np.ndarray, cx: float, cy: float, r: float, style: str, disc_brake: bool = False) -> None:
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.hypot(xx + 0.5 - cx, yy + 0.5 - cy)
    ang = np.arctan2(yy + 0.5 - cy, xx + 0.5 - cx)
    a[d <= r] = P["ink"]                                   # tyre
    a[d <= r - 1.2] = P["ink2"]
    if style == "spoke":
        a[(d <= r - 1.2) & (d > r - 2.0)] = P["n3"]        # chrome rim
        spokes = (d <= r - 2.0) & (np.abs(np.sin(4 * ang)) < 0.35)
        a[spokes] = P["n2"]
        a[d <= 1.3] = P["n3"]                              # hub
    else:
        rim, spoke = ("ink2", "n1") if style == "cast_dark" else ("n1", "n2")
        a[d <= r - 1.2] = P[rim]
        a[(np.cos(5 * ang) > 0.6) & (d <= r - 1.6) & (d > 1.2)] = P[spoke]
        a[d <= 1.2] = P["n2"]
        if disc_brake:
            a[(d <= 2.4) & (d > 1.6)] = P["n3"]


def side_view(model: str, way: str, facing: str) -> np.ndarray:
    """Side view, inner 32 x 26 (ground = row 25), nose east. Heights at 17 px/m: seat 13 px, handlebar 17-18,
    mirrors 20; plan widths show as a vertical spread (far parts higher): seat top band 4 px, handlebar 12 px.
    'w' mirrors the shape and swaps the side details (east shows the right side with the exhaust; west the left side
    with the chain or belt case and the side stand)."""
    kind, _ = MODELS[model]
    B, b, H, K, k = WAYS[way]
    if (model, way) in ACCENT:
        K, k = ACCENT[(model, way)]
    a = canvas(32, 26)
    scooter = kind.startswith("scooter")
    r = 4.7 if scooter else 5.2
    cy = 25.6 - r
    rx, fx = 6.0, 26.0
    style = {"underbone_spoke": "spoke", "underbone_cast": "cast", "underbone_sport": "cast_dark",
             "scooter_step": "cast_dark", "scooter_sport": "cast_dark"}[kind]
    # handlebar first: the far half rises behind the head (12 px bar seen from the south), far mirror on top
    line(a, 23, 3, 23, 9, "ink2"); px(a, 23, 3, "ink")
    line(a, 22, 1, 22, 3, "n1"); rect(a, 21, 0, 22, 0, "ink2")
    wheel(a, rx, cy, r, style)
    wheel(a, fx, cy, r, style, disc_brake=kind != "underbone_spoke")
    # rear shock absorber and swing arm
    line(a, 9, 15, 7, 19, "n2")
    line(a, int(rx), int(cy), 14, int(cy) - 1, "ink2")
    seat_top = 11
    if not scooter:
        # engine under the low frame
        poly(a, [(11, 17.5), (17, 17), (18.5, 19), (17.5, 21.5), (12, 21.5), (10.5, 20)], "n2")
        disc(a, 14, 19.6, 1.5, "n3"); px(a, 13, 19, "n4")
        line(a, 17, 18, 19, 20, "n1")                                         # cylinder fins
        # rear body under the seat, tail and rear fender
        poly(a, [(1, 14), (4, 13), (16, 13), (17.5, 15.5), (16, 18), (8, 18), (5, 17), (2, 16.5)], B)
        poly(a, [(5, 17), (8, 18), (17, 18), (18, 17), (6, 16)], b)
        line(a, 3, 15, 13, 15, H)
        # low frame between seat and leg shield, leg shield up to the headstock
        poly(a, [(17, 16), (21, 17), (22, 19.5), (17.5, 19.5), (16, 18)], B)
        poly(a, [(20, 19.5), (20, 13), (21.5, 9.5), (24.5, 7.5), (26.5, 9), (25.5, 13.5), (24, 18), (22.5, 19.5)], B)
        poly(a, [(20, 19.5), (20, 14), (21.2, 15), (21.5, 19.5)], b)
        line(a, 20.5, 12, 22, 9.5, H)
        # front fork and fender
        line(a, 25, 10, 26, 19, "n3")
        poly(a, [(21.5, 16.2), (23.5, 14.6), (28.5, 14.6), (31, 16.5), (30, 17.2), (26.5, 15.8), (23, 17.2)], B)
        line(a, 24, 15, 28, 15, H)
        if kind == "underbone_spoke":
            # headlight in the handlebar cowl
            poly(a, [(21.5, 6.5), (26.5, 5.5), (28.5, 7), (27.5, 9.5), (22, 9.5)], B)
            line(a, 22.5, 7, 25.5, 6.2, H)
            rect(a, 27, 6, 28, 8, "n4"); px(a, 28, 6, "cool3")
        else:
            poly(a, [(22, 6.5), (26, 6), (27, 7.5), (26, 9), (22.5, 9)], B)
            line(a, 22.5, 7, 25.5, 6.5, H)
            # headlight in the leg shield's nose
            poly(a, [(25.2, 10), (27.5, 9.5), (27.3, 12), (25.2, 12.5)], "n4")
            px(a, 26, 10, "cool3"); px(a, 27, 12, "warm3")
        if kind == "underbone_cast":
            line(a, 2, 14, 17, 15, K); line(a, 20.5, 15, 23, 10.5, K)           # chrome stripe
        if kind == "underbone_sport":
            poly(a, [(17, 14), (19.5, 14.5), (21, 17.5), (17.5, 16.5)], K)      # red panel under the seat front
            line(a, 18, 15, 20, 17, k)
        line(a, 1, 12, 6, 12, "n3" if kind == "underbone_cast" else "ink2")    # grab rail
    else:
        step = kind == "scooter_step"
        # big rear body down to the floorboard
        poly(a, [(0.5, 13.5), (4, 12.5), (19, 13), (20.5, 15.5), (19, 19.5), (7, 19.5), (3, 17.5), (1, 15.5)], B)
        poly(a, [(3, 17.5), (7, 19.5), (19, 19.5), (19.5, 18.5), (6, 17.5)], b)
        line(a, 2, 14, 15, 14, H)
        # floorboard (Vision: long and flat; Air Blade: shorter, raised tunnel line)
        poly(a, [(15, 19.5), (22, 19.5), (22, 21), (15, 21)], "ink2")
        line(a, 15, 19, 21, 19, "n1" if step else b)
        if step:
            poly(a, [(20.5, 21), (20.5, 12), (22, 8), (25, 6.5), (27, 9), (26.5, 14), (25, 18.5), (23, 21)], B)
            poly(a, [(20.5, 21), (20.5, 13), (21.6, 13.5), (21.6, 21)], b)
            line(a, 21, 11, 22.5, 8, H)
            poly(a, [(26, 9.5), (27.3, 10), (27, 12.5), (25.8, 12)], "n4"); px(a, 26, 10, "cool3")
            line(a, 24.5, 13, 25.8, 19.5, "n2")
        else:
            poly(a, [(20, 21), (20.5, 11.5), (22, 7), (26, 6), (28.5, 9.5), (27.5, 14), (25.5, 19), (23, 21)], B)
            poly(a, [(20, 21), (20.5, 12.5), (21.8, 13), (21.4, 21)], b)
            line(a, 21, 10, 22, 7, H)
            line(a, 22.5, 16, 26.5, 12, b)                                     # sharp crease
            line(a, 25.5, 10, 28, 11, "n4"); px(a, 28, 11, "cool3")             # slim V lamp
            line(a, 24.5, 14, 25.8, 19.5, "ink2")
        poly(a, [(22, 17), (24, 15.6), (28, 15.6), (30.5, 17.4), (29.5, 18), (26.5, 17), (23.5, 18)], B)
        # handlebar head
        poly(a, [(21.5, 6), (26, 5.5), (27.5, 7), (26, 8.5), (22, 8.5)], B)
        line(a, 22.5, 6.5, 25, 6, H)
        if step:
            rect(a, 26, 6, 27, 7, "n4"); px(a, 27, 6, "cool3")
        line(a, 1, 12, 6, 12, "ink2")                                           # rack
        seat_top = 10
    # seat: top band (plan width) and its south face, ink seam under it
    s1 = 18.5 if scooter else 16.5                                              # seat front
    poly(a, [(4.5, seat_top + 1.5), (6.5, seat_top), (s1 - 1.5, seat_top), (s1, seat_top + 1.5), (s1 - 0.5, seat_top + 3),
             (5, seat_top + 3)], "ink2")
    line(a, 7, seat_top, s1 - 3, seat_top, "n1")
    line(a, 5, seat_top + 3, s1 - 1, seat_top + 3, "ink")
    # tail light
    rect(a, 0, 13 if not scooter else 13, 1, 14 if not scooter else 14, "warm2"); px(a, 0, 13, "warm3")
    if facing == "e":
        if scooter:
            poly(a, [(2, 19.5), (11, 19.5), (12, 21.5), (2.5, 22)], "n3")       # muffler with its guard
            line(a, 3, 21, 11, 21, "n2"); line(a, 4, 19, 10, 19, "ink2")
        else:
            poly(a, [(2, 20.5), (11, 20.5), (16, 21.5), (11, 22.5), (2.5, 22.5)], "n3")
            line(a, 3, 22, 11, 22, "n2")
        return a
    m = np.fliplr(a)
    if scooter:
        poly(m, [(16, 18.5), (27, 19), (28, 21.5), (16.5, 22)], "n2" if kind == "scooter_step" else "ink2")
        line(m, 17, 19, 26, 19, "n3" if kind == "scooter_step" else "n1")
    else:
        poly(m, [(17, 19.5), (26.5, 19.5), (27, 21), (17, 21)], "ink2")          # chain case
        line(m, 17, 19.5, 26, 19.5, "n1")
    line(m, 15, 22, 13, 25, "n1")                                               # side stand
    return m


def _colours(model, way):
    B, b, H, K, k = WAYS[way]
    if (model, way) in ACCENT:
        K, k = ACCENT[(model, way)]
    return B, b, H, K, k


def _bar(a, y, B, H, lamp):
    """Handlebar (12 px, grips ink), its head cowl and the mirrors above it."""
    rect(a, 1, y - 4, 1, y - 2, "n1"); rect(a, 10, y - 4, 10, y - 2, "n1")
    rect(a, 0, y - 6, 1, y - 5, "ink2"); rect(a, 10, y - 6, 11, y - 5, "ink2")
    rect(a, 0, y, 11, y + 1, "ink2"); px(a, 0, y, "ink"); px(a, 11, y, "ink"); px(a, 0, y + 1, "ink"); px(a, 11, y + 1, "ink")
    rect(a, 3, y - 2, 8, y + 2, B); rect(a, 4, y - 2, 7, y - 2, H)
    if lamp:
        rect(a, 4, y - 1, 7, y + 1, "n4"); px(a, 4, y - 1, "cool3")


def rear_view(model: str, way: str) -> np.ndarray:
    """Seen from the south, nose north: inner 12 x 44, ground row 43 = rear tyre contact. A part sits at row
    43 - north - height (17 px/m), so the length stacks up the sprite: tyre and plate at the bottom, tail light, grab
    rail, the seat's top, the low frame (underbones) or the floorboard (scooters), the back of the leg shield, the
    handlebar with the dash and the mirrors on top. Widths: bar 12, shield 8-10, seat 6, tail 6, plate 4."""
    kind, _ = MODELS[model]
    B, b, H, K, k = _colours(model, way)
    scooter = kind.startswith("scooter")
    a = canvas(12, 44)
    _bar(a, 6, B, H, False)
    px(a, 5, 5, "n3"); px(a, 6, 5, "cool3")                                         # dash
    # back of the leg shield
    s0, s1 = (1, 10) if scooter else (2, 9)
    rect(a, s0, 9, s1, 13, B); rect(a, s0 + 1, 10, s1 - 1, 13, b if not scooter else "ink2")
    px(a, s1 - 1, 10, "n3")                                                         # key
    if scooter:
        rect(a, 2, 14, 9, 17, "ink2"); rect(a, 2, 14, 9, 14, "n1")                 # floorboard
    else:
        rect(a, 5, 14, 6, 17, B); px(a, 5, 14, H)                                  # low frame: ground shows beside it
        px(a, 2, 16, "ink"); px(a, 9, 16, "ink")                                   # foot pegs
    # seat top, the body flanks beside it
    f0, f1 = (1, 10) if scooter else (2, 9)
    rect(a, f0, 20 if not scooter else 18, f1, 30, B)
    rect(a, f0, 20 if not scooter else 18, f0, 30, H); rect(a, f1, 20 if not scooter else 18, f1, 30, b)
    rect(a, 3, 17, 8, 29, "ink2"); rect(a, 3, 18, 3, 29, "n1"); rect(a, 4, 17, 7, 17, "n1")
    if model == "b":
        rect(a, f1, 22, f1, 29, K)
    if model == "c":
        rect(a, f0, 20, f0, 23, K); rect(a, f1, 20, f1, 23, K)
    # grab rail, tail cowl and light
    rect(a, 2, 29, 9, 30, "n3" if model == "b" else "ink2")
    rect(a, 3, 31, 8, 32, B); rect(a, 3, 31, 8, 31, H)
    rect(a, 3, 33, 8, 34, "warm2"); px(a, 4, 33, "warm3")
    px(a, 2, 33, "warm3"); px(a, 9, 33, "warm3")
    # plate, mud flap, tyre
    rect(a, 3, 35, 8, 38, "ink"); rect(a, 4, 36, 7, 37, "n4")
    rect(a, 5, 39, 6, 43, "ink2"); rect(a, 4, 39, 7, 40, "ink")
    return a


def front_view(model: str, way: str) -> np.ndarray:
    """Seen from the south, nose south: inner 12 x 44, ground row 43 = front tyre contact, the tail at the top.
    Headlight in the handlebar cowl (a, d) or in the leg shield (b, c, e)."""
    kind, _ = MODELS[model]
    B, b, H, K, k = _colours(model, way)
    scooter = kind.startswith("scooter")
    a = canvas(12, 44)
    # tail (north end) and grab rail
    rect(a, 4, 3, 7, 3, "warm1")
    rect(a, 3, 4, 8, 7, B); rect(a, 3, 4, 8, 4, H)
    rect(a, 2, 6, 9, 7, "n3" if model == "b" else "ink2")
    # seat top with the flanks
    f0, f1 = (1, 10) if scooter else (2, 9)
    rect(a, f0, 10, f1, 18, B); rect(a, f0, 10, f0, 18, H); rect(a, f1, 10, f1, 18, b)
    rect(a, 3, 8, 8, 18, "ink2"); rect(a, 3, 9, 3, 18, "n1"); rect(a, 4, 8, 7, 8, "n1")
    if model == "c":
        rect(a, f0, 15, f0, 18, K); rect(a, f1, 15, f1, 18, K)
    # handlebar, cowl, mirrors
    _bar(a, 21, B, H, kind in ("underbone_spoke", "scooter_step"))
    px(a, 1, 23, "n3"); px(a, 10, 23, "n3")                                       # brake levers
    # leg shield face
    s0, s1 = (1, 10) if scooter else (3, 8)
    rect(a, s0, 24, s1, 32, B); rect(a, s0, 24, s0, 32, H); rect(a, s1, 24, s1, 32, b)
    if not scooter:
        px(a, 2, 25, B); px(a, 9, 25, B)                                           # shield shoulders
    if kind == "scooter_sport":
        line(a, 2, 26, 5, 28, "n4"); line(a, 9, 26, 6, 28, "n4"); px(a, 5, 28, "cool3")
        rect(a, 4, 30, 7, 31, "ink2")
    elif kind in ("underbone_cast", "underbone_sport"):
        rect(a, 4, 25, 7, 27, "n4"); px(a, 4, 25, "cool3")
    elif kind == "scooter_step":
        rect(a, 4, 27, 7, 28, "ink2"); px(a, 5, 27, "n3")
    elif kind == "underbone_spoke":
        rect(a, 5, 27, 6, 29, b)
    px(a, s0, 25, "warm3"); px(a, s1, 25, "warm3")
    if model == "b":
        line(a, 4, 30, 7, 30, K)
    # fork, fender, tyre
    fork = "n3" if kind == "underbone_spoke" else "ink2"
    rect(a, 3, 33, 3, 39, fork); rect(a, 8, 33, 8, 39, fork)
    rect(a, 5, 36, 6, 43, "ink2"); rect(a, 4, 40, 4, 43, "ink"); rect(a, 7, 40, 7, 43, "ink")
    rect(a, 4, 33, 7, 35, B); rect(a, 4, 33, 7, 33, H)
    return a




def bikes() -> tuple[np.ndarray, dict]:
    """Atlas of parked motorbikes, 510 x 102, colourway c = 3 * model + colour (photo colour first):
    row 0 side_e (nose east, right side, 34 x 28), row 1 side_w (nose west, left side), row 2 rear (nose north,
    14 x 46) at x 14c and front (nose south) at x 210 + 14c. Ground point: side views (17, 27) = mid-length on the
    tyre line; rear/front views (7, 45) = the south tyre's contact."""
    a = canvas(510, 102)
    regions = {}
    c = 0
    for model, (kind, ways) in MODELS.items():
        for i, way in enumerate(ways):
            key = f"{model}{i}"
            for row, facing in ((0, "e"), (1, "w")):
                t = outline(pad(side_view(model, way, facing)))
                a[row * 28:row * 28 + 28, c * 34:c * 34 + 34] = t
                regions[f"side_{facing}_{key}"] = [c * 34, row * 28, 34, 28]
            for x0, view, draw in ((14 * c, "rear", rear_view), (210 + 14 * c, "front", front_view)):
                a[56:102, x0:x0 + 14] = outline(pad(draw(model, way)))
                regions[f"{view}_{key}"] = [x0, 56, 14, 46]
            c += 1
    return a, regions


# ---------------------------------------------------------------------------------------------------------- props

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
KIOSK = [  # parking fee machine (owner's photo, 2026-12-05): monitor on a stem over a grey steel cabinet, 0.8 x 1.5 m
    "..aaaaaaaaaa..",
    "..adccdccdca..",
    "..acdccdcdca..",
    "..adccdccdca..",
    "..acdcccdcca..",
    "..aaaaaaaaaa..",
    "......a22a....",
    "......a22a....",
    "aaaaaaaaaaaaaa",
    "awwwwwwwwwwwwa",
    "aw3ssssssss33a",
    "aaaaaaaaaaaaaa",
    "aw33333333333a",
    "aw33333s33333a",
    "a222222222222a",
    "aw33333s33333a",
    "a222222222222a",
    "aw33333a33333a",
    "aw33333a33333a",
    "aw3s333a3s333a",
    "aw33333a33333a",
    "aw33333a33333a",
    "aw33333a33333a",
    "a222222a22222a",
    "a111111a11111a",
    "aaaaaaaaaaaaaa",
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


def box(w: int, d: int, h: int, top: str, front: str, edge: str) -> np.ndarray:
    """A plain box in the 3/4 projection: its plan w x d on top, its south face h high below; 1 px canvas margin."""
    a = canvas(w + 2, d + h + 2)
    rect(a, 1, 1, w, d, top)
    rect(a, 1, d + 1, w, d + h, front)
    rect(a, 1, d + 1, w, d + 1, edge)
    return a


def desk() -> np.ndarray:
    """Guard desk with a white top (0:12, stand-up height): 1.2 x 0.5 m top, 1.0 m high -> 20 x 8, front 17."""
    w, d, h = 20, 8, 17
    a = canvas(w + 2, d + h + 2)
    rect(a, 1, 1, w, d, "n4"); rect(a, 1, d, w, d, "n3")                 # top
    rect(a, 1, d + 1, w, d + 3, "n3"); rect(a, 1, d + 3, w, d + 3, "n2")   # apron
    for x in (2, w - 2):                                                   # legs
        rect(a, x, d + 4, x + 1, d + h, "n2"); px(a, x, d + 4, "n3")
    rect(a, 4, d + 10, w - 3, d + 10, "n1")                               # foot rail
    return outline(a)


def cabinet() -> np.ndarray:
    """White two-door cabinet of checkpoint 1 (0:12): 0.8 x 0.4 m, 1.2 m high -> 14 x 7, front 20."""
    w, d, h = 14, 7, 20
    a = box(w, d, h, "n4", "n4", "n3")
    rect(a, 1, d + 2, 2, d + h, "n4"); rect(a, w - 1, d + 2, w, d + h, "n3")
    rect(a, w // 2 + 1, d + 3, w // 2 + 1, d + h - 3, "n3")              # door gap
    px(a, w // 2, d + 10, "ink2"); px(a, w // 2 + 2, d + 10, "ink2")      # handles
    rect(a, 1, d + h - 1, w, d + h, "n3")                                  # plinth
    return outline(a)


def fan() -> np.ndarray:
    """Standing fan (0:12): 1.25 m high, a 0.5 m grille head -> 11 x 22."""
    w, h = 11, 21
    a = canvas(w + 2, h + 2)
    cx, cy = w // 2 + 1, 5
    disc(a, cx, cy, 4.6, "n3")
    disc(a, cx, cy, 3.4, "n2")
    for dx, dy in ((-2, -1), (2, 1), (-1, 2), (1, -2)):
        px(a, cx + dx, cy + dy, "cool2")
    px(a, cx, cy, "ink2")
    rect(a, cx, cy + 5, cx, h - 1, "n2"); px(a, cx, cy + 5, "n3")         # pole
    rect(a, cx - 4, h - 1, cx + 4, h, "n2"); rect(a, cx - 4, h, cx + 4, h, "n1")   # round base
    return outline(a)


def umbrella() -> np.ndarray:
    """Blue-and-white market umbrella of the guard post (2:36): 2.4 m across, 2.4 m high -> 41 x 41."""
    w, top, h = 41, 13, 40
    a = canvas(w + 2, h + 2)
    cx = w // 2 + 1
    for y in range(top):
        half = 3 + (y * (w // 2 - 3)) // (top - 2) if y < top - 1 else w // 2
        half = min(half, w // 2)
        for x in range(cx - half, cx + half + 1):
            seg = ((x - cx) * 8 // (half + 1)) % 2
            c = "n4" if seg == 0 else "uit2"
            if y >= top - 3:
                c = "n3" if seg == 0 else "uit1"
            px(a, x, y + 1, c)
    for x in range(cx - w // 2, cx + w // 2 + 1, 4):                     # scalloped hem
        px(a, x, top + 1, "uit1" if ((x - cx) // 4) % 2 else "n3")
    a = outline(a)
    rect(a, cx - 1, top + 2, cx, h - 1, "ink"); px(a, cx - 1, top + 3, "n2")
    rect(a, cx - 3, h - 1, cx + 2, h, "ink"); rect(a, cx - 2, h - 1, cx + 1, h - 1, "n1")
    return a


def pipe_barrier() -> np.ndarray:
    """White pipe-frame barrier (0:12), swung open along the road edge: 34 long, about 1.05 m high (18 px)."""
    a = canvas(34, 19)
    for y in (1, 8):
        rect(a, 1, y, 32, y, "n4")
    for x in (1, 11, 22, 32):
        rect(a, x, 1, x, 16, "n4")
    for x in range(3, 32, 4):
        px(a, x, 4, "n3"); px(a, x, 12, "n3")
    a = outline(a)
    rect(a, 0, 17, 2, 18, "ink"); rect(a, 31, 17, 33, 18, "ink")
    return a


def rail_ew() -> np.ndarray:
    """Movable red-and-white barrier (rào đỏ-trắng, 0:12, 2:00), side view along an east-west line: 26 long,
    about 1 m high (17 px)."""
    a = canvas(26, 19)
    for x in range(1, 25):
        c = "warm2" if (x // 4) % 2 == 0 else "n4"
        px(a, x, 1, c); px(a, x, 2, "warm1" if c == "warm2" else "n3")
    for x in range(2, 24, 3):
        rect(a, x, 3, x, 13, "n4" if (x // 3) % 2 else "warm2")
    rect(a, 1, 13, 24, 13, "warm1")
    rect(a, 1, 1, 1, 16, "warm1"); rect(a, 24, 1, 24, 16, "warm1")
    a = outline(a)
    rect(a, 0, 17, 4, 18, "ink"); rect(a, 21, 17, 25, 18, "ink")
    return a


def rail_ns() -> np.ndarray:
    """The same barrier standing along a north-south line (plan 24 px long, 17 high): the top rail shows as a vertical
    bar, the south end frame below it."""
    a = canvas(6, 43)
    for y in range(1, 25):
        c = "warm2" if (y // 4) % 2 == 0 else "n4"
        px(a, 2, y, c); px(a, 3, y, "warm1" if c == "warm2" else "n3")
    rect(a, 2, 25, 3, 40, "warm1")
    for y in range(28, 40, 4):
        rect(a, 2, y, 3, y + 1, "n4")
    a = outline(a)
    rect(a, 0, 41, 5, 42, "ink")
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
    """Guard cabin under checkpoint 2's roof (0:45-0:53): plan 24 x 20 (1.4 x 1.2 m), walls 40 high (2.35 m, under
    the 48 px eave); white walls, glass window with sky glint & sill shadow, door & under-eave shadow."""
    w, d, h = 24, 20, 40
    a = canvas(w + 2, d + h + 2)
    rect(a, 1, 1, w, d, "n2"); rect(a, 1, 1, w, 1, "n3")                 # roof top
    rect(a, 1, d + 1, w, d + h, "n4")                                    # south wall
    rect(a, 1, d + 1, w, d + 3, "n2")                                    # deeper eave overhang shadow
    rect(a, 3, d + 9, 12, d + 22, "cool1"); rect(a, 3, d + 9, 12, d + 9, "ink2")      # window + top recess shadow
    px(a, 4, d + 11, "cool2"); px(a, 5, d + 12, "cool3"); px(a, 6, d + 13, "cool2")  # clean glint
    rect(a, 3, d + 23, 12, d + 23, "n2")                                 # crisp sill shadow
    rect(a, 15, d + 10, 21, d + h, "n3"); rect(a, 15, d + 10, 21, d + 10, "n2")         # door
    rect(a, 15, d + 10, 15, d + h - 1, "n2")                             # jamb shadow
    px(a, 16, d + 26, "ink2")
    rect(a, 1, d + h - 1, w, d + h, "n2")                                # contact plinth
    return outline(a)


def props() -> tuple[np.ndarray, dict]:
    items = {
        "desk": desk(), "cabinet": cabinet(), "fan": fan(), "extinguisher": rows(EXTINGUISHER),
        "triangle": rows(TRIANGLE), "chair": rows(CHAIR), "umbrella": umbrella(), "pipe_barrier": pipe_barrier(),
        "rail_ew": rail_ew(), "rail_ns": rail_ns(), "cabin": cabin(),
        "kiosk": rows(KIOSK),                                    # last, so the regions above never move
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
    """Orange "KHU VỰC KHÔNG ĐẬU XE" board on a red-and-white pole (0:03): board 18 x 11 (1.05 x 0.65 m) from 1.45 to
    2.1 m; the text is only legible in the close-up."""
    w, bh, h = 18, 11, 36
    a = canvas(w, h + 1)
    rect(a, 0, 0, w - 1, bh - 1, "ink"); rect(a, 1, 1, w - 2, bh - 2, "warm3")
    rect(a, 2, 2, w - 3, bh - 3, "warm2"); rect(a, 2, bh - 3, w - 3, bh - 3, "warm1")
    for y, spans in ((4, ((3, 5), (7, 10), (12, 14))), (6, ((3, 7), (9, 13)))):
        for x0, x1 in spans:
            rect(a, x0, y, x1, y, "n4")
    cx = w // 2 - 1
    rect(a, cx - 1, bh, cx + 1, h - 1, "ink"); rect(a, cx, bh, cx, h - 1, "warm2")
    for y in range(bh + 3, h - 1, 6):
        rect(a, cx, y, cx, y + 2, "n4")
    rect(a, cx - 2, h - 1, cx + 2, h, "ink")
    return a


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
    """Yellow painted bays for one bike parked north-south each (character scale: 0.8 x 2 m), 14 x 34 module
    repeating east-west (hall floor, 2:52): a line on the west side, the head line in shaded paint on the north and
    the line along the aisle on the south. The bike's tyre contact stands at module (7, 30)."""
    a = canvas(14, 34)
    rect(a, 0, 0, 0, 33, "paint_mid"); rect(a, 0, 33, 13, 33, "paint_mid"); rect(a, 0, 0, 13, 0, "paint_deep")
    return a


def bay_row_ns() -> np.ndarray:
    """Yellow bays for a double column of side-view bikes parked nose to nose, 68 x 12 module (the bikes' 12 px
    pitch, 0.7 m) repeating north-south: a line between neighbours and the nose line down the middle. The bikes'
    ground points stand at module (17, 9) and (51, 9)."""
    a = canvas(68, 12)
    rect(a, 0, 0, 67, 0, "paint_mid"); rect(a, 34, 0, 34, 11, "paint_deep")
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
    module repeating north-south. Concrete lattice cells with soft clustered grass (no random pixel static)."""
    w, h = 24, 16
    a = canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    a[:, :] = P["veg2"]
    a[(xx % 6 == 0) | (yy % 4 == 0)] = P["n2"]
    a[((xx % 6 == 0) | (yy % 4 == 0)) & (xx < 8)] = P["n3"]
    # Cohesive small tuft cluster inside upper-left corner of cells instead of 18% random confetti
    tuft = (xx % 6 >= 1) & (xx % 6 <= 2) & (yy % 4 == 1) & (xx < 18) & ((xx // 6 + yy // 4) % 2 == 0)
    a[tuft & (a == P["veg2"])] = P["veg3"]
    a[:, w - 3:] = np.where(a[:, w - 3:] == P["n2"], P["n1"], P["veg1"])
    return a


def wall_top() -> np.ndarray:
    """Top of the tall white wall (tường trắng cao) running north-south: 8 x 16 module with crisp expansion joint."""
    a = canvas(8, 16)
    rect(a, 0, 0, 0, 15, "ink"); rect(a, 7, 0, 7, 15, "ink")
    rect(a, 1, 0, 2, 15, "n4"); rect(a, 3, 0, 6, 15, "n3")
    rect(a, 1, 8, 6, 8, "n2")
    return a


def wall_end() -> np.ndarray:
    """South end face of the tall white wall: 8 x 103 (about 6 m high at character scale), clean stone courses + vents."""
    h = 102
    a = canvas(8, h + 1)
    rect(a, 0, 0, 7, h, "ink"); rect(a, 1, 1, 6, h - 1, "n3"); rect(a, 1, 1, 2, h - 1, "n4")
    rect(a, 1, 1, 6, 2, "n4")
    for y in range(16, h - 10, 16):
        rect(a, 1, y, 6, y, "n2")
    rect(a, 1, h - 8, 6, h - 1, "n2")
    for y in (10, 26, 42):
        rect(a, 3, y, 4, y + 2, "ink2")
    return a


SPRITES = {
    "uit_parking_gate_roof_v01": gate_roof,
    "uit_parking_booth_roof_v01": booth_roof,
    "uit_parking_lane_roof_v01": lane_roof,
    "uit_parking_lane_roof_top_v01": lane_roof_top,
    "uit_parking_lane_roof_end_v01": lane_roof_end,
    "uit_parking_strip_roof_v01": strip_roof,
    "uit_parking_strip_roof_end_v01": strip_roof_end,
    "uit_parking_rail_run_v01": rail_ew,
    "uit_parking_post_h48_v01": lambda: post(48),
    "uit_parking_post_h60_v01": lambda: post(60),
    "uit_parking_net_v01": net,
    "uit_parking_net_beam_v01": net_beam,
    "uit_parking_shade_v01": shade,
    "uit_parking_tree_trunk_v02": tree_trunk,
    "uit_parking_sign_v01": sign,
    "uit_parking_sign_closeup_v01": sign_closeup,
    "uit_parking_speed_bump_v01": speed_bump,
    "uit_parking_drain_v01": drain,
    "uit_parking_bay_row_v02": bay_row,
    "uit_parking_bay_row_ns_v02": bay_row_ns,
    "uit_parking_bank_slope_v01": bank_slope,
    "uit_parking_wall_top_v01": wall_top,
    "uit_parking_wall_end_v01": wall_end,
    "uit_parking_centre_dash_v01": centre_dash,
    "uit_parking_rail_line_v01": rail_line,
}
ATLASES = {
    "uit_parking_bikes_v02": bikes,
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
    scale_sheet()
    for name, m in meta.items():
        print(name, m["size"])


def scale_sheet() -> None:
    """Scale review: the player (paperdoll v03 body, jeans, hoodie, short hair; ~29 px = 1.7 m) beside every bike
    view of each model, the 48 / 60 px posts, the props and the tall wall's end, all standing on one ground line."""
    doll_dir = ROOT / "game/assets/characters/char_paperdoll_v03"
    doll = Image.new("RGBA", (24, 32))
    for layer in ("body", "bottom_jeans", "top_hoodie", "hair_short"):
        doll.alpha_composite(Image.open(doll_dir / f"char_paperdoll_v03_{layer}.png").convert("RGBA").crop((0, 0, 24, 32)))
    items = []
    for model, (kind, ways) in MODELS.items():
        items.append((doll, 1))
        for i, way in enumerate(ways):
            if i == 0:
                items += [(to_rgba(outline(pad(side_view(model, way, f)))), 1) for f in ("e", "w")]
            items += [(to_rgba(outline(pad(rear_view(model, way)))), 0), (to_rgba(outline(pad(front_view(model, way)))), 0)]
    items += [(doll, 1), (to_rgba(post(48)), 0), (to_rgba(post(60)), 0)]
    items.append((doll, 1))
    for draw in (desk, cabinet, fan, lambda: rows(EXTINGUISHER), lambda: rows(TRIANGLE), lambda: rows(CHAIR), umbrella,
                 pipe_barrier, rail_ew, rail_ns, cabin, lambda: rows(KIOSK), sign):
        items.append((to_rgba(draw()), 0))
    items += [(doll, 1), (to_rgba(wall_end()), 0)]
    ground = 106
    x, y, rows_h = 4, 0, ground + 6
    places = []
    for im, below in items:
        if x + im.width + 4 > 640:
            x, y = 4, y + rows_h
        places.append((im, x, y + ground - im.height + below))
        x += im.width + 4
    sheet = Image.new("RGBA", (640, y + rows_h), RGB[P["n3"]] + (255,))
    for im, sx, sy in places:
        sheet.alpha_composite(im, (sx, sy))
    sheet.save(HERE / "parking_v01_scale_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(HERE / "parking_v01_scale_4x.png")


if __name__ == "__main__":
    main()
