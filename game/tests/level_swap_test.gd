extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/level_swap_test.gd
## PD-018 / PD-049 (G5): going through a door swaps levels under the shell. Into Tòa A: the same GameState, the player
## on the door's spawn, the interior's camera current, Gameplay and Net bound to the interior (Net keeps the campus
## lobby and is away), the campus cached in the tree but hidden and not processing (its NetLobby still processes),
## and M opens the campus map the cached campus lends. Back out: the interior is freed, the campus shows and runs again with the player at
## the Tòa A door, and no connection is doubled by binding the campus twice. GF-04: on each arrival the camera is on the
## player before any physics tick (in by the back door, out by the front one).
## PERF-02: a full-screen minigame (basketball) hides and stops the level under it, its NetLobby and the NetClient still
## processing, and closing it shows and runs the level again; the piano leaves the level on show.
## PERF-06: the login screen covers the level the same way, and with a minigame over it too the level shows again only
## when neither covers it. Showing it again redraws none of its scenery, and no name tag shows while it is covered.

const GAME_SCENE := "res://scenes/main/game.tscn"
const INTERIOR := "res://scenes/levels/toa_a/toa_a_f1.tscn"

var game: GameShell
var gameplay: GameplayRoot
var host: LevelHost


func run_tests() -> void:
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	host = game.level_host
	_test_definitions()
	await _test_minigame_cover()
	await _test_login_cover()
	await _test_round_trip()
	await _test_camera_on_arrival()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)


func _test_definitions() -> void:
	check(host.find_level(&"level_campus") != null and host.find_level(&"level_campus").keep_loaded, "The campus is a level that stays loaded")
	var toa_a := host.find_level(&"level_toa_a")
	check(toa_a != null and toa_a.scene.resource_path == INTERIOR and not toa_a.keep_loaded, "Tòa A is an interior that is freed when left")
	var interior := toa_a.scene.instantiate()
	var facade := interior.get_node("LevelFacade") as LevelFacade
	check(facade.level_id == &"level_toa_a" and facade.net_lobby == null and facade.campus_map == null, "The interior has no lobby and no map")
	check(facade.spawn_point(&"entrance") != null and facade.exit_to(&"level_campus") != null, "It has an entrance spawn and a way out")
	interior.free()


## A stopped level is off the screen without being hidden (LevelHost._stop): its root is in no visibility layer.
func _on_screen(level: Node) -> bool:
	return (level as CanvasItem).visible and (level as CanvasItem).visibility_layer != 0


func _test_minigame_cover() -> void:
	var campus := host.current
	var layer := campus.get_node("HUD") as CanvasLayer
	var lobby := host.facade().net_lobby
	check(game.minigames.open(&"basketball", &"court_test"), "The basketball court menu opens")
	await ticks(2)
	check(game.minigames.covers_screen(), "It covers the whole screen")
	check(not _on_screen(campus) and not campus.can_process(), "The campus under it is hidden and not processing")
	check(not layer.visible, "with its canvas layers hidden")
	check(lobby.can_process() and game.net.can_process() and game.net.is_processing(), "Its NetLobby and the NetClient still process")
	check(host.current == campus and host.cached == null, "The campus stays the current level")
	var facade := host.facade()
	var tag := facade.player.overhead()
	check(not tag.is_visible_in_tree() and not facade.npcs.is_visible_in_tree() and not lobby.is_visible_in_tree(), "No name tag is left over the minigame")
	var redrawn := [0]
	var scenery := campus.get_node("CampusGroundV02").find_children("*", "Polygon2D", true, false)
	for polygon: Polygon2D in scenery:
		polygon.draw.connect(func() -> void: redrawn[0] += 1)
	game.minigames.basketball.close()
	await ticks(2)
	check(_on_screen(campus) and campus.can_process() and layer.visible, "Closing it shows and runs the campus again")
	check(tag.is_visible_in_tree() and facade.npcs.is_visible_in_tree() and lobby.is_visible_in_tree(), "with everyone's name tag")
	check(scenery.size() > 0 and redrawn[0] == 0, "and redraws none of its ground (%d of %d polygons)" % [redrawn[0], scenery.size()])
	check(game.gameplay.modes.is_exploring(), "and gives the controls back")
	if game.minigames.open(&"piano", &"piano_test"):
		await ticks(2)
		check(not game.minigames.covers_screen() and _on_screen(campus) and campus.can_process(), "The piano leaves the campus on show")
		game.minigames.piano.close()
		await ticks(2)
	else:
		check(false, "The piano opens")



func _test_login_cover() -> void:
	var campus := host.current as CanvasItem
	check(not game.login_screen.visible and not host.is_covered(), "Nothing covers the campus at first")
	game.login_screen.show()
	await ticks(1)
	check(host.is_covered() and not _on_screen(campus) and not campus.can_process(), "The login screen covers the campus (PERF-06)")
	host.cover(true)
	game.login_screen.hide()
	await ticks(1)
	check(host.is_covered() and not _on_screen(campus), "A minigame still over it keeps it covered when the login screen closes")
	host.cover(false)
	check(not host.is_covered() and _on_screen(campus) and campus.can_process(), "and it shows and runs again once neither covers it")

func _connections(sig: Signal) -> int:
	return sig.get_connections().size()


func _test_round_trip() -> void:
	var campus := host.current
	var campus_facade := host.facade()
	var lobby := campus_facade.net_lobby
	var state := gameplay.state
	var tracker_listeners := _connections(gameplay.quest_tracker.quest_updated)
	var detector_listeners := _connections(campus_facade.detector.interaction_requested)
	var focus_listeners := _connections(campus_facade.detector.focus_changed)
	var map_listeners := _connections(campus_facade.campus_map.visibility_changed)
	var door_listeners := _connections(campus_facade.exits[0].exit_requested)
	var loads := record(host.level_loaded)

	var facade := host.enter(&"level_toa_a", &"entrance")
	await ticks(3)
	check(facade != null and facade.level_id == &"level_toa_a" and host.current != campus, "The door enters Tòa A")
	check_eq(loads.size(), 1, "level_loaded fires once")
	check(gameplay.state == state, "The GameState survives")
	check(gameplay.player == facade.player and gameplay.detector == facade.detector and gameplay.locations == facade.locations, "Gameplay is bound to the interior")
	check_eq(facade.player.global_position, facade.spawn_point(&"entrance").global_position, "The player stands on the entrance spawn")
	check(facade.camera.is_current(), "The interior's camera is current")
	check(campus.is_inside_tree() and host.cached == campus, "The campus stays cached in the tree")
	check(not _on_screen(campus) and not campus.can_process(), "hidden and not processing")
	check(not (campus.get_node("HUD") as CanvasLayer).visible, "with its canvas layers hidden")
	check(lobby.can_process(), "Its NetLobby still processes (PD-049)")
	check(game.net.player == facade.player and game.net.lobby == lobby and game.net.away, "Net keeps the campus lobby and is away")
	# Indoors the cached campus lends its map (owner, 2026-12-08): M opens it, the pin where the player left the campus.
	var away := campus_facade.campus_map
	check(gameplay.campus_map == null and gameplay.overlay_map == away and host.away_map() == away, "The interior has no map of its own; M opens the campus's")
	check((game.key_hints.get_node("Row/MapKey") as CanvasItem).visible, "so the M hint stays at the bottom")
	away.set_locked(false)  # a new game keeps the map locked until the student card (GuidanceWiring)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_M
	press.pressed = true
	Input.parse_input_event(press)
	await ticks(1)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await ticks(1)
	check(away.is_visible_in_tree() and (campus.get_node("HUD") as CanvasLayer).visible, "M opens the campus map indoors, on its own layer")
	check(not _on_screen(campus) and not campus.can_process(), "while the campus itself stays parked")
	check_eq(gameplay.modes.current(), ModeController.Mode.MAP, "The map holds the MAP mode")
	check_eq(away.player_marker_position(), away._to_map(campus_facade.player.global_position).round(), "The pin is where the player left the campus")
	check(game.menu.menu.over_map, "with the menu's tab bar over it")
	Input.parse_input_event(press)
	await ticks(1)
	Input.parse_input_event(release)
	await ticks(1)
	check(not away.visible and not (campus.get_node("HUD") as CanvasLayer).visible and gameplay.modes.is_exploring(), "M again closes it and hides the layer")
	check(game.menu.open(GameMenu.Tab.MAP) and away.visible, "The Bản đồ tab opens it too")
	game.menu.close()
	await ticks(1)
	check(not away.visible and gameplay.modes.is_exploring(), "and closes with the menu")
	check(not PhysicsServer2D.body_get_space(campus_facade.player.get_rid()).is_valid(), "The cached campus player has left physics")
	check(PhysicsServer2D.body_get_space(facade.player.get_rid()).is_valid(), "and the interior player is in it")

	var interior := host.current
	var back := host.enter(&"level_campus", &"toa_a_door")
	await ticks(3)
	check(back == campus_facade and host.current == campus and host.cached == null, "The way out returns to the cached campus")
	check(not is_instance_valid(interior) or interior.is_queued_for_deletion(), "The interior is freed")
	check(_on_screen(campus) and campus.can_process(), "The campus shows and runs again")
	check((campus.get_node("HUD") as CanvasLayer).visible, "with its canvas layers")
	check_eq(campus_facade.player.global_position, campus_facade.spawn_point(&"toa_a_door").global_position, "The player stands at the Tòa A door")
	check(campus_facade.camera.is_current(), "The campus camera is current again")
	check(PhysicsServer2D.body_get_space(campus_facade.player.get_rid()).is_valid(), "The campus player is back in physics")
	check(gameplay.player == campus_facade.player and gameplay.campus_map == campus_facade.campus_map, "Gameplay is bound to the campus again")
	check(not game.net.away and game.net.lobby == lobby, "Net is back in the room")
	check((game.key_hints.get_node("Row/MapKey") as CanvasItem).visible, "The M hint is back")
	check_eq(_connections(gameplay.quest_tracker.quest_updated), tracker_listeners, "No guidance wiring is left over")
	check_eq(_connections(campus_facade.detector.interaction_requested), detector_listeners, "The detector is connected once")
	check_eq(_connections(campus_facade.detector.focus_changed), focus_listeners, "Its focus is connected once")
	check_eq(_connections(campus_facade.campus_map.visibility_changed), map_listeners, "The map overlay is connected once")
	check_eq(_connections(campus_facade.exits[0].exit_requested), door_listeners, "The door is connected once")
	check_eq(host.get_child_count(), 1, "Only the campus is left under LevelHost")


## The arrival's camera, read right after enter() without waiting for a tick: on the player (whole pixels), current, and
## the viewport already scrolled to it.
func _check_camera_on(facade: LevelFacade, where: String) -> void:
	var camera := facade.camera
	check(camera.global_position.distance_to(facade.player.global_position) <= 1.0, "%s: the camera is on the player at once" % where)
	var view := camera.get_viewport()
	var center := view.canvas_transform.affine_inverse() * (view.get_visible_rect().size / 2.0)
	check(center.distance_to(camera.get_screen_center_position()) <= 1.0, "%s: and the view shows it (%s)" % [where, center])


func _test_camera_on_arrival() -> void:
	# The player walks to the back of Tòa A first, so the campus camera is far from the front door when they come out.
	host.facade().place_player(&"toa_a_back_door")
	await ticks(2)
	var inside := host.enter(&"level_toa_a", &"back_door")
	_check_camera_on(inside, "Into Tòa A by the back door")
	await ticks(2)
	var campus := host.enter(&"level_campus", &"toa_a_door")
	_check_camera_on(campus, "Out to the campus by the front door")
	await ticks(2)
