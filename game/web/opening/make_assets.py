"""Builds the game's icons from the owner's UIT logo file.

The emblem is kept on white for the project icon and centered within the Android adaptive launcher mask.

Run from the repository root:
    .venv/bin/python game/web/opening/make_assets.py
    .venv/bin/python game/web/opening/make_assets.py --android
    .venv/bin/python game/web/opening/make_assets.py --web
"""

import argparse
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
LOGO_SOURCE = ROOT / "game" / "references" / "opening" / "logo-uit-logo-truong-dai-hoc-cong-nghe-thong-tin-2.webp"
PAPER = (0xEE, 0xE5, 0xCF, 255)
INK = (0x22, 0x20, 0x34, 255)
LOGO_SIZE = 256
ICON = ROOT / "game" / "assets" / "ui" / "icon" / "app_icon_uit_v02.png"
ANDROID_FOREGROUND = ICON.with_name("app_icon_uit_android_foreground_v01.png")
ANDROID_BACKGROUND = ICON.with_name("app_icon_uit_android_background_v01.png")
ADAPTIVE_SIZE = 432
# The whole emblem fits inside the 264 px circular safe zone, even at its corners.
ADAPTIVE_MARK_WIDTH = 204
WEB_ICON_192 = ICON.with_name("app_icon_uit_web_192_v01.png")
WEB_ICON_512 = ICON.with_name("app_icon_uit_web_512_v01.png")
WEB_ICON_MASKABLE = ICON.with_name("app_icon_uit_web_maskable_512_v01.png")
WEB_SIZE = 512
# A maskable icon is safe inside a circle 80 % of its side (410 px): at this width the emblem's corners are inside it.
WEB_MASKABLE_MARK_WIDTH = 300
# The emblem (orbit and lotus) in the logo file, without the word UIT under it: rows and columns measured on the file.
EMBLEM_BOX = (61, 44, 657, 525)
WHITE = (255, 255, 255, 255)


def logo() -> Image.Image:
    source = np.array(Image.open(LOGO_SOURCE).convert("RGB")).astype(np.int32)
    red, green, blue = source[:, :, 0], source[:, :, 1], source[:, :, 2]
    # The checkerboard is white and light grey (equal channels); the logo is one blue.
    alpha = np.clip((blue - np.maximum(red, green)) * 4, 0, 255).astype(np.uint8)
    rgba = np.dstack([source.astype(np.uint8), alpha])
    return Image.fromarray(rgba, "RGBA").resize((LOGO_SIZE, LOGO_SIZE), Image.LANCZOS)


def emblem() -> Image.Image:
    """The emblem alone, blue on transparent, at the logo file's own size."""
    source = np.array(Image.open(LOGO_SOURCE).convert("RGB")).astype(np.int32)
    red, green, blue = source[:, :, 0], source[:, :, 1], source[:, :, 2]
    alpha = np.clip((blue - np.maximum(red, green)) * 4, 0, 255).astype(np.uint8)
    rgba = np.dstack([source.astype(np.uint8), alpha])
    return Image.fromarray(rgba, "RGBA").crop(EMBLEM_BOX)


def app_icon(size: int = 256, margin: int = 20) -> Image.Image:
    """The game's icon (window, taskbar, browser tab): the school's emblem alone on white, no frame and no word
    (owner, 2026-11-25; v01 was the whole logo on the UI's paper colour with an ink border)."""
    mark = emblem()
    scale = (size - 2 * margin) / max(mark.size)
    mark = mark.resize((round(mark.size[0] * scale), round(mark.size[1] * scale)), Image.LANCZOS)
    icon = Image.new("RGBA", (size, size), WHITE)
    icon.alpha_composite(mark, ((size - mark.size[0]) // 2, (size - mark.size[1]) // 2))
    return icon.convert("RGB")


def adaptive_icons() -> tuple[Image.Image, Image.Image]:
    mark = emblem()
    mark = mark.crop(mark.getchannel("A").getbbox())
    height = round(mark.height * ADAPTIVE_MARK_WIDTH / mark.width)
    mark = mark.resize((ADAPTIVE_MARK_WIDTH, height), Image.LANCZOS)
    # Keep smooth edge colors on the white background with binary alpha for the asset pipeline.
    alpha = mark.getchannel("A").point(lambda value: 255 if value >= 16 else 0)
    flattened = Image.new("RGBA", mark.size, WHITE)
    flattened.alpha_composite(mark)
    flattened.putalpha(alpha)

    foreground = Image.new("RGBA", (ADAPTIVE_SIZE, ADAPTIVE_SIZE))
    x = (ADAPTIVE_SIZE - flattened.width) // 2
    y = (ADAPTIVE_SIZE - flattened.height) // 2
    foreground.paste(flattened, (x, y))
    background = Image.new("RGB", foreground.size, WHITE[:3])
    return foreground, background


def web_icons() -> list[tuple[Path, Image.Image]]:
    """The icons web/manifest.webmanifest names (a phone's home screen): the app icon at 192 and 512, and a
    512 whose emblem stays inside the middle circle a launcher may cut the icon to (a "maskable" icon)."""
    maskable = Image.new("RGBA", (WEB_SIZE, WEB_SIZE), WHITE)
    mark = emblem()
    mark = mark.crop(mark.getchannel("A").getbbox())
    mark = mark.resize((WEB_MASKABLE_MARK_WIDTH, round(mark.height * WEB_MASKABLE_MARK_WIDTH / mark.width)), Image.LANCZOS)
    maskable.alpha_composite(mark, ((WEB_SIZE - mark.width) // 2, (WEB_SIZE - mark.height) // 2))
    return [
        (WEB_ICON_192, app_icon(192, 15)),
        (WEB_ICON_512, app_icon(WEB_SIZE, 40)),
        (WEB_ICON_MASKABLE, maskable.convert("RGB")),
    ]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--android", action="store_true", help="build the Android launcher layers")
    parser.add_argument("--web", action="store_true", help="build the icons of the Web app manifest")
    args = parser.parse_args()
    ICON.parent.mkdir(parents=True, exist_ok=True)
    if args.web:
        outputs = web_icons()
    else:
        outputs = zip((ANDROID_FOREGROUND, ANDROID_BACKGROUND), adaptive_icons()) if args.android else [(ICON, app_icon())]
    for path, image in outputs:
        image.save(path, optimize=True)
        print(f"wrote {path.relative_to(ROOT)}")
