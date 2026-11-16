class_name BasketballAI
extends RefCounted
## The computer player of a versus match (G8, BASKETBALL.md §4.4). Each tick decide() turns what it sees of the
## MatchSim into an Intent for its seat, like a person's keys. It sees the other athletes and the ball as they were
## `reaction_ticks` ago (MatchSim.history_at), reconsiders every `think_ticks`, and between thoughts keeps doing what
## it chose. With the ball: dunk when close, shoot when in range and open (releasing near the sweet tick, more or
## less exactly by level), pass to a freer teammate, dash or fake past a defender, else drive at the hoop around the
## defender. Without it: stand between its mark and its own hoop, step in and lunge at the holder now and then, jump at a shooter, run
## to a loose ball. Its own seeded RNG keeps a match repeatable. Difficulty is only AIParams.

## What a row of MatchSim.history_at() holds per athlete.
const STRIDE := 4

var params: AIParams
var seat: int
var rng := RandomNumberGenerator.new()
var _think_left: int = 0
## Where it walks to, and how fast (0 to 1).
var _target: Vector2 = Vector2.ZERO
var _moving: bool = false
## Button → ticks it is still held.
var _held: Dictionary[int, int] = {}
## The jump tick at which it lets a shot go.
var _release_at: int = 0
## Stepping in on the holder to steal.
var _closing: bool = false


func _init(ai_params: AIParams, ai_seat: int, rng_seed: int) -> void:
	params = ai_params
	seat = ai_seat
	rng.seed = rng_seed


func decide(sim: MatchSim) -> Intent:
	var me := sim.athletes[seat]
	if sim.rules.phase == MatchRules.Phase.INBOUND or sim.rules.is_over():
		_held.clear()
		_think_left = 0
		return Intent.new()
	if me.action == AthleteState.Action.JUMP_SHOT and sim.holder == seat:
		# In the air with the ball: hold THROW until the tick chosen at take-off.
		return Intent.make(Vector2.ZERO, Intent.THROW if me.action_tick < _release_at else 0)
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
	var move := Vector2.ZERO
	if _moving:
		var offset := _target - me.pos
		if offset.length() > 3.0:
			move = offset.normalized() * params.speed
	return Intent.make(move, buttons)


func _press(button: int, ticks: int = 2) -> void:
	_held[button] = ticks


func _think(sim: MatchSim, me: AthleteState) -> void:
	var seen := sim.history_at(sim.tick - params.reaction_ticks)
	var ball_at := Vector2(seen[sim.athletes.size() * STRIDE], seen[sim.athletes.size() * STRIDE + 1])
	if sim.holder == seat:
		_attack(sim, me, seen)
	elif sim.holder >= 0 and sim.team_of(sim.holder) == me.team:
		_get_open(sim, me)
	elif sim.holder >= 0:
		_defend(sim, me, seen)
	else:
		# A ball in the air or on the floor: go where it is.
		_walk_to(ball_at)


func _seen_position(seen: PackedFloat32Array, other: int) -> Vector2:
	return Vector2(seen[other * STRIDE], seen[other * STRIDE + 1])


func _walk_to(point: Vector2) -> void:
	_target = point
	_moving = true


func _attack(sim: MatchSim, me: AthleteState, seen: PackedFloat32Array) -> void:
	var hoop := sim.attack_hoop(me.team)
	var distance := me.pos.distance_to(hoop)
	var defender := -1
	var defender_distance := INF
	for other in sim.athletes:
		if other.team != me.team and _seen_position(seen, other.seat).distance_to(me.pos) < defender_distance:
			defender = other.seat
			defender_distance = _seen_position(seen, other.seat).distance_to(me.pos)
	var open := defender_distance >= params.open_distance
	var p := sim.params
	if distance <= p.dunk_range * 0.9 and me.dash_cd == 0 and rng.randf() < params.dunk_rate:
		_walk_to(hoop)
		_press(Intent.DASH, 4)
		_held[Intent.THROW] = 2  # THROW with DASH held near the hoop is a dunk
		_think_left = 3
		return
	if distance <= params.shoot_range and (open or rng.randf() < params.contested_rate):
		_release_at = clampi(p.sweet_tick + roundi(rng.randfn(0.0, params.timing_spread)), p.fake_ticks, p.max_hold_ticks)
		_press(Intent.THROW, 2)
		_moving = false
		return
	if sim.team_size > 1 and not open and rng.randf() < params.pass_rate:
		_press(Intent.PASS)
		return
	if not open and rng.randf() < params.fake_rate:
		_release_at = 1  # let go at once: a pump fake
		_press(Intent.THROW, 1)
		return
	# Drive at the hoop, going round the defender on the side with more room.
	var aim := hoop
	if defender >= 0 and defender_distance < params.open_distance * 2.0:
		var blocker := _seen_position(seen, defender)
		aim = Vector2(hoop.x, clampf(blocker.y + (-36.0 if blocker.y >= me.pos.y else 36.0), -p.half_width + 12.0, p.half_width - 12.0))
		if me.dash_cd == 0 and rng.randf() < params.dash_rate:
			_press(Intent.DASH)
	_walk_to(aim)


## A teammate has the ball: stand somewhere free near the hoop being attacked.
func _get_open(sim: MatchSim, me: AthleteState) -> void:
	var hoop := sim.attack_hoop(me.team)
	var side := MatchRules.attack_side(me.team)
	var lane := 55.0 if (seat % sim.team_size) % 2 == 0 else -55.0
	if sim.athletes[sim.holder].pos.y * lane > 0.0:
		lane = -lane
	_walk_to(Vector2(hoop.x - side * 95.0, lane))


func _defend(sim: MatchSim, me: AthleteState, seen: PackedFloat32Array) -> void:
	# Mark the holder if no teammate is nearer to it, else the opponent nearest to me who has no marker.
	var mark := sim.holder
	var holder_at := _seen_position(seen, sim.holder)
	for mate in sim.athletes:
		if mate.team == me.team and mate.seat != seat and mate.pos.distance_to(holder_at) < me.pos.distance_to(holder_at):
			mark = -1
	if mark < 0:
		var best := INF
		for other in sim.athletes:
			if other.team != me.team and other.seat != sim.holder and _seen_position(seen, other.seat).distance_to(me.pos) < best:
				best = _seen_position(seen, other.seat).distance_to(me.pos)
				mark = other.seat
		if mark < 0:
			mark = sim.holder
	var mark_at := _seen_position(seen, mark)
	var own_hoop := sim.attack_hoop(1 - me.team)
	var to_hoop := own_hoop - mark_at
	_walk_to(mark_at + (to_hoop.normalized() * params.guard_distance if not to_hoop.is_zero_approx() else Vector2.ZERO))
	if mark != sim.holder:
		return
	var p := sim.params
	var reach := me.pos.distance_to(mark_at)
	var seen_action := int(seen[mark * STRIDE + 3])
	if seen_action in [AthleteState.Action.JUMP_SHOT, AthleteState.Action.DUNK] and reach <= p.block_radius + 14.0 \
			and me.block_cd == 0 and rng.randf() < params.block_rate:
		_press(Intent.BLOCK)
		_moving = false
	elif seen_action == AthleteState.Action.FREE and me.steal_cd == 0:
		# Now and then it steps in from its guard spot, and lunges once the holder is in reach.
		if reach <= params.guard_distance + 12.0 and rng.randf() < params.steal_rate:
			_closing = true
		if _closing:
			_walk_to(mark_at)
			if reach <= p.steal_range * 0.9:
				_press(Intent.STEAL)
				_closing = false
	else:
		_closing = false
