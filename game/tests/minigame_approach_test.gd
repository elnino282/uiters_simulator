extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/minigame_approach_test.gd

const SETTINGS := "user://test_minigame_approach.cfg"
const PIANO_PLACES := preload("res://data/minigames/piano/piano_places.tres")
const SEATS := preload("res://data/minigames/classroom/classroom_places.tres")

var game: GameShell


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	game = (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(4)
	# A returning student can test the entry points without the first-visit dialogue.
	game.gameplay.state.quest_status[&"quest_orientation_day"] = GameState.QuestStatus.COMPLETED
	await _test_courts()
	await _test_piano()
	await _test_classroom()
	game.queue_free()
	await ticks()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _test_courts() -> void:
	var close_game := {
		&"basketball": game.minigames.basketball.close,
		&"badminton": game.minigames.badminton.close,
		&"football": game.minigames.football.close,
	}
	var entries := game.level_host.facade().minigame_entries
	check_eq(entries.size(), 6, "Every outdoor sign has one entry")
	for entry: MinigameEntry in entries:
		var accessible := 0
		for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var at := entry.global_position + direction * 24.0
			if await _stand(at):
				accessible += 1
				await _open_at(entry, close_game[entry.game_id])
		check(accessible >= 2, "%s has more than one walkable approach" % entry.court_id)


func _test_piano() -> void:
	var level := game.level_host.enter(&"level_toa_a", &"piano")
	await ticks(4)
	var piano := level.minigame_entries[0]
	var reach := piano.reach_rect
	reach.position += piano.global_position
	check(PIANO_PLACES.areas[piano.court_id].grow(PIANO_PLACES.margin).encloses(reach.grow(18.0)),
			"The server accepts the full piano reach")
	for at: Vector2 in [Vector2(630, 493), Vector2(698, 510), Vector2(664, 520)]:
		check(await _stand(at, piano.global_position - at), "Clear floor beside the piano at %s" % at)
		await _open_at(piano, game.minigames.piano.close)
	check(await _stand(Vector2(664, 544)), "Free floor beyond the piano reach")
	check(level.detector.focus != piano, "The piano does not take focus from farther away")


func _test_classroom() -> void:
	var level := game.level_host.enter(&"level_toa_c_classroom", &"front_door")
	await ticks(4)
	var seat := level.minigame_entries[0]
	for at: Vector2 in [Vector2(-96, -80), Vector2(-96, -49), Vector2(-104, -53)]:
		check(await _stand(at), "Clear floor beside the classroom seat at %s" % at)
		check(at.distance_to(SEATS.seats[0]) <= SEATS.reach, "The server accepts the approach to the seat")
		await _open_at(seat, game.minigames.classroom.close)


func _stand(at: Vector2, facing: Vector2 = Vector2.ZERO) -> bool:
	var player := game.gameplay.player
	player.global_position = at
	player.reset_physics_interpolation()
	player.face_toward(at + facing)
	await ticks(4)
	return player.global_position.is_equal_approx(at)


func _open_at(entry: MinigameEntry, close_game: Callable) -> void:
	var at := game.gameplay.player.global_position
	var focus := game.gameplay.detector.focus
	check(focus == entry, "%s takes focus at %s, got %s" % [entry.court_id, at, focus.name if focus != null else "none"])
	if focus != entry:
		return
	await tap_action(&"interact")
	check_eq(game.gameplay.modes.current(), ModeController.Mode.MINIGAME, "E opens the minigame at %s" % at)
	close_game.call()
	await ticks(3)
