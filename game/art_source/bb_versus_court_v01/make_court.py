"""Versus court set v01 (G8): the full-court floor, its backdrop, the hoop, the ball, shadows and dash dust.

Code-drawn pixel art (no image model), in the manner of char_paperdoll_v02/make_paperdoll.py. Every colour is
read from game/art_source/palettes/upl_core_v1.json; the script stops on any other colour or a half-transparent
pixel (the shadows are a checker of opaque and clear pixels). An outdoor campus court like the one behind Tòa C
(game/references/basketball/uit_court_1_reference.png, viewed, not traced): dark green paint, terracotta keys and
centre circle, white lines, a concrete apron; behind the far sideline a chain-link fence on a low wall, a hedge,
trees and a white and blue teaching block. No blue on the court itself.

The match's projection: a thing at world (x, y, z) is drawn at screen (x - camera_x + 320, 240 + y - z).
World: x -480..480 along the court, y -100..100 across, rims above (+-440, 0) at z 60, radius 15.

Runtime sprites (game/assets/minigames/basketball/versus):
    versus_court_floor_v01.png      1056x232  world x -528..528, y -112..120; world (0, 0) is pixel (528, 112)
    versus_backdrop_v01.png         256x140   tiles along x; its rows 128..139 repeat the floor's rows 0..11
    versus_hoop_v01.png             64x104    the left hoop (mirror it for the right); base (14, 98), rim (44, 38)
    versus_hoop_front_v01.png       64x104    the same canvas: only the rim's near half and the net, to draw
                                              over a ball that drops through
    versus_ball_v01.png             48x12     4 frames of 12x12, a quarter turn of the seams
    versus_shadow_v01.png           12x6      the ball's ground shadow
    versus_athlete_shadow_v01.png   16x6
    versus_dust_v01.png             64x10     4 frames of 16x10
and game/data/minigames/basketball/versus_art.json. Review sheets: every sprite at 1x and 4x, and
court_scene_preview_{1x,2x}.png, a 640x360 mock of a match at camera_x = -192 (it reads the athlete sheets of
char_athlete_v01, so run make_athlete.py first).

    python make_court.py [<runtime_out_dir> <review_out_dir> <art_json>]
"""
from PIL import Image
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))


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
CLEAR = (0, 0, 0, 0)


def noise(x, y, seed=0):
    """A fixed hash of a pixel: 0..255."""
    h = (x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFF


# ---------------------------------------------------------------- floor, 1056x232
FLOOR_W, FLOOR_H = 1056, 232
ORIGIN = (528, 112)  # pixel of world (0, 0)
HALF_X, HALF_Y, HOOP_X, THREE = 480, 100, 440, 150
KEY_X, KEY_Y, FT_R, CENTRE_R = 360, 40, 30, 36
TREE_SHADE = ((52, 30), (150, 36), (226, 27))  # (x in the backdrop's tile, radius): under its three trees


def apron(xw, row):
    """Worn concrete beyond the paint. `row` counts from the floor's top row; periodic in x every 256 px, so the
    backdrop's bottom strip can repeat it."""
    x = xw % 256
    n = noise(x, row, 1)
    if x % 32 == 0 or row % 32 == 20:  # slab joints
        return N1 if n > 40 else N2
    if x % 32 == 1 or row % 32 == 21:
        return N3
    if n < 3:
        return N1
    if n < 12 or noise(x // 4, row // 2, 2) < 16:  # grit, pale stains
        return N3
    return N2


def floor():
    im = Image.new("RGBA", (FLOOR_W, FLOOR_H), N2)
    px = im.load()
    for row in range(FLOOR_H):
        for col in range(FLOOR_W):
            xw, yw = col - ORIGIN[0] + 0.5, row - ORIGIN[1] + 0.5
            ax, ay = abs(xw), abs(yw)
            n = noise(col, row)
            if ax > HALF_X + 8 or ay > HALF_Y + 8:
                c = apron(col - ORIGIN[0], row)
                if ax < HALF_X + 9 and ay < HALF_Y + 9:  # the paint's edge
                    c = N1
                px[col, row] = c
                continue
            # Paint: dark green with a few flecks and scuffs; the trees' shade falls along the far side.
            c = V1
            if n < 3 or noise(col // 5, row // 2, 5) < 5:
                c = V2
            for tx, r in TREE_SHADE:
                dx, dy = (col - ORIGIN[0] - tx + 128) % 256 - 128, (yw + 104) * 1.6
                if dx * dx + dy * dy < r * r * (0.8 + 0.2 * math.sin(dx * 0.9)) and col % 2 == 0 and row % 2 == 0:
                    c = OUT
            d_rim = math.hypot(ax - HOOP_X, yw)
            in_key = ax >= KEY_X and ay < KEY_Y and ax < HALF_X
            d_centre = math.hypot(xw, yw)
            if in_key or d_centre < CENTRE_R:
                c = R2 if n < 4 or noise(col // 4, row // 2, 3) < 7 else R1
            # Shadow under the board and rim.
            sx, sy = (ax - 452) / 24.0, (yw - 4) / 10.0
            if sx * sx + sy * sy < 1 and (col + row) % 2 == 0:
                c = OUT
            # Lines, 2 px.
            line = False
            if ax < HALF_X and ay < HALF_Y:
                line |= ax >= HALF_X - 2 or ay >= HALF_Y - 2  # boundary
                line |= ax < 1  # centre line
                line |= abs(d_centre - CENTRE_R) < 1
                line |= ax >= KEY_X and ((ax < KEY_X + 2 and ay < KEY_Y) or (KEY_Y - 2 <= ay < KEY_Y))
                line |= ax < KEY_X and abs(math.hypot(ax - KEY_X, yw) - FT_R) < 1  # free-throw arc
                line |= abs(d_rim - THREE) < 1  # three-point line
                line |= KEY_Y <= ay < KEY_Y + 4 and any(m <= ax < m + 2 for m in (388, 408, 428))  # lane marks
                line |= ax < HOOP_X and abs(d_rim - 22) < 0.75  # the small arc under the rim
            if line:
                c = N3 if noise(col, row, 4) < 16 else N4
            px[col, row] = c
    return im


# ---------------------------------------------------------------- backdrop, 256x140, tiles along x
BACK_W, BACK_H = 256, 140


def backdrop():
    im = Image.new("RGBA", (BACK_W, BACK_H), C3)
    px = im.load()

    def put(x, y, c):
        if 0 <= y < BACK_H:
            px[x % BACK_W, y] = c

    def rect(x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                put(x, y, c)

    # Sky: pale towards the roofs, and two flat clouds.
    for y in range(0, 40):
        for x in range(BACK_W):
            if y > 13 and (x + y) % 2 == 0 and (y > 18 or y % 2 == 0):
                put(x, y, N4)
    for cx, cy, w in ((60, 9, 26), (188, 15, 34), (232, 6, 14)):
        for dx in range(-w, w + 1):
            h = int(3 * math.sqrt(max(0.0, 1 - (dx / w) ** 2)) + 0.5 + (noise(cx + dx // 4, 7, 5) % 2))
            for dy in range(-h, 2):
                put(cx + dx, cy + dy, N4)
            put(cx + dx, cy + 2, C3 if dx % 2 else N4)
    # Teaching block: a parapet, two white floors of windows, a blue ground floor; bays of 64 px.
    top = 22
    rect(0, top, 255, top + 3, N3)
    rect(0, top, 255, top, N4)
    rect(0, top + 4, 255, 63, N4)
    rect(0, 64, 255, 67, C3)  # the blue band's lit ledge
    rect(0, 68, 255, 118, C2)
    for bay in range(0, BACK_W, 64):
        for floor_y in (30, 48):  # upper floors: a strip of four windows per bay
            rect(bay + 6, floor_y - 2, bay + 57, floor_y - 2, N3)
            for i in range(4):
                x0 = bay + 7 + i * 13
                rect(x0, floor_y, x0 + 10, floor_y + 9, C1)
                rect(x0, floor_y, x0 + 10, floor_y, DEEP)
                rect(x0 + 5, floor_y, x0 + 5, floor_y + 9, N3)
                for k in range(3):  # a slanted reflection
                    put(x0 + 1 + k, floor_y + 3 - k, C2)
                    put(x0 + 7 + k, floor_y + 7 - k, C2)
                rect(x0 - 1, floor_y + 10, x0 + 11, floor_y + 10, N3)
            rect(bay + 6, floor_y + 12, bay + 57, floor_y + 12, N3)
        rect(bay + 18, 60, bay + 24, 63, N3)  # air conditioners on the ledge
        rect(bay + 19, 61, bay + 23, 62, N2)
        rect(bay + 40, 60, bay + 46, 63, N3)
        rect(bay + 41, 61, bay + 45, 62, N2)
        rect(bay, top + 4, bay + 2, 118, N3)  # the column between bays
        rect(bay, top + 4, bay, 63, N4)
        rect(bay + 3, top + 4, bay + 3, 63, N2)
        rect(bay, 68, bay + 2, 118, C3)
        rect(bay + 3, 68, bay + 3, 118, C1)
        rect(bay + 10, 76, bay + 55, 98, C1)  # ground-floor windows, dark
        rect(bay + 10, 76, bay + 55, 76, DEEP)
        for x0 in (bay + 21, bay + 33, bay + 44):
            rect(x0, 76, x0, 98, C2)
        rect(bay + 10, 87, bay + 55, 87, C2)
        for k in range(5):
            put(bay + 13 + k, 84 - k, C2)
            put(bay + 37 + k, 95 - k, C2)
    # Hedge along the building's foot.
    for x in range(BACK_W):
        crest = 101 + (noise(x // 3, 0, 6) % 3) - (2 if (x // 8) % 2 == 0 else 0)
        for y in range(crest, 122):
            n = noise(x, y, 7)
            c = V1
            if y < crest + 3:
                c = V3 if n < 150 else V4
            elif y < crest + 8:
                c = V2 if n < 190 else V3
            elif n < 50:
                c = V2
            put(x, y, c)
    # Trees: a trunk and a crown of leaf clumps, lit from the upper left.
    for tx, crown_y, r, trunk_w in ((38, 44, 26, 4), (132, 30, 31, 5), (214, 50, 23, 4)):
        for y in range(crown_y + r // 2, 122):
            for dx in range(trunk_w):
                put(tx + dx - trunk_w // 2, y, E2 if dx == 0 else E1)
            put(tx + trunk_w // 2, y, OUT)
        clumps = [(0, 0, r * 0.62)]
        for k in range(9):
            a = k * 2 * math.pi / 9 + 0.3
            clumps.append((math.cos(a) * r * 0.62, math.sin(a) * r * 0.42, r * (0.34 + 0.09 * (k % 3))))
        for y in range(crown_y - r, crown_y + r):
            for x in range(tx - r - 6, tx + r + 7):
                best = None
                for cx, cy, cr in clumps:
                    d = math.hypot(x - tx - cx, (y - crown_y - cy) * 1.15) / cr
                    if d < 1 and (best is None or d < best[0]):
                        lit = ((x - tx - cx) * -0.62 + (y - crown_y - cy) * -0.78) / cr
                        best = (d, lit)
                if best is None:
                    continue
                d, lit = best
                n = noise(x, y, 8)
                if d > 0.86:
                    c = V1 if lit < 0.2 else V2
                elif lit > 0.45:
                    c = V4 if n < 70 else V3
                elif lit > 0.0:
                    c = V3 if n < 60 else V2
                elif lit > -0.5:
                    c = V2 if n < 200 else V1
                else:
                    c = V1 if n < 235 else OUT
                put(x, y, c)
    # Chain-link fence in front: posts, a top rail, the mesh; then the low wall.
    for y in range(86, 120):
        for x in range(BACK_W):
            if (x + y) % 6 == 0 or (x - y) % 6 == 0:
                put(x, y, N2)
    rect(0, 84, 255, 84, N4)
    rect(0, 85, 255, 85, N1)
    for x0 in range(30, BACK_W, 64):
        rect(x0, 82, x0 + 1, 119, N4)
        rect(x0 + 2, 82, x0 + 2, 119, N1)
    rect(0, 120, 255, 120, N4)
    rect(0, 121, 255, 125, N3)
    rect(0, 126, 255, 126, N2)
    rect(0, 127, 255, 127, N1)
    for x in range(BACK_W):
        if x % 32 == 16:
            rect(x, 121, x, 126, N2)
        elif noise(x, 3, 9) < 20:
            put(x, 122 + noise(x, 4, 9) % 4, N2)
    # The apron between the wall and the sideline: the floor's own top rows.
    for row in range(12):
        for x in range(BACK_W):
            put(x, 128 + row, apron(x, row))
    for x in range(BACK_W):  # the wall's shadow on it
        if x % 2 == 0:
            put(x, 128, N1)
    return im


# ---------------------------------------------------------------- hoop, 64x104 (left end; faces +x)
HOOP_W, HOOP_H = 64, 104
HOOP_BASE, HOOP_RIM = (14, 98), (44, 38)


def rim_ring(x, y):
    """Is the pixel on the rim's ring (an ellipse 30 wide, 11 tall)?"""
    dx, dy = x - HOOP_RIM[0] + 0.5, y - HOOP_RIM[1] + 0.5
    return (dx / 15.0) ** 2 + (dy / 5.5) ** 2 <= 1 and (dx / 13.0) ** 2 + (dy / 3.6) ** 2 > 1


def hoop_parts():
    """(back, front): the stand, board and far half of the rim; the near half of the rim and the net."""
    back, front = Image.new("RGBA", (HOOP_W, HOOP_H), CLEAR), Image.new("RGBA", (HOOP_W, HOOP_H), CLEAR)
    rx, ry = HOOP_RIM
    bx, by = HOOP_BASE

    def rect(im, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                im.putpixel((x, y), c)

    def seg(im, x0, y0, x1, y1, c, thick=2):
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n + 1):
            x, y = round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)
            for k in range(thick):
                im.putpixel((x, y + k), c)

    # Weighted foot on the ground, the post, two struts to the back of the board.
    rect(back, bx - 10, by - 5, bx + 9, by + 2, OUT)
    rect(back, bx - 9, by - 4, bx + 8, by - 2, N3)
    rect(back, bx - 9, by - 4, bx + 8, by - 4, N4)
    rect(back, bx - 9, by - 1, bx + 8, by + 1, N2)
    rect(back, bx - 9, by + 1, bx + 8, by + 1, N1)
    rect(back, bx - 3, 26, bx + 2, by - 5, OUT)
    rect(back, bx - 2, 27, bx + 1, by - 5, N3)
    rect(back, bx - 2, 27, bx - 2, by - 5, N4)
    rect(back, bx + 1, 27, bx + 1, by - 5, N2)
    for y in range(34, by - 6, 12):  # rust and bolts
        back.putpixel((bx, y), E2)
    rect(back, bx - 1, by - 22, bx, by - 15, R2)  # a painted band
    seg(back, bx + 2, 31, rx - 20, 27, OUT, 4)
    seg(back, bx + 2, 32, rx - 20, 28, N3, 2)
    seg(back, bx + 2, 52, rx - 19, 42, OUT, 4)
    seg(back, bx + 2, 53, rx - 19, 43, N2, 2)
    # Board: a slanted panel, its far edge up and to the right, with the target square.
    x0, x1 = rx - 20, rx - 11
    for x in range(x0 - 1, x1 + 2):
        t = (min(max(x, x0), x1) - x0) / (x1 - x0)
        top, bottom = ry - 20 - round(12 * t), ry + 9 - round(12 * t)
        for y in range(top - 1, bottom + 2):
            edge = x < x0 or x > x1 or y < top or y > bottom
            c = OUT if edge else N4
            if not edge:
                if x == x1 or y == bottom:
                    c = N3
                if y in (top + 1, bottom - 1) or x in (x0 + 1, x1 - 1):
                    c = N2  # frame line
                mid = (top + bottom) // 2
                if x0 + 3 <= x <= x1 - 3 and mid + 1 <= y <= mid + 9 \
                        and (x in (x0 + 3, x1 - 3) or y in (mid + 1, mid + 9)):
                    c = R2  # target square
            back.putpixel((x, y), c)
    # Rim bracket and ring.
    rect(back, rx - 17, ry - 2, rx - 14, ry + 1, OUT)
    rect(back, rx - 16, ry - 1, rx - 14, ry, R1)
    for y in range(ry - 8, ry + 9):
        for x in range(rx - 17, rx + 17):
            near = y >= ry
            im = front if near else back
            if rim_ring(x, y):
                c = R2
                if not near and x < rx + 4:
                    c = R3  # lit far-left arc
                if near and y >= ry + 4:
                    c = R1
                im.putpixel((x, y), c)
            elif ((x - rx + 0.5) / 16.0) ** 2 + ((y - ry + 0.5) / 6.5) ** 2 <= 1 \
                    and ((x - rx + 0.5) / 15.0) ** 2 + ((y - ry + 0.5) / 5.5) ** 2 > 1 and im.getpixel((x, y))[3] == 0:
                im.putpixel((x, y), OUT)
    # Net: six cords that narrow, three hoops of cord, open between.
    for y in range(ry + 2, ry + 21):
        t = (y - ry - 2) / 18.0
        half = 13.0 - 6.5 * min(1.0, t * 1.4)
        for i in range(6):
            fx = rx - 0.5 + (i / 5.0 * 2 - 1) * half
            x = int(math.floor(fx + 0.5))
            if front.getpixel((x, y))[3] == 0:
                front.putpixel((x, y), N4 if i < 4 else N3)
        if (y - ry) % 5 == 0:
            for x in range(int(rx - half), int(rx + half)):
                if front.getpixel((x, y))[3] == 0:
                    front.putpixel((x, y), N3)
    return back, front


def hoop():
    back, front = hoop_parts()
    whole = back.copy()
    whole.alpha_composite(front)
    return whole, front


# ---------------------------------------------------------------- ball, 4 x 12x12
def ball():
    im = Image.new("RGBA", (48, 12), CLEAR)
    for k in range(4):
        a = k * math.pi / 4
        ca, sa = math.cos(a), math.sin(a)
        for y in range(12):
            for x in range(12):
                dx, dy = x - 5.5, y - 5.5
                d = math.hypot(dx, dy)
                if d >= 6.0:
                    continue
                c = OUT
                if d < 5.0:
                    u, v = dx * ca + dy * sa, -dx * sa + dy * ca
                    light = -dx * 0.62 - dy * 0.78
                    c = R3
                    if light < -2.0:
                        c = R2
                    if light > 2.6 and d < 3.6:
                        c = E4
                    if abs(v) < 0.55 or abs(math.hypot(abs(u) - 6.6, v) - 4.4) < 0.55:
                        c = E1  # seams
                im.putpixel((k * 12 + x, y), c)
    return im


# ---------------------------------------------------------------- shadows and dust
def shadow(w, h):
    """A ground shadow: solid in the middle, a checker towards the rim."""
    im = Image.new("RGBA", (w, h), CLEAR)
    for y in range(h):
        for x in range(w):
            d = ((x - w / 2 + 0.5) / (w / 2)) ** 2 + ((y - h / 2 + 0.5) / (h / 2)) ** 2
            if d < 0.42 or (d < 1.0 and (x + y) % 2 == 0):
                im.putpixel((x, y), OUT)
    return im


DUST = [  # per frame: puffs (cx, cy, r) and how much of each is eaten away (0..255)
    ([(5, 7, 2.2)], 0),
    ([(5, 6, 3.0), (10, 7, 2.4)], 0),
    ([(4, 5, 3.2), (10, 5, 3.0), (7, 3, 2.2)], 60),
    ([(3, 4, 2.6), (11, 3, 2.6), (7, 2, 1.8)], 150),
]


def dust():
    im = Image.new("RGBA", (64, 10), CLEAR)
    for k, (puffs, eaten) in enumerate(DUST):
        for y in range(10):
            for x in range(16):
                best = None
                for cx, cy, r in puffs:
                    d = math.hypot(x - cx, y - cy) / r
                    if d <= 1 and (best is None or d < best[0]):
                        best = (d, (x - cx) * -0.62 + (y - cy) * -0.78)
                if best is None or noise(x, y, 20 + k) < eaten:
                    continue
                c = N3
                if best[1] > 0.6:
                    c = N4
                elif best[1] < -1.2 or best[0] > 0.9:
                    c = N2
                im.putpixel((k * 16 + x, y), c)
    return im


# ---------------------------------------------------------------- checks and review
def check(name, im):
    palette = set(PAL.values())
    for _, p in im.getcolors(1 << 20):
        if p[3] not in (0, 255):
            sys.exit(f"{name}: half-transparent pixel {p}")
        if p[3] and p not in palette:
            sys.exit(f"{name}: colour {p} is not in upl_core_v1")


def scene(sprites, athlete_dir, frames_json):
    """A 640x360 mock of a match at camera_x = -192, composed with the match's projection."""
    cam = -192
    im = Image.new("RGBA", (640, 360), OUT)
    sx = lambda x: int(x - cam + 320)  # noqa: E731
    sy = lambda y, z=0: int(240 + y - z)  # noqa: E731
    im.alpha_composite(sprites["versus_court_floor_v01"], (sx(-ORIGIN[0]), sy(-ORIGIN[1])))
    for k in range(-4, 4):
        x = sx(k * BACK_W)
        if -BACK_W < x < 640:
            im.alpha_composite(sprites["versus_backdrop_v01"], (x, 0))
    with open(frames_json, encoding="utf-8") as f:
        frames = json.load(f)
    fw, fh = frames["frame"]
    sheets = {}

    def athlete(name, anim, view, index, flip=False):
        if name not in sheets:
            sheets[name] = Image.open(os.path.join(athlete_dir, f"char_athlete_v01_{name}.png")).convert("RGBA")
        row, col, count = frames["anims"][anim][view]
        assert index < count
        cell = sheets[name].crop(((col + index) * fw, row * fh, (col + index + 1) * fw, (row + 1) * fh))
        return cell.transpose(Image.FLIP_LEFT_RIGHT) if flip else cell

    ball_at = (-398, -4, 92)
    things = [  # (ground y, sprite, world x, y, z, pivot)
        (-1, sprites["versus_hoop_v01"], -470, 0, 0, HOOP_BASE),
        (-8, athlete("green_a", "shoot", "side", 2, True), -318, -8, 16, (8, 32)),
        (-2, athlete("red_a", "block", "side", 1), -350, -2, 20, (8, 32)),
        (44, athlete("red_b", "dash", "side", 0, True), -236, 44, 0, (8, 32)),
        (-52, athlete("green_b", "run", "down", 0), -276, -52, 0, (8, 32)),
        (ball_at[1], sprites["versus_ball_v01"].crop((12, 0, 24, 12)), ball_at[0], ball_at[1], ball_at[2], (6, 6)),
        (44, sprites["versus_dust_v01"].crop((32, 0, 48, 10)), -222, 44, 0, (8, 10)),
    ]
    shade = sprites["versus_athlete_shadow_v01"]
    for x, y in ((-318, -8), (-350, -2), (-236, 44), (-276, -52)):
        im.alpha_composite(shade, (sx(x) - 8, sy(y) - 3))
    im.alpha_composite(sprites["versus_shadow_v01"], (sx(ball_at[0]) - 6, sy(ball_at[1]) - 3))
    for _, sprite, x, y, z, pivot in sorted(things, key=lambda t: t[0]):
        im.alpha_composite(sprite, (sx(x) - pivot[0], sy(y, z) - pivot[1]))
    return im


def main():
    args = sys.argv[1:]
    base = os.path.join(ROOT, "game/assets/minigames/basketball")
    runtime = args[0] if len(args) > 0 else os.path.join(base, "versus")
    review = args[1] if len(args) > 1 else os.path.join(HERE, "review")
    art_json = args[2] if len(args) > 2 else os.path.join(ROOT, "game/data/minigames/basketball/versus_art.json")
    for d in (runtime, review, os.path.dirname(art_json)):
        os.makedirs(d, exist_ok=True)
    whole, front = hoop()
    sprites = {
        "versus_court_floor_v01": floor(),
        "versus_backdrop_v01": backdrop(),
        "versus_hoop_v01": whole,
        "versus_hoop_front_v01": front,
        "versus_ball_v01": ball(),
        "versus_shadow_v01": shadow(12, 6),
        "versus_athlete_shadow_v01": shadow(16, 6),
        "versus_dust_v01": dust(),
    }
    for name, im in sprites.items():
        check(name, im)
        im.save(os.path.join(runtime, name + ".png"))
    res = "res://assets/minigames/basketball/versus/%s.png"
    art = {
        "floor": {"path": res % "versus_court_floor_v01", "size": [FLOOR_W, FLOOR_H]},
        "floor_origin": list(ORIGIN),
        "backdrop": {"path": res % "versus_backdrop_v01", "size": [BACK_W, BACK_H]},
        "hoop": {"path": res % "versus_hoop_v01", "size": [HOOP_W, HOOP_H], "base": list(HOOP_BASE),
                 "rim": list(HOOP_RIM)},
        "hoop_front": {"path": res % "versus_hoop_front_v01", "size": [HOOP_W, HOOP_H]},
        "ball": {"path": res % "versus_ball_v01", "frame": [12, 12], "frames": 4},
        "ball_shadow": {"path": res % "versus_shadow_v01", "size": [12, 6]},
        "athlete_shadow": {"path": res % "versus_athlete_shadow_v01", "size": [16, 6]},
        "dust": {"path": res % "versus_dust_v01", "frame": [16, 10], "frames": 4},
    }
    with open(art_json, "w", encoding="utf-8", newline="\n") as f:
        f.write("{\n" + ",\n".join("  %s: %s" % (json.dumps(k), json.dumps(v)) for k, v in art.items()) + "\n}\n")
    for name, im in sprites.items():
        opaque = im.getextrema()[3][0] == 255
        flat = im if opaque else Image.new("RGBA", (im.width + 8, im.height + 8), V1)
        if not opaque:
            flat.alpha_composite(im, (4, 4))
        flat.save(os.path.join(review, name + "_1x.png"))
        flat.resize((flat.width * 4, flat.height * 4), Image.NEAREST).save(os.path.join(review, name + "_4x.png"))
    mock = scene(sprites, os.path.join(base, "athlete"),
                 os.path.join(ROOT, "game/data/minigames/basketball/athlete_frames.json"))
    mock.save(os.path.join(review, "court_scene_preview_1x.png"))
    mock.resize((1280, 720), Image.NEAREST).save(os.path.join(review, "court_scene_preview_2x.png"))
    print(json.dumps({"ok": True, "sprites": {n: list(im.size) for n, im in sprites.items()}}))


if __name__ == "__main__":
    main()
