extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_touch_test.gd
## PD-068 Pha 3: FootballTouchHud on FootballVersusScreen (visibility by TouchSettings, pause, tutorial DEMO with Pause alone / PLAY),
## touch buttons feeding hf_p1_* actions (including short taps between ticks), super highlight, FootballHowTo on touch (touch buttons and tips only),
## and FootballTutorial SkipDemo button.

const VERSUS_SCENE := "res://scenes/minigames/head_football/football_versus.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/head_football/football_how_to.tscn"
const TUTORIAL_SCENE := "res://scenes/minigames/head_football/football_tutorial.tscn"
const TEST_SETTINGS := "user://test_football_touch_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	await _test_versus_touch()
	await _test_how_to_android()
	await _test_tutorial_touch()
	await _test_first_shot_touch()
	await _test_focus_loss()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_versus_touch() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	var screen := (load(VERSUS_SCENE) as PackedScene).instantiate() as FootballVersusScreen
	screen.settings = local
	root.add_child(screen)
	screen.start(&"normal", 1)
	await ticks(2)
	var touch_hud := screen.get_node("%TouchHud") as FootballTouchHud
	for btn_name: String in ["%PauseBtn", "%LeftBtn", "%RightBtn", "%SuperBtn", "%JumpBtn", "%KickBtn"]:
		var btn := touch_hud.get_node(btn_name) as Control
		check(btn.size.x >= 44.0 and btn.size.y >= 44.0, "FootballTouchHud %s is >= 44x44 (%s)" % [btn.name, btn.size])
	check(not touch_hud.visible, "FootballTouchHud stays hidden when touch mode is OFF")
	check((screen.hud.get_node("%Hints") as Control).visible, "Football PC hints stay visible when OFF")

	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	screen._refresh_touch_hud()
	await ticks(1)
	check(touch_hud.visible, "FootballTouchHud shows when touch mode is ON")
	check(not (screen.hud.get_node("%Hints") as Control).visible, "Football PC hints hide when ON")
	check(not (screen.hud.get_node("PauseHint") as Control).visible, "Football PC pause hint hides when ON")

	# Touching KickBtn sets hf_p1_kick.
	var kick_btn := touch_hud.get_node("%KickBtn") as TouchActionButton
	var jump_btn := touch_hud.get_node("%JumpBtn") as TouchActionButton
	var left_btn := touch_hud.get_node("%LeftBtn") as TouchActionButton
	var right_btn := touch_hud.get_node("%RightBtn") as TouchActionButton
	var jump_rect := jump_btn.get_global_rect()
	check(jump_rect.end.y <= left_btn.get_global_rect().position.y
			and jump_rect.get_center().x < right_btn.get_global_rect().get_center().x,
			"Football jump sits above the left movement controls")
	check(jump_btn.skin_texture != null and jump_btn.skin_caption_size == 0, "Football jump uses the arrow alone")
	check(kick_btn.skin_texture != null and kick_btn.skin_caption_size > 0, "Football kick uses the supplied art and a live caption")
	var center := kick_btn.get_global_rect().get_center()
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 0
	touch_down.pressed = true
	touch_down.position = center
	Input.parse_input_event(touch_down)
	_touch(jump_rect.get_center(), true, 1)
	await ticks(1)
	check(kick_btn.is_pressed(), "KickBtn presses on touch")
	check(Input.is_action_pressed(&"hf_p1_kick"), "KickBtn drives hf_p1_kick")
	check(Input.is_action_pressed(&"hf_p1_jump"), "A second finger can jump while kicking")
	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 0
	touch_up.pressed = false
	touch_up.position = center
	Input.parse_input_event(touch_up)
	_touch(jump_rect.get_center(), false, 1)
	await ticks(1)
	check(not kick_btn.is_pressed(), "KickBtn releases on touch up")

	# Super button highlights with super_available.
	var super_btn := touch_hud.get_node("%SuperBtn") as TouchActionButton
	screen.sim.players[0].super_available = false
	screen._refresh_touch_hud()
	check(not super_btn.accent, "SuperBtn unlit when super not available")
	check_eq(super_btn.skin_texture, touch_hud.super_unready_texture, "SuperBtn uses grey art when unavailable")
	screen.sim.players[0].super_available = true
	screen._refresh_touch_hud()
	check(super_btn.accent, "SuperBtn lit when super available")
	check(super_btn.skin_texture != null and super_btn.skin_texture != touch_hud.super_unready_texture,
			"SuperBtn switches to the colored ball when available")
	check(not super_btn.get_global_rect().intersects(kick_btn.get_global_rect()), "Kick and super targets do not overlap")

	# Cách chơi from the pause shows the touch controls too (it showed the keys, 2026-12-02).
	screen._open_how_to()
	await ticks(1)
	check((screen._how_to.get_node("%AndroidColumns") as Control).visible and not (screen._how_to.get_node("Panel/Rows/Columns") as Control).visible, "Football Cách chơi from the pause shows the touch controls")
	screen._close_how_to()
	await ticks(1)
	screen.pause()
	await ticks(1)
	check(not touch_hud.visible, "FootballTouchHud hides on pause")
	screen.resume()
	await ticks(1)
	check(touch_hud.visible, "FootballTouchHud returns on resume")
	screen.queue_free()
	await ticks(1)


func _test_how_to_android() -> void:
	var page := (load(HOW_TO_SCENE) as PackedScene).instantiate() as VersusHowTo
	root.add_child(page)
	page.setup(true)
	await ticks(1)
	check(not page.has_node("%AndroidTab"), "FootballHowTo has no PC/Android tabs")
	page.set_touch_enabled(true)
	await ticks(1)
	check((page.get_node("%AndroidColumns") as Control).visible and not (page.get_node("Panel/Rows/Columns") as Control).visible, "FootballHowTo on touch shows the football touch guide only")
	check(not page.has_node("Panel/Rows/Tips"), "FootballHowTo on touch has no tips under the guide")
	page.queue_free()
	await ticks(1)


func _test_tutorial_touch() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	var tut := (load(TUTORIAL_SCENE) as PackedScene).instantiate() as FootballTutorial
	root.add_child(tut)
	tut.screen.settings = local
	tut.start(0)
	await ticks(2)
	var touch_hud := tut.screen.get_node("%TouchHud") as FootballTouchHud
	var skip_btn := tut.get_node("%SkipDemo") as Button
	check(tut.phase == FootballTutorial.Phase.DEMO, "FootballTutorial starts in DEMO")
	check_eq((tut.get_node("%Phase") as Label).text, FootballTutorial.DEMO_LABEL_TOUCH, "FootballTutorial hides Enter hint on touch DEMO")
	check(skip_btn.visible and skip_btn.size.y >= 44.0, "FootballTutorial SkipDemo visible and >= 44 px tall during touch DEMO")
	var pause_btn := touch_hud.get_node("%PauseBtn") as TouchActionButton
	check(pause_btn.is_visible_in_tree() and not (touch_hud.get_node("%KickBtn") as Control).is_visible_in_tree()
			and not (touch_hud.get_node("%LeftBtn") as Control).is_visible_in_tree(),
			"During DEMO only the Pause button of FootballTouchHud shows")
	_touch(pause_btn.get_global_rect().get_center(), true)
	await ticks(1)
	_touch(pause_btn.get_global_rect().get_center(), false)
	await ticks(1)
	check(tut.is_paused() and tut.phase == FootballTutorial.Phase.DEMO, "Tapping Pause during DEMO opens the lesson's pause")
	tut.resume()
	await ticks(2)
	check(pause_btn.is_visible_in_tree() and not (touch_hud.get_node("%KickBtn") as Control).is_visible_in_tree(),
			"and resuming the demo shows Pause alone again")
	skip_btn.pressed.emit()
	await ticks(2)
	check(tut.phase == FootballTutorial.Phase.PLAY, "FootballTutorial SkipDemo moves to PLAY")
	check(not skip_btn.visible, "FootballTutorial SkipDemo hides during PLAY")
	check(touch_hud.visible and (touch_hud.get_node("%KickBtn") as Control).is_visible_in_tree(),
			"FootballTouchHud shows its playing buttons during PLAY")
	check_eq((tut.get_node("%Instruction") as Label).text, tut.lesson().touch_instruction, "FootballTutorial uses touch_instruction on touch")
	check(not (tut.get_node("%Instruction") as Label).text.contains("bấm S"), "FootballTutorial touch instruction drops keyboard key")

	# Holding KickBtn then opening Tutorial Pause hides TouchHud and releases hf_p1_kick immediately.
	var kick_btn := touch_hud.get_node("%KickBtn") as TouchActionButton
	var emu_kick := InputEventMouseButton.new()
	emu_kick.button_index = MOUSE_BUTTON_LEFT
	emu_kick.pressed = true
	emu_kick.device = InputEvent.DEVICE_ID_EMULATION
	emu_kick.position = kick_btn.get_global_rect().get_center()
	Input.parse_input_event(emu_kick)
	await ticks(1)
	check(not kick_btn.is_pressed(), "TouchActionButton ignores DEVICE_ID_EMULATION mouse click")
	_touch(kick_btn.get_global_rect().get_center(), true)
	await ticks(1)
	check(Input.is_action_pressed(&"hf_p1_kick"), "KickBtn holds action in tutorial PLAY")
	tut.pause()
	await ticks(1)
	check(not touch_hud.visible and not Input.is_action_pressed(&"hf_p1_kick"), "FootballTutorial.pause() hides TouchHud and releases held actions")
	_touch(kick_btn.get_global_rect().get_center(), false)
	tut.resume()
	await ticks(1)
	check(touch_hud.visible, "FootballTutorial.resume() restores TouchHud")

	# Phase.DONE hides TouchHud and releases held actions cleanly.
	_touch(kick_btn.get_global_rect().get_center(), true)
	await ticks(1)
	tut.index = tut.lessons.size() - 1
	tut.next_lesson()
	await ticks(1)
	check(tut.phase == FootballTutorial.Phase.DONE and not touch_hud.visible and not Input.is_action_pressed(&"hf_p1_kick"),
			"FootballTutorial Phase.DONE hides TouchHud and releases held actions")
	_touch(kick_btn.get_global_rect().get_center(), false)

	# All football_course lessons with keyboard hints provide non-empty touch_instruction without raw S/W/I keys.
	for item: TutorialLesson in FootballTutorial.COURSE.lessons:
		if item.instruction.contains("bấm ") or item.instruction.contains("(W)"):
			check(not item.touch_instruction.is_empty(), "Course lesson %s defines touch_instruction" % item.id)
	check_eq(FootballTutorial._touch_hint("Bấm I khi bóng nằm yên trước chân"), "Chạm Siêu sút khi bóng nằm yên trước chân", "Super hint matches the button caption")
	for item: TutorialLesson in FootballTutorial.COURSE.lessons:
		var touch_hint := FootballTutorial._touch_hint(item.hint)
		check(not touch_hint.contains("bấm J") and not touch_hint.contains("Bấm I"), "Course lesson %s hint names no key on touch" % item.id)
	tut.queue_free()
	await ticks(1)



func _test_first_shot_touch() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	var tut := (load(TUTORIAL_SCENE) as PackedScene).instantiate() as FootballTutorial
	root.add_child(tut)
	tut.screen.settings = local
	tut.start_first_shot()
	await ticks(2)
	check_eq((tut.get_node("%Keys").get_child(0) as KeyCap).text, "Sút", "Thử một cú sút on touch names the button, not the key")
	check_eq((tut.get_node("%Instruction") as Label).text, tut.lesson().touch_instruction, "and so does its line")
	check((tut.screen.get_node("%TouchHud") as Control).visible, "The touch buttons show at once")
	tut.next_lesson()
	await ticks(1)
	var extra_btn := tut.get_node("%Next") as Button
	check(tut.phase == FootballTutorial.Phase.DONE and extra_btn.visible and not (tut.screen.get_node("%TouchHud") as Control).visible,
			"Thử một cú sút DONE hides TouchHud and offers Tập thêm 2 bài")
	extra_btn.pressed.emit()
	await ticks(2)
	check(tut.phase == FootballTutorial.Phase.DEMO and (tut.screen.get_node("%TouchHud/%PauseBtn") as Control).is_visible_in_tree()
			and not (tut.screen.get_node("%TouchHud/%KickBtn") as Control).is_visible_in_tree(),
			"Tập thêm 2 bài starts in DEMO with the Pause button alone")
	check_eq((tut.get_node("%Phase") as Label).text, FootballTutorial.DEMO_LABEL_TOUCH, "Tập thêm DEMO hides Enter hint on touch")
	(tut.get_node("%SkipDemo") as Button).pressed.emit()
	await ticks(2)
	check(tut.phase == FootballTutorial.Phase.PLAY and (tut.screen.get_node("%TouchHud") as Control).visible,
			"Tập thêm PLAY enables TouchHud")
	check_eq((tut.get_node("%Instruction") as Label).text, tut.lesson().touch_instruction, "Tập thêm shows touch_instruction")
	tut.queue_free()
	await ticks(1)


func _touch(at: Vector2, pressed: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = at
	Input.parse_input_event(event)


func _test_focus_loss() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	var screen := (load(VERSUS_SCENE) as PackedScene).instantiate() as FootballVersusScreen
	screen.settings = local
	root.add_child(screen)
	screen.start(&"easy", 1)
	await ticks(2)
	var kick := screen.get_node("%TouchHud").get_node("%KickBtn") as TouchActionButton
	var center := kick.get_global_rect().get_center()
	_touch(center, true)
	await ticks(1)
	check(Input.is_action_pressed(&"hf_p1_kick"), "Sút is held")
	screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await ticks(1)
	check(screen.paused and not kick.is_pressed() and not Input.is_action_pressed(&"hf_p1_kick"),
			"Leaving the tab pauses the match and lets go of the touch buttons")
	var pause_menu := screen._pause as VersusPause
	for path: String in ["%Resume", "%HowTo", "%Settings", "%Leave"]:
		var btn := pause_menu.get_node(path) as Button
		check(btn.size.y >= 44.0 and pause_menu.get_global_rect().encloses(btn.get_global_rect()),
				"Football pause %s is at least 44 px tall and on screen" % path)
	_touch(center, false)
	screen.resume()
	await ticks(2)
	check(not screen.paused and not Input.is_action_pressed(&"hf_p1_kick"), "Nothing is stuck after Tiếp tục")
	screen.queue_free()
	await ticks(1)
