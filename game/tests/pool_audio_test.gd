extends SceneTreeTest
## godot --headless --path game --script res://tests/pool_audio_test.gd
## The sound of the pool table (PoolAudio, PoolSounds; PD-102): the sound list is whole, a harder hit is louder and
## brighter, variants do not repeat, a hit sounds on its side of the table, a tick starts only its hardest hits,
## balls touching every tick are not a buzz, the break's own sound plays once, a busy pool keeps the ball dropping,
## the roll follows the balls' speed, and the same break sounds the same whether the screen or a snapshot client
## steps it.

const TABLE: PoolTable = preload("res://data/minigames/pool/table.tres")
const PARAMS: PoolParams = preload("res://data/minigames/pool/match.tres")
const SOUNDS: PoolSounds = preload("res://data/minigames/pool/pool_sounds.tres")


func run_tests() -> void:
	_test_list()
	_test_curves()
	_test_variants_and_side()
	_test_tick_rules()
	_test_break_once()
	_test_busy_pool()
	_test_roll_and_pause()
	_test_same_for_any_stepper()
	check(true, "Ran to the end")


func _audio(seed_value: int = 1) -> PoolAudio:
	var audio := PoolAudio.new()
	root.add_child(audio)
	audio.setup(SOUNDS, seed_value)
	return audio


func _hit(kind: int, ball: int, other: int, speed: int) -> PackedInt32Array:
	return PackedInt32Array([kind, ball, other, speed])


## Sixteen balls spread along the table's length, ball i at share i/15.
func _spread() -> PackedVector2Array:
	var pos := PackedVector2Array()
	for ball in PoolSim.BALLS:
		pos.append(Vector2(TABLE.width * ball / 15.0, TABLE.height * 0.5))
	return pos


func _test_list() -> void:
	for cue: StringName in [&"cue", &"break", &"ball_hard", &"ball", &"ball_soft", &"cushion", &"pocket", &"foul", &"win", &"lose"]:
		var variants: Array = SOUNDS.cues.get(cue, [])
		check(not variants.is_empty(), "The list has the cue %s" % cue)
		for variant: Variant in variants:
			check(variant is AudioStreamWAV, "Every variant of %s is a sound" % cue)
	for cue: StringName in [&"cue", &"ball_hard", &"ball", &"ball_soft", &"cushion", &"pocket"]:
		check((SOUNDS.cues[cue] as Array).size() >= 3, "%s has at least three variants (%d)" % [cue, (SOUNDS.cues[cue] as Array).size()])
	for loop: AudioStream in [SOUNDS.roll, SOUNDS.room]:
		check(loop is AudioStreamWAV and (loop as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "The roll and the room loop")
	for cue: StringName in SOUNDS.kept:
		check(SOUNDS.cues.has(cue), "A kept cue exists: %s" % cue)
	var size := 0
	for file in DirAccess.get_files_at("res://assets/audio/pool"):
		if file.ends_with(".wav"):
			size += FileAccess.get_file_as_bytes("res://assets/audio/pool/" + file).size()
	check(size > 0 and size <= 1024 * 1024, "All pool sounds together stay under 1 MB (%d bytes)" % size)


func _test_curves() -> void:
	var top := PARAMS.max_speed
	check_eq(SOUNDS.strength(SOUNDS.silent_speed, top), 0.0, "The quietest touch that sounds has strength 0")
	check_eq(SOUNDS.strength(top, top), 1.0, "The fastest hit has strength 1")
	check_eq(SOUNDS.strength(top * 3.0, top), 1.0, "and nothing is stronger")
	var last_db := -1000.0
	var last_pitch := 0.0
	for step in 11:
		var power := step / 10.0
		check(SOUNDS.level_db(power) > last_db and SOUNDS.pitch_of(power) > last_pitch, "A harder hit is louder and brighter (%.1f)" % power)
		last_db = SOUNDS.level_db(power)
		last_pitch = SOUNDS.pitch_of(power)
	check_eq(SOUNDS.level_db(1.0), 0.0, "A full hit plays at the cue's own level")
	check(SOUNDS.level_db(0.25) > SOUNDS.quiet_db * 0.55, "The loudness follows the square root: a quarter hit is over half way up")
	check_eq(SOUNDS.ball_cue(SOUNDS.hard_speed), &"ball_hard", "A hard hit")
	check_eq(SOUNDS.ball_cue(SOUNDS.ball_speed), &"ball", "An ordinary hit")
	check_eq(SOUNDS.ball_cue(SOUNDS.ball_speed - 1.0), &"ball_soft", "A soft hit")


func _test_variants_and_side() -> void:
	var audio := _audio()
	var seen := {}
	var repeats := 0
	var pitches := {}
	for i in 40:
		check(audio.play(&"ball", 0.5), "The cue plays (%d)" % i)
		var entry: Dictionary = audio.log.back()
		seen[entry.variant] = true
		pitches[snappedf(float(entry.pitch), 0.0001)] = true
		if i > 0 and audio.log[audio.log.size() - 2].variant == entry.variant:
			repeats += 1
		var middle := SOUNDS.pitch_of(0.5)
		check(absf(float(entry.pitch) / middle - 1.0) <= SOUNDS.pitch_jitter + 0.0001, "The pitch stays within the random share")
	check_eq(seen.size(), (SOUNDS.cues[&"ball"] as Array).size(), "Every variant is used")
	check_eq(repeats, 0, "No variant plays twice in a row")
	check(pitches.size() > 20, "The pitch differs from play to play (%d of 40)" % pitches.size())
	check(not audio.play(&"no_such_cue"), "An unknown cue plays nothing")
	# The side: the left end, the middle, the right end.
	check(is_equal_approx(audio.pan_at(0.0, TABLE), -SOUNDS.pan_width), "The left end sounds on the left")
	check(is_equal_approx(audio.pan_at(TABLE.width * 0.5, TABLE), 0.0), "The middle in the middle")
	check(is_equal_approx(audio.pan_at(TABLE.width, TABLE), SOUNDS.pan_width), "The right end on the right")
	audio.play(&"cushion", 1.0, -0.6)
	var left := audio._players[audio._cue_of.rfind(&"cushion")]
	audio.play(&"cushion", 1.0, 0.6)
	var right := audio._players[audio._cue_of.rfind(&"cushion")]
	var to_screen := root.get_canvas_transform()
	check((to_screen * left.global_position).x < PoolAudio.HALF_SCREEN and (to_screen * right.global_position).x > PoolAudio.HALF_SCREEN, "The players sit on their side of the screen")
	check(left.bus == &"SFX", "The cues play on the SFX bus")
	audio.free()
	var again := _audio()
	var other := _audio()
	for i in 12:
		again.play(&"ball", 0.3)
		other.play(&"ball", 0.3)
	check_eq(again.log.map(func(entry: Dictionary) -> int: return entry.variant), other.log.map(func(entry: Dictionary) -> int: return entry.variant), "The same seed picks the same variants")
	again.free()
	other.free()


func _test_tick_rules() -> void:
	var audio := _audio()
	var pos := _spread()
	var top := PARAMS.max_speed
	# Six ball hits in one tick: only the three hardest start, the hardest first.
	var hits := PackedInt32Array()
	for index in 6:
		hits.append_array(_hit(PoolSim.HIT_BALL, index, index + 8, 200 + 100 * index))
	audio.play_hits(hits, pos, TABLE, top, 1, false)
	check_eq(audio.played.size(), SOUNDS.per_tick.x, "A tick starts only its hardest ball hits")
	check(float(audio.log[0].db) > float(audio.log[1].db) and float(audio.log[1].db) > float(audio.log[2].db), "the hardest first and loudest")
	check_eq(audio.played[0], &"ball_hard", "A hit at 700 px/s is a hard one")
	check(float(audio.log[0].pan) < 0.0 and is_equal_approx(float(audio.log[0].pan), audio.pan_at(pos[5].x, TABLE)), "It sounds where its ball is")
	# The same pair in the next ticks is silent; after the gap it sounds again.
	var before := audio.played.size()
	for i in SOUNDS.repeat_ticks * 3:
		audio.advance(0.0)
		audio.play_hits(_hit(PoolSim.HIT_BALL, 5, 13, 700), pos, TABLE, top, 1, false)
	check_eq(audio.played.size(), before, "Two balls touching every tick do not buzz")
	for i in SOUNDS.repeat_ticks:
		audio.advance(0.0)
	audio.play_hits(_hit(PoolSim.HIT_BALL, 13, 5, 700), pos, TABLE, top, 1, false)
	check_eq(audio.played.size(), before + 1, "After a pause the pair sounds again, whichever ball is named first")
	# A touch under the silent speed makes no sound; a cushion and a pocket do.
	before = audio.played.size()
	audio.play_hits(_hit(PoolSim.HIT_BALL, 1, 2, int(SOUNDS.silent_speed) - 1), pos, TABLE, top, 1, false)
	check_eq(audio.played.size(), before, "A touch is silent")
	audio.play_hits(_hit(PoolSim.HIT_CUSHION, 0, 2, 300) + _hit(PoolSim.HIT_POCKET, 15, 4, 0), pos, TABLE, top, 1, false)
	check_eq(audio.played.slice(before), [&"cushion", &"pocket"] as Array[StringName], "A cushion and a pocket in one tick both sound")
	check(float(audio.log.back().db) > SOUNDS.quiet_db + float(SOUNDS.cue_db[&"pocket"]), "A ball that crawls in still drops with a sound")
	check(float(audio.log[audio.log.size() - 2].pan) < 0.0 and float(audio.log.back().pan) > 0.0, "each on its side")
	audio.free()


func _test_break_once() -> void:
	var audio := _audio()
	var pos := _spread()
	var top := PARAMS.max_speed
	audio.play_hits(_hit(PoolSim.HIT_BALL, 0, 1, 1200), pos, TABLE, top, 1, true)
	check_eq(audio.played, [&"break", &"ball_hard"] as Array[StringName], "The break has its own sound over the hit")
	audio.advance(0.0)
	audio.play_hits(_hit(PoolSim.HIT_BALL, 2, 3, 900), pos, TABLE, top, 1, true)
	check_eq(audio.played.count(&"break"), 1, "once in the shot")
	var soft := _audio()
	soft.play_hits(_hit(PoolSim.HIT_BALL, 0, 1, int(SOUNDS.break_speed) - 50), pos, TABLE, top, 1, true)
	check(not soft.played.has(&"break"), "A soft break is only a hit")
	soft.play_hits(_hit(PoolSim.HIT_BALL, 4, 5, 1200), pos, TABLE, top, 2, false)
	check(not soft.played.has(&"break"), "A hard hit later in the game is not a break")
	audio.free()
	soft.free()


func _test_busy_pool() -> void:
	var audio := _audio()
	for index in SOUNDS.voices:
		audio.play(&"pocket" if index == 0 else &"ball", 0.9)
	check_eq(audio.busy(), SOUNDS.voices, "Every player is sounding")
	var loud := SOUNDS.level_db(1.0) + float(SOUNDS.cue_db[&"ball"])
	check(audio.voice_for(loud) > 0, "A louder sound takes a player when all are busy")
	check(audio.play(&"ball_hard", 1.0) and audio._cue_of[0] == &"pocket", "but not the one with the ball dropping")
	check_eq(audio.voice_for(-60.0), -1, "A sound quieter than all of them is dropped")
	check(not audio.play(&"ball_soft", 0.0), "and says so")
	for i in 60:
		audio.advance(0.0)
	check_eq(audio.busy(), 0, "The players are free again when their sounds have ended")
	check(audio.play(&"ball_soft", 0.0), "and a quiet sound plays")
	audio.free()


func _test_roll_and_pause() -> void:
	var audio := _audio()
	check_eq(audio.roll_db(), SOUNDS.roll_quiet_db, "Nothing rolls at first")
	audio.advance(0.0)
	check_eq(audio.roll_db(), SOUNDS.roll_quiet_db, "Balls at rest make no roll")
	var levels: Array[float] = []
	for i in 30:
		audio.advance(SOUNDS.roll_full_speed)
		levels.append(audio.roll_db())
	check(levels[0] > SOUNDS.roll_quiet_db and levels[0] <= SOUNDS.roll_quiet_db + SOUNDS.roll_slew_db + 0.001, "The roll comes up step by step")
	check_eq(levels.back(), SOUNDS.roll_loud_db, "to its loudest when the balls are fast")
	for i in 10:
		audio.advance(SOUNDS.roll_full_speed * 0.1)
	var slow := audio.roll_db()
	check(slow < SOUNDS.roll_loud_db and slow > SOUNDS.roll_quiet_db, "Slow balls roll quietly")
	for i in 40:
		audio.advance(0.0)
	check_eq(audio.roll_db(), SOUNDS.roll_quiet_db, "and it dies away when they stop")
	check_eq(audio.ticks, 81, "advance() is the clock")
	audio.set_paused(true)
	check(not audio.play(&"ball", 1.0), "Nothing plays while paused")
	audio.set_paused(false)
	check(audio.play(&"ball", 1.0), "and plays again after")
	audio.free()


## What a full break sounds like, tick by tick: [tick, cue, variant, db, pan] of every play.
func _break_sounds(restore_every: int) -> Array:
	var game := PoolMatch.new(TABLE, PARAMS, 7)
	var audio := _audio(3)
	game.shoot(game.turn, PoolShot.make(Vector2.RIGHT, 1.0))
	var guard := 0
	while game.phase == PoolMatch.Phase.MOVING and guard < 2000:
		if restore_every > 0 and guard % restore_every == 0:
			# What a client does: the state comes back from bytes, the hits of the tick are kept.
			var hits := game.sim.hits
			game.restore(game.snapshot())
			game.sim.hits = hits
		game.step()
		audio.advance(0.0)
		audio.play_hits(game.sim.hits, game.sim.pos, TABLE, PARAMS.max_speed, game.shot_no, game.breaking)
		guard += 1
	var out := audio.log.map(func(entry: Dictionary) -> Array: return [entry.tick, entry.cue, entry.variant, snappedf(float(entry.db), 0.01), snappedf(float(entry.pan), 0.01)])
	audio.free()
	return out


func _test_same_for_any_stepper() -> void:
	var plain := _break_sounds(0)
	check(plain.size() >= 8, "A break is many sounds (%d)" % plain.size())
	var cues := plain.map(func(entry: Array) -> StringName: return entry[1])
	check(cues.has(&"break") and cues.has(&"ball_hard") and cues.has(&"cushion"), "the rack bursting, hard hits and cushions among them")
	check_eq(cues.count(&"break"), 1, "The break's own sound plays once")
	check(cues.count(&"ball_hard") + cues.count(&"ball") + cues.count(&"ball_soft") >= 5, "The balls of the rack are heard one by one, not as a single click")
	check_eq(_break_sounds(0), plain, "The same break sounds the same again")
	check_eq(_break_sounds(3), plain, "and the same when the table comes back from a snapshot every three ticks, as online")
