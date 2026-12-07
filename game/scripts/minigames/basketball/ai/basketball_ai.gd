class_name BasketballAI
extends RefCounted
## The computer player of a side-view versus match (G8, BASKETBALL.md §4.4; G8R, PD-059; G8T, PD-061). Each tick
## decide() turns what it sees of the MatchSim into an Intent for its seat, like a person's keys. It sees the other
## athlete and the ball as they were `reaction_ticks` ago (MatchSim.history_at), reconsiders every `think_ticks`, and
## between thoughts keeps doing what it chose.
## With the ball (G8T, G8T-2 controls): a super shot when the bar is full; with the lane clear near the rim it jumps
## early and presses J in the air to dunk; open in range it holds J and lets go near the sweet tick of the meter, more
## or less exactly by level (the green window is narrower far out, so it misses more from there); against a close defender in front it dashes, pump fakes (S held), jumps over it or steps back,
## and it jumps away from a lunge. Without it: it stands between the holder and its own rim, lunges (J) at a holder in
## front now and then (with a wait between lunges by level), jumps at a jump shot in reach, bites on pump fakes (up to
## three times a possession), plants the block stance against a dash, and runs to a loose ball (jumping for a high
## one). Its own seeded RNG keeps a match repeatable. Difficulty is only AIParams.

enum Read { NONE, DUNK, NOTHING }

const STRIDE := MatchSim.STRIDE
## A pump fake is held this long.
const FAKE_HOLD := 14
## The block stance is held this long.
const STANCE_HOLD := 30
## Bites on pump fakes per possession.
const BITES := 3
## A holder seen this much farther out than a dunk's reach, coming in or in the air, may be about to dunk.
const DUNK_READ_MARGIN := 50.0
## Ticks between the two sights that tell which way the holder runs.
const DUNK_LOOK_TICKS := 4

var params: AIParams
var seat: int
var rng := RandomNumberGenerator.new()
var _think_left: int = 0
## Where along x it walks (or drifts in the air) to.
var _target_x: float = 0.0
var _moving: bool = false
## Button → ticks it is still held.
var _held: Dictionary[int, int] = {}
## The meter tick at which it lets a jump shot go, and whether this jump is for a dunk.
var _release_at: int = 0
var _going_dunk: bool = false
## This W jump ends in a shot from the air (G8T-3), with I instead of J when the bar is full (G8T-4).
var _air_shot: bool = false
var _air_super: bool = false
## G8T-4: this jump (without the ball) still has its swipe at a ball in the air.
var _swipe_ready: bool = false
## Stepping in on the holder to steal, and ticks until it may lunge again.
var _closing: bool = false
var _steal_wait: int = 0
## How far from the rim it means to shoot in this possession; -1 while it has no ball.
var _spot: float = -1.0
## Bites on pump fakes left in this possession, and the holder it counts them for.
var _bites_left: int = BITES
var _last_holder: int = -1
## The holder's present run at its rim: not judged yet, read as a dunk or not; and whether it was seen jumping.
var _read: Read = Read.NONE
var _read_jump: bool = false


func _init(ai_params: AIParams, ai_seat: int, rng_seed: int) -> void:
	params = ai_params
	seat = ai_seat
	rng.seed = rng_seed


func decide(sim: MatchSim) -> Intent:
	var me := sim.athletes[seat]
	if sim.rules.phase == MatchRules.Phase.INBOUND or sim.rules.is_over():
		_held.clear()
		_think_left = 0
		_spot = -1.0
		return Intent.new()
	_steal_wait = maxi(_steal_wait - 1, 0)
	if sim.holder != _last_holder:
		_last_holder = sim.holder
		_bites_left = BITES
		_read = Read.NONE
		_read_jump = false
	if me.action in [AthleteState.Action.JUMP_SHOT, AthleteState.Action.AIR_SHOT] and sim.holder == seat:
		# The shot's jump (or the air shot): hold J until the tick chosen when it began.
		_held.clear()
		return Intent.make(Vector2.ZERO, Intent.THROW if me.action_tick < _release_at else 0)
	if me.action == AthleteState.Action.JUMP and sim.holder == seat:
		return _in_the_air(sim, me)
	if me.action == AthleteState.Action.JUMP and sim.holder >= 0 and sim.team_of(sim.holder) != me.team:
		var swipe := _swipe(sim, me)
		if swipe != null:
			return swipe
	elif me.action != AthleteState.Action.JUMP:
		_swipe_ready = true
	if sim.holder != seat:
		_spot = -1.0
	_think_left -= 1
	if _meet_dunk(sim, me):
		_think_left = maxi(_think_left, 1)
	elif _think_left <= 0:
		_think_left = params.think_ticks
		_think(sim, me)
	var buttons := 0
	for button: int in _held.keys():
		buttons |= button
		_held[button] -= 1
		if _held[button] <= 0:
			_held.erase(button)
	var move := 0.0
	if _moving and absf(_target_x - me.pos.x) > 3.0:
		move = signf(_target_x - me.pos.x) * params.speed
	return Intent.make(Vector2(move, 0.0), buttons)


## In the air with the ball (a W jump): drift to the target, and J in the dunk zone when the jump was for a dunk.
func _in_the_air(sim: MatchSim, me: AthleteState) -> Intent:
	_held.clear()
	var p := sim.params
	var move := 0.0
	if absf(_target_x - me.pos.x) > 3.0:
		move = signf(_target_x - me.pos.x) * params.speed
	var dunk_zone := absf(me.pos.x - sim.attack_hoop(me.team).x) <= p.dunk_range and me.z >= p.dunk_min_z
	var press := (_going_dunk and dunk_zone) or (_air_shot and not _going_dunk and (not _air_super or me.action_tick >= _release_at))
	var button := Intent.SUPER if _air_super and me.energy >= p.energy_max else Intent.THROW
	return Intent.make(Vector2(move, 0.0), button if press and me.action_tick > 1 else 0)


## In a jump without the ball (G8T-4): one swipe (J) at an opponent's ball in the air once it is in reach, by level.
func _swipe(sim: MatchSim, me: AthleteState) -> Intent:
	if not _swipe_ready or me.steal_cd > 0:
		return null
	var victim := sim.athletes[sim.holder]
	if victim.z <= 0.0:
		return null
	var ball := sim.ball_world()
	var arm := Vector2(me.pos.x, clampf(ball.z, me.z + sim.params.carry_height, me.z + sim.params.block_reach))
	if arm.distance_to(Vector2(ball.x, ball.z)) > sim.params.air_steal_reach * 0.9:
		return null
	_swipe_ready = false
	if rng.randf() >= params.air_steal_rate:
		return null
	return Intent.make(Vector2.ZERO, Intent.THROW)


func _press(button: int, ticks: int = 2) -> void:
	_held[button] = ticks


func _walk_to(x: float) -> void:
	_target_x = x
	_moving = true


func _think(sim: MatchSim, me: AthleteState) -> void:
	var seen := sim.history_at(sim.tick - params.reaction_ticks)
	if me.action in [AthleteState.Action.FAKE, AthleteState.Action.STANCE] and not _held.is_empty():
		return  # still holding S for the fake or the stance
	if sim.holder == seat:
		_attack(sim, me, seen)
	elif sim.holder >= 0 and sim.team_of(sim.holder) == me.team:
		_walk_to(sim.attack_hoop(me.team).x - MatchRules.attack_side(me.team) * params.shoot_range * 0.5)
	elif sim.holder >= 0:
		_defend(sim, me, seen)
	else:
		var index := sim.athletes.size() * STRIDE
		_chase(sim, me, seen[index], seen[index + 2])


func _attack(sim: MatchSim, me: AthleteState, seen: PackedFloat32Array) -> void:
	var p := sim.params
	var side := MatchRules.attack_side(me.team)
	var rim_x := sim.attack_hoop(me.team).x
	var to_rim := absf(rim_x - me.pos.x)
	if _spot < 0.0:
		_spot = rng.randf_range(p.dunk_range, params.shoot_range * 0.85)
	# The nearest opponent as seen, whether it stands between this athlete and the rim, and whether it lunges.
	var gap := INF
	var ahead := false
	var lunging := false
	for other in sim.athletes:
		if other.team == me.team:
			continue
		var x := seen[other.seat * STRIDE]
		if absf(x - me.pos.x) < gap:
			gap = absf(x - me.pos.x)
			ahead = (x - me.pos.x) * side > 0.0 and absf(rim_x - x) < to_rim
			lunging = int(seen[other.seat * STRIDE + 3]) == AthleteState.Action.STEAL
	var open := not ahead or gap >= params.open_distance
	if lunging and gap <= p.steal_range_x * 1.5 and rng.randf() < params.evade_rate:
		_jump(sim, me.pos.x, false)  # up and away from the lunge (in the air nothing can steal)
		return
	if me.energy >= p.energy_max and to_rim <= params.shoot_range and rng.randf() < params.super_rate:
		_press(Intent.SUPER)
		_moving = false
		return
	# A clear lane near the rim: jump early enough to fly into the dunk zone, then J in the air.
	if not ahead and to_rim <= p.dunk_range + params.dunk_takeoff and to_rim > p.dunk_range * 0.3 and rng.randf() < params.dunk_rate:
		_jump(sim, rim_x - side * p.dunk_range * 0.4, true)
		return
	if open and to_rim <= params.shoot_range and (ahead or to_rim <= _spot + 4.0):
		_shoot(p)
		return
	if open:
		_walk_to(rim_x - side * _spot)
		return
	# A defender close in front.
	if to_rim <= params.shoot_range and rng.randf() < params.contested_rate:
		_shoot(p)
	elif me.dash_cd == 0 and me.stamina >= p.dash_cost * params.dash_reserve and not _stance_ahead(sim, me, seen) \
			and rng.randf() < params.dash_rate:
		_walk_to(rim_x)  # the dash goes through the defender
		_press(Intent.DASH)
	elif rng.randf() < params.fake_rate:
		_press(Intent.DOWN, FAKE_HOLD)  # a pump fake: S held for a moment
		_moving = false
	elif rng.randf() < params.jump_rate:
		var for_dunk := to_rim <= p.dunk_range + params.dunk_takeoff
		_jump(sim, rim_x, for_dunk)  # over the defender, drifting towards the rim
		if not for_dunk and to_rim <= params.shoot_range:
			_air_shot = true  # and a shot from the air at the top of the jump
			_release_at = ShotModel.air_sweet(p) - 1 + roundi(params.release_bias + rng.randfn(0.0, params.timing_spread))
	else:
		_walk_to(me.pos.x - side * params.open_distance)  # a step back for room


## An opponent planted in a block stance just ahead, as seen (G8T-4: a dash into it loses the ball).
func _stance_ahead(sim: MatchSim, me: AthleteState, seen: PackedFloat32Array) -> bool:
	var side := MatchRules.attack_side(me.team)
	for other in sim.athletes:
		if other.team == me.team:
			continue
		var dx := (seen[other.seat * STRIDE] - me.pos.x) * side
		if int(seen[other.seat * STRIDE + 3]) == AthleteState.Action.STANCE and dx > 0.0 and dx < 70.0:
			return true
	return false


## A jump shot: J held from now, let go near the meter's sweet tick, late by `release_bias`, spread by
## `timing_spread` (the release comes one tick after the tick it stops holding).
func _shoot(p: MatchParams) -> void:
	_release_at = clampi(p.sweet_tick - 1 + roundi(params.release_bias + rng.randfn(0.0, params.timing_spread)), 1, p.max_hold_ticks)
	_press(Intent.THROW)
	_moving = false


## Jumps with the ball (W), drifting to `drift_x`: for a dunk (J in the dunk zone) or only to get away.
func _jump(sim: MatchSim, drift_x: float, for_dunk: bool) -> void:
	_going_dunk = for_dunk
	_air_shot = false
	_air_super = sim.athletes[seat].energy >= sim.params.energy_max and rng.randf() < params.super_rate
	_target_x = drift_x
	_press(Intent.JUMP)
	_moving = false


## Whether it answers a dunk now: the holder it sees (as late as everything else) runs or jumps at its rim, and it
## read that as a dunk (dunk_read_rate, once for each run and each jump). It waits under the rim and jumps when it sees
## the holder in the air. It reads places, not keys: a jump that ends in a shot, a pump fake or a landing fools it.
func _meet_dunk(sim: MatchSim, me: AthleteState) -> bool:
	if params.dunk_read_rate <= 0.0 or sim.holder < 0 or sim.team_of(sim.holder) == me.team:
		return false
	var p := sim.params
	var at := sim.holder * STRIDE
	var seen := sim.history_at(sim.tick - params.reaction_ticks)
	var before := sim.history_at(sim.tick - params.reaction_ticks - DUNK_LOOK_TICKS)
	var rim_x := sim.attack_hoop(1 - me.team).x
	var jumping := seen[at + 2] > 0.0
	var gap := absf(seen[at] - rim_x)
	var coming := gap < absf(before[at] - rim_x) - p.dribble_speed * MatchSim.STEP * DUNK_LOOK_TICKS * 0.5
	if int(seen[at + 3]) == AthleteState.Action.FAKE or gap > p.dunk_range + DUNK_READ_MARGIN or (_read_jump and not jumping):
		_read = Read.NONE
		_read_jump = false
		return false
	if not coming and not jumping and _read == Read.NONE:
		return false
	if _read == Read.NONE or (jumping and not _read_jump and _read == Read.NOTHING):
		_read = Read.DUNK if rng.randf() < params.dunk_read_rate else Read.NOTHING
	if jumping and not _read_jump:
		_read_jump = true
		if _read == Read.DUNK and absf(me.pos.x - rim_x) <= p.dunk_range:
			_press(Intent.JUMP)
	if _read != Read.DUNK:
		return false
	_walk_to(rim_x)
	return true


func _defend(sim: MatchSim, me: AthleteState, seen: PackedFloat32Array) -> void:
	var p := sim.params
	var holder := sim.holder
	var holder_x := seen[holder * STRIDE]
	var holder_z := seen[holder * STRIDE + 2]
	var seen_action := int(seen[holder * STRIDE + 3])
	var own_rim_x := sim.attack_hoop(1 - me.team).x
	var towards_rim := signf(own_rim_x - holder_x)
	if is_zero_approx(towards_rim):
		towards_rim = -MatchRules.attack_side(me.team)
	_walk_to(holder_x + towards_rim * params.guard_distance)
	var reach := absf(me.pos.x - holder_x)
	if seen_action == AthleteState.Action.FAKE:
		if _bites_left > 0 and reach <= params.contest_range and rng.randf() < params.fake_bite_rate:
			_bites_left -= 1
			_press(Intent.JUMP)  # bitten: it jumps at the fake
			_moving = false
		return
	if (seen_action in [AthleteState.Action.JUMP_SHOT, AthleteState.Action.AIR_SHOT, AthleteState.Action.DUNK] or (seen_action == AthleteState.Action.JUMP and holder_z > 0.0)) \
			and reach <= params.contest_range and rng.randf() < params.block_rate:
		_walk_to(holder_x)
		_press(Intent.JUMP)  # up at the shooter: the hand blocks for the whole jump
		_closing = false
		return
	if seen_action == AthleteState.Action.DASH and reach <= params.contest_range * 1.5 and rng.randf() < params.stance_rate:
		_press(Intent.DOWN, STANCE_HOLD)  # plant against the dash
		_moving = false
		return
	if seen_action in [AthleteState.Action.FREE, AthleteState.Action.LAND] and holder_z <= 0.0 and _steal_wait == 0:
		# Now and then it steps in from its guard spot, and lunges (J) once the holder is in reach in front.
		if reach <= params.guard_distance + 12.0 and rng.randf() < params.steal_rate:
			_closing = true
		if _closing:
			_walk_to(holder_x)
			if reach <= p.steal_range_x * 0.85:
				_press(Intent.THROW)
				_steal_wait = params.steal_wait_ticks
				_closing = false
	else:
		_closing = false


## A ball nobody holds: run under it; jump at a fresh shot of the opponent close by, or for a high rebound.
func _chase(sim: MatchSim, me: AthleteState, ball_x: float, ball_z: float) -> void:
	var p := sim.params
	_walk_to(ball_x)
	var dx := absf(ball_x - me.pos.x)
	if me.z > 0.0:
		return
	if sim.ball_mode == MatchSim.BallMode.SHOT and sim.shooter >= 0 and sim.team_of(sim.shooter) != me.team:
		if sim.ball_age <= 10 and dx <= p.block_radius * 2.0 and rng.randf() < params.block_rate:
			_press(Intent.JUMP)
	elif ball_z > p.catch_height and dx <= p.catch_radius * 2.0:
		_press(Intent.JUMP)
