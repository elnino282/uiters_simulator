"""Tòa A runtime kit v01: floor 1's layout as data, its ground PNG and Y-sorted props; floor 2 is in toa_a_f2.py.

Code-drawn pixel art (Python + Pillow, no image model or paid API). Colours come strictly from
game/art_source/palettes/upl_core_v1.json, binary alpha (0/255), light from screen upper-left, 3/4 top-down
projection, 16 px grid, origin at the floor's top-left, 1 px = 1 game px.

The layout follows the owner's walk videos of Tòa A floor 1 (game/references/uit_toa_a_video_v01); what is
observed, inferred or game-only is in docs/CAMPUS_REFERENCE.md (Tòa A floor 1).

    python make_toa_a_kit.py            # write the PNGs and the review sheets
    python make_toa_a_kit.py --check    # exit 1 if any written file differs from what the script draws
    python make_toa_a_kit.py --layout   # only the labelled greybox review of the layout (Checkpoint 1)
"""
from __future__ import annotations

import io
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT_DIR = os.path.join(REPO, "game", "assets", "interiors", "toa_a")
REVIEW_DIR = os.path.join(HERE, "review")

# ---------------------------------------------------------------------------------------------------------------
# Layout (one place; the scene, the test and the art read the same numbers through placements.json).
# Rects are (x0, y0, x1, y1), inclusive pixel bounds.
# ---------------------------------------------------------------------------------------------------------------
FLOOR_W = 1600
FLOOR_H = 704
NORTH_FACE = (16, 63)      # the north outer wall face; its top cap is y 0-15
MID_FACE = (432, 479)      # the south faces of the middle blocks (the north wall of the south band)
SOUTH_EDGE_Y = 656         # the south band ends here; below is the south wall top, the steps and the outside

# Walkable floor.
FLOORS = {
	"north_band": (16, 64, 1583, 159),       # blue corridor, garden hall, back corridor, top of the science corridor
	"west_corridor": (16, 160, 111, 479),    # from the blue corridor down to the colourful-glass lobby
	"passage": (560, 160, 639, 479),         # beside the wood box: piano corner -> mailboxes -> garden hall (v2)
	"science_corridor": (1472, 160, 1583, 479),
	"south_band": (16, 480, 1583, 655),      # colourful lobby, main lobby, piano hall, porch, east corridor
	"steps": (720, 656, 879, 703),           # the dark granite steps down to the plaza (ExitDoor)
	"front_door": (440, 656, 519, 703),      # the main-lobby front opening (BackDoor)
}

# Closed blocks between the bands (rooms, stair wells). Their south faces are drawn, their tops are dark.
BLOCKS = {
	"west_block": (112, 160, 559, 479),      # behind the colourful glass, the WC and the reception wall
	"wood_box": (640, 160, 959, 479),        # A116 / A118, the wood-panelled box with the piano at its corner
	"east_block": (960, 160, 1471, 479),     # behind the porch and the east corridor (stair 1)
	"science_jog": (1472, 300, 1503, 379),   # the wooden jog midway along the science corridor
}

# Wall-face segments: (x0, x1, kind, label). North outer wall (y 16-63) then the middle faces (y 432-479).
NORTH_SEGMENTS = [
	(16, 351, "pale_blue", "HL xanh: cửa trắng, biển xanh đậm"),
	(352, 767, "garden", "Vườn: cỏ, lan tím"),
	(768, 863, "white_doors", "Cửa đôi trắng"),
	(864, 943, "stair", "Thang 2"),
	(944, 1007, "wood", "Bảng chỉ dẫn"),
	(1008, 1215, "hexagon", "Tường ảnh lục giác"),
	(1216, 1391, "dark_uit", "Chữ UIT 3D"),
	(1392, 1471, "wc", "WC"),
	(1472, 1583, "lab_end", "Cửa lab, EXIT"),
]
MID_SEGMENTS = [
	(112, 167, "stair", "Thang 3"),
	(168, 239, "mural", "Tranh tường UIT"),
	(240, 351, "colour_glass", "Vách kính màu"),
	(352, 415, "wc", "WC"),
	(416, 559, "reception_wall", "Kệ trắng, TV, tủ kính"),
	(640, 959, "wood_box", "Hộp gỗ: A118, A116"),
	(960, 1103, "wood_posters", "Gỗ, bảng poster"),
	(1104, 1343, "wood_20nam", "Poster 20 năm UIT"),
	(1344, 1407, "stair", "Thang 1"),
	(1408, 1471, "fire", "Tủ chữa cháy"),
]
# South edge (y 656-703), west to east.
SOUTH_SEGMENTS = [
	(16, 111, "railing", "Lan can đen, ra ngoài"),
	(112, 439, "wall", ""),
	(440, 519, "front_door", "Cửa trước sảnh chính"),
	(520, 719, "louvre_glass", "Mặt kính lá sách"),
	(720, 879, "steps", "Bậc đá, nẹp vàng-đen"),
	(880, 959, "curb", ""),
	(960, 1103, "porch_open", "Hiên mở, cột xanh"),
	(1104, 1583, "rooms_south", "A113 · A111 · A109"),
]

# Rooms with doors in the south wall top of the east corridor and in side walls: id -> (x, y, side).
DOORS = {
	"A113": (1160, 656, "south"),
	"A111": (1264, 656, "south"),
	"A109": (1440, 656, "south"),
	"A118": (704, 479, "north_face"),
	"A116": (880, 479, "north_face"),
	"P123": (111, 288, "west_corridor_east"),
	"WC_N": (1432, 63, "north"),
	"WC_S": (384, 479, "north_face"),
}

# Stairs (closed: "Tầng trên chưa mở"): id -> rect of the flight drawn into the wall.
STAIRS = {
	"stair_1": (1352, 400, 1399, 479),
	"stair_2": (872, 8, 935, 63),
	"stair_3": (112, 384, 167, 479),
}

EXITS = {
	"ExitDoor": (800, 672),   # to the plaza (exits[0]): on the top step
	"BackDoor": (480, 672),   # to the campus back door (exits[1]): in the main-lobby front opening
}
SPAWNS = {
	"entrance": (800, 624, (0, -1)),
	"back_door": (480, 624, (0, -1)),
	"stair_1": (1376, 528, (0, 1)),    # down from floor 2 (PD-093)
	"stair_3": (100, 520, (0, 1)),     # down from floor 2, west of the long tables
}
LOCATIONS = {
	"loc_toa_a_lobby": (800, 616, 40),
	"loc_toa_a_counter": (536, 572, 16),
	"loc_toa_a_piano": (664, 516, 40),
}
# The student-card desk of chapter 1 (card_desk.tscn, PD-036) stands beside the reception counter; An and Huy stand
# 22 px behind its front line, as before.
CARD_DESK = (536, 556)
NPCS = {
	"An": (524, 534),
	"Huy": (548, 534),
}
PIANO = (664, 494)   # foot of the piano body; the minigame entry stands 6 px in front, the stool 16 px
# Y-sorted props: name -> list of foot points (x, y). Footprints (w, h) sit on the foot point.
PROP_SIZES = {
	"piano": (40, 10), "piano_bench": (20, 4), "reception_counter": (80, 14), "long_table_set": (72, 30),
	"armchair": (16, 8), "column_blue": (14, 8), "mailbox_cabinet": (24, 8), "standee": (16, 4),
	"a_frame_sign": (14, 6), "orchid_pot": (12, 6), "blackboard": (30, 4), "bins_black": (40, 6),
	"directory_board": (26, 4), "poster_stand": (22, 4), "bench_stone": (36, 6),
}
PROPS = {
	"piano": [PIANO],
	"piano_bench": [(PIANO[0], PIANO[1] + 16)],
	"reception_counter": [(440, 520)],
	"long_table_set": [(168, 548), (288, 548), (168, 624), (288, 624)],
	"armchair": [(376, 640), (400, 640)],
	"column_blue": [(360, 596), (976, 648), (1040, 648), (1096, 648)],
	"mailbox_cabinet": [(624, 320)],
	"standee": [(580, 208)],
	"a_frame_sign": [(1208, 612)],
	"orchid_pot": [(384, 80), (408, 80), (432, 80), (664, 80), (688, 80)],
	"blackboard": [(520, 78)],
	"bins_black": [(736, 80)],
	"directory_board": [(976, 76)],
	"poster_stand": [(36, 224), (92, 336), (1568, 224), (1568, 440)],
	"bench_stone": [(64, 640)],
}
# Seen in the walk videos, in order (the greybox numbers them so the owner can follow the route).
VIDEO_ROUTE = [
	("1", 800, 650, "v1 0:08 bậc đá, thảm đỏ"),
	("2", 800, 560, "v1 0:09 sảnh piano, hộp gỗ"),
	("3", 1030, 590, "v1 0:13 hiên"),
	("4", 1210, 580, "v1 0:17 A113, A111"),
	("5", 1380, 560, "v1 0:28 thang 1, A109"),
	("6", 1530, 300, "v1 0:33 HL khoa học"),
	("7", 1530, 110, "v1 1:03 tường xanh, EXIT"),
	("8", 1300, 110, "v1 1:10 WC, chữ UIT"),
	("9", 560, 110, "v1 1:20 sảnh vườn"),
	("10", 200, 110, "v1 1:33 HL xanh"),
	("11", 64, 280, "v1 1:44 lục giác, P.123"),
	("12", 64, 440, "v1 1:52 thang 3"),
	("13", 230, 520, "v1 1:56 sảnh kính màu"),
	("14", 664, 540, "v1 2:06 góc đàn"),
	("15", 470, 610, "v1 2:12, v2 0:10 sảnh chính"),
]
ZONE_LABELS = [
	(180, 100, "Hành lang xanh"),
	(560, 128, "Sảnh vườn"),
	(1120, 128, "Hành lang sau"),
	(1528, 250, "HL khoa học"),
	(64, 200, "HL tây"),
	(600, 240, "Lối đi"),
	(800, 300, "Hộp gỗ A116/A118"),
	(336, 300, "Khối phòng"),
	(1216, 300, "Khối phòng"),
	(200, 640, "Sảnh kính màu"),
	(488, 640, "Sảnh chính"),
	(800, 520, "Sảnh piano"),
	(1032, 520, "Hiên"),
	(1290, 520, "Hành lang đông"),
]


def placements() -> dict:
	return {
		"width": FLOOR_W,
		"height": FLOOR_H,
		"floors": FLOORS,
		"blocks": BLOCKS,
		"doors": DOORS,
		"stairs": STAIRS,
		"exits": EXITS,
		"spawns": SPAWNS,
		"locations": LOCATIONS,
		"npcs": NPCS,
		"card_desk": CARD_DESK,
		"piano": PIANO,
		"props": PROPS,
		"prop_sizes": PROP_SIZES,
	}


# ---------------------------------------------------------------------------------------------------------------
# Palette and drawing helpers (upl_core_v1 only).
# ---------------------------------------------------------------------------------------------------------------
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
K1 = _hex("#70483f")
K2 = _hex("#ad7560")
B1 = _hex("#0f2c96")
B2 = _hex("#0954d3")
B3 = _hex("#7fa0e6")

# 3x5 pixel font for plates (ASCII capitals only: readable Vietnamese text goes in InspectableSpot dialogue).
GLYPHS = {
	"0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"], "3": ["111", "001", "011", "001", "111"],
	"4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "111", "001", "111"],
	"6": ["111", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"],
	"8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "111"],
	"A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"],
	"C": ["111", "100", "100", "100", "111"], "D": ["110", "101", "101", "101", "110"],
	"E": ["111", "100", "110", "100", "111"], "G": ["111", "100", "101", "101", "111"],
	"H": ["101", "101", "111", "101", "101"], "I": ["111", "010", "010", "010", "111"],
	"L": ["100", "100", "100", "100", "111"], "M": ["101", "111", "111", "101", "101"],
	"N": ["110", "101", "101", "101", "101"], "O": ["111", "101", "101", "101", "111"],
	"P": ["110", "101", "110", "100", "100"], "R": ["110", "101", "110", "101", "101"],
	"S": ["111", "100", "111", "001", "111"], "T": ["111", "010", "010", "010", "010"],
	"U": ["101", "101", "101", "101", "111"], "W": ["101", "101", "111", "111", "101"],
	"X": ["101", "101", "010", "101", "101"], "Y": ["101", "101", "010", "010", "010"],
	".": ["000", "000", "000", "000", "010"], "-": ["000", "000", "111", "000", "000"],
	" ": ["000", "000", "000", "000", "000"],
}


def new_img(w: int, h: int, fill: tuple[int, int, int, int] = CLEAR) -> Image.Image:
	return Image.new("RGBA", (w, h), fill)


def rect(im: Image.Image, x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
	if x1 < x0 or y1 < y0:
		return
	ImageDraw.Draw(im).rectangle([x0, y0, x1, y1], fill=c)


def px(im: Image.Image, x: int, y: int, c: tuple[int, int, int, int]) -> None:
	if 0 <= x < im.width and 0 <= y < im.height:
		im.putpixel((x, y), c)


def frame(im: Image.Image, x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
	rect(im, x0, y0, x1, y0, c)
	rect(im, x0, y1, x1, y1, c)
	rect(im, x0, y0, x0, y1, c)
	rect(im, x1, y0, x1, y1, c)


def ellipse(im: Image.Image, x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
	ImageDraw.Draw(im).ellipse([x0, y0, x1, y1], fill=c)


def poly(im: Image.Image, pts: list[tuple[int, int]], c: tuple[int, int, int, int]) -> None:
	ImageDraw.Draw(im).polygon(pts, fill=c)


def speckle(im: Image.Image, box: tuple[int, int, int, int], colors: list, density: float, seed: int) -> None:
	# Deterministic: a hash of the position, no random module state.
	x0, y0, x1, y1 = box
	n = len(colors)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			h = (x * 73856093 ^ y * 19349663 ^ seed * 83492791) & 0xFFFF
			if h < density * 65536:
				px(im, x, y, colors[h % n])


def outline_prop(im: Image.Image, c: tuple[int, int, int, int] = OUT) -> Image.Image:
	src = im.copy()
	w, h = im.size
	a = src.load()
	for y in range(h):
		for x in range(w):
			if a[x, y][3] == 0:
				for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
					nx, ny = x + dx, y + dy
					if 0 <= nx < w and 0 <= ny < h and a[nx, ny][3] == 255:
						im.putpixel((x, y), c)
						break
	return im


def text_width(label: str) -> int:
	return max(0, len(label) * 4 - 1)


def draw_text(im: Image.Image, x0: int, y0: int, label: str, c: tuple[int, int, int, int]) -> None:
	cursor = x0
	for ch in label:
		for ry, row in enumerate(GLYPHS.get(ch, GLYPHS[" "])):
			for rx, bit in enumerate(row):
				if bit == "1":
					px(im, cursor + rx, y0 + ry, c)
		cursor += 4


def plate(im: Image.Image, cx: int, y: int, label: str, bg=B1, fg=N4) -> None:
	"""Navy room plate (v1 0:21, 1:33): a label centred on cx; an empty label draws a blank plate."""
	w = max(text_width(label) + 6, 14)
	x0 = cx - w // 2
	rect(im, x0, y, x0 + w - 1, y + 8, OUT)
	rect(im, x0 + 1, y + 1, x0 + w - 2, y + 7, bg)
	if label:
		draw_text(im, x0 + 3, y + 2, label, fg)
	else:
		rect(im, x0 + 3, y + 3, x0 + w - 4, y + 3, B3)
		rect(im, x0 + 3, y + 5, x0 + w - 7, y + 5, B3)


def round_number(im: Image.Image, cx: int, cy: int) -> None:
	"""The small round number disc beside a door (v1 0:21, 0:30): blank, its number is not legible in the video."""
	ellipse(im, cx - 3, cy - 3, cx + 3, cy + 3, OUT)
	ellipse(im, cx - 2, cy - 2, cx + 2, cy + 2, B1)
	px(im, cx, cy, N4)


# ---------------------------------------------------------------------------------------------------------------
# Floor, wall tops and the 48 px wall faces.
# ---------------------------------------------------------------------------------------------------------------
FACE_H = 48


def floor_tiles(im: Image.Image, r: tuple[int, int, int, int]) -> None:
	"""Cream 60 cm glossy tiles (v1 0:33-0:58): 32 px tiles, thin grout, a soft sheen in each tile."""
	x0, y0, x1, y1 = r
	rect(im, x0, y0, x1, y1, N4)
	for x in range(x0 - x0 % 32, x1 + 1, 32):
		if x >= x0:
			rect(im, x, y0, x, y1, N3)
	for y in range(y0 - y0 % 32, y1 + 1, 32):
		if y >= y0:
			rect(im, x0, y, x1, y, N3)
	speckle(im, r, [E4, N3], 0.012, 7)


def ceiling_light(im: Image.Image, cx: int, cy: int) -> None:
	"""Reflection of a ceiling panel on the glossy floor (v1 0:33, 2:00): a short pale cross of grout-free tile."""
	rect(im, cx - 5, cy - 1, cx + 5, cy + 1, N4)
	rect(im, cx - 1, cy - 4, cx + 1, cy + 4, N4)
	px(im, cx - 6, cy, E4)
	px(im, cx + 6, cy, E4)


def granite_band(im: Image.Image, x0: int, y0: int, x1: int, y1: int, seed: int = 3) -> None:
	"""Black granite strip set in the floor (v2 0:15, 0:21; v1 2:10)."""
	rect(im, x0, y0, x1, y1, DS)
	speckle(im, (x0, y0, x1, y1), [OUT, N1], 0.12, seed)
	if y1 - y0 >= 3:
		rect(im, x0, y0, x1, y0, N1)


def mat(im: Image.Image, x0: int, y0: int, x1: int, y1: int, base, edge, seed: int = 5) -> None:
	rect(im, x0, y0, x1, y1, edge)
	rect(im, x0 + 2, y0 + 2, x1 - 2, y1 - 2, base)
	speckle(im, (x0 + 2, y0 + 2, x1 - 2, y1 - 2), [edge], 0.05, seed)
	frame(im, x0, y0, x1, y1, OUT)


def wall_top(im: Image.Image, x0: int, y0: int, x1: int, y1: int) -> None:
	"""A wall top seen from above: light cap, a lit upper-left edge, a shaded lower-right edge."""
	rect(im, x0, y0, x1, y1, N3)
	rect(im, x0, y0, x1, y0, N4)
	rect(im, x0, y0, x0, y1, N4)
	rect(im, x0, y1, x1, y1, N2)
	rect(im, x1, y0, x1, y1, N2)


def block_top(im: Image.Image, r: tuple[int, int, int, int], rim: int = 6) -> None:
	"""A closed block (rooms, stair wells): a light wall-top rim around a dark ceiling void."""
	x0, y0, x1, y1 = r
	rect(im, x0, y0, x1, y1, DS)
	speckle(im, r, [OUT], 0.03, x0 + y0)
	wall_top(im, x0, y0, x1, y0 + rim - 1)
	wall_top(im, x0, y0, x0 + rim - 1, y1)
	wall_top(im, x1 - rim + 1, y0, x1, y1)
	# Thin partition lines between the rooms under the roof, so a block reads as rooms, not a hole.
	for x in range(x0 + 128, x1 - 32, 128):
		rect(im, x, y0 + rim, x, y1 - FACE_H, N1)
	if y1 - y0 > 200:
		rect(im, x0 + rim, (y0 + y1 - FACE_H) // 2, x1 - rim, (y0 + y1 - FACE_H) // 2, N1)


def face_base(im: Image.Image, x0: int, x1: int, top: int, body, dado=None, skirting=N2) -> None:
	"""A 48 px wall face: shade under the ceiling, the body, an optional dado, the skirting."""
	rect(im, x0, top, x1, top + FACE_H - 1, body)
	rect(im, x0, top, x1, top + 2, DS)
	rect(im, x0, top + 3, x1, top + 3, N1)
	if dado:
		rect(im, x0, top + 30, x1, top + 43, dado)
		rect(im, x0, top + 30, x1, top + 30, N4)
	rect(im, x0, top + 44, x1, top + 47, skirting)
	rect(im, x0, top + 47, x1, top + 47, N1)


def wood_panels(im: Image.Image, x0: int, x1: int, top: int, base=W1, seam=K1, light=W2, step: int = 24) -> None:
	"""Red-brown wood panelling (v1 0:09, 1:26): vertical boards with dark seams, a lit upper edge."""
	rect(im, x0, top + 4, x1, top + 43, base)
	for x in range(x0, x1 + 1, step):
		rect(im, x, top + 4, x, top + 43, seam)
		rect(im, x + 1, top + 4, x + 1, top + 43, light)
	speckle(im, (x0, top + 4, x1, top + 43), [seam], 0.02, x0)


def glass_double_door(im: Image.Image, cx: int, top: int, label: str) -> None:
	"""White aluminium double door with frosted glass (v1 0:09, 1:30): 32 x 40, plate above."""
	x0 = cx - 16
	y0 = top + 4
	y1 = top + 45
	rect(im, x0 - 1, y0 - 1, x0 + 32, y1, OUT)
	rect(im, x0, y0, x0 + 31, y1, N4)
	for dx in (2, 17):
		rect(im, x0 + dx, y0 + 2, x0 + dx + 12, y0 + 17, C3)
		rect(im, x0 + dx, y0 + 20, x0 + dx + 12, y1 - 2, C3)
		rect(im, x0 + dx, y0 + 2, x0 + dx + 12, y0 + 2, N4)
		rect(im, x0 + dx + 1, y0 + 4, x0 + dx + 1, y0 + 12, N4)
		rect(im, x0 + dx, y0 + 18, x0 + dx + 12, y0 + 19, N3)
	rect(im, x0 + 15, y0, x0 + 16, y1, N3)
	rect(im, x0 + 13, y0 + 22, x0 + 14, y0 + 25, N1)
	rect(im, x0 + 17, y0 + 22, x0 + 18, y0 + 25, N1)
	plate(im, cx, top - 6, label)


def white_door(im: Image.Image, cx: int, top: int, label: str = "", disc: bool = True, with_plate: bool = True) -> None:
	"""White single door with a glass light (v1 1:33, v2 0:28), navy plate, round number disc."""
	x0 = cx - 9
	y0 = top + 8
	y1 = top + 45
	rect(im, x0 - 1, y0 - 1, x0 + 18, y1, OUT)
	rect(im, x0, y0, x0 + 17, y1, N4)
	rect(im, x0 + 2, y0 + 2, x0 + 15, y1, N3)
	rect(im, x0 + 4, y0 + 4, x0 + 13, y0 + 15, C2)
	rect(im, x0 + 5, y0 + 5, x0 + 7, y0 + 5, C3)
	rect(im, x0 + 13, y0 + 22, x0 + 14, y0 + 23, N1)
	if with_plate:
		plate(im, cx + 20, top + 10, label)
	if disc:
		round_number(im, cx + 20, top + 25)


def stair_alcove(im: Image.Image, x0: int, x1: int, y0: int, y1: int, label: str) -> None:
	"""A stair going up into the wall (v1 0:28, 1:12, 1:52): dark granite treads with light nosings, a stainless
	rail with ball newels, a wooden handrail on the wall side, a louvred window at the landing."""
	rect(im, x0, y0, x1, y1, N4)
	frame(im, x0, y0, x1, y1, OUT)
	n = (y1 - y0 - 6) // 6
	for i in range(n):
		ty = y1 - 1 - i * 6
		rect(im, x0 + 3, ty - 5, x1 - 3, ty, DS if i % 2 == 0 else OUT)
		rect(im, x0 + 3, ty - 5, x1 - 3, ty - 5, N1)
	rect(im, x0 + 3, y0 + 1, x1 - 3, y0 + 5, N3)          # landing
	for k in range(x0 + 8, x1 - 6, 4):                      # louvre window at the landing
		rect(im, k, y0 + 2, k + 2, y0 + 3, N4)
	rect(im, x1 - 5, y0 + 2, x1 - 4, y1, N3)               # stainless rail
	rect(im, x1 - 5, y0 + 2, x1 - 5, y1, N4)
	for y in range(y0 + 8, y1, 10):
		rect(im, x1 - 6, y, x1 - 3, y + 1, N2)
	rect(im, x1 - 6, y1 - 4, x1 - 3, y1 - 1, N4)            # ball newel
	rect(im, x0 + 1, y0 + 2, x0 + 2, y1, E2)                # wall handrail
	rect(im, x0 + 1, y0 + 2, x0 + 1, y1, E3)
	plate(im, (x0 + x1) // 2, y0 - 10 if y0 >= 26 else y0 + 2, label, B1)


def wc_door(im: Image.Image, cx: int, top: int) -> None:
	"""WC door (v1 1:10, photo 4): white door, transom light, blue sign."""
	white_door(im, cx, top, "WC", disc=False)


# --- north-wall faces (top = 16) and middle faces (top = 432) -----------------------------------------------
def face_pale_blue(im, x0, x1, top):
	"""The blue corridor (v1 1:33, v2 0:28): pale-blue walls, white doors, navy plates, round number discs."""
	face_base(im, x0, x1, top, C3, skirting=N2)
	for k, cx in enumerate(range(x0 + 48, x1 - 24, 96)):
		white_door(im, cx, top)
		if k % 2 == 0:   # a louvre vent high on the wall
			for y in range(top + 8, top + 16, 2):
				rect(im, cx + 40, y, cx + 56, y, N4)


def face_garden(im, x0, x1, top):
	"""The garden beyond the garden hall (v1 1:23, v2 0:19, 0:24): lawn, shrubs, trees, a black granite curb."""
	rect(im, x0, 0, x1, top + FACE_H - 1, V3)
	speckle(im, (x0, 0, x1, top + FACE_H - 1), [V4, V2], 0.10, 11)
	for k, cx in enumerate(range(x0 + 20, x1, 44)):   # trees seen from above
		r = 14 + (k * 5) % 7
		cy = 10 + (k * 7) % 14
		ellipse(im, cx - r, cy - r + 2, cx + r, cy + r + 2, V1)
		ellipse(im, cx - r + 1, cy - r, cx + r - 2, cy + r - 2, V2)
		ellipse(im, cx - r + 4, cy - r + 2, cx + r - 8, cy + 2, V3)
		speckle(im, (cx - r, cy - r, cx + r, cy + r), [V4], 0.03, k + 30)
	for cx in range(x0 + 6, x1 - 6, 12):              # hedge along the curb
		ellipse(im, cx - 7, top + 30, cx + 7, top + 44, V1)
		ellipse(im, cx - 6, top + 30, cx + 5, top + 41, V2)
		px(im, cx - 2, top + 33, V4)
	for cx in range(x0 + 14, x1 - 10, 36):            # purple orchids along the hedge (B3 is the palette's violet)
		for dx, dy in ((0, 0), (3, -2), (-3, -1), (1, 3)):
			px(im, cx + dx, top + 34 + dy, B3)
			px(im, cx + dx + 1, top + 34 + dy, B2)
	granite_band(im, x0, top + 44, x1, top + 47, 13)


def face_white_doors(im, x0, x1, top):
	"""The white double door at the garden end of the back corridor (v1 1:17)."""
	face_base(im, x0, x1, top, N4, dado=None)
	cx = (x0 + x1) // 2
	rect(im, cx - 18, top + 6, cx + 17, top + 45, OUT)
	rect(im, cx - 17, top + 7, cx + 16, top + 45, N4)
	for dx in (-15, 1):
		rect(im, cx + dx, top + 9, cx + dx + 13, top + 43, N3)
		rect(im, cx + dx + 2, top + 11, cx + dx + 11, top + 22, C3)
		rect(im, cx + dx + 2, top + 11, cx + dx + 4, top + 11, N4)
	rect(im, cx - 3, top + 26, cx - 2, top + 28, N1)
	rect(im, cx + 1, top + 26, cx + 2, top + 28, N1)


def face_wood(im, x0, x1, top):
	face_base(im, x0, x1, top, N4)
	wood_panels(im, x0, x1, top, E2, E1, E3, 20)


def face_hexagon(im, x0, x1, top):
	"""Wood wall with hexagon photo frames and a banner line (v1 1:04-1:08, 1:40-1:44)."""
	face_base(im, x0, x1, top, N4)
	wood_panels(im, x0, x1, top, E2, E1, E3, 24)
	cols = [B3, W3, V4, C3, W2, E4]
	k = 0
	for row, cy in enumerate((top + 16, top + 30)):
		for cx in range(x0 + 14 + (row % 2) * 9, x1 - 8, 18):
			poly(im, [(cx - 7, cy), (cx - 4, cy - 6), (cx + 4, cy - 6), (cx + 7, cy), (cx + 4, cy + 6), (cx - 4, cy + 6)], N4)
			poly(im, [(cx - 5, cy), (cx - 3, cy - 4), (cx + 3, cy - 4), (cx + 5, cy), (cx + 3, cy + 4), (cx - 3, cy + 4)], cols[k % len(cols)])
			px(im, cx - 2, cy - 2, N4)
			k += 1
	label = "DAN DAT TUONG LAI"
	if text_width(label) + 8 < x1 - x0:
		cx = (x0 + x1) // 2
		rect(im, cx - text_width(label) // 2 - 3, top + 5, cx + text_width(label) // 2 + 3, top + 11, W1)
		draw_text(im, cx - text_width(label) // 2, top + 6, label, N4)


def face_dark_uit(im, x0, x1, top):
	"""Dark feature wall with the big 3D letters U I T (v1 1:06-1:10)."""
	face_base(im, x0, x1, top, DS, skirting=OUT)
	rect(im, x0, top + 4, x1, top + 43, DS)
	speckle(im, (x0, top + 4, x1, top + 43), [OUT], 0.05, 17)
	# 3D letters: face B2, top/left light B3, extrusion B1 to the lower right.
	cx = (x0 + x1) // 2
	letters = {
		"U": [(0, 0, 4, 22), (12, 0, 16, 22), (0, 18, 16, 22)],
		"I": [(0, 0, 4, 22)],
		"T": [(0, 0, 16, 4), (6, 0, 10, 22)],
	}
	widths = {"U": 17, "I": 5, "T": 17}
	total = sum(widths.values()) + 12
	x = cx - total // 2
	y = top + 12
	for ch in "UIT":
		for lx0, ly0, lx1, ly1 in letters[ch]:
			rect(im, x + lx0 + 2, y + ly0 + 2, x + lx1 + 2, y + ly1 + 2, B1)
		for lx0, ly0, lx1, ly1 in letters[ch]:
			rect(im, x + lx0, y + ly0, x + lx1, y + ly1, B2)
			rect(im, x + lx0, y + ly0, x + lx1, y + ly0, B3)
			rect(im, x + lx0, y + ly0, x + lx0, y + ly1, B3)
		x += widths[ch] + 6
	for sx in (x0 + 10, x1 - 10):   # small spotlights
		rect(im, sx - 2, top + 4, sx + 1, top + 6, N2)
		px(im, sx, top + 7, W3)


def face_wc(im, x0, x1, top):
	face_base(im, x0, x1, top, N4, dado=N3)
	wc_door(im, (x0 + x1) // 2 - 8, top)


def face_lab_end(im, x0, x1, top):
	"""The end of the science corridor (v1 0:58-1:03): pale-blue wall, two white doors with glass lights, a dark
	double door with a glass transom, the green EXIT sign."""
	face_base(im, x0, x1, top, C3)
	white_door(im, x0 + 16, top, disc=False, with_plate=False)
	cx = (x0 + x1) // 2 + 8
	rect(im, cx - 15, top + 6, cx + 14, top + 45, OUT)
	rect(im, cx - 14, top + 7, cx + 13, top + 12, C2)
	rect(im, cx - 14, top + 13, cx + 13, top + 45, E1)
	rect(im, cx - 1, top + 13, cx, top + 45, OUT)
	rect(im, cx - 4, top + 26, cx - 3, top + 28, N3)
	rect(im, cx + 2, top + 26, cx + 3, top + 28, N3)
	white_door(im, x1 - 14, top, disc=False, with_plate=False)
	rect(im, cx - 9, top + 1, cx + 8, top + 7, OUT)      # EXIT sign
	rect(im, cx - 8, top + 2, cx + 7, top + 6, V2)
	draw_text(im, cx - 7, top + 2, "EXIT", N4)


def face_mural(im, x0, x1, top):
	"""The big UIT mural of the colourful-glass lobby (photo 3): a framed painting with the UIT logo."""
	face_base(im, x0, x1, top, N4)
	rect(im, x0 + 3, top + 5, x1 - 3, top + 42, OUT)
	rect(im, x0 + 4, top + 6, x1 - 4, top + 41, B3)
	rect(im, x0 + 4, top + 28, x1 - 4, top + 41, V3)
	for k in range(x0 + 4, x1 - 4, 10):
		ellipse(im, k - 6, top + 22, k + 8, top + 34, V2)
	rect(im, x0 + 4, top + 36, x1 - 4, top + 41, V2)
	cx = (x0 + x1) // 2
	rect(im, cx - 16, top + 9, cx + 16, top + 20, N4)
	draw_text(im, cx - 5, top + 12, "UIT", B1)
	ellipse(im, x1 - 22, top + 8, x1 - 12, top + 18, W3)


def face_colour_glass(im, x0, x1, top):
	"""The colourful glass partition (photo 3, v1 1:56): panes in pink, yellow, green and blue in white frames."""
	face_base(im, x0, x1, top, N4)
	cols = [W2, W3, V4, B3, C3, E4]
	for k, x in enumerate(range(x0 + 2, x1 - 2, 16)):
		c = cols[k % len(cols)]
		rect(im, x, top + 5, x + 13, top + 43, c)
		rect(im, x + 1, top + 6, x + 3, top + 6, N4)
		rect(im, x + 1, top + 7, x + 1, top + 18, N4)
		rect(im, x, top + 22, x + 13, top + 22, N3)
		rect(im, x + 14, top + 5, x + 15, top + 43, N3)


def face_reception(im, x0, x1, top):
	"""Behind the reception counter (v2 0:00-0:10): white shelving with files, a TV, a dark wall with a display
	cabinet."""
	face_base(im, x0, x1, top, N4)
	sx0, sx1 = x0 + 4, x0 + 64                         # white shelving
	rect(im, sx0, top + 6, sx1, top + 43, N3)
	frame(im, sx0, top + 6, sx1, top + 43, N2)
	for y in range(top + 6, top + 44, 9):
		rect(im, sx0, y, sx1, y, N2)
	cols = [B2, W2, C2, E3, V3, N1]
	k = 0
	for y in range(top + 8, top + 42, 9):
		for x in range(sx0 + 2, sx1 - 3, 5):
			rect(im, x, y, x + 2, y + 5 - (k % 2), cols[k % len(cols)])
			k += 1
	tx = sx1 + 8                                       # TV
	rect(im, tx, top + 8, tx + 26, top + 24, OUT)
	rect(im, tx + 1, top + 9, tx + 25, top + 23, C1)
	rect(im, tx + 2, top + 10, tx + 12, top + 11, C2)
	rect(im, tx + 12, top + 25, tx + 14, top + 28, N1)
	dx0 = tx + 34                                      # dark wall with a lit display cabinet
	rect(im, dx0, top + 4, x1, top + 43, DS)
	rect(im, dx0 + 4, top + 8, x1 - 4, top + 40, OUT)
	rect(im, dx0 + 5, top + 9, x1 - 5, top + 39, C1)
	for y in (top + 18, top + 29):
		rect(im, dx0 + 5, y, x1 - 5, y, N2)
	for k, x in enumerate(range(dx0 + 7, x1 - 7, 6)):
		rect(im, x, top + 13 + (k % 2), x + 2, top + 17, W3 if k % 3 == 0 else N4)
		rect(im, x, top + 24, x + 3, top + 28, E3 if k % 2 else B3)
	rect(im, dx0 + 6, top + 10, dx0 + 8, top + 10, C3)


def face_wood_box(im, x0, x1, top):
	"""The wood box with A118 and A116 (v1 0:08-0:11, 1:26-1:30, 2:04): red-brown panelling, white aluminium
	double doors with frosted glass and navy plates, a wall tablet, track spotlights, a red banner at the corner."""
	face_base(im, x0, x1, top, W1, skirting=K1)
	wood_panels(im, x0, x1, top, W1, K1, W2, 20)
	rect(im, x0, top + 4, x1, top + 4, N2)               # spotlight track
	for sx in range(x0 + 24, x1, 40):
		rect(im, sx - 2, top + 5, sx + 1, top + 7, OUT)
		px(im, sx, top + 8, W3)
	glass_double_door(im, DOORS["A118"][0], top, "A118")
	glass_double_door(im, DOORS["A116"][0], top, "A116")
	for d in ("A118", "A116"):                         # wall tablet beside each door
		tx = DOORS[d][0] + 22
		rect(im, tx, top + 18, tx + 5, top + 25, OUT)
		rect(im, tx + 1, top + 19, tx + 4, top + 24, C2)
	bx = x1 - 14                                       # red banner at the corner (v1 0:09)
	rect(im, bx, top + 6, bx + 11, top + 42, OUT)
	rect(im, bx + 1, top + 7, bx + 10, top + 41, W2)
	rect(im, bx + 1, top + 7, bx + 10, top + 10, W1)
	for y in range(top + 14, top + 38, 4):
		rect(im, bx + 3, y, bx + 8, y, N4)
	rect(im, x0, top + 4, x0 + 1, top + 47, K1)


def face_wood_posters(im, x0, x1, top):
	"""The porch side of the wood box (v1 0:12-0:13): wood panelling with framed poster boards."""
	face_base(im, x0, x1, top, W1, skirting=K1)
	wood_panels(im, x0, x1, top, W1, K1, W2, 20)
	cols = [W3, B3, C3, E4]
	for k, x in enumerate(range(x0 + 10, x1 - 24, 34)):
		rect(im, x, top + 8, x + 22, top + 38, OUT)
		rect(im, x + 1, top + 9, x + 21, top + 37, N4)
		rect(im, x + 3, top + 11, x + 19, top + 18, cols[k % 4])
		for y in range(top + 21, top + 35, 3):
			rect(im, x + 3, y, x + 15 - (y % 5), y, N2)


def face_wood_20nam(im, x0, x1, top):
	"""East corridor north side (v1 0:13-0:17, 1:40): wood panelling, the orange "20 năm UIT" poster, white
	framed notice boards."""
	face_base(im, x0, x1, top, N4)
	wood_panels(im, x0, x1, top, E2, E1, E3, 20)
	px0 = x0 + 16                                       # orange poster
	rect(im, px0, top + 7, px0 + 40, top + 40, OUT)
	rect(im, px0 + 1, top + 8, px0 + 39, top + 39, W3)
	rect(im, px0 + 1, top + 8, px0 + 39, top + 15, W2)
	draw_text(im, px0 + 4, top + 10, "20 NAM", N4)
	draw_text(im, px0 + 4, top + 18, "UIT", B1)
	for y in range(top + 26, top + 37, 3):
		rect(im, px0 + 4, y, px0 + 34, y, E4)
	for x in range(px0 + 56, x1 - 30, 44):             # white framed boards
		rect(im, x, top + 9, x + 30, top + 36, N4)
		frame(im, x, top + 9, x + 30, top + 36, OUT)
		rect(im, x + 3, top + 12, x + 27, top + 33, N3)
		for y in range(top + 14, top + 32, 4):
			rect(im, x + 5, y, x + 24, y + 1, (C2 if (x // 44) % 2 else W2) if y < top + 18 else N2)


def face_fire(im, x0, x1, top):
	"""Fire point by stair 1 (v1 0:27-0:29): red hose cabinet, alarm box, extinguishers on a stand."""
	face_base(im, x0, x1, top, N4, dado=N3)
	cx = x0 + 22
	rect(im, cx - 13, top + 8, cx + 12, top + 40, OUT)
	rect(im, cx - 12, top + 9, cx + 11, top + 39, W1)
	rect(im, cx - 10, top + 11, cx + 9, top + 37, W2)
	rect(im, cx - 6, top + 14, cx + 5, top + 18, N4)
	ellipse(im, cx - 6, top + 22, cx + 5, top + 33, W1)
	ellipse(im, cx - 3, top + 25, cx + 2, top + 30, W2)
	rect(im, x1 - 16, top + 10, x1 - 9, top + 17, OUT)   # alarm box
	rect(im, x1 - 15, top + 11, x1 - 10, top + 16, W2)
	px(im, x1 - 13, top + 13, N4)
	for ex in (x1 - 20, x1 - 12):                       # extinguishers on the floor stand
		rect(im, ex, top + 30, ex + 5, top + 45, OUT)
		rect(im, ex + 1, top + 31, ex + 4, top + 45, W2)
		rect(im, ex + 1, top + 31, ex + 1, top + 44, W3)
		rect(im, ex + 1, top + 29, ex + 3, top + 30, OUT)


FACE_DRAW = {
	"pale_blue": face_pale_blue, "garden": face_garden, "white_doors": face_white_doors, "wood": face_wood,
	"hexagon": face_hexagon, "dark_uit": face_dark_uit, "wc": face_wc, "lab_end": face_lab_end,
	"mural": face_mural, "colour_glass": face_colour_glass, "reception_wall": face_reception,
	"wood_box": face_wood_box, "wood_posters": face_wood_posters, "wood_20nam": face_wood_20nam, "fire": face_fire,
}


# --- the south edge (y 656-703) ---------------------------------------------------------------------------------
def outside_paving(im, x0, x1, y0, y1, seed=21):
	"""The paved yard outside (v1 0:00-0:07): grey stone slabs, dappled tree shade."""
	rect(im, x0, y0, x1, y1, N3)
	for y in range(y0, y1 + 1, 12):
		rect(im, x0, y, x1, y, N2)
	for x in range(x0 - x0 % 24, x1 + 1, 24):
		if x >= x0:
			rect(im, x, y0, x, y1, N2)
	speckle(im, (x0, y0, x1, y1), [N2, N4], 0.05, seed)
	for k, cx in enumerate(range(x0 + 10, x1, 30)):     # leaf shade
		ellipse(im, cx - 9, y0 + 6 + (k * 7) % 18, cx + 7, y0 + 14 + (k * 7) % 18, N2)


def south_wall_top(im, x0, x1):
	wall_top(im, x0, SOUTH_EDGE_Y, x1, SOUTH_EDGE_Y + 15)


def south_room_door(im, cx, label, gate=False):
	"""A room on the south side of the east corridor, seen on the wall top (game convention, as Tòa C): a door slot,
	a navy plate; A113 and A111 keep their old wooden folding gates in front of the glass (v1 0:17-0:21)."""
	y = SOUTH_EDGE_Y
	rect(im, cx - 16, y + 2, cx + 15, y + 13, N2)
	rect(im, cx - 14, y + 5, cx + 13, y + 9, C1)
	rect(im, cx - 14, y + 5, cx + 13, y + 5, C3)
	if gate:
		for x in range(cx - 15, cx + 15, 3):
			rect(im, x, y + 3, x + 1, y + 12, E3)
			px(im, x, y + 7, E1)
	plate(im, cx + 28, y + 3, label)


def draw_south_edge(im):
	y0 = SOUTH_EDGE_Y
	for x0, x1, kind, _ in SOUTH_SEGMENTS:
		if kind == "railing":
			outside_paving(im, x0, x1, y0, FLOOR_H - 1, 23)
			granite_band(im, x0, y0, x1, y0 + 3)
			rect(im, x0, y0 + 6, x1, y0 + 7, OUT)           # black railing (photo 4)
			for x in range(x0 + 2, x1, 8):
				rect(im, x, y0 + 6, x, y0 + 14, OUT)
		elif kind == "wall":
			outside_paving(im, x0, x1, y0 + 16, FLOOR_H - 1, 25)
			south_wall_top(im, x0, x1)
		elif kind == "front_door":
			rect(im, x0, y0, x1, FLOOR_H - 1, N1)            # threshold and the drive outside
			granite_band(im, x0, y0, x1, y0 + 5, 27)
			outside_paving(im, x0, x1, y0 + 6, FLOOR_H - 1, 29)
			for x in (x0, x1 - 3):                           # glass jambs
				rect(im, x, y0, x + 3, y0 + 15, C2)
				rect(im, x, y0, x + 1, y0 + 15, C3)
		elif kind == "louvre_glass":
			outside_paving(im, x0, x1, y0 + 16, FLOOR_H - 1, 31)
			rect(im, x0, y0, x1, y0 + 15, C1)                # glass facade seen from above, louvre fins
			for x in range(x0, x1 + 1, 6):
				rect(im, x, y0, x + 1, y0 + 15, N4)
			rect(im, x0, y0, x1, y0, N2)
			rect(im, x0, y0 + 15, x1, y0 + 15, OUT)
		elif kind == "steps":
			for i, y in enumerate(range(y0, FLOOR_H, 8)):    # dark granite steps, yellow-black nosings (v1 0:07)
				rect(im, x0, y, x1, y + 7, DS if i % 2 == 0 else OUT)
				speckle(im, (x0, y, x1, y + 7), [N1], 0.05, 40 + i)
				for x in range(x0, x1 + 1, 8):
					rect(im, x, y, x + 3, y + 1, W3)
					rect(im, x + 4, y, x + 7, y + 1, OUT)
			rect(im, x0 - 2, y0, x0 - 1, FLOOR_H - 1, N1)
			rect(im, x1 + 1, y0, x1 + 2, FLOOR_H - 1, N1)
		elif kind == "curb":
			outside_paving(im, x0, x1, y0 + 4, FLOOR_H - 1, 33)
			granite_band(im, x0, y0, x1, y0 + 3, 35)
		elif kind == "porch_open":
			outside_paving(im, x0, x1, y0 + 4, FLOOR_H - 1, 37)
			granite_band(im, x0, y0, x1, y0 + 3, 39)
		elif kind == "rooms_south":
			rect(im, x0, y0, x1, FLOOR_H - 1, DS)
			speckle(im, (x0, y0 + 16, x1, FLOOR_H - 1), [OUT], 0.03, 41)
			south_wall_top(im, x0, x1)
	for name in ("A113", "A111", "A109"):
		south_room_door(im, DOORS[name][0], name, gate=name in ("A113", "A111"))


def side_wall_strip(im, x, y0, y1, toward: int, kind: str) -> None:
	"""The inner edge of a wall running north-south (3/4 view sees only its top): a narrow strip in the corridor's
	wall colour with poster chips, so the poster corridors read (a game convention)."""
	x0, x1 = (x, x + 3) if toward > 0 else (x - 3, x)
	base, chip = (E1, [N4, C3, W3, N4]) if kind in ("wood", "hex") else (C2, [N4])
	rect(im, x0, y0, x1, y1, base)
	for k, y in enumerate(range(y0 + 6, y1 - 10, 22)):
		rect(im, x0, y, x1, y + 12, chip[k % len(chip)])


def block_north_doors(im):
	"""Doors on the north side of the blocks, seen on their wall top (game convention): the A116/A118 doors on the
	garden-hall side (v1 1:26-1:30) and blank room doors along the blue and back corridors."""
	y = 160
	for name in ("A118", "A116"):
		cx = DOORS[name][0] + 8
		rect(im, cx - 14, y, cx + 13, y + 5, N2)
		rect(im, cx - 12, y + 1, cx + 11, y + 3, C3)
		plate(im, cx, y + 8, name)
	for cx in (176, 304, 448, 1040, 1168, 1296, 1424):
		rect(im, cx - 10, y, cx + 9, y + 5, N2)
		rect(im, cx - 8, y + 1, cx + 7, y + 3, C2)
		plate(im, cx, y + 8, "")


def build_ground() -> Image.Image:
	im = new_img(FLOOR_W, FLOOR_H, DS)
	speckle(im, (0, 0, FLOOR_W - 1, FLOOR_H - 1), [OUT], 0.02, 1)
	for name, r in FLOORS.items():
		if name not in ("steps", "front_door"):
			floor_tiles(im, r)
	# Outer wall tops.
	wall_top(im, 0, 8, FLOOR_W - 1, 15)
	wall_top(im, 0, 8, 15, SOUTH_EDGE_Y - 1)
	wall_top(im, FLOOR_W - 16, 8, FLOOR_W - 1, SOUTH_EDGE_Y - 1)
	for r in BLOCKS.values():
		block_top(im, r)
	# Faces.
	for x0, x1, kind, _ in NORTH_SEGMENTS:
		if kind == "stair":
			face_base(im, x0, x1, NORTH_FACE[0], N4)
		else:
			FACE_DRAW[kind](im, x0, x1, NORTH_FACE[0])
	for x0, x1, kind, _ in MID_SEGMENTS:
		if kind == "stair":
			face_base(im, x0, x1, MID_FACE[0], N4)
		else:
			FACE_DRAW[kind](im, x0, x1, MID_FACE[0])
	jx0, jy0, jx1, jy1 = BLOCKS["science_jog"]           # the jog: a short wood face
	face_base(im, jx0, jx1, jy1 - FACE_H + 1, N4)
	wood_panels(im, jx0, jx1, jy1 - FACE_H + 1, E2, E1, E3, 16)
	for sx0, sy0, sx1, sy1 in STAIRS.values():
		stair_alcove(im, sx0, sx1, sy0, sy1, "THANG")
	# Room 123 on the west corridor (v1 1:48): a door slot in the block's west wall top with its plate.
	dx, dy, _ = DOORS["P123"]
	rect(im, dx + 1, dy - 14, dx + 5, dy + 13, N2)
	rect(im, dx + 2, dy - 12, dx + 4, dy + 11, C3)
	plate(im, dx + 20, dy - 4, "123")
	block_north_doors(im)
	# Side-wall strips along the corridors that run north-south.
	side_wall_strip(im, 16, 176, 470, +1, "hex")
	side_wall_strip(im, 111, 176, 380, -1, "wood")
	side_wall_strip(im, 1471, 176, 296, -1, "wood")
	side_wall_strip(im, 1471, 384, 426, -1, "wood")
	side_wall_strip(im, 1583, 176, 470, -1, "wood")
	side_wall_strip(im, 559, 176, 426, -1, "plain")
	side_wall_strip(im, 640, 176, 426, +1, "wood")
	draw_south_edge(im)
	# Floor details: granite strips, mats, light reflections.
	rect(im, 656, 512, 671, 655, N2)                      # the grey granite strip that leads to the piano (v2 0:21)
	speckle(im, (656, 512, 671, 655), [N1, N3], 0.12, 51)
	rect(im, 656, 512, 656, 655, N1)
	rect(im, 671, 512, 671, 655, N1)
	granite_band(im, 352, 592, 639, 595, 53)              # across the main lobby (v2 0:15)
	granite_band(im, 352, 64, 767, 67, 55)                # the garden-hall edge (v2 0:19)
	mat(im, 744, 628, 855, 653, W1, W2, 57)               # red mat at the top of the steps (v1 0:08)
	mat(im, 452, 630, 507, 653, W1, W2, 59)               # red mat inside the front opening (v2 0:15)
	mat(im, 1420, 64, 1447, 73, V2, V1, 61)               # green mat at the WC (v1 1:10)
	mat(im, 1516, 64, 1547, 73, V2, V1, 63)               # green mat at the lab door (v1 1:03)
	mat(im, 372, 480, 399, 489, C1, B1, 65)               # dark-blue mat at the lobby WC (v2 0:00)
	for cx, cy in ((1528, 220), (1528, 420), (64, 240), (64, 400), (1200, 560), (1340, 600), (232, 600), (900, 600)):
		ceiling_light(im, cx, cy)
	return im


# ---------------------------------------------------------------------------------------------------------------
# Y-sorted props. Each sprite's bottom row is its foot line; the scene puts the sprite at offset (-w/2, -h).
# ---------------------------------------------------------------------------------------------------------------
def build_piano() -> Image.Image:
	"""Upright piano against the wood box (v1 2:06, v2 0:21): dark body, red cover with a cream scalloped fringe,
	a vase of flowers on top, white keys, pedals."""
	im = new_img(40, 44)
	rect(im, 2, 12, 37, 43, OUT)
	rect(im, 3, 13, 36, 42, K1)
	rect(im, 4, 14, 8, 41, E1)                          # lit left side
	rect(im, 3, 6, 36, 12, W1)                          # cover over the top
	rect(im, 3, 6, 36, 6, W2)
	for x in range(3, 37, 4):                           # scalloped fringe
		rect(im, x, 13, x + 2, 14, E4)
		px(im, x + 1, 15, E4)
	rect(im, 6, 25, 33, 29, N4)                         # keyboard
	for x in range(8, 33, 3):
		px(im, x, 25, OUT)
		px(im, x, 26, OUT)
	rect(im, 5, 29, 34, 30, OUT)
	rect(im, 6, 31, 33, 31, E1)
	rect(im, 15, 40, 16, 42, W3)                        # pedals
	rect(im, 19, 40, 20, 42, W3)
	rect(im, 23, 40, 24, 42, W3)
	rect(im, 26, 1, 31, 6, N4)                          # vase and flowers
	rect(im, 27, 2, 30, 6, C3)
	for dx, dy, c in ((-1, -1, W3), (1, -2, W2), (3, -1, B3), (5, -2, W3), (2, 0, V2), (6, 0, V2)):
		px(im, 26 + dx, 1 + dy if 1 + dy >= 0 else 0, c)
	return outline_prop(im)


def build_piano_bench() -> Image.Image:
	im = new_img(20, 12)
	rect(im, 1, 1, 18, 5, K1)
	rect(im, 1, 1, 18, 1, E1)
	rect(im, 2, 6, 3, 11, OUT)
	rect(im, 16, 6, 17, 11, OUT)
	rect(im, 2, 6, 2, 10, E1)
	return outline_prop(im)


def build_reception_counter() -> Image.Image:
	"""The dark-wood L-shaped reception counter (v2 0:00-0:10): top and front, the return toward the wall."""
	im = new_img(80, 34)
	rect(im, 1, 1, 14, 33, E1)                          # the return (west leg), seen from above and front
	rect(im, 1, 1, 14, 3, E2)
	rect(im, 1, 14, 78, 18, E2)                         # counter top
	rect(im, 1, 14, 78, 14, E3)
	rect(im, 1, 19, 78, 33, K1)                         # front
	for x in range(10, 78, 14):
		rect(im, x, 21, x, 31, E1)
	rect(im, 1, 31, 78, 33, OUT)
	rect(im, 50, 10, 60, 13, N3)                        # monitor on the counter, seen from behind
	rect(im, 54, 13, 56, 14, N1)
	rect(im, 26, 11, 32, 13, N4)                        # papers
	return outline_prop(im)


def build_long_table_set() -> Image.Image:
	"""Long wooden table with a bench on each side (photo 3): the far bench, the table, the near bench."""
	im = new_img(72, 40)
	rect(im, 2, 2, 69, 6, E1)                           # far bench
	rect(im, 2, 2, 69, 3, E2)
	rect(im, 4, 10, 67, 25, E2)                         # table top
	rect(im, 4, 10, 67, 11, E3)
	rect(im, 4, 26, 67, 28, E1)
	rect(im, 6, 29, 8, 32, OUT)
	rect(im, 63, 29, 65, 32, OUT)
	rect(im, 2, 31, 69, 35, E2)                         # near bench
	rect(im, 2, 31, 69, 32, E3)
	rect(im, 2, 36, 69, 37, E1)
	rect(im, 4, 38, 5, 39, OUT)
	rect(im, 66, 38, 67, 39, OUT)
	rect(im, 14, 14, 21, 18, N4)                        # a lunch box and a cup left on the table
	rect(im, 45, 15, 47, 18, C3)
	return outline_prop(im)


def build_armchair() -> Image.Image:
	"""Dark wooden armchair (v1 2:04)."""
	im = new_img(16, 20)
	rect(im, 2, 1, 13, 9, E1)
	rect(im, 3, 2, 12, 8, W1)
	rect(im, 1, 8, 14, 14, E1)
	rect(im, 3, 9, 12, 13, W1)
	rect(im, 3, 9, 12, 9, W2)
	rect(im, 1, 15, 2, 19, OUT)
	rect(im, 13, 15, 14, 19, OUT)
	return outline_prop(im)


def build_column_blue() -> Image.Image:
	"""Square column clad in blue (photo 4, v1 0:12-0:13)."""
	im = new_img(14, 60)
	rect(im, 0, 0, 13, 59, C2)
	rect(im, 0, 0, 5, 59, C3)
	rect(im, 11, 0, 13, 59, C1)
	rect(im, 0, 0, 13, 2, N4)
	rect(im, 0, 55, 13, 59, DS)
	return outline_prop(im)


def build_mailbox_cabinet() -> Image.Image:
	"""Wooden pigeon-hole cabinet (v1 1:31, v2 0:23): about 6 x 5 small doors."""
	im = new_img(24, 44)
	rect(im, 0, 0, 23, 43, E2)
	rect(im, 0, 0, 23, 1, E3)
	for r in range(6):
		for c in range(4):
			x = 2 + c * 5
			y = 4 + r * 6
			rect(im, x, y, x + 3, y + 4, E1)
			px(im, x + 3, y + 2, E4)
	rect(im, 0, 40, 23, 43, E1)
	return outline_prop(im)


def build_standee() -> Image.Image:
	"""Roll-up banner (v1 1:31, v2 0:23)."""
	im = new_img(16, 40)
	rect(im, 2, 0, 13, 35, N4)
	rect(im, 2, 0, 13, 9, B1)
	rect(im, 3, 3, 12, 4, N4)
	rect(im, 3, 12, 12, 20, B3)
	for y in range(23, 33, 3):
		rect(im, 4, y, 11, y, N2)
	rect(im, 1, 36, 14, 39, N2)
	return outline_prop(im)


def build_a_frame_sign() -> Image.Image:
	"""Glass A-frame sign in the east corridor (v1 0:17)."""
	im = new_img(14, 22)
	poly(im, [(2, 21), (6, 0), (8, 0), (12, 21)], N3)
	rect(im, 4, 4, 10, 17, C3)
	rect(im, 5, 6, 9, 7, B1)
	rect(im, 5, 10, 9, 10, N1)
	rect(im, 5, 13, 8, 13, N1)
	return outline_prop(im)


def build_orchid_pot() -> Image.Image:
	"""Purple orchids in a white pot (v1 1:23)."""
	im = new_img(12, 22)
	rect(im, 2, 14, 9, 21, N4)
	rect(im, 2, 14, 9, 15, N3)
	rect(im, 8, 16, 9, 21, N3)
	for x0, y0 in ((1, 9), (6, 10), (3, 6)):
		rect(im, x0, y0, x0 + 4, y0 + 2, V2)
	rect(im, 5, 2, 5, 9, V1)
	for x, y in ((3, 1), (6, 2), (4, 4), (7, 5), (2, 3), (8, 1)):
		px(im, x, y, B3)
		px(im, x + 1, y, B2)
	return outline_prop(im)


def build_blackboard() -> Image.Image:
	"""Black notice board on legs at the garden hall (v1 1:23)."""
	im = new_img(30, 30)
	rect(im, 0, 0, 29, 20, E1)
	rect(im, 2, 2, 27, 18, DS)
	for y, w in ((5, 18), (9, 22), (13, 14)):
		rect(im, 5, y, 5 + w, y, N3)
	rect(im, 3, 21, 4, 29, E1)
	rect(im, 25, 21, 26, 29, E1)
	return outline_prop(im)


def build_bins_black() -> Image.Image:
	"""Three black bins (v1 1:23, v2 0:24)."""
	im = new_img(40, 20)
	for x in (1, 14, 27):
		rect(im, x, 3, x + 11, 19, OUT)
		rect(im, x + 1, 4, x + 10, 19, DS)
		rect(im, x + 1, 4, x + 3, 19, N1)
		rect(im, x, 1, x + 11, 3, DS)
		rect(im, x + 4, 7, x + 7, 9, N2)
	return outline_prop(im)


def build_directory_board() -> Image.Image:
	"""Floor directory board in the back corridor (v1 1:12)."""
	im = new_img(26, 40)
	rect(im, 1, 0, 24, 31, N3)
	rect(im, 3, 2, 22, 29, B1)
	for y in range(5, 28, 4):
		rect(im, 5, y, 20 - (y % 6), y, N4)
	rect(im, 11, 32, 14, 37, N2)
	rect(im, 6, 37, 19, 39, N1)
	return outline_prop(im)


def build_poster_stand() -> Image.Image:
	"""A0 research poster on a stand (v1 0:33-0:58, 1:40)."""
	im = new_img(22, 40)
	rect(im, 1, 0, 20, 31, N4)
	rect(im, 3, 2, 18, 6, B1)
	rect(im, 3, 8, 10, 15, C3)
	rect(im, 12, 8, 18, 15, W3)
	for y in range(18, 29, 3):
		rect(im, 3, y, 18 - (y % 4), y, N2)
	rect(im, 4, 32, 5, 39, N1)
	rect(im, 16, 32, 17, 39, N1)
	return outline_prop(im)


def build_bench_stone() -> Image.Image:
	"""Bench by the WC corner opening (photo 4)."""
	im = new_img(36, 16)
	rect(im, 0, 2, 35, 8, N3)
	rect(im, 0, 2, 35, 3, N4)
	rect(im, 0, 9, 35, 10, N2)
	rect(im, 3, 11, 7, 15, N2)
	rect(im, 28, 11, 32, 15, N2)
	return outline_prop(im)


PROP_BUILDERS = {
	"piano": build_piano, "piano_bench": build_piano_bench, "reception_counter": build_reception_counter,
	"long_table_set": build_long_table_set, "armchair": build_armchair, "column_blue": build_column_blue,
	"mailbox_cabinet": build_mailbox_cabinet, "standee": build_standee, "a_frame_sign": build_a_frame_sign,
	"orchid_pot": build_orchid_pot, "blackboard": build_blackboard, "bins_black": build_bins_black,
	"directory_board": build_directory_board, "poster_stand": build_poster_stand, "bench_stone": build_bench_stone,
}


def outputs() -> dict[str, Image.Image]:
	import toa_a_f2   # floor 2 (PD-093); imported here because it imports this module

	files = {"toa_a_f1_ground_v01.png": build_ground()}
	for name, builder in PROP_BUILDERS.items():
		files[f"prop_toa_a_{name}_v01.png"] = builder()
	files.update(toa_a_f2.outputs())
	return files


def composite(files: dict[str, Image.Image]) -> Image.Image:
	"""The ground with every prop at its foot point, in Y order: the review of the whole floor."""
	im = files["toa_a_f1_ground_v01.png"].copy()
	items = []
	for name, pts in PROPS.items():
		for x, y in pts:
			items.append((y, x, files[f"prop_toa_a_{name}_v01.png"]))
	for y, x, spr in sorted(items, key=lambda t: t[0]):
		im.alpha_composite(spr, (x - spr.width // 2, y - spr.height))
	return im


def validate(name: str, im: Image.Image) -> None:
	for r, g, b, a in set(im.convert("RGBA").get_flattened_data()):
		if a not in (0, 255):
			raise SystemExit(f"{name}: half-transparent pixel a={a}")
		if a == 255 and (r, g, b, 255) not in PALETTE:
			raise SystemExit(f"{name}: colour #{r:02x}{g:02x}{b:02x} not in upl_core_v1")


def self_check() -> None:
	"""Layout sanity: everything the scene stands on is on walkable floor, spawns are clear of the exits."""
	def on_floor(x, y):
		return any(r[0] <= x <= r[2] and r[1] <= y <= r[3] for r in FLOORS.values())

	assert FLOOR_W <= 2048 and FLOOR_H <= 2048
	for name, (x, y, _) in SPAWNS.items():
		assert on_floor(x, y), name
		for ex, ey in EXITS.values():
			assert abs(x - ex) + abs(y - ey) > 32, (name, ex, ey)
	for name, (x, y) in list(EXITS.items()) + list(NPCS.items()):
		assert on_floor(x, y), name
	for name, pts in PROPS.items():
		for x, y in pts:
			assert on_floor(x, y - 1), (name, x, y)


def png_bytes(im: Image.Image) -> bytes:
	buf = io.BytesIO()
	im.save(buf, "PNG", optimize=False)
	return buf.getvalue()


# ---------------------------------------------------------------------------------------------------------------
# Greybox review (Checkpoint 1): not a game asset.
# ---------------------------------------------------------------------------------------------------------------
_FONT_PATHS = [
	"/System/Library/Fonts/Supplemental/Arial.ttf",
	"/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
	"C:/Windows/Fonts/arial.ttf",
]


def _font(size: int) -> ImageFont.ImageFont:
	for path in _FONT_PATHS:
		if os.path.exists(path):
			return ImageFont.truetype(path, size)
	return ImageFont.load_default()


FACE_TINT = {
	"pale_blue": (139, 187, 193), "garden": (82, 122, 73), "white_doors": (238, 229, 207), "stair": (105, 106, 106),
	"wood": (152, 112, 81), "hexagon": (196, 154, 108), "dark_uit": (63, 63, 85), "wc": (53, 86, 107),
	"lab_end": (139, 187, 193), "mural": (127, 160, 230), "colour_glass": (229, 172, 105),
	"reception_wall": (199, 199, 179), "wood_box": (145, 75, 75), "wood_posters": (152, 112, 81),
	"wood_20nam": (196, 108, 86), "fire": (196, 108, 86),
	"railing": (34, 32, 52), "wall": (63, 63, 85), "front_door": (85, 137, 153), "louvre_glass": (139, 187, 193),
	"steps": (63, 63, 85), "curb": (105, 106, 106), "porch_open": (164, 187, 114), "rooms_south": (238, 229, 207),
}


def build_layout_review(scale: int) -> Image.Image:
	s = scale
	im = Image.new("RGB", (FLOOR_W * s, FLOOR_H * s), (34, 32, 52))
	d = ImageDraw.Draw(im)

	def box(r, fill, outline=None, width=1):
		x0, y0, x1, y1 = r
		d.rectangle([x0 * s, y0 * s, (x1 + 1) * s - 1, (y1 + 1) * s - 1], fill=fill, outline=outline, width=width)

	# Outside strip below the south edge.
	box((0, SOUTH_EDGE_Y, FLOOR_W - 1, FLOOR_H - 1), (113, 147, 107))
	for r in FLOORS.values():
		box(r, (238, 229, 207))
	for x in range(0, FLOOR_W, 16):
		d.line([(x * s, 64 * s), (x * s, SOUTH_EDGE_Y * s)], fill=(222, 214, 192))
	for y in range(64, SOUTH_EDGE_Y, 16):
		d.line([(0, y * s), (FLOOR_W * s, y * s)], fill=(222, 214, 192))
	for r in FLOORS.values():
		box(r, None, (199, 199, 179))
	for r in BLOCKS.values():
		box(r, (63, 63, 85), (34, 32, 52))
	for x0, x1, kind, _ in NORTH_SEGMENTS:
		box((x0, NORTH_FACE[0], x1, NORTH_FACE[1]), FACE_TINT[kind], (34, 32, 52))
	for x0, x1, kind, _ in MID_SEGMENTS:
		box((x0, MID_FACE[0], x1, MID_FACE[1]), FACE_TINT[kind], (34, 32, 52))
	box((1472, 352, 1503, 379), FACE_TINT["wood"], (34, 32, 52))
	for x0, x1, kind, _ in SOUTH_SEGMENTS:
		if kind in ("steps", "front_door"):
			continue
		box((x0, SOUTH_EDGE_Y, x1, SOUTH_EDGE_Y + 15), FACE_TINT[kind], (34, 32, 52))
	for y in range(660, 704, 8):
		d.line([(720 * s, y * s), (880 * s - 1, y * s)], fill=(229, 172, 105), width=s)
	for r in STAIRS.values():
		box(r, (155, 156, 145), (34, 32, 52))
		for y in range(r[1] + 4, r[3], 8):
			d.line([(r[0] * s + 2, y * s), ((r[2] + 1) * s - 3, y * s)], fill=(105, 106, 106), width=s)
	for name, (x, y, _) in DOORS.items():
		box((x - 12, y - 3, x + 11, y + 3), (85, 137, 153), (34, 32, 52))
	for name, pts in PROPS.items():
		w, h = PROP_SIZES[name]
		for x, y in pts:
			box((x - w // 2, y - h, x + w // 2 - 1, y - 1), (196, 154, 108), (34, 32, 52))
	for name, (x, y) in NPCS.items():
		d.ellipse([(x - 6) * s, (y - 14) * s, (x + 6) * s, y * s], fill=(15, 44, 150))
	for name, (x, y, r) in LOCATIONS.items():
		d.ellipse([(x - r) * s, (y - r) * s, (x + r) * s, (y + r) * s], outline=(9, 84, 211), width=s)
	for name, (x, y) in EXITS.items():
		box((x - 24, y - 8, x + 23, y + 7), (113, 147, 107), (54, 91, 61), 2)
	for name, (x, y, _) in SPAWNS.items():
		d.ellipse([(x - 4) * s, (y - 4) * s, (x + 4) * s, (y + 4) * s], fill=(145, 75, 75))

	small = _font(7 * s)
	mid = _font(9 * s)
	big = _font(11 * s)

	def label(x, y, text, font, fill=(34, 32, 52), bg=None, anchor="mm"):
		if bg:
			bb = d.textbbox((x * s, y * s), text, font=font, anchor=anchor)
			d.rectangle([bb[0] - 2, bb[1] - 1, bb[2] + 2, bb[3] + 1], fill=bg)
		d.text((x * s, y * s), text, font=font, fill=fill, anchor=anchor)

	for x0, x1, _, text in NORTH_SEGMENTS:
		if text:
			label((x0 + x1) / 2, 40, text, small, (238, 229, 207), (34, 32, 52))
	for x0, x1, _, text in MID_SEGMENTS:
		if text:
			label((x0 + x1) / 2, 456, text, small, (238, 229, 207), (34, 32, 52))
	for x0, x1, _, text in SOUTH_SEGMENTS:
		if text:
			label((x0 + x1) / 2, 688, text, small, (238, 229, 207), (34, 32, 52))
	for x, y, text in ZONE_LABELS:
		label(x, y, text, big, (238, 229, 207) if 160 <= y < 432 and not (560 <= x < 640) else (34, 32, 52))
	for name, (x, y, side) in DOORS.items():
		label(x, y - 8 if side != "south" else y - 10, name.replace("P123", "P.123").replace("WC_N", "WC").replace("WC_S", "WC"),
				small, (238, 229, 207), (15, 44, 150))
	for name, (x, y) in NPCS.items():
		label(x, y + 7, name, small, (15, 44, 150))
	for name, (x, y) in EXITS.items():
		label(x, y, "Ra quảng trường" if name == "ExitDoor" else "Cửa sau ra campus", small, (238, 229, 207), (54, 91, 61))
	for num, x, y, text in VIDEO_ROUTE:
		d.ellipse([(x - 9) * s, (y - 9) * s, (x + 9) * s, (y + 9) * s], fill=(145, 75, 75), outline=(238, 229, 207), width=s)
		label(x, y, num, mid, (238, 229, 207))
	return _with_legend(im, s)


LEGEND_NOTES = [
	"Ô màu ở mép trên mỗi khối là mặt tường nhìn thấy (góc nhìn 3/4); khối tối là phòng đóng hoặc lòng cầu thang.",
	"Nền kem đi được, lưới 16 px (1 m khoảng 18 px). Ô nâu là đồ đạc, chấm xanh là An và Huy, vòng xanh là vùng địa điểm.",
	"Đã thấy trong video: 1 → 8 (sảnh piano, hiên, HL đông, HL khoa học, HL sau) và 13 → 15 (kính màu, góc đàn, sảnh chính).",
	"Suy luận, cần xác nhận: sảnh chính nằm sát sảnh piano; lối đi cạnh hộp gỗ lên sảnh vườn (v2 0:20-0:24);",
	"thứ tự 9 → 12 ở phía tây (sảnh vườn, HL xanh, HL tây, thang 3) và việc sảnh kính màu nằm ở góc tây nam.",
]


def _with_legend(im: Image.Image, s: int) -> Image.Image:
	route = [f"{num}. {text}" for num, _, _, text in VIDEO_ROUTE]
	cols = 4
	rows = (len(route) + cols - 1) // cols
	line_h = 12 * s
	pad = 8 * s
	h = pad * 2 + line_h * (rows + len(LEGEND_NOTES) + 1)
	out = Image.new("RGB", (im.width, im.height + h), (238, 229, 207))
	out.paste(im, (0, 0))
	d = ImageDraw.Draw(out)
	f = _font(9 * s)
	y = im.height + pad
	d.text((pad, y), "Lộ trình trong video (số tròn đỏ trên bản đồ):", font=f, fill=(34, 32, 52))
	y += line_h
	col_w = im.width // cols
	for i, text in enumerate(route):
		d.text((pad + (i // rows) * col_w, y + (i % rows) * line_h), text, font=f, fill=(34, 32, 52))
	y += rows * line_h
	for text in LEGEND_NOTES:
		d.text((pad, y), text, font=f, fill=(34, 32, 52))
		y += line_h
	return out


def write_layout_review() -> None:
	os.makedirs(REVIEW_DIR, exist_ok=True)
	build_layout_review(1).save(os.path.join(REVIEW_DIR, "toa_a_f1_layout_1x.png"))
	build_layout_review(2).save(os.path.join(REVIEW_DIR, "toa_a_f1_layout_2x.png"))
	with open(os.path.join(REVIEW_DIR, "toa_a_f1_placements.json"), "w", encoding="utf-8") as fh:
		json.dump(placements(), fh, ensure_ascii=False, indent=1)
		fh.write("\n")
	legend = [f"{num}. {text}" for num, _, _, text in VIDEO_ROUTE]
	with open(os.path.join(REVIEW_DIR, "toa_a_f1_route.txt"), "w", encoding="utf-8") as fh:
		fh.write("\n".join(legend) + "\n")


def main(argv: list[str]) -> int:
	import toa_a_f2   # floor 2 data and greybox (PD-093); imported here because it imports this module

	self_check()
	toa_a_f2.self_check()
	if "--layout" in argv:
		write_layout_review()
		toa_a_f2.write_layout_review()
		print("wrote the layout review to", os.path.relpath(REVIEW_DIR, REPO))
		return 0
	check = "--check" in argv
	files = outputs()
	stale: list[str] = []
	for name, im in files.items():
		validate(name, im)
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
				fh.write(png_bytes(im))
	if check:
		if stale:
			print("stale (run make_toa_a_kit.py):", ", ".join(stale))
			return 1
		print(f"toa_a kit up to date ({len(files)} files)")
		return 0
	write_layout_review()
	toa_a_f2.write_layout_review()
	ground = files["toa_a_f1_ground_v01.png"]
	comp = composite(files)
	for stem, img in (("toa_a_f1_ground", ground), ("toa_a_f1_composite", comp)):
		img.save(os.path.join(REVIEW_DIR, f"{stem}_1x.png"))
		img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(os.path.join(REVIEW_DIR, f"{stem}_2x.png"))
	toa_a_f2.write_review(files)
	print("wrote", len(files), "files to", os.path.relpath(OUT_DIR, REPO))
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
