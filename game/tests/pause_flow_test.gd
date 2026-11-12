extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pause_flow_test.gd
## Pause on the real main scene, through real key events: wiring in HUD, Esc open/close, the world stopping behind
## the menu, a running dialogue surviving a pause, the campus map taking Esc first, and the way out to the title
## screen and back. The menu itself is covered in isolation by ui_screens_test.gd.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const GUIDE := &"npc_guide_an"

var main: Node2D
var gameplay: GameplayRoot
var player: Player
var box: DialogueBox
var menu: PauseMenu
var campus_map: CampusPixelMap


func run_tests() -> void:
	await _load_main()
	_test_wiring()
	await _test_esc_toggles_pause()
	await _test_world_stops()
	await _test_dialogue_survives_pause()
	await _test_map_takes_esc_first()
	await _test_photo_and_journal_take_esc_first()
	await _test_to_title_and_back()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _load_main() -> void:
	var scene := (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	_bind(scene)


func _bind(scene: Node) -> void:
	main = scene as Node2D
	gameplay = main.get_node("Gameplay") as GameplayRoot
	player = main.get_node("World/Player") as Player
	box = main.get_node("HUD/DialogueBox") as DialogueBox
	menu = main.get_node("HUD/PauseMenu") as PauseMenu
	campus_map = main.get_node("HUD/CampusMap") as CampusPixelMap


func _test_wiring() -> void:
	var hud := main.get_node("HUD")
	check(hud is CanvasLayer, "HUD is a CanvasLayer")
	check(menu != null, "PauseMenu is in the main scene")
	check_eq(menu.get_index(), hud.get_child_count() - 1, "PauseMenu is the last child of HUD, so it draws on top")
	check_eq(menu.get_rect(), Rect2(0, 0, 640, 360), "PauseMenu covers the whole screen")
	check_eq(menu.process_mode, Node.PROCESS_MODE_ALWAYS, "PauseMenu runs while the tree is paused")
	check(menu.handle_navigation, "PauseMenu navigates by itself until the PD-018 shell exists")
	check(not menu.visible and not menu.is_open(), "PauseMenu starts closed")
	check(not paused, "The game starts running")


func _test_esc_toggles_pause() -> void:
	await _tap_key(KEY_ESCAPE)
	check(menu.visible and menu.is_open(), "Esc opens the menu")
	check(paused, "Esc pauses the tree")
	check((menu.get_node("%Resume") as Button).has_focus(), "Tiếp tục takes focus")
	await _tap_key(KEY_ESCAPE)
	check(not menu.visible and not menu.is_open(), "Esc closes the menu")
	check(not paused, "Closing resumes the tree")
	check_eq(root.gui_get_focus_owner(), null, "No hidden button keeps focus after closing")
	await _tap_key(KEY_ESCAPE)
	await _tap_key(KEY_ENTER)
	check(not menu.visible and not paused, "Enter on Tiếp tục closes the menu")


func _test_world_stops() -> void:
	var start := player.global_position
	Input.action_press(&"move_down")
	await ticks(10)
	check(player.global_position != start, "The player walks before the pause")
	await _tap_key(KEY_ESCAPE)
	var frozen := player.global_position
	await ticks(10)
	check_eq(player.global_position, frozen, "The player stops while paused, even with the key held")
	await _tap_key(KEY_ESCAPE)
	await ticks(10)
	check(player.global_position != frozen, "The held key moves the player again after resuming")
	Input.action_release(&"move_down")
	await ticks(1)


func _test_dialogue_survives_pause() -> void:
	await _start_dialogue()
	var text := box.get_node("%Text") as Label
	var runner := gameplay.dialogue
	var first_line := text.text
	check(box.is_typing(), "The line is still typing when the pause opens")

	await _tap_key(KEY_ESCAPE)
	check(paused and menu.visible, "Esc pauses during a dialogue")
	check(box.visible and runner.is_active(), "The dialogue stays open behind the menu")
	var shown := text.visible_characters
	await ticks(10)
	check_eq(text.visible_characters, shown, "Typing stops while paused")
	await _tap_key(KEY_E)
	check(box.is_typing() and text.visible_characters == shown, "E does not touch the dialogue while paused")

	await _tap_key(KEY_ESCAPE)
	check(not paused and box.visible and runner.is_active(), "Resuming returns to the same dialogue")
	check(not player.controls_enabled and not gameplay.detector.enabled, "The player stays frozen by the dialogue")
	await ticks(5)
	check(text.visible_characters > shown or not box.is_typing(), "Typing continues after resuming")

	await _finish_page()
	check_eq(text.text, first_line, "Finishing the page stays on the same line")
	await _tap_key(KEY_ESCAPE)
	await _tap_key(KEY_SPACE)
	check(not paused and not menu.visible, "Space on Tiếp tục closes the menu")
	check_eq(text.text, first_line, "The key that closes the menu does not advance the dialogue")
	check(not box.is_typing() and runner.is_active(), "The finished page is still waiting after resuming")

	while runner.is_active():
		await _finish_page()
		await _tap_key(KEY_E)
	check(not box.visible, "The dialogue closes normally after a pause")
	check(player.controls_enabled and gameplay.detector.enabled, "The player is released after the dialogue")


func _test_map_takes_esc_first() -> void:
	# The map is locked until An hands over the student card (PR 1.3); unlock it the way the quest reward does.
	await _tap_key(KEY_M)
	check(not campus_map.visible, "M does not open the locked map at the start")
	gameplay.state.set_flag(&"map_unlocked")
	gameplay.guidance.refresh()
	await _tap_key(KEY_M)
	check(campus_map.visible, "M opens the campus map")
	await _tap_key(KEY_ESCAPE)
	check(not campus_map.visible, "Esc closes the open map")
	check(not paused and not menu.visible, "That Esc does not pause the game")
	if paused:
		menu.close()
	await _tap_key(KEY_ESCAPE)
	check(paused and menu.visible, "The next Esc pauses")
	await _tap_key(KEY_M)
	check(not campus_map.visible, "M does nothing while paused")
	await _tap_key(KEY_ESCAPE)
	check(not paused and not menu.visible and not campus_map.visible, "Esc resumes with the map still closed")


## Photo mode and the Sổ tay close on Esc before the pause menu sees it (PR 1.4).
func _test_photo_and_journal_take_esc_first() -> void:
	var photo := current_scene.get_node("HUD/PhotoView") as PhotoView
	var journal := current_scene.get_node("HUD/JournalScreen") as JournalScreen
	var bag := current_scene.get_node("HUD/BagScreen") as BagScreen
	for step: Array in [[KEY_C, photo, "photo mode"], [KEY_J, journal, "the Sổ tay"], [KEY_I, bag, "the bag"]]:
		var view := step[1] as Control
		await _tap_key(step[0])
		check(view.visible, "The key opens %s" % step[2])
		await _tap_key(KEY_ESCAPE)
		check(not view.visible, "Esc closes %s" % step[2])
		check(not paused and not menu.visible, "That Esc does not pause the game (%s)" % step[2])
		if paused:
			menu.close()
		check(gameplay.modes.is_exploring(), "Closing %s returns to EXPLORE" % step[2])
	await _tap_key(KEY_ESCAPE)
	check(paused and menu.visible, "The next Esc pauses")
	await _tap_key(KEY_C)
	await _tap_key(KEY_J)
	await _tap_key(KEY_I)
	check(not photo.visible and not journal.visible and not bag.visible, "C, J and I do nothing while paused")
	await _tap_key(KEY_ESCAPE)
	check(not paused and not menu.visible, "Esc resumes")


## No save exists yet, so leaving for the title screen starts a new game on return.
func _test_to_title_and_back() -> void:
	await _start_dialogue()
	await _tap_key(KEY_ESCAPE)
	check(paused and gameplay.dialogue.is_active(), "Paused during a dialogue before leaving")
	await _tap_key(KEY_DOWN)
	await _tap_key(KEY_DOWN)
	check((menu.get_node("%ToTitle") as Button).has_focus(), "Down moves focus to Về màn hình chính")
	await _tap_key(KEY_ENTER)
	await ticks(3)
	check(current_scene is TitleScreen, "Về màn hình chính opens the title screen")
	check(not paused, "The title screen is not paused")
	check(not is_instance_valid(main), "The campus is freed")
	if not current_scene is TitleScreen:
		return

	await _tap_key(KEY_ENTER)
	await ticks(3)
	check_eq(current_scene.scene_file_path, MAIN_SCENE, "Bắt đầu loads the campus again")
	_bind(current_scene)
	check(not gameplay.dialogue.is_active() and not box.visible, "The new game has no open dialogue")
	check(player.controls_enabled and gameplay.detector.enabled, "The new game has free controls")
	await _tap_key(KEY_ESCAPE)
	check(paused and menu.visible, "Esc still pauses after coming back")
	await _tap_key(KEY_ESCAPE)
	check(not paused and not menu.visible, "Esc still resumes after coming back")

	# VS6: the game started from the title saves (to the suites' test slot); leaving and Tiếp tục resume it.
	check(gameplay.save_wiring.is_enabled() and gameplay.save_path == SaveService.default_path(), "A game started from the title saves to the slot")
	gameplay.quest_tracker.record_event(QuestTracker.TALKED_TO, &"npc_gate_guard")
	var spot := Vector2(-4, -120)
	player.global_position = spot
	await ticks(2)
	await _tap_key(KEY_ESCAPE)
	await _tap_key(KEY_DOWN)
	await _tap_key(KEY_DOWN)
	await _tap_key(KEY_ENTER)
	await ticks(3)
	check(current_scene is TitleScreen, "Leaving saves and returns to the title in one press")
	if not current_scene is TitleScreen:
		return
	var resume := current_scene.get_node("%Continue") as UiMenuButton
	check(not resume.disabled and resume.has_focus(), "The title offers Tiếp tục")
	await _tap_key(KEY_ENTER)
	await ticks(4)
	check_eq(current_scene.scene_file_path, MAIN_SCENE, "Tiếp tục loads the campus")
	_bind(current_scene)
	check(gameplay.resume_from_save, "The game resumes from the save")
	check_eq(gameplay.state.step_of(&"quest_orientation_day"), 1, "The quest step is back")
	check(player.global_position.is_equal_approx(spot), "The player is where they left (%s)" % player.global_position)


func _start_dialogue() -> void:
	var guide := _npc(GUIDE)
	# In front of the card desk: An stands 22 px behind the table front (Chapter 1, PD-036).
	player.global_position = guide.global_position + Vector2(0, 30)
	await ticks(4)
	await _tap_key(KEY_E)
	check(box.visible and gameplay.dialogue.is_active(), "E starts a dialogue")


func _npc(id: StringName) -> NPC:
	for npc in main.get_node("World/NPCs").get_children():
		if npc is NPC and (npc as NPC).npc_id() == id:
			return npc
	return null


func _wait_unlocked() -> void:
	while box.is_input_locked():
		await ticks(1)


func _finish_page() -> void:
	await _wait_unlocked()
	if box.is_typing():
		await _tap_key(KEY_E)
	await _wait_unlocked()


## Presses and releases a key through the real input pipeline. Physical keycodes match the project's InputMap
## entries; keycodes match the engine's built-in ui_* entries.
func _tap_key(keycode: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = keycode
	press.physical_keycode = keycode
	press.pressed = true
	Input.parse_input_event(press)
	await ticks(1)
	var release := InputEventKey.new()
	release.keycode = keycode
	release.physical_keycode = keycode
	release.pressed = false
	Input.parse_input_event(release)
	await ticks(1)
