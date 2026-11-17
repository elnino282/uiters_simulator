"""Side-view court set v01 (G8R): the one-screen 1v1 court, its two hoops and two small effects, drawn in code.

Code-drawn pixel art (no image model, no paid API), at the owner's request, in the manner of
bb_versus_court_v01/make_court.py. The court behind Toa C (game/references/basketball/uit_court_1_reference.png,
viewed, not traced): a muted green outdoor court with white lines, a paved walk and a kerb, a low hedge with round
bushes, a white teaching block with a blue ground floor, windows and air conditioners, and a row of tall slim trees
whose crowns cover most of it and whose shade falls on the court. No real signs or names.

Screen layout (640x360, the camera does not move): the players' feet line is y = 300, the court runs from x = 20
to 620, the rims are centred at (50, 228) and (590, 228). The court is seen slightly from above: one floor pixel of
depth is a quarter of a screen pixel, the court's depth centre is y = 291 (the hoops stand there), its far
sideline y = 253 and its near sideline y = 329; verticals converge a little (the scale is exact on the feet line).
The three-point arc crosses the feet line 150 px from each rim.

Runtime sprites (game/assets/minigames/basketball/side):
    bb_side_court_bg_v01.png        640x360  the whole background; no hoops
    bb_side_hoop_back_v01.png       64x128   the left hoop: lattice post, arm, board, the rim's far half, the net's
                                             back; draw it at (0, 180) (mirror it at (576, 180) for the right)
    bb_side_hoop_front_v01.png      64x128   the same canvas: the rim's near half and the net's front, drawn over
                                             a ball that drops through
    bb_side_athlete_shadow_v01.png  24x6     the chibi's ground shadow (the v01 one is 16 px)
    bb_side_super_glow_v01.png      64x16    4 frames of 16x16: a flame trail for the supershot ball, the tail to
                                             the left (mirror it for a ball moving left)
    bb_side_score_burst_v01.png     128x32   4 frames of 32x32: a confetti burst for a basket
and game/data/minigames/basketball/side_court.json. The ball, its shadow and the dust are reused from
game/assets/minigames/basketball/versus (not redrawn).

Every colour is read from game/art_source/palettes/upl_core_v1.json; the script stops on any other colour or a
half-transparent pixel. Two runs give byte-identical files.

    python make_side_court.py            # write the sprites, the JSON and the review images
    python make_side_court.py --check    # rebuild in memory; exit 1 if a file on disk differs
"""
from PIL import Image
import io
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
RUNTIME = os.path.join(ROOT, "game/assets/minigames/basketball/side")
VERSUS = os.path.join(ROOT, "game/assets/minigames/basketball/versus")
COURT_JSON = os.path.join(ROOT, "game/data/minigames/basketball/side_court.json")
REVIEW = os.path.join(HERE, "review")
ATHLETE_REVIEW = os.path.join(ROOT, "game/art_source/char_athlete_v02/review")


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


with open(os.path.join(HERE, "..", "palettes", "upl_core_v1.json"), encoding="utf-8") as _f:
    PAL = {c["name"]: hexc(c["hex"]) for c in json.load(_f)["colors"]}
OUT, DEEP = PAL["outline"], PAL["deep_shade"]
N1, N2, N3, N4 = (PAL["neutral_%d" % i] for i in (1, 2, 3, 4))
V1, V2, V3, V4 = (PAL["vegetation_%d" % i] for i in (1, 2, 3, 4))
E1, E2, E3, E4 = (PAL["earth_%d" % i] for i in (1, 2, 3, 4))
C1, C2, C3 = (PAL["cool_%d" % i] for i in (1, 2, 3))
R1, R2, R3 = (PAL["warm_%d" % i] for i in (1, 2, 3))
S1 = PAL["skin_1"]
B3 = PAL["uit_blue_3"]
CLEAR = (0, 0, 0, 0)

SW, SH = 640, 360
FLOOR_Y = 300
COURT_X = (20, 620)
RIMS = [(50, 228), (590, 228)]
RIM_HALF = 11
THREE = 150
DEPTH_Y = 291  # the court's depth centre (the hoops' ground line)
FAR_Y, NEAR_Y = 253, 329  # sidelines
K = 0.25  # screen px per floor px of depth


def noise(x, y, seed=0):
    """A fixed hash of a pixel: 0..255."""
    h = (x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFF


def persp(y):
    """Horizontal scale of the floor at screen row y (exactly 1 on the feet line)."""
    return 1.0 + 0.0008 * (y - FLOOR_Y)


def to_floor(x, y):
    """Screen pixel centre -> floor (X along the court, Z depth from the depth centre)."""
    return 320 + (x + 0.5 - 320) / persp(y + 0.5), (y + 0.5 - DEPTH_Y) / K


class Canvas:
    def __init__(self, w, h, fill=CLEAR):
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

    def disc(self, cx, cy, r, c, sy=1.0):
        for y in range(int(cy - r * sy) - 1, int(cy + r * sy) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                if (x - cx) ** 2 + ((y - cy) / sy) ** 2 <= r * r:
                    self.put(x, y, c)


# ---------------------------------------------------------------- background
TREES = [(-16, 54, 4), (124, 60, 5), (272, 56, 4), (420, 62, 5), (566, 54, 4), (690, 58, 5)]  # trunk x, crown r, w
TOP = 34          # the roof line
BLUE_TOP = 152    # the blue ground floor
BLUE_BASE = 226   # the building's foot
HEDGE_TOP = 230
WALK = (243, 251)  # the paved walk between the kerb and the court


def sky(c):
    for y in range(0, BLUE_BASE):
        for x in range(SW):
            c.put(x, y, C3)
    for cx, cy, w in ((74, 12, 40), (300, 20, 56), (520, 9, 34)):  # flat, pale clouds
        for dx in range(-w, w + 1):
            h = int(3.2 * math.sqrt(max(0.0, 1 - (dx / w) ** 2)) + 0.5)
            for dy in range(-h, 1):
                c.put(cx + dx, cy + dy, N4)
            if dx % 2 == 0:
                c.put(cx + dx, cy + 1, N4)


def building(c):
    # Upper floors: white walls, a parapet, three floors of window bays with air conditioners.
    c.rect(0, TOP, SW - 1, BLUE_TOP - 1, N4)
    c.rect(0, TOP, SW - 1, TOP + 3, N3)
    c.rect(0, TOP, SW - 1, TOP, N4)
    c.rect(0, TOP + 4, SW - 1, TOP + 4, N2)
    bay = 64
    for slab in (TOP + 4 + 38, TOP + 4 + 76):  # floor slabs
        c.rect(0, slab - 2, SW - 1, slab, N3)
        c.rect(0, slab + 1, SW - 1, slab + 1, N2)
    for floor_top in (TOP + 9, TOP + 47, TOP + 85):
        for bx in range(-8, SW, bay):
            for i in range(2):  # two windows per bay
                x0, y0 = bx + 12 + i * 22, floor_top
                c.rect(x0 - 1, y0 - 1, x0 + 17, y0 + 18, N2)
                c.rect(x0, y0, x0 + 16, y0 + 17, C1)
                c.rect(x0, y0, x0 + 16, y0, DEEP)
                c.rect(x0 + 8, y0, x0 + 8, y0 + 17, N3)  # mullion
                c.rect(x0, y0 + 9, x0 + 16, y0 + 9, N3)  # transom
                for k in range(4):  # a slanted reflection in each pane
                    c.put(x0 + 2 + k, y0 + 7 - k, C2)
                    c.put(x0 + 10 + k, y0 + 16 - k, C2)
                c.rect(x0 - 1, y0 + 18, x0 + 17, y0 + 18, N3)  # sill
            if floor_top > TOP + 9:  # an air conditioner on each bay's ledge
                ax, ay = bx + 25, floor_top - 7
                c.rect(ax, ay, ax + 9, ay + 5, N3)
                c.rect(ax, ay, ax + 9, ay, N4)
                c.rect(ax + 1, ay + 2, ax + 6, ay + 4, N2)
                c.rect(ax, ay + 6, ax + 9, ay + 6, N2)
            c.rect(bx, TOP + 5, bx + 3, BLUE_TOP - 1, N3)  # pier
            c.rect(bx, TOP + 5, bx, BLUE_TOP - 1, N4)
            c.rect(bx + 4, TOP + 5, bx + 4, BLUE_TOP - 1, N2)
    # Blue ground floor: a lit ledge, its shadow, columns and dark windows with bars.
    c.rect(0, BLUE_TOP, SW - 1, BLUE_BASE - 1, C2)
    c.rect(0, BLUE_TOP, SW - 1, BLUE_TOP + 3, C3)
    c.rect(0, BLUE_TOP + 4, SW - 1, BLUE_TOP + 8, C1)
    for bx in range(-8, SW, 64):
        c.rect(bx, BLUE_TOP + 9, bx + 5, BLUE_BASE - 1, C3)
        c.rect(bx + 6, BLUE_TOP + 9, bx + 6, BLUE_BASE - 1, C1)
        x0, y0 = bx + 14, BLUE_TOP + 22
        c.rect(x0 - 1, y0 - 1, x0 + 40, y0 + 34, N1)
        c.rect(x0, y0, x0 + 39, y0 + 33, OUT)
        for k in range(0, 40, 10):
            c.rect(x0 + k + 9, y0, x0 + k + 9, y0 + 33, DEEP)
        c.rect(x0, y0 + 16, x0 + 39, y0 + 16, DEEP)
        for k in range(5):
            c.put(x0 + 3 + k, y0 + 12 - k, C1)
    c.rect(0, BLUE_BASE - 3, SW - 1, BLUE_BASE - 1, C1)


def hedge(c):
    """The low hedge along the building, round bushes on it, the kerb and the paved walk."""
    for x in range(SW):
        crest = HEDGE_TOP + (noise(x // 3, 0, 6) % 3) - (1 if (x // 7) % 2 == 0 else 0)
        for y in range(crest, WALK[0]):
            n = noise(x, y, 7)
            col = V1
            if y < crest + 2:
                col = V3 if n < 120 else V2
            elif y < crest + 5:
                col = V2 if n < 170 else V1
            elif n < 30:
                col = V2
            c.put(x, y, col)
        c.put(x, crest - 1, OUT if noise(x, 1, 6) < 40 else c.get(x, crest - 1))
    for bx in (40, 190, 330, 476, 610):  # round bushes in front of the blue wall
        bush(c, bx + noise(bx, 2, 3) % 7 - 3, HEDGE_TOP - 4, 15)
    # The kerb, then the walk of pale pavers.
    c.rect(0, WALK[0], SW - 1, WALK[0], N4)
    c.rect(0, WALK[0] + 1, SW - 1, WALK[0] + 2, N3)
    c.rect(0, WALK[0] + 3, SW - 1, WALK[0] + 3, N2)
    for y in range(WALK[0] + 4, WALK[1] + 1):
        for x in range(SW):
            col = N3
            if (x + (y // 4) * 8) % 16 == 0 or y == WALK[0] + 7:
                col = N2
            elif noise(x, y, 11) < 14:
                col = N2
            elif noise(x, y, 12) < 10:
                col = N4
            c.put(x, y, col)
    for x in range(SW):  # the court's raised edge
        c.put(x, WALK[1] + 1, N1)


def bush(c, cx, cy, r):
    for y in range(int(cy - r) - 1, int(cy + r * 0.6) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            d = math.hypot(x - cx, (y - cy) * 1.1)
            wob = 0.9 + 0.1 * math.sin((math.atan2(y - cy, x - cx)) * 7)
            if d > r * wob:
                continue
            lit = (-(x - cx) * 0.62 - (y - cy) * 0.78) / r
            n = noise(x, y, 13)
            col = V2
            if d > r * wob - 1.2:
                col = OUT if lit < 0.1 else V1
            elif lit > 0.45:
                col = V4 if n < 90 else V3
            elif lit > 0.05:
                col = V3 if n < 110 else V2
            elif lit < -0.4:
                col = V1 if n < 220 else V2
            c.put(x, y, col)


def trees(c):
    """Slim trunks down to the walk and crowns of leaf clumps lit from the upper left."""
    for tx, r, tw in TREES:
        for y in range(BLUE_TOP - 70, WALK[0] + 3):
            for dx in range(tw):
                x = tx + dx - tw // 2
                c.put(x, y, E2 if dx == 0 else (E1 if dx < tw - 1 else S1))
            c.put(tx - tw // 2 - 1, y, OUT)
            c.put(tx + tw - tw // 2, y, OUT)
        for k in range(3):  # roots and the pit
            c.put(tx - tw // 2 - 2 - k, WALK[0] + 2 + k // 2, E1)
            c.put(tx + tw - tw // 2 + 1 + k, WALK[0] + 2 + k // 2, E1)
        # A branch fork into the crown.
        for k in range(14):
            c.put(tx - 1 - k // 2, BLUE_TOP - 72 + 14 - k, E1)
            c.put(tx + 1 + k // 2, BLUE_TOP - 70 + 14 - k, E1)
    for tx, r, tw in TREES:
        rx, ry = r * 1.25, r * 0.95
        cy = 42 + ry  # the crown's top stays under the HUD's calm band
        clumps = [(0.0, 0.0, r * 0.55)]
        for k in range(18):  # leaf clumps scattered in the crown's ellipse, fixed by the hash
            a = (noise(tx, k, 16) / 255.0) * 2 * math.pi
            d = 0.35 + 0.6 * (noise(tx, k, 17) / 255.0)
            clumps.append((math.cos(a) * rx * d * 0.8, math.sin(a) * ry * d * 0.75,
                           r * (0.26 + 0.18 * noise(tx, k, 18) / 255.0)))
        for y in range(int(cy - ry) - 2, int(cy + ry) + 2):
            for x in range(int(tx - rx) - 2, int(tx + rx) + 2):
                best = None
                for ccx, ccy, cr in clumps:
                    d = math.hypot(x - tx - ccx, (y - cy - ccy) * 1.1) / cr
                    if d < 1 and (best is None or ccy > best[2] - 0.001 and d < 1):
                        lit = ((x - tx - ccx) * -0.62 + (y - cy - ccy) * -0.78) / cr
                        best = (d, lit, ccy)  # the lower clump wins: it is nearer the viewer
                if best is None or y < TOP + 6:
                    continue
                d, lit, _ = best
                lit -= 0.35 * (y - cy) / ry  # the crown's underside is in its own shade
                n = noise(x, y, 8)
                if d > 0.86:
                    col = V1 if lit < 0.25 else V2
                elif lit > 0.55:
                    col = V4 if n < 80 else V3
                elif lit > 0.1:
                    col = V3 if n < 70 else V2
                elif lit > -0.45:
                    col = V2 if n < 190 else V1
                else:
                    col = V1 if n < 235 else OUT
                c.put(x, y, col)


def court(c):
    """The playing surface, its lines and texture, the trees' shade, and the concrete apron in front."""
    shade = [(tx + 26, r * 1.3) for tx, r, _ in TREES]  # the sun is high and to the left
    for y in range(WALK[1] + 2, NEAR_Y + 3):
        for x in range(SW):
            X, Z = to_floor(x, y)
            n = noise(x, y, 21)
            col = V2
            if n < 6:
                col = V3
            elif n < 12 or noise(x // 6, y // 2, 22) < 6:
                col = V1
            for sx, sr in shade:  # dappled shade, densest under the crowns
                dx, dy = x - sx, (y - FAR_Y) * 2.2
                wob = 1 + 0.18 * math.sin(x * 0.21 + y * 0.7) + 0.12 * math.sin(x * 0.07 - y * 0.3)
                if dx * dx + dy * dy < (sr * wob) ** 2:
                    edge = dx * dx + dy * dy > (sr * wob * 0.8) ** 2
                    if not edge or (x + y) % 2 == 0:
                        col = V1 if col != V3 else V2
            # Cracks: a few thin dark seams.
            for cx0, cy0, ln, sd in ((150, 262, 40, 1), (360, 310, 52, 2), (520, 280, 34, 3), (250, 322, 30, 4)):
                if 0 <= x - cx0 < ln and abs(y - cy0 - int(3 * math.sin((x - cx0) * 0.25 + sd))) < 1 \
                        and noise(x, sd, 23) < 200:
                    col = V1
            # Lines (white, worn in places): sidelines, baselines, centre line and circle, keys, arcs.
            on = False
            far_near = y <= FAR_Y + 0 or y >= NEAR_Y - 1
            if COURT_X[0] <= X <= COURT_X[1] and far_near and FAR_Y <= y <= NEAR_Y:
                on = True
            for bx in COURT_X:
                if abs(X - bx) < 0.75 / persp(y) + 0.25 and FAR_Y <= y <= NEAR_Y:
                    on = True
            if abs(X - 320) < 0.5 and FAR_Y <= y <= NEAR_Y:
                on = True
            if ring(X - 320, Z, 40, 0.8):
                on = True
            for end in (0, 1):
                ax = X if end == 0 else 640 - X  # mirror the right end onto the left
                if FAR_Y <= y <= NEAR_Y and ax >= COURT_X[0]:
                    lane = 51  # half the key's width, floor px
                    if ax <= 144 and abs(abs(Z) - lane) < 2.0:
                        on = True
                    if abs(ax - 144) < 0.6 and abs(Z) <= lane:
                        on = True
                    if ax > 144 and ring(ax - 144, Z, 38, 0.8):
                        on = True
                    if ax > 50 and ring(ax - 50, Z, THREE_R, 0.8):
                        on = True
                    if ax > 50 and ring(ax - 50, Z, 26, 0.8):
                        on = True
                    for hx in (78, 98, 118):  # lane marks
                        if 0 <= ax - hx < 2.2 and lane + 2 <= abs(Z) < lane + 14:
                            on = True
            if on and FAR_Y <= y <= NEAR_Y:
                col = N4 if noise(x, y, 24) > 22 else N3
            if y > NEAR_Y:  # the court's front edge
                col = N1 if y == NEAR_Y + 1 else N2
            c.put(x, y, col)
    # The apron: concrete slabs, calm for the HUD.
    for y in range(NEAR_Y + 3, SH):
        for x in range(SW):
            col = N2
            n = noise(x, y, 31)
            if y == NEAR_Y + 3:
                col = N3
            elif (x + 20) % 80 == 0 or y == 348:
                col = N1 if n > 60 else N2
            elif (x + 20) % 80 == 1 or y == 349:
                col = N3
            elif n < 7:
                col = N1
            elif n < 16 or noise(x // 5, y // 2, 32) < 12:
                col = N3
            c.put(x, y, col)


def ring(dx, dz, r, width):
    """Is a floor point on a circle of radius r (a line `width` floor px across in X, scaled for the depth)?"""
    # Depth is foreshortened 4x, so the band in Z is 4x wider to keep the painted line 1 px on screen.
    d = math.hypot(dx, dz)
    if d == 0:
        return False
    ux, uz = dx / d, dz / d
    w = math.hypot(ux * width, uz * width / K * 0.9)
    return abs(d - r) < max(width, w) / 2 + 0.3


THREE_R = math.hypot(THREE, (FLOOR_Y + 0.5 - DEPTH_Y) / K)  # crosses the feet line 150 px from the rim


def background():
    c = Canvas(SW, SH, C3)
    sky(c)
    building(c)
    trees(c)
    hedge(c)
    court(c)
    return c.im


# ---------------------------------------------------------------- hoop, 64x128 (left end; mirror for the right)
HOOP_W, HOOP_H = 64, 128
HOOP_AT = (0, 180)  # screen position of the left sprite's top-left
RIM = (50, 48)      # rim centre in the sprite (continuous: pixels 39..60 span it)
BOARD = (34, 37, 18, 53)  # x0, x1, top, bottom (sprite)
POST = (5, 13)  # the lattice post's two rails
BASE_Y = 111    # the bottom of the base frame (screen 291, the court's depth centre)


def hoop_parts():
    back, front = Canvas(HOOP_W, HOOP_H), Canvas(HOOP_W, HOOP_H)
    b = back
    rx, ry = RIM
    # Base: a low frame of square tube on the ground, the post's foot plate and two diagonal stays.
    b.rect(0, BASE_Y - 6, 26, BASE_Y + 1, OUT)
    b.rect(0, BASE_Y - 5, 25, BASE_Y - 4, N3)
    b.rect(0, BASE_Y - 5, 25, BASE_Y - 5, N4)
    b.rect(0, BASE_Y - 1, 25, BASE_Y, N2)
    b.rect(0, BASE_Y - 3, 25, BASE_Y - 2, CLEAR)
    for x in (0, 24):
        b.rect(x, BASE_Y - 5, x + 1, BASE_Y, N3)
    for k in range(10):
        b.put(1 + k * 2 + 1, BASE_Y - 3 + (k % 2), N2)
        b.put(1 + k * 2 + 2, BASE_Y - 2 - (k % 2), N2)
    # Lattice post: two rails with rungs and a zigzag of braces.
    top = 6
    x0, x1 = POST
    b.rect(x0 - 1, top - 1, x1 + 1, BASE_Y - 5, OUT)
    b.rect(x0, top, x1, BASE_Y - 6, CLEAR)
    b.rect(x0, top, x0 + 1, BASE_Y - 6, N3)
    b.rect(x0, top, x0, BASE_Y - 6, N4)
    b.rect(x1 - 1, top, x1, BASE_Y - 6, N2)
    for y in range(top, BASE_Y - 6, 9):
        b.rect(x0 + 2, y, x1 - 2, y, N3)
        b.rect(x0 + 2, y + 1, x1 - 2, y + 1, OUT)
        for k in range(1, 8):  # a brace down to the next rung
            px = x0 + 1 + k if (y // 9) % 2 == 0 else x1 - 1 - k
            if x0 + 2 <= px <= x1 - 2 and y + 1 + k < BASE_Y - 6:
                b.put(px, y + 1 + k, N2)
    b.rect(x0 - 1, top - 2, x1 + 1, top - 1, OUT)  # the cap
    b.rect(x0, top - 2, x1, top - 2, N2)
    for y in (31, 58, 85):  # bolts and a rust stain
        b.put(x0, y, E2)
        b.put(x0, y + 1, E1)
    # The arm: a horizontal truss from the post to the board's back.
    a_top, a_bot = 14, 26
    for x in range(x1 + 1, BOARD[0]):
        b.put(x, a_top - 1, OUT)
        b.put(x, a_top, N4)
        b.put(x, a_top + 1, N3)
        b.put(x, a_top + 2, OUT)
        b.put(x, a_bot - 1, OUT)
        b.put(x, a_bot, N3)
        b.put(x, a_bot + 1, N2)
        b.put(x, a_bot + 2, OUT)
    for k, x in enumerate(range(x1 + 2, BOARD[0] - 1, 5)):  # diagonals
        for t in range(a_top + 3, a_bot - 1):
            dx = (t - a_top - 3) * 5 // (a_bot - a_top - 4)
            px = x + dx if k % 2 == 0 else x + 4 - dx
            if px < BOARD[0] - 1:
                b.put(px, t, N3)
                b.put(px + 1, t, OUT)
    # A stay from the post down to the board's lower bracket.
    for k in range(18):
        x, y = x1 + 1 + k, 50 - k * 2 // 3
        if x < BOARD[0]:
            b.put(x, y, N3)
            b.put(x, y + 1, OUT)
    # Backboard: 4 px thick, seen edge on: lit face, its edge, a dark back.
    bx0, bx1, bt, bb = BOARD
    b.rect(bx0 - 1, bt - 1, bx1 + 1, bb + 1, OUT)
    b.rect(bx0, bt, bx1, bb, N3)
    b.rect(bx0, bt, bx0, bb, N2)
    b.rect(bx0 + 1, bt, bx0 + 2, bb, N4)
    b.rect(bx1, bt, bx1, bb, N3)
    b.rect(bx0, bt, bx1, bt, N4)
    b.rect(bx0 + 1, bb - 1, bx1, bb, N2)
    b.put(bx1, ry - 12, R2)  # the target square's edge seen side-on
    b.put(bx1, ry - 3, R2)
    for y in range(ry - 12, ry - 2):
        b.put(bx1 + 1, y, R1 if y in (ry - 12, ry - 3) else OUT)
    # Bracket and rim (a flat ellipse, 22 wide, 5 tall): the far half on the back sprite.
    b.rect(bx1 + 1, ry - 1, rx - 10, ry + 1, OUT)
    b.rect(bx1 + 1, ry, rx - 10, ry, N1)
    for x in range(rx - RIM_HALF, rx + RIM_HALF):  # seen almost edge on: a far lip and a thicker near lip
        back.put(x, ry - 2, OUT)
        back.put(x, ry - 1, R1)
        front.put(x, ry, R3 if x < rx + 4 else R2)
        front.put(x, ry + 1, R2 if x < rx + 6 else R1)
        front.put(x, ry + 2, OUT)
    for x in (rx - RIM_HALF - 1, rx + RIM_HALF):  # the ends
        front.put(x, ry - 1, OUT)
        front.put(x, ry, OUT)
        front.put(x, ry + 1, OUT)
    front.put(rx - RIM_HALF - 1, ry, R1)
    # Net: 16 px of cords narrowing to the bottom; the back cords darker, on the back sprite.
    depth = 16
    for y in range(ry + 2, ry + depth + 1):
        t = (y - ry - 2) / (depth - 2)
        half = RIM_HALF - 0.5 - 4.5 * min(1.0, t * 1.3)
        left, right = rx - half, rx + half
        for i in range(6):
            u = i / 5.0
            fx = left + (right - left) * ((u + t * 0.35) % 1.0)  # cords twist across the net
            gx = left + (right - left) * ((u - t * 0.35) % 1.0)
            front.put(int(math.floor(fx)), y, N4 if i % 2 == 0 else N3)
            if back.get(int(math.floor(gx)), y)[3] == 0:
                back.put(int(math.floor(gx)), y, N2)
        if y == ry + depth:
            for x in range(int(left), int(right) + 1):
                front.put(x, y, N3 if x % 2 else N4)
    return back.im, front.im


# ---------------------------------------------------------------- small sprites
def athlete_shadow(w=24, h=6):
    im = Canvas(w, h)
    for y in range(h):
        for x in range(w):
            d = ((x - w / 2 + 0.5) / (w / 2)) ** 2 + ((y - h / 2 + 0.5) / (h / 2)) ** 2
            if d < 0.45 or (d < 1.0 and (x + y) % 2 == 0):
                im.put(x, y, OUT)
    return im.im


GLOW_PHASES = [0.0, 1.6, 3.2, 4.8]  # one flicker cycle
TONGUES = [(0.0, 3.2, 12.5), (-2.6, 2.0, 9.5), (2.4, 1.8, 8.0)]  # (tail drift in y, half-width, length)


def super_glow():
    """A flame trail: a round hot head at (13, 8) (behind the ball), three flickering tongues streaming to the
    left, sparks off the tail; warm colours only."""
    im = Canvas(64, 16)
    hx, cy = 13.0, 7.5
    for k, ph in enumerate(GLOW_PHASES):
        ox = k * 16
        heat = {}
        for y in range(16):
            for x in range(16):
                best = None
                if math.hypot(x + 0.5 - hx, y + 0.5 - cy) <= 3.4:
                    best = 1.0 - math.hypot(x + 0.5 - hx, y + 0.5 - cy) / 6.0
                for i, (drift, w, ln) in enumerate(TONGUES):
                    ln_k = ln + 1.5 * math.sin(ph + i * 2.1)
                    along = (hx - x - 0.5) / ln_k
                    if not 0.0 <= along <= 1.0:
                        continue
                    mid = cy + drift * along + 1.3 * math.sin(along * 6.0 + ph + i) * along
                    half = w * (1 - along) ** 1.1
                    dy = abs(y + 0.5 - mid)
                    if dy <= half + 0.15:
                        t = (1 - along) * (1 - 0.6 * dy / (half + 0.2))
                        best = t if best is None else max(best, t)
                if best is not None:
                    heat[(x, y)] = best
        for (x, y), t in heat.items():
            col = N4 if t > 0.62 else E4 if t > 0.45 else R3 if t > 0.25 else R2
            im.put(ox + x, y, col)
        for (x, y), t in heat.items():  # a dark red lower edge
            if (x, y + 1) not in heat and y + 1 < 16 and t < 0.6:
                im.put(ox + x, y + 1, R1)
        for i in range(3):  # sparks shed from the tail
            sx, sy = int(noise(k, i, 41) % 5), int(3 + noise(k, i, 42) % 10)
            if (sx, sy) not in heat:
                im.put(ox + sx, sy, R3 if i else E4)
    return im.im


CONFETTI = [R2, R3, E4, N4, C3, V4, B3]


def score_burst():
    """A basket's burst: a flash, then confetti flying out and falling, 4 frames of 32x32."""
    im = Canvas(128, 32)
    cx, cy = 15.5, 15.5
    for k in range(4):
        ox = k * 32
        if k == 0:  # the flash: a four-point star
            for i in range(-7, 8):
                w = 1 if abs(i) > 3 else 2
                for j in range(-w + 1, w):
                    im.put(ox + int(cx + i), int(cy + j), N4 if abs(i) < 5 else E4)
                    im.put(ox + int(cx + j), int(cy + i), N4 if abs(i) < 5 else E4)
            for i in range(-3, 4):
                im.put(ox + int(cx + i), int(cy + i), E4)
                im.put(ox + int(cx + i), int(cy - i), E4)
        r = (0, 8.0, 12.0, 14.0)[k]
        fall = (0, 0, 2, 5)[k]
        for p in range(30 if k else 0):
            a = p * 2 * math.pi / 30 + (noise(p, 1, 43) % 60) / 100.0
            rr = r * (0.45 + (noise(p, 2, 44) % 60) / 100.0)
            x = int(round(cx + math.cos(a) * rr))
            y = int(round(cy + math.sin(a) * rr * 0.9 + fall))
            if k == 3 and noise(p, 3, 45) < 110:
                continue  # fading out
            col = CONFETTI[p % len(CONFETTI)]
            horiz = (p + k) % 2 == 0
            for dx, dy in ((0, 0), (1, 0) if horiz else (0, 1)):
                if 0 <= x + dx < 32 and 0 <= y + dy < 32:
                    im.put(ox + x + dx, y + dy, col)
        if k == 1:  # a ring of sparkle round the flash
            for p in range(8):
                a = p * math.pi / 4
                im.put(ox + int(cx + math.cos(a) * 5), int(cy + math.sin(a) * 5), N4)
    return im.im


# ---------------------------------------------------------------- checks, files, review
def check_palette(name, im):
    palette = set(PAL.values())
    for _, p in im.getcolors(1 << 20):
        if p[3] not in (0, 255):
            sys.exit(f"{name}: half-transparent pixel {p}")
        if p[3] and p not in palette:
            sys.exit(f"{name}: colour {p} is not in upl_core_v1")


def sprites():
    back, front = hoop_parts()
    out = {
        "bb_side_court_bg_v01": background(),
        "bb_side_hoop_back_v01": back,
        "bb_side_hoop_front_v01": front,
        "bb_side_athlete_shadow_v01": athlete_shadow(),
        "bb_side_super_glow_v01": super_glow(),
        "bb_side_score_burst_v01": score_burst(),
    }
    for name, im in out.items():
        check_palette(name, im)
    return out


REUSED = {
    "ball": ("versus_ball_v01", [12, 12], 4),
    "ball_shadow": ("versus_shadow_v01", None, 1),
    "old_athlete_shadow": ("versus_athlete_shadow_v01", None, 1),
    "dust": ("versus_dust_v01", [16, 10], 4),
}


def court_data(sp):
    res = "res://assets/minigames/basketball/side/%s.png"
    vres = "res://assets/minigames/basketball/versus/%s.png"
    reused = {}
    for key, (name, frame, count) in REUSED.items():
        with Image.open(os.path.join(VERSUS, name + ".png")) as im:
            size = list(im.size)
        entry = {"path": vres % name, "size": size, "reused": True}
        if frame:
            entry.update(frame=frame, frames=count)
        reused[key] = entry
    left_board = [HOOP_AT[0] + BOARD[0], HOOP_AT[0] + BOARD[1] + 1]
    return {
        "screen": [SW, SH],
        "floor_y": FLOOR_Y,
        "court_x": list(COURT_X),
        "court_centre_x": 320,
        "rim_centres": [list(r) for r in RIMS],
        "rim_half_width": RIM_HALF,
        "net_depth": 16,
        "backboards": [
            {"x": left_board, "top": HOOP_AT[1] + BOARD[2], "bottom": HOOP_AT[1] + BOARD[3] + 1},
            {"x": [SW - left_board[1], SW - left_board[0]], "top": HOOP_AT[1] + BOARD[2],
             "bottom": HOOP_AT[1] + BOARD[3] + 1},
        ],
        "backboard_note": "x is [left, right) in screen px; top and bottom are screen rows ([top, bottom)).",
        "three_point_distance": THREE,
        "court_depth": {"far_sideline_y": FAR_Y, "near_sideline_y": NEAR_Y, "depth_centre_y": DEPTH_Y,
                        "hoop_ground_y": HOOP_AT[1] + BASE_Y},
        "hud_calm": {"top": [0, 40], "bottom": [330, 360]},
        "background": {"path": res % "bb_side_court_bg_v01", "size": [SW, SH]},
        "hoop_back": {"path": res % "bb_side_hoop_back_v01", "size": [HOOP_W, HOOP_H]},
        "hoop_front": {"path": res % "bb_side_hoop_front_v01", "size": [HOOP_W, HOOP_H]},
        "hoop_anchor": {"rim_centre": list(RIM), "left_position": list(HOOP_AT),
                        "right_position": [SW - HOOP_W, HOOP_AT[1]], "right_flip_h": True,
                        "note": "rim_centre is a continuous point in the sprite (pixels 39..60 span the rim); the "
                                "left sprite's top-left goes at left_position, the right one is flipped "
                                "horizontally with its top-left at right_position. Draw hoop_back behind the "
                                "players and the ball, hoop_front over the ball."},
        "athlete_shadow": {"path": res % "bb_side_athlete_shadow_v01", "size": list(sp["bb_side_athlete_shadow_v01"].size)},
        "super_glow": {"path": res % "bb_side_super_glow_v01", "frame": [16, 16], "frames": 4,
                       "note": "the flame's head is at (13, 7.5) of a frame, its tail to the left; put the head on "
                               "the ball's centre and flip it for a ball moving left"},
        "score_burst": {"path": res % "bb_side_score_burst_v01", "frame": [32, 32], "frames": 4,
                        "note": "centred on (16, 16) of a frame"},
        "reused": reused,
        "sizes": {name: list(im.size) for name, im in sp.items()},
    }


def json_text(data):
    items = list(data.items())
    lines = ["{"]
    for k, (key, value) in enumerate(items):
        lines.append("  %s: %s%s" % (json.dumps(key), json.dumps(value), "," if k < len(items) - 1 else ""))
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


def outputs(sp):
    files = {os.path.join(RUNTIME, name + ".png"): png_bytes(im) for name, im in sp.items()}
    files[COURT_JSON] = json_text(court_data(sp)).encode("utf-8")
    return files


def scene(sp):
    """A 640x360 mock of a match: athletes at x 200 (facing right) and 420 (facing left, blocking), a ball at the
    right rim. Reads the chibi athlete sheets (run make_athlete_chibi.py first)."""
    sys.path.insert(0, os.path.join(ROOT, "game/art_source/char_athlete_v02"))
    import make_athlete_chibi as chibi
    with open(chibi.FRAMES_JSON, encoding="utf-8") as f:
        frames = json.load(f)
    sheets = {}
    for name in ["body", "jersey_red", "jersey_green"] + ["hair_" + s for s in chibi.HAIR_STYLES]:
        with Image.open(os.path.join(chibi.RUNTIME, chibi.PREFIX + name + ".png")) as im:
            sheets[name] = im.convert("RGBA")
    look_a = chibi.dress(sheets, "red", "skin_light", "short", "hair_black")
    look_b = chibi.dress(sheets, "green", "skin_tan", "ponytail", "hair_dark_brown")
    fw, fh = frames["frame"]

    def cell(sheet, anim, i, flip):
        row = frames["anims"][anim]["row"]
        im = sheet.crop((i * fw, row * fh, (i + 1) * fw, (row + 1) * fh))
        return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im

    im = sp["bb_side_court_bg_v01"].copy()
    back, front = sp["bb_side_hoop_back_v01"], sp["bb_side_hoop_front_v01"]
    im.alpha_composite(back, HOOP_AT)
    im.alpha_composite(back.transpose(Image.FLIP_LEFT_RIGHT), (SW - HOOP_W, HOOP_AT[1]))
    shadow = sp["bb_side_athlete_shadow_v01"]
    with Image.open(os.path.join(VERSUS, "versus_ball_v01.png")) as b:
        ball = b.convert("RGBA").crop((12, 0, 24, 12))
    with Image.open(os.path.join(VERSUS, "versus_shadow_v01.png")) as b:
        ball_shadow = b.convert("RGBA")
    with Image.open(os.path.join(VERSUS, "versus_dust_v01.png")) as b:
        dust = b.convert("RGBA").crop((16, 0, 32, 10))
    # Athlete A dribbling at x = 200, athlete B in the air blocking at x = 420, facing left.
    for x, lift in ((200, 0), (420, 22)):
        im.alpha_composite(shadow, (x - 12, FLOOR_Y - 3))
    a = cell(look_a, "dribble", 0, False)
    im.alpha_composite(a, (200 - 16, FLOOR_Y - 48))
    hx, hy = frames["anims"]["dribble"]["hand"][0]
    im.alpha_composite(ball_shadow, (200 + hx - 6, FLOOR_Y - 3))
    im.alpha_composite(ball, (200 + hx - 6, FLOOR_Y + hy - 6))
    im.alpha_composite(dust, (200 - 22, FLOOR_Y - 9))
    bimg = cell(look_b, "block", 1, True)
    im.alpha_composite(bimg, (420 - 16, FLOOR_Y - 48 - 22))
    # A supershot ball dropping into the right rim, its flame trail behind it.
    rx, ry = RIMS[1]
    glow = sp["bb_side_super_glow_v01"].crop((16, 0, 32, 16))
    im.alpha_composite(glow, (rx - 2 - 13, ry - 4 - 8))
    im.alpha_composite(ball, (rx - 2 - 6, ry - 4 - 6))
    im.alpha_composite(front.transpose(Image.FLIP_LEFT_RIGHT), (SW - HOOP_W, HOOP_AT[1]))
    im.alpha_composite(front, HOOP_AT)
    burst = sp["bb_side_score_burst_v01"].crop((32, 0, 64, 32))
    im.alpha_composite(burst, (rx - 16, ry + 6 - 16))
    return im


def write_review(sp):
    os.makedirs(REVIEW, exist_ok=True)
    bg = V1
    for name, im in sp.items():
        opaque = im.getextrema()[3][0] == 255
        flat = im if opaque else Image.new("RGBA", (im.width + 8, im.height + 8), bg)
        if not opaque:
            flat.alpha_composite(im, (4, 4))
        flat.save(os.path.join(REVIEW, name + "_1x.png"))
        if name != "bb_side_court_bg_v01":
            flat.resize((flat.width * 4, flat.height * 4), Image.NEAREST).save(os.path.join(REVIEW, name + "_4x.png"))
    bgim = sp["bb_side_court_bg_v01"]
    bgim.resize((SW * 2, SH * 2), Image.NEAREST).save(os.path.join(REVIEW, "bb_side_court_bg_v01_2x.png"))
    # The left hoop over its background crop at 1x, 2x and 4x.
    crop = bgim.crop((HOOP_AT[0], HOOP_AT[1], HOOP_AT[0] + HOOP_W, HOOP_AT[1] + HOOP_H))
    crop.alpha_composite(sp["bb_side_hoop_back_v01"])
    crop.alpha_composite(sp["bb_side_hoop_front_v01"])
    for s in (1, 2, 4):
        crop.resize((HOOP_W * s, HOOP_H * s), Image.NEAREST).save(os.path.join(REVIEW, f"hoop_on_court_{s}x.png"))
    mock = scene(sp)
    mock.save(os.path.join(REVIEW, "side_scene_mock_1x.png"))
    mock.resize((SW * 2, SH * 2), Image.NEAREST).save(os.path.join(REVIEW, "side_scene_mock_2x.png"))
    os.makedirs(ATHLETE_REVIEW, exist_ok=True)
    mock.resize((SW * 2, SH * 2), Image.NEAREST).save(os.path.join(ATHLETE_REVIEW, "side_scene_mock_2x.png"))


def main():
    check = "--check" in sys.argv[1:]
    sp = sprites()
    files = outputs(sp)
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
    write_review(sp)
    print(json.dumps({"ok": True, "sprites": {n: list(im.size) for n, im in sp.items()}}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
