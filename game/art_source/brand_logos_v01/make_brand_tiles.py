"""Builds the logo tiles of PD-105 from the official brand files in game/references/brand/:

- Google (80x80): the "Sign in with Google" light square icon button (@4x), unchanged, on the UI's paper colour.
- Discord (80x80): the official white Discord symbol on a Blurple (#5865F2) rounded square, Discord's own app-icon
  form, on the paper colour, for the cards of Cài đặt › Liên kết.
- Discord small (48x48, transparent corners): the same mark for buttons and rows, shown at 16x16 logical pixels
  (sharp at the 2x and 3x window scales) beside the word "Discord".

Neither mark is redrawn or recoloured. Run from the repository root:
    .venv/bin/python game/art_source/brand_logos_v01/make_brand_tiles.py [--check]
"""

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
REFS = ROOT / "game" / "references" / "brand"
OUT = ROOT / "game" / "assets" / "ui" / "brand"
SIZE = 80
# Rendered at 4x and scaled down for smooth edges.
WORK = SIZE * 4
PAPER = (0xEE, 0xE5, 0xCF, 255)
BLURPLE = (0x58, 0x65, 0xF2, 255)
# The Google button's corner radius (3.5 of 40), used for the Discord tile too.
RADIUS = WORK * 3.5 / 40
SMALL_SIZE = 48
# The Discord symbol's width on its tile.
SYMBOL_WIDTH = 0.62


def google() -> Image.Image:
    tile = Image.new("RGBA", (WORK, WORK), PAPER)
    button = Image.open(REFS / "google_signin_light_square_4x.png").convert("RGBA").resize((WORK, WORK), Image.LANCZOS)
    tile.alpha_composite(button)
    return tile.resize((SIZE, SIZE), Image.LANCZOS).convert("RGB")


def _discord_tile(size: int, background: tuple) -> Image.Image:
    work = size * 4
    tile = Image.new("RGBA", (work, work), background)
    ImageDraw.Draw(tile).rounded_rectangle((0, 0, work - 1, work - 1), radius=work * 3.5 / 40, fill=BLURPLE)
    symbol = Image.open(REFS / "discord_symbol_white.png").convert("RGBA")
    width = round(work * SYMBOL_WIDTH)
    height = round(symbol.height * width / symbol.width)
    symbol = symbol.resize((width, height), Image.LANCZOS)
    tile.alpha_composite(symbol, ((work - width) // 2, (work - height) // 2))
    return tile.resize((size, size), Image.LANCZOS)


def discord() -> Image.Image:
    return _discord_tile(SIZE, PAPER).convert("RGB")


def discord_small() -> Image.Image:
    tile = _discord_tile(SMALL_SIZE, (0x58, 0x65, 0xF2, 0))
    # Runtime images keep binary alpha (validate_repo): the rounded corners are cut at half coverage.
    tile.putalpha(tile.getchannel("A").point(lambda a: 255 if a >= 128 else 0))
    return tile


TILES = {"ui_brand_google_v01.png": google, "ui_brand_discord_v01.png": discord,
        "ui_brand_discord_small_v01.png": discord_small}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if a tile on disk differs from a fresh build")
    args = parser.parse_args()
    stale = []
    for name, build in TILES.items():
        path = OUT / name
        image = build()
        if args.check:
            if not path.exists() or Image.open(path).convert(image.mode).tobytes() != image.tobytes():
                stale.append(name)
        else:
            OUT.mkdir(parents=True, exist_ok=True)
            image.save(path, optimize=True)
            print(f"wrote {path.relative_to(ROOT)}")
    if stale:
        print("stale: " + ", ".join(stale), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
