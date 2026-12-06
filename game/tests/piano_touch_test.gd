extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/piano_touch_test.gd
## PD-068 Pha 4: PianoTouchHud on PianoScreen (visibility by TouchSettings/pause/finish), 7-lane multi-touch chord
## presses into PianoScreen/PianoJudge, PauseBtn, and ShootoutHud touch readiness.

const PIANO_SCENE := "res://scenes/minigames/piano/piano_screen.tscn"
const SHOOTOUT_SCENE := "res://scenes/minigames/basketball/shootout.tscn"
const TEST_SETTINGS := "user://test_piano_touch_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	await _test_piano_touch()
	await _test_shootout_touch()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_piano_touch() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	var chart := PianoChart.load_song(PianoChart.SONG_IDS[0])
	var screen := (load(PIANO_SCENE) as PackedScene).instantiate() as PianoScreen
	screen.settings = local
	screen.use_audio_clock = false
	var now_us := [1_000_000]
	screen.now_usec = func() -> int: return now_us[0]
	root.add_child(screen)
	screen.start(PianoRun.full(chart, &"hard"), 0)
	await ticks(1)

	var touch_hud := screen.get_node("%TouchHud") as PianoTouchHud
	check(not touch_hud.visible, "PianoTouchHud stays hidden when touch mode is OFF")
	check((screen.get_node("%PauseHint") as Control).visible, "Piano PauseHint stays visible when OFF")

	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	screen._refresh_touch_hud()
	await ticks(1)
	check(touch_hud.visible, "PianoTouchHud shows when touch mode is ON")
	check(not (screen.get_node("%PauseHint") as Control).visible, "Piano PauseHint hides when ON")

	# Simultaneous multi-touch chord on lanes 0 and 4.
	var pad := touch_hud.get_node("%Pad") as Control
	var rect := pad.get_global_rect()
	for pair: Array in [[0, 0], [1, 4]]:
		var down := InputEventScreenTouch.new()
		down.index = int(pair[0])
		down.pressed = true
		down.position = rect.position + Vector2(int(pair[1]) * PianoLanes.LANE_STEP + 20.0, 40.0)
		Input.parse_input_event(down)
	await ticks(1)
	check(touch_hud.is_lane_held(0) and touch_hud.is_lane_held(4), "PianoTouchHud holds multi-touch chord across lanes 0 and 4")
	check(screen._lanes.held[0] == 1 and screen._lanes.held[4] == 1, "PianoLanes highlights both held lanes")

	# Pause hides TouchHud and releases held lanes.
	screen.pause()
	await ticks(1)
	check(not touch_hud.visible, "PianoTouchHud hides on pause")
	check(not touch_hud.is_lane_held(0) and not touch_hud.is_lane_held(4), "PianoTouchHud releases lanes when paused")
	screen.queue_free()
	await ticks(1)


func _test_shootout_touch() -> void:
	var shootout := (load(SHOOTOUT_SCENE) as PackedScene).instantiate() as Control
	root.add_child(shootout)
	await ticks(1)
	var pause_btn := shootout.get_node("Hud/%PauseButton") as Button
	check(pause_btn != null and pause_btn.visible, "ShootoutHud PauseButton is visible and tappable")
	shootout.queue_free()
	await ticks(1)
