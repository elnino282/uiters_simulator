"""Crop the owner-supplied buttons to their pixel-sized HUD textures."""

from pathlib import Path

from PIL import Image


SOURCE = Path(__file__).resolve().parent / "source"
OUTPUT = Path(__file__).resolve().parents[2] / "assets/ui/basketball"


def button(name: str, bounds: tuple[int, int, int, int], size: int) -> Image.Image:
    with Image.open(SOURCE / f"{name}.webp") as source:
        image = source.convert("RGBA").crop(bounds)
    image = image.resize((size, size), Image.Resampling.NEAREST)
    image.putalpha(image.getchannel("A").point(lambda value: 255 if value >= 128 else 0))
    return image


def jump_button(arrow_button: Image.Image) -> Image.Image:
    """Move a smaller copy of the arrow up to leave room for the live Nhảy label."""
    face = arrow_button.copy()
    glyph = Image.new("RGBA", (30, 34))
    for y in range(7, 41):
        for x in range(9, 39):
            color = face.getpixel((x, y))
            if color[0] < 130 and color[1] < 90 and color[3] != 0:
                glyph.putpixel((x - 9, y - 7), color)
                edge = 8 if x < 24 else 39
                face.putpixel((x, y), face.getpixel((edge, y)))
    glyph = glyph.crop(glyph.getbbox())
    glyph.thumbnail((17, 20), Image.Resampling.NEAREST)
    face.alpha_composite(glyph, ((face.width - glyph.width) // 2, 8))
    return face


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    arrow = button("arrow", (463, 463, 1585, 1585), 48)
    # Keep these slots in the same order as the AtlasTexture regions in versus_touch_hud.tscn.
    images = (
        arrow.transpose(Image.Transpose.ROTATE_90),
        arrow.transpose(Image.Transpose.ROTATE_270),
        jump_button(arrow),
        button("steal", (341, 341, 1707, 1707), 44),
        button("dash", (128, 128, 1920, 1920), 44),
        button("throw", (256, 256, 1792, 1792), 74),
        button("stance", (510, 510, 1538, 1538), 46),
        button("super", (365, 365, 1683, 1683), 46),
        button("fake", (256, 256, 1792, 1792), 46),
    )
    atlas = Image.new("RGBA", (sum(i.width for i in images), max(i.height for i in images)))
    x = 0
    for image in images:
        atlas.paste(image, (x, 0))
        x += image.width
    atlas.save(OUTPUT / "versus_touch_buttons_v01.png", optimize=True)


if __name__ == "__main__":
    main()
