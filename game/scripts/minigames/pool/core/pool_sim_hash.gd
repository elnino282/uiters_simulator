class_name PoolSimHash
extends RefCounted
## A fingerprint of the pool simulation on this machine (audit QA-03): does PoolSim give the same table in the browser
## (WASM) as on the Linux server? BREAKS breaks at full power from a fixed seed, each on its own rack, the cue ball
## and the shot drawn as whole numbers (as a shot comes over the wire), each run to rest; the table at rest after each
## one (PoolSim.to_bytes, bit for bit) and the ticks it took go into one SHA-256. Two machines with the same hash run
## those breaks to the same bit; two hashes that differ mean the client corrects its balls by the server's snapshots.
## Measuring only: nothing in a match uses it. pool_physics_test prints it (`-- --hash` prints only it); in the Web
## build `uitersPoolSimHash()` in the browser's console prints it (docs/NETWORK_DEV.md).

const BREAKS := 100
const SEED := 20261211
## Ticks by which every break has come to rest.
const REST_TICKS := 900
const TABLE: PoolTable = preload("res://data/minigames/pool/table.tres")
const PARAMS: PoolParams = preload("res://data/minigames/pool/match.tres")
## The name of the browser's function.
const BROWSER_NAME := "uitersPoolSimHash"

## The browser's function, kept so that it lives.
static var _browser_hook: RefCounted


## The hash of `breaks` breaks, in hex.
static func compute(breaks: int = BREAKS) -> String:
	var sim := PoolSim.new(TABLE, PARAMS)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	var middle := roundi(TABLE.height * 0.5)
	for shot in breaks:
		sim.rack(shot)
		var cue := Vector2(rng.randi_range(20, floori(TABLE.head_x()) - 4), rng.randi_range(middle - 20, middle + 20))
		sim.place(PoolSim.CUE, cue)
		# Along the table at the rack, up to 3 degrees off.
		var angle := rng.randi_range(-PoolShot.TURN / 120, PoolShot.TURN / 120)
		sim.strike(PoolShot.from_numbers(angle, PoolShot.POWER_MAX, rng.randi_range(-70, 70), rng.randi_range(-70, 70)))
		var ticks := 0
		while not sim.is_at_rest() and ticks < REST_TICKS:
			sim.step()
			ticks += 1
		var took := PackedByteArray()
		took.resize(4)
		took.encode_u32(0, ticks)
		sha.update(sim.to_bytes())
		sha.update(took)
	return sha.finish().hex_encode()


## The line the test and the browser print.
static func report(breaks: int = BREAKS) -> String:
	var started := Time.get_ticks_msec()
	var value := compute(breaks)
	return "Pool sim hash (%d breaks, seed %d, %s): %s (%d ms)" % [breaks, SEED, OS.get_name(), value,
			Time.get_ticks_msec() - started]


## In the Web build: `uitersPoolSimHash()` in the browser's console prints report(). Elsewhere nothing.
static func offer_to_browser() -> void:
	if not OS.has_feature("web") or _browser_hook != null:
		return
	_browser_hook = JavaScriptBridge.create_callback(func(_args: Array) -> void: print(report()))
	var window: Object = JavaScriptBridge.get_interface("window")
	window.set(BROWSER_NAME, _browser_hook)
