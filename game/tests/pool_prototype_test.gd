extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pool_prototype_test.gd
## The pool playtest scene and its match screen (PD-102), through the real input pipeline: the setup card, the cue
## ball in hand on the break, aiming with the mouse (a tap, a drag, the wheel), no key plays, the aiming guide, the power bar
## (a pull plays the shot, a short one and a lost pointer do not), the spin picker, the computer's turn, the pause,
## the controls page, the sounds of a break, the end of a game, the stars kept on this device, a second game, and
## practice alone (no turn, no end, Xếp lại bàn).

const SCENE := "res://scenes/minigames/pool/prototype.tscn"
const TEST_SETTINGS := "user://test_pool_prototype_settings.cfg"

var scene: PoolPrototype
var screen: PoolScreen


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	scene = (load(SCENE) as PackedScene).instantiate() as PoolPrototype
	root.add_child(scene)
	screen = scene.screen
	screen.settings_path = TEST_SETTINGS
	await ticks(2)
	await _test_setup()
	_test_ball_markings()
	await _test_cue_ball_in_hand()
	await _test_aiming()
	await _test_mouse_only()
	await _test_power_bar()
	await _test_effects()
	await _test_computer_turn()
	await _test_pause()
	await _test_finish_and_replay()
	await _test_practice()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	check(true, "Ran to the end")


## A point of the 640 x 360 screen as the window reports it.
func _window(point: Vector2) -> Vector2:
	return root.get_final_transform() * point


func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = _window(point)
	event.global_position = event.position
	Input.parse_input_event(event)
	await ticks(1)


func _mouse_to(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = _window(point)
	event.global_position = event.position
	Input.parse_input_event(event)
	await ticks(1)


func _wheel(point: Vector2, up: bool) -> void:
	# A notch of a wheel is a press and a release.
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		event.pressed = pressed
		event.position = _window(point)
		event.global_position = event.position
		Input.parse_input_event(event)
		await ticks(1)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


## Where a point of the table is on the screen.
func _on_screen(table_point: Vector2) -> Vector2:
	return screen.table_view.get_global_transform() * table_point


func _cue() -> Vector2:
	return screen.game.sim.pos[PoolSim.CUE]


## Lets the balls come to rest and the next turn begin.
func _settle(limit: int = 2400) -> void:
	for i in limit:
		if screen.game.phase == PoolMatch.Phase.AIM or screen.game.phase == PoolMatch.Phase.FINISHED:
			return
		await ticks(1)


func _test_setup() -> void:
	check((scene.get_node("%Shade") as Control).visible and (scene.get_node("%Setup") as Control).visible, "The setup card shows first")
	check_eq(screen.page, PoolScreen.Page.IDLE, "No match runs behind the setup card")
	check(not screen.hud.visible and not screen.power_bar.visible, "The HUD and the power bar wait for a match")
	check_eq(scene.rival.item_count, 4, "Three rivals to pick from, and practice alone")
	scene.rival.select(1)
	scene.next_seed = 7
	(scene.get_node("%Start") as Button).pressed.emit()
	await ticks(2)
	check(not (scene.get_node("%Shade") as Control).visible, "Vào trận hides the card")
	check_eq(screen.page, PoolScreen.Page.LIVE, "The match is live")
	check_eq(screen.level.level_id, &"normal", "The chosen level plays")
	check_eq((screen.get_node("%NameLeft") as Label).text, "Bạn", "The player's name is on the left")
	check_eq((screen.get_node("%NameRight") as Label).text, screen.level.rival_name, "The rival's name is on the right")
	check((screen.get_node("%FaceLeft") as TextureRect).texture != null and (screen.get_node("%FaceRight") as TextureRect).texture != null,
			"Both heads are on the strip")
	check(screen.my_turn() and screen.game.breaking and screen.game.in_hand, "The player breaks, with the cue ball in hand")
	check(screen.hud.tray_of(0).is_empty() and screen.hud.tray_of(1).is_empty(), "No group on an open table")
	check(screen.table_view.frame_rect().position.y >= 24.0, "The table stands clear of the strip")
	check(screen.table_view.frame_rect().end.y <= (screen.get_node("%Status") as Control).position.y + 2.0, "The status line is under the table")
	check(not screen.table_view.frame_rect().intersects(screen.power_bar.get_global_rect()), "The power bar is beside the table")
	check(not screen.table_view.frame_rect().intersects(screen.spin_picker.get_global_rect()), "The spin picker is beside the table")


func _test_ball_markings() -> void:
	check(PoolBallArt.caps(PoolSim.CUE).is_empty(), "The cue ball stays plain")
	var eight := PoolBallArt.caps(PoolSim.EIGHT)
	for ball in range(1, PoolSim.EIGHT):
		var solid := PoolBallArt.caps(ball)
		var stripe := PoolBallArt.caps(ball + 8)
		check(solid.size() == 1 and sin(solid[0][1]) > 0.0 and sin(solid[0][1]) <= 1.0 / 3.0,
				"The spot on solid %d spans at most a third of the coloured disc" % ball)
		check(stripe.size() == 2 and solid[0][1] < eight[0][1] and eight[0][1] < stripe[0][1],
				"The 8 keeps a larger spot and stripe %d has two broad white ends" % (ball + 8))


func _test_cue_ball_in_hand() -> void:
	check(screen.hud.status().contains("Bi cái trong tay") and screen.hud.status().contains("vạch đầu bàn"),
			"The status line says the cue ball is in hand behind the head string")
	check(screen.table_view.hand_ring, "A ring marks the cue ball that may be picked up")
	var table := screen.game.table
	var from := _cue()
	await _mouse(_on_screen(from), true)
	await _mouse_to(_on_screen(Vector2(60.0, 60.0)))
	check(_cue().distance_to(Vector2(60.0, 60.0)) < 1.0, "Dragging the cue ball moves it")
	await _mouse_to(_on_screen(Vector2(300.0, 150.0)))
	check(_cue().x <= table.head_x() + 0.01, "On the break it stays behind the head string")
	check(absf(_cue().y - 150.0) < 1.0, "It follows the pointer along the string")
	await _mouse_to(_on_screen(Vector2(-40.0, -40.0)))
	check(table.holds(_cue()), "It stays on the surface")
	await _mouse_to(_on_screen(Vector2(table.head_x() - 20.0, table.height * 0.5)))
	await _mouse(_on_screen(Vector2(table.head_x() - 20.0, table.height * 0.5)), false)
	check(_cue().distance_to(Vector2(table.head_x() - 20.0, table.height * 0.5)) < 1.0, "It is put down where the pointer let go")
	check_eq(screen.game.shot_no, 0, "Moving the cue ball plays no shot")


func _test_aiming() -> void:
	var table := screen.game.table
	var cue := _cue()
	# A tap points the cue at it.
	var target := Vector2(cue.x + 100.0, cue.y - 100.0)
	await _mouse(_on_screen(target), true)
	await _mouse(_on_screen(target), false)
	check(absf(angle_difference(screen.aim, -PI / 4.0)) < 0.01, "A tap on the table points the cue there")
	check(absf(angle_difference(screen.table_view.aim, screen.aim)) < 0.001, "The cue on the table follows the aim")
	check(screen.table_view.stick_shown, "The cue is on show while aiming")
	# A drag turns the cue by the angle the pointer goes around the cue ball.
	var before := screen.aim
	var start := cue + Vector2(120.0, 0.0)
	await _mouse(_on_screen(start), true)
	await _mouse_to(_on_screen(cue + Vector2(120.0, 0.0).rotated(0.05)))
	await _mouse_to(_on_screen(cue + Vector2(120.0, 0.0).rotated(0.1)))
	await _mouse(_on_screen(cue + Vector2(120.0, 0.0).rotated(0.1)), false)
	check(absf(angle_difference(before + 0.1, screen.aim)) < 0.02, "A drag turns the cue by the angle the pointer went round")
	# The guide: at the rack it finds a ball.
	screen.aim = (table.foot_spot() - cue).angle()
	await ticks(2)
	var guide := screen.table_view.guide
	check(guide.shown and int(guide.contact.kind) == PoolAim.Kind.BALL, "Aimed at the rack the guide finds a ball")
	check(guide.legal, "On the break every ball may be met")
	check(guide.lengths().x > 20.0, "A full hit shows a long line for the struck ball")
	check_eq(guide.reach, screen.level.guide, "The guide's reach is the level's")
	check((load(PoolScreen.LEVEL_PATH % "easy") as PoolAIParams).guide > (load(PoolScreen.LEVEL_PATH % "hard") as PoolAIParams).guide,
			"The guide is longer against the easy level than against the hard one")
	screen.aim = PI * 0.5
	await ticks(2)
	check(int(guide.contact.kind) == PoolAim.Kind.CUSHION, "Aimed at a rail the guide ends on the cushion")
	check_eq(guide.lengths(), Vector2.ZERO, "No ball, no short lines")
	check_eq(screen.game.aim_angle, PoolShot.TURN / 4, "The match knows where the cue points")


func _test_mouse_only() -> void:
	# The wheel over the table is the fine aim.
	var over := _on_screen(Vector2(200.0, 60.0))
	var before := screen.aim
	await _wheel(over, true)
	check(absf(angle_difference(before, screen.aim) - PoolScreen.WHEEL_STEP) < 0.0001, "A notch of the wheel turns the cue a little")
	await _wheel(over, false)
	await _wheel(over, false)
	check(absf(angle_difference(before, screen.aim) + PoolScreen.WHEEL_STEP) < 0.0001, "and the other way down")
	# No key plays: the keys the game had (A D W S, J, Space, K, L, Shift) and the arrows.
	before = screen.aim
	var cue := _cue()
	var keys: Array[Key] = [KEY_A, KEY_D, KEY_W, KEY_S, KEY_J, KEY_SPACE, KEY_K, KEY_L, KEY_SHIFT, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
	for code in keys:
		_key(code, true)
		await ticks(4)
		_key(code, false)
		await ticks(1)
	await ticks(PoolScreen.STROKE_TICKS + 2)
	check_eq(screen.aim, before, "No key turns the cue")
	check_eq(screen.game.shot_no, 0, "No key plays a shot")
	check_eq(screen.spin_picker.spin, Vector2.ZERO, "No key moves the tip")
	check_eq(_cue(), cue, "No key moves the cue ball")
	check(screen.table_view.stick_shown and screen.my_turn(), "The cue stays on show, the turn is the player's")
	# The mouse on the picker.
	var picker := screen.spin_picker.get_global_rect()
	await _mouse(picker.get_center() + Vector2(0.0, -12.0), true)
	check(screen.spin_picker.spin.y > 0.4 and absf(screen.spin_picker.spin.x) < 0.05, "A press above the picker's middle asks for follow")
	await _mouse_to(picker.get_center() + Vector2(-60.0, 0.0))
	check(absf(screen.spin_picker.spin.length() - 1.0) < 0.001 and screen.spin_picker.spin.x < 0.0, "A drag past the edge stays on the circle")
	await _mouse(picker.get_center() + Vector2(-60.0, 0.0), false)
	await _mouse(picker.get_center(), true)
	await _mouse(picker.get_center(), false)
	check(screen.spin_picker.spin.length() < 0.05, "A second quick press puts the tip back in the middle")
	await ticks(30)


func _test_power_bar() -> void:
	var table := screen.game.table
	screen.aim = (table.foot_spot() - _cue()).angle()
	var bar := screen.power_bar.get_global_rect()
	var top := Vector2(bar.get_center().x, bar.position.y + 20.0)
	# A short pull is a change of mind.
	await _mouse(top, true)
	await _mouse_to(top + Vector2(0.0, 4.0))
	await _mouse(top + Vector2(0.0, 4.0), false)
	await ticks(PoolScreen.STROKE_TICKS + 2)
	check_eq(screen.game.shot_no, 0, "A pull too short to mean it plays no shot")
	# A pointer that is lost plays nothing.
	await _mouse(top, true)
	await _mouse_to(top + Vector2(0.0, 120.0))
	check(screen.power_bar.shown > 0.4, "The bar follows the pull")
	check(screen.table_view.pull > 0.4, "and the cue on the table draws back with it")
	screen.power_bar.cancel()
	await _mouse(top + Vector2(0.0, 120.0), false)
	await ticks(PoolScreen.STROKE_TICKS + 2)
	check_eq(screen.game.shot_no, 0, "A pull whose pointer was taken away plays no shot")
	check_eq(screen.power_bar.shown, 0.0, "and the bar is back at rest")
	# A real pull.
	screen.spin_picker.spin = Vector2(0.0, 0.5)
	await _mouse(top, true)
	await _mouse_to(top + Vector2(0.0, 150.0))
	await _mouse_to(top + Vector2(0.0, 400.0))
	check_eq(screen.power_bar.shown, 1.0, "The pull stops at full power")
	var events := record(screen.game.event)
	await _mouse(top + Vector2(0.0, 400.0), false)
	check(not screen.my_turn(), "Once let go the stroke is on its way: no second shot")
	check_eq(screen.game.shot_no, 0, "The cue goes through the ball first")
	await ticks(PoolScreen.STROKE_TICKS + 1)
	check_eq(screen.game.shot_no, 1, "then the shot is played")
	check_eq(screen.game.phase, PoolMatch.Phase.MOVING, "and the balls run")
	check(events.size() > 0 and events[0][0] == &"shot" and events[0][2] == PoolShot.POWER_MAX, "at the power of the pull")
	var sim := screen.game.sim
	check(sim.roll[PoolSim.CUE].dot(sim.vel[PoolSim.CUE]) > 0.0 and sim.roll[PoolSim.CUE].length() > sim.vel[PoolSim.CUE].length() * 0.4,
			"with the picker's follow on the cue ball")
	check_eq(screen.spin_picker.spin, Vector2.ZERO, "The picker goes back to the middle for the next shot")
	check(not screen.power_bar.enabled and not screen.spin_picker.enabled, "The bar and the picker rest while the balls run")
	check(not screen.table_view.stick_shown and not screen.table_view.guide.shown, "The cue and the guide are put away")
	check(screen.table_view.is_following(), "while the stroke goes on through the ball")
	var aim := screen.aim
	await _wheel(_on_screen(Vector2(200.0, 60.0)), true)
	check_eq(screen.aim, aim, "The wheel does nothing while the balls run")
	var moved := false
	var most := 0
	for i in 20:
		await ticks(1)
		if screen.table_view.ball_at(1) != table.rack_places()[0]:
			moved = true
		most = maxi(most, screen.table_view.fx.count())
	check(moved, "The balls on the table move with the match")
	check(not screen.table_view.is_following(), "The stroke has ended")
	check(most > 3 and most <= PoolFx.MOST + PoolSim.BALLS, "The break stirs up streaks, rings and chalk, and never more than their most (%d)" % most)
	await _settle()
	check(screen.game.sim.is_at_rest(), "The break comes to rest")
	await ticks(PoolFx.LIFE.max() + PoolFx.TRAIL)
	check_eq(screen.table_view.fx.count(), 0, "and nothing it stirred up is left on the table")
	var heard := screen.audio.played
	check(heard.has(&"cue") and heard.has(&"ball_hard") and heard.has(&"cushion"), "The stroke, the rack breaking and the cushions were heard")
	check(heard.find(&"cue") < heard.find(&"ball_hard"), "the stroke first")
	check(screen.tick_usec > 0, "The screen times its ticks for the playtest's readout")


## The parts of the table's drawing that a match cannot be waited for: less motion, a hit-stop on a pot, the marks of
## the balls to play, and the cue ball put down over another ball.
func _test_effects() -> void:
	var view := screen.table_view
	var sim := PoolSim.new(screen.game.table, PoolMatch.PARAMS)
	var hits := PackedInt32Array([PoolSim.HIT_BALL, 0, 1, 900, PoolSim.HIT_CUSHION, 1, 0, 900, PoolSim.HIT_POCKET, 1, 2, 300])
	view.fx.clear()
	view.fx.meet(hits, sim.pos, sim.table, 1000.0)
	check_eq(view.fx.count(), 3, "A hard meeting, a hard cushion and a pocket each show")
	view.fx.clear()
	view.fx.reduced = true
	view.fx.strike(Vector2(100.0, 100.0), Vector2.RIGHT, 1.0)
	view.fx.meet(hits, sim.pos, sim.table, 1000.0)
	check_eq(view.fx.count(), 1, "With less motion only the pocket's glow does")
	view.fx.reduced = false
	view.fx.clear()
	# A knuckle of a pocket is a cushion hit without a rail of its own.
	view.fx.meet(PackedInt32Array([PoolSim.HIT_CUSHION, 1, sim.table.seg_n.size(), 900]), sim.pos, sim.table, 1000.0)
	check_eq(view.fx.count(), 0, "A knuckle raises no dust")
	var there := sim.pos.duplicate()
	there[PoolSim.CUE] += Vector2(PoolFx.FAST * 2.0, 0.0)
	view.fx.advance(sim.pos, there, sim.potted, 0)
	check_eq(view.fx.count(), 0, "A cue ball carried by hand leaves no streak")
	view.fx.advance(sim.pos, there, sim.potted, 3)
	check_eq(view.fx.count(), 0, "nor does a slow ball when several ticks go by in one frame")
	view.fx.advance(sim.pos, there, sim.potted, 1)
	check_eq(view.fx.count(), 1, "A fast one does")
	view.fx.clear()

	var game := PoolMatch.new()
	view.bind(game)
	game.sim.remove(3)
	check(view.shows(3), "A potted ball stays drawn until the table's drawing moves on (a hit-stop holds it)")
	view.advance()
	check(not view.shows(3), "then it goes down")
	game.groups = PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
	game.breaking = false
	view.mark(game.targets())
	check_eq(view.marked(), PackedInt32Array([1, 2, 4, 5, 6, 7]), "The balls to play are the group's still on the table")
	for i in PoolTableView.MARK_TICKS:
		view.advance()
	check(view.marked().is_empty(), "The marks go out by themselves")
	view.bind(screen.game)

	# Online a shot's last pot and the turn it keeps can come in one step, the turn first.
	screen.feel.streak = 2
	screen._my_shot = true
	screen._my_pot = false
	screen._on_event(&"turn", screen.my_seat, 0)
	check_eq(screen.feel.streak, 2, "A turn that is kept is no miss")
	screen._my_shot = true
	screen._on_event(&"turn", 1 - screen.my_seat, 0)
	check_eq(screen.feel.streak, 0, "One that passes is")
	# In the tick that ends the rival's shot the turn is the player's already: what drops in it is not the player's pot.
	var ended := PoolMatch.new()
	var held := screen.game
	screen.game = ended
	ended.groups = PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
	ended.turn = screen.my_seat
	ended.sim.hits = PackedInt32Array([PoolSim.HIT_POCKET, 1, 2, 300])
	ended.last_shooter = 1 - screen.my_seat
	screen._feel_hits(ended.sim)
	check_eq(screen.feel.streak, 0, "The rival's shot that sinks the player's ball last is not the player's pot")
	ended.last_shooter = screen.my_seat
	screen._feel_hits(ended.sim)
	check_eq(screen.feel.streak, 1, "the player's own is")
	screen.game = held
	screen._my_pot = false
	view.fx.clear()

	# Over another ball the cue ball in hand lies beside it.
	var played := screen.game
	played.turn = 0
	played.phase = PoolMatch.Phase.AIM
	played.breaking = false
	played.in_hand = true
	for ball in range(2, PoolSim.BALLS):
		if played.sim.on_table(ball):
			played.sim.remove(ball)
	played.sim.potted[1] = 0
	played.sim.place(1, Vector2(200.0, 100.0))
	played.sim.potted[PoolSim.CUE] = 0
	played.sim.place(PoolSim.CUE, Vector2(100.0, 100.0))
	await ticks(2)
	await _mouse(_on_screen(_cue()), true)
	await _mouse_to(_on_screen(Vector2(195.0, 100.0)))
	var gap := _cue().distance_to(played.sim.pos[1])
	check(gap >= played.table.ball_radius * 2.0 and gap < played.table.ball_radius * 2.0 + 0.2 and _cue().x < 200.0,
			"Dragged over a ball the cue ball touches its near side (%.2f)" % gap)
	check(not view.hand_blocked, "which is a place it may lie in")
	await _mouse(_on_screen(Vector2(195.0, 100.0)), false)
	played.in_hand = false


func _test_computer_turn() -> void:
	# Whatever the break left, the player is given a shot from the head of the table and plays it softly at a rail,
	# far from every ball: a foul.
	var game := screen.game
	game.turn = 0
	game.phase = PoolMatch.Phase.AIM
	game.in_hand = false
	game.breaking = false
	game.sim.potted[PoolSim.CUE] = 0
	game.sim.place(PoolSim.CUE, game.sim.free_spot(PoolSim.CUE, Vector2(40.0, 116.0)))
	await ticks(2)
	check(screen.my_turn() and not screen.table_view.hand_ring, "A turn without the cue ball in hand has no ring")
	var away := -1.0
	for step in 72:
		var angle := TAU * step / 72.0
		var found: Dictionary = PoolAim.first_contact(game.sim, _cue(), Vector2.from_angle(angle))
		if int(found.kind) == PoolAim.Kind.CUSHION and float(found.distance) < 60.0:
			away = angle
			break
	check(away >= 0.0, "A rail is near the head of the table")
	screen.aim = away
	screen.ask_shot(0.05)
	await ticks(PoolScreen.STROKE_TICKS + 2)
	var fouled := false
	for i in 1200:
		fouled = fouled or screen.hud.banner() == "PHẠM LỖI"
		if game.phase == PoolMatch.Phase.AIM:
			break
		await ticks(1)
	check_eq(game.last_foul, PoolRules.Foul.NO_HIT, "A shot that meets no ball is a foul")
	check(screen.audio.played.has(&"foul"), "A non-deciding foul is heard")
	check(fouled and screen.hud.status().contains("Không chạm bi nào"), "The foul is shouted and the line under the table says which")
	check_eq(screen.game.turn, 1, "A foul gives the table to the computer")
	check(screen.game.in_hand, "with the cue ball in hand")
	check(not screen.my_turn() and not screen.power_bar.enabled, "The player waits")
	var shots := screen.game.shot_no
	var waited := 0
	var told := false
	while screen.game.shot_no == shots and waited < 600:
		await ticks(1)
		waited += 1
		told = told or screen.hud.status().contains("đang ngắm") or screen.hud.status().contains("Phạm lỗi")
	check_eq(screen.game.shot_no, shots + 1, "The computer plays its shot")
	check_eq(screen.game.last_shooter, 1, "from its own seat")
	check(waited >= screen.level.think_ticks_min, "after the wait of a person (%d ticks)" % waited)
	check(told, "The status line tells the foul, then that the computer is aiming")
	check(screen.tick_usec < 50000, "No tick of its thinking holds the screen up (%d us)" % screen.tick_usec)
	await _settle()


func _test_pause() -> void:
	# Whoever's turn it is, the pause stops the match.
	var before := screen.game.ticks
	await tap_action(&"pause")
	check_eq(screen.page, PoolScreen.Page.PAUSED, "Esc pauses")
	check((screen.get("_pause_menu") as Control).visible, "The shared pause card opens")
	await ticks(20)
	check(screen.game.ticks - before <= 2, "The match stands still under it")
	var settings_asked := record(screen.settings_requested)
	((screen.get("_pause_menu") as Control).get_node("%Settings") as Button).pressed.emit()
	check(settings_asked.size() == 1 and screen.page == PoolScreen.Page.PAUSED, "Cài đặt in the pause is passed on, and the pause stays (MENU-02)")
	(screen.get("_pause_menu") as Control).emit_signal(&"how_to_requested")
	await ticks(2)
	var how_to := screen.get("_how_to") as VersusHowTo
	check(how_to.visible, "Cách chơi opens from the pause")
	check_eq(how_to.layout_kind, VersusHowTo.LayoutKind.POOL, "It is the pool page")
	await tap_action(&"pause")
	check(not how_to.visible and (screen.get("_pause_menu") as Control).visible, "Esc goes back to the pause")
	await tap_action(&"pause")
	check_eq(screen.page, PoolScreen.Page.LIVE, "Esc again resumes")
	await ticks(5)
	check(screen.game.ticks > before + 2, "The match runs on")
	screen.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check_eq(screen.page, PoolScreen.Page.PAUSED, "Leaving the window pauses")
	(screen.get("_pause_menu") as Control).emit_signal(&"resume_requested")
	check_eq(screen.page, PoolScreen.Page.LIVE, "Tiếp tục resumes")
	var left := record(screen.leave_requested)
	await tap_action(&"pause")
	(screen.get("_pause_menu") as Control).emit_signal(&"leave_requested")
	check_eq(left.size(), 1, "Rời trận is passed on")
	await ticks(2)
	check_eq(screen.page, PoolScreen.Page.IDLE, "In the playtest it goes back to the setup card")
	check((scene.get_node("%Setup") as Control).visible, "which shows again")


func _test_finish_and_replay() -> void:
	scene.next_seed = 11
	scene.rival.select(2)
	(scene.get_node("%Start") as Button).pressed.emit()
	await ticks(2)
	check_eq(screen.level.level_id, &"hard", "A second match against another level")
	check_eq(screen.game.shot_no, 0, "It starts from a new rack")
	check(screen.my_turn() and screen.game.breaking, "The player breaks again")
	var finished := record(screen.match_finished)
	# A clean win: the rival gives up.
	screen.game.stats[0][&"best_run"] = 3
	screen.game.forfeit(1)
	await ticks(3)
	check(screen.feel.end_word() == GameFeel.WIN_WORD and screen.feel.end_line().is_empty(),
			"The win is the shared end, and one the rival gave up is not a close one")
	check(screen.hud.status().contains("bạn thắng"), "The status line says the rival left and the player won")
	check_eq(finished.size(), 0, "The table stays on show for a moment")
	await ticks(maxi(PoolScreen.FINISH_TICKS, GameFeel.hold_frames()) + 2)
	check_eq(finished.size(), 1, "then (after the shared end) the match is reported")
	var summary: Dictionary = finished[0][0]
	for key: String in ["winner", "my_team", "score", "mode", "difficulty", "level_name", "opponent", "seconds", "points", "stars",
			"stats", "opponent_stats", "rated", "ending"]:
		check(summary.has(key), "The summary has %s" % key)
	check_eq(summary.winner, 0, "The player won")
	check_eq(summary.mode, "npc_1v1", "against the computer")
	check_eq(summary.difficulty, "hard", "at the level played")
	check_eq(summary.ending, int(PoolRules.Ending.FORFEIT), "by the rival's giving up")
	check_eq(summary.stars, 3, "A win without a foul and with a run of three is three stars")
	check_eq(summary.rated, false, "No rating against the computer")
	check(JSON.stringify(summary).length() > 0 and summary.stats is Dictionary and (summary.stats as Dictionary).has("shots"),
			"Plain values the server can take")
	check_eq(int(LocalSettings.new(TEST_SETTINGS).value(PoolScreen.SETTINGS_SECTION, "stars_hard", 0)), 3, "The stars are kept on this device")
	check((scene.get_node("%Break") as Control).visible, "The playtest shows its result card")
	check_eq((scene.get_node("%BreakHeading") as Label).text, "Thắng!", "It says the player won")
	check_eq(PoolScreen.stars_for(screen.game, 1), 0, "The loser has no star")
	(scene.get_node("%Replay") as Button).pressed.emit()
	await ticks(2)
	check_eq(screen.page, PoolScreen.Page.LIVE, "Đấu lại starts another match")
	check_eq(screen.game.winner, -1, "with nothing decided")
	check_eq(screen.hud.banner(), "", "and no word left over the table")
	# The score of a game: the balls of one's group, and the 8 for a win with it.
	var played := PoolMatch.new()
	played.groups = PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
	for ball in [1, 2, 3]:
		played.sim.remove(ball)
	check_eq(PoolScreen.score_of(played, 0), 3, "Three of one's balls potted score 3")
	check_eq(PoolScreen.score_of(played, 1), 0, "None potted score 0")
	check_eq(PoolScreen.score_of(PoolMatch.new(), 0), 0, "An open table scores 0")


func _test_practice() -> void:
	scene.show_setup()
	await ticks(2)
	scene.next_seed = 6
	scene.rival.select(PoolPrototype.LEVELS.size())
	var finished := record(screen.match_finished)
	scene.start()
	await ticks(2)
	var rerack := screen.get_node("%Rerack") as Button
	check(screen.is_practice() and screen.game.practice and screen.ai == null, "Luyện tập một mình starts a table with no opponent")
	check(rerack.visible, "Xếp lại bàn shows")
	check_eq((screen.get_node("%NameLeft") as Label).text, PoolScreen.PRACTICE_NAME, "The strip says Luyện tập")
	check(not (screen.get_node("%NameRight") as Control).visible and not (screen.get_node("%FaceRight") as Control).visible, "with no other side")
	check_eq(screen.hud.tray_of(0).size(), 15, "The tray shows all fifteen balls")
	check(screen.my_turn() and screen.game.in_hand, "The player breaks, cue ball in hand")
	screen.aim = (screen.game.table.foot_spot() - _cue()).angle()
	screen.ask_shot(1.0)
	await ticks(PoolScreen.STROKE_TICKS + 1)
	check_eq(screen.game.shot_no, 1, "The break is played")
	var told := record(screen.game.event)
	check(rerack.disabled and screen.hud.status() == PoolScreen.WAIT_TO_RERACK, "While the balls run Xếp lại bàn is off, and the line under the table says to wait (%s)" % screen.hud.status())
	await _mouse(rerack.get_global_rect().get_center(), true)
	await _mouse(rerack.get_global_rect().get_center(), false)
	check(screen.game.phase == PoolMatch.Phase.MOVING and told.all(func(event: Array) -> bool: return event[0] != &"rack"),
			"Xếp lại bàn does nothing while the balls run")
	await _settle()
	await ticks(PoolMatch.PARAMS.settle_ticks + 2)
	check(screen.my_turn() and screen.game.turn == 0 and screen.hud.banner() == "", "After the break it is the player's shot again, with nothing shouted")
	check(not rerack.disabled and screen.hud.status() != PoolScreen.WAIT_TO_RERACK, "and Xếp lại bàn is on again at once")
	await tap_action(&"pause")
	check(screen.page == PoolScreen.Page.PAUSED and rerack.disabled, "Paused, it is off under the card")
	(screen.get("_pause_menu") as Control).emit_signal(&"resume_requested")
	check(screen.page == PoolScreen.Page.LIVE and not rerack.disabled, "and on again the moment the table resumes")
	screen.game.sim.remove(3)
	await _mouse(rerack.get_global_rect().get_center(), true)
	await _mouse(rerack.get_global_rect().get_center(), false)
	await ticks(2)
	check(screen.game.balls_left() == 15 and screen.game.breaking and screen.game.in_hand, "Xếp lại bàn racks the fifteen again for a break")
	check(screen.hud.status().contains("xếp lại"), "and the line under the table says so")
	check(finished.is_empty() and screen.page == PoolScreen.Page.LIVE, "Practice never ends and reports no match")
	await tap_action(&"pause")
	check_eq(screen.page, PoolScreen.Page.PAUSED, "Esc pauses it")
	(screen.get("_pause_menu") as Control).emit_signal(&"leave_requested")
	await ticks(2)
	check_eq(screen.page, PoolScreen.Page.IDLE, "Rời bàn goes back to the setup")
	check(not rerack.visible, "and Xếp lại bàn is put away")
