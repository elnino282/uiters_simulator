"""Tòa B interior runtime kit (PD-091): Floor G v02, Floor 1 v02 and their Y-sorted props.

Floor G (the open ground floor of the owner's walk videos, 2026-12-09) lives in toa_b_g.py, which this script
imports, writes, validates and `--check`s with floor 1's files. Code-drawn pixel art (Python + Pillow, no image model
or paid API). Colours come strictly from game/art_source/palettes/upl_core_v1.json, except the upl_paint_v1 yellows of
the floor G ground image; 1 px #222034 outline on upright props, binary alpha (0/255), light from screen upper-left,
3/4 top-down projection.

    python make_toa_b_kit.py            # write PNGs to game/assets/interiors/toa_b and the review sheets
    python make_toa_b_kit.py --layout   # write only the floor G greybox, placements and route to review/
    python make_toa_b_kit.py --check    # exit 1 if any written file differs from what the script draws
"""
from __future__ import annotations

import io
import json
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT_DIR = os.path.join(REPO, "game", "assets", "interiors", "toa_b")
REVIEW_DIR = os.path.join(HERE, "review")

FLOOR_W = 1536
FLOOR_H = 320
NORTH_WALL_H = 80
SOUTH_WALL_Y = 304
SIDE_WALL_W = 16


def _hex(h: str) -> tuple[int, int, int, int]:
	return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


with open(os.path.join(REPO, "game", "art_source", "palettes", "upl_core_v1.json"), encoding="utf-8") as _fh:
	_COLORS = json.load(_fh)["colors"]

PALETTE = {_hex(c["hex"]) for c in _COLORS}
CLEAR = (0, 0, 0, 0)

OUT = _hex("#222034")
DS = _hex("#3f3f55")
N1 = _hex("#696a6a")
N2 = _hex("#9b9c91")
N3 = _hex("#c7c7b3")
N4 = _hex("#eee5cf")
V1 = _hex("#365b3d")
V2 = _hex("#527a49")
V3 = _hex("#71936b")
V4 = _hex("#a4bb72")
E1 = _hex("#674c3b")
E2 = _hex("#987051")
E3 = _hex("#c49a6c")
E4 = _hex("#dfbf8a")
C1 = _hex("#35566b")
C2 = _hex("#558999")
C3 = _hex("#8bbbc1")
W1 = _hex("#914b4b")
W2 = _hex("#c46c56")
W3 = _hex("#e5ac69")
B1 = _hex("#0f2c96")
B2 = _hex("#0954d3")
B3 = _hex("#7fa0e6")

# Compact 3x5 pixel font for clean wall signs.
GLYPHS = {
	"0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"],
	"3": ["111", "001", "011", "001", "111"],
	"4": ["101", "101", "111", "001", "001"],
	"A": ["010", "101", "111", "101", "101"],
	"B": ["110", "101", "110", "101", "110"],
	"C": ["111", "100", "100", "100", "111"],
	"D": ["110", "101", "101", "101", "110"],
	"E": ["111", "100", "110", "100", "111"],
	"G": ["111", "100", "101", "101", "111"],
	"H": ["101", "101", "111", "101", "101"],
	"I": ["111", "010", "010", "010", "111"],
	"K": ["101", "110", "100", "110", "101"],
	"L": ["100", "100", "100", "100", "111"],
	"M": ["101", "111", "111", "101", "101"],
	"N": ["101", "111", "111", "111", "101"],
	"O": ["111", "101", "101", "101", "111"],
	"P": ["110", "101", "110", "100", "100"],
	"R": ["110", "101", "110", "101", "101"],
	"S": ["111", "100", "111", "001", "111"],
	"T": ["111", "010", "010", "010", "010"],
	"U": ["101", "101", "101", "101", "111"],
	"W": ["101", "101", "111", "111", "101"],
	"-": ["000", "000", "111", "000", "000"],
	" ": ["000", "000", "000", "000", "000"],
}

# X centres of the shafts on Floor 1 (left -> right). Archived v01 keeps the first Floor G plan
# (owner, 2026-12-06); Floor G's own layout is in toa_b_g.py.
FLOOR_1_STATIONS = [
	("stair_4", 192, "TANG 1"),
	("elev_3", 496, "TM 3"),
	("stair_3", 696, "TANG 1"),
	("elev_2", 824, "TM 2"),
	("stair_2", 960, "TANG 1"),
	("elev_1", 1208, "TM 1"),
	("stair_1", 1344, "TANG 1"),
]


def new_img(w: int, h: int, fill: tuple[int, int, int, int] = CLEAR) -> Image.Image:
	return Image.new("RGBA", (w, h), fill)


def rect(im: Image.Image, x0: int, y0: int, x1: int, y1: int, color: tuple[int, int, int, int]) -> None:
	if x1 < x0 or y1 < y0:
		return
	ImageDraw.Draw(im).rectangle([x0, y0, x1, y1], fill=color)


def px(im: Image.Image, x: int, y: int, color: tuple[int, int, int, int]) -> None:
	if 0 <= x < im.width and 0 <= y < im.height:
		im.putpixel((x, y), color)


def outline_prop(im: Image.Image, color: tuple[int, int, int, int] = OUT) -> Image.Image:
	src = im.copy()
	w, h = im.size
	alpha = src.load()
	for y in range(h):
		for x in range(w):
			if alpha[x, y][3] == 0:
				for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
					nx, ny = x + dx, y + dy
					if 0 <= nx < w and 0 <= ny < h and alpha[nx, ny][3] == 255:
						im.putpixel((x, y), color)
						break
	return im


def text_width(label: str) -> int:
	return max(0, len(label) * 4 - 1)


def draw_text(im: Image.Image, x0: int, y0: int, label: str, color: tuple[int, int, int, int]) -> None:
	cursor = x0
	for ch in label:
		rows = GLYPHS.get(ch, GLYPHS[" "])
		for ry, row in enumerate(rows):
			for rx, bit in enumerate(row):
				if bit == "1":
					px(im, cursor + rx, y0 + ry, color)
		cursor += 4


def draw_plate(im: Image.Image, cx: int, y: int, label: str, bg: tuple[int, int, int, int] = C1, fg: tuple[int, int, int, int] = N4) -> None:
	tw = text_width(label)
	w = tw + 8
	x0 = cx - w // 2
	rect(im, x0, y, x0 + w - 1, y + 9, OUT)
	rect(im, x0 + 1, y + 1, x0 + w - 2, y + 8, bg)
	draw_text(im, x0 + 4, y + 2, label, fg)


def _draw_wall_shell(im: Image.Image, wall_face: tuple[int, int, int, int], dado: tuple[int, int, int, int]) -> None:
	# Top cap + plaster face + skirting
	rect(im, 0, 0, FLOOR_W - 1, 15, DS)
	rect(im, 0, 0, FLOOR_W - 1, 1, OUT)
	rect(im, 0, 14, FLOOR_W - 1, 15, OUT)
	rect(im, SIDE_WALL_W, 16, FLOOR_W - SIDE_WALL_W - 1, 55, wall_face)
	rect(im, SIDE_WALL_W, 56, FLOOR_W - SIDE_WALL_W - 1, 76, dado)
	rect(im, SIDE_WALL_W, 77, FLOOR_W - SIDE_WALL_W - 1, 79, DS)
	# Vertical masonry seams every 64 px
	for x in range(SIDE_WALL_W, FLOOR_W - SIDE_WALL_W, 64):
		rect(im, x, 16, x, 76, N3 if wall_face == N4 else N2)
	# West, East, and South wall caps
	rect(im, 0, 0, SIDE_WALL_W - 1, FLOOR_H - 1, DS)
	rect(im, SIDE_WALL_W - 1, 15, SIDE_WALL_W - 1, SOUTH_WALL_Y, OUT)
	rect(im, FLOOR_W - SIDE_WALL_W, 0, FLOOR_W - 1, FLOOR_H - 1, DS)
	rect(im, FLOOR_W - SIDE_WALL_W, 15, FLOOR_W - SIDE_WALL_W, SOUTH_WALL_Y, OUT)
	rect(im, 0, SOUTH_WALL_Y, FLOOR_W - 1, FLOOR_H - 1, DS)
	rect(im, SIDE_WALL_W - 1, SOUTH_WALL_Y, FLOOR_W - SIDE_WALL_W, SOUTH_WALL_Y, OUT)
	rect(im, 0, FLOOR_H - 1, FLOOR_W - 1, FLOOR_H - 1, OUT)


def _draw_south_exit_cutout(im: Image.Image, cx: int, door_label: str) -> None:
	# Clean 48 px opening through south wall cap + granite sill + exit doormat chevron
	x0, x1 = cx - 24, cx + 23
	rect(im, x0, SOUTH_WALL_Y, x1, FLOOR_H - 1, N2)
	rect(im, x0, SOUTH_WALL_Y - 2, x1, SOUTH_WALL_Y + 1, N3)
	# Glass door jambs & clean threshold sill
	rect(im, x0 - 4, SOUTH_WALL_Y - 1, x0 - 1, FLOOR_H - 1, C1)
	rect(im, x1 + 1, SOUTH_WALL_Y - 1, x1 + 4, FLOOR_H - 1, C1)
	rect(im, x0, SOUTH_WALL_Y + 1, x1, SOUTH_WALL_Y + 3, C2)
	rect(im, x0, SOUTH_WALL_Y + 4, x1, SOUTH_WALL_Y + 5, C3)
	# Welcome/exit mat just inside opening with out-pointing chevron
	rect(im, cx - 18, SOUTH_WALL_Y - 18, cx + 17, SOUTH_WALL_Y - 3, DS)
	rect(im, cx - 16, SOUTH_WALL_Y - 16, cx + 15, SOUTH_WALL_Y - 5, N1)
	for i in range(6):
		rect(im, cx - 5 + i, SOUTH_WALL_Y - 13 + i, cx - 5 + i, SOUTH_WALL_Y - 12 + i, W3)
		rect(im, cx + 5 - i, SOUTH_WALL_Y - 13 + i, cx + 5 - i, SOUTH_WALL_Y - 12 + i, W3)
	draw_plate(im, cx, SOUTH_WALL_Y + 6, door_label, C1, N4)


def _draw_stair_alcove(im: Image.Image, cx: int, going_up: bool = True) -> None:
	# Framed stairwell recess in the north wall with steps and side rails
	x0, x1 = cx - 26, cx + 25
	rect(im, x0 - 2, 20, x1 + 2, 79, OUT)
	rect(im, x0, 22, x1, 79, N2)
	# Steps (7 treads)
	for step in range(7):
		ty = 24 + step * 8
		fill = N3 if step % 2 == 0 else N4
		rect(im, x0 + 4, ty, x1 - 4, ty + 6, fill)
		rect(im, x0 + 4, ty + 7, x1 - 4, ty + 7, N1)
	# Side stringers / handrails
	rect(im, x0 + 1, 22, x0 + 3, 79, C1)
	rect(im, x1 - 3, 22, x1 - 1, 79, C1)
	rect(im, x0 + 2, 22, x0 + 2, 79, C3)
	rect(im, x1 - 2, 22, x1 - 2, 79, C3)
	draw_plate(im, cx, 18, "TANG 1" if going_up else "TANG G", B1 if going_up else C1, N4)


def _draw_elevator_bay(im: Image.Image, cx: int, label: str, wall_floor_text: str) -> None:
	# Recessed surround on north wall behind the Y-sorted elevator prop
	x0, x1 = cx - 30, cx + 29
	rect(im, x0, 26, x1, 79, OUT)
	rect(im, x0 + 2, 28, x1 - 2, 79, N2)
	rect(im, x0 + 5, 32, x1 - 5, 79, N1)
	# Floor level header above elevator door
	draw_plate(im, cx, 18, label, DS, W3)
	rect(im, cx - 7, 34, cx + 6, 41, OUT)
	draw_text(im, cx - 1, 35, wall_floor_text, W3)


def build_floor_1_ground() -> Image.Image:
	im = new_img(FLOOR_W, FLOOR_H, DS)
	_draw_wall_shell(im, N3, N2)

	# Bare concrete slab floor with a subtle 32 px grid (floor not open yet; no survey data)
	rect(im, SIDE_WALL_W, 80, FLOOR_W - SIDE_WALL_W - 1, SOUTH_WALL_Y - 1, N3)
	for y in range(80, SOUTH_WALL_Y, 32):
		rect(im, SIDE_WALL_W, y, FLOOR_W - SIDE_WALL_W - 1, y, N2)
	for x in range(SIDE_WALL_W, FLOOR_W - SIDE_WALL_W, 32):
		rect(im, x, 80, x, SOUTH_WALL_Y - 1, N2)
	rect(im, SIDE_WALL_W, 80, FLOOR_W - SIDE_WALL_W - 1, 82, N2)

	# Aligned vertical shafts down to Floor G (the floor is not open yet: no survey data)
	for kind, cx, label in FLOOR_1_STATIONS:
		if kind.startswith("stair_"):
			_draw_stair_alcove(im, cx, going_up=False)
		elif kind.startswith("elev_"):
			_draw_elevator_bay(im, cx, label, "1")
	draw_plate(im, 80, 20, "TANG 1", C1, N4)

	# Direct exit walkway down to Campus mini stage (sân khấu mini, PD-091)
	rect(im, 864, 152, 919, SOUTH_WALL_Y - 1, N4)
	rect(im, 868, 156, 915, SOUTH_WALL_Y - 1, N3)
	_draw_south_exit_cutout(im, 892, "SAN KHAU")
	return im


def build_elevator_prop() -> Image.Image:
	im = new_img(56, 48)
	# Frame
	rect(im, 2, 2, 53, 46, C1)
	rect(im, 4, 4, 51, 46, DS)
	# Metallic double sliding doors (with subtle sheen)
	rect(im, 6, 8, 27, 45, N3)
	rect(im, 28, 8, 49, 45, N3)
	rect(im, 8, 10, 12, 43, N4)
	rect(im, 30, 10, 34, 43, N4)
	rect(im, 27, 8, 28, 45, OUT)
	# Call panel on right jamb
	rect(im, 50, 22, 53, 33, N2)
	px(im, 51, 25, W3)
	px(im, 51, 29, W2)
	return outline_prop(im)


def build_stair_gate_prop(up: bool) -> Image.Image:
	im = new_img(48, 20)
	rect(im, 2, 6, 6, 18, C1)
	rect(im, 41, 6, 45, 18, C1)
	rect(im, 3, 7, 5, 17, C2)
	rect(im, 42, 7, 44, 17, C2)
	# Cross-rail & warning strip
	rect(im, 7, 9, 40, 14, V2 if up else W2)
	rect(im, 7, 10, 40, 12, V3 if up else W3)
	for x in range(10, 39, 6):
		rect(im, x, 9, x + 1, 14, OUT)
	# Small plate in middle
	rect(im, 17, 3, 30, 12, B1 if up else C1)
	draw_text(im, 19, 5, "L1" if up else "TG", N4)
	return outline_prop(im)


def outputs() -> dict[str, Image.Image]:
	import toa_b_g   # floor G v02; imported here because it imports this module

	files = {
		"toa_b_f1_ground_v01.png": build_floor_1_ground(),
		"prop_toa_b_elevator_v01.png": build_elevator_prop(),
		"prop_toa_b_stair_down_v01.png": build_stair_gate_prop(False),
	}
	import toa_b_f1

	files.update(toa_b_g.outputs())
	files.update(toa_b_f1.outputs())
	return files


def validate(name: str, im: Image.Image, extra: frozenset = frozenset()) -> None:
	"""upl_core_v1 and binary alpha; `extra` colours only where the caller allows them."""
	data = im.convert("RGBA").get_flattened_data()
	for r, g, b, a in set(data):
		if a not in (0, 255):
			raise SystemExit(f"{name}: half-transparent pixel a={a}")
		if a == 255 and (r, g, b, 255) not in PALETTE and (r, g, b, 255) not in extra:
			raise SystemExit(f"{name}: colour #{r:02x}{g:02x}{b:02x} not in upl_core_v1")


def png_bytes(im: Image.Image) -> bytes:
	buf = io.BytesIO()
	im.save(buf, "PNG", optimize=False)
	return buf.getvalue()


def main(argv: list[str]) -> int:
	import toa_b_g

	toa_b_g.self_check()
	if "--layout" in argv:
		toa_b_g.write_layout_review(REVIEW_DIR)
		print("wrote the layout review to", os.path.relpath(REVIEW_DIR, REPO))
		return 0
	check = "--check" in argv
	files = outputs()
	stale: list[str] = []
	for name, im in files.items():
		validate(name, im, frozenset(toa_b_g.GROUND_EXTRA) if name == toa_b_g.GROUND_FILE else frozenset())
		path = os.path.join(OUT_DIR, name)
		if check:
			if not os.path.exists(path):
				stale.append(name)
				continue
			with Image.open(path) as old:
				if old.convert("RGBA").tobytes() != im.convert("RGBA").tobytes() or old.size != im.size:
					stale.append(name)
		else:
			os.makedirs(OUT_DIR, exist_ok=True)
			with open(path, "wb") as fh:
				fh.write(png_bytes(im))
	if check:
		if stale:
			print("stale (run make_toa_b_kit.py):", ", ".join(stale))
			return 1
		print(f"toa_b kit up to date ({len(files)} files)")
		return 0
	os.makedirs(REVIEW_DIR, exist_ok=True)
	g = files["toa_b_f1_ground_v02.png"]
	g.save(os.path.join(REVIEW_DIR, "toa_b_f1_ground_v02_1x.png"))
	g.resize((g.width * 2, g.height * 2), Image.NEAREST).save(os.path.join(REVIEW_DIR, "toa_b_f1_ground_v02_2x.png"))
	toa_b_g.write_layout_review(REVIEW_DIR)
	toa_b_g.write_review(files, REVIEW_DIR)
	print("wrote", len(files), "files to", os.path.relpath(OUT_DIR, REPO))
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
