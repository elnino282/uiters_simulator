extends SceneTree
## Films one trailer shot of the real game scenes with Godot's Movie Maker (docs/TRAILER.md). Needs a real renderer:
##   godot --path game --resolution 1920x1080 --fixed-fps 60 --write-movie <dir>/<shot>.avi \
##       --script res://tests/tools/trailer/trailer_capture.gd -- --shot bb_versus --seconds 30 [--seed 7]
## A minigame shot opens that game's own screen as its wiring does and puts the computer on the player's seat too, so
## the match plays itself. Nothing here is loaded by the game.

const LOOK := '{"skin":"skin_medium","hair_style":"short","top":"uit_polo","bottom":"jeans","lanyard":true}'
const CATALOG: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")

var _seed: int = 7
var _frames: int = 600
## Screen pixels to one game pixel at camera zoom 1. A portrait capture (TRAILER_SIZE=1080x1920) has no room for the
## 640-wide base three times over, so the window shows the world 1:1 and the camera zooms in whole steps instead.
var _unit: float = 1.0


func _initialize() -> void:
	call_deferred(&"_run")


func _arg(name: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	var k := args.find(name)
	return args[k + 1] if k >= 0 and k + 1 < args.size() else fallback


func _run() -> void:
	var shot := _arg("--shot", "")
	_seed = int(_arg("--seed", "7"))
	_frames = int(float(_arg("--seconds", "10")) * 60.0)
	if root.size.y > root.size.x:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		_unit = 3.0
	var method := StringName("_shot_%s" % shot)
	if not has_method(method):
		push_error("Unknown shot '%s'" % shot)
		quit(1)
		return
	await call(method)
	print("TRAILER SHOT %s: %d frames" % [shot, _frames])
	quit(0)


func _look() -> AvatarLook:
	return AvatarLook.from_json(LOOK, CATALOG)


func _open(path: String) -> Control:
	var screen := (load(path) as PackedScene).instantiate() as Control
	root.add_child(screen)
	return screen


## One line per thing worth cutting to, with the movie's time (the edit picks its moments from these).
func _mark(what: Variant) -> void:
	print("TRAILER EVENT %.2f %s" % [Engine.get_process_frames() / 60.0, str(what)])


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## Basketball 1v1: the computer on both seats, at the hard level.
func _shot_bb_versus() -> void:
	var screen := _open("res://scenes/minigames/basketball/versus.tscn") as VersusScreen
	await process_frame
	screen.my_look = _look()
	screen.start(&"npc_1v1", &"hard", _seed)
	screen.inputs[0] = AIInput.new(load("res://data/minigames/basketball/ai_hard.tres") as AIParams, 0, _seed * 100 + 7)
	screen.sim.event.connect(func(_tick: int, kind: StringName, a: int, b: int) -> void: _mark("%s %d %d" % [kind, a, b]))
	for i in _frames:
		# A match pauses itself when the window loses the focus; a capture runs unattended.
		if screen.paused:
			screen.resume()
		await physics_frame


## Head football: the computer on both seats.
func _shot_football() -> void:
	var screen := _open("res://scenes/minigames/head_football/football_versus.tscn") as FootballVersusScreen
	await process_frame
	screen.my_look = _look()
	screen.start(&"hard", _seed)
	var me := FootballAI.new(load("res://data/minigames/head_football/ai_hard.tres") as FootballAIParams, 0, _seed + 31)
	screen.demo = func() -> int: return me.decide(screen.sim)
	screen.pitch.shouted.connect(func(text: String, _at: Vector2, _colour: Color) -> void: _mark(text))
	for i in _frames:
		# The match pauses itself when the window loses the focus; a capture runs unattended.
		if screen.paused:
			screen.resume()
		await physics_frame


## Badminton: the computer plays the player's seat through the game's own keys.
func _shot_badminton() -> void:
	var screen := _open("res://scenes/minigames/badminton/badminton_versus.tscn") as BadmintonVersusScreen
	await process_frame
	screen.my_look = _look()
	screen.begin(&"hard", _seed)
	var me := BadmintonAI.new(load("res://data/minigames/badminton/ai_hard.tres") as BadmintonAIParams, 0, _seed + 31)
	screen.court.shouted.connect(func(text: String, _at: Vector2, _colour: Color) -> void: _mark(text))
	screen.sim.event.connect(func(kind: StringName, seat: int) -> void: _mark("%s %d" % [kind, seat]))
	for i in _frames:
		if screen.page == BadmintonScreen.Page.PAUSED:
			screen.call(&"_resume")
		var mask := me.decide(screen.sim) if screen.sim != null else 0
		for k in BadmintonScreen.ACTIONS.size():
			if mask & (1 << k):
				Input.action_press(BadmintonScreen.ACTIONS[k])
			else:
				Input.action_release(BadmintonScreen.ACTIONS[k])
		await physics_frame


## Pool: the break at full power, then whatever the table does.
func _shot_pool() -> void:
	var screen := _open("res://scenes/minigames/pool/pool_match.tscn") as PoolScreen
	await process_frame
	screen.my_look = _look()
	screen.begin(&"hard", _seed)
	screen.game.event.connect(func(kind: StringName, a: int, b: int) -> void: _mark("%s %d %d" % [kind, a, b]))
	for i in _frames:
		if screen.page == PoolScreen.Page.PAUSED:
			screen.call(&"_resume")
		# The player's turn: straight at the rack on the break, then at full power wherever the cue points.
		if i >= 70 and i % 30 == 10 and screen.my_turn() and screen.game.can_shoot(0):
			if i < 110:
				screen.aim = 0.0
			screen.ask_shot(1.0)
		await physics_frame


## Ném bóng: a perfect swipe on every ball.
func _shot_shootout() -> void:
	var screen := _open("res://scenes/minigames/basketball/shootout.tscn") as ShootoutScreen
	await process_frame
	screen.show_player(_look(), "Bạn")
	screen.start(0)
	screen.shot_resolved.connect(func(grade: ShootoutRules.Grade, _result: Dictionary) -> void: _mark("shot %d" % grade))
	var left := _frames
	while left > 0:
		if screen.ready_to_aim():
			var from := screen.ball_screen()
			var swipe: Vector2 = screen.camera.swipe_for_rim(screen.ball.position)
			screen.call(&"_begin_aim", from)
			for step in 12:
				screen.call(&"_update_aim", from + swipe * (float(step + 1) / 12.0))
				await physics_frame
				left -= 1
			for hold in 6:
				screen.call(&"_update_aim", from + swipe)
				await physics_frame
				left -= 1
			screen.call(&"_end_aim", from + swipe)
		await physics_frame
		left -= 1


## The piano with "Khát Vọng 20": every note pressed on time, on the movie's own clock.
func _shot_piano() -> void:
	var screen := _open("res://scenes/minigames/piano/piano_screen.tscn") as PianoScreen
	await process_frame
	var frame := [0]
	screen.use_audio_clock = false
	screen.now_usec = func() -> int: return frame[0] * 1_000_000 / 60
	screen.show_player(_look(), "Bạn")
	# capture.sh names the song (--song): a file under tests/ may not name one that the song tool can remove.
	var run := PianoRun.full(PianoChart.load_song(StringName(_arg("--song", ""))), StringName(_arg("--level", "hard")))
	screen.start(run, 0)
	var lanes := screen.get_node("%Lanes") as PianoLanes
	var next := 0
	var release := PackedInt32Array([0, 0, 0, 0])
	for i in _frames:
		frame[0] = i
		var at := screen.song_ms()
		while next < run.notes.size() and run.notes[next].x <= at:
			var lane := run.notes[next].y
			screen.judge.press(lane, run.notes[next].x)
			lanes.set_held(lane, true)
			release[lane] = i + 5
			next += 1
		for lane in 4:
			if release[lane] == i:
				lanes.set_held(lane, false)
		await process_frame


# --- The campus online: a real server, the game shell and bot clients in this one process (as the network suites) ---

const GAME_SCENE := "res://scenes/main/game.tscn"
const SETTINGS := "user://trailer_settings.cfg"
## Fictional students.
const BOT_NAMES: PackedStringArray = ["Minh Anh", "Gia Huy", "Thu Trang", "Quốc Bảo", "Lan Chi", "Bảo Ngọc", "Minh Khoa",
		"Hải Đăng", "Khánh Vy", "Tuấn Kiệt"]
const BOT_LINES: PackedStringArray = ["Vào chơi đi!", "Ra sân bóng rổ không?", "Bida tầng 2 Tòa A nha", "Đợi tui với!",
		"Đàn bài Khát Vọng 20 đi", "Kèo cầu lông 5 giờ!", "Đủ đội chưa?", "Chụp hình ở chữ UIT nè", "Tới liền!", "UIT dẫn đầu!"]
## Bots walk slower than the server's speed cap (NetMovementRules, 120 px/s).
const BOT_SPEED := 96.0

var _server: NetServer
var _game: GameShell
var _bots: Array[Dictionary] = []


## Starts the server and the shell, logs the player in and joins the shared room. The player stands at `at`.
func _open_campus(at: Vector2) -> bool:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	_server = NetTestSupport.start_server(self)
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	_game.settings_path = SETTINGS
	_game.net.server_url = NetTestSupport.url(_server)
	root.add_child(_game)
	current_scene = _game
	await _wait(3)
	if not await NetTestSupport.login_shell(self, _game, "Nam"):
		push_error("login failed")
		return false
	(_game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	if not await NetTestSupport.wait_until(self, func() -> bool: return _game.net.room != null and _game.gameplay.modes.is_exploring()):
		push_error("join failed")
		return false
	_player().global_position = at
	(_game.get_node("HUD") as CanvasLayer).visible = _arg("--hud", "0") == "1"
	return true


func _player() -> Node2D:
	return _game.net.player


## A bot client standing at `at`, with a random look of the character creator.
func _add_bot(index: int, at: Vector2) -> Dictionary:
	var bot := NetTestSupport.make_client(self, "Bot%d" % index)
	# A bot's own copy of the room would be drawn over the player's: nothing of a bot's branch is shown.
	(bot.holder as Node).set_meta(&"trailer_bot", true)
	if not node_added.is_connected(_hide_bot_copies):
		node_added.connect(_hide_bot_copies)
	var net := bot.net as NetClient
	(bot.player as Node2D).position = at
	net.connect_to(NetTestSupport.url(_server))
	var bot_name := BOT_NAMES[index % BOT_NAMES.size()]
	if not (await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()) and await NetTestSupport.login(self, bot, bot_name)):
		push_error("bot %d did not log in" % index)
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 1000 + index
	net.save_profile(bot_name, &"major_se", AvatarLook.random(CATALOG, rng).to_json())
	await _wait(6)
	net.join(bot_name, RoomRules.PUBLIC_CODE)
	await NetTestSupport.wait_until(self, func() -> bool: return net.room != null)
	bot["goal"] = at
	_bots.append(bot)
	return bot


func _hide_bot_copies(node: Node) -> void:
	if not node is CanvasItem:
		return
	var up := node.get_parent()
	while up != null and up != root:
		if up.has_meta(&"trailer_bot"):
			(node as CanvasItem).modulate.a = 0.0
			return
		up = up.get_parent()


## One frame of the bots walking to their goals.
func _step_bots() -> void:
	for bot: Dictionary in _bots:
		var body := bot.player as Node2D
		body.position = body.position.move_toward(bot.goal, BOT_SPEED / 60.0)


## The camera leaves the player and is moved by the shot. `zoom` 1, 2/3 or 1/3 keep whole pixels at 1920x1080.
func _free_camera() -> Camera2D:
	var camera := root.get_camera_2d()
	if camera is PrototypeCamera:
		(camera as PrototypeCamera).target = null
	camera.zoom = Vector2.ONE * _unit
	return camera


## Sân cờ: the player waits at the U-I-T letters, ten students walk in from both sides and talk; the camera pulls back.
func _shot_sanco() -> void:
	var centre := Vector2(-15, -905)
	if not await _open_campus(centre):
		return
	var count := int(_arg("--bots", "10"))
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		await _add_bot(i, centre + Vector2(side * (230.0 + 26.0 * (i / 2)), 30.0 + 22.0 * (i % 3)))
	# Two staggered rows in front of the letters, far enough apart for the name tags.
	for i in count:
		var row := i % 2
		var column := i / 2
		var per_row := ceili(count / 2.0)
		_bots[i].goal = centre + Vector2((column - (per_row - 1) / 2.0) * 68.0 + row * 34.0, 30.0 + row * 36.0).round()
	var camera := _free_camera()
	# A portrait frame is narrow: it opens one step further back, so that the two rows fit.
	if _unit > 1.0:
		camera.zoom = Vector2.ONE * 2.0
	camera.global_position = centre + Vector2(0, -30)
	print("TRAILER MARK start %d" % Engine.get_process_frames())
	var said := 0
	for i in _frames:
		_step_bots()
		# From the third second one line every 0.8 s, each from the next student.
		if i >= 180 and (i - 180) % 48 == 0 and said < count:
			(_bots[said].net as NetClient).send_chat(BOT_LINES[said % BOT_LINES.size()])
			said += 1
		if i == 420:
			_game.net.send_chat("Rủ cả lớp vào luôn!")
		# The pull back: 1 -> 2/3 at 9 s, -> 1/3 at 14 s (cuts, so the pixels stay whole).
		if i == 540:
			camera.zoom = Vector2.ONE * (2.0 / 3.0) * _unit
		if i == 840:
			camera.zoom = Vector2.ONE / 3.0 * _unit
			camera.global_position = centre + Vector2(0, -120)
		await process_frame


## Gate A: the player and three friends walk in through the gate; the camera follows the player.
func _shot_gate() -> void:
	var start := Vector2(-4, -24)
	if not await _open_campus(start):
		return
	for i in 3:
		var bot := await _add_bot(i, start + Vector2(-34.0 + 34.0 * i + (17.0 if i > 0 else 0.0), 22.0 + 10.0 * (i % 2)))
		bot.goal = (bot.player as Node2D).position + Vector2(0, -420)
	root.get_camera_2d().zoom = Vector2.ONE * _unit
	print("TRAILER MARK start %d" % Engine.get_process_frames())
	Input.action_press(&"move_up")
	for i in _frames:
		_step_bots()
		if i == 90:
			(_bots[1].net as NetClient).send_chat("Hôm nay chơi gì đây?")
		await process_frame
	Input.action_release(&"move_up")


## Tòa C classroom: the player sits down, the class fills up with the lesson's NPC classmates, and the lesson runs on
## the real server clock; only the waiting before the lesson and the reading time are shortened. The player taps the
## right answer in round 1 and raises a hand in round 2.
func _shot_classroom() -> void:
	const LEVEL := &"level_toa_c_classroom"
	const SEAT := 9
	var places: ClassroomPlaces = load("res://data/minigames/classroom/classroom_places.tres")
	if not await _open_campus(Vector2(-15, -905)):
		return
	var params := (load("res://data/minigames/classroom/classroom.tres") as ClassParams).duplicate() as ClassParams
	params.lobby_ms = 2500
	params.read_ms = 1500
	_server.classroom.params = params
	# The Movie Maker renders faster than the real clock: the lesson is timed by the film's frames instead. (The number
	# of the countdown on the screen still follows the real clock, so it runs slow on film.)
	_server.classroom.clock = func() -> int: return Engine.get_process_frames() * 1000 / 60
	var facade := _game.level_host.enter(LEVEL, &"front_door")
	await _wait(3)
	# Only the lesson's own screen of the HUD is shown.
	var hud := _game.get_node("HUD") as CanvasLayer
	hud.visible = true
	for child in hud.get_children():
		if child is CanvasItem and child != _game.minigame_host:
			(child as CanvasItem).modulate.a = 0.0
	var player := _game.gameplay.player
	player.global_position = places.seats[SEAT] + places.stand_offset
	var me := _game.net.api.get_unique_id()
	var room := _server.lobby.room(RoomRules.PUBLIC_CODE)
	await NetTestSupport.wait_until(self, func() -> bool:
		var body := room.player_node(me)
		return body.level_id == LEVEL and body.net_position.distance_to(player.global_position) < 2.0)
	facade.minigame_entries[SEAT].interact(player)
	var wiring := _game.minigames.classroom
	if not await NetTestSupport.wait_until(self, func() -> bool: return wiring.seat == SEAT):
		push_error("no seat")
		return
	print("TRAILER MARK start %d" % Engine.get_process_frames())
	var session: ClassSession = _server.classroom.session(RoomRules.PUBLIC_CODE)
	var seen_phase := -1
	var number := 0
	var since := 0
	var held: StringName = &""
	for i in _frames:
		if held != &"":
			_send_action(held, false)
			held = &""
		var screen := wiring.screen
		if session.phase != seen_phase:
			seen_phase = session.phase
			_mark("phase %s" % ClassSession.Phase.find_key(seen_phase))
		if screen != null:
			if screen.number != number:
				number = screen.number
				since = 0
				_mark("question %d" % number)
			since += 1
			# A hand goes up half a second into a round 2 question; an answer a second after the tiles can be tapped.
			if number > params.questions_per_round and since == 120:
				held = &"cl_raise_hand"
				_mark("hand")
			elif number > 0 and screen.picked < 0 and since > 150 and since % 45 == 0 and session._index >= 0:
				held = StringName("cl_answer_%d" % (session._questions[session._index].answer + 1))
				_mark("answer")
			if held != &"":
				_send_action(held, true)
		await process_frame


func _send_action(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


## The game's own opening: the boot splash (logo, the slogan's voice, the music) and the title screen after it.
func _shot_splash() -> void:
	change_scene_to_file("res://scenes/boot/splash.tscn")
	await _wait(_frames)
