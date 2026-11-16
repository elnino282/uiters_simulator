extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pause_flow_test.gd
## Pause on the real main scene, through real key events: wiring in HUD, Esc open/close, the world stopping behind
## the menu, a running dialogue surviving a pause, the campus map taking Esc first, and the way out to the title
## screen and back. The menu itself is covered in isolation by ui_screens_test.gd.

const GAME_SCENE := "res://scenes/main/game.tscn"
## Any NPC with a plain, choice-free dialogue (Chi, by Nhà ăn).
const GUIDE := &"npc_student_chi"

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
	await _test_overlay_keys_out_of_flow()
	await _test_to_title_and_back()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


## Loads the shell (PD-018); `main` is the campus level under its LevelHost.
func _load_main() -> void:
	var scene := (load(GAME_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	_bind(scene)


func _bind(scene: Node) -> void:
	main = scene.get_node("LevelHost/Main") as Node2D
	gameplay = scene.get_node("Gameplay") as GameplayRoot
	player = main.get_node("World/Player") as Player
	box = scene.get_node("HUD/DialogueBox") as DialogueBox
	menu = scene.get_node("HUD/PauseMenu") as PauseMenu
	campus_map = main.get_node("HUD/CampusMap") as CampusPixelMap


func _test_wiring() -> void:
	var hud := current_scene.get_node("HUD")
	check(hud is CanvasLayer, "HUD is a CanvasLayer")
	check(menu != null, "PauseMenu is in the shell HUD")
	check_eq(menu.get_index(), hud.get_child_count() - 1, "PauseMenu is the last child of HUD, so it draws on top")
	check_eq(menu.get_rect(), Rect2(0, 0, 640, 360), "PauseMenu covers the whole screen")
	check_eq(menu.process_mode, Node.PROCESS_MODE_ALWAYS, "PauseMenu runs while the tree is paused")
	check(menu.handle_navigation, "PauseMenu navigates to the title screen by itself")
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


## G0b: photo mode, the Sổ tay and the bag are out of the flow, so C and J open nothing and Esc still pauses. G5b: I
## opens the wardrobe, and Esc closes it before the pause menu sees the key.
func _test_overlay_keys_out_of_flow() -> void:
	for path in ["HUD/PhotoView", "HUD/JournalScreen", "HUD/BagScreen", "HUD/ChapterCompleteScreen"]:
		check(current_scene.get_node_or_null(path) == null and main.get_node_or_null(path) == null, "%s is not in the game" % path)
	for key: Key in [KEY_C, KEY_J]:
		await _tap_key(key)
		check(gameplay.modes.is_exploring() and player.controls_enabled, "Key %s leaves the player exploring" % OS.get_keycode_string(key))
	var wardrobe := current_scene.get_node("HUD/WardrobeScreen") as WardrobeScreen
	await _tap_key(KEY_I)
	check(wardrobe.visible and gameplay.modes.current() == ModeController.Mode.MENU, "Key I opens the wardrobe (G5b)")
	await _tap_key(KEY_ESCAPE)
	check(not wardrobe.visible and not paused and not menu.visible, "Esc closes the wardrobe without pausing")
	check(gameplay.modes.is_exploring() and player.controls_enabled, "and gives the controls back")
	await _tap_key(KEY_ESCAPE)
	check(paused and menu.visible, "Esc pauses")
	await _tap_key(KEY_ESCAPE)
	check(not paused and not menu.visible, "Esc resumes")


## There is no local save (PD-048), so leaving for the title screen starts a new game on return.
func _test_to_title_and_back() -> void:
	await _start_dialogue()
	await _tap_key(KEY_ESCAPE)
	check(paused and gameplay.dialogue.is_active(), "Paused during a dialogue before leaving")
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
	check_eq(current_scene.scene_file_path, GAME_SCENE, "Bắt đầu loads the game again")
	_bind(current_scene)
	check(not gameplay.dialogue.is_active() and not box.visible, "The new game has no open dialogue")
	check(player.controls_enabled and gameplay.detector.enabled, "The new game has free controls")
	await _tap_key(KEY_ESCAPE)
	check(paused and menu.visible, "Esc still pauses after coming back")
	await _tap_key(KEY_ESCAPE)
	check(not paused and not menu.visible, "Esc still resumes after coming back")

	check_eq(gameplay.state.step_of(&"quest_orientation_day"), 0, "The new game starts at the gate step")
	check(gameplay.state.status_of(&"quest_orientation_day") == GameState.QuestStatus.ACTIVE, "The quest is active again")


func _start_dialogue() -> void:
	var guide := _npc(GUIDE)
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
