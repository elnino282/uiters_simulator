"""Floor 1, seen from the stage. Room numbers are Godot labels, not pixels in the texture.
See CAMPUS_REFERENCE.md for the filmed route. Coordinates are game pixels, not surveyed distances.
"""
from PIL import ImageDraw

import toa_b_g as g
from make_toa_b_kit import (C1, C2, C3, DS, E1, E2, E3, E4, N1, N2, N3, N4, OUT, V2,
		V3, V4, W1, W2, W3, new_img, outline_prop, px, rect)

W, H = 1536, 368
GROUND = "toa_b_f1_ground_v02.png"
# x range (exclusive end), foot of classroom wall. The opposite edge is 128 px away.
FACES = [(16, 272, 112), (272, 608, 96), (608, 928, 80), (928, 1264, 96), (1264, 1520, 112)]
ROOMS = {22: 144, 20: 224, 18: 320, 16: 512, 14: 648, 12: 744, 10: 872,
		8: 984, 6: 1104, 4: 1216, 2: 1376}
STEPS = (432, 808, 1184)


def wall(x):
	return next(y for a, b, y in FACES if a <= x < b)


def classroom(im, x, y):
	# White mullions, deep transom, two rows of desks seen through tinted glass.
	rect(im, x-23, y-46, x+23, y-1, C1)
	rect(im, x-22, y-45, x+21, y-2, N4)
	rect(im, x-20, y-44, x+19, y-39, DS)
	for u in range(x-20, x+19, 4):
		rect(im, u, y-43, u+1, y-39, C1)
	for u in (x-20, x+1):
		rect(im, u, y-36, u+18, y-4, C1)
		rect(im, u, y-36, u+18, y-33, DS)
		for v in (y-23, y-11):
			rect(im, u+1, v, u+15, v+2, DS)
			rect(im, u+1, v, u+15, v, C2)
			for dx in (2, 14):
				rect(im, u+dx, v+2, u+dx, v+6, DS)
		for i in range(12):
			rect(im, u+2+i, y-35+i, u+3+i, y-35+i, C2)
			px(im, u+6+i, y-35+i, C2)
		rect(im, u, y-17, u+18, y-16, N4)
	for u in (x-4, x+2):
		rect(im, u, y-23, u+1, y-19, N2)
		rect(im, u, y-23, u, y-20, N4)
	rect(im, x-24, y-1, x+23, y-1, DS)
	rect(im, x-19, y-61, x+18, y-48, C2)
	rect(im, x-18, y-61, x+17, y-49, C1)
	rect(im, x-17, y-60, x+16, y-50, DS)


def corridor(im, a, b, y):
	d = ImageDraw.Draw(im)
	edge = y + 128
	# Cut roof cap and shaded lintel, plaster, stone skirting.
	rect(im, a, 0, b-1, y-65, DS)
	for x in range(a+32, b, 64):
		rect(im, x, 0, x+1, y-68, OUT)
	for dy, color in [(-68, C1), (-66, C3), (-64, C2), (-62, C3), (-8, C2), (-5, C1), (-2, DS)]:
		rect(im, a, y+dy, b-1, y-1, color)
	for x in (a, b-8):
		rect(im, x, y-64, x+7, y-1, C2)
		rect(im, x, y-62, x+1, y-3, C3)
		rect(im, x+6, y-64, x+7, y-1, C1)
	# Recessed lights and the shaded lip above the door row.
	rect(im, a+8, y-65, b-9, y-65, N4)
	for u in range(a+26, b-28, 80):
		rect(im, u, y-68, u+17, y-66, DS)
		rect(im, u+1, y-68, u+15, y-67, N4)
	# Reflections are broken up at the tile joints. Sun pools line up with the three openings.
	rect(im, a, y, b-1, edge-1, N3)
	for x in (*STEPS, 40, 1496):
		if a <= x < b:
			start = max(a, x-39)
			end = min(b-1, x+37)
			d.polygon([(start, edge), (end, edge), (min(b-1,end+25), y+26),
					(min(b-1,start+25), y+26)], fill=N4)
			for v in (y+38, y+45):
				rect(im, start+20, v, min(end+18,b-1), v+1, N3)
	for x in ROOMS.values():
		if a <= x < b:
			for dx in (-21, -1, 20):
				for offset, size in ((9, 10), (21, 5), (28, 2)):
					rect(im, x+dx, y+offset, x+dx+1, y+offset+size, N4)
	for v in range(y+16, edge, 16):
		rect(im, a, v, b-1, v, N2)
	for x in range(a, b, 16):
		rect(im, x, y, x, edge-1, N2)
	for v in (y, edge-6):
		rect(im, a, v, b-1, v+5, DS)
		rect(im, a, v+1, b-1, v+1, N1)
	# Set the cross bands between doors and out of the centre of the sunlit bays.
	for x in (a, (a+b)//2-36):
		rect(im, x, y, x+4, edge-1, DS)
		rect(im, x, y+2, x, edge-3, N1)
	# Foreground service cutaway, green base course and blue perimeter wall.
	for dy, color in [(0, OUT), (2, N3), (5, C1), (7, C2), (9, C3), (45, V3), (58, V2), (61, C1)]:
		rect(im, a, edge+dy, b-1, edge+63, color)


def stair(im, x, top):
	# The flight descends away from the corridor, darkening into the stairwell.
	rect(im, x-31, top, x+30, top+61, C1)
	rect(im, x-28, top, x+27, top+60, OUT)
	for i in range(8):
		y = top+3+i*6
		rect(im, x-22, y, x+21, y+4, DS if i < 5 else OUT)
		rect(im, x-22, y, x+21, y, N2 if i < 4 else N1)
	for u in (x-26, x+22):
		rect(im, u, top+2, u+3, top+55, N1)
		rect(im, u, top+2, u+1, top+51, N3)
		for v in range(top+2, top+53, 16):
			rect(im, u, v, u+3, v+3, N4)
	for i in range(5):
		for dx in (-i, i):
			rect(im, x+dx-1, top+18-i, x+dx, top+19-i, W3)


def steps(im, x):
	edge = wall(x)+128
	for i in range(10):
		y = edge+i*8
		rect(im, x-32, y, x+31, y+7, N1)
		rect(im, x-32, y, x+31, y+1, N4)
		rect(im, x-32, y+6, x+31, y+7, DS)
	for u in (x-43, x+32):
		rect(im, u, edge, u+10, edge+76, C1)
		rect(im, u+1, edge+1, u+8, edge+61, C2)
		rect(im, u+1, edge+1, u+8, edge+8, C3)
		rect(im, u+1, edge+42, u+8, edge+72, V3)
		rect(im, u+1, edge+42, u+1, edge+72, V4)
	if x == STEPS[1]:
		rect(im, x-18, 276, x+17, 303, C1)
		rect(im, x-16, 278, x+15, 301, V2)
		for j in range(7):
			for dx in (-j, j):
				rect(im, x+dx-1, 294-j, x+dx, 296-j, N4)
	else:
		# The side stairways are visible but roped off at their heads.
		rect(im, x-31, edge+1, x+30, edge+3, W1)
		for i in range(-30, 31, 8):
			rect(im, x+i, edge+1, x+i+3, edge+2, E4)
		for u in (x-30, x+26):
			rect(im, u, edge-3, u+3, edge+8, DS)
			rect(im, u, edge-3, u+3, edge-2, N4)


def ground():
	im = new_img(W, H, OUT)
	# Curved tiers of the plaza below the cutaway.
	for x in range(W):
		y = 284 + round(37*((x-768)/768)**2)
		rect(im, x, 260, x, H-1, N2)
		for i in range(6):
			v = y+i*10
			rect(im, x, v, x, v+7, N3)
			px(im, x, v, N4)
	for face in FACES:
		corridor(im, *face)
	for x in ROOMS.values():
		classroom(im, x, wall(x))
	# Window bars cast a few short streaks on the tile at each end.
	for x in (28, 1472):
		for dx in (0, 15, 30):
			ImageDraw.Draw(im).line((x+dx, 209, x+dx+12, 152), fill=N3, width=2)
	for x in (24, 1428):
		g._windows(im, x, x+84, 112)
	for x in (369, 455, 582, 696, 810, 1040, 1160, 1312):
		g._louvre(im, x, wall(x)-48)
	for x, label in ((96, "WC NU"), (526, "WC NAM"), (1116, "WC NU"), (1448, "WC NAM")):
		g._wc(im, x, wall(x)+189, label)
	for sx, label in g.LIFTS.values():
		x = W-sx
		g._lift_lobby(im, x, wall(x)+189, label)
	for sx in g.STAIRS.values():
		x = W-sx
		stair(im, x, wall(x)+128)
	for x in (248, 636, 968, 1396):
		im.alpha_composite(g.build_fire_pccc(), (x-12, wall(x)+148))
	im.alpha_composite(g.build_water_dispenser(), (486, 252))
	for x in STEPS:
		steps(im, x)
	for x in (0, W-16):
		rect(im, x, 0, x+15, 303, DS)
		rect(im, x+2, 36, x+13, 298, C1)
		rect(im, x+3, 36, x+4, 298, C2)
	return im


def desk(study):
	im = new_img(48, 32)
	# Blue folding chair, steel legs, warm wood top.
	rect(im, 25, 2, 38, 22, C1)
	rect(im, 26, 3, 37, 10, C2)
	rect(im, 27, 3, 36, 4, C3)
	for x in (5, 39):
		rect(im, x, 16, x+2, 30, N1)
		rect(im, x, 20, x, 29, N3)
	rect(im, 2, 12, 45, 19, E1)
	rect(im, 2, 12, 45, 17, E3)
	rect(im, 2, 12, 45, 12, E4)
	rect(im, 4, 18, 43, 18, E2)
	if study:
		rect(im, 3, 24, 42, 27, E2)
		rect(im, 3, 24, 42, 25, E3)
		rect(im, 9, 10, 22, 15, N4)
		rect(im, 15, 10, 15, 15, N2)
		rect(im, 34, 7, 36, 13, C2)
		px(im, 35, 6, N4)
	else:
		rect(im, 5, 20, 41, 29, E1)
		rect(im, 7, 21, 39, 27, E2)
		rect(im, 21, 14, 34, 15, N4)
		rect(im, 9, 9, 14, 14, W2)
		for i in range(4):
			rect(im, 6+i, 4+i, 16-i, 5+i, V2 if i%2 else V3)
		rect(im, 12, 3, 14, 5, W3)
	return outline_prop(im)


def directory():
	im = new_img(64, 44)
	for x in (6, 54):
		rect(im, x, 33, x+2, 41, N1)
		rect(im, x-3, 41, x+5, 42, DS)
	rect(im, 1, 1, 62, 35, C1)
	rect(im, 2, 2, 61, 34, N4)
	rect(im, 2, 2, 61, 7, C2)
	rect(im, 2, 33, 61, 34, C3)
	for y in range(10, 32, 6):
		for x in range(5, 59, 7):
			rect(im, x, y, x+4, y+2, E4 if x%3 else C3)
			rect(im, x+1, y+1, x+3, y+1, N2)
	rect(im, 33, 28, 37, 30, W2)
	return outline_prop(im)


def outputs():
	return {GROUND: ground(), "prop_toa_b_study_v01.png": desk(True),
			"prop_toa_b_desk_v01.png": desk(False), "prop_toa_b_directory_v01.png": directory()}
