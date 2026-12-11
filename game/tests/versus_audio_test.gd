extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/versus_audio_test.gd
## G8S S1 (PD-060): sound and big moments of the versus match. Every cue of versus_sounds.tres loads and the two loops
## loop; the ball reports what it hits (rim, backboard, a real bounce on the floor, never a resting ball) and the
## match's events for it change nothing; the screen plays the countdown beeps, the whistle, the loops, the cue of
## each event, the dribble in time with the drawn bounce and the bell when the player's meter enters its green window; a release
## in the green says HOÀN HẢO! and makes the meter glow; a dunk holds the drawing; a basket flashes the scorer's number
## and one after the clock ran out says SÁT GIỜ!; the crowd gets louder when the match is tense; the pause pauses the
## loops; offline, a shot that would tie or win in the last moment is shown slower without changing the match.
## AUD-04: on the Web setup() hands every cue and both loops to the browser at once; the crowd is two players that
## cross-fade before the file ends, so a minute of it has no gap.

const SCENE := "res://scenes/minigames/basketball/versus.tscn"
const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const FEEL: VersusFeel = preload("res://data/minigames/basketball/versus_feel.tres")
const SOUNDS: VersusSounds = preload("res://data/minigames/basketball/versus_sounds.tres")
## The easy computer misses enough to hit the rim.
const EASY: AIParams = preload("res://data/minigames/basketball/ai_easy.tres")
## The cues VersusScreen plays by name.
const SCREEN_CUES: Array[StringName] = [&"beep", &"whistle", &"ding", &"perfect", &"swish", &"dunk", &"cheer", &"ooh",
		&"dribble", &"dash"]
const DT := 1.0 / 60.0


func run_tests() -> void:
	_test_sound_set()
	_test_ball_contacts()
	_test_contact_events_change_nothing()
	_test_web_samples()
	await _test_crowd_crossfade()
	await _test_screen_sounds()
	await _test_meter_and_dribble()
	await _test_big_moments()
	await _test_slow_motion()
	check(true, "Ran to the end")


func _screen(rng_seed: int) -> VersusScreen:
	var screen := (load(SCENE) as PackedScene).instantiate() as VersusScreen
	root.add_child(screen)
	screen.set_physics_process(false)
	screen.start(&"npc_1v1", &"normal", rng_seed)
	return screen


func _step(screen: VersusScreen, count: int) -> void:
	for i in count:
		screen._physics_process(DT)


func _count(audio: VersusAudio, cue: StringName) -> int:
	return audio.played.count(cue)


func _test_sound_set() -> void:
	var missing: Array[StringName] = []
	for cue: StringName in SOUNDS.cues:
		if SOUNDS.cues[cue] == null:
			missing.append(cue)
	check(missing.is_empty() and SOUNDS.cues.size() >= 17, "Every cue has a sound (%d cues, missing %s)" % [SOUNDS.cues.size(), missing])
	var unknown: Array[StringName] = []
	for cue: StringName in SCREEN_CUES + SOUNDS.event_cues.values():
		if not SOUNDS.cues.has(cue):
			unknown.append(cue)
	check(unknown.is_empty(), "Every cue the screen or an event plays exists (unknown %s)" % [unknown])
	for loop: AudioStream in [SOUNDS.crowd, SOUNDS.music]:
		var wav := loop as AudioStreamWAV
		check(wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED, "%s loops (its smpl chunk is read on import)" % loop.resource_path.get_file())


func _test_ball_contacts() -> void:
	var ball := BallSim.new(PARAMS.ball)
	ball.hold(Vector3(0.0, 300.0, 120.0))
	ball.launch(Vector3.ZERO)
	var floor_hits := 0
	for i in 600:
		ball.step()
		if ball.contacts & BallSim.CONTACT_FLOOR:
			floor_hits += 1
	check(floor_hits >= 1 and floor_hits <= 8, "A dropped ball bounces a few times, then rests without more bounces (%d)" % floor_hits)
	check_eq(ball.contacts, 0, "A resting ball reports nothing")
	ball.hold(Vector3(0.0, 0.0, PARAMS.ball.rim_z + 40.0))
	ball.position = Vector3(PARAMS.ball.rim_radius, 0.0, PARAMS.ball.rim_z + PARAMS.ball.ball_radius + 2.0)
	ball.launch(Vector3(0.0, 0.0, -200.0))
	var rim_hit := false
	for i in 10:
		ball.step()
		rim_hit = rim_hit or bool(ball.contacts & BallSim.CONTACT_RIM)
	check(rim_hit, "A ball falling onto the ring hits the rim")


## Two AI matches with the same seed, one listened to: the same match byte for byte, and the ball's hits are heard.
func _test_contact_events_change_nothing() -> void:
	var heard := {}
	var same := true
	for rng_seed: int in [31, 32, 33, 34]:
		var sims: Array[MatchSim] = [MatchSim.new(PARAMS, 1, rng_seed), MatchSim.new(PARAMS, 1, rng_seed)]
		sims[0].event.connect(func(_tick: int, kind: StringName, _a: int, _b: int) -> void: heard[kind] = int(heard.get(kind, 0)) + 1)
		var ais: Array = []
		for sim in sims:
			ais.append([AIInput.new(EASY, 0, rng_seed + 5), AIInput.new(EASY, 1, rng_seed + 6)])
		for tick in 4200:
			for i in 2:
				var intents: Array[Intent] = [ais[i][0].intent(sims[i]), ais[i][1].intent(sims[i])]
				sims[i].step(intents)
		same = same and sims[0].snapshot() == sims[1].snapshot()
	check(int(heard.get(&"rim", 0)) + int(heard.get(&"board", 0)) > 0 and int(heard.get(&"bounce", 0)) > 0, "Whole AI matches are heard hitting the rim or the board and the floor (%s)" % [heard])
	check(same, "Listening changes nothing: the same matches byte for byte")


func _test_web_samples() -> void:
	for web: bool in [false, true]:
		var audio := VersusAudio.new()
		root.add_child(audio)
		var handed: Array[AudioStream] = []
		audio.web = web
		audio.register_sample = func(stream: AudioStream) -> void: handed.append(stream)
		audio.setup(SOUNDS, 1)
		if not web:
			check(handed.is_empty(), "Off the Web no sound is handed to the browser")
		else:
			var missing: Array[StringName] = []
			for cue: StringName in SOUNDS.cues:
				if not handed.has(SOUNDS.cues[cue]):
					missing.append(cue)
			check(missing.is_empty(), "On the Web setup() hands every cue to the browser (missing %s)" % [missing])
			check(handed.has(SOUNDS.crowd) and handed.has(SOUNDS.music), "and the crowd and the music")
			var once := true
			for stream in handed:
				once = once and handed.count(stream) == 1
			check(once, "each sound once (%d sounds)" % handed.size())
		audio.free()


## A minute of crowd at 60 frames a second: the next player starts before the file ends, the two cross-fade at an even
## level, and the one that ends stops before the end of its file; nothing starts while paused.
func _test_crowd_crossfade() -> void:
	var audio := VersusAudio.new()
	root.add_child(audio)
	audio.set_process(false)
	audio.setup(SOUNDS, 1)
	audio.start_loops()
	var length := SOUNDS.crowd.get_length()
	var level := db_to_linear(SOUNDS.crowd_calm_db)
	var oldest := 0.0
	var worst := 0.0
	for frame in 60 * 60:
		audio._process(DT)
		audio.advance()
		oldest = maxf(oldest, audio._crowd_age)
		if audio._overlapping:
			var power := pow(db_to_linear(audio._crowd.volume_db), 2.0) + pow(db_to_linear(audio._crowd_next.volume_db), 2.0)
			worst = maxf(worst, absf(linear_to_db(sqrt(power)) - linear_to_db(level)))
	var turns := floori(60.0 / (length - VersusAudio.CROWD_MARGIN - VersusAudio.CROWD_FADE))
	check_eq(audio.crowd_starts, 1 + turns, "In a minute of a %.1f s crowd file a new player takes over %d times" % [length, turns])
	check(oldest < length - VersusAudio.CROWD_MARGIN + DT, "and the one that ends stops before its file does (at %.2f s)" % oldest)
	check(worst < 0.1, "The cross-fade keeps the crowd's level (off by %.3f dB at most)" % worst)
	await ticks(1)
	check(audio._crowd.playing, "The crowd still sounds after a minute")
	audio.set_paused(true)
	var starts := audio.crowd_starts
	for frame in 60 * 10:
		audio._process(DT)
	check_eq(audio.crowd_starts, starts, "While paused no crowd player starts")
	audio.stop_loops()
	audio.free()


func _test_screen_sounds() -> void:
	var screen := _screen(7)
	await ticks(1)
	var audio := screen.audio
	check(audio.loops_playing(), "The crowd and the music start with the match")
	_step(screen, PARAMS.inbound_ticks + 2)
	check_eq(_count(audio, &"beep"), 3, "3, 2, 1 beep once each")
	check_eq(_count(audio, &"whistle"), 1, "and the whistle starts the match")
	var sim := screen.sim
	for case: Array in [[&"rim", 300, &"rim"], [&"board", 300, &"board"], [&"bounce", 300, &"bounce"], [&"steal", 1, &"steal"],
			[&"super", 1, &"super"]]:
		sim.event.emit(sim.tick, case[0], case[1], 0)
		check(audio.played.back() == case[2], "%s plays %s" % [case[0], case[2]])
	sim.event.emit(sim.tick, &"block", 1, 0)
	check(&"block" in audio.played and audio.played.back() == &"ooh", "A block slaps and the crowd goes ooh")
	sim.event.emit(sim.tick, &"score", 0, 3)
	check(&"swish" in audio.played and audio.played.back() == &"cheer", "A basket swishes and the crowd cheers")
	check(screen.hud.score_flashing(0) and not screen.hud.score_flashing(1), "and the scorer's number flashes")
	sim.event.emit(sim.tick, &"over", 0, 0)
	check(audio.played.back() == &"buzzer", "The end sounds the buzzer")
	screen.pause()
	check(audio._crowd.stream_paused and audio._music.stream_paused, "The pause pauses the loops")
	screen.resume()
	check(not audio._crowd.stream_paused, "and play goes on with them")
	screen.queue_free()
	await ticks(1)


func _test_meter_and_dribble() -> void:
	var screen := _screen(8)
	await ticks(1)
	var audio := screen.audio
	var sim := screen.sim
	_step(screen, PARAMS.inbound_ticks + 2)
	var me := sim.athletes[screen.my_seat]
	sim.holder = screen.my_seat
	sim.ball_mode = MatchSim.BallMode.HELD
	me.action = AthleteState.Action.JUMP_SHOT
	var green := VersusHud.green_of(sim, screen.my_seat)
	me.action_tick = PARAMS.sweet_tick - ceili(green) - 3
	screen._refresh()
	var before := _count(audio, &"ding")
	for i in 4:
		me.action_tick += 1
		screen._refresh()
	check_eq(_count(audio, &"ding") - before, 1, "The bell rings once as the meter enters its green window")
	me.action = AthleteState.Action.FREE
	sim.holder = screen.my_seat
	sim.ball_mode = MatchSim.BallMode.HELD
	before = _count(audio, &"dribble")
	for i in 120:
		screen._refresh()
	var bounces := _count(audio, &"dribble") - before
	check(bounces >= 2 and bounces <= 12, "A dribble sounds when the drawn ball reaches the floor (%d in 2 s)" % bounces)
	screen.queue_free()
	await ticks(1)


func _test_big_moments() -> void:
	var screen := _screen(9)
	await ticks(1)
	var sim := screen.sim
	_step(screen, PARAMS.inbound_ticks + 2)
	sim.event.emit(sim.tick, &"shot", screen.my_seat, 100)
	check(&"perfect" in screen.audio.played and "HOÀN HẢO!" in screen.hud.words(), "A release in the green rings and says HOÀN HẢO!")
	check(screen.hud.meter_flashing(), "and the player's meter glows")
	_step(screen, FEEL.meter_flash_ticks + 1)
	check(not screen.hud.meter_flashing(), "for a moment")
	sim.event.emit(sim.tick, &"shot", screen.my_seat, 80)
	check(not screen.hud.meter_flashing(), "A release outside the green does not")
	var perfects := screen.audio.played.count(&"perfect")
	sim.event.emit(sim.tick, &"shot", 1 - screen.my_seat, 100)
	check_eq(screen.audio.played.count(&"perfect"), perfects, "nor the computer's release in the green")
	sim.event.emit(sim.tick, &"dunk", 1, 0)
	check(screen.hitstop_left >= FEEL.slam_hitstop_ticks and screen.audio.played.back() == &"dunk", "A dunk slams and holds the drawing")
	sim.rules.ticks_left = 0
	sim.event.emit(sim.tick, &"score", 1, 2)
	check("SÁT GIỜ!" in screen.hud.words(), "A basket after the clock ran out says SÁT GIỜ!")
	sim.rules.ticks_left = 5 * 60
	for i in 120:
		screen._refresh()
	check(is_equal_approx(screen.audio.crowd_db(), SOUNDS.crowd_tense_db), "The crowd is loud in the last seconds")
	sim.rules.ticks_left = 40 * 60
	sim.rules.score[0] = 9
	sim.rules.score[1] = 2
	for i in 120:
		screen._refresh()
	check(is_equal_approx(screen.audio.crowd_db(), SOUNDS.crowd_calm_db), "and calm when the match is not close")
	screen.queue_free()
	await ticks(1)


## A shot that would tie or win, flying in the last moment, is stepped once every slowmo_every frames offline.
func _test_slow_motion() -> void:
	var screen := _screen(10)
	await ticks(1)
	var sim := screen.sim
	_step(screen, PARAMS.inbound_ticks + 2)
	sim.ball_mode = MatchSim.BallMode.SHOT
	sim.shooter = 0
	sim.shot_points = 2
	sim.ball.hold(Vector3(0.0, 200.0, 200.0))
	sim.ball.launch(Vector3(0.0, -10.0, 300.0))
	sim.rules.ticks_left = 30
	sim.rules.score[0] = 4
	sim.rules.score[1] = 6
	check(screen.slow_motion(), "Two points behind, a two in the air with half a second left: slow motion")
	sim.rules.score[1] = 7
	check(not screen.slow_motion(), "not when it could not tie")
	sim.rules.score[1] = 3
	check(not screen.slow_motion(), "nor when the shooter already leads")
	sim.rules.score[1] = 6
	sim.rules.ticks_left = FEEL.slowmo_clock_ticks + 1
	check(not screen.slow_motion(), "nor earlier in the match")
	sim.rules.ticks_left = 30
	var tick := sim.tick
	_step(screen, FEEL.slowmo_every)
	check_eq(sim.tick - tick, 1, "The match steps once in %d frames" % FEEL.slowmo_every)
	screen.queue_free()
	await ticks(1)
