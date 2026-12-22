class_name FootballMatch
extends RefCounted
## A tick consumes exactly one button mask per seat. Presentation has no clock or RNG here.

enum VariantMode { CLASSIC, HYBRID, WOW }
enum Scenario { MATCH, ROLL, HEADER, SAVE }
enum Phase { KICKOFF, LIVE, GOAL, FINISHED }
enum Impact { NONE, GRASS, FRAME, PLAYER, GOAL }

class KickPreview:
	var origin: Vector2
	var direction: Vector2
	var points := PackedVector2Array()
	var impact := Impact.NONE
	var end: Vector2
	## It meets a side wall above the bar.
	var off_wall: bool = false

## What the ball physically met, on every collision step (a ball held against a head reports it again and again).
signal contact(kind: StringName, seat: int)
## A header or body touch (&"head", &"body") as a person counts it: once while the ball stays with that player. The
## statistics, the sounds and the flash follow this one.
signal touched(kind: StringName, seat: int)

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
## A grass impact slower than this settles instead of bouncing.
const BOUNCE_SPEED := 34.0
## A slow ball on top of a crossbar is pushed back into play at this speed.
const BAR_ROLL := 41.0
## A ball is still for the stuck check below this speed, and stuck while it stays within this distance.
const STILL_SPEED := 45.0
const STILL_DISTANCE := 12.0
## Players clash heads and at most this far apart per tick.
const CLASH_PUSH := 6.0
## Half-width of the torso and legs. Two players head to head (40 px apart) both reach a ball between them.
const BODY := 13.0
## Sideways speed of a ball squeezed out from between the two players.
const SQUEEZE_SIDE := 110.0
## How far each player is knocked back from a ball squeezed between them.
const SQUEEZE_KNOCK := 8.0
## Two kicks meeting head on: how fast the players are thrown apart, and how the ball leaves: up over the heads, and
## slowly enough sideways to come down out of both players' reach without rolling into a goal.
const KICK_CLASH_KNOCK := 420.0
const KICK_CLASH_BALL := Vector2(80, -400)
## Ticks before either can swing again; by then the ball is above the heads.
const KICK_CLASH_RECOVERY := 16
## A kicked ball that goes from one player to the other this many times, without getting this far to one side or out of
## touch of both for this many ticks, is jammed between them.
const JAM_TURNS := 3
const JAM_DISTANCE := 24.0
const JAM_FREE_TICKS := 4
## Hybrid: both players at the ball (each touched it within CONTEST_APART ticks) without it getting this far to one side
## is a contest. A second pinch in it, or this many ticks of it, throws them apart like two kicks head on.
const DEADLOCK_DISTANCE := 70.0
const DEADLOCK_TICKS := 210
const CONTEST_APART := 120
## A player this many ticks without the ball has let go of it: the next touch is a new one.
const TOUCH_APART := 6
const TOUCH_HEAD := 1
const TOUCH_BODY := 2
const TOUCH_SAVE := 4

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
## The ball met a side wall above the bar this tick.
var _off_wall: bool = false
var _ball_strikes: int = 0
## Which way a plain kick has already sent the ball this tick (0: none).
var _struck_side: float = 0.0
var _kick_origin: Vector2
var _kick_direction: Vector2
## Ticks left of the 3-2-1 before the first kick-off (Phase.KICKOFF).
var kickoff_ticks: int = 0
## How fast the ball turns (radians per second, positive clockwise). The view draws it; nothing reads it back.
var spin: float = 0.0
## The last kick's style (&"drive", &"volley", &"chip", &"down", &"super") and the last single touch's
## (a kick style, &"head" or &"body"); a goal keeps the touch that scored it in goal_style.
var last_kick_style: StringName = &""
var touch_style: StringName = &""
var goal_style: StringName = &""
## The live match looks ahead for saves; kick previews and projections switch it off.
var projections: bool = true
## The ball at the start of this tick, and the seat whose goal it was flying into (-1: none), worked out only when a
## player touches it (_threatened_seat). `_save_candidate`: who touched it since.
var _threat_ball: Vector2
var _threat_velocity: Vector2
var _threat_touch: int = -1
var _threat_style: StringName = &""
var _threat_known: bool = false
var _threat_seat: int = -1
var _save_candidate: int = -1
var _ahead_defender: int = -1
## A shot on its way into seat `_deflected_seat`'s goal has only been deflected by that player (-1: no such shot): if it
## goes in it is still the shooter's goal, scored with the touch `_deflected_style`.
var _deflected_seat: int = -1
var _deflected_style: StringName = &""
## Bits of what the ball touched this tick: 1 and 2 the players, 4 the frame or a wall.
var _contacts: int = 0
## A ball going back and forth between the players: where it began, who touched it last (bits), how many times it changed
## sides, the ticks since anyone touched it, and whether a kick began it.
var _jam_x: float = 0.0
var _jam_seats: int = 0
var _jam_turns: int = 0
var _jam_free: int = 0
var _jam_kicked: bool = false
## Per seat: the ticks since it last met the ball, and what it has been credited with since the ball came to it (bits).
var _apart_ticks := PackedInt32Array([0, 0])
var _told := PackedInt32Array([0, 0])
## Where both players began to contest the ball (-INF: they do not), for how many ticks, and the pinches since.
var _contest_x: float = -INF
var _contest_ticks: int = 0
var _pinches: int = 0
var _stuck_ticks: int = 0
var _stuck_anchor: Vector2
## Which way the last kick clash on the halfway line sent the ball (0: none yet).
var _clash_side: float = 0.0


func _init(mode: VariantMode = VariantMode.CLASSIC, setup: Scenario = Scenario.MATCH,
		reverse: bool = false, super_shot: bool = false, tuning: FootballParams = PARAMS,
		countdown: bool = false) -> void:
	params = tuning
	hybrid = mode != VariantMode.CLASSIC
	scenario = setup
	mirrored = reverse
	for facing: int in [1, -1]:
		players.append(FootballPlayer.new(facing, mode == VariantMode.WOW and super_shot))
		players[-1].strike_window_long = hybrid
	ticks_left = params.match_seconds * 60
	_serve()
	if countdown and params.countdown_ticks > 0:
		phase = Phase.KICKOFF
		kickoff_ticks = params.countdown_ticks


func _serve() -> void:
	var left := 207.0
	var right := WIDTH - left
	ball = Vector2(WIDTH / 2, 130)
	velocity = Vector2.ZERO
	match scenario:
		Scenario.ROLL:
			left = 170
			ball = Vector2(251, FLOOR - BALL)
			velocity = Vector2(-79, 0)
		Scenario.HEADER:
			left = 223
			ball = Vector2(300, 82)
			velocity = Vector2(-64, 24)
		Scenario.SAVE:
			left = 69
			ball = Vector2(200, BAR_Y - 26)
			velocity = Vector2(-210, -34.5)
	if mirrored:
		players[0].reset(Vector2(WIDTH - right, FLOOR))
		players[1].reset(Vector2(WIDTH - left, FLOOR))
		ball.x = WIDTH - ball.x
		velocity.x = -velocity.x
	else:
		players[0].reset(Vector2(left, FLOOR))
		players[1].reset(Vector2(right, FLOOR))
	if hybrid and scenario == Scenario.MATCH and scorer >= 0:
		# The one who conceded kicks off: the ball drops nearer to them.
		# The clock of the goal varies the drop a little (no RNG here), so one learnt rush does not fit every serve.
		var place := float(ticks_left % 61) / 30.0 - 1.0
		var height := float(ticks_left % 37) / 36.0
		ball.x += roundf(params.serve_offset * (1.0 + params.serve_spread * place)) * players[scorer].side
		ball.y -= roundf(params.serve_rise * height)
	last_touch = -1
	_deflected_seat = -1
	_end_jam()
	_end_deadlock()
	_told.fill(0)
	_apart_ticks.fill(CONTEST_APART + 1)
	_heads_touching = false
	spin = 0.0
	phase = Phase.LIVE


func step(left_keys: int, right_keys: int) -> void:
	if phase == Phase.FINISHED:
		return
	if phase == Phase.KICKOFF:
		# The 3-2-1: nobody moves and the clock waits. Held keys do not fire on the first live tick.
		players[0].previous = left_keys
		players[1].previous = right_keys
		kickoff_ticks -= 1
		if kickoff_ticks <= 0:
			phase = Phase.LIVE
		return
	if phase == Phase.GOAL:
		players[0].previous = left_keys
		players[1].previous = right_keys
		goal_ticks -= 1
		if goal_ticks <= 0:
			_serve()
		return
	players[0].step(left_keys, hybrid, params, ball)
	players[1].step(right_keys, hybrid, params, ball)
	_separate_players()
	_threat_known = false
	_threat_ball = ball
	_threat_velocity = velocity
	_threat_touch = last_touch
	_threat_style = touch_style
	_save_candidate = -1
	_advance_ball(true)
	if _save_candidate >= 0 and phase == Phase.LIVE:
		if goal_ahead(60) < 0 or _ahead_defender != _save_candidate:
			if _tell(1 << _save_candidate, TOUCH_SAVE):
				contact.emit(&"save", _save_candidate)
	_follow_contest()
	_check_stuck()
	if ball.y >= FLOOR - BALL - 0.5:
		spin = velocity.x / BALL
	_tick_clock()


## One tick of the ball: gravity, then substeps of travel, touches and the frame. Projections leave the players out.
func _advance_ball(with_players: bool) -> void:
	_impact = Impact.NONE
	_off_wall = false
	_ball_strikes = 0
	_struck_side = 0.0
	_jam_free = 0 if _contacts & 3 else _jam_free + 1
	if _jam_free > JAM_FREE_TICKS:
		_end_jam()
	for i in players.size():
		_apart_ticks[i] = 0 if _contacts & 1 << i else _apart_ticks[i] + 1
		if _apart_ticks[i] > TOUCH_APART:
			_told[i] = 0
	_contacts = 0
	velocity.y += params.ball_gravity * DT
	velocity = velocity.limit_length(params.max_ball_speed)
	# Sample the travel in increments smaller than half the ball radius, even on a Super.
	var slices := maxi(1, ceili(params.max_ball_speed * DT / (BALL * 0.45)))
	var slice_dt := DT / slices
	for substep in slices:
		var from := ball
		velocity *= 1.0 - params.air_drag * slice_dt
		ball = snap_position(ball + velocity * slice_dt)
		if with_players:
			_touch_players()
		velocity = velocity.limit_length(params.max_ball_speed)
		_touch_ground_and_frame(from, slice_dt)
		ball = snap_position(ball)
		velocity = (velocity / SUBPIXEL).round() * SUBPIXEL
		if phase == Phase.GOAL:
			break


## The match ends with the clock, wherever the ball is. A goal on the last tick is already in the score.
func _tick_clock() -> void:
	ticks_left = maxi(ticks_left - 1, 0)
	if ticks_left == 0:
		phase = Phase.FINISHED


## Ticks until the ball, flying free of the players, would cross a goal line under the bar; -1 if it does not within
## `ticks`. Records whose goal that is (_ahead_defender). Uses this match's own ball physics on a copy.
func goal_ahead(ticks: int) -> int:
	if phase != Phase.LIVE:
		_ahead_defender = -1
		return -1
	return _goal_ahead(ticks, ball, velocity, last_touch, touch_style)


func _goal_ahead(ticks: int, from: Vector2, speed: Vector2, touched_by: int, style: StringName) -> int:
	_ahead_defender = -1
	var trial := FootballMatch.new(VariantMode.HYBRID if hybrid else VariantMode.CLASSIC, scenario, mirrored, false,
			params)
	trial.projections = false
	trial.ball = from
	trial.velocity = speed
	trial.last_touch = touched_by
	trial.touch_style = style
	for t in ticks:
		trial._advance_ball(false)
		if trial.phase == Phase.GOAL:
			# A goal at the left line is seat 0's goal.
			_ahead_defender = 1 - trial.scorer
			return t
	return -1


## The seat whose goal the ball was flying into when this tick began (-1: none).
func _threatened_seat() -> int:
	if not _threat_known:
		_threat_known = true
		_threat_seat = -1
		if projections and _threat_velocity.length() >= 120.0 \
				and _goal_ahead(60, _threat_ball, _threat_velocity, _threat_touch, _threat_style) >= 0:
			_threat_seat = _ahead_defender
	return _threat_seat


## A ball wedged between players, or between a player and the frame, or lying up on someone's head or the bar, that
## stays within a few pixels (still, or rattling back and forth) for `stuck_ticks` is dropped back into play: it pops
## up and out to one side.
func _check_stuck() -> void:
	var wedged := _contacts != 0 and (_contacts not in [1, 2, 4] or ball.y < FLOOR - BALL - 2.0)
	var free_on_grass := _contacts == 0 and ball.y >= FLOOR - BALL - 2.0
	if phase != Phase.LIVE or free_on_grass or (_stuck_ticks > 0 and ball.distance_to(_stuck_anchor) > STILL_DISTANCE):
		_stuck_ticks = 0
	if _stuck_ticks == 0:
		if phase != Phase.LIVE or not wedged:
			return
		_stuck_anchor = ball
	_stuck_ticks += 1
	if _stuck_ticks >= params.stuck_ticks and not (_contest_x != -INF and _kick_pending()):
		_stuck_ticks = 0
		if _contest_x != -INF:
			# Held between the two of them: it would drop back into the same place.
			_clash_kicks(&"drop_ball")
			return
		var side := _escape_side() if _contacts & 3 == 3 else (1.0 if ball.x < WIDTH * 0.5 else -1.0)
		velocity = Vector2(side * SQUEEZE_SIDE, -260.0)
		last_touch = -1
		contact.emit(&"drop_ball", -1)


func _separate_players() -> void:
	var a := players[0]
	var b := players[1]
	var offset := b.head() - a.head()
	var distance := offset.length()
	var touching := distance < 2.0 * HEAD
	if touching:
		if not _heads_touching:
			contact.emit(&"clash", -1)
		var upper := a if offset.y > 0 else b
		var lower := b if upper == a else a
		if absf(offset.y) > 1.5 * HEAD and absf(offset.x) < HEAD and upper.velocity.y > 0 and not upper.stomped:
			# Coming down on the other's head: bounce off it (Hybrid: once) instead of being shoved aside.
			upper.stomped = hybrid
			var rise := sqrt(maxf(0, 4.0 * HEAD * HEAD - offset.x * offset.x))
			upper.feet.y = lower.head().y - rise + (upper.feet.y - upper.head().y)
			upper.velocity.y = -params.jump_speed * 0.2
			upper.feet = snap_position(upper.feet)
			contact.emit(&"stomp", players.find(upper))
		else:
			# Push apart sideways (a few pixels a tick) while letting a jumping athlete clear the other.
			var separation := sqrt(maxf(0, 4.0 * HEAD * HEAD - offset.y * offset.y))
			var push := minf((separation - absf(offset.x)) * 0.5, CLASH_PUSH)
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
	var super_kicks := Vector2.ZERO
	var kick_sides := 1.0
	# Bits of the players who meet the ball with the boot or the side of the body.
	var beside := 0
	var strikes := 0
	var supers := 0
	var super_seat := -1
	var touches := 0
	# Bits of the players who met the ball hard enough to be heard.
	var audible := 0
	var seat := -1
	var kind: StringName = &"head"
	var style: StringName = &""
	var normals: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	var crowns := 0
	var headed := false
	var header_cap := params.header_max_speed
	for i in players.size():
		var p := players[i]
		var reach := _in_bicycle_reach(p) if p.move == &"bicycle" else _in_kick_reach(p)
		# A kick pressed just before the ball reaches the head beats the header: the boot gets there first.
		var early := hybrid and p.winding_up() and reach and ball.distance_squared_to(p.head()) < (HEAD + BALL) ** 2
		if (p.can_strike() or early) and reach:
			p.hit = true
			var kick := _kick_velocity(p)
			if style.is_empty() or p.charged:
				style = _kick_style(p, kick)
			if p.charged:
				super_kicks += kick
				supers += 1
				super_seat = i
			kicks += kick
			kick_sides *= signf(kick.x)
			strikes += 1
			touches += 1
			seat = i
			_contacts |= 1 << i
			beside |= 1 << i
			continue
		var center := p.head()
		var radius := HEAD
		var surface: StringName = &"head"
		if ball.distance_squared_to(center) >= (HEAD + BALL) ** 2:
			# Capsule for the torso and standing leg. A passive touch never fires a kick.
			center = Vector2(p.feet.x, clampf(ball.y, p.feet.y - 42, p.feet.y - 10))
			radius = BODY
			surface = &"body"
		var delta := ball - center
		var depth := radius + BALL - delta.length()
		if depth <= 0:
			continue
		var normal := delta.normalized() if not delta.is_zero_approx() else Vector2.UP
		if surface == &"body" and delta.y > 0.0:
			# Under the feet (or trodden on): squeeze out sideways, never down into the grass.
			normal = Vector2(signf(delta.x) if absf(delta.x) > 0.5 else float(p.side), 0)
			depth = radius + BALL - absf(delta.x)
		normals[i] = normal
		_contacts |= 1 << i
		if absf(normal.y) < 0.5:
			beside |= 1 << i
		correction += normal * depth
		if surface == &"head" and normal.y < -0.5:
			crowns += 1
		var mover := p.velocity
		if hybrid and surface == &"head":
			# A jump puts only part of its speed into a header.
			mover.y *= params.header_jump_share
		var along := (velocity - mover).dot(normal)
		if along < 0:
			var rebound := 1.42
			if hybrid:
				rebound = params.head_rebound if surface == &"head" else 1.62
			if surface == &"body" and ball.y >= FLOOR - BALL - 1.0:
				rebound = params.dribble_rebound
			elif surface == &"body" and _can_trap(p, normal, along):
				# Chest or thigh control: the ball dies against the body and drops at the feet.
				rebound = params.trap_rebound
				p.show_move(&"trap_chest" if ball.y < p.feet.y - 30.0 else &"trap_thigh")
			elif surface == &"head":
				p.show_move(&"header")
			impulses += normal * (-along * rebound)
			if hybrid:
				impulses += (p.velocity - normal * p.velocity.dot(normal)) * 0.16
			if surface == &"head" and normal.y < -0.95 and absf(velocity.x - p.velocity.x) < 12.0:
				# A ball resting on the crown would balance forever; it rolls off toward the goal that player attacks.
				impulses.x += p.side * params.head_slide
			touches += 1
			seat = i
			kind = surface
			headed = headed or surface == &"head"
			if surface == &"head":
				header_cap = minf(header_cap, params.header_max_speed * p.freshness(params))
			if -along > 22:
				audible |= 1 << i
	if beside != 0:
		_watch_jam(beside, strikes > 0)
	if supers != 1 and (strikes == 2 and kick_sides < 0 or strikes == 1 and kick_sides * _struck_side < 0):
		_ball_strikes += strikes
		_clash_kicks()
		return
	if (strikes == 0 and touches > 0 and _jam_kicked and _jam_turns >= JAM_TURNS and velocity.y > -params.squeeze_pop * 0.5
			and not _kick_pending()):
		# Kicked into the other player's body with no room to go: it would rattle from one to the other.
		_clash_kicks()
		return
	var pinched := strikes == 0 and _pinched(normals)
	if pinched:
		_pinches += 1
	if _deadlocked() and strikes == 0 and not _kick_pending():
		# Again and again in the same place: up and over, away from both.
		_clash_kicks()
		return
	if pinched:
		# Pinched between two players pushing from opposite sides: they bounce off each other and the ball squirts
		# straight up between their heads.
		for i in players.size():
			var away := signf(players[i].feet.x - ball.x)
			if away == 0.0:
				away = -float(players[i].side)
			players[i].feet.x = clampf(players[i].feet.x + away * SQUEEZE_KNOCK, 38, WIDTH - 38)
			players[i].feet = snap_position(players[i].feet)
			players[i].velocity.x = away * params.run_speed * 0.5
		ball.y += minf(correction.y, 0.0) - 1.0
		velocity = Vector2(0, -params.squeeze_pop)
		last_touch = -1
		touch_style = &""
		_record_impact(Impact.PLAYER, ball)
		contact.emit(&"scramble", -1)
		return
	if crowns == 2 and strikes == 0 and velocity.length() < 30.0:
		# Lying still across both heads: it hops off over one of them.
		correction.x = 0.0
		impulses = Vector2(_escape_side() * SQUEEZE_SIDE, -140.0) - velocity
	ball += correction
	if strikes > 0:
		_kick_origin = ball
		_ball_strikes += strikes
		_impact = Impact.NONE
		if touches > strikes or _ball_strikes > 1:
			_record_impact(Impact.PLAYER, ball)
		# A Super beats any plain kick in the same instant.
		velocity = super_kicks / supers if supers > 0 else kicks / strikes
		_kick_direction = velocity.normalized()
		spin = velocity.x / BALL
		_struck_side = signf(velocity.x) if supers == 0 else 0.0
		kind = &"kick"
		last_kick_style = style
	else:
		if not correction.is_zero_approx() or touches > 0:
			_record_impact(Impact.PLAYER, ball)
		velocity += impulses
		if touches > 0:
			velocity = velocity.limit_length(header_cap if hybrid and headed else params.touch_max_speed)
	if touches > 0:
		# A touch shared by both players is nobody's, unless it is one player's Super: that beat the other's touch.
		if supers == 1:
			seat = super_seat
		var credited := touches == 1 or supers == 1
		_watch_deflection(seat if credited and strikes == 0 else -1)
		last_touch = seat if credited else -1
		touch_style = (style if strikes > 0 else kind) if credited else &""
		if credited and seat == _threatened_seat():
			_save_candidate = seat
		if strikes > 0:
			_told.fill(0)
			contact.emit(kind, last_touch)
		elif audible != 0:
			contact.emit(kind, last_touch)
			if _tell(audible, TOUCH_HEAD if kind == &"head" else TOUCH_BODY):
				touched.emit(kind, last_touch)


## `seat` (-1: a kick, or a touch of both) is about to be the last to touch the ball. A header or body touch on a shot that
## was going into that player's own goal leaves the goal to the shooter; any other touch ends that.
func _watch_deflection(seat: int) -> void:
	if seat < 0 or _threatened_seat() != seat:
		_deflected_seat = -1
	elif last_touch == 1 - seat:
		_deflected_seat = seat
		_deflected_style = touch_style
	elif last_touch < 0:
		_deflected_seat = -1


## Credits the players in `seats` (bits) with `what`; false if all of them already have it since the ball came to them.
func _tell(seats: int, what: int) -> bool:
	var fresh := false
	for i in players.size():
		if seats & 1 << i and not _told[i] & what:
			_told[i] |= what
			fresh = true
	return fresh


## Follows a ball that goes from one player to the other: those in `seats` (bits) met it with the boot or the side of
## the body.
func _watch_jam(seats: int, kicked: bool) -> void:
	if _jam_seats == 0 or absf(ball.x - _jam_x) > JAM_DISTANCE:
		_end_jam()
		_jam_x = ball.x
	elif seats == 3 or seats & _jam_seats == 0:
		_jam_turns += 1
	_jam_seats = seats
	_jam_kicked = _jam_kicked or kicked


func _end_jam() -> void:
	_jam_seats = 0
	_jam_turns = 0
	_jam_kicked = false


## Both are at a ball that has not got away to one side for too long: time to break it up.
func _deadlocked() -> bool:
	return _contest_x != -INF and _contacts & 3 != 0 and (_pinches > 1 or _contest_ticks >= DEADLOCK_TICKS)


## Once a tick: a contest begins when both players are at the ball, and goes on until one of them leaves it (one who still
## presses against the other beside it has not) or the ball gets away from where it began.
func _follow_contest() -> void:
	var both := true
	for i in players.size():
		both = both and (_contacts & 1 << i != 0 or _apart_ticks[i] <= CONTEST_APART)
	var pressing := _heads_touching and absf(ball.x - (players[0].feet.x + players[1].feet.x) * 0.5) <= DEADLOCK_DISTANCE
	if not hybrid or not both and (_contest_x == -INF or not pressing):
		_end_deadlock()
	elif _contest_x == -INF:
		_contest_x = ball.x
	else:
		_contest_ticks += 1
		if absf(ball.x - _contest_x) > DEADLOCK_DISTANCE:
			_end_deadlock()


func _end_deadlock() -> void:
	_contest_x = -INF
	_contest_ticks = 0
	_pinches = 0


## Whether both players push the ball sideways from opposite sides and it is not already on its way up and out.
func _pinched(pushes: Array[Vector2]) -> bool:
	return (pushes[0].x * pushes[1].x < 0 and absf(pushes[0].y) < 0.5 and absf(pushes[1].y) < 0.5
			and velocity.y > -params.squeeze_pop * 0.5)


## Two kicks meet the ball head on, or one jams it against the other player, and neither wins: both players are thrown
## back and the ball goes up and over, toward the half with more room. On the halfway line the clock picks the first side
## and each clash there takes the other. `shown` is what the view is told it was.
func _clash_kicks(shown: StringName = &"scramble") -> void:
	var apart := signf(players[1].feet.x - players[0].feet.x)
	if apart == 0.0:
		apart = 1.0
	for i in players.size():
		var p := players[i]
		p.velocity = Vector2((apart if i == 1 else -apart) * KICK_CLASH_KNOCK, maxf(p.velocity.y, 0.0))
		p.throw_back(KICK_CLASH_RECOVERY)
	var side := signf(WIDTH * 0.5 - ball.x)
	if side == 0.0:
		side = -_clash_side if _clash_side != 0.0 else (1.0 if ticks_left % 2 == 0 else -1.0)
		_clash_side = side
	velocity = Vector2(side * KICK_CLASH_BALL.x, KICK_CLASH_BALL.y)
	spin = velocity.x / BALL
	last_touch = -1
	touch_style = &""
	_end_jam()
	_end_deadlock()
	_record_impact(Impact.PLAYER, ball)
	contact.emit(shown, -1)


## A kick or a Super under way that may still meet the ball: throwing the players apart would cut it short.
func _kick_pending() -> bool:
	return players[0].kick_pending() or players[1].kick_pending()


## Which way a ball trapped between the two players gets out: away from the middle between them, toward the lower
## head when one player is up in the air, else toward the far half of the pitch.
func _escape_side() -> float:
	var side := signf(ball.x - (players[0].feet.x + players[1].feet.x) * 0.5)
	if side == 0.0 and not is_equal_approx(players[0].feet.y, players[1].feet.y):
		var lower := players[0] if players[0].feet.y > players[1].feet.y else players[1]
		side = signf(lower.feet.x - ball.x)
	if side == 0.0:
		side = 1.0 if ball.x <= WIDTH * 0.5 else -1.0
	return side


## An overhead kick sends the ball back over the kicker's head toward the goal it attacks: flatter the higher it is
## met (Classic: always flat).
func _bicycle_velocity(player: FootballPlayer) -> Vector2:
	var above := clampf(player.head().y - ball.y, 0.0, params.bicycle_reach)
	var angle := 0.0 if not hybrid else deg_to_rad(lerpf(25.0, -15.0, above / params.bicycle_reach))
	var direction := Vector2(player.side * cos(angle), -sin(angle))
	var speed := params.kick_speed * params.bicycle_power * (1.0 + params.kick_flat_bonus * absf(direction.x))
	speed *= 1.55 if player.charged else 1.0
	return direction * speed


## How a kick will read: a Super, a shot driven down, a volley of a ball in the air, a chip off the grass, or a drive.
func _kick_style(player: FootballPlayer, kick: Vector2) -> StringName:
	if player.charged:
		return &"super"
	if player.move == &"bicycle":
		return &"bicycle"
	var rise := rad_to_deg(atan2(-kick.y, absf(kick.x)))
	if rise < -2.0:
		return &"down"
	var grounded := ball.y >= FLOOR - BALL - 4.0
	if not grounded:
		return &"volley"
	return &"chip" if rise > 42.0 else &"drive"


## A grounded player who is not kicking cushions a slow ball meeting its torso or thigh from the front.
func _can_trap(player: FootballPlayer, normal: Vector2, along: float) -> bool:
	return (player.feet.y >= FLOOR and player.swing == 0 and -along < params.trap_speed and absf(normal.y) < 0.7
			and (ball.x - player.feet.x) * player.side > 0)


## In an overhead kick the swing reaches a ball above the head.
func _in_bicycle_reach(player: FootballPlayer) -> bool:
	return ball.y < player.head().y and ball.distance_to(player.head()) <= params.bicycle_reach


## A ball beside the body can be volleyed up to head height; one on top of the head is a header.
func _in_kick_reach(player: FootballPlayer) -> bool:
	return (ball.distance_to(player.hip()) <= params.kick_reach
			and ball.y >= player.head().y - HEAD
			and (ball.x - player.feet.x) * player.facing >= -12.0)


func _kick_velocity(player: FootballPlayer) -> Vector2:
	if player.move == &"bicycle":
		return _bicycle_velocity(player)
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
		var ahead := (ball.x - player.feet.x) * player.facing
		if can_drive_down:
			angle = maxf(-atan2(under.y, maxf(absf(under.x), 1.0)), deg_to_rad(-30))
		elif ball.y >= FLOOR - BALL - 4 and ahead > BODY + BALL + params.chip_reach:
			# A ball on the grass met with the laces, clear of the toe: a low drive.
			angle = deg_to_rad(params.ground_drive_angle)
		else:
			var aim := line.normalized() if not line.is_zero_approx() else Vector2.UP
			angle = clampf(atan2(params.kick_upward_bias - aim.y, absf(aim.x)), deg_to_rad(8), deg_to_rad(68))
	var direction := Vector2(player.facing * cos(angle), -sin(angle))
	var speed := params.kick_speed * (1.0 + params.kick_flat_bonus * absf(direction.x))
	speed *= 1.55 if player.charged else 1.0
	var impulse := direction * speed
	if hybrid:
		impulse += (player.velocity * 0.15).limit_length(speed * 0.15)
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
		if velocity.y >= BOUNCE_SPEED:
			velocity.y *= -params.ground_rebound
			velocity.x *= params.grass_grip
			contact.emit(&"bounce", -1)
		else:
			velocity.y = minf(velocity.y, 0)
			velocity.x = move_toward(velocity.x, 0, params.rolling_drag * slice_dt)
	if ball.y < CEILING + BALL:
		ball.y = CEILING + BALL
		_contacts |= 4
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
		_contacts |= 4
		_record_impact(Impact.FRAME, ball)
		if velocity.dot(normal) < 0:
			var impact := -velocity.dot(normal)
			velocity -= normal * velocity.dot(normal) * (1 + params.rebound)
			if impact > 25:
				contact.emit(&"bar", -1)
		if normal.y < -0.8 and velocity.length() < BAR_ROLL:
			velocity.x = side * BAR_ROLL
	# The whole ball past the line under the bar is a goal, however it got there: flying, or pushed in by a body while it
	# was on its way out.
	var goal_threshold := line - side * BALL
	var under_bar := BAR_Y + BALL + 3.0
	if (ball.x - goal_threshold) * side <= 0 and ball.y >= under_bar - 0.01:
		var crossing := ball
		if (from.x - goal_threshold) * side > 0:
			crossing = from.lerp(ball, (goal_threshold - from.x) / (ball.x - from.x))
			crossing.y = clampf(crossing.y, under_bar, FLOOR - BALL)
		_score_goal(left, crossing)
		return
	if ball.x < BALL or ball.x > WIDTH - BALL:
		ball.x = clampf(ball.x, BALL, WIDTH - BALL)
		_contacts |= 4
		_record_impact(Impact.FRAME, ball)
		_off_wall = _off_wall or ball.y < BAR_Y
		var overhead := hybrid and touch_style == &"bicycle" and last_touch == (1 if left else 0) and ball.y < BAR_Y
		velocity.x = side * absf(velocity.x) * (params.bicycle_wall_rebound if overhead else params.rebound)


func _score_goal(left: bool, crossing: Vector2) -> void:
	ball = crossing
	_record_impact(Impact.GOAL, ball)
	scorer = 1 if left else 0
	score[scorer] += 1
	var deflected := last_touch == 1 - scorer and _deflected_seat == last_touch
	own_goal = last_touch == 1 - scorer and not deflected
	goal_style = _deflected_style if deflected else (touch_style if last_touch == scorer else &"")
	phase = Phase.GOAL
	goal_ticks = 42
	contact.emit(&"goal", scorer)


static func snap_position(point: Vector2) -> Vector2:
	var pitch_center := Vector2(WIDTH * 0.5, 0)
	return ((point - pitch_center) / SUBPIXEL).round() * SUBPIXEL + pitch_center


## Simulate one fresh kick while both players keep their current movement input. The player's guide stops at the
## first impact or after 96 px. The AI passes `through` to follow the shot past grass and frame bounces, up to
## `max_distance`, and see whether it ends in a goal or against a body.
func preview_kick(seat: int, left_keys: int, right_keys: int, through: bool = false,
		max_distance: float = 96.0, max_ticks: int = 18) -> KickPreview:
	if phase != Phase.LIVE or seat < 0 or seat >= players.size():
		return null
	var player := players[seat]
	var keys := left_keys if seat == 0 else right_keys
	if player.swing > 1 or player.stun > 1 or (keys | player.previous) & FootballPlayer.Action.KICK:
		return null
	# A normal kick reaches contact in at most seven ticks, including its wind-up.
	if player.feet.distance_squared_to(ball) > 140.0 ** 2:
		return null

	var trial := FootballMatch.new(VariantMode.HYBRID if hybrid else VariantMode.CLASSIC,
			scenario, mirrored, false, params)
	trial.projections = false
	trial.ball = ball
	trial.velocity = velocity
	trial.ticks_left = ticks_left
	trial.last_touch = last_touch
	trial.touch_style = touch_style
	trial._heads_touching = _heads_touching
	trial._jam_x = _jam_x
	trial._jam_seats = _jam_seats
	trial._jam_turns = _jam_turns
	trial._jam_free = _jam_free
	trial._jam_kicked = _jam_kicked
	trial._contest_x = _contest_x
	trial._contest_ticks = _contest_ticks
	trial._pinches = _pinches
	trial._apart_ticks = _apart_ticks.duplicate()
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
		return trial._trace_kick(left, right, through, max_distance, max_ticks)
	return null


func _trace_kick(left_keys: int, right_keys: int, through: bool, max_distance: float,
		max_ticks: int) -> KickPreview:
	var guide := KickPreview.new()
	guide.origin = _kick_origin
	guide.direction = _kick_direction
	var previous_point := guide.origin
	var traveled := 0.0
	# Tick zero contains any remaining substeps after the kick.
	for tick in max_ticks:
		if tick > 0:
			step(left_keys, right_keys)
		var impact := _impact
		var point := ball if impact == Impact.NONE else _impact_at
		if tick > 0 and _ball_strikes > 0:
			impact = Impact.PLAYER
			point = _kick_origin
		var segment := previous_point.distance_to(point)
		traveled += segment
		if traveled > max_distance:
			guide.points.append(point.move_toward(previous_point, traveled - max_distance))
			break
		guide.off_wall = guide.off_wall or _off_wall
		if impact != Impact.NONE and not (through and impact in [Impact.GRASS, Impact.FRAME]):
			guide.impact = impact
			guide.end = point
			break
		if tick == max_ticks - 1 or (tick > 0 and tick % 3 == 0):
			guide.points.append(point)
		if phase != Phase.LIVE:
			break
		previous_point = point
	return guide
