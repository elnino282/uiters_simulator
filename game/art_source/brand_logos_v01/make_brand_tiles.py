"""Builds the two 80x80 logo tiles of Cài đặt › Liên kết (PD-105) from the official brand files in
game/references/brand/, set on the UI's paper colour so the tiles are fully opaque:

- Google: the "Sign in with Google" light square icon button (@4x), unchanged, scaled to 80x80.
- Discord: the official white Discord symbol on a Blurple (#5865F2) rounded square, Discord's own app-icon form.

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
# The Discord symbol's width on its tile.
SYMBOL_WIDTH = 0.62


def google() -> Image.Image:
    tile = Image.new("RGBA", (WORK, WORK), PAPER)
    button = Image.open(REFS / "google_signin_light_square_4x.png").convert("RGBA").resize((WORK, WORK), Image.LANCZOS)
    tile.alpha_composite(button)
    return tile.resize((SIZE, SIZE), Image.LANCZOS).convert("RGB")


def discord() -> Image.Image:
    tile = Image.new("RGBA", (WORK, WORK), PAPER)
    ImageDraw.Draw(tile).rounded_rectangle((0, 0, WORK - 1, WORK - 1), radius=RADIUS, fill=BLURPLE)
    symbol = Image.open(REFS / "discord_symbol_white.png").convert("RGBA")
    width = round(WORK * SYMBOL_WIDTH)
    height = round(symbol.height * width / symbol.width)
    symbol = symbol.resize((width, height), Image.LANCZOS)
    tile.alpha_composite(symbol, ((WORK - width) // 2, (WORK - height) // 2))
    return tile.resize((SIZE, SIZE), Image.LANCZOS).convert("RGB")


TILES = {"ui_brand_google_v01.png": google, "ui_brand_discord_v01.png": discord}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if a tile on disk differs from a fresh build")
    args = parser.parse_args()
    stale = []
    for name, build in TILES.items():
        path = OUT / name
        image = build()
        if args.check:
            if not path.exists() or Image.open(path).convert("RGB").tobytes() != image.tobytes():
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
