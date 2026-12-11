class_name PingpongAI
extends RefCounted
## The computer at the table-tennis table (PD-104). It plays a seat through the same input a player gives
## (PingpongInput): each tick it says where its paddle is. When the other seat strikes, it flies the ball ahead on a
## copy of the simulation to where it will be after its bounce, judges where its paddle covers it there with its
## level's error (once a ball: more for a fast or spinning ball, one far from its paddle, and a long rally), waits
## its reaction time, takes its paddle behind that place and swings through it, with the swing that lands the ball
## nearest the spot it picked on the far half. A ball it sees going out or into the net it leaves alone. Its random numbers come from a seed,
## so the same match and seed give the same play.

const DT := PingpongSim.DT
## Swings it weighs for a stroke.
const SWING_CHOICES := 6
## Ticks it looks ahead.
const LOOK_AHEAD := 240

var seat: int
var params: PingpongParams
var level: PingpongAIParams
## Its paddle in its own frame: (x, depth from the net).
var hand := Vector2.ZERO
## What it decided for the ball in flight (tests read them).
var will_swing: bool = false
var hit_tick: int = 0
var hit_spot := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _scratch: PingpongSim
## The stroke count its plan was made at (-1: none).
var _planned: int = -1
var _moves_at: int = 0
## Its swing in its own frame: (sideways, forward) m/s.
var _swing := Vector2.ZERO
var _serve_at: int = -1
var _serve_x: float = 0.0


func _init(ai_seat: int, match_params: PingpongParams, ai_level: PingpongAIParams, ai_seed: int) -> void:
	seat = ai_seat
	params = match_params
	level = ai_level
	# Hashed: seeds that are near each other otherwise open on similar numbers.
	_rng.seed = hash(ai_seed)
	_scratch = PingpongSim.new(params)
	hand = _home()


## Its input for the tick about to be played.
func input(game: PingpongMatch) -> int:
	var want := _home()
	var swinging := false
	match game.phase:
		PingpongMatch.Phase.SERVE:
			_planned = -1
			if game.server == seat:
				if _serve_at < 0:
					_serve_at = game.tick + _rng.randi_range(level.serve_wait_min, level.serve_wait_max)
					_serve_x = _rng.randf_range(-params.serve_reach_x, params.serve_reach_x) * 0.8
					var aim_x := _rng.randf_range(-level.target_side, level.target_side)
					var speed := _rng.randf_range(level.swing_min, lerpf(level.swing_min, level.swing_max, 0.5))
					_swing = Vector2(_scratch.across_for(seat, game.serve_spot(), (aim_x - _serve_x) * 0.9, speed), speed)
				if game.tick < _serve_at:
					want = Vector2(_serve_x, params.cover_point(seat, game.serve_spot()).y + level.backswing)
				else:
					swinging = true
					want = hand + Vector2(_swing.x, -_swing.y) * DT
			else:
				_serve_at = -1
		PingpongMatch.Phase.RALLY:
			_serve_at = -1
			if game.sim.hitter != seat:
				if _planned != game.rules.strokes:
					_planned = game.rules.strokes
					_plan(game)
				if will_swing and game.tick >= _moves_at:
					var left := hit_tick - game.tick
					# Far enough back for the paddle to be at the swing's speed when it reaches the ball (its speed
					# is measured over the last inputs).
					var run := maxf(level.backswing, _swing.length() * DT * (params.speed_window + 2))
					var ready := hit_spot + Vector2(-_swing.x, _swing.y).normalized() * run
					var swing_ticks := run / (_swing.length() * DT)
					if left > swing_ticks:
						want = ready
					else:
						swinging = true
						want = hit_spot + Vector2(-_swing.x, _swing.y) * (DT * left)
		_:
			_serve_at = -1
	if swinging:
		hand = want
	else:
		hand = hand.move_toward(want, level.move_speed * DT)
	hand = Vector2(clampf(hand.x, -params.reach_x, params.reach_x), clampf(hand.y, params.near_depth, params.far_depth))
	return PingpongInput.pack(hand.x, hand.y)


## Where it waits: behind the middle of its end of the table.
func _home() -> Vector2:
	return Vector2(0.0, params.half_length() + 0.15)


## Flies the ball ahead and decides whether, where, when and how to strike it.
func _plan(game: PingpongMatch) -> void:
	will_swing = false
	_moves_at = game.tick + level.reaction_ticks
	_scratch.restore(game.sim.snapshot())
	var turn := 1.0 if seat == 0 else -1.0
	var coming := Vector2(_scratch.velocity.x, _scratch.velocity.z).length()
	var bounced := false
	var own_bounce := game.rules.own_bounced
	var found := false
	for ahead in range(1, LOOK_AHEAD + 1):
		_scratch.step([])
		var ended := false
		for at in range(0, _scratch.events.size(), PingpongSim.EVENT_SIZE):
			var kind := _scratch.events[at]
			if kind == PingpongSim.Event.TABLE and _scratch.events[at + 1] == seat and not bounced:
				bounced = true
			elif kind == PingpongSim.Event.TABLE and not bounced and not own_bounce and game.rules.serving and params.serve_own_bounce:
				# A serve's bounce on the server's half.
				own_bounce = true
			elif kind != PingpongSim.Event.NET:
				ended = true
		var depth := _scratch.position.z * turn
		if bounced and (ended or _scratch.velocity.y <= 0.0 or depth > params.far_depth - 0.2):
			hit_tick = game.tick + ahead
			found = true
			break
		if ended or _scratch.gone:
			break
	if not found:
		return
	will_swing = true
	var ball := _scratch.position
	# Where its paddle covers that ball as it sees it, judged with its level's error: more for a fast ball, for a
	# spinning one, for one far from where its paddle is, and as the rally goes on.
	var cover := params.cover_point(seat, ball)
	var error := level.aim_error + level.error_per_speed * coming \
			+ level.error_per_spin * game.sim.spin.length() * params.ball_radius \
			+ level.error_per_reach * absf(cover.x - hand.x) + level.error_per_stroke * game.rules.strokes
	hit_spot = Vector2(cover.x + _rng.randfn(0.0, error), cover.y)
	_swing = _choose_swing(ball, _scratch.velocity, _scratch.spin)


## The swing (sideways, forward) that lands a ball struck at `ball` nearest a spot picked on the far half: each of
## a few forward speeds with the lean that turns the ball toward the spot, flown ahead with its spin.
func _choose_swing(ball: Vector3, incoming: Vector3, turning: Vector3) -> Vector2:
	var forward := PingpongParams.forward(seat)
	var right := PingpongParams.right(seat)
	var turn := 1.0 if seat == 0 else -1.0
	var target := Vector2(_rng.randf_range(-level.target_side, level.target_side), _rng.randf_range(level.target_near, level.target_far))
	var best := Vector2(0.0, level.swing_min)
	var best_miss := INF
	for choice in SWING_CHOICES:
		var speed := lerpf(level.swing_min, level.swing_max, float(choice) / (SWING_CHOICES - 1))
		# A swing seen going straight up the table, then the lean that turns its ball toward the spot.
		var straight := _scratch.stroke(seat, ball, incoming, turning, forward * speed + right * _scratch.across_for(seat, ball, 0.0, speed))[0]
		var time := (target.y + ball.z * turn) / maxf(absf(straight.z), 0.1)
		var need := (target.x - ball.x * turn) / maxf(time, 0.05) - straight.dot(right)
		var lean := clampf(need / maxf(absf(straight.z) * params.stroke_aim, 0.05), -params.aim_limit, params.aim_limit)
		var swing := Vector2(_scratch.across_for(seat, ball, lean * maxf(speed, params.aim_floor), speed), speed)
		var out := _scratch.stroke(seat, ball, incoming, turning, forward * swing.y + right * swing.x)
		var lands := _scratch.landing(ball, out[0], out[1])
		var miss := Vector2(lands.x * turn, -lands.y * turn).distance_to(target)
		if miss < best_miss:
			best_miss = miss
			best = swing
	return best
