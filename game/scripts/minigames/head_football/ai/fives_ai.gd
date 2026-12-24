class_name FivesAI
extends RefCounted
## Targets are computed in the team's attacking frame.
const R = preload("res://scripts/minigames/head_football/core/fives_rules.gd")
const K = R.Key
# Decision intervals in simulation ticks. The solo player's helper always plays at normal.
const THINK := {&"easy": 15, &"normal": 8, &"hard": 4}
const RANGE := {&"easy": 105.0, &"normal": 154.0, &"hard": 202.0}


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


static func outlet(keeper: int, points: Array[Vector2], controlled: Array[int]) -> int:
	var best := -INF
	var target := -1
	for i in controlled:
		if R.team(i) != R.team(keeper):
			continue
		var safety := 140.0
		for opponent in points.size():
			if R.team(opponent) != R.team(keeper):
				safety = minf(safety, points[opponent].distance_to(points[i]))
		var value := safety - points[keeper].distance_to(points[i]) * 0.24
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
		var aim := R.MID.y - local.y
		if game.hold_ticks >= int(THINK[level]):
			if R.SIZE.x - local.x <= float(RANGE[level]) and absf(aim) < 74:
				if level == &"easy" and absf(aim) > 25:
					return K.SHOOT
				var keeper := game.positions[(1 - side) * R.PER_TEAM]
				return K.SHOOT | (K.UP if keeper.y >= R.MID.y else K.DOWN)
			var ahead := R.oriented(other, side).x - local.x
			if ahead > 32 or (side == 0 and ahead > -42 and here.distance_to(other) > 56):
				return K.PASS
		target = R.oriented(Vector2(R.SIZE.x, R.MID.y + clampf(-aim, -24, 24)), side)
	elif game.receiver == player:
		# Meet a lead pass instead of abandoning the lane to chase its origin.
		target = game.ball + game.velocity * minf(0.23, here.distance_to(game.ball) / 350.0)
	elif game.owner >= 0 and R.team(game.owner) == side:
		var lane := R.MID.y + (52.0 if game.ball.y <= R.MID.y else -52.0)
		var depth := minf(R.SIZE.x - 46.0, R.oriented(game.ball, side).x + 68)
		target = R.oriented(Vector2(depth, lane), side)
		sprint = level != &"easy"
	elif game.owner >= 0 and here.distance_squared_to(game.ball) <= 23.0 * 23.0:
		return K.PASS
	elif side == 1 and other.distance_squared_to(target) < here.distance_squared_to(target):
		# One goes for the ball, the other cuts off the return pass.
		target = game.positions[game.controlled[1 if game.owner == game.controlled[0] else 0]]
		target.x += 24
	elif level == &"normal":
		sprint = here.distance_to(target) > 72
	return _steer(target - here, sprint)


static func _steer(offset: Vector2, sprint: bool) -> int:
	var mask := K.SPRINT if sprint else 0
	if absf(offset.x) > 5:
		mask |= K.LEFT if offset.x < 0 else K.RIGHT
	if absf(offset.y) > 5:
		mask |= K.UP if offset.y < 0 else K.DOWN
	return mask
