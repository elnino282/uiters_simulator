class_name FivesAI
extends RefCounted
## Targets are computed in the team's attacking frame.
const R = preload("res://scripts/minigames/head_football/core/fives_rules.gd")
const K = R.Key
# Decision intervals in simulation ticks. The solo player's helper always plays at normal.
const THINK := {&"easy": 15, &"normal": 8, &"hard": 4}
const RANGE := {&"easy": 90.0, &"normal": 122.0, &"hard": 155.0}


static func keeper_target(side: int, ball: Vector2) -> Vector2:
	var local := R.oriented(ball, side)
	var depth := clampf(32.0 - local.x * 0.16, 12.0, 26.0)
	var offset := clampf((local.y - R.MID.y) * 0.68, -R.MOUTH + 7, R.MOUTH - 7)
	return R.oriented(Vector2(depth, R.MID.y + offset), side)


static func support(player: int, ball: Vector2, attacking: bool) -> Vector2:
	var side := R.team(player)
	var local := R.oriented(ball, side)
	var start: Vector2 = R.HOMES[player % R.PER_TEAM]
	var forward := player % R.PER_TEAM >= 3
	var advance := (local.x - R.MID.x) * (0.78 if forward else 0.46)
	var depth := start.x + advance + (88.0 if attacking else -34.0)
	var width := start.y + (local.y - R.MID.y) * 0.28
	if attacking and forward:
		width += signf(start.y - R.MID.y) * 30.0
	return R.oriented(Vector2(clampf(depth, 48, R.SIZE.x - 48), width), side)


static func presser(side: int, points: Array[Vector2], controlled: Array[int], ball: Vector2) -> int:
	var closest := -1
	var best := INF
	for i in points.size():
		if R.team(i) != side or i in controlled or R.keeper(i):
			continue
		var distance := points[i].distance_squared_to(ball)
		if distance < best:
			best = distance
			closest = i
	return closest


## Prefer a free runner in front. A marked forward must not hide an open defender.
static func outlet(keeper: int, points: Array[Vector2], controlled: Array[int]) -> int:
	var side := R.team(keeper)
	var opponents := (1 - side) * R.PER_TEAM
	var start := points[keeper]
	var best := -INF
	var target := -1
	for i in range(keeper + 1, keeper + R.PER_TEAM):
		var end := points[i]
		var advance := R.oriented(end, side).x - R.oriented(start, side).x
		if advance <= R.THROW_LANDING:
			continue
		# The throw clears a challenger immediately in front of the keeper.
		var landing := start.move_toward(end, R.THROW_LANDING)
		var space := 60.0
		var lane := 40.0
		for opponent in range(opponents, opponents + R.PER_TEAM):
			var at := points[opponent]
			space = minf(space, at.distance_to(end))
			lane = minf(lane, at.distance_to(Geometry2D.get_closest_point_to_segment(at, landing, end)))
		if lane < 13.0 or space < 25.0:
			continue
		var value := space + lane - start.distance_to(end) * 0.08
		if i in controlled:
			value += 20.0
		if value > best:
			best = value
			target = i
	return target


static func command(game: FivesMatch, seat: int, level: StringName) -> int:
	var player := game.controlled[seat]
	var mate := game.controlled[seat ^ 1]
	var side := R.team(player)
	var here := game.positions[player]
	var other := game.positions[mate]
	var local := R.oriented(here, side)
	var target := game.ball + game.velocity * 0.06
	var sprint := level == &"hard"
	if game.owner == player:
		# Only white can carry under CPU control. Red follows the ball in solo.
		var aim := R.MID.y - local.y
		if game.hold_ticks >= int(THINK[level]):
			var distance := R.SIZE.x - local.x
			if distance <= float(RANGE[level]) and absf(aim) < 74:
				# Dribble around a keeper closing down a rebound.
				if distance < 68:
					return K.RIGHT | (K.UP if aim > 0 else K.DOWN)
				if level == &"easy" and game.ticks_left % 90 < 45:
					return K.SHOOT
				var keeper := game.positions[(1 - side) * R.PER_TEAM]
				return K.SHOOT | (K.UP if keeper.y >= R.MID.y else K.DOWN)
			var ahead := R.oriented(other, side).x - local.x
			if ahead > 40 and _open(game, side, here, other):
				return K.PASS
		var lane := 20.0 if game.ticks_left % 240 < 120 else -20.0
		target = R.oriented(Vector2(R.SIZE.x, R.MID.y + lane), side)
	elif game.keeper_holding():
		# Spread out for the restart instead of running at a protected ball.
		target = support(player, game.ball, R.team(game.owner) == side)
	elif game.receiver == player:
		# Meet a lead pass instead of abandoning the lane to chase its origin.
		target = game.ball + game.velocity * minf(0.23, here.distance_to(game.ball) / 350.0)
	elif game.attacking(side):
		var lane := R.MID.y + (62.0 if game.ball.y <= R.MID.y else -62.0)
		var depth := minf(R.SIZE.x - 46.0, R.oriented(game.ball, side).x + 68)
		target = R.oriented(Vector2(depth, lane), side)
		sprint = level != &"easy"
	elif game.owner >= 0 and here.distance_squared_to(game.ball) <= 23.0 * 23.0:
		return K.PASS
	elif side == 1 and _covers_pass(seat, here, other, target):
		# One goes for the ball, the other cuts off the return pass.
		target = game.positions[game.controlled[1 if game.owner == game.controlled[0] else 0]]
		target.x += 36
	elif level == &"normal":
		sprint = here.distance_to(target) > 72
	return _steer(target - here, sprint)


## At a symmetric kick-off the lower seat closes down and its partner marks.
static func _covers_pass(seat: int, here: Vector2, other: Vector2, target: Vector2) -> bool:
	var gap := here.distance_squared_to(target) - other.distance_squared_to(target)
	return gap > 0.0 or (is_zero_approx(gap) and seat == 3)


static func _open(game: FivesMatch, side: int, start: Vector2, end: Vector2) -> bool:
	for i in game.positions.size():
		if R.team(i) != side:
			var at := game.positions[i]
			if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, start, end)) < 20 * 20:
				return false
	return true


static func _steer(offset: Vector2, sprint: bool) -> int:
	var mask := K.SPRINT if sprint else 0
	if absf(offset.x) > 5:
		mask |= K.LEFT if offset.x < 0 else K.RIGHT
	if absf(offset.y) > 5:
		mask |= K.UP if offset.y < 0 else K.DOWN
	return mask
