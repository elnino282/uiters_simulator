"""Builds the game's icon (window, taskbar, browser tab) from the owner's UIT logo file, whose checkerboard background is
part of the picture: the blue is kept and everything else made transparent, then set on the UI's paper colour with an
ink border. The shape is not redrawn.

The Web loading screen (game/web/shell.html) needs one picture, opening/logo.png beside index.html: the deploy copies
it from game/assets/ui/boot/ui_logo_uit_mark_v01.png.

Run from the repository root:  .venv/bin/python game/web/opening/make_assets.py
"""

from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
LOGO_SOURCE = ROOT / "game" / "references" / "opening" / "logo-uit-logo-truong-dai-hoc-cong-nghe-thong-tin-2.webp"
PAPER = (0xEE, 0xE5, 0xCF, 255)
INK = (0x22, 0x20, 0x34, 255)
LOGO_SIZE = 256
ICON = ROOT / "game" / "assets" / "ui" / "icon" / "app_icon_uit_v01.png"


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
    ICON.parent.mkdir(parents=True, exist_ok=True)
    app_icon().save(ICON, optimize=True)
    print(f"wrote {ICON.relative_to(ROOT)}")
