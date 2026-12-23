extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pingpong_prototype_test.gd
## The table-tennis playtest scene and its match screen (PD-104), through the real input pipeline: the setup card,
## the 3D layer's size, the paddle under the mouse, a serve by a swipe, the computer's return, the pause (button, Esc,
## a window that loses focus) with the arrow shown again, a finger (the paddle above it, staying when it lifts, a
## second finger and emulated events left out), the end of a match with its summary and a second match.

const SCENE := "res://scenes/minigames/pingpong/prototype.tscn"
const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")

var scene: PingpongPrototype
var screen: PingpongScreen


func run_tests() -> void:
	scene = (load(SCENE) as PackedScene).instantiate() as PingpongPrototype
	root.add_child(scene)
	screen = scene.screen
	await ticks(2)
	await _test_setup()
	await _test_paddle_and_serve()
	await _test_pause()
	await _test_finger()
	await _test_finish_and_replay()
	await _test_mobile_web_serve()
	check(true, "Ran to the end")


## A point of the 640 x 360 screen as the window reports it.
func _window(point: Vector2) -> Vector2:
	return root.get_final_transform() * point


func _mouse(point: Vector2, device: int = 0) -> void:
	var event := InputEventMouseMotion.new()
	event.device = device
	event.position = _window(point)
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _touch(point: Vector2, pressed: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = _window(point)
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(point: Vector2, index: int = 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _window(point)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## The canvas pixel of the ball.
func _ball() -> Vector2:
	return screen.camera.project(screen.game.sim.position)


## Swipes the mouse from under the waiting ball up through it; true when the serve went off.
func _serve(step: float = 9.0) -> bool:
	var from := _ball() + Vector2(0.0, 110.0)
	_mouse(from)
	await ticks(8)
	for move in 40:
		_mouse(Vector2(_ball().x, from.y - step * move))
		await ticks(1)
		if screen.game.phase != PingpongMatch.Phase.SERVE:
			return true
	return false


func _test_setup() -> void:
	check_eq(screen.page, PingpongScreen.Page.IDLE, "The playtest opens on its setup card")
	check((scene.get_node("%Setup") as Control).is_visible_in_tree() and scene.rival.item_count == 3, "With three levels to pick")
	check(not screen.hud.visible, "And no HUD yet")
	var stage := screen.stage
	check(stage.viewport.own_world_3d and stage.viewport.gui_disable_input, "The court is a 3D world of its own that takes no input")
	check_eq(stage.viewport.size, PingpongStage.pixels_for(PingpongStage.scale_for(root.size, screen.camera.view.pixel_scale_max)),
			"On the game's pixel grid, at the scale the window shows the game at")
	check(stage.court.camera.current and is_equal_approx(stage.court.camera.fov, screen.camera.view.fov), "Seen by the scene's camera")
	check(stage.court.paddles.size() == 2 and stage.court.ball != null, "With a ball and two paddles")
	check(stage.court.find_children("*", "Light3D", true, false).is_empty(), "No light in the court")


func _test_paddle_and_serve() -> void:
	# A seed with which the computer reaches the first serve: with others it misses it, which is its level at work.
	scene.next_seed = 1
	scene.rival.select(1)
	scene.start()
	await ticks(2)
	check(screen.page == PingpongScreen.Page.LIVE and screen.hud.visible, "Vào trận starts a match")
	check(screen.hud.status() == "" and screen.hud.serve_is_mine(), "The HUD has no line of words: a dot marks the player's serve")
	var plate := (screen.hud.get_node("ScorePlate") as Control).get_global_rect()
	check(plate.size.x <= 120.0 and plate.size.y <= 32.0, "The score plate is small (%s)" % plate.size)
	check_eq(screen.game.server, 0, "The player serves first")
	_mouse(Vector2(200, 300))
	await ticks(3)
	var paddle := screen.game.paddles[0]
	check(screen.camera.project(paddle.position).distance_to(Vector2(200, 300)) < 1.0, "The paddle of the match is under the mouse")
	check(screen.camera.project(screen.stage.court.paddles[0].position).distance_to(Vector2(200, 300)) < 1.0, "And so is the one drawn")
	# The camera sways with the waiting ball, which moves the paddle under a still pointer a little.
	check(paddle.velocity.length() < 0.5, "Coming onto the court is not a swing (%s)" % paddle.velocity)
	check(screen.arrow_hidden, "The arrow is hidden while it is the paddle")
	var ball_x := screen.game.sim.position.x
	check(ball_x < -0.2 and ball_x >= -PARAMS.serve_reach_x, "The waiting ball follows the paddle to the side (%.2f)" % ball_x)
	_mouse(Vector2(320, 300))
	await ticks(30)
	check_eq(screen.game.phase, PingpongMatch.Phase.SERVE, "A paddle that waits does not serve")
	check(await _serve(), "A swipe through the ball serves it")
	check(screen.game.sim.velocity.z < -2.0, "Toward the far half (%s)" % screen.game.sim.velocity)
	check_eq(screen.hud.status(), "", "Nothing is written under the score in a rally")
	var returned := false
	# The ball as drawn is on the path between the places of its last ticks, never ahead of the match.
	var trail: Array[float] = [screen.game.sim.position.z]
	var drawn_between := true
	var reached := false
	for tick in 240:
		await physics_frame
		await process_frame
		trail.append(screen.game.sim.position.z)
		var recent := trail.slice(-4)
		var drawn := screen.stage.court.ball.position.z
		# (The frame's drawing comes after this wake-up, so the picture is a frame old: four ticks cover it.)
		if trail.size() >= 4:
			drawn_between = drawn_between and drawn <= float(recent.max()) + 0.001 and drawn >= float(recent.min()) - 0.001
		returned = returned or screen.game.stats[1].strokes > 0
		if returned:
			var ball := screen.game.sim.position
			var apart := ball.distance_to(screen.game.paddles[1].position)
			reached = apart < 0.05 or ball.distance_to(screen.game.paddles[1].position + screen._reach) < apart
		if returned or screen.game.phase == PingpongMatch.Phase.POINT:
			break
	check(drawn_between, "The ball is drawn between its ticks")
	check(returned, "The computer returns a plain serve")
	check(reached and screen._reach.length() <= PingpongScreen.REACH, "Its paddle is drawn reaching for the ball (%.2f m)" % screen._reach.length())
	check(float(screen.readout.stroke_speed) > 2.0 and int(screen.readout.rally) >= 1, "The readout has the stroke's numbers (%s)" % [screen.readout])
	check(absf(screen.camera.eye.x) < absf(screen.game.sim.position.x) + 0.3, "The camera sways with the ball")


func _test_pause() -> void:
	var at := screen.game.tick
	(screen.get_node("%Pause") as Button).pressed.emit()
	await ticks(5)
	check(screen.page == PingpongScreen.Page.PAUSED and screen.game.tick == at, "Dừng stops the match")
	check(not screen.arrow_hidden, "And shows the arrow again")
	var pause := screen.find_children("*", "VersusPause", true, false)[0] as VersusPause
	check(pause.is_visible_in_tree(), "With the shared pause card")
	pause.resume_requested.emit()
	await ticks(3)
	check(screen.page == PingpongScreen.Page.LIVE and screen.game.tick > at, "Tiếp tục plays on")
	var esc := InputEventAction.new()
	esc.action = &"pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	await ticks(2)
	check_eq(screen.page, PingpongScreen.Page.PAUSED, "Esc pauses")
	esc = InputEventAction.new()
	esc.action = &"pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	await ticks(2)
	check_eq(screen.page, PingpongScreen.Page.LIVE, "And Esc again plays on")
	screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await ticks(2)
	check_eq(screen.page, PingpongScreen.Page.PAUSED, "A window that loses focus pauses")
	_mouse(Vector2(100, 120))
	screen.resume()
	await ticks(2)
	# (The camera's sway moves the paddle under a still pointer a little, as above.)
	var after_pause := screen.game.paddles[0].velocity
	check(after_pause.length() < 0.5, "Wherever the pointer went meanwhile, playing on is not a swing (%s)" % after_pause)


func _test_finger() -> void:
	var pause_button := screen.get_node("%Pause") as Button
	var desktop_rect := pause_button.get_global_rect()
	screen.touch_enabled = true
	check_eq(screen.stage.max_scale, screen.camera.view.pixel_scale_touch, "A touch screen caps the 3D layer's scale")
	_touch(Vector2(400, 300), true)
	await ticks(3)
	var lifted := Vector2(400, 300 - screen.camera.view.touch_lift)
	var paddle := screen.game.paddles[0]
	check(screen.camera.project(paddle.position).distance_to(lifted) < 1.0, "The paddle sits above the finger")
	check(paddle.velocity.length() < 0.5, "A finger coming down is not a swing (%s)" % paddle.velocity)
	_drag(Vector2(420, 280))
	await ticks(3)
	check(paddle.velocity.length() > 0.0 and screen.camera.project(paddle.position).distance_to(lifted + Vector2(20, -20)) < 1.0, "It follows the finger")
	_touch(Vector2(100, 100), true, 1)
	_drag(Vector2(100, 100), 1)
	await ticks(3)
	check(screen.camera.project(paddle.position).distance_to(lifted + Vector2(20, -20)) < 1.0, "A second finger does not take it")
	_touch(Vector2(100, 100), false, 1)
	_touch(Vector2(420, 280), false)
	await ticks(3)
	check(screen.camera.project(paddle.position).distance_to(lifted + Vector2(20, -20)) < 1.0, "It stays when the finger lifts")
	var emulated := InputEventMouseMotion.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	emulated.position = _window(Vector2(50, 50))
	emulated.global_position = emulated.position
	Input.parse_input_event(emulated)
	Input.flush_buffered_events()
	await ticks(3)
	check(screen.camera.project(paddle.position).distance_to(lifted + Vector2(20, -20)) < 1.0, "A mouse made up from the touch is left out")
	var insets := {"left": 0.0, "top": 10.0, "right": 30.0, "bottom": 0.0}
	screen.apply_safe_area(insets)
	screen.apply_safe_area(insets)
	var pause_at := pause_button.get_global_rect()
	check(pause_at.size.x >= 50.0 and pause_at.size.y >= 50.0 and pause_button.text == "II",
			"Table tennis shows the II pause button with a 50 px touch target")
	check_eq(pause_at.position, desktop_rect.position + Vector2(-30.0, 10.0), "Dừng avoids the cutout without accumulating offsets")
	await ticks(1)
	var down := pause_at.end - Vector2(4.0, 4.0)
	_touch(down, true)
	_touch(down, false)
	await ticks(2)
	check(screen.page == PingpongScreen.Page.PAUSED, "A finger at the lower edge of Dừng opens the shared pause")
	screen.resume()
	_touch(Vector2(400, 280), true)
	await ticks(2)
	check_eq(screen.pad.finger, 0, "A finger controls the paddle before the app loses focus")
	screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(screen.page == PingpongScreen.Page.PAUSED and screen.pad.finger == PingpongPointer.NONE,
			"Losing focus releases the finger before the app suspends")
	screen.resume()
	_touch(Vector2(420, 260), true, 1)
	check_eq(screen.pad.finger, 1, "A new touch controls the paddle on return")
	_touch(Vector2(420, 260), false, 1)
	_touch(Vector2(400, 280), false)
	screen.touch_enabled = false
	screen.apply_safe_area({})
	check_eq(pause_button.get_global_rect(), desktop_rect, "Dừng restores its desktop rectangle")


func _test_finish_and_replay() -> void:
	screen.hud.show_point(true, PingpongMatch.WINNER)
	check(screen.hud.flashing and screen.hud.status() == PingpongHud.POINT_MINE, "A point lights the score up and says who scored")
	var summaries := record(screen.match_finished)
	var ended := screen.game
	ended.score[0] = PARAMS.points_to_win - 1
	ended.score[1] = 0
	# The next point decides: let the computer lose it by leaving the ball (its paddle cannot be told, so give up).
	ended.forfeit(1)
	await ticks(maxi(PingpongScreen.FINISH_TICKS, GameFeel.hold_frames()) + 5)
	check_eq(screen.page, PingpongScreen.Page.RESULT, "A finished match goes to the result")
	check_eq(summaries.size(), 1, "And is reported once")
	var summary: Dictionary = summaries[0][0]
	check(summary.winner == 0 and summary.my_team == 0 and summary.difficulty == "normal" and summary.mode == "npc_1v1",
			"With the winner, the seat and the level (%s)" % [summary])
	check(summary.stats.has("strokes") and summary.opponent_stats.has("strokes") and summary.score.size() == 2, "The score and both seats' numbers")
	check((scene.get_node("%Break") as Control).is_visible_in_tree() and (scene.get_node("%BreakHeading") as Label).text == "Thắng!",
			"The card says who won")
	check(not screen.arrow_hidden, "The arrow is back")
	(scene.get_node("%Replay") as Button).pressed.emit()
	await ticks(3)
	check(screen.page == PingpongScreen.Page.LIVE and screen.game != ended and screen.game.score == [0, 0], "Đấu lại starts a new match")
	screen.pause()
	var pause := screen.find_children("*", "VersusPause", true, false)[0] as VersusPause
	pause.leave_requested.emit()
	await ticks(2)
	check(screen.page == PingpongScreen.Page.IDLE and (scene.get_node("%Setup") as Control).is_visible_in_tree(), "Rời trận goes back to the setup card")


## Chromium on Android sends mouse motion (device 32) before each drag, in addition to the emulated mouse.
func _test_mobile_web_serve() -> void:
	screen.touch_enabled = true
	scene.start()
	await ticks(2)
	var point := _ball() + Vector2(0, 110 + screen.pad.touch_lift)
	_touch(point, true, 1)
	await ticks(3)
	check_eq(screen.game.phase, PingpongMatch.Phase.SERVE, "Putting a finger down does not serve")
	for step in 16:
		point.y -= 9.0
		_mouse(point, 32)
		_mouse(point, InputEvent.DEVICE_ID_EMULATION)
		_drag(point, 1)
		await ticks(1)
		if screen.game.phase == PingpongMatch.Phase.RALLY:
			break
	check(screen.game.phase == PingpongMatch.Phase.RALLY and screen.game.sim.velocity.z < 0.0,
			"A continuous finger swipe serves through the browser's extra mouse events")
	_touch(point, false, 1)
	_mouse(Vector2(250, 270))
	check(not screen.pad.touch and screen.pad.at.is_equal_approx(Vector2(250, 270)), "The mouse can take over after release")
