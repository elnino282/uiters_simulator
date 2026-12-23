class_name PingpongMatch
extends RefCounted
## A table-tennis match (PD-104): two paddles, the ball, the rules and the score, one step() a 60 Hz tick with each
## seat's input (PingpongInput). No node, no random number, no clock, so the computer can try a ball on a copy
## (copy_state_from) and a server could run the same match from the same inputs.
## SERVE: the ball waits over the server's half, following the server's paddle from side to side, until that
## paddle swings through it. RALLY: the ball flies and PingpongRules reads what it does; only the receiver's paddle
## meets it, and only once it has bounced on the receiver's half (no volley at the net). POINT: the point is given,
## the ball goes where it goes, and after `point_pause_ticks` the next serve is set, or the match is FINISHED.

signal point_scored(seat: int, reason: StringName)
signal finished(winner: int)

enum Phase { SERVE, RALLY, POINT, FINISHED }

## Why a point was given.
const DOUBLE_BOUNCE := &"double_bounce"
const OWN_HALF := &"own_half"
const OUT := &"out"
const WINNER := &"winner"
const TIMEOUT := &"timeout"
const FORFEIT := &"forfeit"
const STAT_KEYS: PackedStringArray = ["strokes", "winners", "errors", "best_rally"]

var params: PingpongParams
var sim: PingpongSim
var rules: PingpongRules
var paddles: Array[PingpongPaddle] = []
var phase: Phase = Phase.SERVE
var score: Array[int] = [0, 0]
var server: int = 0
## Who served the first point.
var first_server: int = 0
var winner: int = -1
var tick: int = 0
## Ticks left of the pause after a point.
var pause_ticks: int = 0
## Per seat: strokes played, points won with the ball (winners), points given away (errors), longest rally.
var stats: Array[Dictionary] = []


func _init(match_params: PingpongParams, serves_first: int = 0) -> void:
	params = match_params
	sim = PingpongSim.new(params)
	rules = PingpongRules.new(params)
	paddles = [PingpongPaddle.new(0, params), PingpongPaddle.new(1, params)]
	for seat in 2:
		var row := {}
		for key in STAT_KEYS:
			row[key] = 0
		stats.append(row)
	first_server = serves_first
	server = serves_first
	_set_serve()


## One tick with the input of seat 0 and of seat 1.
func step(input0: int, input1: int) -> void:
	tick += 1
	paddles[0].apply(input0)
	paddles[1].apply(input1)
	match phase:
		Phase.SERVE:
			sim.place(serve_spot())
			sim.step(paddles, server)
			_read_events()
		Phase.RALLY:
			var able: Array[PingpongPaddle] = []
			for paddle in paddles:
				if rules.may_strike(paddle.seat):
					able.append(paddle)
			sim.step(able)
			_read_events()
		Phase.POINT:
			sim.step([])
			pause_ticks -= 1
			if pause_ticks <= 0:
				_next_point()
		Phase.FINISHED:
			sim.step([])


## Where the ball waits for the serve: over the server's half, beside the server's paddle (at `paddle`).
func serve_spot(paddle: Vector3 = paddles[server].position) -> Vector3:
	var x := clampf(paddle.dot(PingpongParams.right(server)), -params.serve_reach_x, params.serve_reach_x)
	var spot := params.seat_point(server, x, params.serve_depth)
	return Vector3(spot.x, params.serve_height, spot.z)


## Serves the waiting ball as a paddle moving at `swing` would, wherever the server's paddle is (the drill's feeder).
func feed(swing: Vector3) -> void:
	if phase != Phase.SERVE:
		return
	var out := sim.stroke(server, sim.position, Vector3.ZERO, Vector3.ZERO, swing, true)
	sim.velocity = sim.snap_speed(out[0])
	sim.spin = out[1]
	phase = Phase.RALLY
	rules.struck(server)


## Only online play has a serve clock.
func expire_serve() -> void:
	if phase == Phase.SERVE:
		_give_point(1 - server, TIMEOUT)


## `seat` gives the match up; one that the last point decided already ends by its score.
func forfeit(seat: int) -> void:
	if phase == Phase.FINISHED:
		return
	if is_decided():
		_next_point()
		return
	winner = 1 - seat
	phase = Phase.FINISHED
	point_scored.emit(winner, FORFEIT)
	finished.emit(winner)


func is_over() -> bool:
	return phase == Phase.FINISHED


## Whether the score ends the match (its last pause may still run).
func is_decided() -> bool:
	return params.decides(score[0], score[1]) or params.decides(score[1], score[0])


## The whole state, as plain values.
func snapshot() -> Array:
	return [phase, score.duplicate(), server, first_server, winner, tick, pause_ticks, sim.snapshot(), rules.snapshot(),
			paddles[0].snapshot(), paddles[1].snapshot(), stats.duplicate(true)]


func restore(state: Array) -> void:
	phase = state[0]
	score.assign(state[1])
	server = state[2]
	first_server = state[3]
	winner = state[4]
	tick = state[5]
	pause_ticks = state[6]
	sim.restore(state[7])
	rules.restore(state[8])
	paddles[0].restore(state[9])
	paddles[1].restore(state[10])
	stats.assign((state[11] as Array).duplicate(true))


## Takes the state of `other` (a match on the same params), without its listeners.
func copy_state_from(other: PingpongMatch) -> void:
	restore(other.snapshot())


func _read_events() -> void:
	var events := sim.events
	for at in range(0, events.size(), PingpongSim.EVENT_SIZE):
		if phase == Phase.POINT or phase == Phase.FINISHED:
			return
		var seat := events[at + 1]
		var won := PingpongRules.NOBODY
		var reason := WINNER
		match events[at]:
			PingpongSim.Event.PADDLE:
				if phase == Phase.SERVE:
					phase = Phase.RALLY
				stats[seat].strokes += 1
				rules.struck(seat)
			PingpongSim.Event.TABLE:
				won = rules.bounced(seat)
				reason = DOUBLE_BOUNCE if won == rules.striker else OWN_HALF
			PingpongSim.Event.FLOOR, PingpongSim.Event.OUT:
				won = rules.lost()
				reason = WINNER if won == rules.striker else OUT
		if won != PingpongRules.NOBODY:
			_give_point(won, reason)


func _give_point(seat: int, reason: StringName) -> void:
	score[seat] += 1
	if seat == rules.striker:
		stats[seat].winners += 1
	else:
		stats[1 - seat].errors += 1
	for each in 2:
		stats[each].best_rally = maxi(stats[each].best_rally, rules.strokes)
	phase = Phase.POINT
	pause_ticks = params.point_pause_ticks
	point_scored.emit(seat, reason)


func _next_point() -> void:
	for seat in 2:
		if params.decides(score[seat], score[1 - seat]):
			winner = seat
			phase = Phase.FINISHED
			finished.emit(seat)
			return
	server = params.server_at(first_server, score[0], score[1])
	_set_serve()


func _set_serve() -> void:
	phase = Phase.SERVE
	rules.begin()
	sim.place(serve_spot())
