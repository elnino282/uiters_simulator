extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/readable_sign_test.gd
## The gate A stone sign on the real main scene, through real key events: E opens the close-up, the player is
## held while it shows, E and Esc close it, and Esc does not reach the pause menu. Also the v04 art at 1x.

const GAME_SCENE := "res://scenes/main/game.tscn"
const CLOSEUP := "res://assets/campus/uit_gate/uit_gate_stone_sign_closeup_v04.png"

var main: Node2D
var gameplay: GameplayRoot
var player: Player
var reader: ReadableSign
var view: SignView
var prompt: InteractionPrompt
var menu: PauseMenu


func run_tests() -> void:
	var scene := (load(GAME_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	main = scene.get_node("LevelHost/Main") as Node2D
	gameplay = scene.get_node("Gameplay") as GameplayRoot
	player = main.get_node("World/Player") as Player
	reader = main.get_node("World/GateA/StoneSignReader") as ReadableSign
	view = scene.get_node("HUD/SignView") as SignView
	prompt = scene.get_node("HUD/InteractionPrompt") as InteractionPrompt
	menu = scene.get_node("HUD/PauseMenu") as PauseMenu
	_test_wiring()
	_test_art_scale()
	_test_placeholders_hidden()
	await _test_reachable_on_foot()
	await _test_e_opens_and_closes()
	await _test_esc_closes_without_pausing()
	await _test_empty_sign_shows_nothing()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _test_wiring() -> void:
	check_eq(gameplay.sign_view, view, "GameplayRoot resolves the sign view")
	check_eq(reader.subject_id, &"sign_gate_a", "Sign subject id")
	check(not reader.prompt.is_empty(), "Sign has a prompt")
	check_eq(reader.closeup.resource_path, CLOSEUP, "Sign shows the v04 close-up")
	check_eq(reader.collision_layer, Interactable.INTERACTION_LAYER, "Sign is on the interaction layer")
	check(not view.visible, "Sign view starts closed")
	check(view.get_index() < menu.get_index(), "Pause menu still draws above the sign view")
	check_eq(view.get_rect(), Rect2(0, 0, 640, 360), "Sign view covers the whole screen")
	var image := view.get_node("%Image") as TextureRect
	check_eq(image.size, Vector2(384, 148), "Close-up is drawn at 1x")


func _test_art_scale() -> void:
	var art := "World/GateAArtSet/"
	for path in ["GuardBooth/Sprite2D", "Dressing/StoneSign/Sprite2D", "Gate/LeftPillar/Sprite2D", "Gate/LeftGateLeaf/Sprite2D"]:
		var sprite := main.get_node(art + path) as Sprite2D
		check_eq(sprite.scale, Vector2.ONE, "%s is drawn at 1x" % path)
		check(sprite.texture.resource_path.ends_with("_v04.png"), "%s uses v04 art" % path)
		check_eq(sprite.offset, sprite.offset.round(), "%s has an integer offset" % path)


func _test_placeholders_hidden() -> void:
	for path in ["Phase02/GroundLayer/court_or_plaza_7e32a67b", "Phase02/Gate/gate_structure_9b643db3", "Phase02/Gate/gate_structure_ba398992"]:
		var node := main.get_node_or_null(path) as CanvasItem
		check(node != null and not node.visible, "%s stays hidden" % path)


func _test_reachable_on_foot() -> void:
	player.global_position = Vector2(60, 14)
	await ticks(2)
	Input.action_press(&"move_right")
	for i in 240:
		await ticks(1)
		if gameplay.detector.focus == reader:
			break
	Input.action_release(&"move_right")
	await ticks(1)
	check_eq(gameplay.detector.focus, reader, "Walking along the street reaches the sign (x %.0f)" % player.global_position.x)


func _test_e_opens_and_closes() -> void:
	await _stand_at_sign()
	check_eq(gameplay.detector.focus, reader, "The detector focuses the sign")
	check(prompt.visible and prompt.text.contains(reader.prompt), "Prompt offers to read the sign")

	await _tap_key(KEY_E)
	check(view.visible, "E opens the close-up, and the same press does not close it")
	check_eq((view.get_node("%Image") as TextureRect).texture, reader.closeup, "The view shows the sign's close-up")
	check(not player.controls_enabled and not gameplay.detector.enabled, "The player is held while reading")
	check(not gameplay.dialogue.is_active(), "Reading is not a conversation")

	var start := player.global_position
	Input.action_press(&"move_down")
	await ticks(10)
	Input.action_release(&"move_down")
	check_eq(player.global_position, start, "The player stays put while reading")
	check(not prompt.visible, "The prompt hides while reading")

	await _tap_key(KEY_E)
	check(not view.visible, "E closes the close-up")
	check(player.controls_enabled and gameplay.detector.enabled, "Closing gives control back")
	check(not view.visible, "The closing press does not reopen the view")


func _test_esc_closes_without_pausing() -> void:
	await _tap_key(KEY_E)
	check(view.visible, "E opens the close-up again")
	await _tap_key(KEY_ESCAPE)
	check(not view.visible, "Esc closes the close-up")
	check(not menu.is_open() and not paused, "That Esc does not open the pause menu")
	# Since G10 (PD-057) Esc opens the five-tab menu on its first tab and nothing pauses the online game.
	var wardrobe := current_scene.get_node("HUD/WardrobeScreen") as WardrobeScreen
	await _tap_key(KEY_ESCAPE)
	check(wardrobe.visible and not menu.is_open() and not paused, "The next Esc opens the menu as usual, without pausing")
	await _tap_key(KEY_ESCAPE)
	check(not wardrobe.visible and not paused, "Esc closes it")


func _test_empty_sign_shows_nothing() -> void:
	var opened := record(view.opened)
	view.show_sign(null)
	check(not view.visible and opened.is_empty(), "A sign without a close-up shows nothing")
	check(player.controls_enabled, "A sign without a close-up does not hold the player")


func _stand_at_sign() -> void:
	player.global_position = reader.global_position + Vector2(0, 6)
	await ticks(3)


func _tap_key(key: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = key
	press.physical_keycode = key
	press.pressed = true
	Input.parse_input_event(press)
	await ticks(2)
	var release := InputEventKey.new()
	release.keycode = key
	release.physical_keycode = key
	release.pressed = false
	Input.parse_input_event(release)
	await ticks(2)
