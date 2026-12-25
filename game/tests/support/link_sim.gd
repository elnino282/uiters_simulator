class_name LinkSim
extends RefCounted
## A network link for the netcode tests (G9): messages sent at one tick arrive `delay_ticks` later, a little sooner
## or later by up to `jitter_ticks`, and some are lost. Seeded, so a test repeats exactly. A reliable link loses
## nothing and keeps the order (like the game's WebSocket, which is TCP: loss there shows as a late burst). With
## `stall_every` set the link also stands still for `stall_ticks` once in every so many ticks, and what should have
## arrived meanwhile comes in one burst at the end.

var delay_ticks: int = 6
var jitter_ticks: int = 0
## Share of messages lost (0 to 1); ignored when `reliable`.
var loss: float = 0.0
var reliable: bool = false
## 0: the link never stalls.
var stall_every: int = 0
var stall_ticks: int = 0
var sent: int = 0
var lost: int = 0
var rng := RandomNumberGenerator.new()
## [arrival tick, order, payload], kept sorted on delivery.
var _queue: Array = []
var _last_arrival: int = 0


func _init(delay: int, jitter: int = 0, loss_rate: float = 0.0, is_reliable: bool = false, rng_seed: int = 1) -> void:
	delay_ticks = delay
	jitter_ticks = jitter
	loss = loss_rate
	reliable = is_reliable
	rng.seed = rng_seed


func send(now_tick: int, payload: Variant) -> void:
	sent += 1
	if not reliable and rng.randf() < loss:
		lost += 1
		return
	var arrival := now_tick + delay_ticks + (rng.randi_range(-jitter_ticks, jitter_ticks) if jitter_ticks > 0 else 0)
	if stall_every > 0 and arrival % stall_every < stall_ticks:
		arrival += stall_ticks - arrival % stall_every
	if reliable:
		arrival = maxi(arrival, _last_arrival)  # in order
		_last_arrival = arrival
	_queue.append([arrival, sent, payload])


## The payloads that have arrived by `now_tick`, in arrival order.
func deliver(now_tick: int) -> Array:
	var due: Array = []
	var rest: Array = []
	for entry: Array in _queue:
		if int(entry[0]) <= now_tick:
			due.append(entry)
		else:
			rest.append(entry)
	_queue = rest
	due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	return due.map(func(entry: Array) -> Variant: return entry[2])
