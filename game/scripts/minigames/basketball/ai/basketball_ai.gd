class_name BasketballAI
extends RefCounted
## The computer player of a side-view versus match (G8, BASKETBALL.md §4.4; G8R, PD-059). Each tick decide() turns
## what it sees of the MatchSim into an Intent for its seat, like a person's keys. It sees the other athlete and the
## ball as they were `reaction_ticks` ago (MatchSim.history_at), reconsiders every `think_ticks`, and between thoughts
## keeps doing what it chose.
## With the ball: a super shot when the bar is full; a dunk when the lane to the rim is clear; a shot from its spot
## for this possession (or from wherever it is open in range), releasing near the sweet tick more or less exactly by
## level; against a close defender in front it dashes through, fakes, jumps over or steps back for room. Without it:
## it stands between the holder and its own rim, now and then steps in and lunges at the holder, jumps at a shooter
## in reach, and runs to a loose ball (jumping for a high one). Its own seeded RNG keeps a match repeatable.
## Difficulty is only AIParams.

const STRIDE := MatchSim.STRIDE

var params: AIParams
var seat: int
var rng := RandomNumberGenerator.new()
var _think_left: int = 0
## Where along x it walks to.
var _target_x: float = 0.0
var _moving: bool = false
## Button → ticks it is still held.
var _held: Dictionary[int, int] = {}
## The jump tick at which it lets a shot go.
var _release_at: int = 0
## Stepping in on the holder to steal.
var _closing: bool = false
## How far from the rim it means to shoot in this possession; -1 while it has no ball.
var _spot: float = -1.0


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
	if me.action == AthleteState.Action.JUMP_SHOT and sim.holder == seat:
		# In the air with the ball: hold THROW until the tick chosen at take-off.
		_held.erase(Intent.THROW)
		return Intent.make(Vector2.ZERO, Intent.THROW if me.action_tick < _release_at else 0)
	if sim.holder != seat:
		_spot = -1.0
	_think_left -= 1
	if _think_left <= 0:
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


func _press(button: int, ticks: int = 2) -> void:
	_held[button] = ticks


func _walk_to(x: float) -> void:
	_target_x = x
	_moving = true


func _think(sim: MatchSim, me: AthleteState) -> void:
	var seen := sim.history_at(sim.tick - params.reaction_ticks)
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
		_spot = rng.randf_range(p.dunk_range * 0.5, params.shoot_range * 0.85)
	# The nearest opponent as seen, and whether it stands between this athlete and the rim.
	var gap := INF
	var ahead := false
	for other in sim.athletes:
		if other.team == me.team:
			continue
		var x := seen[other.seat * STRIDE]
		if absf(x - me.pos.x) < gap:
			gap = absf(x - me.pos.x)
			ahead = (x - me.pos.x) * side > 0.0 and absf(rim_x - x) < to_rim
	var open := not ahead or gap >= params.open_distance
	if me.energy >= p.energy_max and to_rim <= params.shoot_range and rng.randf() < params.super_rate:
		_press(Intent.SUPER)
		_moving = false
		return
	if not ahead and to_rim <= p.dunk_range * 0.9 and rng.randf() < params.dunk_rate:
		_press(Intent.JUMP)  # a jump with the ball near the rim is a dunk
		_moving = false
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
	elif me.dash_cd == 0 and rng.randf() < params.dash_rate:
		_walk_to(rim_x)  # the dash goes through the defender
		_press(Intent.DASH)
	elif rng.randf() < params.fake_rate:
		_release_at = 1  # let go at once: a pump fake
		_press(Intent.THROW, 1)
		_moving = false
	elif rng.randf() < params.jump_rate:
		_walk_to(rim_x)  # over the defender, drifting towards the rim
		_press(Intent.JUMP)
	else:
		_walk_to(me.pos.x - side * params.open_distance)  # a step back for room


func _shoot(p: MatchParams) -> void:
	# The release comes one tick after the tick it stops holding.
	_release_at = clampi(p.sweet_tick - 1 + roundi(rng.randfn(0.0, params.timing_spread)), p.fake_ticks, p.max_hold_ticks)
	_press(Intent.THROW)
	_moving = false


func _defend(sim: MatchSim, me: AthleteState, seen: PackedFloat32Array) -> void:
	var p := sim.params
	var holder := sim.holder
	var holder_x := seen[holder * STRIDE]
	var seen_action := int(seen[holder * STRIDE + 3])
	var own_rim_x := sim.attack_hoop(1 - me.team).x
	var towards_rim := signf(own_rim_x - holder_x)
	if is_zero_approx(towards_rim):
		towards_rim = -MatchRules.attack_side(me.team)
	_walk_to(holder_x + towards_rim * params.guard_distance)
	var reach := absf(me.pos.x - holder_x)
	if seen_action in MatchSim.SHOOTING and reach <= p.block_radius + p.athlete_radius * 3.0 and rng.randf() < params.block_rate:
		_press(Intent.JUMP)
		_moving = false
		_closing = false
	elif seen_action in [AthleteState.Action.FREE, AthleteState.Action.DASH, AthleteState.Action.FAKE] and me.steal_cd == 0:
		# Now and then it steps in from its guard spot, and lunges once the holder is in reach.
		if reach <= params.guard_distance + 12.0 and rng.randf() < params.steal_rate:
			_closing = true
		if _closing:
			_walk_to(holder_x)
			if reach <= p.steal_range_x * 0.85:
				_press(Intent.STEAL)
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
		if sim.ball_age <= p.block_window_ticks / 2 and dx <= p.block_radius * 2.0 and rng.randf() < params.block_rate:
			_press(Intent.JUMP)
	elif ball_z > p.catch_height and dx <= p.catch_radius * 2.0:
		_press(Intent.JUMP)
