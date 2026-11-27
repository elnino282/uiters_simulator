"""Pixel finish of the Đậu Đậu ID portrait: area-downscale the approved take to 88x88 and reduce it to one
24-colour palette without dither (maximum-coverage quantiser, which keeps the small green and amber areas). Run from the repository root:
    .venv/bin/python game/art_source/ui_portrait_dau_dau_v01/make_portrait.py
"""
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
SOURCE = HERE / "source_take1.png"
OUT = Path("game/assets/ui/login/ui_portrait_dau_dau_v01.png")
SIZE = 88
COLOURS = 24


def main() -> None:
    image = Image.open(SOURCE).convert("RGB")
    small = image.resize((SIZE, SIZE), Image.Resampling.BOX)
    reduced = small.quantize(colors=COLOURS, method=Image.Quantize.MAXCOVERAGE, dither=Image.Dither.NONE).convert("RGB")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    reduced.save(OUT)
    reduced.resize((SIZE * 6, SIZE * 6), Image.Resampling.NEAREST).save(HERE / "preview_6x.png")
    print(OUT, reduced.size, len(set(reduced.getdata())), "colours")


if __name__ == "__main__":
    main()
