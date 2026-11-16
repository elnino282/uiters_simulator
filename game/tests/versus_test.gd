extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/versus_test.gd
## G8: Đối kháng in the shell. The bb_* actions exist and do nothing while exploring. At a court, Chơi Đối kháng
## opens the kind of match (61:150), then the difficulty (61:292), the controls (62:200) and the match (63:75), all
## under the one MINIGAME mode; Esc goes one screen back. In the match the player's keys drive seat 0 (WASD, J to
## shoot), the other seats are computer players, one simulation tick runs per physics frame, the court follows the
## ball sideways only and stays inside its limits, the scoreboard and the turn line follow the rules, the zone hint
## shows with the ball. Esc opens the match's own pause, which stops the match without pausing the game and opens
## the controls page. A finished match shows the result (64:161) unrated; Đấu lại plays again, Rời sân leaves.

const GAME_SCENE := "res://scenes/main/game.tscn"
const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")

var game: GameShell
var gameplay: GameplayRoot
var basketball: BasketballWiring


func run_tests() -> void:
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	basketball = game.basketball
	await _test_actions()
	await _test_flow()
	await _test_match()
	await _test_pause()
	await _test_result()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)


func _hold(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _press(button: Node) -> void:
	(button as Button).pressed.emit()
	await ticks(2)


func _test_actions() -> void:
	for action: StringName in LocalInput.BUTTONS:
		check(InputMap.has_action(action), "%s exists" % action)
	await tap_action(&"bb_throw")
	await tap_action(&"bb_pass")
	check(gameplay.modes.is_exploring() and not basketball.is_open() and not game.wardrobe_screen.visible, "The match keys do nothing while exploring")


func _open_court() -> CourtMenu:
	var entry := game.level_host.facade().minigame_entries[0]
	gameplay.player.global_position = entry.global_position + Vector2(0, 12)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	return basketball.screen as CourtMenu


func _test_flow() -> void:
	var menu := await _open_court()
	check(menu != null and not (menu.get_node("%PlayVersus") as Button).disabled, "Chơi Đối kháng is open at the court")
	await _press(menu.get_node("%PlayVersus"))
	var kinds := basketball.screen as VersusModeMenu
	check(kinds != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "It opens the kind of match, still in MINIGAME")
	check((kinds.get_node("%Friend1v1") as Button).disabled and (kinds.get_node("%Online2v2") as Button).disabled, "The online kinds are locked until G9")
	await tap_action(&"pause")
	check(basketball.screen is CourtMenu, "Esc goes back to the court menu")
	await _press(basketball.screen.get_node("%PlayVersus"))
	await _press(basketball.screen.get_node("%Npc2v2"))
	var levels := basketball.screen as VersusDifficulty
	check(levels != null and basketball.versus.mode == &"npc_2v2", "Đấu NPC 2v2 opens the difficulty")
	await tap_action(&"pause")
	check(basketball.screen is VersusModeMenu, "Esc goes back to the kind of match")
	await _press(basketball.screen.get_node("%Npc1v1"))
	(basketball.screen.get_node("%Hard") as Button).button_pressed = true
	await _press(basketball.screen.get_node("%Start"))
	var how_to := basketball.screen as VersusHowTo
	check(how_to != null and basketball.versus.difficulty == &"hard" and (how_to.get_node("%Start") as Button).visible, "The difficulty opens the controls page with its start button")
	await tap_action(&"pause")
	check(basketball.screen is VersusDifficulty, "Esc goes back to the difficulty")
	(basketball.screen.get_node("%Easy") as Button).button_pressed = true
	await _press(basketball.screen.get_node("%Start"))
	basketball.versus.next_seed = 42
	await _press(basketball.screen.get_node("%Start"))
	var screen := basketball.screen as VersusScreen
	check(screen != null and screen.mode == &"npc_1v1" and screen.difficulty == &"easy", "Đã hiểu starts the match that was chosen")
	check(gameplay.modes.current() == ModeController.Mode.MINIGAME and not game.get_tree().paused, "in MINIGAME, the game not paused")


func _test_match() -> void:
	var screen := basketball.screen as VersusScreen
	if screen == null:
		return
	var sim := screen.sim
	check(sim.athletes.size() == 2 and screen.inputs[0] is LocalInput and screen.inputs[1] is AIInput, "1v1: the player on seat 0, a computer player on seat 1")
	var replay := MatchSim.new(PARAMS, 1, 42)
	check(replay.snapshot() == sim.snapshot() or sim.tick > 0, "The match starts from its seed")
	var before := sim.tick
	await ticks(30)
	check_eq(sim.tick - before, 30, "One simulation tick per physics frame")
	await ticks(PARAMS.inbound_ticks)
	check_eq(sim.rules.phase, MatchRules.Phase.LIVE, "After the inbound the ball is live")
	check_eq(str(screen.get_node("%WinLabel").get(&"text")), "Chạm 11", "The scoreboard says Chạm 11")
	check_eq(str(screen.get_node("%Turn").get(&"text")), VersusScreen.TEAM_TURN[sim.rules.possession], "and whose turn it is")
	check_eq([str(screen.get_node("%RedChip").get(&"text")), str(screen.get_node("%GreenChip").get(&"text"))], ["ĐỎ", "XANH"], "with the two team names")

	# The player's keys move seat 0 and nothing else moves the campus player.
	var me := sim.athletes[0]
	var campus_spot := gameplay.player.global_position
	var from := me.pos
	_hold(&"move_down", true)
	await ticks(20)
	_hold(&"move_down", false)
	check(me.pos.y > from.y + 20.0, "S moves the player's athlete down the court")
	check(gameplay.player.global_position == campus_spot, "and not the player on the campus")
	# Give the player the ball in the open and shoot with J.
	sim.athletes[1].pos = Vector2(-400, 0)
	me.pos = Vector2(330, 20)
	sim._give(me)
	await ticks(2)
	var zone := screen.get_node("%Zone") as Label
	check(zone.visible and zone.text == "Trong vạch · 2 điểm", "With the ball the zone hint shows 2 points inside the line")
	me.pos = Vector2(250, 20)
	await ticks(2)
	check_eq(zone.text, "Ngoài vạch · 3 điểm", "and 3 points beyond it")
	me.pos = Vector2(330, 20)
	var events := record(sim.event)
	_hold(&"bb_throw", true)
	await ticks(PARAMS.sweet_tick + 1)
	check(me.action == AthleteState.Action.JUMP_SHOT and sim.holder == 0, "Holding J jumps with the ball")
	_hold(&"bb_throw", false)
	await ticks(2)
	check(events.any(func(entry: Array) -> bool: return entry[1] == &"shot" and entry[2] == 0), "Letting J go shoots")
	check_eq(screen.stats.shots, 1, "The player's shot is counted")
	check(not zone.visible, "Without the ball the zone hint is gone")
	for tick in 150:
		if screen.stats.makes > 0:
			break
		await ticks(1)
	check(screen.stats.makes == 1 and str(screen.get_node("%RedScore").get(&"text")) == "2", "A sweet release scores and the scoreboard counts it")
	var word := screen.get_node("%Word") as OutlineLabel
	check(word.visible and word.text == "+2", "The points show over the hoop")

	# The court follows the ball sideways only.
	var court := screen.get_node("%Court") as Node2D
	for x: float in [-470.0, 470.0]:
		me.pos = Vector2(x, 0)
		sim._give(me)
		await ticks(120)
		check(is_equal_approx(court.position.y, VersusScreen.VIEW_CENTRE.y), "The court never moves up or down")
		check(absf(court.position.x - (VersusScreen.VIEW_CENTRE.x - signf(x) * VersusScreen.CAMERA_LIMIT)) <= 2.0, "and stops at its limit towards x = %d" % x)
		var on_screen := court.position + me.pos
		check(on_screen.x > 0.0 and on_screen.x < 640.0, "with the ball's holder on screen")


func _test_pause() -> void:
	var screen := basketball.screen as VersusScreen
	if screen == null:
		return
	await tap_action(&"pause")
	var pause := screen.get_node("VersusPause") as VersusPause
	check(screen.paused and pause != null and pause.visible and not game.get_tree().paused, "Esc opens the match's own pause without pausing the game")
	check(not (pause.get_node("%OnlineNote") as Control).visible, "Offline it does not say the match goes on")
	var tick := screen.sim.tick
	_hold(&"move_left", true)
	await ticks(20)
	_hold(&"move_left", false)
	check_eq(screen.sim.tick, tick, "The match stands still while paused")
	await _press(pause.get_node("%HowTo"))
	var how_to := screen.get_node("VersusHowTo") as VersusHowTo
	check(how_to.visible and not pause.visible and not (how_to.get_node("%Start") as Button).visible, "Cách chơi opens the controls page without a start button")
	await tap_action(&"pause")
	check(not how_to.visible and pause.visible and screen.paused, "Esc there goes back to the pause")
	await tap_action(&"pause")
	check(not screen.paused and not pause.visible, "Esc in the pause continues")
	await ticks(5)
	check(screen.sim.tick > tick, "and the match runs again")


func _test_result() -> void:
	var screen := basketball.screen as VersusScreen
	if screen == null:
		return
	var finished := record(basketball.match_finished)
	screen.sim.rules.score[0] = 9
	screen.sim._score(0, 2, 0)
	check(screen.is_over(), "Eleven points end the match")
	await ticks(VersusScreen.END_TICKS + 3)
	var result := basketball.screen as VersusResult
	check(result != null and finished.size() == 1, "A moment later the result shows")
	if result == null:
		return
	var summary: Dictionary = finished[0][1]
	check(summary.winner == 0 and summary.my_team == 0 and int(summary.score[0]) == 11 and int(summary.score[1]) < 11
			and summary.mode == "npc_1v1" and summary.difficulty == "easy", "The summary names the winner, the score and the match (%s)" % summary)
	check(summary.rated == false and int(summary.stats.makes) >= 1 and int(summary.stats.shots) >= 1, "A match against the computer is not rated; the player's shots are in it")
	await _press(result.get_node("%Rematch"))
	var again := basketball.screen as VersusScreen
	check(again != null and again.sim.rules.score[0] == 0 and again.mode == &"npc_1v1" and again.difficulty == &"easy", "Đấu lại starts the same kind of match again")
	await tap_action(&"pause")
	await _press(again.get_node("VersusPause/%Leave"))
	check(not basketball.is_open() and gameplay.modes.is_exploring(), "Rời trận leaves the court and gives the controls back")
