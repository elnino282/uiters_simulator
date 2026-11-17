class_name TutorBot
extends RefCounted
## A scripted athlete of Học chơi (G8T-5, PD-065), with the same interface as LocalInput and AIInput: one small,
## deterministic routine per `kind`, timed from the last reset() (the drill being staged). On the opponent's seat it
## sets up a lesson's situation:
## - idle: stands;
## - dribbler: dribbles on the spot, then drives to its rim and shoots;
## - shooter: takes one jump shot from where it stands;
## - dasher: walks up to the player and dashes through, then drives;
## - dunker: runs at its rim and dunks;
## - jumper: jumps with the ball, then drives;
## - biter: guards, and jumps at a pump fake or a shot.
## On the player's athlete during a demo it plays the move the lesson teaches: dash, jump_shot, air_shot, dunk, steal,
## block, stance, dunk_block, air_steal, fake, super. Shots are let go on the sweet tick, so a demo is always green.

## Ticks the opponent waits after a drill is staged before it plays, and the demo before it moves.
const WAIT := 75
const DEMO_WAIT := 30
## A driving holder shoots this close to its rim; a dunker takes off this close.
const DRIVE_RANGE := 140.0
const TAKEOFF := 60.0
## A dasher walks up to this distance, then dashes.
const DASH_FROM := 60.0
## The demo's pump fake is held this long; its dashes are this far apart.
const FAKE_HOLD := 24
const DASH_GAP := 45

var kind: StringName
var seat: int
var _ticks: int = 0
## The buttons of the last Intent (a press needs them up first), the tick of the last mark, and whether the routine's
## one move was made.
var _last: int = 0
var _mark: int = 0
var _done: bool = false


func _init(bot_kind: StringName, bot_seat: int) -> void:
	kind = bot_kind
	seat = bot_seat


func reset() -> void:
	_ticks = 0
	_last = 0
	_mark = 0
	_done = false


func intent(sim: MatchSim) -> Intent:
	_ticks += 1
	var result := _decide(sim, sim.athletes[seat])
	_last = result.buttons
	return result


func _decide(sim: MatchSim, me: AthleteState) -> Intent:
	var has_ball := sim.holder == seat
	var other := sim.athletes[1 - seat]
	match kind:
		&"dribbler":
			if has_ball and _ticks > WAIT * 2:
				return _drive(sim, me)
		&"shooter":
			if has_ball and (_ticks > WAIT or me.action == AthleteState.Action.JUMP_SHOT):
				return _shoot(sim, me)
		&"dasher":
			if has_ball and _done:
				return _drive(sim, me)
			if has_ball and _ticks > WAIT:
				var towards := signf(other.pos.x - me.pos.x)
				if absf(other.pos.x - me.pos.x) > DASH_FROM:
					return Intent.make(Vector2(towards, 0.0))
				_done = me.action == AthleteState.Action.DASH
				return Intent.make(Vector2(towards, 0.0), _press(Intent.DASH))
		&"dunker", &"dunk":
			if has_ball and _ticks > (WAIT if kind == &"dunker" else DEMO_WAIT):
				return _dunk(sim, me)
		&"jumper":
			if has_ball and _done and me.action in [AthleteState.Action.FREE, AthleteState.Action.JUMP_SHOT]:
				return _drive(sim, me)
			if has_ball and _ticks > WAIT and not _done:
				_done = me.action == AthleteState.Action.JUMP
				return Intent.make(Vector2.ZERO, _press(Intent.JUMP))
		&"biter":
			if sim.holder == other.seat and me.action == AthleteState.Action.FREE \
					and other.action in [AthleteState.Action.FAKE, AthleteState.Action.JUMP_SHOT] \
					and absf(other.pos.x - me.pos.x) <= sim.params.bait_range:
				return Intent.make(Vector2.ZERO, _press(Intent.JUMP))
		&"dash":
			var ahead := float(MatchRules.attack_side(me.team))
			if _ticks <= DEMO_WAIT:
				return Intent.new()
			if me.action == AthleteState.Action.FREE and _ticks - _mark >= DASH_GAP:
				_mark = _ticks
				return Intent.make(Vector2(ahead, 0.0), _press(Intent.DASH))
			return Intent.make(Vector2(ahead, 0.0))
		&"jump_shot":
			if has_ball and _ticks > DEMO_WAIT:
				return _shoot(sim, me)
		&"air_shot":
			if has_ball and _ticks > DEMO_WAIT:
				if me.action == AthleteState.Action.FREE:
					return Intent.make(Vector2.ZERO, _press(Intent.JUMP))
				if me.action == AthleteState.Action.JUMP:
					return Intent.make(Vector2.ZERO, _press(Intent.THROW))
				if me.action == AthleteState.Action.AIR_SHOT and me.action_tick < ShotModel.air_sweet(sim.params) - 1:
					return Intent.make(Vector2.ZERO, Intent.THROW)
		&"steal":
			if sim.holder == other.seat and me.action == AthleteState.Action.FREE:
				var dx := other.pos.x - me.pos.x
				if absf(dx) > sim.params.steal_range_x - 10.0:
					return Intent.make(Vector2(signf(dx), 0.0))
				return Intent.make(Vector2.ZERO, _press(Intent.THROW))
		&"block":
			if sim.holder == other.seat and other.action == AthleteState.Action.JUMP_SHOT:
				return Intent.make(Vector2.ZERO, _press(Intent.JUMP))
		&"stance":
			return Intent.make(Vector2.ZERO, Intent.DOWN)
		&"dunk_block":
			if sim.holder == other.seat and other.action in [AthleteState.Action.JUMP, AthleteState.Action.DUNK]:
				return Intent.make(Vector2.ZERO, _press(Intent.JUMP))
		&"air_steal":
			if sim.holder == other.seat and other.z > 0.0:
				if me.action == AthleteState.Action.FREE:
					return Intent.make(Vector2.ZERO, _press(Intent.JUMP))
				if me.action == AthleteState.Action.JUMP and _in_reach(sim, me):
					return Intent.make(Vector2.ZERO, _press(Intent.THROW))
		&"fake":
			if has_ball and _ticks > DEMO_WAIT and _ticks <= DEMO_WAIT + FAKE_HOLD:
				return Intent.make(Vector2.ZERO, Intent.DOWN)
		&"super":
			if has_ball and _ticks > DEMO_WAIT:
				return Intent.make(Vector2.ZERO, _press(Intent.SUPER))
	return Intent.new()


## `button` on this tick if it was up on the last one (a press), else nothing.
func _press(button: int) -> int:
	return button if _last & button == 0 else 0


## A jump shot let go on the sweet tick: J pressed, then held while the meter runs.
func _shoot(sim: MatchSim, me: AthleteState) -> Intent:
	if me.action == AthleteState.Action.JUMP_SHOT:
		return Intent.make(Vector2.ZERO, Intent.THROW if me.action_tick < sim.params.sweet_tick - 1 else 0)
	if me.action != AthleteState.Action.FREE:
		return Intent.new()
	return Intent.make(Vector2.ZERO, _press(Intent.THROW))


## Runs to the rim it attacks and shoots from DRIVE_RANGE.
func _drive(sim: MatchSim, me: AthleteState) -> Intent:
	var rim := sim.attack_hoop(me.team).x
	if me.action == AthleteState.Action.FREE and absf(rim - me.pos.x) > DRIVE_RANGE:
		return Intent.make(Vector2(signf(rim - me.pos.x), 0.0))
	return _shoot(sim, me)


## Runs at the rim, takes off TAKEOFF from it and presses J once it is high enough to dunk.
func _dunk(sim: MatchSim, me: AthleteState) -> Intent:
	var rim := sim.attack_hoop(me.team).x
	var towards := Vector2(signf(rim - me.pos.x), 0.0)
	if me.action == AthleteState.Action.FREE:
		return Intent.make(towards, _press(Intent.JUMP) if absf(rim - me.pos.x) <= TAKEOFF else 0)
	if me.action == AthleteState.Action.JUMP and me.z >= sim.params.dunk_min_z and absf(rim - me.pos.x) <= sim.params.dunk_range:
		return Intent.make(towards, _press(Intent.THROW))
	return Intent.make(towards)


## The ball held in the air is within this athlete's swipe (MatchSim._try_air_steal), with a little to spare.
func _in_reach(sim: MatchSim, me: AthleteState) -> bool:
	var ball := sim.ball_world()
	var arm := Vector2(me.pos.x, clampf(ball.z, me.z + sim.params.carry_height, me.z + sim.params.block_reach))
	return arm.distance_to(Vector2(ball.x, ball.z)) <= sim.params.air_steal_reach - 2.0
