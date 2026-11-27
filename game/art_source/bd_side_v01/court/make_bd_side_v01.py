"""Side-view badminton set v01 (UIT Badminton, PD-074): the court, the net, the racket, the shuttle and small FX.

Code-drawn pixel art (no image model, no paid API), at the owner's request ("hoàn thiện đầy đủ art", "chưa thấy lưới
cầu lông", 2026-11-26); built the same way as game/art_source/bb_side_v02/court/make_side_court_v02.py, whose sky,
campus, trees and pavement layers the badminton screen reuses. The set keeps the match's geometry
(game/scripts/minigames/badminton/core/badminton_match.gd): feet line y = 316, net at x = 320 with its tape at y = 246
and the mesh 34 px deep (open below), back lines at x = 64 and 576, short service lines 76 px from the net.

    bg_court        640 x 86 at (0, 264), opaque: the concrete yard, the teal mat and the lines of a badminton court
                    seen slightly from above (doubles side lines y 290 / 342, singles side lines 4 px inside, back
                    lines, doubles long service lines, short service lines, centre lines).
    net_back        under the athletes and the shuttle: the far post and the far half of the net (left of x = 320):
                    the white tape, whose top row is the height the shuttle must clear, and the square mesh hanging
                    from it. 4 frames: rest, then the net shaking after a shuttle meets it.
    net_front       over the athletes and the shuttle: the near half of the net and the near post standing on the
                    near side line; the same 4 frames.
    racket          16 frames of 80 x 80, the grip's holding point on the frame's centre, pointing every 22.5 degrees
                    clockwise from screen right (no sprite is turned at runtime).
    shuttle         16 frames of 28 x 28, the cork on the frame's centre, flying every 22.5 degrees clockwise from
                    screen right (the cork leads, the feathers trail).
    shuttle_shadow  3 frames of 12 x 4: under a low, a mid and a high shuttle.
    fx_hit          4 frames of 32 x 32: the spark where the racket meets the shuttle (cream; tinted at runtime).
    fx_mark         9 x 5: the cross on the floor where the shuttle will come down.
    fx_arrow        11 x 8: points up at a shuttle above the top of the screen.

Every colour is read from game/art_source/palettes/upl_core_v1.json; the script stops on any other colour or a
half-transparent pixel. Two runs give byte-identical files.

    python make_bd_side_v01.py            # write the sprites, side_court_v01.json, missing manifests, review images
    python make_bd_side_v01.py --check    # rebuild in memory; exit 1 if a file on disk differs
"""
from PIL import Image
import io
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
RUNTIME = os.path.join(ROOT, "game/assets/minigames/badminton/side_v01")
COURT_JSON = os.path.join(ROOT, "game/data/minigames/badminton/side_court_v01.json")
MANIFESTS = os.path.join(ROOT, "docs/art/manifests")
REVIEW = os.path.join(HERE, "review")
PREFIX = "bd_side_v01_"
RES = "res://assets/minigames/badminton/side_v01/%s.png"
BB = "res://assets/minigames/basketball/side_v02/bb_side_v02_%s.png"
BB_FILES = os.path.join(ROOT, "game/assets/minigames/basketball/side_v02")


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


with open(os.path.join(ROOT, "game/art_source/palettes/upl_core_v1.json"), encoding="utf-8") as _f:
    PAL = {c["name"]: hexc(c["hex"]) for c in json.load(_f)["colors"]}
OUT, DEEP = PAL["outline"], PAL["deep_shade"]
N1, N2, N3, N4 = (PAL["neutral_%d" % i] for i in (1, 2, 3, 4))
C1, C2, C3 = (PAL["cool_%d" % i] for i in (1, 2, 3))
R1, R2, R3 = (PAL["warm_%d" % i] for i in (1, 2, 3))
CLEAR = (0, 0, 0, 0)

# ---------------------------------------------------------------- locked layout (the core sim uses the same)
SW, SH = 640, 360
FLOOR_Y = 316
NET_X = 320
NET_TOP = 246
NET_DEPTH = 34
BACK = (64, 576)        # back boundary lines
SERVICE = 76            # short service lines, from the net (1.98 m of 13.40 m)
LONG_DOUBLES = 29       # doubles long service lines, inside the back lines (0.76 m)
FAR_Y, NEAR_Y = 290, 342  # doubles side lines (6.10 m across, the feet line in the middle)
SINGLES = 4             # singles side lines, inside the doubles ones (0.46 m)
SURFACE = (264, 350)    # the court band's rows
MAT = (6, 12)           # the mat beyond the lines: rows, floor px
# The net is drawn as seen from tape height a little to one side: its tape is level (the row to clear) and the far
# post stands shorter than the near one.
FAR_POST, NEAR_POST = 306, 334
MESH = 4               # px between the mesh's upright cords
MESH_ROWS = 8           # level cords between the tape and the hem
RIPPLE = (0, 2, -2, 1)  # px the mesh swings in each frame
RACKET = 80
SHUTTLE = 28
DIRECTIONS = 16


def noise(x, y, seed=0):
    """A fixed hash of a pixel: 0..255."""
    h = (x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFF


def persp(y):
    """Horizontal scale of the floor at screen row y (exactly 1 on the feet line), as on the basketball court."""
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

    def outline(self, colour=OUT, skip=None):
        """A 1 px line round everything drawn so far (4-connected); `skip(x, y)` leaves a pixel clear."""
        edge = []
        for y in range(self.h):
            for x in range(self.w):
                if self.px[x, y][3]:
                    continue
                if skip is not None and skip(x, y):
                    continue
                if any(self.get(x + dx, y + dy)[3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    edge.append((x, y))
        for x, y in edge:
            self.px[x, y] = colour


def sheet(frames):
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), CLEAR)
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


# ---------------------------------------------------------------- court
def on_line(X, y):
    """Is the floor point under screen row y, at X along the court, on a painted line?"""
    if not FAR_Y <= y <= NEAR_Y:
        return False
    inside = BACK[0] <= X < BACK[1]
    if inside and y in (FAR_Y, NEAR_Y, FAR_Y + SINGLES, NEAR_Y - SINGLES):
        return True
    for x0 in (BACK[0], BACK[1] - 2, BACK[0] + LONG_DOUBLES, BACK[1] - LONG_DOUBLES - 2, NET_X - SERVICE - 1,
               NET_X + SERVICE - 1):
        if x0 <= X < x0 + 2:
            return True
    # The centre lines run from the short service lines to the back lines.
    return y == FLOOR_Y and inside and abs(X - NET_X) >= SERVICE


def court_layer():
    c = Canvas(SW, SURFACE[1] - SURFACE[0])
    for y in range(SURFACE[0], SURFACE[1]):
        p = persp(y + 0.5)
        for x in range(SW):
            X = NET_X + (x + 0.5 - NET_X) / p
            n = noise(x, y, 41)
            # The yard: calm concrete slabs.
            col = N2
            if y == SURFACE[0]:
                col = N1  # the yard's back edge, in the kerb's shade
            elif int(X + 24) % 64 == 0 or y == 277:
                col = N1 if n < 200 else N2
            elif n < 9:
                col = N3
            elif n < 12:
                col = N1
            on_mat = FAR_Y - MAT[0] <= y <= NEAR_Y + MAT[0] and BACK[0] - MAT[1] <= X < BACK[1] + MAT[1]
            if on_mat:
                rim = y in (FAR_Y - MAT[0], NEAR_Y + MAT[0]) or X < BACK[0] - MAT[1] + 1 or X >= BACK[1] + MAT[1] - 1
                col = C1 if rim else C2
                if not rim and n < 4:
                    col = C1
                elif not rim and n < 7:
                    col = C3
                if on_line(X, y):
                    col = N3 if noise(x, y, 44) < 14 else N4
            c.put(x, y - SURFACE[0], col)
    return c.im


# ---------------------------------------------------------------- net
def mesh_bottom(x):
    """The mesh's lower hem at screen column x: it hangs 34 px at the feet line, less at the far post, more near."""
    far = NET_TOP + (FAR_Y - NET_TOP) * NET_DEPTH / (FLOOR_Y - NET_TOP)
    near = NET_TOP + (NEAR_Y - NET_TOP) * NET_DEPTH / (FLOOR_Y - NET_TOP)
    return far + (near - far) * (x - FAR_POST) / (NEAR_POST - FAR_POST)


def mesh(c, ripple, front):
    """The net between the posts: square dark cord mesh under a white tape. The half beyond the feet line (left of
    x = 320) is the back layer, the half before it the front one. A shaken net swings sideways, most in the middle."""
    lowest = int(mesh_bottom(NEAR_POST)) + 1
    for x in range(FAR_POST - 3, NEAR_POST + 4):
        for y in range(NET_TOP + 3, lowest + 1):
            depth = (y - NET_TOP) / (lowest - NET_TOP)
            sx = x - round(ripple * math.sin(math.pi * min(depth * 1.2, 1.0)))
            if not FAR_POST < sx < NEAR_POST or (sx >= NET_X) != front:
                continue
            bottom = mesh_bottom(sx)
            if y > bottom:
                continue
            row = (y - NET_TOP - 2) / (bottom - NET_TOP - 2) * MESH_ROWS
            if y >= bottom - 1:
                c.put(x, y, N3)  # the hem
            elif (sx - NET_X) % MESH == 0 or abs(row - round(row)) * (bottom - NET_TOP - 2) / MESH_ROWS < 0.5:
                c.put(x, y, DEEP)
    # The tape: white, outlined, its top row on the height the shuttle must clear.
    x0, x1 = (NET_X, NEAR_POST) if front else (FAR_POST + 1, NET_X - 1)
    c.rect(x0, NET_TOP - 1, x1, NET_TOP + 3, OUT)
    c.rect(x0, NET_TOP, x1, NET_TOP + 1, N4)
    c.rect(x0, NET_TOP + 2, x1, NET_TOP + 2, N3)


def net_back_frame(ripple):
    c = Canvas()
    mesh(c, ripple, False)
    # The far post: a slim pipe on the far side line, in the shade.
    c.rect(FAR_POST - 2, NET_TOP - 3, FAR_POST + 1, FAR_Y, OUT)
    c.rect(FAR_POST - 1, NET_TOP - 2, FAR_POST - 1, FAR_Y - 1, N2)
    c.rect(FAR_POST, NET_TOP - 2, FAR_POST, FAR_Y - 1, N1)
    c.rect(FAR_POST - 3, FAR_Y - 1, FAR_POST + 2, FAR_Y, OUT)
    c.rect(FAR_POST - 4, FAR_Y + 1, FAR_POST + 3, FAR_Y + 1, C1)  # its contact shadow on the mat
    return c.im


def net_front_frame(ripple):
    c = Canvas()
    mesh(c, ripple, True)
    # The near post: outline, lit left column, mid, shaded right column, a cap and a foot plate on the near side line.
    c.rect(NEAR_POST - 1, NET_TOP - 4, NEAR_POST + 3, NEAR_Y, OUT)
    c.rect(NEAR_POST, NET_TOP - 3, NEAR_POST, NEAR_Y - 1, N4)
    c.rect(NEAR_POST + 1, NET_TOP - 3, NEAR_POST + 1, NEAR_Y - 1, N3)
    c.rect(NEAR_POST + 2, NET_TOP - 3, NEAR_POST + 2, NEAR_Y - 1, N2)
    c.rect(NEAR_POST - 1, NET_TOP + 4, NEAR_POST + 3, NET_TOP + 4, OUT)  # the collar the tape ties to
    c.rect(NEAR_POST - 5, NEAR_Y + 2, NEAR_POST + 7, NEAR_Y + 2, C1)  # its contact shadow on the mat
    c.rect(NEAR_POST - 4, NEAR_Y - 2, NEAR_POST + 6, NEAR_Y + 1, OUT)
    c.rect(NEAR_POST - 3, NEAR_Y - 1, NEAR_POST + 5, NEAR_Y - 1, N2)
    c.rect(NEAR_POST - 3, NEAR_Y, NEAR_POST + 5, NEAR_Y, DEEP)
    return c.im


# ---------------------------------------------------------------- racket and shuttle (one frame per direction)
def local(x, y, size, k):
    """A pixel of a size x size frame in the axes of direction k: u along it from the frame's centre, v across."""
    a = k * math.tau / DIRECTIONS
    dx, dy = x + 0.5 - size / 2, y + 0.5 - size / 2
    return dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)


HEAD_U, HEAD_R = 25.5, (10.2, 6.9)   # the head's centre along the racket and its radii (along, across)
STRINGS_R = (8.6, 5.3)


def racket_frame(k):
    c = Canvas(RACKET, RACKET)

    def strings(x, y):
        u, v = local(x, y, RACKET, k)
        return ((u - HEAD_U) / STRINGS_R[0]) ** 2 + (v / STRINGS_R[1]) ** 2 <= 1.0

    for y in range(RACKET):
        for x in range(RACKET):
            u, v = local(x, y, RACKET, k)
            e = ((u - HEAD_U) / HEAD_R[0]) ** 2 + (v / HEAD_R[1]) ** 2
            # Lit from the upper left: the frame's lower right is a step darker.
            hx = x + 0.5 - RACKET / 2 - HEAD_U * math.cos(k * math.tau / DIRECTIONS)
            hy = y + 0.5 - RACKET / 2 - HEAD_U * math.sin(k * math.tau / DIRECTIONS)
            shade = hx * 0.62 + hy * 0.78 > 1.5
            if -5.0 <= u < -3.5 and abs(v) <= 1.6:
                c.put(x, y, R1)  # the butt cap
            elif -3.5 <= u < 7.5 and abs(v) <= 1.1:
                c.put(x, y, R2)  # the grip
            elif 7.5 <= u < 16.0 and abs(v) <= 0.62:
                c.put(x, y, N2)  # the shaft
            elif e <= 1.0 and not strings(x, y):
                c.put(x, y, N3 if shade else N4)  # the frame
    c.outline(skip=strings)
    for y in range(RACKET):
        for x in range(RACKET):
            if strings(x, y) and not c.px[x, y][3] and (x + y) % 2 == 0:
                c.put(x, y, N3 if (x - y) % 4 == 0 else N4)  # the strings, see-through
    return c.im


def shuttle_frame(k):
    c = Canvas(SHUTTLE, SHUTTLE)
    for y in range(SHUTTLE):
        for x in range(SHUTTLE):
            u, v = local(x, y, SHUTTLE, k)
            lit = (x + 0.5 - SHUTTLE / 2 + 5 * math.cos(k * math.tau / DIRECTIONS)) * 0.62 + (
                y + 0.5 - SHUTTLE / 2 + 5 * math.sin(k * math.tau / DIRECTIONS)) * 0.78 < 0.0
            if u >= -1.2 and u * u + v * v <= 2.6 ** 2:
                c.put(x, y, N4 if lit or u > 0.6 else N3)  # the cork
            elif -2.6 <= u < -1.2 and abs(v) <= 2.5:
                c.put(x, y, R2)  # the band round the cork's base
            elif -10.2 <= u < -2.6:
                half = 2.3 + (-2.6 - u) * 0.36
                if abs(v) > half:
                    continue
                quill = abs(abs(v) / half - 0.5) < 0.13 and u < -4.0
                c.put(x, y, N3 if quill or u < -9.2 or (not lit and abs(v) > half - 1.0) else N4)  # the feathers
    c.outline()
    return c.im


def shuttle_shadow_frames():
    out = []
    for w, h in ((10, 3), (8, 2), (6, 2)):
        c = Canvas(12, 4)
        for y in range(h):
            for x in range(w):
                d = ((x - w / 2 + 0.5) / (w / 2)) ** 2 + ((y - h / 2 + 0.5) / (h / 2)) ** 2
                if d < 0.55 or (d < 1.0 and (x + y) % 2 == 0):
                    c.put(x + (12 - w) // 2, y + (4 - h) // 2, OUT)
        out.append(c.im)
    return out


def hit_frames():
    """The spark of a stroke: eight rays flying out from the contact point and thinning."""
    out = []
    for k, (inner, length) in enumerate(((2, 5), (5, 6), (9, 5), (12, 3))):
        c = Canvas(32, 32)
        for ray in range(8):
            a = ray * math.tau / 8
            reach = length if ray % 2 == 0 else max(length - 2, 1)
            for step in range(reach):
                r = inner + step
                x, y = int(16 + math.cos(a) * r), int(16 + math.sin(a) * r)
                c.put(x, y, N4)
                if k == 0 and ray % 2 == 0:
                    c.put(x + (1 if math.cos(a) < -0.5 else 0), y + (1 if math.sin(a) < -0.5 else 0), N4)
        if k == 0:
            c.rect(15, 15, 16, 16, N4)
        out.append(c.im)
    return out


def mark_layer():
    c = Canvas(9, 5)
    for i in range(-2, 3):
        c.put(4 + i * 2, 2 + i, N4)
        c.put(4 + i * 2 + (1 if i < 2 else 0), 2 + i, N4)
        c.put(4 + i * 2, 2 - i, N4)
        c.put(4 + i * 2 + (1 if i < 2 else 0), 2 - i, N4)
    return c.im


def arrow_layer():
    c = Canvas(11, 8)
    for row in range(1, 6):
        c.rect(5 - row + 1, row, 5 + row - 1, row, N4)
    c.outline()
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
    backs = [net_back_frame(r) for r in RIPPLE]
    boxes = [b.getchannel("A").getbbox() for b in backs]
    back_box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    fronts = [net_front_frame(r) for r in RIPPLE]
    boxes = [f.getchannel("A").getbbox() for f in fronts]
    front_box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    sp = {
        "bg_court": court_layer(),
        "net_back": sheet([crop(b, back_box) for b in backs]),
        "net_front": sheet([crop(f, front_box) for f in fronts]),
        "racket": sheet([racket_frame(k) for k in range(DIRECTIONS)]),
        "shuttle": sheet([shuttle_frame(k) for k in range(DIRECTIONS)]),
        "shuttle_shadow": sheet(shuttle_shadow_frames()),
        "fx_hit": sheet(hit_frames()),
        "fx_mark": mark_layer(),
        "fx_arrow": arrow_layer(),
    }
    for name, im in sp.items():
        check_palette(name, im)
    return sp, {"net_back": back_box, "net_front": front_box}


def bb_size(name):
    with Image.open(os.path.join(BB_FILES, "bb_side_v02_%s.png" % name)) as im:
        return list(im.size)


def court_data(sp, info):
    def part(name, frames=1, **more):
        w, h = sp[name].size
        entry = {"path": RES % (PREFIX + name), "size": [w, h]}
        if frames > 1:
            entry["frame"] = [w // frames, h]
            entry["frames"] = frames
        entry.update(more)
        return entry

    back, front = info["net_back"], info["net_front"]
    return {
        "screen": [SW, SH],
        "floor_y": FLOOR_Y,
        "net_x": NET_X,
        "net_top": NET_TOP,
        "net_depth": NET_DEPTH,
        "back_lines": list(BACK),
        "service_line": SERVICE,
        "long_service_doubles": LONG_DOUBLES,
        "court_depth": {"far_sideline_y": FAR_Y, "near_sideline_y": NEAR_Y, "singles_inset": SINGLES,
                        "surface_y": list(SURFACE), "perspective_per_row": 0.0008,
                        "note": "floor point X along the court on screen row y -> x = 320 + (X - 320) * (1 + 0.0008 * "
                                "(y - 316)); the athletes and the shuttle are on the feet line y = 316"},
        "layers": [
            {"id": "bg_sky", "path": BB % "bg_sky", "size": bb_size("bg_sky"), "position": [0, 0],
             "note": "shared with the basketball court (bb_side_v02)"},
            {"id": "bg_campus", "path": BB % "bg_campus", "size": bb_size("bg_campus"), "position": [0, 92],
             "note": "shared with the basketball court"},
            {"id": "bg_trees", "path": BB % "bg_trees", "size": bb_size("bg_trees"), "position": [0, 58],
             "frame": [640, 136], "frames": 2, "note": "shared with the basketball court; 2 frames, a 1 px sway"},
            {"id": "bg_court", "path": RES % (PREFIX + "bg_court"), "size": list(sp["bg_court"].size),
             "position": [0, SURFACE[0]], "note": "opaque band; the yard, the mat and the court's lines"},
            {"id": "bg_pavement", "path": BB % "bg_pavement", "size": bb_size("bg_pavement"), "position": [0, 350],
             "note": "shared with the basketball court"},
        ],
        "layers_note": "draw back to front: bg_sky, bg_campus, bg_trees, bg_court, bg_pavement, net_back, shadows, "
                       "athletes with their rackets, shuttle, net_front, FX. Every position is the sprite's top-left.",
        "net_back": part("net_back", len(RIPPLE), position=[back[0], back[1]], rest_frame=0, shake_frames=[1, 2, 3],
                         tape_row=NET_TOP - back[1],
                         note="the far post and the far half of the tape and mesh; the tape's top row is the height to clear. Frame 0 at rest; "
                              "when a shuttle meets the net play 1, 2, 3 (about 70 ms each) then 0"),
        "net_front": part("net_front", len(RIPPLE), position=[front[0], front[1]], rest_frame=0,
                          shake_frames=[1, 2, 3],
                          note="the near half of the tape and mesh and the near post, over the athletes and the "
                               "shuttle; its frames go with net_back's"),
        "racket": part("racket", DIRECTIONS, pivot=[RACKET // 2, RACKET // 2],
                       note="frame k points k * 22.5 degrees clockwise from screen right; put the pivot on the "
                            "athlete's racket hand. A mirrored athlete mirrors it."),
        "shuttle": part("shuttle", DIRECTIONS, pivot=[SHUTTLE // 2, SHUTTLE // 2],
                        note="frame k flies k * 22.5 degrees clockwise from screen right; the pivot is the cork"),
        "shuttle_shadow": part("shuttle_shadow", 3, anchor=[6, 2],
                               note="frame 0 under a low shuttle, 2 under a high one; centre it on the floor"),
        "athlete_shadow": {"path": BB % "athlete_shadow", "size": bb_size("athlete_shadow"), "anchor": [18, 4],
                           "note": "shared with the basketball court; centre it under the athlete's feet"},
        "fx_hit": part("fx_hit", 4, centre=[16, 16], note="once, about 50 ms a frame, on the contact point; tinted"),
        "fx_dust": {"path": BB % "fx_dust", "size": bb_size("fx_dust"), "frame": [24, 12], "frames": 4,
                    "anchor": [12, 12], "note": "shared with the basketball court; where the shuttle comes down"},
        "fx_mark": part("fx_mark", anchor=[4, 2], note="where the shuttle will come down, on the floor"),
        "fx_arrow": part("fx_arrow", anchor=[5, 1], note="its tip under the HUD, below a shuttle off the top"),
        "sizes": {PREFIX + n: list(im.size) for n, im in sp.items()},
    }


def json_text(data):
    lines = ["{"]
    items = list(data.items())
    for i, (key, value) in enumerate(items):
        lines.append("  %s: %s%s" % (json.dumps(key), json.dumps(value, ensure_ascii=False),
                                     "," if i < len(items) - 1 else ""))
    lines.append("}")
    return "\n".join(lines) + "\n"


def png_bytes(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=False)
    return buf.getvalue()


def same(path, data):
    """The file holds `data`: the same pixels for a PNG (its bytes depend on the zlib of the machine), else the same
    bytes."""
    if not os.path.exists(path):
        return False
    if not path.endswith(".png"):
        return open(path, "rb").read() == data
    with Image.open(path) as a, Image.open(io.BytesIO(data)) as b:
        return a.size == b.size and a.convert("RGBA").tobytes() == b.convert("RGBA").tobytes()


def outputs(sp, info):
    files = {os.path.join(RUNTIME, PREFIX + name + ".png"): png_bytes(im) for name, im in sp.items()}
    files[COURT_JSON] = json_text(court_data(sp, info)).encode("utf-8")
    return files


# ---------------------------------------------------------------- manifests (written only when missing)
MANIFEST_TEXT = {
    "bg_court": ("prop", 1, "Side-view badminton court v01 floor: a concrete yard and a teal mat seen slightly from "
                 "above (doubles side lines y 290 and 342, feet line y 316), white lines of a badminton court: side "
                 "lines for doubles and singles, back lines at x 64 and 576, doubles long service lines 29 px inside "
                 "them, short service lines 76 px from the net, centre lines. Generic court, not a surveyed UIT one."),
    "net_back": ("prop", 4, "Side-view badminton net v01, back layer: the far post on the far side line and the far "
                 "half of the net (left of x 320): the white tape, whose top row (y 246) is the height the shuttle "
                 "must clear, and the dark square mesh hanging 34 px from it at the feet line, open below. Drawn as "
                 "seen from tape height a little to one side, so the tape is level. 4 frames: rest, then the mesh "
                 "swinging after a shuttle meets the net."),
    "net_front": ("prop", 4, "Side-view badminton net v01, front layer: the near half of the tape and mesh and the "
                  "near post (ink outline, lit from the upper left) with its cap, collar and foot plate on the near "
                  "side line, drawn over the athletes and the shuttle. 4 frames that go with the back layer's."),
    "racket": ("prop", 16, "Badminton racket v01: 16 frames of 80x80 pointing every 22.5 degrees clockwise from "
               "screen right, the holding point of the grip on the frame's centre; warm grip, grey shaft, cream "
               "frame with see-through strings, ink outline. Nothing is turned at runtime."),
    "shuttle": ("prop", 16, "Shuttlecock v01: 16 frames of 28x28 flying every 22.5 degrees clockwise from screen "
                "right, the cork on the frame's centre; cream cork, a red band, a feather skirt with quill lines, "
                "ink outline."),
    "shuttle_shadow": ("effect", 3, "Shuttle shadow v01: 3 frames of 12x4 ink ellipses (solid core, checker rim) "
                       "for a low, a mid and a high shuttle."),
    "fx_hit": ("effect", 4, "Stroke spark v01: 4 frames of 32x32, eight cream rays flying out from the contact "
               "point; tinted gold at runtime for a Perfect contact."),
    "fx_mark": ("effect", 1, "Landing mark v01: a 9x5 cream cross laid on the floor where the shuttle will come "
                "down."),
    "fx_arrow": ("effect", 1, "Off-screen arrow v01: an 11x8 outlined cream arrow pointing up at a shuttle above "
                 "the top of the screen."),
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
        "description": desc + " Layout and anchors in game/data/minigames/badminton/side_court_v01.json.",
        "palette": "upl_core_v1",
        "tile_size": 16,
        "target": dims,
        "campus_verified": False,
        "provenance": "Code-drawn, no image model and no paid API: game/art_source/bd_side_v01/court/"
                      "make_bd_side_v01.py (Python + Pillow) draws the sprite, side_court_v01.json and the review "
                      "images at the owner's request (UIT Badminton art, 2026-11-26), built like "
                      "game/art_source/bb_side_v02/court/make_side_court_v02.py. Every colour is read from "
                      "game/art_source/palettes/upl_core_v1.json and the script stops on any other colour or a "
                      "half-transparent pixel; two runs give byte-identical files (`--check` rebuilds in memory and "
                      "compares). No reference image was used. Review images: game/art_source/bd_side_v01/court/"
                      "review/.",
        "rights": "Original game art, drawn for this project by its own script at the owner's request; no "
                  "third-party art.",
        "reviewer": "Pending: project owner (draft script output, 2026-11-26)",
        "files": [{"path": "game/assets/minigames/badminton/side_v01/%s%s.png" % (PREFIX, name),
                   "role": "production", "dimensions": dims, "transparency": not opaque}],
        "depends_on": [],
        "integration": ["game/scenes/minigames/badminton/prototype.tscn"],
    }


def write_manifests(sp):
    for name, im in sp.items():
        path = os.path.join(MANIFESTS, PREFIX + name + ".json")
        if os.path.exists(path):
            continue
        with open(path, "w", encoding="utf-8") as f:
            f.write(json.dumps(manifest(name, im), indent=2, ensure_ascii=False) + "\n")


# ---------------------------------------------------------------- review
def scene(sp, info):
    """The court as the game draws it (shared backdrop, court, net) with a racket and shuttles laid on, 1x."""
    im = Image.new("RGBA", (SW, SH), C3)
    for name, pos in (("bg_sky", (0, 0)), ("bg_campus", (0, 92))):
        with Image.open(os.path.join(BB_FILES, "bb_side_v02_%s.png" % name)) as layer:
            im.alpha_composite(layer.convert("RGBA"), pos)
    with Image.open(os.path.join(BB_FILES, "bb_side_v02_bg_trees.png")) as layer:
        im.alpha_composite(layer.convert("RGBA").crop((0, 0, 640, 136)), (0, 58))
    im.alpha_composite(sp["bg_court"], (0, SURFACE[0]))
    with Image.open(os.path.join(BB_FILES, "bb_side_v02_bg_pavement.png")) as layer:
        im.alpha_composite(layer.convert("RGBA"), (0, 350))
    back = info["net_back"]
    w = sp["net_back"].width // len(RIPPLE)
    im.alpha_composite(sp["net_back"].crop((0, 0, w, sp["net_back"].height)), (back[0], back[1]))
    for k, (x, y) in ((13, (250, 200)), (3, (380, 232)), (15, (300, 236)), (4, (318, 300))):
        im.alpha_composite(sp["shuttle"].crop((k * SHUTTLE, 0, (k + 1) * SHUTTLE, SHUTTLE)),
                           (x - SHUTTLE // 2, y - SHUTTLE // 2))
    for k, (x, y) in ((13, (170, 270)), (1, (470, 262))):
        im.alpha_composite(sp["racket"].crop((k * RACKET, 0, (k + 1) * RACKET, RACKET)),
                           (x - RACKET // 2, y - RACKET // 2))
    wf = sp["net_front"].width // len(RIPPLE)
    im.alpha_composite(sp["net_front"].crop((0, 0, wf, sp["net_front"].height)),
                       (info["net_front"][0], info["net_front"][1]))
    return im


def strip(im, frames, scale, bg):
    w, h = im.width // frames, im.height
    out = Image.new("RGBA", (frames * (w + 2) + 2, h + 4), bg)
    for i in range(frames):
        out.alpha_composite(im.crop((i * w, 0, (i + 1) * w, h)), (2 + i * (w + 2), 2))
    return out.resize((out.width * scale, out.height * scale), Image.NEAREST)


def write_review(sp, info):
    os.makedirs(REVIEW, exist_ok=True)
    play = scene(sp, info)
    play.save(os.path.join(REVIEW, "bd_side_v01_mock_1x.png"))
    play.resize((SW * 2, SH * 2), Image.NEAREST).save(os.path.join(REVIEW, "bd_side_v01_mock_2x.png"))
    play.crop((240, 190, 400, 350)).resize((640, 640), Image.NEAREST).save(
        os.path.join(REVIEW, "bd_side_v01_net_4x.png"))
    strip(sp["racket"], DIRECTIONS, 3, C2).save(os.path.join(REVIEW, "bd_side_v01_racket_3x.png"))
    strip(sp["shuttle"], DIRECTIONS, 4, C2).save(os.path.join(REVIEW, "bd_side_v01_shuttle_4x.png"))
    shake = Image.new("RGBA", (len(RIPPLE) * 48, 110), N2)
    for i in range(len(RIPPLE)):
        for name in ("net_back", "net_front"):
            w = sp[name].width // len(RIPPLE)
            shake.alpha_composite(sp[name].crop((i * w, 0, (i + 1) * w, sp[name].height)),
                                  (i * 48 + info[name][0] - 296, info[name][1] - 238))
    shake.resize((shake.width * 4, shake.height * 4), Image.NEAREST).save(
        os.path.join(REVIEW, "bd_side_v01_net_shake_4x.png"))
    strip(sp["fx_hit"], 4, 4, C1).save(os.path.join(REVIEW, "bd_side_v01_fx_hit_4x.png"))


def main():
    sp, info = build()
    files = outputs(sp, info)
    if "--check" in sys.argv:
        stale = [p for p, data in files.items() if not same(p, data)]
        if stale:
            print("stale:", *stale, sep="\n  ")
            sys.exit(1)
        print(json.dumps({"ok": True, "checked": len(files)}))
        return
    for path, data in files.items():
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
    write_manifests(sp)
    write_review(sp, info)
    print(json.dumps({"ok": True, "sprites": {n: list(im.size) for n, im in sp.items()}}))


if __name__ == "__main__":
    main()
