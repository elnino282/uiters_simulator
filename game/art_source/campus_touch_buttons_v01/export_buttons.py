"""Prepare the supplied campus controls for the 640x360 HUD."""

from pathlib import Path

from PIL import Image, ImageDraw


SOURCE = Path(__file__).resolve().parent / "source"
OUT = Path(__file__).resolve().parents[2] / "assets/ui/touch/campus_touch_buttons_v01.png"


def load(name: str) -> Image.Image:
    with Image.open(SOURCE / f"{name}.webp") as image:
        return image.convert("RGBA")


def fit(image: Image.Image, size: int, round_button: bool = False) -> Image.Image:
    image = image.resize((size, size), Image.Resampling.NEAREST)
    alpha = image.getchannel("A").point(lambda value: 255 if value >= 128 else 0)
    if round_button:
        for y in range(size):
            for x in range(size):
                if (x + 0.5 - size / 2) ** 2 + (y + 0.5 - size / 2) ** 2 > (size * 0.515) ** 2:
                    alpha.putpixel((x, y), 0)
    image.putalpha(alpha)
    return image


def clear_strip(image: Image.Image, box: tuple[int, int, int, int]) -> None:
    left, top, right, bottom = box
    for y in range(top, bottom):
        start, end = image.getpixel((left - 1, y)), image.getpixel((right, y))
        for x in range(left, right):
            t = (x - left + 1) / (right - left + 1)
            image.putpixel((x, y), tuple(round(a + (b - a) * t) for a, b in zip(start, end)))


def interact() -> Image.Image:
    image = load("interact").resize((512, 512), Image.Resampling.NEAREST)
    # Trace the hand where its outline touches the chat bubble in the supplied sprite.
    hand = [(237, 165), (249, 165), (263, 183), (278, 188), (291, 182), (316, 185),
            (335, 195), (353, 219), (354, 275), (339, 282), (322, 294), (306, 301),
            (284, 301), (273, 290), (260, 287), (246, 277), (227, 261), (224, 249),
            (234, 239), (247, 238), (257, 241), (245, 216), (232, 194), (229, 181)]
    mask = Image.new("L", image.size)
    ImageDraw.Draw(mask).polygon(hand, fill=255)
    icon = image.copy()
    icon.putalpha(mask)
    icon = icon.crop(mask.getbbox())
    icon = icon.resize((168, 176), Image.Resampling.NEAREST)
    clear_strip(image, (149, 108, 372, 305))
    clear_strip(image, (90, 327, 424, 407))
    image.alpha_composite(icon, (172, 118))
    return image


def main() -> None:
    base = load("base").resize((512, 512), Image.Resampling.NEAREST)
    ImageDraw.Draw(base).ellipse((123, 123, 389, 389), fill=base.getpixel((256, 119)))
    images = (
        fit(load("menu").crop((192, 192, 1856, 1856)), 50),
        fit(base, 76, round_button=True),
        fit(load("knob").crop((320, 320, 1728, 1728)), 32, round_button=True),
        fit(interact(), 64, round_button=True),
    )
    atlas = Image.new("RGBA", (222, 76))
    x = 0
    for image in images:
        atlas.paste(image, (x, 0))
        x += image.width
    OUT.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT, optimize=True)


if __name__ == "__main__":
    main()
