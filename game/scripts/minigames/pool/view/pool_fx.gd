class_name PoolFx
extends Node2D
## What a shot stirs up on the pool table (PD-102), drawn in code under the balls: the streak behind a fast ball, the
## chalk that flies off the tip, a ring where balls meet hard, dust off a cushion and a glow around a pocket that has
## taken a ball. A child of PoolTableView, so it draws in table units. A view only: PoolScreen hands it the meetings of
## a tick (PoolSim.hits), PoolTableView the balls' places; nothing here is read back, and no random number is drawn
## (the same shot looks the same on both players' screens). With `reduced` (less motion) only the pocket's glow stays.

enum Kind { CHALK, RING, DUST, GLOW }

const CREAM := Color("eee5cf")
const CHALK := Color("7fa0e6")
const GOLD := Color("ffda82")
const CLOTH := Color(0.5, 0.63, 0.9)
## Ticks each kind stays.
const LIFE: Array[int] = [18, 11, 16, 24]
## The most on show at once: the oldest goes first.
const MOST := 28
## Meetings softer than this share of the strongest shot stir up nothing.
const SOFT_HIT := 0.16
const SOFT_RAIL := 0.2
## A ball faster than this (px a tick) leaves a streak over its last TRAIL places.
const FAST := 6.5
const TRAIL := 5

## Less motion (Cài đặt): no streaks, rings, chalk or dust.
var reduced: bool = false
## (ball) → where it is drawn now, between two ticks (PoolTableView.ball_at): a streak ends at its ball.
var place: Callable
## [kind, at, direction, power, colour, age]
var _marks: Array[Array] = []
## Ball → its last places, newest last (only balls fast enough).
var _trails: Dictionary[int, PackedVector2Array] = {}
var _drawn: bool = false


func clear() -> void:
	_marks.clear()
	_trails.clear()
	queue_redraw()


## How many marks and streaks are on show (for tests).
func count() -> int:
	return _marks.size() + _trails.size()


## Every frame: draws what is on show between two ticks, and nothing when nothing is.
func refresh() -> void:
	if _drawn or count() > 0:
		_drawn = count() > 0
		queue_redraw()


## The cue meets the cue ball at `at` (its centre) along `direction`.
func strike(at: Vector2, direction: Vector2, power: float) -> void:
	if not reduced:
		_add(Kind.CHALK, at, direction, power, CHALK)


## The meetings of one tick (PoolSim.hits) with the balls at `pos`; `top_speed` is the strongest shot's.
func meet(hits: PackedInt32Array, pos: PackedVector2Array, table: PoolTable, top_speed: float) -> void:
	for at in range(0, hits.size(), PoolSim.HIT_SIZE):
		var ball := hits[at + 1]
		var other := hits[at + 2]
		var power := clampf(hits[at + 3] / maxf(top_speed, 1.0), 0.0, 1.0)
		match hits[at]:
			PoolSim.HIT_BALL:
				if not reduced and power >= SOFT_HIT:
					_add(Kind.RING, (pos[ball] + pos[other]) * 0.5, Vector2.ZERO, power, CREAM)
			PoolSim.HIT_CUSHION:
				if not reduced and power >= SOFT_RAIL and other < table.seg_n.size():
					var normal := table.seg_n[other]
					_add(Kind.DUST, pos[ball] - normal * table.ball_radius, normal, power, CLOTH)
			PoolSim.HIT_POCKET:
				_add(Kind.GLOW, table.pockets[other], Vector2.ZERO, table.pocket_radii[other],
						CREAM if ball == PoolSim.CUE else GOLD if ball == PoolSim.EIGHT else PoolBallArt.body(ball))


## `ticks` of the match went by (0: no shot is running): `was` and `now` are the balls' places before and after them,
## `out` the balls off the table.
func advance(was: PackedVector2Array, now: PackedVector2Array, out: PackedByteArray, ticks: int = 1) -> void:
	for index in range(_marks.size() - 1, -1, -1):
		_marks[index][5] += 1
		if _marks[index][5] >= LIFE[_marks[index][0]]:
			_marks.remove_at(index)
	var far := FAST * ticks
	for ball in now.size():
		var fast := not reduced and ticks > 0 and out[ball] == 0 and was[ball].distance_squared_to(now[ball]) >= far * far
		if fast:
			var trail: PackedVector2Array = _trails.get(ball, PackedVector2Array())
			trail.append(was[ball])
			if trail.size() > TRAIL:
				trail.remove_at(0)
			_trails[ball] = trail
		elif _trails.has(ball):
			# The streak runs out behind a ball that has slowed down.
			if _trails[ball].size() <= 1:
				_trails.erase(ball)
			else:
				_trails[ball].remove_at(0)


func _add(kind: Kind, at: Vector2, direction: Vector2, power: float, colour: Color) -> void:
	if _marks.size() >= MOST:
		_marks.remove_at(0)
	_marks.append([kind, at, direction, power, colour, 0])


func _draw() -> void:
	for ball in _trails:
		var trail := _trails[ball].duplicate()
		if place.is_valid():
			trail.append(place.call(ball))
		var colour := PoolBallArt.body(ball)
		for step in range(1, trail.size()):
			var share := float(step) / trail.size()
			draw_line(trail[step - 1], trail[step], Color(colour, 0.32 * share), 9.0 * share)
	for mark in _marks:
		var at: Vector2 = mark[1]
		var along: Vector2 = mark[2]
		var power: float = mark[3]
		var colour: Color = mark[4]
		var share := float(mark[5]) / LIFE[mark[0]]
		var out := 1.0 - (1.0 - share) * (1.0 - share)
		var fade := 1.0 - share
		match mark[0]:
			Kind.CHALK:
				for grain in 7:
					var turn := (grain - 3) * 0.42
					var far := (6.0 + 5.0 * (grain % 3)) * out * (0.6 + power)
					draw_circle(at - along.rotated(turn) * (5.0 + far), 1.6 - share, Color(colour, 0.7 * fade))
			Kind.RING:
				draw_arc(at, 4.0 + (6.0 + 12.0 * power) * out, 0.0, TAU, 24, Color(colour, (0.25 + 0.5 * power) * fade), 1.5)
			Kind.DUST:
				for grain in 5:
					var turn := (grain - 2) * 0.5
					var far := (4.0 + 3.0 * (grain % 2)) * out * (0.7 + 1.2 * power)
					draw_circle(at + along.rotated(turn) * far, 1.8 - share, Color(colour, 0.6 * fade))
			Kind.GLOW:
				# `power` is the pocket's radius.
				draw_arc(at, power + 3.0 + 9.0 * out, 0.0, TAU, 32, Color(colour, 0.85 * fade), 3.0 * fade + 0.5)
				draw_arc(at, power + 1.5, 0.0, TAU, 32, Color(colour, 0.6 * fade), 2.0)
