"""Hand finish of the title key art (ui_title_flag_yard_v01).

Takes the reduced plate (plate_v1/plate.png: the generated master cut to 640x360 on the environment colours of
upl_core_v1) and redraws by rule the two parts a reduction cannot keep:

- the three big letters U, I, T: steel frame and dark teal glass on exact shapes;
- the yellow sign: the generated master only has two blank bands; the words are set here in the project's own
  pixel font (Uiters Pixel Bold) over a low hedge.

Run from the repository root:
    .venv/bin/python game/art_source/ui_title_flag_yard_v01/compose.py
Writes candidate_v1.png (640x360, opaque) and candidate_v1_x2.png beside this file. `--check` compares instead.
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
PLATE = HERE / "plate_v1" / "plate.png"
FONT = ROOT / "game" / "assets" / "ui" / "font" / "uiters_pixel_bold.fnt"
OUT = HERE / "candidate_v1.png"
OUT_X2 = HERE / "candidate_v1_x2.png"
SIZE = (640, 360)


def rgb(hex_colour: str) -> tuple[int, int, int]:
    return tuple(int(hex_colour[i:i + 2], 16) for i in (0, 2, 4))


INK = rgb("222034")
DEEP = rgb("3f3f55")
STEEL_LIGHT = rgb("eee5cf")
STEEL = rgb("c7c7b3")
STEEL_SHADE = rgb("9b9c91")
GLASS = rgb("35566b")
GLASS_LIGHT = rgb("558999")
HEDGE = rgb("365b3d")
HEDGE_MID = rgb("527a49")
HEDGE_LIGHT = rgb("71936b")
SIGN = rgb("e5ac69")
BAND = rgb("e5ac69")

# The blank bands of the master, in plate pixels (left, top, right, bottom; right and bottom exclusive).
BAND_SMALL = (154, 249, 242, 263)
BAND_BIG = (152, 262, 487, 280)
LINE_SMALL = ("WELCOME TO", 157, 248)
LINE_BIG = ("UNIVERSITY OF INFORMATION TECHNOLOGY", 153, 262)
BIG_WIDTH = 333


def letter_masks() -> list[np.ndarray]:
    """The outer shapes of U, I and T as boolean masks, a superset of the reduced letters."""
    masks = []
    # U: two arms joined by a round bottom, with a round-bottomed notch.
    layer = Image.new("1", SIZE, 0)
    draw = ImageDraw.Draw(layer)
    draw.rounded_rectangle((235, 150, 297, 246), radius=29, fill=1)
    draw.rounded_rectangle((255, 150, 277, 229), radius=11, fill=0)
    draw.rectangle((0, 0, SIZE[0], 179), fill=0)
    masks.append(np.array(layer, dtype=bool))
    # I.
    layer = Image.new("1", SIZE, 0)
    ImageDraw.Draw(layer).rectangle((310, 180, 330, 246), fill=1)
    masks.append(np.array(layer, dtype=bool))
    # T: bar and stem. The stem is as wide as the I and sits under the middle of the bar; the grey column left of
    # it on the plate (x 357-370) is a flagpole, not part of the letter.
    layer = Image.new("1", SIZE, 0)
    draw = ImageDraw.Draw(layer)
    draw.rectangle((344, 180, 411, 200), fill=1)
    draw.rectangle((367, 180, 388, 246), fill=1)
    masks.append(np.array(layer, dtype=bool))
    return masks


def draw_letters(pixels: np.ndarray) -> None:
    for shape in letter_masks():
        outline = ndimage.binary_dilation(shape, iterations=1) & ~shape
        glass = ndimage.binary_erosion(shape, iterations=3)
        frame = shape & ~glass
        pixels[outline] = DEEP
        pixels[frame] = STEEL
        # Light from the upper left: the frame edge that faces up or left is lit, the one that faces down or right
        # is in shade.
        up = np.roll(shape, 1, axis=0)
        left = np.roll(shape, 1, axis=1)
        down = np.roll(shape, -1, axis=0)
        right = np.roll(shape, -1, axis=1)
        pixels[frame & (~up | ~left)] = STEEL_LIGHT
        pixels[frame & (~down | ~right)] = STEEL_SHADE
        pixels[glass] = GLASS
        # Glass fins: a dark line every six columns with a lit column beside it, and an inner shade line.
        columns = np.arange(SIZE[0])[None, :].repeat(SIZE[1], axis=0)
        pixels[glass & (columns % 6 == 0)] = INK
        pixels[glass & (columns % 6 == 1)] = GLASS_LIGHT
        inner_edge = glass & ~ndimage.binary_erosion(glass, iterations=1)
        pixels[inner_edge] = INK


RED = rgb("c46c56")
RED_SHADE = rgb("914b4b")
STAR = rgb("e5ac69")
# A white UIT flag on a windless day (owner's review, 2026-11-25). The hoist stays tied to the pole from top to
# bottom and the rest of the cloth falls: it gathers against the pole in a narrow drape, thin at the top tie, at most
# six pixels wide where the folds collect, and ends in a tip under the hoist, about one and a half hoists down. So
# the drape starts on the column next to the pole's lit side, with no gap, and no logo shows. W cloth, S fold,
# G the shaded edge away from the light.
LIMP_FLAG = (
    "WG....",
    "WSG...",
    "WWSG..",
    "WWSG..",
    "WSWSG.",
    "WSWSG.",
    "WSWWG.",
    "WWSWSG",
    "WWSWSG",
    "WWSWSG",
    "WWSWWG",
    "WWSWWG",
    "WWWSWG",
    "WSWSWG",
    "WSWSWG",
    "WSWWSG",
    "WSWWSG",
    "WWSWSG",
    "WWSWSG",
    "WWSWG.",
    "WWSWG.",
    "WSWWG.",
    "WSWSG.",
    "WSWSG.",
    "WSWG..",
    "WWSG..",
    "WWSG..",
    "WSWG..",
    "WSG...",
    "WSG...",
    "WSG...",
    "WG....",
    "WG....",
    "G.....",
)
# The two white flags: (the column next to the pole's lit side, the top tie). The poles are at x 274-275 and 364-365.
LIMP_FLAGS = ((276, 63), (366, 61))
# What the plate drew there, to take away first: (left, top, right, bottom; exclusive), the colours of the old cloth
# and the column whose rows show what is behind it.
OLD_WHITE = (rgb("eee5cf"), rgb("c7c7b3"), rgb("35566b"), rgb("3f3f55"))
OLD_FLAGS = (((276, 62, 300, 100), OLD_WHITE, 268), ((366, 60, 393, 100), OLD_WHITE, 359),
             ((317, 56, 349, 99), (RED, RED_SHADE, STAR, rgb("987051"), rgb("674c3b")), 311))
# The national flag flies open: red, 30 x 20 (2:3), with the five-pointed star in its middle.
NATIONAL_FLAG = (320, 59, 30, 20)
NATIONAL_DROOP = 3
STAR_SHAPE = (
    ".....Y.....",
    ".....Y.....",
    "....YYY....",
    "YYYYYYYYYYY",
    ".YYYYYYYYY.",
    "..YYYYYYY..",
    "...YYYYY...",
    "..YYYYYYY..",
    "..YYY.YYY..",
    ".YY.....YY.",
)
# The plate drew the fourth flagpole as a wide grey column beside the T's stem (left, top, right, bottom; right and
# bottom exclusive): it is filled from the background left of it and the pole is drawn again, two pixels wide.
POLE_BLOT = (356, 201, 367, 262)
POLE_X = 364


def stamp(pixels: np.ndarray, bitmap: tuple[str, ...], x: int, y: int, colours: dict[str, tuple[int, int, int]]) -> None:
    for row, line in enumerate(bitmap):
        for column, key in enumerate(line):
            if key in colours:
                pixels[y + row, x + column] = colours[key]


def draw_flags(pixels: np.ndarray) -> None:
    """Replaces the plate's three flags: the white ones hang limp, the national flag flies with a true star."""
    for (left, top, right, bottom), cloth, behind_x in OLD_FLAGS:
        for y in range(top, bottom):
            behind = pixels[y, behind_x].copy()
            for x in range(left, right):
                if tuple(pixels[y, x]) in cloth:
                    pixels[y, x] = behind
    for left, top in LIMP_FLAGS:
        stamp(pixels, LIMP_FLAG, left, top, {"W": STEEL_LIGHT, "S": STEEL, "G": STEEL_SHADE})
    left, top, width, height = NATIONAL_FLAG
    for column in range(width):
        drop = (column * NATIONAL_DROOP) // (width - 1)
        x = left + column
        pixels[top + drop:top + drop + height, x] = RED
        pixels[top + drop + height - 1, x] = RED_SHADE
    pixels[top + NATIONAL_DROOP:top + NATIONAL_DROOP + height, left + width - 1] = RED_SHADE
    star_x = left + (width - len(STAR_SHAPE[0])) // 2
    star_y = top + NATIONAL_DROOP // 2 + (height - len(STAR_SHAPE)) // 2
    stamp(pixels, STAR_SHAPE, star_x, star_y, {"Y": STAR})


def thin_pole(pixels: np.ndarray) -> None:
    left, top, right, bottom = POLE_BLOT
    for x in range(left, right):
        pixels[top:bottom, x] = pixels[top:bottom, 2 * left - 1 - x]
    pixels[top:bottom, POLE_X] = STEEL
    pixels[top:bottom, POLE_X + 1] = STEEL_SHADE


def load_font() -> tuple[dict[int, dict[str, int]], np.ndarray]:
    glyphs: dict[int, dict[str, int]] = {}
    page = ""
    for line in FONT.read_text(encoding="utf-8").splitlines():
        if line.startswith("page "):
            page = line.split('file="')[1].split('"')[0]
        if line.startswith("char "):
            fields = dict(part.split("=") for part in line.split()[1:])
            glyphs[int(fields["id"])] = {key: int(value) for key, value in fields.items()}
    sheet = np.array(Image.open(FONT.parent / page).convert("RGBA"))[:, :, 3] > 127
    return glyphs, sheet


def text_width(text: str, glyphs: dict[int, dict[str, int]], spacing: int) -> int:
    return sum(glyphs[ord(char)]["xadvance"] + spacing for char in text) - spacing


def draw_text(pixels: np.ndarray, text: str, x: int, y: int, spacing: int, glyphs, sheet: np.ndarray) -> int:
    """Sets `text` with its cell's top-left at (x, y): a one-pixel ink shadow below-right, then the face."""
    for colour, dx, dy in ((INK, 1, 1), (SIGN, 0, 0)):
        pen = x
        for char in text:
            glyph = glyphs[ord(char)]
            cell = sheet[glyph["y"]:glyph["y"] + glyph["height"], glyph["x"]:glyph["x"] + glyph["width"]]
            top = y + glyph["yoffset"] + dy
            left = pen + glyph["xoffset"] + dx
            target = pixels[top:top + cell.shape[0], left:left + cell.shape[1]]
            target[cell] = colour
            pen += glyph["xadvance"] + spacing
    return pen - spacing


def clear_bands(pixels: np.ndarray) -> None:
    """The blank bands become a low hedge: dark body, a lit broken top edge, a few mid clusters."""
    for left, top, right, bottom in (BAND_SMALL, BAND_BIG):
        region = pixels[top:bottom, left:right]
        band = np.all(region == BAND, axis=-1)
        region[band] = HEDGE
        for (row, column), is_band in np.ndenumerate(band):
            if not is_band:
                continue
            above_is_band = row > 0 and band[row - 1, column]
            key = (column * 7 + row * 13) % 11
            if not above_is_band:
                region[row, column] = HEDGE_LIGHT if key < 5 else HEDGE_MID
            elif key == 0 or (key == 1 and row % 3 == 0):
                region[row, column] = HEDGE_MID


def compose() -> Image.Image:
    plate = Image.open(PLATE).convert("RGB")
    if plate.size != SIZE:
        raise SystemExit(f"error: {PLATE} is {plate.size}, expected {SIZE}")
    pixels = np.array(plate)
    clear_bands(pixels)
    draw_flags(pixels)
    thin_pole(pixels)
    draw_letters(pixels)
    glyphs, sheet = load_font()
    text, x, y = LINE_BIG
    spacing = 0
    while text_width(text, glyphs, spacing + 1) <= BIG_WIDTH:
        spacing += 1
    width = text_width(text, glyphs, spacing)
    start = x + (BIG_WIDTH - width) // 2
    draw_text(pixels, text, start, y, spacing, glyphs, sheet)
    # The short line starts where the long one does, as on the real sign.
    text, _x, y = LINE_SMALL
    draw_text(pixels, text, start, y, spacing, glyphs, sheet)
    return Image.fromarray(pixels, "RGB")


def main() -> int:
    image = compose()
    if "--check" in sys.argv:
        same = OUT.exists() and np.array_equal(np.array(Image.open(OUT).convert("RGB")), np.array(image))
        print("candidate_v1.png: " + ("up to date" if same else "differs from compose.py"))
        return 0 if same else 1
    image.save(OUT)
    image.resize((SIZE[0] * 2, SIZE[1] * 2), Image.NEAREST).save(OUT_X2)
    colours = len(image.getcolors(1 << 16))
    print(f"wrote {OUT.relative_to(ROOT)} {image.size[0]}x{image.size[1]}, {colours} colours")
    return 0


if __name__ == "__main__":
    sys.exit(main())
