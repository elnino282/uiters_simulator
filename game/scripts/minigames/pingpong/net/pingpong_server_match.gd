class_name PingpongServerMatch
extends RefCounted
## PD-114. One authoritative game. Wall ticks continue through countdowns and held seats.
## Only a serve is held: when a seat drops while the ball is in play, the ball is played out without its paddle and
## the match waits at the next serve, so a dropped connection cannot freeze a lost ball. The same goes for the
## countdown of a seat that is back before that.
const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")
const COUNTDOWN := 180
## A seat's longest absence, and how long it may hold up one match in all, countdowns of its returns included (ticks).
const HOLD := 1800
const HOLD_TOTAL := 3600
const SERVE := 900
## Inputs of a seat that wait for their tick. The network bunches them: with none waiting the paddle stands still for
## a tick in the middle of a swing, so CUSHION of them are left waiting once a late one has made them wait. More than
## that is only delay: it is given up when the paddle rests or has no ball to meet, and past QUEUE_LIMIT at once.
const CUSHION := 2
const QUEUE_LIMIT := 6
## A paddle that lost more samples than this in a row did not swing from where it was: it is simply elsewhere now.
const GAP := 3
## Where the paddle of a seat that dropped in a rally goes: out of the ball's way.
const ASIDE := Vector2(1.2, 0.15)

var game: PingpongMatch
var round_id: int
var countdown := COUNTDOWN
var remaining := SERVE
var away: Array[int] = [0, 0]
## What each seat has left of HOLD_TOTAL.
var patience: Array[int] = [HOLD_TOTAL, HOLD_TOTAL]
var missed: Array[int] = [0, 0]
var ack: Array[int] = [0, 0]
var last: Array[int] = [PingpongInput.pack(0.0, 1.57), PingpongInput.pack(0.0, 1.57)]
var queues: Array[Array] = [[], []]
var cancelled := false
var ending := ""
var point_reason: StringName
var frame := 0
var fresh: Array[bool] = [true, true]
## Samples of each seat given up since the last one played.
var skipped: Array[int] = [0, 0]
var hits := PackedFloat32Array()
var snapshot_due := false


func _init(id: int, first: int) -> void:
	round_id = id
	game = PingpongMatch.new(PARAMS, first)
	game.point_scored.connect(_on_point)  # not a lambda: `game` would hold it and it `self`, and no match would ever be freed


func _on_point(_seat: int, reason: StringName) -> void:
	point_reason = reason
	snapshot_due = true


## Whether `match_now` stands still, for an absence or a countdown (the client asks the same): only before a serve.
static func holds(match_now: PingpongMatch, starts_in: int, gone: int) -> bool:
	return (starts_in > 0 or gone > 0) and match_now.phase == PingpongMatch.Phase.SERVE


func holding() -> bool:
	return holds(game, countdown, away.max())


func input(seat: int, seq: int, tick: int, paddle: int) -> void:
	if holding() or away[seat] > 0 or game.is_over() or tick > game.tick + 60:
		return
	if tick < game.tick - 60:
		# From a client that still catches up after a stall: what it sends next does not go on from the last place.
		fresh[seat] = true
		return
	var queue := queues[seat]
	var high := ack[seat] if queue.is_empty() else int(queue.back().x)
	if seq <= high or seq > high + 600 or paddle < 0 or paddle >= PingpongInput.FRESH * 2:
		return
	queue.append(Vector2i(seq, paddle))
	_trim(seat, QUEUE_LIMIT)


## Gives up the oldest waiting inputs of `seat` past `limit`.
func _trim(seat: int, limit: int) -> void:
	var queue := queues[seat]
	while queue.size() > limit:
		var dropped: Vector2i = queue.pop_front()
		skipped[seat] += 1
		if PingpongInput.is_fresh(dropped.y) or skipped[seat] > GAP:
			# Keep a finger landing or menu return from becoming a swipe.
			var next: Vector2i = queue[0]
			next.y |= PingpongInput.FRESH
			queue[0] = next


## Whether the paddle of `seat` has a ball to meet: its own serve, or one on its way to it.
func _needed(seat: int) -> bool:
	return game.server == seat if game.phase == PingpongMatch.Phase.SERVE \
			else game.phase == PingpongMatch.Phase.RALLY and game.rules.striker != seat


func _next(seat: int) -> int:
	if not _needed(seat):
		_trim(seat, CUSHION + 1)
	var queue := queues[seat]
	if queue.is_empty():
		return last[seat]
	var sample: Vector2i = queue.pop_front()
	# A sample that only repeats the place already held is not worth its wait. Never skip a landing or a swing.
	while not fresh[seat] and sample.y == last[seat] and queue.size() > CUSHION:
		sample = queue.pop_front()
	if fresh[seat]:
		sample.y |= PingpongInput.FRESH
		fresh[seat] = false
	skipped[seat] = 0
	last[seat] = sample.y & ~PingpongInput.FRESH
	ack[seat] = sample.x
	return sample.y


func drop(seat: int) -> void:
	# What is left has to do for the countdown of the return, too.
	var most := patience[seat] - COUNTDOWN
	if most <= 0:
		forfeit(seat, "Mất kết nối quá nhiều lần")
		return
	away[seat] = mini(HOLD, most)
	queues[seat] = [Vector2i(ack[seat], PingpongInput.pack(ASIDE.x, ASIDE.y, true))]


## The seat is back with a new connection, whose inputs count from one again. Its countdown holds the match up too, so
## coming back again and again is no way around HOLD_TOTAL.
func resume(seat: int) -> void:
	away[seat] = 0
	countdown = COUNTDOWN
	patience[seat] -= COUNTDOWN
	ack[seat] = 0
	queues[seat].clear()
	fresh[seat] = true


func forfeit(seat: int, why: String) -> void:
	if not game.is_decided():
		ending = why
	game.forfeit(seat)


func step() -> void:
	if game.is_over() or cancelled:
		return
	frame += 1
	hits.clear()
	snapshot_due = frame % 3 == 0 or away.max() == HOLD or countdown == 1
	for seat in 2:
		if away[seat] > 0:
			away[seat] -= 1
			patience[seat] -= 1
			if away[seat] == 0:
				if away[1 - seat] > 0 and not game.is_decided():
					cancelled = true
				else:
					forfeit(seat, "Hết thời gian nối lại")
				return
	if holding():
		# Nobody's paddle counts now, and the first place it is seen at afterwards is not a swing.
		for seat in 2:
			queues[seat].clear()
			fresh[seat] = true
		if away.max() == 0:
			countdown -= 1
		return
	var serving := game.phase == PingpongMatch.Phase.SERVE
	game.step(_next(0), _next(1))
	if not game.sim.hits.is_empty():
		# Do not wait for the next 20 Hz update for an impact or a point.
		hits.append_array(game.sim.hits)
		snapshot_due = true
	if serving:
		var seat := game.server
		if game.phase != PingpongMatch.Phase.SERVE:
			missed[seat] = 0
		else:
			remaining -= 1
			if remaining <= 0:
				game.expire_serve()
				missed[seat] += 1
				if missed[seat] >= 2:
					forfeit(seat, "Hai lần quá giờ giao bóng")
	if game.phase != PingpongMatch.Phase.SERVE:
		remaining = SERVE


func snapshot(seat: int) -> Dictionary:
	return {"id": round_id, "frame": frame, "ack": ack[seat], "state": game.snapshot(),
			"countdown": countdown, "remaining": remaining, "away": away.duplicate(),
			"reason": point_reason, "hits": hits.duplicate()}
