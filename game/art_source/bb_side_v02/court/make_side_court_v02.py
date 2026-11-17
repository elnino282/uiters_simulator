"""Side-view court set v02 (G8R): the one-screen 1v1 court at the 64x96 athlete scale, drawn in code.

Code-drawn pixel art (no image model, no paid API), at the owner's request; adapted from
bb_side_court_v01/make_side_court.py (v01 stays untouched). The owner rejected v01 because the athletes were tiny
next to the court and the buildings, the rim sat low and was hard to read, the ball was small, and the busy
background did not match the simpler characters. v02 therefore:
  - puts the rims high (150 px above the floor) and draws them big: a 30 px orange ring seen as a thin ellipse,
    a 22 px rope net, a white backboard with a red border and target square on a grey lattice pole;
  - pushes the campus back: Toa C, its trees and the hedge are smaller, flatter (3 tones, no ink outlines) and
    cooler than the props, the court is calm green with white lines;
  - draws a 16 px ball, bigger shadows and new effects at the new scale.
The court behind Toa C (game/references/basketball/uit_court_1_reference.png, viewed, not traced). No real signs.

Screen layout (640x360, the camera does not move): the athletes' feet line is y = 316, the court runs from x = 20
to 620 on it, the rims are centred at (58, 166) and (582, 166). The court is seen slightly from above: one floor
unit of depth is K = 30/170 screen px, the court's depth centre is the feet line (the hoops stand there), the far
sideline is y = 286 and the near one y = 346; verticals converge a little (the scale is exact on the feet line).
The three-point line is a circle of 190 floor units round each rim (it crosses the feet line 190 px from the rim)
with straight corner lines.

Runtime sprites (game/assets/minigames/basketball/side_v02, prefix bb_side_v02_), positions and anchors in
game/data/minigames/basketball/side_court_v02.json:
    bg_sky, bg_campus, bg_trees (2 sway frames), bg_court, bg_pavement   the background, back to front
    hoop_back, hoop_front (4 frames: rest + 3 net swish)                 the left hoop; mirror for the right
    ball (4 frames), ball_shadow, athlete_shadow
    fx_flame (4), fx_score_burst (4), fx_dust (4), fx_stun_stars (4), fx_arc_dot

Every colour is read from game/art_source/palettes/upl_core_v1.json; the script stops on any other colour or a
half-transparent pixel. Two runs give byte-identical files.

    python make_side_court_v02.py            # write the sprites, the JSON, missing manifests and the review images
    python make_side_court_v02.py --check    # rebuild in memory; exit 1 if a sprite or the JSON on disk differs
"""
from PIL import Image
import io
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
RUNTIME = os.path.join(ROOT, "game/assets/minigames/basketball/side_v02")
COURT_JSON = os.path.join(ROOT, "game/data/minigames/basketball/side_court_v02.json")
MANIFESTS = os.path.join(ROOT, "docs/art/manifests")
REVIEW = os.path.join(HERE, "review")
PREFIX = "bb_side_v02_"
RES = "res://assets/minigames/basketball/side_v02/%s.png"


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


with open(os.path.join(ROOT, "game/art_source/palettes/upl_core_v1.json"), encoding="utf-8") as _f:
    PAL = {c["name"]: hexc(c["hex"]) for c in json.load(_f)["colors"]}
OUT, DEEP = PAL["outline"], PAL["deep_shade"]
N1, N2, N3, N4 = (PAL["neutral_%d" % i] for i in (1, 2, 3, 4))
V1, V2, V3, V4 = (PAL["vegetation_%d" % i] for i in (1, 2, 3, 4))
E1, E2, E3, E4 = (PAL["earth_%d" % i] for i in (1, 2, 3, 4))
C1, C2, C3 = (PAL["cool_%d" % i] for i in (1, 2, 3))
R1, R2, R3 = (PAL["warm_%d" % i] for i in (1, 2, 3))
CLEAR = (0, 0, 0, 0)

# ---------------------------------------------------------------- locked layout (the core sim uses the same)
SW, SH = 640, 360
FLOOR_Y = 316
COURT_X = (20, 620)
CENTRE_X = 320
RIM_HEIGHT = 150
RIMS = [(58, FLOOR_Y - RIM_HEIGHT), (582, FLOOR_Y - RIM_HEIGHT)]
RIM_HALF = 15
NET_DEPTH = 22
THREE = 190
# Depth: the far and near sidelines, the court surface rows [264, 350) and the pavement rows [350, 360).
FAR_Y, NEAR_Y = 286, 346
SURFACE = (264, 350)
PAVE = (350, 360)
HALF_WIDTH = 170.0  # floor units from the depth centre to a sideline
K = (NEAR_Y - FLOOR_Y) / HALF_WIDTH  # screen px per floor unit of depth
KEY_HALF = 69       # the key's half width (floor units of depth)
FT_X = 187          # the free-throw line (x on the floor, left end)
FT_R = 50           # free-throw circle radius
CORNER = 140        # |depth| of the three-point corner lines
CIRCLE_R = 50       # centre circle radius
HUD_TOP, HUD_BOTTOM = (0, 44), (336, 360)
ATHLETE_ORIGIN = (32, 92)  # in the 64x96 athlete frame (bb_side_v02/athlete/make_athlete_v02.py)

# Background rows.
B_TOP = 100         # Toa C's parapet
U_TOP = 106         # the upper floors start
FLOOR_H = 32
G_TOP = 202         # the blue ground floor
HEDGE = (232, 254)  # the hedge's crest (about) and its foot
WALK = (255, 263)   # the paved walk between the hedge and the court
# Trees: trunk x, crown centre x and y, crown radii, trunk width. The two outer ones stand behind the hoops so the white
# board and net read against dark leaves.
# The outer trunks hide behind the lattice posts.
TREES = [(14, 46, 146, 58, 54, 4), (178, 176, 102, 50, 44, 3), (322, 324, 92, 46, 40, 3), (466, 468, 104, 50, 44, 3),
         (626, 594, 146, 58, 54, 4)]

# Hoop (left; screen coordinates). The right hoop is the mirror image about x = 320.
POLE = (4, 15)          # the lattice post's outer rails (outline at 3 and 16)
POLE_TOP = 112
BOARD = (25, 42, 115, 177)  # backboard box incl. its outline: x0, x1, top, bottom (inclusive)
FACE = (28, 41)         # the board's white face columns
TARGET = (31, 38, 148, 164)
SWISH = [(0, 0.0, 0.0), (4, 0.0, -2.0), (2, 3.0, -1.0), (1, -2.0, 0.0)]  # extra depth, sway, bottom half delta


def noise(x, y, seed=0):
    """A fixed hash of a pixel: 0..255."""
    h = (x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFF


def persp(y):
    """Horizontal scale of the floor at screen row y (exactly 1 on the feet line)."""
    return 1.0 + 0.0008 * (y - FLOOR_Y)


class Canvas:
    def __init__(self, w=SW, h=SH, fill=CLEAR):
        self.im = Image.new("RGBA", (w, h), fill)
        self.px = self.im.load()
        self.w, self.h = w, h

    def put(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = c

    def get(self, x, y):
        return self.px[x, y] if 0 <= x < self.w and 0 <= y < self.h else CLEAR

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, c)


def alpha_box(im):
    return im.getchannel("A").getbbox()


def union_box(ims):
    boxes = [alpha_box(im) for im in ims]
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


def sheet(frames):
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), CLEAR)
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


# ---------------------------------------------------------------- background
def sky_layer():
    c = Canvas(SW, SURFACE[0], C3)
    for cx, cy, w in ((96, 60, 30), (300, 54, 44), (528, 64, 26)):  # flat, pale clouds under the HUD band
        for dx in range(-w, w + 1):
            h = int(3.0 * math.sqrt(max(0.0, 1 - (dx / w) ** 2)) + 0.5)
            for dy in range(-h, 1):
                c.put(cx + dx, cy + dy, N4)
    return c.im


def building(c):
    """Toa C, set back: pale walls, flat window bands and the blue ground floor; no ink outlines."""
    c.rect(0, B_TOP, SW - 1, G_TOP - 1, N3)
    c.rect(0, B_TOP, SW - 1, B_TOP, N4)
    c.rect(0, U_TOP - 1, SW - 1, U_TOP - 1, N2)
    bay = 48
    for k in range(3):
        top = U_TOP + k * FLOOR_H
        if k:
            c.rect(0, top - 1, SW - 1, top - 1, N2)  # floor slab
            c.rect(0, top, SW - 1, top, N4)
        for bx in range(-10, SW, bay):
            for i in range(2):  # two windows per bay
                x0, y0 = bx + 9 + i * 18, top + 9
                c.rect(x0 - 1, y0 - 1, x0 + 14, y0 + 14, N2)
                c.rect(x0, y0, x0 + 13, y0 + 13, C2)
                c.rect(x0, y0, x0 + 13, y0 + 1, C1)
                c.rect(x0 + 7, y0, x0 + 7, y0 + 13, N2)
                for j in range(3):
                    c.put(x0 + 2 + j, y0 + 7 - j, C3)
                c.rect(x0 - 1, y0 + 14, x0 + 14, y0 + 14, N4)  # sill
            c.rect(bx, U_TOP, bx + 2, G_TOP - 1, N3)
            c.rect(bx, U_TOP, bx, G_TOP - 1, N4)
            c.rect(bx + 2, U_TOP, bx + 2, G_TOP - 1, N2)
    # The blue ground floor: a lit ledge, its shadow, columns and dark windows.
    c.rect(0, G_TOP, SW - 1, HEDGE[1], C2)
    c.rect(0, G_TOP, SW - 1, G_TOP + 2, C3)
    c.rect(0, G_TOP + 3, SW - 1, G_TOP + 5, C1)
    for bx in range(-10, SW, bay):
        c.rect(bx, G_TOP + 6, bx + 3, HEDGE[1], C3)
        c.rect(bx + 4, G_TOP + 6, bx + 4, HEDGE[1], C1)
        x0, y0 = bx + 12, G_TOP + 14
        c.rect(x0, y0, x0 + 27, y0 + 22, C1)
        c.rect(x0, y0, x0 + 27, y0, N1)
        for k in range(7, 27, 7):
            c.rect(x0 + k, y0 + 1, x0 + k, y0 + 22, N1)


def trunks(c):
    for tx, ccx, cy, rx, ry, tw in TREES:
        for y in range(cy, WALK[0] + 4):
            for dx in range(tw):
                x = tx + dx - tw // 2
                c.put(x, y, N1 if dx == 0 else (E1 if dx < tw - 1 else DEEP))
        if tx == ccx or abs(tx - ccx) < 8:  # a fork into the crown, so the crown does not sit on a bare stick
            fork = cy + ry + 2
            for k in range(22):
                for s in (-1, 1):
                    x = tx + s * (1 + k // 3) - (1 if s < 0 else 0)
                    c.put(x, fork - k, E1)
                    c.put(x + (1 if s > 0 else -1), fork - k, DEEP if s > 0 else N1)
        for k in range(1, 4):  # the pit's roots
            c.put(tx - tw // 2 - k, WALK[0] + 3, E1)
            c.put(tx + tw - tw // 2 - 1 + k, WALK[0] + 3, E1)


def bush(c, cx, cy, r):
    for y in range(int(cy - r) - 1, int(cy + r * 0.6) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            d = math.hypot(x + 0.5 - cx, (y + 0.5 - cy) * 1.1)
            wob = 0.92 + 0.08 * math.sin(math.atan2(y - cy, x - cx) * 7)
            if d > r * wob:
                continue
            lit = (-(x + 0.5 - cx) * 0.62 - (y + 0.5 - cy) * 0.78) / r + (noise(x, y, 13) - 128) / 700.0
            c.put(x, y, V3 if lit > 0.35 else V2 if lit > -0.3 else V1)


def hedge_and_walk(c):
    for x in range(SW):
        crest = HEDGE[0] + noise(x // 4, 0, 6) % 3 - (1 if (x // 9) % 2 == 0 else 0)
        for y in range(crest, HEDGE[1] + 1):
            n = noise(x, y, 7)
            if y < crest + 2:
                col = V3 if n < 90 else V2
            elif y < crest + 6:
                col = V2 if n < 200 else V1
            else:
                col = V1 if n > 24 else V2
            c.put(x, y, col)
    for bx in (122, 252, 392, 520):  # round bushes on the hedge, away from the hoops
        bush(c, bx, HEDGE[0] - 2, 11)
    c.rect(0, WALK[0], SW - 1, WALK[0], N3)  # kerb top
    for y in range(WALK[0] + 1, WALK[1]):
        for x in range(SW):
            col = N2
            if (x + (y - WALK[0] > 3) * 16) % 32 == 0:
                col = N3
            elif noise(x, y, 11) < 8:
                col = N1
            c.put(x, y, col)
    c.rect(0, WALK[1], SW - 1, WALK[1], N1)
    trunk_feet(c)


def trunk_feet(c):
    for tx, ccx, cy, rx, ry, tw in TREES:  # trunks stand on the walk, in front of the hedge
        for y in range(HEDGE[0] - 4, WALK[0] + 3):
            for dx in range(tw):
                x = tx + dx - tw // 2
                c.put(x, y, N1 if dx == 0 else (E1 if dx < tw - 1 else DEEP))


def campus_layer():
    c = Canvas()
    building(c)
    trunks(c)
    hedge_and_walk(c)
    return c.im


def crown(c, tx, cy, rx, ry, sway):
    """A crown of a few big leaf clumps in three flat tones, lit from the upper left; its underside is cool and
    dark. sway = 1 nudges the upper clumps one pixel right (the second frame of the sway loop)."""
    clumps = [(0.0, 0.0, min(rx, ry) * 0.6)]
    for k in range(8 + int(rx / 5)):
        a = (noise(tx, k, 16) / 255.0) * 2 * math.pi
        d = 0.35 + 0.55 * (noise(tx, k, 17) / 255.0)
        clumps.append((math.cos(a) * rx * d * 0.78, math.sin(a) * ry * d * 0.72,
                       min(rx, ry) * (0.34 + 0.16 * noise(tx, k, 18) / 255.0)))
    clumps = [(ccx + (sway if ccy < ry * 0.15 else 0) + (sway if ccy < -ry * 0.35 else 0), ccy, cr)
              for ccx, ccy, cr in clumps]
    for y in range(int(cy - ry) - 4, int(cy + ry) + 4):
        if y < HUD_TOP[1]:
            continue
        for x in range(int(tx - rx) - 4, int(tx + rx) + 5):
            best = None
            for ccx, ccy, cr in clumps:
                d = math.hypot(x + 0.5 - tx - ccx, (y + 0.5 - cy - ccy) * 1.12) / cr
                if d < 1 and (best is None or ccy > best[2]):
                    lit = ((x + 0.5 - tx - ccx) * -0.62 + (y + 0.5 - cy - ccy) * -0.78) / cr
                    best = (d, lit, ccy)
            if best is None:
                continue
            d, lit, _ = best
            lit -= 0.45 * (y - cy) / ry
            lit += (noise(x, y, 8) - 128) / 2400.0
            if lit > 0.42:
                col = V3
            elif lit > -0.25:
                col = V2
            elif lit > -0.95:
                col = V1
            else:
                col = C1
            c.put(x, y, col)


def trees_frames():
    frames = []
    for sway in (0, 1):
        c = Canvas()
        for tx, ccx, cy, rx, ry, tw in TREES:
            crown(c, ccx, cy, rx, ry, sway)
        frames.append(c.im)
    return frames


def ring(dx, dz, r, p=1.0):
    """Is a floor point on a circle of radius r? The test is one screen pixel thick (8-connected)."""
    d = math.hypot(dx, dz)
    if d == 0:
        return False
    return abs(d - r) < 0.5 * max(abs(dx / d) * p, abs(dz / d) / K)


def on_line(X, Z, y, p):
    if not FAR_Y <= y <= NEAR_Y:
        return False
    zr = 0.5 / K
    if y in (FAR_Y, NEAR_Y) and COURT_X[0] <= X < COURT_X[1] + 1:
        return True
    for bx in COURT_X:
        if bx <= X < bx + 1:
            return True
    if CENTRE_X <= X < CENTRE_X + 1:
        return True
    if ring(X - CENTRE_X - 0.5, Z, CIRCLE_R, p):
        return True
    rim = RIMS[0][0]
    corner_x = rim + math.sqrt(THREE ** 2 - CORNER ** 2)
    for end in (0, 1):
        ax = X if end == 0 else SW - X  # mirror the right end onto the left
        if ax < COURT_X[0]:
            continue
        if ax <= FT_X + 1 and abs(abs(Z) - KEY_HALF) < zr:
            return True
        if FT_X <= ax < FT_X + 1 and abs(Z) <= KEY_HALF:
            return True
        if ax > FT_X + 1 and ring(ax - FT_X - 0.5, Z, FT_R, p):
            return True
        if ax <= corner_x and abs(abs(Z) - CORNER) < zr:
            return True
        if ax > rim and abs(Z) <= CORNER + zr and ring(ax - rim, Z, THREE, p):
            return True
        for hx in (98, 124, 150):  # lane marks
            if hx <= ax < hx + 2 and KEY_HALF + zr <= abs(Z) < KEY_HALF + 18:
                return True
    return False


def court_layer():
    c = Canvas()
    for y in range(SURFACE[0], SURFACE[1]):
        p = persp(y + 0.5)
        Z = (y + 0.5 - FLOOR_Y) / K
        for x in range(SW):
            if y == SURFACE[0]:
                c.put(x, y, V1)  # the court's back edge, in the kerb's shade
                continue
            X = CENTRE_X + (x + 0.5 - CENTRE_X) / p
            n = noise(x, y, 21)
            col = V2
            if n < 3:
                col = V1
            elif n < 5:
                col = V3
            if on_line(X, Z, y, p):
                col = N3 if noise(x, y, 24) < 14 else N4
            c.put(x, y, col)
    return c.im


def pavement_layer():
    c = Canvas()
    y0 = PAVE[0]
    c.rect(0, y0, SW - 1, y0, N1)      # the court's front lip
    c.rect(0, y0 + 1, SW - 1, y0 + 1, N3)  # the kerb, lit
    for y in range(y0 + 2, PAVE[1]):
        for x in range(SW):
            col = N2
            if (x + 24) % 64 == 0:
                col = N1
            elif (x + 24) % 64 == 1 or noise(x, y, 31) < 10:
                col = N3
            c.put(x, y, col)
    return c.im


# ---------------------------------------------------------------- hoop (left, screen coordinates)
RX, RY = float(RIMS[0][0]), float(RIMS[0][1])


def rim_cells():
    """The rim as an ellipse ring 30 px wide, 2 px thick, with its ink outline: {(x, y): colour}."""
    cells = {}

    def e(x, y, a, b):
        return ((x + 0.5 - RX) / a) ** 2 + ((y + 0.5 - RY) / b) ** 2

    ring_px = set()
    for y in range(int(RY) - 8, int(RY) + 8):
        for x in range(int(RX) - RIM_HALF - 3, int(RX) + RIM_HALF + 3):
            if e(x, y, RIM_HALF, 4.0) <= 1.0 and e(x, y, RIM_HALF - 2, 2.0) > 1.0:
                ring_px.add((x, y))
    for (x, y) in ring_px:
        front = y >= RY
        right = x + 0.5 > RX + 5
        if front:
            first = (x, y - 1) not in ring_px
            col = (R2 if right else R3) if first else (R1 if right else R2)
        else:
            first = (x, y - 1) not in ring_px
            col = R2 if first else R1
        cells[(x, y)] = col
    cells[(int(RX) - 9, int(RY) + 2)] = E4  # a glint on the near lip
    cells[(int(RX) - 8, int(RY) + 2)] = E4
    for (x, y) in list(ring_px):
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) in ring_px or (nx, ny) in cells:
                continue
            if e(nx, ny, RIM_HALF - 2, 2.0) <= 1.0:
                continue  # the hole stays open
            cells[(nx, ny)] = OUT
    return cells


def net(c, depth_extra, sway, bottom_delta, front):
    """The rope net: two crossing families of cords narrowing to a hem. The front cords are white, the back ones
    grey (and on the back layer)."""
    top = int(RY) + (4 if front else 0)
    bottom = int(RY) + NET_DEPTH + depth_extra
    n = 4
    for y in range(top, bottom + 1):
        t = (y - int(RY)) / float(bottom - int(RY))
        half = (RIM_HALF - 2.0) - (5.0 - bottom_delta) * t ** 1.2
        cx = RX + sway * t * t
        left, right = cx - half, cx + half
        if y == bottom:
            for x in range(int(math.floor(left)), int(math.floor(right)) + 1):
                c.put(x, y, (N4 if x % 2 else N3) if front else N2)
            continue
        for i in range(n):
            u = i / float(n) + (0.0 if front else 0.5 / n)
            for pos in ((u + t * 0.6) % 1.0, (u - t * 0.6) % 1.0):
                x = int(math.floor(left + (right - left) * pos))
                if front:
                    c.put(x, y, N4 if x + 0.5 < cx + half * 0.35 else N3)
                elif c.get(x, y)[3] == 0:
                    c.put(x, y, N2)
        if front:  # the net's silhouette edges
            c.put(int(math.floor(left)), y, N3)
            c.put(int(math.floor(right)), y, N3)


def hoop_back_layer():
    c = Canvas()
    x0, x1 = POLE
    # Base: a box frame on the court round the post's foot (the near bar in front of the foot).
    c.rect(0, FLOOR_Y - 5, 30, FLOOR_Y + 2, OUT)
    c.rect(1, FLOOR_Y - 4, 29, FLOOR_Y - 4, N4)
    c.rect(1, FLOOR_Y - 3, 29, FLOOR_Y - 3, N2)
    c.rect(2, FLOOR_Y - 2, 28, FLOOR_Y - 1, CLEAR)
    c.rect(1, FLOOR_Y, 29, FLOOR_Y, N3)
    c.rect(1, FLOOR_Y + 1, 29, FLOOR_Y + 1, N2)
    for x in (1, 29):
        c.rect(x, FLOOR_Y - 2, x, FLOOR_Y - 1, N3)
    # Lattice post: two rails, rungs and zigzag braces; open in between.
    c.rect(x0 - 1, POLE_TOP - 2, x1 + 1, FLOOR_Y - 1, OUT)
    c.rect(x0 + 2, POLE_TOP, x1 - 2, FLOOR_Y - 1, CLEAR)
    for y in range(POLE_TOP, FLOOR_Y):
        c.put(x0, y, N4)
        c.put(x0 + 1, y, N3)
        c.put(x1 - 1, y, N2)
        c.put(x1, y, N1)
    c.rect(x0, POLE_TOP - 2, x1, POLE_TOP - 2, N3)  # cap
    step = 10
    for k, y in enumerate(range(POLE_TOP + 2, FLOOR_Y - 4, step)):
        c.rect(x0 + 2, y, x1 - 2, y, N3)
        c.rect(x0 + 2, y + 1, x1 - 2, y + 1, OUT)
        for j in range(1, step - 1):  # a brace to the next rung
            px = x0 + 2 + (j * (x1 - x0 - 4)) // (step - 2)
            if k % 2:
                px = x1 - 2 - (px - x0 - 2)
            if y + 1 + j < FLOOR_Y - 5:
                c.put(px, y + 1 + j, N2)
    # The arm: a truss from the post to the board's back.
    a_top, a_bot = 124, 150
    bx0 = BOARD[0]
    for x in range(x1 + 2, bx0):
        for yy, cols in ((a_top, (OUT, N4, N3, OUT)), (a_bot, (OUT, N3, N2, OUT))):
            for j, col in enumerate(cols):
                c.put(x, yy + j, col)
    for y in range(a_top + 4, a_bot):
        t = (y - a_top - 4) / float(a_bot - a_top - 5)
        px = x1 + 2 + int(round(t * (bx0 - x1 - 4)))
        c.put(px, y, N3)
        c.put(px + 1, y, OUT)
    for k in range(10):  # a stay from the post up to the board's lower bracket
        x, y = x1 + 2 + k, 186 - k
        if x < bx0:
            c.put(x, y, N2)
            c.put(x, y + 1, OUT)
    # Backboard: its edge (the thickness, lit) and its white face with a red border and target square, turned a
    # little towards the court so it reads.
    b0, b1, bt, bb = BOARD
    f0, f1 = FACE
    c.rect(b0, bt, b1, bb, OUT)
    c.rect(b0 + 1, bt + 1, f0 - 1, bb - 1, N2)
    c.rect(b0 + 1, bt + 1, b0 + 1, bb - 1, N3)
    c.rect(f0, bt + 1, f1, bb - 1, N4)
    c.rect(f0, bt + 1, f1, bt + 2, R1)
    c.rect(f0, bb - 2, f1, bb - 1, R1)
    c.rect(f0, bt + 1, f0, bb - 1, R1)
    c.rect(f1, bt + 1, f1, bb - 1, R1)
    c.rect(f0 + 1, bb - 3, f1 - 1, bb - 3, N3)
    tx0, tx1, ty0, ty1 = TARGET
    c.rect(tx0, ty0, tx1, ty1, R1)
    c.rect(tx0 + 1, ty0 + 1, tx1 - 1, ty1 - 1, N4)
    # Bracket: a plate from the face to the rim and a brace under it.
    c.rect(b1, int(RY) - 1, int(RX) - RIM_HALF + 1, int(RY) + 1, OUT)
    c.rect(b1, int(RY), int(RX) - RIM_HALF, int(RY), N1)
    for k in range(5):
        c.put(b1 + k, int(RY) + 2 + k, OUT)
        c.put(b1 + k - 1, int(RY) + 2 + k, N1)
    # The rim's far half and the net's back cords.
    for (x, y), col in rim_cells().items():
        if y < RY:
            c.put(x, y, col)
    net(c, 0, 0.0, 0.0, front=False)
    return c.im


def hoop_front_frames():
    frames = []
    cells = rim_cells()
    for extra, sway, bottom_delta in SWISH:
        c = Canvas()
        net(c, extra, sway, bottom_delta, front=True)
        for (x, y), col in cells.items():
            if y >= RY:
                c.put(x, y, col)
        frames.append(c.im)
    return frames


# ---------------------------------------------------------------- ball, shadows
BALL = 16
BALL_C = 8.0
BALL_R = 7.5  # incl. the outline


def ball_frames():
    """A classic orange ball, 4 frames of a 180-degree turn clockwise (the seams repeat every half turn)."""
    out = []
    for f in range(4):
        c = Canvas(BALL, BALL)
        a = math.radians(45 * f)
        ca, sa = math.cos(a), math.sin(a)
        for y in range(BALL):
            for x in range(BALL):
                dx, dy = x + 0.5 - BALL_C, y + 0.5 - BALL_C
                d = math.hypot(dx, dy)
                if d > BALL_R:
                    continue
                if d > BALL_R - 1.0:
                    c.put(x, y, OUT)
                    continue
                lit = -(dx * 0.62 + dy * 0.78) / (BALL_R - 1)
                col = R3
                if lit < -0.62:
                    col = R1
                elif lit < -0.12:
                    col = R2
                u, v = dx * ca + dy * sa, -dx * sa + dy * ca
                seam = abs(u) < 0.55 or abs(v) < 0.55 or \
                    abs(math.hypot(u - 9.0, v) - 6.6) < 0.55 or abs(math.hypot(u + 9.0, v) - 6.6) < 0.55
                if seam:
                    col = OUT if col == R1 else DEEP
                elif math.hypot(dx + 2.6, dy + 3.0) < 1.3:
                    col = E4
                c.put(x, y, col)
        out.append(c.im)
    return out


def shadow(w, h):
    c = Canvas(w, h)
    for y in range(h):
        for x in range(w):
            d = ((x - w / 2 + 0.5) / (w / 2)) ** 2 + ((y - h / 2 + 0.5) / (h / 2)) ** 2
            if d < 0.5 or (d < 1.0 and (x + y) % 2 == 0):
                c.put(x, y, OUT)
    return c.im


# ---------------------------------------------------------------- FX
FLAME = (48, 24)
FLAME_HEAD = (36.0, 12.0)
FLAME_PHASES = [0.0, 1.6, 3.2, 4.8]
TONGUES = [(0.0, 7.0, 31.0), (-5.0, 4.5, 23.0), (5.0, 4.0, 20.0)]  # (tail drift in y, half width, length)


def flame_frames():
    """The supershot trail: a hot round head on the ball's centre and three flickering tongues streaming left."""
    out = []
    hx, cy = FLAME_HEAD
    W, H = FLAME
    for k, ph in enumerate(FLAME_PHASES):
        c = Canvas(W, H)
        heat = {}
        for y in range(H):
            for x in range(W):
                best = None
                r = math.hypot(x + 0.5 - hx, y + 0.5 - cy)
                if r <= 9.0:
                    best = 1.0 - r / 16.0
                for i, (drift, w, ln) in enumerate(TONGUES):
                    ln_k = ln + 3.0 * math.sin(ph + i * 2.1)
                    along = (hx - x - 0.5) / ln_k
                    if not 0.0 <= along <= 1.0:
                        continue
                    mid = cy + drift * along + 2.6 * math.sin(along * 6.0 + ph + i) * along
                    half = w * (1 - along) ** 1.1 + 1.0 * (1 - along)
                    dy = abs(y + 0.5 - mid)
                    if dy <= half + 0.2:
                        t = (1 - along) * (1 - 0.6 * dy / (half + 0.3))
                        best = t if best is None else max(best, t)
                if best is not None:
                    heat[(x, y)] = best
        for (x, y), t in heat.items():
            c.put(x, y, N4 if t > 0.66 else E4 if t > 0.48 else R3 if t > 0.27 else R2)
        for (x, y), t in heat.items():
            if (x, y + 1) not in heat and y + 1 < H and t < 0.62:
                c.put(x, y + 1, R1)
        for i in range(5):  # sparks off the tail
            sx, sy = int(noise(k, i, 41) % 10), int(5 + noise(k, i, 42) % 14)
            if (sx, sy) not in heat:
                c.put(sx, sy, R3 if i % 2 else E4)
        out.append(c.im)
    return out


BURST = 48
CONFETTI = [R2, R3, E4, N4, V4, R1, V3]


def burst_frames():
    """A basket's burst: a flash, then confetti flying out and falling."""
    out = []
    cx = cy = BURST / 2 - 0.5
    for k in range(4):
        c = Canvas(BURST, BURST)
        if k == 0:  # the flash: a four-point star with a cross of sparkle
            for i in range(-15, 16):
                w = 1 if abs(i) > 6 else 2
                for j in range(-w + 1, w + (1 if abs(i) <= 2 else 0)):
                    col = N4 if abs(i) < 9 else E4
                    c.put(int(cx + 0.5 + i), int(cy + 0.5 + j), col)
                    c.put(int(cx + 0.5 + j), int(cy + 0.5 + i), col)
            for i in range(-4, 5):
                c.put(int(cx + 0.5 + i), int(cy + 0.5 + i), E4)
                c.put(int(cx + 0.5 + i), int(cy + 0.5 - i), E4)
        if k == 1:  # a ring of sparkle round the flash
            for p in range(16):
                a = p * math.pi / 8
                for rr in (5, 6, 7):
                    c.put(int(cx + 0.5 + math.cos(a) * rr), int(cy + 0.5 + math.sin(a) * rr), N4 if rr < 7 else E4)
        r = (0, 12.0, 18.0, 21.0)[k]
        fall = (0, 0, 3, 7)[k]
        for p in range(36 if k else 0):
            a = p * 2 * math.pi / 36 + (noise(p, 1, 43) % 60) / 100.0
            rr = r * (0.45 + (noise(p, 2, 44) % 60) / 100.0)
            x = int(round(cx + math.cos(a) * rr))
            y = int(round(cy + math.sin(a) * rr * 0.9 + fall))
            if k == 3 and noise(p, 3, 45) < 110:
                continue  # fading out
            col = CONFETTI[p % len(CONFETTI)]
            shape = [(0, 0), (1, 0)] if (p + k) % 2 == 0 else [(0, 0), (0, 1)]
            if p % 3 == 0 and k < 3:
                shape = [(0, 0), (1, 0), (0, 1), (1, 1)]
            for dx, dy in shape:
                if 0 <= x + dx < BURST and 0 <= y + dy < BURST:
                    c.put(x + dx, y + dy, col)
        out.append(c.im)
    return out


DUST = (24, 12)
PUFFS = [
    [(-4, -3, 2.6), (4, -3, 2.6), (0, -2, 2.2)],
    [(-7, -4, 3.6), (7, -4, 3.6), (-2, -3, 2.6), (2, -3, 2.6)],
    [(-9, -5, 3.6), (9, -5, 3.6), (0, -4, 2.2)],
    [(-10, -6, 2.6), (10, -6, 2.6)],
]


def dust_frames():
    """A landing or dash puff, anchored at its bottom centre (12, 12); it spreads, thins and fades."""
    out = []
    W, H = DUST
    for k, puffs in enumerate(PUFFS):
        c = Canvas(W, H)
        for ox, oy, r in puffs:
            px, py = W / 2 + ox, H + oy
            for y in range(H):
                for x in range(W):
                    dx, dy = x + 0.5 - px, y + 0.5 - py
                    d = math.hypot(dx, dy * 1.2)
                    if d > r:
                        continue
                    if k >= 2 and (x + y + k) % 2 == 0 and d > r * 0.45:
                        continue  # thinning out
                    lit = -(dx * 0.62 + dy * 0.78) / r
                    c.put(x, y, N4 if lit > 0.25 else N3 if lit > -0.45 else N2)
        out.append(c.im)
    return out


STARS = (24, 10)
STAR_C = (12.0, 4.5)


def stun_frames():
    """Three little stars orbiting over a head (4 frames, a third of a turn): the near ones bigger."""
    out = []
    W, H = STARS
    for f in range(4):
        c = Canvas(W, H)
        stars = []
        for k in range(3):
            a = math.radians(f * 30 + k * 120)
            x = int(round(STAR_C[0] + 8.5 * math.cos(a) - 0.5))
            y = int(round(STAR_C[1] + 1.5 * math.sin(a) - 0.5))
            stars.append((math.sin(a), x, y))
        for near, x, y in sorted(stars):  # far stars first
            arm = 2 if near > -0.2 else 1
            pts = [(0, 0)] + [(d * s, 0) for d in range(1, arm + 1) for s in (-1, 1)] + \
                  [(0, d * s) for d in range(1, arm + 1) for s in (-1, 1)]
            for dx, dy in pts:
                for nx, ny in ((dx + 1, dy), (dx - 1, dy), (dx, dy + 1), (dx, dy - 1)):
                    if (nx, ny) not in pts:
                        c.put(x + nx, y + ny, OUT)
            for dx, dy in pts:
                c.put(x + dx, y + dy, N4 if (dx, dy) == (0, 0) else (E4 if near > -0.2 else R3))
        out.append(c.im)
    return out


def arc_dot():
    c = Canvas(3, 3)
    for x, y in ((1, 0), (0, 1), (1, 1), (2, 1), (1, 2)):
        c.put(x, y, N4)
    return c.im


# ---------------------------------------------------------------- build
def check_palette(name, im):
    palette = set(PAL.values())
    for _, p in im.getcolors(1 << 20):
        if p[3] not in (0, 255):
            sys.exit(f"{name}: half-transparent pixel {p}")
        if p[3] and p not in palette:
            sys.exit(f"{name}: colour {p} is not in upl_core_v1")


def crop(im, box):
    return im.crop(box)


def build():
    """Every runtime sprite and where it goes: {name: (image, info)}."""
    sp, info = {}, {}

    def add_layer(name, im, frames=None):
        if frames:
            box = union_box(frames)
            cells = [f.crop(box) for f in frames]
            sp[name] = sheet(cells)
            info[name] = {"position": [box[0], box[1]], "frame": [box[2] - box[0], box[3] - box[1]],
                          "frames": len(frames)}
        else:
            box = alpha_box(im)
            sp[name] = im.crop(box)
            info[name] = {"position": [box[0], box[1]]}

    add_layer("bg_sky", sky_layer())
    add_layer("bg_campus", campus_layer())
    add_layer("bg_trees", None, trees_frames())
    add_layer("bg_court", court_layer())
    add_layer("bg_pavement", pavement_layer())
    add_layer("hoop_back", hoop_back_layer())
    add_layer("hoop_front", None, hoop_front_frames())
    sp["ball"] = sheet(ball_frames())
    sp["ball_shadow"] = shadow(14, 4)
    sp["athlete_shadow"] = shadow(36, 8)
    sp["fx_flame"] = sheet(flame_frames())
    sp["fx_score_burst"] = sheet(burst_frames())
    sp["fx_dust"] = sheet(dust_frames())
    sp["fx_stun_stars"] = sheet(stun_frames())
    sp["fx_arc_dot"] = arc_dot()
    for name, im in sp.items():
        check_palette(name, im)
    return sp, info


def mirror_x(pos, w):
    return SW - pos - w


def court_data(sp, info):
    def path(name):
        return RES % (PREFIX + name)

    def size(name):
        return list(sp[name].size)

    layers = []
    for name, note in (("bg_sky", "opaque; sky and three flat clouds, nothing in the HUD band"),
                       ("bg_campus", "Toa C, the tree trunks, the hedge and the walk"),
                       ("bg_trees", "the tree crowns; 2 frames, a 1 px sway: alternate slowly (about 1 s each)"),
                       ("bg_court", "opaque band; the green court and its lines"),
                       ("bg_pavement", "opaque band; the court's front lip, a kerb and the pavement")):
        entry = {"id": name, "path": path(name), "size": size(name), "position": info[name]["position"],
                 "note": note}
        if "frames" in info[name]:
            entry.update(frame=info[name]["frame"], frames=info[name]["frames"])
        layers.append(entry)
    hb, hf = info["hoop_back"], info["hoop_front"]
    hb_w, hf_w = size("hoop_back")[0], hf["frame"][0]
    b0, b1, bt, bb = BOARD
    left_board = {"x": [b0, b1 + 1], "top": bt, "bottom": bb + 1, "face_x": [FACE[0], FACE[1] + 1]}
    right_board = {"x": [SW - b1 - 1, SW - b0], "top": bt, "bottom": bb + 1,
                   "face_x": [SW - FACE[1] - 1, SW - FACE[0]]}
    return {
        "screen": [SW, SH],
        "floor_y": FLOOR_Y,
        "court_x": list(COURT_X),
        "court_centre_x": CENTRE_X,
        "rim_centres": [list(r) for r in RIMS],
        "rim_height": RIM_HEIGHT,
        "rim_half_width": RIM_HALF,
        "net_depth": NET_DEPTH,
        "three_point_distance": THREE,
        "court_depth": {"far_sideline_y": FAR_Y, "near_sideline_y": NEAR_Y, "depth_centre_y": FLOOR_Y,
                        "surface_y": list(SURFACE), "pavement_y": list(PAVE), "depth_scale": round(K, 6),
                        "perspective_per_row": 0.0008, "corner_three_depth": CORNER, "key_half_depth": KEY_HALF,
                        "free_throw_x": [FT_X, SW - FT_X],
                        "note": "floor point (X, Z) -> screen (320 + (X - 320) * (1 + 0.0008 * (y - 316)), "
                                "316 + Z * depth_scale); the hoops and the athletes stand on Z = 0"},
        "backboards": [left_board, right_board],
        "backboard_note": "x and face_x are [left, right) in screen px (x includes the ink outline); top and "
                          "bottom are screen rows ([top, bottom)).",
        "hud_calm": {"top": list(HUD_TOP), "bottom": list(HUD_BOTTOM)},
        "layers": layers,
        "layers_note": "draw back to front: bg_sky, bg_campus, bg_trees, bg_court, bg_pavement, hoop_back (both), "
                       "shadows, athletes, ball, hoop_front (both), FX. Every position is the sprite's top-left.",
        "hoop_back": {"path": path("hoop_back"), "size": size("hoop_back"), "left_position": hb["position"],
                      "right_position": [mirror_x(hb["position"][0], hb_w), hb["position"][1]],
                      "right_flip_h": True, "rim_in_sprite": [RX - hb["position"][0], RY - hb["position"][1]]},
        "hoop_front": {"path": path("hoop_front"), "size": size("hoop_front"), "frame": hf["frame"],
                       "frames": hf["frames"], "rest_frame": 0, "swish_frames": [1, 2, 3],
                       "left_position": hf["position"],
                       "right_position": [mirror_x(hf["position"][0], hf_w), hf["position"][1]],
                       "right_flip_h": True, "rim_in_sprite": [RX - hf["position"][0], RY - hf["position"][1]]},
        "hoop_note": "the left hoop; the right one is the same sprite flipped horizontally at right_position. "
                     "rim_in_sprite is the rim centre (a continuous point) in the unflipped sprite; flipped it is at "
                     "(width - x, y). "
                     "hoop_back (post, board, the rim's far half, the net's back cords) goes behind the athletes "
                     "and the ball, hoop_front (the rim's near half and the net's front) over the ball. Show "
                     "hoop_front frame 0 at rest; on a basket play frames 1, 2, 3 (about 80 ms each) then 0.",
        "ball": {"path": path("ball"), "size": size("ball"), "frame": [BALL, BALL], "frames": 4,
                 "centre": [BALL_C, BALL_C], "radius": BALL_R,
                 "note": "frames turn the seams 45 degrees clockwise each (half a turn in all; the pattern repeats); "
                         "play forward for a ball moving right, backward for one moving left"},
        "ball_shadow": {"path": path("ball_shadow"), "size": size("ball_shadow"), "anchor": [7, 2],
                        "note": "centre it on the floor under the ball (y = floor_y)"},
        "athlete_shadow": {"path": path("athlete_shadow"), "size": size("athlete_shadow"), "anchor": [18, 4],
                           "note": "centre it under the athlete's feet origin"},
        "athlete_frame": {"frame": [64, 96], "origin": list(ATHLETE_ORIGIN), "standing_height": 88,
                          "note": "the athletes' frames are drawn by bb_side_v02/athlete (athlete_v02_frames.json "
                                  "is authoritative); the origin, between the feet, goes on floor_y"},
        "fx_flame": {"path": path("fx_flame"), "size": size("fx_flame"), "frame": list(FLAME), "frames": 4,
                     "head": list(FLAME_HEAD),
                     "note": "draw under the ball with head on the ball's centre; the tail streams left, flip it "
                             "horizontally (head then at x 12) for a ball moving left; loop at about 12 fps"},
        "fx_score_burst": {"path": path("fx_score_burst"), "size": size("fx_score_burst"), "frame": [BURST, BURST],
                           "frames": 4, "centre": [BURST // 2, BURST // 2],
                           "note": "once, about 70 ms a frame, centred just under the rim"},
        "fx_dust": {"path": path("fx_dust"), "size": size("fx_dust"), "frame": list(DUST), "frames": 4,
                    "anchor": [DUST[0] // 2, DUST[1]], "note": "once, the anchor on the feet (floor_y)"},
        "fx_stun_stars": {"path": path("fx_stun_stars"), "size": size("fx_stun_stars"), "frame": list(STARS),
                          "frames": 4, "centre": list(STAR_C),
                          "note": "loop; centre about 6 px above the top of the head"},
        "fx_arc_dot": {"path": path("fx_arc_dot"), "size": size("fx_arc_dot"), "centre": [1, 1],
                       "note": "the shot preview: a dot every 10 to 14 px along the arc, modulated to a faint alpha "
                               "at runtime"},
        "sizes": {PREFIX + name: list(im.size) for name, im in sp.items()},
    }


def json_text(data):
    items = list(data.items())
    lines = ["{"]
    for k, (key, value) in enumerate(items):
        lines.append("  %s: %s%s" % (json.dumps(key), json.dumps(value, ensure_ascii=False),
                                     "," if k < len(items) - 1 else ""))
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


def outputs(sp, info):
    files = {os.path.join(RUNTIME, PREFIX + name + ".png"): png_bytes(im) for name, im in sp.items()}
    files[COURT_JSON] = json_text(court_data(sp, info)).encode("utf-8")
    return files


# ---------------------------------------------------------------- manifests (written only when missing)
MANIFEST_TEXT = {
    "bg_sky": ("prop", 1, "Side-view court v02 background, back layer (G8R): plain pale sky with three flat clouds "
               "under the HUD's calm band (rows 0-44 stay empty)."),
    "bg_campus": ("prop", 1, "Side-view court v02 background, campus layer (G8R): Toa C set back (parapet at y 100, "
                  "three pale upper floors with flat window bands, a blue ground floor), slim tree trunks, a low "
                  "hedge with four round bushes, a kerb and a paved walk; flat 3-tone shading and no ink outlines "
                  "so the athletes and the hoops pop. Generic campus scenery after the photo, not a survey."),
    "bg_trees": ("prop", 2, "Side-view court v02 tree crowns (G8R): five crowns in three flat greens with a cool "
                 "dark underside; the two outer ones stand behind the hoops so the white board and net read on "
                 "dark leaves. 2 frames: the upper clumps sway 1 px."),
    "bg_court": ("prop", 1, "Side-view court v02 floor (G8R): the green court seen slightly from above (far sideline "
                 "y 286, near y 346, feet line y 316), white lines: sidelines, slanted baselines at x 20 and 620, "
                 "centre line and circle, keys with lane marks and free-throw circles, three-point lines 190 floor "
                 "px round each rim (58 and 582) with straight corners. Sparse specks only."),
    "bg_pavement": ("prop", 1, "Side-view court v02 pavement strip (G8R): the court's front lip, a lit kerb and calm "
                    "concrete slabs under the HUD's bottom band."),
    "hoop_back": ("prop", 1, "Side-view hoop v02, back layer (G8R): grey lattice post on a box frame standing on the "
                  "court behind the baseline, a truss arm, a white backboard with a red border and red target square "
                  "turned a little towards the court, a bracket, the rim's far half and the net's grey back cords. "
                  "Left hoop; mirror it for the right (positions in side_court_v02.json)."),
    "hoop_front": ("prop", 4, "Side-view hoop v02, front layer (G8R): the rim's near half (orange, 2 px, ink outline, "
                   "30 px wide) and the white front cords of the 22 px net, drawn over the ball. Frame 0 rest, frames "
                   "1-3 the net swishing (stretched, swinging forward, swinging back)."),
    "ball": ("prop", 4, "Side-view ball v02 (G8R): 16x16, a classic orange ball with dark seams, an ink outline and "
             "a highlight upper left; 4 frames turn the seams 45 degrees each (the pattern repeats every half turn)."),
    "ball_shadow": ("effect", 1, "Side-view ball shadow v02 (G8R): 14x4 ink ellipse, solid core and a checker rim."),
    "athlete_shadow": ("effect", 1, "Side-view athlete shadow v02 (G8R): 36x8 ink ellipse, solid core and a checker "
                       "rim, for the 64x96 athletes."),
    "fx_flame": ("effect", 4, "Supershot flame trail v02 (G8R): 4 frames of 48x24, a hot round head at (36, 12) under "
                 "the ball and three flickering tongues streaming left with sparks; warm colours only. Flip it for a "
                 "ball moving left."),
    "fx_score_burst": ("effect", 4, "Basket burst v02 (G8R): 4 frames of 48x48, a white star flash, a sparkle ring, "
                       "then confetti (warm, cream and green, no blue) flying out and falling."),
    "fx_dust": ("effect", 4, "Landing/dash dust v02 (G8R): 4 frames of 24x12 anchored at the bottom centre, two pale "
                "puffs spreading, thinning and fading."),
    "fx_stun_stars": ("effect", 4, "Stun stars v02 (G8R): 4 frames of 24x10, three small outlined stars orbiting on "
                      "a flat ellipse over a head (near stars bigger)."),
    "fx_arc_dot": ("effect", 1, "Shot preview dot v02 (G8R): a 3x3 cream plus, repeated along the predicted arc and "
                   "faded at runtime."),
}


def manifest(name, im):
    kind, frames, desc = MANIFEST_TEXT[name]
    w, h = im.size
    dims = {"width": w, "height": h, "frame_width": w // frames, "frame_height": h}
    opaque = im.getchannel("A").getextrema()[0] == 255
    return {
        "schema_version": 1,
        "asset_id": PREFIX + name,
        "kind": kind,
        "status": "review",
        "description": desc + " Layout and anchors in game/data/minigames/basketball/side_court_v02.json. Planned "
                              "integration: the G8R side-view versus scene (not listed under integration until the "
                              "scene uses it).",
        "palette": "upl_core_v1",
        "tile_size": 16,
        "target": dims,
        "campus_verified": False,
        "provenance": "Code-drawn, no image model and no paid API: game/art_source/bb_side_v02/court/"
                      "make_side_court_v02.py (Python + Pillow) draws the sprite, side_court_v02.json and the review "
                      "images at the owner's request (code-drawn art), 2026-11-17, adapted from the v01 script. Every "
                      "colour is read from game/art_source/palettes/upl_core_v1.json and the script stops on any "
                      "other colour or a half-transparent pixel; two runs give byte-identical files (`--check` "
                      "rebuilds in memory and compares). Reference viewed, not traced or copied: "
                      "game/references/basketball/uit_court_1_reference.png. Review images: "
                      "game/art_source/bb_side_v02/court/review/.",
        "rights": "Original game art, drawn for this project by its own script at the owner's request; no "
                  "third-party art.",
        "reviewer": "",
        "files": [{"path": "game/assets/minigames/basketball/side_v02/%s%s.png" % (PREFIX, name),
                   "role": "production", "dimensions": dims, "transparency": not opaque}],
        "depends_on": ["uit_basketball_court_reference"],
        "integration": [],
    }


def write_manifests(sp):
    for name, im in sp.items():
        path = os.path.join(MANIFESTS, PREFIX + name + ".json")
        if os.path.exists(path):
            continue
        with open(path, "w", encoding="utf-8") as f:
            f.write(json.dumps(manifest(name, im), indent=2, ensure_ascii=False) + "\n")


# ---------------------------------------------------------------- review
def frame_of(sp, info_frame, name, i):
    w = info_frame
    return sp[name].crop((i * w[0], 0, (i + 1) * w[0], w[1]))


def placeholder_athlete(shade, pose):
    """A grey 64x96 stand-in: head, torso, arms and legs, about 87 px tall, the feet on row 91 (origin (32, 92))."""
    c = Canvas(64, 96)
    lift_arms = pose == "block"
    fill, dark = shade
    parts = []
    parts.append(("disc", 32, 15, 10))                 # head (top at y 5)
    parts.append(("rect", 22, 26, 41, 58))             # torso
    if lift_arms:
        parts += [("rect", 15, 2, 20, 36), ("rect", 43, 2, 48, 36)]
    else:
        parts += [("rect", 15, 28, 20, 58), ("rect", 43, 28, 48, 58)]
    parts += [("rect", 23, 58, 30, 87), ("rect", 33, 58, 40, 87), ("rect", 21, 87, 30, 91), ("rect", 33, 87, 43, 91)]
    mask = set()
    for p in parts:
        if p[0] == "disc":
            _, cx, cy, r = p
            for y in range(cy - r - 1, cy + r + 2):
                for x in range(cx - r - 1, cx + r + 2):
                    if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                        mask.add((x, y))
        else:
            _, x0, y0, x1, y1 = p
            mask |= {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}
    for (x, y) in mask:
        edge = any(n not in mask for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
        c.put(x, y, OUT if edge else (dark if x > 34 else fill))
    return c.im


def compose(sp, info, scene):
    im = Image.new("RGBA", (SW, SH), CLEAR)
    for name in ("bg_sky", "bg_campus"):
        im.alpha_composite(sp[name], tuple(info[name]["position"]))
    tf = info["bg_trees"]
    im.alpha_composite(frame_of(sp, tf["frame"], "bg_trees", scene.get("tree_frame", 0)), tuple(tf["position"]))
    for name in ("bg_court", "bg_pavement"):
        im.alpha_composite(sp[name], tuple(info[name]["position"]))
    hb = sp["hoop_back"]
    hbp = info["hoop_back"]["position"]
    im.alpha_composite(hb, tuple(hbp))
    im.alpha_composite(hb.transpose(Image.FLIP_LEFT_RIGHT), (mirror_x(hbp[0], hb.width), hbp[1]))
    for x, lift, look, pose in scene["athletes"]:
        im.alpha_composite(sp["athlete_shadow"], (x - 18, FLOOR_Y - 4))
    for x, lift, look, pose in scene["athletes"]:
        a = placeholder_athlete(look, pose)
        if scene.get("face_left", {}).get(x):
            a = a.transpose(Image.FLIP_LEFT_RIGHT)
        im.alpha_composite(a, (x - ATHLETE_ORIGIN[0], FLOOR_Y - ATHLETE_ORIGIN[1] - lift))
    for x, y, f in scene.get("dust", []):
        im.alpha_composite(frame_of(sp, list(DUST), "fx_dust", f), (x - DUST[0] // 2, y - DUST[1]))
    for x, y in scene.get("dots", []):
        im.alpha_composite(sp["fx_arc_dot"], (x - 1, y - 1))
    bx, by, bf = scene["ball"]
    im.alpha_composite(sp["ball_shadow"], (bx - 7, FLOOR_Y - 2))
    if scene.get("flame") is not None:
        fl = frame_of(sp, list(FLAME), "fx_flame", scene["flame"])
        im.alpha_composite(fl, (int(bx - FLAME_HEAD[0]), int(by - FLAME_HEAD[1])))
    im.alpha_composite(frame_of(sp, [BALL, BALL], "ball", bf), (int(bx - BALL_C), int(by - BALL_C)))
    hf = info["hoop_front"]
    fronts = scene.get("front_frames", (0, 0))
    left = frame_of(sp, hf["frame"], "hoop_front", fronts[0])
    right = frame_of(sp, hf["frame"], "hoop_front", fronts[1]).transpose(Image.FLIP_LEFT_RIGHT)
    im.alpha_composite(left, tuple(hf["position"]))
    im.alpha_composite(right, (mirror_x(hf["position"][0], hf["frame"][0]), hf["position"][1]))
    for x, y, f in scene.get("stars", []):
        im.alpha_composite(frame_of(sp, list(STARS), "fx_stun_stars", f), (int(x - STAR_C[0]), int(y - STAR_C[1])))
    if scene.get("burst") is not None:
        x, y, f = scene["burst"]
        im.alpha_composite(frame_of(sp, [BURST, BURST], "fx_score_burst", f), (x - BURST // 2, y - BURST // 2))
    return im


GREY_A = (N2, N1)
GREY_B = (N3, N2)


def arc_points(x0, y0, x1, y1, peak, step=12):
    pts = []
    n = max(2, int(abs(x1 - x0) / step))
    for i in range(1, n):
        t = i / n
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t - 4 * peak * t * (1 - t)
        pts.append((int(round(x)), int(round(y))))
    return pts


def write_review(sp, info):
    os.makedirs(REVIEW, exist_ok=True)
    for name, im in sp.items():
        opaque = im.getchannel("A").getextrema()[0] == 255
        flat = im if opaque else Image.new("RGBA", (im.width + 8, im.height + 8), V1)
        if not opaque:
            flat.alpha_composite(im, (4, 4))
        flat.save(os.path.join(REVIEW, PREFIX + name + "_1x.png"))
        if not name.startswith("bg_"):
            flat.resize((flat.width * 4, flat.height * 4), Image.NEAREST).save(
                os.path.join(REVIEW, PREFIX + name + "_4x.png"))
    play = {
        "athletes": [(196, 0, GREY_A, "stand"), (300, 0, GREY_B, "block")],
        "face_left": {300: True},
        "ball": (218, 288, 1),
        "dots": arc_points(218, 280, 576, 160, 120)[::1],
        "stars": [(300, 214, 0)],
        "dust": [(196, FLOOR_Y, 1)],
    }
    score = {
        "athletes": [(420, 34, GREY_A, "block"), (250, 0, GREY_B, "stand")],
        "ball": (582, 180, 2),
        "flame": 1,
        "front_frames": (0, 1),
        "burst": (582, 206, 2),
        "dust": [(250, FLOOR_Y, 2)],
        "tree_frame": 1,
    }
    for tag, scene in (("play", play), ("score", score)):
        mock = compose(sp, info, scene)
        mock.save(os.path.join(REVIEW, f"side_v02_mock_{tag}_1x.png"))
        mock.resize((SW * 2, SH * 2), Image.NEAREST).save(os.path.join(REVIEW, f"side_v02_mock_{tag}_2x.png"))
        # The left and right hoops at 4x, cropped from the scene.
        if tag == "score":
            mock.crop((SW - 100, 100, SW, 324)).resize((400, 896), Image.NEAREST).save(
                os.path.join(REVIEW, "side_v02_hoop_right_score_4x.png"))
        else:
            mock.crop((0, 100, 100, 324)).resize((400, 896), Image.NEAREST).save(
                os.path.join(REVIEW, "side_v02_hoop_left_4x.png"))
    # The four front frames over the hoop's background, side by side at 4x.
    hf = info["hoop_front"]
    base = compose(sp, info, {"athletes": [], "ball": (300, 400, 0)})
    x0, y0 = hf["position"]
    w, h = hf["frame"]
    pad = 6
    strip = Image.new("RGBA", ((w + 2 * pad) * 4, h + 2 * pad), CLEAR)
    for i in range(4):
        cell = base.crop((x0 - pad, y0 - pad, x0 + w + pad, y0 + h + pad))
        cell.alpha_composite(frame_of(sp, hf["frame"], "hoop_front", i), (pad, pad))
        strip.paste(cell, (i * (w + 2 * pad), 0))
    strip.resize((strip.width * 4, strip.height * 4), Image.NEAREST).save(
        os.path.join(REVIEW, "side_v02_net_swish_4x.png"))
    # FX and ball over a court crop at 4x.
    fx = base.crop((150, 230, 330, 320)).copy()
    fx.alpha_composite(frame_of(sp, list(FLAME), "fx_flame", 0), (10, 4))
    fx.alpha_composite(frame_of(sp, [BALL, BALL], "ball", 0), (10 + 28, 4 + 4))
    for i in range(4):
        fx.alpha_composite(frame_of(sp, [BALL, BALL], "ball", i), (70 + i * 20, 8))
    for i in range(4):
        fx.alpha_composite(frame_of(sp, list(STARS), "fx_stun_stars", i), (2 + i * 28, 34))
        fx.alpha_composite(frame_of(sp, list(DUST), "fx_dust", i), (2 + i * 28, 52))
    fx.alpha_composite(sp["ball_shadow"], (120, 60))
    fx.alpha_composite(sp["athlete_shadow"], (120, 70))
    for i in range(6):
        fx.alpha_composite(sp["fx_arc_dot"], (140 + i * 6, 40 - i * 3))
    fx.resize((fx.width * 4, fx.height * 4), Image.NEAREST).save(os.path.join(REVIEW, "side_v02_fx_on_court_4x.png"))
    burst = Image.new("RGBA", (BURST * 4 + 8, BURST + 8), V1)
    burst.alpha_composite(sp["fx_score_burst"], (4, 4))
    burst.resize((burst.width * 4, burst.height * 4), Image.NEAREST).save(
        os.path.join(REVIEW, "side_v02_burst_4x.png"))


def main():
    check = "--check" in sys.argv[1:]
    sp, info = build()
    files = outputs(sp, info)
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
    write_manifests(sp)
    write_review(sp, info)
    print(json.dumps({"ok": True, "sprites": {n: list(im.size) for n, im in sp.items()}}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
