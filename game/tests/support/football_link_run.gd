class_name FootballLinkRun
extends RefCounted
## One whole online football match over simulated links with a fixed seed: the server and both clients, each client
## with its own link up and down, at one 60 Hz tick each. Both players run, jump and kick by a script that does not
## look at the match, so two versions of the netcode get exactly the same keys. It counts how often a snapshot moved
## the player's own athlete.

## A correction larger than this (px) is a visible tug.
const TUG := 8.0
## [name, ticks up, ticks down, jitter, ticks between stalls, ticks of a stall]. The order is always kept, as TCP does.
## 60 Hz ticks are 16.7 ms: 2, 5 and 11 ticks there and back are 33, 83 and 183 ms; the server's turn and the 20 Hz
## snapshots come on top.
const LINKS := [
	["30 ms", 1, 1, 0, 0, 0],
	["90 ms", 3, 2, 0, 0, 0],
	["190 ms", 6, 5, 0, 0, 0],
	["90 ms, jitter", 3, 2, 2, 0, 0],
	["90 ms, 200 ms stalls", 3, 2, 0, 150, 12],
]

var server: FootballServerMatch
var clients: Array[FootballMatchClient] = []
## Corrections of over TUG of the match's state, ticks in which the drawn athlete moved over TUG more than its own
## step, and the largest of the state (px).
var tugs := 0
var drawn_tugs := 0
var largest := 0.0
var live_ticks := 0
var _up: Array[LinkSim] = []
var _down: Array[LinkSim] = []
var _tick := 0
var _script: Array[RandomNumberGenerator] = []
var _mask := [0, 0]
var _until := [0, 0]


func _init(link: Array, rng_seed: int = 5) -> void:
	server = FootballServerMatch.new(7, _receive)
	for seat in 2:
		_up.append(_link(link, int(link[1]), rng_seed * 10 + seat))
		_down.append(_link(link, int(link[2]), rng_seed * 10 + 5 + seat))
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed * 100 + seat
		_script.append(rng)
	server.start("loc_football_pitch", [11, 22], [101, 102], ["An", "Bình"], ["", ""])


static func _link(link: Array, delay: int, rng_seed: int) -> LinkSim:
	var sim := LinkSim.new(delay, int(link[3]), 0.0, true, rng_seed)
	sim.stall_every = int(link[4])
	sim.stall_ticks = int(link[5])
	return sim


func run(ticks: int = 4200) -> FootballLinkRun:
	for i in ticks:
		if server.finished:
			break
		advance()
	return self


func advance() -> void:
	_tick += 1
	for seat in 2:
		var client := clients[seat]
		var own := client.sim.players[seat]
		var phase := client.sim.phase
		var before := own.feet
		var drawn := before + _offset(client)
		for message: Array in _down[seat].deliver(_tick):
			client.on_snapshot(message[0], message[1], message[2])
		var live := phase == FootballMatch.Phase.LIVE and client.sim.phase == phase
		if live:
			live_ticks += 1
			var moved := before.distance_to(own.feet)
			largest = maxf(largest, moved)
			tugs += int(moved > TUG)
		var corrected := own.feet
		client.step(_keys(seat))
		if live:
			# What was drawn moved by more than the player's own step.
			drawn_tugs += int((own.feet + _offset(client) - drawn).distance_to(own.feet - corrected) > TUG)
		for message: Array in _up[seat].deliver(_tick):
			server.input([11, 22][seat], message[0], message[1], message[2])
	server.tick()


static func _offset(client: FootballMatchClient) -> Vector2:
	var offset: Variant = client.get(&"own_offset")
	return offset if offset != null else Vector2.ZERO


## Runs one way for a while, stands now and then, and taps jump and kick on the way.
func _keys(seat: int) -> int:
	var rng := _script[seat]
	if _tick >= int(_until[seat]):
		_until[seat] = _tick + rng.randi_range(8, 45)
		_mask[seat] = [FootballPlayer.Action.LEFT, FootballPlayer.Action.RIGHT, 0][rng.randi_range(0, 2)]
	var tap := rng.randi_range(0, 99)
	return int(_mask[seat]) | (FootballPlayer.Action.JUMP if tap < 3 else 0) | (FootballPlayer.Action.KICK if tap > 97 else 0)


func _receive(peer: int, kind: StringName, payload: Array) -> void:
	var seat := 0 if peer == 11 else 1
	if kind == &"started":
		var client := FootballMatchClient.new(payload[0], payload[1])
		client.send_input = func(seq: int, tick: int, keys: PackedInt32Array) -> void:
			_up[seat].send(_tick, [seq, tick, keys])
		clients.append(client)
	else:
		_down[seat].send(_tick, payload)
