"""Export the supplied sports button art at the size of the touch targets."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageOps


SOURCE = Path(__file__).resolve().parent / "source"
OUTPUT = Path(__file__).resolve().parents[2] / "assets/ui/touch/sports_touch_buttons_v01.png"


def button(name: str, size: int, caption: tuple[int, int, int, int]) -> Image.Image:
    with Image.open(SOURCE / f"{name}.webp") as source:
        image = source.convert("RGBA")
    alpha = image.getchannel("A").point(lambda value: 255 if value >= 128 else 0)
    # Keep the connected button face and discard isolated specks outside its rim.
    ImageDraw.floodfill(alpha, (image.width // 2, image.height // 2), 128)
    image.putalpha(alpha.point(lambda value: 255 if value == 128 else 0))
    image = image.crop(image.getbbox()).resize((size, size), Image.Resampling.NEAREST)
    left, top, right, bottom = caption
    for y in range(top, bottom):
        start = image.getpixel((left - 1, y))
        end = image.getpixel((right, y))
        for x in range(left, right):
            weight = (x - left + 1) / (right - left + 1)
            color = tuple(round(a * (1 - weight) + b * weight) for a, b in zip(start[:3], end[:3]))
            image.putpixel((x, y), (*color, image.getpixel((x, y))[3]))
    return image


def main() -> None:
    swing = button("swing", 74, (22, 51, 52, 63))
    kick = button("kick", 74, (27, 49, 47, 60))
    super_shot = button("super", 62, (12, 38, 51, 51))

    # Place the ball from the Sút art in the foreground of the supplied flame.
    ball = kick.crop((21, 15, 53, 47)).resize((23, 23), Image.Resampling.NEAREST)
    mask = Image.new("L", ball.size)
    ImageDraw.Draw(mask).ellipse((0, 0, 22, 22), fill=255)
    ball.putalpha(mask)
    super_shot.alpha_composite(ball, (17, 15))
    grey = ImageOps.colorize(ImageOps.grayscale(super_shot), "#24252a", "#cfceca").convert("RGBA")
    grey.putalpha(super_shot.getchannel("A"))

    # Atlas slots match the two minigame HUD scenes.
    atlas = Image.new("RGBA", (272, 74))
    for image, x in ((swing, 0), (kick, 74), (super_shot, 148), (grey, 210)):
        atlas.paste(image, (x, 0))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(OUTPUT, optimize=True)


if __name__ == "__main__":
    main()
