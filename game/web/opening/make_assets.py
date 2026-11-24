"""Builds the two small pictures of the Web loading screen (game/web/shell.html) from their sources.

- wordmark.png: UITERS in Uiters Pixel Bold at 1x, paper letters with an ink shadow; the page scales it up.
- uit_logo.png: the owner's UIT logo file, whose checkerboard background is part of the picture, with the blue
  kept and everything else made transparent. The shape is not redrawn.

hero.webp beside this file is the owner's photo of the Sân cờ (the copy given on 2026-11-24, free to use by the
owner's word). The page also shows the title's key art, which the deploy copies from
game/assets/ui/title/ui_title_flag_yard_v01.png as opening/title.png.

Run from the repository root:  .venv/bin/python game/web/opening/make_assets.py
"""

from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
FONT = ROOT / "game" / "assets" / "ui" / "font" / "uiters_pixel_bold.fnt"
LOGO_SOURCE = ROOT / "game" / "references" / "opening" / "logo-uit-logo-truong-dai-hoc-cong-nghe-thong-tin-2.webp"
PAPER = (0xEE, 0xE5, 0xCF, 255)
INK = (0x22, 0x20, 0x34, 255)
LOGO_SIZE = 256
ICON = ROOT / "game" / "assets" / "ui" / "icon" / "app_icon_uit_v01.png"


def wordmark(text: str = "UITERS", spacing: int = 2) -> Image.Image:
    glyphs = {}
    page = ""
    for line in FONT.read_text(encoding="utf-8").splitlines():
        if line.startswith("page "):
            page = line.split('file="')[1].split('"')[0]
        if line.startswith("char "):
            fields = dict(part.split("=") for part in line.split()[1:])
            glyphs[int(fields["id"])] = {key: int(value) for key, value in fields.items()}
    sheet = np.array(Image.open(FONT.parent / page).convert("RGBA"))[:, :, 3] > 127
    width = sum(glyphs[ord(c)]["xadvance"] + spacing for c in text) - spacing + 1
    pixels = np.zeros((17, width, 4), dtype=np.uint8)
    for colour, shift in ((INK, 1), (PAPER, 0)):
        pen = 0
        for char in text:
            glyph = glyphs[ord(char)]
            cell = sheet[glyph["y"]:glyph["y"] + glyph["height"], glyph["x"]:glyph["x"] + glyph["width"]]
            top = glyph["yoffset"] + shift
            left = pen + glyph["xoffset"] + shift
            pixels[top:top + cell.shape[0], left:left + cell.shape[1]][cell] = colour
            pen += glyph["xadvance"] + spacing
    rows = np.nonzero(pixels[:, :, 3].any(axis=1))[0]
    return Image.fromarray(pixels[rows[0]:rows[-1] + 1], "RGBA")


def logo() -> Image.Image:
    source = np.array(Image.open(LOGO_SOURCE).convert("RGB")).astype(np.int32)
    red, green, blue = source[:, :, 0], source[:, :, 1], source[:, :, 2]
    # The checkerboard is white and light grey (equal channels); the logo is one blue.
    alpha = np.clip((blue - np.maximum(red, green)) * 4, 0, 255).astype(np.uint8)
    rgba = np.dstack([source.astype(np.uint8), alpha])
    return Image.fromarray(rgba, "RGBA").resize((LOGO_SIZE, LOGO_SIZE), Image.LANCZOS)


def app_icon() -> Image.Image:
    """The game's icon (window, taskbar, browser tab): the logo on the UI's paper colour with an ink border."""
    size, border, margin = 256, 8, 22
    icon = Image.new("RGBA", (size, size), INK)
    icon.paste(Image.new("RGBA", (size - 2 * border, size - 2 * border), PAPER), (border, border))
    mark = logo().resize((size - 2 * margin, size - 2 * margin), Image.LANCZOS)
    icon.alpha_composite(mark, (margin, margin))
    return icon.convert("RGB")


if __name__ == "__main__":
    wordmark().save(HERE / "wordmark.png")
    logo().save(HERE / "uit_logo.png", optimize=True)
    ICON.parent.mkdir(parents=True, exist_ok=True)
    app_icon().save(ICON, optimize=True)
    print(f"wrote {ICON.relative_to(ROOT)}")
    for name in ("wordmark.png", "uit_logo.png"):
        image = Image.open(HERE / name)
        print(f"wrote game/web/opening/{name} {image.size[0]}x{image.size[1]}, {(HERE / name).stat().st_size} bytes")
