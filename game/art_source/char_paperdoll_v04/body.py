"""The body layer: head and face, neck, torso, bare arms and legs, shoes. The same for every look; clothes hide the rest."""
from __future__ import annotations

from forms import CLOTH, EYE_BROWN, OUTLINE, RAMPS, SHADE, SKIN, Layer, Pixel, paint, spans
from rig import Rig

S = RAMPS["skin"]
HEAD = {
	"down": [
		"........xxxxxxxx........",
		".......xxxxxxxxxx.......",
		".......xxxxxxxxxx.......",
		".......1111111111.......",
		".......0000000001.......",
		"......100000000011......",
		"......200000000012......",
		".......0000000001.......",
		".......0000000001.......",
		"........00000011........",
	],
	"right": [
		"........xxxxxxxx........",
		".......xxxxxxxxxx.......",
		".......xxxxxxxxxx.......",
		".......--------11.......",
		".......-xxxxxxxxx.......",
		".......-xx01xxxxx.......",
		".......-xx12xxxxx.......",
		".......--xx1xxxxx.......",
		"........--xxxxxx........",
		".........------.........",
	],
	"up": [
		"........xxxxxxxx........",
		".......xxxxxxxxxx.......",
		".......xxxxxxxxxx.......",
		".......xxxxxxxxxx.......",
		".......1111111112.......",
		"......111111111112......",
		"......211111111122......",
		".......1111111112.......",
		".......1111111112.......",
		"........11111122........",
	],
}
HEAD_ROW = 3
NECK = {"down": (10, 13), "right": (10, 12), "up": (10, 13)}
NECK_ROWS = (13, 15)
TORSO = {
	"down": [(7, 16)] + [(8, 15)] * 8,
	"right": [(9, 13)] + [(8, 14)] * 4 + [(9, 14)] * 4,
	"up": [(7, 16)] + [(8, 15)] * 8,
}
TORSO_ROW = 14
## Eyes, mouth and cheeks per expression. Nothing but the rim of a pair of glasses may cover them (checks.py).
CHEEK, LIP = S[2], S[3]
FACE = {
	"open": {
		"down": [(9, 9, OUTLINE), (9, 10, EYE_BROWN), (14, 9, OUTLINE), (14, 10, EYE_BROWN)],
		"right": [(14, 9, OUTLINE), (14, 10, EYE_BROWN)],
	},
	"shut": {
		"down": [(8, 10, OUTLINE), (9, 10, OUTLINE), (14, 10, OUTLINE), (15, 10, OUTLINE)],
		"right": [(13, 10, OUTLINE), (14, 10, OUTLINE)],
	},
	"happy": {
		"down": [(8, 10, OUTLINE), (9, 9, OUTLINE), (10, 10, OUTLINE), (13, 10, OUTLINE), (14, 9, OUTLINE), (15, 10, OUTLINE),
			(11, 12, RAMPS["red"][1]), (12, 12, RAMPS["red"][2])],
		"right": [(13, 10, OUTLINE), (14, 9, OUTLINE), (15, 10, OUTLINE), (14, 12, RAMPS["red"][1])],
	},
}
MOUTH = {
	"down": [(8, 11, CHEEK), (15, 11, CHEEK), (11, 11, LIP), (12, 11, LIP)],
	"right": [(13, 11, CHEEK), (15, 11, LIP)],
}


def features(r: Rig) -> dict[Pixel, tuple]:
	"""The face's pixels in this cell (empty from behind)."""
	return {(r.x(x), y + r.dy): c for x, y, c in MOUTH.get(r.src, []) + FACE[r.face].get(r.src, [])}


def torso(r: Rig) -> set[Pixel]:
	return set(spans(TORSO[r.src], TORSO_ROW + r.dy, r.mirror))


def _draw_head(layer: Layer, r: Rig) -> None:
	head = r.cells(HEAD[r.src], HEAD_ROW)
	if r.raised() and r.src != "right":
		# A raised arm hides the ear beside it, and its outline must not touch the head's.
		head = {c: ch for c, ch in head.items() if 7 <= c[0] <= 16}
	paint(layer, head, {"x": "skin"}, SKIN, "ball")
	for (x, y), colour in features(r).items():
		layer.put(x, y, colour)


def head_layer(r: Rig) -> Layer:
	"""The head alone, for the hair icons."""
	head = Layer()
	_draw_head(head, r)
	head.outline()
	return head


def body_layer(r: Rig) -> Layer:
	body = Layer()
	for leg in r.legs:
		paint(body, leg.part, {"x": "skin"}, SKIN, "cyl", darker=1 + leg.shade)
		paint(body, leg.shoe, {"x": "shoe"}, CLOTH, "cyl", darker=leg.shade)
		last = max(y for _x, y in leg.shoe)
		paint(body, {c: "x" for c in leg.shoe if c[1] == last}, {"x": "cream"}, CLOTH, "cyl", bias=-0.25, darker=min(1, leg.shade))
	for arm in r.arms:
		if not arm.front:
			paint(body, arm.part, {"x": "skin"}, SKIN, "cyl", darker=arm.shade)
	paint(body, {c: "x" for c in torso(r)}, {"x": "skin"}, SKIN, "cyl")
	for arm in r.arms:
		if arm.front and not arm.raised:
			paint(body, arm.part, {"x": "skin"}, SKIN, "cyl", darker=arm.shade)
	n0, n1 = NECK_ROWS
	paint(body, spans([NECK[r.src]] * (n1 - n0), n0 + r.dy, r.mirror), {"x": "skin"}, SHADE, "cyl")
	_draw_head(body, r)
	for arm in r.arms:
		if arm.front and arm.raised:
			paint(body, arm.part, {"x": "skin"}, SKIN, "cyl", darker=arm.shade)
	body.outline()
	return body
