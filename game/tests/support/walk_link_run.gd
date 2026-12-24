class_name WalkLinkRun
extends RefCounted
## One player walking on the campus as another one sees it, over simulated links with a fixed seed and at 1 ms steps:
## the sender's NetClient decides when a position is due, the server's frame takes it in and replicates it on change at
## most every 50 ms (RemotePlayer's delta_interval), and the receiver's RemotePlayer draws it at 60 frames a second.
## Each machine has its own clock. The player walks to the right at `speed` and stands now and then, so where it is
## drawn says when it was there: the visible delay. A walking frame whose step is not that of steady walking (more than
## 1 px off) is uneven. The server cuts a step that is longer than the distance budget (NetMovementRules).

const FRAME := 1000.0 / 60.0
## [name, ms up, ms down, jitter (ms), ms between stalls, ms of a stall]. The order is always kept, as TCP does.
const LINKS := [
	["30 ms", 15, 15, 0, 0, 0],
	["90 ms", 45, 45, 0, 0, 0],
	["190 ms", 95, 95, 0, 0, 0],
	["90 ms, jitter", 45, 45, 30, 0, 0],
	["90 ms, 200 ms stalls", 45, 45, 0, 2500, 200],
]
## Frames before this (ms) do not count: the receiver is getting to know the link.
const WARM_UP := 6000

var node: RemotePlayer
var walking_frames := 0
var uneven := 0
var largest_step := 0.0
## Mean time (ms) between the player being somewhere and being drawn there.
var delay := 0.0
## How far the server ever held the player behind what it sent (px).
var held_back := 0.0
var _speed := NetMovementRules.MAX_SPEED
var _path := PackedFloat32Array()
## Where each walk begins and ends (px).
var _walks: Array[Vector2] = []


func _init(tree: SceneTree, link: Array, rng_seed: int = 1, seconds: int = 60, speed: float = NetMovementRules.MAX_SPEED) -> void:
	_speed = speed
	_plan(rng_seed, seconds * 1000)
	node = (load("res://scenes/net/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	tree.root.add_child(node)
	node.set_process(false)
	_run(link, rng_seed)
	node.free()


func _plan(rng_seed: int, length: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var x := 0.0
	while _path.size() < length:
		var from := x
		for i in rng.randi_range(1500, 5000):
			x += _speed / 1000.0
			_path.append(x)
		_walks.append(Vector2(from, x))
		for i in rng.randi_range(400, 1500):
			_path.append(x)


func _link(link: Array, one_way: int, rng_seed: int) -> LinkSim:
	var sim := LinkSim.new(one_way, int(link[3]), 0.0, true, rng_seed)
	sim.stall_every = int(link[4])
	sim.stall_ticks = int(link[5])
	return sim


func _run(link: Array, rng_seed: int) -> void:
	var up := _link(link, int(link[1]), rng_seed * 10 + 1)
	var down := _link(link, int(link[2]), rng_seed * 10 + 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed * 10 + 3
	var sender := NetClient.new()
	# The code before protocol 33 has no stamps: then the time of arrival is the snapshot's time.
	var stamped := node.has_method(&"render_time")
	var stamps: Variant = load("res://scripts/net/position_stamp.gd").new() if stamped else null
	var frames := [0.0, 5.0, 9.0]
	var at_server := Vector2.ZERO
	var stamp := 0.0
	var budget := NetMovementRules.MAX_BUDGET
	var last_seen := 0.0
	var replicated := Vector2.ZERO
	var synced := 0
	var drawn := 0.0
	var lag := 0.0
	for t in _path.size():
		if t >= frames[0]:
			frames[0] += FRAME
			var where := Vector2(_path[t], 0)
			if sender._position_due(1.0 / 60.0, where):
				up.send(t, [where, t / 1000.0 + 5000.0])
		if t >= frames[1]:
			frames[1] += FRAME + rng.randf_range(-1.0, 1.0)
			for message: Array in up.deliver(t):
				if stamped and message[0] != at_server:
					stamp = stamps.take(message[1], t / 1000.0 + 100.0)
				budget = NetMovementRules.refill(budget, t / 1000.0 - last_seen)
				last_seen = t / 1000.0
				var accepted := NetMovementRules.reach(at_server, message[0], budget)
				budget -= at_server.distance_to(accepted)
				at_server = accepted
				held_back = maxf(held_back, message[0].x - accepted.x)
			if t - synced >= 50:
				synced = t
				if at_server != replicated:
					replicated = at_server
					down.send(t, [at_server, stamp])
		if t >= frames[2]:
			frames[2] += FRAME
			var now := t / 1000.0 + 7.0
			for message: Array in down.deliver(t):
				if stamped:
					node.call(&"receive", now, message[1], message[0])
				else:
					node.push_snapshot(now, message[0])
			var before := drawn
			drawn = node.sample(node.call(&"render_time", now) if stamped else now - 0.15).x
			if t > WARM_UP and _is_walk(before, drawn):
				walking_frames += 1
				var step := drawn - before
				uneven += int(absf(step - _speed / 60.0) > 1.0)
				largest_step = maxf(largest_step, absf(step))
				lag += t - _path.bsearch(drawn)
	delay = lag / maxi(walking_frames, 1)
	sender.free()


## Both are inside the same walk, away from its ends, where a step may be a part of one.
func _is_walk(before: float, after: float) -> bool:
	for walk in _walks:
		if before > walk.x + 8.0 and before < walk.y - 8.0:
			return true
	return after < before
