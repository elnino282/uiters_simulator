class_name MatchSim
extends RefCounted
## The versus match (G8, PD-045; side view G8R, PD-059): a deterministic 60 Hz simulation without nodes. step() takes
## one Intent per seat and advances one tick; the same seed and the same Intents always give the same match, on any
## machine, so the server can run it (G9) and tests can replay it. Every timer is a tick count and the only randomness
## is `rng`. Team 0 (seats 0 … team_size − 1) attacks the rim at +x, team 1 the rim at −x. Only 1v1 is played.
##
## The world is the match screen seen from the side: athletes stand at (x, 0) with their feet z above the floor
## (MatchParams has the numbers). They run (slower with the ball), dash (through the other athlete), jump (over the
## other athlete; a jump whose hand meets a fresh shot is a block, and a jump with the ball near the rim attacked is a
## dunk), shoot (hold THROW: a jump with a timing meter, ShotModel; the error is short or long along x), pump fake (a
## tap of THROW), steal (a lunge that takes the ball from a holder in front and in reach, or leaves the stealer
## standing) and, with a full energy bar, take a super shot (no error, empties the bar).
## The ball: held, or flying in a BallSim (the same physics as Ném bóng, with y ≡ 0), always in the frame of one rim
## (CourtFrame, shifted to the court's centre); a shot that falls through the rim scores, a missed or blocked ball is
## loose and the first athlete to reach it takes it. After a basket the other side inbounds at the centre.
## The view reads the public fields (pose_of() names the animation) and listens to `event`; it never changes anything.

## Something the view and the HUD show: &"shot" (seat, quality %), &"super" (seat, 0: a super shot begins),
## &"score" (team, points), &"dunk" (seat, 0), &"block" (blocker, victim), &"steal" (stealer, victim), &"fake"
## (seat, 0), &"pickup" (seat, 0), &"live" (team with the ball, 0), &"overtime" (overtime number, 0), &"over"
## (winner, 0).
signal event(tick: int, kind: StringName, a: int, b: int)

enum BallMode { HELD, SHOT, LOOSE }

const STEP := BallSim.STEP
## Ticks of positions kept for the AI's reaction delay and for lag compensation (G9).
const HISTORY := 32
## Values per athlete in a history row (x, y, z, action), before the ball's x, y, z, holder, mode.
const STRIDE := 4
## `lock_seat` when nobody may catch the ball for a moment (it was just blocked).
const EVERYONE := -2
## Actions in which the holder has started a shot: it cannot be stolen from, a block may take the ball, and the
## clock waits for it.
const SHOOTING := [AthleteState.Action.JUMP_SHOT, AthleteState.Action.SUPER,
		AthleteState.Action.DUNK]

var params: MatchParams
var team_size: int
var tick: int = 0
var athletes: Array[AthleteState] = []
var ball: BallSim
var ball_mode: BallMode = BallMode.HELD
## The seat that holds the ball, or -1.
var holder: int = -1
## The seat the ball last left (the shooter, the one it was taken from), or -1.
var shooter: int = -1
## The rim whose frame the BallSim is in now (+1 or −1).
var frame_side: int = 1
## What the shot in the air is worth, and whether it is a super shot (the view draws its trail).
var shot_points: int = 0
var shot_super: bool = false
## Ticks since the ball left a hand.
var ball_age: int = 0
## A seat that may not catch the ball for a moment, or EVERYONE after a block, and for how long.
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
		athlete.energy = params.energy_start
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
	return _to_world(ball.position, frame_side)


## Where an athlete carries the ball: low in front while dribbling, overhead in a shot, a fake or a dunk.
func hand_of(athlete: AthleteState) -> Vector3:
	var raised := athlete.action in [AthleteState.Action.JUMP_SHOT, AthleteState.Action.SUPER, AthleteState.Action.DUNK,
			AthleteState.Action.FAKE]
	var height := params.release_height if raised else params.carry_height
	return Vector3(athlete.pos.x + athlete.facing.x * params.hand_forward, 0.0, athlete.z + height)


## The point on the floor under the rim `team` attacks.
func attack_hoop(team: int) -> Vector2:
	return Vector2(params.rim_x(MatchRules.attack_side(team)), 0.0)


## The distance along x from `athlete` to the nearest opponent.
func nearest_opponent_distance(athlete: AthleteState) -> float:
	var best := INF
	for other in athletes:
		if other.team != athlete.team:
			best = minf(best, absf(other.pos.x - athlete.pos.x))
	return best


## The animation the view should play for `seat`: idle, run, dribble, jump, shoot_charge, shoot, fake, dunk, steal,
## block, dash, super, stun or celebrate.
func pose_of(seat: int) -> StringName:
	var athlete := athletes[seat]
	match athlete.action:
		AthleteState.Action.JUMP_SHOT:
			return &"shoot_charge"
		AthleteState.Action.SHOOT:
			return &"shoot"
		AthleteState.Action.FAKE:
			return &"fake"
		AthleteState.Action.DUNK:
			return &"dunk"
		AthleteState.Action.STEAL:
			return &"steal"
		AthleteState.Action.JUMP:
			return &"jump" if holder == seat or ball_mode == BallMode.LOOSE else &"block"
		AthleteState.Action.DASH:
			return &"dash"
		AthleteState.Action.STUN:
			return &"stun"
		AthleteState.Action.CELEBRATE:
			return &"celebrate"
		AthleteState.Action.SUPER:
			return &"super"
	if holder == seat:
		return &"dribble"
	return &"idle" if is_zero_approx(athlete.vel.x) else &"run"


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
	if rules.is_live():
		for athlete in athletes:
			_gain(athlete, params.energy_per_second * STEP)
		rules.tick_clock()
		if rules.period_over() and not _shot_pending():
			_end_period()
	_push_history()


## Free movement of one athlete for one tick: the part of the simulation a client may predict (G9).
static func step_movement(athlete: AthleteState, intent: Intent, match_params: MatchParams, with_ball: bool) -> void:
	var direction := clampf(intent.move.x, -1.0, 1.0)
	athlete.vel = Vector2(direction * (match_params.dribble_speed if with_ball else match_params.run_speed), 0.0)
	athlete.pos.x += athlete.vel.x * STEP
	keep_inside(athlete, match_params)
	if not is_zero_approx(direction):
		athlete.facing = Vector2(signf(direction), 0.0)


static func keep_inside(athlete: AthleteState, match_params: MatchParams) -> void:
	athlete.pos.x = clampf(athlete.pos.x, match_params.min_x() + match_params.athlete_radius,
			match_params.max_x() - match_params.athlete_radius)
	athlete.pos.y = 0.0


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
	buffer.put_u8((1 if ball.touched_rim else 0) | (2 if ball.touched_board else 0) | (4 if shot_super else 0))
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
	var flags := buffer.get_u8()
	ball.touched_rim = flags & 1 != 0
	ball.touched_board = flags & 2 != 0
	shot_super = flags & 4 != 0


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
	var has_ball := holder == athlete.seat
	match athlete.action:
		AthleteState.Action.FREE:
			_start_action(athlete, intent, pressed, has_ball)
			if athlete.action == AthleteState.Action.FREE:
				step_movement(athlete, intent, params, has_ball)
		AthleteState.Action.DASH:
			athlete.action_tick += 1
			athlete.pos.x += athlete.vel.x * STEP
			keep_inside(athlete, params)
			if has_ball and pressed & Intent.JUMP != 0 and _can_dunk(athlete):
				_start_dunk(athlete)
			elif athlete.action_tick >= params.dash_ticks:
				athlete.action = AthleteState.Action.FREE
				athlete.vel = Vector2.ZERO
		AthleteState.Action.JUMP_SHOT:
			athlete.action_tick += 1
			_fall(athlete)
			if not has_ball:
				_come_down(athlete)  # the ball was blocked out of the hands
			elif released & Intent.THROW != 0 and athlete.action_tick < params.fake_ticks:
				athlete.action = AthleteState.Action.FAKE
				athlete.action_tick = 0
				athlete.z = 0.0
				athlete.vz = 0.0
				event.emit(tick, &"fake", athlete.seat, 0)
			elif released & Intent.THROW != 0 or not intent.has(Intent.THROW) or athlete.action_tick >= params.max_hold_ticks:
				_release_shot(athlete, false)
		AthleteState.Action.SUPER:
			athlete.action_tick += 1
			_fall(athlete)
			if not has_ball:
				_come_down(athlete)
			elif athlete.action_tick >= params.super_ticks:
				_release_shot(athlete, true)
		AthleteState.Action.SHOOT:
			athlete.action_tick += 1
			_fall(athlete)
			if athlete.z <= 0.0:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.FAKE:
			athlete.action_tick += 1
			if athlete.action_tick >= params.fake_recover_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.DUNK:
			athlete.action_tick += 1
			athlete.pos.x += athlete.vel.x * STEP
			var progress := float(athlete.action_tick) / params.dunk_ticks
			athlete.z = (params.ball.rim_z - params.release_height + params.dunk_lift) * sin(progress * PI * 0.5)
			if not has_ball:
				_come_down(athlete)  # blocked
			elif athlete.action_tick >= params.dunk_ticks:
				event.emit(tick, &"dunk", athlete.seat, 0)
				_score(athlete.team, 2, athlete.seat)
		AthleteState.Action.STEAL:
			athlete.action_tick += 1
			if athlete.action_tick <= params.steal_active_tick:
				athlete.pos.x += athlete.facing.x * params.run_speed * STEP
				keep_inside(athlete, params)
			if athlete.action_tick == params.steal_active_tick:
				_try_steal(athlete)
			if athlete.action == AthleteState.Action.STEAL and athlete.action_tick >= params.steal_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.JUMP:
			athlete.action_tick += 1
			var direction := clampf(intent.move.x, -1.0, 1.0)
			athlete.vel.x = direction * (params.dribble_speed if has_ball else params.run_speed)
			athlete.pos.x += athlete.vel.x * STEP
			keep_inside(athlete, params)
			if not is_zero_approx(direction):
				athlete.facing = Vector2(signf(direction), 0.0)
			_fall(athlete)
			if not has_ball:
				_try_block(athlete)
			if athlete.action == AthleteState.Action.JUMP and athlete.z <= 0.0:
				athlete.action = AthleteState.Action.FREE
				athlete.vel = Vector2.ZERO
		AthleteState.Action.STUN:
			athlete.action_tick += 1
			if athlete.action_tick >= params.whiff_stun_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.CELEBRATE:
			athlete.action = AthleteState.Action.FREE


## A standing athlete starts what its newly pressed buttons ask for.
func _start_action(athlete: AthleteState, intent: Intent, pressed: int, has_ball: bool) -> void:
	if has_ball and pressed & Intent.SUPER != 0 and athlete.energy >= params.energy_max:
		_start_shot(athlete, AthleteState.Action.SUPER)
		athlete.energy = 0.0
		event.emit(tick, &"super", athlete.seat, 0)
	elif has_ball and pressed & Intent.THROW != 0:
		_start_shot(athlete, AthleteState.Action.JUMP_SHOT)
	elif has_ball and pressed & Intent.JUMP != 0 and _can_dunk(athlete):
		_start_dunk(athlete)
	elif not has_ball and pressed & Intent.STEAL != 0 and athlete.steal_cd == 0:
		athlete.action = AthleteState.Action.STEAL
		athlete.action_tick = 0
		athlete.steal_cd = params.steal_cooldown_ticks
		athlete.vel = Vector2.ZERO
		if not is_zero_approx(intent.move.x):
			athlete.facing = Vector2(signf(intent.move.x), 0.0)
	elif pressed & Intent.JUMP != 0:
		athlete.action = AthleteState.Action.JUMP
		athlete.action_tick = 0
		athlete.vz = params.jump_velocity
	elif pressed & Intent.DASH != 0 and athlete.dash_cd == 0 and not is_zero_approx(intent.move.x):
		athlete.action = AthleteState.Action.DASH
		athlete.action_tick = 0
		athlete.dash_cd = params.dash_cooldown_ticks
		athlete.facing = Vector2(signf(intent.move.x), 0.0)
		athlete.vel = athlete.facing * params.dash_speed


## The holder jumps facing the rim it attacks; the meter (or the super shot's count) runs from here.
func _start_shot(athlete: AthleteState, action: AthleteState.Action) -> void:
	athlete.action = action
	athlete.action_tick = 0
	athlete.vel = Vector2.ZERO
	athlete.vz = params.shot_jump_velocity
	var to_rim := attack_hoop(athlete.team).x - athlete.pos.x
	athlete.facing = Vector2(signf(to_rim) if not is_zero_approx(to_rim) else MatchRules.attack_side(athlete.team), 0.0)


func _fall(athlete: AthleteState) -> void:
	athlete.vz -= params.jump_gravity * STEP
	athlete.z += athlete.vz * STEP
	if athlete.z <= 0.0:
		athlete.z = 0.0
		athlete.vz = 0.0


## An athlete who lost the ball in the air falls as a plain jump, or stands if it is already down.
func _come_down(athlete: AthleteState) -> void:
	athlete.action = AthleteState.Action.JUMP if athlete.z > 0.0 else AthleteState.Action.FREE
	athlete.vel = Vector2.ZERO
	athlete.vz = minf(athlete.vz, 0.0)


func _can_dunk(athlete: AthleteState) -> bool:
	return absf(athlete.pos.x - attack_hoop(athlete.team).x) <= params.dunk_range and athlete.z <= 0.0


func _start_dunk(athlete: AthleteState) -> void:
	var side := MatchRules.attack_side(athlete.team)
	var target := params.rim_x(side) - side * params.dunk_reach
	athlete.action = AthleteState.Action.DUNK
	athlete.action_tick = 0
	athlete.facing = Vector2(side, 0.0)
	athlete.vel = Vector2((target - athlete.pos.x) / (params.dunk_ticks * STEP), 0.0)
	athlete.vz = 0.0


## The ball leaves the shooter's raised hands for the rim, short or long by the meter's error (none for a super shot).
func _release_shot(athlete: AthleteState, is_super: bool) -> void:
	var side := MatchRules.attack_side(athlete.team)
	var hoop := attack_hoop(athlete.team)
	var quality := 1.0
	var error := 0.0
	if not is_super:
		quality = ShotModel.quality(athlete.action_tick, nearest_opponent_distance(athlete), params)
		error = ShotModel.error_radius(quality, absf(hoop.x - athlete.pos.x), params) * rng.randf_range(0.4, 1.0)
		error *= 1.0 if rng.randf() < 0.5 else -1.0
	var from := hand_of(athlete)
	var rim_z := params.ball.rim_z
	_launch(from, Vector3(0.0, error, rim_z), side, maxf(from.z, rim_z) + params.ball.arc_height)
	ball_mode = BallMode.SHOT
	shot_super = is_super
	shot_points = MatchRules.points_for(athlete.pos, hoop, false, params)
	_leave_hand(athlete.seat, 0)
	athlete.action = AthleteState.Action.SHOOT
	athlete.action_tick = 0
	if not is_super:
		_gain(athlete, params.energy_shot)
	event.emit(tick, &"shot", athlete.seat, roundi(quality * 100.0))


## Starts the ball's flight from court point `from` in the frame of rim `side`; `to` is already in that frame.
func _launch(from: Vector3, to: Vector3, side: int, apex: float) -> void:
	frame_side = side
	var start := _to_local(from, side)
	ball.hold(start)
	ball.launch(ShotSolver.velocity_for(start, to, apex, params.ball.gravity))


func _leave_hand(seat: int, locked_for: int) -> void:
	holder = -1
	shooter = seat
	ball_age = 0
	lock_seat = seat
	lock_ticks = locked_for


## The ball leaves `victim`'s hands and pops away from `away_from_x`; nobody may take it for a moment.
func _pop_ball(victim: AthleteState, away_from_x: float) -> void:
	var from := hand_of(victim)
	var direction := signf(victim.pos.x - away_from_x)
	if is_zero_approx(direction):
		direction = -victim.facing.x
	_set_ball_world(from, Vector3(direction * params.pop_speed * rng.randf_range(0.7, 1.0), 0.0, params.pop_up_speed))
	ball_mode = BallMode.LOOSE
	_leave_hand(victim.seat, params.pop_lock_ticks)
	lock_seat = EVERYONE


## Puts a flying ball at court point `at` with court velocity `velocity`, in the frame of the nearer rim.
func _set_ball_world(at: Vector3, velocity: Vector3) -> void:
	frame_side = 1 if at.x >= params.court_centre_x else -1
	ball.hold(_to_local(at, frame_side))
	ball.launch(CourtFrame.velocity_to_local(velocity, frame_side))
	shot_super = false


## Court point → the BallSim frame of rim `side` (CourtFrame works about the court's centre).
func _to_local(world: Vector3, side: int) -> Vector3:
	return CourtFrame.to_local(world - Vector3(params.court_centre_x, 0.0, 0.0), side, params.rim_offset_x)


func _to_world(local: Vector3, side: int) -> Vector3:
	return CourtFrame.to_world(local, side, params.rim_offset_x) + Vector3(params.court_centre_x, 0.0, 0.0)


## Where `other` stood as `athlete`'s player saw it: now, or up to `lag_comp_ticks` ago when its Intent says which
## tick it was looking at (an online player sees the others a little late; G9).
func _seen(other: AthleteState, athlete: AthleteState) -> Vector3:
	var row := _seen_row(athlete)
	if row.is_empty():
		return Vector3(other.pos.x, other.pos.y, other.z)
	return Vector3(row[other.seat * STRIDE], row[other.seat * STRIDE + 1], row[other.seat * STRIDE + 2])


## The history row `athlete`'s player was looking at, or an empty one for the present.
func _seen_row(athlete: AthleteState) -> PackedFloat32Array:
	if athlete.view_tick < 0 or athlete.view_tick >= tick:
		return PackedFloat32Array()
	var back := mini(tick - 1 - athlete.view_tick, params.lag_comp_ticks - 1)
	return _history[maxi(_history.size() - 1 - maxi(back, 0), 0)]


## The lunge reaches: it takes the ball from an opponent holder in front within steal_range_x who has not started a
## shot and is not high in the air; anything else leaves the stealer standing.
func _try_steal(athlete: AthleteState) -> void:
	var victim := athletes[holder] if holder >= 0 else null
	if victim != null and victim.team != athlete.team and victim.action not in SHOOTING:
		var seen := _seen(victim, athlete)
		var dx := seen.x - athlete.pos.x
		if absf(dx) <= params.steal_range_x and seen.z <= params.steal_reach_z \
				and (absf(dx) < 1.0 or signf(dx) == athlete.facing.x):
			victim.action = AthleteState.Action.STUN
			victim.action_tick = params.whiff_stun_ticks / 2
			victim.vel = Vector2.ZERO
			victim.z = 0.0
			victim.vz = 0.0
			shooter = victim.seat
			_give(athlete)
			athlete.action = AthleteState.Action.FREE
			_gain(athlete, params.energy_steal)
			event.emit(tick, &"steal", athlete.seat, victim.seat)
			return
	athlete.action = AthleteState.Action.STUN
	athlete.action_tick = 0


## A jumper's hand (block_reach above its feet) meets the ball in the x–z plane, as its player saw it: a shot in its
## first block_window_ticks, or the raised ball of an opponent shooting or dunking. A super shot cannot be blocked, in
## its wind-up or in flight (owner, 2026-11-17).
func _try_block(athlete: AthleteState) -> void:
	var hand := Vector2(athlete.pos.x, athlete.z + params.block_reach)
	var row := _seen_row(athlete)
	var index := athletes.size() * STRIDE
	var ball_seen := ball_world() if row.is_empty() else Vector3(row[index], row[index + 1], row[index + 2])
	if hand.distance_to(Vector2(ball_seen.x, ball_seen.z)) > params.block_radius:
		return
	if ball_mode == BallMode.SHOT and shooter >= 0 and athletes[shooter].team != athlete.team \
			and ball_age <= params.block_window_ticks and not shot_super:
		var victim := shooter
		var back := signf(athletes[victim].pos.x - athlete.pos.x)
		if is_zero_approx(back):
			back = -athlete.facing.x
		_set_ball_world(ball_world(), Vector3(back * params.pop_speed, 0.0, params.pop_up_speed))
		ball_mode = BallMode.LOOSE
		lock_seat = EVERYONE
		lock_ticks = params.pop_lock_ticks
		_gain(athlete, params.energy_block)
		event.emit(tick, &"block", athlete.seat, victim)
	elif ball_mode == BallMode.HELD and holder >= 0 and athletes[holder].team != athlete.team \
			and athletes[holder].action in SHOOTING and athletes[holder].action != AthleteState.Action.SUPER:
		var victim := athletes[holder]
		_pop_ball(victim, athlete.pos.x)
		_gain(athlete, params.energy_block)
		event.emit(tick, &"block", athlete.seat, victim.seat)


## Athletes on the same level do not stand inside each other: overlapping pairs are pushed apart along x. A dash or a
## dunk goes through, and a jump goes over.
func _separate() -> void:
	var reach := params.athlete_radius * 2.0
	var through := [AthleteState.Action.DASH, AthleteState.Action.DUNK]
	for i in athletes.size():
		for j in range(i + 1, athletes.size()):
			var a := athletes[i]
			var b := athletes[j]
			if a.action in through or b.action in through or absf(a.z - b.z) >= params.body_height:
				continue
			var offset := b.pos.x - a.pos.x
			if absf(offset) >= reach:
				continue
			var direction := signf(offset) if not is_zero_approx(offset) else 1.0
			var push := direction * (reach - absf(offset)) * 0.5
			a.pos.x -= push
			b.pos.x += push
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
	if ball_mode == BallMode.SHOT and ball.phase == BallSim.Phase.MISSED:
		ball_mode = BallMode.LOOSE  # a shot that reached the floor
	_bounce_at_bounds()
	var at := ball_world()
	# Only a ball that is no longer a clean shot may change frame (a shot stays in the frame of its rim).
	if ball_mode != BallMode.SHOT and (1 if at.x >= params.court_centre_x else -1) != frame_side:
		var velocity := CourtFrame.velocity_to_world(ball.velocity, frame_side)
		var phase := ball.phase
		_set_ball_world(at, velocity)
		ball.phase = phase
	var catchable := ball_mode != BallMode.SHOT or ball.touched_rim or ball.touched_board
	if not catchable:
		return
	var taker: AthleteState = null
	for athlete in athletes:
		if athlete.action not in [AthleteState.Action.FREE, AthleteState.Action.DASH, AthleteState.Action.JUMP]:
			continue
		if lock_ticks > 0 and (lock_seat == EVERYONE or athlete.seat == lock_seat):
			continue
		var dx := absf(at.x - athlete.pos.x)
		if dx <= params.catch_radius and at.z >= athlete.z and at.z <= athlete.z + params.catch_height \
				and (taker == null or dx < absf(at.x - taker.pos.x)):
			taker = athlete
	if taker != null:
		_give(taker)
		event.emit(tick, &"pickup", taker.seat, 0)


## The ball does not leave the court: it comes back from the screen's edges.
func _bounce_at_bounds() -> void:
	var at := _to_world(ball.position, frame_side)
	var velocity := CourtFrame.velocity_to_world(ball.velocity, frame_side)
	if (at.x < params.min_x() and velocity.x < 0.0) or (at.x > params.max_x() and velocity.x > 0.0):
		at.x = clampf(at.x, params.min_x(), params.max_x())
		velocity.x = -velocity.x * 0.6
		ball.position = _to_local(at, frame_side)
		ball.velocity = CourtFrame.velocity_to_local(velocity, frame_side)


func _give(athlete: AthleteState) -> void:
	holder = athlete.seat
	ball_mode = BallMode.HELD
	shot_super = false
	rules.possession = athlete.team
	frame_side = MatchRules.attack_side(athlete.team)
	ball.hold(_to_local(hand_of(athlete), frame_side))


func _gain(athlete: AthleteState, amount: float) -> void:
	athlete.energy = minf(athlete.energy + amount, params.energy_max)


func _score(team: int, points: int, scorer: int) -> void:
	rules.award(team, points)
	_gain(athletes[scorer], params.energy_score)
	event.emit(tick, &"score", team, points)
	if rules.period_over():
		ball_mode = BallMode.LOOSE
		holder = -1
		_end_period()  # a basket on the buzzer
		return
	_setup_inbound(scorer)


## A shot on its way (in the air, or the holder already in its jump or dunk): the clock waits for it.
func _shot_pending() -> bool:
	return ball_mode == BallMode.SHOT or (holder >= 0 and athletes[holder].action in SHOOTING)


## The clock ran out: the side ahead wins, or a tie plays an overtime from a fresh inbound.
func _end_period() -> void:
	if rules.end_period(rng.randi() % 2):
		event.emit(tick, &"overtime", rules.overtime, 0)
		_setup_inbound(-1)
	else:
		event.emit(tick, &"over", rules.winner, 0)


## Everyone to their places: the side with the ball at the centre facing the rim it attacks, the other between it
## and that rim. The scorer celebrates until the ball is live.
func _setup_inbound(scorer: int) -> void:
	var team := rules.possession
	var side := MatchRules.attack_side(team)
	for athlete in athletes:
		var index := athlete.seat % team_size
		if athlete.team == team:
			athlete.pos = Vector2(params.court_centre_x - side * index * params.inbound_gap, 0.0)
			athlete.facing = Vector2(side, 0.0)
		else:
			athlete.pos = Vector2(params.court_centre_x + side * (index + 1) * params.inbound_gap, 0.0)
			athlete.facing = Vector2(-side, 0.0)
		athlete.vel = Vector2.ZERO
		athlete.z = 0.0
		athlete.vz = 0.0
		athlete.action = AthleteState.Action.CELEBRATE if athlete.seat == scorer else AthleteState.Action.FREE
		athlete.action_tick = 0
		athlete.steal_cd = 0
		athlete.dash_cd = 0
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
