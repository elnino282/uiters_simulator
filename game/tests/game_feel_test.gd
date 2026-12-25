extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/game_feel_test.gd
## The shared game feel (GameFeel): the tier values in its resource, what each tier does, the hit-stop cap, the trauma
## decay and its squared curve, the lean toward a hit, less motion, the chime's streak and its reset, fewer particles
## in a long rally, the Music bus's duck, and the event map of pool, table tennis and the classroom (the hit-stop never
## stops a match's step). The end of a match (PX-43): its length, the word, the close line, the skip, the phone's
## vibration and its setting, less motion, the result that slides up, and that the seven screens wait the same time.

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
	await _duck()
	await _redraws()
	await _end_sequence()
	await _end_outcomes()
	await _end_skip()
	await _end_less_motion()
	await _end_vibration()
	await _end_slide()
	_end_everywhere()
	await _end_on_screens()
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
	check_eq(stop[BIG], 6, "The end of a match holds the picture 6 frames")
	check(PARAMS.end_seconds + ResultSlide.SECONDS <= 1.8, "The end and the result's slide last at most 1.8 s")
	check_eq(PARAMS.vibration_ms, 30, "The phone vibrates 30 ms")
	check_eq(PARAMS.level_db.size(), 4, "Each tier has its own gain")
	check(PARAMS.chime.get_length() <= 0.22 and PARAMS.soft.get_length() <= 0.31, "Short point and loss cues")
	var jingle := PARAMS.jingle.get_length()
	var lands := PARAMS.hit_stop_frames[BIG] / GameFeel.FPS + PARAMS.land_seconds
	check(jingle >= 0.8 and lands + jingle <= PARAMS.end_seconds, "The win jingle is short and ends with the sequence (%.2f s)" % jingle)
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
	var big := feel.play(BIG, Vector2(320, 180))
	check(feel.holds_result() and big.particles == 32 and big.sound == PARAMS.jingle, "BIG: 32 confetti, the jingle")
	check_eq(big.hit_stop_frames, PARAMS.hit_stop_frames[BIG], "BIG: its hit-stop")
	feel.stop()
	check(not feel.holds_result() and is_zero_approx(feel.trauma) and not feel.is_frozen(), "stop() ends everything at once")
	var loss := feel.play(LOSS, Vector2(320, 180))
	check(loss.hit_stop_frames == 0 and is_zero_approx(loss.trauma), "LOSS: no hit-stop, no shake")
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


## Nothing on show: nothing is drawn again. A pop-up is drawn at once, and cleared also when one long frame ends it.
func _redraws() -> void:
	var feel := _feel()
	feel.set_process(false)
	await ticks(2)
	var drawn := record(feel.draw)
	for i in 30:
		feel.advance(1.0 / 60.0)
		await ticks(1)
	check_eq(drawn.size(), 0, "Idle: no redraw")
	feel.advance(1.0 / 60.0)
	feel.play(MEDIUM, Vector2(200, 200), 2, {"sound": false, "hit_stop": false})
	await ticks(1)
	check_eq(drawn.size(), 1, "A pop-up after this frame's step is drawn in this frame")
	feel.advance(5.0)
	await ticks(1)
	check(feel._popups.is_empty() and drawn.size() == 2, "One long frame ends it: drawn again, so it leaves the screen")
	feel.advance(1.0 / 60.0)
	await ticks(1)
	check_eq(drawn.size(), 2, "and idle again")
	feel.stop()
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
	check(big.particles == 16 and big.hit_stop_frames == 0, "BIG: 16 confetti, no hit-stop")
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


func _duck() -> void:
	var feel := _feel()
	await ticks(1)
	var bus := AudioServer.get_bus_index(&"Music")
	check(bus >= 0, "There is a Music bus")
	var before := AudioServer.get_bus_volume_db(bus)
	feel.play(BIG, Vector2(320, 180))
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), before - 6.0), "The jingle ducks the Music bus 6 dB")
	feel.advance(PARAMS.jingle.get_length() + 0.05)
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), before), "and puts it back after it")
	feel.play(BIG, Vector2.ZERO)
	AudioServer.set_bus_volume_db(bus, before - 2.0)
	feel.stop()
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), before - 2.0), "Keep a slider change during the win")
	AudioServer.set_bus_volume_db(bus, before)
	feel.play(BIG, Vector2.ZERO)
	feel.queue_free()
	await ticks(1)
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), before), "Leaving puts the Music bus back too")


## A match screen's stand-in: a page under a host, with the feel in it, as every screen has it.
func _page() -> Array:
	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var page := Control.new()
	host.add_child(page)
	var feel := GameFeel.new()
	page.add_child(feel)
	return [host, page, feel]


func _click(pressed: bool = true) -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	return click


## A win, frame by frame: 6 frames held, the word lands, then the shake, the confetti and the jingle, and it is over
## in time.
func _end_sequence() -> void:
	var made := _page()
	var feel := made[2] as GameFeel
	await ticks(1)
	check_eq(feel.finish(GameFeel.Outcome.WIN, {"line": GameFeel.CLOSE_LINE}), 6, "A win holds the picture for 6 frames")
	check(feel.is_frozen() and feel.holds_result() and not feel._landed, "and the word has not landed yet")
	var frozen := 0
	var landed := -1
	var frames := 0
	while feel.holds_result() and frames < 300:
		await ticks(1)
		frames += 1
		frozen += int(feel.is_frozen())
		if feel._landed and landed < 0:
			landed = frames
			check(feel.trauma > 0.0 and feel.last.tier == BIG and feel._jingle_player.stream == PARAMS.jingle,
					"With the word come the shake, the confetti and the jingle")
	check(frozen >= 4 and frozen <= 6, "The hit-stop is over after 6 frames (%d)" % frozen)
	check(landed > 6 and landed <= 16, "The word lands right after it (frame %d)" % landed)
	check(absi(frames - GameFeel.hold_frames()) <= 1, "The sequence is over after %d frames (%d)" % [GameFeel.hold_frames(), frames])
	check(frames / GameFeel.FPS + ResultSlide.SECONDS <= 1.8, "in time for the result to be up within 1.8 s")
	check_eq(feel.end_word(), GameFeel.WIN_WORD, "The word stays until the result takes the screen")
	check_eq(feel.end_line(), "Sát nút!", "and so does the line of a close match")
	(made[0] as Node).queue_free()
	await ticks(1)


func _end_outcomes() -> void:
	var made := _page()
	var feel := made[2] as GameFeel
	await ticks(1)
	check_eq(feel.finish(GameFeel.Outcome.LOSS, {"line": GameFeel.CLOSE_LINE}), 0, "A loss has no hit-stop")
	check(feel.last.tier == LOSS and feel.last.sound == PARAMS.soft and PARAMS.loss_lines.has(feel.last.popup), "It is the LOSS tier: the soft sound, a kind line")
	check(feel.end_word().is_empty() and feel.end_line() == "Sát nút!" and is_zero_approx(feel.trauma), "no big word, no shake, the close line")
	await ticks(GameFeel.hold_frames() + 1)
	check(not feel.holds_result(), "and it lasts as long as a win")
	feel.finish(GameFeel.Outcome.EVEN, {"word": GameFeel.DRAW_WORD})
	await ticks(20)
	check(feel.end_word() == "HÒA" and feel.last.popup == "" and feel.last.sound == PARAMS.soft and is_zero_approx(feel.trauma), "A draw lands HÒA softly")
	feel.stop()
	check(not feel.holds_result() and feel.end_word().is_empty(), "stop() ends it")
	check(GameFeel.close_rally(15, 14, 11) and GameFeel.close_rally(12, 10, 11), "One point apart or past 10-10 is close")
	check(not GameFeel.close_rally(11, 9, 11) and not GameFeel.close_rally(7, 6, 11), "11-9 is not, nor a match somebody left at 7-6")
	(made[0] as Node).queue_free()
	await ticks(1)


## Any new key, click or tap ends it at once; echoes, releases and the wheel do not, nor a card's clicks or typing.
func _end_skip() -> void:
	var made := _page()
	var feel := made[2] as GameFeel
	await ticks(1)
	var bus := AudioServer.get_bus_index(&"Music")
	var before := AudioServer.get_bus_volume_db(bus)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	key.pressed = true
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	for event: InputEvent in [key, _click(), tap]:
		feel.finish(GameFeel.Outcome.WIN)
		await ticks(20)
		check(feel.holds_result() and feel.trauma > 0.0, "The sequence runs")
		root.push_input(event)
		check(not feel.holds_result() and feel.end_word().is_empty() and is_zero_approx(feel.trauma), "%s skips it at once" % event.get_class())
		check(not feel._jingle_player.playing and is_equal_approx(AudioServer.get_bus_volume_db(bus), before), "with its jingle, and the music is back")
	feel.finish(GameFeel.Outcome.WIN)
	root.push_input(_click())
	check(not feel.holds_result() and not feel.is_frozen(), "also during the hit-stop")
	var held := key.duplicate() as InputEventKey
	held.echo = true
	var wheel := _click()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	feel.finish(GameFeel.Outcome.WIN)
	for event: InputEvent in [held, _click(false), wheel]:
		root.push_input(event)
	check(feel.holds_result(), "A held key, a release and the wheel do not")
	feel.finish(GameFeel.Outcome.WIN, {"skippable": false})
	root.push_input(_click())
	check(feel.holds_result(), "A click on a card over the match is the card's")
	var chat := LineEdit.new()
	(made[1] as Node).add_child(chat)
	chat.grab_focus()
	feel.finish(GameFeel.Outcome.WIN)
	root.push_input(key)
	check(feel.holds_result() and chat.text.is_empty() == (key.unicode == 0), "Typing in the chat does not skip it")
	(made[0] as Node).queue_free()
	await ticks(1)


func _end_less_motion() -> void:
	var made := _page()
	var feel := made[2] as GameFeel
	await ticks(1)
	var settings := LocalSettings.new("user://game_feel_end_test.cfg")
	settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, true)
	TouchSettings.set_mode(settings, TouchSettings.Mode.ON)
	feel.follow(settings)
	check_eq(feel.finish(GameFeel.Outcome.WIN), 0, "Less motion: no hit-stop")
	check(feel._landed and is_zero_approx(feel.trauma), "the word stands at once, nothing shakes")
	check(feel.last.particles == 16 and feel.last.sound == PARAMS.jingle, "half the confetti, the jingle stays")
	check(feel.vibrated == 0 and not feel.slides(), "nothing vibrates and the result will not slide")
	await ticks(GameFeel.hold_frames() + 1)
	check(not feel.holds_result(), "It lasts as long")
	(made[0] as Node).queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://game_feel_end_test.cfg"))
	await ticks(1)


## 30 ms on a phone as the word lands, unless Cài đặt turns it off; never on a computer.
func _end_vibration() -> void:
	var made := _page()
	var feel := made[2] as GameFeel
	await ticks(1)
	var settings := LocalSettings.new("user://game_feel_end_test.cfg")
	for case: Array in [[TouchSettings.Mode.ON, true, 30], [TouchSettings.Mode.ON, false, 0], [TouchSettings.Mode.OFF, true, 0]]:
		TouchSettings.set_mode(settings, case[0])
		settings.set_value(SettingsPage.SECTION, SettingsPage.VIBRATION, case[1])
		feel.follow(settings)
		feel.vibrated = 0
		feel.finish(GameFeel.Outcome.WIN)
		check_eq(feel.vibrated, 0, "Nothing vibrates before the word lands")
		await ticks(20)
		check_eq(feel.vibrated, case[2], "Touch %s, vibration %s: %d ms" % case)
	check(SettingsPage.vibrates(null) and SettingsPage.vibrates(LocalSettings.new("user://no_such_file.cfg")), "It is on by default")
	(made[0] as Node).queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://game_feel_end_test.cfg"))
	await ticks(1)


## The result that replaces the screen slides up by itself, its layout untouched, and takes the presses meanwhile.
func _end_slide() -> void:
	for scene: String in ["res://scenes/minigames/basketball/versus_result.tscn", "res://scenes/minigames/basketball/shootout_result.tscn"]:
		for skipped: bool in [false, true]:
			var made := _page()
			var host := made[0] as Control
			var feel := made[2] as GameFeel
			await ticks(1)
			feel.finish(GameFeel.Outcome.WIN)
			await ticks(20)
			if skipped:
				feel.skip()
			else:
				await ticks(GameFeel.hold_frames())
			# As the wirings swap their screens.
			host.remove_child(made[1])
			(made[1] as Node).queue_free()
			var result := (load(scene) as PackedScene).instantiate() as Control
			host.add_child(result)
			var cards := ResultSlide.cards_of(result)
			var card := cards[0] as Control
			var place := card.position
			var name := scene.get_file().get_basename()
			check(result.has_node("ResultSlide") and not cards.is_empty(), "%s: the slide found it" % name)
			check(card.offset_transform_enabled != skipped, "%s: it starts lower unless the end was skipped (%s)" % [name, skipped])
			check(not (result.get_node("Overlay") as Control).offset_transform_enabled, "The court behind it stands still")
			root.push_input(_click())
			check(root.is_input_handled(), "A second press is not the result's yet")
			check(not card.offset_transform_enabled, "and a press puts the cards in their place")
			await ticks(ceili(ResultSlide.SECONDS * GameFeel.FPS) + 2)
			check(not result.has_node("ResultSlide") and card.position == place and card.offset_transform_position == Vector2.ZERO,
					"%s: then nothing is left of it" % name)
			host.queue_free()
			await ticks(1)


## Every screen keeps its match on show for the same time.
func _end_everywhere() -> void:
	for waits: Array in [["bóng rổ", VersusScreen.END_TICKS], ["bóng đá", FootballVersusScreen.END_TICKS],
			["cầu lông", BadmintonVersusScreen.FINISH_TICKS], ["bida", PoolScreen.FINISH_TICKS], ["bóng bàn", PingpongScreen.FINISH_TICKS]]:
		check_eq(waits[1], GameFeel.hold_frames(), "%s waits for the shared end" % waits[0])


## The six match screens (the classroom has its own test below), each brought to its end: the same feel, its word and line,
## the result held back, and reported at once when the player presses a key.
func _end_on_screens() -> void:
	var close := GameFeel.CLOSE_LINE
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	key.pressed = true
	for case: Array in [
			["bóng rổ", "res://scenes/minigames/basketball/versus.tscn", GameFeel.WIN_WORD, close],
			["bóng đá", "res://scenes/minigames/head_football/football_versus.tscn", GameFeel.WIN_WORD, close],
			["bóng đá hòa", "res://scenes/minigames/head_football/football_versus.tscn", GameFeel.DRAW_WORD, ""],
			["cầu lông", "res://scenes/minigames/badminton/badminton_versus.tscn", GameFeel.WIN_WORD, close],
			["bida", POOL_SCENE, GameFeel.WIN_WORD, close],
			["bóng bàn", PINGPONG_SCENE, GameFeel.WIN_WORD, close],
			["ném bóng", "res://scenes/minigames/basketball/shootout.tscn", ShootoutScreen.TIME_UP_WORD, ""],
			]:
		for skipped: bool in [false, true]:
			var name: String = case[0]
			var screen := (load(case[1]) as PackedScene).instantiate() as Control
			root.add_child(screen)
			await ticks(1)
			var reports := record(screen.get(&"round_finished") if screen is ShootoutScreen else screen.get(&"match_finished"))
			var feel := _end_match(name, screen)
			var waited := 0
			while feel.end_word().is_empty() and waited < 5:
				await ticks(1)
				waited += 1
			check(feel.end_word() == case[2] and feel.end_line() == case[3], "%s: '%s' '%s'" % [name, feel.end_word(), feel.end_line()])
			check(feel.is_frozen() and reports.is_empty(), "%s: the picture is held, nothing is reported yet" % name)
			var frames := 0
			if skipped:
				await ticks(20)
				root.push_input(key)
				await ticks(2)
				check(reports.size() == 1, "%s: a key brings the result at once" % name)
			else:
				while reports.is_empty() and frames < 200:
					await ticks(1)
					frames += 1
				check(absi(frames - GameFeel.hold_frames()) <= 2, "%s: the result comes after %d frames" % [name, frames])
			await ticks(3)
			check_eq(reports.size(), 1, "%s: one report" % name)
			screen.queue_free()
			await ticks(1)


## Brings `screen`'s match to its end (won by one point where there is a rival) and gives its feel.
func _end_match(name: String, screen: Control) -> GameFeel:
	if screen is VersusScreen:
		var match_screen := screen as VersusScreen
		match_screen.start(&"npc_1v1", &"easy", 1)
		match_screen.sim.rules.score = PackedInt32Array([9, 10])
		match_screen.sim.rules.ticks_left = 0
		match_screen.sim._score(0, 2, 0)
		return match_screen.ending
	if screen is FootballVersusScreen:
		var match_screen := screen as FootballVersusScreen
		match_screen.start(&"easy", 1)
		match_screen.sim.phase = FootballMatch.Phase.LIVE
		match_screen.sim.score = PackedInt32Array([1, 1] if name.ends_with("hòa") else [2, 1])
		match_screen.sim.ticks_left = 1
		return match_screen.feel
	if screen is BadmintonVersusScreen:
		var match_screen := screen as BadmintonVersusScreen
		match_screen.settings_path = "user://game_feel_end_test.cfg"
		match_screen.begin(&"easy", 3)
		match_screen.sim.score = PackedInt32Array([15, 14])
		match_screen.sim.forfeit(1)
		return match_screen.feel
	if screen is PoolScreen:
		var match_screen := screen as PoolScreen
		match_screen.settings_path = "user://game_feel_end_test.cfg"
		match_screen.begin(&"easy", 3)
		match_screen.game.groups = PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
		for ball in range(1, 16):
			match_screen.game.sim.potted[ball] = 1
		match_screen.game._finish(0, PoolRules.Ending.EIGHT)
		return match_screen.feel
	if screen is PingpongScreen:
		var match_screen := screen as PingpongScreen
		match_screen.begin(&"easy", 9)
		match_screen.game.score[match_screen.my_seat] = 12
		match_screen.game.score[1 - match_screen.my_seat] = 11
		match_screen.game.forfeit(1 - match_screen.my_seat)
		return match_screen.feel
	var round_screen := screen as ShootoutScreen
	round_screen.start(5)
	round_screen.rules.clock_started = true
	round_screen.rules.time_left = 0.001
	return round_screen.feel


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
	check(feel.end_word() == GameFeel.WIN_WORD and feel.holds_result(), "A won match lands THẮNG and holds the result")
	check(screen.table_view != null and feel.is_frozen(), "with the picture held")
	screen._pause()
	check(screen.page == PoolScreen.Page.LIVE, "The pause does not open over it")
	screen._on_event(&"win", 1, 0)
	check(feel.last.tier == LOSS and feel.end_word().is_empty(), "a lost one is LOSS")
	feel.stop()
	feel.play(MEDIUM, Vector2(200, 200), 1, {"sound": false})
	screen._on_event(&"shot", 0, 300)
	screen._on_event(&"turn", 0, 0)
	check_eq(feel.streak, 0, "A shot that pots none of the player's balls starts the streak again")
	check(not PoolWiring.result_ready(PoolWiring.RESULT_SECONDS - 0.1, false), "Online pool: the result waits for the last ball")
	check(PoolWiring.result_ready(PoolWiring.RESULT_SECONDS, false), "then shows when nothing is celebrated")
	check(not PoolWiring.result_ready(PoolWiring.RESULT_SECONDS, true), "but waits while the end's sequence holds it")
	var waited := PoolWiring.RESULT_SECONDS
	while not PoolWiring.result_ready(waited, true) and waited < 60.0:
		waited += PoolWiring.RESULT_POLL_SECONDS
	check(absf(waited - PoolWiring.RESULT_CAP_SECONDS) < PoolWiring.RESULT_POLL_SECONDS,
			"A stuck feel never blocks it: shown at the cap (%.1f s)" % waited)
	check(PoolWiring.RESULT_CAP_SECONDS >= PARAMS.end_seconds + 0.5, "and the cap outlasts the sequence")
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
	for case: Array in [[11, 9, ""], [12, 10, GameFeel.CLOSE_LINE], [21, 20, GameFeel.CLOSE_LINE], [5, 4, ""]]:
		screen.game.score[screen.my_seat] = case[0]
		screen.game.score[1 - screen.my_seat] = case[1]
		screen._on_finished(screen.my_seat)
		check(feel.end_word() == GameFeel.WIN_WORD and feel.end_line() == case[2] and feel.holds_result(),
				"A match won %d-%d lands THẮNG, its line is '%s'" % case)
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
	var data := {"phase":"question", "number":1, "run":1, "ms":10000, "who":"Lan", "line":"Câu 1",
			"mine":true,"screen":{},"hidden":[],"used":[],"text":"1 + 1 = ?", "choices":["1","2","3","4"]}
	screen.show_state(data)
	screen._tiles[1].pressed.emit()
	check(feel.last.sound == PARAMS.tap and not ui.played.has(&"confirm"), "An answer plays only the tap")
	screen.show_state(data.merged({"phase":"reveal","answer":1,"choice":1,"why":"2"}, true))
	check(feel.last.tier == MEDIUM and feel.last.popup == "+100", "Correct answer")
	check(feel.last.hit_stop_frames == 0 and is_zero_approx(feel.last.trauma), "No hit-stop or shake")
	check_eq(screen.audio.played[-1], &"ting", "Classroom ting")
	screen.show_state(data.merged({"phase":"reveal","number":2,"answer":1,"choice":2,"why":"2"}, true))
	check(feel.streak == 0 and screen.audio.played[-1] == &"bup", "Miss")
	var win := data.merged({"phase":"result","number":15,"result":{"step":15,"reason":"Bravo"},"look":""}, true)
	screen.show_state(win)
	check(feel.end_word() == "1.000.000 ĐIỂM" and feel.end_line() == "Lan" and feel.holds_result(), "The million is a win, with the name")
	check(screen._body.get_node_or_null("Contestant") == null and screen._tiles.size() == 4, "The last question stays under it")
	screen.show_state(win)
	check(screen._tiles.size() == 4 and feel.holds_result(), "The same state again changes nothing")
	await ticks(GameFeel.hold_frames() + 2)
	var doll := screen._body.get_node_or_null("Contestant") as Node2D
	check(doll != null and not feel.holds_result() and screen.has_node("ResultSlide"), "Then the result is drawn, sliding up")
	var low := doll.position.y
	await ticks(ceili(ResultSlide.SECONDS * GameFeel.FPS) + 2)
	check(doll.position.y < low and not screen.has_node("ResultSlide"), "to its place")
	var run := 2
	for case: Array in [[0, true, ""], [7, true, "%s ĐIỂM" % ClassRules.points(7)], [0, false, "0 ĐIỂM"]]:
		run += 1
		var own: bool = case[1]
		screen.show_state(data.merged({"run": run, "mine": own, "position": -1, "queue": []}, true))
		screen.show_state(data.merged({"phase":"result", "run": run, "mine": own, "position": -1, "queue": [],
				"result":{"step":case[0],"reason":"Hết"}, "look":""}, true))
		await ticks(20)
		check(feel.end_word() == case[2] and feel.end_line() == ("" if own else "Lan"),
				"Step %d (own: %s) says '%s'" % [case[0], own, feel.end_word()])
		check_eq(PARAMS.loss_lines.has(feel.last.popup), case[2] == "", "A kind line only for the player's own run that lost everything")
	var late := data.merged({"phase":"result","run":9,"result":{"step":3,"reason":"Hết"},"look":"","position":-1,"queue":[]}, true)
	screen.show_state(late)
	check(not feel.holds_result() and screen._body.get_node_or_null("Contestant") != null, "Somebody who comes in on a result sees it at once")
	hud.queue_free()
	await ticks()
