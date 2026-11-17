"""Chibi basketball athletes (G8R): the side-view 1v1 player as a layered 32x48 sprite, drawn in code.

Code-drawn pixel art (no image model, no paid API), at the owner's request, in the manner of
char_athlete_v01/make_athlete.py and char_paperdoll_v02/make_paperdoll.py. A chibi: a 20 px head on a 23 px body.
Frames face RIGHT (the game mirrors them for left); the feet stand on the bottom row; the origin is the bottom
centre of the frame, between the feet (frame pixel (16, 48)). A jump is a pose only: the game lifts the sprite.
The ball is never drawn: every frame lists where the ball's centre goes (`hand`).

A pose is a small rig: hips, shoulders, two jointed arms and legs, a head with a face expression. The rig is drawn
as parts, back to front (far arm, far leg, near leg, shorts, torso, head, hair, near arm). Each part is shaded on
its own (light from the top left, far limbs a shade darker) and closed with a 1 px #222034 outline; lit outline
pixels on the silhouette take the darkest shade of the fill they hold (the paperdoll's selective outline).

Layers (one sheet each, one layout), composited body -> jersey_<team> -> hair_<style>:
    body            skin, face, shorts, socks, white shoes (the torso is bare skin under the jersey)
    jersey_red      the sleeveless jersey, its pale trim and number, the team stripe on the shorts (#c46c56)
    jersey_green    the same in #527a49
    hair_<style>    the paperdoll's six hair styles (short, side_part, curly, ponytail, long, bun), reshaped for
                    the chibi head
Skin and hair are drawn with the paperdoll's key ramps (SKIN_KEY = skin_light, HAIR_KEY = hair_brown), so the
paperdoll swap shader (skin_from/skin_to, hair_from/hair_to) recolours them to the player's look. The script
checks that every team/hair combination composites to the full render, pixel for pixel.

Every colour is in upl_core_v1 or upl_avatar_v1; the script stops on any other colour or a half-transparent pixel.
Two runs give byte-identical files.

    python make_athlete_chibi.py            # write the sheets, the frames JSON and the review images
    python make_athlete_chibi.py --check    # rebuild in memory; exit 1 if a file on disk differs
"""
from PIL import Image
import io
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "char_paperdoll_v02"))
import make_paperdoll as paperdoll  # noqa: E402  (key ramps, look ramps, swap)

RUNTIME = os.path.join(ROOT, "game/assets/minigames/basketball/athlete_chibi")
FRAMES_JSON = os.path.join(ROOT, "game/data/minigames/basketball/athlete_chibi_frames.json")
REVIEW = os.path.join(HERE, "review")
PREFIX = "char_athlete_chibi_v01_"

W, H = 32, 48
ARM = 3  # arm width
ORIGIN = (16, 48)  # frame pixel coordinates of the ground point between the feet


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def load_palette(name):
    with open(os.path.join(HERE, "..", "palettes", name + ".json"), encoding="utf-8") as f:
        return {c["name"]: c["hex"] for c in json.load(f)["colors"]}


CORE = load_palette("upl_core_v1")
AVATAR = load_palette("upl_avatar_v1")
PALETTE = {hexc(h) for h in list(CORE.values()) + list(AVATAR.values())}

OUT = CORE["outline"]
N1, N2, N3, N4 = (CORE["neutral_%d" % i] for i in (1, 2, 3, 4))
SKIN = paperdoll.SKIN_KEY  # hi, base, shade, deep
HAIR = paperdoll.HAIR_KEY
RAMPS = {
    "skin": SKIN,
    "hair": HAIR,
    "red": ["#ec8a6e", CORE["warm_2"], CORE["warm_1"], "#73304a"],
    "green": [CORE["vegetation_3"], CORE["vegetation_2"], CORE["vegetation_1"], "#2d4838"],
    "shorts": paperdoll.CLOTH["jeans"],  # navy, for both teams
    "shoe": [N4, N4, N3, N2],
    "sole": [N3, N3, N2, N1],
    "sock": [N4, N4, N3, N2],
    "trim": [N4, N4, N3, N2],
    "eye": [OUT] * 4,
    "white": [N4] * 4,
    "tongue": [CORE["warm_2"]] * 4,
}
TEAMS = {"red": 7, "green": 3}  # team -> jersey number
HAIR_STYLES = ["short", "side_part", "curly", "ponytail", "long", "bun"]  # avatar_catalog.tres hair_style ids

# ---------------------------------------------------------------- geometry helpers


def line(x0, y0, x1, y1):
    """Bresenham, both ends included."""
    dx, dy = abs(x1 - x0), abs(y1 - y0)
    sx, sy = (1 if x1 > x0 else -1), (1 if y1 > y0 else -1)
    err, pts = dx - dy, []
    while True:
        pts.append((x0, y0))
        if (x0, y0) == (x1, y1):
            return pts
        e2 = 2 * err
        if e2 > -dy:
            err -= dy
            x0 += sx
        if e2 < dx:
            err += dx
            y0 += sy


def path_cells(points, thick):
    """Cells of a jointed path, `thick` px across (a square brush whose centre follows the path)."""
    cells = []
    lo = -(thick // 2)
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        for x, y in line(x0, y0, x1, y1):
            for dy in range(lo, lo + thick):
                for dx in range(lo, lo + thick):
                    if (x + dx, y + dy) not in cells:
                        cells.append((x + dx, y + dy))
    return cells


def rnd(v):
    return int(math.floor(v + 0.5))


# ---------------------------------------------------------------- head (26 x 24 grid)
# O outline, F skin, r ear (skin shade). The face's features come from an expression overlay.
HEAD_ROWS = [
    "",
    "",
    "",
    "........OOOOOOOOOO",
    "......OOFFFFFFFFFFOO",
    ".....OFFFFFFFFFFFFFFO",
    "....OFFFFFFFFFFFFFFFFO",
    "...OFFFFFFFFFFFFFFFFFFO",
    "...OFFFFFFFFFFFFFFFFFFO",
    "...OFFFFFFFFFFFFFFFFFFFO",
    "...OFFFFFFFFFFFFFFFFFFFO",
    "...OFFFFFFFFFFFFFFFFFFFO",
    "...OFFFFrrFFFFFFFFFFFFFO",
    "...OFFFFrFFFFFFFFFFFFFFO",
    "...OFFFFrrFFFFFFFFFFFFFFO",
    "...OFFFFFFFFFFFFFFFFFFFO",
    "....OFFFFFFFFFFFFFFFFFO",
    "....OFFFFFFFFFFFFFFFFFO",
    ".....OFFFFFFFFFFFFFFFO",
    "......OOFFFFFFFFFFFFOO",
    "........OOOOOOOOOOOO",
]
HEAD_W, HEAD_H = 26, 24
# Expressions: {(x, y): label} over the head grid. e eye/dark, w eye light, m mouth (skin deep), q tongue.
EXPRESSIONS = {
    "normal": "14,12 w;15,12 e;14,13 e;15,13 e;14,14 e;15,14 e;19,12 w;20,12 e;19,13 e;20,13 e;19,14 e;20,14 e;"
              "18,17 m;19,17 m",
    "focus": "15,12 e;14,13 e;15,13 w;14,14 e;15,14 e;19,12 e;19,13 e;20,13 e;19,14 e;20,14 e;18,17 m;19,17 m",
    "shout": "15,12 e;14,13 e;15,13 w;14,14 e;15,14 e;19,12 e;19,13 e;20,13 e;19,14 e;20,14 e;"
             "18,16 e;19,16 e;20,16 e;18,17 e;19,17 q;20,17 e",
    "happy": "13,13 e;14,12 e;15,12 e;16,13 e;19,12 e;20,12 e;21,13 e;18,16 e;19,16 e;20,16 e;19,17 q",
    "stun": "13,12 e;15,12 e;14,13 e;13,14 e;15,14 e;19,12 e;21,12 e;20,13 e;19,14 e;21,14 e;"
            "18,17 e;19,16 e;20,17 e",
}


def parse_overlay(spec):
    out = {}
    for item in spec.split(";"):
        xy, ch = item.split()
        x, y = (int(v) for v in xy.split(","))
        out[(x, y)] = ch
    return out


def head_cells(expression):
    cells = {}
    for y, row in enumerate(HEAD_ROWS):
        for x, ch in enumerate(row):
            if ch != ".":
                cells[(x, y)] = ch
    cells.update(parse_overlay(EXPRESSIONS[expression]))
    return cells


# ---------------------------------------------------------------- hair (same grid)
# Each style: the bottom row of the hair per column (the hairline over the face and the back of the head; None
# leaves the column bare), extra cells, and cells to leave out. The hair fills the head cells above that line,
# plus a puff of volume over the crown. Shading: light from the top left with a highlight arc, strands at the
# fringe's tips, the deep shade where the hair meets the face, and a skin shadow under the fringe.
def _cols(start, rows):
    return {start + i: r for i, r in enumerate(rows)}


HAIR_SPECS = {
    "short": dict(line=_cols(3, [14, 15, 15, 15, 14, 13, 11, 11, 10, 11, 10, 10, 11, 10, 10, 11, 10, 9, 8, 7, 7, 6]),
                  puff=1),
    "side_part": dict(line=_cols(3, [13, 14, 14, 14, 13, 12, 10, 10, 9, 10, 11, 11, 11, 12, 12, 11, 11, 11, 10, 10, 9,
                                     8]),
                      puff=1, extra="9,1;10,1;11,1;12,1;13,1;14,1;15,1;16,2;17,2;18,3;19,4;20,5;21,6;22,7;23,8",
                      part="10,2;10,3;10,4;11,4"),
    "curly": dict(line=_cols(2, [15, 15, 16, 16, 16, 15, 14, 12, 12, 11, 12, 11, 11, 12, 11, 11, 12, 11, 10, 10, 9, 8,
                                 8]),
                  puff=2, bumps=True),
    "ponytail": dict(line=_cols(3, [13, 13, 13, 13, 12, 11, 10, 10, 9, 10, 9, 9, 10, 9, 9, 10, 9, 8, 8, 7, 7, 6]),
                     puff=1, tail=[(5, 7), (3, 8), (2, 10), (1, 13), (1, 16), (2, 18), (3, 19)]),
    "long": dict(line=_cols(2, [23, 23, 23, 23, 23, 22, 21, 20, 11, 10, 11, 10, 10, 11, 10, 10, 11, 10, 9, 8, 8, 7, 7]),
                 puff=1),
    "bun": dict(line=_cols(3, [13, 13, 13, 13, 12, 11, 10, 9, 9, 9, 9, 9, 9, 9, 9, 9, 8, 8, 7, 7, 6, 6]),
                puff=0, bun=(9, 1, 3.6)),
}
HEAD_CX, HEAD_CY = 13.0, 11.0


def hair_cells(style):
    """{(x, y): label} of a hair style on the head grid: G H M D (light to deep), k skin shadow."""
    spec = HAIR_SPECS[style]
    head = {xy for xy, ch in head_cells("normal").items()}
    mask = set()
    for (x, y) in head:
        bottom = spec["line"].get(x)
        if bottom is not None and y <= bottom:
            mask.add((x, y))
    # Long hair falls behind the shoulders below the head grid's chin line.
    for x, bottom in spec["line"].items():
        if bottom > 19:
            top = min((y for (cx, y) in mask if cx == x), default=None)
            if top is not None:
                for y in range(top, bottom + 1):
                    mask.add((x, y))
    # Volume over the crown.
    tops = {}
    for (x, y) in mask:
        tops[x] = min(tops.get(x, 99), y)
    for x, t in tops.items():
        for k in range(1, spec.get("puff", 0) + 1):
            if 7 <= x <= 18 or (k == 1 and 5 <= x <= 20):
                mask.add((x, t - k))
    if spec.get("bumps"):
        for x, t in list(tops.items()):
            top = min(y for (cx, y) in mask if cx == x)
            if x % 3 == 1 and 4 <= x <= 20:
                mask.add((x, top - 1))
            if x in (2, 3) or x >= 23:
                pass
    if "extra" in spec:
        mask |= set(parse_overlay(";".join(p + " H" for p in spec["extra"].split(";"))))
    if "tail" in spec:
        for (x, y) in path_cells(spec["tail"], 3):
            mask.add((x, y))
    if "bun" in spec:
        bx, by, r = spec["bun"]
        for y in range(0, 8):
            for x in range(0, 20):
                if (x - bx) ** 2 + (y - by - 1.5) ** 2 <= r * r:
                    mask.add((x, y))
    cells = {}
    face = {xy for xy, ch in head_cells("normal").items() if ch != "O"}
    for (x, y) in mask:
        u, v = (x - HEAD_CX) / 10.0, (y - HEAD_CY) / 9.0
        light = -0.62 * u - 0.78 * v
        lab = "H"
        if light < -0.15:
            lab = "M"
        if light < -0.55:
            lab = "D"
        ring = math.hypot(u + 0.15, (v + 0.35) * 1.15)
        if 0.55 < ring < 0.78 and u < 0.35 and v < -0.05:
            lab = "G"  # the highlight arc on the crown
        below = (x, y + 1)
        if below not in mask:  # the fringe's lower edge
            lab = "M" if lab in "GH" else "D"
            if below in face:
                lab = "D"
        cells[(x, y)] = lab
    # Strands: a darker line up from every third tip of the fringe.
    for x, bottom in spec["line"].items():
        if 12 <= x <= 22 and x % 3 == 0 and (x, bottom) in cells:
            for y in range(bottom - 2, bottom):
                if (x, y) in cells and cells[(x, y)] == "H":
                    cells[(x, y)] = "M"
    if "part" in spec:
        for p in parse_overlay(";".join(q + " M" for q in spec["part"].split(";"))):
            if p in cells:
                cells[p] = "D"
    if spec.get("bumps"):  # curls: a dot of shade in a loose grid
        for (x, y), lab in list(cells.items()):
            if lab == "H" and (x + 2 * y) % 5 == 0 and (x - y) % 3 == 0:
                cells[(x, y)] = "M"
    if "tail" in spec:
        for (x, y) in path_cells(spec["tail"], 1):
            if (x, y) in cells and (x, y + 1) in cells and x < 5:
                cells[(x, y)] = "G" if y < 14 else "H"
    # A skin shadow under the fringe.
    for (x, y), lab in list(cells.items()):
        b = (x, y + 1)
        if b in face and b not in cells and 7 <= x <= 22:
            cells[b] = "k"
    return cells


# ---------------------------------------------------------------- poses
# Points are frame pixels (x right, y down; the ground is row 47). hip: the pelvis's top centre. lean: the
# shoulders' x offset from the hips. na/fa: near/far arm (elbow, hand) from its shoulder. nl/fl: near/far leg
# (knee, ankle) from its hip. ns/fs: shoe shapes. head: the head's offset. face: an EXPRESSIONS key.
# ball: the ball's centre from the near hand (the game draws the ball there).
SHOES = {  # from the ankle: (dx, dy, label) with S upper, s sole
    "flat": "-1,0 S;0,0 S;1,0 S;2,0 S;-1,1 S;0,1 S;1,1 S;2,1 S;3,1 S;-1,2 s;0,2 s;1,2 s;2,2 s;3,2 s",
    "toe": "-1,0 S;0,0 S;1,0 S;0,1 S;1,1 S;2,1 S;1,2 S;2,2 s;3,2 s;2,3 s",
    "heel": "-1,0 S;0,0 S;1,0 S;-2,1 S;-1,1 S;0,1 S;1,1 S;-3,1 s;-2,2 s;-1,2 s",
    "tuck": "-1,0 S;0,0 S;1,0 S;2,0 S;-1,1 S;0,1 S;1,1 S;2,1 S;-1,2 s;0,2 s;1,2 s;2,2 s",
}

BASE = dict(hip=(16, 34), lean=0, head=(0, 0), face="normal", ns="flat", fs="flat", ball=(3, 1))


def P(**kw):
    d = dict(BASE)
    d.update(kw)
    return d


STAND = dict(nl=[(13, 40), (12, 43)], fl=[(19, 40), (20, 43)])
AIR = dict(air=True)
POSES = {
    # ready stance: knees soft, both hands in front of the belly
    "idle": [
        P(na=[(16, 31), (20, 33)], fa=[(21, 30), (24, 31)], ball=(4, -1), **STAND),
        P(hip=(16, 35), na=[(16, 32), (20, 34)], fa=[(21, 31), (24, 32)], ball=(4, -1), **STAND),
    ],
    # contact, passing, contact, passing; the arms swing against the legs
    "run": [
        P(lean=1, na=[(12, 30), (10, 32)], fa=[(22, 28), (24, 26)],
          nl=[(18, 39), (21, 43)], fl=[(13, 40), (10, 41)], fs="heel", ball=(3, 2)),
        P(hip=(16, 35), lean=1, na=[(14, 31), (17, 33)], fa=[(21, 30), (23, 30)],
          nl=[(16, 40), (16, 43)], fl=[(15, 40), (12, 40)], fs="heel", ball=(3, 1)),
        P(lean=1, na=[(19, 29), (22, 27)], fa=[(17, 30), (15, 32)],
          fl=[(20, 39), (22, 43)], nl=[(12, 40), (9, 41)], ns="heel", ball=(3, 2)),
        P(hip=(16, 35), lean=1, na=[(16, 31), (19, 32)], fa=[(20, 30), (22, 31)],
          fl=[(18, 40), (18, 43)], nl=[(13, 40), (10, 40)], ns="heel", ball=(3, 1)),
    ],
    # low and moving; the near hand pumps the ball at the front, the far arm guards
    "dribble": [
        P(hip=(16, 36), lean=1, head=(0, 1), na=[(18, 31), (22, 33)], fa=[(21, 29), (25, 28)],
          nl=[(18, 40), (20, 43)], fl=[(13, 41), (11, 42)], fs="heel", ball=(0, 7)),
        P(hip=(16, 37), lean=1, head=(0, 1), na=[(18, 32), (22, 35)], fa=[(21, 30), (25, 29)],
          nl=[(16, 41), (16, 43)], fl=[(15, 41), (13, 42)], fs="heel", ball=(0, 7)),
        P(hip=(16, 36), lean=1, head=(0, 1), na=[(18, 33), (22, 37)], fa=[(21, 29), (25, 28)],
          fl=[(20, 40), (21, 43)], nl=[(12, 41), (10, 42)], ns="heel", ball=(0, 7)),
        P(hip=(16, 37), lean=1, head=(0, 1), na=[(18, 32), (22, 35)], fa=[(21, 30), (25, 29)],
          fl=[(18, 41), (18, 43)], nl=[(14, 41), (12, 42)], ns="heel", ball=(0, 7)),
    ],
    # rising with the knees up, then falling with the legs reaching down
    "jump": [
        P(hip=(16, 35), na=[(20, 25), (24, 21)], fa=[(23, 23), (26, 20)], face="focus",
          nl=[(19, 38), (16, 41)], fl=[(21, 37), (19, 40)], ns="tuck", fs="tuck", ball=(2, -5), **AIR),
        P(hip=(16, 34), na=[(11, 27), (9, 24)], fa=[(22, 26), (25, 23)],
          nl=[(14, 40), (13, 42)], fl=[(19, 39), (20, 42)], ns="toe", fs="toe", ball=(3, 1), **AIR),
    ],
    # gather: knees bent, the ball held above the forehead
    "shoot_charge": [
        P(hip=(16, 36), head=(-2, 1), na=[(23, 27), (26, 17)], fa=[(25, 26), (28, 16)], face="focus",
          nl=[(13, 41), (12, 43)], fl=[(20, 41), (20, 43)], ball=(1, -7)),
    ],
    # release (the wrist flicks over), follow-through (the arm stays up, the hand hangs)
    "shoot": [
        P(hip=(16, 34), head=(-2, 0), na=[(23, 24), (27, 13)], fa=[(24, 26), (27, 22)], face="focus",
          nl=[(15, 40), (15, 42)], fl=[(18, 40), (18, 42)], ns="toe", fs="toe", ball=(2, -6), **AIR),
        P(hip=(16, 34), head=(-2, 0), na=[(23, 22), (28, 18)], fa=[(20, 29), (19, 33)],
          nl=[(15, 40), (14, 42)], fl=[(18, 40), (19, 42)], ns="toe", fs="toe", ball=(3, -6), **AIR),
    ],
    # pump fake: the ball snaps up to the forehead with the feet down, then back to the chest
    "fake": [
        P(hip=(16, 34), head=(-2, 0), na=[(22, 27), (26, 20)], fa=[(25, 26), (28, 20)], face="focus",
          nl=[(13, 40), (11, 43)], fl=[(20, 40), (21, 43)], ball=(1, -6)),
        P(hip=(16, 35), na=[(17, 31), (21, 29)], fa=[(22, 29), (25, 28)],
          nl=[(13, 40), (11, 43)], fl=[(20, 40), (21, 43)], ball=(3, -1)),
    ],
    # take-off with the ball cocked behind the head, the slam, hanging on the rim
    "dunk": [
        P(hip=(16, 35), lean=-1, na=[(10, 23), (8, 16)], fa=[(21, 27), (24, 29)], face="focus",
          nl=[(19, 38), (18, 42)], fl=[(15, 40), (13, 42)], ns="tuck", fs="toe", ball=(-1, -5), **AIR),
        P(hip=(15, 35), lean=1, head=(-2, 0), na=[(23, 22), (27, 12)], fa=[(21, 28), (23, 32)], face="shout",
          nl=[(16, 40), (13, 42)], fl=[(18, 40), (20, 42)], ns="heel", fs="toe", ball=(3, -2), **AIR),
        P(hip=(16, 34), head=(-2, 0), na=[(24, 21), (26, 10)], fa=[(20, 30), (21, 34)], face="shout",
          nl=[(15, 40), (13, 42)], fl=[(18, 40), (17, 42)], ns="toe", fs="toe", ball=(1, 3), **AIR),
    ],
    # lunge: weight on the front foot, the near arm reaches low; then the swipe
    "steal": [
        P(hip=(15, 37), lean=3, head=(1, 1), open=True, na=[(21, 31), (26, 32)], fa=[(18, 30), (14, 32)], face="focus",
          fl=[(21, 40), (23, 43)], nl=[(11, 41), (7, 43)], ball=(3, 0)),
        P(hip=(15, 37), lean=3, head=(1, 1), open=True, na=[(22, 33), (26, 37)], fa=[(17, 31), (13, 33)], face="shout",
          fl=[(21, 40), (23, 43)], nl=[(11, 41), (7, 43)], ball=(1, 4)),
    ],
    # leaving the floor with the arms going up, then airborne with both arms high
    "block": [
        P(hip=(16, 35), head=(-2, 0), open=True, na=[(22, 24), (25, 17)], fa=[(25, 23), (28, 20)], face="focus",
          nl=[(15, 40), (14, 42)], fl=[(19, 40), (19, 42)], ns="toe", fs="toe", ball=(1, -6), **AIR),
        P(hip=(16, 35), head=(-2, 0), open=True, na=[(23, 22), (26, 10)], fa=[(25, 22), (28, 15)], face="shout",
          nl=[(12, 39), (14, 42)], fl=[(17, 39), (19, 42)], ns="tuck", fs="tuck", ball=(1, -6), **AIR),
    ],
    # leaning sprint, the arms swept back
    "dash": [
        P(hip=(14, 36), lean=4, head=(0, 1), na=[(12, 28), (8, 28)], fa=[(15, 27), (11, 25)], face="focus",
          nl=[(19, 40), (22, 43)], fl=[(10, 40), (7, 40)], fs="heel", ball=(3, 1)),
        P(hip=(14, 36), lean=4, head=(0, 1), na=[(12, 29), (8, 30)], fa=[(15, 27), (11, 26)], face="focus",
          fl=[(19, 40), (21, 43)], nl=[(10, 40), (7, 41)], ns="heel", ball=(3, 1)),
    ],
    # charging (low, fists in), then the ball held high in both hands
    "super": [
        P(hip=(16, 37), head=(0, 1), na=[(12, 31), (16, 32)], fa=[(21, 32), (19, 34)], face="focus",
          nl=[(11, 41), (10, 43)], fl=[(21, 41), (22, 43)], ball=(3, -2)),
        P(hip=(16, 35), head=(-2, 0), na=[(23, 23), (26, 13)], fa=[(25, 22), (28, 13)], face="shout",
          nl=[(12, 40), (10, 43)], fl=[(20, 40), (22, 43)], ball=(3, -6)),
    ],
    # dizzy: slumped, arms hanging
    "stun": [
        P(hip=(16, 36), lean=-1, head=(-1, 2), na=[(13, 31), (13, 35)], fa=[(19, 31), (20, 35)], face="stun",
          nl=[(15, 41), (13, 43)], fl=[(17, 41), (19, 43)], ball=(0, 3)),
    ],
    # a jump with the fist punched high, then a fist pump at the chest
    "celebrate": [
        P(hip=(16, 34), head=(-2, 0), na=[(23, 22), (27, 10)], fa=[(17, 31), (14, 34)], face="happy",
          nl=[(14, 40), (13, 42)], fl=[(18, 40), (19, 42)], ns="toe", fs="toe", ball=(0, -5), **AIR),
        P(hip=(16, 35), na=[(20, 30), (24, 25)], fa=[(20, 31), (22, 34)], face="happy",
          nl=[(13, 40), (12, 43)], fl=[(20, 40), (21, 43)], ball=(0, -5)),
    ],
}
ANIMS = [  # name, fps, loop
    ("idle", 3, True), ("run", 10, True), ("dribble", 10, True), ("jump", 6, False), ("shoot_charge", 1, False),
    ("shoot", 10, False), ("fake", 10, False), ("dunk", 8, False), ("steal", 12, False), ("block", 10, False),
    ("dash", 12, True), ("super", 8, True), ("stun", 1, True), ("celebrate", 4, True),
]


def build_parts(pose, team, hair):
    """The pose's parts, back to front: (name, {(x, y): label}, ramp map, ring)."""
    hx, hy = pose["hip"]
    sx, sy = hx + pose["lean"], hy - 11
    parts = []
    near_sh, far_sh = (sx - 1, sy + 3), (sx + 3, sy + 2)
    near_hip, far_hip = (hx - 2, hy + 3), (hx + 2, hy + 3)

    def arm(root, pts):
        cells = {xy: "A" for xy in path_cells([root] + pts, ARM)}
        ex, ey = pts[-1]
        for dy in (-1, 0, 1, 2):  # a round 4x4 fist
            for dx in (-1, 0, 1, 2):
                if dx in (-1, 2) and dy in (-1, 2):
                    continue
                cells[(ex + dx, ey + dy)] = "A"
        if pose.get("open"):  # an open hand: two finger tips past the fist, towards the reach
            fx, fy = pts[-1][0] - pts[-2][0], pts[-1][1] - pts[-2][1]
            if abs(fy) >= abs(fx):
                step = -1 if fy < 0 else 1
                tip = ey - 2 if step < 0 else ey + 3
                for dx in (-1, 1):
                    cells[(ex + dx, tip)] = "A"
            else:
                tip = ex + 3 if fx > 0 else ex - 2
                for dy in (-1, 1):
                    cells[(tip, ey + dy)] = "A"
        return cells

    def leg(root, pts, shoe):
        cells = {xy: "L" for xy in path_cells([root] + pts, 3)}
        ax, ay = pts[-1]
        for (x, y) in list(cells):
            if y >= ay - 1 and abs(x - ax) <= 1:
                cells[(x, y)] = "K"  # sock
        for (dx, dy), ch in parse_overlay(SHOES[shoe]).items():
            cells[(ax + dx, ay + 1 + dy)] = ch
        return cells

    parts.append(("far_arm", arm(far_sh, pose["fa"]), "far", "full"))
    parts.append(("far_leg", leg(far_hip, pose["fl"], pose["fs"]), "far", "full"))
    parts.append(("near_leg", leg(near_hip, pose["nl"], pose["ns"]), "near", "full"))
    # Shorts: the pelvis and the top of each thigh, baggy.
    shorts = {}
    for y in range(hy - 1, hy + 3):
        for x in range(hx - 5, hx + 6):
            shorts[(x, y)] = "U"
    stripe = []
    for root, pts in ((far_hip, pose["fl"]), (near_hip, pose["nl"])):
        kx, ky = pts[0]
        rx, ry = root
        length = math.hypot(kx - rx, ky - ry) or 1
        end = (rnd(rx + (kx - rx) * min(1.0, 4.0 / length)), rnd(ry + (ky - ry) * min(1.0, 4.0 / length)))
        for xy in path_cells([root, end], 5):
            shorts[xy] = "U"
        stripe = path_cells([(rx, ry - 3), end], 1) if root == near_hip else stripe
    if team:
        for xy in stripe:
            if xy in shorts:
                shorts[xy] = "V"
    parts.append(("shorts", shorts, "near", "full"))
    # Torso: shoulders to the waist, 10 px wide, following the lean.
    torso = {}
    rows = list(range(sy, hy + 2))
    for i, y in enumerate(rows):
        t = i / max(1, len(rows) - 1)
        cx = sx + (hx - sx) * t
        half = 4 if i == 0 else 5
        left, right = rnd(cx - half), rnd(cx + half) - 1
        if i == len(rows) - 1:
            left, right = left + 1, right
        for x in range(left, right + 1):
            torso[(x, y)] = "T"
    if team:
        top = rows[0]
        for x in range(sx - 1, sx + 4):  # the neckline at the front
            if (x, top) in torso:
                torso[(x, top)] = "t"
        for (x, y) in list(torso):  # hem
            if y == rows[-1]:
                torso[(x, y)] = "t"
        digit = DIGITS[TEAMS[team]]
        for j, row in enumerate(digit):
            for i, bit in enumerate(row):
                if bit == "1":
                    xy = (rnd(sx + (hx - sx) * (j + 4) / len(rows)) + 1 + i, sy + 4 + j)
                    if xy in torso:
                        torso[xy] = "n"
    parts.append(("torso", torso, team or "bare", "full"))
    gx, gy = sx - 13 + pose["head"][0], sy - 19 + pose["head"][1]
    head = {(x + gx, y + gy): ch for (x, y), ch in head_cells(pose["face"]).items()}
    parts.append(("head", head, "near", "grid"))
    if hair:
        parts.append(("hair", {(x + gx, y + gy): ch for (x, y), ch in hair_cells(hair).items()}, "near", "grid"))
    parts.append(("near_arm", arm(near_sh, pose["na"]), "near", "full"))
    return parts


DIGITS = {
    3: ["111", "001", "011", "001", "111"],
    7: ["111", "001", "010", "010", "010"],
}

# label -> (ramp name, fixed index or None for auto shading)
LABELS = {
    "F": ("skin", None), "A": ("skin", None), "L": ("skin", None), "r": ("skin", 2), "m": ("skin", 3),
    "k": ("skin", 2), "e": ("eye", 1), "w": ("white", 1), "q": ("tongue", 1),
    "G": ("hair", 0), "H": ("hair", 1), "M": ("hair", 2), "D": ("hair", 3),
    "U": ("shorts", None), "V": ("TEAM", 1), "K": ("sock", None), "S": ("shoe", None), "s": ("sole", None),
    "T": ("TEAM", None), "t": ("trim", None), "n": ("trim", 0),
}


def ramp_of(label, team):
    name, idx = LABELS[label]
    if name == "TEAM":
        name = team
    return name, idx


def render(pose, team, hair):
    """RGBA image of one frame: team None draws the bare torso, hair None a bald head."""
    img = [[None] * W for _ in range(H)]
    ramp_at = [[None] * W for _ in range(H)]

    def put(x, y, colour, ramp=None):
        assert 0 <= x < W and 0 <= y < H, ("outside the frame", x, y)
        img[y][x] = colour
        ramp_at[y][x] = ramp

    for name, cells, side, ring in build_parts(pose, team, hair):
        if ring == "full":
            for (x, y) in cells:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if (nx, ny) not in cells:
                        put(nx, ny, OUT)
        for (x, y), ch in cells.items():
            if ch == "O":
                put(x, y, OUT)
                continue
            if name == "torso" and not team and ch == "T":
                rname, idx = "skin", None  # the body layer's bare torso, under the jersey
            else:
                rname, idx = ramp_of(ch, team)
            ramp = RAMPS[rname]
            if idx is None:
                # Shading looks only at the part's own shape, so it never depends on the team or the hair.
                def same(px, py):
                    return cells.get((px, py)) not in (None, "O")
                right, down = not same(x + 1, y), not same(x, y + 1)
                up, left = not same(x, y - 1), not same(x - 1, y)
                idx = 1
                if right and down:
                    idx = 3 if not (up or left) else 2
                elif right or down:
                    idx = 2
                elif up and left:
                    idx = 0
                if side == "far":
                    idx = 2
            put(x, y, ramp[idx], rname)
    # Close the silhouette.
    for y in range(H):
        for x in range(W):
            if img[y][x] is None or img[y][x] == OUT:
                continue
            assert 0 < x < W - 1 and 0 < y < H - 1, ("fill on the frame edge", x, y)
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if img[ny][nx] is None:
                    img[ny][nx] = OUT
                    ramp_at[ny][nx] = None
    # Selective outline: a silhouette pixel on the lit side of a fill takes the fill's deepest shade.
    lit = []
    for y in range(H):
        for x in range(W):
            if img[y][x] != OUT or ramp_at[y][x] is not None:
                continue
            for dx, dy in ((1, 0), (0, 1)):
                ix, iy, ox, oy = x + dx, y + dy, x - dx, y - dy
                if ix < W and iy < H and ramp_at[iy][ix] not in (None, "eye", "white", "tongue", "trim") \
                        and (ox < 0 or oy < 0 or img[oy][ox] is None):
                    lit.append((x, y, RAMPS[ramp_at[iy][ix]][3]))
                    break
    for x, y, c in lit:
        img[y][x] = c
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for y in range(H):
        for x in range(W):
            if img[y][x] is not None:
                out.putpixel((x, y), hexc(img[y][x]))
    return out


# ---------------------------------------------------------------- sheets and layers
COLUMNS = max(len(POSES[a]) for a, _, _ in ANIMS)
SHEET = (COLUMNS * W, len(ANIMS) * H)


def frames():
    """(row, column, anim, index, pose) of every frame in the sheet."""
    for row, (anim, _, _) in enumerate(ANIMS):
        for i, pose in enumerate(POSES[anim]):
            yield row, i, anim, i, pose


def diff(top, base, what):
    """The pixels where `top` differs from `base` (all opaque: a layer only ever adds)."""
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    a, b = top.load(), base.load()
    for y in range(H):
        for x in range(W):
            if a[x, y] != b[x, y]:
                assert a[x, y][3] == 255, (what, "a layer would erase a pixel", x, y)
                out.putpixel((x, y), a[x, y])
    return out


def build():
    """{layer name: sheet}. Every team/hair combination is checked against the full render."""
    sheets = {"body": Image.new("RGBA", SHEET, (0, 0, 0, 0))}
    for team in TEAMS:
        sheets["jersey_" + team] = Image.new("RGBA", SHEET, (0, 0, 0, 0))
    for style in HAIR_STYLES:
        sheets["hair_" + style] = Image.new("RGBA", SHEET, (0, 0, 0, 0))
    for row, col, anim, i, pose in frames():
        at = (col * W, row * H)
        body = render(pose, None, None)
        if not pose.get("air"):
            assert any(body.getpixel((x, H - 1))[3] for x in range(W)), ("feet are off the bottom row", anim, i)
        sheets["body"].alpha_composite(body, at)
        dressed = {}
        for team in TEAMS:
            dressed[team] = render(pose, team, None)
            sheets["jersey_" + team].alpha_composite(diff(dressed[team], body, team), at)
        for style in HAIR_STYLES:
            layers = {team: diff(render(pose, team, style), dressed[team], style) for team in TEAMS}
            first = layers[list(TEAMS)[0]]
            for team, layer in layers.items():
                assert layer.tobytes() == first.tobytes(), ("the hair layer depends on the team", anim, i, style)
            sheets["hair_" + style].alpha_composite(first, at)
            for team in TEAMS:
                comp = body.copy()
                comp.alpha_composite(diff(dressed[team], body, team))
                comp.alpha_composite(first)
                assert comp.tobytes() == render(pose, team, style).tobytes(), ("layers do not composite", anim, i)
    for name, im in sheets.items():
        check_palette(name, im)
    return sheets


def check_palette(name, im):
    for _, p in im.getcolors(1 << 20):
        if p[3] not in (0, 255):
            sys.exit(f"{name}: half-transparent pixel {p}")
        if p[3] and p not in PALETTE:
            sys.exit(f"{name}: colour {p} is in neither upl_core_v1 nor upl_avatar_v1")


def frame_data():
    """The frames JSON: layout, origin, layers, key ramps and per-frame hand (ball centre) offsets."""
    res = "res://assets/minigames/basketball/athlete_chibi/" + PREFIX + "%s.png"
    anims = {}
    for row, (anim, fps, loop) in enumerate(ANIMS):
        hands, palms, air = [], [], []
        for pose in POSES[anim]:
            ex, ey = pose["na"][-1]
            bx, by = pose["ball"]
            palms.append([ex - ORIGIN[0], ey - ORIGIN[1]])
            hands.append([ex + bx - ORIGIN[0], ey + by - ORIGIN[1]])
            air.append(bool(pose.get("air")))
        anims[anim] = {"row": row, "start": 0, "count": len(POSES[anim]), "fps": fps, "loop": loop,
                       "hand": hands, "palm": palms, "airborne": air}
    return {
        "frame": [W, H],
        "columns": COLUMNS,
        "rows": len(ANIMS),
        "sheet": list(SHEET),
        "origin": list(ORIGIN),
        "origin_note": "Frame pixel (16, 48): the bottom centre of the frame, on the ground between the feet. Frames "
                       "face right; mirror the sprite (and negate hand/palm x) to face left. Airborne frames are "
                       "poses only: the game lifts the sprite.",
        "hand_note": "hand: where the ball's centre goes, relative to the origin (x right, y down), for a 12x12 "
                     "ball. palm: the centre of the near (ball) fist. In dribble, hand is the ball at the palm; "
                     "the game bounces it between there and the floor. The ball is never drawn in the sheets.",
        "layers": {"order": ["body", "jersey", "hair"], "body": res % "body",
                   "jersey": {team: res % ("jersey_" + team) for team in TEAMS},
                   "hair": {style: res % ("hair_" + style) for style in HAIR_STYLES}},
        "hair_styles": HAIR_STYLES,
        "skin_key": SKIN,
        "hair_key": HAIR,
        "swap_note": "Skin and hair use the paperdoll's key ramps (avatar_catalog.tres skin_key / hair_key); "
                     "the paperdoll swap shader recolours them. Jersey numbers: " +
                     ", ".join(f"{t} {n}" for t, n in TEAMS.items()) + ".",
        "anims": anims,
    }


def json_text(data):
    lines = ["{"]
    items = list(data.items())
    for k, (key, value) in enumerate(items):
        end = "," if k < len(items) - 1 else ""
        if key == "anims":
            lines.append('  "anims": {')
            names = list(value)
            for j, name in enumerate(names):
                lines.append("    %s: %s%s" % (json.dumps(name), json.dumps(value[name]), "," if j < len(names) - 1 else ""))
            lines.append("  }" + end)
        else:
            lines.append("  %s: %s%s" % (json.dumps(key), json.dumps(value, ensure_ascii=False), end))
    lines.append("}")
    return "\n".join(lines) + "\n"


def png_bytes(im):
    buf = io.BytesIO()
    im.save(buf, "PNG")
    return buf.getvalue()


def same_file(path, on_disk, built):
    """PNGs are compared by their pixels, not their bytes: zlib builds differ between platforms (CI runs Linux)."""
    if on_disk == built:
        return True
    if not path.endswith(".png"):
        return False
    a = Image.open(io.BytesIO(on_disk))
    b = Image.open(io.BytesIO(built))
    if a.size != b.size or a.convert("RGBA").tobytes() != b.convert("RGBA").tobytes():
        print("pixels differ: " + os.path.relpath(path, ROOT), file=sys.stderr)
        return False
    return True


def outputs(sheets):
    """{absolute path: bytes} of the runtime files."""
    files = {os.path.join(RUNTIME, PREFIX + name + ".png"): png_bytes(im) for name, im in sheets.items()}
    files[FRAMES_JSON] = json_text(frame_data()).encode("utf-8")
    return files


# ---------------------------------------------------------------- review
FONT = {  # 3x5
    "A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
    "E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
    "I": "111010010010111", "J": "001001001101010", "K": "101110100110101", "L": "100100100100111",
    "M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
    "R": "110101110101101", "S": "011100010001110", "T": "111010010010010", "U": "101101101101111",
    "V": "101101101101010", "W": "101101101111101", "Y": "101101010010010", "_": "000000000000111",
    " ": "000000000000000",
}
LOOKS = {  # review looks: (skin tone, hair style, hair colour)
    "a": ("skin_light", "short", "hair_black"),
    "b": ("skin_tan", "ponytail", "hair_dark_brown"),
}
BG = hexc(CORE["vegetation_1"])


def text(im, x, y, label, c):
    for ch in label.upper():
        for i, bit in enumerate(FONT[ch]):
            if bit == "1":
                im.putpixel((x + i % 3, y + i // 3), c)
        x += 4


def dress(sheets, team, skin, style, colour):
    comp = sheets["body"].copy()
    comp.alpha_composite(sheets["jersey_" + team])
    comp.alpha_composite(sheets["hair_" + style])
    comp = paperdoll.swap(comp, SKIN, paperdoll.SKIN_TONES[skin])
    return paperdoll.swap(comp, HAIR, paperdoll.HAIR_COLOURS[colour])


def pose_sheet(sheets):
    """Every animation in a row, red with look a and green with look b."""
    groups = [dress(sheets, "red", *LOOKS["a"]), dress(sheets, "green", *LOOKS["b"])]
    label_w, gap, pad = 58, 8, 4
    group_w = COLUMNS * (W + 2)
    im = Image.new("RGBA", (label_w + len(groups) * (group_w + gap) + pad, pad + len(ANIMS) * (H + 4)), BG)
    for row, (anim, _, _) in enumerate(ANIMS):
        y = pad + row * (H + 4)
        text(im, pad, y + 22, anim, hexc(N4))
        for g, sheet in enumerate(groups):
            for col in range(len(POSES[anim])):
                cell = sheet.crop((col * W, row * H, (col + 1) * W, (row + 1) * H))
                im.alpha_composite(cell, (label_w + g * (group_w + gap) + col * (W + 2), y))
    return im


def look_sheet(sheets):
    """The six hair styles in different skin tones and hair colours, both teams: idle, shoot, block, celebrate."""
    tones = ["skin_light", "skin_medium", "skin_tan"]
    colours = ["hair_black", "hair_dark_brown", "hair_brown", "hair_blonde", "hair_grey", "hair_red"]
    cells = [("idle", 0), ("shoot", 0), ("block", 1), ("celebrate", 0)]
    rows = {a: r for r, (a, _, _) in enumerate(ANIMS)}
    im = Image.new("RGBA", (4 + len(HAIR_STYLES) * (len(cells) * (W + 2) + 6), 4 + 2 * (H + 4)), BG)
    for k, style in enumerate(HAIR_STYLES):
        for t, team in enumerate(TEAMS):
            sheet = dress(sheets, team, tones[(k + t) % 3], style, colours[(k + 3 * t) % 6])
            for c, (anim, i) in enumerate(cells):
                cell = sheet.crop((i * W, rows[anim] * H, (i + 1) * W, (rows[anim] + 1) * H))
                im.alpha_composite(cell, (4 + k * (len(cells) * (W + 2) + 6) + c * (W + 2), 4 + t * (H + 4)))
    return im


def write_review(sheets):
    os.makedirs(REVIEW, exist_ok=True)
    for name, im in sheets.items():
        flat = Image.new("RGBA", im.size, BG)
        flat.alpha_composite(im)
        flat.save(os.path.join(REVIEW, PREFIX + name + "_1x.png"))
        flat.resize((im.width * 4, im.height * 4), Image.NEAREST).save(os.path.join(REVIEW, PREFIX + name + "_4x.png"))
    poses = pose_sheet(sheets)
    poses.resize((poses.width * 4, poses.height * 4), Image.NEAREST).save(os.path.join(REVIEW, "chibi_poses_4x.png"))
    looks = look_sheet(sheets)
    looks.resize((looks.width * 4, looks.height * 4), Image.NEAREST).save(os.path.join(REVIEW, "chibi_looks_4x.png"))


def main():
    check = "--check" in sys.argv[1:]
    sheets = build()
    files = outputs(sheets)
    if check:
        stale = []
        for path, data in files.items():
            try:
                with open(path, "rb") as f:
                    if not same_file(path, f.read(), data):
                        stale.append(path)
            except OSError:
                stale.append(path)
        for path in stale:
            print("stale or missing: " + os.path.relpath(path, ROOT), file=sys.stderr)
        print(json.dumps({"ok": not stale, "checked": len(files)}))
        return 1 if stale else 0
    for path, data in files.items():
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
    write_review(sheets)
    print(json.dumps({"ok": True, "sheets": sorted(sheets), "size": list(SHEET)}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
