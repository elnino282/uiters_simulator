"""The UIT logo as pixel art for the boot splash (ui_logo_uit_pixel_v01).

Reduces the owner's logo file (blue on a checkerboard that is part of the picture) to a small one-colour mark by
area coverage, then sets it on the UI's paper badge: ink line, wood frame, paper. Nothing of the logo's shape is
invented; the reduction only decides which pixels are on.

Run from the repository root:
    .venv/bin/python game/art_source/ui_logo_uit_pixel_v01/make_logo.py
Writes candidate_v1.png (the badge) and candidate_v1_x4.png beside this file. `--check` compares instead.
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
SOURCE = ROOT / "game" / "references" / "opening" / "logo-uit-logo-truong-dai-hoc-cong-nghe-thong-tin-2.webp"
OUT = HERE / "candidate_v1.png"
OUT_X4 = HERE / "candidate_v1_x4.png"
# The same mark without the badge's frame, on paper: the boot splash shows it inside its own wood panel.
OUT_MARK = HERE / "mark_v1.png"
# The mark on white, for the boot splash and the loading page since the owner chose a white ground (2026-11-25).
OUT_MARK_WHITE = HERE / "mark_v2.png"
WHITE = (255, 255, 255)

BADGE = 112
MARK = 88
# A pixel is on when the logo covers at least this share of it; thin lines need less than half.
COVERAGE = 0.38
INK = (0x22, 0x20, 0x34)
WOOD = (0x67, 0x4C, 0x3B)
PAPER = (0xEE, 0xE5, 0xCF)
UIT_BLUE = (0x09, 0x54, 0xD3)
UIT_NAVY = (0x0F, 0x2C, 0x96)
# The word under the mark, drawn by hand: at this size the reduction clipped the corners of the I and made the U's
# arms unequal (owner's review, 2026-11-25). Same place and height as the reduced word; strokes four pixels wide.
WORD = (
    "####...####.####.##########",
    "####...####.####.##########",
    "####...####.####.##########",
    "####...####.####....####...",
    "####...####.####....####...",
    "####...####.####....####...",
    "####...####.####....####...",
    "###########.####....####...",
    ".#########..####....####...",
    "..#######...####....####...",
)
# Where the word goes in the mark (left, top), and the rows of the reduced word it replaces.
WORD_AT = (30, 78)
WORD_ROWS = (76, 90)


def mark() -> np.ndarray:
    """The logo as a MARK x MARK array of coverage, 0..1."""
    source = np.array(Image.open(SOURCE).convert("RGB")).astype(np.int32)
    red, green, blue = source[:, :, 0], source[:, :, 1], source[:, :, 2]
    alpha = np.clip((blue - np.maximum(red, green)) * 4, 0, 255).astype(np.uint8)
    rows = np.nonzero(alpha.max(axis=1) > 127)[0]
    columns = np.nonzero(alpha.max(axis=0) > 127)[0]
    cut = Image.fromarray(alpha[rows[0]:rows[-1] + 1, columns[0]:columns[-1] + 1], "L")
    scale = MARK / max(cut.size)
    size = (max(1, round(cut.size[0] * scale)), max(1, round(cut.size[1] * scale)))
    small = np.array(cut.resize(size, Image.BOX)).astype(np.float32) / 255.0
    canvas = np.zeros((MARK, MARK), dtype=np.float32)
    top = (MARK - size[1]) // 2
    left = (MARK - size[0]) // 2
    canvas[top:top + size[1], left:left + size[0]] = small
    return canvas


def mark_only() -> Image.Image:
    offset = (BADGE - MARK) // 2
    return badge().crop((offset, offset, offset + MARK, offset + MARK))


def mark_on_white() -> Image.Image:
    pixels = np.array(mark_only())
    pixels[np.all(pixels == PAPER, axis=-1)] = WHITE
    return Image.fromarray(pixels, "RGB")


def badge() -> Image.Image:
    pixels = np.empty((BADGE, BADGE, 3), dtype=np.uint8)
    pixels[:, :] = INK
    pixels[1:-1, 1:-1] = WOOD
    pixels[4:-4, 4:-4] = PAPER
    on = mark() >= COVERAGE
    on[WORD_ROWS[0]:WORD_ROWS[1], :] = False
    for row, line in enumerate(WORD):
        for column, key in enumerate(line):
            on[WORD_AT[1] + row, WORD_AT[0] + column] = key == "#"
    offset = (BADGE - MARK) // 2
    area = pixels[offset:offset + MARK, offset:offset + MARK]
    area[on] = UIT_BLUE
    # Light from the upper left: a pixel of the mark with nothing below or right of it takes the dark blue.
    below = np.roll(on, -1, axis=0)
    right = np.roll(on, -1, axis=1)
    below[-1, :] = False
    right[:, -1] = False
    area[on & ~below & ~right] = UIT_NAVY
    return Image.fromarray(pixels, "RGB")


def main() -> int:
    image = badge()
    if "--check" in sys.argv:
        same = OUT.exists() and np.array_equal(np.array(Image.open(OUT).convert("RGB")), np.array(image)) \
            and OUT_MARK.exists() and np.array_equal(np.array(Image.open(OUT_MARK).convert("RGB")), np.array(mark_only())) \
            and OUT_MARK_WHITE.exists() and np.array_equal(np.array(Image.open(OUT_MARK_WHITE).convert("RGB")), np.array(mark_on_white()))
        print("candidate_v1.png: " + ("up to date" if same else "differs from make_logo.py"))
        return 0 if same else 1
    image.save(OUT)
    mark_only().save(OUT_MARK)
    mark_on_white().save(OUT_MARK_WHITE)
    image.resize((BADGE * 4, BADGE * 4), Image.NEAREST).save(OUT_X4)
    print(f"wrote {OUT.relative_to(ROOT)} {BADGE}x{BADGE}, {len(image.getcolors())} colours")
    return 0


if __name__ == "__main__":
    sys.exit(main())
