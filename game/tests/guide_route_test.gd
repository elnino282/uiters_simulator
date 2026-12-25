extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/guide_route_test.gd
## MAP-01: the first quest's arrow leads a new player from the gate A guard to the Tòa A door. After the gate check
## a bot holds only the move keys the guidance shows (the edge arrow's 8 directions, or towards the "!"), as a player
## would, and must get the door's "Vào tòa A" prompt within 25 s without standing stuck for more than 1 s, from the
## middle and from either side of the guard's check. The waypoints are hand-placed in main.tscn
## (World/GuideRoutes/ToaADoor, LevelExit.guide_route). On that way, and on every other one through the gate, the player
## visits Cổng A where the server counts it (ServerProgress.SPOTS).

const QUEST_ID := &"quest_orientation_day"
const TEST_SETTINGS := "user://test_guide_route_settings.cfg"
const FPS := 60
const LIMIT_SECONDS := 25.0
const STUCK_SECONDS := 1.0
const STUCK_DISTANCE := 8.0
## Where a player can stand to talk to the guard, from the gate check (its reach is 24 px; the guard stands right).
const STANDS: Array[Vector2] = [Vector2(0, 14), Vector2(-24, 14), Vector2(18, 24)]
const GATE_PLACE := &"loc_gate_a_arrival"
## Ways through the open gate: where the player starts and the keys held, the outermost ones along its pillars.
const WAYS: Array[Array] = [[Vector2(-68, 40), Vector2i(0, -1)], [Vector2(-36, 40), Vector2i(0, -1)], [Vector2(4, 40), Vector2i(0, -1)],
		[Vector2(36, 40), Vector2i(0, -1)], [Vector2(60, 40), Vector2i(0, -1)], [Vector2(-30, 20), Vector2i(-1, -1)],
		[Vector2(30, 20), Vector2i(1, -1)]]

var game: GameShell
var gameplay: GameplayRoot
var box: DialogueBox
var prompt: InteractionPrompt
var _gate_visit: Callable


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	box = game.get_node("HUD/DialogueBox") as DialogueBox
	prompt = game.get_node("HUD/InteractionPrompt") as InteractionPrompt
	await _test_route_wiring()
	for stand in STANDS:
		await _test_bot_follows_arrow(stand)
	await _test_ways_through_the_gate()
	await _test_approach_from_the_side()
	_release_keys()
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _talk_through() -> void:
	await tap_action(&"interact")
	var guard := 0
	while box.visible and guard < 40:
		guard += 1
		while box.is_input_locked():
			await ticks(1)
		await tap_action(&"interact")
		await ticks(2)


## The real gate check of a new account (the admission letter, no card), standing at the guard.
func _test_route_wiring() -> void:
	var campus := game.level_host.facade()
	var door := campus.exit_to(&"level_toa_a")
	var pointer := gameplay.objective_pointer
	check(door != null and door.guide_route != null and door.guide_route.get_child_count() >= 3, "The Tòa A door has a guide route")
	check(pointer.route.is_empty(), "Step 0 (the guard) has no route")
	gameplay.player.global_position = campus.gate.global_position + STANDS[0]
	await ticks(6)
	check(prompt.visible and prompt.text.contains(campus.gate.prompt), "The bot stands at the guard")
	await _talk_through()
	check_eq(gameplay.state.step_of(QUEST_ID), 1, "The gate check moves on to the card step")
	# The first pass's scene (PX-44) holds the player and the arrow; the way starts after it.
	check(game.gate_opening.is_playing(), "The gate's scene plays first")
	game.gate_opening.stop()
	check(gameplay.modes.is_exploring(), "Then the player can walk")
	check(pointer.target == door, "The guidance points at the Tòa A door")
	var waypoints: Array[Node2D] = []
	for child in door.guide_route.get_children():
		waypoints.append(child as Node2D)
	check(pointer.route == waypoints, "with the door's waypoints in order")
	check(pointer.follower == gameplay.player and pointer.passed == 0, "followed by the player, none passed yet")
	check(pointer.aim() != door, "The arrow points at a waypoint first")
	gameplay.guidance.set_meet_target(campus.play_spots[2])
	check(pointer.route.is_empty(), "A meeting has no route")
	gameplay.guidance.set_meet_target(null)
	check_eq(pointer.route.size(), door.guide_route.get_child_count(), "The quest's route comes back")


## From `stand` beside the gate check, with no waypoint passed.
func _test_bot_follows_arrow(stand: Vector2) -> void:
	var player := gameplay.player
	var pointer := gameplay.objective_pointer
	player.global_position = game.level_host.facade().gate.global_position + stand
	pointer.set_route([] as Array[Node2D])
	gameplay.guidance.refresh()
	await ticks(2)
	check_eq(pointer.passed, 0, "From %s: no waypoint passed yet" % stand)
	var visits := _record_gate_visits()
	# Stuck: less than STUCK_DISTANCE covered over the last STUCK_SECONDS (sliding into a corner jitters a little).
	var window := int(STUCK_SECONDS * FPS)
	var trail: Array[Vector2] = []
	var stuck_at := Vector2.INF
	var reached_at := -1
	for frame in int(LIMIT_SECONDS * FPS):
		await physics_frame
		await process_frame
		if prompt.visible and prompt.text.contains("Vào tòa A"):
			reached_at = frame
			break
		_hold(_shown_direction(pointer))
		trail.append(player.global_position)
		if trail.size() > window and stuck_at == Vector2.INF \
				and trail[-1].distance_to(trail[-1 - window]) < STUCK_DISTANCE:
			stuck_at = trail[-1].round()
	_release_keys()
	check(reached_at >= 0, "From %s, following the arrow reaches the 'Vào tòa A' prompt within %d s (%.1f s, at %s)"
			% [stand, LIMIT_SECONDS, reached_at / float(FPS), player.global_position.round()])
	check(stuck_at == Vector2.INF, "From %s: never stuck for more than %.0f s (stuck at %s)" % [stand, STUCK_SECONDS, stuck_at])
	check_eq(pointer.passed, pointer.route.size(), "From %s: every waypoint was passed on the way" % stand)
	_check_gate_visit(visits, "From %s, the arrow's way" % stand)


func _test_ways_through_the_gate() -> void:
	var player := gameplay.player
	for way in WAYS:
		player.global_position = way[0]
		await ticks(3)
		var visits := _record_gate_visits()
		_hold(way[1])
		for frame in 2 * FPS:
			await ticks(1)
			if player.global_position.y < -120.0:
				break
		_release_keys()
		check(player.global_position.y < -100.0, "From %s the player gets through the gate (at %s)" % [way[0], player.global_position.round()])
		_check_gate_visit(visits, "From %s, heading %s" % way)


## Where the player stands each time Cổng A is visited, from now on.
func _record_gate_visits() -> Array[Vector2]:
	var at: Array[Vector2] = []
	var locations := game.level_host.facade().locations
	if _gate_visit.is_valid():
		locations.location_entered.disconnect(_gate_visit)
	_gate_visit = func(id: StringName) -> void:
		if id == GATE_PLACE:
			at.append(gameplay.player.global_position)
	locations.location_entered.connect(_gate_visit)
	return at


func _check_gate_visit(visits: Array[Vector2], way: String) -> void:
	check(visits.size() == 1 and visits[0].distance_to(ServerProgress.SPOTS[GATE_PLACE][1]) <= ServerProgress.REACH,
			"%s: Cổng A is visited once, within the server's reach (%s)" % [way, visits])


func _test_approach_from_the_side() -> void:
	var pointer := gameplay.objective_pointer
	var door := game.level_host.facade().exit_to(&"level_toa_a")
	for side: float in [-1.0, 1.0]:
		pointer.set_route([] as Array[Node2D])
		gameplay.player.global_position = door.global_position + Vector2(90 * side, 270)
		gameplay.guidance.refresh()
		check(pointer.aim() == pointer.route.back(), "A wide approach past the plaza points up to the steps")
		for offset: Vector2 in [Vector2(85, 20), Vector2(54, 50), Vector2(110, 42)]:
			pointer.set_route([] as Array[Node2D])
			gameplay.player.global_position = door.global_position + Vector2(side * offset.x, offset.y)
			gameplay.guidance.refresh()
			check(pointer.aim() == door, "Past the steps at %s the arrow never points back down" % gameplay.player.global_position)
		gameplay.player.global_position = door.global_position + Vector2(55.0 * side, 85.0)
		pointer.set_route([] as Array[Node2D])
		gameplay.guidance.refresh()
		check(pointer.aim() == pointer.route.back(), "Below the steps, the far approach still uses the waypoint")
		gameplay.player.global_position = door.global_position + Vector2(55.0 * side, 16.0)
		await ticks(3)
		check(pointer.aim() == door and pointer.passed == pointer.route.size(), "A side approach near the door skips the waypoint behind the player")
		gameplay.player.global_position += Vector2(0, 30)
		await ticks(2)
		check(pointer.aim() == door, "A step back does not turn guidance towards the stairs again")
		for frame in 180:
			if gameplay.detector.focus == door:
				break
			_hold(_shown_direction(pointer))
			await ticks(1)
		_release_keys()
		check(gameplay.detector.focus == door, "The final guidance reaches the Tòa A entrance prompt from either side")


## The way the guidance shows on screen, in the 8 directions a keyboard can hold: the edge arrow, or from the screen
## centre (the camera follows the player) towards the "!".
func _shown_direction(pointer: ObjectivePointer) -> Vector2i:
	match pointer.shown:
		ObjectivePointer.Shown.ARROW:
			return pointer.arrow_direction
		ObjectivePointer.Shown.MARK:
			var octant := wrapi(roundi((pointer.mark_position - pointer.size / 2.0).angle() / (PI / 4.0)), 0, 8)
			return Vector2i(roundi(cos(octant * PI / 4.0)), roundi(sin(octant * PI / 4.0)))
	return Vector2i.ZERO


func _hold(direction: Vector2i) -> void:
	_release_keys()
	if direction.x < 0:
		Input.action_press(&"move_left")
	elif direction.x > 0:
		Input.action_press(&"move_right")
	if direction.y < 0:
		Input.action_press(&"move_up")
	elif direction.y > 0:
		Input.action_press(&"move_down")


func _release_keys() -> void:
	for action: StringName in Player.MOVE_ACTIONS:
		Input.action_release(action)
