"""Textures of the table-tennis court (PD-104): the corner of Tòa A floor 2 where the four tables stand.

The court is a 3D scene drawn on the game's 640 x 360 pixel grid (game/scripts/minigames/pingpong/view/
pingpong_court_3d.gd); these are the pixel textures on its surfaces. They follow the floor 2 art of the Tòa A kit
(../toa_a_interior_v01/toa_a_f2.py: cream tiles, the white louvred outer wall, the white column with a tan skirting,
the dark table top with white lines) with the kit's palette and drawing helpers, drawn again at the density a
surface seen in perspective needs (the kit's are 16 px to a tile, seen from above).

	python make_pingpong_room.py            # writes game/assets/minigames/pingpong/*.png and the review sheet
	python make_pingpong_room.py --check    # exit 1 if any written file differs from what the script draws

Only upl_core_v1 colours and binary alpha (the kit's validate()).
"""
from __future__ import annotations

import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "toa_a_interior_v01"))

import make_toa_a_kit as k  # noqa: E402

from make_toa_a_kit import B1, C1, C2, C3, DS, E2, E3, E4, N1, N2, N3, N4, W3, new_img, px, rect, speckle  # noqa: E402

OUT_DIR = os.path.join(k.REPO, "game", "assets", "minigames", "pingpong")
REVIEW_DIR = os.path.join(HERE, "review")


def floor_tile() -> Image.Image:
	"""One cream 60 cm tile (48 px): grout on its left and top edges, a few specks."""
	im = new_img(48, 48, N4)
	speckle(im, (1, 1, 47, 47), [E4, N3], 0.012, 7)
	rect(im, 0, 0, 0, 47, N3)
	rect(im, 0, 0, 47, 0, N3)
	return im


def wall_bay() -> Image.Image:
	"""One 1.6 m bay of the outer wall, floor to ceiling (64 x 120 px): the shade under the ceiling, the white wall,
	a tall louvred window with daylight behind, the skirting."""
	im = new_img(64, 120, N4)
	rect(im, 0, 0, 63, 7, DS)
	rect(im, 0, 8, 63, 8, N1)
	rect(im, 5, 13, 58, 99, N2)
	rect(im, 6, 14, 57, 98, C3)
	for y in range(15, 98, 3):
		rect(im, 6, y, 57, y, N4)
		rect(im, 6, y + 1, 57, y + 1, N3)
	rect(im, 31, 14, 32, 98, N2)
	rect(im, 5, 100, 58, 100, N3)
	rect(im, 0, 108, 63, 119, N3)
	rect(im, 0, 119, 63, 119, N1)
	return im


def sun_strip() -> Image.Image:
	"""Daylight through one bay's louvres on the floor before the wall (64 x 32 px): pale bars, clear between bays."""
	im = new_img(64, 32)
	for y in range(0, 32, 4):
		rect(im, 6, y, 57, y + 1, N3)
	return im


def column_face() -> Image.Image:
	"""The front of a square white column, floor to ceiling (20 x 120 px): lit on the left, shaded on the right, a
	tan skirting."""
	im = new_img(20, 120, N3)
	rect(im, 0, 0, 6, 119, N4)
	rect(im, 15, 0, 19, 119, N2)
	rect(im, 0, 108, 19, 119, E3)
	rect(im, 0, 108, 19, 108, E4)
	rect(im, 15, 109, 19, 119, E2)
	return im


def table_top() -> Image.Image:
	"""The table's top seen from above, the net across its middle row (122 x 220 px, 80 px to a metre): dark blue
	with white edge lines and the centre line, a sheen along the far edge of each half."""
	im = new_img(122, 220, C1)
	speckle(im, (2, 2, 119, 217), [C2], 0.006, 11)
	for y0 in (4, 114):
		rect(im, 6, y0, 54, y0, C2)
		rect(im, 6, y0 + 2, 30, y0 + 2, C2)
	rect(im, 0, 0, 121, 1, N4)
	rect(im, 0, 218, 121, 219, N4)
	rect(im, 0, 0, 1, 219, N4)
	rect(im, 120, 0, 121, 219, N4)
	rect(im, 60, 0, 61, 219, N4)
	return im


def net_mesh() -> Image.Image:
	"""A tile of the net's mesh (8 x 8 px): grey threads on clear, a blue knot where they cross."""
	im = new_img(8, 8)
	for i in range(8):
		px(im, i, 0, N3)
		px(im, 0, i, N3)
		px(im, i, 4, N3)
		px(im, 4, i, N3)
	for x, y in ((0, 0), (4, 4)):
		px(im, x, y, B1)
	return im


def ball() -> Image.Image:
	"""The ball's skin (8 x 4 px, wrapped round a sphere): orange with a pale patch, so that its spin shows."""
	im = new_img(8, 4, W3)
	rect(im, 0, 0, 2, 3, N4)
	rect(im, 3, 0, 3, 3, E4)
	return im


def hit_spark() -> Image.Image:
	"""The flash where a paddle meets the ball (9 x 9 px)."""
	im = new_img(9, 9)
	rect(im, 4, 0, 4, 8, N4)
	rect(im, 0, 4, 8, 4, N4)
	rect(im, 3, 3, 5, 5, N4)
	for x, y in ((4, 0), (4, 8), (0, 4), (8, 4)):
		px(im, x, y, W3)
	for x, y in ((2, 2), (6, 2), (2, 6), (6, 6)):
		px(im, x, y, E4)
	return im


def outputs() -> dict[str, Image.Image]:
	return {
		"pp_room_floor_v01.png": floor_tile(),
		"pp_room_wall_v01.png": wall_bay(),
		"pp_room_sun_v01.png": sun_strip(),
		"pp_room_column_v01.png": column_face(),
		"pp_table_top_v01.png": table_top(),
		"pp_net_v01.png": net_mesh(),
		"pp_ball_v01.png": ball(),
		"pp_hit_v01.png": hit_spark(),
	}


def review_sheet(files: dict[str, Image.Image]) -> Image.Image:
	"""Every texture at 3x on the kit's dark ground, for a look at them side by side (not a game asset)."""
	gap = 8
	width = sum(im.width for im in files.values()) + gap * (len(files) + 1)
	height = max(im.height for im in files.values()) + gap * 2
	sheet = Image.new("RGBA", (width, height), DS)
	x = gap
	for im in files.values():
		sheet.alpha_composite(im, (x, gap))
		x += im.width + gap
	return sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)


def main(argv: list[str]) -> int:
	check = "--check" in argv
	files = outputs()
	stale: list[str] = []
	for name, im in files.items():
		k.validate(name, im)
		path = os.path.join(OUT_DIR, name)
		if check:
			if not os.path.exists(path):
				stale.append(name)
				continue
			with Image.open(path) as old:
				if old.size != im.size or old.convert("RGBA").tobytes() != im.convert("RGBA").tobytes():
					stale.append(name)
		else:
			os.makedirs(OUT_DIR, exist_ok=True)
			with open(path, "wb") as fh:
				fh.write(k.png_bytes(im))
	if check:
		if stale:
			print("stale (run make_pingpong_room.py):", ", ".join(stale))
			return 1
		print(f"pingpong room up to date ({len(files)} files)")
		return 0
	os.makedirs(REVIEW_DIR, exist_ok=True)
	review_sheet(files).save(os.path.join(REVIEW_DIR, "pingpong_room_sheet_3x.png"))
	print("wrote", len(files), "files to", os.path.relpath(OUT_DIR, k.REPO))
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
