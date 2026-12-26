extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/versus_test.gd
## G8: Đối kháng in the shell. The bb_* actions exist and do nothing while exploring. At a court, Chơi ngay starts a
## match (63:75) at the level played last with one press; the other button opens Vào trận, whose own Chơi ngay starts at
## the level picked there (PX-12), all under the one MINIGAME mode; Esc goes one screen back. The first match shows
## the hints (MatchCoach), each until the player did it, once on this device. In the match the player's keys drive seat 0 (A/D, J to
## shoot), the other seat is a computer player, one simulation tick runs per physics frame, the court stands still
## (side view, G8R: the match's x is the screen's x), the scoreboard shows the clock and the period, the shot meter
## shows while the player holds J and the points pop up after a basket. Esc opens the match's own pause, which stops the match without pausing
## the game and opens the controls page. A finished match shows the result (64:161) unrated; Đấu lại plays again,
## Rời sân leaves.

const TEST_SETTINGS := "user://test_versus_settings.cfg"
const GAME_SCENE := "res://scenes/main/game.tscn"
const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")

var game: GameShell
var gameplay: GameplayRoot
var basketball: BasketballWiring


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	basketball = game.minigames.basketball
	await _test_actions()
	await _test_flow()
	await _test_match()
	await _test_pause()
	await _test_result()
	await _test_hints_left_alone()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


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
	await tap_action(&"bb_super")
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
	check((kinds.get_node("%Friend1v1") as Button).disabled and not kinds.has_node("%Online2v2"), "The online kind is locked offline; there is no 2v2")
	check(root.gui_get_focus_owner() == kinds.get_node("%Npc1v1") and kinds.level() == &"easy", "Nothing is asked first: the focus is on Chơi ngay, at Dễ")
	await tap_action(&"pause")
	check(basketball.screen is CourtMenu, "Esc goes back to the court menu")
	await _press(basketball.screen.get_node("%PlayNow"))
	check(basketball.screen is VersusScreen and basketball.versus.difficulty == &"easy", "Chơi ngay is a match at Dễ, one press after E")
	await _test_hints(basketball.screen as VersusScreen)
	basketball.close()
	menu = await _open_court()
	await _press(menu.get_node("%PlayVersus"))
	(basketball.screen.get_node("%Hard") as Button).button_pressed = true
	await _press(basketball.screen.get_node("%Npc1v1"))
	check(basketball.screen is VersusScreen and basketball.versus.difficulty == &"hard", "Vào trận's Chơi ngay plays at the level picked")
	check(basketball.screen.get_node_or_null("Coach") == null, "The hints do not come back")
	basketball.close()
	menu = await _open_court()
	check_eq((menu.get_node("%PlayNow") as Button).text, "Chơi ngay · máy Khó", "The court menu names the level played last")
	await _press(menu.get_node("%PlayVersus"))
	check_eq((basketball.screen as VersusModeMenu).level(), &"hard", "and Vào trận has it lit")
	(basketball.screen.get_node("%Easy") as Button).button_pressed = true
	basketball.versus.next_seed = 42
	await _press(basketball.screen.get_node("%Npc1v1"))
	var screen := basketball.screen as VersusScreen
	check(screen != null and screen.mode == &"npc_1v1" and screen.difficulty == &"easy", "Chơi ngay starts the match that was chosen")
	check(gameplay.modes.current() == ModeController.Mode.MINIGAME and not game.get_tree().paused, "in MINIGAME, the game not paused")


## The hints of the first match: one line at a time, each gone once the player did it and it could be read.
func _test_hints(screen: VersusScreen) -> void:
	var coach := screen.get_node_or_null("Coach") as MatchCoach
	check(coach != null and coach.line() == "A, D: chạy tới, lùi lại", "The first match says how to move")
	if coach == null:
		return
	check(coach.get_index() < screen.get_node("VersusPause").get_index(), "The hints lie under the pause")
	var rect := coach.get_global_rect()
	check(Rect2(8, 0, 624, 360).encloses(rect) and rect.position.y > screen.art.floor_y() + 2.0, "and under the players' feet, inside the screen (%s)" % rect)
	var strip := screen.get_node("%Hints") as Control
	await ticks(1)
	check(not strip.visible, "The key strip gives way to them")
	var least := int(MatchCoach.LEAST_SECONDS * 60.0) + 4
	await ticks(least)
	check_eq(coach.line(), "A, D: chạy tới, lùi lại", "It stays until the player moves")
	screen.pause()
	await ticks(roundi(MatchCoach.MOST_SECONDS * 60.0))
	screen.resume()
	await ticks(1)
	check_eq(coach.line(), "A, D: chạy tới, lùi lại", "A pause does not use up its time")
	for step: Array in [[&"move_right", "J: ném khi có bóng, cướp khi không"], [&"bb_throw", "W: nhảy lên chặn bóng"], [&"bb_jump", ""]]:
		_hold(step[0], true)
		await ticks(4)
		_hold(step[0], false)
		await ticks(least)
		check_eq(coach.line(), step[1], "After %s the next line shows" % step[0])
	check(bool(LocalSettings.new(TEST_SETTINGS).value("basketball", MatchEntry.COACHED_KEY, false)), "All done: this device keeps it")
	check(strip.visible, "and the key strip is back")


## In a side-view game a line nobody acts on goes by itself, and the hints are not learned; elsewhere it stays.
func _test_hints_left_alone() -> void:
	var never := func() -> bool: return false
	for low: bool in [true, false]:
		var coach := MatchCoach.new()
		root.add_child(coach)
		coach.low = low
		var learned := record(coach.learned)
		coach.begin([["first", "first", never], ["second", "second", never]], false)
		await ticks(roundi(MatchCoach.MOST_SECONDS * 60.0) + 4)
		check_eq(coach.line(), "second" if low else "first", "A line left alone %s" % ("goes after some seconds" if low else "stays in the other games"))
		await ticks(roundi(MatchCoach.MOST_SECONDS * 60.0) + 4)
		check(coach.line() == ("" if low else "first") and learned.is_empty(), "and the hints are not kept as learned")
		coach.queue_free()


func _test_match() -> void:
	var screen := basketball.screen as VersusScreen
	if screen == null:
		return
	var sim := screen.sim
	check(sim.athletes.size() == 2 and screen.inputs[0] is LocalInput and screen.inputs[1] is AIInput, "1v1: the player on seat 0, a computer player on seat 1")
	# The same match from the same seed: nobody has pressed a key yet, and the computer player's hand follows the seed too.
	var replay := MatchSim.new(PARAMS, 1, 42)
	var idle := LocalInput.new()
	var rival := AIInput.new(load("res://data/minigames/basketball/ai_easy.tres") as AIParams, 1, 42 * 100 + 1)
	while replay.tick < sim.tick:
		var intents: Array[Intent] = [idle.intent(replay), rival.intent(replay)]
		replay.step(intents)
	check(replay.snapshot() == sim.snapshot(), "The match starts from its seed")
	var before := sim.tick
	await ticks(30)
	check_eq(sim.tick - before, 30, "One simulation tick per physics frame")
	await ticks(PARAMS.inbound_ticks)
	check_eq(sim.rules.phase, MatchRules.Phase.LIVE, "After the inbound the ball is live")
	var seconds := ceili(sim.rules.ticks_left / 60.0)
	check(seconds <= PARAMS.match_seconds and str(screen.get_node("%WinLabel").get(&"text")) == VersusScreen.CLOCK_FORMAT % [seconds / 60, seconds % 60], "The scoreboard shows the clock")
	check_eq(str(screen.get_node("%Period").get(&"text")), "Hiệp 1", "and the period")
	check_eq([str(screen.get_node("%RedChip").get(&"text")), str(screen.get_node("%GreenChip").get(&"text"))], ["ĐỎ", "XANH LÁ"], "with the two team names")

	# The player's keys move seat 0 and nothing else moves the campus player.
	var me := sim.athletes[0]
	var campus_spot := gameplay.player.global_position
	var from := me.pos
	_hold(&"move_left", true)
	await ticks(20)
	_hold(&"move_left", false)
	check(me.pos.x < from.x - 20.0 and me.pos.y == 0.0, "A moves the player's athlete left along the court")
	check(gameplay.player.global_position == campus_spot, "and not the player on the campus")
	# Give the player the ball in the open and shoot with J.
	sim.athletes[1].pos = Vector2(40, 0)
	me.pos = Vector2(480, 0)
	sim._give(me)
	await ticks(2)
	var events := record(sim.event)
	_hold(&"bb_throw", true)
	await ticks(PARAMS.sweet_tick + 1)
	check(me.action == AthleteState.Action.JUMP_SHOT and sim.holder == 0, "Holding J jumps with the ball (G8T-2)")
	check(screen.hud.meter_shown(), "and shows the shot meter over the player's athlete")
	_hold(&"bb_throw", false)
	await ticks(2)
	check(events.any(func(entry: Array) -> bool: return entry[1] == &"shot" and entry[2] == 0), "Letting J go shoots")
	check_eq(screen.stats.teams[0].shots, 1, "The player's shot is counted")
	check(not screen.hud.meter_shown(), "Without the ball the meter is gone")
	for tick in 150:
		if screen.stats.teams[0].makes > 0:
			break
		await ticks(1)
	check(screen.stats.teams[0].makes == 1 and str(screen.get_node("%RedScore").get(&"text")) == "2", "A sweet release scores and the scoreboard counts it")
	check("+2" in screen.hud.words(), "The points pop up over the hoop")

	# Side view: the whole court is on screen and stands still (only a dunk or a block shakes it for a moment).
	for x: float in [PARAMS.min_x() + PARAMS.athlete_radius, PARAMS.max_x() - PARAMS.athlete_radius]:
		me.pos = Vector2(x, 0)
		sim._give(me)
		await ticks(30)
		check(screen.shake_left > 0 or screen.world.position == Vector2.ZERO, "The court never moves (holder at x = %d)" % x)
		var on_screen := screen.views[0].position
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
	await PauseSettingsCheck.check_over_match(self, game, pause, "Basketball")
	check(screen.paused and screen.sim.tick == tick, "Basketball: the match is still paused after Cài đặt")
	await _press(pause.get_node("%HowTo"))
	var how_to := screen.get_node("VersusHowTo") as VersusHowTo
	check(how_to.visible and not pause.visible, "Cách chơi opens the controls page")
	await tap_action(&"pause")
	check(not how_to.visible and pause.visible and screen.paused, "Esc there goes back to the pause")
	await tap_action(&"pause")
	check(not screen.paused and not pause.visible, "Esc in the pause continues")
	await ticks(5)
	check(screen.sim.tick > tick, "and the match runs again")


## UI-06: the line under the result says what is known of its saving, from the server's answers (faked here).
func _test_saving_line(result: VersusResult) -> void:
	var strip := result.get_node("%Rewards") as RewardStrip
	check(strip.is_visible_in_tree() and strip.text() == "Ngoại tuyến · kết quả không lưu", "Offline the result says it is not saved")


func _test_result() -> void:
	var screen := basketball.screen as VersusScreen
	if screen == null:
		return
	var finished := record(basketball.match_finished)
	screen.sim.rules.score[0] = 9
	screen.sim.rules.ticks_left = 0
	screen.sim._score(0, 2, 0)
	check(screen.is_over(), "A basket on the buzzer ends the match")
	await ticks(VersusScreen.END_TICKS + 3)
	var result := basketball.screen as VersusResult
	check(result != null and finished.size() == 1, "A moment later the result shows")
	if result == null:
		return
	var summary: Dictionary = finished[0][1]
	check(summary.winner == 0 and summary.my_team == 0 and int(summary.score[0]) == 11 and int(summary.score[1]) < 11
			and summary.mode == "npc_1v1" and summary.difficulty == "easy", "The summary names the winner, the score and the match (%s)" % summary)
	check(summary.rated == false and int(summary.stats.makes) >= 1 and int(summary.stats.shots) >= 1, "A match against the computer is not rated; the player's shots are in it")
	await _test_saving_line(result)
	await _press(result.get_node("%Rematch"))
	var again := basketball.screen as VersusScreen
	check(again != null and again.sim.rules.score[0] == 0 and again.mode == &"npc_1v1" and again.difficulty == &"easy", "Đấu lại starts the same kind of match again")
	await _test_draw_ending(again)
	await tap_action(&"pause")
	await _press(again.get_node("VersusPause/%Leave"))
	check(not basketball.is_open() and gameplay.modes.is_exploring(), "Rời trận leaves the court and gives the controls back")


func _test_draw_ending(screen: VersusScreen) -> void:
	for seat: int in [0, -1]:
		var copy := (load("res://scenes/minigames/basketball/versus.tscn") as PackedScene).instantiate() as VersusScreen
		root.add_child(copy)
		copy.start(&"npc_1v1", &"easy", 7)
		copy.my_seat = seat
		await ticks(1)
		copy.sim.rules.score[0] = 0
		copy.sim.rules.score[1] = 0
		copy.sim.rules.overtime = MatchRules.MAX_OVERTIMES
		copy.sim.rules.ticks_left = 1
		copy.sim.rules.phase = MatchRules.Phase.OVERTIME
		copy.sim.ball_mode = MatchSim.BallMode.LOOSE
		copy.sim.holder = -1
		copy.sim.step([Intent.new(), Intent.new()])
		copy._watch_end()
		var shown: Dictionary = copy.ending._end
		check(copy.is_over() and copy.sim.rules.winner == -1, "Draw ending (seat=%d): match ends tied" % seat)
		check_eq(int(shown.get("outcome", -99)), GameFeel.Outcome.EVEN, "Draw ending (seat=%d): Outcome.EVEN" % seat)
		check_eq(str(shown.get("word", "")), GameFeel.DRAW_WORD, "Draw ending (seat=%d): shows DRAW_WORD" % seat)
		check(str(shown.get("line", "")) != GameFeel.CLOSE_LINE, "Draw ending (seat=%d): does not show CLOSE_LINE" % seat)
		copy.queue_free()
		await ticks(1)
	check(screen != null and not screen.is_over(), "Existing match screen remains active after draw ending checks")
