"""Chapter 1 gate guard (display only): turn the approved Agent Sprite Forge stills into 16x24 frames.

Step 1 (`reduce`): key the magenta, crop to the figure and majority-vote downscale each view to 22 px tall on a
small character palette (raw/). Step 2 (palette): `palette_tool.py apply` checks raw/ against upl_core_v1, including
its UIT brand ramp (pal/; a no-op when step 1 is on palette).
Step 3 (`sheet`): bottom-centre each view in a 16x24 cell, add the 1 px #222034 outline and write a 64x96 sheet
in the player's layout (rows down, up, left, right; 4 columns, all the idle pose: these NPCs stand still).
Right is the left view mirrored. Run from the repository root with .venv/bin/python.
"""
import sys
from pathlib import Path
from PIL import Image, ImageChops

HERE = Path(__file__).parent
VIEWS = {"down": "{w}_master/master.png", "left": "{w}_left/takes/take-01/generated.png",
         "up": "{w}_back/takes/take-01/generated.png"}
INK = (0x22, 0x20, 0x34, 255)
BODY_HEIGHT = 22


def key(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if r > 180 and b > 180 and g < 110:
                px[x, y] = (0, 0, 0, 0)
    return im


def area_down(im: Image.Image, height: int) -> Image.Image:
    im = im.crop(im.getchannel("A").point(lambda a: 255 if a > 128 else 0).getbbox())
    width = max(1, round(im.width * height / im.height))
    r, g, b, a = im.split()
    pre = Image.merge("RGBA", (ImageChops.multiply(r, a), ImageChops.multiply(g, a), ImageChops.multiply(b, a), a))
    small = pre.resize((width, height), Image.Resampling.BOX)
    out = Image.new("RGBA", small.size)
    sp, op = small.load(), out.load()
    for y in range(small.height):
        for x in range(small.width):
            R, G, B, A = sp[x, y]
            op[x, y] = (0, 0, 0, 0) if A < 110 else (min(255, R * 255 // A), min(255, G * 255 // A), min(255, B * 255 // A), 255)
    return out


## One small palette per character (subset of upl_core_v1, including the UIT brand ramp), so the reduction can only
## pick colours that belong to the figure: ink, hair, skin, white shirt, UIT blue, navy trousers.
CHARACTER_PALETTE = ["222034", "3f3f55", "696a6a", "9b9c91", "f1c9a0", "d7a17d", "8bbbc1", "558999", "35566b", "e5ac69", "eee5cf"]


def _rgb(hexcode: str) -> tuple:
    return tuple(int(hexcode[i:i + 2], 16) for i in (0, 2, 4))


def _nearest(c: tuple, palette: list) -> tuple:
    return min(palette, key=lambda p: (p[0] - c[0]) ** 2 * 3 + (p[1] - c[1]) ** 2 * 4 + (p[2] - c[2]) ** 2 * 2)


def mode_down(im: Image.Image, height: int) -> Image.Image:
    """Majority-vote downscale: every source pixel is snapped to the character palette first, then each target
    pixel takes the most common colour of its block (transparent wins below half coverage). Keeps hard edges."""
    from collections import Counter
    palette = [_rgb(h) for h in CHARACTER_PALETTE]
    im = im.crop(im.getchannel("A").point(lambda a: 255 if a > 128 else 0).getbbox())
    width = max(1, round(im.width * height / im.height))
    src = im.load()
    out = Image.new("RGBA", (width, height))
    op = out.load()
    for ty in range(height):
        for tx in range(width):
            x0, x1 = int(tx * im.width / width), max(int((tx + 1) * im.width / width), int(tx * im.width / width) + 1)
            y0, y1 = int(ty * im.height / height), max(int((ty + 1) * im.height / height), int(ty * im.height / height) + 1)
            votes, total, opaque = Counter(), 0, 0
            for y in range(y0, y1):
                for x in range(x0, x1):
                    total += 1
                    r, g, b, a = src[x, y]
                    if a > 128:
                        opaque += 1
                        votes[_nearest((r, g, b), palette)] += 1
            op[tx, ty] = (0, 0, 0, 0) if opaque * 2 < total else (*votes.most_common(1)[0][0], 255)
    return out


def outline(cell: Image.Image) -> Image.Image:
    out = cell.copy()
    src, dst = cell.load(), out.load()
    for y in range(cell.height):
        for x in range(cell.width):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < cell.width and 0 <= ny < cell.height and src[nx, ny][3]:
                    dst[x, y] = INK
                    break
    return out


def reduce(who: str) -> None:
    raw = HERE / "frames" / who / "raw"
    raw.mkdir(parents=True, exist_ok=True)
    for view, pattern in VIEWS.items():
        mode_down(key(Image.open(HERE / pattern.format(w=who))), BODY_HEIGHT).save(raw / f"{view}.png")


def sheet(who: str, out_png: str) -> None:
    pal = HERE / "frames" / who / "pal"
    cells = {}
    for view in VIEWS:
        body = Image.open(pal / f"{view}.png").convert("RGBA")
        cell = Image.new("RGBA", (16, 24))
        cell.paste(body, ((16 - body.width) // 2, 23 - body.height), body)
        cells[view] = outline(cell)
    cells["right"] = cells["left"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    out = Image.new("RGBA", (64, 96))
    for row, view in enumerate(["down", "up", "left", "right"]):
        for col in range(4):
            out.paste(cells[view], (col * 16, row * 24))
    out.save(out_png)


if __name__ == "__main__":
    {"reduce": lambda: reduce(sys.argv[2]), "sheet": lambda: sheet(sys.argv[2], sys.argv[3])}[sys.argv[1]]()
