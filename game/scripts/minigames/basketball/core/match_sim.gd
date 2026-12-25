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
## G8T (PD-061) and G8T-2 (PD-062) changed the controls and the rules: THROW (J) is the action button: with the ball
## on the floor a jump shot whose meter runs while it is held (the green window narrows with distance and a defender;
## ShotModel), in the air near the rim a dunk (a glide, then the slam, which may brick), elsewhere in the air nothing;
## without the ball a steal that stuns whoever it reaches on the floor and takes a held ball. DOWN (S/↓) is a held pump
## fake with the ball, the block stance without it. A jump with the ball lands holding it. A jump without the ball
## blocks with its arms for the whole jump, only a ball coming from the front, never at a rim; the blocked ball drops
## towards the blocker, and one that falls through the blocker's attacking rim scores 2 for it. Buttons pressed while
## busy are remembered for a moment (buffer). G8T-3 (PD-063): J held in a W jump with the ball is a shot from the air
## (AIR_SHOT) whose meter runs with the jump, best at its top; a dash costs stamina, which refills after a rest. Every jump ends with a short landing; athletes face
## what they watch. The start and each overtime begin with a jump ball; after a basket the side scored on inbounds
## from its own end.
## The ball: held, or flying in a BallSim (the same physics as Ném bóng, with y ≡ 0), always in the frame of one rim
## (CourtFrame, shifted to the court's centre); a shot that falls through the rim scores, a missed or blocked ball is
## loose and the first athlete to reach it takes it. After a basket the other side inbounds at the centre.
## The view reads the public fields (pose_of() names the animation) and listens to `event`; it never changes anything.

## Something the view and the HUD show: &"shot" (seat, quality %), &"super" (seat, 0: a super shot begins),
## &"score" (team, points), &"dunk" (seat, 0), &"block" (blocker, victim), &"steal" (stealer, victim), &"fake"
## (seat, 0), &"pickup" (seat, 0), &"live" (team with the ball, 0), &"overtime" (overtime number, 0), &"over"
## (winner, 0). G8T: &"brick" (dunker, 0: a dunk bounced off the rim), &"block_score" (blocker, 2), &"stun" (stealer,
## victim: hit without the ball), &"tip" (0, 0: the jump ball goes up), &"wall" (ball x, seat: off a block stance).
## For sounds only (G8S, PD-060): &"rim", &"board", &"bounce" (the ball's x on the court, 0) when the
## flying or loose ball hits the rim, the backboard or the floor (BallSim.contacts); emitting them changes nothing.
signal event(tick: int, kind: StringName, a: int, b: int)

enum BallMode { HELD, SHOT, LOOSE }

const STEP := BallSim.STEP
## Ticks of positions kept for the AI's reaction delay and for lag compensation (G9).
const HISTORY := 32
## Values per athlete in a history row (x, y, z, action), before the ball's x, y, z, holder, mode.
const STRIDE := 4
## `lock_seat` when nobody may catch the ball for a moment (it was just blocked).
const EVERYONE := -2
## Actions in which the holder has started a shot or a dunk: the clock waits for it (G8T: a steal still reaches a set
## shot; only a super shot and a dunk are out of reach).
const SHOOTING := [AthleteState.Action.JUMP_SHOT, AthleteState.Action.SUPER, AthleteState.Action.DUNK,
		AthleteState.Action.AIR_SHOT]
## Actions in which an athlete may take a free ball.
const CATCHING := [AthleteState.Action.FREE, AthleteState.Action.DASH, AthleteState.Action.JUMP, AthleteState.Action.LAND]
## Actions after which the athlete turns to what it watches (MatchSim._face).
const FACING_MARK := [AthleteState.Action.FREE, AthleteState.Action.JUMP, AthleteState.Action.LAND,
		AthleteState.Action.STANCE, AthleteState.Action.FAKE]
## Buttons a busy athlete remembers for a moment (G8T-2).
const BUFFERED := Intent.THROW | Intent.STEAL | Intent.JUMP | Intent.DASH | Intent.SUPER
## The clock of a drill (stage_drill): an hour, so it never runs out in a lesson.
const DRILL_TICKS := 60 * 60 * 60
## Two athletes whose distances to a free ball differ by less than this (px) reach it at the same moment.
const TIE_MARGIN := 0.5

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
## The seat whose block sent the loose ball flying (a block that scores), or -1 (G8T).
var blocked_by: int = -1
## The ball goes up between the two athletes when it goes live (start, overtime).
var tip_pending: bool = false
## The dunk under way is a super dunk: no block, no brick (G8T-4).
var dunk_super: bool = false
## The team a free ball goes to when both sides reach it at the same moment; it changes hands every time it is used.
var tie_team: int = 0
var rules: MatchRules
var rng := RandomNumberGenerator.new()
## The last HISTORY ticks: per athlete x, y, z, action; then ball x, y, z, holder, mode.
var _history: Array[PackedFloat32Array] = []
## This tick's lunges, swipes and arms up, judged once everyone has moved (_resolve), so that no seat goes first.
var _lunges: Array[AthleteState] = []
var _swipes: Array[AthleteState] = []
var _arms_up: Array[AthleteState] = []
## Per seat, pressure_distance() as this tick began, before anyone moved: what the players saw.
var _pressure: Array[float] = []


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
		athlete.stamina = params.stamina_max
		athletes.append(athlete)
	rules.possession = rng.randi() % 2
	tie_team = rules.possession
	_setup_tip_off()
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
			AthleteState.Action.FAKE, AthleteState.Action.AIR_SHOT]
	var height := params.release_height if raised else params.carry_height
	return Vector3(athlete.pos.x + athlete.facing.x * params.hand_forward, 0.0, athlete.z + height)


## The point on the floor under the rim `team` attacks.
func attack_hoop(team: int) -> Vector2:
	return Vector2(params.rim_x(MatchRules.attack_side(team)), 0.0)


## How far (along x) the defender that presses `athlete`'s shot stands: what the meter shows and what a release is
## judged by. One who is stunned, bit on a pump fake or is a body's height above or below presses nobody, and one
## behind the shooter presses less (pressure_behind).
func pressure_distance(athlete: AthleteState) -> float:
	var best := INF
	var to_rim := attack_hoop(athlete.team).x - athlete.pos.x
	for other in athletes:
		if other.team == athlete.team or other.action == AthleteState.Action.STUN or other.baited \
				or (other.action == AthleteState.Action.LAND and other.action_tick < 0) \
				or absf(other.z - athlete.z) >= params.body_height:
			continue
		var dx := other.pos.x - athlete.pos.x
		best = minf(best, absf(dx) * (params.pressure_behind if dx * to_rim < 0.0 else 1.0))
	return best


## The clock shows 0:00 and waits for a shot or a dunk already begun.
func is_last_shot() -> bool:
	return rules.is_live() and rules.period_over() and _shot_pending()


## The animation the view should play for `seat`: idle, run, dribble, jump, shoot_charge (J held: the shot's jump with
## the meter), shoot, fake, dunk, steal, block, dash, super, stun, celebrate, stance or land.
func pose_of(seat: int) -> StringName:
	var athlete := athletes[seat]
	match athlete.action:
		AthleteState.Action.JUMP_SHOT, AthleteState.Action.AIR_SHOT:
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
		AthleteState.Action.STANCE:
			return &"stance"
		AthleteState.Action.LAND:
			return &"land"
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
			_rest(athlete)
		if inbound_left <= 0:
			for athlete in athletes:
				athlete.action = AthleteState.Action.FREE
			rules.resume_play()
			event.emit(tick, &"live", rules.possession, 0)
			if tip_pending:
				_toss_tip()
		_push_history()
		return
	_pressure.assign(athletes.map(pressure_distance))
	for athlete in athletes:
		_step_athlete(athlete, _intent_of(intents, athlete.seat))
	_resolve()
	_separate()
	_step_ball()
	if rules.is_live():
		for athlete in athletes:
			_gain(athlete, params.energy_per_second * STEP)
		rules.tick_clock()
		if rules.period_over() and not _shot_pending():
			_end_period()
	_push_history()


## Free movement of one athlete for one tick: the part of the simulation a client may predict (G9). It does not turn
## the athlete: MatchSim faces it towards what it watches (G8T), and the client keeps the server's facing.
static func step_movement(athlete: AthleteState, intent: Intent, match_params: MatchParams, with_ball: bool) -> void:
	var direction := clampf(intent.move.x, -1.0, 1.0)
	athlete.vel = Vector2(direction * (match_params.dribble_speed if with_ball else match_params.run_speed), 0.0)
	athlete.pos.x += athlete.vel.x * STEP
	keep_inside(athlete, match_params)


## What `athlete` will do with `intents` that the server has not answered yet, as far as a client may guess: run, jump,
## and the jump of a shot with its meter, so the keys answer at once (the rest shows when the server says so). Called on
## the client's copy of the newest snapshot. Once a shot is let go its meter stands still until the server answers.
func predict(athlete: AthleteState, intents: Array[Intent]) -> void:
	var waiting := inbound_left if rules.phase == MatchRules.Phase.INBOUND else 0
	var has_ball := holder == athlete.seat
	var let_go := false
	for intent in intents:
		var pressed := intent.buttons & ~athlete.prev_buttons
		athlete.prev_buttons = intent.buttons
		if waiting > 0:
			waiting -= 1
			continue
		match athlete.action:
			AthleteState.Action.FREE:
				if has_ball and pressed & Intent.SUPER != 0 and athlete.energy >= params.energy_max:
					return
				if has_ball and pressed & Intent.THROW != 0:
					_start_shot(athlete, AthleteState.Action.JUMP_SHOT)
				elif not has_ball and pressed & (Intent.THROW | Intent.STEAL) != 0 and athlete.steal_cd == 0:
					return
				elif pressed & Intent.JUMP != 0:
					_start_jump(athlete)
				else:
					step_movement(athlete, intent, params, has_ball)
			AthleteState.Action.LAND:
				athlete.action_tick += 1
				step_movement(athlete, intent, params, has_ball)
				if athlete.action_tick >= params.land_ticks:
					athlete.action = AthleteState.Action.FREE
					if intent.has(Intent.JUMP):
						_start_jump(athlete)
			AthleteState.Action.JUMP:
				athlete.action_tick += 1
				_steer(athlete, intent, has_ball)
				_fall(athlete)
				if has_ball and pressed & (Intent.THROW | Intent.SUPER) != 0:
					if pressed & Intent.SUPER != 0 and athlete.energy >= params.energy_max or _can_dunk(athlete):
						return
					if pressed & Intent.THROW != 0:
						athlete.action = AthleteState.Action.AIR_SHOT
				elif athlete.z <= 0.0:
					_land(athlete)
			AthleteState.Action.JUMP_SHOT, AthleteState.Action.AIR_SHOT:
				var air := athlete.action == AthleteState.Action.AIR_SHOT
				if not let_go:
					athlete.action_tick += 1
				if air:
					_steer(athlete, intent, true)
				_fall(athlete)
				if intent.has(Intent.CANCEL) and not let_go:
					_come_down(athlete)
				elif not intent.has(Intent.THROW) or (athlete.z <= 0.0 if air else athlete.action_tick >= params.max_hold_ticks):
					let_go = true
			_:
				return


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
	buffer.put_u8((1 if ball.touched_rim else 0) | (2 if ball.touched_board else 0) | (4 if shot_super else 0)
			| (8 if tip_pending else 0) | (16 if dunk_super else 0) | (32 if tie_team == 1 else 0))
	buffer.put_8(blocked_by)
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
	tip_pending = flags & 8 != 0
	dunk_super = flags & 16 != 0
	tie_team = 1 if flags & 32 != 0 else 0
	blocked_by = buffer.get_8()


## A drill of the Học chơi lessons (G8T-5, PD-065), offline only: every athlete stands at its x of `positions` (one
## per seat) with full stamina and the energy of `energy`, `ball_holder` holds the ball and the play is live at once,
## with no jump ball, no inbound and a clock that does not run out. The score is kept. A real match never calls it.
func stage_drill(positions: PackedFloat32Array, ball_holder: int, energy: PackedFloat32Array) -> void:
	for athlete in athletes:
		athlete.pos = Vector2(positions[athlete.seat], 0.0)
		keep_inside(athlete, params)
		_reset_athlete(athlete)
		athlete.prev_buttons = 0
		athlete.stun_ticks = 0
		athlete.stamina = params.stamina_max
		athlete.stamina_idle = 0
		athlete.energy = clampf(energy[athlete.seat], 0.0, params.energy_max)
	inbound_left = 0
	tip_pending = false
	dunk_super = false
	shooter = -1
	blocked_by = -1
	lock_seat = -1
	lock_ticks = 0
	shot_points = 0
	_give(athletes[ball_holder])
	for athlete in athletes:
		_face(athlete)
	rules.phase = MatchRules.Phase.LIVE
	rules.ticks_left = DRILL_TICKS


func _intent_of(intents: Array[Intent], seat: int) -> Intent:
	var intent: Intent = intents[seat] if seat < intents.size() else null
	return intent if intent != null else Intent.new()


func _step_athlete(athlete: AthleteState, intent: Intent) -> void:
	var pressed := intent.buttons & ~athlete.prev_buttons
	var released := athlete.prev_buttons & ~intent.buttons
	var cancelled := intent.has(Intent.CANCEL)
	athlete.prev_buttons = intent.buttons
	athlete.last_seq = intent.seq
	athlete.view_tick = intent.view_tick
	if cancelled:
		# No keys, but none of them let go: its buttons are only remembered as held.
		intent = Intent.new()
		pressed = 0
		released = 0
		athlete.buffered = 0
		athlete.buffer_left = 0
	athlete.steal_cd = maxi(athlete.steal_cd - 1, 0)
	athlete.dash_cd = maxi(athlete.dash_cd - 1, 0)
	_rest(athlete)
	var has_ball := holder == athlete.seat
	if athlete.action != AthleteState.Action.FREE:
		if pressed & BUFFERED != 0:
			athlete.buffered |= pressed & BUFFERED
			athlete.buffer_left = params.buffer_ticks
		elif athlete.buffer_left > 0:
			athlete.buffer_left -= 1
			if athlete.buffer_left == 0:
				athlete.buffered = 0
	match athlete.action:
		AthleteState.Action.FREE:
			var buffered := athlete.buffered
			athlete.buffered = 0
			if not has_ball and athlete.steal_cd > 0 and (pressed | buffered) & (Intent.THROW | Intent.STEAL) != 0:
				# Too soon after the last lunge: remembered for a moment.
				athlete.buffer_left = params.buffer_ticks if pressed & (Intent.THROW | Intent.STEAL) != 0 else athlete.buffer_left - 1
				if athlete.buffer_left > 0:
					athlete.buffered = (pressed | buffered) & (Intent.THROW | Intent.STEAL)
			else:
				athlete.buffer_left = 0
			if has_ball and not intent.has(Intent.THROW):
				buffered &= ~Intent.THROW  # a shot needs J still held to run its meter
			_start_action(athlete, intent, pressed | buffered, has_ball)
			if athlete.action == AthleteState.Action.FREE:
				step_movement(athlete, intent, params, has_ball)
		AthleteState.Action.DASH:
			athlete.action_tick += 1
			athlete.pos.x += athlete.vel.x * STEP
			keep_inside(athlete, params)  # _resolve ends it
		AthleteState.Action.JUMP_SHOT:
			athlete.action_tick += 1
			_fall(athlete)
			if not has_ball or cancelled:
				_come_down(athlete)  # the ball was blocked out of the hands, or the shot is called off
			elif released & Intent.THROW != 0 or not intent.has(Intent.THROW) or athlete.action_tick >= params.max_hold_ticks:
				_release_shot(athlete, false)
		AthleteState.Action.SUPER:
			athlete.action_tick += 1
			athlete.vel = Vector2.ZERO
			if not has_ball:
				_come_down(athlete)
			elif athlete.action_tick >= params.super_ticks:
				if athlete.z > 0.0 and _can_dunk(athlete):
					_start_dunk(athlete)
					dunk_super = true
				else:
					_release_shot(athlete, true)
		AthleteState.Action.SHOOT:
			athlete.action_tick += 1
			var airborne := athlete.z > 0.0
			if airborne:
				_steer(athlete, intent, false)
			_fall(athlete)
			if airborne and athlete.z <= 0.0:
				_land(athlete)
			elif not airborne:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.FAKE:
			athlete.action_tick += 1
			athlete.vel = Vector2.ZERO
			if not has_ball:
				athlete.action = AthleteState.Action.FREE
			elif pressed & Intent.THROW != 0:
				_start_shot(athlete, AthleteState.Action.JUMP_SHOT)
			elif pressed & Intent.JUMP != 0:
				_start_jump(athlete)
			elif not intent.has(Intent.DOWN):
				# Let go: a moment before anything else.
				_land(athlete)
				athlete.action_tick = maxi(params.land_ticks - params.fake_recover_ticks, 0)
		AthleteState.Action.DUNK:
			athlete.action_tick += 1
			athlete.pos.x += athlete.vel.x * STEP
			var progress := clampf(float(athlete.action_tick) / params.dunk_ticks, 0.0, 1.0)
			var top := params.ball.rim_z - params.release_height + params.dunk_lift
			athlete.z = lerpf(athlete.from_z, top, sin(progress * PI * 0.5))
			if not has_ball:
				_come_down(athlete)  # else _resolve slams it, unless a hand gets there first
		AthleteState.Action.STEAL:
			athlete.action_tick += 1
			if athlete.action_tick <= params.steal_lunge_ticks:
				athlete.pos.x += athlete.facing.x * params.run_speed * STEP
				keep_inside(athlete, params)
			if athlete.action_tick == params.steal_active_tick:
				_lunges.append(athlete)
			if athlete.action_tick >= params.steal_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.JUMP:
			athlete.action_tick += 1
			_steer(athlete, intent, has_ball)
			_fall(athlete)
			if has_ball and pressed & Intent.SUPER != 0 and athlete.energy >= params.energy_max:
				_air_super(athlete)
			elif has_ball and pressed & Intent.THROW != 0:
				if _can_dunk(athlete):
					_start_dunk(athlete)
				else:
					athlete.action = AthleteState.Action.AIR_SHOT  # G8T-3: the air meter runs on with the jump's ticks
			elif not has_ball:
				if pressed & (Intent.THROW | Intent.STEAL) != 0 and athlete.steal_cd == 0:
					_swipes.append(athlete)
				_arms_up.append(athlete)
			if athlete.action == AthleteState.Action.JUMP and athlete.z <= 0.0:
				_land(athlete)  # with the ball it lands holding it
		AthleteState.Action.AIR_SHOT:
			athlete.action_tick += 1
			_steer(athlete, intent, true)
			_fall(athlete)
			if not has_ball or cancelled:
				_come_down(athlete)  # blocked out of the hands, or called off
			elif released & Intent.THROW != 0 or not intent.has(Intent.THROW):
				_release_shot(athlete, false)
			elif athlete.z <= 0.0:
				_release_shot(athlete, false)  # still held on landing: it goes up from the floor
				_land(athlete)
		AthleteState.Action.STUN:
			athlete.action_tick += 1
			athlete.vel = Vector2.ZERO
			if athlete.action_tick >= athlete.stun_ticks:
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.CELEBRATE:
			athlete.action = AthleteState.Action.FREE
		AthleteState.Action.STANCE:
			athlete.action_tick += 1
			athlete.vel = Vector2.ZERO
			if has_ball or not intent.has(Intent.DOWN):
				athlete.action = AthleteState.Action.FREE
		AthleteState.Action.LAND:
			athlete.action_tick += 1
			step_movement(athlete, intent, params, has_ball)
			if athlete.action_tick >= params.land_ticks:
				athlete.action = AthleteState.Action.FREE
				if intent.has(Intent.JUMP):
					_start_jump(athlete)  # the jump key held: it jumps again
	if athlete.action in FACING_MARK:
		_face(athlete)


## What the athletes' moves of this tick did to each other, once all of them have moved: dashes meet stances, lunges
## and swipes reach, raised arms block, and only then a dunk goes down. Whose seat comes first decides nothing: two
## lunges at once both hit, and a hand that reaches a dunk on its last tick blocks it.
func _resolve() -> void:
	for athlete in athletes:
		if athlete.action == AthleteState.Action.DASH and athlete.action_tick > 0:
			_end_dash(athlete)
	var victims: Array[AthleteState] = []
	for athlete in _lunges:
		victims.append(_steal_victim(athlete))
	for index in _lunges.size():
		if victims[index] == null:
			_whiff(_lunges[index])
	for index in _lunges.size():
		if victims[index] != null:
			_hit(_lunges[index], victims[index])
	for athlete in _swipes:
		if athlete.action == AthleteState.Action.JUMP:
			_try_air_steal(athlete)
	for athlete in _arms_up:
		if holder != athlete.seat and athlete.action in [AthleteState.Action.JUMP, AthleteState.Action.LAND]:
			_try_block(athlete)
	_lunges.clear()
	_swipes.clear()
	_arms_up.clear()
	if holder >= 0 and athletes[holder].action == AthleteState.Action.DUNK and athletes[holder].action_tick >= params.dunk_ticks:
		_slam(athletes[holder])


## A dash ends at a stance in its way (a holder falls), or when its ticks are over.
func _end_dash(athlete: AthleteState) -> void:
	var wall := _stance_ahead(athlete)
	if wall != null and holder == athlete.seat:
		_charge(athlete, wall)
	elif wall != null or athlete.action_tick >= params.dash_ticks:
		athlete.action = AthleteState.Action.FREE  # without the ball it stops at the stance
		athlete.vel = Vector2.ZERO


## The dunk reached the rim: it goes down, or bricks.
func _slam(athlete: AthleteState) -> void:
	if dunk_super or rng.randf() < params.dunk_success:
		event.emit(tick, &"dunk", athlete.seat, 1 if dunk_super else 0)
		dunk_super = false
		_score(athlete.team, 2, athlete.seat)
	else:
		_brick(athlete)


## A standing athlete starts what its keys ask for: J with the ball a jump shot (held: the meter), J or K without it a
## steal, a jump,
## a dash, I a super shot; S/↓ held a pump fake (with the ball) or the block stance (without).
func _start_action(athlete: AthleteState, intent: Intent, pressed: int, has_ball: bool) -> void:
	if has_ball and pressed & Intent.SUPER != 0 and athlete.energy >= params.energy_max:
		_start_shot(athlete, AthleteState.Action.SUPER)
		athlete.energy = 0.0
		event.emit(tick, &"super", athlete.seat, 0)
	elif has_ball and pressed & Intent.THROW != 0:
		_start_shot(athlete, AthleteState.Action.JUMP_SHOT)
	elif not has_ball and pressed & (Intent.THROW | Intent.STEAL) != 0 and athlete.steal_cd == 0:
		athlete.action = AthleteState.Action.STEAL
		athlete.action_tick = 0
		athlete.steal_cd = params.steal_cooldown_ticks
		athlete.vel = Vector2.ZERO
	elif pressed & Intent.JUMP != 0:
		_start_jump(athlete)
	elif pressed & Intent.DASH != 0 and athlete.dash_cd == 0 and not is_zero_approx(intent.move.x) \
			and athlete.stamina < params.dash_cost:
		event.emit(tick, &"tired", athlete.seat, 0)  # not enough stamina (G8T-3)
	elif pressed & Intent.DASH != 0 and athlete.dash_cd == 0 and not is_zero_approx(intent.move.x):
		athlete.stamina -= params.dash_cost
		athlete.stamina_idle = 0
		athlete.action = AthleteState.Action.DASH
		athlete.action_tick = 0
		athlete.dash_cd = params.dash_cooldown_ticks
		athlete.facing = Vector2(signf(intent.move.x), 0.0)
		athlete.vel = athlete.facing * params.dash_speed
	elif intent.has(Intent.DOWN):
		athlete.action = AthleteState.Action.FAKE if has_ball else AthleteState.Action.STANCE
		athlete.action_tick = 0
		athlete.vel = Vector2.ZERO
		if has_ball:
			event.emit(tick, &"fake", athlete.seat, 0)


## The holder jumps facing the rim it attacks: a jump shot (the meter runs while J is held) or a super shot (released
## after super_ticks).
func _start_shot(athlete: AthleteState, action: AthleteState.Action) -> void:
	athlete.action = action
	athlete.action_tick = 0
	athlete.vel = Vector2.ZERO
	# G8T-4: a super shot winds up on the floor (it can be stolen meanwhile); a jump shot hops.
	athlete.vz = 0.0 if action == AthleteState.Action.SUPER else params.shot_jump_velocity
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


## J in the air with the ball: close enough to the rim attacked and high enough for a dunk.
func _can_dunk(athlete: AthleteState) -> bool:
	return absf(athlete.pos.x - attack_hoop(athlete.team).x) <= params.dunk_range and athlete.z >= params.dunk_min_z


## The glide to the rim from where the athlete is in the air.
func _start_dunk(athlete: AthleteState) -> void:
	dunk_super = false
	shot_points = 2
	var side := MatchRules.attack_side(athlete.team)
	var target := params.rim_x(side) - side * params.dunk_reach
	athlete.action = AthleteState.Action.DUNK
	athlete.action_tick = 0
	athlete.from_z = athlete.z
	athlete.facing = Vector2(side, 0.0)
	athlete.vel = Vector2((target - athlete.pos.x) / (params.dunk_ticks * STEP), 0.0)
	athlete.vz = 0.0


## The ball leaves the shooter's raised hands for the rim, short or long by the meter's error (ShotModel; none for a
## super shot).
func _release_shot(athlete: AthleteState, is_super: bool) -> void:
	var side := MatchRules.attack_side(athlete.team)
	var hoop := attack_hoop(athlete.team)
	var quality := 1.0
	var error := 0.0
	if not is_super:
		var distance := absf(hoop.x - athlete.pos.x)
		var air := athlete.action == AthleteState.Action.AIR_SHOT
		quality = ShotModel.quality(athlete.action_tick, _pressure[athlete.seat], distance, params,
				ShotModel.air_sweet(params) if air else -1, params.air_green_scale if air else 1.0)
		error = ShotModel.error_radius(quality, distance, params) * rng.randf_range(0.4, 1.0)
		error *= 1.0 if rng.randf() < 0.5 else -1.0
	var from := hand_of(athlete)
	var rim_z := params.ball.rim_z
	var lift := maxf(absf(hoop.x - from.x) - params.arc_range, 0.0) * params.arc_per_px
	_launch(from, Vector3(0.0, error, rim_z), side, maxf(from.z, rim_z) + params.ball.arc_height + lift)
	ball_mode = BallMode.SHOT
	shot_super = is_super
	shot_points = MatchRules.points_for(athlete.pos, hoop, false, params)
	_leave_hand(athlete.seat, 0)
	blocked_by = -1
	athlete.action = AthleteState.Action.SHOOT
	athlete.action_tick = 0
	if not is_super:
		_gain(athlete, params.energy_shot)
	event.emit(tick, &"shot", athlete.seat, roundi(quality * 100.0))


## Starts the ball's flight from court point `from` in the frame of rim `side`; `to` is already in that frame. BallSim
## takes gravity off before it moves the ball: half a step of it is given back, or a long shot falls short of `to`.
func _launch(from: Vector3, to: Vector3, side: int, apex: float) -> void:
	frame_side = side
	var start := _to_local(from, side)
	ball.hold(start)
	var velocity := ShotSolver.velocity_for(start, to, apex, params.ball.gravity)
	velocity.z += params.ball.gravity * STEP * 0.5
	ball.launch(velocity)


func _leave_hand(seat: int, locked_for: int) -> void:
	holder = -1
	shooter = seat
	ball_age = 0
	lock_seat = seat
	lock_ticks = locked_for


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


## Whom a lunge reaches (G8T, G8T-2): an opponent on the floor within steal_range_x in front, as the stealer's player
## saw it, or null. A dunk is out of reach (G8T-4: a super shot winding up is not).
func _steal_victim(athlete: AthleteState) -> AthleteState:
	for victim in athletes:
		if victim.team == athlete.team or victim.action == AthleteState.Action.DUNK:
			continue  # G8T-4: a super shot winding up on the floor can be stolen
		var seen := _seen(victim, athlete)
		var dx := seen.x - athlete.pos.x
		if absf(dx) <= params.steal_range_x and seen.z <= params.steal_reach_z and (absf(dx) < 1.0 or signf(dx) == athlete.facing.x):
			return victim
	return null


## The lunge reached `victim`: a holder is stunned and the stealer takes the ball; anyone else only staggers.
func _hit(athlete: AthleteState, victim: AthleteState) -> void:
	var had_ball := holder == victim.seat
	victim.action = AthleteState.Action.STUN
	victim.action_tick = 0
	victim.stun_ticks = params.steal_stun_ticks if had_ball else params.stagger_ticks
	victim.vel = Vector2.ZERO
	victim.z = 0.0
	victim.vz = 0.0
	if had_ball:
		shooter = victim.seat
		_give(athlete)
		athlete.action = AthleteState.Action.FREE
		_gain(athlete, params.energy_steal)
		event.emit(tick, &"steal", athlete.seat, victim.seat)
	else:
		event.emit(tick, &"stun", athlete.seat, victim.seat)


## G8T-4: a lunge that reaches nobody leaves the stealer off balance (whiff_stun_ticks).
func _whiff(athlete: AthleteState) -> void:
	athlete.action = AthleteState.Action.STUN
	athlete.action_tick = 0
	athlete.stun_ticks = params.whiff_stun_ticks
	athlete.vel = Vector2.ZERO
	event.emit(tick, &"whiff", athlete.seat, 0)


## A jumper's hand (block_reach above its feet, the whole jump; G8T) meets the ball in the x–z plane, as its player
## saw it: an opponent's shot that has not passed it yet, or the raised ball of an opponent in its jump shot. A super
## shot cannot be blocked; a hand at a rim does nothing (no goaltending), except against a dunk in its last
## dunk_block_ticks (G8T-4; never a super dunk). G8T-2: the ball drops towards the blocker, and the athlete blocked
## cannot touch it for block_lock_ticks.
func _try_block(athlete: AthleteState) -> void:
	var hand := Vector2(athlete.pos.x, athlete.z + params.block_reach)
	var at_rim := false
	for side: int in [-1, 1]:
		at_rim = at_rim or (absf(hand.x - params.rim_x(side)) <= params.goaltend_x and hand.y >= params.goaltend_z)
	var dunking := holder >= 0 and athletes[holder].team != athlete.team and athletes[holder].action == AthleteState.Action.DUNK
	if at_rim and not dunking:
		return  # no goaltending; a dunk at the rim is the one thing a hand there may block (G8T-4)
	var row := _seen_row(athlete)
	var index := athletes.size() * STRIDE
	var ball_seen := ball_world() if row.is_empty() else Vector3(row[index], row[index + 1], row[index + 2])
	# The raised arms: from the top of the body up to the hand.
	var arm := Vector2(hand.x, clampf(ball_seen.z, athlete.z + params.body_height, hand.y))
	if arm.distance_to(Vector2(ball_seen.x, ball_seen.z)) > params.block_radius:
		return
	if dunking:
		var dunker := athletes[holder]
		if dunk_super or dunker.action_tick < params.dunk_ticks - params.dunk_block_ticks:
			return  # too early in the glide, or a super dunk
		var side := MatchRules.attack_side(dunker.team)
		# Swatted away from the rim into the court, never back through it.
		_drop_towards(hand_of(dunker), params.rim_x(side) - side * params.dunk_swat_distance)
		ball_mode = BallMode.LOOSE
		_leave_hand(dunker.seat, params.block_lock_ticks)
		_come_down(dunker)
		blocked_by = athlete.seat
		_gain(athlete, params.energy_dunk_block)
		event.emit(tick, &"dunk_block", athlete.seat, dunker.seat)
	elif ball_mode == BallMode.SHOT and shooter >= 0 and athletes[shooter].team != athlete.team and not shot_super \
			and not (ball.touched_rim or ball.touched_board):  # off the rim or the board it is a rebound
		var travel := MatchRules.attack_side(athletes[shooter].team)
		if (athlete.pos.x - ball_seen.x) * travel < -params.athlete_radius:
			return  # the ball is already past the blocker
		var victim := shooter
		_drop_towards(ball_world(), athlete.pos.x)
		ball_mode = BallMode.LOOSE
		lock_seat = victim
		lock_ticks = params.block_lock_ticks
		blocked_by = athlete.seat
		_gain(athlete, params.energy_block)
		event.emit(tick, &"block", athlete.seat, victim)
	elif ball_mode == BallMode.HELD and holder >= 0 and athletes[holder].team != athlete.team \
			and athletes[holder].action in [AthleteState.Action.JUMP_SHOT, AthleteState.Action.AIR_SHOT]:
		var victim := athletes[holder]
		var from := hand_of(victim)
		_drop_towards(from, athlete.pos.x)
		ball_mode = BallMode.LOOSE
		_leave_hand(victim.seat, params.block_lock_ticks)
		blocked_by = athlete.seat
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
			var left := a if offset >= 0.0 else b
			var right := b if offset >= 0.0 else a
			var push := (reach - absf(offset)) * 0.5
			left.pos.x -= push
			right.pos.x += push
			# What the floor's end takes from one, the other gives.
			var low := params.min_x() + params.athlete_radius
			var high := params.max_x() - params.athlete_radius
			right.pos.x += maxf(low - left.pos.x, 0.0)
			left.pos.x -= maxf(right.pos.x - high, 0.0)
			keep_inside(a, params)
			keep_inside(b, params)


func _step_ball() -> void:
	if ball_mode == BallMode.HELD:
		return
	ball.step()
	if ball.contacts != 0:
		_emit_contacts()
	ball_age += 1
	lock_ticks = maxi(lock_ticks - 1, 0)
	if ball_mode == BallMode.SHOT and ball.phase == BallSim.Phase.SCORED:
		_score(athletes[shooter].team, shot_points, shooter)
		return
	if ball_mode == BallMode.LOOSE and ball.phase == BallSim.Phase.SCORED and blocked_by >= 0:
		_score_blocked_ball()
		return
	if ball_mode == BallMode.SHOT and ball.phase == BallSim.Phase.MISSED:
		ball_mode = BallMode.LOOSE  # a shot that reached the floor
	_bounce_at_bounds()
	_bounce_off_stances()
	var at := ball_world()
	# Only a ball that is no longer a clean shot may change frame (a shot stays in the frame of its rim).
	if ball_mode != BallMode.SHOT and (1 if at.x >= params.court_centre_x else -1) != frame_side:
		var velocity := CourtFrame.velocity_to_world(ball.velocity, frame_side)
		var phase := ball.phase
		_set_ball_world(at, velocity)
		ball.phase = phase
	var fresh := ball_mode == BallMode.SHOT and not (ball.touched_rim or ball.touched_board)
	if fresh or _dropping_in():
		return
	var taker: AthleteState = null
	for athlete in athletes:
		if athlete.action not in CATCHING:
			continue
		if lock_ticks > 0 and (lock_seat == EVERYONE or athlete.seat == lock_seat):
			continue
		var dx := absf(at.x - athlete.pos.x)
		if dx > params.catch_radius or at.z < athlete.z or at.z > athlete.z + params.catch_height:
			continue
		if taker == null:
			taker = athlete
			continue
		var nearer := dx - absf(at.x - taker.pos.x)
		if absf(nearer) < TIE_MARGIN and athlete.team != taker.team:
			taker = athlete if athlete.team == tie_team else taker
			tie_team = 1 - tie_team
		elif nearer < 0.0:
			taker = athlete
	if taker != null:
		_give(taker)
		event.emit(tick, &"pickup", taker.seat, 0)


## A shot (or a blocked ball) falling inside the ring: nobody may touch it until it is through or out again.
func _dropping_in() -> bool:
	return (ball_mode == BallMode.SHOT or blocked_by >= 0) and ball.phase == BallSim.Phase.FLYING and ball.velocity.z < 0.0 \
			and ball.position.z > params.ball.rim_z - params.ball.ball_radius \
			and Vector2(ball.position.x, ball.position.y).length() < params.ball.rim_radius


## What the ball hit in this tick, for sounds (the ball's x on the court travels along).
func _emit_contacts() -> void:
	var x := roundi(ball_world().x)
	for pair: Array in [[BallSim.CONTACT_RIM, &"rim"], [BallSim.CONTACT_BOARD, &"board"], [BallSim.CONTACT_FLOOR, &"bounce"]]:
		if ball.contacts & int(pair[0]):
			event.emit(tick, pair[1], x, 0)


## The opponent planted in a block stance just ahead of a dashing athlete, or null (G8T-4).
func _stance_ahead(athlete: AthleteState) -> AthleteState:
	for other in athletes:
		if other.team == athlete.team or other.action != AthleteState.Action.STANCE:
			continue
		var dx := other.pos.x - athlete.pos.x
		if absf(dx) <= params.athlete_radius * 2.0 and (absf(dx) < 1.0 or signf(dx) == signf(athlete.vel.x)):
			return other
	return null


## A holder dashed into a stance: it falls, and the stance takes the ball (G8T-4).
func _charge(dasher: AthleteState, wall: AthleteState) -> void:
	dasher.action = AthleteState.Action.STUN
	dasher.action_tick = 0
	dasher.stun_ticks = params.charge_stun_ticks
	dasher.vel = Vector2.ZERO
	shooter = dasher.seat
	_give(wall)
	wall.action = AthleteState.Action.FREE
	_gain(wall, params.energy_charge)
	event.emit(tick, &"charge", wall.seat, dasher.seat)


## A jumper without the ball swipes at a ball held in the air in front of it (G8T-4), once a jump: within
## air_steal_reach of its arms (as its player saw it), it takes the ball; the holder drops. A dunk is out of reach.
func _try_air_steal(athlete: AthleteState) -> void:
	athlete.steal_cd = ShotModel.air_ticks(params)
	if holder < 0:
		return
	var victim := athletes[holder]
	if victim.team == athlete.team or victim.action not in [AthleteState.Action.JUMP, AthleteState.Action.AIR_SHOT, AthleteState.Action.JUMP_SHOT, AthleteState.Action.SUPER] or victim.z <= 0.0:
		return
	var row := _seen_row(athlete)
	var index := athletes.size() * STRIDE
	var ball_seen := ball_world() if row.is_empty() else Vector3(row[index], row[index + 1], row[index + 2])
	var dx := ball_seen.x - athlete.pos.x
	# A swipe reaches from chest height (where a ball is carried) up to the raised hand.
	var arm := Vector2(athlete.pos.x, clampf(ball_seen.z, athlete.z + params.carry_height, athlete.z + params.block_reach))
	if arm.distance_to(Vector2(ball_seen.x, ball_seen.z)) > params.air_steal_reach or (absf(dx) >= 4.0 and signf(dx) != athlete.facing.x):
		return
	shooter = victim.seat
	_give(athlete)
	_come_down(victim)
	_gain(athlete, params.energy_air_steal)
	event.emit(tick, &"air_steal", athlete.seat, victim.seat)


## W, then I with a full bar (G8T-4): the athlete hangs in the air for air_super_ticks (a swipe still takes the ball),
## then near the rim a super dunk (never blocked, never bricked), else a super shot (no error, never blocked).
func _air_super(athlete: AthleteState) -> void:
	event.emit(tick, &"super", athlete.seat, 1 if _can_dunk(athlete) else 0)
	_start_shot(athlete, AthleteState.Action.SUPER)
	athlete.energy = 0.0
	if athlete.z > 0.0:
		athlete.action_tick = params.super_ticks - params.air_super_ticks


## Stamina refills once the athlete has not dashed for stamina_delay_ticks (G8T-3).
func _rest(athlete: AthleteState) -> void:
	athlete.stamina_idle = mini(athlete.stamina_idle + 1, 65535)
	if athlete.stamina_idle >= params.stamina_delay_ticks:
		athlete.stamina = minf(athlete.stamina + params.stamina_per_second * STEP, params.stamina_max)


## A blocked ball pops up from `at` and drops towards the blocker at `x`: its sideways speed is set so that it comes
## down there (G8T-2).
func _drop_towards(at: Vector3, x: float) -> void:
	var g := params.ball.gravity
	var up := params.pop_up_speed
	var fall := maxf(at.z - params.ball.ball_radius, 0.0)
	var time := (up + sqrt(up * up + 2.0 * g * fall)) / g
	_set_ball_world(at, Vector3((x - at.x) / time, 0.0, up))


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
	blocked_by = -1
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


## A shot on its way (in the air, or the holder already in its jump shot, super shot or dunk): the clock waits for it.
func _shot_pending() -> bool:
	return ball_mode == BallMode.SHOT or (holder >= 0 and athletes[holder].action in SHOOTING)


## The clock ran out: the side ahead wins, or a tie plays an overtime from a jump ball.
func _end_period() -> void:
	if rules.end_period(rng.randi() % 2):
		event.emit(tick, &"overtime", rules.overtime, 0)
		_setup_tip_off()
	else:
		event.emit(tick, &"over", rules.winner, 0)


## After a basket (G8T): the side scored on inbounds from inside its own end of the floor, facing the rim it attacks;
## the scorer waits at the centre and celebrates until the ball is live.
func _setup_inbound(scorer: int) -> void:
	var team := rules.possession
	var side := MatchRules.attack_side(team)
	var end_x := params.court_centre_x - side * (params.half_length - params.baseline_margin)
	for athlete in athletes:
		var index := athlete.seat % team_size
		if athlete.team == team:
			athlete.pos = Vector2(end_x + side * index * params.inbound_gap, 0.0)
			athlete.facing = Vector2(side, 0.0)
		else:
			athlete.pos = Vector2(params.court_centre_x + side * index * params.inbound_gap, 0.0)
			athlete.facing = Vector2(-side, 0.0)
		_reset_athlete(athlete)
		athlete.action = AthleteState.Action.CELEBRATE if athlete.seat == scorer else AthleteState.Action.FREE
	inbound_left = params.inbound_ticks
	lock_seat = -1
	lock_ticks = 0
	shooter = -1
	blocked_by = -1
	tip_pending = false
	_give(athletes[team * team_size])
	rules.possession = team


## A jump: with the ball only a dunk near the rim may follow (J), and it lands holding the ball.
func _start_jump(athlete: AthleteState) -> void:
	athlete.action = AthleteState.Action.JUMP
	athlete.action_tick = 0
	athlete.vz = params.jump_velocity
	if holder >= 0 and athletes[holder].team != athlete.team and athletes[holder].action == AthleteState.Action.FAKE \
			and absf(athletes[holder].pos.x - athlete.pos.x) <= params.bait_range:
		athlete.baited = true  # G8T-4: it bit on the pump fake
		_gain(athletes[holder], params.energy_bait)
		event.emit(tick, &"bait", holder, athlete.seat)


## Running in the air: the same speed as on the floor.
func _steer(athlete: AthleteState, intent: Intent, with_ball: bool) -> void:
	var direction := clampf(intent.move.x, -1.0, 1.0)
	athlete.vel.x = direction * (params.dribble_speed if with_ball else params.run_speed)
	athlete.pos.x += athlete.vel.x * STEP
	keep_inside(athlete, params)


## Back on the floor: a short landing.
func _land(athlete: AthleteState) -> void:
	athlete.action = AthleteState.Action.LAND
	athlete.action_tick = -params.bait_land_ticks if athlete.baited else 0
	athlete.baited = false
	athlete.z = 0.0
	athlete.vz = 0.0
	athlete.vel = Vector2.ZERO


## Turns `athlete` towards what it watches: with the ball the rim it attacks, else the holder, else the ball.
func _face(athlete: AthleteState) -> void:
	var mark := 0.0
	if holder == athlete.seat:
		mark = attack_hoop(athlete.team).x
	elif holder >= 0:
		mark = athletes[holder].pos.x
	else:
		mark = ball_world().x
	var towards := mark - athlete.pos.x
	if absf(towards) > 4.0:
		athlete.facing = Vector2(signf(towards), 0.0)


## A dunk that did not go down: the ball bounces off the rim back into the court, and the dunker drops.
func _brick(athlete: AthleteState) -> void:
	var side := MatchRules.attack_side(athlete.team)
	var at := Vector3(params.rim_x(side) - side * params.ball.rim_radius, 0.0, params.ball.rim_z + params.ball.ball_radius)
	_set_ball_world(at, Vector3(-side * params.pop_speed * rng.randf_range(0.7, 1.0), 0.0, params.pop_up_speed))
	ball_mode = BallMode.LOOSE
	_leave_hand(athlete.seat, params.pop_lock_ticks)
	athlete.action = AthleteState.Action.JUMP
	athlete.vel = Vector2.ZERO
	athlete.vz = 0.0
	event.emit(tick, &"brick", athlete.seat, 0)


## A blocked ball fell through a rim: 2 points for the blocker's side if it is the rim that side attacks (a block that
## scores), else the shot's own points for the shooter's side.
func _score_blocked_ball() -> void:
	var team := team_of(blocked_by)
	if frame_side == MatchRules.attack_side(team):
		event.emit(tick, &"block_score", blocked_by, 2)
		_score(team, 2, blocked_by)
	else:
		_score(1 - team, shot_points, shooter if shooter >= 0 else blocked_by)


## A ball flying into someone in the block stance bounces back off its body.
func _bounce_off_stances() -> void:
	for athlete in athletes:
		if athlete.action != AthleteState.Action.STANCE:
			continue
		var at := _to_world(ball.position, frame_side)
		var velocity := CourtFrame.velocity_to_world(ball.velocity, frame_side)
		var towards := athlete.pos.x - at.x
		if absf(towards) > params.athlete_radius + params.ball.ball_radius or at.z > params.body_height + params.ball.ball_radius:
			continue
		if velocity.x * towards <= 0.0:
			continue  # already moving away
		velocity.x = -velocity.x * params.stance_bounce
		ball.velocity = CourtFrame.velocity_to_local(velocity, frame_side)
		if ball_mode == BallMode.SHOT:
			ball_mode = BallMode.LOOSE
		event.emit(tick, &"wall", roundi(at.x), athlete.seat)


## The start and every overtime: the athletes face each other tip_gap either side of the centre, and when the ball
## goes live it is tossed straight up between them (_toss_tip); whoever touches it first has it.
func _setup_tip_off() -> void:
	for athlete in athletes:
		var side := MatchRules.attack_side(athlete.team)
		var index := athlete.seat % team_size
		athlete.pos = Vector2(params.court_centre_x - side * (params.tip_gap + index * params.inbound_gap), 0.0)
		athlete.facing = Vector2(side, 0.0)
		_reset_athlete(athlete)
	inbound_left = params.inbound_ticks
	holder = -1
	shooter = -1
	blocked_by = -1
	lock_seat = -1
	lock_ticks = 0
	ball_mode = BallMode.LOOSE
	frame_side = 1
	ball.hold(_to_local(Vector3(params.court_centre_x, 0.0, params.tip_height), frame_side))
	tip_pending = true


func _toss_tip() -> void:
	tip_pending = false
	_set_ball_world(Vector3(params.court_centre_x, 0.0, params.tip_height), Vector3(0.0, 0.0, params.tip_speed))
	ball_mode = BallMode.LOOSE
	event.emit(tick, &"tip", 0, 0)


func _reset_athlete(athlete: AthleteState) -> void:
	athlete.vel = Vector2.ZERO
	athlete.z = 0.0
	athlete.vz = 0.0
	athlete.action = AthleteState.Action.FREE
	athlete.action_tick = 0
	athlete.steal_cd = 0
	athlete.dash_cd = 0
	athlete.buffered = 0
	athlete.buffer_left = 0
	athlete.baited = false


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
