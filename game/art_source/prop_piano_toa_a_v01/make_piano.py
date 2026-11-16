"""Tòa A piano corner v01 (G7): the wood-panelled wall, two glass doors, the upright piano and its bench.

Code-drawn pixel art (no image model), in the manner of char_paperdoll_v02/make_paperdoll.py. Every colour is
read from game/art_source/palettes/upl_core_v1.json; the script fails if a sprite holds any other colour or a
half-transparent pixel. Light from the upper left, 3/4 top-down view (top face above the front face), 1 px
#222034 outline round the movable props, none round the wall tile; the doors take a #3f3f55 frame line.

After the 360 scene "Phía trước phòng A116 - A118" of cs.uitmap.site (viewed 2026-11-17): described in words in
docs/CAMPUS_REFERENCE.md, nothing downloaded, traced or copied. Sizes and placement are game-only.

Runtime sprites (written to <runtime_out_dir>):
    prop_piano_upright_v01.png  40x36  ground pivot (20, 36): bottom centre, on the floor in front of the wall
    prop_piano_bench_v01.png    22x12  bottom centre (11, 12); the scene sorts it 5 px above that line, so a
                                       player at the playing spot (120, -68) stands in front of the seat
    wall_wood_panel_v01.png     16x40  tiles horizontally; rows 36-39 are the lobby's skirting (#9b9c91)
    door_glass_a116_v01.png     36x40  pivot (18, 40); transparent round the number plate so the wall shows
    door_glass_a118_v01.png     36x40
Review sheets (written to <review_out_dir>): every sprite at 1x and 4x, and corner_preview_{1x,4x}.png, the
corner as toa_a_interior.tscn places it, with a 16x32 character silhouette for scale.

    python make_piano.py <runtime_out_dir> <review_out_dir>

From the repository root: python game/art_source/prop_piano_toa_a_v01/make_piano.py
    game/assets/interiors/toa_a game/art_source/prop_piano_toa_a_v01/review
"""
from PIL import Image
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


with open(os.path.join(HERE, "..", "palettes", "upl_core_v1.json"), encoding="utf-8") as _f:
    PAL = {c["name"]: hexc(c["hex"]) for c in json.load(_f)["colors"]}

OUT, DEEP = PAL["outline"], PAL["deep_shade"]
N1, N2, N3, N4 = (PAL["neutral_%d" % i] for i in (1, 2, 3, 4))
V1, V2, V3, V4 = (PAL["vegetation_%d" % i] for i in (1, 2, 3, 4))
E1, E2, E3, E4 = (PAL["earth_%d" % i] for i in (1, 2, 3, 4))
C1, C2, C3 = (PAL["cool_%d" % i] for i in (1, 2, 3))
W3 = PAL["warm_3"]
CLEAR = (0, 0, 0, 0)


def new(w, h, fill=CLEAR):
    return Image.new("RGBA", (w, h), fill)


def rect(im, x0, y0, x1, y1, c):
    """Fill the inclusive rectangle."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            im.putpixel((x, y), c)


def hline(im, x0, x1, y, c):
    rect(im, x0, y, x1, y, c)


def vline(im, x, y0, y1, c):
    rect(im, x, y0, x, y1, c)


def dots(im, points, c):
    for x, y in points:
        im.putpixel((x, y), c)


# ---------------------------------------------------------------- upright piano, 40x36
PIANO_W, PIANO_H = 40, 36
KEY_X0, KEYS = 4, 11  # eleven white keys of 2 px with a 1 px gap: F G A B C D E F G A B
BLACK_AFTER = (0, 1, 2, 4, 5, 7, 8, 9)  # black keys in groups of 3, 2, 3
CLOTH_X0, CLOTH_X1 = 4, 35


def piano():
    im = new(PIANO_W, PIANO_H)
    # Silhouette: a box with clipped top corners.
    rect(im, 0, 1, 39, 35, OUT)
    hline(im, 1, 38, 0, OUT)
    # Lid, seen from above (rows 1-7), and its front lip (row 8).
    rect(im, 1, 1, 38, 7, DEEP)
    hline(im, 2, 36, 1, N1)
    hline(im, 1, 37, 8, N1)
    im.putpixel((38, 8), DEEP)
    # Upper front panel (rows 10-19) under the shadow of the lid, with a lit left edge.
    rect(im, 1, 10, 38, 19, DEEP)
    vline(im, 1, 10, 18, N1)
    # Music desk: a ledge and an open book of sheet music.
    hline(im, 12, 27, 20, N1)
    rect(im, 14, 15, 25, 19, N4)
    vline(im, 19, 15, 19, N2)
    vline(im, 20, 15, 19, N3)
    for x0, x1, y in ((15, 17, 16), (15, 16, 18), (22, 23, 16), (22, 24, 18)):  # staves
        hline(im, x0, x1, y, N2)
    # Keyboard shelf (rows 21-27): the arms at both ends, the keys seen from above, their front edge.
    rect(im, 1, 21, 38, 27, DEEP)
    hline(im, 1, 3, 21, N1)
    hline(im, 36, 38, 21, N1)
    for i in range(KEYS):
        x = KEY_X0 + 3 * i
        rect(im, x, 21, x + 1, 25, N4)
        hline(im, x, x + 1, 26, N2)
        if i < KEYS - 1:
            vline(im, x + 2, 21, 25, N3)
            im.putpixel((x + 2, 26), N1)
            if i in BLACK_AFTER:
                vline(im, x + 2, 21, 22, OUT)
                im.putpixel((x + 2, 23), DEEP)
    # Lower panel (rows 29-34) between the two legs, in the shadow of the keyboard; three brass pedals.
    rect(im, 1, 29, 38, 34, DEEP)
    for x in (5, 34):
        vline(im, x, 29, 34, OUT)
    for x in (1, 35):
        vline(im, x, 29, 33, N1)
    hline(im, 6, 33, 29, OUT)
    for x in (15, 19, 23):
        hline(im, x, x + 1, 32, W3)
        hline(im, x, x + 1, 33, E3)
    # The lace cloth: pale green over the lid, hanging over the front with a scalloped, white-trimmed hem.
    rect(im, CLOTH_X0, 2, CLOTH_X1, 8, V4)
    rect(im, CLOTH_X0, 9, CLOTH_X1, 10, V3)
    for x in range(CLOTH_X0, CLOTH_X1 + 1):
        phase = (x - CLOTH_X0) % 4
        if phase != 3:
            im.putpixel((x, 11), V3)
        if phase == 1:
            im.putpixel((x, 12), V3)
            im.putpixel((x, 10), N4)
    # Lace: a lattice of small holes on the top.
    for y in (3, 5, 7):
        for x in range(CLOTH_X0 + 1, CLOTH_X1):
            if (x - CLOTH_X0 + (2 if y == 5 else 0)) % 4 == 1:
                im.putpixel((x, y), V3)
    return im


# ---------------------------------------------------------------- bench, 22x12
def bench():
    im = new(22, 12)
    rect(im, 0, 1, 21, 8, OUT)
    hline(im, 1, 20, 0, OUT)
    rect(im, 1, 1, 20, 5, DEEP)  # padded seat, seen from above
    hline(im, 2, 14, 1, N1)
    dots(im, [(2, 2), (17, 1)], N1)
    hline(im, 1, 20, 7, DEEP)  # apron under the seat
    for x0 in (1, 17):  # legs
        rect(im, x0, 8, x0 + 3, 11, OUT)
        rect(im, x0 + 1, 8, x0 + 2, 10, DEEP)
    return im


# ---------------------------------------------------------------- wood-panel wall, 16x40, tiles along x
WALL_W, WALL_H = 16, 40
SKIRT = 4


def wall():
    im = new(WALL_W, WALL_H, E2)
    rect(im, 0, 0, 15, 4, E1)  # the darker band under the ceiling
    hline(im, 0, 15, 5, OUT)
    for x0 in (0, 8):  # two panels of 8 px: a seam, then its lit edge
        vline(im, x0, 6, WALL_H - SKIRT - 1, E1)
        vline(im, x0 + 1, 6, WALL_H - SKIRT - 1, E3)
    # Grain: a few short strokes, different in the two panels.
    for x, y0, y1, c in ((4, 11, 13, E1), (6, 25, 26, E1), (3, 30, 31, E3),
                         (12, 17, 19, E1), (14, 9, 10, E3), (11, 28, 29, E1)):
        vline(im, x, y0, y1, c)
    rect(im, 0, WALL_H - SKIRT, 15, WALL_H - 1, N2)  # skirting, the colour of the lobby's Skirting strip
    return im


# ---------------------------------------------------------------- double glass door, 36x40
DOOR_W, DOOR_H = 36, 40
FONT = {  # 3x5
    "A": [".#.", "#.#", "###", "#.#", "#.#"],
    "1": [".#.", "##.", ".#.", ".#.", "###"],
    "6": [".##", "#..", "###", "#.#", "###"],
    "8": ["###", "#.#", "###", "#.#", "###"],
}


def text(im, x, y, label, c):
    for i, ch in enumerate(label):
        for dy, row in enumerate(FONT[ch]):
            for dx, bit in enumerate(row):
                if bit == "#":
                    im.putpixel((x + dx, y + dy), c)
        x += 5 if i == 0 else 4  # a wider gap after the block letter


def pane_clear(im, x0, y0, x1, y1):
    """A clear pane: the dim room behind it and two slanted reflections."""
    rect(im, x0, y0, x1, y1, C2)
    hline(im, x0, x1, y0, C1)
    vline(im, x0, y0, y1, C1)
    for i in range(0, y1 - y0 + 1):
        for off, c in ((3, C3), (4, C3), (8, C3)):
            x = x0 + off + (y1 - y0 - i) // 2 - 2
            if x0 < x <= x1 and y0 < y0 + i:
                im.putpixel((x, y0 + i), c)
    im.putpixel((x1 - 1, y0 + 2), N4)


def pane_frosted(im, x0, y0, x1, y1):
    """A frosted pane: milky and flat, a soft shade along the top and left, one faint slanted band."""
    rect(im, x0, y0, x1, y1, N4)
    hline(im, x0, x1, y0, C3)
    vline(im, x0, y0, y1, C3)
    for i in range(1, y1 - y0 + 1):
        x = x0 + 3 + (y1 - y0 - i)
        if x0 < x <= x1:
            im.putpixel((x, y0 + i), C3)


def door(label):
    im = new(DOOR_W, DOOR_H)
    # Number plate above the door: 18x7, cool blue with pale 3x5 characters.
    rect(im, 9, 0, 26, 6, C1)
    text(im, 10, 1, label, N4)
    # Aluminium frame.
    top = 8
    rect(im, 0, top, 35, 39, DEEP)
    rect(im, 1, top + 1, 34, 39, N3)
    hline(im, 1, 34, top + 1, N4)
    vline(im, 1, top + 1, 38, N4)
    vline(im, 34, top + 2, 38, N2)
    # Two leaves: a clear upper pane, a rail, a frosted lower pane.
    for x0 in (3, 18):
        x1 = x0 + 14
        rect(im, x0, top + 3, x1, 38, N3)
        vline(im, x0, top + 3, 38, N2 if x0 == 3 else N4)
        vline(im, x1, top + 3, 38, N2)
        hline(im, x0, x1, top + 3, N2)
        pane_clear(im, x0 + 2, top + 5, x1 - 2, 25)
        hline(im, x0 + 1, x1 - 1, 26, N4)
        hline(im, x0 + 1, x1 - 1, 27, N2)
        pane_frosted(im, x0 + 2, 28, x1 - 2, 34)
        hline(im, x0 + 1, x1 - 1, 35, N2)
    # Pull handles on the meeting stiles, and the threshold.
    vline(im, 16, 22, 29, N1)
    vline(im, 19, 22, 29, N1)
    hline(im, 1, 34, 39, N1)
    return im


# ---------------------------------------------------------------- review sheets
SILHOUETTE = [
    "................", "................", ".....######.....", "...##########...", "..############..",
    "..############..", ".##############.", ".##############.", ".##############.", ".##############.",
    ".##############.", ".##############.", "..############..", "...##########...", "....########....",
    "....########....", "..############..", ".##############.", ".##############.", ".##############.",
    ".##############.", ".##############.", ".##############.", ".##############.", ".##############.",
    "....########....", "....########....", "....########....", "....########....", "....########....",
    "...##########...", "...##########...",
]


def silhouette():
    im = new(16, 32)
    for y, row in enumerate(SILHOUETTE):
        for x, ch in enumerate(row):
            if ch == "#":
                im.putpixel((x, y), C1)
    return im


def preview(sprites):
    """The corner as the scene places it: scene x 32..200, y -140..-44 (the piano's ground line is y -86)."""
    ox, oy = 32, -140
    im = new(168, 96, OUT)

    def box(x0, y0, x1, y1, c):  # scene rectangle, exclusive right and bottom like a ColorRect
        rect(im, max(x0 - ox, 0), max(y0 - oy, 0), min(x1 - ox, im.width) - 1, min(y1 - oy, im.height) - 1, c)

    def put(sprite, x, y):  # ground pivot (bottom centre) at scene (x, y)
        im.alpha_composite(sprite, (x - sprite.width // 2 - ox, y - sprite.height - oy))

    box(32, -96, 192, -44, N3)  # floor
    box(32, -136, 192, -96, N4)  # back wall
    box(32, -100, 192, -96, N2)  # skirting
    box(192, -140, 200, -44, N1)  # right wall
    for x in range(40, 192, WALL_W):
        tile = sprites["wall_wood_panel_v01"]
        im.alpha_composite(tile.crop((0, 0, min(WALL_W, 192 - x), WALL_H)), (x - ox, -136 - oy))
    put(sprites["door_glass_a116_v01"], 70, -96)
    put(sprites["door_glass_a118_v01"], 170, -96)
    put(sprites["prop_piano_upright_v01"], 120, -86)
    put(sprites["prop_piano_bench_v01"], 120, -64)
    put(silhouette(), 146, -56)
    return im


def check(name, im, palette):
    for y in range(im.height):
        for x in range(im.width):
            p = im.getpixel((x, y))
            assert p[3] in (0, 255), (name, x, y, p)
            assert p[3] == 0 or p in palette, (name, x, y, p)


def main():
    runtime = sys.argv[1] if len(sys.argv) > 1 else "out/runtime"
    review = sys.argv[2] if len(sys.argv) > 2 else "out/review"
    os.makedirs(runtime, exist_ok=True)
    os.makedirs(review, exist_ok=True)
    sprites = {
        "prop_piano_upright_v01": piano(),
        "prop_piano_bench_v01": bench(),
        "wall_wood_panel_v01": wall(),
        "door_glass_a116_v01": door("A116"),
        "door_glass_a118_v01": door("A118"),
    }
    palette = set(PAL.values())
    for name, im in sprites.items():
        check(name, im, palette)
        im.save(os.path.join(runtime, name + ".png"))
    sheets = dict(sprites)
    sheets["corner_preview"] = preview(sprites)
    bg = N3  # the lobby floor
    for name, im in sheets.items():
        flat = new(im.width + 8, im.height + 8, bg) if name != "corner_preview" else new(im.width, im.height, bg)
        flat.alpha_composite(im, ((flat.width - im.width) // 2, (flat.height - im.height) // 2))
        flat.save(os.path.join(review, name + "_1x.png"))
        flat.resize((flat.width * 4, flat.height * 4), Image.NEAREST).save(os.path.join(review, name + "_4x.png"))
    print(json.dumps({"ok": True, "sprites": {n: list(im.size) for n, im in sprites.items()}}))


if __name__ == "__main__":
    main()
