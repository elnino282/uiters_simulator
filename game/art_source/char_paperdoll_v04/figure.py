"""Puts one direction's parts together: a cell of one look, one facing and one pose, in the game's layer order."""
from __future__ import annotations

from dataclasses import dataclass

from PIL import Image

from forms import CH, CW, RAMPS, Layer, Shader, cells, hx, paint, spans

DIRECTIONS = ["down", "left", "right", "up"]
COLUMNS = ["idle0", "idle1", "blink", "walk0", "walk1", "walk2", "walk3", "walk4", "walk5"]
WALK = COLUMNS[3:]
Span = tuple[int, int] | None


@dataclass
class Leg:
	"""One leg of one pose: the trouser rows from `y`, then the shoe's rows from `shoe_y`. `shade` darkens it (behind)."""
	y: int
	rows: list[Span]
	shoe_y: int
	shoe: list[Span]
	shade: int = 0


## The walk: contact, weight (the body sinks onto the front leg), passing; then the other leg. The planted foot goes back
## by the same distance every frame and never forward, and stays on one ground row.
BOB = [0, 1, 0, 0, 1, 0]
SWING = [2, 1, -1, -2, -1, 1]


@dataclass
class Look:
	hair: str
	top: str
	bottom: str
	hair_colour: str = "hair_black"
	skin: str = "skin_light"


@dataclass
class Figure:
	key: str
	title: str
	head: dict
	neck: dict
	neck_rows: tuple[int, int]
	eyes: dict
	shut: dict
	face: dict
	hair: dict
	torso: dict
	legs: dict
	arms: dict
	arm_top: int
	sleeve_rows: int
	skin: Shader
	cloth: Shader
	pale: Shader
	strands: Shader
	## The neck stands in the head's shadow: one tone, a darker one on the side away from the light.
	shade: Shader = Shader((9.0, 0.1, -9.0))

	# -- parts --------------------------------------------------------------------------------------------------------
	def _leg(self, body: Layer, bottom: Layer, leg: Leg, ramp: str, mirror: bool, far: int) -> None:
		"""Trousers in the bottom layer over bare legs in the body; the shoe is the body's, cut out of the trousers."""
		shade = leg.shade + far
		trousers = spans(leg.rows, leg.y, mirror)
		paint(body, trousers, {"x": "skin"}, self.skin, "cyl", darker=1 + shade)
		paint(bottom, trousers, {"x": ramp}, self.cloth, "cyl", darker=shade)
		body.covered |= set(trousers)
		shoe = spans(leg.shoe, leg.shoe_y, mirror)
		paint(body, shoe, {"x": "shoe"}, self.cloth, "cyl", darker=shade)
		last = leg.shoe_y + len(leg.shoe) - 1
		sole = {c: "x" for c in shoe if c[1] == last}
		paint(body, sole, {"x": "cream"}, self.cloth, "cyl", bias=-0.25, darker=min(1, shade))
		bottom.erase(shoe)
		body.covered -= set(shoe)

	def _arm(self, body: Layer, bottom: Layer, top: Layer, rows: list[Span], garment: str, dy: int, mirror: bool, far: int,
			seam: bool) -> None:
		"""Sleeve in the top layer over a bare arm in the body. Trousers are drawn over the body, so an arm that hangs in
		front of them is cut out of them; `far` is the arm behind the body, which they cover."""
		y0 = self.arm_top + dy
		arm = spans(rows, y0, mirror)
		if seam:
			bottom.erase(arm)
			body.covered -= set(arm)
		cloth_rows = self.sleeve_rows if garment == "polo" else len(rows) - 1
		bare = {c: ch for c, ch in arm.items() if c[1] >= y0 + cloth_rows}
		sleeve = {c: ch for c, ch in arm.items() if c not in bare}
		paint(body, arm, {"x": "skin"}, self.skin, "cyl", darker=far)
		paint(top, sleeve, {"x": garment}, self._cloth_shader(garment), "cyl", darker=far)
		body.covered |= set(sleeve)
		last = max(c[1] for c in sleeve)
		cuff = {c: "x" for c in sleeve if c[1] == last}
		if garment == "polo":
			paint(top, cuff, {"x": "uit_blue"}, self.cloth, "cyl", darker=far)
		else:
			paint(top, cuff, {"x": garment}, self.cloth, "cyl", darker=1 + far)
		if seam:
			# The near arm's own edge on the garment: its shadow falls to the right, a thinner line marks the lit side.
			ramp = RAMPS[garment]
			for x, y in arm:
				for edge, tone in (((x + 1, y), 2 if garment == "polo" else 3), ((x - 1, y), 1)):
					if edge not in arm and top.px.get(edge) in ramp[:tone]:
						top.px[edge] = ramp[tone]
		top.erase(bare)

	def _cloth_shader(self, garment: str) -> Shader:
		return self.pale if garment == "polo" else self.cloth

	def _torso(self, top: Layer, body: Layer, garment: str, facing: str, dy: int, mirror: bool) -> None:
		"""The garment in the top layer. The body under it is the same for every garment: the plain torso the polo sits on."""
		y0, rows = self.torso["polo"][facing]
		bare = {c: "x" for c, ch in cells(rows, y0 + dy, mirror).items() if ch in "w0123-+="}
		paint(body, bare, {"x": "skin"}, self.skin, "cyl")
		body.covered |= set(bare)
		y0, rows = self.torso[garment][facing]
		part = cells(rows, y0 + dy, mirror)
		blue = RAMPS["uit_blue"]
		paint(top, part, {"w": garment, "b": "uit_blue"}, self._cloth_shader(garment), "cyl", base="w",
			fixed={"B": blue[1], "L": blue[0], "c": RAMPS["cream"][1]})

	# -- one cell -------------------------------------------------------------------------------------------------------
	def layers(self, look: Look, facing: str, column: str) -> dict[str, Layer]:
		src = "right" if facing == "left" else facing
		mirror = facing == "left"
		step = WALK.index(column) if column in WALK else None
		dy = BOB[step] if step is not None else (1 if column == "idle1" else 0)
		body, bottom, top, hair = Layer(), Layer(), Layer(), Layer()
		if src == "right":
			legs = self.legs["right"]
			far_leg = legs["far"] if step is None else legs["walk"][(step + 3) % 6]
			near_leg = legs["near"] if step is None else legs["walk"][step]
			self._leg(body, bottom, far_leg, look.bottom, mirror, 1)
			self._leg(body, bottom, near_leg, look.bottom, mirror, 0)
			swing = 0 if step is None else SWING[step]
			arms = self.arms["side"]
			if step is not None:
				self._arm(body, bottom, top, arms[swing], look.top, dy, mirror, 1, False)
			self._torso(top, body, look.top, src, dy, mirror)
			self._arm(body, bottom, top, arms[-swing], look.top, dy, mirror, 0, True)
		else:
			legs = self.legs["front"]
			for side in (0, 1):
				phase = None if step is None else (step + 3 * side) % 6
				leg = legs["stand"] if phase is None else legs["walk"][phase]
				self._leg(body, bottom, leg, look.bottom, side == 1, 0)
			self._torso(top, body, look.top, src, dy, False)
			for side in (0, 1):
				swing = 0 if step is None else -SWING[(step + 3 * side) % 6]
				self._arm(body, bottom, top, self.arms["front"][swing], look.top, dy, side == 1, 1 if swing == -2 else 0, swing >= 0)
		n0, n1 = self.neck_rows
		neck = spans([self.neck[src]] * (n1 - n0), n0 + dy, mirror)
		paint(body, neck, {"x": "skin"}, self.shade, "cyl")
		y0, rows = self.head[src]
		paint(body, cells(rows, y0 + dy, mirror), {"x": "skin"}, self.skin, "ball")
		for x, y, colour in self.face.get(src, []) + (self.shut if column == "blink" else self.eyes).get(src, []):
			body.put(CW - 1 - x if mirror else x, y + dy, colour)
		inside = set(body.px)
		body.outline(set())
		y0, rows = self.hair[look.hair][src]
		paint(hair, cells(rows, y0 + dy, mirror), {"x": "hair", "r": "red"}, self.strands, "ball")
		for layer in (bottom, top, hair):
			layer.outline(inside)
		return {"body": body, "bottom": bottom, "top": top, "hair": hair}

	def cell(self, look: Look, facing: str, column: str) -> Image.Image:
		img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		for layer in self.layers(look, facing, column).values():
			img.alpha_composite(layer.image())
		return recolour(img, look)


SKINS = {
	"skin_light": ["#ffe3c2", "#f6cfa6", "#dba07c", "#a8685a"],
	"skin_medium": ["#f2bf93", "#e3a77d", "#c27f5f", "#8c5249"],
	"skin_tan": ["#d39a72", "#b9775a", "#925540", "#653733"],
}
HAIRS = {
	"hair_black": ["#4b3a4c", "#2b1d2a", "#1d1320", "#140c18"],
	"hair_dark_brown": ["#94603d", "#6e432b", "#523023", "#3a201d"],
	"hair_brown": ["#c38558", "#9b6440", "#774631", "#552f27"],
	"hair_blonde": ["#e8c27d", "#c99a5b", "#a2733f", "#795030"],
}


def recolour(img: Image.Image, look: Look) -> Image.Image:
	"""The game's palette swap (paperdoll_swap.gdshader): the skin and hair key ramps become the player's."""
	swap = dict(zip(RAMPS["skin"] + RAMPS["hair"], [hx(c) for c in SKINS[look.skin] + HAIRS[look.hair_colour]]))
	out = img.copy()
	px = out.load()
	for y in range(out.height):
		for x in range(out.width):
			if px[x, y] in swap:
				px[x, y] = swap[px[x, y]]
	return out
