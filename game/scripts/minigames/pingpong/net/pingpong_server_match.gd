class_name PingpongServerMatch
extends RefCounted
## PD-114. One authoritative game. Wall ticks continue through countdowns and held seats.
const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")
const COUNTDOWN := 180
const HOLD := 1800
const SERVE := 900
# A 30 FPS browser may send two physics steps together. Older samples in a TCP
# burst must not add a permanent delay to every subsequent swing.
const QUEUE_LIMIT := 2

var game: PingpongMatch
var round_id: int
var countdown := COUNTDOWN
var remaining := SERVE
var away: Array[int] = [0, 0]
var missed: Array[int] = [0, 0]
var ack: Array[int] = [0, 0]
var last: Array[int] = [PingpongInput.pack(0.0, 1.57), PingpongInput.pack(0.0, 1.57)]
var queues: Array[Array] = [[], []]
var cancelled := false
var ending := ""
var point_reason: StringName
var frame := 0
var fresh: Array[bool] = [true, true]
var hits := PackedFloat32Array()
var snapshot_due := false


func _init(id: int, first: int) -> void:
	round_id = id
	game = PingpongMatch.new(PARAMS, first)
	game.point_scored.connect(func(_seat: int, reason: StringName) -> void:
		point_reason = reason
		snapshot_due = true)


func input(seat: int, seq: int, tick: int, paddle: int) -> void:
	if countdown > 0 or away.max() > 0 or game.is_over() or tick > game.tick + 30 or tick < game.tick - 60:
		return
	var queue := queues[seat]
	var high := ack[seat] if queue.is_empty() else int(queue.back().x)
	if seq <= high or seq > high + 600 or paddle < 0 or paddle >= PingpongInput.FRESH * 2:
		return
	if queue.size() >= QUEUE_LIMIT:
		var dropped: Vector2i = queue.pop_front()
		if PingpongInput.is_fresh(dropped.y):
			# Keep a finger landing or menu return from becoming a swipe.
			var next: Vector2i = queue[0]
			next.y |= PingpongInput.FRESH
			queue[0] = next
	queue.append(Vector2i(seq, paddle))


func _next(seat: int) -> int:
	if queues[seat].is_empty():
		return last[seat]
	var sample: Vector2i = queues[seat].pop_front()
	# After a stall the first sample may only repeat the position already held.
	# Apply a new move now, but never skip a landing or a distinct swing sample.
	if not fresh[seat] and sample.y == last[seat] and not queues[seat].is_empty():
		sample = queues[seat].pop_front()
	if fresh[seat]:
		sample.y |= PingpongInput.FRESH
		fresh[seat] = false
	last[seat] = sample.y & ~PingpongInput.FRESH
	ack[seat] = sample.x
	return sample.y


func drop(seat: int) -> void:
	away[seat] = HOLD
	for queue in queues:
		queue.clear()


func resume(seat: int) -> void:
	away[seat] = 0
	countdown = COUNTDOWN
	ack = [0, 0]
	fresh = [true, true]


func forfeit(seat: int, why: String) -> void:
	ending = why
	game.forfeit(seat)


func step() -> void:
	if game.is_over() or cancelled:
		return
	frame += 1
	hits.clear()
	snapshot_due = frame % 3 == 0 or away.max() == HOLD or countdown == 1
	if away.max() > 0:
		for seat in 2:
			if away[seat] > 0:
				away[seat] -= 1
				if away[seat] == 0:
					if away[1 - seat] > 0:
						cancelled = true
					else:
						forfeit(seat, "Hết thời gian nối lại")
					return
		return
	if countdown > 0:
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
