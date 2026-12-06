"""Tòa A floor 2 (PD-093): the layout as data, the art (ground, mezzanine, props) and the greybox review.

make_toa_a_kit.py imports this module and writes, checks and validates its files with floor 1's.

Same frame and conventions as floor 1 (make_toa_a_kit.py): 1600 x 704 px, origin top-left, inclusive rects
(x0, y0, x1, y1), 48 px wall faces, plaza side south. Stair 1 and stair 3 stand where they stand on floor 1, so a
player who climbs either arrives at the same spot one floor up.

The layout follows the owner's walk video of floor 2 (game/references/uit_toa_a_f2_video_v01); what is observed,
inferred or game-only is in docs/CAMPUS_REFERENCE.md (Tòa A floor 2).
"""
from __future__ import annotations

import json
import os

from PIL import Image, ImageDraw

import make_toa_a_kit as k

FLOOR_W = k.FLOOR_W
FLOOR_H = k.FLOOR_H
SOUTH_EDGE_Y = k.SOUTH_EDGE_Y

# Walkable floor.
FLOORS = {
	"north_band": (16, 64, 1583, 159),       # ping-pong (west), chair rows, the dark glass stretch, the column hall
	"west_band": (16, 160, 223, 335),        # the ping-pong area, down to the west corridor
	"west_corridor": (16, 336, 95, 479),     # beside the stair 3 well
	"game_hall": (224, 224, 783, 479),       # the double-height game hall (north part)
	"east_band": (1456, 160, 1583, 479),     # the east study hall along the windows
	"south_band": (16, 480, 1583, 655),      # stair 3 landing, the game hall (south part), the mezzanine, the study hall
	"balcony": (24, 656, 215, 683),          # the open balcony with a black railing and pots (v8 0:01)
}

# Closed blocks (rooms not filmed, stair wells, thick walls). The face of a block is its bottom 48 px.
BLOCKS = {
	"hall_north_rooms": (224, 160, 783, 223),   # behind the poster wall: WC, store, two doors (v8 0:00-0:01, 1:52)
	"middle_block": (784, 160, 1455, 479),      # the rooms in the middle, stair 1 in its south face
	"stair_3_well": (96, 336, 223, 479),        # stair 3: down to floor 1, up to floor 3 (closed)
	"glass_office": (800, 64, 1023, 119),       # the glass-partition office of the dark stretch (v8 1:20-1:27)
}

# Wall faces: (x0, x1, top, kind, label). top is the face's first row; the face is 48 px tall.
FACES = [
	# North outer wall: louvred windows all along (v8 0:48-1:35).
	(16, 239, 16, "louvre_windows", "Cửa sổ lá sách"),
	(240, 783, 16, "louvre_windows", "Cửa sổ lá sách, hàng ghế"),
	(784, 1023, 16, "plain", ""),
	(1024, 1439, 16, "louvre_windows", "Cửa sổ lá sách"),
	(1440, 1503, 16, "fire", "Tủ chữa cháy"),
	(1504, 1583, 16, "louvre_windows", ""),
	# The glass office of the dark stretch.
	(800, 1023, 72, "glass_partition", "Vách kính, bàn máy tính"),
	# The game hall's north wall (v8 0:00-0:05, 1:52, 2:02-2:08).
	(224, 263, 176, "wc", "WC"),
	(264, 295, 176, "purple_door", "Cửa tím"),
	(296, 327, 176, "white_door", "Cửa trắng"),
	(328, 375, 176, "store_blue", "Kho"),
	(376, 503, 176, "colour_glass", "Vách kính màu"),
	(504, 783, 176, "posters", "Tường poster cam, xanh"),
	# Stair 3 well and the middle block, south faces.
	(96, 111, 432, "plain", ""),
	(112, 167, 432, "stair", "Thang 3 xuống"),
	(168, 215, 432, "stair_closed", "Lên tầng 3"),
	(216, 223, 432, "plain", ""),
	(784, 959, 432, "white_exit", "EXIT"),
	(960, 1023, 432, "frosted_door", "Cửa kính mờ"),
	(1024, 1287, 432, "white_pipes", "Ống đỏ, máng cáp"),
	(1288, 1343, 432, "fire", "Tủ chữa cháy"),
	(1344, 1351, 432, "plain", ""),
	(1352, 1399, 432, "stair", "Thang 1 xuống"),
	(1400, 1447, 432, "stair_closed", "Lên tầng 3"),
	(1448, 1455, 432, "plain", ""),
]

# Stair flights drawn into the faces: id -> rect. The "down" flights are the ways back to floor 1.
STAIRS = {
	"stair_3_down": (112, 384, 167, 479),
	"stair_3_up": (168, 384, 215, 479),
	"stair_1_down": (1352, 400, 1399, 479),
	"stair_1_up": (1400, 400, 1447, 479),
}

# The mezzanine (v8 0:02-0:17): an overhead slab over the south band, reached by the red-black stair, closed in game.
MEZZANINE = (704, 480, 879, 655)
MEZZANINE_STAIR = (600, 480, 703, 519)    # rises east along the wall to the slab; its foot is the west end

EXITS = {
	"Stair3Down": (140, 488),   # exits[0], the way out: stair 3 down to floor 1
	"Stair1Down": (1376, 488),  # exits[1]: stair 1 down to floor 1
}
SPAWNS = {
	"stair_3": (140, 528, (0, 1)),
	"stair_1": (1376, 528, (0, 1)),
}
# InspectableSpots that do not leave the floor: id -> (x, y).
SPOTS = {
	"Stair3Up": (192, 488),
	"Stair1Up": (1424, 488),
	"MezzanineStair": (592, 500),
	"WcHall": (244, 232),
	"Pccc2": (1316, 488),
}

PROP_SIZES = {
	"billiard_table": (56, 28), "foosball_table": (36, 14), "pingpong_table": (52, 26), "exercise_bike": (12, 8),
	"mezzanine_stair": (104, 40), "study_desk": (28, 10), "chair_row": (48, 8), "swivel_chair": (12, 6), "metal_cabinet": (22, 10),
	"wood_cabinet": (20, 10), "bin_lidded": (10, 6), "column_white": (14, 8), "balcony_pot": (12, 6), "standee": (16, 4),
}
# The game tables: each gets its own InspectableSpot in front of it (pingpong, billiards, foosball "sắp có").
GAME_TABLES = {
	"billiard_table": [(272, 644), (368, 644), (464, 644), (560, 644)],
	"foosball_table": [(560, 268), (632, 268), (704, 268)],
	"pingpong_table": [(80, 124), (176, 124), (80, 280), (176, 280)],
}
PROPS = {
	**GAME_TABLES,
	"exercise_bike": [(488, 252)],
	"study_desk": [
		(1000, 492), (1064, 492), (1128, 492),        # along the middle block in the south study hall (v8 0:21-0:26)
		(960, 644), (1056, 644), (1152, 644),         # along the south windows
		(1544, 220), (1544, 288), (1544, 356),        # the east study hall (v8 0:48-1:06)
		(1120, 92), (1184, 92),                       # the column hall (v8 1:13-1:19)
	],
	"chair_row": [(304, 84), (376, 84), (448, 84), (520, 84), (592, 84), (320, 556), (512, 556)],
	"swivel_chair": [(1500, 236), (1500, 304)],
	"metal_cabinet": [(1196, 492), (1220, 492)],
	"wood_cabinet": [(1568, 500)],
	"bin_lidded": [(1462, 496), (700, 84), (40, 470)],
	"column_white": [(128, 204), (712, 654), (1264, 156), (1360, 156)],
	"balcony_pot": [(52, 680), (116, 680), (180, 680)],
	"standee": [(1296, 650)],
	"mezzanine_stair": [((MEZZANINE_STAIR[0] + MEZZANINE_STAIR[2] + 1) // 2, MEZZANINE_STAIR[3] + 1)],
}
MEZZANINE_RISE = 40   # the slab's height above the floor in screen pixels; its top is drawn this far up

# Seen in the walk video, in order (the greybox numbers them so the owner can follow the route).
VIDEO_ROUTE = [
	("1", 244, 250, "0:00 cửa WC, vách kính màu"),
	("2", 120, 668, "0:01 ban công, chậu cây"),
	("3", 348, 250, "0:01 kho dụng cụ"),
	("4", 600, 540, "0:02 thang đỏ lên gác lửng"),
	("5", 620, 300, "0:03 tường poster, bi lắc, xe đạp"),
	("6", 420, 600, "0:10 bàn bida"),
	("7", 790, 560, "0:16 dưới gác lửng"),
	("8", 1060, 560, "0:21 sảnh học tập nam"),
	("9", 1376, 560, "0:29 thang 1, tủ chữa cháy"),
	("10", 1220, 600, "0:37 tủ sắt xám, standee"),
	("11", 1520, 560, "0:42 góc đông, tủ gỗ"),
	("12", 1520, 320, "0:53 sảnh học tập đông"),
	("13", 1360, 120, "1:08 sảnh cột, cửa đôi kính"),
	("14", 1040, 140, "1:23 đoạn tối, vách kính"),
	("15", 480, 120, "1:30 sảnh sáng, hàng ghế"),
	("16", 128, 200, "1:38 bóng bàn"),
	("17", 56, 400, "1:46 hành lang tây"),
	("18", 280, 250, "1:52 cửa tím, cửa trắng"),
	("19", 400, 560, "1:55 vào lại sảnh bida"),
]
ZONE_LABELS = [
	(120, 230, "Khu bóng bàn"),
	(56, 300, "HL tây"),
	(480, 380, "Sảnh trò chơi (cao 2 tầng)"),
	(790, 600, "Gác lửng (trên đầu)"),
	(1120, 300, "Khối phòng (đóng)"),
	(1120, 610, "Sảnh học tập nam"),
	(1520, 420, "Sảnh học tập đông"),
	(1300, 96, "Sảnh cột"),
	(912, 146, "Đoạn tối (vách kính)"),
	(470, 140, "Sảnh sáng, hàng ghế"),
	(160, 356, "Giếng thang 3"),
	(120, 640, "Đầu thang 3"),
]
LEGEND_NOTES = [
	"Cùng khung 1600 x 704 với tầng 1: thang 1 và thang 3 nằm đúng chỗ như tầng 1, đi lên là tới cùng chỗ ở tầng 2. Thang 2 không vẽ.",
	"Nền kem đi được, lưới 16 px (1 m khoảng 18 px). Khối tối là phòng đóng hoặc giếng thang. Ô màu là mặt tường nhìn thấy.",
	"Ô nâu đậm là bàn chơi (bida, bi lắc, bóng bàn): bấm E báo minigame sắp có. Ô vàng nhạt là gác lửng trên đầu, đi bên dưới được.",
	"Thấy trong video: thang đỏ lên gác lửng, sảnh trò chơi, đi dưới gác lửng sang sảnh học tập, thang 1, rồi rẽ trái 4 lần quay về.",
	"Suy luận, cần xác nhận: khu nào ở mặt nào; WC, kho, vách kính màu, cửa tím ở tường bắc sảnh trò chơi; bóng bàn ở góc tây bắc.",
]


def placements() -> dict:
	return {
		"width": FLOOR_W,
		"height": FLOOR_H,
		"floors": FLOORS,
		"blocks": BLOCKS,
		"faces": FACES,
		"stairs": STAIRS,
		"mezzanine": MEZZANINE,
		"mezzanine_stair": MEZZANINE_STAIR,
		"exits": EXITS,
		"spawns": SPAWNS,
		"spots": SPOTS,
		"game_tables": GAME_TABLES,
		"props": PROPS,
		"prop_sizes": PROP_SIZES,
	}


def _inside(r, x, y) -> bool:
	return r[0] <= x <= r[2] and r[1] <= y <= r[3]


def on_floor(x: int, y: int) -> bool:
	return any(_inside(r, x, y) for r in FLOORS.values()) and not any(_inside(r, x, y) for r in BLOCKS.values())


def self_check() -> None:
	"""Layout sanity: spawns, exits and props stand on walkable floor, spawns are clear of the exits, the stairs of
	floor 1 line up, faces sit on the bottom of a block."""
	assert FLOOR_W <= 2048 and FLOOR_H <= 2048
	assert STAIRS["stair_1_down"] == k.STAIRS["stair_1"], "stair 1 must match floor 1"
	assert STAIRS["stair_3_down"] == k.STAIRS["stair_3"], "stair 3 must match floor 1"
	for name, (x, y, _) in SPAWNS.items():
		assert on_floor(x, y), name
		for ex, ey in EXITS.values():
			assert abs(x - ex) + abs(y - ey) > 32, (name, ex, ey)
	for name, (x, y) in list(EXITS.items()) + list(SPOTS.items()):
		assert on_floor(x, y), name
	for name, pts in PROPS.items():
		for x, y in pts:
			assert on_floor(x, y - 1), (name, x, y)
	for x0, x1, top, kind, _ in FACES:
		bottom = top + k.FACE_H - 1
		assert any(b[0] <= x0 and x1 <= b[2] and b[3] == bottom for b in BLOCKS.values()) or top == 16, (kind, x0)


# ---------------------------------------------------------------------------------------------------------------
# Art: the ground, the mezzanine overlay and the Y-sorted props. Same rules as floor 1 (make_toa_a_kit.py): colours
# strictly from upl_core_v1, binary alpha, light from the upper left, 3/4 top-down, 1 px = 1 game px.
# ---------------------------------------------------------------------------------------------------------------
OUT, DS, N1, N2, N3, N4 = k.OUT, k.DS, k.N1, k.N2, k.N3, k.N4
V1, V2, V3, V4 = k.V1, k.V2, k.V3, k.V4
E1, E2, E3, E4 = k.E1, k.E2, k.E3, k.E4
C1, C2, C3 = k.C1, k.C2, k.C3
W1, W2, W3 = k.W1, k.W2, k.W3
K1 = k.K1
B1, B2, B3 = k.B1, k.B2, k.B3
rect, px, frame, ellipse, new_img = k.rect, k.px, k.frame, k.ellipse, k.new_img
FACE_H = k.FACE_H

# Floor zones in shade (darker tiles): under the mezzanine (v8 0:15-0:17) and the dark stretch (v8 1:20-1:27).
SHADE = [
	(MEZZANINE[0], MEZZANINE[1], MEZZANINE[2], MEZZANINE[3]),
	(784, 120, 1023, 159),
]
# Daylight through the louvred windows falls on the floor along the outer walls (v8 0:10-0:12, 0:53, 1:30).
DAYLIGHT = [
	(16, 64, 239, 79), (240, 64, 783, 79), (1024, 64, 1439, 79), (1504, 64, 1583, 79),   # north windows
	(1560, 160, 1583, 479),                                                                # east windows
	(216, 636, 703, 655), (880, 636, 1583, 655),                                           # south windows
	(24, 640, 215, 655),                                                                   # the balcony opening
]
LIGHTS = [
	(320, 300), (480, 300), (640, 300), (400, 400), (560, 400), (320, 560), (480, 580), (640, 600),
	(120, 200), (120, 300), (56, 420), (960, 560), (1120, 560), (1280, 600), (1440, 580), (1520, 220),
	(1520, 360), (1120, 112), (1280, 112), (1400, 112), (400, 112), (560, 112), (880, 140), (960, 140),
	(792, 560), (840, 620),
]


def shaded_tiles(im, r) -> None:
	"""The same 60 cm tiles in shade: one step darker, the grout one step darker too."""
	x0, y0, x1, y1 = r
	rect(im, x0, y0, x1, y1, N3)
	for x in range(x0 - x0 % 32, x1 + 1, 32):
		if x >= x0:
			rect(im, x, y0, x, y1, N2)
	for y in range(y0 - y0 % 32, y1 + 1, 32):
		if y >= y0:
			rect(im, x0, y, x1, y, N2)
	k.speckle(im, r, [N2, E4], 0.012, 9)


def daylight(im, r) -> None:
	"""A pool of daylight through louvres: grout washed out, thin slat shadows across the light."""
	x0, y0, x1, y1 = r
	rect(im, x0, y0, x1, y1, N4)
	horizontal = (x1 - x0) >= (y1 - y0)
	if horizontal:
		for y in range(y0 + 2, y1 + 1, 4):
			for x in range(x0, x1 + 1, 40):
				rect(im, x + 2, y, min(x + 31, x1), y, N3)
	else:
		for x in range(x0 + 2, x1 + 1, 4):
			for y in range(y0, y1 + 1, 40):
				rect(im, x, y + 2, x, min(y + 31, y1), N3)


def reflection(im, cx, cy, dark: bool) -> None:
	"""A ceiling tube light mirrored in the glossy tiles (v8 0:48, 1:00): a short bright streak."""
	if dark:
		k.ceiling_light(im, cx, cy)
		return
	rect(im, cx - 2, cy - 6, cx + 2, cy + 6, N3)
	rect(im, cx - 1, cy - 5, cx + 1, cy + 5, N4)


def red_pipe(im, x0, x1, y) -> None:
	"""The red sprinkler main with its hangers, high on the wall (v8 0:21-0:26, 0:48)."""
	rect(im, x0, y, x1, y + 1, W1)
	rect(im, x0, y, x1, y, W2)
	for x in range(x0 + 8, x1, 32):
		rect(im, x, y - 2, x, y - 1, N1)


def cable_tray(im, x0, x1, y) -> None:
	rect(im, x0, y, x1, y + 2, N2)
	rect(im, x0, y, x1, y, N3)
	rect(im, x0, y + 2, x1, y + 2, N1)


def wall_fan(im, cx, cy) -> None:
	"""A wall fan (v8 0:05-0:12): a round cage on a short bracket."""
	ellipse(im, cx - 5, cy - 5, cx + 5, cy + 5, OUT)
	ellipse(im, cx - 4, cy - 4, cx + 4, cy + 4, N3)
	for d in (-2, 0, 2):
		rect(im, cx + d, cy - 3, cx + d, cy + 3, N2)
	rect(im, cx - 1, cy - 1, cx + 1, cy + 1, N1)
	rect(im, cx - 1, cy + 6, cx + 1, cy + 8, N2)


def exit_sign(im, cx, y) -> None:
	rect(im, cx - 9, y, cx + 8, y + 6, OUT)
	rect(im, cx - 8, y + 1, cx + 7, y + 5, V2)
	k.draw_text(im, cx - 7, y + 1, "EXIT", N4)


# --- wall faces --------------------------------------------------------------------------------------------------
def face_louvre_windows(im, x0, x1, top):
	"""The outer wall (v8 0:10-0:12, 0:53, 1:30): white wall, tall white louvred windows with daylight behind."""
	k.face_base(im, x0, x1, top, N4, skirting=N3)
	for wx in range(x0 + 6, x1 - 30, 40):
		wx1 = min(wx + 31, x1 - 4)
		rect(im, wx - 1, top + 5, wx1 + 1, top + 42, N2)
		rect(im, wx, top + 6, wx1, top + 41, C3)
		for y in range(top + 7, top + 41, 3):
			rect(im, wx, y, wx1, y, N4)
			rect(im, wx, y + 1, wx1, y + 1, N3)
		rect(im, (wx + wx1) // 2, top + 6, (wx + wx1) // 2, top + 41, N2)


def face_glass_partition(im, x0, x1, top):
	"""The glass-partitioned office of the dark stretch (v8 1:20-1:27): aluminium frames, a dim room behind with
	desks and computers, a glass door."""
	k.face_base(im, x0, x1, top, N3, skirting=N2)
	rect(im, x0, top + 4, x1, top + 43, C1)
	for dx in range(x0 + 8, x1 - 30, 52):
		rect(im, dx, top + 30, dx + 29, top + 33, E1)          # desk
		rect(im, dx, top + 30, dx + 29, top + 30, E2)
		rect(im, dx + 6, top + 20, dx + 15, top + 28, OUT)     # monitor
		rect(im, dx + 7, top + 21, dx + 14, top + 26, C2)
		rect(im, dx + 10, top + 29, dx + 11, top + 29, OUT)
		rect(im, dx + 20, top + 24, dx + 26, top + 29, DS)      # chair back
	for x in range(x0, x1 + 1, 28):                               # mullions
		rect(im, x, top + 4, x + 1, top + 43, N2)
		rect(im, x, top + 4, x, top + 43, N3)
	rect(im, x0, top + 12, x1, top + 13, N2)                      # transom bar
	for x in range(x0 + 6, x1 - 8, 28):                            # reflections on the glass
		rect(im, x, top + 16, x, top + 22, C2)
		rect(im, x + 2, top + 15, x + 2, top + 19, C3)
	cx = (x0 + x1) // 2                                            # glass door
	rect(im, cx - 9, top + 14, cx + 9, top + 45, N2)
	rect(im, cx - 8, top + 15, cx + 8, top + 45, C2)
	rect(im, cx, top + 15, cx, top + 45, N2)
	rect(im, cx - 3, top + 28, cx - 2, top + 33, N4)
	rect(im, cx + 2, top + 28, cx + 3, top + 33, N4)


def face_plain(im, x0, x1, top):
	k.face_base(im, x0, x1, top, N4, dado=N3)


def face_purple_door(im, x0, x1, top):
	"""The violet door by the WC (v8 1:52): a painted door with a glass light."""
	k.face_base(im, x0, x1, top, N4, dado=N3)
	cx = (x0 + x1) // 2
	rect(im, cx - 10, top + 7, cx + 9, top + 45, OUT)
	rect(im, cx - 9, top + 8, cx + 8, top + 45, B3)
	rect(im, cx - 7, top + 10, cx + 6, top + 20, C3)
	rect(im, cx - 6, top + 11, cx - 4, top + 11, N4)
	rect(im, cx - 7, top + 24, cx + 6, top + 43, B2)
	rect(im, cx - 7, top + 24, cx + 6, top + 24, B3)
	rect(im, cx + 4, top + 28, cx + 5, top + 29, N4)


def face_white_door(im, x0, x1, top):
	"""White door with a glass light (v8 1:52)."""
	k.face_base(im, x0, x1, top, N4, dado=N3)
	k.white_door(im, (x0 + x1) // 2, top, disc=False, with_plate=False)


def face_store_blue(im, x0, x1, top):
	"""The cleaning store (v8 0:01.5): a bright blue wall with a louvre vent, a dark doorway with a broom and red and
	yellow buckets."""
	k.face_base(im, x0, x1, top, C3, skirting=C2)
	for y in range(top + 8, top + 24, 2):
		rect(im, x0 + 3, y, x0 + 14, y, N4)
	frame(im, x0 + 2, top + 7, x0 + 15, top + 24, C2)
	rect(im, x0 + 18, top + 9, x1 - 3, top + 45, OUT)
	rect(im, x0 + 19, top + 10, x1 - 4, top + 45, DS)
	rect(im, x0 + 21, top + 36, x0 + 28, top + 45, W2)       # red bucket
	rect(im, x0 + 21, top + 36, x0 + 28, top + 36, W3)
	rect(im, x0 + 29, top + 38, x0 + 35, top + 45, W3)       # yellow bucket
	rect(im, x0 + 29, top + 38, x0 + 35, top + 38, E4)
	ImageDraw.Draw(im).line([(x1 - 6, top + 12), (x1 - 11, top + 42)], fill=E3)   # broom leaning on the jamb
	rect(im, x1 - 13, top + 42, x1 - 8, top + 45, E1)


def face_posters(im, x0, x1, top):
	"""The big orange and blue panel wall of the game hall (v8 0:03-0:05): framed panels with the UIT values; only
	SÁNG TẠO and PHỤNG SỰ are legible in the video, the other panels are drawn without text."""
	k.face_base(im, x0, x1, top, N4)
	pw = 36
	n = (x1 - x0 + 1 - 4) // (pw + 4)
	start = x0 + (x1 - x0 + 1 - n * (pw + 4) + 4) // 2
	words = {1: "SANG TAO", 3: "PHUNG SU"}
	for i in range(n):
		x = start + i * (pw + 4)
		blue_top = i % 2 == 0
		rect(im, x - 1, top + 4, x + pw, top + 43, B1)          # navy frame
		rect(im, x, top + 5, x + pw - 1, top + 16, B2 if blue_top else W3)
		rect(im, x, top + 18, x + pw - 1, top + 42, W3 if i % 3 != 2 else B2)
		rect(im, x, top + 17, x + pw - 1, top + 17, B1)
		if blue_top:
			ellipse(im, x + pw // 2 - 4, top + 7, x + pw // 2 + 4, top + 15, N4)
			ellipse(im, x + pw // 2 - 2, top + 9, x + pw // 2 + 2, top + 13, B2)
		else:
			rect(im, x + pw // 2 - 1, top + 7, x + pw // 2 + 1, top + 14, B1)
		rect(im, x + 1, top + 19, x + 3, top + 19, E4 if i % 3 != 2 else B3)   # glare
		rect(im, x + 1, top + 20, x + 1, top + 26, E4 if i % 3 != 2 else B3)
		if i in words and i % 3 != 2:
			label = words[i]
			k.draw_text(im, x + (pw - k.text_width(label)) // 2, top + 28, label, B1)
		elif i % 3 != 2:
			for y in range(top + 28, top + 38, 3):
				rect(im, x + 6, y, x + pw - 7 - (y % 4), y, E3)
	wall_fan(im, x1 - 10 if start + n * (pw + 4) < x1 - 14 else x0 + 2, top + 12)


def face_white_exit(im, x0, x1, top):
	"""The middle block under the mezzanine (v8 0:15-0:17): white wall, glass double doors to the rooms behind,
	the red sprinkler main, an EXIT sign."""
	k.face_base(im, x0, x1, top, N4, dado=N3)
	red_pipe(im, x0, x1, top + 5)
	k.glass_double_door(im, x0 + 40, top, "")
	k.glass_double_door(im, x0 + 128, top, "")
	exit_sign(im, x0 + 84, top + 10)


def face_frosted_door(im, x0, x1, top):
	"""A frosted glass door in an aluminium frame with a transom light (v8 0:34)."""
	k.face_base(im, x0, x1, top, N4, dado=N3)
	red_pipe(im, x0, x1, top + 5)
	cx = (x0 + x1) // 2
	rect(im, cx - 12, top + 8, cx + 11, top + 45, N2)
	rect(im, cx - 11, top + 9, cx + 10, top + 15, C2)
	rect(im, cx - 11, top + 17, cx + 10, top + 45, C3)
	rect(im, cx - 11, top + 16, cx + 10, top + 16, N2)
	for y in range(top + 19, top + 44, 4):
		rect(im, cx - 9, y, cx - 9 + (y * 7) % 12, y, N4)
	rect(im, cx + 6, top + 29, cx + 7, top + 33, N1)


def face_white_pipes(im, x0, x1, top):
	"""The study hall's wall (v8 0:21-0:26, 0:37): white wall, the red sprinkler main and the grey cable tray, room
	doors with blank plates, wall fans, a grey electrical box."""
	k.face_base(im, x0, x1, top, N4, dado=N3)
	red_pipe(im, x0, x1, top + 5)
	cable_tray(im, x0, x1, top + 8)
	for cx in (x0 + 40, x0 + 116):
		k.white_door(im, cx, top, "", disc=False)
	for fx in (x0 + 86, x0 + 226):
		wall_fan(im, fx, top + 20)
	ex = x0 + 238                                               # grey electrical box
	rect(im, ex, top + 16, ex + 13, top + 33, OUT)
	rect(im, ex + 1, top + 17, ex + 12, top + 32, N3)
	rect(im, ex + 1, top + 17, ex + 12, top + 17, N4)
	rect(im, ex + 3, top + 24, ex + 5, top + 25, W2)


FACE_DRAW = {
	"louvre_windows": face_louvre_windows, "fire": k.face_fire, "glass_partition": face_glass_partition,
	"wc": k.face_wc, "purple_door": face_purple_door, "white_door": face_white_door, "store_blue": face_store_blue,
	"colour_glass": k.face_colour_glass, "posters": face_posters, "plain": face_plain, "stair": face_plain,
	"stair_closed": face_plain, "white_exit": face_white_exit, "frosted_door": face_frosted_door,
	"white_pipes": face_white_pipes,
}


def closed_barrier(im, x0, x1, y) -> None:
	"""A red and white barrier across the flight up to floor 3 (game-only: the floor is not in the game)."""
	rect(im, x0 + 2, y - 1, x0 + 3, y + 9, OUT)
	rect(im, x1 - 3, y - 1, x1 - 2, y + 9, OUT)
	rect(im, x0 + 2, y, x1 - 2, y + 3, OUT)
	for x in range(x0 + 3, x1 - 2, 6):
		rect(im, x, y + 1, min(x + 2, x1 - 3), y + 2, W2)
		rect(im, x + 3, y + 1, min(x + 5, x1 - 3), y + 2, N4)


def block_north_doors(im) -> None:
	"""Doors on the north side of the blocks, seen on their wall top (game convention, as floor 1): the glass double
	doors in yellow aluminium frames along the column hall (v8 1:08-1:19) and the dark doorways of the north rooms of
	the game hall along the west corridor and the bright hall (v8 1:44-1:52)."""
	y = BLOCKS["middle_block"][1]
	for cx in (1104, 1248, 1392):
		rect(im, cx - 14, y, cx + 13, y + 5, W3)
		rect(im, cx - 12, y + 1, cx - 1, y + 3, C3)
		rect(im, cx + 1, y + 1, cx + 11, y + 3, C3)
		rect(im, cx - 12, y + 1, cx - 9, y + 1, N4)
		k.plate(im, cx, y + 8, "")
	y = BLOCKS["hall_north_rooms"][1]
	for cx in (304, 464, 624):
		rect(im, cx - 10, y, cx + 9, y + 5, N2)
		rect(im, cx - 8, y + 1, cx + 7, y + 4, OUT)


def draw_south_edge(im) -> None:
	"""South of the floor: the balcony with its black railing (v8 0:01), then the louvred south wall seen from above;
	beyond, the tree tops and the road below (v8 0:01)."""
	y0 = SOUTH_EDGE_Y
	# Outside: tree tops along the whole front, the road below the balcony.
	rect(im, 0, y0, FLOOR_W - 1, FLOOR_H - 1, V2)
	k.speckle(im, (0, y0, FLOOR_W - 1, FLOOR_H - 1), [V3, V1], 0.12, 71)
	for i, cx in enumerate(range(8, FLOOR_W, 26)):
		cy = y0 + 22 + (i * 7) % 18
		r = 10 + (i * 5) % 6
		ellipse(im, cx - r, cy - r + 2, cx + r, cy + r + 2, V1)
		ellipse(im, cx - r + 1, cy - r, cx + r - 2, cy + r - 2, V2)
		ellipse(im, cx - r + 3, cy - r + 2, cx + r - 7, cy + 1, V3)
		k.speckle(im, (cx - r, cy - r, cx + r, cy + r), [V4], 0.04, 80 + i)
	bx0, by0, bx1, by1 = FLOORS["balcony"]
	rect(im, bx0, by1 + 5, bx1, FLOOR_H - 1, N1)                     # the road beyond the railing
	for x in range(bx0 + 4, bx1, 16):
		rect(im, x, by1 + 12, x + 7, by1 + 12, N4)
	rect(im, bx0 + 30, by1 + 7, bx0 + 52, by1 + 15, N4)               # a parked car seen from above
	rect(im, bx0 + 34, by1 + 8, bx0 + 48, by1 + 14, C3)
	rect(im, bx0 + 120, by1 + 7, bx0 + 142, by1 + 15, C2)
	rect(im, bx0 + 124, by1 + 8, bx0 + 138, by1 + 14, C3)
	# Balcony floor: sunlit tiles, a granite sill at the opening, the black railing on its edge.
	rect(im, bx0, by0, bx1, by1, N4)
	for x in range(bx0, bx1 + 1, 16):
		rect(im, x, by0, x, by1, N3)
	rect(im, bx0, by0 + 14, bx1, by0 + 14, N3)
	k.granite_band(im, bx0, by0, bx1, by0 + 1, 73)
	rect(im, bx0, by1 + 1, bx1, by1 + 2, OUT)
	rect(im, bx0, by1 + 1, bx1, by1 + 1, N1)
	for x in range(bx0, bx1 + 1, 6):
		rect(im, x, by1 + 1, x, by1 + 4, OUT)
	# Walls either side of the balcony and the south wall: louvred glass seen from above.
	k.wall_top(im, 0, y0, bx0 - 1, FLOOR_H - 1)
	k.wall_top(im, bx1 + 1, y0, bx1 + 8, by1 + 4)
	x0 = bx1 + 1
	rect(im, x0, y0, FLOOR_W - 1, y0 + 15, C1)
	for x in range(x0, FLOOR_W, 6):
		rect(im, x, y0, x + 1, y0 + 15, N4)
	rect(im, x0, y0, FLOOR_W - 1, y0, N2)
	rect(im, x0, y0 + 15, FLOOR_W - 1, y0 + 15, OUT)


def build_ground() -> Image.Image:
	im = new_img(FLOOR_W, FLOOR_H, DS)
	k.speckle(im, (0, 0, FLOOR_W - 1, FLOOR_H - 1), [OUT], 0.02, 2)
	for name, r in FLOORS.items():
		if name != "balcony":
			k.floor_tiles(im, r)
	for r in DAYLIGHT:
		daylight(im, r)
	for r in SHADE:
		shaded_tiles(im, r)
	# The shadow line under the mezzanine's open west edge (v8 0:16).
	mx0, my0, mx1, my1 = MEZZANINE
	rect(im, mx0, my0, mx0 + 3, my1, N2)
	# Outer wall tops; the east wall has windows on its inner edge (v8 0:48-1:06).
	k.wall_top(im, 0, 8, FLOOR_W - 1, 15)
	k.wall_top(im, 0, 8, 15, SOUTH_EDGE_Y - 1)
	k.wall_top(im, FLOOR_W - 16, 8, FLOOR_W - 1, SOUTH_EDGE_Y - 1)
	rect(im, FLOOR_W - 16, 64, FLOOR_W - 13, SOUTH_EDGE_Y - 1, C3)
	for y in range(64, SOUTH_EDGE_Y, 6):
		rect(im, FLOOR_W - 16, y, FLOOR_W - 13, y + 1, N4)
	for r in BLOCKS.values():
		k.block_top(im, r)
	for x0, x1, top, kind, _ in FACES:
		FACE_DRAW[kind](im, x0, x1, top)
	block_north_doors(im)
	for name, (sx0, sy0, sx1, sy1) in STAIRS.items():
		k.stair_alcove(im, sx0, sx1, sy0, sy1, "THANG" if name.endswith("down") else "")
		if name.endswith("up"):
			closed_barrier(im, sx0, sx1, sy1 - 16)
	draw_south_edge(im)
	k.mat(im, 228, 224, 259, 231, C2, C1, 75)               # the blue mat at the WC door (v8 0:00)
	for cx, cy in LIGHTS:
		dark = any(_inside(r, cx, cy) for r in SHADE)
		reflection(im, cx, cy, dark)
	return im


# --- the mezzanine (drawn over the player, faded by CanopyFade when the player is under it) ----------------------
def mezzanine_origin() -> tuple[int, int]:
	return MEZZANINE[0], MEZZANINE[1] - MEZZANINE_RISE


def build_mezzanine() -> Image.Image:
	"""The mezzanine over the east end of the game hall (v8 0:02-0:17): its tiled floor seen from above with a few
	chairs, the black railing along its open edges, the white fascia with a red edge line."""
	mx0, my0, mx1, my1 = MEZZANINE
	w = mx1 - mx0 + 1
	top_h = my1 - my0 + 1
	im = new_img(w, top_h + 8)
	rect(im, 0, 0, w - 1, top_h - 1, N3)
	for x in range(0, w, 32):
		rect(im, x, 0, x, top_h - 1, N2)
	for y in range(0, top_h, 32):
		rect(im, 0, y, w - 1, y, N2)
	k.speckle(im, (0, 0, w - 1, top_h - 1), [N2, E4], 0.012, 77)
	for i, cx in enumerate(range(40, w - 20, 22)):           # chairs and a table up there (v8 0:05, 0:07)
		rect(im, cx, 12, cx + 9, 17, B1)
		rect(im, cx, 18, cx + 9, 21, B2)
	rect(im, 36, 30, w - 24, 40, E2)
	rect(im, 36, 30, w - 24, 31, E3)
	rect(im, 36, 41, w - 24, 42, E1)
	# The black railing: west and north edges, posts every 8 px, a top rail.
	rect(im, 0, 0, 1, top_h + 7, OUT)
	rect(im, 0, 0, w - 1, 1, OUT)
	for y in range(4, top_h, 8):
		rect(im, 2, y, 4, y, OUT)
	for x in range(6, w, 8):
		rect(im, x, 2, x, 4, OUT)
	# The fascia: the slab's south face.
	rect(im, 0, top_h, w - 1, top_h + 7, N4)
	rect(im, 0, top_h, w - 1, top_h, N2)
	rect(im, 0, top_h + 5, w - 1, top_h + 6, W1)
	rect(im, 0, top_h + 7, w - 1, top_h + 7, OUT)
	return im


# --- Y-sorted props ----------------------------------------------------------------------------------------------
def build_billiard_table() -> Image.Image:
	"""Pool table (v8 0:10-0:12): blue cloth, dark wood rails with sights, six pockets, a curved wooden apron."""
	im = new_img(60, 40)
	rect(im, 1, 1, 58, 27, E1)
	rect(im, 1, 1, 58, 2, E2)
	rect(im, 1, 1, 2, 27, E2)
	rect(im, 4, 4, 55, 24, B2)
	rect(im, 4, 4, 55, 5, B1)
	rect(im, 4, 4, 5, 24, B1)
	for x in range(13, 50, 9):
		px(im, x, 2, N4)
		px(im, x, 26, E3)
	for x, y in ((3, 3), (29, 3), (56, 3), (3, 25), (29, 25), (56, 25)):
		rect(im, x - 1, y - 1, x + 1, y + 1, OUT)
	rect(im, 15, 13, 16, 14, N4)                              # cue ball
	for (x, y), c in zip(((40, 14), (42, 13), (42, 15), (44, 12), (44, 14), (44, 16)), (W3, W2, OUT, B3, W1, V3)):
		rect(im, x, y, x + 1, y + 1, c)
	rect(im, 1, 28, 58, 33, K1)                               # apron
	rect(im, 1, 28, 58, 28, E2)
	rect(im, 2, 34, 8, 39, K1)                                # curved legs
	rect(im, 51, 34, 57, 39, K1)
	rect(im, 9, 34, 15, 35, K1)
	rect(im, 44, 34, 50, 35, K1)
	rect(im, 2, 34, 3, 38, E1)
	rect(im, 2, 39, 8, 39, OUT)
	rect(im, 51, 39, 57, 39, OUT)
	return k.outline_prop(im)


def build_foosball_table() -> Image.Image:
	"""Foosball table (v8 0:03-0:07): dark cabinet printed SOCCER with yellow splashes, a green field, chrome rods with
	red and blue players, black legs."""
	im = new_img(40, 30)
	rect(im, 1, 1, 38, 15, K1)
	rect(im, 1, 1, 38, 1, E1)
	rect(im, 3, 3, 36, 13, V2)
	rect(im, 19, 3, 20, 13, V3)
	rect(im, 3, 6, 3, 10, N4)
	rect(im, 36, 6, 36, 10, N4)
	for i, x in enumerate((7, 11, 15, 24, 28, 32)):
		rect(im, x, 1, x, 16, N3)
		c = W2 if i % 2 == 0 else B2
		for y in (5, 10) if i not in (0, 5) else (8,):
			rect(im, x - 1, y - 1, x + 1, y, c)
		rect(im, x, 16, x, 17, OUT)
	rect(im, 1, 16, 38, 23, K1)
	rect(im, 1, 16, 38, 16, E1)
	k.draw_text(im, 8, 18, "SOCCER", N4)
	for x, y in ((4, 18), (33, 20), (35, 17), (5, 22)):
		px(im, x, y, W3)
	rect(im, 3, 24, 6, 29, OUT)
	rect(im, 33, 24, 36, 29, OUT)
	rect(im, 4, 24, 4, 28, N1)
	return k.outline_prop(im)


def build_pingpong_table() -> Image.Image:
	"""Table-tennis table (v8 1:35-1:43): a dark top with white lines, a net across the middle, folding legs."""
	im = new_img(56, 34)
	rect(im, 1, 3, 54, 21, C1)
	k.frame(im, 1, 3, 54, 21, N4)
	rect(im, 2, 12, 53, 12, N4)
	rect(im, 2, 4, 26, 4, C2)
	rect(im, 1, 22, 54, 23, DS)
	rect(im, 27, 1, 28, 23, N3)                                # net
	for y in range(2, 22, 2):
		px(im, 27, y, B1)
	rect(im, 27, 1, 28, 1, N4)
	for x in (4, 50):
		rect(im, x, 24, x + 1, 32, N1)
	rect(im, 12, 24, 13, 30, N1)
	rect(im, 42, 24, 43, 30, N1)
	rect(im, 4, 30, 51, 30, N1)
	for x in (3, 11, 41, 49):
		rect(im, x, 32, x + 2, 33, OUT)
	return k.outline_prop(im)


def build_exercise_bike() -> Image.Image:
	"""Exercise bike by the poster wall (v8 0:03): silver frame and flywheel housing, black saddle and handlebars,
	red pedal cranks, two floor stabilisers."""
	im = new_img(18, 28)
	rect(im, 2, 24, 15, 25, N1)
	rect(im, 1, 26, 4, 27, OUT)
	rect(im, 13, 26, 16, 27, OUT)
	ImageDraw.Draw(im).line([(4, 23), (6, 6)], fill=N3, width=2)
	rect(im, 12, 11, 13, 23, N2)
	rect(im, 12, 11, 12, 23, N3)
	ellipse(im, 1, 14, 9, 22, N2)
	ellipse(im, 2, 15, 7, 20, N3)
	rect(im, 4, 17, 5, 18, W2)
	rect(im, 9, 18, 11, 19, W2)
	rect(im, 10, 8, 16, 10, OUT)
	rect(im, 11, 8, 15, 8, DS)
	rect(im, 3, 4, 9, 5, OUT)
	rect(im, 6, 2, 9, 3, DS)
	return k.outline_prop(im)


def build_mezzanine_stair() -> Image.Image:
	"""The red-and-black stair up to the mezzanine (v8 0:02): ten steps rising east, red treads with black margins and
	risers, a white side stringer, a stainless rail. Its footprint is the whole flight."""
	sx0, sy0, sx1, sy1 = MEZZANINE_STAIR
	w = sx1 - sx0 + 1
	d = sy1 - sy0 + 1
	steps = 10
	sw = w // steps
	rise = MEZZANINE_RISE // steps
	im = new_img(w, d + MEZZANINE_RISE)
	h_img = d + MEZZANINE_RISE
	post_tops = []
	for i in range(steps):
		x0 = i * sw
		x1 = w - 1 if i == steps - 1 else x0 + sw - 1
		h = (i + 1) * rise
		t0 = h_img - d - h                  # top face rows t0 .. t0 + d - 1
		t1 = t0 + d - 1
		rect(im, x0, t0, x1, t1, OUT)
		rect(im, x0 + 2, t0 + 6, x1, t1 - 6, W1)
		rect(im, x0 + 2, t0 + 6, x0 + 3, t1 - 6, W2)
		rect(im, x0, t0, x0 + 1, t1, DS)                 # riser edge
		rect(im, x0, t1 + 1, x1, h_img - 1, N4)           # the stringer below this tread
		rect(im, x0, t1 + 1, x1, t1 + 1, N3)
		rect(im, x1, t1 + 1, x1, h_img - 1, N3)
		post_tops.append((x0 + 2, t1 - 12))
		rect(im, x0 + 2, t1 - 12, x0 + 2, t1 - 1, N3)
	d_ = ImageDraw.Draw(im)
	d_.line([post_tops[0], post_tops[-1]], fill=N4)
	d_.line([(post_tops[0][0], post_tops[0][1] + 1), (post_tops[-1][0], post_tops[-1][1] + 1)], fill=N2)
	rect(im, 0, h_img - 1, w - 1, h_img - 1, N2)
	return im


def build_study_desk() -> Image.Image:
	"""Study desk with two chairs behind it (v8 0:21-0:26, 1:13): a blue top, yellow legs, blue chairs."""
	im = new_img(30, 24)
	for cx in (6, 18):
		rect(im, cx, 1, cx + 7, 7, B1)
		rect(im, cx + 1, 2, cx + 6, 6, B2)
	rect(im, 1, 7, 28, 15, C2)
	rect(im, 1, 7, 28, 7, C3)
	rect(im, 1, 16, 28, 17, C1)
	for x in (2, 26):
		rect(im, x, 18, x + 1, 23, W3)
		rect(im, x + 1, 18, x + 1, 23, E3)
	rect(im, 9, 10, 13, 12, N4)
	return k.outline_prop(im)


def build_chair_row() -> Image.Image:
	"""A row of four blue chairs on chrome legs along the windows (v8 1:28-1:35)."""
	im = new_img(48, 16)
	for i in range(4):
		x = 1 + i * 12
		rect(im, x, 1, x + 9, 6, B1)
		rect(im, x + 1, 2, x + 8, 5, B2)
		rect(im, x, 7, x + 9, 10, B2)
		rect(im, x, 7, x + 9, 7, B3)
		rect(im, x + 1, 11, x + 1, 15, N2)
		rect(im, x + 8, 11, x + 8, 15, N2)
	return k.outline_prop(im)


def build_swivel_chair() -> Image.Image:
	"""Black office swivel chair (v8 0:53-0:55)."""
	im = new_img(12, 18)
	rect(im, 2, 1, 9, 8, OUT)
	rect(im, 3, 2, 8, 7, DS)
	rect(im, 1, 9, 10, 11, DS)
	rect(im, 1, 9, 10, 9, N1)
	rect(im, 5, 12, 6, 14, N1)
	rect(im, 1, 15, 10, 15, N1)
	for x in (1, 5, 10):
		rect(im, x, 16, x, 17, OUT)
	return k.outline_prop(im)


def build_metal_cabinet() -> Image.Image:
	"""Grey steel two-door cabinet (v8 0:37-0:40)."""
	im = new_img(24, 44)
	rect(im, 1, 1, 22, 42, N2)
	rect(im, 1, 1, 22, 2, N3)
	rect(im, 2, 3, 21, 40, N3)
	rect(im, 11, 3, 12, 40, N2)
	rect(im, 2, 3, 3, 40, N4)
	rect(im, 9, 18, 9, 24, N1)
	rect(im, 14, 18, 14, 24, N1)
	for y in (6, 8, 10):
		rect(im, 5, y, 8, y, N2)
	rect(im, 1, 41, 22, 43, N1)
	return k.outline_prop(im)


def build_wood_cabinet() -> Image.Image:
	"""Tall wooden cabinet in the east corner (v8 0:42-0:47)."""
	im = new_img(22, 48)
	rect(im, 1, 1, 20, 46, E2)
	rect(im, 1, 1, 20, 2, E3)
	rect(im, 2, 3, 3, 44, E3)
	rect(im, 10, 3, 11, 44, E1)
	rect(im, 2, 24, 19, 24, E1)
	rect(im, 8, 12, 8, 16, E4)
	rect(im, 13, 12, 13, 16, E4)
	rect(im, 1, 45, 20, 47, E1)
	return k.outline_prop(im)


def build_bin_lidded() -> Image.Image:
	"""Swing-lid bin with a blue liner (v8 0:00, 1:30)."""
	im = new_img(10, 14)
	rect(im, 1, 1, 8, 4, N3)
	rect(im, 1, 1, 8, 1, N4)
	rect(im, 1, 4, 8, 4, C2)
	rect(im, 1, 5, 8, 13, N4)
	rect(im, 7, 5, 8, 13, N3)
	rect(im, 1, 13, 8, 13, N2)
	return k.outline_prop(im)


def build_column_white() -> Image.Image:
	"""Square white column with a tan skirting (v8 0:08, 1:08-1:19, 1:38): a lit left face, a shaded right edge."""
	im = new_img(16, 62)
	rect(im, 1, 0, 14, 61, N3)
	rect(im, 1, 0, 5, 61, N4)
	rect(im, 12, 0, 14, 61, N2)
	rect(im, 1, 56, 14, 61, E3)
	rect(im, 1, 56, 14, 56, E4)
	rect(im, 12, 57, 14, 61, E2)
	return k.outline_prop(im)


def build_balcony_pot() -> Image.Image:
	"""A potted plant on the balcony (v8 0:01): leafy green in a white pot."""
	im = new_img(12, 20)
	rect(im, 2, 12, 9, 19, N4)
	rect(im, 2, 12, 9, 13, N3)
	rect(im, 8, 14, 9, 19, N3)
	ellipse(im, 1, 2, 10, 13, V1)
	ellipse(im, 2, 1, 9, 11, V2)
	for x, y in ((4, 3), (7, 5), (3, 7), (6, 9)):
		rect(im, x, y, x + 1, y + 1, V3)
	px(im, 5, 2, V4)
	return k.outline_prop(im)


PROP_BUILDERS = {
	"billiard_table": build_billiard_table, "foosball_table": build_foosball_table,
	"pingpong_table": build_pingpong_table, "exercise_bike": build_exercise_bike,
	"mezzanine_stair": build_mezzanine_stair, "study_desk": build_study_desk, "chair_row": build_chair_row,
	"swivel_chair": build_swivel_chair, "metal_cabinet": build_metal_cabinet, "wood_cabinet": build_wood_cabinet,
	"bin_lidded": build_bin_lidded, "column_white": build_column_white, "balcony_pot": build_balcony_pot,
}
GROUND = "toa_a_f2_ground_v01.png"
MEZZANINE_PNG = "prop_toa_a_mezzanine_v01.png"


def outputs() -> dict[str, Image.Image]:
	"""Floor 2's runtime files; the standee is floor 1's."""
	files = {GROUND: build_ground(), MEZZANINE_PNG: build_mezzanine()}
	for name, builder in PROP_BUILDERS.items():
		files[f"prop_toa_a_{name}_v01.png"] = builder()
	return files


def composite(files: dict[str, Image.Image]) -> Image.Image:
	"""The ground, every prop at its foot point in Y order, the mezzanine on top: the review of the whole floor."""
	im = files[GROUND].copy()
	items = []
	for name, pts in PROPS.items():
		key = f"prop_toa_a_{name}_v01.png"
		spr = files[key] if key in files else k.PROP_BUILDERS[name]()
		for x, y in pts:
			items.append((y, x, spr))
	for y, x, spr in sorted(items, key=lambda t: t[0]):
		im.alpha_composite(spr, (x - spr.width // 2, y - spr.height))
	im.alpha_composite(files[MEZZANINE_PNG], mezzanine_origin())
	return im


def write_review(files: dict[str, Image.Image]) -> None:
	comp = composite(files)
	for stem, img in (("toa_a_f2_ground", files[GROUND]), ("toa_a_f2_composite", comp)):
		img.save(os.path.join(k.REVIEW_DIR, f"{stem}_1x.png"))
		img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(os.path.join(k.REVIEW_DIR, f"{stem}_2x.png"))


# ---------------------------------------------------------------------------------------------------------------
# Greybox review (Checkpoint 1): not a game asset.
# ---------------------------------------------------------------------------------------------------------------
FACE_TINT = {
	"louvre_windows": (139, 187, 193), "fire": (196, 108, 86), "glass_partition": (85, 137, 153), "wc": (53, 86, 107),
	"purple_door": (127, 160, 230), "white_door": (238, 229, 207), "store_blue": (85, 137, 153),
	"colour_glass": (229, 172, 105), "posters": (229, 172, 105), "plain": (199, 199, 179), "stair": (105, 106, 106),
	"stair_closed": (105, 106, 106), "white_exit": (238, 229, 207), "frosted_door": (139, 187, 193),
	"white_pipes": (196, 108, 86),
}


def build_layout_review(scale: int) -> Image.Image:
	s = scale
	im = Image.new("RGB", (FLOOR_W * s, FLOOR_H * s), (34, 32, 52))
	d = ImageDraw.Draw(im)

	def box(r, fill, outline=None, width=1):
		x0, y0, x1, y1 = r
		d.rectangle([x0 * s, y0 * s, (x1 + 1) * s - 1, (y1 + 1) * s - 1], fill=fill, outline=outline, width=width)

	box((0, SOUTH_EDGE_Y, FLOOR_W - 1, FLOOR_H - 1), (113, 147, 107))      # outside, seen past the south wall
	for r in FLOORS.values():
		box(r, (238, 229, 207))
	for x in range(16, FLOOR_W - 16, 16):
		d.line([(x * s, 64 * s), (x * s, SOUTH_EDGE_Y * s)], fill=(222, 214, 192))
	for y in range(64, SOUTH_EDGE_Y, 16):
		d.line([(16 * s, y * s), ((FLOOR_W - 16) * s, y * s)], fill=(222, 214, 192))
	box(FLOORS["balcony"], (199, 199, 179), (34, 32, 52))
	for r in BLOCKS.values():
		box(r, (63, 63, 85), (34, 32, 52))
	for x0, x1, top, kind, _ in FACES:
		box((x0, top, x1, top + k.FACE_H - 1), FACE_TINT[kind], (34, 32, 52))
	box((216, SOUTH_EDGE_Y, FLOOR_W - 1, SOUTH_EDGE_Y + 15), (139, 187, 193), (34, 32, 52))   # south louvred wall
	for r in STAIRS.values():
		box(r, (155, 156, 145), (34, 32, 52))
		for y in range(r[1] + 4, r[3], 8):
			d.line([(r[0] * s + 2, y * s), ((r[2] + 1) * s - 3, y * s)], fill=(105, 106, 106), width=s)
	for name in ("stair_3_up", "stair_1_up"):
		x0, y0, x1, y1 = STAIRS[name]
		d.line([(x0 * s, y0 * s), ((x1 + 1) * s, (y1 + 1) * s)], fill=(145, 75, 75), width=2 * s)
		d.line([((x1 + 1) * s, y0 * s), (x0 * s, (y1 + 1) * s)], fill=(145, 75, 75), width=2 * s)
	# The mezzanine slab overhead (pale, hatched) and its red-black stair.
	mx0, my0, mx1, my1 = MEZZANINE
	ov = Image.new("RGBA", im.size, (0, 0, 0, 0))
	ImageDraw.Draw(ov).rectangle([mx0 * s, my0 * s, (mx1 + 1) * s - 1, (my1 + 1) * s - 1], fill=(223, 191, 138, 110),
			outline=(145, 75, 75, 255), width=2 * s)
	im.paste(Image.alpha_composite(im.convert("RGBA"), ov).convert("RGB"))
	d = ImageDraw.Draw(im)
	for x in range(mx0, mx1 - 40, 12):
		d.line([(x * s, my0 * s), ((x + 40) * s, (my0 + 40) * s)], fill=(196, 154, 108), width=1)
	box(MEZZANINE_STAIR, (145, 75, 75), (34, 32, 52))
	for x in range(MEZZANINE_STAIR[0] + 4, MEZZANINE_STAIR[2], 8):
		d.line([(x * s, MEZZANINE_STAIR[1] * s + 2), (x * s, (MEZZANINE_STAIR[3] + 1) * s - 3)], fill=(34, 32, 52), width=s)
	for name, pts in PROPS.items():
		w, h = PROP_SIZES[name]
		fill = (112, 72, 63) if name in GAME_TABLES else (196, 154, 108)
		for x, y in pts:
			box((x - w // 2, y - h, x + w // 2 - 1, y - 1), fill, (34, 32, 52))
	for name, (x, y) in EXITS.items():
		box((x - 24, y - 8, x + 23, y + 7), (113, 147, 107), (54, 91, 61), 2)
	for name, (x, y, _) in SPAWNS.items():
		d.ellipse([(x - 4) * s, (y - 4) * s, (x + 4) * s, (y + 4) * s], fill=(145, 75, 75))

	small = k._font(7 * s)
	mid = k._font(9 * s)
	big = k._font(11 * s)

	def label(x, y, text, font, fill=(34, 32, 52), bg=None, anchor="mm"):
		if bg:
			bb = d.textbbox((x * s, y * s), text, font=font, anchor=anchor)
			d.rectangle([bb[0] - 2, bb[1] - 1, bb[2] + 2, bb[3] + 1], fill=bg)
		d.text((x * s, y * s), text, font=font, fill=fill, anchor=anchor)

	for x0, x1, top, _, text in FACES:
		if text:
			label((x0 + x1) / 2, top + 24, text, small, (238, 229, 207), (34, 32, 52))
	label(1000, SOUTH_EDGE_Y + 8, "Tường nam: cửa sổ lá sách", small, (238, 229, 207), (34, 32, 52))
	label(120, 694, "Lan can đen, nhìn ra đường có ô tô", small, (238, 229, 207), (34, 32, 52))
	label((MEZZANINE_STAIR[0] + MEZZANINE_STAIR[2]) / 2, MEZZANINE_STAIR[1] + 20, "Thang đỏ-đen", small, (238, 229, 207))
	for x, y, text in ZONE_LABELS:
		dark = any(_inside(b, x, y) for b in BLOCKS.values())
		label(x, y, text, big, (238, 229, 207) if dark else (34, 32, 52))
	names = {"billiard_table": "Bida", "foosball_table": "Bi lắc", "pingpong_table": "Bóng bàn"}
	for name, pts in GAME_TABLES.items():
		for x, y in pts:
			label(x, y - PROP_SIZES[name][1] // 2, names[name], small, (238, 229, 207))
	for name, (x, y) in EXITS.items():
		label(x, y, "Thang 3 xuống tầng 1" if name == "Stair3Down" else "Thang 1 xuống tầng 1", small,
				(238, 229, 207), (54, 91, 61))
	for num, x, y, _ in VIDEO_ROUTE:
		d.ellipse([(x - 9) * s, (y - 9) * s, (x + 9) * s, (y + 9) * s], fill=(145, 75, 75), outline=(238, 229, 207), width=s)
		label(x, y, num, mid, (238, 229, 207))
	return _with_legend(im, s)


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
	f = k._font(9 * s)
	y = im.height + pad
	d.text((pad, y), "Lộ trình trong video tầng 2 (số tròn đỏ trên bản đồ):", font=f, fill=(34, 32, 52))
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
	os.makedirs(k.REVIEW_DIR, exist_ok=True)
	build_layout_review(1).save(os.path.join(k.REVIEW_DIR, "toa_a_f2_layout_1x.png"))
	build_layout_review(2).save(os.path.join(k.REVIEW_DIR, "toa_a_f2_layout_2x.png"))
	with open(os.path.join(k.REVIEW_DIR, "toa_a_f2_placements.json"), "w", encoding="utf-8") as fh:
		json.dump(placements(), fh, ensure_ascii=False, indent=1)
		fh.write("\n")
	with open(os.path.join(k.REVIEW_DIR, "toa_a_f2_route.txt"), "w", encoding="utf-8") as fh:
		fh.write("\n".join(f"{num}. {text}" for num, _, _, text in VIDEO_ROUTE) + "\n")
