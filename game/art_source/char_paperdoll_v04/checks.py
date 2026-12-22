"""Checks of the drawn cells: every combination a player or an NPC can wear, in all 12 columns and 4 facings.

What must hold: an outline closed all round, no skin through clothes, eyes and mouth never covered, a raised arm never
covered, nothing above a hat that covers the hair, only approved colours, a smooth face and a slim body from the side, and a
walk that never slides forward.
"""
from __future__ import annotations

import json
from pathlib import Path

from body import FACE, HEAD, HEAD_ROW, NECK, NECK_ROWS, features, torso
from clothes import BOTTOMS, LANYARDS, TOPS, bare_arm, drape
from doll import COVERING_HATS, FULL_BODY, Cell
from forms import CH, CW, OUTLINE, RAMPS, Colour, Pixel, hx, pieces, spans
from gear import BAGS, HATS, HELD
from hair import HAIR
from rig import ARM_TOP, DIRECTIONS, GROUND, HIP, WALK

PALETTES = Path(__file__).resolve().parents[1] / "palettes"
SKIN = set(RAMPS["skin"])


def approved_colours() -> set[Colour]:
	out: set[Colour] = set()
	for name in ("upl_core_v1", "upl_avatar_v1"):
		out |= {hx(c["hex"]) for c in json.loads((PALETTES / f"{name}.json").read_text(encoding="utf-8"))["colors"]}
	return out


def _open_edges(px: dict[Pixel, Colour]) -> list[Pixel]:
	"""Coloured pixels that touch the background or the cell's border: the outline has a gap there."""
	return [(x, y) for (x, y), colour in px.items() if colour != OUTLINE and any(
		c not in px for c in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))]


def outfits() -> list[tuple[str, ...]]:
	return [(f"top_{t}",) if t in FULL_BODY else (f"top_{t}", f"bottom_{b}") for t in TOPS
		for b in (["jeans"] if t in FULL_BODY else BOTTOMS)]


def heads() -> list[tuple[str, ...]]:
	"""Every hair with every hat, as the game pairs them."""
	out = [(f"hair_{h}",) for h in HAIR]
	return out + [(f"hair_{h}" + ("_capped" if a in COVERING_HATS else ""), f"accessory_{a}") for h in HAIR for a in HATS]


def check_cell(cell: Cell, colours: set[Colour]) -> list[str]:
	r, bad = cell.rig, []
	at = f"{r.facing}/{r.column}"
	for name, layer in cell.layers.items():
		strange = set(layer.px.values()) - colours
		if strange:
			bad.append(f"{at} {name}: colours outside the palettes {sorted(strange)[:3]}")
		strays = [sorted(piece) for piece in pieces(layer.px) if len(piece) < 4]
		if strays:
			bad.append(f"{at} {name}: stray pixels {strays}")
	# 1. The outline is closed: clothes, heads, and everything worn over each top.
	stacks = outfits() + heads()
	stacks += [(f"top_{t}", f"bag_{b}") for t in TOPS for b in BAGS] + [(f"top_{t}", f"held_{h}") for t in TOPS for h in HELD]
	stacks += [(f"top_{t}", name) for t in TOPS for name in LANYARDS]
	stacks += [(hair[0], f"bag_{b}") for hair in heads()[:len(HAIR)] for b in BAGS]
	for names in stacks:
		gaps = _open_edges(cell.stack(*names))
		if gaps:
			bad.append(f"{at} {'+'.join(names)}: open outline at {gaps[:4]}")
	# 2. No skin through clothes.
	neck = set(spans([NECK[r.src]] * (NECK_ROWS[1] - NECK_ROWS[0] + 1), NECK_ROWS[0] + r.dy, r.mirror))
	legs = {c for leg in r.legs for c in leg.part}
	for names in outfits():
		top = TOPS[names[0][4:]]
		px = cell.stack(*names)
		bare = {c for arm in r.arms for c in bare_arm(arm, top)}
		sleeves = {c for arm in r.arms for c in arm.part}
		# A skirt covers the legs down to its hem; a shin swung out behind it stays bare.
		below = legs & set(drape(r, "skirt")) if names[-1] == "bottom_skirt_navy" else legs
		leaks = [c for c in (torso(r) - neck) | below | sleeves if c not in bare and px.get(c) in SKIN]
		if leaks:
			bad.append(f"{at} {'+'.join(names)}: skin shows at {sorted(set(leaks))[:5]}")
	# 3. Eyes and mouth are never covered; a raised arm only by its own sleeve.
	face = {(r.x(x), y + r.dy) for x, y, _c in FACE[r.face].get(r.src, [])}
	face |= {(r.x(x), 11 + r.dy) for x in ({"down": (11, 12), "right": (15,)}.get(r.src, ()))}
	arm = {c for a in r.arms if a.raised for c in a.part if c[1] < ARM_TOP - 2}  # above the shoulder
	for name, layer in cell.layers.items():
		if name != "body" and face & set(layer.px):
			bad.append(f"{at} {name}: covers the eyes or the mouth at {sorted(face & set(layer.px))}")
		if name.split("_")[0] in ("hair", "glasses", "accessory", "bag", "held") and arm & set(layer.px):
			bad.append(f"{at} {name}: covers the raised arm")
	# 4. Nothing above a hat that covers the hair.
	for hat in COVERING_HATS:
		crown: dict[int, int] = {}
		for x, y in cell.layers[f"accessory_{hat}"].px:
			crown[x] = min(y, crown.get(x, CH))
		for hair in HAIR:
			under = set(cell.layers[f"hair_{hair}_capped"].px) | set(cell.layers["body"].px)
			over = [c for c in under if c[0] in crown and c[1] < crown[c[0]] and c not in r.raised()]
			if over:
				bad.append(f"{at} {hair} under {hat}: shows above the hat at {sorted(over)[:4]}")
	return bad


def check_walk(cells: list[Cell]) -> list[str]:
	"""Seen from the side, the foot on the ground goes back by the same distance every frame and never forward: its heel
	from touching down to passing, then its toes until it leaves. No walk frame repeats another one or the standing figure."""
	bad = []
	soles = [[x for x, y in cells_of(cells, "right", column).rig.legs[1].shoe if y == GROUND] for column in WALK[:4]]
	back = [min(soles[i]) - min(soles[i + 1]) for i in (0, 1)] + [max(soles[i]) - max(soles[i + 1]) for i in (1, 2)]
	if back[0] <= 0 or len(set(back)) > 1:
		bad.append(f"walk: the planted foot goes back by {back}")
	for facing in DIRECTIONS:
		if len({frozenset(cells_of(cells, facing, c).layers["body"].px.items()) for c in ["idle0", *WALK]}) < len(WALK) + 1:
			bad.append(f"walk {facing}: a frame looks like another one")
	return bad


def check_profile(cells: list[Cell]) -> list[str]:
	"""Seen from the side: no nose or chin sticks out of the face, eyes and mouth lie on it, and the body is slimmer than the
	chest seen from the front."""
	bad = []
	front = [len(row.rstrip(".")) - 1 for row in HEAD["right"]]
	if any(b > a for a, b in zip(front[2:], front[3:])):
		bad.append(f"profile: the face sticks out below the brow, its front edge is {front}")
	for cell in cells:
		if cell.rig.src == "right" and set(features(cell.rig)) - set(cell.rig.cells(HEAD["right"], HEAD_ROW)):
			bad.append(f"profile {cell.rig.facing}/{cell.rig.column}: an eye or the mouth lies outside the face")
	chest = {x for x, y in torso(cells_of(cells, "down", "idle0").rig) if y > ARM_TOP}
	for name in TOPS:
		px = cells_of(cells, "right", "idle0").layers[f"top_{name}"].solid
		width = max(len([1 for _x, y in px if y == row]) for row in range(ARM_TOP + 1, HIP))
		if width >= len(chest):
			bad.append(f"profile top_{name}: {width} px wide from the side, the chest is {len(chest)} px from the front")
	return bad


def cells_of(cells: list[Cell], facing: str, column: str) -> Cell:
	return next(c for c in cells if c.rig.facing == facing and c.rig.column == column)


def check_light(cells: list[Cell]) -> list[str]:
	"""The left row is the right row's shape, lit again: same mask mirrored, other tones."""
	bad = []
	for name in ("body", "top_tee", "hair_short"):
		right, left = (cells_of(cells, f, "idle0").layers[name].px for f in ("right", "left"))
		if {(CW - 1 - x, y) for x, y in right} != set(left):
			bad.append(f"{name}: the left row has another shape than the right one")
		if {(CW - 1 - x, y): c for (x, y), c in right.items()} == left:
			bad.append(f"{name}: the left row is a mirrored picture, its light comes from the wrong side")
	return bad


def run(cells: list[Cell]) -> list[str]:
	colours = approved_colours()
	bad = check_walk(cells) + check_light(cells) + check_profile(cells)
	for cell in cells:
		bad += check_cell(cell, colours)
	return bad
