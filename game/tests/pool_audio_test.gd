extends SceneTreeTest
## godot --headless --path game --script res://tests/pool_audio_test.gd
## The sound of the pool table (PoolAudio, PoolSounds; PD-102): the sound list is whole, a harder hit is louder and
## brighter, variants do not repeat, a hit sounds on its side of the table, a tick starts only its hardest hits,
## balls touching every tick are not a buzz, the break's own sound plays once, a busy pool cuts no sound in its
## middle, the roll follows the balls' speed at one pitch and starts once a shot, nothing sounds while the balls are
## at rest, every file starts and ends at zero and the recordings of one hit are equally loud, the sounds of a full
## break never add up past full scale, every clear hit of a game is heard, and the same break sounds the same
## whether the screen or a snapshot client steps it.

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
	_test_files()
	_test_break_mix()
	_test_every_hit_heard()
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
	for cue: StringName in [&"cue", &"break", &"ball_hard", &"ball", &"ball_soft", &"cushion", &"pocket", &"foul"]:
		var variants: Array = SOUNDS.cues.get(cue, [])
		check(not variants.is_empty(), "The list has the cue %s" % cue)
		for variant: Variant in variants:
			check(variant is AudioStreamWAV, "Every variant of %s is a sound" % cue)
	for cue: StringName in [&"cue", &"ball_hard", &"ball", &"ball_soft", &"cushion"]:
		check((SOUNDS.cues[cue] as Array).size() >= 3, "%s has at least three variants (%d)" % [cue, (SOUNDS.cues[cue] as Array).size()])
	for stream in SOUNDS.streams():
		check(stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s does not loop: the Web build repeats a loop with a gap" % stream.resource_path.get_file())
	check(SOUNDS.roll.get_length() >= 10.0, "The roll is one long sound instead (%.1f s)" % SOUNDS.roll.get_length())
	check(not SOUNDS.get_property_list().any(func(property: Dictionary) -> bool: return str(property.name).begins_with("room")), "There is no sound of the room")
	var listed := SOUNDS.streams()
	check_eq(listed.size(), 17, "The list hands 17 sounds to the browser before the game")
	check(listed.has(SOUNDS.roll) and (SOUNDS.cues[&"pocket"] as Array).all(func(one: AudioStream) -> bool: return listed.has(one)), "the roll and the cues among them")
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
	check_eq(SOUNDS.quiet_db, -9.0, "More audible glancing contacts")
	check_eq(SOUNDS.pitch_jitter, 0.015, "Restrained pitch variation")
	for speed: float in [60.0, 350.0, 1100.0]:
		var strength := SOUNDS.strength(speed, top)
		var baseline := -8.0 if speed < 170 else (-7.0 if speed < 620 else -6.0)
		var boost := float(SOUNDS.cue_db[SOUNDS.ball_cue(speed)]) - baseline + SOUNDS.level_db(strength) + 14.0 * (1.0 - sqrt(strength))
		var target := Vector2(5, 7) if speed < 170 else (Vector2(4, 6) if speed < 620 else Vector2(2, 3))
		check(boost >= target.x and boost <= target.y, "Ball gain at %d px/s: %.1f dB" % [speed, boost])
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
		audio.advance(0.0)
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
	# Six ball hits in one tick: only the hardest start, the hardest first.
	var hits := PackedInt32Array()
	for index in 6:
		hits.append_array(_hit(PoolSim.HIT_BALL, index, index + 8, 200 + 100 * index))
	audio.play_hits(hits, pos, TABLE, top, 1, false)
	check_eq(audio.played.size(), SOUNDS.per_tick.x, "A tick starts only its hardest ball hits")
	check_eq(SOUNDS.per_tick, Vector3i(2, 1, 1), "A tick starts at most two ball sounds, one cushion and one pocket")
	check(float(audio.log[0].db) > float(audio.log[1].db), "the hardest first and loudest")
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
	var burst := _audio()
	burst.play_hits(_hit(PoolSim.HIT_BALL, 0, 1, 1200) + _hit(PoolSim.HIT_BALL, 2, 3, 1100) + _hit(PoolSim.HIT_BALL, 4, 5, 1000), pos, TABLE, top, 1, true)
	check_eq(burst.played, [&"break", &"ball_hard"] as Array[StringName], "and it counts as one of the tick's ball sounds")
	burst.free()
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
		audio.play(&"pocket" if index == 0 else &"cue", 0.9)
	check_eq(audio.busy(), SOUNDS.voices, "Every player is sounding")
	var loud := SOUNDS.level_db(1.0) + float(SOUNDS.cue_db[&"cue"])
	check_eq(audio.voice_for(loud), -1, "No sound is cut in its middle, even for a louder one")
	check(not audio.play(&"ball_hard", 1.0), "which is dropped, and says so")
	var guard := 0
	while audio.voice_for(loud) < 0 and guard < 60:
		audio.advance(0.0)
		guard += 1
	var taken := audio.voice_for(loud)
	check(taken > 0 and audio._until[taken] - audio.ticks <= SOUNDS.steal_ticks and audio._until[taken] > audio.ticks, "A sound about to end gives its player to a louder one")
	check_eq(audio.voice_for(-60.0), -1, "but not to a quieter one")
	check(audio._until[0] > audio.ticks and audio._cue_of[0] == &"pocket", "The ball dropping is still sounding")
	for i in 60:
		audio.advance(0.0)
	check_eq(audio.busy(), 0, "The players are free again when their sounds have ended")
	check(audio.play(&"ball_soft", 0.0), "and a quiet sound plays")
	audio.free()


func _test_roll_and_pause() -> void:
	var audio := _audio()
	check(audio.roll_db() == SOUNDS.roll_quiet_db and not audio.rolling(), "Nothing rolls at first")
	audio.advance(0.0)
	audio.advance(SOUNDS.roll_min_speed - 1.0)
	check(audio.roll_db() == SOUNDS.roll_quiet_db and not audio.rolling(), "Balls at rest, or barely creeping, make no roll")
	check_eq(audio.busy(), 0, "and nothing else sounds: the table is silent at rest")
	var levels: Array[float] = []
	for i in 30:
		audio.advance(SOUNDS.roll_full_speed)
		levels.append(audio.roll_db())
	check(levels[0] > SOUNDS.roll_quiet_db and levels[0] <= SOUNDS.roll_quiet_db + SOUNDS.roll_slew_db + 0.001, "The roll comes up step by step")
	check_eq(levels.back(), SOUNDS.roll_loud_db, "to its loudest when the balls are fast")
	check(audio.rolling() and audio.roll_starts == 1, "It started once")
	check_eq(audio.roll_player_db(), SOUNDS.roll_loud_db, "and its player has arrived at that level")
	check(SOUNDS.roll_loud_db <= -20.0, "which stays well under the hits (%.0f dB)" % SOUNDS.roll_loud_db)
	for i in 10:
		audio.advance(SOUNDS.roll_full_speed * 0.1)
	var slow := audio.roll_db()
	check(slow < SOUNDS.roll_loud_db and slow > SOUNDS.roll_quiet_db, "Slow balls roll quietly")
	# The player is set only in steps, never every tick.
	for i in 10:
		audio.advance(SOUNDS.roll_full_speed * 0.1)
	var sets := 0
	var before := audio.roll_player_db()
	for i in 40:
		audio.advance(SOUNDS.roll_full_speed * (0.1 + 0.002 * (i % 2)))
		if audio.roll_player_db() != before:
			sets += 1
			before = audio.roll_player_db()
	check(sets <= 2, "A speed that wavers does not move the roll's level every tick (%d changes in 40 ticks)" % sets)
	check_eq(audio.roll_pitch(), 1.0, "Its pitch never changes")
	for i in 40:
		audio.advance(0.0)
	check(audio.roll_db() == SOUNDS.roll_quiet_db and not audio.rolling(), "and it dies away and stops when they stop")
	check_eq(audio.roll_starts, 1, "One shot, one start")
	# A shot that outlasts the roll's sound starts it again.
	for i in int(SOUNDS.roll.get_length() * 60.0) + 5:
		audio.advance(SOUNDS.roll_full_speed)
	check(audio.rolling() and audio.roll_starts == 3, "The next shot starts it, and balls still moving when its sound ends start it again")
	for i in 40:
		audio.advance(0.0)
	check_eq(audio.ticks, 132 + int(SOUNDS.roll.get_length() * 60.0) + 45, "advance() is the clock")
	audio.set_paused(true)
	check(not audio.play(&"ball", 1.0), "Nothing plays while paused")
	audio.set_paused(false)
	check(audio.play(&"ball", 1.0), "and plays again after")
	audio.free()


## The samples of a sound, -1 to 1.
func _samples(stream: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var bytes := stream.data
	out.resize(bytes.size() / 2)
	for index in out.size():
		out[index] = bytes.decode_s16(index * 2) / 32768.0
	return out


func _test_files() -> void:
	var window := int(0.03 * 44100.0)
	for cue: StringName in SOUNDS.cues:
		var louds: Array[float] = []
		for variant: AudioStreamWAV in SOUNDS.cues[cue]:
			check(variant.format == AudioStreamWAV.FORMAT_16_BITS and not variant.stereo, "%s is stored uncompressed, mono" % variant.resource_path.get_file())
			var samples := _samples(variant)
			var sum := 0.0
			var energy := 0.0
			var peak := 0.0
			for index in samples.size():
				sum += samples[index]
				peak = maxf(peak, absf(samples[index]))
				if index < window:
					energy += samples[index] * samples[index]
			check(absf(samples[0]) < 0.005 and absf(samples[samples.size() - 1]) < 0.005, "%s starts and ends at zero: no click" % variant.resource_path.get_file())
			check(absf(sum / samples.size()) < 0.005, "and has no offset")
			check(peak > 0.3 and peak <= 0.81, "Its peak leaves headroom (%.2f)" % peak)
			louds.append(10.0 * log(energy / window) / log(10.0))
		if cue in [&"cue", &"ball_hard", &"ball", &"ball_soft", &"cushion"]:
			check(louds.max() - louds.min() <= 2.0, "The recordings of %s are equally loud (%.1f dB apart)" % [cue, louds.max() - louds.min()])
	var roll := _samples(SOUNDS.roll as AudioStreamWAV)
	check(absf(roll[0]) < 0.005 and absf(roll[roll.size() - 1]) < 0.005, "The roll starts and ends at zero")
	var roll_peak := 0.0
	for value in roll:
		roll_peak = maxf(roll_peak, absf(value))
	check(roll_peak <= 0.61, "and its peak is the 0.6 the mix below counts with (%.2f)" % roll_peak)


## What a break at full power sounds like when everything PoolAudio starts is added up: the highest sample value.
func _mix_peak(rack_seed: int, aim: Vector2) -> float:
	var game := PoolMatch.new(TABLE, PARAMS, rack_seed)
	var audio := _audio(rack_seed)
	audio.play(&"cue", 1.0)
	game.shoot(game.turn, PoolShot.make(aim, 1.0))
	var guard := 0
	while game.phase == PoolMatch.Phase.MOVING and guard < 240:
		game.step()
		audio.advance(0.0)
		audio.play_hits(game.sim.hits, game.sim.pos, TABLE, PARAMS.max_speed, game.shot_no, game.breaking)
		guard += 1
	var rate := 44100.0
	var mix := PackedFloat32Array()
	mix.resize(int((guard / 60.0 + 1.0) * rate))
	for entry: Dictionary in audio.log:
		var stream := (SOUNDS.cues[entry.cue] as Array)[entry.variant] as AudioStreamWAV
		var samples := _samples(stream)
		var gain := db_to_linear(float(entry.db))
		var step := float(entry.pitch) * stream.mix_rate / rate
		var start := int(int(entry.tick) / 60.0 * rate)
		var count := mini(int(samples.size() / step), mix.size() - start)
		for index in count:
			mix[start + index] += samples[int(index * step)] * gain
	audio.free()
	var peak := 0.0
	for value in mix:
		peak = maxf(peak, absf(value))
	return peak


func _test_break_mix() -> void:
	check_eq(Engine.physics_ticks_per_second, 60, "The mix below counts 60 ticks a second")
	var roll_peak := 0.6 * db_to_linear(SOUNDS.roll_loud_db)
	var worst := 0.0
	for index in 100:
		worst = maxf(worst, _mix_peak(index + 1, Vector2.RIGHT.rotated(deg_to_rad((index % 5 - 2) * 0.6))))
	print("Pool sound, 100 breaks mixed: peak %.3f, with the roll %.3f" % [worst, worst + roll_peak])
	check(worst > 0.2, "A break at full power is loud (peak %.2f)" % worst)
	check(worst + roll_peak <= 0.95, "but everything it starts, with the roll, never adds up past full scale: no clipping (peak %.2f of 100 breaks)" % (worst + roll_peak))


## Thirty shots of a practice table: every tick with a clear hit (ordinary speed or faster) of two balls, or of a
## ball and a cushion, that did not touch in the last few ticks starts a sound of that kind, and every ball that
## drops is heard.
func _test_every_hit_heard() -> void:
	var game := PoolMatch.new(TABLE, PARAMS, 5, 0, false, true)
	var audio := _audio(5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var touched := {}
	var clear := [0, 0, 0]
	var heard := [0, 0, 0]
	var quietest := 0.0
	var starts := 0
	for shot in 30:
		if game.in_hand:
			game.place_cue(game.turn, Vector2(TABLE.width * 0.25, TABLE.height * 0.5))
		game.shoot(game.turn, PoolShot.make(Vector2.RIGHT.rotated(rng.randf_range(-PI, PI) if shot > 0 else 0.0), rng.randf_range(0.3, 1.0)))
		var guard := 0
		var mark := Vector2i(-1, -1)
		while game.phase != PoolMatch.Phase.AIM and guard < 3000:
			game.step()
			guard += 1
			# As PoolScreen does: the hits of a tick are played once, not again while the table settles.
			if Vector2i(game.shot_no, game.shot_ticks) == mark:
				audio.advance(0.0)
				continue
			mark = Vector2i(game.shot_no, game.shot_ticks)
			var speed_sum := 0.0
			for ball in PoolSim.BALLS:
				if game.sim.potted[ball] == 0:
					speed_sum += game.sim.vel[ball].length()
			audio.advance(speed_sum if game.phase == PoolMatch.Phase.MOVING else 0.0)
			var from := audio.log.size()
			var first_tick := audio.log.size() < PoolAudio.HISTORY
			audio.play_hits(game.sim.hits, game.sim.pos, TABLE, PARAMS.max_speed, game.shot_no, game.breaking)
			var hits := game.sim.hits
			var want := [false, false, false]
			for at in range(0, hits.size(), PoolSim.HIT_SIZE):
				var kind := hits[at]
				var key := kind * 10000 + mini(hits[at + 1], hits[at + 2]) * 100 + maxi(hits[at + 1], hits[at + 2]) if kind == PoolSim.HIT_BALL else kind * 10000 + hits[at + 1] * 100 + hits[at + 2]
				var fresh := audio.ticks - int(touched.get(key, -1000)) >= SOUNDS.repeat_ticks
				touched[key] = audio.ticks
				if kind == PoolSim.HIT_POCKET or (fresh and hits[at + 3] >= SOUNDS.ball_speed):
					want[kind] = true
			# The log keeps the last HISTORY plays: what this tick added is its tail.
			var added: Array = audio.log.slice(from) if first_tick else audio.log.filter(func(entry: Dictionary) -> bool: return int(entry.tick) == audio.ticks)
			var got := [false, false, false]
			for entry: Dictionary in added:
				var cue: StringName = entry.cue
				got[1 if cue == &"cushion" else (2 if cue == &"pocket" else 0)] = true
				quietest = minf(quietest, float(entry.db))
			for kind in 3:
				clear[kind] += int(want[kind])
				heard[kind] += int(want[kind] and got[kind])
		starts = audio.roll_starts
		check(not audio.rolling() and audio.busy() <= 1, "Shot %d: when the balls have stopped the roll has stopped too" % shot) if shot < 3 else null
	check(clear[0] >= 40 and clear[1] >= 40 and clear[2] >= 3, "Thirty shots have many clear hits (%d ball, %d cushion, %d pocket)" % clear)
	check_eq(heard, clear, "and every one of them is heard")
	check(quietest >= SOUNDS.quiet_db - 13.0, "The quietest sound of the game is not lost (%.1f dB)" % quietest)
	check(starts >= 25 and starts <= 33, "The roll starts about once a shot and does not flutter on and off (%d starts in 30 shots)" % starts)
	print("Pool sound, 30 shots: clear hits heard %s of %s, quietest %.1f dB, roll starts %d" % [heard, clear, quietest, starts])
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
