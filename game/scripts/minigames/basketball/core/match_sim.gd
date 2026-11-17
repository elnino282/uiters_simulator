class_name MatchSim
extends RefCounted
## The versus match (G8, PD-045): a deterministic 60 Hz simulation without nodes. step() takes one Intent per seat
## and advances one tick; the same seed and the same Intents always give the same match, on any machine, so the
## server can run it (G9) and tests can replay it. Every timer is a tick count and the only randomness is `rng`.
## Team 0 (seats 0 … team_size − 1) attacks the hoop at +x, team 1 the hoop at −x.
##
## Athletes: run (slower with the ball), dash, jump shot with a timing ring (hold THROW through the jump, release near
## the top: ShotModel), pump fake (a very short press), dunk (THROW while dashing near the hoop), steal (a lunge that
## takes the ball from a holder in reach in front, or leaves the stealer standing), block (a jump whose hand meets a
## fresh shot, or the ball of a shooter or dunker still holding it) and pass (to the nearest teammate).
## The ball: held, or flying in a BallSim (the same physics as Ném bóng), always in the frame of one hoop
## (CourtFrame); a shot that falls through the rim scores, a missed shot, a pass and a popped ball can be caught.
## The view reads the public fields and listens to `event`; it never changes anything.

## Something the view and the HUD show: &"shot" (seat, quality %), &"score" (team, points), &"dunk" (seat, 0),
## &"block" (blocker, victim), &"steal" (stealer, victim), &"fake" (seat, 0), &"pass" (from, to), &"pickup" (seat, 0),
## &"alleyoop" (passer, dunker), &"live" (team with the ball, 0), &"over" (winner, 0).
signal event(tick: int, kind: StringName, a: int, b: int)

enum BallMode { HELD, SHOT, PASS, LOOSE }

const STEP := BallSim.STEP
## Ticks of positions kept for the AI's reaction delay and for lag compensation (G9).
const HISTORY := 32
## Athletes may step this far outside the lines; the ball bounces back from there.
const APRON := 10.0
## The ball in a dribbler's hand, above the feet.
const CARRY_HEIGHT := 14.0
## A dunker lands the ball this far in front of the rim.
const DUNK_REACH := 10.0
## `lock_seat` when nobody may catch the ball for a moment (it was just blocked).
const EVERYONE := -2

var params: MatchParams
var team_size: int
var tick: int = 0
var athletes: Array[AthleteState] = []
var ball: BallSim
var ball_mode: BallMode = BallMode.HELD
## The seat that holds the ball, or -1.
var holder: int = -1
## The seat the ball last left (the shooter, the passer, the one it was taken from), or -1.
var shooter: int = -1
## The hoop whose frame the BallSim is in now (+1 or −1).
var frame_side: int = 1
## What the shot in the air is worth.
var shot_points: int = 0
## Ticks since the ball left a hand.
var ball_age: int = 0
## A seat that may not catch the ball for a moment (the passer), or EVERYONE after a block, and for how long.
var lock_seat: int = -1
var lock_ticks: int = 0
var inbound_left: int = 0
var rules: MatchRules
var rng := RandomNumberGenerator.new()
## The last HISTORY ticks: per athlete x, y, z, action; then ball x, y, z, holder, mode.
var _history: Array[PackedFloat32Array] = []


func _init(match_params: MatchParams, players_per_team: int, rng_seed: int) -> void:
	params = match_params
	team_size = players_per_team
	rng.seed = rng_seed
	rules = MatchRules.new(params)
	ball = BallSim.new(params.ball)
	for seat in team_size * 2:
		var athlete := AthleteState.new()
		athlete.seat = seat
		athlete.team = 0 if seat < team_size else 1
		athletes.append(athlete)
	rules.possession = rng.randi() % 2
	_setup_inbound(-1)
	_push_history()


func team_of(seat: int) -> int:
	return athletes[seat].team


## Where the ball is on the court now.
func ball_world() -> Vector3:
	if ball_mode == BallMode.HELD and holder >= 0:
		return hand_of(athletes[holder])
	return CourtFrame.to_world(ball.position, frame_side, params.hoop_x)


## Where an athlete carries the ball: low while dribbling, overhead in a shot or a dunk.
func hand_of(athlete: AthleteState) -> Vector3:
	var raised := athlete.action in [AthleteState.Action.JUMP_SHOT, AthleteState.Action.DUNK, AthleteState.Action.FAKE]
	var height := params.release_height if raised else CARRY_HEIGHT
	return Vector3(athlete.pos.x + athlete.facing.x * 5.0, athlete.pos.y + athlete.facing.y * 3.0, athlete.z + height)


func attack_hoop(team: int) -> Vector2:
	return CourtFrame.hoop(MatchRules.attack_side(team), params.hoop_x)


## The distance from `athlete` to the nearest opponent.
func nearest_opponent_distance(athlete: AthleteState) -> float:
	var best := INF
	for other in athletes:
		if other.team != athlete.team:
			best = minf(best, other.pos.distance_to(athlete.pos))
	return best


## One tick. `intents` holds one Intent per seat (a missing or null one stands still).
func step(intents: Array[Intent]) -> void:
	if rules.is_over():
		return
	tick += 1
	if rules.phase == MatchRules.Phase.INBOUND:
		inbound_left -= 1
		for athlete in athletes:
			var intent := _intent_of(intents, athlete.seat)
			athlete.prev_buttons = intent.buttons
			athlete.last_seq = intent.seq
		if inbound_left <= 0:
			for athlete in athletes:
				athlete.action = AthleteState.Action.FREE
			rules.resume_play()
			event.emit(tick, &"live", rules.possession, 0)
		_push_history()
		return
	for athlete in athletes:
		_step_athlete(athlete, _intent_of(intents, athlete.seat))
	_separate()
	_step_ball()
	if not rules.is_over():
		rules.tick_clock()
		if rules.is_over():
			event.emit(tick, &"over", rules.winner, 0)
	_push_history()


## Free movement of one athlete for one tick: the part of the simulation a client may predict (G9).
static func step_movement(athlete: AthleteState, intent: Intent, match_params: MatchParams, with_ball: bool) -> void:
	var direction := intent.move.limit_length(1.0)
	athlete.vel = direction * (match_params.dribble_speed if with_ball else match_params.run_speed)
	athlete.pos += athlete.vel * STEP
	keep_inside(athlete, match_params)
	if not direction.is_zero_approx():
		athlete.facing = direction.normalized()


static func keep_inside(athlete: AthleteState, match_params: MatchParams) -> void:
	athlete.pos.x = clampf(athlete.pos.x, -match_params.half_length - APRON, match_params.half_length + APRON)
	athlete.pos.y = clampf(athlete.pos.y, -match_params.half_width - APRON, match_params.half_width + APRON)


## The court as it was at `at_tick` (clamped to what is kept): per athlete x, y, z, action; then ball x, y, z,
## holder, mode.
func history_at(at_tick: int) -> PackedFloat32Array:
	var index := clampi(_history.size() - 1 - (tick - at_tick), 0, _history.size() - 1)
	return _history[index]


## The whole match as bytes: restore() on any MatchSim with the same params and team size continues it exactly.
func snapshot() -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_u32(tick)
	buffer.put_u64(rng.seed)
	buffer.put_u64(rng.state)
	rules.write(buffer)
	for athlete in athletes:
		athlete.write(buffer)
	buffer.put_u8(ball_mode)
	buffer.put_8(holder)
	buffer.put_8(shooter)
	buffer.put_8(frame_side)
	buffer.put_u8(shot_points)
	buffer.put_u16(ball_age)
	buffer.put_8(lock_seat)
	buffer.put_u16(lock_ticks)
	buffer.put_u16(inbound_left)
	buffer.put_u8(ball.phase)
	for value: float in [ball.position.x, ball.position.y, ball.position.z, ball.velocity.x, ball.velocity.y,
			ball.velocity.z, ball.score_offset, ball.flight_time]:
		buffer.put_float(value)
	buffer.put_u8((1 if ball.touched_rim else 0) | (2 if ball.touched_board else 0))
	return buffer.data_array


func restore(bytes: PackedByteArray) -> void:
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = bytes
	tick = buffer.get_u32()
	rng.seed = buffer.get_u64()
	rng.state = buffer.get_u64()
	rules.read(buffer)
	for athlete in athletes:
		athlete.read(buffer)
	ball_mode = buffer.get_u8() as BallMode
	holder = buffer.get_8()
	shooter = buffer.get_8()
	frame_side = buffer.get_8()
	shot_points = buffer.get_u8()
	ball_age = buffer.get_u16()
	lock_seat = buffer.get_8()
	lock_ticks = buffer.get_u16()
	inbound_left = buffer.get_u16()
	ball.phase = buffer.get_u8() as BallSim.Phase
	ball.position = Vector3(buffer.get_float(), buffer.get_float(), buffer.get_float())
	ball.velocity = Vector3(buffer.get_float(), buffer.get_float(), buffer.get_float())
	ball.score_offset = buffer.get_float()
	ball.flight_time = buffer.get_float()
	var touched := buffer.get_u8()
	ball.touched_rim = touched & 1 != 0
	ball.touched_board = touched & 2 != 0


func _intent_of(intents: Array[Intent], seat: int) -> Intent:
	var intent: Intent = intents[seat] if seat < intents.size() else null
	return intent if intent != null else Intent.new()


func _step_athlete(athlete: AthleteState, intent: Intent) -> void:
	var pressed := intent.buttons & ~athlete.prev_buttons
	var released := athlete.prev_buttons & ~intent.buttons
	athlete.prev_buttons = intent.buttons
	athlete.last_seq = intent.seq
	athlete.view_tick = intent.view_tick
	athlete.steal_cd = maxi(athlete.steal_cd - 1, 0)
	athlete.dash_cd = maxi(athlete.dash_cd - 1, 0)
	athlete.block_cd = maxi(athlete.block_cd - 1, 0)
	var has_ball := holder == athlete.seat
	match athlete.action:
		AthleteState.Action.FREE:
			if athlete.z > 0.0 or athlete.vz > 0.0:
				_fall(athlete)  # coming down from a shot or a dunk: no control in the air
			else:
				_start_action(athlete, intent, pressed, has_ball)
				if athlete.action == AthleteState.Action.FREE:
					step_movement(athlete, intent, params, has_ball)
		AthleteState.Action.DASH:
			athlete.action_tick += 1
			athlete.pos += athlete.vel * STEP
			keep_inside(athlete, params)
			if has_ball and pressed & Intent.THROW != 0 and _can_dunk(athlete):
				_start_dunk(athlete)
			elif athlete.action_tick >= params.dash_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.JUMP_SHOT:
			athlete.action_tick += 1
			_fall(athlete)
			if not has_ball:
				athlete.action = AthleteState.Action.FREE  # the ball was blocked out of the hands
			elif released & Intent.THROW != 0 and athlete.action_tick < params.fake_ticks:
				athlete.action = AthleteState.Action.FAKE
				athlete.action_tick = 0
				athlete.z = 0.0
				athlete.vz = 0.0
				event.emit(tick, &"fake", athlete.seat, 0)
			elif released & Intent.THROW != 0 or not intent.has(Intent.THROW) or athlete.action_tick >= params.max_hold_ticks:
				_release_shot(athlete)
		AthleteState.Action.FAKE:
			athlete.action_tick += 1
			if athlete.action_tick >= params.fake_recover_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.DUNK:
			athlete.action_tick += 1
			athlete.pos += athlete.vel * STEP
			var progress := float(athlete.action_tick) / params.dunk_ticks
			athlete.z = (params.ball.rim_z - params.release_height + 4.0) * sin(progress * PI * 0.5)
			if not has_ball:
				athlete.action = AthleteState.Action.FREE  # blocked
				athlete.vz = 0.0
			elif athlete.action_tick >= params.dunk_ticks:
				athlete.action = AthleteState.Action.FREE
				athlete.vz = 0.0
				event.emit(tick, &"dunk", athlete.seat, 0)
				_score(athlete.team, MatchRules.points_for(athlete.pos, attack_hoop(athlete.team), true, params), athlete.seat)
		AthleteState.Action.STEAL:
			athlete.action_tick += 1
			if athlete.action_tick <= params.steal_active_tick:
				athlete.pos += athlete.facing * params.run_speed * STEP
				keep_inside(athlete, params)
			if athlete.action_tick == params.steal_active_tick:
				_try_steal(athlete)
			if athlete.action == AthleteState.Action.STEAL and athlete.action_tick >= params.steal_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.BLOCK:
			athlete.action_tick += 1
			_fall(athlete)
			_try_block(athlete)
			if athlete.z <= 0.0 and athlete.vz <= 0.0:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.STUN:
			athlete.action_tick += 1
			if athlete.action_tick >= params.whiff_stun_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.CELEBRATE:
			athlete.action = AthleteState.Action.FREE


## A standing athlete starts what its newly pressed buttons ask for.
func _start_action(athlete: AthleteState, intent: Intent, pressed: int, has_ball: bool) -> void:
	if has_ball and pressed & Intent.THROW != 0:
		if intent.has(Intent.DASH) and _can_dunk(athlete):
			_start_dunk(athlete)
			return
		athlete.action = AthleteState.Action.JUMP_SHOT
		athlete.action_tick = 0
		athlete.vel = Vector2.ZERO
		athlete.vz = params.jump_velocity
		athlete.facing = (attack_hoop(athlete.team) - athlete.pos).normalized()
	elif has_ball and pressed & Intent.PASS != 0 and team_size > 1:
		_pass(athlete)
	elif not has_ball and pressed & Intent.STEAL != 0 and athlete.steal_cd == 0:
		athlete.action = AthleteState.Action.STEAL
		athlete.action_tick = 0
		athlete.steal_cd = params.steal_cooldown_ticks
		if not intent.move.is_zero_approx():
			athlete.facing = intent.move.normalized()
	elif not has_ball and pressed & Intent.BLOCK != 0 and athlete.block_cd == 0:
		athlete.action = AthleteState.Action.BLOCK
		athlete.action_tick = 0
		athlete.block_cd = params.block_cooldown_ticks
		athlete.vel = Vector2.ZERO
		athlete.vz = params.jump_velocity
	elif pressed & Intent.DASH != 0 and athlete.dash_cd == 0 and not intent.move.is_zero_approx():
		athlete.action = AthleteState.Action.DASH
		athlete.action_tick = 0
		athlete.dash_cd = params.dash_cooldown_ticks
		athlete.facing = intent.move.normalized()
		athlete.vel = athlete.facing * params.dash_speed


func _fall(athlete: AthleteState) -> void:
	athlete.vz -= params.jump_gravity * STEP
	athlete.z += athlete.vz * STEP
	if athlete.z <= 0.0:
		athlete.z = 0.0
		athlete.vz = 0.0


func _can_dunk(athlete: AthleteState) -> bool:
	return athlete.pos.distance_to(attack_hoop(athlete.team)) <= params.dunk_range


func _start_dunk(athlete: AthleteState) -> void:
	var side := MatchRules.attack_side(athlete.team)
	var target := Vector2(side * (params.hoop_x - DUNK_REACH), 0.0)
	athlete.action = AthleteState.Action.DUNK
	athlete.action_tick = 0
	athlete.facing = Vector2(side, 0.0)
	athlete.vel = (target - athlete.pos) / (params.dunk_ticks * STEP)


func _release_shot(athlete: AthleteState) -> void:
	var side := MatchRules.attack_side(athlete.team)
	var hoop := attack_hoop(athlete.team)
	var distance := athlete.pos.distance_to(hoop)
	var quality := ShotModel.quality(athlete.action_tick, nearest_opponent_distance(athlete), params)
	var error := ShotModel.error_radius(quality, distance, params) * rng.randf_range(0.4, 1.0)
	var angle := rng.randf() * TAU
	var from := Vector3(athlete.pos.x, athlete.pos.y, athlete.z + params.release_height)
	_launch(from, Vector3(cos(angle) * error, sin(angle) * error, params.ball.rim_z), side,
			maxf(from.z, params.ball.rim_z) + params.ball.arc_height, true)
	ball_mode = BallMode.SHOT
	shot_points = MatchRules.points_for(athlete.pos, hoop, false, params)
	_leave_hand(athlete.seat, 0)
	athlete.action = AthleteState.Action.FREE
	event.emit(tick, &"shot", athlete.seat, roundi(quality * 100.0))


## Throws the ball to the nearest teammate, a little ahead of where it runs.
func _pass(athlete: AthleteState) -> void:
	var mate: AthleteState = null
	for other in athletes:
		if other.team == athlete.team and other.seat != athlete.seat \
				and (mate == null or other.pos.distance_to(athlete.pos) < mate.pos.distance_to(athlete.pos)):
			mate = other
	if mate == null:
		return
	var target := mate.pos + mate.vel * 0.3
	var from := hand_of(athlete)
	var side := 1 if from.x >= 0.0 else -1
	var to := CourtFrame.to_local(Vector3(target.x, target.y, params.release_height), side, params.hoop_x)
	_launch(from, to, side, maxf(from.z, params.release_height) + params.pass_apex, false)
	ball_mode = BallMode.PASS
	athlete.facing = (mate.pos - athlete.pos).normalized() if mate.pos != athlete.pos else athlete.facing
	_leave_hand(athlete.seat, params.pass_lock_ticks)
	event.emit(tick, &"pass", athlete.seat, mate.seat)


## Starts the ball's flight from court point `from` in the frame of hoop `side`; `to` is already in that frame.
func _launch(from: Vector3, to: Vector3, side: int, apex: float, _is_shot: bool) -> void:
	frame_side = side
	var start := CourtFrame.to_local(from, side, params.hoop_x)
	ball.hold(start)
	ball.launch(ShotSolver.velocity_for(start, to, apex, params.ball.gravity))


func _leave_hand(seat: int, locked_for: int) -> void:
	holder = -1
	shooter = seat
	ball_age = 0
	lock_seat = seat
	lock_ticks = locked_for


## The ball leaves `victim`'s hands and pops away from `towards`.
func _pop_ball(victim: AthleteState, away_from: Vector2) -> void:
	var from := hand_of(victim)
	var direction := (victim.pos - away_from).normalized() if victim.pos != away_from else Vector2.RIGHT
	direction = direction.rotated(rng.randf_range(-0.6, 0.6))
	_set_ball_world(from, Vector3(direction.x * params.pop_speed, direction.y * params.pop_speed, params.pop_up_speed))
	ball_mode = BallMode.LOOSE
	_leave_hand(victim.seat, params.pop_lock_ticks)
	lock_seat = EVERYONE


## Puts a flying ball at court point `at` with court velocity `velocity`, in the frame of the nearer hoop.
func _set_ball_world(at: Vector3, velocity: Vector3) -> void:
	frame_side = 1 if at.x >= 0.0 else -1
	ball.hold(CourtFrame.to_local(at, frame_side, params.hoop_x))
	ball.launch(CourtFrame.velocity_to_local(velocity, frame_side))


## Where `other` stood as `athlete`'s player saw it: now, or up to `lag_comp_ticks` ago when its Intent says which
## tick it was looking at (an online player sees the others a little late; G9).
func _seen(other: AthleteState, athlete: AthleteState) -> Vector3:
	var row := _seen_row(athlete)
	if row.is_empty():
		return Vector3(other.pos.x, other.pos.y, other.z)
	return Vector3(row[other.seat * 4], row[other.seat * 4 + 1], row[other.seat * 4 + 2])


## The history row `athlete`'s player was looking at, or an empty one for the present.
func _seen_row(athlete: AthleteState) -> PackedFloat32Array:
	if athlete.view_tick < 0 or athlete.view_tick >= tick:
		return PackedFloat32Array()
	var back := mini(tick - 1 - athlete.view_tick, params.lag_comp_ticks - 1)
	return _history[maxi(_history.size() - 1 - maxi(back, 0), 0)]


func _try_steal(athlete: AthleteState) -> void:
	var victim := athletes[holder] if holder >= 0 else null
	if victim != null and victim.team != athlete.team \
			and victim.action in [AthleteState.Action.FREE, AthleteState.Action.FAKE, AthleteState.Action.JUMP_SHOT]:
		var seen := _seen(victim, athlete)
		var to_victim := Vector2(seen.x, seen.y) - athlete.pos
		if to_victim.length() <= params.steal_range \
				and (to_victim.is_zero_approx() or athlete.facing.dot(to_victim.normalized()) >= params.steal_cone):
			victim.action = AthleteState.Action.STUN
			victim.action_tick = params.whiff_stun_ticks / 2
			victim.z = 0.0
			victim.vz = 0.0
			shooter = victim.seat
			_give(athlete)
			athlete.action = AthleteState.Action.FREE
			event.emit(tick, &"steal", athlete.seat, victim.seat)
			return
	athlete.action = AthleteState.Action.STUN
	athlete.action_tick = 0


func _try_block(athlete: AthleteState) -> void:
	var hand := Vector3(athlete.pos.x, athlete.pos.y, athlete.z + params.block_reach)
	var row := _seen_row(athlete)
	var ball_seen := ball_world() if row.is_empty() else Vector3(row[athletes.size() * 4], row[athletes.size() * 4 + 1], row[athletes.size() * 4 + 2])
	if ball_mode == BallMode.SHOT and shooter >= 0 and athletes[shooter].team != athlete.team \
			and ball_age <= params.block_window_ticks and hand.distance_to(ball_seen) <= params.block_radius:
		var victim := shooter
		var at := ball_world()
		var back := Vector2(athletes[victim].pos.x - athlete.pos.x, athletes[victim].pos.y - athlete.pos.y)
		back = back.normalized() if not back.is_zero_approx() else Vector2.RIGHT
		_set_ball_world(at, Vector3(back.x * params.pop_speed, back.y * params.pop_speed, params.pop_up_speed))
		ball_mode = BallMode.LOOSE
		lock_seat = EVERYONE
		lock_ticks = params.pop_lock_ticks
		event.emit(tick, &"block", athlete.seat, victim)
	elif ball_mode == BallMode.HELD and holder >= 0 and athletes[holder].team != athlete.team \
			and athletes[holder].action in [AthleteState.Action.JUMP_SHOT, AthleteState.Action.DUNK] \
			and hand.distance_to(ball_seen) <= params.block_radius:
		var victim := athletes[holder]
		_pop_ball(victim, athlete.pos)
		event.emit(tick, &"block", athlete.seat, victim.seat)


## Athletes do not stand inside each other: overlapping pairs are pushed apart evenly.
func _separate() -> void:
	var reach := params.athlete_radius * 2.0
	for i in athletes.size():
		for j in range(i + 1, athletes.size()):
			var a := athletes[i]
			var b := athletes[j]
			if a.action == AthleteState.Action.DUNK or b.action == AthleteState.Action.DUNK:
				continue
			var offset := b.pos - a.pos
			var distance := offset.length()
			if distance >= reach:
				continue
			var push := (offset / distance if distance > 0.001 else Vector2.RIGHT) * (reach - distance) * 0.5
			a.pos -= push
			b.pos += push
			keep_inside(a, params)
			keep_inside(b, params)


func _step_ball() -> void:
	if ball_mode == BallMode.HELD:
		return
	ball.step()
	ball_age += 1
	lock_ticks = maxi(lock_ticks - 1, 0)
	if ball_mode == BallMode.SHOT and ball.phase == BallSim.Phase.SCORED:
		_score(athletes[shooter].team, shot_points, shooter)
		return
	if ball_mode != BallMode.LOOSE and ball.phase == BallSim.Phase.MISSED:
		ball_mode = BallMode.LOOSE  # a shot or a pass that reached the floor
	_bounce_at_bounds()
	var at := ball_world()
	# Only a ball that is no longer a clean shot may change frame (a shot stays in the frame of its hoop).
	if ball_mode != BallMode.SHOT and (1 if at.x >= 0.0 else -1) != frame_side:
		var velocity := CourtFrame.velocity_to_world(ball.velocity, frame_side)
		var phase := ball.phase
		_set_ball_world(at, velocity)
		ball.phase = phase
	var catchable := ball_mode != BallMode.SHOT or ball.touched_rim or ball.touched_board
	if not catchable:
		return
	var taker: AthleteState = null
	for athlete in athletes:
		if athlete.action not in [AthleteState.Action.FREE, AthleteState.Action.DASH, AthleteState.Action.BLOCK]:
			continue
		if lock_ticks > 0 and (lock_seat == EVERYONE or athlete.seat == lock_seat):
			continue
		var flat := Vector2(at.x, at.y).distance_to(athlete.pos)
		if flat <= params.catch_radius and at.z <= athlete.z + params.catch_height \
				and (taker == null or flat < Vector2(at.x, at.y).distance_to(taker.pos)):
			taker = athlete
	if taker != null:
		# A teammate who catches a pass in the air next to the hoop dunks it at once: the alley-oop.
		var alley := ball_mode == BallMode.PASS and shooter >= 0 and athletes[shooter].team == taker.team \
				and taker.seat != shooter and taker.action == AthleteState.Action.BLOCK and _can_dunk(taker)
		var passer := shooter
		_give(taker)
		event.emit(tick, &"pickup", taker.seat, 0)
		if alley:
			_start_dunk(taker)
			event.emit(tick, &"alleyoop", passer, taker.seat)


## The ball does not leave the court: it comes back from just outside the lines.
func _bounce_at_bounds() -> void:
	var at := CourtFrame.to_world(ball.position, frame_side, params.hoop_x)
	var velocity := CourtFrame.velocity_to_world(ball.velocity, frame_side)
	var limit := Vector2(params.half_length + APRON, params.half_width + APRON)
	var changed := false
	if absf(at.x) > limit.x and at.x * velocity.x > 0.0:
		at.x = signf(at.x) * limit.x
		velocity.x = -velocity.x * 0.6
		changed = true
	if absf(at.y) > limit.y and at.y * velocity.y > 0.0:
		at.y = signf(at.y) * limit.y
		velocity.y = -velocity.y * 0.6
		changed = true
	if changed:
		ball.position = CourtFrame.to_local(at, frame_side, params.hoop_x)
		ball.velocity = CourtFrame.velocity_to_local(velocity, frame_side)


func _give(athlete: AthleteState) -> void:
	holder = athlete.seat
	ball_mode = BallMode.HELD
	rules.possession = athlete.team
	frame_side = MatchRules.attack_side(athlete.team)
	ball.hold(CourtFrame.to_local(hand_of(athlete), frame_side, params.hoop_x))


func _score(team: int, points: int, scorer: int) -> void:
	rules.award(team, points)
	event.emit(tick, &"score", team, points)
	if rules.is_over():
		ball_mode = BallMode.LOOSE
		event.emit(tick, &"over", rules.winner, 0)
		return
	_setup_inbound(scorer)


## Everyone to their places: the team with the ball at its own end, the other between it and its hoop. The scorer
## celebrates until the ball is live.
func _setup_inbound(scorer: int) -> void:
	var team := rules.possession
	var side := MatchRules.attack_side(team)
	for athlete in athletes:
		var index := athlete.seat % team_size
		var offset := 0.0 if team_size == 1 else (index - (team_size - 1) * 0.5) * 70.0
		if athlete.team == team:
			athlete.pos = Vector2(-side * (params.hoop_x - 60.0 - index * 130.0), offset)
			athlete.facing = Vector2(side, 0.0)
		else:
			athlete.pos = Vector2(side * (90.0 + index * 110.0), offset)
			athlete.facing = Vector2(-side, 0.0)
		athlete.vel = Vector2.ZERO
		athlete.z = 0.0
		athlete.vz = 0.0
		athlete.action = AthleteState.Action.CELEBRATE if athlete.seat == scorer else AthleteState.Action.FREE
		athlete.action_tick = 0
		athlete.steal_cd = 0
		athlete.dash_cd = 0
		athlete.block_cd = 0
	inbound_left = params.inbound_ticks
	lock_seat = -1
	lock_ticks = 0
	shooter = -1
	_give(athletes[team * team_size])
	rules.possession = team


func _push_history() -> void:
	var row := PackedFloat32Array()
	for athlete in athletes:
		row.append(athlete.pos.x)
		row.append(athlete.pos.y)
		row.append(athlete.z)
		row.append(athlete.action)
	var at := ball_world()
	row.append(at.x)
	row.append(at.y)
	row.append(at.z)
	row.append(holder)
	row.append(ball_mode)
	_history.append(row)
	if _history.size() > HISTORY:
		_history.pop_front()
