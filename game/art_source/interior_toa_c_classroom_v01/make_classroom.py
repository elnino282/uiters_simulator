"""CLC classroom surfaces v01 (audit Sprint 3): the floor, the front wall, the wall tops, the windows, the door glass,
the curtains and the air conditioners of the greybox classroom in game/scenes/levels/toa_c_classroom.tscn, which were
flat ColorRects.

Code-drawn pixel art (no image model), in the manner of interior_toa_a_lobby_v01/make_lobby.py. Every colour is read
from game/art_source/palettes/upl_core_v1.json; the script fails if an image holds any other colour, a
half-transparent pixel or more than four colours. Opaque, no outline, light from the upper left, no gradients.

Nothing here is a claim about the real room: its floor and finishes are game-only (docs/CAMPUS_REFERENCE.md). The
colours keep those of the greybox they replace (floor #eee5cf with #c7c7b3 seams, front wall #dfbf8a with a #987051
skirting, walls #9b9c91, glass #8bbbc1, curtains #71936b, air conditioners #eee5cf), and the sizes are the rectangles'
own, so the room reads the same, with texture.

Runtime images (written to <runtime_out_dir>):
    class_floor_tile_v01.png    64x64  repeats both ways: four glossy tiles (each two game tiles) with their seams,
                                       where the old seam lines ran
    class_wall_front_v01.png    32x32  repeats sideways: the painted front wall with the skirting on the floor
    class_wall_top_v01.png      16x16  repeats both ways: the top of the side and back walls, one capping block a tile
    class_window_v01.png        10x60  a large window of the window wall: frame, two bars, a sheen
    class_window_high_v01.png    7x32  a high window of the corridor wall
    class_door_glass_v01.png    10x18  one pane of a glass door
    class_curtain_v01.png        5x20  a gathered green curtain: folds every four pixels
    class_aircon_v01.png         7x18  a wall air conditioner seen from above: the vent faces the room
Review sheets (written to <review_out_dir>): each image at 1x and 4x, and classroom_preview_{1x,4x}.png, the room as
the scene lays it out (256x352 with the walls), with a 16x32 character silhouette for scale.

    python make_classroom.py <runtime_out_dir> <review_out_dir>

From the repository root: python game/art_source/interior_toa_c_classroom_v01/make_classroom.py
    game/assets/interiors/toa_c game/art_source/interior_toa_c_classroom_v01/review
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


def dots(im, points, c):
    for x, y in points:
        im.putpixel((x, y), c)


def stroke(x, y, n):
    """`n` pixels of a reflection running up to the right from (x, y)."""
    return [(x + i, y - i) for i in range(n)]


def floor():
    """Glossy beige tiles, 64x64 (two tiles by two, each two game tiles): the seam on each tile's top and left edge,
    a darker pin where seams cross, and a short reflection on two of the four tiles, so the gloss does not read as a
    pattern (the palette has nothing lighter than the tile: the gloss is the mark a window leaves on it)."""
    im = new(64, 64, PAL["neutral_4"])
    for edge in (0, 32):
        rect(im, 0, edge, 63, edge, PAL["neutral_3"])
        rect(im, edge, 0, edge, 63, PAL["neutral_3"])
    for x in (0, 32):
        for y in (0, 32):
            im.putpixel((x, y), PAL["neutral_2"])
    dots(im, stroke(21, 9, 4) + stroke(25, 11, 3), PAL["neutral_3"])
    dots(im, stroke(41, 56, 3) + stroke(44, 57, 2), PAL["neutral_3"])
    return im


def wall_front():
    """The painted front wall (32 px high): a shade under the ceiling, a few marks in the paint, the skirting."""
    im = new(32, 32, PAL["earth_4"])
    rect(im, 0, 0, 31, 1, PAL["earth_3"])
    dots(im, [(6, 9), (21, 15), (13, 23), (28, 6)], PAL["earth_3"])
    rect(im, 0, 30, 31, 30, PAL["earth_2"])
    rect(im, 0, 31, 31, 31, PAL["earth_1"])
    return im


def wall_top():
    """The top of a wall seen from above: one capping block a tile, lit on its top and left, dark on the others."""
    im = new(16, 16, PAL["neutral_2"])
    rect(im, 0, 0, 15, 0, PAL["neutral_3"])
    rect(im, 0, 0, 0, 15, PAL["neutral_3"])
    rect(im, 0, 15, 15, 15, PAL["neutral_1"])
    rect(im, 15, 0, 15, 15, PAL["neutral_1"])
    return im


def glass(w, h, bars, sheen):
    """A pane of glass in a frame: `bars` are the rows of its horizontal bars, `sheen` the pixels of its reflections."""
    im = new(w, h, PAL["cool_3"])
    rect(im, 0, 0, w - 1, 0, PAL["cool_2"])
    rect(im, 0, h - 1, w - 1, h - 1, PAL["cool_2"])
    rect(im, 0, 0, 0, h - 1, PAL["cool_2"])
    rect(im, w - 1, 0, w - 1, h - 1, PAL["cool_2"])
    for y in bars:
        rect(im, 0, y, w - 1, y, PAL["cool_2"])
    dots(im, sheen, PAL["neutral_4"])
    return im


def window():
    return glass(10, 60, [20, 40], stroke(2, 9, 4) + stroke(4, 13, 4) + stroke(2, 30, 4) + stroke(4, 34, 4) + stroke(2, 50, 4) + stroke(4, 54, 4))


def window_high():
    return glass(7, 32, [16], stroke(2, 7, 3) + stroke(2, 11, 3) + stroke(2, 23, 3) + stroke(2, 27, 3))


def door_glass():
    return glass(10, 18, [], stroke(2, 8, 4) + stroke(4, 12, 4))


def curtain():
    """A gathered curtain along the window wall: lit on the room side, a fold line every five pixels."""
    im = new(5, 20, PAL["vegetation_3"])
    rect(im, 0, 0, 0, 19, PAL["vegetation_4"])
    for y in range(4, 20, 5):
        rect(im, 1, y, 4, y, PAL["vegetation_2"])
    return im


def aircon():
    """A wall air conditioner from above (7x18), on the window wall: the vent slot faces the room, on its left."""
    im = new(7, 18, PAL["neutral_4"])
    rect(im, 0, 0, 6, 0, PAL["neutral_3"])
    rect(im, 0, 17, 6, 17, PAL["neutral_2"])
    rect(im, 6, 0, 6, 17, PAL["neutral_3"])
    rect(im, 1, 2, 1, 15, PAL["neutral_2"])        # the vent slot
    rect(im, 0, 1, 0, 16, PAL["neutral_3"])        # its lip
    im.putpixel((4, 15), PAL["cool_2"])            # the power light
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
    """The room as toa_c_classroom.tscn lays it out: x -128..128, y -176..176 (origin at 128, 176). The projector
    screen, the whiteboard, the door frames and the rods are the scene's own flat rectangles."""
    im = new(256, 352, PAL["outline"])
    ox, oy = 128, 176
    tile(im, images["class_floor_tile_v01"], ox - 112, oy - 144, ox + 111, oy + 159)
    tile(im, images["class_wall_front_v01"], ox - 128, oy - 176, ox + 127, oy - 145)
    tile(im, images["class_wall_top_v01"], ox - 128, oy - 144, ox - 113, oy + 175)
    tile(im, images["class_wall_top_v01"], ox + 112, oy - 144, ox + 127, oy + 175)
    tile(im, images["class_wall_top_v01"], ox - 112, oy + 160, ox + 111, oy + 175)
    rect(im, ox - 58, oy - 174, ox + 47, oy - 172, PAL["deep_shade"])
    rect(im, ox - 55, oy - 171, ox + 44, oy - 150, PAL["neutral_4"])
    rect(im, ox - 55, oy - 149, ox + 44, oy - 148, PAL["deep_shade"])
    rect(im, ox + 56, oy - 170, ox + 97, oy - 152, PAL["neutral_4"])
    rect(im, ox + 56, oy - 151, ox + 97, oy - 150, PAL["neutral_2"])
    for top in (-141, 116):
        rect(im, ox - 127, oy + top, ox - 114, oy + top + 41, PAL["neutral_2"])
        im.alpha_composite(images["class_door_glass_v01"], (ox - 125, oy + top + 2))
        im.alpha_composite(images["class_door_glass_v01"], (ox - 125, oy + top + 22))
    for top in (-72, -24, 24, 72):
        im.alpha_composite(images["class_window_high_v01"], (ox - 125, oy + top))
    for index, top in enumerate((-120, -24, 72)):
        im.alpha_composite(images["class_window_v01"], (ox + 116, oy + top))
        rect(im, ox + 113, oy + top - 3, ox + 114, oy + top + 62, PAL["neutral_2"])
        im.alpha_composite(images["class_curtain_v01"], (ox + 114, oy + top - 2))
        im.alpha_composite(images["class_curtain_v01"], (ox + 114, oy + top + 42))
        if index < 2:
            im.alpha_composite(images["class_aircon_v01"], (ox + 120, oy + top + 22))
    im.alpha_composite(silhouette(), (ox - 8, oy + 40))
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
        "class_floor_tile_v01": floor(),
        "class_wall_front_v01": wall_front(),
        "class_wall_top_v01": wall_top(),
        "class_window_v01": window(),
        "class_window_high_v01": window_high(),
        "class_door_glass_v01": door_glass(),
        "class_curtain_v01": curtain(),
        "class_aircon_v01": aircon(),
    }
    palette = set(PAL.values())
    for name, im in images.items():
        check(name, im, palette)
        im.convert("RGB").save(os.path.join(runtime, name + ".png"))
    sheets = dict(images)
    sheets["classroom_preview"] = preview(images)
    for name, im in sheets.items():
        im.convert("RGB").save(os.path.join(review, name + "_1x.png"))
        im.resize((im.width * 4, im.height * 4), Image.NEAREST).convert("RGB").save(os.path.join(review, name + "_4x.png"))
    print(json.dumps({"ok": True, "images": {n: list(im.size) for n, im in images.items()}}))


if __name__ == "__main__":
    main()
