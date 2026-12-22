"""What a drawn figure must keep (the owner's "Giữ nguyên" and "Tiêu chuẩn đạt" lists), tested on every cell."""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

from figure import COLUMNS, DIRECTIONS, Figure, Look
from forms import CH, CW, OUTLINE, Colour, hx

PALETTES = Path(__file__).resolve().parent.parent / "palettes"
## The game walks at 120 px/s and shows 9 walk frames a second (paperdoll.gd).
PIXELS_PER_FRAME = 120.0 / 9.0
GROUND_ROW = 30


def palette() -> set[Colour]:
	out: set[Colour] = set()
	for name in ("upl_core_v1", "upl_avatar_v1"):
		out |= {hx(c["hex"]) for c in json.loads((PALETTES / f"{name}.json").read_text(encoding="utf-8"))["colors"]}
	return out


def check_cell(img: Image.Image, allowed: set[Colour]) -> list[str]:
	"""Hard alpha, palette colours only, and a closed 1 px #222034 outline that the cell's edge does not cut."""
	px = img.load()
	errors: list[str] = []
	for y in range(CH):
		for x in range(CW):
			c = px[x, y]
			if c[3] == 0:
				continue
			if c[3] != 255:
				errors.append(f"alpha {c[3]} at {x},{y}")
			elif c not in allowed:
				errors.append(f"colour {c} at {x},{y}")
			if c != OUTLINE:
				around = ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))
				if any(not (0 <= a < CW and 0 <= b < CH) or px[a, b][3] == 0 for a, b in around):
					errors.append(f"no outline at {x},{y}")
	return errors


def check_figure(fig: Figure, looks: list[Look]) -> tuple[int, list[str]]:
	allowed = palette()
	errors: list[str] = []
	count = 0
	for look in looks:
		for facing in DIRECTIONS:
			for column in COLUMNS:
				where = f"{fig.key}/{look.hair}/{look.top}/{facing}/{column}"
				img = fig.cell(look, facing, column)
				errors += [f"{where}: {e}" for e in check_cell(img, allowed)]
				layers = fig.layers(look, facing, column)
				clothes = set(layers["bottom"].px) | set(layers["top"].px) | set(layers["hair"].px)
				bare = layers["body"].covered - clothes
				if bare:
					errors.append(f"{where}: skin shows through the clothes at {sorted(bare)}")
				if img.getbbox()[3] != GROUND_ROW + 2:
					errors.append(f"{where}: the feet are not on the ground row")
				count += 1
		for column in COLUMNS:
			left = fig.cell(look, "left", column)
			if left == fig.cell(look, "right", column).transpose(Image.Transpose.FLIP_LEFT_RIGHT):
				errors.append(f"{fig.key}/{look.hair}/{look.top}/{column}: the left row is a mirrored picture (light from the right)")
	return count, errors


def stride(fig: Figure) -> dict:
	"""How the feet of the side walk move: the toe of the planted foot over its four frames, and how high the other lifts."""
	legs = fig.legs["right"]["walk"]
	toes = [max(s[1] for s in leg.shoe if s) for leg in legs[:4]]
	lift = max(GROUND_ROW - (leg.shoe_y + len(leg.shoe) - 1) for leg in legs[4:])
	steps = [a - b for a, b in zip(toes, toes[1:])]
	return {"toes": toes, "steps": steps, "lift": lift, "slip": round(PIXELS_PER_FRAME - sum(steps) / len(steps), 1)}


def check_walk(fig: Figure) -> list[str]:
	s = stride(fig)
	errors = []
	if len(set(s["steps"])) != 1 or s["steps"][0] <= 0:
		errors.append(f"{fig.key}: the planted foot does not go back evenly: {s['toes']}")
	if s["lift"] < 2:
		errors.append(f"{fig.key}: the swinging foot drags on the ground")
	for i, leg in enumerate(fig.legs["right"]["walk"][:4]):
		if leg.shoe_y + len(leg.shoe) - 1 != GROUND_ROW:
			errors.append(f"{fig.key}: the planted foot leaves the ground in frame {i}")
	return errors
