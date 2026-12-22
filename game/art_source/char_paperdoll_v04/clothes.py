"""Clothes of char_paperdoll_v04: 14 tops, 4 bottoms, 2 lanyards.

A top is a torso (a mask per facing, with its folds pinned) plus sleeves over the rig's arms. Letters: `w` is the
garment lit by its form, 0-3 pin one of its tones, other letters are the garment's own details (`Top.letters` names a
ramp, `Top.fixed` a colour).
"""
from __future__ import annotations

from dataclasses import dataclass, field

from forms import CLOTH, PALE, RAMPS, Colour, Layer, Pixel, Shader, cells, paint
from rig import HIP, UP_TOP, Limb, Rig

R = RAMPS

# -- torsos ---------------------------------------------------------------------------------------------------------------
## Rows start at TORSO_ROW (or at the row given), 10 rows down to the hem.
CREW = {
	"down": (13, [
		"........................",
		".......w12....21w.......",
		"........1022220w........",
		"........20000001........",
		"........20000012........",
		"........10000012........",
		"........21000122........",
		"........11000012........",
		"........10000012........",
		"........11111122........",
	]),
	"right": (13, [
		"........................",
		".........w1222..........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		".........wwwwww.........",
		".........wwwwww.........",
		".........wwwwww.........",
		".........------.........",
	]),
	"up": (13, [
		"........................",
		".......www2222www.......",
		"........11111112........",
		"........20000012........",
		"........20000012........",
		"........10000012........",
		"........10000112........",
		"........21001112........",
		"........10000012........",
		"........11111122........",
	]),
}
## A knitted collar (b) with a short placket.
POLO = {
	"down": (13, [
		".........b....b.........",
		".......wwbb..bbww.......",
		"........1wbbbbw1........",
		"........20021001........",
		"........20021002........",
		"........10000012........",
		"........21000122........",
		"........11000012........",
		"........10000012........",
		"........11111122........",
	]),
	"right": (13, [
		"..........bbbb..........",
		".........wwbbb..........",
		"........wwwwwbb.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		".........wwwwww.........",
		".........wwwwww.........",
		".........wwwwww.........",
		".........------.........",
	]),
	"up": (13, [
		".........bbbbbb.........",
		".......wwbbbbbbww.......",
		"........11111112........",
		"........20000012........",
		"........20000012........",
		"........10000012........",
		"........10000112........",
		"........21001112........",
		"........10000012........",
		"........11111122........",
	]),
}
## A pointed collar (b), the button placket down the front (p, buttons d), a yoke seam at the back.
SHIRT = {
	"down": (13, [
		".........b....b.........",
		".......wwbb..bbww.......",
		"........1bb12bb1........",
		"........2001p001........",
		"........2000d002........",
		"........1000p012........",
		"........2100d122........",
		"........1100p012........",
		"........1000d012........",
		"........1111p122........",
	]),
	"right": (13, [
		"..........bbbb..........",
		".........wwbbb..........",
		"........wwwwwbb.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		".........wwwwww.........",
		".........wwwwww.........",
		".........wwwwww.........",
		".........------.........",
	]),
	"up": (13, [
		".........bbbbbb.........",
		".......wwbbbbbbww.......",
		"........00000011........",
		"........22222222........",
		"........10010012........",
		"........10010012........",
		"........10010112........",
		"........21001112........",
		"........10000012........",
		"........11111122........",
	]),
}
HOODIE = {
	"down": (12, [
		".......0........1.......",
		"......0013....2112......",
		".......1012222112.......",
		".......10c1111c12.......",
		".......21c0011c22.......",
		".......2000011122.......",
		".......2002222122.......",
		".......2020011212.......",
		".......2200011122.......",
		".......2000011122.......",
		"........12121223........",
	]),
	"right": (12, [
		".......www..............",
		".......wwwwww-..........",
		".......w+wwwwww.........",
		".......--wwwwcw.........",
		"........-wwwwcw.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		"........wwwwww-.........",
		"........wwwww-w.........",
		"........wwwwwww.........",
		".........-=-=-=.........",
	]),
	"up": (12, [
		"........00001111........",
		".......0000011112.......",
		".......0000011112.......",
		".......2000011122.......",
		".......2200111222.......",
		".......2022222212.......",
		".......2000011122.......",
		".......2000011122.......",
		".......2000011122.......",
		".......2000011122.......",
		"........12121223........",
	]),
}
## The hood lies on the shoulders; a flap closed with snaps; the skirt of the coat goes on as a drape.
RAINCOAT = {
	"down": (12, [
		".......00......11.......",
		"......00012..21112......",
		"......110112211122......",
		".......2001p10112.......",
		".......2000d10012.......",
		".......1000p10012.......",
		".......2000p10012.......",
		".......2000d10012.......",
		".......1000p10112.......",
		".......1000p10112.......",
	]),
	"right": (12, [
		"......wwww..............",
		"......wwwwwww-..........",
		"......w+wwwwwww.........",
		".......--wwwwww.........",
		"........==wwwww.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
		"........wwwwwww.........",
	]),
	"up": (12, [
		".......0000011111.......",
		"......000000111112......",
		"......100000111122......",
		"......110000111122......",
		".......2110011122.......",
		".......2221122222.......",
		".......2000011122.......",
		".......2000011122.......",
		".......2000011122.......",
		".......2000011122.......",
	]),
}
## The bachelor's gown: a white collar (c), the stole (b) with gold ends drawn over the drape.
GOWN = {
	"down": (13, [
		".........c....c.........",
		".......wwbc..cbww.......",
		".......wwbb12bbww.......",
		".......2wbb12bbw2.......",
		".......2wbb12bbw2.......",
		".......1wbb12bbw2.......",
		".......2wbb12bbw2.......",
		".......2wbb12bbw2.......",
		".......1wbb12bbw2.......",
	]),
	"right": (13, [
		"..........cccc..........",
		".........bwwbbc.........",
		"........bbwwbbw.........",
		"........wwwwbbw.........",
		"........wwwwbbw.........",
		"........wwwwbbw.........",
		"........wwwwbbw.........",
		"........wwwwbbw.........",
		"........wwwwbbw.........",
	]),
	"up": (13, [
		".........bbbbbb.........",
		".......wbbbbbbbbw.......",
		".......w0bbbbbb1w.......",
		".......200bbbb112.......",
		".......2000bb1112.......",
		".......1000011112.......",
		".......2000011122.......",
		".......2000011122.......",
		".......1000011122.......",
	]),
}
## A dark jacket: lapels (l), a white shirt (c), a red tie (r).
SUIT = {
	"down": (13, [
		".........c....c.........",
		".......wwcc..ccww.......",
		"........0lcrrcl1........",
		"........00lrrl01........",
		"........000ll012........",
		"........1000d012........",
		"........21003122........",
		"........1100d012........",
		"........10003012........",
		"........11113122........",
	]),
	"right": (13, [
		"..........cccc..........",
		".........wwllc..........",
		"........wwwwlcr.........",
		"........wwwwllr.........",
		"........wwwwwll.........",
		"........wwwwwww.........",
		".........wwwwww.........",
		".........wwwwww.........",
		".........wwwwww.........",
		".........------.........",
	]),
	"up": (13, [
		".........cccccc.........",
		".......wwllllllww.......",
		"........00000112........",
		"........10010012........",
		"........10010012........",
		"........10010012........",
		"........10020112........",
		"........21021112........",
		"........10020012........",
		"........11121122........",
	]),
}


@dataclass(frozen=True)
class Top:
	ramp: str
	torso: dict = field(default_factory=lambda: CREW)
	sleeve: str = "short"  # short, long, or wide (long, opening at the wrist)
	shader: Shader = CLOTH
	letters: dict[str, str] = field(default_factory=dict)
	fixed: dict[str, Colour] = field(default_factory=dict)
	## The last row of the sleeves: another ramp, or the garment one tone darker.
	cuff: str = ""
	## Pixels over the finished torso, by facing (left has its own: a badge sits on the left chest), y without the bob.
	marks: dict[str, list[tuple[int, int, Colour]]] = field(default_factory=dict)
	drape: str = ""  # coat or gown: what hangs below the hips
	broad: bool = False


W, GOLD, RED = R["cream"][0], R["gold"], R["red"]


def badge(a: Colour, b: Colour) -> dict[str, list[tuple[int, int, Colour]]]:
	"""A 2 px badge on the left chest: seen from the front and from the character's left side."""
	return {"down": [(13, 17, a), (14, 17, b)], "left": [(9, 17, a), (10, 17, b)]}


TOPS: dict[str, Top] = {
	"tee": Top("tee"),
	"shirt": Top("shirt", SHIRT, "long", PALE, {"b": "polo"}, {"p": R["shirt"][2], "d": R["shirt"][3]}, cuff="polo"),
	"hoodie": Top("hoodie", HOODIE, "long", fixed={"c": R["cream"][1]}),
	"uit_polo": Top("polo", POLO, shader=PALE, letters={"b": "uit_blue"}, cuff="uit_blue",
		marks={"down": [(14, 17, R["uit_blue"][0])], "left": [(9, 17, R["uit_blue"][0])]}),
	"faculty_shirt": Top("faculty", POLO, letters={"b": "polo"}, cuff="polo", marks=badge(W, R["uit_blue"][0])),
	"club_shirt": Top("club", POLO, letters={"b": "club"}, marks=badge(W, GOLD[1])),
	"youth_union": Top("youth_union", SHIRT, letters={"b": "faculty"},
		fixed={"p": R["youth_union"][2], "d": R["youth_union"][0]},
		marks={"down": [(9, 17, R["youth_union"][2]), (10, 17, R["youth_union"][2]), (13, 16, RED[1]), (14, 16, GOLD[1]),
			(13, 17, R["youth_union"][2]), (14, 17, R["youth_union"][3])], "left": [(9, 16, GOLD[1]), (10, 16, RED[1])]}),
	"raincoat": Top("raincoat", RAINCOAT, "wide", fixed={"p": R["raincoat"][2], "d": R["raincoat"][3]}, drape="coat"),
	"mhx": Top("mhx", POLO, letters={"b": "mhx"}, marks=badge(W, GOLD[1])),
	"xyt": Top("xyt", POLO, letters={"b": "xyt"}, marks=badge(GOLD[1], W)),
	"grad_gown": Top("gown", GOWN, "wide", letters={"b": "uit_blue"}, fixed={"c": W}, drape="gown"),
	"guard_uniform": Top("guard", SHIRT, "long", letters={"b": "guard"},
		fixed={"p": R["navy"][2], "d": R["navy"][2]}, broad=True,
		marks={
			"down": [(x, 14, R["navy"][1]) for x in (7, 8)] + [(x, 14, R["navy"][2]) for x in (15, 16)]
				+ [(11, y, R["navy"][1]) for y in (15, 16, 17, 18)] + [(13, 17, GOLD[1]), (14, 17, GOLD[2])]
				+ [(x, 22, R["navy"][2]) for x in range(8, 16)] + [(11, 22, GOLD[1]), (12, 22, GOLD[2])],
			"right": [(x, 22, R["navy"][2]) for x in range(9, 15)] + [(14, 22, GOLD[2]), (14, 15, R["navy"][1]), (14, 16, R["navy"][1])],
			"left": [(x, 22, R["navy"][2]) for x in range(9, 15)] + [(9, 22, GOLD[1]), (9, 15, R["navy"][1]), (9, 16, R["navy"][1]),
				(10, 17, GOLD[1])],
			"up": [(x, 14, R["navy"][1]) for x in (7, 8)] + [(x, 14, R["navy"][2]) for x in (15, 16)]
				+ [(x, 22, R["navy"][2]) for x in range(8, 16)],
		}),
	"lecturer_vest": Top("gown", SUIT, "long", letters={"l": "gown", "r": "red"}, fixed={"c": W, "d": R["gown"][3]}, broad=True),
	"lecturer_shirt": Top("pale_blue", SHIRT, "long", CLOTH, {"b": "pale_blue"}, {"p": R["pale_blue"][2], "d": R["pale_blue"][3]}, broad=True,
		marks={
			"down": [(x, 22, R["dark"][2]) for x in range(8, 16)] + [(11, 22, GOLD[2]), (12, 22, GOLD[2])],
			"right": [(x, 22, R["dark"][2]) for x in range(9, 15)] + [(14, 22, GOLD[2])],
			"left": [(x, 22, R["dark"][2]) for x in range(9, 15)] + [(9, 22, GOLD[2])],
			"up": [(x, 22, R["dark"][2]) for x in range(8, 16)],
		}),
}


# -- drapes: what hangs from the waist -----------------------------------------------------------------------------------
Rows = list[tuple[int, int]]
DRAPE_ROWS = {"skirt": 5, "coat": 4, "gown": 7}
FRONT_DRAPE: dict[str, Rows] = {
	"skirt": [(8, 15), (7, 16), (7, 16), (6, 17), (6, 17)],
	"coat": [(7, 16), (7, 16), (6, 17), (6, 17)],
	"gown": [(7, 16), (7, 16), (7, 16), (6, 17), (6, 17), (6, 17), (6, 17)],
}
FRONT_SIT_DRAPE: Rows = [(7, 16), (6, 17), (6, 17), (6, 17), (7, 16)]
SIDE_DRAPE: dict[str, Rows] = {
	"stand": [(9, 14), (8, 14), (8, 15), (8, 15), (8, 15), (8, 15), (8, 15)],
	"contact": [(9, 14), (8, 14), (7, 15), (7, 15), (6, 16), (6, 16), (6, 16)],
	"weight": [(9, 14), (8, 14), (8, 15), (8, 15), (7, 15), (7, 15), (7, 15)],
}
SIDE_SIT_DRAPE = {
	"skirt": [(9, 15), (9, 17), (9, 18), (9, 18), (15, 18)],
	"coat": [(9, 14), (8, 15), (8, 16), (8, 16)],
	"gown": [(9, 15), (8, 17), (8, 18), (9, 18), (13, 18), (13, 18)],
}
## Hem sway in the walk (seen from the front) and how many columns apart the folds are.
SWAY = [-1, 0, 1, 1, 0, -1]
PLEAT = {"skirt": 3, "coat": 5, "gown": 4}


def drape(r: Rig, kind: str) -> dict[Pixel, str]:
	"""The cells of a skirt, coat or gown below the waist; `-` marks the folds, which move with the hem."""
	front = r.src != "right"
	sway = 0
	if r.column == "sit":
		rows = FRONT_SIT_DRAPE[:4 if kind == "coat" else 5] if front else SIDE_SIT_DRAPE[kind]
	elif front:
		rows = FRONT_DRAPE[kind]
		sway = SWAY[r.step] if r.step is not None else 0
	else:
		key = "stand" if r.step is None or r.step % 3 == 2 else ("contact" if r.step % 3 == 0 else "weight")
		rows = SIDE_DRAPE[key][:DRAPE_ROWS[kind]]
		sway = {None: 0, 0: 1, 1: 0, 2: 2, 3: 1, 4: 0, 5: 2}[r.step]
	out: dict[Pixel, str] = {}
	last = len(rows) - 1
	for i, (a, b) in enumerate(rows):
		shift = sway if front and i >= 2 else 0
		for x in range(a + shift, b + 1 + shift):
			fold = (x - sway) % PLEAT[kind] == 0 and i > 0
			out[(r.x(x), HIP + i + r.dy)] = "=" if fold and i == last else "-" if fold or i == last else "x"
	return out


# -- layers ---------------------------------------------------------------------------------------------------------------
def _sleeve(arm: Limb, top: Top, front_view: bool) -> tuple[dict[Pixel, str], set[Pixel]]:
	"""The sleeve's cells over one arm, and the cells of the bare arm below it."""
	ys = sorted({y for _x, y in arm.part})
	if arm.raised:
		first = UP_TOP + (9 if top.sleeve == "short" else 4)
		covered = {y for y in ys if y >= first}
	else:
		covered = set(ys[:4] if top.sleeve == "short" else ys[:-1])
	sleeve = {c: ch for c, ch in arm.part.items() if c[1] in covered}
	bare = set(arm.part) - set(sleeve)
	# Seen from the front the outer side is away from the body.
	out = 1 if arm.mirror else -1
	wide: set[int] = set()
	if top.broad and front_view and not arm.raised:
		wide |= set(sorted(covered)[:5])
	if top.sleeve == "wide":
		wide |= {y for y in covered if y < min(covered) + 3} if arm.raised else set(sorted(covered)[-3:])
	for y in wide:
		xs = [x for x, yy in sleeve if yy == y]
		edge = max(xs) if out > 0 else min(xs)
		sleeve[(edge + out, y)] = "x"
	return sleeve, bare


def bare_arm(arm: Limb, top: Top) -> set[Pixel]:
	"""The part of an arm this top leaves bare."""
	return _sleeve(arm, top, False)[1]


def _draw_sleeve(layer: Layer, arm: Limb, top: Top, r: Rig) -> set[Pixel]:
	sleeve, bare = _sleeve(arm, top, r.src != "right")
	paint(layer, sleeve, {"x": top.ramp}, top.shader, "cyl", darker=arm.shade)
	rows = [y for _x, y in sleeve]
	edge = min(rows) if arm.raised else max(rows)
	cuff = {c: "x" for c in sleeve if c[1] == edge}
	paint(layer, cuff, {"x": top.cuff or top.ramp}, PALE if top.cuff == "polo" else CLOTH, "cyl", darker=arm.shade + (0 if top.cuff else 1))
	return bare


def _arm_edges(layer: Layer, arm: Limb, bare: set[Pixel], ramp: list[Colour], pale: bool = False) -> None:
	"""The arm's edge on the garment behind it: its shadow falls to the right, a thinner line marks the lit side. Bare skin
	needs the stronger line, or a forearm in front of the body looks like a hole in the shirt."""
	for x, y in arm.part:
		for edge, tone in (((x + 1, y), 2 if pale else 3), ((x - 1, y), 2 if (x, y) in bare else 1)):
			if edge not in arm.part and layer.px.get(edge) in ramp[:tone]:
				layer.px[edge] = ramp[tone]


def top_layer(r: Rig, name: str, body: Layer) -> Layer:
	top = TOPS[name]
	layer = Layer()
	ramp = R[top.ramp]
	letters = {"w": top.ramp, **top.letters}
	for arm in r.arms:
		if not arm.front:
			layer.erase(_draw_sleeve(layer, arm, top, r))
	if top.drape == "gown":
		# The gown hides the trousers layer, so the legs below its hem wear dark trousers here.
		for leg in r.legs:
			paint(layer, leg.part, {"x": "gown"}, CLOTH, "cyl", darker=1 + leg.shade)
			layer.erase(leg.shoe)
	if top.drape:
		paint(layer, drape(r, top.drape), {"x": top.ramp}, top.shader, "cyl")
	y0, rows = top.torso[r.src]
	paint(layer, r.cells(rows, y0), letters, top.shader, "cyl", base="w", fixed=top.fixed)
	if top.drape:
		_drape_details(layer, r, name)
	for x, y, colour in top.marks.get(r.facing, []):
		if (x, y + r.dy) in layer.px:
			layer.put(x, y + r.dy, colour)
	for arm in r.arms:
		if arm.front:
			bare = _draw_sleeve(layer, arm, top, r)
			layer.erase(bare)
			_arm_edges(layer, arm, bare, ramp, top.shader is PALE)
	layer.outline(body.solid)
	return layer


def _drape_details(layer: Layer, r: Rig, name: str) -> None:
	"""What runs from the torso onto the drape: the coat's flap, the gown's stole."""
	if r.src != "down":
		return
	sway = SWAY[r.step] if r.step is not None else 0
	hem = max(y for _x, y in drape(r, TOPS[name].drape))
	for y in range(HIP + r.dy, hem + 1):
		dx = sway if y >= HIP + r.dy + 2 else 0
		if name == "raincoat":
			layer.put(11 + dx, y, R["raincoat"][3 if y == HIP + r.dy + 1 else 2])
		elif y <= HIP + r.dy + 3:
			end = y == HIP + r.dy + 3
			for i, x in enumerate((9, 10, 13, 14)):
				layer.put(x + dx, y, GOLD[1 if i % 2 == 0 else 2] if end else R["uit_blue"][0 if i == 0 else 1 if i < 3 else 2])


BOTTOMS = {"jeans": "jeans", "kaki": "kaki", "slacks_navy": "navy", "skirt_navy": "skirt"}


def bottom_layer(r: Rig, name: str, body: Layer) -> Layer:
	"""Trousers over the legs, or a skirt. The shoes and an arm that hangs in front belong to the body: they are cut out."""
	layer = Layer()
	ramp = BOTTOMS[name]
	if name.startswith("skirt"):
		paint(layer, drape(r, "skirt"), {"x": ramp}, CLOTH, "cyl")
		waist = {(r.x(x), HIP - 1 + r.dy): "x" for x in (range(9, 15) if r.src == "right" else range(8, 16))}
		paint(layer, waist, {"x": ramp}, CLOTH, "cyl", darker=1)
	else:
		for leg in r.legs:
			paint(layer, leg.part, {"x": ramp}, CLOTH, "cyl", darker=leg.shade)
			layer.erase(leg.shoe)
			if name == "slacks_navy" and not leg.shade:
				_crease(layer, leg, R[ramp])
	for arm in r.arms:
		if arm.front and not arm.raised:
			layer.erase(arm.part)
			_arm_edges(layer, arm, set(arm.part), R[ramp])
	layer.outline(body.solid)
	return layer


def _crease(layer: Layer, leg: Limb, ramp: list[Colour]) -> None:
	"""The pressed fold down the front of a pair of slacks."""
	for y in sorted({y for _x, y in leg.part})[2:]:
		xs = sorted(x for x, yy in leg.part if yy == y)
		c = (xs[len(xs) // 2], y)
		if c in layer.px:
			layer.px[c] = ramp[0]


# -- lanyards -------------------------------------------------------------------------------------------------------------
LANYARDS = {"lanyard": "uit_blue", "lanyard_intern": "orange"}


def lanyard_layer(r: Rig, name: str) -> Layer:
	"""The strap round the neck and the card on the chest. The card swings one pixel in the walk."""
	layer = Layer()
	ramp = R[LANYARDS[name]]
	dy = r.dy
	if r.src == "down":
		for x, y in ((9, 14), (9, 15), (10, 16), (11, 17)):
			layer.put(x, y + dy, ramp[1])
		for x, y in ((14, 14), (14, 15), (13, 16), (12, 17)):
			layer.put(x, y + dy, ramp[2])
		card = 11 + (SWAY[r.step] if r.step is not None else 0)
		for i in range(2):
			layer.put(card + i, 18 + dy, ramp[i])
			for y in (19, 20):
				layer.put(card + i, y + dy, R["polo"][i])
	elif r.src == "right":
		for i, (x, y) in enumerate(((12, 14), (13, 15), (14, 16), (14, 17))):
			layer.put(r.x(x), y + dy, ramp[1 if i < 2 else 2])
		layer.put(r.x(14), 18 + dy, ramp[0])
		for y in (19, 20):
			layer.put(r.x(14), y + dy, R["polo"][0])
	else:
		for x in range(9, 15):
			layer.put(x, 14 + dy, ramp[1 if x < 12 else 2])
	return layer
