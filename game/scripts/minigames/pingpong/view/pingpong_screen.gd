class_name PingpongScreen
extends Control
## The match screen of table tennis (PD-104): the 3D court (PingpongStage), the pointer that is the paddle
## (PingpongPointer) and the HUD around one PingpongMatch against the computer. It owns the input, steps the match
## 60 times a second and never pauses the SceneTree.
## Offline the player is seat 0. Online the display is rotated into the local seat. The paddle is where the pointer is, with no button: PingpongCamera maps the pointer to the
## paddle's surface, each tick that place goes into the match as the seat's input, and each frame the paddle is
## drawn at the pointer's newest place and the ball between its last two ticks. The mouse's arrow is hidden while it
## is the paddle. Esc or the Dừng button opens the shared pause (VersusPause); so does a window that loses focus.
## A finished match is reported through `match_finished`.
## Game feel (GameFeel, under the HUD; PingpongStage is what shakes): a paddle meeting the ball is SMALL (fewer sparks
## as a rally grows), the player's point MEDIUM, a won match BIG (the result waits for its banner and jingle unless the
## banner is tapped away), a lost one LOSS; a point lost starts the chime's streak again. The hit-stop only stops the
## court's drawing: the match steps on under it.

## The match ended: {winner, my_team, score, mode, difficulty, level_name, opponent, seconds, stats, opponent_stats}. Plain
## values only.
signal match_finished(summary: Dictionary)
signal leave_requested
## Cài đặt in the pause: the wiring passes it on and the shell opens the page over the match (MENU-02).
signal settings_requested

enum Page { IDLE, LIVE, PAUSED, RESULT }

const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")
const VIEW: PingpongViewParams = preload("res://data/minigames/pingpong/view.tres")
const PAUSE_SCENE := "res://scenes/minigames/basketball/versus_pause.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/pingpong/pingpong_how_to.tscn"
const SOUNDS_PATH := "res://data/minigames/pingpong/pingpong_sounds.tres"
## The match's sounds are the paddle on the ball and the ball on the table, and nothing else.
const SOUND_CUES: Dictionary[int, StringName] = {PingpongSim.Event.PADDLE: &"paddle", PingpongSim.Event.TABLE: &"table"}
const LEVEL_PATH := "res://data/minigames/pingpong/ai_%s.tres"
const LEFT_NOTICES: Array[int] = [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_WM_WINDOW_FOCUS_OUT]
const YOU := "Bạn"
## Ticks the court stays on show after the last point before the result.
const FINISH_TICKS := 100
## How much of the ball's real turning the drawn ball shows: at its real rate a spinning ball only flickers.
const TURN_SHOWN := 0.12
## A ball that moved further than this in a tick was put somewhere (a serve), not flown: it is not drawn in between.
const JUMP := 0.5
## The bottom of the score plate: pop-ups and confetti stay under it.
const HUD_PLATE := 30.0
const WIN_LINE := "Bạn thắng trận bóng bàn"

## This device's settings (the wiring sets them before a start), for less motion; null: full motion.
var settings: LocalSettings
var feel: GameFeel

var page := Page.IDLE
var game: PingpongMatch
var client: PingpongMatchClient
var names: Array[String] = []
var ai: PingpongAI
var level: PingpongAIParams
var difficulty: StringName = &"normal"
var my_seat: int = 0
var camera: PingpongCamera
## The player's look (the wiring sets it before a start), or null for the default head; and both seats' looks as
## the match shows them (the HUD's heads, then the result's).
var my_look: AvatarLook
var team_looks: Array[AvatarLook] = [null, null]
## The sounds of the match (the pool's player with the table-tennis sound set).
var audio: PoolAudio
## A touch screen (the wiring sets it): the paddle sits above the finger.
var touch_enabled: bool = false:
	set(value):
		if touch_enabled == value:
			return
		touch_enabled = value
		if is_node_ready():
			_apply_touch()
## How long the last tick of the match and its view took (microseconds), for the playtest's readout.
var tick_usec: int = 0
## Numbers of the play for the playtest's readout: the ball's speed off the last stroke (m/s), ticks from that
## stroke to its first bounce, the top of that flight over the table (m), strokes of the rally.
var readout := {"stroke_speed": 0.0, "bounce_ticks": 0, "apex": 0.0, "rally": 0}
## The mouse's arrow is hidden (it is the paddle). Kept here too: a run without a display has no arrow to ask.
var arrow_hidden: bool = false
var _finish_ticks: int = 0
var _ball_before := Vector3.ZERO
var _stroke_tick: int = -1
## The ball's turning so far, as drawn, and a tick ago.
var _turned := Basis.IDENTITY
var _turned_before := Basis.IDENTITY
## Where the ball met the table or a paddle in the last tick (it is drawn through that point, not past it).
var _bend := Vector3.ZERO
var _bent: bool = false
## Each paddle's swing a tick ago (the paddles lean with their swing, drawn between ticks).
var _swing_before: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## The next input is fresh whatever the pointer says (the match began or went on after a pause).
var _fresh_next: bool = true
var _pause_menu: VersusPause
var _how_to: PingpongHowTo
@onready var stage: PingpongStage = %Stage
@onready var pad: PingpongPointer = %Pad
@onready var hud: PingpongHud = %HUD
@onready var _pause: Button = %Pause
@onready var _desktop_pause_height: float = _pause.size.y


func _ready() -> void:
	camera = PingpongCamera.new(VIEW, Vector2(PingpongStage.BASE))
	stage.build(PARAMS, VIEW)
	audio = PoolAudio.new()
	audio.name = "Audio"
	add_child(audio)
	audio.setup(load(SOUNDS_PATH) as PoolSounds, 1)
	_pause_menu = (load(PAUSE_SCENE) as PackedScene).instantiate() as VersusPause
	add_child(_pause_menu)
	_pause_menu.hide()
	_pause_menu.resume_requested.connect(resume)
	_pause_menu.how_to_requested.connect(_open_how_to)
	_pause_menu.leave_requested.connect(func() -> void: leave_requested.emit())
	_pause_menu.settings_requested.connect(settings_requested.emit)
	_pause.pressed.connect(pause)
	feel = GameFeel.new()
	feel.name = "Feel"
	add_child(feel)
	move_child(feel, hud.get_index())
	feel.bind(stage)
	feel.hud_bottom = HUD_PLATE
	_apply_touch()
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()
	show_idle()


func _exit_tree() -> void:
	_show_arrow(true)


func _notification(what: int) -> void:
	if what in LEFT_NOTICES and page == Page.LIVE:
		pause()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed(&"pause"):
		return
	if page == Page.LIVE:
		pause()
		get_viewport().set_input_as_handled()
	elif page == Page.PAUSED:
		resume()
		get_viewport().set_input_as_handled()


## The court with nothing playing (behind the menus of the playtest).
func show_idle() -> void:
	page = Page.IDLE
	game = PingpongMatch.new(PARAMS)
	ai = null
	pad.release_finger()
	if _how_to != null:
		_how_to.hide()
	_pause_menu.hide()
	_pause.hide()
	hud.hide()
	if audio != null:
		audio.stop()
	feel.stop()
	_show_arrow(true)
	_draw_court(1.0)


## Starts a match against the computer at `level_id` (easy, normal, hard). `match_seed` 0 takes the clock.
func begin(level_id: StringName, match_seed: int = 0) -> void:
	difficulty = level_id
	level = load(LEVEL_PATH % level_id) as PingpongAIParams
	game = PingpongMatch.new(PARAMS, my_seat)
	game.point_scored.connect(_on_point)
	game.finished.connect(_on_finished)
	feel.stop()
	feel.reduced_motion = settings != null and bool(settings.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))
	ai = PingpongAI.new(1 - my_seat, PARAMS, level, match_seed if match_seed != 0 else int(Time.get_ticks_usec()) | 1)
	page = Page.LIVE
	audio.set_paused(false)
	_finish_ticks = 0
	_stroke_tick = -1
	_ball_before = game.sim.position
	camera.set_sway(0.0)
	_pause_menu.hide()
	_pause.show()
	hud.show()
	hud.show_names(YOU, level.level_name)
	team_looks[my_seat] = my_look if my_look != null else VersusArt.look_for("seat0")
	team_looks[1 - my_seat] = VersusArt.look_for("pingpong:%s" % level.level_name)
	var art := VersusArt.new()
	hud.show_faces(AthleteHead.small(art, team_looks[my_seat], my_seat), AthleteHead.small(art, team_looks[1 - my_seat], 1 - my_seat))
	hud.clear_point()
	_refresh()


func begin_online(remote: PingpongMatchClient, info: Dictionary) -> void:
	client = remote
	game = remote.game
	my_seat = remote.seat
	names.assign(info.names)
	remote.point.connect(_on_point)
	remote.confirmed.connect(_online_hits)
	page = Page.LIVE
	feel.reduced_motion = settings != null and bool(settings.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))
	for i in 2:
		team_looks[i] = VersusArt.look_of(info.looks[i], names[i])
	var art := VersusArt.new()
	hud.show_names(names[my_seat], names[1 - my_seat])
	hud.show_faces(AthleteHead.small(art, team_looks[my_seat], my_seat), AthleteHead.small(art, team_looks[1 - my_seat], 1 - my_seat))
	hud.show()
	_pause.show()
	_ball_before = game.sim.position
	_refresh()


func finish_online(winner: int) -> void:
	page = Page.RESULT
	_pause_menu.close()
	if _how_to != null:
		_how_to.hide()
	_pause.hide()
	_show_arrow(true)
	audio.set_paused(false)
	hud.show_end(winner == my_seat)
	_on_finished(winner)


func _online_hits(hits: PackedFloat32Array) -> void:
	if page == Page.LIVE:
		_show_hits(hits)


func _online_tick() -> void:
	_ball_before = game.sim.position + client.ball_offset
	for i in 2:
		_swing_before[i] = game.paddles[i].velocity
	_turned_before = _turned
	var spin := _local(game.sim.spin)
	if spin.length_squared() > 1.0:
		_turned = (Basis(spin.normalized(), spin.length() * PingpongSim.DT * TURN_SHOWN) * _turned).orthonormalized()
	audio.advance(0.0)
	_bent = false
	# Pause covers the court locally. Hold the last position, never swing from menu clicks.
	var paddle := _my_input() if page == Page.LIVE else PingpongInput.pack(
			game.paddles[my_seat].position.dot(PingpongParams.right(my_seat)), absf(game.paddles[my_seat].position.z))
	client.advance(paddle)
	if page == Page.LIVE:
		stage.court.push_trail(_local(game.sim.position + client.ball_offset))
		_refresh()
		hud.online_status(client, names)


func _local(point: Vector3) -> Vector3:
	return point if my_seat == 0 else Vector3(-point.x, point.y, -point.z)


func pause() -> void:
	if page != Page.LIVE:
		return
	page = Page.PAUSED
	pad.release_finger()
	_pause.hide()
	audio.set_paused(true)
	_show_arrow(true)
	_pause_menu.open(client != null)


func resume() -> void:
	if page != Page.PAUSED:
		return
	page = Page.LIVE
	audio.set_paused(false)
	_pause_menu.close()
	_pause.show()
	# The pointer may be anywhere by now: the paddle's jump to it is not a swing.
	pad.take_fresh()
	_fresh_next = true


func _open_how_to() -> void:
	if _how_to == null:
		_how_to = (load(HOW_TO_SCENE) as PackedScene).instantiate() as PingpongHowTo
		add_child(_how_to)
		_how_to.setup(false)
		_how_to.back_requested.connect(_close_how_to)
	_pause_menu.hide()
	_how_to.set_touch_enabled(touch_enabled)
	_how_to.show()


func _close_how_to() -> void:
	_how_to.hide()
	_pause_menu.open(client != null)


@warning_ignore("integer_division")
func seconds() -> int:
	return game.tick / 60 if game != null else 0



func _physics_process(_delta: float) -> void:
	if client != null and page in [Page.LIVE, Page.PAUSED]:
		_online_tick()
		return
	if page != Page.LIVE:
		return
	var started := Time.get_ticks_usec()
	audio.advance(0.0)
	if game.is_over():
		game.step(_my_input(), ai.input(game))
		_finish_ticks += 1
		if _finish_ticks >= FINISH_TICKS and not feel.holds_result():
			_finish()
	else:
		_ball_before = game.sim.position
		_turned_before = _turned
		for seat in 2:
			_swing_before[seat] = game.paddles[seat].velocity
		var spin := game.sim.spin
		if spin.length_squared() > 1.0:
			_turned = (Basis(spin.normalized(), spin.length() * PingpongSim.DT * TURN_SHOWN) * _turned).orthonormalized()
		var mine := _my_input()
		var theirs := ai.input(game)
		game.step(mine if my_seat == 0 else theirs, theirs if my_seat == 0 else mine)
		stage.court.push_trail(game.sim.position)
		_read_play()
		_refresh()
	tick_usec = Time.get_ticks_usec() - started


func _process(delta: float) -> void:
	if not is_visible_in_tree() or game == null:
		return
	_show_arrow(page != Page.LIVE or not pad.is_inside())
	if page == Page.LIVE and feel.is_frozen():
		return  # a hit-stop holds the court's drawing; the match steps on
	if page == Page.LIVE:
		camera.follow(_local(game.sim.position).x, delta * 60.0)
	_draw_court(Engine.get_physics_interpolation_fraction() if page == Page.LIVE else 1.0)


## Where the pointer puts the paddle, in seat 0's frame: (x, depth).
func pointer_place() -> Vector2:
	if not pad.known:
		return Vector2(0.0, PARAMS.half_length() + 0.2)
	return camera.to_seat(pad.at, PARAMS)


func _my_input() -> int:
	var place := pointer_place()
	var fresh := pad.take_fresh() or _fresh_next
	_fresh_next = false
	return PingpongInput.pack(place.x, place.y, fresh)


## Draws the court: the ball `share` of the way from its last tick to this one, the player's paddle at the pointer
## now, the other paddle where the match has it.
func _draw_court(share: float) -> void:
	var court := stage.court
	court.set_camera(camera.transform())
	var ball := game.sim.position
	if client != null:
		ball += client.ball_offset
	var live := page == Page.LIVE
	if live and _ball_before.distance_to(ball) < JUMP:
		ball = ball_between(_ball_before, ball, share)
	elif live:
		court.clear_trail()
	court.set_ball(_local(ball), _turned_before.slerp(_turned, share) if live else _turned,
			game.sim.velocity.length() if game.phase == PingpongMatch.Phase.RALLY else 0.0)
	var place := pointer_place()
	var mine := game.paddles[my_seat]
	court.set_paddle(0, PARAMS.seat_point(0, place.x, place.y) if live else _local(mine.position),
			_local(_swing_before[my_seat].lerp(mine.velocity, share) if live else mine.velocity))
	var other := game.paddles[1 - my_seat]
	var offset := client.other_offset if client != null else Vector3.ZERO
	court.set_paddle(1, _local(other.previous.lerp(other.position, share) + offset if live else other.position),
			_local(_swing_before[1 - my_seat].lerp(other.velocity, share) if live else other.velocity))


## The ball `share` of the way from its place a tick ago to its place now: straight, or through the point where it
## met the table or a paddle in that tick, so a bounce is drawn on the table and not cut short above it.
func ball_between(from: Vector3, to: Vector3, share: float) -> Vector3:
	if not _bent:
		return from.lerp(to, share)
	var first := from.distance_to(_bend)
	var second := _bend.distance_to(to)
	var gone := share * (first + second)
	if gone <= first:
		return from.lerp(_bend, gone / maxf(first, 0.0001))
	return _bend.lerp(to, (gone - first) / maxf(second, 0.0001))


func _refresh() -> void:
	hud.show_score(game.score[my_seat], game.score[1 - my_seat])
	hud.show_serve(game.server == my_seat)
	if game.phase == PingpongMatch.Phase.SERVE or game.phase == PingpongMatch.Phase.RALLY:
		hud.clear_point()


func _on_point(seat: int, reason: StringName) -> void:
	hud.show_point(seat == my_seat, reason)
	if seat != my_seat:
		feel.miss()
	elif reason != PingpongMatch.FORFEIT:
		feel.play(GameFeel.Tier.MEDIUM, camera.project(_local(game.sim.position)), 1,
				{"direction": Vector2.UP, "rally": game.rules.strokes})


func _on_finished(winner: int) -> void:
	var middle := camera.project(Vector3.ZERO)
	if winner == my_seat:
		feel.play(GameFeel.Tier.BIG, middle, 0, {"line": WIN_LINE})
	else:
		feel.play(GameFeel.Tier.LOSS, middle)


## Keeps the readout's numbers of the last stroke.
func _read_play() -> void:
	var events := game.sim.events
	for at in range(0, events.size(), PingpongSim.EVENT_SIZE):
		if events[at] == PingpongSim.Event.PADDLE:
			_stroke_tick = game.tick
			readout.stroke_speed = game.sim.velocity.length()
			readout.apex = game.sim.position.y
			readout.rally = game.rules.strokes
		elif events[at] == PingpongSim.Event.TABLE and _stroke_tick >= 0:
			readout.bounce_ticks = game.tick - _stroke_tick
			_stroke_tick = -1
	if _stroke_tick >= 0:
		readout.apex = maxf(readout.apex, game.sim.position.y)
	# A flash where the ball met a paddle, the table or the net; a sound for the paddle and the table.
	_show_hits(game.sim.hits)


func _show_hits(hits: PackedFloat32Array) -> void:
	_bent = false
	for at in range(0, hits.size(), PingpongSim.HIT_SIZE):
		var kind := int(hits[at])
		var where := _local(Vector3(hits[at + 1], hits[at + 2], hits[at + 3]))
		if kind == PingpongSim.Event.PADDLE or kind == PingpongSim.Event.TABLE:
			_bent = true
			_bend = Vector3(hits[at + 1], PARAMS.ball_radius if kind == PingpongSim.Event.TABLE else hits[at + 2], hits[at + 3])
		var strength: float = hits[at + 4] * (1.0 if kind == PingpongSim.Event.PADDLE else VIEW.sound_bounce)
		if SOUND_CUES.has(kind) and strength >= VIEW.sound_silent:
			audio.play(SOUND_CUES[kind], strength / VIEW.sound_full, clampf(where.x / PARAMS.half_width(), -1.0, 1.0) * audio.sounds.pan_width)
		if kind == PingpongSim.Event.PADDLE:
			feel.play(GameFeel.Tier.SMALL, camera.project(where), 0,
					{"sound": false, "rally": game.rules.strokes})
		if kind == PingpongSim.Event.PADDLE or kind == PingpongSim.Event.TABLE or kind == PingpongSim.Event.NET:
			stage.court.spark(where, hits[at + 4] * (1.0 if kind == PingpongSim.Event.PADDLE else 0.3))


func _finish() -> void:
	page = Page.RESULT
	_show_arrow(true)
	_pause.hide()
	hud.show_end(game.winner == my_seat)
	match_finished.emit({"winner": game.winner, "my_team": my_seat, "score": [game.score[0], game.score[1]], "mode": "npc_1v1",
			"difficulty": String(difficulty), "level_name": level.level_name, "opponent": level.level_name, "seconds": seconds(),
			"stats": game.stats[my_seat].duplicate(), "opponent_stats": game.stats[1 - my_seat].duplicate()})


func _show_arrow(on: bool) -> void:
	arrow_hidden = not on
	var wanted := Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted


func _apply_touch() -> void:
	stage.max_scale = VIEW.pixel_scale_touch if touch_enabled else VIEW.pixel_scale_max
	pad.touch_lift = VIEW.touch_lift
	_pause.text = "II" if touch_enabled else "Dừng"
	_pause.tooltip_text = "Tạm dừng" if touch_enabled else ""
	TouchUi.apply_min_height(_pause, touch_enabled, 50.0)
	_pause.size.y = maxf(_desktop_pause_height, _pause.get_combined_minimum_size().y)
	_pause_menu.set_touch_enabled(touch_enabled)
	if _how_to != null:
		_how_to.set_touch_enabled(touch_enabled)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_anchored_safe_area(_pause, insets, -1, 1)
