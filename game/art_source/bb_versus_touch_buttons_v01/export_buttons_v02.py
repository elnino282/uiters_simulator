"""Export the revised button sheet with room for live captions and a grey super state."""

from PIL import Image, ImageOps

from export_buttons import OUTPUT, button


def without_caption(image: Image.Image, reference: int, box: tuple[int, int, int, int]) -> Image.Image:
    """Restore the face behind the baked label using the colors beside it."""
    left, top, right, bottom = (round(value * image.width / reference) for value in box)
    for y in range(top, bottom):
        first = image.getpixel((left - 1, y))
        last = image.getpixel((right, y))
        for x in range(left, right):
            weight = (x - left + 1) / (right - left + 1)
            color = tuple(round(a * (1 - weight) + b * weight) for a, b in zip(first[:3], last[:3]))
            image.putpixel((x, y), (*color, image.getpixel((x, y))[3]))
    return image


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    arrow = button("arrow", (463, 463, 1585, 1585), 48)
    super_shot = without_caption(button("super", (365, 365, 1683, 1683), 46), 46, (12, 30, 34, 35))
    grey = ImageOps.colorize(ImageOps.grayscale(super_shot), "#24252a", "#cfceca").convert("RGBA")
    grey.putalpha(super_shot.getchannel("A"))
    # The order and sizes match the AtlasTexture regions in versus_touch_hud.tscn.
    images = (
        arrow.transpose(Image.Transpose.ROTATE_90),
        arrow.transpose(Image.Transpose.ROTATE_270),
        arrow,
        without_caption(button("steal", (341, 341, 1707, 1707), 74), 44, (11, 29, 33, 37)),
        without_caption(button("dash", (128, 128, 1920, 1920), 44), 44, (13, 30, 31, 37)),
        without_caption(button("throw", (256, 256, 1792, 1792), 74), 74, (25, 52, 50, 62)),
        without_caption(button("stance", (510, 510, 1538, 1538), 50), 46, (15, 30, 33, 38)),
        super_shot,
        without_caption(button("fake", (256, 256, 1792, 1792), 50), 46, (11, 32, 35, 38)),
        grey,
    )
    atlas = Image.new("RGBA", (sum(image.width for image in images), max(image.height for image in images)))
    x = 0
    for image in images:
        atlas.paste(image, (x, 0))
        x += image.width
    atlas.save(OUTPUT / "versus_touch_buttons_v02.png", optimize=True)


if __name__ == "__main__":
    main()
