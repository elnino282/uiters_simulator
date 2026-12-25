extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/piano_test.gd
## G7: the piano in the shell. The piano stands on Tòa A floor 1 at the wood box beside the main lobby, reachable; its keys do nothing while
## exploring; E opens the song list holding MINIGAME: the songs, Up/Down pick one, Left/Right the difficulty, a letter
## searches, the heart keeps a favourite, Nghe thử plays the start, Esc leaves; the next visit finds the same song chosen. Enter starts the play (16:29): the song clock starts in the lead-in, a key on time is
## Perfect and sounds, a late one Good, a note left alone a Miss, the HUD counts; the piano's own pause (99:127) stops
## the song without pausing the game and counts back in; a whole song ends on the result (59:49) with the letter and
## the session's record; Chơi lại, Chọn bài khác and Rời đàn. The calibration (98:123) measures twelve taps and saves
## the offset on this device. PX-41: what a Perfect and a combo show, the ending (chord, bow, count) and skipping it, less motion.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_piano_settings.cfg"
const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")
const WALK := Rect2(16, 64, 1568, 640)  # the walkable box of scenes/levels/toa_a/toa_a_f1.tscn
const WOOD_BOX := Rect2(640, 160, 320, 320)  # the A116/A118 wood box the piano stands against
const MENU_TEXT := {"Heading": "Chọn bài", "%Easy": "Dễ", "%Normal": "Thường", "%Hard": "Khó", "%Play": "Chơi",
	"%Back": "Rời đàn", "%Jam": "Đàn tự do", "%Duet": "Chơi cùng bạn", "%Listen": "Nghe thử", "%FavouritesOnly": "Yêu thích",
	"%Order": "Xếp: Mặc định", "Card/Rows/Hints/EnterLabel": "Chơi  ", "Card/Rows/Hints/DifficultyLabel": "Độ khó"}
const JAM_TEXT := {"TitleFrame/Heading": "Đàn tự do", "%Back": "Về chọn bài", "Card/Rows/Hints/EscLabel": "Về chọn bài",
	"Card/Rows/Note": "Vòng đệm tự chạy. Bấm phím nào cũng hợp, không tính điểm."}
const PAUSE_TEXT := {"Card/Rows/Title": "Tạm dừng", "%Resume": "Tiếp tục", "%Replay": "Chơi lại",
	"%Calibrate": "Hiệu chỉnh độ trễ", "%Leave": "Rời đàn", "Card/Rows/Note": "Bài sẽ đếm 3 nhịp trước khi chạy tiếp."}
const RESULT_TEXT := {"TitleFrame/Heading": "Hoàn thành!", "Card/Rows/AccuracyRow/Label": "Độ chính xác",
	"Card/Rows/ComboRow/Label": "Chuỗi dài nhất", "%Replay": "Chơi lại", "%Songs": "Chọn bài khác", "%Leave": "Rời đàn"}

var game: GameShell
var gameplay: GameplayRoot
var piano: PianoWiring
## The play's clock (microseconds), moved by the test.
var now: int = 0


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	piano = game.minigames.piano
	piano.now_usec = func() -> int: return now
	game.level_host.enter(&"level_toa_a", &"entrance")
	await ticks(3)
	await _test_entry()
	await _test_menu()
	await _test_song_library()
	await _test_play()
	await _test_pause()
	await _test_tune()
	await _test_not_counted()
	await _test_whole_song()
	await _test_calibration()
	await _test_jam()
	await _test_practise()
	await _test_note_lengths()
	await _test_many_notes()
	await _test_count_in()
	await _test_feedback()
	await _test_skip_ending()
	await _test_reduced_motion()
	await _test_own_clock()
	await _test_samples()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## Chơi: the song counts 3-2-1 for two seconds, and only then its first note starts to fall (MG-piano-03, PX-41).
func _test_count_in() -> void:
	piano.close()
	await ticks(2)
	var screen := await _start_play()
	if screen == null:
		check(false, "A play starts for the count-in")
		return
	var popup := screen.get_node("%Popup") as Label
	var lanes := screen.get_node("%Lanes") as PianoLanes
	var first := screen.run.notes[0].x
	var on_keys := first + screen.offset_ms
	var falls := on_keys - lanes.lead_ms()
	var in_sight := func() -> bool: return lanes.note_position(0, first).y > -PianoLanes.NOTE_SIZE.y
	check(falls - screen.song_ms() >= PianoScreen.COUNT_IN_MS, "The first note starts to fall two seconds or more after Chơi")
	for step: Array in [[2000, "3"], [1300, "2"], [600, "1"], [10, "1"]]:
		_seek(screen, falls - int(step[0]))
		await ticks(1)
		check(popup.visible and popup.text == step[1] and not in_sight.call(), "The count shows %s %d ms before the first note falls, with none in sight" % [step[1], step[0]])
	await _hit(screen, 0, falls - 5)
	check(screen.judge.stray == 0 and screen.judge.miss == 0, "Trying a key during the count costs nothing")
	_seek(screen, falls + 20)
	await ticks(1)
	check(in_sight.call() and lanes.song_ms < first, "The first note falls when the count has ended")
	_seek(screen, on_keys)
	await ticks(1)
	check(is_equal_approx(lanes.song_ms, first), "and reaches the keys at its time")
	popup.hide()
	screen.start(PianoRun.full(screen.chart, &"easy"), -80)
	check_eq(screen.song_ms(), first - 80 - lanes.lead_ms() - PianoScreen.COUNT_IN_MS, "An offset that draws the notes early starts the song earlier")
	popup.hide()
	# A song whose first note comes late: the song marked "keep" (the only one a test may name), its notes moved later.
	var late := PianoRun.full(PianoChart.load_song(&"song_ode_to_joy_v2"), &"normal")
	var moved: Array[Vector3i] = []
	for note: Vector3i in late.notes:
		moved.append(note + Vector3i(PianoScreen.COUNT_IN_MS + 1000, 0, 0))
	late.notes = moved
	screen.start(late, 0)
	await ticks(1)
	check(screen.song_ms() == -late.chart.lead_in_ms and not popup.visible, "A song whose first note comes late counts only before it")
	_seek(screen, late.notes[0].x - lanes.lead_ms() - PianoScreen.COUNT_IN_MS)
	await ticks(1)
	check(popup.visible and popup.text == "3", "from two seconds before it falls")
	piano.close()
	await ticks(2)


## PX-41, PX-03: a Perfect sinks its key and throws light pieces; a miss says early or late; none of it covers a note.
func _test_feedback() -> void:
	var screen := await _start_play()
	if screen == null:
		check(false, "A play starts for its feedback")
		return
	var notes := screen.run.notes
	var lanes := screen.get_node("%Lanes") as PianoLanes
	var popup := screen.get_node("%Popup") as Label
	var good := screen.params.good_ms
	var at := screen.offset_ms
	await _hit(screen, notes[0].y, notes[0].x + at)
	_seek(screen, notes[0].x + at + 60)
	await ticks(1)
	var pieces := lanes.pieces(notes[0].y)
	var lane := Rect2(notes[0].y * PianoLanes.LANE_STEP, 0, PianoLanes.LANE_STEP, PianoLanes.LINE_Y + PianoLanes.PIECE_SIZE.y)
	check(lanes.is_sunk(notes[0].y) and pieces.size() == 4, "A Perfect sinks its key and throws four light pieces")
	check(Array(pieces).all(func(piece: Vector2) -> bool: return lane.encloses(Rect2(piece, PianoLanes.PIECE_SIZE))), "inside its own lane")
	check(popup.text == "HOÀN HẢO" and popup.theme_type_variation == PianoScreen.POPUP_BIG, "with HOÀN HẢO as before")
	_seek(screen, notes[0].x + at + PianoLanes.PERFECT_MS + 20)
	await ticks(1)
	check(lanes.pieces(notes[0].y).is_empty() and not lanes.is_sunk(notes[0].y), "They are gone in a third of a second")
	await _hit(screen, notes[1].y, notes[1].x + at + screen.params.perfect_ms + 10)
	check(screen.judge.good == 1 and lanes.pieces(notes[1].y).is_empty() and not lanes.is_sunk(notes[1].y), "A Good has neither")
	check(popup.show_behind_parent and lanes.get_child(0, true).name == "Ground", "The grade text lies behind the falling notes")
	check(lanes.note_position(0, 0).x > PianoLanes.EDGE_WIDTH
			and lanes.note_position(PianoChart.LANES - 1, 0).x + PianoLanes.NOTE_SIZE.x < lanes.size.x - PianoLanes.EDGE_WIDTH, "and the edge beside them")

	await _hit(screen, notes[2].y, notes[2].x + at - good - 40)
	check(screen.judge.stray == 1 and popup.text == "Sớm", "A key pressed too early for its note says Sớm")
	check(popup.theme_type_variation == PianoScreen.POPUP_SMALL and popup.get_theme_color(&"font_color") == PianoScreen.MISS_COLOR, "small and not in red")
	popup.hide()
	_seek(screen, notes[2].x + at + good + 5)
	await ticks(1)
	check(screen.judge.miss == 1 and popup.visible and popup.text == "Sớm", "and so does the note it missed")
	_seek(screen, notes[3].x + at + good + 5)
	await ticks(1)
	check(screen.judge.miss == 2 and popup.text == "Trượt", "A note nobody pressed a key for says no more than Trượt")
	await _hit(screen, notes[3].y, notes[3].x + at + good + 30)
	check(screen.judge.stray == 2 and popup.text == "Muộn", "A key pressed too late says Muộn")

	# The final chord rings however short the song writes it.
	var last := screen.run.backing[-1]
	var early := screen.run.backing[0]
	screen.chart._lengths[Vector2i(last.x, last.y)] = 300
	screen.chart._lengths[Vector2i(early.x, early.y)] = 300
	check(screen._length_ms(last.x, last.y) == 0 and screen._length_ms(early.x, early.y) == 300, "The final chord is held, the other notes keep their length")
	piano.close()
	await ticks(2)


## Leaves a play of the first song in its final chord, `after_ms` after the last note.
func _start_ending(after_ms: int) -> PianoScreen:
	var screen := await _start_play()
	if screen != null:
		_seek(screen, screen._last_ms + maxi(after_ms, screen.params.good_ms + screen.offset_ms + 5))
		await ticks(2)
	return screen


func _press(event: InputEvent) -> void:
	event.set(&"pressed", true)
	Input.parse_input_event(event)
	await ticks(2)
	event = event.duplicate() as InputEvent
	event.set(&"pressed", false)
	Input.parse_input_event(event)
	await ticks(2)


## PX-41: any key, click or tap ends the whole ending, and presses nothing under it.
func _test_skip_ending() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	var screen := await _start_ending(PianoScreen.SKIP_AFTER_MS + 50)
	check(screen != null and piano.screen == screen and not screen.finished, "The final chord is held")
	await _press(key)
	var result := piano.screen as PianoResult
	check(result != null and not result.is_ending() and not (result.get_node("%Stage") as Control).visible, "A key during the chord goes straight to the whole result")
	piano.close()
	await ticks(2)

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	var tap := InputEventScreenTouch.new()
	var esc := InputEventAction.new()
	esc.action = &"pause"
	for press: Array in [[key, "A key"], [click, "A click"], [tap, "A tap"], [esc, "Esc"]]:
		screen = await _start_ending(PianoScreen.TAIL_MS + PianoScreen.RELEASE_MS + 10)
		result = piano.screen as PianoResult
		if result == null or not result.is_bowing():
			check(false, "The play ends on the bow (%s)" % press[1])
			piano.close()
			await ticks(2)
			continue
		if press[0] is InputEventMouse or press[0] is InputEventScreenTouch:
			press[0].position = (result.get_node("%Replay") as Control).get_global_rect().get_center()
		await _press(press[0])
		check(piano.screen == result and not result.is_ending() and not (result.get_node("%Stage") as Control).visible,
				"%s during the bow shows the whole result and presses nothing on it" % press[1])
		piano.close()
		await ticks(2)


## Cài đặt, Giảm chuyển động: no pieces, no sinking key, no bow and no count; the chord and the edge stay.
func _test_reduced_motion() -> void:
	piano.settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, true)
	var screen := await _start_play()
	if screen == null:
		check(false, "A play starts with less motion")
		return
	var lanes := screen.get_node("%Lanes") as PianoLanes
	var note := screen.run.notes[0]
	await _hit(screen, note.y, note.x + screen.offset_ms)
	check(screen.judge.perfect == 1 and lanes.pieces(note.y).is_empty() and not lanes.is_sunk(note.y), "With less motion a Perfect moves nothing")
	lanes.combo = PianoLanes.EDGE_COMBOS[0]
	check_eq(lanes.edge_step(), 0, "The edge, which does not move, still gets brighter")
	_seek(screen, screen._last_ms + PianoScreen.TAIL_MS - 20)
	await ticks(2)
	check(piano.screen == screen, "The final chord is held all the same")
	_seek(screen, screen._last_ms + PianoScreen.TAIL_MS + PianoScreen.RELEASE_MS + 10)
	await ticks(2)
	var result := piano.screen as PianoResult
	check(result != null and not result.is_ending() and not (result.get_node("%Stage") as Control).visible, "and the result shows at once, whole")
	piano.settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false)
	piano.close()
	await ticks(2)


## The song and the calibration keep to the clock they are given however long the sound card has been playing: on the Web
## the engine reports a sample's position a second late, and a clock steered by one threw the song back in its first
## notes. Nor do they make a sound as long as themselves, which a browser would keep for the session.
func _test_own_clock() -> void:
	var screen := await _start_play()
	if screen == null:
		check(false, "A play starts for its clock")
		return
	piano._play(PianoRun.phrase_of(screen.chart, &"easy", 1))
	screen = piano.screen as PianoScreen
	var at := screen.song_ms()
	await _real_time(500)
	check_eq(screen.song_ms(), at, "The song stands still while its clock does")
	var calibration := screen.get_node("%Calibration") as PianoCalibration
	calibration.now_usec = func() -> int: return now
	calibration.open(0)
	await _real_time(1500)
	check_eq(calibration.clock.song_ms(now), -PianoCalibration.LEAD_MS, "and so does the calibration")
	var longest := 0.0
	for player: AudioStreamPlayer in screen.find_children("*", "AudioStreamPlayer", true, false):
		longest = maxf(longest, player.stream.get_length() if player.stream != null else 0.0)
	check(longest < 5.0, "No sound is longer than a note (%.1f s)" % longest)
	piano.close()
	await ticks(2)


func _real_time(ms: int) -> void:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < ms:
		await ticks(1)


## PERF-03: the samples are loaded (on the Web registered) once a session, in the background while the song list is open,
## and the song list is built once.
func _test_samples() -> void:
	var expected := range(PianoVoices.LOWEST, PianoVoices.HIGHEST + 1).filter(func(midi: int) -> bool:
		return ResourceLoader.exists(PianoVoices.SAMPLE_PATH % midi)).size()
	var menu := await _open_menu()
	if menu == null:
		check(false, "The song list opens for the samples")
		return
	await ticks(expected + 2)
	check(PianoVoices.is_warm() and PianoVoices.prepared == expected, "The open song list loads every sample, each once (%d)" % expected)
	var voices := PianoVoices.new()
	root.add_child(voices)
	voices.play(60)
	voices.queue_free()
	await tap_action(&"ui_accept")
	await ticks(2)
	check(piano.screen is PianoScreen and PianoVoices.prepared == expected, "A play and another PianoVoices load none again")
	piano._show_menu()
	await ticks(2)
	check(piano.screen == menu, "Back to the song list shows the list built before")
	await _type("zz")
	piano.close()
	await ticks(2)
	check(is_instance_valid(menu) and not menu.is_inside_tree(), "Leaving the piano keeps it")
	var again := await _open_menu()
	check(again == menu and menu.shown_songs().size() == PianoChart.SONG_IDS.size() and (menu.get_node("%Search") as LineEdit).text.is_empty(),
			"and the next visit finds it without the search")
	check_eq(PianoVoices.prepared, expected, "Nothing was loaded again")
	piano.close()
	await ticks(2)


func _test_note_lengths() -> void:
	var voices := PianoVoices.new()
	root.add_child(voices)
	var players := voices.find_children("*", "AudioStreamPlayer", false, false)
	var short := players[0] as AudioStreamPlayer
	var long := players[1] as AudioStreamPlayer
	voices.play(62, -7.0, 200)
	voices.play(62, -7.0)
	await ticks(6)
	check(is_equal_approx(short.volume_db, -7.0), "A note with a length sounds in full until it ends")
	await ticks(30)
	check(not short.playing and short.volume_db < -60.0, "then fades and stops")
	check(is_equal_approx(long.volume_db, -7.0), "A note without one rings out")
	voices.queue_free()
	await ticks(1)


func _test_many_notes() -> void:
	var voices := PianoVoices.new()
	root.add_child(voices)
	var players := voices.find_children("*", "AudioStreamPlayer", false, false).slice(0, PianoVoices.VOICES + PianoVoices.SPARE)
	var full := func() -> int: return players.filter(func(player: AudioStreamPlayer) -> bool: return player.playing and is_zero_approx(player.volume_db)).size()
	voices.play(62)
	voices.play(62, 0.0, 400)
	for index in PianoVoices.VOICES - 2:
		voices.play(62)
	check_eq(full.call(), PianoVoices.VOICES, "%d notes sound at once" % PianoVoices.VOICES)
	voices.play(62)
	check((players[1] as AudioStreamPlayer).playing and (players[0] as AudioStreamPlayer).playing, "One more stops none at once")
	await ticks(6)
	check(not (players[1] as AudioStreamPlayer).playing and full.call() == PianoVoices.VOICES, "the note closest to its end fades out to make room")
	for index in PianoVoices.VOICES + PianoVoices.SPARE:
		voices.play(62)
	await ticks(30)
	check(players.filter(func(player: AudioStreamPlayer) -> bool: return player.playing).all(func(player: AudioStreamPlayer) -> bool: return is_zero_approx(player.volume_db)),
			"The end of a note never cuts the one that took its voice")
	voices.queue_free()
	voices = PianoVoices.new()
	root.add_child(voices)
	var player := voices.find_children("*", "AudioStreamPlayer", false, false)[0] as AudioStreamPlayer
	var note := voices.play(62, -16.0, 200)
	check(note > 0 and voices.swell(note, 0.0), "A soft note can swell")
	await ticks(4)
	check(is_zero_approx(player.volume_db), "to its full sound")
	await ticks(40)
	check(not player.playing and not voices.swell(note, 0.0), "and still ends")
	check(voices.play(1) == -1 and not voices.swell(-1, 0.0), "A pitch without a sample sounds nothing")
	voices.queue_free()
	await ticks(1)


## How loud each note of the piano screen sounds now, loudest first.
func _loud(screen: PianoScreen) -> Array[float]:
	var result: Array[float] = []
	for voice in (screen.get_node("%Voices") as PianoVoices)._pool:
		if voice.player.playing:
			result.append(voice.player.volume_db)
	result.sort()
	result.reverse()
	return result


## The tune never stops: the player's notes sound softly by themselves, and in full when hit.
func _test_tune() -> void:
	var screen := await _start_play()
	if screen == null:
		return
	var voices := screen.get_node("%Voices") as PianoVoices
	var silence := func() -> void:
		for voice in voices._pool:
			voice.player.stop()
	check(screen.run.notes.all(func(note: Vector3i) -> bool: return PianoVoices.has_sample(note.z))
			and screen.run.backing.all(func(note: Vector3i) -> bool: return PianoVoices.has_sample(note.y)), "Every sound of the song is loaded before it starts")
	screen._backing = []
	var notes := screen.run.notes
	_seek(screen, notes[0].x - 10)
	await ticks(1)
	check(_loud(screen).is_empty(), "A note does not sound before its time")
	_seek(screen, notes[0].x)
	await ticks(1)
	check_eq(_loud(screen), [PianoScreen.SOFT_DB] as Array[float], "At its time a note nobody hit sounds softly")
	var strikes := voices._last_note
	await _hit(screen, notes[0].y, notes[0].x + 60)
	await ticks(4)
	check(voices._last_note == strikes and _loud(screen).size() == 1 and is_zero_approx(_loud(screen)[0]), "A hit makes it sound in full, without striking it again")
	silence.call()
	var played := record(screen.note_played)
	await _hit(screen, notes[1].y, notes[1].x - 120)
	check(played.size() == 1 and screen.judge.combo == 2 and _loud(screen).is_empty(), "An early hit counts at once but does not sound yet")
	_seek(screen, notes[1].x - PianoScreen.EARLY_MS)
	await ticks(1)
	check_eq(_loud(screen), [0.0] as Array[float], "It sounds in full just ahead of its note's time")
	strikes = voices._last_note
	_seek(screen, notes[1].x + 5)
	await ticks(1)
	check_eq(voices._last_note, strikes, "once only")
	silence.call()
	await _hit(screen, notes[2].y, notes[2].x - PianoScreen.EARLY_MS + 5)
	check_eq(_loud(screen), [0.0] as Array[float], "A hit close to the time sounds at once")
	silence.call()
	_seek(screen, notes[3].x + 5)
	await ticks(1)
	_seek(screen, notes[3].x + screen.params.good_ms + 5)
	await ticks(1)
	check(screen.judge.miss == 1 and _loud(screen) == ([PianoScreen.SOFT_DB] as Array[float]), "A missed note is heard softly all the same")
	_seek(screen, notes[5].x - 10)
	await ticks(1)
	strikes = voices._last_note
	var down := InputEventAction.new()
	down.action = PianoScreen.ACTIONS[notes[5].y]
	down.pressed = true
	screen._input(down)
	check_eq(voices._last_note, strikes + 1, "A hit sounds within the key event itself, no frame later")
	piano.close()
	await ticks(2)
	# Nghe mẫu: the game hits every note itself; none sounds twice.
	now = 0
	var demo := PianoRun.phrase_of(PianoChart.load_song(PianoChart.SONG_IDS[0]), &"easy", 0, true)
	demo.backing = []
	var listen := await _start_play()
	listen.start(demo, 0)
	voices = listen.get_node("%Voices") as PianoVoices
	strikes = voices._last_note
	for note in demo.notes:
		_seek(listen, note.x - 20)
		await ticks(1)
		_seek(listen, note.x + 5)
		await ticks(1)
	check_eq(voices._last_note - strikes, demo.notes.size(), "Nghe mẫu sounds each note once")
	piano.close()
	await ticks(2)


func _texts(screen: Node, expected: Dictionary, label: String) -> void:
	for path: String in expected:
		var node := screen.get_node(path)
		check_eq(str(node.get(&"text")), expected[path], "%s text: %s" % [label, path])


func _test_entry() -> void:
	var facade := game.level_host.facade()
	check_eq(facade.minigame_entries.size(), 1, "Tòa A has one minigame entry")
	var entry := facade.minigame_entries[0]
	check(entry.game_id == &"piano" and entry.court_id == &"loc_piano_toa_a", "It opens the piano")
	check_eq(entry.prompt, "Chơi đàn piano", "Its prompt")
	check(WALK.has_point(entry.position) and entry.position.x < WOOD_BOX.position.x + 48.0 and entry.position.x > WOOD_BOX.position.x
			and entry.position.y > WOOD_BOX.end.y and entry.position.y < WOOD_BOX.end.y + 32.0, "The piano stands at the wood box's south-west corner, beside the main lobby")
	var places: PianoPlaces = load("res://data/minigames/piano/piano_places.tres")
	check(places.is_at_level(&"loc_piano_toa_a", &"level_toa_a", entry.position + Vector2(0, 12)), "The server's place box holds the spot in front of it")
	check(not places.is_at_level(&"loc_piano_toa_a", &"", entry.position), "and only inside Tòa A")
	var query := PhysicsPointQueryParameters2D.new()
	query.position = entry.global_position + Vector2(0, 12)
	query.collision_mask = 2
	check(facade.player.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty(), "It can be stood in front of")
	var keys := PackedInt32Array()
	for action in PianoScreen.ACTIONS:
		keys.append((InputMap.action_get_events(action)[0] as InputEventKey).physical_keycode)
	check_eq(keys, PackedInt32Array([KEY_D, KEY_F, KEY_J, KEY_K]), "The four keys are D F J K")
	await tap_action(&"pn_lane_4")
	check(not piano.is_open() and gameplay.modes.is_exploring(), "A piano key does nothing while exploring")


func _open_menu() -> PianoMenu:
	var entry := game.level_host.facade().minigame_entries[0]
	gameplay.player.global_position = entry.global_position + Vector2(0, 12)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	return piano.screen as PianoMenu


func _test_menu() -> void:
	var menu := await _open_menu()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at the piano opens the song list and holds MINIGAME")
	if menu == null:
		return
	_texts(menu, MENU_TEXT, "Song list")
	var rows := menu.get_node("%Songs").get_children()
	check_eq(rows.size(), PianoChart.SONG_IDS.size(), "Every song has a line")
	check(menu.song_id() == PianoChart.SONG_IDS[0] and menu.difficulty() == &"easy", "The first song at Dễ is chosen")
	check((menu.get_node("Card") as Control).get_global_rect().end.y <= 360.0, "The song list and the buttons fit the screen")
	var scroll := menu.get_node("%Scroll") as ScrollContainer
	check(scroll.size.y >= 6 * PianoMenu.ROW_HEIGHT, "and six songs are in sight")
	check(get_root().gui_get_focus_owner() == rows[0], "and has the keyboard")
	check_eq(str(menu.board().get_node("%Status").get(&"text")), PianoBoard.OFFLINE, "Offline the leaderboard says scores are not saved")
	var changes := record(menu.selection_changed)
	await tap_action(&"ui_down")
	check(menu.song_id() == PianoChart.SONG_IDS[1] and (rows[1] as Button).button_pressed and not (rows[0] as Button).button_pressed, "Down picks the second song")
	await tap_action(&"ui_right")
	check_eq(menu.difficulty(), &"normal", "Right raises the difficulty to Thường")
	await tap_action(&"ui_right")
	check_eq(menu.difficulty(), &"hard", "Right raises the difficulty")
	await tap_action(&"ui_right")
	check_eq(menu.difficulty(), &"hard", "and stops at Khó")
	await tap_action(&"ui_left")
	await tap_action(&"ui_left")
	check_eq(menu.difficulty(), &"easy", "Left lowers it to Dễ")
	check(changes.size() >= 4 and changes.back() == [PianoChart.SONG_IDS[1], &"easy"], "Every change is announced")
	check_eq(str(menu.board().get_node("%Subtitle").get(&"text")), "%s · Dễ" % PianoChart.load_song(PianoChart.SONG_IDS[1]).title, "The leaderboard names the song and difficulty")
	check_eq(str(menu.board().get_node("%Source").get(&"text")), PianoBoard.SOURCE_FORMAT % PianoChart.load_song(PianoChart.SONG_IDS[1]).credit, "and says where the song is from")
	for step in rows.size():
		await tap_action(&"ui_down")
		await ticks(2)
		if menu.song_id() == PianoChart.SONG_IDS[-1]:
			break
	check(menu.song_id() == PianoChart.SONG_IDS[-1] and scroll.get_global_rect().encloses((rows[-1] as Control).get_global_rect()), "The list scrolls down to the last song")
	var before := gameplay.player.global_position
	await tap_action(&"toggle_map")
	await tap_action(&"toggle_bag")
	await ticks(4)
	check(piano.screen == menu and gameplay.player.global_position == before and not game.wardrobe_screen.visible, "M and I do nothing here and the player stands still")
	await tap_action(&"pause")
	check(not piano.is_open() and gameplay.modes.is_exploring(), "Esc leaves the piano")
	check(not game.get_tree().paused, "without pausing the game")


## Types `text` on the keyboard.
func _type(text: String) -> void:
	for c in text:
		for down: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = OS.find_keycode_from_string(c.to_upper())
			event.physical_keycode = event.keycode
			event.unicode = c.unicode_at(0)
			event.pressed = down
			Input.parse_input_event(event)
			await ticks(1)


func _test_song_library() -> void:
	var menu := await _open_menu()
	if menu == null:
		check(false, "The song list opens again")
		return
	var scroll := menu.get_node("%Scroll") as ScrollContainer
	var rows := menu.get_node("%Songs").get_children()
	check(menu.song_id() == PianoChart.SONG_IDS[-1] and get_root().gui_get_focus_owner() == rows[-1], "The list opens at the song chosen last")
	await ticks(2)
	check(scroll.get_global_rect().encloses((rows[-1] as Control).get_global_rect()), "which is in sight")
	await tap_action(&"ui_right")
	await tap_action(&"pause")
	menu = await _open_menu()
	check_eq(menu.difficulty(), &"normal", "and at the difficulty chosen last")
	scroll = menu.get_node("%Scroll") as ScrollContainer
	await tap_action(&"ui_left")
	await tap_action(&"ui_home")
	check_eq(menu.song_id(), PianoChart.SONG_IDS[0], "Home goes to the first song")
	await tap_action(&"ui_page_down")
	check_eq(menu.song_id(), PianoChart.SONG_IDS[mini(PianoMenu.PAGE, PianoChart.SONG_IDS.size() - 1)], "Page Down several songs on")
	await tap_action(&"ui_end")
	check_eq(menu.song_id(), PianoChart.SONG_IDS[-1], "End to the last")

	var search := menu.get_node("%Search") as LineEdit
	var empty := menu.get_node("%Empty") as Label
	await _type("freude")
	check_eq(search.text, "freude", "Typing over the list writes in the search")
	check(Array(menu.shown_songs()) == [&"song_ode_to_joy_v2"] and menu.song_id() == &"song_ode_to_joy_v2", "It finds Ode an die Freude and chooses it")
	check(search.has_focus() and piano.screen == menu, "and goes on typing (the game's keys do nothing)")
	await tap_action(&"ui_down")
	check(get_root().gui_get_focus_owner() == menu._rows[PianoChart.SONG_IDS.find(&"song_ode_to_joy_v2")], "Down goes to what it found")
	await _type("zz")
	check(menu.shown_songs().is_empty() and empty.visible and empty.text == PianoMenu.NO_MATCH and not scroll.visible, "A search that finds nothing says so")
	await tap_action(&"pause")
	check(piano.screen == menu and search.text.is_empty() and menu.shown_songs().size() == PianoChart.SONG_IDS.size(), "Esc empties the search first")
	check_eq(get_root().gui_get_focus_owner(), menu._rows[menu._song_index], "and gives the keyboard back to the list")

	var order := menu.get_node("%Order") as Button
	order.pressed.emit()
	check(order.text == "Xếp: Mới thêm" and menu.shown_songs()[0] == PianoChart.SONG_IDS[-1], "Xếp puts the newest song first")
	order.pressed.emit()
	var charts: Array[PianoChart] = []
	charts.assign(Array(PianoChart.SONG_IDS).map(func(id: StringName) -> PianoChart: return PianoChart.load_song(id)))
	var by_title := PianoLibrary.new()
	by_title.order = PianoLibrary.Order.TITLE
	var first := by_title.find(charts, "", false)[0]
	var chosen := PianoChart.SONG_IDS[first]
	check(order.text == "Xếp: Tên A–Z" and menu.get_node("%Songs").get_child(0) == menu._rows[first], "then goes by title")
	await tap_action(&"ui_home")
	check_eq(menu.song_id(), chosen, "The keys follow the order on screen")
	order.pressed.emit()
	check_eq(menu.shown_songs()[0], PianoChart.SONG_IDS[0], "and back to the game's order")

	var heart := menu.get_node("%Heart") as Button
	var only := menu.get_node("%FavouritesOnly") as Button
	only.button_pressed = true
	check(empty.visible and empty.text == PianoMenu.NO_FAVOURITE, "Without favourites Yêu thích says how to keep one")
	heart.button_pressed = true
	check_eq(menu.shown_songs(), [chosen] as Array[StringName], "The heart keeps the chosen song")
	check_eq(LocalSettings.new(TEST_SETTINGS).value("piano", "favourites", []), PackedStringArray([String(chosen)]), "on this device")
	await tap_action(&"pause")
	menu = await _open_menu()
	heart = menu.get_node("%Heart") as Button
	check(menu.song_id() == chosen and heart.button_pressed and menu.shown_songs().size() == PianoChart.SONG_IDS.size(), "The next visit knows it and lists every song")
	heart.button_pressed = false
	check((LocalSettings.new(TEST_SETTINGS).value("piano", "favourites", ["x"]) as PackedStringArray).is_empty(), "The heart again lets it go")

	await tap_action(&"ui_home")
	var preview := menu.get_node("%Preview") as PianoPreview
	var listen := menu.get_node("%Listen") as Button
	var clock := [0]
	preview.now_msec = func() -> int: return clock[0]
	var rounds := record(piano.round_finished)
	listen.pressed.emit()
	await ticks(2)
	check(preview.is_playing() and listen.text == PianoMenu.LISTENING and preview._cursor > 0, "Nghe thử plays the song")
	clock[0] = PianoPreview.LENGTH_MS + 1
	await ticks(2)
	check(not preview.is_playing() and listen.text == PianoMenu.LISTEN, "for ten seconds")
	listen.pressed.emit()
	listen.pressed.emit()
	check(not preview.is_playing(), "or until it is pressed again")
	listen.pressed.emit()
	await tap_action(&"ui_down")
	check(not preview.is_playing() and rounds.is_empty(), "Another song stops it")
	var later := PianoChart.load_song(PianoChart.SONG_IDS[0])
	later.preview_ms = 20000
	clock[0] = 0
	preview.play(later)
	check(preview._notes[0].x >= 20000 and preview._notes[0].x < 22000 and preview._notes[-1].x < preview._notes[0].x + PianoPreview.LENGTH_MS,
			"A song that says where its best known passage is starts there")
	preview.stop()
	await tap_action(&"pause")


## Moves the play's clock so the song is at `at_ms`.
func _seek(screen: PianoScreen, at_ms: int) -> void:
	now += (at_ms - screen.song_ms()) * 1000


## Presses lane `lane` with the play's clock at song time `at_ms`.
func _hit(screen: PianoScreen, lane: int, at_ms: int) -> void:
	_seek(screen, at_ms)
	var event := InputEventAction.new()
	event.action = PianoScreen.ACTIONS[lane]
	event.pressed = true
	Input.parse_input_event(event)
	await ticks(1)
	event = InputEventAction.new()
	event.action = PianoScreen.ACTIONS[lane]
	event.pressed = false
	Input.parse_input_event(event)
	await ticks(1)


func _start_play(song: int = 0) -> PianoScreen:
	now = 0
	var menu := await _open_menu()
	await tap_action(&"ui_home")  # the list opens at the song of the visit before
	for step in song:
		await tap_action(&"ui_down")
	await tap_action(&"ui_accept")
	await ticks(2)
	return piano.screen as PianoScreen


func _test_play() -> void:
	var screen := await _start_play()
	check(screen != null and screen.chart.song_id == PianoChart.SONG_IDS[0] and screen.difficulty == &"easy", "Enter starts the chosen song at the chosen difficulty")
	if screen == null:
		return
	check_eq(screen.song_ms(), screen.run.notes[0].x - (screen.get_node("%Lanes") as PianoLanes).lead_ms() - PianoScreen.COUNT_IN_MS,
			"The song clock starts with the count before the first note falls")
	check_eq(str(screen.get_node("%SongTitle").get(&"text")), "Ode an die Freude", "The song's title shows")
	check((screen.get_node("%Player") as Control).visible and (screen.get_node("%PlayerName") as Label).text == game._player_name()
			and (screen.get_node("%Portrait") as LookPortrait).paperdoll().look.equals(game.gameplay.player.paperdoll().look),
			"The info panel's first row is the player: portrait and name (character sync S8a)")
	check_eq(str(screen.get_node("%SongMeta").get(&"text")), "Dễ · 0:38", "with the difficulty and length")
	check_eq(str(screen.get_node("%OffsetLabel").get(&"text")), "Độ trễ +0 ms", "and the offset in use")
	var notes := screen.chart.notes(&"easy")
	var played := record(screen.note_played)
	var before := gameplay.player.global_position
	await _hit(screen, notes[0].y, notes[0].x)
	check(screen.judge.perfect == 1 and screen.judge.combo == 1, "A key on time is Perfect")
	check_eq(played, [[notes[0].x, notes[0].z]], "and sounds its note for the people nearby")
	check(str(screen.get_node("%Popup").get(&"text")) == "HOÀN HẢO" and (screen.get_node("%Popup") as Label).visible, "HOÀN HẢO (Perfect) shows on the lanes")
	check_eq(str(screen.get_node("%Score").get(&"text")), str(PARAMS.perfect_points), "The score counts")
	await _hit(screen, notes[1].y, notes[1].x + screen.params.perfect_ms + 10)
	check(screen.judge.good == 1 and screen.judge.combo == 2, "A late key is Good")
	await _hit(screen, (notes[2].y + 2) % 4, notes[2].x)
	check(screen.judge.stray == 1 and screen.judge.combo == 0 and played.size() == 2, "A key in the wrong lane hits nothing and breaks the combo")
	check_eq(str(screen.get_node("%Popup").get(&"text")), "Trượt", "and the lanes say so")
	_seek(screen, notes[2].x + screen.params.good_ms + 5)
	await ticks(2)
	check(screen.judge.miss == 1, "A note left alone is a Miss")
	check_eq(str(screen.get_node("%Popup").get(&"text")), "Trượt", "Trượt (Miss) shows")
	check_eq(str(screen.get_node("%MissValue").get(&"text")), "1", "and is counted on the HUD")
	check(str(screen.get_node("%Accuracy").get(&"text")).begins_with("Chính xác 42.9"), "Accuracy counts the judged notes and the stray press (1.5 of 3.5)")
	check(gameplay.player.global_position == before, "The lane keys do not walk the player")
	check((screen.get_node("%Progress") as UiProgressBar).percent > 0, "The progress bar moves")


func _test_pause() -> void:
	var screen := piano.screen as PianoScreen
	if screen == null:
		return
	var sessions := record(screen.session_changed)
	var at := screen.song_ms()
	await tap_action(&"pause")
	var pause := screen.get_node("%Pause") as PianoPause
	check(pause.visible and screen.is_paused() and not game.get_tree().paused, "Esc opens the piano's pause without pausing the game")
	_texts(pause, PAUSE_TEXT, "Pause")
	check(sessions.size() == 1 and sessions[0][0] == false, "The people nearby hear that the play stopped")
	now += 5_000_000
	await ticks(2)
	check_eq(screen.song_ms(), at, "The song stands still while paused")
	var misses := screen.judge.miss
	await tap_action(&"pause")
	check(not pause.visible and not screen.is_paused(), "Esc again continues")
	check_eq(screen.song_ms(), at - PARAMS.resume_ms, "after a count-in: the song goes back a little")
	check(sessions.size() == 2 and sessions[1] == [true, at - PARAMS.resume_ms], "and the people nearby hear where it continues")
	var notes := screen.chart.notes(&"easy")
	await _hit(screen, notes[3].y, screen.song_ms() + 100)
	check(screen.judge.stray == 1 and screen.judge.miss == misses, "Nothing is judged during the count-in")
	check(str(screen.get_node("%Popup").get(&"text")) in ["1", "2", "3"], "The count shows on the lanes")
	_seek(screen, at + 50)
	await ticks(2)
	check(not screen._counting_in, "The count-in ends where the song stopped")
	var down := InputEventAction.new()
	down.action = PianoScreen.ACTIONS[2]
	down.pressed = true
	Input.parse_input_event(down)
	await ticks(1)
	check((screen.get_node("%Lanes") as PianoLanes).held[2] == 1, "A held key lights its lane")
	game.net.connection_lost.disconnect(game.connection._on_lost)  # its screen is connection_screen_test's
	game.net.connection_lost.emit()
	check(pause.visible and screen.is_paused(), "A lost connection pauses the play under the connection screen (NET-06)")
	game.net.connection_lost.connect(game.connection._on_lost)
	screen.resume()
	down.pressed = true
	Input.parse_input_event(down.duplicate())
	await ticks(1)
	screen.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)  # the only one the Web build sends
	await ticks(1)
	check(pause.visible and screen.is_paused(), "Losing the window's focus pauses the play")
	check((screen.get_node("%Lanes") as PianoLanes).held[2] == 0 and not Input.is_action_pressed(PianoScreen.ACTIONS[2]),
			"and lets go of the held key, whose release would be lost")
	check(sessions.back()[0] == false, "and the people nearby hear that the play stopped")
	(pause.get_node("%Leave") as Button).pressed.emit()
	await ticks(2)
	check(not piano.is_open() and gameplay.modes.is_exploring(), "Rời đàn in the pause leaves the piano")


## MG-piano-01: a song left to run without a key does not count: "Thêm một lượt nữa nhé!", no record, no letter.
func _test_not_counted() -> void:
	var screen := await _start_play()
	if screen == null:
		return
	var key := PianoChart.board_key(screen.chart.song_id, screen.difficulty)
	var letters := piano.library.letters.duplicate()
	var finished := record(piano.round_finished)
	_seek(screen, screen.chart.duration_ms + PianoScreen.TAIL_MS + 10)
	await ticks(3)
	var result := piano.screen as PianoResult
	check(result != null and finished.size() == 1 and float(finished[0][1].accuracy) == 0.0, "A song left to run ends on the result at 0 %")
	if result == null:
		return
	check_eq(str(result.get_node("TitleFrame/Heading").get(&"text")), "Thêm một lượt nữa nhé!", "which asks for one more play and blames nobody")
	check(not (result.get_node("%NewRecord") as Control).visible and not piano.best_scores.has(key), "It is no record")
	check_eq(piano.library.letters, letters, "and gives the song list no letter")
	check_eq((result.get_node("%Rewards") as RewardStrip).text(), PianoWiring.NOT_COUNTED_FORMAT % 30, "It says why it is not counted")
	check(not PianoRules.counts(0.2999, PARAMS) and PianoRules.counts(0.3, PARAMS) and PianoRules.counts(float(18) / 60.0, PARAMS),
			"30 % is the floor")
	(result.get_node("%Leave") as Button).pressed.emit()
	await ticks(2)
	check(not piano.is_open(), "Rời đàn leaves the piano")


func _test_whole_song() -> void:
	var screen := await _start_play()
	if screen == null:
		return
	var notes := screen.chart.notes(&"easy")
	var finished := record(piano.round_finished)
	var lanes := screen.get_node("%Lanes") as PianoLanes
	var edges := {}
	for note in notes:
		await _hit(screen, note.y, note.x)
		if not edges.has(lanes.edge_step()):
			edges[lanes.edge_step()] = screen.judge.combo
	check(screen.judge.is_done() and screen.judge.perfect == notes.size(), "Every note of the song can be hit Perfect")
	check_eq(edges, {-1: 1, 0: 10, 1: 25, 2: 50}, "The edge gets brighter at a combo of 10, 25 and 50")
	check(PianoLanes.EDGE_COLOURS[0].get_luminance() < PianoLanes.EDGE_COLOURS[1].get_luminance()
			and PianoLanes.EDGE_COLOURS[1].get_luminance() < PianoLanes.EDGE_COLOURS[2].get_luminance()
			and not PianoLanes.PANEL in PianoLanes.EDGE_COLOURS, "step by step, and never in the colour of the paper around it")
	_seek(screen, screen._last_ms + 5)
	await ticks(2)
	await _hit(screen, 1, screen._last_ms + 100)
	check(screen.judge.stray == 0 and piano.screen == screen, "A key right after the last note is no stray and skips nothing")
	_seek(screen, screen._last_ms + PianoScreen.TAIL_MS - 20)
	await ticks(2)
	check(piano.screen == screen and finished.is_empty(), "The final chord is held for 1.2 seconds")
	_seek(screen, screen._last_ms + PianoScreen.TAIL_MS + PianoScreen.RELEASE_MS + 10)
	await ticks(1)
	var result := piano.screen as PianoResult
	check(result != null and finished.size() == 1, "The song ends on the result")
	if result == null:
		return
	var stage := result.get_node("%Stage") as Control
	check(result.is_bowing() and stage.visible and stage.get_index() == result.get_child_count() - 1 and stage.size == result.size,
			"behind the player's bow; the play has gone out for the server and the claps already")
	var doll := (result.get_node("%StagePlayer") as LookPortrait).paperdoll()
	check(doll.look.equals(gameplay.player.paperdoll().look), "It is the player, as they look on campus")
	var poses: Array = []
	var bow_ticks := 0
	while result.is_bowing() and bow_ticks < 300:
		if poses.is_empty() or poses.back() != [doll.facing, doll.sitting]:
			poses.append([doll.facing, doll.sitting])
		bow_ticks += 1
		await ticks(1)
	check_eq(poses, PianoResult.BOW.map(func(step: Array) -> Array: return step.slice(1)), "They stand up, turn round, bow and rise")
	check(not stage.visible and result.is_ending(), "Then the result shows and counts up")
	var letters: Array[String] = []
	var score := -1
	var rising := true
	var count_ticks := 0
	while result.is_ending() and count_ticks < 300:
		var letter := str(result.get_node("%Letter").get(&"text"))
		if letters.is_empty() or letters.back() != letter:
			letters.append(letter)
		var shown := int(str(result.get_node("%ScoreLabel").get(&"text")).replace(" ", ""))
		rising = rising and shown >= score
		score = shown
		count_ticks += 1
		await ticks(1)
	check(rising and letters == (["D", "C", "B", "A", "S"] as Array[String]), "from nothing, the letter with it")
	check(absi(count_ticks - roundi(PianoResult.COUNT_SECONDS * 60.0)) <= 2, "in 0.8 seconds (%d frames)" % count_ticks)
	var summary: Dictionary = finished[0][1]
	check(summary.song == "song_ode_to_joy_v2" and summary.difficulty == "easy" and summary.letter == "S", "The summary names the song, the difficulty and the letter")
	check((result.get_node("%Portrait") as Control).visible, "The result shows the player's portrait before the letter (character sync S8b)")
	check_eq(int(summary.score), PianoRules.best_score(notes.size(), 0, PARAMS), "A full combo of Perfects is the best score")
	check(PianoRules.is_possible(summary, notes.size(), PARAMS), "The summary is one the server would take")
	_texts(result, RESULT_TEXT, "Result")
	check_eq(str(result.get_node("%Letter").get(&"text")), "S", "The letter shows")
	check_eq(str(result.get_node("%SongLabel").get(&"text")), "Ode an die Freude · Dễ", "with the song and difficulty")
	check_eq(str(result.get_node("%ScoreLabel").get(&"text")), PianoScreen._spaced(int(summary.score)), "and the score")
	check((result.get_node("%NewRecord") as Control).visible, "The session's first play is a record")
	check(not (result.get_node("%Claps") as Control).visible, "Nobody clapped yet")
	result.show_claps(["An", "Bình"])
	check_eq(str(result.get_node("%Claps").get(&"text")), "An, Bình vỗ tay", "Claps show on the result")
	result.show_claps(["An", "Bình", "Chi", "Dũng"])
	check_eq(str(result.get_node("%Claps").get(&"text")), "An, Bình, Chi và 1 người nữa vỗ tay", "a few by name")
	check(not (result.get_node("%Practise") as Control).visible, "A play without misses has nothing to practise")
	check_eq(str(result.get_node("%Unlock").get(&"text")), PianoResult.LOCKED, "Offline the headphones stay locked")
	check_eq((result.get_node("%Rewards") as RewardStrip).text(), "Ngoại tuyến · kết quả không lưu", "and the strip says the play is not saved")
	check(get_root().gui_get_focus_owner() == result.get_node("%Replay"), "Chơi lại has the keyboard")
	(result.get_node("%Songs") as Button).pressed.emit()
	await ticks(2)
	check(piano.screen is PianoMenu and gameplay.modes.current() == ModeController.Mode.MINIGAME, "Chọn bài khác goes back to the song list")
	check_eq(str(piano.screen.get_node("%Meta").get(&"text")), "0:38 · 57 nốt · Hạng S", "which shows the letter of the play")
	(piano.screen.get_node("%Play") as Button).pressed.emit()
	await ticks(2)
	check(piano.screen is PianoScreen, "Chơi starts a play")
	await tap_action(&"pause")
	((piano.screen as PianoScreen).get_node("%Pause/%Replay") as Button).pressed.emit()
	await ticks(2)
	var again := piano.screen as PianoScreen
	check(again != null and not again.is_paused() and again.judge.perfect == 0, "Chơi lại in the pause starts the song over")


func _test_calibration() -> void:
	var screen := piano.screen as PianoScreen
	if screen == null:
		return
	await tap_action(&"pause")
	(screen.get_node("%Pause/%Calibrate") as Button).pressed.emit()
	await ticks(2)
	var calibration := screen.get_node("%Calibration") as PianoCalibration
	check(calibration.visible and screen.is_paused(), "Hiệu chỉnh độ trễ opens the calibration over the paused song")
	calibration.now_usec = func() -> int: return now
	calibration.restart()
	check((calibration.get_node("%Save") as Button).disabled, "Lưu waits for the taps")
	var lates := [300, -200, 40, 44, 38, 42, 46, 40, 36, 48, 42, 44]
	for index in PARAMS.calibration_taps:
		now += (PianoCalibration.LEAD_MS if index == 0 else 0) * 1000
		calibration.tap(index * PARAMS.calibration_interval_ms + lates[index])
	check(calibration.is_done(), "Twelve taps finish the run")
	check_eq(str(calibration.get_node("%Counter").get(&"text")), "12/12", "The counter is full")
	check_eq(calibration.offset_ms, 42, "The offset is the median lateness after the first two taps")
	check_eq(str(calibration.get_node("%Result").get(&"text")), "Độ trễ đo được: +42 ms", "and shows")
	(calibration.get_node("%Save") as Button).pressed.emit()
	await ticks(2)
	check(not calibration.visible and (screen.get_node("%Pause") as Control).visible, "Lưu goes back to the pause")
	check_eq(screen.offset_ms, 42, "The play uses the new offset")
	check_eq(LocalSettings.new(TEST_SETTINGS).piano_offset_ms(), 42, "which is saved on this device")
	check_eq(str(screen.get_node("%OffsetLabel").get(&"text")), "Độ trễ +42 ms", "and shows on the play screen")
	(screen.get_node("%Pause/%Calibrate") as Button).pressed.emit()
	await ticks(2)
	await tap_action(&"pause")
	check(not calibration.visible and (screen.get_node("%Pause") as Control).visible and screen.offset_ms == 42, "Esc leaves the calibration and keeps the offset")
	(screen.get_node("%Pause/%Leave") as Button).pressed.emit()
	await ticks(2)
	var menu := await _open_menu()
	check(menu != null, "The song list opens again")
	check_eq(PianoRules.calibration_offset(PackedInt32Array([900, 900, 900, 900]), 2, PARAMS.max_offset_ms), PARAMS.max_offset_ms, "An offset is kept inside the limit")
	check_eq(PianoRules.tap_error(1460, 500), -40, "A tap before its click is early")
	await tap_action(&"pause")


func _test_jam() -> void:
	now = 0
	var menu := await _open_menu()
	if menu == null:
		check(false, "The song list opens for Đàn tự do")
		return
	var bests := piano.best_scores.duplicate()
	var rounds := record(piano.round_finished)
	(menu.get_node("%Jam") as Button).pressed.emit()
	await ticks(2)
	var jam := piano.screen as PianoJam
	check(jam != null and jam.is_running() and gameplay.modes.current() == ModeController.Mode.MINIGAME, "Đàn tự do opens from the song list and keeps the player at the piano")
	if jam == null:
		return
	_texts(jam, JAM_TEXT, "Đàn tự do")
	var before := gameplay.player.global_position
	var keys := record(jam.key_played)
	for index in PianoJam.ACTIONS.size():
		await tap_action(PianoJam.ACTIONS[index])
	check_eq(keys, [[0, 60], [1, 62], [2, 64], [3, 67], [4, 69]], "S D F J K sound the five notes of the pentatonic scale")
	check(gameplay.player.global_position == before, "and the player stands still")
	var loop := jam.loop
	check(loop.keys.size() == PianoJam.ACTIONS.size() and loop.step_ms() == 30000 / loop.bpm, "The loop has five keys and eighth-note steps")
	var expected := 0
	for step in loop.steps:
		expected += loop.notes_at(step).size()
	check(expected > 0 and loop.notes_at(0).size() > 0, "The loop has notes and starts on its first step")
	now = (loop.steps * loop.step_ms() - 1) * 1000
	await ticks(2)
	check_eq(jam.loop_notes_played, loop.notes_at(0).size(), "Steps the clock left far behind are skipped, not played in a burst")
	var after_first := jam.loop_notes_played
	now = loop.steps * loop.step_ms() * 1000
	await ticks(2)
	check_eq(jam.loop_notes_played, after_first + loop.notes_at(0).size(), "The loop comes round to its first step again")
	var voices := jam.get_node("%Voices")
	check(rounds.is_empty() and piano.best_scores == bests, "Nothing is scored or saved")
	await tap_action(&"pause")
	await ticks(2)
	check(piano.screen is PianoMenu and not is_instance_valid(jam) and not is_instance_valid(voices), "Esc goes back to the song list and its sounds go with it")
	(piano.screen.get_node("%Jam") as Button).pressed.emit()
	await ticks(2)
	check_eq(piano.host.get_children().filter(func(node: Node) -> bool: return node is PianoJam).size(), 1, "Coming back makes one Đàn tự do, not two layers of sound")
	((piano.screen as PianoJam).get_node("%Back") as Button).pressed.emit()
	await ticks(2)
	await tap_action(&"pause")
	await ticks(2)
	check(not piano.is_open() and gameplay.modes.is_exploring(), "Về chọn bài, then Esc, leaves the piano")


## Ends a practice run: the clock past its phrase.
func _end_phrase(screen: PianoScreen) -> void:
	_seek(screen, screen.run.to_ms + PianoScreen.PRACTICE_TAIL_MS + PARAMS.good_ms + screen.offset_ms)
	await ticks(3)


func _test_practise() -> void:
	var screen := await _start_play()
	if screen == null:
		check(false, "A play starts for Tập câu")
		return
	var ode := screen.chart
	# Every note but one of câu 2 and three of câu 3.
	var skipped := {1: 1, 2: 3}
	for note in ode.notes(&"easy"):
		var phrase := ode.phrase_of(note.x)
		if int(skipped.get(phrase, 0)) > 0:
			skipped[phrase] -= 1
			continue
		await _hit(screen, note.y, note.x + screen.offset_ms)
	check_eq(Array(screen.phrase_misses()), [0, 1, 3, 0], "The misses are counted by phrase")
	_seek(screen, ode.duration_ms + PianoScreen.TAIL_MS + PARAMS.good_ms + screen.offset_ms)
	await ticks(3)
	var result := piano.screen as PianoResult
	if result == null:
		check(false, "The play ends on the result")
		return
	var practise := result.get_node("%Practise") as Button
	check(practise.visible and practise.text == "Tập câu 3", "The result offers the phrase missed most")
	var rounds := record(piano.round_finished)
	var bests := piano.best_scores.duplicate()
	practise.pressed.emit()
	await ticks(2)
	screen = piano.screen as PianoScreen
	check(screen != null and screen.run.kind == PianoRun.Kind.DEMO and screen.run.phrase == 2 and screen.difficulty == &"easy",
			"Tập câu first plays that phrase for the player to hear, at the same level")
	if screen == null:
		return
	check_eq(str(screen.get_node("%SongMeta").get(&"text")), "Nghe mẫu · Câu 3", "The info panel says so")
	check_eq(screen.song_ms(), ode.phrases[2].x - PianoRun.COUNT_IN_BEATS * ode.beat_ms, "after a count-in of four beats")
	var sounded := record(screen.note_played)
	_seek(screen, screen.run.notes[0].x + 5)
	await ticks(2)
	await _hit(screen, 3, screen.run.notes[0].x + 5)
	check(sounded.size() == 1 and screen.judge.stray == 0, "The game plays the notes; the keys do nothing")
	await _end_phrase(screen)
	screen = piano.screen as PianoScreen
	check(screen != null and screen.run.kind == PianoRun.Kind.PHRASE and screen.run.phrase == 2, "Then it is the player's turn on the same phrase")
	if screen == null:
		return
	check(screen.song_ms() == screen.run.start_ms() and screen.run.start_ms() < ode.phrases[2].x, "with a count-in again")
	check(screen.run.notes.size() > 3 and screen.run.notes.all(func(note: Vector3i) -> bool: return ode.phrase_of(note.x) == 2), "Only the notes of that phrase fall")
	for note in screen.run.notes:
		await _hit(screen, note.y, note.x + screen.offset_ms)
	var count := screen.run.notes.size()
	await _end_phrase(screen)
	var end := piano.screen as PianoPracticeEnd
	check(end != null, "The phrase ends on the practice end")
	if end == null:
		return
	check_eq(str(end.get_node("%Title").get(&"text")), "Tập câu 3", "naming the phrase")
	check_eq(str(end.get_node("%Line").get(&"text")), "Trúng %d/%d · chính xác 100%%" % [count, count], "and how it went")
	check((end.get_node("%Demo") as Control).visible and (end.get_node("%Full") as Control).visible,
			"Nghe mẫu and Chơi cả bài are offered")
	(end.get_node("%Again") as Button).pressed.emit()
	await ticks(2)
	screen = piano.screen as PianoScreen
	check(screen != null and screen.run.kind == PianoRun.Kind.PHRASE and screen.run.phrase == 2, "Tập lại starts the phrase again")
	await _end_phrase(screen)
	((piano.screen as PianoPracticeEnd).get_node("%Demo") as Button).pressed.emit()
	await ticks(2)
	check((piano.screen as PianoScreen).run.kind == PianoRun.Kind.DEMO, "Nghe mẫu plays it for the player again")
	check(rounds.is_empty() and piano.best_scores == bests, "Practising saves nothing")
	await _end_phrase(piano.screen as PianoScreen)
	await _end_phrase(piano.screen as PianoScreen)
	((piano.screen as PianoPracticeEnd).get_node("%Full") as Button).pressed.emit()
	await ticks(2)
	screen = piano.screen as PianoScreen
	check(screen != null and screen.run.is_ranked() and screen.difficulty == &"easy", "Chơi cả bài plays the whole song for the score")
	piano.close()
	await ticks(2)
