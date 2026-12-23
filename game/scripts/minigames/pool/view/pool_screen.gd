class_name PoolScreen
extends Control
## The match screen of UIT 8-Ball Pool (PD-102): the table, the cue, the aiming guide, the power bar, the spin
## picker and the HUD around one PoolMatch. It owns the input and never pauses the SceneTree.
##
## Against the computer (begin) this screen steps the match: the player is seat 0, PoolAI plays seat 1 and thinks a
## little every frame. Online (start_online, PD-103) the server runs the match and `client` (PoolMatchClient) gives
## this screen a match to draw; the screen only sends what the player means (the aim, the cue ball's place, a shot).
##
## Practice (begin_practice) is the player alone at a table without turns, fouls or an end (PoolMatch.practice); the
## Xếp lại bàn button racks the balls again and nothing is reported.
##
## A turn at the table, with the mouse or a finger only: drag on the table to turn the cue (a tap points it there;
## the mouse wheel and the touch screen's two arrows turn it a little), pull the power bar down and let go to shoot,
## put the red dot of the spin picker where the tip should meet the cue ball. With the cue ball in hand it is dragged
## to its place. No key plays; Esc opens the shared pause (VersusPause). A finished match is reported through
## `match_finished`.
##
## Game feel (GameFeel, under the HUD): the cue ball meeting a ball is SMALL, the player's own legal pot MEDIUM ("+N"),
## and a finished match the shared end (GameFeel.finish, "Sát nút!" when the loser had only the 8 left), then the result.
## A shot that pots none of the player's balls, or a foul, starts the chime's streak again. Nothing shakes while a shot
## is aimed, and the hit-stop only stops the table's drawing: the match (or the online client) steps on under it.

## The match ended: {winner, my_team, score, mode, difficulty, level_name, opponent, seconds, points, stars, stats,
## opponent_stats, rated, ending}. Plain values only: the wiring sends it to the server.
signal match_finished(summary: Dictionary)
signal leave_requested
## 3 cú mẫu at the practice table (PoolLesson).
signal lesson_requested
## Cài đặt in the pause: the wiring passes it on and the shell opens the page over the match (MENU-02).
signal settings_requested

enum Page { IDLE, LIVE, PAUSED, RESULT }
enum Hold { NONE, AIM, CUE_BALL }

const PAUSE_SCENE := "res://scenes/minigames/basketball/versus_pause.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/pool/pool_how_to.tscn"
const LEVEL_PATH := "res://data/minigames/pool/ai_%s.tres"
const SOUNDS_PATH := "res://data/minigames/pool/pool_sounds.tres"
const SETTINGS_SECTION := "pool"
const ONLINE_MODE := &"friend_1v1"
const LEFT_NOTICES: Array[int] = [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_WM_WINDOW_FOCUS_OUT]
const PRACTICE_MODE := &"practice"
## Radians a second the touch screen's arrows turn the cue, and radians one notch of the mouse wheel turns it.
const FINE_RATE := 0.12
const WHEEL_STEP := 0.005
## The guide of a practice table is the easy level's.
const PRACTICE_LEVEL := &"easy"
const PRACTICE_NAME := "Luyện tập"
## Under the practice table while the balls run: why Xếp lại bàn is off.
const WAIT_TO_RERACK := "Chờ bi dừng để xếp lại"
## Ticks the cue takes to go through the ball before the shot is played. Online the stroke lasts as long as the
## server's answer took lately, up to STROKE_MOST, so that the ball leaves as the cue arrives.
const STROKE_TICKS := 5
const STROKE_MOST := 24
## Ticks the table stays on show after the last ball before the result: the end's sequence (GameFeel.hold_frames()).
const FINISH_TICKS := 84
## How close to the cue ball a press picks it up (with a mouse, with a finger), in table units.
const GRAB := 11.0
const GRAB_TOUCH := 22.0
## A press that moved less than this is a tap: the cue points at it.
const TAP_SLOP := 3.0
## Time the computer may think in one frame.
const AI_BUDGET_USEC := 2500
## A power from which the table shakes on the break, and how much trauma it adds.
const SHAKE_POWER := 800
const BREAK_TRAUMA := 0.3
## The bottom of the HUD's strip: pop-ups and confetti stay under it.
const HUD_STRIP := 24.0
const NOTICE_TICKS := 170
## How far from its pocket, towards the middle of the table, a pot's "+N" starts.
const POT_WORD := 30.0
const YOUR_TURN := "Tới lượt bạn"
## Against a friend the guide's short lines are this long.
const ONLINE_GUIDE := 0.7
const YOU := "Bạn"
const FOUL_TEXT := {PoolRules.Foul.SCRATCH: "Bi cái rơi lỗ", PoolRules.Foul.NO_HIT: "Không chạm bi nào",
		PoolRules.Foul.WRONG_BALL: "Chạm sai bi trước", PoolRules.Foul.NO_RAIL: "Sau khi chạm không bi nào tới băng",
		PoolRules.Foul.TIMEOUT: "Hết giờ"}
const GROUP_TEXT := {PoolRules.Group.SOLIDS: "bi trơn", PoolRules.Group.STRIPES: "bi sọc"}
const GROUP_SHOUT := {PoolRules.Group.SOLIDS: "BẠN: BI TRƠN", PoolRules.Group.STRIPES: "BẠN: BI SỌC"}
const ENDING_TEXT := {PoolRules.Ending.EIGHT: "bi 8 vào lỗ hợp lệ", PoolRules.Ending.EIGHT_EARLY: "bi 8 rơi khi nhóm chưa hết",
		PoolRules.Ending.EIGHT_FOUL: "bi 8 rơi trong cú phạm lỗi", PoolRules.Ending.FORFEIT: "bỏ cuộc"}

## Where stars are kept (tests use their own file).
var settings_path := LocalSettings.DEFAULT_PATH
var settings: LocalSettings
## A touch screen (the wiring sets it): the touch buttons show.
var touch_enabled: bool = false
## The player's look (the wiring sets it before a start), or null for the default head.
var my_look: AvatarLook
var team_looks: Array[AvatarLook] = [null, null]
## &"npc_1v1", &"friend_1v1" or &"practice".
var mode: StringName = &"npc_1v1"
var page := Page.IDLE
var game: PoolMatch
## The computer on the other seat, or null online.
var ai: PoolAI
var level: PoolAIParams
## The online match on show, or null against the computer.
var client: PoolMatchClient
var my_seat: int = 0
var names := PackedStringArray([YOU, ""])
## Where the player's cue points (radians, 0 along +x).
var aim: float = 0.0
## The power of the player's last shot, 0 to 1.
var last_power: float = 0.0
## The pause is open over an online match (which plays on), and the match is gone (it ended while disconnected).
var menu_open: bool = false
var gone: bool = false
var opponent_left: bool = false
## Ticks the seat of a rival whose connection ended is still held for (-1: it is here, or nobody said how long).
var _away_left: int = -1
var stars: int = 0
var audio: PoolAudio
## How long the last tick of the match and its view took (microseconds), for the playtest's readout.
var tick_usec: int = 0
## The stroke on its way through the ball: the shot, its seat and the ticks left.
var _pending: PoolShot
var _pending_seat: int = -1
var _stroke_left: int = 0
var _stroke_ticks: int = STROKE_TICKS
var _stroke_power: float = 0.0
var _ai_begun: bool = false
var _ai_waited: int = 0
var _ai_placed: bool = false
var _hold := Hold.NONE
var _hold_last := Vector2.ZERO
var _hold_from := Vector2.ZERO
var _tap: bool = false
var _notice: String = ""
var _notice_left: int = 0
var _finish_ticks: int = 0
## The shot the server has not answered yet (its number), so that it is not sent twice; -1: none.
var _sent_shot: int = -1
## The tick of the table whose sounds were played last: [shot, its tick].
var _heard := Vector2i(-1, -1)
var _pause_menu: Control
var _how_to: Control
var feel: GameFeel
## The player's shot is on the table, and whether it potted one of the player's balls yet.
var _my_shot: bool = false
var _pending_foul: bool = false
var _my_pot: bool = false
var _base_offsets: Dictionary[String, Array] = {}
var _safe_insets: Dictionary = {}
@onready var table_view: PoolTableView = %Table
@onready var hud: PoolHud = %HUD
@onready var power_bar: PoolPowerBar = %PowerBar
@onready var spin_picker: PoolSpinPicker = %SpinPicker
@onready var aim_pad: PoolPointer = %AimPad
@onready var _touch_hud: PoolTouchHud = %TouchHud


func _ready() -> void:
	PixelSurface.attach(table_view)
	for control: Control in [power_bar, spin_picker, aim_pad, %Pause as Control,
			get_node_or_null("%Rerack") as Control, %Shots as Control]:
		if control != null:
			_base_offsets[control.name] = [control.offset_left, control.offset_top, control.offset_right, control.offset_bottom]
	for scene: Array in [[PAUSE_SCENE, &"_pause_menu"], [HOW_TO_SCENE, &"_how_to"]]:
		var node := (load(scene[0]) as PackedScene).instantiate() as Control
		node.hide()
		add_child(node)
		set(scene[1], node)
	_pause_menu.connect(&"resume_requested", _resume)
	_pause_menu.connect(&"leave_requested", leave_requested.emit)
	_pause_menu.connect(&"how_to_requested", _open_how_to)
	_pause_menu.connect(&"settings_requested", settings_requested.emit)
	_how_to.connect(&"back_requested", _close_how_to)
	(%Pause as Button).pressed.connect(_pause)
	aim_pad.pointer_pressed.connect(_on_pad_pressed)
	aim_pad.pointer_dragged.connect(_on_pad_dragged)
	aim_pad.pointer_released.connect(_on_pad_released)
	aim_pad.pointer_cancelled.connect(func() -> void:
		_hold = Hold.NONE
		table_view.hand_blocked = false)
	aim_pad.wheel_turned.connect(_on_wheel)
	(%Rerack as Button).pressed.connect(rerack)
	(%Shots as Button).pressed.connect(func() -> void:
		get_viewport().gui_release_focus()
		lesson_requested.emit())
	power_bar.shot_asked.connect(ask_shot)
	if ResourceLoader.exists(SOUNDS_PATH):
		audio = PoolAudio.new()
		audio.name = "Audio"
		add_child(audio)
		audio.setup(load(SOUNDS_PATH) as PoolSounds, 1)
	feel = GameFeel.new()
	feel.name = "Feel"
	add_child(feel)
	move_child(feel, hud.get_index())
	feel.bind(table_view)
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()
	show_idle()


func apply_safe_area(insets: Dictionary) -> void:
	_safe_insets = insets.duplicate()
	var left_in := maxf(0.0, float(insets.get("left", 0.0)))
	var top_in := maxf(0.0, float(insets.get("top", 0.0)))
	var right_in := maxf(0.0, float(insets.get("right", 0.0)))
	var bottom_in := maxf(0.0, float(insets.get("bottom", 0.0)))
	_shift_control(power_bar, left_in, top_in, left_in, -bottom_in)
	_shift_control(spin_picker, -right_in, top_in, -right_in, top_in)
	_shift_control(aim_pad, left_in, top_in, -right_in, -bottom_in)
	_shift_control(%Pause as Control, -right_in, -bottom_in, -right_in, -bottom_in)
	var rerack_dt := -16.0 - bottom_in if touch_enabled else -bottom_in
	var rerack_db := 2.0 - bottom_in if touch_enabled else -bottom_in
	_shift_control(get_node_or_null("%Rerack") as Control, left_in, rerack_dt, left_in, rerack_db)
	_shift_control(%Shots as Control, left_in, rerack_dt, left_in, rerack_db)
	if hud != null:
		hud.apply_safe_area(insets)
	if _touch_hud != null:
		_touch_hud.apply_safe_area(insets)
	_fit_table(left_in, top_in, right_in, bottom_in)
	if feel != null:
		feel.hud_bottom = HUD_STRIP + top_in


## Keep the full 1:1 table. If two 46 px side strips no longer fit, put the
## power bar between spin and the turn buttons in the right strip.
func _fit_table(left_in: float, top_in: float, right_in: float, bottom_in: float) -> void:
	var frame := table_view.frame_rect().size
	var room := size - Vector2(left_in + right_in, top_in + bottom_in)
	var compact := room.x < frame.x + 92.0
	var centre_x := left_in + (room.x - (46.0 if compact else 0.0)) * 0.5
	var top := maxf(HUD_STRIP + top_in, top_in + (room.y - frame.y) * 0.5 - 6.0)
	var corner := Vector2(centre_x - frame.x * 0.5, top).round()
	_touch_hud.set_compact(compact)
	if compact:
		power_bar.position = Vector2(spin_picker.position.x, spin_picker.position.y + spin_picker.size.y + 4)
		power_bar.size.y = maxf(44.0, size.y - bottom_in - 146.0 - power_bar.position.y)
		aim_pad.position = corner
		aim_pad.size = frame
	if feel != null:
		feel.bind(null)
	table_view.stand(corner + Vector2.ONE * PoolTableView.FRAME)
	if feel != null:
		feel.bind(table_view)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func _shift_control(control: Control, dl: float, dt: float, dr: float, db: float) -> void:
	if control == null or not _base_offsets.has(control.name):
		return
	var base: Array = _base_offsets[control.name]
	control.offset_left = float(base[0]) + dl
	control.offset_top = float(base[1]) + dt
	control.offset_right = float(base[2]) + dr
	control.offset_bottom = float(base[3]) + db


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and _touch_hud != null:
		_touch_hud.release_all()
	if what in LEFT_NOTICES and page == Page.LIVE:
		_pause()


## Nothing to play yet: the untouched table waits behind the menus.
func show_idle() -> void:
	if _pause_menu != null:
		_pause_menu.hide()
		_how_to.hide()
	page = Page.IDLE
	game = PoolMatch.new()
	table_view.bind(game)
	table_view.set_paused(true)
	if audio != null:
		audio.stop()
	if feel != null:
		feel.stop()
	hud.hide()
	power_bar.hide()
	spin_picker.hide()
	_refresh_touch_hud()


## A match against the computer at `level_id` ("easy", "normal", "hard"). The player breaks.
func begin(level_id: StringName, rng_seed: int) -> void:
	level = load(LEVEL_PATH % level_id) as PoolAIParams
	var match_seed := rng_seed if rng_seed > 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	client = null
	mode = &"npc_1v1"
	my_seat = 0
	names = PackedStringArray([YOU, level.rival_name])
	ai = PoolAI.new(level, match_seed)
	game = PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, match_seed, 0, false)
	team_looks = [my_look if my_look != null else VersusArt.look_for("seat0"), VersusArt.look_for("pool:%s" % level.rival_name)]
	table_view.guide.reach = level.guide
	_start()


## The player alone at the table (PoolMatch.practice): no opponent, no result.
func begin_practice(rng_seed: int) -> void:
	var match_seed := rng_seed if rng_seed > 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	client = null
	ai = null
	level = null
	mode = PRACTICE_MODE
	my_seat = 0
	names = PackedStringArray([PRACTICE_NAME, ""])
	game = PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, match_seed, 0, false, true)
	team_looks = [my_look if my_look != null else VersusArt.look_for("seat0"), VersusArt.look_for("seat1")]
	table_view.guide.reach = (load(LEVEL_PATH % PRACTICE_LEVEL) as PoolAIParams).guide
	_start()


func is_practice() -> bool:
	return mode == PRACTICE_MODE


## Racks the practice table again (the Xếp lại bàn button).
func rerack() -> void:
	if is_practice() and my_turn():
		game.rerack(int(Time.get_ticks_usec() % 1_000_000) + 1)
	get_viewport().gui_release_focus()


## An online match (PD-103): `match_client` shows it, `seat_names` and `seat_looks` (avatar_json) are the two seats'.
func start_online(match_client: PoolMatchClient, seat_names: PackedStringArray, seat_looks: PackedStringArray) -> void:
	client = match_client
	ai = null
	level = null
	mode = ONLINE_MODE
	my_seat = client.my_seat
	names = seat_names
	game = client.game
	for seat in 2:
		var json: String = seat_looks[seat] if seat < seat_looks.size() else ""
		team_looks[seat] = my_look if seat == my_seat and my_look != null else VersusArt.look_of(json, "%d:%s" % [seat, name_of(seat)])
	table_view.guide.reach = ONLINE_GUIDE
	_start()


func _start() -> void:
	_pending_foul = false
	feel.stop()
	feel.follow(settings)
	table_view.fx.reduced = feel.reduced_motion
	_my_shot = false
	_my_pot = false
	table_view.bind(game)
	game.event.connect(_on_event)
	hud.setup(game, _shown_names(), my_seat)
	var art := VersusArt.new()
	var faces: Array[Texture2D] = []
	for seat in 2:
		faces.append(AthleteHead.small(art, team_looks[seat], seat))
	hud.show_faces(faces)
	hud.show()
	power_bar.show()
	spin_picker.show()
	# At the rack for a break; back in a running match, where the cue pointed.
	aim = 0.0 if game.breaking or game.turn != my_seat else game.aim_angle * TAU / PoolShot.TURN
	spin_picker.spin = Vector2.ZERO
	stars = 0
	gone = false
	opponent_left = false
	_away_left = -1
	menu_open = false
	_pending = null
	_sent_shot = -1
	_heard = Vector2i(-1, -1)
	_ai_begun = false
	_notice_left = 0
	_finish_ticks = 0
	page = Page.LIVE
	table_view.set_paused(false)
	if audio != null:
		audio.set_paused(false)
	get_viewport().gui_release_focus()
	_refresh()
	_refresh_touch_hud()


func is_online() -> bool:
	return client != null


func name_of(seat: int) -> String:
	return names[seat] if seat < names.size() else ""


func opponent_name() -> String:
	return name_of(1 - my_seat)


## The names as the HUD shows them: the player's own seat is "Bạn".
func _shown_names() -> PackedStringArray:
	var shown := PackedStringArray()
	for seat in 2:
		shown.append(YOU if seat == my_seat and not is_practice() else name_of(seat))
	return shown


## Whether the player may act at the table now.
func my_turn() -> bool:
	return (page == Page.LIVE and not menu_open and not gone and game.phase == PoolMatch.Phase.AIM
			and game.turn == my_seat and _pending == null and game.shot_no != _sent_shot)


## The online match is not there any more (it ended while the connection was lost): only Về sân is left.
func show_gone() -> void:
	gone = true
	menu_open = true
	table_view.set_paused(true)
	_how_to.hide()
	_pause_menu.call(&"open_ended")
	_refresh_touch_hud()


func _physics_process(_delta: float) -> void:
	if page != Page.LIVE or gone:
		return
	if game.phase == PoolMatch.Phase.FINISHED and client == null:
		_finish_ticks += 1
		_advance_table()
		_refresh()
		hud.advance()
		if _finish_ticks >= FINISH_TICKS or not feel.holds_result():
			_finish()
		return
	_tick()


## One tick of the match and of what shows it.
func _tick() -> void:
	var started := Time.get_ticks_usec()
	_drive_nudge()
	_drive_ai()
	_drive_stroke()
	if client != null:
		client.advance()
	else:
		game.step()
	# A foul and the match result can arrive in the same simulation or network step.
	if _pending_foul:
		_pending_foul = false
		if game.phase != PoolMatch.Phase.FINISHED:
			_play(&"foul")
	_play_hits()
	feel.calm = game.phase == PoolMatch.Phase.AIM
	_advance_table()
	_refresh()
	hud.advance()
	if _notice_left > 0:
		_notice_left -= 1
	if _away_left > 0:
		_away_left -= 1
	tick_usec = Time.get_ticks_usec() - started


## The table's drawing follows the tick, unless a hit-stop holds it (the match itself never waits).
func _advance_table() -> void:
	table_view.frozen = feel.is_frozen()
	if not table_view.frozen:
		table_view.advance()


## The touch screen's two arrows turn the cue a little for as long as they are held.
func _drive_nudge() -> void:
	if my_turn():
		aim += Input.get_axis(&"pl_nudge_left", &"pl_nudge_right") * FINE_RATE * PoolSim.DT


## The mouse wheel over the table turns the cue a little: the fine aim of a mouse.
func _on_wheel(steps: float) -> void:
	if my_turn():
		aim += steps * WHEEL_STEP


## The computer's turn: it thinks a little every frame, waits as a person would, puts the cue ball down, turns its
## cue to the shot and plays it.
func _drive_ai() -> void:
	if ai == null or game.phase != PoolMatch.Phase.AIM or game.turn == my_seat or _pending != null:
		return
	var seat := game.turn
	if not _ai_begun:
		ai.begin(game)
		_ai_begun = true
		_ai_waited = 0
		_ai_placed = false
	_ai_waited += 1
	if not ai.think(AI_BUDGET_USEC):
		return
	if ai.moves_cue and not _ai_placed and _ai_waited * 2 >= ai.wait_ticks:
		game.place_cue(seat, ai.place)
		_ai_placed = true
	if not ai.moves_cue or _ai_placed:
		var want := ai.shot.angle * TAU / PoolShot.TURN
		var shown := lerp_angle(game.aim_angle * TAU / PoolShot.TURN, want, 0.14)
		game.set_aim(seat, roundi(shown / TAU * PoolShot.TURN))
	if _ai_waited < ai.wait_ticks:
		return
	if ai.moves_cue and not _ai_placed:
		game.place_cue(seat, ai.place)
		_ai_placed = true
	game.set_aim(seat, ai.shot.angle)
	_stroke(seat, ai.shot)


## A shot at `power` (0…1) along the cue, with the picker's spin: the cue goes through the ball, then the shot is
## played (online it is sent at once; the cue's stroke covers the way to the server and back).
func ask_shot(power: float) -> void:
	if not my_turn() or not game.can_shoot(my_seat):
		return
	var shot := PoolShot.make(Vector2.from_angle(aim), power, spin_picker.spin)
	last_power = power
	if client != null:
		if not client.shoot(shot):
			return
		_sent_shot = game.shot_no
	_stroke(my_seat, shot)


func _stroke(seat: int, shot: PoolShot) -> void:
	_pending = shot
	_pending_seat = seat
	_stroke_ticks = STROKE_TICKS if client == null else clampi(client.answer_ticks() - 1, STROKE_TICKS, STROKE_MOST)
	_stroke_left = _stroke_ticks
	_stroke_power = shot.strength()
	_hold = Hold.NONE
	aim_pad.cancel()


func _drive_stroke() -> void:
	if _pending == null:
		return
	_stroke_left = maxi(_stroke_left - 1, 0)
	if _stroke_left > 0:
		return
	if client == null:
		game.shoot(_pending_seat, _pending)
	elif game.phase == PoolMatch.Phase.AIM and game.shot_no == _sent_shot:
		return  # the cue rests at the ball until the server has played the shot, or refused it
	_end_stroke()


## The stroke is over: the shot is played, or it will not be.
func _end_stroke() -> void:
	if _pending == null:
		return
	if _pending_seat == my_seat:
		# The next shot starts from a centre hit.
		spin_picker.spin = Vector2.ZERO
	_pending = null


## Puts the cue ball in hand at `at` if it may lie there; over another ball it goes to that ball's side.
func _try_place(at: Vector2) -> void:
	at = game.table.clamped(at)
	if game.breaking:
		at.x = minf(at.x, game.table.head_x())
	if not game.can_place_cue(my_seat, at):
		at = _beside(at)
	table_view.hand_blocked = not game.can_place_cue(my_seat, at)
	if table_view.hand_blocked:
		return
	if client != null:
		client.place(at)
	else:
		game.place_cue(my_seat, at)


## The place nearest to `at` that touches the ball lying over it (`at` itself when none does).
func _beside(at: Vector2) -> Vector2:
	var reach := game.table.ball_radius * 2.0 + 0.05
	for ball in range(1, PoolSim.BALLS):
		var away := at - game.sim.pos[ball]
		if game.sim.on_table(ball) and away.length() < reach:
			return game.sim.pos[ball] + (away.normalized() if away != Vector2.ZERO else Vector2.LEFT) * reach
	return at


func _pad_point(at: Vector2) -> Vector2:
	return table_view.to_table(aim_pad.get_global_transform() * at)


func _on_pad_pressed(at: Vector2) -> void:
	_hold = Hold.NONE
	if not my_turn():
		return
	var point := _pad_point(at)
	var cue := game.sim.pos[PoolSim.CUE]
	if game.in_hand and point.distance_to(cue) <= (GRAB_TOUCH if touch_enabled else GRAB):
		_hold = Hold.CUE_BALL
		return
	_hold = Hold.AIM
	_hold_last = point
	_hold_from = point
	_tap = true


func _on_pad_dragged(at: Vector2) -> void:
	if not my_turn():
		_hold = Hold.NONE
		return
	var point := _pad_point(at)
	var cue := game.sim.pos[PoolSim.CUE]
	match _hold:
		Hold.CUE_BALL:
			_try_place(point)
		Hold.AIM:
			if point.distance_to(_hold_from) > TAP_SLOP:
				_tap = false
			var radius := game.table.ball_radius
			# The cue turns by the angle the pointer went around the cue ball: far from it the aim is fine.
			if not _tap and (point - cue).length() > radius and (_hold_last - cue).length() > radius:
				aim += (_hold_last - cue).angle_to(point - cue)
			_hold_last = point


func _on_pad_released(at: Vector2) -> void:
	var held := _hold
	_hold = Hold.NONE
	table_view.hand_blocked = false
	if held != Hold.AIM or not _tap or not my_turn():
		return
	var point := _pad_point(at)
	var cue := game.sim.pos[PoolSim.CUE]
	if point.distance_to(cue) > game.table.ball_radius:
		aim = (point - cue).angle()


func _on_event(kind: StringName, a: int, b: int) -> void:
	match kind:
		&"shot":
			if a == my_seat:
				_my_shot = true
				_my_pot = false
			_end_stroke()
			table_view.strike(game.aim_angle * TAU / PoolShot.TURN, b / float(PoolShot.POWER_MAX))
			if b >= SHAKE_POWER and game.breaking:
				feel.calm = false
				feel.add_trauma(BREAK_TRAUMA, Vector2.from_angle(game.aim_angle * TAU / PoolShot.TURN))
			_play(&"cue", b / float(PoolShot.POWER_MAX), game.sim.pos[PoolSim.CUE].x)
		&"foul":
			if a == my_seat:
				feel.miss()
			_note("%s · %s" % ["Phạm lỗi", FOUL_TEXT.get(b, "")])
			hud.shout("PHẠM LỖI")
			_pending_foul = true
		&"groups":
			var mine := b if a == my_seat else PoolRules.other(b as PoolRules.Group)
			_note("Bạn đánh %s · %s đánh %s" % [GROUP_TEXT[mine], opponent_name(), GROUP_TEXT[PoolRules.other(mine as PoolRules.Group)]])
			hud.shout(GROUP_SHOUT[mine])
		&"respot":
			_note("Bi 8 rơi khi phá: đặt lại điểm chân bàn")
		&"turn":
			_ai_begun = false
			_sent_shot = -1
			_end_stroke()
			if a == my_seat and not is_practice():
				table_view.mark(game.targets() if game.groups[a] != PoolRules.Group.NONE else PackedInt32Array())
				if _notice_left <= 0 and b == 0 and game.last_shooter != a:
					_note(YOUR_TURN)
			# Online the last pot of a shot can come in the same step as the turn it keeps: that is no miss.
			if _my_shot and not _my_pot and (a != my_seat or is_practice()):
				feel.miss()
			_my_shot = false
		&"rack":
			aim = 0.0
			_note("Đã xếp lại bàn")
		&"forfeit":
			if a != my_seat:
				opponent_left = true
		&"away":
			if a != my_seat:
				_away_left = b * 60 if b > 0 else -1
				if b <= 0:
					_note("%s mất kết nối · chờ nối lại" % opponent_name())
		&"back":
			if a != my_seat:
				_away_left = -1
				_note("%s đã quay lại" % opponent_name())
		&"win":
			_pending_foul = false
			# One ball apart: the loser had only the 8 left.
			var close := game.ending == PoolRules.Ending.EIGHT and absi(game.score_of(0) - game.score_of(1)) == 1
			feel.finish(GameFeel.Outcome.WIN if a == my_seat else GameFeel.Outcome.LOSS,
					{"line": GameFeel.CLOSE_LINE if close else "", "skippable": not menu_open})


## A line under the table that stays for a while.
func _note(text: String) -> void:
	_notice = text
	_notice_left = NOTICE_TICKS


## Plays a cue: `power` 0 to 1 is how hard it was, `x` where on the table's length (negative: the middle).
func _play(cue: StringName, power: float = 1.0, x: float = -1.0) -> void:
	if audio != null:
		audio.play(cue, power, 0.0 if x < 0.0 else audio.pan_at(x, game.table))


## The sounds of what the balls met in the last tick, and of the balls rolling (PoolAudio).
func _play_hits() -> void:
	if audio == null:
		return
	var sim := game.sim
	var speed_sum := 0.0
	if game.phase == PoolMatch.Phase.MOVING:
		for ball in PoolSim.BALLS:
			if sim.potted[ball] == 0:
				speed_sum += sim.vel[ball].length()
	audio.advance(speed_sum)
	var heard := Vector2i(game.shot_no, game.shot_ticks)
	if heard == _heard:
		return
	_heard = heard
	audio.play_hits(sim.hits, sim.pos, game.table, game.params.max_speed, game.shot_no, game.breaking)
	_feel_hits(sim)


## The game feel of the last tick's meetings: the cue ball's first meeting with a ball (SMALL; PoolAudio sounds it)
## and the player's own pots (one MEDIUM for all of them). Another seat's pots and the cue ball's are not a success.
func _feel_hits(sim: PoolSim) -> void:
	table_view.fx.meet(sim.hits, sim.pos, game.table, game.params.max_speed)
	var contact := -1
	var pots := 0
	var pocket := Vector2.ZERO
	for at in range(0, sim.hits.size(), PoolSim.HIT_SIZE):
		var kind := sim.hits[at]
		var ball := sim.hits[at + 1]
		var other := sim.hits[at + 2]
		if kind == PoolSim.HIT_BALL and contact < 0 and (ball == PoolSim.CUE or other == PoolSim.CUE):
			contact = at
		elif kind == PoolSim.HIT_POCKET and game.last_shooter != 1 - my_seat and pot_counts(game, my_seat, ball, is_practice()):
			# (Not in the rival's shot: a ball that drops in its last tick comes with the player's turn.)
			pots += 1
			pocket = game.table.pockets[other]
	if contact >= 0:
		var a := sim.pos[sim.hits[contact + 1]]
		var b := sim.pos[sim.hits[contact + 2]]
		feel.play(GameFeel.Tier.SMALL, _on_screen((a + b) * 0.5), 0, {"sound": false, "direction": b - a})
	if pots > 0:
		_my_pot = true
		var middle := Vector2(game.table.width, game.table.height) * 0.5
		feel.play(GameFeel.Tier.MEDIUM, _on_screen(pocket.move_toward(middle, POT_WORD)), pots, {"sound": false, "direction": pocket - middle})


## Whether `ball` going down is a success of `seat`'s: its own shot, not the cue ball, and (in a match) one of its
## group, or any but the 8 while the table is open. The 8 that wins is the win's feel, not a pot's.
static func pot_counts(played: PoolMatch, seat: int, ball: int, practice: bool) -> bool:
	if ball == PoolSim.CUE or played.turn != seat:
		return false
	if practice:
		return true
	if ball == PoolSim.EIGHT:
		return false
	var group: int = played.groups[seat]
	return group == PoolRules.Group.NONE or PoolRules.group_of(ball) == group


## A point of the table on the screen (the game feel's coordinates).
func _on_screen(table_point: Vector2) -> Vector2:
	return feel.get_global_transform().affine_inverse() * (table_view.get_global_transform() * table_point)


## What the table, the bar and the HUD show after a tick.
func _refresh() -> void:
	var sim := game.sim
	var aiming := game.phase == PoolMatch.Phase.AIM and sim.on_table(PoolSim.CUE)
	var mine := game.turn == my_seat
	if aiming and mine and _pending == null:
		var steps := posmod(roundi(aim / TAU * PoolShot.TURN), PoolShot.TURN)
		if client != null:
			client.aim(steps)
		else:
			game.set_aim(my_seat, steps)
	var angle := aim if mine else game.aim_angle * TAU / PoolShot.TURN
	power_bar.enabled = my_turn()
	spin_picker.enabled = my_turn()
	if not power_bar.is_held():
		power_bar.shown = 0.0
	table_view.aim = angle
	table_view.stick_shown = (aiming or _pending != null) and _hold != Hold.CUE_BALL
	if _pending != null:
		# The cue goes from its pull to the ball, faster and faster.
		var done := 1.0 - float(_stroke_left) / _stroke_ticks
		table_view.pull = lerpf(_stroke_power, -0.1, done * done)
	else:
		table_view.pull = power_bar.shown if mine else 0.15
	table_view.hand_ring = my_turn() and game.in_hand
	if aiming and _pending == null and table_view.stick_shown:
		var found: Dictionary = PoolAim.first_contact(sim, sim.pos[PoolSim.CUE], Vector2.from_angle(angle))
		var legal := int(found.kind) != PoolAim.Kind.BALL or game.may_hit(int(found.ball))
		table_view.guide.point(sim.pos[PoolSim.CUE], found, legal, game.table.ball_radius)
	else:
		table_view.guide.clear()
	hud.set_status(_status_text())
	var rerack_button := get_node_or_null("%Rerack") as Button
	if rerack_button != null:
		rerack_button.disabled = not my_turn()
	(%Shots as Button).disabled = not my_turn()


func _status_text() -> String:
	if game.phase == PoolMatch.Phase.FINISHED:
		var why: String = ENDING_TEXT.get(game.ending, "")
		if opponent_left:
			return "%s đã rời trận · bạn thắng" % opponent_name()
		return "%s · %s" % ["Bạn thắng" if game.winner == my_seat else "%s thắng" % opponent_name(), why]
	if client != null and client.is_stalled():
		return "Đang chờ máy chủ…"
	if _away_left >= 0 and _notice_left <= 0:
		return "%s mất kết nối · giữ chỗ thêm %d giây" % [opponent_name(), ceili(_away_left / 60.0)]
	if game.clock_paused and _away_left < 0:
		return "Đang chờ %s nối lại…" % opponent_name()
	if _notice_left > 0:
		return _notice
	if game.phase != PoolMatch.Phase.AIM:
		return WAIT_TO_RERACK if is_practice() else ""
	if game.turn != my_seat:
		return "%s đang ngắm…" % opponent_name()
	if game.in_hand:
		return "Bi cái trong tay: kéo bi trắng để đặt%s" % (" sau vạch đầu bàn" if game.breaking else "")
	return ""


func _finish() -> void:
	page = Page.RESULT
	table_view.set_paused(true)
	_refresh_touch_hud()
	stars = stars_for(game, my_seat)
	_save_records()
	match_finished.emit(summary())


## Stars of a finished match for `seat`: a win, a win without a foul, and a win with a run of three balls or more.
static func stars_for(played: PoolMatch, seat: int) -> int:
	if played.winner != seat:
		return 0
	return 1 + int(int(played.stats[seat][&"fouls"]) == 0) + int(int(played.stats[seat][&"best_run"]) >= 3)


## Balls `seat` has to its name: its group's potted ones, and the 8 when it won with it.
static func score_of(played: PoolMatch, seat: int) -> int:
	return played.score_of(seat)


## Keeps the best stars against this level on this device.
func _save_records() -> void:
	if level == null:
		return
	var store := LocalSettings.new(settings_path)
	var key := "stars_%s" % level.level_id
	if stars > int(store.value(SETTINGS_SECTION, key, 0)):
		store.set_value(SETTINGS_SECTION, key, stars)


## The finished match in plain values.
func summary() -> Dictionary:
	var score := [score_of(game, 0), score_of(game, 1)]
	return {"winner": game.winner, "my_team": my_seat, "score": score, "mode": String(mode),
			"difficulty": String(level.level_id) if level != null else "", "level_name": level.display_name if level != null else "",
			"opponent": opponent_name(), "seconds": game.ticks / 60, "points": score[0] + score[1], "stars": stars,
			"stats": _plain(game.stats[my_seat]), "opponent_stats": _plain(game.stats[1 - my_seat]), "rated": false,
			"ending": int(game.ending), "groups": [game.groups[0], game.groups[1]]}


static func _plain(counts: Dictionary) -> Dictionary:
	var out := {}
	for key: StringName in counts:
		out[String(key)] = int(counts[key])
	return out


func set_touch_enabled(on: bool) -> void:
	touch_enabled = on
	_refresh_touch_hud()
	if not _base_offsets.is_empty():
		apply_safe_area(_safe_insets)


func _refresh_touch_hud() -> void:
	if _pause_menu is VersusPause:
		(_pause_menu as VersusPause).set_touch_enabled(touch_enabled)
	if _touch_hud != null:
		_touch_hud.set_active(touch_enabled and page == Page.LIVE and not menu_open and (_how_to == null or not _how_to.visible))
	var pause_button := get_node_or_null("%Pause") as Control
	if pause_button != null:
		pause_button.visible = not touch_enabled and page != Page.IDLE
	var rerack_button := get_node_or_null("%Rerack") as Button
	if rerack_button != null:
		rerack_button.visible = is_practice() and page in [Page.LIVE, Page.PAUSED]
		# The table is racked again only between shots: the button is off while the balls run (WAIT_TO_RERACK says so).
		rerack_button.disabled = not my_turn()


func _pause() -> void:
	if page != Page.LIVE or gone or feel.holds_result():
		return
	aim_pad.cancel()
	power_bar.cancel()
	spin_picker.cancel()
	if client != null:
		# The match plays on under the pause.
		if menu_open:
			return
		menu_open = true
		_refresh_touch_hud()
		_pause_menu.call(&"open", true)
		return
	page = Page.PAUSED
	if audio != null:
		audio.set_paused(true)
	table_view.set_paused(true)
	_refresh_touch_hud()
	_pause_menu.call(&"open", false)


func _resume() -> void:
	_pause_menu.hide()
	_how_to.hide()
	if client != null:
		menu_open = false
	elif page == Page.PAUSED:
		page = Page.LIVE
		table_view.set_paused(false)
		if audio != null:
			audio.set_paused(false)
	get_viewport().gui_release_focus()
	_refresh_touch_hud()


func _open_how_to() -> void:
	_pause_menu.hide()
	_how_to.call(&"set_touch_enabled", touch_enabled)
	_how_to.show()
	_refresh_touch_hud()


func _close_how_to() -> void:
	_how_to.hide()
	_pause_menu.call(&"open", client != null)
	_refresh_touch_hud()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		touch_enabled = TouchSettings.is_enabled(settings) if settings != null else true
		_refresh_touch_hud()
	if _how_to != null and _how_to.visible:
		return  # the controls page takes Esc itself
	if event.is_action_pressed(&"pause"):
		if gone:
			leave_requested.emit()
			get_viewport().set_input_as_handled()
			return
		if page == Page.LIVE and not menu_open:
			_pause()
			get_viewport().set_input_as_handled()
		elif page == Page.PAUSED or (client != null and menu_open):
			_resume()
			get_viewport().set_input_as_handled()
		return
