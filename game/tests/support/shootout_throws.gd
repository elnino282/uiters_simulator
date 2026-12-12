class_name ShootoutThrows
extends RefCounted
## Real Ném bóng throws for the tests (SEC-H2: the server scores an Arcade round by replaying its throws). For every
## spot, the input (power, angle off the hoop) that ends with each grade, found by flying the ball as the replay does;
## and whole Arcade rounds thrown with those inputs, each throw as soon as the screen allows plus MARGIN.

## Seconds added to the shortest gap the screen allows between two throws.
const MARGIN := 0.05
## Power steps tried when searching for an input.
const POWER_STEP := 0.002
## The grades every spot has an input for.
const GRADES: Array[ShootoutRules.Grade] = [ShootoutRules.Grade.PERFECT, ShootoutRules.Grade.SWISH,
		ShootoutRules.Grade.RIM_IN, ShootoutRules.Grade.MISS]

## Params instance ID → spot → {grade: Vector2(power, angle)}.
static var _aims: Dictionary = {}


## The ball thrown from `from` with `aim` (power, angle), flown until it is decided.
static func fly(params: ShootoutParams, from: Vector3, aim: Vector2) -> BallSim:
	var ball := BallSim.new(params)
	ball.hold(from)
	ball.launch(ShotSolver.aim(from, aim.x, aim.y, params))
	while not ball.is_resolved():
		ball.step()
	return ball


## The power and angle a throw from `spot` ends with `grade` with (one of GRADES).
static func aim_for(params: ShootoutParams, spot: int, grade: ShootoutRules.Grade) -> Vector2:
	var spots: Dictionary = _aims.get_or_add(params.get_instance_id(), {})
	if not spots.has(spot):
		spots[spot] = _search(params, spot)
	return spots[spot][grade]


static func _search(params: ShootoutParams, spot: int) -> Dictionary:
	var found := {}
	var from := params.spot_point(spot)
	for side in [0.0, -0.01, 0.01, -0.02, 0.02, -0.04, 0.04, -0.06, 0.06, -0.08, 0.08]:
		for step in int((1.0 - params.min_power) / POWER_STEP) + 1:
			var aim := Vector2(params.min_power + step * POWER_STEP, side)
			found.get_or_add(ShootoutRules.grade(fly(params, from, aim), params), aim)
			if found.has_all(GRADES):
				return found
	return found


## An Arcade round's `throws` (ShootoutRules.THROW_SIZE numbers each) whose throws end with `grades` in order, moving
## to the next spot after each make.
static func round_of(params: ShootoutParams, grades: Array) -> PackedFloat32Array:
	var throws := PackedFloat32Array()
	var spot := 0
	var at := 0.0
	for shot: ShootoutRules.Grade in grades:
		var aim := aim_for(params, spot, shot)
		throws.append_array(PackedFloat32Array([at, spot, aim.x, aim.y]))
		var next := (spot + 1) % params.spots.size() if ShootoutRules.is_make(shot) else spot
		at += fly(params, params.spot_point(spot), aim).flight_time + params.next_ball_delay + MARGIN
		if next != spot:
			at += params.camera_move_seconds - ShootoutRules.GLIDE_AIM_TAIL
		spot = next
	return throws


## The summary a client sends for a round of `grades` (round_of), as its own ShootoutRules counts it.
static func summary_of(params: ShootoutParams, grades: Array) -> Dictionary:
	var throws := round_of(params, grades)
	var rules := ShootoutRules.new(params)
	rules.start()
	for index in grades.size():
		rules.time_left = params.duration - throws[index * ShootoutRules.THROW_SIZE]
		rules.record_attempt(throws[index * ShootoutRules.THROW_SIZE + 2], throws[index * ShootoutRules.THROW_SIZE + 3])
		rules.record_result(grades[index])
	return rules.summary()
