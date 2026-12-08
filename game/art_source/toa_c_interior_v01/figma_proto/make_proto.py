"""Tòa C interior prototype v01 (Figma Gate 1): code-drawn pixel sprites and floor layouts for the Figma review page
"Tòa C – Nội thất". Concept art only: nothing here is wired into the game. After the owner approves the Figma page,
the runtime kit is redrawn from this source (plan step 1).

Code-drawn pixel art (no image model). Colours come from game/art_source/palettes/upl_core_v1.json, plus the
approved national-flag cloth colours (STYLE_GUIDE.md) for the bunting. Light from the upper left, 1 px #222034
outline on props, binary alpha, 16 px grid, 3/4 top-down (walls and props stand upright, floors in plan).

Reference: the owner's video ~/Pictures/chi_tiet_toa_c.MOV (keyframes K1-K14) and the owner's Figma comments (two
classroom rows facing each other over the courtyard, even numbers on one side and odd on the other; the lobby atrium
photo with the flag strings and the red torii-style gate; the torii is permanent and stands in the T1 lobby under
the flags; the flags are national flags only; the owner's list of classrooms per floor, CLASSROOMS below: a number not
on the list is a room that is not a classroom). What is observed, inferred or unknown is listed in the Figma page and
in the plan; sizes are game choices (1 m ~ 19 px, corridor length ~75 %).

    python make_proto.py <out_dir>

Writes <out_dir>/sprites/*.png (each component at 1x), <out_dir>/layout.json (floors: size, floor zones, placed
components) and <out_dir>/preview/*.png (each floor composed at 1x and 2x) for a self-check before Figma.
"""
import json
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageOps

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


with open(os.path.join(HERE, "..", "..", "palettes", "upl_core_v1.json"), encoding="utf-8") as _f:
    _pal = json.load(_f)["colors"]
P = {c["name"]: hexc(c["hex"]) for c in _pal}
HEX = [c["hex"].lower() for c in _pal]

# Short names (upl_core_v1 by hex).
OUT, DS = hexc("#222034"), hexc("#3f3f55")
N1, N2, N3, N4 = hexc("#696a6a"), hexc("#9b9c91"), hexc("#c7c7b3"), hexc("#eee5cf")
V1, V2, V3, V4 = hexc("#365b3d"), hexc("#527a49"), hexc("#71936b"), hexc("#a4bb72")
E1, E2, E3, E4 = hexc("#674c3b"), hexc("#987051"), hexc("#c49a6c"), hexc("#dfbf8a")
C1, C2, C3 = hexc("#35566b"), hexc("#558999"), hexc("#8bbbc1")
W1, W2, W3 = hexc("#914b4b"), hexc("#c46c56"), hexc("#e5ac69")
B1, B2, B3 = hexc("#0f2c96"), hexc("#0954d3"), hexc("#7fa0e6")
FLAG_R, FLAG_RS, FLAG_Y = hexc("#da251d"), hexc("#a51c17"), hexc("#ffdd00")
CLEAR = (0, 0, 0, 0)

SPRITES = {}


def new(w, h, fill=CLEAR):
    return Image.new("RGBA", (w, h), fill)


def R(im, x0, y0, x1, y1, c):
    """Inclusive rectangle."""
    if x1 < x0 or y1 < y0:
        return
    ImageDraw.Draw(im).rectangle([x0, y0, x1, y1], fill=c)


def px(im, x, y, c):
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), c)


def ellipse(im, x0, y0, x1, y1, c):
    ImageDraw.Draw(im).ellipse([x0, y0, x1, y1], fill=c)


def poly(im, pts, c):
    ImageDraw.Draw(im).polygon(pts, fill=c)


def outline(im, c=OUT):
    """1 px outline around opaque pixels (outside)."""
    src = im.copy()
    w, h = im.size
    a = src.load()
    for y in range(h):
        for x in range(w):
            if a[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and a[nx, ny][3] == 255 and a[nx, ny] != c:
                        im.putpixel((x, y), c)
                        break
    return im


def speckle(im, box, colors, density, seed):
    rnd = random.Random(seed)
    x0, y0, x1, y1 = box
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if rnd.random() < density:
                px(im, x, y, rnd.choice(colors))


def sprite(name, im, note=""):
    SPRITES[name] = (im, note)
    return im


# ---------------------------------------------------------------- tiny pixel font (3x5) for room signs
FONT = {
    "0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
    "2": ["111", "001", "111", "100", "111"], "3": ["111", "001", "011", "001", "111"],
    "4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "111", "001", "111"],
    "6": ["111", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"],
    "8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "111"],
    "C": ["111", "100", "100", "100", "111"], "L": ["100", "100", "100", "100", "111"],
    "W": ["101", "101", "111", "111", "101"], "K": ["101", "101", "110", "101", "101"],
    "h": ["100", "100", "111", "101", "101"], "o": ["000", "000", "111", "101", "111"],
    "T": ["111", "010", "010", "010", "010"], "H": ["101", "101", "111", "101", "101"],
    "A": ["010", "101", "111", "101", "101"], "N": ["110", "101", "101", "101", "101"],
    "G": ["111", "100", "101", "101", "111"], "B": ["110", "101", "110", "101", "110"],
    " ": ["000", "000", "000", "000", "000"],
}


def text(im, x, y, s, c):
    for ch in s:
        g = FONT[ch]
        for gy, row in enumerate(g):
            for gx, bit in enumerate(row):
                if bit == "1":
                    px(im, x + gx, y + gy, c)
        x += 4


# ================================================================= floor tiles (repeat both ways)
def tile_grid(base, grout, accent, size=16, seed=1, gloss=None):
    im = new(32, 32, base)
    speckle(im, (0, 0, 31, 31), [accent], 0.025, seed)
    for k in range(0, 32, size):
        R(im, k, 0, k, 31, grout)
        R(im, 0, k, 31, k, grout)
    if gloss:  # a short sheen on each tile, upper left
        for tx in range(0, 32, size):
            for ty in range(0, 32, size):
                R(im, tx + 2, ty + 2, tx + 5, ty + 2, gloss)
                px(im, tx + 2, ty + 3, gloss)
    return im


sprite("tile_grey60", tile_grid(N3, N2, N4, seed=3, gloss=N4), "T3 hall: grey-beige 60 cm tiles (K1)")
sprite("tile_white", tile_grid(N4, N3, N3, seed=5), "T2/T3 gallery: white tiles (K4)")


def tile_big(base, grout):
    """One big floor tile (60 cm ~ 32 px): plain face, 1 px grout on its top and left edge."""
    im = new(32, 32, base)
    R(im, 0, 0, 31, 0, grout)
    R(im, 0, 0, 0, 31, grout)
    return im


sprite("tile_cream", tile_big(N4, N3), "T1 lobby and corridors: big 60 cm cream tiles, thin grout (K16, k_0172)")


def tile_cube():
    """Tumbling-blocks tile (K2): light top, brown left, terracotta right; period 16 x 24."""
    big = new(64, 72, E4)
    for row in range(-1, 7):
        for col in range(-1, 5):
            ox = col * 16 + (8 if row % 2 else 0)
            oy = row * 12
            top = [(ox + 8, oy), (ox + 16, oy + 4), (ox + 8, oy + 8), (ox, oy + 4)]
            left = [(ox, oy + 4), (ox + 8, oy + 8), (ox + 8, oy + 16), (ox, oy + 12)]
            right = [(ox + 8, oy + 8), (ox + 16, oy + 4), (ox + 16, oy + 12), (ox + 8, oy + 16)]
            poly(big, top, E4)
            poly(big, left, E2)
            poly(big, right, W2)
    return big.crop((16, 24, 32, 48))


sprite("tile_cube", tile_cube(), "T3 loggia: tumbling-blocks tiles (K2, K3)")


def tile_terrazzo():
    im = new(16, 16, N3)
    speckle(im, (0, 0, 15, 15), [N2, N4], 0.12, 11)
    return im


sprite("tile_terrazzo", tile_terrazzo(), "stairs and landings: terrazzo (K6)")


def tile_turf():
    im = new(16, 16, V3)
    speckle(im, (0, 0, 15, 15), [V2, V4], 0.18, 13)
    return im


sprite("tile_turf", tile_turf(), "T1 courtyard: artificial turf (K12)")


def tile_grass():
    im = new(16, 16, V2)
    speckle(im, (0, 0, 15, 15), [V1, V3], 0.25, 17)
    return im


sprite("tile_grass", tile_grass(), "courtyard ground seen from above")


def flat(c, w=16, h=16, edge=None):
    im = new(w, h, c)
    if edge:
        R(im, 0, 0, w - 1, 0, edge)
    return im


sprite("tile_wallshade", flat(N3, 16, 3), "ambient shade along the wall foot")


def tile_granite_band():
    """Black granite band across the floor where a corridor meets the T1 lobby (k_0172), 4 px wide."""
    im = new(4, 16, DS)
    speckle(im, (0, 0, 3, 15), [N1, OUT], 0.15, 29)
    return im


sprite("tile_granite_band", tile_granite_band(), "T1: black granite band at the corridor mouths (k_0172)")


def tile_grass_shadow():
    im = new(16, 16, V1)
    speckle(im, (0, 0, 15, 15), [V2], 0.15, 19)
    return im


sprite("tile_grass_shadow", tile_grass_shadow(), "the building's shadow on the courtyard")


def tile_path():
    im = new(16, 16, N3)
    speckle(im, (0, 0, 15, 15), [N2, N4], 0.1, 23)
    R(im, 0, 0, 15, 0, N2)
    return im


sprite("tile_path", tile_path(), "courtyard paving")


def tree_shadow(r=26):
    im = new(2 * r + 8, r + 10)
    ellipse(im, 0, 0, 2 * r + 7, r + 9, V1)
    return im


sprite("tree_shadow_a", tree_shadow(26))
sprite("tree_shadow_b", tree_shadow(18))


def tile_void():
    im = new(16, 16, DS)
    R(im, 0, 15, 15, 15, OUT)
    return im


sprite("tile_void", tile_void(), "beyond the north wall (roofs/ceiling void)")


# ================================================================= walls (cap 8 + face 56 = 64 tall)
WALL_H = 64


def wall_base(w, face=N4, shade=N3, cap=N3):
    im = new(w, WALL_H, face)
    R(im, 0, 0, w - 1, 1, N4)          # cap top light
    R(im, 0, 2, w - 1, 7, cap)         # cap
    R(im, 0, 7, w - 1, 7, N2)          # cap edge
    R(im, 0, 8, w - 1, 11, shade)      # soffit/beam shadow under the ceiling
    R(im, 0, 60, w - 1, 61, N3)        # skirting
    R(im, 0, 62, w - 1, 63, N2)
    return im


def clerestory(im, x0, x1, y=11):
    """High window band (K1, K4): dark glass in white frames, a sheen."""
    R(im, x0, y, x1, y + 8, N3)
    for sx in range(x0 + 1, x1, 16):
        R(im, sx, y + 1, min(sx + 13, x1 - 1), y + 7, C1)
        R(im, sx + 1, y + 2, sx + 3, y + 2, C3)
        px(im, sx + 1, y + 3, C2)
        R(im, sx, y + 7, min(sx + 13, x1 - 1), y + 7, DS)


def door_glass(im, x, y_bottom=59):
    """Aluminium double glass door 32 x 40 (K4)."""
    y0 = y_bottom - 37
    R(im, x, y0, x + 31, y_bottom, N2)
    R(im, x + 1, y0 + 1, x + 30, y_bottom, N3)
    for dx in (2, 17):
        R(im, x + dx, y0 + 2, x + dx + 12, y_bottom - 1, C1)
        R(im, x + dx + 1, y0 + 3, x + dx + 3, y0 + 3, C3)
        R(im, x + dx + 1, y0 + 4, x + dx + 1, y0 + 9, C2)
        R(im, x + dx, y0 + 20, x + dx + 12, y0 + 20, N3)   # mid rail
    R(im, x + 15, y0 + 1, x + 16, y_bottom, N2)
    R(im, x + 13, y0 + 22, x + 14, y0 + 23, N1)          # handles
    R(im, x + 17, y0 + 22, x + 18, y0 + 23, N1)
    R(im, x - 1, y0 - 1, x + 32, y0 - 1, OUT)
    R(im, x - 1, y0 - 1, x - 1, y_bottom, OUT)
    R(im, x + 32, y0 - 1, x + 32, y_bottom, OUT)


def room_sign(im, x, y, label, classroom=True):
    """Navy plate for a classroom (K4); grey plate for any other room (a game convention, so classrooms read)."""
    w = 4 * len(label) + 3
    R(im, x, y, x + w - 1, y + 8, OUT)
    R(im, x + 1, y + 1, x + w - 2, y + 7, B1 if classroom else N1)
    text(im, x + 2, y + 2, label, N4)
    return w


def pinboard(im, x, y):
    R(im, x, y, x + 13, y + 17, OUT)
    R(im, x + 1, y + 1, x + 12, y + 16, N4)
    R(im, x + 2, y + 2, x + 11, y + 15, C1)
    R(im, x + 3, y + 4, x + 6, y + 7, N4)
    R(im, x + 8, y + 9, x + 10, y + 12, W3)
    px(im, x + 4, y + 4, W2)   # pin: flag cloth colours are for flags only


def bay(label, classroom=True, w=128):
    """One room bay (128 wide unless a room is wider): wall, clerestory, door, sign, pilasters (K4). A classroom also
    gets the navy notice board beside its door; another room gets a grey plate and no board (a game convention)."""
    im = wall_base(w)
    clerestory(im, 2, w - 3)
    door_glass(im, 24)
    room_sign(im, 58, 11, label, classroom)   # the plate sits right of the door head, in the high-window band (K4)
    if classroom:
        pinboard(im, 66, 30)
    R(im, 0, 8, 1, 61, N3)      # pilasters at the bay joints
    R(im, w - 2, 8, w - 1, 61, N3)
    R(im, 104, 38, 105, 41, N2)   # light switch
    return im


def wall_service(label, t1=False, w=64):
    """A short wall with the dark single door and grey plate of a room that is not a classroom (WC, Kho): a door only,
    the room is not drawn (owner, chat 2026-12-04)."""
    im = wall_base(w)
    if t1:
        R(im, 0, 56, w - 1, 59, C2)
        R(im, 0, 60, w - 1, 61, C1)
    else:
        clerestory(im, 2, w - 3)
    x0, y0 = 12, 22
    R(im, x0 - 1, y0 - 1, x0 + 16, 59, N2)
    R(im, x0, y0, x0 + 15, 59, DS)
    R(im, x0 + 2, y0 + 2, x0 + 13, y0 + 12, OUT)
    R(im, x0 + 12, y0 + 18, x0 + 13, y0 + 19, N3)
    room_sign(im, 34, 28, label, classroom=False)
    R(im, 0, 8, 1, 59, N3)
    R(im, w - 2, 8, w - 1, 59, N3)
    return im


def wall_lobby_upper(label, cyan):
    """T2/T3 lobby north face: the wall of room C?06 behind the atrium (myuit, owner's choice, chat 2026-12-04), drawn
    symmetric about the entrance axis: the left half mirrored, two glass doors, the plate on the axis. T3 keeps its
    sky-blue loggia wall with round windows (K2, K5); T2 its plain white wall with the high window band."""
    half = wall_base(160, face=C3, shade=C2, cap=N3) if cyan else wall_base(160)
    if cyan:
        R(half, 0, 60, 159, 61, C2)
        R(half, 0, 62, 159, 63, C1)
        for cx in (16, 112):
            ellipse(half, cx - 9, 22, cx + 9, 40, N4)
            ellipse(half, cx - 7, 24, cx + 7, 38, C1)
            R(half, cx - 4, 26, cx - 2, 26, C3)
            px(half, cx - 5, 27, C3)
        for vx in (40, 88, 136):   # V-columns
            R(half, vx - 1, 8, vx + 1, 61, C2)
    else:
        for sx in range(2, 160, 16):   # high window band, 16 px panes from the corner
            R(half, sx - 1, 11, sx + 12, 19, N3)
            R(half, sx, 12, sx + 11, 18, C1)
            R(half, sx + 1, 13, sx + 3, 13, C3)
            R(half, sx, 18, sx + 11, 18, DS)
        pinboard(half, 114, 30)
    door_glass(half, 48)
    R(half, 0, 8, 1, 61, N3)
    im = new(320, WALL_H)
    im.alpha_composite(half, (0, 0))
    im.alpha_composite(ImageOps.mirror(half), (160, 0))
    room_sign(im, 150, 11 if not cyan else 12, label, classroom=is_class(label))
    return im


def wall_plain(w=128):
    im = wall_base(w)
    clerestory(im, 2, w - 3)
    return im


def bay_t1(label=None, classroom=True, w=128):
    """A T1 room bay (360 photos "Hành lang tầng 1 tòa nhà C"): white wall, small dark windows set high, a white
    louvred double door for a classroom or a dark single door for another room, the navy room plate, a blue base
    strip. label None: a plain stretch of wall with windows only."""
    im = wall_base(w)
    R(im, 0, 56, w - 1, 59, C2)                       # blue base strip
    R(im, 0, 60, w - 1, 61, C1)
    for wx in ((60, 84) + tuple(range(104, w - 20, 28)) if label else tuple(range(12, w - 20, 28))):
        R(im, wx, 14, wx + 15, 21, N2)                # small high window: frame, dark glass, a sheen
        R(im, wx + 1, 15, wx + 14, 20, DS)
        R(im, wx + 2, 16, wx + 4, 16, C1)
    if label and classroom:
        x0, y0 = 22, 22                               # white louvred double door
        R(im, x0 - 1, y0 - 1, x0 + 28, 59, N2)
        R(im, x0, y0, x0 + 27, 59, N4)
        R(im, x0 + 13, y0, x0 + 14, 59, N3)
        for dx in (2, 16):
            R(im, x0 + dx, y0 + 2, x0 + dx + 9, y0 + 9, C1)    # small glass panel
            R(im, x0 + dx + 1, y0 + 3, x0 + dx + 2, y0 + 3, C3)
            for ly in range(y0 + 12, 58, 2):                   # louvres
                R(im, x0 + dx, ly, x0 + dx + 9, ly, N3)
        R(im, x0 + 11, y0 + 18, x0 + 12, y0 + 19, N1)
        R(im, x0 + 15, y0 + 18, x0 + 16, y0 + 19, N1)
    elif label:
        x0, y0 = 28, 22                               # dark single door
        R(im, x0 - 1, y0 - 1, x0 + 16, 59, N2)
        R(im, x0, y0, x0 + 15, 59, DS)
        R(im, x0 + 2, y0 + 2, x0 + 13, y0 + 12, OUT)
        R(im, x0 + 12, y0 + 18, x0 + 13, y0 + 19, N3)
    if label:
        room_sign(im, 54, 28, label, classroom)
    R(im, 0, 8, 1, 59, N3)                            # pilasters at the bay joints
    R(im, w - 2, 8, w - 1, 59, N3)
    return im


def wall_breeze(w=32):
    """Red breeze-block screen (K5)."""
    im = wall_base(w, face=W2, shade=W1, cap=N3)
    for y in range(12, 58, 6):
        for x in range(1, w - 1, 6):
            R(im, x + 1, y + 1, x + 3, y + 3, DS)
            px(im, x + 1, y + 1, W1)
    return im


def wall_louvre(w=32):
    """Stair tower concrete louvres (K6)."""
    im = wall_base(w)
    for y in range(12, 58, 5):
        R(im, 2, y, w - 3, y + 1, DS)
        R(im, 2, y + 2, w - 3, y + 2, N3)
    R(im, 0, 8, 1, 61, N3)
    R(im, w - 2, 8, w - 1, 61, N3)
    return im


def stone_face(im, x0, x1, y0, y1, seed):
    """Cream stone cladding: lit left half, shaded right half, a few faint veins (K16, k_0176)."""
    mid = (x0 + x1) // 2
    R(im, x0, y0, mid, y1, N4)
    R(im, mid + 1, y0, x1, y1, N3)
    rnd = random.Random(seed)
    for _ in range((y1 - y0) // 9):
        x, y = rnd.randint(x0 + 1, x1 - 3), rnd.randint(y0 + 2, y1 - 4)
        for i in range(3):
            px(im, x + i, y + i, N3 if x + i <= mid else N2)


def wall_lobby_front(w=320):
    """T1 lobby north face (K16, k_0176, k_0186): an open colonnade. Cyan walls either side (the CLC door on the west
    one, where the game puts it); two cream stone pillars frame a wide opening onto daylight, cypresses, the green
    site fence and the paving outside; two slim cyan columns stand in the opening either side of the torii, which is
    a separate prop inside the lobby (owner)."""
    im = wall_base(w, face=C3, shade=C2, cap=N3)
    R(im, 0, 60, w - 1, 61, C2)
    R(im, 0, 62, w - 1, 63, C1)
    door_glass(im, 24)                                # CLC door: position not verified (CAMPUS_REFERENCE.md)
    room_sign(im, 58, 11, "CLC")
    pinboard(im, 60, 30)
    # the opening between the big stone pillars, x 98-221 (360 photo "Sảnh tòa nhà C"): open daylight, a lawn with a
    # few pines and the tree line beyond, two small orange signs on the grass
    ox0, ox1 = 98, 221
    R(im, ox0, 12, ox1, 63, N4)                       # daylight
    rnd = random.Random(37)
    for tx in range(ox0 - 4, ox1 + 6, 7):             # the tree line far away
        r = 4 + rnd.randint(0, 3)
        ellipse(im, tx - r, 30 - r, tx + r, 34, V2)
        ellipse(im, tx - r + 1, 30 - r, tx + 1, 31, V3)
    R(im, ox0, 34, ox1, 51, V3)                       # lawn
    speckle(im, (ox0, 34, ox1, 51), [V4, V2], 0.12, 38)
    R(im, ox0, 34, ox1, 34, V2)
    for tx in (103, 114, 205, 216):                   # pines on the lawn, either side of the torii
        top = 16 + rnd.randint(0, 6)
        poly(im, [(tx, top), (tx + 5, 47), (tx - 5, 47)], V1)
        poly(im, [(tx, top + 2), (tx + 1, 40), (tx - 4, 45)], V2)
        R(im, tx, 48, tx, 50, E1)
    for sx in (124, 199):                             # small orange signs on the grass (no text: unknown)
        R(im, sx, 41, sx + 4, 44, W3)
        R(im, sx, 44, sx + 4, 44, W2)
        R(im, sx + 2, 45, sx + 2, 49, N1)
    R(im, ox0, 52, ox1, 63, N3)                       # the paving just outside
    for py in (56, 60):
        R(im, ox0, py, ox1, py, N2)
    R(im, ox0, 8, ox1, 12, C3)                        # lintel beam
    R(im, ox0, 12, ox1, 12, C2)
    R(im, ox0, 13, ox1, 13, N3)                       # its shadow on the light
    for cx0 in (106, 209):                            # slim stone columns
        R(im, cx0, 13, cx0 + 2, 63, N4)
        R(im, cx0 + 3, 13, cx0 + 4, 63, N3)
        R(im, cx0, 55, cx0 + 4, 63, N2)
    for cx0 in (120, 194):                            # slim cyan columns at the torii
        R(im, cx0, 13, cx0 + 2, 63, C3)
        R(im, cx0 + 3, 13, cx0 + 5, 63, C2)
        R(im, cx0, 59, cx0 + 5, 63, C1)
    for sx0 in (78, 222):                             # big stone pillars on the lobby's column lines
        stone_face(im, sx0 + 1, sx0 + 18, 8, 51, sx0)
        speckle(im, (sx0 + 1, 8, sx0 + 18, 51), [N3], 0.06, sx0 + 1)
        R(im, sx0, 8, sx0, 63, N2)
        R(im, sx0 + 19, 8, sx0 + 19, 63, N2)
        R(im, sx0 + 1, 52, sx0 + 18, 52, N4)
        R(im, sx0 + 1, 53, sx0 + 9, 63, N3)
        R(im, sx0 + 10, 53, sx0 + 18, 63, N2)
    # east cyan wall: a stainless steel trough sink on legs (360 photo "Sảnh tòa nhà C")
    R(im, 258, 30, 297, 31, N2)                       # splash rail and taps
    for tx in (266, 278, 290):
        R(im, tx, 32, tx, 35, N1)
        px(im, tx + 1, 35, N1)
    R(im, 256, 36, 299, 43, N3)                       # trough
    R(im, 256, 36, 299, 36, N4)
    R(im, 258, 38, 297, 40, N2)
    R(im, 256, 43, 299, 44, N1)
    for lx in (258, 296):                             # legs
        R(im, lx, 45, lx + 1, 59, N2)
    R(im, 258, 52, 297, 52, N2)                       # bottom rail
    return im


def south_bay(label=None, w=128, classroom=True):
    """A room wall on the south side of a corridor: the camera sees only its top. Door slot and room plate drawn on
    the wall top so the room reads from above (a game convention)."""
    im = new(w, 16, N3)
    speckle(im, (0, 0, w - 1, 15), [N2, N4], 0.05, w + (len(label) if label else 0))
    R(im, 0, 0, w - 1, 1, N4)
    R(im, 0, 14, w - 1, 15, N2)
    if label:
        R(im, 24, 2, 55, 13, N2)
        R(im, 26, 6, 53, 9, C1)
        R(im, 26, 6, 53, 6, C3)
        R(im, 39, 5, 40, 10, N2)
        room_sign(im, 62, 4, label, classroom)
    R(im, 0, 0, 0, 15, N2)
    return im


# Room order (owner, chat 2026-12-04): as on the myuit map (myuit.vercel.app, its Tòa C room grid), matched to the
# game frame by what stands next to stair A, not by compass. Each row is listed from the lobby outward, as
# (number, width): the long rows east of the lobby run C?03-C?15 (odd, south) and C?06/C?08-C?18 (even, north);
# C?06 spans the bay over the lobby, so on T2/T3 it is the lobby's north wall; the wing west of the lobby holds
# C?01 and a WC (south), C?02/C?04 (north); the east end holds a WC (north) and a store room "Kho" (south) by stair
# tower B. The game keeps its frame (six 128 px bays a row), so widths follow myuit's columns only roughly.
# Classrooms: the owner's list (chat 2026-12-03); any other number is a room that is not a classroom. WC and Kho are
# doors only. None = a wall with no room.
CLASSROOMS = {"T1": {104, 106, 109, 111},
              "T2": {201, 202, 205, 206, 207, 208, 209, 210, 211, 212, 213, 214, 216, 218},
              "T3": {301, 302, 305, 306, 307, 308, 309, 310, 311, 312, 313, 314, 315, 316, 318}}
NORTH = {"T3": [(f"C{n}", 128) for n in range(308, 319, 2)], "T2": [(f"C{n}", 128) for n in range(208, 219, 2)],
         "T1": [("C104", 256), ("C106", 128), ("C108", 128), ("C110", 256)]}
SOUTH = {"T3": [(f"C{n}", 112) for n in range(303, 314, 2)] + [("C315", 96)],
         "T2": [(f"C{n}", 128) for n in range(203, 214, 2)], "T1": [(f"C{n}", 128) for n in range(103, 114, 2)]}
LOBBY_NORTH = {"T3": "C306", "T2": "C206"}
# The wing's rows start east of stair tower C (x 0-128, the two bays without a room; owner, chat 2026-12-05).
WING_NORTH = {"T3": [("C302", 128), ("C304", 128)], "T2": [("C202", 128), ("C204", 128)],
              "T1": [("C102", 256)]}      # west to east
WING_SOUTH = {f: [("WC", 128), (f"C{f[1]}01", 128)] for f in ("T3", "T2", "T1")}


def is_class(lab):
    return lab[1:].isdigit() and int(lab[1:]) in CLASSROOMS["T" + lab[1]]


def kind(lab):
    return "classroom" if is_class(lab) else "not a classroom"


for f in ("T3", "T2", "T1"):
    for lab, w in NORTH[f] + [r for r in WING_NORTH[f] if r[0]]:
        drawn = bay_t1(lab, is_class(lab), w) if f == "T1" else bay(lab, is_class(lab), w)
        sprite(f"wall_bay_{lab}", drawn, kind(lab))
    for lab, w in SOUTH[f] + [r for r in WING_SOUTH[f] if r[0]]:
        sprite(f"wall_south_{lab}" + ("" if w == 128 else f"_{w}"), south_bay(lab, w, classroom=is_class(lab)),
               "south row, " + kind(lab))
for f, lab in LOBBY_NORTH.items():
    sprite(f"wall_lobby_{lab}", wall_lobby_upper(lab, cyan=f == "T3"), "lobby north face, room behind the atrium")
sprite("wall_wc", wall_service("WC"), "WC door by stair tower B (myuit)")
sprite("wall_wc_t1", wall_service("WC", t1=True), "T1 WC door by stair tower B (myuit)")
sprite("wall_south_Kho_96", south_bay("Kho", 96, classroom=False), "store room door by stair tower B (myuit)")
sprite("wall_plain", wall_plain(128))
sprite("wall_plain_t1", bay_t1(None), "T1 wall without a door: high windows, blue base strip (360 photos)")
sprite("wall_breeze", wall_breeze(32))
sprite("wall_louvre", wall_louvre(32))
sprite("wall_lobby_front", wall_lobby_front(), "T1 lobby north face: open colonnade, cyan walls, CLC door (K16, k_0176)")


# ================================================================= props (origin = bottom centre in layout)
def column(face_l, face_r, cap, h=72, w=16):
    im = new(w, h)
    R(im, 1, 4, w // 2, h - 3, face_l)
    R(im, w // 2 + 1, 4, w - 2, h - 3, face_r)
    R(im, 1, 1, w - 2, 4, cap)
    R(im, 1, h - 4, w - 2, h - 2, face_r)
    return outline(im)


sprite("column_cyan", column(C3, C2, N4), "cyan square column (K1, K2)")


def column_stone():
    """T1 lobby: square column clad in speckled light granite (K16, 360 photos), about 0.8 m wide: a capital, the
    shaft, a tall plinth with a moulding."""
    im = new(16, 72)
    R(im, 1, 1, 14, 3, N4)                  # capital
    R(im, 1, 4, 14, 4, N3)
    stone_face(im, 2, 13, 5, 54, 5)         # shaft
    speckle(im, (2, 5, 7, 54), [N3], 0.07, 41)
    speckle(im, (8, 5, 13, 54), [N2, N4], 0.06, 43)
    R(im, 1, 55, 14, 55, N4)                # plinth ledge
    R(im, 1, 56, 7, 70, N3)
    R(im, 8, 56, 14, 70, N2)
    speckle(im, (1, 57, 14, 70), [N1, N4], 0.06, 47)
    R(im, 1, 56, 14, 56, N2)
    R(im, 1, 59, 14, 59, N4)                # the plinth's moulding
    R(im, 1, 60, 14, 60, N2)
    return outline(im)


sprite("column_stone", column_stone(), "T1 lobby: stone-clad column with a plinth (K16, k_0176)")


def parapet(w=128, cap=N2, face=N4):
    """Gallery parapet seen from the corridor side: granite cap, then the face over the courtyard (K4)."""
    im = new(w, 20, face)
    R(im, 0, 0, w - 1, 5, cap)
    speckle(im, (0, 0, w - 1, 5), [N1, N3], 0.2, w)
    R(im, 0, 6, w - 1, 6, N3)
    R(im, 0, 7, w - 1, 17, face)
    R(im, 0, 16, w - 1, 17, N3)
    for sx in range(0, w, 7):            # damp stains under the cap
        px(im, sx, 8, N3)
    R(im, 0, 18, w - 1, 19, DS)          # shadow line on the plate below
    return im


sprite("parapet", parapet(), "gallery parapet: grey cap, white face")


def planter():
    """White bowl pot with a leafy plant (K4)."""
    im = new(16, 26)
    R(im, 3, 17, 12, 24, N4)
    R(im, 9, 17, 12, 24, N3)
    R(im, 2, 16, 13, 17, N4)
    for (cx, cy, r, c) in ((8, 9, 7, V2), (5, 7, 4, V3), (11, 10, 4, V1), (7, 4, 3, V4), (9, 12, 3, V3)):
        ellipse(im, cx - r, cy - r, cx + r, cy + r, c)
    px(im, 5, 5, V4)
    return outline(im)


sprite("planter", planter())


def bench_blue(w=36):
    im = new(w, 14)
    R(im, 1, 1, w - 2, 5, B2)
    R(im, 1, 1, w - 2, 1, B3)
    R(im, 1, 6, w - 2, 7, B1)
    for lx in (3, w - 6):
        R(im, lx, 8, lx + 2, 12, W3)
    return outline(im)


sprite("bench_blue", bench_blue(), "blue bench, yellow legs (K1, K4)")


def study_set():
    """Loggia study table: blue top, yellow A-legs, two benches (K2)."""
    im = new(52, 34)
    R(im, 4, 9, 47, 17, B2)
    R(im, 4, 9, 47, 10, B3)
    R(im, 4, 17, 47, 19, B1)
    for lx in (8, 40):
        poly(im, [(lx, 20), (lx + 4, 20), (lx + 6, 27), (lx - 2, 27)], W3)
        R(im, lx, 23, lx + 4, 24, B1)
    R(im, 2, 2, 49, 5, B2)          # back bench
    R(im, 2, 2, 49, 2, B3)
    R(im, 2, 28, 49, 31, B2)        # front bench
    R(im, 2, 28, 49, 28, B3)
    for lx in (4, 46):
        R(im, lx, 6, lx + 1, 8, W3)
        R(im, lx, 32, lx + 1, 33, W3)
    return outline(im)


sprite("study_set", study_set())


def desk_long():
    """T1 lobby (360 photo "Sảnh tòa nhà C"): long canteen-style desk, about 2.4 m: orange wooden top, a bench fixed
    on each side, light steel frame. The lobby has rows of them side by side."""
    im = new(48, 24)
    R(im, 3, 1, 44, 3, E3)                  # far bench
    R(im, 3, 3, 44, 3, E2)
    for fx in (5, 42):                      # steel frame
        R(im, fx, 4, fx, 5, N3)
    R(im, 1, 6, 46, 13, E3)                 # table top, lit far edge, shaded near edge, a plank joint
    R(im, 1, 6, 46, 6, E4)
    R(im, 23, 7, 23, 13, E2)
    R(im, 1, 14, 46, 15, E2)
    for fx in (4, 42):
        R(im, fx, 16, fx + 1, 17, N2)
    R(im, 3, 18, 44, 20, E3)                # near bench
    R(im, 3, 18, 44, 18, E4)
    R(im, 3, 21, 44, 21, E2)
    for fx in (5, 41):
        R(im, fx, 22, fx + 1, 23, N2)
    return outline(im)


sprite("desk_long", desk_long(), "T1 lobby: long desk with fixed benches, orange top, steel frame (360 photos)")


def stair_gate_green(up=True):
    """Stair A on T1, reduced to a marker at the lobby's south edge (owner, chat 2026-12-04): two short cyan posts, the
    green mesh folding gate closed between them as one horizontal bar (owner's photo of the stair), a sliver of the
    granite threshold and two step nosings behind it, and a small plate with an arrow (no text). The same marker stands
    at every stair foot and head; the down marker shows the steps falling away and a down arrow."""
    w = 56
    im = new(w, 20)
    R(im, 4, 2, w - 5, 9, N3 if up else N2)     # behind the bar: two step nosings, then the threshold
    R(im, 4, 2, w - 5, 2, N2 if up else N1)
    R(im, 4, 5, w - 5, 5, N2 if up else N1)
    R(im, 4, 6, w - 5, 6, N4 if up else N3)
    R(im, 4, 8, w - 5, 9, DS)
    for x in range(5, w - 5, 4):            # the closed folding gate: green lattice between two rails
        for y in range(11, 17):
            px(im, x + (y % 4), y, V2)
            px(im, x + 3 - (y % 4), y, V3)
    R(im, 4, 10, w - 5, 10, V1)
    R(im, 4, 17, w - 5, 17, V1)
    R(im, 4, 18, w - 5, 19, N2)             # floor track
    for x in (0, w - 4):                    # short cyan posts with a light cap
        R(im, x, 3, x + 3, 19, C2)
        R(im, x, 3, x + 1, 19, C3)
        R(im, x, 2, x + 3, 3, N4)
    cx = w // 2                             # the plate: navy, a white arrow
    R(im, cx - 5, 0, cx + 4, 10, B1)
    R(im, cx - 4, 1, cx + 3, 9, B2)
    if up:
        for t, half in ((2, 0), (3, 1), (4, 2)):
            R(im, cx - 1 - half, t, cx + half, t, N4)
        R(im, cx - 1, 5, cx, 8, N4)
    else:
        for t, half in ((8, 0), (7, 1), (6, 2)):
            R(im, cx - 1 - half, t, cx + half, t, N4)
        R(im, cx - 1, 2, cx, 5, N4)
    return outline(im)


sprite("stair_gate_green", stair_gate_green(), "stair marker going up: closed green folding gate as one bar, up-arrow plate (owner)")
sprite("stair_gate_green_down", stair_gate_green(up=False), "stair marker going down: the same bar, steps falling away, down-arrow plate")


def tree_decor_orange():
    """T1 lobby (360 photos): small decorative tree with orange leaves in a white pot, next to a column."""
    im = new(24, 40)
    R(im, 6, 30, 17, 38, N4)                # pot
    R(im, 13, 30, 17, 38, N3)
    R(im, 5, 29, 18, 30, N4)
    R(im, 11, 18, 12, 29, E2)               # trunk
    for (cx, cy, r, c) in ((12, 13, 9, E3), (8, 10, 5, W2), (16, 12, 5, W2), (11, 6, 5, W3), (14, 16, 4, W3),
                           (7, 15, 4, W3), (12, 10, 3, E4)):
        ellipse(im, cx - r, cy - r, cx + r, cy + r, c)
    return outline(im)


sprite("tree_decor_orange", tree_decor_orange(), "T1 lobby: decorative tree with orange leaves (360 photos)")


def planter_palm():
    """White pot with an areca palm at the lobby edge by the fish pond (360 photo "Hồ cá tòa nhà C")."""
    im = new(28, 46)
    R(im, 7, 34, 20, 44, N4)                # pot
    R(im, 15, 34, 20, 44, N3)
    R(im, 6, 33, 21, 34, N4)
    for sx in (12, 14, 16):                 # stems
        R(im, sx, 16, sx, 33, E2 if sx == 14 else V1)
    for (ox, ang) in ((13, -160), (14, -125), (14, -95), (15, -60), (15, -20), (13, -140), (15, -40)):
        a = math.radians(ang)
        for t in range(0, 13):
            x = ox + t * math.cos(a)
            y = 16 + t * math.sin(a) + (t * t) / 20
            px(im, int(x), int(y), V2)
            px(im, int(x), int(y) + 1, V3 if t < 8 else V1)
    return outline(im, V1)


sprite("planter_palm", planter_palm(), "T1 lobby edge: white pot with an areca palm (360 photos)")


def bench_white(w=36):
    """T1 lobby: white bench with a backrest (K16, k_0186)."""
    im = new(w, 16)
    R(im, 1, 1, w - 2, 4, N4)               # backrest
    R(im, 1, 4, w - 2, 4, N3)
    for x in (3, w - 5):
        R(im, x, 5, x + 1, 7, N2)
    R(im, 1, 8, w - 2, 10, N4)              # seat
    R(im, 1, 11, w - 2, 11, N3)
    for x in (3, w - 5):
        R(im, x, 12, x + 1, 14, N2)
    return outline(im)


sprite("bench_white", bench_white(), "T1 lobby: white bench with a backrest (K16)")


def stair_flight(w=56, h=104, down=True):
    """A straight flight in plan, drawn clean (owner, chat 2026-12-05): even terrazzo treads with a nosing line and a
    riser shade every 8 px, a steel stringer and a wooden handrail on both sides (K6). Going up the treads stay light;
    going down the far third steps one tone darker each band, into the floor below."""
    im = new(w, h, N4)
    step = 8
    n = h // step
    for i in range(n):
        y = i * step
        tone = N4
        if down and i >= n - n // 3:
            tone = N3 if i < n - 2 else N2
        R(im, 0, y, w - 1, y + step - 3, tone)
        R(im, 0, y + step - 2, w - 1, y + step - 2, N2)     # nosing shadow
        R(im, 0, y + step - 1, w - 1, y + step - 1, N3)     # riser
    for x0 in (0, w - 5):                                    # stringer, balusters, wooden rail, both sides
        R(im, x0, 0, x0 + 4, h - 1, N3)
        R(im, x0, 0, x0, h - 1, N2)
        R(im, x0 + 4, 0, x0 + 4, h - 1, N2)
        for y in range(2, h, 6):
            R(im, x0 + 1, y, x0 + 1, y + 2, N1)
        R(im, x0 + 2, 0, x0 + 3, h - 1, E2)
        R(im, x0 + 2, 0, x0 + 2, h - 1, E3)
    return im


def stair_b_up(w=56):
    """A flight going up along a tower wall; its head a plain landing band in the shade of the floor above."""
    im = stair_flight(w=w, h=104, down=False)
    R(im, 5, 0, w - 6, 5, N3)
    R(im, 5, 6, w - 6, 6, N2)
    return im


def stair_b_down(w=56):
    """A flight going down along a tower wall from its foot at the marker; the far steps sink a tone into the floor
    below, ending in a soft shade band (no black block)."""
    im = stair_flight(w=w, h=104, down=True).transpose(Image.FLIP_TOP_BOTTOM)
    R(im, 5, 0, w - 6, 7, N2)
    R(im, 5, 8, w - 6, 8, N1)
    return im


def stair_a_t1(w=56, h=24):
    """Stair A on T1 (owner, chat 2026-12-05: the stair must be seen from the entrance): a short flight beside the
    main entrance rising south into the shaft, its head a landing band at the south wall; compact, since the full
    flight was too big (chat 2026-12-04) and the 40 px one still took too much of the lobby floor (chat 2026-12-08).
    The green marker bar stands at its foot."""
    im = stair_flight(w=w, h=h, down=False).transpose(Image.FLIP_TOP_BOTTOM)
    R(im, 5, h - 6, w - 6, h - 1, N3)
    R(im, 5, h - 7, w - 6, h - 7, N2)
    return im


sprite("stair_b_up", stair_b_up(), "stair tower: flight going up along the end wall")
sprite("stair_b_down", stair_b_down(), "stair tower: flight going down along the end wall")
sprite("stair_b_up_narrow", stair_b_up(52), "tower B on T2: the flight up beside the flight down")
sprite("stair_b_down_narrow", stair_b_down(52), "tower B on T2: the flight down beside the flight up")
sprite("stair_a_t1", stair_a_t1(), "T1 stair A: a short flight beside the main entrance (owner)")


def tile_stair_rail_v():
    """The low plinth on the open side of a tower flight, under its handrail (replaces a dark low wall)."""
    im = new(6, 16, N3)
    R(im, 0, 0, 0, 15, N2)
    R(im, 1, 0, 1, 15, N4)
    return im


sprite("tile_stair_rail_v", tile_stair_rail_v(), "stair tower: low plinth beside a flight")


def stair_plate(label):
    """Navy plate naming a stair, with a small up-and-down arrow, on the wall above the flight (a game convention)."""
    w = 4 * len(label) + 3 + 8
    im = new(w, 9)
    R(im, 0, 0, w - 1, 8, OUT)
    R(im, 1, 1, w - 2, 7, B1)
    text(im, 2, 2, label, N4)
    ax = w - 6                                       # arrow: up head, stem, down head
    px(im, ax + 1, 1, N4)
    R(im, ax, 2, ax + 2, 2, N4)
    R(im, ax + 1, 3, ax + 1, 5, N4)
    R(im, ax, 6, ax + 2, 6, N4)
    px(im, ax + 1, 7, N4)
    return im


for _lab in ("A", "B", "C"):
    sprite(f"plate_thang_{_lab.lower()}", stair_plate(f"THANG {_lab}"), f"plate of stair {_lab}")


def door_mat(w=48, h=12):
    """A dark mat just inside a way out, a light chevron pointing out (south): the door reads from across the hall."""
    im = new(w, h, DS)
    R(im, 0, 0, w - 1, 0, OUT)
    R(im, 0, h - 1, w - 1, h - 1, OUT)
    R(im, 0, 0, 0, h - 1, OUT)
    R(im, w - 1, 0, w - 1, h - 1, OUT)
    R(im, 2, 2, w - 3, h - 3, N1)
    R(im, 3, 3, w - 4, h - 4, DS)
    cx = w // 2
    for k, y in enumerate(range(4, 8)):
        R(im, cx - 4 + k, y, cx - 3 + k, y, N4)
        R(im, cx + 2 - k, y, cx + 3 - k, y, N4)
    return im


sprite("entrance_mat", door_mat(), "mat inside a way out, chevron pointing out")


def south_opening(w, open_=True):
    """A doorway through the south wall, seen on the wall top: cyan jambs, a granite threshold and the paving
    outside; open_=False shows a closed, locked steel folding gate across it (tower B, K8, K13)."""
    im = new(w, 16, N3)
    R(im, 0, 0, w - 1, 1, N2)                         # threshold
    if open_:
        R(im, 0, 2, w - 1, 15, N3)                    # paving outside, joints
        for y in (6, 11):
            R(im, 0, y, w - 1, y, N2)
        for x in range(8, w, 16):
            R(im, x, 2, x, 15, N2)
        R(im, 0, 2, w - 1, 3, N1)                     # the shade under the lintel
    else:
        R(im, 0, 2, w - 1, 15, DS)
        for x in range(4, w - 4, 4):                  # closed lattice
            for y in range(3, 14):
                if (y // 4 + x // 4) % 2 == 0:
                    px(im, x + (y % 4), y, N2)
                    px(im, x + 3 - (y % 4), y, N1)
        R(im, 4, 3, w - 5, 3, N2)
        R(im, 4, 13, w - 5, 13, N2)
        cx = w // 2                                   # padlock
        R(im, cx - 2, 7, cx + 1, 10, W3)
        R(im, cx - 1, 5, cx, 6, N2)
    for x0 in (0, w - 4):                             # cyan jambs
        R(im, x0, 0, x0 + 3, 15, C2)
        R(im, x0, 0, x0 + 1, 15, C3)
    return im


sprite("south_entrance", south_opening(64), "T1 lobby: the main entrance in the south wall (owner, chat 2026-12-05)")
sprite("south_street_door", south_opening(48), "tower C on T1: the door to the street, open (owner)")
sprite("south_street_gate_locked", south_opening(48, open_=False), "tower B on T1: the street gate, closed and locked (K8, K13)")


def bunting(w=128):
    """Flag string (owner's photo, K11): small rectangular national flags (owner: national flags only), in the approved
    flag-cloth colours."""
    im = new(w, 9)
    sag = lambda x: 1 + int(2 * math.sin(math.pi * x / (w - 1)))
    for x in range(w):
        px(im, x, sag(x), N1)
    for x in range(2, w - 8, 10):
        y = sag(x + 3)
        R(im, x, y + 1, x + 6, y + 5, FLAG_R)
        R(im, x + 6, y + 1, x + 6, y + 5, FLAG_RS)
        px(im, x + 3, y + 2, FLAG_Y)                  # five-point star reduced to 6 px
        R(im, x + 2, y + 3, x + 4, y + 3, FLAG_Y)
        px(im, x + 2, y + 4, FLAG_Y); px(im, x + 4, y + 4, FLAG_Y)
    return im


sprite("bunting", bunting(), "flag string: national flags only (owner)")


def torii_gate():
    """Red torii-style gate (owner's photo K16): red posts on grey bases, a top beam under a dark cap with upturned
    ends, a lower beam, two round red lanterns. Permanent, in the T1 lobby entrance under the flags (owner)."""
    im = new(60, 64)
    R(im, 3, 3, 56, 5, DS)                  # dark cap, ends turned up
    R(im, 3, 3, 56, 3, N1)
    R(im, 0, 1, 3, 3, DS)
    R(im, 56, 1, 59, 3, DS)
    px(im, 0, 0, DS)
    px(im, 59, 0, DS)
    R(im, 4, 6, 55, 9, W2)                  # top beam
    R(im, 4, 6, 55, 6, W3)
    R(im, 4, 9, 55, 9, W1)
    R(im, 28, 10, 31, 17, W2)               # centre strut
    R(im, 31, 10, 31, 17, W1)
    for x0 in (12, 43):                     # posts on stone bases
        R(im, x0, 10, x0 + 4, 57, W2)
        R(im, x0, 10, x0, 57, W3)
        R(im, x0 + 4, 10, x0 + 4, 57, W1)
        R(im, x0 - 2, 56, x0 + 6, 62, N3)
        R(im, x0 - 2, 56, x0 + 6, 56, N4)
        R(im, x0 + 3, 57, x0 + 6, 62, N2)
    R(im, 6, 18, 53, 21, W2)                # lower beam, through the posts
    R(im, 6, 18, 53, 18, W3)
    R(im, 6, 21, 53, 21, W1)
    for cx in (23, 36):                     # round lanterns
        R(im, cx, 22, cx, 24, OUT)
        R(im, cx - 2, 25, cx + 2, 25, DS)
        ellipse(im, cx - 3, 26, cx + 3, 33, W2)
        R(im, cx - 2, 27, cx - 2, 30, W3)
        R(im, cx + 2, 28, cx + 2, 32, W1)
        R(im, cx - 2, 34, cx + 2, 34, DS)
        px(im, cx, 35, W3)
    return outline(im)


sprite("torii_gate", torii_gate(), "red torii-style gate: permanent, T1 lobby entrance under the flags (owner, K16)")


def lobby_flags(w=320, h=250):
    """Flag strings over the T1 lobby (K16, 360 photo "Sảnh tòa nhà C"): strings run across the hall, each sagging
    between the capitals of a pair of columns, with national flags (owner: national flags only) every 11 px. Drawn above everyone."""
    im = new(w, h)
    strings = [((88, 74), (232, 74), 6), ((88, 74), (232, 74), 16),               # two at the first columns
               ((88, 146), (232, 146), 10), ((88, 218), (232, 218), 10)]          # across the hall
    flags = []
    for (x0, y0), (x1, y1), sag in strings:
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2 + 2 * sag
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 2
        pts = []
        for i in range(n + 1):
            t = i / n
            pts.append((round((1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t * t * x1),
                        round((1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t * t * y1)))
        run = 0.0
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            px(im, bx, by, N1)
            run += math.hypot(bx - ax, by - ay)
            if run >= 11 and math.hypot(bx - x1, by - y1) > 6:
                flags.append((bx, by))
                run = 0.0
    for fx, fy in flags:                     # 7 x 5 flag, shaded edge, a small yellow star
        R(im, fx - 3, fy + 1, fx + 3, fy + 5, FLAG_R)
        R(im, fx + 3, fy + 1, fx + 3, fy + 5, FLAG_RS)
        px(im, fx, fy + 2, FLAG_Y)           # star: a point, the arms, two legs
        R(im, fx - 1, fy + 3, fx + 1, fy + 3, FLAG_Y)
        px(im, fx - 1, fy + 4, FLAG_Y)
        px(im, fx + 1, fy + 4, FLAG_Y)
    return im


sprite("lobby_flags", lobby_flags(), "T1 lobby flag strings, sagging between the columns: national flags only (owner)")


def atrium_rail(w=144):
    """Atrium gallery edge (owner's photo): black steel railing on a cyan slab edge."""
    im = new(w, 14)
    R(im, 0, 0, w - 1, 1, OUT)
    for x in range(0, w, 3):
        R(im, x, 2, x, 9, DS)
    R(im, 0, 10, w - 1, 10, OUT)
    R(im, 0, 11, w - 1, 11, C3)
    R(im, 0, 12, w - 1, 13, C2)
    return im


sprite("atrium_rail", atrium_rail(), "atrium edge: black railing on a cyan slab (comment photo)")


def atrium_view(depth, w=144, h=148):
    """Looking down the lobby atrium: depth 1 = from T2 onto the T1 lobby; depth 2 = from T3, the T2 gallery ring
    first, the lobby deeper and darker."""
    if depth == 1:
        im = new(w, h, N3)
        for k in range(0, max(w, h), 12):
            R(im, k, 0, k, h - 1, N2)
            R(im, 0, k, w - 1, k, N2)
        poly(im, [(30, 0), (90, 0), (60, h), (0, h)], N4)          # skylight sun on the lobby floor
        for (cx, cy) in ((10, 10), (w - 18, 10), (10, h - 18), (w - 18, h - 18)):
            R(im, cx, cy, cx + 7, cy + 7, N4); R(im, cx + 4, cy, cx + 7, cy + 7, N3)
            R(im, cx - 1, cy - 1, cx + 8, cy - 1, N2)
        speckle(im, (0, 0, w - 1, h - 1), [N2], 0.01, 41)
    else:
        im = new(w, h, N2)
        R(im, 0, 0, w - 1, h - 1, N2)
        r = 16
        for k in range(r, max(w, h), 10):
            R(im, k, r, k, h - r - 1, N1)
            R(im, r, k, w - r - 1, k, N1)
        poly(im, [(40, r), (90, r), (70, h - r), (20, h - r)], N3)
        R(im, 0, 0, w - 1, r - 1, N3)                             # T2 gallery ring floor
        R(im, 0, h - r, w - 1, h - 1, N3)
        R(im, 0, 0, r - 1, h - 1, N3)
        R(im, w - r, 0, w - 1, h - 1, N3)
        R(im, r - 3, r - 3, w - r + 2, r - 3, C2)                  # its slab edge and railing
        R(im, r - 3, h - r + 2, w - r + 2, h - r + 2, C2)
        R(im, r - 3, r - 3, r - 3, h - r + 2, C2)
        R(im, w - r + 2, r - 3, w - r + 2, h - r + 2, C2)
        R(im, r - 2, r - 2, w - r + 1, r - 2, OUT)
        R(im, r - 2, r - 2, r - 2, h - r + 1, OUT)
        for (cx, cy) in ((r - 6, r - 6), (w - r, r - 6), (r - 6, h - r), (w - r, h - r)):
            R(im, cx, cy, cx + 5, cy + 5, C2)
        for yy in (44, 74, 104):                                    # T2 flag strings, two floors down
            for x in range(r, w - r):
                px(im, x, yy + int(2 * math.sin(math.pi * (x - r) / (w - 2 * r))), N1)
            for i, x in enumerate(range(r + 2, w - r - 4, 6)):
                y = yy + 1 + int(2 * math.sin(math.pi * (x - r) / (w - 2 * r)))
                R(im, x, y, x + 3, y + 2, FLAG_R)
                px(im, x + 1, y + 1, FLAG_Y)
    return im


sprite("atrium_view_t2", atrium_view(1), "atrium from T2: the T1 lobby one floor down")
sprite("atrium_view_t3", atrium_view(2), "atrium from T3: T2 gallery ring and flag strings, lobby two floors down")


def pond_rockery():
    """T1 courtyard (owner's video 3:05-3:10): the fish pond, a long oval basin with a raised curb of grey stacked
    slate under a black granite top, blue tiled lining, and a rockery covered all over with ferns, shrubs and small
    trees; a row of terracotta and white pots along the rim."""
    W_, H_ = 160, 104
    im = new(W_, H_)
    top, bot = 54, 88                         # the rim ellipse in plan
    ellipse(im, 0, top + 6, W_ - 1, bot + 12, N2)         # the curb's front face, seen below the rim
    rnd = random.Random(81)
    for y in range(top + 20, bot + 12, 3):                # stacked slate courses
        for x in range(0, W_, 1):
            if im.getpixel((x, y))[3] and rnd.random() < 0.8:
                px(im, x, y, N1)
    for _ in range(120):
        x, y = rnd.randint(0, W_ - 1), rnd.randint(top + 16, bot + 11)
        if im.getpixel((x, y))[3]:
            px(im, x, y, N3)
    ellipse(im, 0, top, W_ - 1, bot, DS)                  # black granite top
    ellipse(im, 3, top + 2, W_ - 4, bot - 3, C1)          # blue tiled lining
    ellipse(im, 6, top + 4, W_ - 7, bot - 5, C2)          # water
    for (x, y) in ((20, 74), (128, 70), (110, 80), (36, 66)):
        R(im, x, y, x + 6, y, C3)
    # the rockery: a mound in the basin, left of centre, hidden under plants
    for (cx, cy, rx, ry, c) in ((64, 62, 42, 16, N1), (60, 48, 30, 22, DS), (70, 34, 18, 22, N1)):
        ellipse(im, cx - rx, cy - ry, cx + rx, cy + ry, c)
    for _ in range(70):                                   # dense greenery, darker low, lighter on top
        cy = rnd.uniform(10, 64)
        half = 16 + (cy - 10) * 0.55                      # the mound widens toward the water
        cx = 66 + rnd.uniform(-half, half)
        r = rnd.randint(4, 9)
        c = V1 if cy > 52 else (V2 if rnd.random() < 0.6 else V3)
        ellipse(im, cx - r, cy - r, cx + r, cy + r * 0.8, c)
    for _ in range(26):                                   # light leaf tips
        cy = rnd.uniform(10, 50)
        cx = 66 + rnd.uniform(-(12 + (cy - 10) * 0.5), 12 + (cy - 10) * 0.5)
        ellipse(im, cx - 2, cy - 2, cx + 2, cy + 1, V4 if rnd.random() < 0.5 else V3)
    for (fx, fy) in ((36, 60), (96, 58), (90, 46), (42, 44)):    # fern fronds hanging over the water
        for t in range(10):
            px(im, fx + (t if fx > 60 else -t), fy + t // 3, V3)
            px(im, fx + (t if fx > 60 else -t), fy + t // 3 + 1, V2)
    for (tx, ty, r) in ((60, 6, 9), (78, 12, 7)):        # small trees crowning the top
        ellipse(im, tx - r, ty - r + 2, tx + r, ty + r, V1)
        ellipse(im, tx - r + 2, ty - r + 2, tx + r - 3, ty + r - 3, V2)
        ellipse(im, tx - 3, ty - r + 3, tx + 1, ty - r + 6, V3)
    R(im, 98, 52, 99, 66, C3)                             # a trickle into the pond
    # pots along the front rim
    for k, x in enumerate(range(18, 146, 11)):
        y = bot - 2 + (0 if 30 < x < 130 else -3)
        pot = N4 if k % 3 == 2 else W2
        R(im, x, y - 4, x + 4, y, pot)
        R(im, x + 3, y - 4, x + 4, y, N3 if pot == N4 else W1)
        ellipse(im, x - 1, y - 9, x + 5, y - 4, V2 if k % 2 else V3)
        px(im, x + 2, y - 9, V4)
    return outline(im)


sprite("pond_rockery", pond_rockery(), "T1 courtyard: fish pond with a planted rockery, slate curb, pots (owner's video 3:05)")


def tile_granite_h():
    """T1: black granite strip flush with the floor between the corridor and the turf (owner's video 3:05-3:12)."""
    im = new(16, 6, DS)
    speckle(im, (0, 0, 15, 5), [N1, OUT], 0.25, 91)
    R(im, 0, 0, 15, 0, N1)
    return im


sprite("tile_granite_h", tile_granite_h(), "T1: flush black granite strip at the turf edge, along x (owner's video)")
sprite("tile_granite_v", tile_granite_h().rotate(90, expand=True), "T1: flush black granite strip at the turf edge, along y")


def tree_top(r=26, seed=1):
    """A courtyard tree seen from two floors up: canopy, light upper left."""
    im = new(2 * r + 8, 2 * r + 8)
    rnd = random.Random(seed)
    cx = cy = r + 3
    ellipse(im, cx - r + 4, cy - r + 6, cx + r + 4, cy + r + 4, V1)          # shadow side
    ellipse(im, cx - r, cy - r, cx + r, cy + r, V2)
    for _ in range(9):
        a = rnd.uniform(0, 2 * math.pi)
        d = rnd.uniform(0, r * 0.6)
        rr = rnd.randint(r // 4, r // 2)
        x, y = cx + d * math.cos(a), cy + d * math.sin(a)
        ellipse(im, x - rr, y - rr, x + rr, y + rr, V2 if rnd.random() < 0.5 else V3)
    for _ in range(6):
        x, y = cx - rnd.uniform(4, r * 0.6), cy - rnd.uniform(4, r * 0.6)
        rr = rnd.randint(3, r // 3)
        ellipse(im, x - rr, y - rr, x + rr, y + rr, V4)
    return outline(im, V1)


sprite("tree_top_a", tree_top(26, 3))
sprite("tree_top_b", tree_top(18, 7))


def palm(h=70):
    """Areca palm (cây cau) at ground level, 3/4 view (K9)."""
    im = new(44, h)
    cx = 22
    R(im, cx - 1, 14, cx + 1, h - 2, E2)
    for y in range(16, h - 2, 5):
        R(im, cx - 1, y, cx + 1, y, E1)
    for ang in (-150, -115, -70, -35, -95, -10, -170):
        a = math.radians(ang)
        for t in range(0, 20):
            x = cx + t * math.cos(a)
            y = 14 + t * math.sin(a) + (t * t) / 40
            px(im, int(x), int(y), V2)
            px(im, int(x), int(y) + 1, V3 if t < 12 else V1)
    R(im, cx - 2, 12, cx + 2, 15, V4)
    return outline(im, V1)


sprite("palm", palm())


def tile_hedge():
    """T1 courtyard (360 photos "Hành lang tầng 1"): clipped box hedge, run along x: lit flat top, shaded front."""
    im = new(16, 8, V3)
    speckle(im, (0, 1, 15, 4), [V4, V2], 0.3, 61)
    R(im, 0, 0, 15, 0, V4)
    R(im, 0, 5, 15, 6, V1)
    R(im, 0, 7, 15, 7, DS)
    return im


def tile_hedge_v():
    """The same hedge run along y: lit top, shaded east side."""
    im = new(8, 16, V3)
    speckle(im, (1, 0, 5, 15), [V4, V2], 0.3, 63)
    R(im, 0, 0, 0, 15, V4)
    R(im, 6, 0, 6, 15, V1)
    R(im, 7, 0, 7, 15, DS)
    return im


sprite("tile_hedge", tile_hedge(), "T1 courtyard: clipped box hedge in rectangles (360 photos)")
sprite("tile_hedge_v", tile_hedge_v(), "T1 courtyard: clipped box hedge, the runs along y")


def fan_palm():
    """T1 courtyard (360 photos): fan palm, leaves spread like a fan on a short trunk."""
    im = new(40, 44)
    cx, cy = 20, 26
    R(im, cx - 1, cy, cx + 1, 42, E2)
    for y in range(cy + 2, 42, 4):
        R(im, cx - 1, y, cx + 1, y, E1)
    for ang in range(-175, -4, 17):
        a = math.radians(ang)
        for t in range(3, 19):
            x, y = cx + t * math.cos(a), cy + t * math.sin(a) * 0.9
            w = 1 + t // 7
            R(im, int(x) - w // 2, int(y), int(x) + w // 2, int(y), V2)
            px(im, int(x), int(y) - 1, V3)
    R(im, cx - 2, cy - 2, cx + 2, cy + 1, V1)
    return outline(im, V1)


sprite("fan_palm", fan_palm(), "T1 courtyard: fan palm (360 photos)")


def stepping_stone():
    im = new(14, 8)
    ellipse(im, 0, 0, 13, 7, N2)
    ellipse(im, 1, 0, 12, 5, N3)
    R(im, 4, 1, 7, 1, N4)
    return im


sprite("stepping_stone", stepping_stone(), "T1 courtyard: stepping stone (360 photos)")


def shrub():
    im = new(24, 14)
    ellipse(im, 1, 2, 22, 13, V1)
    ellipse(im, 2, 1, 18, 10, V2)
    ellipse(im, 4, 2, 10, 6, V4)
    return outline(im, V1)


sprite("shrub", shrub())


def tree_broadleaf():
    """T1 east courtyard (360 photo "Sảnh tòa nhà C" toward "Hành lang tầng 1"): a tall tree on a slim trunk, its
    branches held out in tiers, each tier a spray of very large leaves; a bright cluster on top. Species not known."""
    W_, H_ = 72, 112
    im = new(W_, H_)
    cx = 36
    R(im, cx - 1, 20, cx + 1, H_ - 2, E2)                 # slim trunk
    R(im, cx + 1, 20, cx + 1, H_ - 2, E1)
    rnd = random.Random(97)

    def leaf(x, y, lx, lit):
        ellipse(im, x - lx, y - 2, x + lx, y + 3, V1)
        ellipse(im, x - lx, y - 3, x + lx, y + 2, V2)
        ellipse(im, x - lx + 1, y - 3, x + lx - 1, y, V3 if lit else V2)
        if lit:
            px(im, x - lx + 2, y - 3, V4)

    for ty, reach, lit in ((70, 22, False), (54, 30, False), (38, 26, True)):    # low, wide, upper tier
        for side in (-1, 1):
            for t in range(4, reach):                     # the branch, rising a little toward the tip
                px(im, cx + side * t, ty - t // 8, E1)
            for k in range(3):                            # a spray of big leaves along it
                d = reach * (0.45 + 0.27 * k) + rnd.uniform(-2, 2)
                leaf(int(cx + side * d), int(ty - d / 8 - 2 + rnd.uniform(-2, 1)), rnd.randint(6, 8), lit or k == 2)
    for (x, y) in ((cx - 9, 22), (cx + 9, 21), (cx - 4, 14), (cx + 5, 13), (cx, 7)):   # the bright top cluster
        ellipse(im, x - 7, y - 3, x + 7, y + 4, V1)
        ellipse(im, x - 7, y - 4, x + 7, y + 3, V3)
        ellipse(im, x - 5, y - 4, x + 3, y - 1, V4)
    return outline(im, V1)


sprite("tree_broadleaf", tree_broadleaf(), "T1 east courtyard: tall tree with very large leaves (360 photo, species unknown)")


def planter_box_hedge(w=96):
    """T1 east courtyard (same 360 photo): a low cream concrete planter box planted with a clipped hedge."""
    im = new(w, 22)
    R(im, 0, 10, w - 1, 21, N3)                           # the box's front face
    R(im, 0, 10, w - 1, 10, N4)                           # lit lip
    R(im, 0, 20, w - 1, 21, N2)                           # foot in shade
    R(im, w - 2, 10, w - 1, 21, N2)
    R(im, 2, 2, w - 3, 9, V3)                             # clipped hedge on top
    speckle(im, (3, 3, w - 4, 7), [V4, V2], 0.3, 99)
    R(im, 2, 2, w - 3, 2, V4)
    R(im, 2, 8, w - 3, 9, V1)
    return outline(im)


sprite("planter_box_hedge", planter_box_hedge(), "T1 east courtyard: low concrete planter box with a clipped hedge (360 photo)")




def stair_rail(w=48):
    """Stair A opening guard rail seen from the hall (K1)."""
    im = new(w, 14)
    R(im, 0, 0, w - 1, 2, E2)
    R(im, 0, 0, w - 1, 0, E3)
    for x in range(1, w, 4):
        R(im, x, 3, x, 12, N3)
    R(im, 0, 12, w - 1, 13, N1)
    return outline(im)


sprite("stair_rail", stair_rail())


# ---------------------------------------------------------------- sample characters (scale)
def character(top, hair, row):
    d = os.path.join(REPO, "game", "assets", "characters", "char_paperdoll_v03", "char_paperdoll_v03_")
    im = new(24, 32)
    for layer in ("body", "bottom_jeans", top, hair):
        L = Image.open(d + layer + ".png").convert("RGBA").crop((0, row * 32, 24, row * 32 + 32))
        im.alpha_composite(L)
    return im


sprite("student_front", character("top_shirt", "hair_short", 1), "player scale reference (paperdoll v03)")
sprite("student_back", character("top_shirt", "hair_short", 0))
try:
    sprite("student_polo", character("top_polo_uit", "hair_ponytail", 1))
except FileNotFoundError:
    sprite("student_polo", character("top_hoodie", "hair_ponytail", 1))


# ================================================================= floors
# A slice across the courtyard building (owner, Figma comment): the even row (north, façade seen) and the odd row
# (south, wall top seen) face each other over the courtyard; the lobby block with the atrium closes the west end,
# stair tower B the east end. Rows (y): roof void, north wall, north corridor, parapet, courtyard, parapet,
# south corridor, south wall top.
H = 368
WALL_Y, COR_Y, PAR_Y, PLATE_Y = 16, 80, 128, 148
SPAR_Y, SCOR_Y, SWALL_Y = 284, 304, 352
WIDEN = 16   # owner, chat 2026-12-04: each corridor 16 px wider for walking room (T1, then T2 and T3), the courtyard narrower
UP_PAR_Y = PAR_Y + WIDEN           # T2/T3: north gallery parapet (144-164)
UP_PLATE_Y = UP_PAR_Y + 20         # the courtyard seen over it (164-268)
UP_SPAR_Y = SPAR_Y - WIDEN         # south gallery parapet (268-288)
ROW_X, NB = 320, 6
TOWER_X = ROW_X + 128 * NB          # 1088
W = TOWER_X + 160                   # 1248
VOID = (88, 120, 144, 148)          # atrium opening, centred on the entrance axis x 160 (owner's photo K16)
ZONES = {}   # floor -> [tile, x, y, w, h] (drawn first, in order)
PLACED = {}  # floor -> [sprite, x, y] top-left (drawn in order)
NOTES = {}   # floor -> [kind, x, y, w, h, label]: exit, spawn, block, infer, zone
OVERLAY = {"sunpatch_lobby": 0.45}   # light shapes: drawn at this opacity

sprite("tile_cap", flat(N3, 6, 16, edge=N4), "vertical wall/parapet top")
sprite("tile_cap_h", flat(N3, 16, 6, edge=N4), "horizontal wall top")
sprite("tile_southcap", south_bay(None, 16), "south wall top without a door")
sprite("tile_rail_v", (lambda im: (R(im, 0, 0, 1, 15, OUT), R(im, 2, 0, 3, 15, C2), im)[-1])(new(4, 16)),
       "atrium side railing")


sprite("sunpatch_lobby", (lambda im: (poly(im, [(24, 0), (135, 0), (159, 71), (0, 71)], N4), im)[-1])(new(160, 72)),
       "daylight through the T1 lobby opening (overlay; in game the floor one step lighter)")


def zone(f, tile, x, y, w, h):
    ZONES.setdefault(f, []).append([tile, x, y, w, h])


def put(f, name, x, y):
    PLACED.setdefault(f, []).append([name, x, y])


def put_bottom(f, name, cx, by):
    """Place by bottom-centre (the game's pivot)."""
    im = SPRITES[name][0]
    put(f, name, cx - im.width // 2, by - im.height)


def note(f, kind, x, y, w, h, label):
    NOTES.setdefault(f, []).append([kind, x, y, w, h, label])


def rows(f, floor_tile, ledge):
    """Both classroom rows and their corridors. Returns nothing; the courtyard is drawn between the two calls."""
    x = ROW_X
    for lab, w in NORTH[f]:
        put(f, f"wall_bay_{lab}", x, WALL_Y)
        x += w
    zone(f, floor_tile, ROW_X, COR_Y, 128 * NB, PAR_Y - COR_Y)
    zone(f, "tile_wallshade", ROW_X, COR_Y, 128 * NB, 3)
    zone(f, floor_tile, ROW_X, SCOR_Y, 128 * NB, SWALL_Y - SCOR_Y)
    zone(f, "tile_wallshade", ROW_X, SWALL_Y - 3, 128 * NB, 3)
    for lab, x, w in south_bays(f):
        put(f, f"wall_south_{lab}" + ("" if w == 128 else f"_{w}"), x, SWALL_Y)


def south_bays(f):
    """(number, x, width) of the long south row, west to east."""
    out, x = [], ROW_X
    for lab, w in SOUTH[f]:
        out.append((lab, x, w))
        x += w
    return out


def parapets(f, ledge):
    """T2/T3: the gallery parapets over the courtyard, on the lines of the wider corridors."""
    for i in range(NB):
        put(f, ledge, ROW_X + 128 * i, UP_PAR_Y)
    zone(f, "tile_cap", ROW_X - 6, UP_PAR_Y, 6, UP_SPAR_Y + 20 - UP_PAR_Y)
    zone(f, "tile_cap", TOWER_X - 6, UP_PAR_Y, 6, UP_SPAR_Y + 20 - UP_PAR_Y)


def south_parapets(f, ledge):
    for i in range(NB):
        put(f, ledge, ROW_X + 128 * i, UP_SPAR_Y)


# Corridor benches per floor (bay index, side): the owner removed the T1 south bench by tower B and every T2
# corridor bench in Figma (2026-12-04). Every floor puts its planters and north benches against the courtyard edge.
CORRIDOR_BENCHES = {"T3": [(1, "n"), (2, "s"), (4, "n"), (5, "s")], "T2": [], "T1": [(1, "n"), (2, "s"), (4, "n")]}


def corridor_props(f, n_edge=PAR_Y + WIDEN + 2, s_edge=SCOR_Y - WIDEN + 10):
    """Planters and benches; n_edge and s_edge are the ground lines of the props on the courtyard side."""
    for i in range(NB):
        x = ROW_X + 128 * i
        if i % 2 == 1:
            put_bottom(f, "planter", x + 114, n_edge)
            put_bottom(f, "planter", x + 14, s_edge)
    for i, side in CORRIDOR_BENCHES[f]:
        x = ROW_X + 128 * i
        if side == "n":
            put_bottom(f, "bench_blue", x + 64, n_edge)
        else:
            _, bx, bw = south_bays(f)[i]
            put_bottom(f, "bench_blue", bx + bw - 28, SWALL_Y - 1)


def courtyard_from_above(f, trees):
    """The courtyard one or two floors down, seen over the parapets: building shade, paths, tree crowns."""
    zone(f, "tile_grass", ROW_X, UP_PLATE_Y, 128 * NB, UP_SPAR_Y - UP_PLATE_Y)
    zone(f, "tile_grass_shadow", ROW_X, UP_PLATE_Y, 128 * NB, 20)
    zone(f, "tile_path", ROW_X, UP_PLATE_Y + 48, 128 * NB, 10)
    for x in (ROW_X + 60, ROW_X + 316, ROW_X + 572):
        zone(f, "tile_path", x, UP_PLATE_Y + 20, 10, UP_SPAR_Y - UP_PLATE_Y - 20)
    for name, x, y in trees:
        sh = "tree_shadow_a" if name == "tree_top_a" else "tree_shadow_b"
        put(f, sh, x + 8, y + SPRITES[name][0].height // 2 + 2)
        put(f, name, x, y)


def tower_walls(f, x0):
    """Tower B's walls and floor (K5-K8): the breeze-block end of the corridors, a WC door then louvres on the north
    side, a store room door "Kho" on the south wall top (myuit: a WC and a Kho at this end, doors only). The terrazzo
    floor is framed by black granite bands where the corridors come in, as at the lobby (owner, chat 2026-12-05:
    clean)."""
    put(f, "wall_breeze", x0, WALL_Y)
    put(f, "wall_wc_t1" if f == "T1" else "wall_wc", x0 + 32, WALL_Y)
    for k in range(2):
        put(f, "wall_louvre", x0 + 96 + 32 * k, WALL_Y)
    zone(f, "tile_terrazzo", x0, COR_Y, 160, SWALL_Y - COR_Y)
    zone(f, "tile_wallshade", x0, COR_Y, 160, 3)
    tower_bands(f, x0)
    put(f, "wall_south_Kho_96", x0, SWALL_Y)
    zone(f, "tile_southcap", x0 + 96, SWALL_Y, 64, 16)
    put(f, "plate_thang_b", x0 + 106, WALL_Y + 26)
    note(f, "infer", x0, WALL_Y, 160, 64, "WC, Kho cuối dãy: theo myuit (chỉ có cửa)")


def tower_bands(f, gx):
    """Black granite bands across both corridor mouths of a stair tower, at x gx (4 px)."""
    top = PAR_Y + WIDEN if f == "T1" else UP_PAR_Y
    bottom = SCOR_Y - WIDEN if f == "T1" else UP_SPAR_Y + 20
    zone(f, "tile_granite_band", gx, COR_Y + 3, 4, top - COR_Y - 3)
    zone(f, "tile_granite_band", gx, bottom, 4, SWALL_Y - bottom)


def stair_tower_upper(f, kinds):
    """Tower B on T2/T3, drawn like T1 (owner, chat 2026-12-04): breeze-block end of the corridors, louvre walls, one
    terrazzo floor linking both corridors. The flights run along the east wall, each closed at its end by the green
    marker bar: on T3 one flight down; on T2 the flight down beside the flight up, as in the real two-flight stair
    (K5-K8). kinds lists (sprite, marker, exit label) from west to east."""
    x0 = TOWER_X
    tower_walls(f, x0)
    top = PAR_Y + WIDEN + 8
    right = x0 + 154
    for k, (name, marker, label) in enumerate(reversed(kinds)):
        w = SPRITES[name][0].width
        fx = right - w - k * (w + 4)
        put(f, name, fx, top)
        zone(f, "tile_stair_rail_v", fx - 6, top, 6, 104)       # low rail on its west side
        put_bottom(f, marker, fx + w // 2 - 2 if len(kinds) > 1 else x0 + 126, top + 112)
        note(f, "exit", fx + 2, top + 96, w - 6, 16, label)
    note(f, "spawn", x0 + (126 if len(kinds) == 1 else 98) - 8, top + 140, 16, 16, "spawn thang B")


def stair_tower_t1(f):
    """Tower B on T1 (K5-K8): breeze-block end of the corridors, louvre walls, one terrazzo floor linking both
    corridors; the flight up runs along the east wall, closed at its foot by the same green bar as stair A (owner).
    The street gate in its south wall is drawn into the wall top, closed and locked."""
    x0 = TOWER_X
    tower_walls(f, x0)
    top = PAR_Y + WIDEN + 8                  # the flight: y 152-256, x 1570-1626, a low rail on its open side
    put(f, "stair_b_up", x0 + 98, top)
    zone(f, "tile_stair_rail_v", x0 + 92, top, 6, 104)
    put_bottom(f, "stair_gate_green", x0 + 126, top + 112)
    note(f, "exit", x0 + 102, top + 96, 48, 16, "Thang B lên tầng 2")
    note(f, "spawn", x0 + 118, top + 140, 16, 16, "spawn thang B")
    put(f, "south_street_gate_locked", x0 + 104, SWALL_Y)
    note(f, "block", x0 + 104, SWALL_Y - 8, 48, 24, "Cửa xếp ra đường (khóa)")


def atrium(f, depth):
    vx, vy, vw, vh = VOID
    put(f, "atrium_rail", vx, vy - 14)
    put(f, f"atrium_view_t{depth + 1}", vx, vy)
    zone(f, "tile_rail_v", vx - 2, vy - 14, 4, vh + 14)
    zone(f, "tile_rail_v", vx + vw - 2, vy - 14, 4, vh + 14)
    if depth == 1:   # T2: flag strings hang across the atrium from the galleries (comment photo)
        for yy in (vy + 20, vy + 62, vy + 104):
            put(f, "bunting", vx + 8, yy)
    put(f, "atrium_rail", vx, vy + vh - 14)
    for cx, by in ((vx - 4, vy + 4), (vx + vw + 4, vy + 4), (vx - 4, vy + vh + 4), (vx + vw + 4, vy + vh + 4)):
        put_bottom(f, "column_cyan", cx, by)


def stair_a_markers(f, kinds):
    """Stair A on T2/T3: one shaft for all floors at the south edge of the lobby (owner), marked like T1 by the green
    bar at the south wall (owner, chat 2026-12-04); kinds lists (marker, exit label) from west to east."""
    centres = [160] if len(kinds) == 1 else [128, 192]
    for cx, (marker, label) in zip(centres, kinds):
        put_bottom(f, marker, cx, SWALL_Y)
        note(f, "exit", cx - 24, 336, 48, 16, label)
    note(f, "spawn", 152, 296, 16, 16, "spawn thang A")


def build_upper(f, top):
    zone(f, "tile_void", 0, 0, W, WALL_Y)
    # lobby block: gallery around the atrium (K1-K3, comment photo)
    # symmetric about the entrance axis x 160 (owner, chat 2026-12-04): one floor tile across the lobby (T3 the cube
    # tiles, T2 the grey tiles), black granite bands where the corridors come in as on T1, the north face the wall of
    # C?06 (myuit), furniture in mirrored pairs
    put(f, f"wall_lobby_{LOBBY_NORTH[f]}", 0, WALL_Y)
    zone(f, "tile_cube" if top else "tile_grey60", 0, COR_Y, 320, SWALL_Y - COR_Y)
    zone(f, "tile_wallshade", 0, COR_Y, 320, 3)
    for gx in (0, 316):
        zone(f, "tile_granite_band", gx, COR_Y + 3, 4, UP_PAR_Y - COR_Y - 3)
        zone(f, "tile_granite_band", gx, UP_SPAR_Y + 20, 4, SWALL_Y - UP_SPAR_Y - 20)
    zone(f, "tile_southcap", 0, SWALL_Y, 320, 16)
    if top:
        stair_a_markers(f, [("stair_gate_green_down", "Thang A xuống tầng 2")])
    else:
        stair_a_markers(f, [("stair_gate_green_down", "Thang A xuống tầng 1"), ("stair_gate_green", "Thang A lên tầng 3")])
    atrium(f, 2 if top else 1)
    for cx in (52, 268):                   # four study sets beside the atrium columns (owner, chat 2026-12-08)
        for by in (146, 262):
            put_bottom(f, "study_set", cx, by)
    for cx in (12, 308):
        put_bottom(f, "planter", cx, 346)
    note(f, "zone", 0, COR_Y, 320, SWALL_Y - COR_Y, "Sảnh quanh giếng trời, đối xứng (K2, K3, ảnh comment; bố cục game)")
    note(f, "infer", 0, WALL_Y, 320, 64, f"{LOBBY_NORTH[f]} sau giếng trời: theo myuit")
    # rows and courtyard
    rows(f, "tile_white", "parapet")
    trees = ([("tree_top_a", 336, 168), ("tree_top_b", 430, 160), ("tree_top_a", 600, 176), ("tree_top_b", 760, 168),
              ("tree_top_a", 900, 160), ("tree_top_b", 1010, 190)] if top else
             [("tree_top_b", 350, 172), ("tree_top_a", 480, 160), ("tree_top_a", 680, 168), ("tree_top_b", 820, 190),
              ("tree_top_a", 960, 170)])
    courtyard_from_above(f, trees)
    parapets(f, "parapet")
    south_parapets(f, "parapet")
    zone(f, "tile_white", ROW_X, PAR_Y, 128 * NB, WIDEN)          # the wider corridors (owner, chat 2026-12-04)
    zone(f, "tile_white", ROW_X, SCOR_Y - WIDEN, 128 * NB, WIDEN)
    corridor_props(f)
    if top:
        stair_tower_upper(f, [("stair_b_down", "stair_gate_green_down", "Thang B xuống tầng 2")])
    else:
        stair_tower_upper(f, [("stair_b_down_narrow", "stair_gate_green_down", "Thang B xuống tầng 1"),
                              ("stair_b_up_narrow", "stair_gate_green", "Thang B lên tầng 3")])
    note(f, "infer", ROW_X, WALL_Y, 128 * NB, 64, f"Dãy chẵn {NORTH[f][0][0]}–{NORTH[f][-1][0]}: theo myuit")
    note(f, "infer", ROW_X, SWALL_Y, 128 * NB, 16, f"Dãy lẻ {SOUTH[f][0][0]}–{SOUTH[f][-1][0]}: theo myuit")



def build_t1(f="T1"):
    zone(f, "tile_void", 0, 0, W, WALL_Y)
    # lobby C (K10, K11, K13, K15, K16, k_0172-k_0186): a hall on the entrance axis under the atrium. The north face
    # is an open colonnade with the torii in the opening; stone columns under the atrium corners; desks and benches
    # along both sides, the aisle clear; big cream tiles, black granite bands where the corridors come in.
    put(f, "wall_lobby_front", 0, WALL_Y)
    zone(f, "tile_cream", 0, COR_Y, 320, SWALL_Y - COR_Y)
    zone(f, "tile_wallshade", 0, COR_Y, 320, 3)
    for gx in (0, 316):
        zone(f, "tile_granite_band", gx, COR_Y + 3, 4, PAR_Y + WIDEN - COR_Y - 3)
        zone(f, "tile_granite_band", gx, SCOR_Y - WIDEN, 4, SWALL_Y - SCOR_Y + WIDEN)
    put(f, "sunpatch_lobby", 80, COR_Y + 3)   # daylight through the opening
    zone(f, "tile_southcap", 0, SWALL_Y, 320, 16)
    # the main entrance in the south wall on the torii's axis (owner, chat 2026-12-05): the player comes in from the
    # road side beside the white stair tower and faces the torii, which stands at the back of the hall, towards the
    # football pitch; a mat with a chevron marks the way out
    put(f, "south_entrance", 128, SWALL_Y)
    put(f, "entrance_mat", 136, SWALL_Y - 13)
    note(f, "exit", 136, 336, 48, 16, "Ra campus (cửa chính)")
    note(f, "spawn", 152, 292, 16, 16, "spawn cửa chính")
    put_bottom(f, "torii_gate", 160, 81)    # permanent torii in the back opening, under the flags (owner, K16)
    # stair A beside the entrance, on its left (the white tower east of the real entrance; owner): a short flight
    # rising south into the shaft, the green bar at its foot, its plate on the wall top
    put_bottom(f, "stair_a_t1", 64, SWALL_Y)
    put_bottom(f, "stair_gate_green", 64, 332)
    put(f, "plate_thang_a", 44, SWALL_Y + 4)
    note(f, "exit", 40, 306, 48, 16, "Thang A lên tầng 2")
    note(f, "spawn", 108, 292, 16, 16, "spawn thang A")
    # a hypostyle hall (360 photos "Sảnh tòa nhà C"): two lines of three stone columns either side of the aisle
    # x 104-216, rows of long desks between the columns and the walls, the aisle and the north band kept clear
    for cx in (88, 232):
        for by in (144, 216, 288):
            put_bottom(f, "column_stone", cx, by)
    for by in (180, 228, 276):               # three rows a side against the column lines, the lanes along the walls
        put_bottom(f, "desk_long", 52, by)   # (owner, chat 2026-12-08: the desks closer to the columns)
        put_bottom(f, "desk_long", 268, by)
    put_bottom(f, "tree_decor_orange", 304, 344)   # in the south-east corner, out of the walking lines
    put_bottom(f, "planter_palm", 18, 140)    # at the lobby's west edge, by the fish pond (360 photos "Hồ cá")
    put_bottom(f, "bench_white", 264, 340)
    note(f, "zone", 0, COR_Y, 320, SWALL_Y - COR_Y, "Sảnh C, dưới giếng trời (K10, K11, ảnh 360 Sảnh tòa nhà C)")
    note(f, "spawn", 152, 96, 16, 16, "spawn từ cổng torii (phía sân bóng)")
    note(f, "exit", 136, COR_Y - 8, 48, 10, "Ra cổng torii (phía sân bóng)")
    note(f, "exit", 24, COR_Y - 8, 32, 10, "Vào lớp CLC")
    note(f, "infer", 0, WALL_Y, 128, 64, "Cửa CLC: chưa xác minh")
    # rows; courtyard at ground level (360 photos "Sảnh tòa nhà C", "Hành lang tầng 1"): only greenery. By the lobby a
    # tall broad-leaved tree behind a low hedge planter box, palms; then clipped hedge beds, fan palms, stepping stones
    rows(f, "tile_cream", "ledge_granite")
    zone(f, "tile_cream", ROW_X, PAR_Y, 128 * NB, WIDEN)          # the wider T1 corridors
    zone(f, "tile_cream", ROW_X, SCOR_Y - WIDEN, 128 * NB, WIDEN)
    # the grass meets the corridors flush, behind a black granite strip (owner's video 3:05-3:12): no ledge on T1
    yard0, yard1 = PAR_Y + WIDEN + 6, SCOR_Y - WIDEN - 6
    zone(f, "tile_grass", ROW_X, yard0, 128 * NB, yard1 - yard0)
    zone(f, "tile_granite_h", ROW_X - 6, PAR_Y + WIDEN, 128 * NB + 12, 6)
    zone(f, "tile_granite_h", ROW_X - 6, yard1, 128 * NB + 12, 6)
    zone(f, "tile_granite_v", ROW_X - 6, yard0, 6, yard1 - yard0)
    zone(f, "tile_granite_v", TOWER_X - 6, yard0, 6, yard1 - yard0)
    beds = [(ROW_X + 236, 216), (ROW_X + 476, 216)]        # hedge beds: x, width
    for bx, bw in beds:
        zone(f, "tile_hedge_v", bx, 166, 8, 104)
        zone(f, "tile_hedge_v", bx + bw - 8, 166, 8, 104)
        zone(f, "tile_hedge", bx + 8, 166, bw - 16, 8)
        zone(f, "tile_hedge", bx, 262, bw, 8)
    put_bottom(f, "palm", ROW_X + 36, 226)                  # a palm behind the tree
    put_bottom(f, "tree_broadleaf", ROW_X + 100, 266)       # the tall broad-leaved tree seen from the lobby desks
    put_bottom(f, "planter_box_hedge", ROW_X + 100, 280)    # the low hedge planter box in front of it
    put_bottom(f, "palm", ROW_X + 190, 226)
    for sx in (ROW_X + 218, ROW_X + 716):                  # stepping-stone paths across the grass
        for k, sy in enumerate(range(yard0 + 8, yard1 - 10, 14)):
            put(f, "stepping_stone", sx + (3 if k % 2 else -3), sy)
    for bx, bw in beds:
        put_bottom(f, "palm", bx + 50, 236)
        put_bottom(f, "fan_palm", bx + bw // 2, 226)
        put_bottom(f, "palm", bx + bw - 50, 252)
        for k in range(4):                                  # low clipped shrubs inside the bed
            put_bottom(f, "shrub", bx + 30 + k * (bw - 60) // 3, 200 if k % 2 else 256)
    put_bottom(f, "palm", ROW_X + 744, 240)
    corridor_props(f, PAR_Y + WIDEN + 2, SCOR_Y - WIDEN + 10)   # against the courtyard edge, the lanes clear
    stair_tower_t1(f)
    note(f, "infer", ROW_X, WALL_Y, 128 * NB, 64, "Dãy chẵn C104–C110: theo myuit")
    note(f, "infer", ROW_X, SWALL_Y, 128 * NB, 16, "Dãy lẻ C103–C113: theo myuit (C105/C109/C111 có trong video)")
    put(f, "lobby_flags", 0, 0)             # flag strings last: they hang overhead (K16)


WIDTH = {}
build_upper("T3", top=True)
build_upper("T2", top=False)
build_t1("T1")


# players for scale
put_bottom("T3", "student_front", 744, 122)
put_bottom("T3", "student_back", 520, 342)
put_bottom("T3", "student_polo", 306, 290)
put_bottom("T2", "student_front", 1184, 122)
put_bottom("T1", "student_front", 176, 196)
put_bottom("T1", "student_polo", 700, 342)

# The wing in front of the lobby (owner): three bays per row west of the lobby block. Everything built so far moves
# east by WING; the wing is drawn at x 0..WING. Between its two corridors: not known, drawn as a closed void.
WING = 384
for f in ("T3", "T2", "T1"):
    for item in ZONES[f]:
        item[1] += WING
    for item in PLACED[f]:
        item[1] += WING
    for item in NOTES.get(f, []):
        item[1] += WING


TOWER_C = 128   # stair tower C at the west end of the wing (owner, chat 2026-12-05), in the two bays without a room


def stair_tower_c(f, kinds):
    """Stair tower C at the west end (owner, chat 2026-12-05: a stair at the left end like tower B; the café end of
    Tòa C on the campus). Drawn like tower B: louvre walls, a breeze-block screen where the corridors end, one terrazzo
    floor framed by granite bands, the flights along the west wall with a low rail on their open side and the green
    bar at their foot, the plate above. On T1 the flight up and the open door to the street in the south wall, towards
    the café; on T2 the flight up (outer) beside the flight down; on T3 one flight down. kinds lists (sprite, marker,
    exit label) from the west wall inward."""
    for k in range(3):
        put(f, "wall_louvre", 32 * k, WALL_Y)
    put(f, "wall_breeze", 96, WALL_Y)
    zone(f, "tile_terrazzo", 0, COR_Y, TOWER_C, SWALL_Y - COR_Y)
    zone(f, "tile_wallshade", 0, COR_Y, TOWER_C, 3)
    tower_bands(f, TOWER_C - 4)
    zone(f, "tile_southcap", 0, SWALL_Y, TOWER_C, 16)
    put(f, "plate_thang_c", 14, WALL_Y + 26)
    top = PAR_Y + WIDEN + 8                  # the flights: y 152-256, like tower B
    fx = 6
    for name, marker, label in kinds:
        w = SPRITES[name][0].width
        put(f, name, fx, top)
        zone(f, "tile_stair_rail_v", fx + w, top, 4 if len(kinds) > 1 and fx == 6 else 6, 104)   # its open side
        put_bottom(f, marker, fx + w // 2, top + 112)
        note(f, "exit", fx + (w - 48) // 2, top + 96, 48, 16, label)
        fx += w + 4
    if len(kinds) == 1:
        note(f, "spawn", 26, top + 140, 16, 16, "spawn thang C")
    else:
        note(f, "spawn", 56, top + 140, 16, 16, "spawn thang C")
    if f == "T1":
        put(f, "south_street_door", 72, SWALL_Y)
        put(f, "entrance_mat", 72, SWALL_Y - 13)
        note(f, "exit", 72, 336, 48, 16, "Ra campus (phía quán cafe)")
        note(f, "spawn", 88, 292, 16, 16, "spawn cửa thang C")


def build_wing(f, floor_tile, ledge):
    zone(f, "tile_void", 0, 0, WING, WALL_Y)
    zone(f, floor_tile, 0, COR_Y, WING, PAR_Y - COR_Y)
    zone(f, "tile_wallshade", 0, COR_Y, WING, 3)
    zone(f, floor_tile, 0, SCOR_Y, WING, SWALL_Y - SCOR_Y)
    zone(f, "tile_wallshade", 0, SWALL_Y - 3, WING, 3)
    c = TOWER_C
    if f == "T1":
        # T1 (owner): the fish pond and rockery lie between the wing corridors, left of the torii, on turf behind
        # flush black granite strips like the east courtyard (360 photos "Hồ cá", owner's video 3:05-3:12)
        zone(f, "tile_cream", 0, PAR_Y, WING, WIDEN)              # the wider T1 corridors
        zone(f, "tile_cream", 0, SCOR_Y - WIDEN, WING, WIDEN)
        yard0, yard1 = PAR_Y + WIDEN + 6, SCOR_Y - WIDEN - 6
        zone(f, "tile_turf", c + 6, yard0, WING - c - 12, yard1 - yard0)
        zone(f, "tile_granite_h", c, PAR_Y + WIDEN, WING - c, 6)
        zone(f, "tile_granite_h", c, yard1, WING - c, 6)
        zone(f, "tile_granite_v", c, yard0, 6, yard1 - yard0)
        zone(f, "tile_granite_v", WING - 6, yard0, 6, yard1 - yard0)
        put_bottom(f, "pond_rockery", 232, 276)
        put_bottom(f, "palm", 340, 226)
        put_bottom(f, "palm", 356, 268)
    else:
        # T2/T3 (owner, chat 2026-12-04): over the gallery parapets the T1 fish-pond yard below, seen from above like
        # the east courtyard: turf in the building's shade, the pond and rockery, palm and tree crowns
        zone(f, floor_tile, 0, PAR_Y, WING, WIDEN)               # the wider corridors
        zone(f, floor_tile, 0, SCOR_Y - WIDEN, WING, WIDEN)
        zone(f, "tile_turf", c, UP_PLATE_Y, WING - c, UP_SPAR_Y - UP_PLATE_Y)
        zone(f, "tile_grass_shadow", c, UP_PLATE_Y, WING - c, 20)
        put_bottom(f, "pond_rockery", 232, UP_SPAR_Y)
        for name, x, y in (("tree_top_b", 132, 176), ("tree_top_a", 300, 168), ("tree_top_b", 324, 214)):
            sh = "tree_shadow_a" if name == "tree_top_a" else "tree_shadow_b"
            put(f, sh, x + 8, y + SPRITES[name][0].height // 2 + 2)
            put(f, name, x, y)
        for i in range(1, 3):
            put(f, ledge, 128 * i, UP_PAR_Y)
            put(f, ledge, 128 * i, UP_SPAR_Y)
        zone(f, "tile_cap", c, UP_PAR_Y, 6, UP_SPAR_Y + 20 - UP_PAR_Y)
        zone(f, "tile_cap", WING - 6, UP_PAR_Y, 6, UP_SPAR_Y + 20 - UP_PAR_Y)
    if f == "T1":
        stair_tower_c(f, [("stair_b_up", "stair_gate_green", "Thang C lên tầng 2")])
    elif f == "T2":
        stair_tower_c(f, [("stair_b_up", "stair_gate_green", "Thang C lên tầng 3"),
                          ("stair_b_down", "stair_gate_green_down", "Thang C xuống tầng 1")])
    else:
        stair_tower_c(f, [("stair_b_down", "stair_gate_green_down", "Thang C xuống tầng 2")])
    zone(f, "tile_cap", 0, COR_Y, 6, SWALL_Y - COR_Y)
    x = c
    for lab, w in WING_NORTH[f]:
        put(f, f"wall_bay_{lab}" if lab else ("wall_plain_t1" if f == "T1" else "wall_plain"), x, WALL_Y)
        x += w
    x = c
    for lab, w in WING_SOUTH[f]:
        if lab:
            put(f, f"wall_south_{lab}", x, SWALL_Y)
        else:
            zone(f, "tile_southcap", x, SWALL_Y, w, 16)
        x += w
    n_edge, s_edge = PAR_Y + WIDEN + 2, SCOR_Y - WIDEN + 10
    put_bottom(f, "planter", 152, n_edge)
    put_bottom(f, "bench_blue", 200, n_edge)
    put_bottom(f, "planter", 250, s_edge)
    rooms = [lab for lab, _ in WING_NORTH[f] + WING_SOUTH[f] if lab]
    note(f, "infer", c, WALL_Y, WING - c, 64, "Cánh trước sảnh: " + ", ".join(sorted(rooms)) + " (theo myuit)")
    if f == "T1":
        note(f, "zone", c, PAR_Y + WIDEN, WING - c, SCOR_Y - PAR_Y - 2 * WIDEN, "Hồ cá và hòn non bộ (chủ dự án; 360 Hồ cá, video 3:05)")
    else:
        note(f, "zone", c, UP_PAR_Y, WING - c, UP_SPAR_Y + 20 - UP_PAR_Y, "Nhìn xuống hồ cá và hòn non bộ (chủ dự án)")


build_wing("T3", "tile_white", "parapet")
build_wing("T2", "tile_white", "parapet")
build_wing("T1", "tile_cream", "ledge_granite")
WIDTH = {"T3": W + WING, "T2": W + WING, "T1": W + WING}


def compose(f):
    im = new(WIDTH[f], H, DS)
    for tile, x, y, w, h in ZONES[f]:
        t = SPRITES[tile][0]
        for ty in range(y, y + h, t.height):
            for tx in range(x, x + w, t.width):
                crop = t.crop((0, 0, min(t.width, x + w - tx), min(t.height, y + h - ty)))
                if tile in OVERLAY:
                    crop.putalpha(crop.getchannel("A").point(lambda v, k=OVERLAY[tile]: int(v * k)))
                    im.alpha_composite(crop, (tx, ty))
                else:
                    im.paste(crop, (tx, ty))
    for name, x, y in PLACED[f]:
        s = SPRITES[name][0]
        if name in OVERLAY:
            layer = new(im.width, im.height)
            layer.alpha_composite(s, (x, y))
            a = layer.getchannel("A").point(lambda v, k=OVERLAY[name]: int(v * k))
            layer.putalpha(a)
            im.alpha_composite(layer)
        else:
            im.alpha_composite(s, (x, y))
    return im


def main(out):
    os.makedirs(os.path.join(out, "sprites"), exist_ok=True)
    os.makedirs(os.path.join(out, "preview"), exist_ok=True)
    meta = {}
    for name, (im, n) in SPRITES.items():
        im.save(os.path.join(out, "sprites", name + ".png"))
        meta[name] = {"w": im.width, "h": im.height, "note": n}
    layout = {"height": H, "rows": {"void": [0, WALL_Y], "north_wall": [WALL_Y, COR_Y], "north_corridor": [COR_Y, PAR_Y],
                                    "parapet": [PAR_Y, PLATE_Y], "courtyard": [PLATE_Y, SPAR_Y],
                                    "south_parapet": [SPAR_Y, SCOR_Y], "south_corridor": [SCOR_Y, SWALL_Y],
                                    "south_wall_top": [SWALL_Y, H]},
              "sprites": meta, "floors": {}}
    for f in ("T3", "T2", "T1"):
        layout["floors"][f] = {"width": WIDTH[f], "zones": ZONES[f], "placed": PLACED[f], "notes": NOTES.get(f, [])}
        im = compose(f)
        im.save(os.path.join(out, "preview", f"{f}_1x.png"))
        im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(out, "preview", f"{f}_2x.png"))
    with open(os.path.join(out, "layout.json"), "w", encoding="utf-8") as fh:
        json.dump(layout, fh, ensure_ascii=False, indent=1)
    print("sprites", len(SPRITES), "widths", WIDTH)


if __name__ == "__main__":
    main(sys.argv[1])
