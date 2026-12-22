class_name BadmintonAI
extends RefCounted
## The computer player of a badminton match (PD-074). Each tick decide() turns what it sees of the BadmintonMatch into
## the button mask of its seat, like a person's keys: the same legs, the same racket, the same rules. A moment after
## the rival's stroke (reaction_ticks) it reads the flight the match itself foretells (net and floor included), picks a stroke by
## where it wants the shuttle around its chest (behind the head: a clear; above: a drive; high in front, jumping: a
## smash, and near the net far in front at chest height, a steep kill; below the chest: a lift; holding toward the
## net as it swings: a drop), walks to the spot and swings so that the racket comes round as the shuttle arrives. Its level is only BadmintonAIParams: how late it reacts, how fast it runs, how far off it reads the
## flight and times the swing, and which strokes it likes. A seeded RNG keeps a match repeatable.

const Keys = BadmintonPlayer.Action
const Phase = BadmintonMatch.Phase
enum Stroke { NONE, CLEAR, DRIVE, DROP, SMASH, KILL, LIFT, NET_SHOT, SCRAMBLE, LEAVE }
## Where it wants the shuttle from its chest for each stroke, facing the net.
const SPOTS := {Stroke.CLEAR: Vector2(-26, -40), Stroke.DRIVE: Vector2(2, -52), Stroke.DROP: Vector2(8, -50),
		Stroke.SMASH: Vector2(44, -30), Stroke.KILL: Vector2(57, -8), Stroke.LIFT: Vector2(30, 26),
		Stroke.NET_SHOT: Vector2(43, 24)}
const JUMPED: Array[Stroke] = [Stroke.KILL, Stroke.SMASH]
## Strokes it plays holding toward the net (a touch).
const TOUCHED: Array[Stroke] = [Stroke.DROP, Stroke.NET_SHOT]
## It jumps to smash only when it would meet the shuttle within this of the net, and goes for the steep kill within
## this; from further back a smash is too flat to win anything.
const SMASH_RANGE := 215.0
const KILL_RANGE := 150.0
## A rival standing further than this from the net is deep: a drop is worth more. A lift from within NET_PLAY of the
## net may be a net shot instead.
const DEEP := 180.0
const NET_PLAY := 110.0
## A smash is struck this high into a jump that began this many ticks before.
const JUMP_RISE := 50.0
const JUMP_LEAD := 11
## Ticks of flight it reads ahead.
const LOOKAHEAD := 240
## Spare ticks it wants on top of the run to a spot.
const SPARE_TICKS := 5

var params: BadmintonAIParams
var seat: int
## +1 when it plays the left half.
var side: int
var rng := RandomNumberGenerator.new()
var stroke := Stroke.NONE
var target_x: float
## The match tick on which it presses the swing key (and the jump key), -1 when it does not.
var swing_on: int = -1
var jump_on: int = -1
var _home: float
var _low: float
var _high: float
var _planned_for: int = -1
var _react_left: int = 0
var _think_left: int = 0
var _recover_left: int = 0
var _error: float = 0.0
var _offset: int = 0
var _swung: bool = false
var _serve_wait: int = -1
var _serve_short: bool = false
var _move_budget: float = 0.0
var _rival_deep: bool = false
var _fresh: bool = false
var _misread: bool = false
## Whether it throws itself at this shuttle if it cannot run to it (slide_rate).
var _will_slide: bool = false
## Whether it blocks this shuttle softly to the net if it only gets its racket in the way (drop_rate), so a flat
## exchange at the net does not go on until both are out of breath.
var _soft: bool = false


func _init(ai_params: BadmintonAIParams, ai_seat: int, rng_seed: int) -> void:
	params = ai_params
	seat = ai_seat
	side = 1 if seat == 0 else -1
	rng.seed = rng_seed
	_home = BadmintonMatch.NET_X - side * (BadmintonMatch.NET_X - BadmintonMatch.HOME)
	_low = BadmintonMatch.EDGE if seat == 0 else BadmintonMatch.NET_X + BadmintonMatch.NET_GAP
	_high = BadmintonMatch.NET_X - BadmintonMatch.NET_GAP if seat == 0 else BadmintonMatch.WIDTH - BadmintonMatch.EDGE
	target_x = _home


func decide(sim: BadmintonMatch) -> int:
	var me := sim.players[seat]
	if sim.phase == Phase.SERVE:
		_forget()
		return _serve(sim, me)
	_serve_wait = -1
	if sim.phase != Phase.RALLY or sim.is_dead():
		# Between points, or the shuttle is dead (under the net, or it touched a player): the rally is over.
		_forget()
		return 0
	if sim.last_hitter == seat:
		# Its own stroke is on the way: a breath, then back to the middle of its half.
		if _planned_for >= 0:
			_forget()
			_recover_left = params.recover_ticks
		if _recover_left > 0:
			_recover_left -= 1
			return 0
		return _walk(me, _home)
	if _planned_for != sim.rally_hits:
		_planned_for = sim.rally_hits
		_react_left = params.reaction_ticks
		stroke = Stroke.NONE
		_swung = false
		_fresh = true
		_error = rng.randfn(0.0, params.read_error)
		_will_slide = rng.randf() < params.slide_rate
		_soft = rng.randf() < params.drop_rate
		_offset = rng.randi_range(-params.timing_jitter, params.timing_jitter)
		# A smash it did not see coming (smash_read): a late start and a bad read.
		var smashed := sim.last_shot == &"smash" or sim.last_shot == &"jump_smash"
		_misread = smashed and rng.randf() > params.smash_read
		if _misread:
			_react_left += rng.randi_range(5, 10)
	if _react_left > 0:
		_react_left -= 1
		return _walk(me, _home)
	if _swung and me.swing_tick == 0:
		# The swing met nothing and the shuttle is still up: one more go at whatever is left.
		_swung = false
		stroke = Stroke.NONE
	_think_left -= 1
	if stroke == Stroke.NONE or (_think_left <= 0 and not _swung):
		_think_left = params.think_ticks
		_plan(sim, me)
	var keys := 0 if _swung else _walk(me, target_x)
	if _swung and (stroke in TOUCHED or (_soft and stroke == Stroke.SCRAMBLE)) and not me.hit:
		keys = Keys.RIGHT if side > 0 else Keys.LEFT
	if stroke == Stroke.SCRAMBLE and not _swung:
		if _in_reach(sim, me):
			swing_on = sim.ticks
		elif _will_slide and me.stamina >= sim.params.slide_cost and me.swing_tick == 0 and me.slide_tick == 0:
			var way := _slide_way(sim, me)
			if way != 0:
				# It cannot run to it: it throws itself along the floor.
				_swung = true
				return Keys.DASH | (Keys.RIGHT if way > 0 else Keys.LEFT)
	if jump_on >= 0 and sim.ticks >= jump_on and me.feet.y >= BadmintonMatch.FLOOR:
		jump_on = -1
		keys |= Keys.JUMP
	if swing_on >= 0 and sim.ticks >= swing_on and not _swung:
		_swung = true
		swing_on = -1
		keys |= Keys.SWING
	return keys


func _forget() -> void:
	_planned_for = -1
	stroke = Stroke.NONE
	swing_on = -1
	jump_on = -1
	_swung = false
	_react_left = 0
	_recover_left = 0


func _serve(sim: BadmintonMatch, me: BadmintonPlayer) -> int:
	if sim.server != seat:
		return _walk(me, _home)
	if _serve_wait < 0:
		_serve_wait = rng.randi_range(params.serve_wait_min, params.serve_wait_max)
		_serve_short = rng.randf() < params.short_serve_rate
	if sim.serve_ticks < _serve_wait:
		return 0
	return Keys.SWING | ((Keys.RIGHT if side > 0 else Keys.LEFT) if _serve_short else 0)


## Reads the flight and settles the stroke, the spot to stand on and the ticks to jump and to swing on.
func _plan(sim: BadmintonMatch, me: BadmintonPlayer) -> void:
	var flight := sim.forecast(LOOKAHEAD)
	var path: PackedVector2Array = flight.points
	swing_on = -1
	jump_on = -1
	if path.is_empty():
		return
	var land := path[path.size() - 1].x + _error
	var mine := (land - BadmintonMatch.NET_X) * side < 0.0
	var line := BadmintonMatch.LINE_LEFT if seat == 0 else BadmintonMatch.LINE_RIGHT
	if flight.dead or not mine or (line - land) * side > params.leave_margin:
		# Stopped by the net, not coming to its half, or out by enough: it lets the shuttle fall.
		stroke = Stroke.LEAVE
		target_x = _home
		return
	var rival := sim.players[1 - seat]
	_rival_deep = absf(rival.feet.x - BadmintonMatch.NET_X) > DEEP
	if stroke in [Stroke.NONE, Stroke.SCRAMBLE, Stroke.LEAVE]:
		stroke = _choose(path, me)
	if stroke == Stroke.SCRAMBLE:
		target_x = clampf(land - side * 40.0, _low, _high)
		return
	var index := _arrival(path, stroke)
	if index < 0 or not _reachable(path, stroke, index, me, 0):
		stroke = _choose(path, me)
		index = _arrival(path, stroke) if stroke != Stroke.SCRAMBLE else -1
		if index < 0:
			stroke = Stroke.SCRAMBLE
			target_x = clampf(land - side * 40.0, _low, _high)
			return
	if _fresh:
		_fresh = false
		_judge(path, index, me)
	target_x = _spot(path, stroke, index)
	swing_on = sim.ticks + index - sim.params.windup_ticks + _offset
	if stroke in JUMPED:
		jump_on = sim.ticks + index - JUMP_LEAD


## The first read of a stroke may be a bad one: now and then (mistake_chance), more often the more of its time the
## run to the spot takes (pressure_errors), and always after a smash it did not see coming. It then stands off the
## spot and swings out of time, early or late.
func _judge(path: PackedVector2Array, index: int, me: BadmintonPlayer) -> void:
	var per_tick := BadmintonMatch.PARAMS.run_speed * params.speed * BadmintonFlight.DT
	var run := absf(_spot(path, stroke, index) - me.feet.x) / per_tick
	var pressure := clampf(run / maxf(float(index), 1.0), 0.0, 1.0)
	if not _misread and rng.randf() >= params.mistake_chance + params.pressure_errors * pressure * pressure:
		return
	_error *= 4.0
	_offset += rng.randi_range(3, 5) * (1 if rng.randf() < 0.5 else -1)


## The stroke it goes for: a smash when it can and feels like it, else an overhead stroke, else a lift, else a scramble.
func _choose(path: PackedVector2Array, me: BadmintonPlayer) -> Stroke:
	var breath := BadmintonMatch.PARAMS.swing_cost + BadmintonMatch.PARAMS.smash_cost + params.stamina_reserve
	if rng.randf() < params.smash_rate and me.stamina >= breath:
		for candidate: Stroke in JUMPED:
			var index := _arrival(path, candidate)
			if index < JUMP_LEAD + 2 or not _reachable(path, candidate, index, me):
				continue
			if absf(path[index].x - BadmintonMatch.NET_X) <= (KILL_RANGE if candidate == Stroke.KILL else SMASH_RANGE):
				return candidate
	var drop := rng.randf() < params.drop_rate * (2.0 if _rival_deep else 0.5)
	var lift := _arrival(path, Stroke.LIFT)
	var lift_ok := lift >= 0 and _reachable(path, Stroke.LIFT, lift, me)
	var low: Stroke = Stroke.LIFT
	if lift_ok and drop and absf(path[lift].x - BadmintonMatch.NET_X) <= NET_PLAY - 6.0:
		low = Stroke.NET_SHOT
	if lift_ok and rng.randf() < params.lift_rate:
		return low
	var over := Stroke.CLEAR if rng.randf() < params.clear_share else Stroke.DRIVE
	if drop:
		over = Stroke.DROP
	for candidate: Stroke in [over, Stroke.DRIVE if over == Stroke.CLEAR else Stroke.CLEAR]:
		var index := _arrival(path, candidate)
		if index >= 0 and _reachable(path, candidate, index, me):
			return candidate
	return low if lift_ok else Stroke.SCRAMBLE


## The index in `path` at which the falling shuttle is at the height of `kind`'s contact, or -1.
func _arrival(path: PackedVector2Array, kind: Stroke) -> int:
	var spot: Vector2 = SPOTS[kind]
	var row := BadmintonMatch.FLOOR + BadmintonPlayer.CHEST.y + spot.y - (JUMP_RISE if kind in JUMPED else 0.0)
	for i in range(1, path.size()):
		if path[i].y >= row and path[i - 1].y < row:
			return i
	return -1


## Where it stands for `kind` when the shuttle is at path[index] (its read of it).
func _spot(path: PackedVector2Array, kind: Stroke, index: int) -> float:
	var spot: Vector2 = SPOTS[kind]
	return clampf(path[index].x + _error - side * spot.x, _low, _high)


func _reachable(path: PackedVector2Array, kind: Stroke, index: int, me: BadmintonPlayer, spare: int = SPARE_TICKS) -> bool:
	var spot_x := path[index].x + _error - side * (SPOTS[kind] as Vector2).x
	if spot_x < _low - 4.0 or spot_x > _high + 4.0:
		return false
	var per_tick := BadmintonMatch.PARAMS.run_speed * params.speed * BadmintonFlight.DT
	var lead := JUMP_LEAD if kind in JUMPED else 0
	var run := ceili(maxf(absf(spot_x - me.feet.x) - 4.0, 0.0) / per_tick)
	if kind in JUMPED and jump_on < 0 and stroke == kind:
		# Already in the air for it.
		return run <= index
	return run + spare <= index - lead


## A shuttle that a swing begun now would meet with the racket.
func _in_reach(sim: BadmintonMatch, me: BadmintonPlayer) -> bool:
	var ahead := BadmintonFlight.path(sim.shuttle, sim.velocity, sim.params, BadmintonMatch.FLOOR, sim.params.windup_ticks + 2)
	var at := ahead[ahead.size() - 1]
	var rel := Vector2((at.x - me.chest().x) * side, at.y - me.chest().y)
	return rel.length() <= sim.params.reach_max and rel.x > -10.0


## The way (+1 right, -1 left) a slide begun now would come under the shuttle before it is down, or 0 when none would.
func _slide_way(sim: BadmintonMatch, me: BadmintonPlayer) -> int:
	var rules := sim.params
	var ahead := BadmintonFlight.path(sim.shuttle, sim.velocity, rules, BadmintonMatch.FLOOR, rules.slide_ticks)
	if ahead.is_empty():
		return 0
	var way := 1 if ahead[ahead.size() - 1].x > me.feet.x else -1
	var per_tick := rules.slide_speed * BadmintonFlight.DT
	for i in ahead.size():
		var chest_x := clampf(me.feet.x + way * per_tick * (i + 1), _low, _high)
		var rel := Vector2(ahead[i].x - chest_x, ahead[i].y - me.chest().y)
		if rel.y > 0.0 and rel.length() <= rules.slide_reach - 8.0 and rel.x * way > -6.0:
			return way
	return 0


## The keys that run toward `x`, at its share of full speed.
func _walk(me: BadmintonPlayer, x: float) -> int:
	var gap := x - me.feet.x
	if absf(gap) < 4.0:
		return 0
	_move_budget += params.speed
	if _move_budget < 1.0:
		return 0
	_move_budget -= 1.0
	return Keys.RIGHT if gap > 0.0 else Keys.LEFT
