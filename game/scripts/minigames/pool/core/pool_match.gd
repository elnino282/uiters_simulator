class_name PoolMatch
extends RefCounted
## One game of 8-ball between two seats (PD-102): the table (PoolSim), the rules (PoolRules), whose turn it is, the
## cue ball in hand, the shot clock and giving up. step() is one tick of 60 Hz. No node, no random number, no clock:
## the screen, the computer player, the server and the tests all drive this one class.
##
## A turn: the seat whose turn it is may move the cue ball while it has it in hand (place_cue), then shoots (shoot).
## The balls run (MOVING) until they rest, the shot is judged, the table settles for a moment (SETTLE) and the next
## turn begins (AIM), or the game is over (FINISHED).
##
## Practice (`practice`): one player alone at the table. No turn passes, no shot is a foul, no group is taken and the
## game never ends; a pocketed cue ball comes back in hand, and the fifteen are racked again when the last one is
## down or when the player asks (rerack). Only played on the device: `practice` is not part of the snapshot.

enum Phase { AIM, MOVING, SETTLE, FINISHED }

## What happened, for the screen and the sounds: `kind` with two numbers.
##   shot (seat, power) · pot (ball, pocket) · foul (seat, PoolRules.Foul) · groups (seat, its group)
##   respot (ball, 0) · turn (seat, 1 with the cue ball in hand) · forfeit (seat, 0) · win (seat, PoolRules.Ending)
##   rack (0, 0): the balls of a practice table were racked again
signal event(kind: StringName, a: int, b: int)

const TABLE: PoolTable = preload("res://data/minigames/pool/table.tres")
const PARAMS: PoolParams = preload("res://data/minigames/pool/match.tres")
const Group = PoolRules.Group
const Foul = PoolRules.Foul
const STAT_KEYS: Array[StringName] = [&"shots", &"potted", &"fouls", &"best_run"]

var table: PoolTable
var params: PoolParams
var sim: PoolSim
var trace := PoolTrace.new()
var phase := Phase.AIM
var turn: int = 0
## The opening shot has not been played yet: the cue ball goes behind the head string.
var breaking: bool = true
## The seat whose turn it is may put the cue ball down where it likes.
var in_hand: bool = true
## Each seat's group (PoolRules.Group; NONE while the table is open).
var groups := PackedInt32Array([Group.NONE, Group.NONE])
## Shots played so far; a shot sent for another number is stale.
var shot_no: int = 0
## Whether the shot clock runs (online).
var timed: bool = false
var clock_left: int = 0
## The clock stands still (a dropped player's seat is held, PD-103).
var clock_paused: bool = false
## Shot clocks each seat has let run out in a row.
var timeouts := PackedInt32Array([0, 0])
var settle_left: int = 0
var shot_ticks: int = 0
var ticks: int = 0
var winner: int = -1
var ending := PoolRules.Ending.NONE
## The foul of the last shot (Foul.NONE: a clean one) and who played it.
var last_foul := Foul.NONE
var last_shooter: int = -1
## Where the seat whose turn it is points the cue (PoolShot angle steps), for the other player's screen.
var aim_angle: int = 0
## Balls the seat at the table has potted in this visit.
var run: int = 0
var stats: Array[Dictionary] = []
## One player alone: no turns, no fouls, no end.
var practice: bool = false
var _rack_seed: int = 0


func _init(layout: PoolTable = TABLE, tuning: PoolParams = PARAMS, rack_seed: int = 0, breaker: int = 0,
		with_clock: bool = false, alone: bool = false) -> void:
	practice = alone
	_rack_seed = rack_seed
	table = layout.build()
	params = tuning
	sim = PoolSim.new(table, params)
	sim.rack(rack_seed)
	turn = breaker
	timed = with_clock
	clock_left = params.shot_clock_ticks
	for seat in 2:
		var record: Dictionary = {}
		for key in STAT_KEYS:
			record[key] = 0
		stats.append(record)


func step() -> void:
	ticks += 1
	match phase:
		Phase.AIM:
			if timed and not clock_paused and params.shot_clock_ticks > 0:
				clock_left -= 1
				if clock_left <= 0:
					_time_out()
		Phase.MOVING:
			sim.step()
			trace.absorb(sim.hits)
			for at in range(0, sim.hits.size(), PoolSim.HIT_SIZE):
				if sim.hits[at] == PoolSim.HIT_POCKET:
					event.emit(&"pot", sim.hits[at + 1], sim.hits[at + 2])
			shot_ticks += 1
			if sim.is_at_rest() or shot_ticks >= params.shot_tick_cap:
				sim.halt()
				_judge()
		Phase.SETTLE:
			settle_left -= 1
			if settle_left <= 0:
				_begin_turn()


## Whether `seat` may put the cue ball down at `at` now.
func can_place_cue(seat: int, at: Vector2) -> bool:
	if phase != Phase.AIM or seat != turn or not in_hand:
		return false
	at = PoolSim._on_grid(at)
	if breaking and at.x > table.head_x():
		return false
	return sim.can_place(PoolSim.CUE, at)


func place_cue(seat: int, at: Vector2) -> bool:
	if not can_place_cue(seat, at):
		return false
	return sim.place(PoolSim.CUE, at)


func set_aim(seat: int, angle: int) -> void:
	if phase == Phase.AIM and seat == turn:
		aim_angle = posmod(angle, PoolShot.TURN)


func can_shoot(seat: int) -> bool:
	return phase == Phase.AIM and seat == turn and sim.on_table(PoolSim.CUE)


func shoot(seat: int, shot: PoolShot) -> bool:
	if not can_shoot(seat):
		return false
	sim.strike(shot)
	trace.clear()
	aim_angle = shot.angle
	phase = Phase.MOVING
	shot_ticks = 0
	shot_no += 1
	in_hand = false
	timeouts[seat] = 0
	last_shooter = seat
	last_foul = Foul.NONE
	stats[seat][&"shots"] += 1
	event.emit(&"shot", seat, shot.power)
	return true


## `seat`'s group has no ball left on the table: the 8 is its ball.
func cleared(seat: int) -> bool:
	return groups[seat] != Group.NONE and PoolRules.left(sim, groups[seat] as Group) == 0


## Whether the seat whose turn it is may meet `ball` first.
func may_hit(ball: int) -> bool:
	if practice:
		return sim.on_table(ball)
	return sim.on_table(ball) and PoolRules.may_hit(ball, groups[turn] as Group, cleared(turn), breaking)


## The balls the seat whose turn it is may meet first.
func targets() -> PackedInt32Array:
	var list := PackedInt32Array()
	for ball in range(1, PoolSim.BALLS):
		if may_hit(ball):
			list.append(ball)
	return list


## Balls of `seat`'s group still on the table (7 while the table is open).
func left(seat: int) -> int:
	return 7 if groups[seat] == Group.NONE else PoolRules.left(sim, groups[seat] as Group)


## Balls `seat` has to its name: its group's potted ones, and the 8 when it won with it.
func score_of(seat: int) -> int:
	var potted := 7 - left(seat) if groups[seat] != Group.NONE else 0
	return potted + int(winner == seat and ending == PoolRules.Ending.EIGHT)


## Racks the fifteen again on a practice table at rest; the cue ball is in hand behind the head string.
func rerack(rack_seed: int) -> bool:
	if not practice or phase != Phase.AIM:
		return false
	_rack_seed = rack_seed
	sim.rack(rack_seed)
	trace.clear()
	breaking = true
	in_hand = true
	run = 0
	aim_angle = 0
	event.emit(&"rack", 0, 0)
	return true


## Object balls still on the table.
func balls_left() -> int:
	var count := 0
	for ball in range(1, PoolSim.BALLS):
		count += int(sim.on_table(ball))
	return count


func _judge() -> void:
	var seat := turn
	if practice:
		var down := 0
		for ball in trace.potted:
			down += int(ball != PoolSim.CUE)
		stats[seat][&"potted"] += down
		run = run + down if down > 0 and sim.on_table(PoolSim.CUE) else 0
		stats[seat][&"best_run"] = maxi(stats[seat][&"best_run"], run)
		in_hand = not sim.on_table(PoolSim.CUE)
		breaking = false
		phase = Phase.SETTLE
		settle_left = params.settle_ticks
		return
	var group := groups[seat] as Group
	var dropped := 0
	var of_group := 0
	for ball in trace.potted:
		if ball != PoolSim.CUE and ball != PoolSim.EIGHT:
			dropped += 1
		if group != Group.NONE and PoolRules.group_of(ball) == group:
			of_group += 1
	# The group was cleared before this shot when none is left now and none dropped in it.
	var was_cleared := group != Group.NONE and PoolRules.left(sim, group) + of_group == 0
	var verdict := PoolRules.judge(group, was_cleared, breaking, trace)
	last_foul = verdict.foul
	stats[seat][&"potted"] += dropped
	if verdict.foul != Foul.NONE:
		stats[seat][&"fouls"] += 1
		event.emit(&"foul", seat, verdict.foul)
	if verdict.respot_eight:
		sim.potted[PoolSim.EIGHT] = 0
		sim.place(PoolSim.EIGHT, sim.free_spot(PoolSim.EIGHT, table.foot_spot()))
		event.emit(&"respot", PoolSim.EIGHT, 0)
	if verdict.outcome != PoolRules.Outcome.NONE:
		_finish(seat if verdict.outcome == PoolRules.Outcome.WIN else 1 - seat, verdict.ending)
		return
	if verdict.takes != Group.NONE:
		groups[seat] = verdict.takes
		groups[1 - seat] = PoolRules.other(verdict.takes)
		event.emit(&"groups", seat, verdict.takes)
	if verdict.again:
		run += dropped
		stats[seat][&"best_run"] = maxi(stats[seat][&"best_run"], run)
	else:
		run = 0
		turn = 1 - seat
	in_hand = verdict.foul != Foul.NONE
	breaking = false
	phase = Phase.SETTLE
	settle_left = params.settle_ticks


func _begin_turn() -> void:
	phase = Phase.AIM
	clock_left = params.shot_clock_ticks
	if not sim.on_table(PoolSim.CUE):
		# A scratched cue ball comes back on the head spot (or the nearest free place); its player may move it.
		sim.potted[PoolSim.CUE] = 0
		sim.place(PoolSim.CUE, sim.free_spot(PoolSim.CUE, Vector2(table.head_x(), table.height * 0.5), Vector2.LEFT))
	if practice and balls_left() == 0:
		rerack(_rack_seed + 1)
	event.emit(&"turn", turn, int(in_hand))


func _time_out() -> void:
	var seat := turn
	timeouts[seat] += 1
	last_foul = Foul.TIMEOUT
	last_shooter = seat
	stats[seat][&"fouls"] += 1
	event.emit(&"foul", seat, Foul.TIMEOUT)
	if timeouts[seat] >= params.timeouts_to_forfeit:
		forfeit(seat)
		return
	run = 0
	turn = 1 - seat
	in_hand = true
	_begin_turn()


func _finish(seat: int, why: PoolRules.Ending) -> void:
	winner = seat
	ending = why
	phase = Phase.FINISHED
	sim.halt()
	event.emit(&"win", winner, why)


## `seat` gives the game up (it left, or let the clock run out too often): the other seat wins.
func forfeit(seat: int) -> void:
	if phase == Phase.FINISHED:
		return
	event.emit(&"forfeit", seat, 0)
	_finish(1 - seat, PoolRules.Ending.FORFEIT)


func copy_state_from(source: PoolMatch) -> void:
	sim.copy_state_from(source.sim)
	trace.copy_from(source.trace)
	phase = source.phase
	turn = source.turn
	breaking = source.breaking
	in_hand = source.in_hand
	groups = source.groups.duplicate()
	shot_no = source.shot_no
	timed = source.timed
	clock_left = source.clock_left
	clock_paused = source.clock_paused
	timeouts = source.timeouts.duplicate()
	settle_left = source.settle_left
	shot_ticks = source.shot_ticks
	ticks = source.ticks
	winner = source.winner
	ending = source.ending
	last_foul = source.last_foul
	last_shooter = source.last_shooter
	aim_angle = source.aim_angle
	run = source.run
	practice = source.practice
	_rack_seed = source._rack_seed
	for seat in 2:
		stats[seat] = source.stats[seat].duplicate()


## The whole state, bit for bit (PD-103): a match restored from it steps exactly as this one does. The rules' state
## comes first and is small; the balls follow.
func snapshot() -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_u8(phase)
	buffer.put_u8(turn)
	buffer.put_u8(int(breaking) | int(in_hand) << 1 | int(timed) << 2 | int(clock_paused) << 3)
	for seat in 2:
		buffer.put_8(groups[seat])
		buffer.put_u8(timeouts[seat])
		for key in STAT_KEYS:
			buffer.put_u16(stats[seat][key])
	for value: int in [shot_no, clock_left, settle_left, shot_ticks, ticks, aim_angle, run]:
		buffer.put_32(value)
	buffer.put_8(winner)
	buffer.put_u8(ending)
	buffer.put_u8(last_foul)
	buffer.put_8(last_shooter)
	trace.write(buffer)
	sim.write(buffer)
	return buffer.data_array


func restore(bytes: PackedByteArray) -> void:
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = bytes
	phase = buffer.get_u8() as Phase
	turn = buffer.get_u8()
	var flags := buffer.get_u8()
	breaking = bool(flags & 1)
	in_hand = bool(flags & 2)
	timed = bool(flags & 4)
	clock_paused = bool(flags & 8)
	for seat in 2:
		groups[seat] = buffer.get_8()
		timeouts[seat] = buffer.get_u8()
		for key in STAT_KEYS:
			stats[seat][key] = buffer.get_u16()
	shot_no = buffer.get_32()
	clock_left = buffer.get_32()
	settle_left = buffer.get_32()
	shot_ticks = buffer.get_32()
	ticks = buffer.get_32()
	aim_angle = buffer.get_32()
	run = buffer.get_32()
	winner = buffer.get_8()
	ending = buffer.get_u8() as PoolRules.Ending
	last_foul = buffer.get_u8() as Foul
	last_shooter = buffer.get_8()
	trace.read(buffer)
	sim.read(buffer)
