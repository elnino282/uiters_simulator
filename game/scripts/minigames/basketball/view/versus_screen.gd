class_name VersusScreen
extends Control
## 16 · HUD thi đấu (G8, Figma 63:75, half scale): one versus match. It owns the MatchSim and steps it once per
## physics frame (60 Hz) with one Intent per seat: the player's keys (LocalInput: WASD, J throw, K steal, L/Space
## block, Shift dash, I pass; PD-046) and a computer player on every other seat (AIInput). The court slides sideways
## after the ball, never up or down (PD-053). On top: the scoreboard ("Chạm 11", whose turn), the names over the
## heads, the timing ring round the player's athlete in a jump shot, the zone hint (2 or 3 points), a word for a
## block, a steal and a dunk, the key hints and Esc for the match's own pause (64:81), which also opens the controls
## page (62:200). Offline the pause stops the match. It reports through signals; VersusWiring listens.
## Online (G9, start_online): the server runs the match and this screen only shows a MatchClient's view of it: the
## player's keys go to the client, which predicts the player's athlete and shows the others and the ball 100 ms
## behind; someone who watches has no seat and no keys. The pause does not stop an online match; the scoreboard
## shows the clock; the key hints give way to the room chat.

## The match ended: {winner, my_team, score, mode, difficulty, seconds, stats, rated}.
signal match_finished(summary: Dictionary)
signal leave_requested

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const PAUSE_SCENE := "res://scenes/minigames/basketball/versus_pause.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/basketball/versus_how_to.tscn"
const TEAM_NAMES: PackedStringArray = ["ĐỎ", "XANH"]
const TEAM_TURN: PackedStringArray = ["Lượt: Đỏ tấn công", "Lượt: Xanh tấn công"]
const TEAM_COLOURS: Array[Color] = [Color("c46c56"), Color("527a49")]
const WIN_FORMAT := "Chạm %d"
const CLOCK_FORMAT := "Chạm %d · %d:%02d"
const GOLDEN := "Bàn thắng vàng"
const WATCHING := "Đang xem trận"
const YOU := "Bạn"
## Fictional students on the other seats.
const NPC_NAMES: PackedStringArray = ["Minh Anh", "Gia Huy", "Lan Chi", "Quốc Bảo"]
const ZONE_TEXT := {2: "Trong vạch · 2 điểm", 3: "Ngoài vạch · 3 điểm"}
const WORDS := {&"block": "CHẶN!", &"steal": "CƯỚP!", &"dunk": "ÚP RỔ!"}
const SCORE_FORMAT := "+%d"
const POPUP_COLOUR := Color("e5ac69")
const INK := Color("222034")
const PANEL := Color("eee5cf")
## The court's middle is at this screen point when the camera is centred; the floor's middle row.
const VIEW_CENTRE := Vector2(320, 240)
## How far the camera goes either side (the court is 960 wide, the screen 640).
const CAMERA_LIMIT := 192.0
## Share of the way to the ball the camera moves each tick.
const CAMERA_EASE := 0.08
## Ticks a word stays over the court.
const WORD_TICKS := 50
## Ticks the finished match stays on screen before the result.
const END_TICKS := 90

var sim: MatchSim
var mode: StringName = &"npc_1v1"
var difficulty: StringName = &"normal"
## The seat the player controls.
var my_seat: int = 0
var paused: bool = false
var art := VersusArt.new()
## One input source per seat: LocalInput or AIInput.
var inputs: Array = []
var stats := {"shots": 0, "makes": 0, "threes": 0, "dunks": 0, "steals": 0, "blocks": 0}
## The online match's client, or null offline.
var online: MatchClient
var _local := LocalInput.new()
var _views: Array[AthleteView] = []
var _ball: VersusBall
var _camera_x: float = 0.0
var _word_ticks: int = 0
var _end_ticks: int = -1
var _pause: Control
var _how_to: Control

@onready var _court: VersusCourt = %Court
@onready var _sorted: Node2D = %Sorted
@onready var _word: OutlineLabel = %Word


func _ready() -> void:
	for scene: Array in [[PAUSE_SCENE, &"_pause"], [HOW_TO_SCENE, &"_how_to"]]:
		if ResourceLoader.exists(scene[0]):
			var node := (load(scene[0]) as PackedScene).instantiate() as Control
			node.hide()
			add_child(node)
			set(scene[1], node)
	if _pause != null:
		_pause.connect(&"resume_requested", resume)
		_pause.connect(&"leave_requested", leave_requested.emit)
		_pause.connect(&"how_to_requested", _open_how_to)
	if _how_to != null:
		_how_to.connect(&"back_requested", _close_how_to)
	_style_chip(%RedChip, TEAM_COLOURS[0])
	_style_chip(%GreenChip, TEAM_COLOURS[1])
	_style_chip(%Zone, INK)
	(%WinLabel as Label).text = WIN_FORMAT % PARAMS.win_score


## Starts a match against the computer: `match_mode` is "npc_1v1" or "npc_2v2", `level` an AIParams level.
func start(match_mode: StringName, level: StringName, rng_seed: int) -> void:
	mode = match_mode
	difficulty = level
	var team_size := 2 if String(match_mode).ends_with("2v2") else 1
	var level_params: AIParams = load("res://data/minigames/basketball/ai_%s.tres" % level)
	sim = MatchSim.new(PARAMS, team_size, rng_seed)
	sim.event.connect(_on_event)
	inputs.clear()
	for seat in team_size * 2:
		inputs.append(_local if seat == my_seat else AIInput.new(level_params, seat, rng_seed * 100 + seat))
	_build_court(team_size)
	_camera_x = clampf(sim.ball_world().x, -CAMERA_LIMIT, CAMERA_LIMIT)
	_refresh()


## Shows the online match of `client`; `names` are the seats' display names. The player sits on the client's seat
## (-1: only watching).
func start_online(client: MatchClient, match_mode: StringName, names: PackedStringArray) -> void:
	online = client
	mode = match_mode
	difficulty = &""
	my_seat = client.my_seat
	sim = client.sim
	client.event.connect(_on_event)
	inputs.clear()
	_build_court(sim.team_size, names)
	($Hints as Control).hide()
	_camera_x = clampf(client.ball_point().x, -CAMERA_LIMIT, CAMERA_LIMIT)
	_refresh()


func is_online() -> bool:
	return online != null


func is_over() -> bool:
	return sim != null and sim.rules.is_over()


func pause() -> void:
	if paused or sim == null or is_over():
		return
	paused = true
	_local.enabled = false
	if _pause != null:
		_pause.call(&"open", is_online())


func resume() -> void:
	if not paused:
		return
	paused = false
	_local.enabled = true
	if _pause != null:
		_pause.call(&"close")
	if _how_to != null:
		_how_to.hide()


func _physics_process(_delta: float) -> void:
	if sim == null:
		return
	if is_online():
		# The server decides everything, also when the match is over; the pause only takes the keys away.
		_local.enabled = not paused and not get_viewport().gui_get_focus_owner() is LineEdit
		online.advance(_local.intent(sim) if my_seat >= 0 else null)
		_refresh()
		return
	if paused:
		return
	if is_over():
		_end_ticks -= 1
		if _end_ticks == 0:
			match_finished.emit(_summary())
		return
	var intents: Array[Intent] = []
	for source: Variant in inputs:
		intents.append(source.intent(sim))
	sim.step(intents)
	_refresh()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or sim == null or event.is_echo() or not event.is_action_pressed(&"pause"):
		return
	if _how_to != null and _how_to.visible:
		return  # the controls page takes Esc itself
	get_viewport().set_input_as_handled()
	if paused:
		resume()
	else:
		pause()


func _build_court(team_size: int, names: PackedStringArray = PackedStringArray()) -> void:
	_court.params = PARAMS
	_court.art = art
	_court.queue_redraw()
	for child in _sorted.get_children():
		_sorted.remove_child(child)
		child.queue_free()
	_views.clear()
	for side: int in [-1, 1]:
		var hoop := VersusHoop.new()
		_sorted.add_child(hoop)
		hoop.setup(PARAMS, art, side)
	var npc := 0
	for athlete in sim.athletes:
		var view := AthleteView.new()
		view.state = athlete
		view.art = art
		view.params = PARAMS
		view.variant = athlete.seat % team_size
		view.is_local = athlete.seat == my_seat
		if view.is_local:
			view.display_name = YOU
		elif athlete.seat < names.size():
			view.display_name = names[athlete.seat]
		else:
			view.display_name = NPC_NAMES[npc % NPC_NAMES.size()]
			npc += 1
		_sorted.add_child(view)
		_views.append(view)
	_ball = VersusBall.new()
	_ball.art = art
	_sorted.add_child(_ball)


## Moves everything on screen to the simulation's state.
func _refresh() -> void:
	var ball := online.ball_point() if is_online() else sim.ball_world()
	if not is_online() and sim.ball_mode == MatchSim.BallMode.HELD and sim.holder >= 0 and sim.athletes[sim.holder].action == AthleteState.Action.FREE:
		ball.z = sim.athletes[sim.holder].z + MatchSim.CARRY_HEIGHT * absf(sin(sim.tick * 0.3))  # the dribble
	_camera_x = lerpf(_camera_x, clampf(ball.x, -CAMERA_LIMIT, CAMERA_LIMIT), CAMERA_EASE)
	_court.position = Vector2(roundf(VIEW_CENTRE.x - _camera_x), VIEW_CENTRE.y)
	for view in _views:
		view.has_ball = sim.holder == view.state.seat
		view.tick = sim.tick
		if view.is_local:
			view.green_ticks = ShotModel.green_window(sim.nearest_opponent_distance(view.state), PARAMS)
		view.refresh()
	_ball.place(ball)
	(%RedScore as Label).text = str(sim.rules.score[0])
	(%GreenScore as Label).text = str(sim.rules.score[1])
	var turn := %Turn as Label
	turn.text = TEAM_TURN[sim.rules.possession]
	turn.add_theme_color_override(&"font_color", TEAM_COLOURS[sim.rules.possession])
	var win := %WinLabel as Label
	if sim.rules.phase == MatchRules.Phase.GOLDEN:
		win.text = GOLDEN
	elif sim.rules.ticks_left >= 0:
		win.text = CLOCK_FORMAT % [PARAMS.win_score, sim.rules.ticks_left / 3600, sim.rules.ticks_left / 60 % 60]
	var zone := %Zone as Label
	zone.visible = my_seat >= 0 and sim.holder == my_seat and sim.rules.phase != MatchRules.Phase.INBOUND
	if my_seat < 0:
		turn.text = WATCHING
	if zone.visible:
		var me := sim.athletes[my_seat]
		zone.text = ZONE_TEXT[MatchRules.points_for(me.pos, sim.attack_hoop(me.team), false, PARAMS)]
		var at := _screen_point(Vector3(me.pos.x, me.pos.y, me.z)) + Vector2(-zone.size.x - 14.0, -22.0)
		zone.position = at.clamp(Vector2(4, 44), size - zone.size - Vector2(4, 44)).round()
	if _word_ticks > 0:
		_word_ticks -= 1
		_word.visible = _word_ticks > 0


## Where a point of the match is on the screen.
func _screen_point(at: Vector3) -> Vector2:
	return _court.position + Vector2(at.x, at.y - at.z)


func _on_event(_tick: int, kind: StringName, a: int, b: int) -> void:
	var mine := sim.team_of(my_seat) if my_seat >= 0 else -1
	match kind:
		&"shot":
			if sim.team_of(a) == mine:
				stats.shots += 1
		&"score":
			if a == mine:
				stats.makes += 1
				if b == 3:
					stats.threes += 1
			_show_word(SCORE_FORMAT % b, sim.attack_hoop(a), TEAM_COLOURS[a])
		&"dunk":
			if sim.team_of(a) == mine:
				stats.shots += 1
				stats.dunks += 1
		&"steal":
			if sim.team_of(a) == mine:
				stats.steals += 1
			_show_word(WORDS[kind], sim.athletes[a].pos, POPUP_COLOUR)
		&"block":
			if sim.team_of(a) == mine:
				stats.blocks += 1
			_show_word(WORDS[kind], sim.athletes[a].pos, POPUP_COLOUR)
		&"pass":
			_views[a].force_pose(&"pass", 12)
		&"over":
			_end_ticks = END_TICKS
	if kind == &"dunk":
		_show_word(WORDS[kind], sim.athletes[a].pos, POPUP_COLOUR)


func _show_word(text: String, court_point: Vector2, colour: Color) -> void:
	_word.text = text
	_word.colour = colour
	_word.reset_size()
	var at := _screen_point(Vector3(court_point.x, court_point.y, 56.0)) - Vector2(_word.get_minimum_size().x / 2.0, 0)
	_word.position = at.clamp(Vector2(4, 44), size - _word.get_minimum_size() - Vector2(4, 44)).round()
	_word.show()
	_word_ticks = WORD_TICKS


func _summary() -> Dictionary:
	return {"winner": sim.rules.winner, "my_team": sim.team_of(my_seat), "score": [sim.rules.score[0], sim.rules.score[1]],
			"mode": String(mode), "difficulty": String(difficulty), "seconds": sim.tick / 60, "stats": stats.duplicate(),
			"rated": false}


func _open_how_to() -> void:
	if _how_to == null:
		return
	if _pause != null:
		_pause.call(&"close")
	if _how_to.has_method(&"setup"):
		_how_to.call(&"setup", false)
	_how_to.show()
	if _how_to.has_method(&"focus_default"):
		_how_to.call(&"focus_default")


func _close_how_to() -> void:
	_how_to.hide()
	if _pause != null:
		_pause.call(&"open", is_online())


func _style_chip(label: Label, colour: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.content_margin_left = 4.0
	box.content_margin_right = 4.0
	box.content_margin_top = 0.0
	box.content_margin_bottom = 1.0
	label.add_theme_stylebox_override(&"normal", box)
	label.add_theme_color_override(&"font_color", PANEL)
