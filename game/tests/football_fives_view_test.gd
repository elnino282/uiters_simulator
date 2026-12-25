extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_fives_view_test.gd


func run_tests() -> void:
	_keeper_poses()
	var menu := (load(FootballWiring.MODE_MENU) as PackedScene).instantiate() as FootballModeMenu
	root.add_child(menu)
	menu.get_node("%Team").pressed.emit()
	check(menu.get_node("%Fives").disabled, "No offline team matchmaking")
	menu.set_online_enabled(true, 3, true)
	menu.set_touch_enabled(true)
	await ticks(2)
	var choice := record(menu.mode_chosen)
	var button := menu.get_node("%Fives") as Button
	check(not button.disabled and button.size.y >= 44, "Team button on touch")
	button.pressed.emit()
	check_eq(choice, [[FivesRules.MODE]], "Independent choice")
	check(Rect2(8, 8, 624, 344).encloses(menu.get_node("FivesCards").get_global_rect()), "Menu fits")
	menu.set_online_enabled(true, 0, true)
	await ticks(2)
	check(Rect2(8, 8, 624, 344).encloses(menu.get_node("FivesCards").get_global_rect()), "Solo host can reach every choice")
	menu.queue_free()
	var lobby := (load(FootballWiring.FIVES_LOBBY) as PackedScene).instantiate() as FivesLobby
	lobby.set_touch_enabled(false)
	root.add_child(lobby)
	lobby.show_seats({"seat": 2, "seconds": 125, "names": ["Mai", "Nam", "Lan", "An"], "ready": [true, false, false, false]})
	await ticks(2)
	check(lobby.get_node("%Status").text.contains("2:05"), "Lobby countdown")
	check(lobby.get_node("%Seat2").text.begins_with("Bạn"), "Local seat")
	check(lobby.get_node("%Squad1").text.contains("Lê Giang Patrik"), "White roster")
	check(lobby.get_node("%Squad0").text.contains("Đình Bắc"), "Red roster")
	check(lobby.get_node("Center/Card").size.y <= 344, "Lobby fits")
	var ready := record(lobby.ready_requested)
	lobby.get_node("%Ready").pressed.emit()
	check_eq(ready, [[true]], "Only request readiness")
	lobby.refused(ServerMatches.Refusal.FULL)
	check(lobby.get_node("%Ready").disabled, "A full lobby cannot start")
	lobby.queue_free()
	await _match_screen()
	await _offline()
	await _lessons()
	await ticks(2)


func _match_screen() -> void:
	var screen := (load(FootballWiring.FIVES_MATCH) as PackedScene).instantiate() as FivesScreen
	screen.set_touch_enabled(true)
	root.add_child(screen)
	var client := FivesClient.new({"round_id": 2, "seat": 2, "tick": 0}, FivesSnapshot.pack(FivesMatch.new()))
	var sent: Array = []
	client.send_input = func(_seq: int, _tick: int, packet: PackedInt32Array) -> void: sent.append(packet[1])
	screen.start(client)
	await ticks(2)
	check_eq(screen.pitch.runners.size(), 10, "Ten athletes")
	for runner in screen.pitch.runners:
		check_eq(runner.sheets.size(), 3, "Body, jersey and hair")
		check_eq(runner.position, runner.position.round(), "Whole-pixel shoes")
	for target: Control in screen.get_node("Touch").get_children():
		check(target.is_visible_in_tree() and target.size.x >= 44 and target.size.y >= 44, "Touch " + target.name)
	check(screen.hud.banner().contains("3"), "Countdown")
	screen.pause()
	check(screen.menu.visible and not screen.get_node("Touch").visible, "Pause clears touch")
	for target: String in ["%Resume", "%HowTo", "%Settings", "%Leave"]:
		var button := screen.menu.get_node(target) as Button
		check(button.is_visible_in_tree() and button.size.y >= 44, "Full pause action " + target)
	check_eq(screen.menu.get_node("%Leave").text, "Rời trận", "Pause leave label")
	var settings := record(screen.settings_requested)
	screen.menu.get_node("%Settings").pressed.emit()
	check_eq(settings.size(), 1, "Settings is still connected")
	screen.menu.get_node("%HowTo").pressed.emit()
	var count := sent.size()
	await tap_action(&"fives_switch")
	check(screen.guide.visible and not screen.menu.visible, "Touch controls guide over pause")
	check(screen.guide.get_node("%AndroidColumns").is_visible_in_tree(), "Touch instructions")
	check(sent.size() > count and not FivesRules.Key.SWITCH in sent, "Online sends neutral commands while reading")
	await tap_action(&"pause")
	check(screen.menu.visible and not screen.guide.visible, "Esc returns to pause")
	screen.resume()
	await tap_action(&"fives_switch")
	check(FivesRules.Key.SWITCH in sent, "Switch sent")
	screen.pause()
	screen.menu.get_node("%HowTo").pressed.emit()
	screen.finish({"reason": "", "score": [1, 2], "winner": 1, "my_team": 1})
	check(not screen.guide.visible, "Result replaces the guide at full time")
	check_eq(screen.menu.get_node("Center/Card/Rows/Title").text, "Thắng!", "Winning result")
	check(not screen.get_node("Touch").visible and screen.menu.visible, "Results cover controls")
	screen.queue_free()


func _offline() -> void:
	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var flow := FootballWiring.new(ModeController.new(), host)
	check(flow.open(&"loc_football_pitch"), "Local football menu")
	flow.screen.get_node("%Team").pressed.emit()
	for level: StringName in MatchEntry.LEVELS:
		var menu := flow.screen as FootballModeMenu
		check(menu.get_node("%Coop").disabled and not menu.get_node("%Solo").disabled, "Solo is always available")
		menu.pick_fives_level(level)
		menu.get_node("%Solo").pressed.emit()
		var field := flow.screen as FivesScreen
		check(field != null and not flow.is_online_match(), "Offline team match")
		if field == null:
			break
		var game := field.client.game
		check_eq(game.difficulty, level, "Selected opponent")
		check(field.hud.banner().contains("3"), "Local countdown without a server")
		field.set_touch_enabled(false)
		field.get_node("PauseButton").pressed.emit()
		field.menu.get_node("%HowTo").pressed.emit()
		await ticks(3)
		check(field.guide.get_node("Panel/Rows/Columns").is_visible_in_tree(), "Keyboard instructions")
		field.guide.get_node("%Back").pressed.emit()
		check(field.menu.visible and field.menu.get_node("%HowTo").has_focus(), "Back restores the active action")
		check_eq(game.countdown, FivesMatch.COUNTDOWN, "Pause freezes the local game")
		check(not field.menu.get_node("%OnlineNote").visible, "No online warning")
		field.resume()
		game.countdown = 0
		game.ticks_left = 1
		game.score[0] = 2
		await ticks(3)
		check(field.finished and field.menu.visible, "Full time")
		check_eq(game.score, [2, 0], "Local score kept")
		field.menu.get_node("%Leave").pressed.emit()
		check_eq((flow.screen as FootballModeMenu).fives_level, level, "Same difficulty on return")
		check(flow.screen.get_node("%Solo").has_focus(), "Return to the team form after solo play")
	flow.close()
	check(flow.modes.is_exploring(), "Campus controls released")
	var lifetime: WeakRef = weakref(flow)
	flow = null
	await ticks(2)
	check(lifetime.get_ref() == null, "The closed football menu releases its controller")
	host.queue_free()


func _lessons() -> void:
	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var flow := FootballWiring.new(ModeController.new(), host)
	flow.open(&"loc_football_pitch", FootballModeMenu.Page.TEAM)
	(flow.screen as FootballModeMenu).pick_fives_level(&"hard")
	flow.screen.get_node("%Learn").pressed.emit()
	for attempt in 2:
		var field := flow.screen as FivesScreen
		if field == null or field.client.practice == null:
			check(false, "Learn starts a local five-a-side lesson")
			break
		var lesson := field.client.practice
		check_eq(lesson.stage, FivesPractice.Stage.DRIBBLE, "Starts fresh")
		field.set_touch_enabled(attempt == 1)
		field.pause()
		field.menu.get_node("%HowTo").pressed.emit()
		var before := field.client.tick
		await ticks(3)
		check_eq(field.client.tick, before, "Lesson waits while reading controls")
		field.guide.get_node("%Back").pressed.emit()
		field.resume()
		await _lesson_input(field, "Stick", &"move_right", 30)
		await ticks(44)
		check_eq(lesson.stage, FivesPractice.Stage.PASS, "Dribble completed with real movement")
		await _lesson_input(field, "Pass", &"fives_pass")
		await ticks(72)
		check_eq(lesson.stage, FivesPractice.Stage.SWITCH, "Pass received")
		await _lesson_input(field, "Switch", &"fives_switch")
		await ticks(46)
		check_eq(lesson.stage, FivesPractice.Stage.SHOOT, "Switch accepted")
		await _lesson_input(field, "Shoot", &"fives_shoot")
		await ticks(65)
		check(field.finished and field.menu.visible, "Lesson result")
		check_eq(field.menu.get_node("%Resume").text, "Đấu máy · Khó", "Can start the selected level")
		field.menu.get_node("%HowTo" if attempt == 0 else "%Resume").pressed.emit()
	if flow.screen is FivesScreen:
		var match_view := flow.screen as FivesScreen
		check(match_view.client.practice == null and match_view.client.game.difficulty == &"hard", "Lesson to solo match")
		match_view.leave_requested.emit()
		check(flow.screen is FootballModeMenu and flow.screen.get_node("%Learn").is_visible_in_tree(), "Return to team form")
	flow.close()
	host.queue_free()
	await ticks(2)


func _lesson_input(field: FivesScreen, control: String, action: StringName, frames: int = 3) -> void:
	if not field.hud.touch:
		TouchInput.set_action(action, true)
		await ticks(frames)
		TouchInput.set_action(action, false)
		return
	var target := field.get_node("Touch/" + control) as Control
	var point := target.get_global_rect().get_center()
	if control == "Stick":
		point.x += 30
	for down: bool in [true, false]:
		var finger := InputEventScreenTouch.new()
		finger.pressed = down
		finger.position = root.get_final_transform() * point
		Input.parse_input_event(finger)
		await ticks(frames if down else 1)


func _keeper_poses() -> void:
	var field := (load(FootballWiring.FIVES_MATCH) as PackedScene).instantiate() as FivesScreen
	root.add_child(field)
	field.set_touch_enabled(true)
	var local := FivesClient.new({"mode": FivesRules.SOLO, "difficulty": &"normal"})
	field.start(local)
	var game := local.game
	game.countdown = 0
	var action := field.get_node("Touch/Pass") as TouchActionButton
	var shoot := field.get_node("Touch/Shoot") as TouchActionButton
	for tick in 5:
		field._physics_process(0.0)
	for side in 2:
		var keeper := side * FivesRules.PER_TEAM
		var facing := 1 - 2 * side
		var player := field.pitch.runners[keeper]
		check(player.transform.x.x * facing > 0, "Backpedalling keeper faces the pitch")
		game.receive(keeper)
		field._physics_process(0.0)
		check_eq(player.stance, &"steal", "Keeper reaches for the save")
		var reach := field.hud.ball_center
		for tick in 10:
			field._physics_process(0.0)
		check_eq(player.stance, &"fake", "Ball tucked at the chest")
		var hand := field.hud.ball_center
		check((hand.x - player.position.x) * facing > 0 and hand.y < player.position.y - 12, "Held in front above the feet")
		check(absf(hand.x - player.position.x) < absf(reach.x - player.position.x) and hand.y < reach.y, "Pull the shot in")
		check(not action.is_processing_input() and not shoot.is_processing_input(), "No touch tackle or shot during a catch")
		field.pause()
		field._physics_process(0.0)
		check_eq(game.hold_ticks, 11, "Solo pause freezes a catch")
		field.resume()
		for tick in FivesMatch.KEEPER_HOLD - 11:
			field._physics_process(0.0)
		check_eq(player.stance, &"steal", "Throw with arms, not a foot strike")
		check(action.is_processing_input() and shoot.is_processing_input(), "Restore both actions on release")
		check(field.hud.ball_center.y < FivesPitch.ORIGIN.y + local.ball.y - 8, "Throw starts above the grass")
		for tick in FivesMatch.RELEASE:
			field._physics_process(0.0)
		check_eq(field.hud.ball_center, FivesPitch.ORIGIN + local.ball.round() - Vector2(0, 4), "Throw comes down to the turf")
		game.kickoff(1 - side)
		field._physics_process(0.0)
		check(player.transform.x.x * facing > 0, "Reset facing after a goal")
		game.countdown = 0
	game.receive(5)
	var remote := FivesClient.new({"round_id": 3, "seat": 1, "tick": 42}, FivesSnapshot.pack(game))
	field.start(remote)
	check(field.hud.ball_center.y < field.pitch.runners[5].position.y - 12, "Rejoining sees the saved ball in hand")
	field.queue_free()
