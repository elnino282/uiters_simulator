extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_versus_test.gd
## PD-066: head football on the campus, laid out like the basketball versus flow. The football pitch has a sign with
## a MinigameEntry beside it; E there opens Kiểu đấu in the MINIGAME mode (asking once whether to learn first). Đấu máy 1v1 → Vừa
## → Đã hiểu, vào trận starts a match against the computer: a 3-2-1 under the wood scoreboard (clock held), then the
## player's hf_p1_* keys drive seat 0 while the computer moves seat 1. Esc opens the shared pause (Cách chơi goes to
## the controls and back) without pausing the game. A goal-bound shot plays in slow motion and the goal is shouted.
## The final whistle shows the result with the statistics a moment later and reports the match; Đấu lại plays again,
## Rời trận gives the campus back.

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
	_test_smooth_motion()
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
	check(places.is_at(entry.court_id, entry.global_position + Vector2(0, 12)), "The server takes a player at the sign as at the pitch")


func _test_keys_idle() -> void:
	await tap_action(&"hf_p1_kick")
	await tap_action(&"hf_p1_super")
	check(gameplay.modes.is_exploring() and not football.is_open(), "The football keys do nothing while exploring")


func _open_pitch() -> VersusModeMenu:
	gameplay.player.global_position = _entry().global_position + Vector2(0, 12)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	return football.screen as VersusModeMenu


func _test_flow() -> void:
	var menu := await _open_pitch()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at the pitch opens Kiểu đấu in MINIGAME")
	if menu == null:
		return
	check((menu.get_node("TitleFrame/Heading") as Label).text == "Sân bóng đá" and menu.offer_shown(),
			"Kiểu đấu is the football one and asks once whether to learn first")
	await _press(menu.get_node("%OfferNo"))
	check(not menu.offer_shown() and (menu.get_node("%Friend1v1") as Button).disabled,
			"Để sau closes the question; Bạn bè 1v1 is not there yet")
	await _press(menu.get_node("%Tutorial"))
	check(football.screen is VersusTutorialMenu, "Học chơi opens the chapters")
	await tap_action(&"pause")
	check(football.screen is VersusModeMenu, "Esc on the chapters goes back to Kiểu đấu")
	await tap_action(&"pause")
	check(not football.is_open() and gameplay.modes.is_exploring(), "Esc on Kiểu đấu gives the campus back")
	menu = await _open_pitch()
	check(not menu.offer_shown(), "The question is asked only once")
	await _press(menu.get_node("%Npc1v1"))
	var levels := football.screen as VersusDifficulty
	check(levels != null and levels.level() == &"normal", "Đấu máy 1v1 opens the levels, Vừa first")
	await _press(levels.get_node("%Hard"))
	await _press(levels.get_node("%Normal"))
	await _press(levels.get_node("%Start"))
	var page := football.screen as VersusHowTo
	check(page != null and (page.get_node("%Start") as Button).visible, "A level shows the controls with Đã hiểu, vào trận")
	await tap_action(&"pause")
	check(football.screen is VersusDifficulty, "Esc on the controls goes back to the levels")
	await _press((football.screen as Control).get_node("%Start"))
	football.next_seed = 42
	await _press((football.screen as Control).get_node("%Start"))
	var screen := football.screen as FootballVersusScreen
	check(screen != null and screen.difficulty == &"normal" and screen.ai.params.level_id == &"normal",
			"Vào trận starts a match against the computer at the chosen level")


func _test_match() -> void:
	var screen := football.screen as FootballVersusScreen
	if screen == null:
		return
	var sim := screen.sim
	var hud := screen.hud
	var clock := sim.ticks_left
	check(sim.phase == FootballMatch.Phase.KICKOFF and hud.countdown() in ["3", "2"], "The match opens on the 3-2-1")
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
	screen._kick_missed[1] = true
	sim.last_touch = 1
	sim.touch_style = sim.last_kick_style
	screen._on_contact(&"goal", 1)
	check_eq(int(screen.stats[1].on_target), int(kept.on_target) + 1, "A kick that scores counts as on target")
	screen._on_contact(&"goal", 1)
	check_eq(int(screen.stats[1].on_target), int(kept.on_target) + 1, "It counts once")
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
	await _press(pause.get_node("%HowTo"))
	var page := screen.get_node("FootballHowTo") as Control
	check(page.visible and not pause.visible and not (page.get_node("%Start") as Button).visible,
			"Cách chơi from the pause shows the controls without Vào trận")
	await tap_action(&"pause")
	check(not page.visible and pause.visible, "Esc on the controls goes back to the pause")
	await _press(pause.get_node("%Resume"))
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
