"""Side-view football goal v01 (head football, round 7): the goal at each end of the pitch, drawn in code.

Code-drawn pixel art (no image model, no paid API), at the owner's request ("khung thành hiện tại chưa đẹp": make
it like the basketball hoop); built the same way as game/art_source/bb_side_v02/court/make_side_court_v02.py.
The goal keeps the match's geometry (game/scripts/minigames/head_football/football_match.gd): the mouth line at
x = 26, the crossbar at y = 170 (the ball rebounds 11 px from it), the feet line y = 315. Only the left goal is
drawn; the right one is the same sprite mirrored.

    back   the far side of the goal, under the athletes and the ball: the back stanchion and the roof bar, the
           far netting (dark), the ground bar and the contact shadow on the grass.
    front  over the ball (a ball in the net is inside the goal): the front post and the crossbar (outlined, lit from
           the upper left), the near netting (light) in four frames: rest, then the net bulging back after a goal
           (3, 2, 1 px).

Both are 32 x 155 px cells placed at (0, 165) on the 640 x 360 screen (ORIGIN); the front is a sheet of four cells.
Every colour is read from game/art_source/palettes/upl_core_v1.json; the script stops on any other colour or a
half-transparent pixel. Two runs give byte-identical files.

    python make_fb_goal_v01.py            # write the sprites and the review image
    python make_fb_goal_v01.py --check    # rebuild in memory; exit 1 if a sprite on disk differs
"""
from PIL import Image
import io
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
RUNTIME = os.path.join(ROOT, "game/assets/minigames/head_football/goal_v01")
REVIEW = os.path.join(HERE, "review")


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


with open(os.path.join(ROOT, "game/art_source/palettes/upl_core_v1.json"), encoding="utf-8") as _f:
    PAL = {c["name"]: hexc(c["hex"]) for c in json.load(_f)["colors"]}
OUT, DEEP = PAL["outline"], PAL["deep_shade"]
N1, N2, N3, N4 = (PAL["neutral_%d" % i] for i in (1, 2, 3, 4))
V1, V2 = PAL["vegetation_1"], PAL["vegetation_2"]
C3 = PAL["cool_3"]
CLEAR = (0, 0, 0, 0)

# Screen geometry (the match's), and the cell.
ORIGIN = (0, 165)
W, H = 32, 155
FLOOR = 315          # feet line
BAR = 170            # crossbar centre
MOUTH = 26           # front post centre line
BACK = 3             # back stanchion
NET_BOTTOM = 313
MESH = 8             # diamond mesh pitch
RIPPLE = (0, 3, 2, 1)


class Canvas:
    def __init__(self):
        self.im = Image.new("RGBA", (W, H), CLEAR)
        self.px = self.im.load()

    def put(self, x, y, c):
        """Screen coordinates."""
        cx, cy = x - ORIGIN[0], y - ORIGIN[1]
        if 0 <= cx < W and 0 <= cy < H:
            self.px[cx, cy] = c

    def get(self, x, y):
        cx, cy = x - ORIGIN[0], y - ORIGIN[1]
        return self.px[cx, cy] if 0 <= cx < W and 0 <= cy < H else CLEAR

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, c)


def roof(x):
    """The roof line of the net, from the crossbar's back edge down to the top of the back stanchion."""
    return BAR + 2 + round((MOUTH - 2 - x) * 6 / (MOUTH - 2 - BACK))


def mesh(c, colour, phase, ripple):
    """Diamond netting between the stanchion and the post, under the roof; `ripple` bulges it back (px)."""
    for y in range(BAR + 2, NET_BOTTOM + 1):
        for x in range(BACK + 2, MOUTH - 2):
            if y <= roof(x):
                continue
            depth = (y - BAR) / (NET_BOTTOM - BAR)
            shift = round(ripple * math.sin(math.pi * depth))
            sx = x + shift
            if (sx + y + phase) % MESH == 0 or (sx - y + phase) % MESH == 0:
                c.put(x, y, colour)


def back_layer():
    c = Canvas()
    # Contact shadow on the grass and the ground bar.
    c.rect(0, FLOOR + 1, MOUTH + 3, FLOOR + 2, V1)
    c.rect(0, FLOOR - 2, MOUTH - 2, FLOOR, OUT)
    c.rect(0, FLOOR - 1, MOUTH - 3, FLOOR - 1, N1)
    # Far netting (in the shade, behind everything).
    mesh(c, N1, 2, 0)
    # Roof bar: from the crossbar back to the stanchion.
    for x in range(BACK, MOUTH - 1):
        y = roof(x)
        c.put(x, y - 1, OUT)
        c.put(x, y, N2)
        c.put(x, y + 1, OUT)
    # Back stanchion: a 3 px pipe, outlined, its lit left edge a step lighter.
    top = roof(BACK)
    c.rect(BACK - 2, top - 1, BACK + 2, FLOOR, OUT)
    c.rect(BACK - 1, top, BACK - 1, FLOOR - 1, N2)
    c.rect(BACK, top, BACK + 1, FLOOR - 1, N1)
    return c.im


def front_frame(ripple):
    c = Canvas()
    # Near netting, light (in front of the ball).
    mesh(c, N3, 0, ripple)
    # Front post: outline, lit left column, mid, shaded right column; it stands on the grass.
    c.rect(MOUTH - 2, BAR - 3, MOUTH + 2, FLOOR, OUT)
    c.rect(MOUTH - 1, BAR - 2, MOUTH - 1, FLOOR - 1, N4)
    c.rect(MOUTH, BAR - 2, MOUTH, FLOOR - 1, N3)
    c.rect(MOUTH + 1, BAR - 2, MOUTH + 1, FLOOR - 1, N2)
    # Crossbar, seen end-on from the side: a bar from the screen edge to the post, lit on top.
    c.rect(0, BAR - 3, MOUTH + 2, BAR + 2, OUT)
    c.rect(0, BAR - 2, MOUTH + 1, BAR - 2, N4)
    c.rect(0, BAR - 1, MOUTH + 1, BAR, N3)
    c.rect(0, BAR + 1, MOUTH + 1, BAR + 1, N2)
    # The post's top cap catches the light.
    c.put(MOUTH - 1, BAR - 2, N4)
    c.put(MOUTH, BAR - 2, N4)
    # Foot of the post: a short dark plate on the grass.
    c.rect(MOUTH - 3, FLOOR - 1, MOUTH + 3, FLOOR, OUT)
    c.rect(MOUTH - 2, FLOOR - 1, MOUTH + 2, FLOOR - 1, DEEP)
    return c.im


def check_palette(name, im):
    palette = set(PAL.values())
    for _, p in im.getcolors(1 << 20):
        if p[3] not in (0, 255):
            sys.exit(f"{name}: half-transparent pixel {p}")
        if p[3] and p not in palette:
            sys.exit(f"{name}: colour {p} is not in upl_core_v1")


def build():
    frames = [front_frame(r) for r in RIPPLE]
    sheet = Image.new("RGBA", (W * len(frames), H), CLEAR)
    for i, f in enumerate(frames):
        sheet.paste(f, (i * W, 0))
    sprites = {"fb_goal_v01_back": back_layer(), "fb_goal_v01_front": sheet}
    for name, im in sprites.items():
        check_palette(name, im)
    return sprites


def png_bytes(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=False)
    return buf.getvalue()


def review(sprites):
    """The left goal at 4x over a sky and grass strip, rest and the three ripple frames side by side."""
    strip = Image.new("RGBA", (W * 4 + 12, H), C3)
    for y in range(264 - ORIGIN[1], H):
        for x in range(strip.width):
            strip.putpixel((x, y), V2)
    for i in range(4):
        cell = Image.new("RGBA", (W, H), CLEAR)
        cell.alpha_composite(sprites["fb_goal_v01_back"])
        cell.alpha_composite(sprites["fb_goal_v01_front"].crop((i * W, 0, (i + 1) * W, H)))
        strip.alpha_composite(cell, (i * (W + 4), 0))
    return strip.resize((strip.width * 4, strip.height * 4), Image.NEAREST)


def main():
    sprites = build()
    check = "--check" in sys.argv
    stale = []
    for name, im in sprites.items():
        path = os.path.join(RUNTIME, name + ".png")
        data = png_bytes(im)
        if check:
            if not os.path.exists(path) or open(path, "rb").read() != data:
                stale.append(path)
            continue
        os.makedirs(RUNTIME, exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
    if check:
        if stale:
            print("stale:", *stale, sep="\n  ")
            sys.exit(1)
        print("fb_goal_v01: up to date")
        return
    os.makedirs(REVIEW, exist_ok=True)
    review(sprites).save(os.path.join(REVIEW, "fb_goal_v01_review.png"))
    print("fb_goal_v01: wrote", ", ".join(sprites))


if __name__ == "__main__":
    main()
