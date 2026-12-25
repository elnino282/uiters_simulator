extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_versus_test.gd
## PD-066: head football on the campus, laid out like the basketball versus flow. The football pitch has a sign with
## a MinigameEntry beside it; E there opens Kiểu đấu in the MINIGAME mode (asking once whether to learn first). Đấu máy 1v1 → Vừa
## → Đã hiểu, vào trận starts a match against the computer: a 3-2-1 under the wood scoreboard (clock held), then the
## player's hf_p1_* keys drive seat 0 while the computer moves seat 1. Esc opens the shared pause (Cách chơi goes to
## the controls and back) without pausing the game. A goal-bound shot plays in slow motion and the goal is shouted.
## The final whistle shows the result with the statistics a moment later and reports the match; Đấu lại plays again,
## Rời trận gives the campus back. A last-second goal keeps its line before "Hết giờ!"; leaving the window pauses; each
## match played out is reported once and one left early never, and its result's line follows the server's answer (UI-06);
## "giảm chuyển động" changes only what is shown.

class FakeNet extends NetClient:
	var opened: Array = []
	var finished: Array = []

	func is_online() -> bool:
		return true

	func open_round(game_id: String, _court: StringName, variant: String = "") -> void:
		opened.append([game_id, variant])

	func finish_round(game_id: String, _summary: Dictionary) -> void:
		finished.append(game_id)


const VERSUS_SCENE := "res://scenes/minigames/head_football/football_versus.tscn"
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
	football = game.minigames.football
	_test_entry()
	await _test_keys_idle()
	await _test_flow()
	await _test_match()
	await _test_pause()
	await _test_show()
	await _test_moves_drawn()
	_test_smooth_motion()
	await _test_result()
	await _test_rounds()
	await _test_last_second()
	await _test_late_lines()
	await _test_keys_held()
	await _test_reduced_motion()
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
	check(entry != null and entry.prompt == "Chơi bóng đá" and entry.court_id == &"loc_football_pitch",
			"The football pitch has its entry")
	if entry == null:
		return
	var problem := CourtSigns.problem(entry, "Sân bóng đá")
	check(problem.is_empty(), "The entry stands at a Sân bóng đá sign beside the pitch (%s)" % problem)
	var pitch := game.level_host.current.get_node_or_null("FootballPitchGround") as Node2D
	check(pitch != null and entry.global_position.distance_to(pitch.global_position) > 100.0,
			"The entry is not in the middle of the pitch")
	var places := load("res://data/minigames/head_football/pitch.tres") as CourtAreas
	check(CourtSigns.all_at_court(entry, places), "The server takes a player anywhere in reach of the sign as at the pitch")


func _test_keys_idle() -> void:
	await tap_action(&"hf_p1_kick")
	await tap_action(&"hf_p1_super")
	check(gameplay.modes.is_exploring() and not football.is_open(), "The football keys do nothing while exploring")


func _open_pitch() -> VersusModeMenu:
	gameplay.player.global_position = _entry().global_position + Vector2(0, 12)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	var menu := football.screen as FootballModeMenu
	if menu != null:
		check(menu.page == FootballModeMenu.Page.FORMATS and menu.get_node("%Duel").is_visible_in_tree()
				and menu.get_node("%Team").is_visible_in_tree(), "E opens the two football formats")
		check(not menu.get_node("%Npc1v1").is_visible_in_tree(), "No match starts before choosing a format")
		await _press(menu.get_node("%Duel"))
	return menu


func _test_flow() -> void:
	var menu := await _open_pitch()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at the pitch opens Kiểu đấu in MINIGAME")
	if menu == null:
		return
	check((menu.get_node("TitleFrame/Heading") as Label).text == "Bóng đá đối kháng" and (menu.get_node("%Friend1v1") as Button).disabled,
			"Head football form disables online actions while offline")
	await _press(menu.get_node("%Tutorial"))
	check(football.screen is VersusTutorialMenu, "Học chơi opens the chapters")
	await tap_action(&"pause")
	check(football.screen is VersusModeMenu, "Esc on the chapters goes back to Kiểu đấu")
	await tap_action(&"pause")
	check(football.screen is FootballModeMenu and football.screen.get_node("%Duel").has_focus(),
			"Esc from head football returns to the format choice")
	await tap_action(&"pause")
	check(not football.is_open() and gameplay.modes.is_exploring(), "Esc on format choice gives the campus back")
	menu = await _open_pitch()
	check_eq(menu.level(), &"easy", "Dễ is lit at first")
	await _press(menu.get_node("%Hard"))
	(menu.get_node("%Normal") as Button).button_pressed = true
	football.next_seed = 42
	await _press(menu.get_node("%Npc1v1"))
	var screen := football.screen as FootballVersusScreen
	check(screen != null and screen.difficulty == &"normal" and screen.ai.params.level_id == &"normal",
			"Đá ngay starts a match against the computer at the chosen level")


func _test_match() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	var sim := screen.sim
	var hud := screen.hud
	var clock := sim.ticks_left
	check(sim.phase == FootballMatch.Phase.KICKOFF and hud.countdown() in ["3", "2"], "The match opens on the 3-2-1")
	var coach := screen.get_node_or_null("Coach") as MatchCoach
	check(coach != null and coach.visible and coach.get_global_rect().position.y > FootballMatch.FLOOR + 2.0,
			"The first match's hints lie under the players' feet and the ball")
	check(not (hud.get_node("%Hints") as Control).visible, "in the place of the key strip")
	var board := (hud.get_node("%Scoreboard") as Control).get_rect()
	check(board.position.y == 4.0 and board.end.y <= 44.0, "The wood scoreboard sits at the top like the basketball one")
	check((hud.get_node("%RedChip") as Label).text == "XANH" and (hud.get_node("%GreenChip") as Label).text == "TRẮNG"
			and (hud.get_node("%Period") as Label).text == "Vừa", "The chips name the teams and the level is under the clock")
	for seat in 2:
		var panel := hud.panel_rect(seat)
		check(panel.end.y == board.end.y and (panel.end.x == board.position.x if seat == 0 else panel.position.x == board.end.x)
				and Rect2(0, 0, 640, 360).encloses(panel), "Siêu sút panel %d sits flush with the scoreboard" % seat)
	check(hud.super_label(0) == FootballHud.SUPER_READY and hud.super_label(1) == FootballHud.SUPER,
			"The player's own Siêu sút says it is ready on I")
	var hints := (hud.get_node("%Hints") as Control).get_rect()
	check(hints.position.y >= 336.0 and hints.end.y <= 360.0, "The key strip sits in the bottom band")
	await ticks(30)
	check(sim.ticks_left == clock, "The clock waits through the countdown")
	await ticks(sim.kickoff_ticks + 4)
	check(sim.phase == FootballMatch.Phase.LIVE and sim.ticks_left < clock and hud.banner() == FootballHud.START,
			"Play and the clock start after it, with Bắt đầu!")
	var before := sim.players[0].feet.x
	var rival := sim.players[1].feet.x
	_hold(&"hf_p1_right", true)
	await ticks(12)
	_hold(&"hf_p1_right", false)
	check(sim.players[0].feet.x > before + 10, "The player's keys run seat 0")
	await ticks(30)
	check(not is_equal_approx(sim.players[1].feet.x, rival), "The computer moves seat 1")
	# A kick that scores was on target, even when the look-ahead did not see it as goal-bound when it left the foot.
	var kept: Dictionary = screen.stats[1].duplicate()
	var touch := [sim.last_touch, sim.touch_style]
	screen.tally.kick_missed[1] = true
	sim.last_touch = 1
	sim.touch_style = sim.last_kick_style
	screen._on_contact(&"goal", 1)
	check_eq(int(screen.stats[1].on_target), int(kept.on_target) + 1, "A kick that scores counts as on target")
	screen._on_contact(&"goal", 1)
	check_eq(int(screen.stats[1].on_target), int(kept.on_target) + 1, "It counts once")
	# A header is counted once while the ball stays on the head.
	var headers := int(screen.stats[0].headers)
	sim.contact.emit(&"head", 0)
	check_eq(int(screen.stats[0].headers), headers, "A collision step is not a header by itself")
	sim.touched.emit(&"head", 0)
	check_eq(int(screen.stats[0].headers), headers + 1, "The touch is")
	screen.stats[0].headers = headers
	# A ball the player puts into their own goal scores for the computer and counts as the player's own goal.
	var mine_before := int(screen.stats[0].own_goals)
	var own := [sim.own_goal, sim.scorer]
	sim.own_goal = true
	sim.scorer = 1
	sim.last_touch = 0
	screen._on_contact(&"goal", 1)
	check_eq(int(screen.stats[0].own_goals), mine_before + 1, "An own goal counts for the side that put it in")
	check_eq(int(screen.stats[1].on_target), int(kept.on_target) + 1, "and is not the computer's shot on target")
	check_eq(screen.goal_line(), "Bạn phản lưới!", "The banner names the player's own goal")
	sim.own_goal = own[0]
	sim.scorer = own[1]
	screen.stats[0].own_goals = mine_before
	screen.stats[1] = kept
	sim.last_touch = touch[0]
	sim.touch_style = touch[1]


func _test_pause() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	await tap_action(&"pause")
	var clock := screen.sim.ticks_left
	await ticks(10)
	var pause := screen.get_node("VersusPause") as Control
	check(screen.paused and pause.visible and screen.sim.ticks_left == clock and not paused,
			"Esc opens the shared pause and stops the match, not the game")
	check(screen.coach != null and not screen.coach.is_physics_processing(), "and the clock of the first match's hints")
	await PauseSettingsCheck.check_over_match(self, game, pause, "Head football")
	check(screen.paused and screen.sim.ticks_left == clock, "Head football: the match is still paused after Cài đặt")
	await _press(pause.get_node("%HowTo"))
	var page := screen.get_node("FootballHowTo") as Control
	check(page.visible and not pause.visible,
			"Cách chơi from the pause shows the controls without Vào trận")
	await tap_action(&"pause")
	check(not page.visible and pause.visible, "Esc on the controls goes back to the pause")
	await _press(pause.get_node("%Resume"))
	await ticks(5)
	check(not screen.paused and screen.sim.ticks_left < clock and screen.coach.is_physics_processing(), "Tiếp tục resumes it")


func _test_show() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	var sim := screen.sim
	# A goal-bound shot into the computer's goal, with both players out of the way.
	sim.players[0].feet.x = 120
	sim.players[1].feet.x = 120
	# Early in the match an ordinary shot plays at full speed (slow motion is kept for the decisive ones).
	sim.ball = Vector2(450, FootballMatch.FLOOR - 60)
	sim.velocity = Vector2(330, -40)
	sim.last_touch = 0
	sim.touch_style = &"volley"
	var early := screen.skipped_frames
	for frame in 8:
		await physics_frame
	check_eq(screen.skipped_frames, early, "An ordinary shot early in the match is not slowed down")
	# The same shot in the last ten seconds, level: it plays slower.
	sim.ticks_left = 300
	sim.score[1] = sim.score[0]
	sim.ball = Vector2(450, FootballMatch.FLOOR - 60)
	sim.velocity = Vector2(330, -40)
	var before := screen.skipped_frames
	var score := sim.score[0]
	for frame in 90:
		await physics_frame
		if sim.phase == FootballMatch.Phase.GOAL:
			break
	check(screen.skipped_frames > before, "A goal-bound shot plays in slow motion on screen")
	check(sim.score[0] == score + 1, "Slow motion does not change the match: the shot still goes in")
	check(screen.hud.words().has("VÔ-LÊ!") and screen.hud.banner() == "Bạn ghi bàn bằng cú vô-lê!"
			and screen.hud.score_flashing(0), "The goal is shouted with how it was scored and the score flashes")
	var audio := screen.pitch.audio
	check(&"goal" in audio.played and audio.loops_playing(), "The goal sounds over the crowd and the music (played: %s)" % [audio.played])
	var sounds: VersusSounds = load("res://data/minigames/head_football/football_sounds.tres")
	var own: Dictionary = {&"kick": "kick", &"bounce": "ground", &"bar": "crossbar", &"goal": "net"}
	for cue: StringName in own:
		check_eq(sounds.cues[cue].resource_path, "res://assets/audio/football/%s.wav" % own[cue], "Football has its own sound for %s" % cue)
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


## Round 7: the run keeps pace with the ground, a jump does not loop in the air, the view slides between ticks and an
## ordinary kick does not freeze the picture.
func _test_smooth_motion() -> void:
	var athlete := FootballAthlete.new()
	athlete.setup(VersusArt.new(), 0, AvatarLook.new())
	root.add_child(athlete)
	var p := FootballPlayer.new(1, true)
	p.feet = Vector2(100, FootballMatch.FLOOR)
	p.velocity = Vector2(240, 0)
	var far := Vector2(600, FootballMatch.FLOOR - FootballMatch.BALL)
	var frames: Array[int] = []
	for t in 30:
		p.feet.x += 4.0
		athlete.present(p, t, &"", far)
		frames.append(athlete.frame)
	var changes := 0
	for i in range(1, frames.size()):
		changes += 1 if frames[i] != frames[i - 1] else 0
	check(athlete.stance == &"run" and changes >= 5 and changes <= 7,
			"Running at 240 px/s turns a frame about every 20 px (%d changes in 120 px: %s)" % [changes, frames])
	p.velocity = Vector2(120, 0)
	var slow: Array[int] = []
	for t in 30:
		p.feet.x += 2.0
		athlete.present(p, t, &"", far)
		slow.append(athlete.frame)
	var slow_changes := 0
	for i in range(1, slow.size()):
		slow_changes += 1 if slow[i] != slow[i - 1] else 0
	check(slow_changes < changes, "A slower run turns its frames slower (%d < %d)" % [slow_changes, changes])
	# A jump: crouch, rise, fall, landing, in that order and never back.
	p.velocity = Vector2(0, -470)
	var seen: Array[int] = []
	for t in 60:
		p.velocity.y += 1080.0 * FootballMatch.DT
		p.feet.y = minf(p.feet.y + p.velocity.y * FootballMatch.DT, FootballMatch.FLOOR)
		athlete.present(p, t, &"", far)
		if athlete.stance == &"jump" and (seen.is_empty() or seen[-1] != athlete.frame):
			seen.append(athlete.frame)
		if p.feet.y >= FootballMatch.FLOOR:
			break
	check(seen == [0, 1, 2, 3], "A jump shows crouch, rise, fall and landing once each (%s)" % [seen])
	# Between ticks the athlete is drawn part of the way along; a long step (a reset) is a cut.
	p.feet = Vector2(200, FootballMatch.FLOOR)
	p.velocity = Vector2.ZERO
	athlete.present(p, 0, &"", far)
	p.feet.x = 204
	athlete.present(p, 1, &"", far)
	athlete.interpolate(0.5)
	var half := athlete.position.x
	athlete.interpolate(1.0)
	check(half > athlete.position.x - 4.0 and half < athlete.position.x, "Half a tick draws the athlete halfway (%.0f)" % half)
	p.feet.x = 400
	athlete.present(p, 2, &"", far)
	athlete.interpolate(0.0)
	check_eq(athlete.position.x, athlete.to_position.round().x, "A reset is a cut, not a slide across the pitch")
	athlete.queue_free()
	# An ordinary kick shakes the pitch a little but does not hold the picture; a goal still does.
	var view := FootballPitchView.new()
	root.add_child(view)
	view.bind(FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true), true, false)
	view.sim.last_kick_style = &"drive"
	view._on_contact(&"kick", 0)
	check(view.hold == 0 and view.shake > 0, "An ordinary kick shakes the pitch without freezing it")
	view._on_contact(&"save", 0)
	check(view.hold > 0, "A save still holds the picture for a beat")
	# A header sounds once while the ball stays on the head, however often they collide.
	view.hold = 0
	view.audio.played.clear()
	for tick in 12:
		if tick % 3 == 0:
			view.sim.ball = view.sim.players[0].head() + Vector2(3, -FootballMatch.HEAD - FootballMatch.BALL + 1)
			view.sim.velocity = Vector2(0, 120)
		view.sim.step(0, 0)
	check_eq(view.audio.played.count(&"head"), 1, "A ball held on the head sounds once (%s)" % [view.audio.played])
	# The goal's front (post, bar, near net) is drawn over the ball, and the net scored in ripples back then settles.
	check(view.goal_node.get_index() > view.ball_node.get_index(), "The front of the goal is drawn over the ball")
	view._on_contact(&"goal", 0)
	var ripple: Array[int] = []
	for t in 24:  # the goal's hitstop, then 18 ticks of ripple
		ripple.append(view.goal_frame(1))
		view.advance()
	check(view.goal_frame(0) == 0 and ripple[0] == 1 and ripple.has(3) and ripple[-1] == 0,
			"The net of the goal scored in ripples (1, 2, 3) and settles; the other net stays still (%s)" % [ripple])
	view.queue_free()


func _test_result() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	var finished := record(football.match_finished)
	screen.sim.score = PackedInt32Array([2, 1])
	screen.sim.ticks_left = 1
	await ticks(FootballVersusScreen.END_TICKS + 4)
	var result := football.screen as VersusResult
	check(result != null and finished.size() == 1, "The final whistle shows the result a moment later")
	if result == null:
		return
	var summary: Dictionary = finished[0][1]
	check(finished[0][0] == &"loc_football_pitch" and summary.winner == 0 and int(summary.score[0]) == 2
			and summary.difficulty == "normal", "The report names the pitch, the winner and the level (%s)" % summary)
	check((result.get_node("%Heading") as Label).text == "Thắng!", "A win says Thắng!")
	check_eq((result.get_node("%Rewards") as RewardStrip).text(), "Ngoại tuyến · kết quả không lưu", "Offline the result says it is not saved")
	var stats: Dictionary = summary.stats
	check(stats.keys().size() == FootballVersusScreen.STAT_KEYS.size() and (result.get_node("%PointsValue") as Label).text == "2"
			and (result.get_node("%ShotsValue") as Label).text == "%d/%d" % [int(stats.on_target), int(stats.shots)]
			and (result.get_node("%StealsValue") as Label).text == str(int(stats.saves))
			and (result.get_node("%OwnGoalsValue") as Label).text == str(int(stats.own_goals)),
			"The table shows the football statistics (%s)" % stats)
	await _press(result.get_node("%Rematch"))
	var again := football.screen as FootballVersusScreen
	check(again != null and again.sim.score == PackedInt32Array([0, 0]) and again.difficulty == &"normal",
			"Đấu lại plays the same level again")
	again.sim.score = PackedInt32Array([2, 1])
	again.sim.ticks_left = 1
	for i in 600:
		if football.screen is VersusResult:
			break
		await ticks(1)
	check_eq((football.screen.get_node("%Level") as Button).text, "Lên mức Khó", "A win offers the next level")
	await _press(football.screen.get_node("%Level"))
	again = football.screen as FootballVersusScreen
	check(again != null and again.difficulty == &"hard", "and one press starts it")
	_test_super_stat(again)
	await tap_action(&"pause")
	await _press(again.get_node("VersusPause").get_node("%Leave"))
	check(not football.is_open() and gameplay.modes.is_exploring(), "Rời trận gives the campus back")


## A Super that beats the other side's plain kick in the same instant counts in its side's statistics.
func _test_super_stat(screen: FootballVersusScreen) -> void:
	var sim := screen.sim
	sim.phase = FootballMatch.Phase.LIVE
	for seat in 2:
		for i in 2:
			sim.players[i].reset(Vector2(290 + 60 * i, FootballMatch.FLOOR))
			sim.players[i].previous = 0
		sim.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL)
		sim.velocity = Vector2.ZERO
		var plain_shots := int(screen.stats[1 - seat].shots)
		var keys := [0, 0]
		keys[seat] = FootballPlayer.Action.SUPER
		sim.step(keys[0], keys[1])
		while sim.players[seat].swing > 12:
			sim.step(0, 0)
		keys = [0, 0]
		keys[1 - seat] = FootballPlayer.Action.KICK
		sim.step(keys[0], keys[1])
		while not sim.players[seat].hit and sim.players[seat].swing > 0:
			sim.step(0, 0)
		check(sim.players[0].hit and sim.players[1].hit and int(screen.stats[seat].supers) == 1
				and int(screen.stats[seat].shots) >= 1 and int(screen.stats[1 - seat].shots) == plain_shots,
				"A Super that beats a plain kick is in seat %d's statistics (%s)" % [seat, screen.stats])


## Đá ngay, Đấu lại and leaving early, with a server to report to.
func _test_rounds() -> void:
	var real := football._net
	var net := FakeNet.new()
	football.bind_net(net)
	var menu := await _open_pitch()
	check_eq(menu.level(), &"hard", "The level played last is lit")
	(menu.get_node("%Easy") as Button).button_pressed = true
	await _press(menu.get_node("%Npc1v1"))
	var screen := football.screen as FootballVersusScreen
	check(screen != null and screen.difficulty == &"easy" and net.opened == [[NpcMatchScoreGame.FOOTBALL, "easy"]],
			"Đá ngay goes straight into a match at Dễ")
	_hold(&"hf_p1_right", true)
	await ticks(5)
	await tap_action(&"pause")
	await _press(screen.get_node("VersusPause").get_node("%Leave"))
	_hold(&"hf_p1_right", false)
	await ticks(FootballVersusScreen.END_TICKS)
	check(not football.is_open() and net.finished.is_empty(), "A match left early is not reported")
	menu = await _open_pitch()
	await _press(menu.get_node("%Npc1v1"))
	for game_number in 3:
		screen = football.screen as FootballVersusScreen
		check(screen != null and screen.sim.score == PackedInt32Array([0, 0]) and not screen.is_over(),
				"Match %d starts fresh" % (game_number + 1))
		if screen == null:
			break
		screen.sim.phase = FootballMatch.Phase.LIVE
		screen.sim.ticks_left = 1
		await ticks(FootballVersusScreen.END_TICKS + FootballVersusScreen.GOAL_TICKS + 6)
		var result := football.screen as VersusResult
		check(result != null and result.get_node("%Rematch") == root.gui_get_focus_owner(), "The result opens on Đấu lại")
		check_eq(net.finished.size(), game_number + (2 if game_number == 2 else 1), "Match %d is reported once" % (game_number + 1))
		var strip := result.get_node("%Rewards") as RewardStrip
		check_eq(strip.text(), "Đang lưu…", "and its result says Đang lưu… (UI-06)")
		if game_number == 0:
			net.round_result.emit({"game": NpcMatchScoreGame.BASKETBALL, "saved": true})
			check_eq(strip.text(), "Đang lưu…", "Another minigame's answer is not this match's")
			net.round_result.emit({"game": NpcMatchScoreGame.FOOTBALL, "saved": true, "score": 3, "new_record": true, "previous": {"goals": 1}})
			check_eq(strip.text(), "Kỷ lục mới ở mức Dễ: 3 bàn", "The server's answer tells a record, not that it was saved")
		elif game_number == 1:
			await ticks(int(GameReport.CONFIRM_SECONDS * 60.0) + 5)
			check_eq(strip.text(), "Chưa xác nhận lưu", "With no answer it says it is not confirmed")
			check(Rect2(0, 0, 640, 360).encloses((result.get_node("Center/Card") as Control).get_global_rect()), "The card with Thử lại fits the screen")
			await _press(strip.get_node("%Retry"))
			check_eq(net.finished.size(), game_number + 2, "Thử lại sends it again")
			net.round_result.emit({"game": NpcMatchScoreGame.FOOTBALL, "saved": true})
			check_eq(strip.text(), "", "and its answer ends it")
		if game_number < 2:
			await _press(result.get_node("%Rematch"))
	check_eq(net.opened.size(), 4, "Each match opened one round (one left early, three played)")
	football.close()
	menu = await _open_pitch()
	await _press(menu.get_node("%FirstShot"))
	var shot := football.screen as FootballTutorial
	check(shot != null and shot.first_shot and net.opened.size() == 4, "Thử một cú sút opens no round")
	shot.match_requested.emit()
	await ticks(1)
	screen = football.screen as FootballVersusScreen
	check(screen != null and screen.difficulty == &"easy" and net.opened.size() == 5, "Its goal leads into a match at Dễ")
	football.close()
	football.bind_net(real)
	net.free()


## A match screen of its own, live, with both players out of the way and no computer; `_step` drives it.
func _match(reduced: bool = false) -> FootballVersusScreen:
	var local := LocalSettings.new(TEST_SETTINGS)
	local.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, reduced)
	var screen := (load(VERSUS_SCENE) as PackedScene).instantiate() as FootballVersusScreen
	screen.settings = local
	root.add_child(screen)
	screen.set_physics_process(false)
	screen.start(&"normal", 1)
	screen.ai = null
	screen.sim.phase = FootballMatch.Phase.LIVE
	for player in screen.sim.players:
		player.feet.x = 320
	return screen


## A volley bound for the goal `seat` attacks, `away` px in front of it.
func _shoot(screen: FootballVersusScreen, seat: int, away: float) -> void:
	var sim := screen.sim
	sim.ball = Vector2(640.0 - away if seat == 0 else away, FootballMatch.FLOOR - 60)
	sim.velocity = Vector2(400 if seat == 0 else -400, -20)
	sim.last_touch = seat
	sim.touch_style = &"volley"


func _step(screen: FootballVersusScreen, count: int = 1) -> void:
	for i in count:
		screen._physics_process(1.0 / 60.0)


## A goal in the last second or on the last tick: its line stays 72 ticks, then "Hết giờ!" and the whistle, then the
## report, once. A ball still flying in when the time is up does not count.
func _test_last_second() -> void:
	for left: int in [40, 1]:
		var what := {40: "in the last second", 1: "on the last tick"}[left] as String
		var screen := _match()
		var finished := record(screen.match_finished)
		var sim := screen.sim
		sim.score = PackedInt32Array([0, 1])
		_shoot(screen, 0, 50.0)
		sim.ticks_left = left
		if left == 1:
			sim.ball = Vector2(640.0 - FootballMatch.LINE + FootballMatch.BALL - 2, FootballMatch.FLOOR - 60)
		var frames := 0
		while sim.score[0] == 0 and frames < 120:
			_step(screen)
			frames += 1
		check_eq(screen.hud.banner(), "SÁT GIỜ · VÔ-LÊ GỠ HÒA", "A goal %s has its own line" % what)
		var audio := screen.pitch.audio
		var whistles := audio.played.count(&"whistle")
		var kept := true
		for i in FootballVersusScreen.GOAL_TICKS - 2:
			_step(screen)
			kept = kept and screen.hud.banner() == "SÁT GIỜ · VÔ-LÊ GỠ HÒA"
		check(kept, "The line stays %d ticks (%s)" % [FootballVersusScreen.GOAL_TICKS, what])
		if left < 40:
			check(audio.played.count(&"whistle") == whistles and audio.loops_playing(), "The whistle waits for it (%s)" % what)
			check(screen.pitch.shown_ball.y > sim.ball.y + 10, "The ball has dropped into the net (%s)" % what)
		frames = 0
		while screen.hud.banner() != FootballHud.TIME_UP and frames < 120:
			_step(screen)
			frames += 1
		check(screen.hud.banner() == FootballHud.TIME_UP and audio.played[-1] == &"whistle", "Then Hết giờ! and the whistle (%s)" % what)
		check(finished.is_empty(), "The report waits (%s)" % what)
		_step(screen, FootballVersusScreen.END_TICKS + 200)
		check(finished.size() == 1 and finished[0][0].score == [1, 1], "Then one report (%s): %s" % [what, finished.size()])
		screen.queue_free()
		await ticks(1)
	var over := _match()
	var reports := record(over.match_finished)
	over.sim.score = PackedInt32Array([0, 1])
	_shoot(over, 0, 150.0)
	over.sim.ticks_left = 1
	check(over.sim.goal_ahead(60) >= 0, "The ball is on its way in")
	_step(over)
	check(over.sim.phase == FootballMatch.Phase.FINISHED and over.hud.banner() == FootballHud.TIME_UP,
			"Time up with the ball in the air: Hết giờ! at once (%s)" % over.hud.banner())
	_step(over, FootballVersusScreen.END_TICKS + 10)
	check(reports.size() == 1 and reports[0][0].score == [0, 1], "and the goal does not count")
	over.queue_free()
	await ticks(1)


func _test_late_lines() -> void:
	var screen := _match()
	var sim := screen.sim
	# [scorer, score after it, ticks left, own goal, style, line]
	for case: Array in [
			[0, [2, 2], 30, false, &"head", "SÁT GIỜ · ĐÁNH ĐẦU GỠ HÒA"],
			[0, [2, 1], 30, false, &"bicycle", "SÁT GIỜ · MÓC BÓNG VƯỢT LÊN"],
			[0, [2, 1], 1, false, &"super", "SÁT GIỜ · SIÊU SÚT THẮNG TRẬN"],
			[0, [2, 1], 1, false, &"body", "SÁT GIỜ · THẮNG TRẬN"],
			[1, [1, 1], 1, false, &"volley", "SÁT GIỜ · %s GỠ HÒA" % screen.opponent.to_upper()],
			[0, [3, 1], 1, false, &"volley", ""],
			[0, [1, 2], 1, false, &"volley", ""],
			[0, [1, 1], 1, true, &"", ""],
			[0, [1, 1], 120, false, &"volley", ""]]:
		sim.scorer = case[0]
		sim.score = PackedInt32Array(case[1])
		sim.ticks_left = case[2]
		sim.own_goal = case[3]
		sim.goal_style = case[4]
		check_eq(screen.late_line(), case[5], "The last-second line of %s" % [case])
	var font := screen.hud.get_theme_font(&"font", VersusHudBase.FONT_TYPE)
	var font_size := screen.hud.get_theme_default_font_size()
	var names: Array = FootballPitchView.STYLE_NAMES.values().map(func(name: String) -> String: return name.trim_prefix("cú "))
	names.append_array(Array(FootballVersusScreen.NPC_NAMES))
	for who: String in names:
		for end: String in [FootballVersusScreen.LATE_TIE, FootballVersusScreen.LATE_LEAD, FootballVersusScreen.LATE_WIN]:
			var line := FootballVersusScreen.LATE_FORMAT % ("%s %s" % [who.to_upper(), end])
			var width := OutlineLabel.chunky_size(font, line, font_size, VersusHudBase.BANNER_SCALE).x
			var drawn := true
			for i in line.length():
				drawn = drawn and font.has_char(line.unicode_at(i))
			check(width <= 620.0 and drawn, "\"%s\" fits the screen (%.0f px) and the font has its letters" % [line, width])
	screen.queue_free()
	# The player's own goal is defended at full speed.
	var defending := _match()
	defending.sim.ticks_left = 300
	_shoot(defending, 1, 190.0)
	_step(defending, 20)
	check_eq(defending.skipped_frames, 0, "A shot at the player's own goal is never slowed down")
	defending.queue_free()
	await ticks(1)


## Keys held through a pause or a lost window do not fire or stick; a quick second press counts.
func _test_keys_held() -> void:
	var screen := _match()
	var me := screen.sim.players[0]
	screen.sim.ball = Vector2(100, FootballMatch.FLOOR - 8)
	for lost: bool in [false, true]:
		for slot: StringName in [&"right", &"jump", &"kick"]:
			_hold(StringName("hf_p1_%s" % slot), true)
		await ticks(1)
		if lost:
			screen.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		else:
			screen.pause()
		check(screen.paused and (screen.get_node("VersusPause") as Control).visible, "The pause opens (window lost: %s)" % lost)
		check(Input.is_action_pressed(&"hf_p1_right") != lost, "A lost window lets go of the keys (%s)" % lost)
		screen.resume()
		var x := me.feet.x
		_step(screen, 3)
		check(me.swing == 0 and me.feet.y == FootballMatch.FLOOR, "Nothing fires on the way back (window lost: %s)" % lost)
		check((me.feet.x > x) != lost, "A key still held runs on (window lost: %s)" % lost)
		for slot: StringName in [&"right", &"jump", &"kick"]:
			_hold(StringName("hf_p1_%s" % slot), false)
		await ticks(1)
		_step(screen, 30)
	_hold(&"hf_p1_kick", true)
	await ticks(1)
	_step(screen, 20)
	check_eq(me.swing, 0, "A held key kicks once")
	_hold(&"hf_p1_kick", false)
	_hold(&"hf_p1_kick", true)
	await ticks(1)
	_step(screen)
	check(me.swing > 0, "Let go and pressed again between two ticks kicks again")
	_hold(&"hf_p1_kick", false)
	await ticks(1)
	screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(screen.paused, "An app sent to the background pauses too")
	screen.queue_free()
	await ticks(1)


func _test_reduced_motion() -> void:
	var results: Array = []
	for reduced: bool in [false, true]:
		var screen := _match(reduced)
		check(screen.pitch.reduced_motion == reduced and screen.hud.reduced_motion == reduced,
				"Bóng đá: giảm chuyển động reaches the pitch and the words (%s)" % reduced)
		screen.ai = FootballAI.new(load(FootballVersusScreen.AI_PATH % "normal") as FootballAIParams, 1, 7)
		var finished := record(screen.match_finished)
		var steps := [0]
		screen.stepped.connect(func() -> void: steps[0] += 1)
		# The same keys on the same step of the match, whatever the screen leaves out.
		screen.demo = func() -> int: return [2, 2 | 8, 2, 4, 1, 0, 8][steps[0] / 9 % 7]
		screen.sim.ticks_left = 580
		_shoot(screen, 0, 150.0)
		_step(screen, 1400)
		check(finished.size() == 1, "The match plays out (%s)" % reduced)
		check((screen.skipped_frames == 0) == reduced, "Slow motion only without it (%d frames)" % screen.skipped_frames)
		check(&"goal" in screen.pitch.audio.played, "The goal still sounds (%s)" % reduced)
		var summary: Dictionary = finished[0][0] if not finished.is_empty() else {}
		results.append([summary.get("score"), summary.get("stats"), summary.get("opponent_stats"), steps[0]])
		screen.queue_free()
		await ticks(1)
	check_eq(results[0], results[1], "The match comes out the same with and without it")
