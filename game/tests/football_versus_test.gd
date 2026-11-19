extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_versus_test.gd
## PD-066: head football on the campus. The football pitch has a MinigameEntry; E there opens the pitch menu in the
## MINIGAME mode. Vừa → Cách chơi → Vào trận starts a match against the computer: a 3-2-1 first (clock held), then
## the player's hf_p1_* keys drive seat 0 while the computer moves seat 1. Esc pauses the match without pausing the
## game; Tiếp tục resumes. The final whistle shows the result a moment later and reports the match; Đấu lại plays
## again, Rời sân gives the campus back.

const TEST_SETTINGS := "user://test_football_versus_settings.cfg"
const GAME_SCENE := "res://scenes/main/game.tscn"

var game: GameShell
var gameplay: GameplayRoot
var football: FootballWiring


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	football = game.football
	_test_entry()
	await _test_keys_idle()
	await _test_flow()
	await _test_match()
	await _test_pause()
	await _test_show()
	await _test_moves_drawn()
	await _test_result()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _entry() -> MinigameEntry:
	for entry in game.level_host.facade().minigame_entries:
		if entry.game_id == &"football":
			return entry
	return null


func _press(button: Node) -> void:
	(button as Button).pressed.emit()
	await ticks(2)


func _hold(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _test_entry() -> void:
	var entry := _entry()
	check(entry != null and entry.prompt == "Sân bóng đá" and entry.court_id == &"loc_football_pitch",
			"The football pitch has its entry")
	if entry == null:
		return
	var pitch := game.level_host.current.get_node_or_null("FootballPitchGround") as Node2D
	check(pitch != null and entry.global_position.distance_to(pitch.global_position) < 4.0,
			"The entry stands at the centre of the drawn pitch")
	var query := PhysicsPointQueryParameters2D.new()
	query.position = entry.global_position + Vector2(0, 12)
	query.collision_mask = 2
	check(gameplay.player.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty(),
			"The entry can be stood in front of")


func _test_keys_idle() -> void:
	await tap_action(&"hf_p1_kick")
	await tap_action(&"hf_p1_super")
	check(gameplay.modes.is_exploring() and not football.is_open(), "The football keys do nothing while exploring")


func _open_pitch() -> FootballMenu:
	gameplay.player.global_position = _entry().global_position + Vector2(0, 12)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	return football.screen as FootballMenu


func _test_flow() -> void:
	var menu := await _open_pitch()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at the pitch opens its menu in MINIGAME")
	if menu == null:
		return
	await _press(menu.get_node("%HowTo"))
	var page := football.screen as FootballHowTo
	check(page != null and not (page.get_node("%Start") as Button).visible, "Cách chơi from the menu only goes back")
	await tap_action(&"pause")
	check(football.screen is FootballMenu, "Esc on Cách chơi goes back to the menu")
	await tap_action(&"pause")
	check(not football.is_open() and gameplay.modes.is_exploring(), "Esc on the menu gives the campus back")
	menu = await _open_pitch()
	football.next_seed = 42
	await _press(menu.get_node("%Normal"))
	page = football.screen as FootballHowTo
	check(page != null and (page.get_node("%Start") as Button).visible, "A level shows the controls with Vào trận")
	await _press(page.get_node("%Start"))
	var screen := football.screen as FootballVersusScreen
	check(screen != null and screen.difficulty == &"normal" and screen.ai.params.level_id == &"normal",
			"Vào trận starts a match against the computer at the chosen level")


func _test_match() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	var sim := screen.sim
	var clock := sim.ticks_left
	check(sim.phase == FootballMatch.Phase.KICKOFF and (screen.get_node("%Banner") as Label).text in ["3", "2"],
			"The match opens on the 3-2-1")
	await ticks(30)
	check(sim.ticks_left == clock, "The clock waits through the countdown")
	await ticks(sim.kickoff_ticks + 4)
	check(sim.phase == FootballMatch.Phase.LIVE and sim.ticks_left < clock, "Play and the clock start after it")
	var before := sim.players[0].feet.x
	var rival := sim.players[1].feet.x
	_hold(&"hf_p1_right", true)
	await ticks(12)
	_hold(&"hf_p1_right", false)
	check(sim.players[0].feet.x > before + 10, "The player's keys run seat 0")
	await ticks(30)
	check(not is_equal_approx(sim.players[1].feet.x, rival), "The computer moves seat 1")


func _test_pause() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	await tap_action(&"pause")
	var clock := screen.sim.ticks_left
	await ticks(10)
	check(screen.paused and (screen.get_node("%Shade") as Control).visible and screen.sim.ticks_left == clock
			and not paused, "Esc pauses the match, not the game")
	await _press(screen.get_node("%Continue"))
	await ticks(5)
	check(not screen.paused and screen.sim.ticks_left < clock, "Tiếp tục resumes it")


func _test_show() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	var sim := screen.sim
	# A goal-bound shot into the computer's goal, with both players out of the way.
	sim.players[0].feet.x = 120
	sim.players[1].feet.x = 120
	sim.ball = Vector2(450, FootballMatch.FLOOR - 60)
	sim.velocity = Vector2(330, -40)
	sim.last_touch = 0
	sim.touch_style = &"volley"
	var before := screen.skipped_frames
	var score := sim.score[0]
	for frame in 90:
		await physics_frame
		if sim.phase == FootballMatch.Phase.GOAL:
			break
	check(screen.skipped_frames > before, "A goal-bound shot plays in slow motion on screen")
	check(sim.score[0] == score + 1, "Slow motion does not change the match: the shot still goes in")
	check(screen.pitch.callout == "VÔ-LÊ!" and (screen.get_node("%Banner") as Label).text == "Bạn ghi bàn bằng cú vô-lê!",
			"The goal is shouted with how it was scored")
	while sim.phase == FootballMatch.Phase.GOAL:
		await physics_frame


func _test_moves_drawn() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	var sim := screen.sim
	var athlete := screen.pitch.athletes[0]
	sim.players[1].feet.x = 600
	sim.players[0].feet = Vector2(300, FootballMatch.FLOOR)
	sim.ball = sim.players[0].feet + Vector2(46, -FootballMatch.BALL)
	sim.velocity = Vector2.ZERO
	await tap_action(&"hf_p1_kick")
	var seen: Array[StringName] = []
	for frame in 12:
		seen.append(athlete.stance)
		await physics_frame
	check(seen.has(&"kick_drive") and athlete.move_sheets[0].visible == (athlete.stance == &"kick_drive"),
			"A kick draws the football kick frames (%s)" % [seen])
	sim.players[0].feet = Vector2(300, FootballMatch.FLOOR)
	sim.ball = sim.players[0].head() + Vector2(8, -30)
	sim.velocity = Vector2(0, 150)
	var headed := false
	for frame in 15:
		await physics_frame
		headed = headed or athlete.stance == &"header"
	check(headed, "A header draws the nod")


func _test_result() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	var finished := record(football.match_finished)
	screen.sim.score = PackedInt32Array([2, 1])
	screen.sim.ticks_left = 1
	await ticks(FootballVersusScreen.END_TICKS + 4)
	var result := football.screen as FootballResult
	check(result != null and finished.size() == 1, "The final whistle shows the result a moment later")
	if result == null:
		return
	var summary: Dictionary = finished[0][1]
	check(finished[0][0] == &"loc_football_pitch" and summary.winner == 0 and int(summary.score[0]) == 2
			and summary.difficulty == "normal", "The report names the pitch, the winner and the level (%s)" % summary)
	check((result.get_node("%Heading") as Label).text == "Thắng!", "A win says Thắng!")
	await _press(result.get_node("%Rematch"))
	var again := football.screen as FootballVersusScreen
	check(again != null and again.sim.score == PackedInt32Array([0, 0]) and again.difficulty == &"normal",
			"Đấu lại plays the same level again")
	await tap_action(&"pause")
	await _press(again.get_node("%Leave"))
	check(not football.is_open() and gameplay.modes.is_exploring(), "Rời trận gives the campus back")
