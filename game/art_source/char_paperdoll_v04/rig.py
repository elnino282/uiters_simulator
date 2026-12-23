"""The figure every char_paperdoll_v04 layer hangs on: for each facing and column, where the head, torso, arms, legs and
hands are. About 2.5 heads tall, a head 10 px wide. Clothes, hair and gear read their places from here, so they move
together.

Columns: idle0, idle1 (breath), blink, walk0-5, sit, raise_hand, item_overhead. The walk is contact, weight (the body
sinks onto the front leg), passing, then the same on the other leg. The planted foot goes back by the same distance every
frame, never forward, and stays on one ground row.
"""
from __future__ import annotations

from dataclasses import dataclass, field

from forms import CW, Pixel, cells, spans

DIRECTIONS = ["down", "left", "right", "up"]
COLUMNS = ["idle0", "idle1", "blink", "walk0", "walk1", "walk2", "walk3", "walk4", "walk5", "sit", "raise_hand", "item_overhead"]
WALK = COLUMNS[3:9]
Span = tuple[int, int] | None

## How far the upper body sinks in each walk frame, and how far the near arm swings (forward is positive).
BOB = [0, 1, 0, 0, 1, 0]
SWING = [2, 1, -1, -2, -1, 1]
SIT_DROP = 2
## First row of an arm that hangs and of the trousers in a standing figure.
ARM_TOP, HIP = 15, 22
## The row the soles stand on.
GROUND = 30


@dataclass(frozen=True)
class Limb:
	"""An arm or a leg as cells. `shade` darkens a limb that is behind; `front` lies in front of the torso."""
	part: dict[Pixel, str]
	shade: int = 0
	front: bool = False
	raised: bool = False
	## Row of the shoulder or the hip.
	top: int = 0
	## Leg only: the shoe's cells and its sole row.
	shoe: dict[Pixel, str] = field(default_factory=dict)
	mirror: bool = False


@dataclass
class Rig:
	facing: str
	column: str
	src: str = ""
	mirror: bool = False
	dy: int = 0
	step: int | None = None
	face: str = "open"
	arms: list[Limb] = field(default_factory=list)
	legs: list[Limb] = field(default_factory=list)
	## The hand that holds things: the middle of its last row, None when both hands are up.
	hand: Pixel | None = None

	def cells(self, rows: list[str], y0: int, dy: int | None = None) -> dict[Pixel, str]:
		return cells(rows, y0 + (self.dy if dy is None else dy), self.mirror)

	def x(self, x: int) -> int:
		return CW - 1 - x if self.mirror else x

	def raised(self) -> set[Pixel]:
		"""The raised arms and their outline: hair, glasses and hats leave these free."""
		out: set[Pixel] = set()
		for arm in self.arms:
			if arm.raised:
				for x, y in arm.part:
					out |= {(x, y), (x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)}
		return out


# -- arms: one (first, last) pair of columns per row ----------------------------------------------------------------------
## Seen from the front: the viewer's left arm from the shoulder to the hand, by swing.
ARM_FRONT: dict[int, list[Span]] = {
	0: [(5, 7), (5, 7), (5, 7), (5, 7), (5, 6), (5, 6), (5, 6), (5, 6)],
	2: [(5, 7), (5, 7), (5, 7), (6, 8), (6, 8), (6, 8), (7, 8), (7, 8), (7, 8)],
	1: [(5, 7), (5, 7), (5, 7), (5, 7), (5, 7), (6, 7), (6, 7), (6, 7)],
	-1: [(5, 7), (5, 7), (5, 7), (5, 7), (5, 6), (5, 6), (5, 6)],
	-2: [(5, 7), (5, 7), (5, 7), (5, 7), (5, 6), (5, 6)],
}
## Seen from the side (facing right). The hand of a hanging arm lies on the trousers, below the hem of the top.
ARM_SIDE: dict[int, list[Span]] = {
	0: [(10, 12), (10, 12), (10, 12), (10, 12), (10, 12), (10, 12), (10, 12), (10, 12), (10, 11)],
	2: [(10, 12), (10, 12), (11, 13), (12, 14), (12, 14), (13, 15), (14, 16)],
	1: [(10, 12), (10, 12), (10, 12), (11, 13), (11, 13), (12, 14), (12, 14), (13, 14)],
	-1: [(10, 12), (10, 12), (9, 11), (9, 11), (8, 10), (8, 10), (7, 9), (7, 8)],
	-2: [(10, 12), (10, 12), (9, 11), (8, 10), (7, 9), (6, 8), (6, 7)],
}
## On the lap.
ARM_FRONT_SIT: list[Span] = [(5, 7), (5, 7), (5, 7), (5, 7), (5, 7), (6, 8), (7, 9)]
ARM_SIDE_SIT: list[Span] = [(10, 12), (10, 12), (10, 12), (11, 13), (12, 14), (13, 15)]
## Up beside the head, from the hand (row 1) down to the shoulder.
UP_TOP = 1
ARM_FRONT_UP: list[Span] = [
	(3, 4), (2, 4), (2, 4), (3, 4), (3, 4), (3, 4), (3, 4), (3, 4), (3, 4), (2, 4), (2, 4), (2, 5), (3, 6), (4, 8), (6, 8)]
ARM_SIDE_UP: list[Span] = [
	(19, 20), (19, 21), (19, 21), (19, 20), (19, 20), (19, 20), (19, 20), (19, 20), (19, 20), (19, 21), (19, 21), (18, 21),
	(16, 20), (13, 18), (12, 16)]
ARM_SIDE_UP_NEAR: list[Span] = [
	(19, 20), (19, 21), (19, 21), (19, 20), (19, 20), (19, 20), (19, 20), (19, 20), (19, 20), (19, 21), (19, 21), (18, 21),
	(15, 20), (12, 18), (10, 15), (10, 12)]

# -- legs -----------------------------------------------------------------------------------------------------------------
LegRows = tuple[int, list[Span], int, list[Span], int]
## (first row, trouser spans, first shoe row, shoe spans, tones darker).
LEG_FRONT: LegRows = (22, [(8, 11), (8, 11), (8, 10), (8, 10), (8, 10), (8, 10), (8, 10)], 29, [(7, 10), (7, 10)], 0)
LEG_FRONT_WALK: list[LegRows] = [
	(22, [(8, 11), (8, 11), (8, 11), (8, 11), (8, 11), (8, 11), (8, 11)], 29, [(7, 11), (7, 11)], 0),
	(22, [(8, 11), (8, 11), (9, 11), (9, 11), (9, 11), (9, 11), (9, 11)], 29, [(8, 11), (8, 11)], 0),
	(22, [(8, 11), (8, 11), (9, 11), (9, 11), (9, 11), (9, 11), (9, 11)], 29, [(8, 11), (8, 11)], 0),
	(22, [(8, 11), (8, 11), (8, 10), (8, 10), (8, 10), None, None], 27, [(8, 10), (8, 10)], 1),
	(22, [(8, 11), (8, 11), (8, 10), (8, 10), None, None, None], 26, [(8, 10), (8, 10)], 1),
	(22, [(8, 11), (8, 11), (8, 10), (8, 10), (8, 10), None, None], 27, [(8, 10), (8, 10)], 0),
]
LEG_SIDE_NEAR: LegRows = (22, [(9, 13), (9, 13), (9, 12), (9, 12), (9, 12), (9, 12), (9, 12)], 29, [(9, 13), (9, 13)], 0)
LEG_SIDE_FAR: LegRows = (22, [(9, 14), (10, 14), (11, 14), (11, 14), (11, 14), (11, 14), (11, 14)], 29, [(11, 15), (11, 15)], 1)
LEG_SIDE_WALK: list[LegRows] = [
	(22, [(9, 13), (10, 14), (11, 14), (11, 15), (12, 15), (13, 16), (14, 16)], 28, [(18, 18), (14, 18), (14, 16)], 0),
	(22, [(9, 13), (10, 14), (11, 14), (11, 14), (11, 14), (11, 14), (11, 13)], 29, [(11, 15), (11, 15)], 0),
	(22, [(9, 13), (9, 13), (9, 12), (9, 12), (8, 11), (8, 11), (8, 10)], 29, [(8, 12), (8, 12)], 0),
	(22, [(9, 13), (9, 12), (8, 11), (7, 10), (6, 9), (5, 8), None], 28, [(4, 7), (5, 8), (7, 9)], 0),
	(22, [(9, 13), (9, 13), (9, 12), (8, 11), (7, 10), (6, 9), None], 27, [(4, 5), (4, 7), (5, 8)], 0),
	(22, [(9, 13), (10, 14), (11, 14), (11, 14), (10, 13), (9, 12), None], 27, [(9, 9), (9, 13), (10, 14)], 0),
]
## Sitting: the lap catches the light, the shins hang below it. Tones are pinned (0-3), one mask for skin and cloth.
LEG_FRONT_SIT = ([
	".......0000.............",
	".......0001.............",
	".......1112.............",
	"........112.............",
	"........112.............",
], 23, [(7, 10), (7, 10)], 28)
LEG_SIDE_SIT = ([
	".........0000000........",
	".........00000001.......",
	".........11111112.......",
	".........222211112......",
	"..............1112......",
	"..............1112......",
], 22, [(14, 17), (14, 18)], 28)


def _leg(rows: LegRows, mirror: bool, far: int) -> Limb:
	y, trousers, shoe_y, shoe, shade = rows
	return Limb(spans(trousers, y, mirror), min(2, shade + far), top=y, shoe=spans(shoe, shoe_y, mirror), mirror=mirror)


def _sit_leg(spec: tuple, mirror: bool, far: int, dx: int = 0) -> Limb:
	rows, y, shoe, shoe_y = spec
	part = {(x + (-dx if mirror else dx), yy): ch for (x, yy), ch in cells(rows, y, mirror).items()}
	foot = {(x + (-dx if mirror else dx), yy): ch for (x, yy), ch in spans(shoe, shoe_y, mirror).items()}
	return Limb(part, far, top=y, shoe=foot, mirror=mirror)


def _arm(rows: list[Span], y: int, mirror: bool, shade: int = 0, front: bool = False, raised: bool = False) -> Limb:
	return Limb(spans(rows, y, mirror), shade, front, raised, top=y, mirror=mirror)


def _hand(arm: Limb) -> Pixel:
	last = max(y for _x, y in arm.part)
	xs = sorted(x for x, y in arm.part if y == last)
	return xs[len(xs) // 2] if not arm.mirror else xs[(len(xs) - 1) // 2], last


def rig(facing: str, column: str) -> Rig:
	mirror = facing == "left"
	src = "right" if mirror else facing
	step = WALK.index(column) if column in WALK else None
	r = Rig(facing, column, src, mirror, step=step)
	r.dy = BOB[step] if step is not None else {"idle1": 1, "sit": SIT_DROP}.get(column, 0)
	r.face = {"blink": "shut", "item_overhead": "happy"}.get(column, "open")
	if src == "right":
		_side(r)
	else:
		_front(r)
	return r


def _side(r: Rig) -> None:
	y = ARM_TOP + r.dy
	if r.step is not None:
		r.legs = [_leg(LEG_SIDE_WALK[(r.step + 3) % 6], r.mirror, 1), _leg(LEG_SIDE_WALK[r.step], r.mirror, 0)]
		swing = SWING[r.step]
		r.arms = [_arm(ARM_SIDE[swing], y, r.mirror, 1), _arm(ARM_SIDE[-swing], y, r.mirror, front=True)]
	elif r.column == "sit":
		r.legs = [_sit_leg(LEG_SIDE_SIT, r.mirror, 1, 1), _sit_leg(LEG_SIDE_SIT, r.mirror, 0)]
		r.arms = [_arm(ARM_SIDE_SIT, y, r.mirror, front=True)]
	else:
		r.legs = [_leg(LEG_SIDE_FAR, r.mirror, 0), _leg(LEG_SIDE_NEAR, r.mirror, 0)]
		r.arms = [_arm(ARM_SIDE[0], y, r.mirror, front=True)]
		if r.column == "raise_hand":
			r.arms.insert(0, _arm(ARM_SIDE_UP, UP_TOP, r.mirror, 1, raised=True))
		elif r.column == "item_overhead":
			r.arms = [_arm(ARM_SIDE_UP_NEAR, UP_TOP, r.mirror, front=True, raised=True)]
	if r.column != "item_overhead":
		r.hand = _hand(r.arms[-1])


def _front(r: Rig) -> None:
	"""Both arms and legs, the viewer's left one first. A raised hand is the character's left one."""
	y = ARM_TOP + r.dy
	up_side = 1 if r.src == "down" else 0
	for side in (0, 1):
		if r.column == "sit":
			r.legs.append(_sit_leg(LEG_FRONT_SIT, side == 1, 0))
			r.arms.append(_arm(ARM_FRONT_SIT, y, side == 1, front=r.src == "down"))
			continue
		if r.step is None:
			r.legs.append(_leg(LEG_FRONT, side == 1, 0))
			raised = r.column == "item_overhead" or (r.column == "raise_hand" and side == up_side)
			r.arms.append(_arm(ARM_FRONT_UP, UP_TOP, side == 1, front=True, raised=True) if raised
				else _arm(ARM_FRONT[0], y, side == 1, front=True))
			continue
		phase = (r.step + 3 * side) % 6
		r.legs.append(_leg(LEG_FRONT_WALK[phase], side == 1, 0))
		swing = -SWING[phase]
		r.arms.append(_arm(ARM_FRONT[swing], y, side == 1, 1 if swing == -2 else 0, front=swing >= 0))
	# Things are held in the character's left hand (the viewer's right from the front); a raised left hand frees it.
	if r.column != "item_overhead":
		held = 1 if r.src == "down" else 0
		r.hand = _hand(r.arms[1 - held if r.column == "raise_hand" else held])
