class_name FivesAI
extends RefCounted
## Targets are computed in the team's attacking frame.
const R = preload("res://scripts/minigames/head_football/core/fives_rules.gd")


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
