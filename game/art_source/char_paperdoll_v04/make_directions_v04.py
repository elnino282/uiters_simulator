#!/usr/bin/env python3
"""Draws the three sample directions of char_paperdoll_v04 and compares them with char_paperdoll_v03 on the campus.

Samples for the owner's choice only: the game loads nothing from here and `game/assets` is not touched. Each direction is one
data file (direction_a.py, direction_b.py, direction_c.py) drawn by the same engine (forms.py, figure.py) in the game's cell:
24x32 px, the first nine columns of the paperdoll sheet (idle0, idle1, blink, walk0..5) and its four rows.

	python game/art_source/char_paperdoll_v04/make_directions_v04.py            # checks, then writes review/
	python game/art_source/char_paperdoll_v04/make_directions_v04.py --check    # checks only

review/background/ holds three 320x180 stills of scenes/main/main.tscn at zoom 1 (player, NPCs and HUD hidden).
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from checks import PIXELS_PER_FRAME, check_figure, check_walk, stride  # noqa: E402
from direction_a import A_FIGURE  # noqa: E402
from direction_b import B_FIGURE  # noqa: E402
from direction_c import C_FIGURE  # noqa: E402
from figure import COLUMNS, DIRECTIONS, WALK, Look, recolour  # noqa: E402
from forms import CH, CW, hx  # noqa: E402

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
REVIEW = HERE / "review"
V03 = ROOT / "game/assets/characters/char_paperdoll_v03"
FONT = ROOT / "game/art_source/ui_font_uiters_pixel/UitersPixel-Bold.ttf"

FIGURES = [A_FIGURE, B_FIGURE, C_FIGURE]
VERSIONS = [None, *FIGURES]
TITLES = ["v03 · Hiện tại", *(fig.title for fig in FIGURES)]
MALE_POLO = Look("short", "polo", "jeans", "hair_black")
MALE_HOODIE = Look("short", "hoodie", "kaki", "hair_black")
FEMALE_POLO = Look("ponytail", "polo", "jeans", "hair_dark_brown")
FEMALE_HOODIE = Look("ponytail", "hoodie", "kaki", "hair_dark_brown")
LOOKS = [MALE_POLO, FEMALE_HOODIE, MALE_HOODIE, FEMALE_POLO]

## The same people at the same places for every version: middle and bottom of the cell in the backdrop, facing, column.
CAST = {
	"gate": [
		(MALE_POLO, 22, 140, "down", "idle0"), (FEMALE_HOODIE, 54, 140, "down", "idle0"),
		(MALE_HOODIE, 88, 140, "down", "walk0"), (FEMALE_POLO, 122, 140, "down", "walk3"),
		(MALE_POLO, 198, 140, "right", "walk0"), (FEMALE_HOODIE, 230, 140, "left", "walk0"),
		(MALE_HOODIE, 262, 140, "up", "idle0"), (FEMALE_POLO, 294, 140, "up", "walk0"),
	],
	"building": [
		(MALE_POLO, 28, 88, "down", "idle0"), (FEMALE_HOODIE, 62, 88, "down", "walk0"),
		(MALE_HOODIE, 96, 88, "right", "idle0"), (FEMALE_POLO, 130, 88, "left", "idle0"),
		(MALE_POLO, 44, 130, "right", "walk1"), (FEMALE_HOODIE, 78, 130, "right", "walk3"),
		(MALE_HOODIE, 112, 130, "up", "walk0"), (FEMALE_POLO, 146, 130, "down", "idle0"),
	],
}
INK, PAPER, LAWN = hx("#222034"), hx("#fbfcff"), hx("#527a48")

_cells: dict = {}
_v03_layers: dict = {}


def v03_cell(look: Look, facing: str, column: str) -> Image.Image:
	"""The game's own v03 sheets, layered and recoloured the way paperdoll.gd does it."""
	img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
	x, y = COLUMNS.index(column) * CW, DIRECTIONS.index(facing) * CH
	top = "uit_polo" if look.top == "polo" else look.top
	for name in ("body", f"bottom_{look.bottom}", f"top_{top}", f"hair_{look.hair}"):
		if name not in _v03_layers:
			_v03_layers[name] = Image.open(V03 / f"char_paperdoll_v03_{name}.png").convert("RGBA")
		img.alpha_composite(_v03_layers[name].crop((x, y, x + CW, y + CH)))
	return recolour(img, look)


def cell(version, look: Look, facing: str, column: str) -> Image.Image:
	key = (version.key if version else "v03", look.hair, look.top, facing, column)
	if key not in _cells:
		_cells[key] = version.cell(look, facing, column) if version else v03_cell(look, facing, column)
	return _cells[key]


def label(img: Image.Image, text: str, x: int, y: int) -> None:
	"""The game's pixel font at its own size, on a dark plate."""
	draw = ImageDraw.Draw(img)
	draw.fontmode = "1"
	font = ImageFont.truetype(str(FONT), 16)
	x0, _y0, x1, _y1 = draw.textbbox((0, 0), text, font=font)
	draw.rectangle((x, y, x + x1 - x0 + 7, y + 16), fill=INK)
	draw.text((x + 4 - x0, y + 1), text, font=font, fill=PAPER)


def save_png(img: Image.Image, name: str, scale: int = 1) -> None:
	img = img.convert("RGB").resize((img.width * scale, img.height * scale), Image.Resampling.NEAREST)
	img.quantize(256, dither=Image.Dither.NONE).save(REVIEW / name, optimize=True) if len(img.getcolors(1 << 24)) <= 256 \
		else img.save(REVIEW / name, optimize=True)
	print(f"  {name} {img.width}x{img.height}")


def save_gif(frames: list[Image.Image], durations: list[int], name: str, scale: int) -> None:
	"""One palette for the whole film, so no colour of a sprite is changed."""
	colours = sorted({c for f in frames for _n, c in f.convert("RGB").getcolors(1 << 24)})
	if len(colours) > 256:
		raise SystemExit(f"{name}: {len(colours)} colours do not fit in a GIF")
	index = {c: i for i, c in enumerate(colours)}
	palette = [v for c in colours for v in c] + [0] * (3 * (256 - len(colours)))
	out = []
	for frame in frames:
		p = Image.new("P", frame.size)
		p.putpalette(palette)
		p.putdata([index[c] for c in frame.convert("RGB").get_flattened_data()])
		out.append(p.resize((p.width * scale, p.height * scale), Image.Resampling.NEAREST))
	out[0].save(REVIEW / name, save_all=True, append_images=out[1:], duration=durations, loop=0, optimize=False, disposal=1)
	print(f"  {name} {out[0].width}x{out[0].height}, {len(out)} frames")


def on_campus(place: str) -> Image.Image:
	"""Four panels, one per version, with the same backdrop and the same people."""
	backdrop = Image.open(REVIEW / "background" / f"{place}.png").convert("RGBA")
	w, h = backdrop.size
	img = Image.new("RGBA", (w * 2 + 4, h * 2 + 4), INK)
	for i, version in enumerate(VERSIONS):
		panel = backdrop.copy()
		for look, x, bottom, facing, column in CAST[place]:
			panel.alpha_composite(cell(version, look, facing, column), (x - CW // 2, bottom - CH))
		label(panel, TITLES[i], 3, 3 if place == "gate" else h - 20)
		img.paste(panel, ((i % 2) * (w + 4), (i // 2) * (h + 4)))
	return img


def lineup(column: str, looks: list[Look]) -> Image.Image:
	"""One row per version: every look from its four sides, on lawn green."""
	left = 4
	img = Image.new("RGBA", (left + len(looks) * (4 * CW + 8), len(VERSIONS) * (CH + 20) + 4), LAWN)
	for r, version in enumerate(VERSIONS):
		y = r * (CH + 20)
		label(img, TITLES[r], left, y + 2)
		for i, look in enumerate(looks):
			for c, facing in enumerate(DIRECTIONS):
				img.alpha_composite(cell(version, look, facing, column), (left + i * (4 * CW + 8) + c * CW, y + 20))
	return img


def frames(fig) -> Image.Image:
	"""Every column that was drawn, four rows, male in polo above female in hoodie."""
	img = Image.new("RGBA", (len(COLUMNS) * CW, 8 * CH), LAWN)
	for i, look in enumerate((MALE_POLO, FEMALE_HOODIE)):
		for r, facing in enumerate(DIRECTIONS):
			for c, column in enumerate(COLUMNS):
				img.alpha_composite(cell(fig, look, facing, column), (c * CW, (i * 4 + r) * CH))
	return img


def crossing() -> tuple[list[Image.Image], list[int]]:
	"""Each version walks past the gate at the game's speed: 120 px/s, nine walk frames a second, 30 pictures a second."""
	backdrop = Image.open(REVIEW / "background/forecourt.png").convert("RGBA")
	loop = 400
	out, durations = [], []
	for i in range(loop // 4):
		img = backdrop.copy()
		column = WALK[int(i / 30.0 * 9.0 + 1e-6) % 6]
		for lane, version in enumerate(VERSIONS):
			for look, start in ((MALE_POLO, 0), (FEMALE_HOODIE, -34)):
				x = (start + 200 + i * 4) % loop - 60
				if -CW < x < img.width:
					sprite = cell(version, look, "right", column)
					cut = max(0, -x)
					img.alpha_composite(sprite.crop((cut, 0, CW, CH)), (x + cut, 44 + lane * 34))
			label(img, TITLES[lane].split(" ")[0], 3, 58 + lane * 34)
		out.append(img)
		durations.append(40 if i % 3 == 2 else 30)
	return out, durations


def check() -> bool:
	ok = True
	for fig in FIGURES:
		count, errors = check_figure(fig, LOOKS)
		errors += check_walk(fig)
		s = stride(fig)
		print(f"  {fig.title}: {count} cells, {len(errors)} errors; planted foot {s['steps'][0]} px back a frame, "
			f"other foot lifted {s['lift']} px; the ground moves {PIXELS_PER_FRAME:.1f} px a frame in game")
		for e in errors[:20]:
			print("    " + e)
		ok = ok and not errors
	return ok


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	parser.add_argument("--check", action="store_true", help="test the drawings and write nothing")
	args = parser.parse_args()
	print("Checks")
	if not check():
		return 1
	if args.check:
		return 0
	print("Review pictures")
	for place in CAST:
		picture = on_campus(place)
		save_png(picture, f"compare_{place}_1x.png")
		save_png(picture, f"compare_{place}_4x.png", 4)
	save_png(lineup("idle0", LOOKS), "compare_turnaround_4x.png", 4)
	for fig in FIGURES:
		save_png(frames(fig), f"frames_{fig.key}_4x.png", 4)
	save_gif([lineup(column, LOOKS[:2]) for column in WALK], [110] * len(WALK), "walk_in_place_4x.gif", 4)
	save_gif(*crossing(), "walk_past_gate_2x.gif", 2)
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
