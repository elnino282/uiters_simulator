"""Pixel engine of char_paperdoll_v04: masks drawn by hand, light worked out from the form.

A part is a list of 24-character rows. Each letter says what the pixel is made of; its tone comes from the form the part
stands for (a head is a ball, a torso and a limb are cylinders) under one light from the upper left. The left row is the
right row's shape mirrored and lit again, never a mirrored picture, so the light stays on the same side in all four
directions. Tone marks in a row (0-3) pin a tone where the hand should decide: seams, folds, the shine of the hair.
"""
from __future__ import annotations

import math
from typing import Iterable

from PIL import Image

CW, CH = 24, 32
Pixel = tuple[int, int]
Colour = tuple[int, int, int, int]


def hx(c: str) -> Colour:
	c = c.lstrip("#")
	return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


OUTLINE = hx("#222034")
## Ramps, lightest first: upl_core_v1, upl_avatar_v1, upl_flag_v1 and upl_gold_v1 (game/art_source/palettes). `skin` and
## `hair` are the key ramps the game swaps per player (paperdoll_swap.gdshader).
RAMPS: dict[str, list[Colour]] = {name: [hx(c) for c in ramp.split()] for name, ramp in {
	"skin": "#ffe3c2 #f6cfa6 #dba07c #a8685a",
	"hair": "#c38558 #9b6440 #774631 #552f27",
	"silver": "#b7bcc6 #8a8f99 #686b7a #4a4b5b",
	"tee": "#ec8a6e #cf5f50 #a24343 #73304a",
	"shirt": "#f6f3ea #dcd6c8 #b0aa9d #7e7a7c",
	"hoodie": "#86b46f #5e8d55 #426844 #2d4838",
	"polo": "#fbfcff #e2e7f1 #b6bfd6 #828cab",
	"uit_blue": "#3a7fe8 #0954d3 #0b3fa6 #0f2c96",
	"faculty": "#5a6fb8 #3d4f96 #2c3a75 #1f2a57",
	"club": "#a99ad6 #7d6bb5 #5a4a8f #3d3166",
	"youth_union": "#4a68d8 #2c47b4 #1f3593 #152570",
	"raincoat": "#ffe98a #f2c53d #c99a24 #8f6a1c",
	"mhx": "#a3dd7f #5fae47 #3f8638 #2d5e30",
	"xyt": "#f27a6e #d63a3a #a3262f #6e1a2a",
	"gown": "#5d5e74 #3e3e54 #2c2b40 #1c1a2b",
	"guard": "#8bbbc1 #558999 #35566b #232c45",
	"pale_blue": "#e2e7f1 #b6bfd6 #7fa0e6 #6a80a8",
	"jeans": "#6a80a8 #45577d #323f5e #232c45",
	"kaki": "#d6bd8a #b2966a #8b724e #634f39",
	"navy": "#3d4c9c #283884 #1d2966 #141c4a",
	"skirt": "#5a6fb8 #3d4f96 #2c3a75 #1f2a57",
	"shoe": "#6a5a70 #463a4e #33293a #261e2c",
	"cream": "#fbfcff #eee5cf #c7c7b3 #9b9c91",
	"red": "#f07a6e #d8343a #a3222f #6e1a2a",
	"yellow": "#fbe08a #f0c040 #c9942a #8f6420",
	"orange": "#ffb066 #f08a2e #c4641e #8a4416",
	"gold": "#fff1a6 #f7d44c #e5ac47 #a8742c",
	"dark": "#9b9c91 #696a6a #3f3f55 #222034",
	"cool": "#fbfcff #8bbbc1 #558999 #35566b",
}.items()}
## What the game swaps the key ramps for (AvatarOption.ramp).
SKIN_TONES: dict[str, list[Colour]] = {name: [hx(c) for c in ramp.split()] for name, ramp in {
	"skin_light": "#ffe3c2 #f6cfa6 #dba07c #a8685a",
	"skin_medium": "#f2bf93 #e3a77d #c27f5f #8c5249",
	"skin_tan": "#d39a72 #b9775a #925540 #653733",
}.items()}
HAIR_COLOURS: dict[str, list[Colour]] = {name: [hx(c) for c in ramp.split()] for name, ramp in {
	"hair_black": "#4b3a4c #2b1d2a #1d1320 #140c18",
	"hair_dark_brown": "#94603d #6e432b #523023 #3a201d",
	"hair_brown": "#c38558 #9b6440 #774631 #552f27",
	"hair_blonde": "#e8c27d #c99a5b #a2733f #795030",
	"hair_grey": "#b7bcc6 #8a8f99 #686b7a #4a4b5b",
	"hair_red": "#d97a5c #b5524a #8b3a3e #652a3b",
}.items()}
EYE_BROWN = hx("#674c3b")
WHITE = hx("#fbfcff")

## The light comes from the upper left and a little from the viewer's side.
LIGHT = (-0.55, -0.55, 0.63)


class Layer:
	"""One paperdoll layer of one cell: colour per pixel, drawn in order."""

	def __init__(self) -> None:
		self.px: dict[Pixel, Colour] = {}
		## What is drawn before the outline: the outlines of the layers above stay out of the body's.
		self.solid: set[Pixel] = set()

	def put(self, x: int, y: int, colour: Colour) -> None:
		if 0 <= x < CW and 0 <= y < CH:
			self.px[(x, y)] = colour

	def erase(self, cells: Iterable[Pixel]) -> None:
		for cell in cells:
			self.px.pop(cell, None)

	def outline(self, inside: set[Pixel] = frozenset()) -> None:
		"""1 px of #222034 around the layer. Where the layer's edge lies on the body (`inside`) it draws none: there the
		part's own tones make the edge, so a face or a hand is never crowded by a black line."""
		mask = self.solid = set(self.px)
		for x, y in list(mask):
			for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				c = (x + dx, y + dy)
				if c in mask or not (0 <= c[0] < CW and 0 <= c[1] < CH):
					continue
				if c not in inside:
					self.px[c] = OUTLINE

	def image(self) -> Image.Image:
		img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		for (x, y), colour in self.px.items():
			img.putpixel((x, y), colour)
		return img


def cells(rows: list[str], y0: int, mirror: bool = False) -> dict[Pixel, str]:
	"""The drawn cells of a part: rows of 24 characters from row y0. Mirroring turns the cell around its middle."""
	out: dict[Pixel, str] = {}
	for j, row in enumerate(rows):
		for i, ch in enumerate(row):
			if ch != ".":
				out[(CW - 1 - i if mirror else i, y0 + j)] = ch
	return out


def spans(rows: list[tuple[int, int] | None], y0: int, mirror: bool = False) -> dict[Pixel, str]:
	"""The cells of a limb: one (first, last) pair of columns per row, None for a row without any."""
	return cells(["" if s is None else "." * s[0] + "x" * (s[1] - s[0] + 1) for s in rows], y0, mirror)


def pieces(mask: Iterable[Pixel]) -> list[set[Pixel]]:
	"""The connected pieces of a mask (diagonals count), biggest first."""
	left, out = set(mask), []
	while left:
		piece, edge = set(), [left.pop()]
		while edge:
			x, y = edge.pop()
			piece.add((x, y))
			for c in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
				if c in left:
					left.remove(c)
					edge.append(c)
		out.append(piece)
	return sorted(out, key=len, reverse=True)


def _runs(mask: set[Pixel]) -> dict[Pixel, tuple[float, float]]:
	"""Each cell's place across and along its form, -1..1 (from the run of cells it stands in)."""
	out: dict[Pixel, tuple[float, float]] = {}
	for x, y in mask:
		a = x
		while (a - 1, y) in mask:
			a -= 1
		b = x
		while (b + 1, y) in mask:
			b += 1
		c = y
		while (x, c - 1) in mask:
			c -= 1
		d = y
		while (x, d + 1) in mask:
			d += 1
		w, h = b - a + 1, d - c + 1
		u = 0.0 if w == 1 else (2.0 * (x - a) / (w - 1) - 1.0) * (w / (w + 1.0))
		v = 0.0 if h == 1 else (2.0 * (y - c) / (h - 1) - 1.0) * (h / (h + 1.0))
		out[(x, y)] = (u, v)
	return out


## How much of a form turns away across (u) and along (v).
FORMS = {"ball": (0.85, 0.85), "cyl": (0.95, 0.12)}


class Shader:
	"""Turns light into one of the ramp's four tones. `cuts` are the light values where a darker tone starts."""

	def __init__(self, cuts: tuple[float, float, float]) -> None:
		self.cuts = cuts

	def tones(self, mask: set[Pixel], form: str, bias: float = 0.0) -> dict[Pixel, int]:
		ku, kv = FORMS[form]
		out: dict[Pixel, int] = {}
		for cell, (u, v) in _runs(mask).items():
			nx, ny = u * ku, v * kv
			nz = math.sqrt(max(0.0, 1.0 - min(1.0, nx * nx + ny * ny)))
			light = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2] + bias
			out[cell] = sum(1 for cut in self.cuts if light < cut)
		return out


## Marks that move the lit tone: one step lighter, one or two steps darker.
STEP = {"+": -1, "-": 1, "=": 2}


def paint(layer: Layer, part: dict[Pixel, str], ramps: dict[str, str], shader: Shader, form: str, bias: float = 0.0,
		fixed: dict[str, Colour] | None = None, base: str = "x", darker: int = 0) -> None:
	"""Draws a part. Letters of `ramps` are lit as one form (`base` names the ramp of digits and marks):
	0-3 pin a tone, the marks of STEP move the lit tone, letters of `fixed` are plain colours."""
	fixed = fixed or {}
	tones = shader.tones(set(part), form, bias)
	for (x, y), ch in part.items():
		if ch in fixed:
			layer.put(x, y, fixed[ch])
			continue
		ramp = RAMPS[ramps.get(ch, ramps[base])]
		tone = int(ch) if ch.isdigit() else tones[(x, y)] + STEP.get(ch, 0)
		layer.put(x, y, ramp[max(0, min(3, tone + darker))])


## The materials: skin; cloth; white cloth, which darkens later; hair.
SKIN = Shader((0.2, -0.25, -0.9))
CLOTH = Shader((0.62, 0.2, -0.5))
PALE = Shader((0.34, 0.0, -0.7))
STRANDS = Shader((0.86, 0.42, -0.1))
## Something in the head's shadow: one tone, a darker one on the side away from the light.
SHADE = Shader((9.0, 0.1, -9.0))
