"""Tòa A lobby surfaces v01 (audit Sprint 3): the floor, the back wall, the carpet runner, the wall tops and the door
mat of the greybox lobby in game/scenes/levels/toa_a_interior.tscn, which were flat ColorRects.

Code-drawn pixel art (no image model), in the manner of prop_class_chair_v01/make_chair.py. Every colour is read from
game/art_source/palettes/upl_core_v1.json; the script fails if an image holds any other colour or a half-transparent
pixel. All five are opaque surfaces that repeat: no outline (STYLE_GUIDE: none on ground tiles), at most four colours of
one ramp each, light from the upper left, no gradients.

Nothing here is a claim about the real Tòa A lobby: its floor, wall and carpet are not verified
(docs/CAMPUS_REFERENCE.md). The colours keep those of the greybox they replace (floor #c7c7b3, wall #eee5cf, skirting
#9b9c91, carpet #7fa0e6, walls #696a6a, doorway #3f3f55), so the room reads the same, with texture.

Runtime images (written to <runtime_out_dir>):
    floor_terrazzo_v01.png   32x32  repeats both ways: terrazzo slabs two tiles wide with a thin joint and specks
    wall_plaster_v01.png     16x40  repeats sideways: plaster, a chair rail, a wainscot and the skirting on the floor
    carpet_runner_v01.png    32x16  repeats downwards: the light blue runner from the door to the counter
    wall_top_v01.png         16x16  repeats both ways: the top of the side and front walls, in blocks
    door_mat_v01.png         40x16  the doorway in the front wall with a mat
Review sheets (written to <review_out_dir>): each image at 1x and 4x, and lobby_preview_{1x,4x}.png, the room as the
scene lays it out (384x248 with the walls), with a 16x32 character silhouette for scale.

    python make_lobby.py <runtime_out_dir> <review_out_dir>

From the repository root: python game/art_source/interior_toa_a_lobby_v01/make_lobby.py
    game/assets/interiors/toa_a game/art_source/interior_toa_a_lobby_v01/review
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


def new(w, h, fill):
    return Image.new("RGBA", (w, h), fill)


def rect(im, x0, y0, x1, y1, c):
    """Fill the inclusive rectangle."""
    for y in range(max(y0, 0), min(y1, im.height - 1) + 1):
        for x in range(max(x0, 0), min(x1, im.width - 1) + 1):
            im.putpixel((x, y), c)


def floor():
    """Terrazzo: one slab is 32x32 (two tiles). A joint along its top and left edge, lit and dark specks inside."""
    im = new(32, 32, PAL["neutral_3"])
    rect(im, 0, 0, 31, 0, PAL["neutral_2"])
    rect(im, 0, 0, 0, 31, PAL["neutral_2"])
    lit = [(5, 4), (13, 9), (22, 5), (27, 14), (9, 17), (18, 21), (4, 26), (25, 27), (14, 29), (29, 22)]
    dark = [(8, 7), (19, 12), (26, 8), (6, 20), (15, 24), (23, 18), (11, 13), (28, 29)]
    for x, y in lit:
        im.putpixel((x, y), PAL["neutral_4"])
    for x, y in dark:
        im.putpixel((x, y), PAL["neutral_2"])
    # Two larger chips, so the slab does not read as noise.
    rect(im, 16, 15, 17, 15, PAL["neutral_4"])
    rect(im, 10, 27, 11, 27, PAL["neutral_4"])
    return im


def wall():
    """Plaster above a chair rail, a wainscot below it, and the skirting that meets the floor (the wall is 40 px)."""
    im = new(16, 40, PAL["neutral_4"])
    rect(im, 0, 0, 15, 1, PAL["neutral_3"])        # the shade under the ceiling
    rect(im, 0, 22, 15, 22, PAL["neutral_3"])      # chair rail: lit top edge is the plaster, then its body
    rect(im, 0, 23, 15, 23, PAL["neutral_2"])      # and its shadow
    rect(im, 0, 24, 15, 35, PAL["neutral_3"])      # wainscot
    rect(im, 0, 24, 15, 24, PAL["neutral_4"])      # lit top of the wainscot panel
    rect(im, 0, 25, 0, 35, PAL["neutral_2"])       # the joint between panels, one per tile
    rect(im, 1, 25, 1, 35, PAL["neutral_4"])       # and the lit edge beside it
    rect(im, 0, 36, 15, 39, PAL["neutral_2"])      # skirting
    rect(im, 0, 36, 15, 36, PAL["neutral_3"])      # its lit top
    rect(im, 0, 39, 15, 39, PAL["neutral_1"])      # the line where it meets the floor
    return im


def carpet():
    """The runner: light UIT blue with darker bound edges and a small woven dot every four pixels."""
    im = new(32, 16, PAL["uit_blue_3"])
    rect(im, 0, 0, 1, 15, PAL["uit_blue_2"])
    rect(im, 30, 0, 31, 15, PAL["uit_blue_2"])
    rect(im, 3, 0, 3, 15, PAL["neutral_4"])        # a pale piping inside each edge
    rect(im, 28, 0, 28, 15, PAL["neutral_4"])
    for y in (3, 11):
        for x in range(7, 26, 6):
            im.putpixel((x, y), PAL["uit_blue_2"])
    for x in range(10, 23, 6):
        im.putpixel((x, 7), PAL["uit_blue_2"])
        im.putpixel((x, 15), PAL["uit_blue_2"])
    return im


def wall_top():
    """The top of a wall seen from above: grey blocks, two courses per tile, staggered."""
    im = new(16, 16, PAL["neutral_1"])
    rect(im, 0, 7, 15, 7, PAL["deep_shade"])
    rect(im, 0, 15, 15, 15, PAL["deep_shade"])
    rect(im, 7, 0, 7, 6, PAL["deep_shade"])
    rect(im, 15, 8, 15, 14, PAL["deep_shade"])
    rect(im, 0, 0, 6, 0, PAL["neutral_2"])         # lit top edge of each block
    rect(im, 8, 0, 15, 0, PAL["neutral_2"])
    rect(im, 0, 8, 14, 8, PAL["neutral_2"])
    return im


def door_mat():
    """The doorway through the front wall (40x16): dark threshold, a brown mat with a border and three stripes."""
    im = new(40, 16, PAL["deep_shade"])
    rect(im, 4, 3, 35, 13, PAL["earth_1"])
    rect(im, 5, 4, 34, 12, PAL["earth_2"])
    for y in (6, 8, 10):
        rect(im, 8, y, 31, y, PAL["earth_3"])
    return im


# ---------------------------------------------------------------- review sheets

def tile(target, im, x0, y0, x1, y1):
    """Repeat `im` over the inclusive rectangle of `target`, from its top-left corner."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            target.putpixel((x, y), im.getpixel(((x - x0) % im.width, (y - y0) % im.height)))


def silhouette():
    """A 16x32 character block (the paperdoll's size) for scale."""
    im = new(16, 32, (0, 0, 0, 0))
    rect(im, 4, 0, 11, 9, PAL["skin_3"])
    rect(im, 3, 10, 12, 22, PAL["warm_2"])
    rect(im, 4, 23, 11, 31, PAL["cool_1"])
    return im


def preview(images):
    """The lobby as toa_a_interior.tscn lays it out: room x -208..208, y -144..128 (origin at 208, 144)."""
    im = new(416, 272, PAL["outline"])
    ox, oy = 208, 144
    tile(im, images["floor_terrazzo_v01"], ox - 192, oy - 96, ox + 191, oy + 111)
    tile(im, images["carpet_runner_v01"], ox - 16, oy - 36, ox + 15, oy + 111)
    tile(im, images["wall_plaster_v01"], ox - 192, oy - 136, ox + 191, oy - 97)
    tile(im, images["wall_top_v01"], ox - 208, oy - 144, ox - 193, oy + 127)
    tile(im, images["wall_top_v01"], ox + 192, oy - 144, ox + 207, oy + 127)
    tile(im, images["wall_top_v01"], ox - 192, oy + 112, ox + 191, oy + 127)
    im.alpha_composite(images["door_mat_v01"], (ox - 20, oy + 112))
    im.alpha_composite(silhouette(), (ox - 8, oy + 72 - 24))
    return im


def check(name, im, palette):
    for y in range(im.height):
        for x in range(im.width):
            p = im.getpixel((x, y))
            assert p[3] == 255, (name, x, y, p)
            assert p in palette, (name, x, y, p)
    assert len(im.getcolors()) <= 4, (name, "more than four colours")


def main():
    runtime = sys.argv[1] if len(sys.argv) > 1 else "out/runtime"
    review = sys.argv[2] if len(sys.argv) > 2 else "out/review"
    os.makedirs(runtime, exist_ok=True)
    os.makedirs(review, exist_ok=True)
    images = {
        "floor_terrazzo_v01": floor(),
        "wall_plaster_v01": wall(),
        "carpet_runner_v01": carpet(),
        "wall_top_v01": wall_top(),
        "door_mat_v01": door_mat(),
    }
    palette = set(PAL.values())
    for name, im in images.items():
        check(name, im, palette)
        im.convert("RGB").save(os.path.join(runtime, name + ".png"))
    sheets = dict(images)
    sheets["lobby_preview"] = preview(images)
    for name, im in sheets.items():
        im.convert("RGB").save(os.path.join(review, name + "_1x.png"))
        im.resize((im.width * 4, im.height * 4), Image.NEAREST).convert("RGB").save(os.path.join(review, name + "_4x.png"))
    print(json.dumps({"ok": True, "images": {n: list(im.size) for n, im in images.items()}}))


if __name__ == "__main__":
    main()
