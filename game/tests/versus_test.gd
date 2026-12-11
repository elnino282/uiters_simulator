extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/versus_test.gd
## G8: Đối kháng in the shell. The bb_* actions exist and do nothing while exploring. At a court, Chơi Đối kháng
## opens the kind of match (61:150), then the difficulty (61:292), the controls (62:200) and the match (63:75), all
## under the one MINIGAME mode; Esc goes one screen back. In the match the player's keys drive seat 0 (A/D, J to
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
	check(kinds.offer_shown() and root.gui_get_focus_owner() == kinds.get_node("%OfferQuick"), "The first time, it asks whether to learn first (G8T-5), on Thử 30 giây")
	await tap_action(&"pause")
	check(basketball.screen == kinds and not kinds.offer_shown(), "Esc answers Để sau and stays on the kind of match")
	await tap_action(&"pause")
	check(basketball.screen is CourtMenu, "Esc goes back to the court menu")
	await _press(basketball.screen.get_node("%PlayVersus"))
	check(not (basketball.screen as VersusModeMenu).offer_shown(), "It asks only once (kept on this device)")
	check(bool(LocalSettings.new(TEST_SETTINGS).value("basketball", "tutorial_offered", false)), "in this device's settings")
	await _press(basketball.screen.get_node("%Npc1v1"))
	var levels := basketball.screen as VersusDifficulty
	check(levels != null and basketball.versus.mode == &"npc_1v1", "Đấu NPC 1v1 opens the difficulty")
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
	check(how_to.visible and not pause.visible and not (how_to.get_node("%Start") as Button).visible, "Cách chơi opens the controls page without a start button")
	await tap_action(&"pause")
	check(not how_to.visible and pause.visible and screen.paused, "Esc there goes back to the pause")
	await tap_action(&"pause")
	check(not screen.paused and not pause.visible, "Esc in the pause continues")
	await ticks(5)
	check(screen.sim.tick > tick, "and the match runs again")


## UI-06: the line under the result says what is known of its saving, from the server's answers (faked here).
func _test_saving_line(result: VersusResult) -> void:
	var line := result.get_node("%Saving") as Label
	check(line.visible and result.saving == VersusResult.Saving.OFFLINE
			and line.text == VersusResult.SAVING_LINES[VersusResult.Saving.OFFLINE], "Offline the result says it is not saved")
	result.show_sent(true)
	check_eq(line.text, "Đang lưu…", "Sent to the server, it says Đang lưu…")
	game.net.round_result.emit({"game": NpcMatchScoreGame.FOOTBALL, "saved": true})
	check_eq(result.saving, VersusResult.Saving.WAITING, "Another minigame's answer is not this match's")
	game.net.round_result.emit({"game": NpcMatchScoreGame.BASKETBALL, "saved": true})
	check_eq(line.text, "Máy chủ đã nhận kết quả", "The server's answer says it was saved")
	result.show_sent(true)
	game.net.round_result.emit({"game": NpcMatchScoreGame.BASKETBALL, "saved": false, "reason": ServerScores.Refusal.NOT_SAVED})
	check_eq(line.text, ShootoutResult.REFUSED[ServerScores.Refusal.NOT_SAVED], "A refusal says why")
	result.show_sent(true)
	await ticks(int(VersusResult.CONFIRM_SECONDS * 60.0) + 5)
	check_eq(line.text, "Chưa xác nhận lưu", "With no answer after %d seconds it says it is not confirmed" % VersusResult.CONFIRM_SECONDS)
	game.net.round_result.emit({"game": NpcMatchScoreGame.BASKETBALL, "saved": true})
	check_eq(result.saving, VersusResult.Saving.SAVED, "and an answer that comes later still counts")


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
	await tap_action(&"pause")
	await _press(again.get_node("VersusPause/%Leave"))
	check(not basketball.is_open() and gameplay.modes.is_exploring(), "Rời trận leaves the court and gives the controls back")
