"""Tòa B floor G, v02: the open ground floor of the owner's walk videos (2026-12-09).

The layout is held here once as data (the faceted core wall, the stations along it, columns, parking bays, exits,
spawns, prop places); `make_toa_b_kit.py` imports this module, writes, validates and `--check`s its files with
floor 1's. Stills: game/references/uit_toa_b_g_video_v01/ (v1 = tang0_toaB.MOV, v2 = tang0_toaB_1.MOV); what each
shows and what is not surveyed: docs/CAMPUS_REFERENCE.md, "Tòa B interior floors".

Code-drawn pixel art (Python + Pillow, no image model or paid API): upl_core_v1, plus the paint yellows of
upl_paint_v1 in the floor G ground image only (docs/art/STYLE_GUIDE.md).
"""
from __future__ import annotations

import json
import os

from PIL import Image, ImageDraw, ImageFont

import make_toa_b_kit as k
from make_toa_b_kit import (B1, B3, C1, C2, C3, DS, E1, E2, E3, E4, N1, N2, N3, N4, OUT, V1, V2, V3, V4, W1, W2,
		W3, new_img, outline_prop, px, rect)

GROUND_FILE = "toa_b_g_ground_v02.png"

W = 1536
H = 480
SIDE = 16          # west and east end walls
FACE_H = 56        # the core wall face (about 3 m at 17 px/m plus the 3/4 view)
EDGE_Y = 424       # first row outside the slab: the open south edge of the building
RAMP_END = 456     # the walkable part of the two ramps stops here

# The painted pedestrian walkway and the bay lines (v1 0:12-0:53, v2 0:00-0:25) take the paint yellows of
# upl_paint_v1: worn or shaded paint, the paint, paint in the light. Only GROUND_FILE may use them.
with open(os.path.join(k.REPO, "game", "art_source", "palettes", "upl_paint_v1.json"), encoding="utf-8") as _fh:
	EPOXY_1, EPOXY_2, EPOXY_3 = (k._hex(c["hex"]) for c in json.load(_fh)["colors"])
GROUND_EXTRA = {EPOXY_1, EPOXY_2, EPOXY_3}

# The curved core, as five flat faces (x0, x1 exclusive, y of the first floor row at its foot). The middle one
# stands nearest the viewer: the walkway runs on the convex side of the core (v1 0:35-0:47).
FACETS = [(16, 288, 88), (288, 568, 104), (568, 1000, 120), (1000, 1296, 104), (1296, 1520, 88)]

# Along the core, west -> east. Filmed: stair 2 and everything east of it, lift lobby 2, the women's WC west of
# it. Not filmed (the order the owner approved on 2026-12-06): women's WC 2, lift lobby 3, stairs 3 and 4.
STAIRS = {"stair_4": 192, "stair_3": 632, "stair_2": 960, "stair_1": 1344}
LIFTS = {"elevator_3": (496, "TM 3"), "elevator_2": (824, "TM 2"), "elevator_1": (1208, "TM 1")}
WCS = {"WcFemale2": (320, "WC NU"), "WcFemale1": (712, "WC NU"), "WcMale": (1064, "WC NAM")}
GLASS_DOORS = [96, 384, 1112]
LOUVRES = [136, 250, 424, 1092, 1136]
WINDOWS = (1400, 1512)                 # the glazed east end (v1 0:24-0:29)
FIRE_BELLS = [578, 1010, 1306]         # on the piers beside stairs 3, 2 and 1 (v1 0:30, 0:53; v2 0:16)

RAMPS = [(468, 523), (1180, 1235)]     # granite ramps between the planters (v1 0:03-0:08), x0..x1 inclusive
EXITS = {"ExitCampusBack": (496, 440), "ExitCampusFront": (1208, 440)}

COLUMN_XS = [96, 248, 400, 552, 704, 856, 1008, 1160, 1312, 1464]
BAY_Y0 = 292
BAY_Y1 = 376
BAYS = [128, 172, 216, 280, 324, 368, 584, 628, 672, 736, 780, 824, 888, 932, 976, 1040, 1084, 1128, 1344, 1388,
		1432]


def base_y(x: int) -> int:
	for x0, x1, b in FACETS:
		if x0 <= x < x1:
			return b
	raise ValueError(x)


def walk_edge(x: int) -> int:
	"""Outer edge of the yellow walkway: one smooth arc under the faceted wall."""
	return round(184 - 36 * ((x - 768) / 752) ** 2)


def col_y(x: int) -> int:
	return walk_edge(x) + 12


SPAWNS = {
	"entrance": (1208, 396, "up"),
	"exit_elevator_3": (496, 396, "up"),
}
UPS: dict[str, tuple[int, int]] = {}      # LevelExit up to floor 1: name -> position
for _name, _x in STAIRS.items():
	SPAWNS[_name] = (_x, base_y(_x) + 54, "down")
	UPS["Stair%sUp" % _name[-1]] = (_x, base_y(_x) + 12)
for _name, (_x, _label) in LIFTS.items():
	SPAWNS[_name] = (_x, base_y(_x) + 54, "down")
	UPS["Elevator%sUp" % _name[-1]] = (_x, base_y(_x) + 12)

GUARD_DESK = (1066, 216)                  # the guard's desk stands out on the floor by a column (v2 0:01-0:10)
NPCS = {"GuardCctv": (1020, 214)}
SPOTS = {name: (x, base_y(x) + 4) for name, (x, _label) in WCS.items()}
SPOTS["CctvMonitor"] = (GUARD_DESK[0], GUARD_DESK[1] + 4)

# Prop name -> (file, canvas size, footprint size or None). Bottom-centre anchor, footprint centred on x and
# ending at the foot line; a car's footprint is its whole plan.
PROP_KIT = {
	"column": ("prop_toa_b_column_v02.png", (22, 60), (20, 10)),
	"column_edge": ("prop_toa_b_column_edge_v01.png", (22, 60), (20, 10)),
	"car_cream": ("prop_toa_b_car_cream_v02.png", (34, 78), (30, 72)),
	"car_blue": ("prop_toa_b_car_blue_v02.png", (34, 78), (30, 72)),
	"car_dark": ("prop_toa_b_car_dark_v01.png", (34, 78), (30, 72)),
	"car_red": ("prop_toa_b_car_red_v01.png", (34, 78), (30, 72)),
	"cctv_desk": ("prop_toa_b_cctv_desk_v02.png", (52, 44), (46, 12)),
	"fire_pccc": ("prop_toa_b_fire_pccc_v02.png", (24, 40), (18, 6)),
	"water_dispenser": ("prop_toa_b_water_dispenser_v01.png", (16, 32), (12, 6)),
	"bin_dolphin": ("prop_toa_b_bin_dolphin_v01.png", (32, 30), (26, 6)),
	"bin_green": ("prop_toa_b_bin_green_v01.png", (16, 24), (12, 6)),
	"no_moto_sign": ("prop_toa_b_no_moto_sign_v01.png", (14, 32), (8, 4)),
	"umbrella_stand": ("prop_toa_b_umbrella_stand_v01.png", (18, 28), (14, 6)),
	"bicycle": ("prop_toa_b_bicycle_v01.png", (32, 22), (26, 4)),
	"cabinet_stack": ("prop_toa_b_cabinet_stack_v01.png", (42, 38), (36, 10)),
	"planter": ("prop_toa_b_planter_v01.png", (96, 38), None),
}

PROPS: dict[str, list[tuple[int, int]]] = {
	"column": [(x, col_y(x)) for x in COLUMN_XS] + [(x, BAY_Y0) for x in COLUMN_XS],
	"column_edge": [(x, EDGE_Y - 2) for x in COLUMN_XS],
	"car_cream": [(128, 372), (672, 372), (1084, 372)],
	"car_dark": [(216, 372), (780, 372), (1344, 372)],
	"car_red": [(324, 372), (888, 372)],
	"car_blue": [(584, 372), (976, 372)],
	"cctv_desk": [GUARD_DESK],
	"fire_pccc": [(586, 124), (890, 124), (1276, 108)],
	"water_dispenser": [(1028, 108)],
	"bin_dolphin": [(746, 126)],
	"bin_green": [(1408, 94), (1500, 94)],
	"no_moto_sign": [(908, 132), (920, 132)],
	"umbrella_stand": [(1252, 414)],
	"bicycle": [(1388, 94)],
	"cabinet_stack": [(1440, 204), (1492, 212)],
	"planter": [(x, RAMP_END) for x in (72, 176, 280, 384, 588, 692, 796, 900, 1004, 1108, 1300, 1404)],
}
for _i, (_x, _y) in enumerate(PROPS["fire_pccc"]):
	SPOTS["Pccc%d" % (3 - _i)] = (_x, _y + 4)

# Collision rectangles of the scene's `Walls` body: name -> (x0, y0, x1, y1), end exclusive.
WALLS = {"Core%d" % (i + 1): (x0, 0, x1, b) for i, (x0, x1, b) in enumerate(FACETS)}
WALLS.update({
	"West": (0, 0, SIDE, H),
	"East": (W - SIDE, 0, W, H),
	"EdgeWest": (SIDE, EDGE_Y, RAMPS[0][0], H),
	"RampWestEnd": (RAMPS[0][0], RAMP_END, RAMPS[0][1] + 1, H),
	"EdgeMiddle": (RAMPS[0][1] + 1, EDGE_Y, RAMPS[1][0], H),
	"RampEastEnd": (RAMPS[1][0], RAMP_END, RAMPS[1][1] + 1, H),
	"EdgeEast": (RAMPS[1][1] + 1, EDGE_Y, W - SIDE, H),
})
WALK_BOX = (SIDE, FACETS[0][2], W - 2 * SIDE, RAMP_END - FACETS[0][2])   # x, y, w, h of everything walkable

# The owner's walk (still, x, y, what it shows): the stops of game/tests/tools/capture_toa_b_tour.gd.
VIDEO_ROUTE = [
	("v1_t0007s", 1208, 432, "dốc đá giữa hai bồn cây, rãnh thoát nước"),
	("v1_t0013s", 1260, 330, "khu để ô tô, cột xanh, vạch vàng"),
	("v1_t0019s", 1150, 200, "sảnh thang máy 1, lối vàng"),
	("v1_t0028s", 1410, 150, "thang bộ 1, vách cửa sổ đầu đông"),
	("v1_t0032s", 1208, 150, "hai thang máy inox, màn hình"),
	("v1_t0041s", 1090, 160, "lối vàng theo lõi cong, cửa kính, WC nam"),
	("v2_t0009s", 1040, 236, "bàn bảo vệ cạnh cột"),
	("v1_t0055s", 960, 170, "thang bộ 2, chuông báo cháy"),
	("v2_t0018s", 826, 170, "sảnh thang máy 2, biển cấm xe máy"),
	("v2_t0021s", 730, 180, "thùng rác cá heo, WC nữ"),
	("v2_t0028s", 496, 400, "lối ra phía tây"),
]


def placements() -> dict:
	return {
		"width": W,
		"height": H,
		"walk_box": list(WALK_BOX),
		"facets": [list(f) for f in FACETS],
		"walls": {n: list(r) for n, r in WALLS.items()},
		"spawns": {n: list(v) for n, v in SPAWNS.items()},
		"exits": {n: list(v) for n, v in EXITS.items()},
		"ups": {n: list(v) for n, v in UPS.items()},
		"spots": {n: list(v) for n, v in SPOTS.items()},
		"npcs": {n: list(v) for n, v in NPCS.items()},
		"prop_kit": {n: {"file": f, "size": list(s), "footprint": list(fp) if fp else None}
				for n, (f, s, fp) in PROP_KIT.items()},
		"props": {n: [list(p) for p in pts] for n, pts in PROPS.items()},
	}


def _blocked(x: float, y: float) -> bool:
	return any(x0 <= x < x1 and y0 <= y < y1 for x0, y0, x1, y1 in WALLS.values())


def _footprints() -> list[tuple[float, float, float, float]]:
	out = []
	for name, pts in PROPS.items():
		fp = PROP_KIT[name][2]
		if fp:
			for x, y in pts:
				out.append((x - fp[0] / 2, y - fp[1], x + fp[0] / 2, y))
	return out


def self_check() -> None:
	"""Layout sanity: spawns, exits, the guard and every prop foot stand on walkable floor, clear of each other."""
	assert set(PROPS) == set(PROP_KIT)
	boxes = _footprints()
	for name, (x, y, _facing) in SPAWNS.items():
		assert not _blocked(x, y), name
		for bx0, by0, bx1, by1 in boxes:     # the player's 13x14 box around the spawn
			assert x + 6.5 <= bx0 or x - 6.5 >= bx1 or y + 7 <= by0 or y - 7 >= by1, (name, bx0, by0)
		for ex, ey in list(EXITS.values()) + list(UPS.values()):
			assert (x - ex) ** 2 + (y - ey) ** 2 > 32 ** 2, (name, ex, ey)
	for name, (x, y) in list(EXITS.items()) + list(UPS.items()) + list(NPCS.items()):
		assert not _blocked(x, y), name
	for name, pts in PROPS.items():
		if PROP_KIT[name][2]:
			for x, y in pts:
				assert not _blocked(x, y - 1), (name, x, y)
	for x in BAYS:                            # no bay in a ramp aisle
		assert all(x + 22 < x0 - 8 or x - 22 > x1 + 8 for x0, x1 in RAMPS), x


# ---------------------------------------------------------------------------------------------------------------
# Drawing helpers.
# ---------------------------------------------------------------------------------------------------------------
_BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def _hash(x: int, y: int, seed: int) -> int:
	return (x * 73856093 ^ y * 19349663 ^ seed * 83492791) & 0xFFFF


def speckle(im, box, colors, density: float, seed: int) -> None:
	"""Deterministic grain: a hash of the position, no random module state."""
	x0, y0, x1, y1 = box
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			h = _hash(x, y, seed)
			if h < density * 65536:
				px(im, x, y, colors[h % len(colors)])


def dither(im, box, color, level: int) -> None:
	"""Ordered 4x4 dither: `level` of every 16 pixels take `color`."""
	x0, y0, x1, y1 = box
	for y in range(y0, y1 + 1):
		row = _BAYER[y & 3]
		for x in range(x0, x1 + 1):
			if row[x & 3] < level:
				px(im, x, y, color)


def ellipse(im, x0, y0, x1, y1, c) -> None:
	ImageDraw.Draw(im).ellipse([x0, y0, x1, y1], fill=c)


def line(im, pts, c, width: int = 1) -> None:
	ImageDraw.Draw(im).line(pts, fill=c, width=width)


# ---------------------------------------------------------------------------------------------------------------
# The core wall.
# ---------------------------------------------------------------------------------------------------------------
def _core_top(im, x0: int, x1: int, top: int) -> None:
	"""Above a face: the closed core seen from above (dark ceiling void) behind a lit wall-top rim."""
	rect(im, x0, 0, x1 - 1, top - 1, DS)
	speckle(im, (x0, 0, x1 - 1, top - 7), [OUT], 0.03, x0)
	for x in range(x0 + 96, x1 - 32, 128):        # room partitions under the roof
		rect(im, x, 0, x, top - 7, N1)
	rect(im, x0, top - 6, x1 - 1, top - 1, N3)
	rect(im, x0, top - 6, x1 - 1, top - 6, N4)
	rect(im, x0, top - 1, x1 - 1, top - 1, N2)


def _face(im, x0: int, x1: int, base: int) -> None:
	"""Pale turquoise plaster (v1 0:34-0:44): shade under the slab, the red sprinkler main and the cable tray
	high on the wall, scuffed skirting."""
	top = base - FACE_H
	rect(im, x0, top, x1 - 1, base - 1, C3)
	rect(im, x0, top, x1 - 1, top + 2, DS)
	rect(im, x0, top + 3, x1 - 1, top + 3, C2)
	rect(im, x0, top + 7, x1 - 1, top + 8, W1)
	rect(im, x0, top + 7, x1 - 1, top + 7, W2)
	for x in range(x0 + 12, x1 - 4, 40):
		rect(im, x, top + 4, x, top + 6, N1)
	rect(im, x0, top + 11, x1 - 1, top + 13, N2)
	rect(im, x0, top + 11, x1 - 1, top + 11, N3)
	rect(im, x0, top + 13, x1 - 1, top + 13, N1)
	speckle(im, (x0, base - 14, x1 - 1, base - 6), [C2], 0.05, 3)
	rect(im, x0, base - 5, x1 - 1, base - 1, C2)
	rect(im, x0, base - 5, x1 - 1, base - 5, N4)
	rect(im, x0, base - 1, x1 - 1, base - 1, C1)


def _pier(im, x: int, base: int, lit: bool) -> None:
	"""A square pier where two faces meet: a lit or a shaded corner."""
	top = base - FACE_H
	rect(im, x - 8, top + 4, x + 7, base - 1, C3)
	rect(im, x - 8, top + 4, x - 7, base - 1, N4 if lit else C3)
	rect(im, x + 6, top + 4, x + 7, base - 1, C2)
	rect(im, x - 8, base - 5, x + 7, base - 1, C2)
	rect(im, x - 8, base - 1, x + 7, base - 1, C1)
	rect(im, x - 8, top, x + 7, top + 2, DS)
	rect(im, x - 8, top + 3, x + 7, top + 3, C2)


def _lift_lobby(im, cx: int, base: int, label: str) -> None:
	"""A lift lobby (v1 0:32-0:33, v2 0:18): cream wall under a speckled granite band, two brushed-steel lifts,
	the screen and the call panel between them."""
	top = base - FACE_H
	x0, x1 = cx - 56, cx + 55
	rect(im, x0, top, x1, base - 1, E4)
	speckle(im, (x0, top + 13, x1, base - 6), [E3], 0.015, cx)
	rect(im, x0, top, x1, top + 11, N1)
	speckle(im, (x0, top + 2, x1, top + 11), [DS, W1, N2], 0.34, cx + 1)
	rect(im, x0, top, x1, top + 1, DS)
	rect(im, x0, top + 12, x1, top + 12, E3)
	rect(im, x0, base - 5, x1, base - 1, N1)
	speckle(im, (x0, base - 5, x1, base - 1), [DS, N2], 0.3, cx + 2)
	rect(im, x0, base - 1, x1, base - 1, DS)
	rect(im, x0, top + 13, x0, base - 6, E3)
	rect(im, x1, top + 13, x1, base - 6, E3)
	for dx in (-28, 28):
		dcx = cx + dx
		rect(im, dcx - 15, base - 46, dcx + 14, base - 1, N2)          # steel frame
		rect(im, dcx - 15, base - 46, dcx + 14, base - 46, N4)
		rect(im, dcx - 15, base - 46, dcx - 15, base - 1, N4)
		rect(im, dcx - 13, base - 44, dcx + 12, base - 39, DS)          # header with the floor display
		rect(im, dcx - 3, base - 43, dcx + 2, base - 40, OUT)
		px(im, dcx - 1, base - 42, W3)
		px(im, dcx, base - 42, W3)
		px(im, dcx, base - 41, W3)
		rect(im, dcx - 13, base - 38, dcx + 12, base - 2, N3)           # two leaves
		speckle(im, (dcx - 13, base - 38, dcx + 12, base - 2), [N2], 0.04, dcx)
		for sx in (-11, 2):                                             # the sheen of brushed steel
			rect(im, dcx + sx, base - 37, dcx + sx + 1, base - 3, N4)
			rect(im, dcx + sx + 5, base - 37, dcx + sx + 5, base - 3, N4)
		rect(im, dcx - 2, base - 38, dcx - 2, base - 2, N2)
		rect(im, dcx - 1, base - 38, dcx - 1, base - 2, OUT)
		rect(im, dcx + 11, base - 38, dcx + 12, base - 2, N2)
		rect(im, dcx - 15, base - 1, dcx + 14, base - 1, DS)            # sill
	rect(im, cx - 9, top + 15, cx + 8, top + 26, OUT)                   # the screen
	rect(im, cx - 8, top + 16, cx + 7, top + 25, V2)
	rect(im, cx - 7, top + 17, cx - 2, top + 21, W2)
	rect(im, cx, top + 17, cx + 6, top + 18, N4)
	rect(im, cx, top + 20, cx + 4, top + 20, V4)
	rect(im, cx - 7, top + 23, cx + 6, top + 24, W3)
	rect(im, cx - 3, top + 33, cx + 2, top + 43, N2)                    # call panel
	rect(im, cx - 2, top + 34, cx + 1, top + 42, DS)
	px(im, cx - 1, top + 36, W3)
	px(im, cx, top + 40, W2)
	k.draw_plate(im, cx, top + 1, label, DS, W3)


def _stair(im, cx: int, base: int) -> None:
	"""A stair well (v1 0:29-0:31, v2 0:13-0:15): black stone treads, a steel rail with a ball newel, bright
	sky-blue walls and the landing window."""
	top = base - FACE_H
	ox0, ox1 = cx - 26, cx + 25
	oy0, oy1 = top + 12, base - 1
	rect(im, ox0 - 2, oy0 - 2, ox1 + 2, oy1, C1)
	rect(im, ox0, oy0, ox1, oy1, B3)
	rect(im, ox0, oy0, ox1, oy0 + 1, C1)                                # shade under the lintel
	rect(im, cx - 13, oy0 + 3, cx + 12, oy0 + 9, N4)                    # the landing window
	rect(im, cx - 12, oy0 + 7, cx + 11, oy0 + 9, C3)
	rect(im, cx - 1, oy0 + 3, cx, oy0 + 9, B3)
	rect(im, ox0 + 3, oy0 + 12, ox1 - 3, oy0 + 13, N1)                  # landing
	for i in range(5):
		y0 = oy0 + 14 + i * 6
		rect(im, ox0 + 3, y0, ox1 - 3, y0 + 3, DS)
		rect(im, ox0 + 3, y0 + 4, ox1 - 3, y0 + 4, N1)
		rect(im, ox0 + 3, y0 + 5, ox1 - 3, y0 + 5, OUT)
		speckle(im, (ox0 + 3, y0, ox1 - 3, y0 + 3), [N1], 0.03, y0)
	rect(im, ox1 - 2, oy0 + 2, ox1, oy1, C2)                            # the east wall of the well, in shade
	rect(im, ox0 + 5, oy0 + 12, ox0 + 5, oy1 - 9, N3)                   # rail
	for y in range(oy0 + 13, oy1 - 9, 3):
		px(im, ox0 + 5, y, N4)
	rect(im, ox0 + 4, oy1 - 8, ox0 + 6, oy1, DS)                        # newel post and its steel ball
	rect(im, ox0 + 4, oy1 - 11, ox0 + 6, oy1 - 9, N4)
	px(im, ox0 + 6, oy1 - 9, N2)
	k.draw_plate(im, cx, top, "TANG 1", B1, N4)


def _wc(im, cx: int, base: int, label: str) -> None:
	"""An open WC doorway with its screen wall, under the blue hanging sign (v1 0:45, v2 0:21)."""
	rect(im, cx - 13, base - 42, cx + 12, base - 1, N4)
	rect(im, cx - 11, base - 40, cx + 10, base - 1, DS)
	rect(im, cx - 11, base - 40, cx + 3, base - 9, C1)
	rect(im, cx - 11, base - 40, cx + 3, base - 39, DS)
	rect(im, cx + 3, base - 40, cx + 3, base - 9, C2)
	rect(im, cx - 11, base - 8, cx + 10, base - 1, N2)
	rect(im, cx - 11, base - 8, cx + 10, base - 8, N1)
	rect(im, cx - 4, base - 8, cx - 4, base - 1, N1)
	rect(im, cx + 6, base - 8, cx + 6, base - 1, N1)
	k.draw_plate(im, cx, base - FACE_H + 2, label, B1, N4)


def _glass_door(im, cx: int, base: int) -> None:
	"""White-framed double door with dark green glass (v1 0:36-0:37, v2 0:04)."""
	rect(im, cx - 15, base - 43, cx + 14, base - 1, N4)
	rect(im, cx - 15, base - 43, cx + 14, base - 43, N3)
	for x0, x1 in ((cx - 13, cx - 2), (cx + 1, cx + 12)):
		rect(im, x0, base - 41, x1, base - 3, V1)
		rect(im, x0, base - 21, x1, base - 20, N4)
		for i in range(5):                                              # a diagonal glint in each pane
			px(im, x0 + 2 + i, base - 37 + i, C2)
			px(im, x0 + 3 + i, base - 37 + i, C1)
			px(im, x0 + 4 + i, base - 16 + i, C1)
	px(im, cx - 3, base - 23, N2)
	px(im, cx + 2, base - 23, N2)
	rect(im, cx - 15, base - 1, cx + 14, base - 1, N2)


def _louvre(im, cx: int, y: int) -> None:
	rect(im, cx - 6, y, cx + 5, y + 10, N4)
	rect(im, cx - 4, y + 2, cx + 3, y + 8, C2)
	for r in (2, 4, 6, 8):
		rect(im, cx - 4, y + r, cx + 3, y + r, C1)


def _fire_bell(im, cx: int, cy: int) -> None:
	rect(im, cx - 2, cy - 1, cx + 2, cy + 1, W2)
	rect(im, cx - 1, cy - 2, cx + 1, cy + 2, W2)
	rect(im, cx, cy, cx + 1, cy + 1, W1)
	px(im, cx - 1, cy - 1, W3)


def _windows(im, x0: int, x1: int, base: int) -> None:
	"""The glazed east end (v1 0:25-0:29): white frames, sky above the green outside."""
	top = base - FACE_H
	for wx in range(x0, x1 - 23, 28):
		rect(im, wx, top + 16, wx + 23, base - 15, N4)
		rect(im, wx + 2, top + 18, wx + 21, base - 17, C3)
		rect(im, wx + 2, top + 18, wx + 21, top + 22, N4)
		speckle(im, (wx + 2, top + 22, wx + 21, top + 26), [N4], 0.4, wx)
		rect(im, wx + 2, base - 24, wx + 21, base - 17, V3)
		speckle(im, (wx + 2, base - 27, wx + 21, base - 17), [V4, V2], 0.3, wx + 1)
		rect(im, wx + 11, top + 18, wx + 12, base - 17, N4)
		rect(im, wx + 2, top + 28, wx + 21, top + 28, N4)
		rect(im, wx - 1, base - 14, wx + 24, base - 13, N3)
		rect(im, wx - 1, base - 12, wx + 24, base - 12, C2)


# ---------------------------------------------------------------------------------------------------------------
# The floor.
# ---------------------------------------------------------------------------------------------------------------
def _floor(im) -> None:
	"""Polished grey concrete (v1 0:13-0:18): darker deep under the building, washed out by daylight along the
	open south edge; control joints on the column lines."""
	for x0, x1, b in FACETS:
		rect(im, x0, b, x1 - 1, EDGE_Y - 1, N3)
	speckle(im, (SIDE, 88, W - SIDE - 1, EDGE_Y - 1), [N2], 0.012, 11)
	for x in range(SIDE, W - SIDE):
		y0 = walk_edge(x)
		dither(im, (x, y0, x, y0 + 27), N2, 7)
		dither(im, (x, y0 + 28, x, y0 + 51), N2, 4)
		dither(im, (x, y0 + 52, x, y0 + 75), N2, 2)
	for x in COLUMN_XS:                                                 # control joints
		rect(im, x, walk_edge(x), x, EDGE_Y - 1, N2)
	rect(im, SIDE, BAY_Y0 - 44, W - SIDE - 1, BAY_Y0 - 44, N2)
	rect(im, SIDE, BAY_Y1 + 12, W - SIDE - 1, BAY_Y1 + 12, N2)
	dither(im, (SIDE, EDGE_Y - 36, W - SIDE - 1, EDGE_Y - 25), N4, 3)   # daylight from the open edge
	dither(im, (SIDE, EDGE_Y - 24, W - SIDE - 1, EDGE_Y - 13), N4, 7)
	dither(im, (SIDE, EDGE_Y - 12, W - SIDE - 1, EDGE_Y - 1), N4, 12)
	for x in COLUMN_XS:                                                 # each edge column keeps its strip in shade
		rect(im, x - 11, EDGE_Y - 30, x + 10, EDGE_Y - 1, N3)
		dither(im, (x - 11, EDGE_Y - 30, x + 10, EDGE_Y - 1), N2, 5)


def _walkway(im) -> None:
	"""The yellow epoxy walkway that curves along the core (v1 0:34-0:44)."""
	for x in range(SIDE, W - SIDE):
		b, e = base_y(x), walk_edge(x)
		rect(im, x, b, x, e - 1, EPOXY_2)
		rect(im, x, e - 1, x, e - 1, EPOXY_1)
		px(im, x, e, N2)
	for x in range(SIDE, W - SIDE):
		b, e = base_y(x), walk_edge(x)
		for y in range(b, e - 1):
			h = _hash(x, y, 17)
			if h < 0.03 * 65536:
				px(im, x, y, EPOXY_1)                                   # scuffs
			elif y < b + 3 or (y < b + 7 and _BAYER[y & 3][x & 3] < 8):
				px(im, x, y, EPOXY_1)                                   # the dirty strip at the foot of the wall
	for x in COLUMN_XS:                                                 # joints carry on across the paint
		rect(im, x, base_y(x), x, walk_edge(x) - 2, EPOXY_1)
	for x in range(52, W - SIDE - 20, 76):                              # tube lights mirrored in the gloss
		y = (base_y(x) + walk_edge(x)) // 2
		rect(im, x, y, x + 13, y, EPOXY_3)
		rect(im, x + 3, y + 1, x + 10, y + 1, EPOXY_3)
		rect(im, x + 4, y, x + 9, y, N4)


def _parking(im) -> None:
	"""Worn yellow bay lines (v1 0:12-0:16), rubber wheel stops, and the two pedestrian aisles to the ramps."""
	lines = sorted({x - 22 for x in BAYS} | {x + 22 for x in BAYS})
	for x in lines:
		for y in range(BAY_Y0, BAY_Y1 + 1):
			if _hash(x, y // 3, 5) > 0.16 * 65536:
				rect(im, x - 1, y, x, y, EPOXY_2)
	for x in BAYS:
		for xx in range(x - 21, x + 21):
			if _hash(xx // 4, 0, 7) > 0.2 * 65536:
				rect(im, xx, BAY_Y1, xx, BAY_Y1 + 1, EPOXY_2)
		for sx in (-14, 5):
			rect(im, x + sx, BAY_Y1 - 12, x + sx + 9, BAY_Y1 - 10, DS)
			rect(im, x + sx, BAY_Y1 - 12, x + sx + 9, BAY_Y1 - 12, N1)
	for x0, x1 in RAMPS:
		for xl in (x0 - 4, x1 + 3):
			for y in range(walk_edge(xl) + 6, EDGE_Y - 4):
				if y % 20 < 12:
					rect(im, xl, y, xl + 1, y, EPOXY_2)
	for i, x in enumerate(COLUMN_XS[:-1]):                              # tube lights mirrored in the drive aisle
		cx = x + 76
		y = 236 + (i % 2) * 8
		dither(im, (cx - 14, y - 1, cx + 13, y + 2), N4, 8)
		rect(im, cx - 9, y, cx + 8, y, N4)
	for x in COLUMN_XS:                                                 # each column mirrored below its foot
		for y in (col_y(x), BAY_Y0):
			dither(im, (x - 9, y + 1, x + 8, y + 10), N2, 8)
			dither(im, (x - 9, y + 11, x + 8, y + 16), N2, 4)


def _outside(im) -> None:
	"""South of the slab: the drip line, a strip of pavers, lawn, and the two granite ramps with their drain
	grates (v1 0:03-0:08)."""
	rect(im, 0, EDGE_Y, W - 1, EDGE_Y + 15, N3)
	speckle(im, (0, EDGE_Y, W - 1, EDGE_Y + 15), [N4, N2], 0.08, 21)
	for x in range(0, W, 24):
		rect(im, x, EDGE_Y + 4, x, EDGE_Y + 15, N2)
	rect(im, 0, EDGE_Y + 9, W - 1, EDGE_Y + 9, N2)
	rect(im, 0, EDGE_Y, W - 1, EDGE_Y, N1)
	rect(im, 0, EDGE_Y + 1, W - 1, EDGE_Y + 3, N2)
	rect(im, 0, EDGE_Y + 16, W - 1, H - 1, V3)
	speckle(im, (0, EDGE_Y + 16, W - 1, H - 1), [V4], 0.14, 23)
	speckle(im, (0, EDGE_Y + 16, W - 1, H - 1), [V2], 0.07, 25)
	rect(im, 0, EDGE_Y + 16, W - 1, EDGE_Y + 16, V2)
	for x0, x1 in RAMPS:
		rect(im, x0 - 4, EDGE_Y + 1, x1 + 4, H - 1, N2)                 # stone kerbs
		rect(im, x0 - 4, EDGE_Y + 1, x0 - 4, H - 1, N1)
		rect(im, x1 + 4, EDGE_Y + 1, x1 + 4, H - 1, N1)
		rect(im, x0, EDGE_Y, x1, H - 1, N3)
		speckle(im, (x0, EDGE_Y + 6, x1, H - 1), [N4, N2], 0.1, x0)
		for r, y in enumerate(range(EDGE_Y + 6, H, 10)):                # granite slabs, broken joints
			rect(im, x0, y, x1, y, N2)
			for x in range(x0 + (12 if r % 2 else 0), x1, 24):
				rect(im, x, y, x, min(y + 9, H - 1), N2)
		rect(im, x0, EDGE_Y, x1, EDGE_Y + 5, DS)                        # drain grate
		for x in range(x0 + 1, x1, 3):
			rect(im, x, EDGE_Y + 1, x, EDGE_Y + 4, OUT)
		rect(im, x0, EDGE_Y, x1, EDGE_Y, N1)
		rect(im, x0, EDGE_Y + 5, x1, EDGE_Y + 5, N1)


def _end_walls(im) -> None:
	for x0 in (0, W - SIDE):
		rect(im, x0, 0, x0 + SIDE - 1, EDGE_Y - 1, N3)
		rect(im, x0, 0, x0, EDGE_Y - 1, N4)
		rect(im, x0 + SIDE - 1, 0, x0 + SIDE - 1, EDGE_Y - 1, N2)
		rect(im, x0, EDGE_Y - 1, x0 + SIDE - 1, EDGE_Y - 1, N2)
		speckle(im, (x0 + 1, 0, x0 + SIDE - 2, EDGE_Y - 2), [N2], 0.02, x0 + 5)


def build_ground() -> Image.Image:
	im = new_img(W, H, DS)
	_outside(im)
	_floor(im)
	_walkway(im)
	_parking(im)
	# Daylight through the east-end windows onto the paint (v1 0:26-0:28).
	wb = FACETS[-1][2]
	dither(im, (WINDOWS[0], wb + 3, WINDOWS[1] - 1, wb + 26), EPOXY_3, 8)
	dither(im, (WINDOWS[0] + 6, wb + 3, WINDOWS[1] - 1, wb + 14), N4, 5)
	for wx in range(WINDOWS[0] + 26, WINDOWS[1], 28):                   # mullion shadows across the pool
		rect(im, wx, wb + 3, wx + 1, wb + 26, EPOXY_2)
	for x0, x1, b in FACETS:
		_core_top(im, x0, x1, b - FACE_H)
		_face(im, x0, x1, b)
	for i in range(len(FACETS) - 1):                                    # a pier on the nearer face at each break
		x = FACETS[i][1]
		b0, b1 = FACETS[i][2], FACETS[i + 1][2]
		if b1 > b0:
			_pier(im, x + 8, b1, True)
			rect(im, x, b1 - FACE_H - 6, x, b1 - 1, N4)
		else:
			_pier(im, x - 8, b0, False)
			rect(im, x - 1, b0 - FACE_H - 6, x - 1, b0 - 1, C1)
	for cx, label in LIFTS.values():
		_lift_lobby(im, cx, base_y(cx), label)
	for cx in STAIRS.values():
		_stair(im, cx, base_y(cx))
	for cx, label in WCS.values():
		_wc(im, cx, base_y(cx), label)
	for cx in GLASS_DOORS:
		_glass_door(im, cx, base_y(cx))
	for cx in LOUVRES:
		_louvre(im, cx, base_y(cx) - 38)
	for cx in FIRE_BELLS:
		_fire_bell(im, cx, base_y(cx) - 30)
	_windows(im, WINDOWS[0], WINDOWS[1], FACETS[-1][2])
	k.draw_plate(im, 48, FACETS[0][2] - FACE_H + 16, "TANG G", C1, N4)
	_end_walls(im)
	return im


# ---------------------------------------------------------------------------------------------------------------
# Y-sorted props (bottom-centre anchor, 1 px outline).
# ---------------------------------------------------------------------------------------------------------------
def build_column(body, light, shade) -> Image.Image:
	"""A square column about 1 m wide (v1 0:13, 0:53): lit west edge, shaded east flank, dark where it meets the
	slab above, a scuffed foot."""
	im = new_img(22, 60)
	rect(im, 1, 1, 20, 58, body)
	rect(im, 1, 1, 3, 58, light)
	rect(im, 15, 1, 20, 58, shade)
	rect(im, 1, 1, 20, 3, DS)
	rect(im, 1, 4, 20, 5, shade)
	rect(im, 1, 53, 20, 58, shade)
	rect(im, 1, 53, 14, 53, light)
	rect(im, 1, 58, 20, 58, DS)
	return outline_prop(im)


def build_car(primary, light, shade) -> Image.Image:
	"""A parked car seen from above with its nose to the south, at character scale (about 4.4 m by 1.8 m)."""
	im = new_img(34, 78)
	rect(im, 6, 8, 31, 76, DS)                                          # contact shadow, lower right
	for wy in (13, 53):
		rect(im, 2, wy, 5, wy + 10, OUT)
		rect(im, 28, wy, 31, wy + 10, OUT)
	rect(im, 4, 3, 29, 15, shade)                                       # boot
	rect(im, 5, 2, 28, 2, shade)
	rect(im, 6, 4, 27, 10, primary)
	rect(im, 7, 4, 12, 4, light)
	rect(im, 5, 3, 9, 5, W2)
	rect(im, 24, 3, 28, 5, W2)
	px(im, 5, 3, W3)
	px(im, 24, 3, W3)
	rect(im, 6, 12, 27, 19, C1)                                         # rear glass
	rect(im, 8, 13, 25, 17, C2)
	rect(im, 9, 13, 14, 14, C3)
	rect(im, 5, 19, 28, 41, primary)                                    # roof
	rect(im, 7, 20, 26, 32, light)
	rect(im, 7, 33, 26, 33, primary)
	rect(im, 23, 21, 26, 39, primary)
	rect(im, 5, 21, 6, 39, C1)                                          # side glass
	rect(im, 27, 21, 28, 39, C1)
	rect(im, 2, 39, 4, 42, shade)                                       # mirrors
	rect(im, 29, 39, 31, 42, shade)
	rect(im, 6, 39, 27, 49, C2)                                         # windscreen
	rect(im, 8, 40, 17, 46, C3)
	rect(im, 6, 39, 27, 39, C1)
	rect(im, 4, 49, 29, 67, primary)                                    # bonnet
	rect(im, 6, 50, 16, 63, light)
	rect(im, 9, 51, 9, 63, primary)
	rect(im, 24, 51, 24, 64, shade)
	rect(im, 4, 49, 29, 49, shade)
	rect(im, 4, 65, 29, 73, shade)                                      # nose
	rect(im, 5, 66, 10, 69, E4)
	rect(im, 23, 66, 28, 69, E4)
	px(im, 6, 67, N4)
	px(im, 24, 67, N4)
	rect(im, 12, 67, 21, 71, DS)
	rect(im, 14, 71, 19, 72, N4)
	rect(im, 6, 73, 27, 74, OUT)
	for x, y in ((4, 3), (29, 3), (4, 73), (29, 73)):
		px(im, x, y, k.CLEAR)
	return outline_prop(im)


def build_cctv_desk() -> Image.Image:
	"""The guard's wooden desk with the camera screen on its pole (v2 0:01-0:10)."""
	im = new_img(52, 44)
	rect(im, 9, 14, 10, 28, N1)                                         # pole
	rect(im, 2, 2, 19, 15, DS)                                          # screen: four camera tiles
	rect(im, 3, 3, 10, 8, C2)
	rect(im, 11, 3, 18, 8, C1)
	rect(im, 3, 9, 10, 14, V2)
	rect(im, 11, 9, 18, 14, C3)
	rect(im, 4, 4, 6, 5, C3)
	rect(im, 12, 10, 14, 11, N4)
	rect(im, 2, 25, 49, 33, E3)                                         # top
	rect(im, 2, 25, 49, 25, E4)
	rect(im, 2, 33, 49, 42, E2)                                         # front
	rect(im, 2, 33, 49, 33, E1)
	rect(im, 25, 34, 25, 42, E1)
	rect(im, 4, 36, 22, 40, E3)
	rect(im, 28, 36, 46, 40, E3)
	rect(im, 12, 38, 14, 38, E1)
	rect(im, 36, 38, 38, 38, E1)
	rect(im, 22, 27, 29, 30, N4)                                        # the logbook
	rect(im, 23, 28, 28, 28, N2)
	rect(im, 37, 20, 45, 27, W2)                                        # red box
	rect(im, 37, 20, 45, 21, W3)
	rect(im, 44, 22, 45, 27, W1)
	rect(im, 31, 22, 34, 27, DS)                                        # radio
	px(im, 34, 20, DS)
	px(im, 34, 21, DS)
	return outline_prop(im)


def build_fire_pccc() -> Image.Image:
	"""Red hose cabinet on the wall and two extinguishers at its foot (v1 0:21-0:25)."""
	im = new_img(24, 40)
	rect(im, 3, 2, 20, 23, W1)
	rect(im, 4, 3, 19, 22, W2)
	rect(im, 4, 3, 19, 3, W3)
	rect(im, 6, 6, 17, 16, C3)
	ellipse(im, 8, 7, 15, 14, W1)
	rect(im, 11, 10, 12, 11, N4)
	rect(im, 6, 6, 8, 7, N4)
	rect(im, 6, 18, 17, 20, N4)
	rect(im, 8, 19, 15, 19, W1)
	for x0 in (4, 14):
		rect(im, x0, 28, x0 + 5, 38, W1)
		rect(im, x0 + 1, 29, x0 + 3, 37, W2)
		rect(im, x0 + 1, 30, x0 + 1, 35, W3)
		rect(im, x0 + 1, 25, x0 + 4, 27, DS)
		rect(im, x0 + 2, 32, x0 + 4, 33, N4)
	rect(im, 20, 27, 21, 33, DS)
	return outline_prop(im)


def build_water_dispenser() -> Image.Image:
	"""The white drinking-water machine by the core wall (v1 0:44-0:47)."""
	im = new_img(16, 32)
	rect(im, 2, 6, 13, 30, N4)
	rect(im, 11, 6, 13, 30, N3)
	rect(im, 2, 6, 13, 9, N3)
	rect(im, 2, 6, 13, 6, N4)
	for x in (4, 7, 10):
		rect(im, x, 3, x, 5, N1)
		px(im, x, 2, C2)
	rect(im, 3, 11, 10, 13, N2)
	rect(im, 3, 11, 10, 11, N1)
	for y in (18, 20, 22, 24):
		rect(im, 4, y, 9, y, N3)
	rect(im, 2, 29, 13, 30, N2)
	px(im, 11, 16, C2)
	return outline_prop(im)


def build_bin_dolphin() -> Image.Image:
	"""The dolphin litter bin and the steel bin beside it (v2 0:19-0:22)."""
	im = new_img(32, 30)
	ellipse(im, 3, 2, 14, 16, C2)
	rect(im, 3, 9, 14, 27, C2)
	rect(im, 3, 9, 4, 26, C3)
	rect(im, 13, 9, 14, 27, C1)
	rect(im, 5, 8, 12, 12, N4)                                          # the open mouth
	rect(im, 6, 9, 11, 11, DS)
	px(im, 10, 5, OUT)
	px(im, 6, 4, C3)
	rect(im, 6, 15, 11, 24, V2)                                         # the green label
	rect(im, 7, 17, 10, 18, V4)
	rect(im, 7, 21, 9, 21, N4)
	rect(im, 2, 26, 15, 28, C1)
	rect(im, 1, 17, 2, 19, C1)                                          # fin
	rect(im, 18, 12, 28, 28, N3)
	rect(im, 20, 12, 21, 27, N4)
	rect(im, 26, 12, 28, 28, N2)
	rect(im, 18, 9, 28, 11, C3)
	rect(im, 18, 11, 28, 11, N1)
	rect(im, 18, 28, 28, 28, N1)
	return outline_prop(im)


def build_bin_green() -> Image.Image:
	"""Green wheeled bin (v1 0:24-0:28)."""
	im = new_img(16, 24)
	rect(im, 2, 6, 13, 20, V2)
	rect(im, 4, 8, 5, 18, V3)
	rect(im, 11, 6, 13, 20, V1)
	rect(im, 1, 3, 14, 6, V1)
	rect(im, 1, 3, 14, 3, V3)
	rect(im, 6, 10, 9, 13, N4)
	px(im, 7, 11, V2)
	rect(im, 2, 20, 4, 22, OUT)
	rect(im, 11, 20, 13, 22, OUT)
	return outline_prop(im)


def build_no_moto_sign() -> Image.Image:
	"""A "no motorbikes" board on its stand (v2 0:16-0:17)."""
	im = new_img(14, 32)
	rect(im, 1, 1, 12, 14, W2)
	rect(im, 2, 2, 11, 13, N4)
	ellipse(im, 3, 2, 10, 9, W2)
	ellipse(im, 4, 3, 9, 8, N4)
	rect(im, 5, 5, 8, 6, DS)
	line(im, [(4, 3), (9, 8)], W2)
	rect(im, 3, 11, 10, 11, DS)
	rect(im, 4, 12, 9, 12, N1)
	rect(im, 6, 15, 7, 27, W2)
	px(im, 6, 15, W1)
	rect(im, 3, 27, 10, 30, V2)
	rect(im, 3, 27, 10, 27, V3)
	rect(im, 9, 28, 10, 30, V1)
	return outline_prop(im)


def build_umbrella_stand() -> Image.Image:
	"""The umbrella rack at the entrance (v1 0:09-0:12)."""
	im = new_img(18, 28)
	rect(im, 4, 3, 6, 21, B3)
	rect(im, 4, 3, 4, 21, N4)
	rect(im, 8, 2, 10, 21, W3)
	rect(im, 10, 2, 10, 21, E3)
	rect(im, 12, 5, 13, 21, C1)
	rect(im, 5, 1, 5, 2, DS)
	rect(im, 9, 0, 9, 1, DS)
	rect(im, 12, 3, 13, 4, DS)
	rect(im, 2, 14, 15, 14, N1)
	rect(im, 2, 21, 15, 21, N1)
	rect(im, 2, 14, 2, 26, N1)
	rect(im, 15, 14, 15, 26, N1)
	rect(im, 2, 26, 15, 26, DS)
	return outline_prop(im)


def build_bicycle() -> Image.Image:
	"""A bicycle left under the stair (v1 0:27-0:31)."""
	im = new_img(32, 22)
	d = ImageDraw.Draw(im)
	for cx in (8, 23):
		d.ellipse([cx - 6, 8, cx + 6, 20], outline=OUT)
		d.ellipse([cx - 5, 9, cx + 5, 19], outline=N1)
		px(im, cx, 14, N3)
	line(im, [(8, 14), (13, 6), (21, 6), (23, 14)], C1)
	line(im, [(13, 6), (16, 14), (8, 14)], C1)
	line(im, [(16, 14), (21, 6)], C2)
	rect(im, 11, 4, 15, 5, OUT)
	rect(im, 20, 3, 24, 4, OUT)
	px(im, 21, 5, N1)
	return im


def build_cabinet_stack() -> Image.Image:
	"""Stored cabinets and a carton (v1 0:20-0:26)."""
	im = new_img(42, 38)
	rect(im, 2, 14, 20, 36, E4)
	rect(im, 2, 14, 20, 14, N4)
	rect(im, 11, 15, 11, 36, E3)
	rect(im, 18, 15, 20, 36, E3)
	px(im, 9, 24, N1)
	px(im, 13, 24, N1)
	rect(im, 22, 16, 39, 36, N3)
	rect(im, 22, 16, 39, 16, N4)
	rect(im, 30, 17, 30, 36, N2)
	rect(im, 37, 17, 39, 36, N2)
	px(im, 28, 25, N1)
	px(im, 32, 25, N1)
	rect(im, 7, 2, 29, 13, E3)
	rect(im, 7, 2, 29, 2, E4)
	rect(im, 17, 3, 19, 13, E4)
	rect(im, 26, 3, 29, 13, E2)
	rect(im, 2, 36, 39, 36, DS)
	return outline_prop(im)


def build_planter() -> Image.Image:
	"""A slate-clad planter with its shrubs, outside the open edge (v1 0:04-0:08)."""
	im = new_img(96, 38)
	for i, cx in enumerate(range(7, 96, 11)):                           # shrubs behind the coping
		r = 7 if i % 2 else 6
		top = 3 + (i * 5) % 4
		ellipse(im, cx - r, top, cx + r, top + 15, V2)
		ellipse(im, cx - r + 1, top, cx + r - 3, top + 8, V3)
		rect(im, cx - 2, top + 2, cx - 1, top + 3, V4)
		px(im, cx + 3, top + 9, V1)
		px(im, cx - 4, top + 11, V1)
		if i % 3 == 1:
			px(im, cx + 1, top + 4, N4)
			px(im, cx - 3, top + 7, N4)
	rect(im, 1, 17, 94, 36, N2)                                         # slate courses
	for r, y in enumerate(range(21, 37, 4)):
		rect(im, 1, y, 94, y, N1)
		for x in range(4 + (r % 2) * 6, 94, 12):
			rect(im, x, y - 3, x, y - 1, N1)
	speckle(im, (1, 20, 94, 36), [DS, N3], 0.1, 31)
	rect(im, 1, 14, 94, 17, N3)                                         # coping
	rect(im, 1, 14, 94, 14, N4)
	rect(im, 1, 18, 94, 18, N1)
	rect(im, 1, 36, 94, 36, DS)
	return outline_prop(im)


PROP_BUILDERS = {
	"column": lambda: build_column(C3, N4, C2),
	"column_edge": lambda: build_column(C2, C3, C1),
	"car_cream": lambda: build_car(N4, N4, N3),
	"car_blue": lambda: build_car(C2, C3, C1),
	"car_dark": lambda: build_car(DS, N1, OUT),
	"car_red": lambda: build_car(W2, W3, W1),
	"cctv_desk": build_cctv_desk,
	"fire_pccc": build_fire_pccc,
	"water_dispenser": build_water_dispenser,
	"bin_dolphin": build_bin_dolphin,
	"bin_green": build_bin_green,
	"no_moto_sign": build_no_moto_sign,
	"umbrella_stand": build_umbrella_stand,
	"bicycle": build_bicycle,
	"cabinet_stack": build_cabinet_stack,
	"planter": build_planter,
}


def outputs() -> dict[str, Image.Image]:
	files = {GROUND_FILE: build_ground()}
	for name, builder in PROP_BUILDERS.items():
		file, size, _fp = PROP_KIT[name]
		im = builder()
		assert im.size == size, (name, im.size)
		files[file] = im
	return files


def composite(files: dict[str, Image.Image]) -> Image.Image:
	"""The ground with every prop at its foot point, in Y order: the review of the whole floor."""
	im = files[GROUND_FILE].copy()
	items = []
	for name, pts in PROPS.items():
		for x, y in pts:
			items.append((y, x, files[PROP_KIT[name][0]]))
	for y, x, spr in sorted(items, key=lambda t: t[0]):
		im.alpha_composite(spr, (x - spr.width // 2, y - spr.height))
	return im


# ---------------------------------------------------------------------------------------------------------------
# Greybox review: not a game asset.
# ---------------------------------------------------------------------------------------------------------------
_FONT_PATHS = [
	"/System/Library/Fonts/Supplemental/Arial.ttf",
	"/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
	"C:/Windows/Fonts/arial.ttf",
]


def _font(size: int):
	for path in _FONT_PATHS:
		if os.path.exists(path):
			return ImageFont.truetype(path, size)
	return ImageFont.load_default()


def build_layout_review(s: int) -> Image.Image:
	im = Image.new("RGB", (W * s, H * s), (113, 147, 107))
	d = ImageDraw.Draw(im)

	def box(r, fill, outline=None):
		x0, y0, x1, y1 = r
		d.rectangle([x0 * s, y0 * s, x1 * s - 1, y1 * s - 1], fill=fill, outline=outline)

	box((SIDE, 88, W - SIDE, EDGE_Y), (199, 199, 179))
	for x0, x1 in RAMPS:
		box((x0, EDGE_Y, x1 + 1, RAMP_END), (238, 229, 207), (34, 32, 52))
	for x in range(SIDE, W - SIDE):
		d.rectangle([x * s, base_y(x) * s, (x + 1) * s - 1, walk_edge(x) * s - 1], fill=(217, 171, 46))
	for x in BAYS:
		box((x - 22, BAY_Y0, x + 22, BAY_Y1), None, (217, 171, 46))
	for name, r in WALLS.items():
		if name.startswith("Core") or name in ("West", "East"):
			box(r, (63, 63, 85), (34, 32, 52))
	for x0, x1, b in FACETS:
		box((x0, b - FACE_H, x1, b), (139, 187, 193), (34, 32, 52))
	for cx, _label in LIFTS.values():
		box((cx - 56, base_y(cx) - FACE_H, cx + 56, base_y(cx)), (223, 191, 138), (34, 32, 52))
	for cx in STAIRS.values():
		box((cx - 28, base_y(cx) - FACE_H + 10, cx + 28, base_y(cx)), (63, 63, 85), (34, 32, 52))
	for cx, _label in WCS.values():
		box((cx - 13, base_y(cx) - 42, cx + 13, base_y(cx)), (15, 44, 150), (34, 32, 52))
	for cx in GLASS_DOORS:
		box((cx - 15, base_y(cx) - 43, cx + 15, base_y(cx)), (54, 91, 61), (238, 229, 207))
	box((WINDOWS[0], FACETS[-1][2] - 40, WINDOWS[1], FACETS[-1][2] - 14), (238, 229, 207), (34, 32, 52))
	for name, pts in PROPS.items():
		w, h = PROP_KIT[name][1]
		tint = (85, 137, 153) if name.startswith("column") else (145, 75, 75) if name.startswith("car") \
				else (82, 122, 73) if name == "planter" else (196, 154, 108)
		for x, y in pts:
			box((x - w // 2, y - h, x + w // 2, y), tint, (34, 32, 52))
	for x, y in NPCS.values():
		d.ellipse([(x - 6) * s, (y - 14) * s, (x + 6) * s, y * s], fill=(15, 44, 150))
	for x, y in EXITS.values():
		box((x - 24, y - 8, x + 24, y + 8), (113, 147, 107), (54, 91, 61))
	for x, y in list(UPS.values()) + list(SPOTS.values()):
		d.ellipse([(x - 3) * s, (y - 3) * s, (x + 3) * s, (y + 3) * s], outline=(9, 84, 211), width=s)
	for x, y, _facing in SPAWNS.values():
		d.ellipse([(x - 4) * s, (y - 4) * s, (x + 4) * s, (y + 4) * s], fill=(145, 75, 75))
	small = _font(7 * s)
	mid = _font(9 * s)

	def label(x, y, text, font, fill=(238, 229, 207), bg=(34, 32, 52)):
		bb = d.textbbox((x * s, y * s), text, font=font, anchor="mm")
		d.rectangle([bb[0] - 2, bb[1] - 1, bb[2] + 2, bb[3] + 1], fill=bg)
		d.text((x * s, y * s), text, font=font, fill=fill, anchor="mm")

	for name, (cx, text) in LIFTS.items():
		label(cx, base_y(cx) - 68, "%s (2 thang)" % text, small)
	for name, cx in STAIRS.items():
		label(cx, base_y(cx) - 68, "Thang bộ %s" % name[-1], small)
	for name, (cx, text) in WCS.items():
		label(cx, base_y(cx) - 50, "WC nữ" if text == "WC NU" else "WC nam", small, bg=(15, 44, 150))
	label((WINDOWS[0] + WINDOWS[1]) // 2, FACETS[-1][2] - 68, "Vách cửa sổ", small)
	label(GUARD_DESK[0], GUARD_DESK[1] + 10, "Bàn bảo vệ", small)
	for name, (x, y) in EXITS.items():
		label(x, y + 22, "Ra cửa chính" if name == "ExitCampusFront" else "Ra cửa tây", small, bg=(54, 91, 61))
	label(284, 60, "Chưa quay: giữ thứ tự đã duyệt 06/12", mid, (34, 32, 52), (229, 172, 105))
	label(1150, 30, "Theo video 09/12", mid, (34, 32, 52), (164, 187, 114))
	for i, (_still, x, y, _text) in enumerate(VIDEO_ROUTE):
		d.ellipse([(x - 8) * s, (y - 8) * s, (x + 8) * s, (y + 8) * s], fill=(145, 75, 75), outline=(238, 229, 207))
		d.text((x * s, y * s), str(i + 1), font=mid, fill=(238, 229, 207), anchor="mm")
	return im


def write_layout_review(review_dir: str) -> None:
	os.makedirs(review_dir, exist_ok=True)
	build_layout_review(1).save(os.path.join(review_dir, "toa_b_g_layout_1x.png"))
	build_layout_review(2).save(os.path.join(review_dir, "toa_b_g_layout_2x.png"))
	with open(os.path.join(review_dir, "toa_b_g_placements.json"), "w", encoding="utf-8") as fh:
		json.dump(placements(), fh, ensure_ascii=False, indent=1)
		fh.write("\n")
	with open(os.path.join(review_dir, "toa_b_g_route.txt"), "w", encoding="utf-8") as fh:
		for i, (still, _x, _y, text) in enumerate(VIDEO_ROUTE):
			fh.write("%d. %s %s\n" % (i + 1, still, text))


def write_review(files: dict[str, Image.Image], review_dir: str) -> None:
	comp = composite(files)
	for stem, img in (("toa_b_g_ground_v02", files[GROUND_FILE]), ("toa_b_g_composite", comp)):
		img.save(os.path.join(review_dir, f"{stem}_1x.png"))
		img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(os.path.join(review_dir, f"{stem}_2x.png"))
