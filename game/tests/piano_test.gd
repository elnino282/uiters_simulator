extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/piano_test.gd
## G7: the piano in the shell. The piano stands on Tòa A floor 1 at the wood box beside the main lobby, reachable; its keys do nothing while
## exploring; E opens the song list (Figma 97:118) holding MINIGAME: the songs, Up/Down pick one, Left/Right the
## difficulty, Esc leaves. Enter starts the play (16:29): the song clock starts in the lead-in, a key on time is
## Perfect and sounds, a late one Good, a note left alone a Miss, the HUD counts; the piano's own pause (99:127) stops
## the song without pausing the game and counts back in; a whole song ends on the result (59:49) with the letter and
## the session's record; Chơi lại, Chọn bài khác and Rời đàn. The calibration (98:123) measures twelve taps and saves
## the offset on this device.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_piano_settings.cfg"
const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")
const WALK := Rect2(16, 64, 1568, 640)  # the walkable box of scenes/levels/toa_a/toa_a_f1.tscn
const WOOD_BOX := Rect2(640, 160, 320, 320)  # the A116/A118 wood box the piano stands against
const MENU_TEXT := {"TitleFrame/Heading": "Chọn bài", "Card/Rows/Header/Length": "Thời lượng", "Card/Rows/Header/Best": "Hạng",
	"Card/Rows/Difficulty/Label": "Độ khó", "%Easy": "Dễ", "%Normal": "Thường", "%Hard": "Khó", "%Play": "Chơi",
	"%Calibrate": "Hiệu chỉnh độ trễ", "%Back": "Rời đàn", "Card/Rows/Hints/EscLabel": "Rời đàn", "%Jam": "Đàn dạo"}
const JAM_TEXT := {"TitleFrame/Heading": "Đàn dạo", "%Back": "Về chọn bài", "Card/Rows/Hints/EscLabel": "Về chọn bài",
	"Card/Rows/Note": "Vòng đệm tự chạy. Bấm phím nào cũng hợp, không tính điểm."}
const PAUSE_TEXT := {"Card/Rows/Title": "Tạm dừng", "%Resume": "Tiếp tục", "%Replay": "Chơi lại",
	"%Calibrate": "Hiệu chỉnh độ trễ", "%Leave": "Rời đàn", "Card/Rows/Note": "Bài sẽ đếm 3 nhịp trước khi chạy tiếp."}
const RESULT_TEXT := {"TitleFrame/Heading": "Hoàn thành!", "Card/Rows/AccuracyRow/Label": "Độ chính xác",
	"Card/Rows/ComboRow/Label": "Combo dài nhất", "%Replay": "Chơi lại", "%Songs": "Chọn bài khác", "%Leave": "Rời đàn"}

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
	piano = game.piano
	piano.now_usec = func() -> int: return now
	piano.use_audio_clock = false
	game.level_host.enter(&"level_toa_a", &"entrance")
	await ticks(3)
	await _test_entry()
	await _test_menu()
	await _test_play()
	await _test_pause()
	await _test_whole_song()
	await _test_calibration()
	await _test_jam()
	await _test_rhythm()
	await _test_practise()
	await _test_note_lengths()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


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
	await ticks(18)
	check(not short.playing and short.volume_db < -60.0, "then fades and stops")
	check(is_equal_approx(long.volume_db, -7.0), "A note without one rings out")
	voices.play(62, 0.0, 200)
	for index in PianoVoices.VOICES:
		voices.play(62)
	await ticks(30)
	check(players.slice(0, PianoVoices.VOICES).all(func(player: AudioStreamPlayer) -> bool: return is_zero_approx(player.volume_db)), "The end of a note never cuts the one that took its voice")
	voices.queue_free()
	await ticks(1)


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
	for lane in 7:
		check(InputMap.has_action(PianoScreen.ACTIONS[lane]), "pn_lane_%d exists" % lane)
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
	check(menu.song_id() == PianoChart.SONG_IDS[0] and menu.difficulty() == &"normal", "The first song at Thường is chosen")
	check((menu.get_node("Card") as Control).get_global_rect().end.y <= 360.0, "The song list and the buttons fit the screen")
	var scroll := menu.get_node("%Scroll") as ScrollContainer
	check(scroll.size.y >= 3 * PianoMenu.ROW_HEIGHT, "and three songs are in sight")
	check(get_root().gui_get_focus_owner() == rows[0], "and has the keyboard")
	check_eq(str(menu.board().get_node("%Status").get(&"text")), PianoBoard.OFFLINE, "Offline the leaderboard says scores are not saved")
	var changes := record(menu.selection_changed)
	await tap_action(&"ui_down")
	check(menu.song_id() == PianoChart.SONG_IDS[1] and (rows[1] as Button).button_pressed and not (rows[0] as Button).button_pressed, "Down picks the second song")
	await tap_action(&"ui_right")
	check_eq(menu.difficulty(), &"hard", "Right raises the difficulty")
	await tap_action(&"ui_right")
	check_eq(menu.difficulty(), &"hard", "and stops at Khó")
	await tap_action(&"ui_left")
	await tap_action(&"ui_left")
	check_eq(menu.difficulty(), &"easy", "Left lowers it to Dễ")
	check(changes.size() >= 4 and changes.back() == [PianoChart.SONG_IDS[1], &"easy"], "Every change is announced")
	check_eq(str(menu.board().get_node("%Subtitle").get(&"text")), "Canon in D · Dễ", "The leaderboard names the song and difficulty")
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
	for step in song:
		await tap_action(&"ui_down")
	await tap_action(&"ui_left")  # Dễ
	await tap_action(&"ui_accept")
	await ticks(2)
	return piano.screen as PianoScreen


func _test_play() -> void:
	var screen := await _start_play()
	check(screen != null and screen.chart.song_id == PianoChart.SONG_IDS[0] and screen.difficulty == &"easy", "Enter starts the chosen song at the chosen difficulty")
	if screen == null:
		return
	check_eq(screen.song_ms(), -screen.chart.lead_in_ms, "The song clock starts in the lead-in")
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
	check(str(screen.get_node("%Popup").get(&"text")) == "PERFECT" and (screen.get_node("%Popup") as Label).visible, "PERFECT shows on the lanes")
	check_eq(str(screen.get_node("%Score").get(&"text")), str(PARAMS.perfect_points), "The score counts")
	await _hit(screen, notes[1].y, notes[1].x + PARAMS.perfect_ms + 10)
	check(screen.judge.good == 1 and screen.judge.combo == 2, "A late key is Good")
	await _hit(screen, (notes[2].y + 3) % 7, notes[2].x)
	check(screen.judge.stray == 1 and screen.judge.combo == 0 and played.size() == 2, "A key in the wrong lane hits nothing and breaks the combo")
	check_eq(str(screen.get_node("%Popup").get(&"text")), PianoScreen.STRAY_TEXT, "and the lanes say so")
	_seek(screen, notes[2].x + PARAMS.good_ms + 5)
	await ticks(2)
	check(screen.judge.miss == 1, "A note left alone is a Miss")
	check_eq(str(screen.get_node("%Popup").get(&"text")), "MISS", "MISS shows")
	check_eq(str(screen.get_node("%MissValue").get(&"text")), "1", "and is counted on the HUD")
	check(str(screen.get_node("%Accuracy").get(&"text")).begins_with("Chính xác 42.9"), "Accuracy counts the judged notes and the stray press (1.5 of 3.5)")
	check(gameplay.player.global_position == before, "The lane keys A S D do not walk the player")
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
	screen.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)  # the only one the Web build sends
	await ticks(1)
	check(pause.visible and screen.is_paused(), "Losing the window's focus pauses the play")
	check((screen.get_node("%Lanes") as PianoLanes).held[2] == 0 and not Input.is_action_pressed(PianoScreen.ACTIONS[2]),
			"and lets go of the held key, whose release would be lost")
	check(sessions.back()[0] == false, "and the people nearby hear that the play stopped")
	(pause.get_node("%Leave") as Button).pressed.emit()
	await ticks(2)
	check(not piano.is_open() and gameplay.modes.is_exploring(), "Rời đàn in the pause leaves the piano")


func _test_whole_song() -> void:
	var screen := await _start_play()
	if screen == null:
		return
	var notes := screen.chart.notes(&"easy")
	var finished := record(piano.round_finished)
	for note in notes:
		await _hit(screen, note.y, note.x)
	check(screen.judge.is_done() and screen.judge.perfect == notes.size(), "Every note of the song can be hit Perfect")
	_seek(screen, screen.chart.duration_ms + PianoScreen.TAIL_MS + 10)
	await ticks(3)
	var result := piano.screen as PianoResult
	check(result != null and finished.size() == 1, "The song ends on the result")
	if result == null:
		return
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
	check_eq(str(result.board().get_node("%Status").get(&"text")), PianoBoard.OFFLINE, "and the leaderboard says scores are not saved")
	check(get_root().gui_get_focus_owner() == result.get_node("%Replay"), "Chơi lại has the keyboard")
	(result.get_node("%Songs") as Button).pressed.emit()
	await ticks(2)
	check(piano.screen is PianoMenu and gameplay.modes.current() == ModeController.Mode.MINIGAME, "Chọn bài khác goes back to the song list")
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
	calibration.use_audio_clock = false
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
	check_eq(str(menu.get_node("%OffsetLabel").get(&"text")), "Độ trễ +42 ms", "The song list shows the saved offset")
	check_eq(PianoRules.calibration_offset(PackedInt32Array([900, 900, 900, 900]), 2, PARAMS.max_offset_ms), PARAMS.max_offset_ms, "An offset is kept inside the limit")
	check_eq(PianoRules.tap_error(1460, 500), -40, "A tap before its click is early")
	await tap_action(&"pause")


func _test_jam() -> void:
	now = 0
	var menu := await _open_menu()
	if menu == null:
		check(false, "The song list opens for Đàn dạo")
		return
	var bests := piano.best_scores.duplicate()
	var rounds := record(piano.round_finished)
	(menu.get_node("%Jam") as Button).pressed.emit()
	await ticks(2)
	var jam := piano.screen as PianoJam
	check(jam != null and jam.is_running() and gameplay.modes.current() == ModeController.Mode.MINIGAME, "Đàn dạo opens from the song list and keeps the player at the piano")
	if jam == null:
		return
	_texts(jam, JAM_TEXT, "Đàn dạo")
	var keys := record(jam.key_played)
	for index in PianoJam.ACTIONS.size():
		await tap_action(PianoJam.ACTIONS[index])
	check_eq(keys, [[0, 60], [1, 62], [2, 64], [3, 67], [4, 69]], "S D F J K sound the five notes of the pentatonic scale")
	var before := gameplay.player.global_position
	await tap_action(&"pn_lane_0")
	await tap_action(&"pn_lane_6")
	check(keys.size() == 5 and gameplay.player.global_position == before, "A and L sound nothing and the player stands still")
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
	check_eq(piano.host.get_children().filter(func(node: Node) -> bool: return node is PianoJam).size(), 1, "Coming back makes one Đàn dạo, not two layers of sound")
	((piano.screen as PianoJam).get_node("%Back") as Button).pressed.emit()
	await ticks(2)
	await tap_action(&"pause")
	await ticks(2)
	check(not piano.is_open() and gameplay.modes.is_exploring(), "Về chọn bài, then Esc, leaves the piano")


## Presses `action` (a lane or pn_tap) so that the judge reads `at_ms` (the calibrated offset is taken off there).
func _tap_at(screen: PianoScreen, action: StringName, at_ms: int) -> void:
	_seek(screen, at_ms + screen.offset_ms)
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await ticks(1)


func _test_rhythm() -> void:
	now = 0
	var menu := await _open_menu()
	if menu == null:
		check(false, "The song list opens for Giữ nhịp")
		return
	check(not (menu.get_node("%Rhythm") as Button).disabled and str(menu.get_node("%Rhythm").get(&"text")) == "Giữ nhịp",
			"Giữ nhịp is offered for Ode, whose chart has phrases")
	await tap_action(&"ui_down")
	check((menu.get_node("%Rhythm") as Button).disabled, "but not for a song without phrases")
	await tap_action(&"ui_up")
	var bests := piano.best_scores.duplicate()
	var rounds := record(piano.round_finished)
	(menu.get_node("%Rhythm") as Button).pressed.emit()
	await ticks(2)
	var screen := piano.screen as PianoScreen
	check(screen != null and screen.run.kind == PianoRun.Kind.RHYTHM and screen.run.phrase == 0, "Giữ nhịp plays the first phrase")
	if screen == null:
		return
	var ode := screen.chart
	var easy_first := ode.notes(&"easy").filter(func(note: Vector3i) -> bool: return note.x < ode.phrases[0].y)
	check(screen.run.notes.size() == easy_first.size() and screen.run.notes.all(func(note: Vector3i) -> bool: return note.y == PianoRun.RHYTHM_LANE),
			"with the Dễ notes of that phrase, all in the middle lane")
	check_eq(str(screen.get_node("%SongMeta").get(&"text")), "Giữ nhịp · Câu 1", "The info panel says what is practised")
	check_eq(str(screen.get_node("InfoPanel/Rows/Player/Names/PlayerStatus").get(&"text")), "Đang tập", "and that the player is practising")
	check_eq(screen.song_ms(), ode.phrases[0].x - PianoRun.COUNT_IN_BEATS * ode.beat_ms, "The clock starts four beats before the phrase")
	await ticks(2)
	check_eq(str(screen.get_node("%Popup").get(&"text")), "4", "and counts them in")
	_seek(screen, ode.phrases[0].x - ode.beat_ms)
	await ticks(2)
	check_eq(str(screen.get_node("%Popup").get(&"text")), "1", "down to the last beat")
	await _tap_at(screen, PianoScreen.TAP_ACTION, ode.phrases[0].x - ode.beat_ms)
	check(screen.judge.stray == 0, "A tap along with the count-in is not a stray")
	check_eq(str(screen.get_node("LanesPanel/Rows/Keys/Key3/Cap").get(&"text")), "Space", "The key row shows Space")
	var notes := screen.run.notes
	await _tap_at(screen, PianoScreen.TAP_ACTION, notes[0].x)
	check(screen.judge.perfect == 1, "Space on the beat hits the note")
	await _tap_at(screen, &"pn_lane_0", notes[1].x + PARAMS.perfect_ms + 10)
	check(screen.judge.good == 1, "any lane key counts too, a little late is Good")
	await _tap_at(screen, PianoScreen.TAP_ACTION, notes[1].x + (notes[2].x - notes[1].x) / 2)
	check(screen.judge.stray == 1, "A press between two beats is a stray: pressing all the time does not pass")
	_seek(screen, screen.run.to_ms + PianoScreen.PRACTICE_TAIL_MS + PARAMS.good_ms)
	await ticks(3)
	var end := piano.screen as PianoPracticeEnd
	check(end != null, "The phrase ends on the practice end")
	if end == null:
		return
	check_eq(str(end.get_node("%Title").get(&"text")), "Giữ nhịp · Câu 1", "naming the phrase")
	check_eq(str(end.get_node("%Line").get(&"text")), "Đúng nhịp 2/%d · bấm thừa 1" % notes.size(), "and how many notes were on the beat")
	check((end.get_node("%Next") as Control).visible and not (end.get_node("%Demo") as Control).visible and not (end.get_node("%Full") as Control).visible,
			"Câu tiếp is offered, Nghe mẫu and Chơi cả bài are not")
	check(rounds.is_empty() and piano.best_scores == bests, "Nothing is scored or saved")
	(end.get_node("%Next") as Button).pressed.emit()
	await ticks(2)
	screen = piano.screen as PianoScreen
	check(screen != null and screen.run.kind == PianoRun.Kind.RHYTHM and screen.run.phrase == 1, "Câu tiếp practises the second phrase")
	await tap_action(&"pause")
	(screen.get_node("%Pause/%Replay") as Button).pressed.emit()
	await ticks(2)
	screen = piano.screen as PianoScreen
	check(screen != null and screen.run.phrase == 1 and screen.judge.stray == 0, "Chơi lại in the pause starts the same phrase over")
	_seek(screen, screen.run.to_ms + PianoScreen.PRACTICE_TAIL_MS + PARAMS.good_ms)
	await ticks(3)
	await tap_action(&"pause")
	await ticks(2)
	check(piano.screen is PianoMenu, "Esc on the practice end goes back to the song list")
	await tap_action(&"pause")
	await ticks(2)
	check(not piano.is_open() and gameplay.modes.is_exploring(), "and Esc again leaves the piano")
	var full := PianoRun.full(ode, &"hard")
	check(full.is_ranked() and full.start_ms() == -ode.lead_in_ms and full.notes == ode.notes(&"hard"), "A full run is the scored song from its lead-in")
	var last := PianoRun.rhythm(ode, ode.phrases.size() - 1)
	check(last.from_ms == ode.phrases[-1].x and last.to_ms == ode.duration_ms and not last.is_ranked(), "A practice run covers its phrase only")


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
	await _hit(screen, 6, screen.run.notes[0].x + 5)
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
	check((end.get_node("%Demo") as Control).visible and (end.get_node("%Full") as Control).visible and not (end.get_node("%Next") as Control).visible,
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
	var canon := PianoChart.load_song(&"song_canon_in_d")
	check(canon == null or canon.phrases.is_empty(), "A song without phrases has nothing to practise")
