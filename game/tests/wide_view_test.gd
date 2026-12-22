extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/wide_view_test.gd
## The shell in a view that is not 640x360 (PD-069): the minigames' stage and the menu screens stay a 640x360 frame
## in the middle, their dim layers and the minigame backdrop fill the whole view, the walking HUD goes to the edges,
## and what is placed by view coordinates (the menu's map, a player's card) follows.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_wide_view_settings.cfg"
const BASE := Vector2i(640, 360)
## The base view, a 19.5:9 phone, a 4:3 tablet and the widest view the shell opens (22:9).
const VIEWS: Array[Vector2i] = [Vector2i(640, 360), Vector2i(780, 360), Vector2i(640, 480), Vector2i(880, 360)]

var game: GameShell


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	for view in VIEWS:
		await _set_view(view)
		_test_stage(view)
		_test_menu_screens(view)
		_test_edges(view)
		_test_map_and_card(view)
	_test_insets_within()
	await _set_view(BASE)
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## The view the window's EXPAND aspect gives: the root viewport itself is `view` game pixels.
func _set_view(view: Vector2i) -> void:
	root.content_scale_size = view
	root.size = view
	await ticks(2)
	check_eq(Vector2i(root.get_visible_rect().size), view, "The view is %s" % view)


func _stage_rect(view: Vector2i) -> Rect2:
	return Rect2((Vector2(view) - Vector2(BASE)) * 0.5, Vector2(BASE))


func _test_stage(view: Vector2i) -> void:
	var stage := game.minigame_host
	var backdrop := game.minigame_backdrop
	check_eq(stage.get_global_rect(), _stage_rect(view), "%s: the minigames' stage is 640x360 in the middle" % view)
	check(not backdrop.visible, "%s: no backdrop while no game covers the screen" % view)
	game.minigames._set_covered(true)
	check(backdrop.visible and backdrop.get_global_rect().encloses(Rect2(Vector2.ZERO, Vector2(view))),
			"%s: a game that covers the screen shows the backdrop over the whole view" % view)
	check(backdrop.get_index() < stage.get_index() and backdrop.mouse_filter == Control.MOUSE_FILTER_STOP,
			"%s: it lies under the stage and takes the touches beside it" % view)
	game.minigames._set_covered(false)
	check(not backdrop.visible, "%s: the backdrop goes when the game closes" % view)


func _test_menu_screens(view: Vector2i) -> void:
	var whole := Rect2(Vector2.ZERO, Vector2(view))
	for screen: Control in [game.character_screen, game.room_screen, game.wardrobe_screen, game.game_menu]:
		check_eq(screen.get_global_rect(), _stage_rect(view), "%s: %s is 640x360 in the middle" % [view, screen.name])
		var overlay := screen.get_node("Overlay") as Control
		check(overlay.get_global_rect().encloses(whole), "%s: %s dims the whole view" % [view, screen.name])


func _test_edges(view: Vector2i) -> void:
	var clock := game.clock_panel
	check(is_equal_approx(clock.get_global_rect().end.x, view.x - 8.0), "%s: the clock is at the right edge" % view)
	var stick := game.touch_hud.get_node("Stick") as Control
	var buttons := game.touch_hud.get_node("RightButtons") as Control
	check(is_equal_approx(stick.get_global_rect().position.x, 14.0), "%s: the stick is at the left edge" % view)
	check(is_equal_approx(buttons.get_global_rect().end.x, view.x - 8.0), "%s: the buttons are at the right edge" % view)
	check(is_equal_approx(stick.get_global_rect().end.y, view.y - 14.0), "%s: the stick is at the bottom edge" % view)
	var settings := game.login_screen.get_node("Settings") as Control
	check(is_equal_approx(settings.get_global_rect().end.x, view.x - 10.0)
			and is_equal_approx(settings.get_global_rect().end.y, view.y - 15.0),
			"%s: the login's Cài đặt is in the bottom right corner" % view)
	check((game.login_screen.get_node("Backdrop") as Control).get_global_rect().encloses(Rect2(Vector2.ZERO, Vector2(view))),
			"%s: the login's key art fills the view" % view)


func _test_map_and_card(view: Vector2i) -> void:
	var origin := _stage_rect(view).position
	var map := game.level_host.facade().campus_map
	check_eq(map.panel, Rect2(MenuWiring.MAP_PANEL.position + origin, MenuWiring.MAP_PANEL.size),
			"%s: the menu's map is drawn where the menu is" % view)
	var card := game.mini_card
	check_eq(card._effective_safe_rect(), Rect2(Vector2.ZERO, Vector2(view)).grow(-8.0),
			"%s: a player's card may use the whole view less its margin" % view)


func _test_insets_within() -> void:
	var cutout := {"left": 40.0, "top": 0.0, "right": 20.0, "bottom": 10.0}
	var view := Vector2(780, 360)
	check_eq(MobilePlatform.insets_within(cutout, Rect2(Vector2.ZERO, view), view), cutout,
			"A frame that fills the view keeps the view's insets")
	check_eq(MobilePlatform.insets_within(cutout, Rect2(70, 0, 640, 360), view),
			{"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 10.0},
			"The stage 70 px from each side is clear of a 40 px cutout; the bottom inset stays")
	check_eq(MobilePlatform.insets_within(cutout, Rect2(30, 0, 720, 360), view),
			{"left": 10.0, "top": 0.0, "right": 0.0, "bottom": 10.0},
			"A frame 30 px in keeps the 10 px of the cutout that reach into it")
