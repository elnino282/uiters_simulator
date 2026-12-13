extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/game_feel_test.gd
## The shared game feel (GameFeel): the tier values in its resource, what each tier does, the hit-stop cap, the trauma
## decay and its squared curve, the lean toward a hit, less motion, the chime's streak and its reset, fewer particles
## in a long rally, the Music bus's duck, the banner tapped away, and the event map of pool, table tennis and the
## classroom (the hit-stop never stops a match's step).

const PARAMS: GameFeelParams = preload("res://data/minigames/shared/game_feel.tres")
const POOL_SCENE := "res://scenes/minigames/pool/pool_match.tscn"
const PINGPONG_SCENE := "res://scenes/minigames/pingpong/pingpong_match.tscn"
const SMALL := GameFeel.Tier.SMALL
const MEDIUM := GameFeel.Tier.MEDIUM
const BIG := GameFeel.Tier.BIG
const LOSS := GameFeel.Tier.LOSS


func run_tests() -> void:
	_tier_values()
	await _tiers()
	await _hit_stop_cap()
	await _trauma()
	await _less_motion()
	await _streak()
	_rally()
	await _duck_and_skip()
	await _pool()
	await _pingpong()
	await _classroom()
	check(true, "Ran to the end")


func _feel() -> GameFeel:
	var feel := GameFeel.new()
	root.add_child(feel)
	return feel


func _tier_values() -> void:
	var stop := PARAMS.hit_stop_frames
	check(stop[SMALL] == 0 and stop[LOSS] == 0, "SMALL and LOSS never hit-stop")
	check(stop[MEDIUM] >= 3 and stop[MEDIUM] <= 5, "MEDIUM hit-stops 3 to 5 frames (50 to 80 ms)")
	check(stop[BIG] >= 6 and stop[BIG] <= GameFeel.MAX_HIT_STOP_FRAMES, "BIG hit-stops 6 to 9 frames")
	check_eq(GameFeel.MAX_HIT_STOP_FRAMES, 9, "The hit-stop cap is 9 frames (150 ms)")
	check(is_zero_approx(PARAMS.trauma[SMALL]) and is_zero_approx(PARAMS.trauma[LOSS]), "SMALL and LOSS never shake")
	check(is_equal_approx(PARAMS.trauma[MEDIUM], 0.6) and is_equal_approx(PARAMS.trauma[BIG], 0.95), "MEDIUM adds 0.6 trauma, BIG 0.95")
	var medium_px := PARAMS.max_offset * GameFeel.shake_amount(PARAMS.trauma[MEDIUM])
	var big_px := PARAMS.max_offset * GameFeel.shake_amount(PARAMS.trauma[BIG])
	check(medium_px >= 2.0 and medium_px <= 3.0, "MEDIUM shakes about 2-3 px at its peak (%.1f)" % medium_px)
	check(big_px >= 5.0 and big_px <= 6.0, "BIG shakes about 5-6 px at its peak (%.1f)" % big_px)
	var bits := PARAMS.particles
	check(bits[SMALL] <= 4 and bits[MEDIUM] >= 8 and bits[MEDIUM] <= 12 and bits[BIG] <= 32 and bits[LOSS] == 0,
			"Particles: SMALL 0-4, MEDIUM 8-12, BIG at most 32, LOSS none")
	check(PARAMS.popup_rise >= 12.0 and PARAMS.popup_rise <= 16.0, "The '+N' rises 12 to 16 px")
	check(is_equal_approx(PARAMS.popup_seconds, 0.6) and is_equal_approx(PARAMS.popup_fade, 0.2), "over 0.6 s, fading in its last 0.2 s")
	check(PARAMS.banner_seconds >= 1.5 and PARAMS.banner_seconds <= 2.0, "The banner stays 1.5 to 2 s")
	check_eq(PARAMS.level_db.size(), 4, "Each tier has its own gain")
	check(PARAMS.chime.get_length() <= 0.22 and PARAMS.soft.get_length() <= 0.31, "Short point and loss cues")
	var jingle := PARAMS.jingle.get_length()
	check(jingle >= 2.0 and jingle <= 3.0, "The win jingle lasts 2 to 3 s (%.2f)" % jingle)
	check(is_equal_approx(PARAMS.duck_db, 6.0), "The Music bus ducks 6 dB under it")
	check(is_equal_approx(PARAMS.pitch_jitter, 0.05) and PARAMS.streak_steps == 5, "SMALL's pitch ±5%, a streak of at most 5 semitones")
	check(is_equal_approx(PARAMS.trauma_decay, 1.5) and is_equal_approx(PARAMS.max_offset, 6.0) and PARAMS.max_rotation_deg <= 1.0,
			"Trauma decays 1.5 a second, at most 6 px and 1 degree")
	check(not PARAMS.loss_lines.is_empty() and PARAMS.loss_lines.has("Ván sau nhé"), "A loss has kind lines")
	for stream: AudioStream in [PARAMS.tap, PARAMS.chime, PARAMS.soft]:
		check(stream != null and stream.get_length() < 1.0, "%s is a short sound" % stream.resource_path.get_file())


func _tiers() -> void:
	var feel := _feel()
	await ticks(1)
	var small := feel.play(SMALL, Vector2(200, 200))
	check(small.hit_stop_frames == 0 and is_zero_approx(small.trauma) and not feel.is_frozen(), "SMALL: no hit-stop, no shake")
	check_eq(small.particles, 3, "SMALL: three sparks")
	check(small.pitch >= 0.95 and small.pitch <= 1.05 and small.sound == PARAMS.tap, "SMALL: the tap at a pitch within ±5%")
	var medium := feel.play(MEDIUM, Vector2(200, 200), 2)
	check(is_equal_approx(feel._players[1].volume_db, PARAMS.level_db[MEDIUM]), "Point uses its own gain")
	check_eq(medium.hit_stop_frames, PARAMS.hit_stop_frames[MEDIUM], "MEDIUM: its hit-stop")
	check(feel.is_frozen() and is_equal_approx(medium.trauma, PARAMS.trauma[MEDIUM]), "MEDIUM: frozen, its trauma")
	check(medium.popup == "+2" and medium.particles == PARAMS.particles[MEDIUM] and medium.sound == PARAMS.chime, "MEDIUM: '+2', sparks, the chime")
	check(feel.get_node("Sparks1").speed_scale == 0.0, "The hit-stop freezes the sparks")
	feel.advance(0.2)
	check(not feel.is_frozen() and feel.get_node("Sparks1").speed_scale == 1.0, "and lets them go after it")
	var big := feel.play(BIG, Vector2(320, 180), 0, {"line": "Bạn thắng"})
	check(big.banner and feel.holds_result() and big.particles == 32 and big.sound == PARAMS.jingle, "BIG: banner, 32 confetti, the jingle")
	check_eq(big.hit_stop_frames, PARAMS.hit_stop_frames[BIG], "BIG: its hit-stop")
	feel.stop()
	check(not feel.holds_result() and is_zero_approx(feel.trauma) and not feel.is_frozen(), "stop() ends everything at once")
	var loss := feel.play(LOSS, Vector2(320, 180))
	check(loss.hit_stop_frames == 0 and is_zero_approx(loss.trauma) and not loss.banner, "LOSS: no hit-stop, no shake, no banner")
	check(PARAMS.loss_lines.has(loss.popup) and loss.sound == PARAMS.soft, "LOSS: a kind line and the soft sound")
	feel.hud_bottom = 24.0
	check_eq(feel.spawn_point(Vector2(100, 200)), Vector2(100, 188), "Pop-ups start above the scoring point")
	check_eq(feel.spawn_point(Vector2(100, 20)), Vector2(100, 36), "and never over the HUD strip")
	check(feel.find_children("*", "ColorRect", true, false).is_empty(), "Nothing flashes")
	feel.queue_free()


func _hit_stop_cap() -> void:
	var feel := _feel()
	await ticks(1)
	var greedy := PARAMS.duplicate() as GameFeelParams
	greedy.hit_stop_frames = PackedInt32Array([0, 30, 60, 0])
	feel.params = greedy
	check_eq(feel.play(BIG, Vector2(320, 180), 0, {"sound": false}).hit_stop_frames, 9, "A resource asking for 60 frames gets 9")
	check_eq(feel.hit_stop(40), 9, "and so does hit_stop(40)")
	feel.advance(4.0 / 60.0)
	feel.hit_stop(9)
	feel.advance(9.0 / 60.0 - 0.001)
	check(feel.is_frozen(), "A new hit-stop during one holds")
	feel.advance(0.002)
	check(not feel.is_frozen(), "but never past 9 frames from its own start")
	feel.stop()
	feel.queue_free()


func _trauma() -> void:
	check(is_equal_approx(GameFeel.shake_amount(0.5), 0.25) and is_equal_approx(GameFeel.shake_amount(1.0), 1.0), "The shake is trauma squared")
	check(is_zero_approx(GameFeel.shake_amount(-1.0)) and is_equal_approx(GameFeel.shake_amount(2.0), 1.0), "within 0…1")
	check(is_equal_approx(GameFeel.decayed(1.0, 1.5, 0.5), 0.25) and is_zero_approx(GameFeel.decayed(0.3, 1.5, 1.0)), "Trauma decays 1.5 a second, to 0")
	var feel := _feel()
	await ticks(1)
	var target := Node2D.new()
	target.position = Vector2(50, 40)
	root.add_child(target)
	feel.bind(target)
	feel.add_trauma(0.6)
	feel.advance(0.2)
	check(is_equal_approx(feel.trauma, 0.3), "0.6 trauma is 0.3 after 0.2 s")
	var widest := 0.0
	var moved := false
	feel.trauma = 1.0
	for frame in 30:
		feel.advance(1.0 / 60.0)
		widest = maxf(widest, maxf(absf(feel.offset.x), absf(feel.offset.y)))
		moved = moved or target.position != Vector2(50, 40)
	check(moved and widest <= PARAMS.max_offset + 0.5, "The target shakes, at most max_offset (%.1f px)" % widest)
	check(feel.offset == feel.offset.round(), "by whole pixels")
	feel.trauma = 0.2
	feel.advance(1.0 / 60.0)
	check(maxf(absf(feel.offset.x), absf(feel.offset.y)) <= PARAMS.max_offset * 0.04 + 0.5, "Small trauma barely moves (squared)")
	feel.advance(1.0)
	check_eq(target.position, Vector2(50, 40), "and the target is back once trauma is gone")
	var lean := 0.0
	for frame in 120:
		feel.trauma = 1.0
		feel.add_trauma(0.1, Vector2.RIGHT)
		feel.advance(1.0 / 60.0)
		lean += feel.offset.x
	check(lean > 0.0, "The shake leans toward the hit's direction")
	feel.calm = true
	check(is_zero_approx(feel.trauma) and is_zero_approx(feel.add_trauma(0.6)), "Calm (aiming): nothing shakes")
	feel.calm = false
	feel.stop()
	target.queue_free()
	feel.queue_free()


func _less_motion() -> void:
	var feel := _feel()
	await ticks(1)
	feel.reduced_motion = true
	var medium := feel.play(MEDIUM, Vector2(200, 200), 1)
	check(medium.hit_stop_frames == 0 and not feel.is_frozen(), "Less motion: no hit-stop")
	check(is_zero_approx(medium.trauma) and is_zero_approx(feel.trauma), "no shake")
	check_eq(medium.particles, PARAMS.particles[MEDIUM] / 2, "half the particles")
	check(medium.popup == "+1" and medium.sound == PARAMS.chime, "the pop-up and the sound stay")
	var big := feel.play(BIG, Vector2(320, 180))
	check(big.banner and big.particles == 16 and big.hit_stop_frames == 0, "BIG: the banner, 16 confetti, no hit-stop")
	check_eq(feel.hit_stop(9), 0, "hit_stop() does nothing")
	feel.stop()
	feel.queue_free()


func _streak() -> void:
	var feel := _feel()
	await ticks(1)
	var pitches: Array[float] = []
	for success in 7:
		pitches.append(float(feel.play(MEDIUM, Vector2(200, 200), 1, {"hit_stop": false}).pitch))
	check(is_equal_approx(pitches[0], 1.0) and is_equal_approx(pitches[1], pow(2.0, 1.0 / 12.0)), "Each success in a row is a semitone higher")
	check(is_equal_approx(pitches[5], pow(2.0, 5.0 / 12.0)) and is_equal_approx(pitches[6], pitches[5]), "at most 5 semitones")
	feel.miss()
	check(is_equal_approx(float(feel.play(MEDIUM, Vector2(200, 200), 1).pitch), 1.0), "A miss starts the streak again")
	feel.play(MEDIUM, Vector2(200, 200), 1)
	feel.play(LOSS, Vector2(200, 200))
	check_eq(feel.streak, 0, "So does a loss")
	check(is_equal_approx(GameFeel.streak_pitch(9, 5), pow(2.0, 5.0 / 12.0)), "streak_pitch caps the steps")
	feel.stop()
	feel.queue_free()


func _rally() -> void:
	var feel := GameFeel.new()
	var counts: Array[int] = []
	for rally in [0, 6, 12, 18, 30, 100]:
		counts.append(feel.particle_count(MEDIUM, rally))
	check_eq(counts[0], PARAMS.particles[MEDIUM], "A short rally keeps every particle")
	var falling := true
	for index in range(1, counts.size()):
		falling = falling and counts[index] <= counts[index - 1]
	check(falling and counts[1] < counts[0] and counts[-1] > 0, "A long rally loses them step by step, a few stay (%s)" % [counts])
	feel.free()


func _duck_and_skip() -> void:
	var feel := _feel()
	await ticks(1)
	var bus := AudioServer.get_bus_index(&"Music")
	check(bus >= 0, "There is a Music bus")
	var before := AudioServer.get_bus_volume_db(bus)
	feel.play(BIG, Vector2(320, 180))
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), before - 6.0), "The jingle ducks the Music bus 6 dB")
	feel.advance(PARAMS.jingle.get_length() + 0.05)
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), before), "and puts it back after it")
	feel.play(BIG, Vector2(320, 180))
	check(feel.holds_result(), "The banner holds the result")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	(feel.get_node("Banner") as Celebration)._gui_input(click)
	check(not feel.holds_result(), "A click puts the banner away and lets the result come")
	check(not feel._jingle_player.playing and is_equal_approx(AudioServer.get_bus_volume_db(bus), before),
			"Skip stops the jingle and restores music before leaving")
	feel.play(BIG, Vector2.ZERO)
	AudioServer.set_bus_volume_db(bus, before - 2.0)
	feel.stop()
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), before - 2.0), "Keep a slider change during the win")
	AudioServer.set_bus_volume_db(bus, before)
	feel.play(BIG, Vector2.ZERO)
	feel.queue_free()
	await ticks(1)
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), before), "Leaving puts the Music bus back too")


func _pool() -> void:
	var played := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 5, 0, false)
	played.phase = PoolMatch.Phase.MOVING
	played.turn = 0
	check(PoolScreen.pot_counts(played, 0, 3, false), "Pool: on an open table any ball the player pots counts")
	check(not PoolScreen.pot_counts(played, 0, PoolSim.CUE, false), "never the cue ball")
	check(not PoolScreen.pot_counts(played, 0, PoolSim.EIGHT, false), "nor the 8 (the win is its feel)")
	check(not PoolScreen.pot_counts(played, 1, 3, false), "nor a ball potted on the other seat's shot")
	played.groups = PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
	check(PoolScreen.pot_counts(played, 0, 3, false) and not PoolScreen.pot_counts(played, 0, 11, false), "with groups, only the player's own")
	check(PoolScreen.pot_counts(played, 0, PoolSim.EIGHT, true), "Practice: every ball but the cue ball")
	var screen := (load(POOL_SCENE) as PackedScene).instantiate() as PoolScreen
	root.add_child(screen)
	await ticks(1)
	screen.begin_practice(3)
	await ticks(2)
	var feel := screen.feel
	check(feel != null and feel.get_index() < screen.hud.get_index(), "Pool: the game feel is under the HUD")
	check(feel.calm, "Nothing shakes while the shot is aimed")
	var before := screen.game.ticks
	feel.hit_stop(9)
	await ticks(3)
	check(screen.table_view.frozen and screen.game.ticks > before, "A hit-stop holds the table's drawing, the match steps on")
	await ticks(10)
	check(not screen.table_view.frozen, "and the table moves again after it")
	screen.game.sim.hits = PackedInt32Array([PoolSim.HIT_POCKET, 1, 0, 250])
	screen._feel_hits(screen.game.sim)
	screen.game.sim.hits.clear()
	check(feel.last.sound == null and feel.last.popup == "+1" and feel.streak == 1, "Pot: visual streak without chime")
	screen._on_event(&"foul", 1, PoolRules.Foul.SCRATCH)
	screen._on_event(&"win", 0, 0)
	check(not screen._pending_foul and not screen.audio.played.has(&"foul"), "A deciding foul leaves only the result cue")
	check_eq(feel.last.tier, BIG, "A won match is BIG")
	screen._on_event(&"win", 1, 0)
	check_eq(feel.last.tier, LOSS, "a lost one LOSS")
	feel.stop()
	feel.play(MEDIUM, Vector2(200, 200), 1, {"sound": false})
	screen._on_event(&"shot", 0, 300)
	screen._on_event(&"turn", 0, 0)
	check_eq(feel.streak, 0, "A shot that pots none of the player's balls starts the streak again")
	check(not PoolWiring.result_ready(PoolWiring.RESULT_SECONDS - 0.1, false), "Online pool: the result waits for the last ball")
	check(PoolWiring.result_ready(PoolWiring.RESULT_SECONDS, false), "then shows when nothing is celebrated")
	check(not PoolWiring.result_ready(PoolWiring.RESULT_SECONDS, true), "but waits while the win's banner or jingle holds it")
	var waited := PoolWiring.RESULT_SECONDS
	while not PoolWiring.result_ready(waited, true) and waited < 60.0:
		waited += PoolWiring.RESULT_POLL_SECONDS
	check(absf(waited - PoolWiring.RESULT_CAP_SECONDS) < PoolWiring.RESULT_POLL_SECONDS,
			"A stuck feel never blocks it: shown at the cap (%.1f s)" % waited)
	check(PoolWiring.RESULT_CAP_SECONDS >= maxf(PARAMS.banner_seconds, PARAMS.jingle.get_length()) + 0.5,
			"and the cap outlasts the banner and the jingle")
	screen.queue_free()
	await ticks(1)


func _pingpong() -> void:
	var screen := (load(PINGPONG_SCENE) as PackedScene).instantiate() as PingpongScreen
	root.add_child(screen)
	await ticks(1)
	screen.begin(&"easy", 9)
	await ticks(2)
	var feel := screen.feel
	check(feel != null and feel.get_index() < screen.hud.get_index(), "Table tennis: the game feel is under the HUD")
	screen._on_point(screen.my_seat, &"winner")
	check(feel.last.tier == MEDIUM and feel.last.popup == "+1", "The player's point is MEDIUM with '+1'")
	var before := screen.game.tick
	await ticks(2)
	check(feel.is_frozen() and screen.game.tick > before, "Its hit-stop leaves the match stepping")
	screen._on_point(1 - screen.my_seat, &"winner")
	check_eq(feel.streak, 0, "A point lost starts the streak again")
	screen._on_finished(screen.my_seat)
	check(feel.last.tier == BIG and feel.holds_result(), "A won match is BIG and holds the result")
	screen._on_finished(1 - screen.my_seat)
	check_eq(feel.last.tier, LOSS, "a lost one LOSS")
	var settings := LocalSettings.new("user://game_feel_test.cfg")
	settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, true)
	screen.settings = settings
	screen.begin(&"easy", 9)
	check(feel.reduced_motion, "Less motion from Cài đặt reaches table tennis")
	screen.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://game_feel_test.cfg"))
	await ticks(1)


func _classroom() -> void:
	var hud := Control.new()
	root.add_child(hud)
	var ui := UiAudio.new()
	hud.add_child(ui)
	var screen := ClassroomScreen.new()
	hud.add_child(screen)
	await ticks(1)
	var feel := screen.feel
	screen.show_choices({"number": 0, "choices": ["A", "B", "C", "D"], "answer_ms": 10000})
	screen._tiles[1].pressed.emit()
	check(feel.last.sound == PARAMS.tap and not ui.played.has(&"confirm"), "An answer plays only the tap")
	screen.show_reveal({"number": 0, "round": 1, "choice": 1, "correct": true, "answer": 1, "points": 120, "ms": 2000,
			"counts": [0, 1, 0, 0]})
	check(feel.last.tier == MEDIUM and feel.last.popup == "+120", "Classroom: a right answer is MEDIUM with '+120'")
	check(feel.last.hit_stop_frames == 0 and is_zero_approx(feel.last.trauma), "with no hit-stop and no shake")
	check_eq(screen.audio.played[-1], &"ting", "and the classroom's own ting")
	screen.show_reveal({"number": 0, "round": 1, "choice": 2, "correct": false, "answer": 1, "points": 0, "counts": [0, 1, 1, 0]})
	check(feel.streak == 0 and screen.audio.played[-1] == &"bup", "A wrong one starts the streak again (bụp)")
	screen.show_podium({"rank": 5, "count": 12, "top": []})
	check(feel.last.tier != BIG, "Fifth place is not celebrated")
	screen.show_podium({"rank": 2, "count": 12, "top": []})
	check(feel.last.tier == BIG and feel.last.banner, "A top three is BIG")
	check(feel.last.hit_stop_frames == 0 and is_zero_approx(feel.last.trauma) and is_zero_approx(feel.trauma)
			and not feel.is_frozen(), "with no hit-stop and no shake (the podium stays still)")
	check(feel.last.particles > 0 and feel.last.sound == PARAMS.jingle, "but its confetti, banner and jingle")
	feel.stop()
	screen.show_podium({"rank": 2, "count": 12, "top": []})
	check(not feel.holds_result(), "and only once a lesson")
	hud.queue_free()
	await ticks(1)
