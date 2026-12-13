class_name PoolAudio
extends Node2D
## The sound of the pool table (PD-102), driven by what the balls did: PoolScreen hands it the hits of a tick
## (PoolSim.hits) and it plays the hardest of them, each as loud and as bright as the hit was hard, from one of
## several variants, on the side of the table where it happened. A pool of players on the SFX bus: a new sound takes
## a free player, else one whose sound is about to end, else it is dropped; no sound is cut in its middle. Under the
## hits one long sound: balls rolling, its level following their speed. Nothing sounds while the balls are at rest.
## On the Web the browser plays every sound itself (Sample playback, PD-051): the sounds are handed to it in setup(),
## since a sound first handed over when it plays comes late or not at all; nothing limits their sum, so the levels
## of PoolSounds leave room for a break; and a loop is repeated by starting it again when the browser reports its
## end, with a gap every time round, so nothing here loops. A view only: it reads the simulation and never changes
## it, so the game against the computer and the online game sound the same.

const SFX_BUS := &"SFX"
## How many played cues `played` and `log` keep for tests.
const HISTORY := 96
## A player this far from the centre of the screen is fully to one side (px): the base viewport's half width.
const HALF_SCREEN := 320.0

var sounds: PoolSounds
## The cues played so far, newest last (at most HISTORY).
var played: Array[StringName] = []
## The same plays in full: {cue, variant, db, pitch, pan, tick}.
var log: Array[Dictionary] = []
## Ticks since setup: the clock of the repeat rule.
var ticks: int = 0
var _players: Array[AudioStreamPlayer2D] = []
## Per player: the cue it plays and its level, for choosing which one to take.
var _cue_of: Array[StringName] = []
var _db_of: Array[float] = []
## Per player: the tick its sound has ended by. The pool counts ticks itself instead of asking the players, so that
## it behaves the same with and without a sound device.
var _until: PackedInt32Array = PackedInt32Array()
var _last_variant: Dictionary[StringName, int] = {}
## Pair key → the tick it last sounded.
var _sounded: Dictionary[int, int] = {}
var _burst_until: int = -1
var _break_heard: int = -1
var _roll: AudioStreamPlayer
## The level the roll is moving through; the player follows it in steps (PoolSounds.roll_step_db).
var _roll_level: float = 0.0
## How many times the roll started, for tests.
var roll_starts: int = 0
## The tick the roll's sound has ended by.
var _roll_until: int = 0
var _rng := RandomNumberGenerator.new()
var _paused: bool = false
## Whether the roll was started and not yet stopped. Kept here and not asked of the player, which says it is not
## playing where there is no sound device.
var _rolling: bool = false


func setup(sound_set: PoolSounds, rng_seed: int) -> void:
	sounds = sound_set
	_rng.seed = rng_seed
	for index in sounds.voices:
		var player := AudioStreamPlayer2D.new()
		# Only the side matters: no fading with distance.
		player.max_distance = 100000.0
		player.attenuation = 0.0001
		player.panning_strength = 1.0
		_on_bus(player)
		add_child(player)
		_players.append(player)
		_cue_of.append(&"")
		_db_of.append(-80.0)
		_until.append(0)
	_roll = _loop(sounds.roll, sounds.roll_quiet_db)
	_roll_level = sounds.roll_quiet_db
	if OS.has_feature("web"):
		for stream in sounds.streams():
			if not AudioServer.is_stream_registered_as_sample(stream):
				AudioServer.register_stream_as_sample(stream)


## Plays cue `cue` for a hit of `power` 0 to 1 at `pan` (-1 left, 1 right). False when nothing played: no such cue,
## or every player is busy with something louder.
func play(cue: StringName, power: float = 1.0, pan: float = 0.0, trim_db: float = 0.0) -> bool:
	var variants: Array = sounds.cues.get(cue, [])
	if variants.is_empty() or _paused:
		return false
	if cue == &"cue":
		trim_db += _original_range(power) * 0.8
	var db := float(sounds.cue_db.get(cue, 0.0)) + sounds.level_db(power) + trim_db
	var voice := voice_for(db)
	if voice < 0:
		return false
	var variant := _variant(cue, variants.size())
	var pitch := sounds.pitch_of(power) * (1.0 + _rng.randf_range(-sounds.pitch_jitter, sounds.pitch_jitter))
	var player := _players[voice]
	player.stream = variants[variant]
	player.volume_db = db
	player.pitch_scale = pitch
	player.global_position = _screen_point(pan)
	player.play()
	_cue_of[voice] = cue
	_db_of[voice] = db
	_until[voice] = ticks + ceili(player.stream.get_length() / pitch * Engine.physics_ticks_per_second)
	played.append(cue)
	log.append({&"cue": cue, &"variant": variant, &"db": db, &"pitch": pitch, &"pan": pan, &"tick": ticks})
	if played.size() > HISTORY:
		played.remove_at(0)
		log.remove_at(0)
	return true


## The sounds of one tick's hits (PoolSim.hits): the hardest ball, cushion and pocket hits, at most
## `sounds.per_tick` of each. `shot_no` names the shot (the break's own sound plays once), `pos` and `table` place
## each hit on the table, `top_speed` is the fastest a ball can go.
func play_hits(hits: PackedInt32Array, pos: PackedVector2Array, table: PoolTable, top_speed: float, shot_no: int, breaking: bool) -> void:
	var by_kind: Array[Array] = [[], [], []]
	for at in range(0, hits.size(), PoolSim.HIT_SIZE):
		by_kind[hits[at]].append(at)
	var limits := [sounds.per_tick.x, sounds.per_tick.y, sounds.per_tick.z]
	for kind in by_kind.size():
		var order: Array = by_kind[kind]
		order.sort_custom(func(a: int, b: int) -> bool: return hits[a + 3] > hits[b + 3])
		var started := 0
		for at: int in order:
			if started >= limits[kind]:
				break
			var speed := float(hits[at + 3])
			var ball := hits[at + 1]
			var pan := pan_at(pos[ball].x, table)
			match kind:
				PoolSim.HIT_BALL:
					if speed < sounds.silent_speed or not _fresh(kind, ball, hits[at + 2]):
						continue
					var power := sounds.strength(speed, top_speed)
					if breaking and _break_heard != shot_no and speed >= sounds.break_speed:
						_break_heard = shot_no
						_burst_until = ticks + 8
						if play(&"break", power, pan):
							started += 1
					# The recorded burst already contains secondary hits. Keep the cue ball clear.
					var secondary := ball != PoolSim.CUE and hits[at + 2] != PoolSim.CUE and (started > 0 or ticks < _burst_until)
					if play(sounds.ball_cue(speed), power, pan, sounds.secondary_db if secondary else 0.0):
						started += 1
				PoolSim.HIT_CUSHION:
					if speed < sounds.silent_speed or not _fresh(kind, ball, hits[at + 2]):
						continue
					var power := sounds.strength(speed, top_speed)
					# The weakest rail should still be distinct above the roll.
					var trim := maxf(_original_range(power), -22.0 - float(sounds.cue_db.get(&"cushion", 0.0)) - sounds.level_db(power))
					if play(&"cushion", power, pan, trim):
						started += 1
				PoolSim.HIT_POCKET:
					# A ball that crawls in still drops with a sound.
					var power := maxf(sounds.strength(speed, top_speed), 0.35)
					if play(&"pocket", power, pan, _original_range(power)):
						started += 1


## Blend back some of the original 14 dB range on the cue, rails and pocket.
func _original_range(power: float) -> float:
	return (-14.0 - sounds.quiet_db) * (1.0 - sqrt(power))


## One tick: the clock of the repeat rule, and the roll moves towards the level of balls moving at `speed_sum`
## (px/s, all balls together). The roll starts at its quiet level when the balls move, and stops once it is back
## there; a shot that outlasts the roll's sound starts it again.
func advance(speed_sum: float) -> void:
	ticks += 1
	if _roll.stream == null:
		return
	var moving := speed_sum >= sounds.roll_min_speed
	var share := clampf(speed_sum / maxf(sounds.roll_full_speed, 1.0), 0.0, 1.0)
	var target := lerpf(sounds.roll_quiet_db, sounds.roll_loud_db, sqrt(share)) if moving else sounds.roll_quiet_db
	_roll_level = move_toward(_roll_level, target, sounds.roll_slew_db)
	var quiet := is_equal_approx(_roll_level, sounds.roll_quiet_db)
	if _rolling and ticks >= _roll_until:
		_rolling = false
	if not _rolling and moving and not _paused:
		_rolling = true
		roll_starts += 1
		_roll_until = ticks + int(_roll.stream.get_length() * Engine.physics_ticks_per_second)
		_roll.volume_db = _roll_level
		_roll.play()
	elif _rolling and quiet and not moving:
		_rolling = false
		_roll.stop()
		_roll.volume_db = sounds.roll_quiet_db
	elif _rolling and (absf(_roll_level - _roll.volume_db) >= sounds.roll_step_db or (_roll_level == target and absf(target - _roll.volume_db) >= sounds.roll_step_db * 0.25)):
		_roll.volume_db = _roll_level


## The level the roll is at (decibels).
func roll_db() -> float:
	return _roll_level


## The level the roll's player was last set to.
func roll_player_db() -> float:
	return _roll.volume_db


func rolling() -> bool:
	return _rolling


func roll_pitch() -> float:
	return _roll.pitch_scale


## Everything falls silent (the screen closes, or the match is paused) or may sound again.
func set_paused(paused: bool) -> void:
	_paused = paused
	_roll.stream_paused = paused
	if paused:
		for index in _players.size():
			_players[index].stop()
			_until[index] = 0


func stop() -> void:
	for index in _players.size():
		_players[index].stop()
		_until[index] = 0
	_roll.stop()
	_rolling = false
	_roll_level = sounds.roll_quiet_db
	_roll.volume_db = sounds.roll_quiet_db


## How many cue players are sounding.
func busy() -> int:
	var count := 0
	for index in _players.size():
		if ticks < _until[index]:
			count += 1
	return count


## A free player, else the quietest one that may be taken: no louder than `db` and with its sound about to end
## (PoolSounds.steal_ticks); -1 when there is none.
func voice_for(db: float) -> int:
	var quietest := -1
	for index in _players.size():
		if ticks >= _until[index]:
			return index
		if sounds.kept.has(_cue_of[index]) or _db_of[index] > db or _until[index] - ticks > sounds.steal_ticks:
			continue
		if quietest < 0 or _db_of[index] < _db_of[quietest]:
			quietest = index
	return quietest


## A variant of `cue` out of `count`, never the one played last.
func _variant(cue: StringName, count: int) -> int:
	var pick := _rng.randi_range(0, count - 1)
	if count > 1 and pick == _last_variant.get(cue, -1):
		pick = (pick + 1 + _rng.randi_range(0, count - 2)) % count
	_last_variant[cue] = pick
	return pick


## Whether this ball and what it met (the other ball, or a cushion) did not sound in the last few ticks: balls that
## rest against each other or run along a cushion touch every tick.
func _fresh(kind: int, ball: int, other: int) -> bool:
	var low := mini(ball, other) if kind == PoolSim.HIT_BALL else ball
	var high := maxi(ball, other) if kind == PoolSim.HIT_BALL else other
	var key := kind * 10000 + low * 100 + high
	if ticks - int(_sounded.get(key, -1000)) < sounds.repeat_ticks:
		_sounded[key] = ticks
		return false
	_sounded[key] = ticks
	return true


## Where on the table's length `x` is, as a side: -pan_width at the left end, pan_width at the right.
func pan_at(x: float, table: PoolTable) -> float:
	return clampf((x - table.width * 0.5) / maxf(table.width * 0.5, 1.0), -1.0, 1.0) * sounds.pan_width


## The point of the world whose place on the screen is `pan` of the way to a side: the engine pans a 2D player by
## where it is on the screen, and this screen sits in a CanvasLayer over a world whose camera moves.
func _screen_point(pan: float) -> Vector2:
	var on_screen := Vector2(HALF_SCREEN * (1.0 + pan), HALF_SCREEN * 9.0 / 16.0)
	return get_viewport().get_canvas_transform().affine_inverse() * on_screen if is_inside_tree() else on_screen


func _loop(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = db
	_on_bus(player)
	add_child(player)
	return player


func _on_bus(player: Node) -> void:
	if AudioServer.get_bus_index(SFX_BUS) >= 0:
		player.set(&"bus", SFX_BUS)
