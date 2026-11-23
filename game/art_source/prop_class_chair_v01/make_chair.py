"""CLC classroom chairs v01 (C1, PD-067): the padded visitor chair of the Tòa C classroom, seen from behind and from the front.

Code-drawn pixel art (no image model), in the manner of prop_piano_toa_a_v01/make_piano.py. Every colour is read from
game/art_source/palettes/upl_core_v1.json; the script fails if a sprite holds any other colour or a half-transparent
pixel. Light from the upper left, 3/4 top-down view, 1 px #222034 outline round the padding and the armrests; the thin
chrome tubes have no outline, only a lit and a shaded side.

After the owner's photo of the classroom chair and a reference sheet of the same model, both shown in chat on
2026-11-23 and described in words in docs/CAMPUS_REFERENCE.md: nothing downloaded, traced or copied. The padding is navy
fabric (the UIT blues, an owner-approved exception for the classroom furniture, docs/art/STYLE_GUIDE.md), the backrest
stands on two chrome brackets with screws, the armrests are black plastic on chrome posts, and the frame is a chrome
cantilever tube bent into a sled on the floor. Sizes are game-only. The owner approved v01 in chat on 2026-11-23.

Runtime sprites (written to <runtime_out_dir>):
    prop_class_chair_back_v01.png   16x20  ground pivot (8, 20): a student chair seen from behind (students face the
                                           screen); the scene sorts it at the top of its seat, 11 px above the pivot
    prop_class_chair_front_v01.png  16x20  ground pivot (8, 20): the lecturer's chair, seen from the front
Review sheets (written to <review_out_dir>): both sprites at 1x and 4x, and room_preview_{1x,4x}.png, the lecturer's
corner and the first two rows of desks as toa_c_classroom.tscn places them, with 16x32 character silhouettes for scale,
drawn in the scene's Y-sort order.

    python make_chair.py <runtime_out_dir> <review_out_dir>

From the repository root: python game/art_source/prop_class_chair_v01/make_chair.py
    game/assets/interiors/toa_c game/art_source/prop_class_chair_v01/review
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

CLEAR = (0, 0, 0, 0)
# One character per pixel in the drawings below.
KEY = {
    ".": CLEAR,
    "O": PAL["outline"],
    "D": PAL["deep_shade"],
    "B": PAL["uit_blue_1"],  # navy fabric
    "L": PAL["uit_blue_2"],  # lit fabric
    "1": PAL["neutral_1"],  # chrome, deep
    "2": PAL["neutral_2"],  # chrome, shaded side
    "3": PAL["neutral_3"],  # chrome
    "4": PAL["neutral_4"],  # chrome, lit side
}

# Seen from behind: the back of the padded backrest, the black armrest pads on the sides, the lit top of the seat in
# the gap under the backrest with the two chrome brackets crossing it, the seat's back face, and the chrome cantilever
# frame: two legs down to the sled, whose far bar shows on the floor between them and whose back bar is the ground line.
CHAIR_BACK = [
    "...OOOOOOOOOO...",
    "..OLLLLLLLLLLO..",
    "..OLBBBBBBBBBO..",
    "..OLBBBBBBBBBO..",
    "..OLBBBBBBBBBO..",
    "OO.OBBBBBBBBO.OO",
    "OD.OOOOOOOOOO.DO",
    "OD.O3LLLLLL3O.DO",
    "OO.OLLLLLLLLO.OO",
    ".2OBBBBBBBBBBO2.",
    ".2OBBBBBBBBBBO2.",
    ".2.OOOOOOOOOO.2.",
    "..21........21..",
    "..21........21..",
    "..21........21..",
    "..211111111121..",
    "..21........21..",
    "..21........21..",
    "..222222222222..",
    "..111111111111..",
]

# Seen from the front: the padded face of the backrest above the seat, the black armrests running along the seat on
# chrome posts, the lit top of the seat cushion and its front roll, and the two chrome legs of the cantilever with the
# sled's far bar on the floor behind them.
CHAIR_FRONT = [
    "...OOOOOOOOOO...",
    "..OLLLLLLLLLLO..",
    "..OLLBBBBBBBBO..",
    "..OLBBBBBBBBBO..",
    "..OLBBBBBBBBBO..",
    "OO.OBBBBBBBBO.OO",
    "ODOOOOOOOOOOOODO",
    "ODOLLLLLLLLLLODO",
    "ODOLLLLLLLLLLODO",
    "OOOLLLLLLLLLLOOO",
    ".2OLBBBBBBBBBO2.",
    ".2OBBBBBBBBBBO2.",
    ".2.OOOOOOOOOO.2.",
    "..21........21..",
    "..21........21..",
    "..21........21..",
    "..211111111121..",
    "..21........21..",
    "..21........21..",
    ".2221......2221.",
]


def draw(rows):
    im = Image.new("RGBA", (len(rows[0]), len(rows)), CLEAR)
    for y, row in enumerate(rows):
        assert len(row) == im.width, (y, row)
        for x, ch in enumerate(row):
            im.putpixel((x, y), KEY[ch])
    return im


def new(w, h, fill=CLEAR):
    return Image.new("RGBA", (w, h), fill)


def rect(im, x0, y0, x1, y1, c):
    """Fill the inclusive rectangle."""
    for y in range(max(y0, 0), min(y1, im.height - 1) + 1):
        for x in range(max(x0, 0), min(x1, im.width - 1) + 1):
            im.putpixel((x, y), c)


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
                im.putpixel((x, y), PAL["cool_1"])
    return im


def preview(sprites):
    """Scene x -112..112, y -152..-16 of toa_c_classroom.tscn: the lecturer's corner and rows 1 and 2, drawn in Y-sort
    order (a desk sorts at its front ground line, a chair 11 px above its own, a player at the centre of its box, 8 px
    above the bottom of its 16x32 sprite)."""
    ox, oy = -112, -152
    im = new(224, 136, PAL["neutral_4"])
    rect(im, 0, 0, im.width - 1, -144 - oy - 1, PAL["earth_4"])  # front wall face
    items = []  # (sort y, order, draw function)

    def table(x, y, half, top):
        def go():
            rect(im, x - half - ox, y - top - oy, x + half - 1 - ox, y - 3 - oy, PAL["uit_blue_2"])
            rect(im, x - half - ox, y - 2 - oy, x + half - 1 - ox, y - 1 - oy, PAL["warm_3"])
        items.append((y, len(items), go))

    def sprite(img, x, ground, sort):
        def go():
            im.alpha_composite(img, (x - img.width // 2 - ox, ground - img.height - oy))
        items.append((sort, len(items), go))

    table(70, -116, 22, 16)  # lecturer's desk
    sprite(sprites["prop_class_chair_front_v01"], 70, -132, -142)
    for y in (-66, -34):
        for x in (-80, -16, 80):
            table(x, y, 31, 13)
            for dx in (-16, 16):
                sprite(sprites["prop_class_chair_back_v01"], x + dx, y + 14, y + 3)
    # Players: behind the lecturer's desk, at a seat of row 1 (pressed to the table), between rows 1 and 2, in the aisle.
    for x, y in ((62, -137), (-96, -59), (-32, -47), (32, -40)):
        sprite(silhouette(), x, y + 8, y)
    for _, _, go in sorted(items):
        go()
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
        "prop_class_chair_back_v01": draw(CHAIR_BACK),
        "prop_class_chair_front_v01": draw(CHAIR_FRONT),
    }
    palette = set(PAL.values())
    for name, im in sprites.items():
        check(name, im, palette)
        im.save(os.path.join(runtime, name + ".png"))
    sheets = dict(sprites)
    sheets["room_preview"] = preview(sprites)
    bg = PAL["neutral_4"]  # the classroom floor
    for name, im in sheets.items():
        flat = new(im.width + 8, im.height + 8, bg) if name != "room_preview" else new(im.width, im.height, bg)
        flat.alpha_composite(im, ((flat.width - im.width) // 2, (flat.height - im.height) // 2))
        flat.save(os.path.join(review, name + "_1x.png"))
        flat.resize((flat.width * 4, flat.height * 4), Image.NEAREST).save(os.path.join(review, name + "_4x.png"))
    print(json.dumps({"ok": True, "sprites": {n: list(im.size) for n, im in sprites.items()}}))


if __name__ == "__main__":
    main()
