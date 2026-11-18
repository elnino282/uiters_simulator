class_name FootballMatch
extends RefCounted
## A tick consumes exactly one button mask per seat. Presentation has no clock or RNG here.

enum VariantMode { CLASSIC, HYBRID, WOW }
enum Scenario { MATCH, ROLL, HEADER, SAVE }
enum Phase { LIVE, GOAL, FINISHED }
enum Impact { NONE, GRASS, FRAME, PLAYER, GOAL }

class KickPreview:
	var origin: Vector2
	var direction: Vector2
	var points := PackedVector2Array()
	var impact := Impact.NONE
	var end: Vector2

signal contact(kind: StringName, seat: int)

const PARAMS: FootballParams = preload("res://data/minigames/head_football/match.tres")
const WIDTH := 640.0
const FLOOR := 315.0
const CEILING := 37.0
const LINE := 26.0
const BAR_Y := 170.0
const BALL := 8.0
const HEAD := 20.0
const DT := 1.0 / 60.0
# Keep mirrored contacts on the same subpixel grid even near opposite edges.
const SUBPIXEL := Vector2(1.0 / 256.0, 1.0 / 256.0)

var params: FootballParams
var hybrid: bool
var scenario: Scenario
var mirrored: bool
var players: Array[FootballPlayer] = []
var ball: Vector2
var velocity: Vector2
var score := PackedInt32Array([0, 0])
var phase := Phase.LIVE
var ticks_left: int
var goal_ticks: int = 0
var last_touch: int = -1
var scorer: int = -1
var own_goal: bool = false
var _heads_touching: bool = false
var _impact := Impact.NONE
var _impact_at: Vector2
var _ball_strikes: int = 0
var _kick_origin: Vector2
var _kick_direction: Vector2


func _init(mode: VariantMode = VariantMode.CLASSIC, setup: Scenario = Scenario.MATCH,
		reverse: bool = false, super_shot: bool = false, tuning: FootballParams = PARAMS) -> void:
	params = tuning
	hybrid = mode != VariantMode.CLASSIC
	scenario = setup
	mirrored = reverse
	for facing: int in [1, -1]:
		players.append(FootballPlayer.new(facing, mode == VariantMode.WOW and super_shot))
	ticks_left = params.match_seconds * 60
	_serve()


func _serve() -> void:
	var left := 207.0
	var right := WIDTH - left
	ball = Vector2(WIDTH / 2, 130)
	velocity = Vector2.ZERO
	match scenario:
		Scenario.ROLL:
			left = 170
			ball = Vector2(251, FLOOR - BALL)
			velocity = Vector2(-105, 0)
		Scenario.HEADER:
			left = 223
			ball = Vector2(300, 82)
			velocity = Vector2(-85, 32)
		Scenario.SAVE:
			left = 69
			ball = Vector2(200, BAR_Y - 26)
			velocity = Vector2(-280, -46)
	if mirrored:
		players[0].reset(Vector2(WIDTH - right, FLOOR))
		players[1].reset(Vector2(WIDTH - left, FLOOR))
		ball.x = WIDTH - ball.x
		velocity.x = -velocity.x
	else:
		players[0].reset(Vector2(left, FLOOR))
		players[1].reset(Vector2(right, FLOOR))
	last_touch = -1
	_heads_touching = false
	phase = Phase.LIVE


func step(left_keys: int, right_keys: int) -> void:
	if phase == Phase.FINISHED:
		return
	if phase == Phase.GOAL:
		players[0].previous = left_keys
		players[1].previous = right_keys
		goal_ticks -= 1
		if goal_ticks <= 0:
			_serve()
		return
	players[0].step(left_keys, hybrid, params, ball.x)
	players[1].step(right_keys, hybrid, params, ball.x)
	_separate_players()
	_impact = Impact.NONE
	_ball_strikes = 0
	velocity.y += params.ball_gravity * DT
	velocity = velocity.limit_length(params.max_ball_speed)
	# Sample the travel in increments smaller than half the ball radius, even on a Super.
	var slices := maxi(1, ceili(params.max_ball_speed * DT / (BALL * 0.45)))
	var slice_dt := DT / slices
	for substep in slices:
		var from := ball
		ball = snap_position(ball + velocity * slice_dt)
		_touch_players()
		velocity = velocity.limit_length(params.max_ball_speed)
		_touch_ground_and_frame(from, slice_dt)
		ball = snap_position(ball)
		velocity = (velocity / SUBPIXEL).round() * SUBPIXEL
		if phase == Phase.GOAL:
			break
	ticks_left -= 1
	if ticks_left <= 0:
		phase = Phase.FINISHED


func _separate_players() -> void:
	var a := players[0]
	var b := players[1]
	var offset := b.head() - a.head()
	var distance := offset.length()
	var touching := distance < 2.0 * HEAD
	if touching:
		if not _heads_touching:
			contact.emit(&"clash", -1)
		# Push apart sideways while letting a jumping athlete clear the other.
		var separation := sqrt(maxf(0, 4.0 * HEAD * HEAD - offset.y * offset.y))
		var push := (separation - absf(offset.x)) * 0.5
		var direction := -1.0 if offset.x < 0 else 1.0
		a.feet.x = clampf(a.feet.x - direction * push, 38, WIDTH - 38)
		b.feet.x = clampf(b.feet.x + direction * push, 38, WIDTH - 38)
		a.feet = snap_position(a.feet)
		b.feet = snap_position(b.feet)
	_heads_touching = touching


func _touch_players() -> void:
	# Evaluate both players against the same incoming ball; combine simultaneous contacts.
	var correction := Vector2.ZERO
	var impulses := Vector2.ZERO
	var kicks := Vector2.ZERO
	var strikes := 0
	var touches := 0
	var audible := false
	var seat := -1
	var kind: StringName = &"head"
	for i in players.size():
		var p := players[i]
		if p.can_strike() and _in_kick_reach(p):
			p.hit = true
			kicks += _kick_velocity(p)
			strikes += 1
			touches += 1
			seat = i
			continue
		var center := p.head()
		var radius := HEAD
		var surface: StringName = &"head"
		if ball.distance_squared_to(center) >= (HEAD + BALL) ** 2:
			# Capsule for the torso and standing leg. A passive touch never fires a kick.
			center = Vector2(p.feet.x, clampf(ball.y, p.feet.y - 42, p.feet.y - 10))
			radius = 10
			surface = &"body"
		var delta := ball - center
		var depth := radius + BALL - delta.length()
		if depth <= 0:
			continue
		var normal := delta.normalized() if not delta.is_zero_approx() else Vector2.UP
		correction += normal * depth
		var along := (velocity - p.velocity).dot(normal)
		if along < 0:
			var impulse := -along * (1.62 if hybrid else 1.42)
			impulses += normal * impulse
			if hybrid:
				impulses += (p.velocity - normal * p.velocity.dot(normal)) * 0.16
			touches += 1
			seat = i
			kind = surface
			audible = audible or -along > 22
	ball += correction
	if strikes > 0:
		_kick_origin = ball
		_ball_strikes += strikes
		_impact = Impact.NONE
		if touches > strikes or _ball_strikes > 1:
			_record_impact(Impact.PLAYER, ball)
		velocity = kicks / strikes
		_kick_direction = velocity.normalized()
		kind = &"kick"
	else:
		if not correction.is_zero_approx() or touches > 0:
			_record_impact(Impact.PLAYER, ball)
		velocity += impulses
	if touches > 0:
		last_touch = seat if touches == 1 else -1
		if audible or strikes > 0:
			contact.emit(kind, last_touch)


## A ball beside the body can be volleyed up to head height; one on top of the head is a header.
func _in_kick_reach(player: FootballPlayer) -> bool:
	return (ball.distance_to(player.hip()) <= params.kick_reach
			and ball.y >= player.head().y - HEAD
			and (ball.x - player.feet.x) * player.facing >= -12.0)


func _kick_velocity(player: FootballPlayer) -> Vector2:
	# Angles above the horizontal, toward the boot side. Classic has one drive and one lob,
	# lofting a raised ball or a grass ball right at the toe.
	var angle := atan(0.34)
	var chip := (ball.y >= FLOOR - BALL - 4
			and (ball.x - player.feet.x) * player.facing <= params.chip_reach)
	if not hybrid and (ball.y < player.feet.y - 24 or chip):
		angle = deg_to_rad(55)
	elif hybrid:
		var line := ball - player.kick_origin()
		# An airborne boot drives a ball below it down toward the grass.
		var under := ball - (player.feet + Vector2(-player.facing * 2, -11))
		var can_drive_down := player.feet.y < FLOOR and under.y > 5 and ball.y <= FLOOR - 3 * BALL
		if can_drive_down:
			angle = maxf(-atan2(under.y, maxf(absf(under.x), 1.0)), deg_to_rad(-30))
		else:
			var aim := line.normalized() if not line.is_zero_approx() else Vector2.UP
			angle = clampf(atan2(params.kick_upward_bias - aim.y, absf(aim.x)), deg_to_rad(8), deg_to_rad(68))
	var direction := Vector2(player.facing * cos(angle), -sin(angle))
	var speed := params.kick_speed * (1.0 + params.kick_flat_bonus * absf(direction.x))
	speed *= 1.55 if player.charged else 1.0
	var impulse := direction * speed
	if hybrid:
		impulse += (player.velocity * 0.20).limit_length(speed * 0.20)
	return impulse


func _record_impact(kind: Impact, at: Vector2) -> void:
	if _impact == Impact.NONE:
		_impact = kind
		_impact_at = at


func _touch_ground_and_frame(from: Vector2, slice_dt: float) -> void:
	var floor_center := FLOOR - BALL
	if ball.y >= floor_center:
		if from.y < floor_center:
			var fraction := (floor_center - from.y) / (ball.y - from.y)
			_record_impact(Impact.GRASS, from.lerp(ball, fraction))
		ball.y = floor_center
		if velocity.y >= 45:
			velocity.y *= -params.ground_rebound
			contact.emit(&"bounce", -1)
		else:
			velocity.y = minf(velocity.y, 0)
			velocity.x = move_toward(velocity.x, 0, params.rolling_drag * slice_dt)
	if ball.y < CEILING + BALL:
		ball.y = CEILING + BALL
		_record_impact(Impact.FRAME, ball)
		velocity.y = absf(velocity.y) * params.rebound
	var left := ball.x < WIDTH * 0.5
	var side := 1.0 if left else -1.0
	var line := LINE if left else WIDTH - LINE
	var bar := Vector2(clampf(ball.x, 0, LINE) if left else clampf(ball.x, WIDTH - LINE, WIDTH), BAR_Y)
	var offset := ball - bar
	if offset.length() < BALL + 3.0:
		var normal := offset.normalized() if not offset.is_zero_approx() else Vector2.UP
		ball = bar + normal * (BALL + 3.0)
		_record_impact(Impact.FRAME, ball)
		if velocity.dot(normal) < 0:
			var impact := -velocity.dot(normal)
			velocity -= normal * velocity.dot(normal) * (1 + params.rebound)
			if impact > 25:
				contact.emit(&"bar", -1)
		if normal.y < -0.8 and velocity.length() < 55:
			velocity.x = side * 55.0
	var goal_threshold := line - side * BALL
	if ((from.x - goal_threshold) * side > 0 and (ball.x - goal_threshold) * side <= 0
			and velocity.x * side < 0):
		var crossing := from.lerp(ball, (goal_threshold - from.x) / (ball.x - from.x))
		if crossing.y >= BAR_Y + BALL + 3.0 and crossing.y <= FLOOR - BALL:
			_score_goal(left, crossing)
			return
	if ball.x < BALL or ball.x > WIDTH - BALL:
		ball.x = clampf(ball.x, BALL, WIDTH - BALL)
		_record_impact(Impact.FRAME, ball)
		velocity.x = side * absf(velocity.x) * params.rebound


func _score_goal(left: bool, crossing: Vector2) -> void:
	ball = crossing
	_record_impact(Impact.GOAL, ball)
	scorer = 1 if left else 0
	score[scorer] += 1
	own_goal = last_touch == 1 - scorer
	phase = Phase.GOAL
	goal_ticks = 42
	contact.emit(&"goal", scorer)


static func snap_position(point: Vector2) -> Vector2:
	var pitch_center := Vector2(WIDTH * 0.5, 0)
	return ((point - pitch_center) / SUBPIXEL).round() * SUBPIXEL + pitch_center


## Simulate one fresh kick while both players keep their current movement input.
func preview_kick(seat: int, left_keys: int, right_keys: int) -> KickPreview:
	if phase != Phase.LIVE or seat < 0 or seat >= players.size():
		return null
	var player := players[seat]
	var keys := left_keys if seat == 0 else right_keys
	if player.swing > 1 or (keys | player.previous) & FootballPlayer.Action.KICK:
		return null
	# A normal kick reaches contact in at most seven ticks, including its wind-up.
	if player.feet.distance_squared_to(ball) > 140.0 ** 2:
		return null

	var trial := FootballMatch.new(VariantMode.HYBRID if hybrid else VariantMode.CLASSIC,
			scenario, mirrored, false, params)
	trial.ball = ball
	trial.velocity = velocity
	trial.ticks_left = ticks_left
	trial.last_touch = last_touch
	trial._heads_touching = _heads_touching
	for i in players.size():
		trial.players[i].copy_state_from(players[i])
	const MOVEMENT := FootballPlayer.Action.LEFT | FootballPlayer.Action.RIGHT
	var left := left_keys & MOVEMENT
	var right := right_keys & MOVEMENT
	var kicker := trial.players[seat]
	for tick in 7:
		trial.step(left | FootballPlayer.Action.KICK if tick == 0 and seat == 0 else left,
				right | FootballPlayer.Action.KICK if tick == 0 and seat == 1 else right)
		if not kicker.hit:
			if trial.phase != Phase.LIVE:
				break
			continue
		if trial._ball_strikes != 1:
			break
		return trial._trace_kick(left, right)
	return null


func _trace_kick(left_keys: int, right_keys: int) -> KickPreview:
	var guide := KickPreview.new()
	guide.origin = _kick_origin
	guide.direction = _kick_direction
	var previous_point := guide.origin
	var traveled := 0.0
	const MAX_DISTANCE := 96.0
	# Tick zero contains any remaining substeps after the kick.
	for tick in 18:
		if tick > 0:
			step(left_keys, right_keys)
		var impact := _impact
		var point := ball if impact == Impact.NONE else _impact_at
		if tick > 0 and _ball_strikes > 0:
			impact = Impact.PLAYER
			point = _kick_origin
		var segment := previous_point.distance_to(point)
		traveled += segment
		if traveled > MAX_DISTANCE:
			guide.points.append(point.move_toward(previous_point, traveled - MAX_DISTANCE))
			break
		if impact != Impact.NONE:
			guide.impact = impact
			guide.end = point
			break
		if tick == 17 or (tick > 0 and tick % 3 == 0):
			guide.points.append(point)
		if phase != Phase.LIVE:
			break
		previous_point = point
	return guide
