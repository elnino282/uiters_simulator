"""Pixel engine of the char_paperdoll_v04 samples: masks drawn by hand, light worked out from the form.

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
## upl_avatar_v1 ramps, lightest first (game/art_source/palettes/upl_avatar_v1.json). `skin` and `hair` are the key ramps
## the game swaps per player (paperdoll_swap.gdshader).
RAMPS: dict[str, list[Colour]] = {
	"skin": [hx("#ffe3c2"), hx("#f6cfa6"), hx("#dba07c"), hx("#a8685a")],
	"hair": [hx("#c38558"), hx("#9b6440"), hx("#774631"), hx("#552f27")],
	"polo": [hx("#fbfcff"), hx("#e2e7f1"), hx("#b6bfd6"), hx("#828cab")],
	"uit_blue": [hx("#3a7fe8"), hx("#0954d3"), hx("#0b3fa6"), hx("#0f2c96")],
	"hoodie": [hx("#86b46f"), hx("#5e8d55"), hx("#426844"), hx("#2d4838")],
	"jeans": [hx("#6a80a8"), hx("#45577d"), hx("#323f5e"), hx("#232c45")],
	"kaki": [hx("#d6bd8a"), hx("#b2966a"), hx("#8b724e"), hx("#634f39")],
	"shoe": [hx("#6a5a70"), hx("#463a4e"), hx("#33293a"), hx("#261e2c")],
	"cream": [hx("#fbfcff"), hx("#eee5cf"), hx("#c7c7b3"), hx("#9b9c91")],
	"red": [hx("#f07a6e"), hx("#d8343a"), hx("#a3222f"), hx("#6e1a2a")],
}
EYE_BROWN = hx("#674c3b")
WHITE = hx("#fbfcff")

## The light comes from the upper left and a little from the viewer's side.
LIGHT = (-0.55, -0.55, 0.63)


class Layer:
	"""One paperdoll layer of one cell: colour per pixel, drawn in order."""

	def __init__(self) -> None:
		self.px: dict[Pixel, Colour] = {}
		## Body layer only: the skin that clothes must hide (checks.py).
		self.covered: set[Pixel] = set()

	def put(self, x: int, y: int, colour: Colour) -> None:
		if 0 <= x < CW and 0 <= y < CH:
			self.px[(x, y)] = colour

	def erase(self, cells: Iterable[Pixel]) -> None:
		for cell in cells:
			self.px.pop(cell, None)

	def outline(self, inside: set[Pixel]) -> None:
		"""1 px of #222034 around the layer. Where the layer's edge lies on the body (`inside`) it draws none: there the
		part's own tones make the edge, so a face or a hand is never crowded by a black line."""
		mask = set(self.px)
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
		if ch.isdigit():
			tone = int(ch)
		else:
			tone = tones[(x, y)] + STEP.get(ch, 0) + darker
		layer.put(x, y, ramp[max(0, min(3, tone))])
