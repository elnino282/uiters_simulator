class_name FootballPitchView
extends Node2D

## A word shouted over the pitch: its text, the screen point under it and its colour (FootballHud draws them).
signal shouted(text: String, at: Vector2, colour: Color)

const INK := Color("222034")
const CHALK := Color("eee5cf")
const SKY := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_sky.png")
const CAMPUS := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_campus.png")
const TREES := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_trees.png")
const PAVEMENT := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_pavement.png")
## The goal (game/art_source/fb_side_v01/goal/make_fb_goal_v01.py): the back layer under the athletes and the ball, the
## front layer (post, crossbar, near netting; rest and three ripple frames) over them. The left goal; the right one is
## mirrored. Both cells sit at GOAL_ORIGIN.
const GOAL_BACK := preload("res://assets/minigames/head_football/goal_v01/fb_goal_v01_back.png")
const GOAL_FRONT := preload("res://assets/minigames/head_football/goal_v01/fb_goal_v01_front.png")
const GOAL_ORIGIN := Vector2(0, 165)
const GOAL_CELL := Vector2(32, 155)
const GOAL_RIPPLE_FRAMES := 3
## Ticks the crossbar shudders after the ball hits it.
const BAR_TICKS := 6
const SOUNDS: VersusSounds = preload("res://data/minigames/head_football/football_sounds.tres")
## Words shouted over the pitch (WOW and the campus match): by kick style and by moment.
const KICK_WORDS := {&"volley": "VÔ-LÊ!", &"chip": "HẤT BỔNG!", &"super": "SIÊU SÚT!", &"bicycle": "MÓC BÓNG!"}
const GOAL_WORDS := {&"bicycle": "MÓC BÓNG!", &"volley": "VÔ-LÊ!", &"chip": "HẤT BỔNG!", &"super": "SIÊU SÚT!", &"head": "ĐÁNH ĐẦU!",
		&"down": "SÚT CẮM!", &"drive": "VÀO!", &"body": "VÀO!"}
const MOMENT_WORDS := {&"save": "CỨU THUA!", &"bar": "CHẠM XÀ!", &"scramble": "TRANH CHẤP!",
		&"drop_ball": "BÓNG KẸT!", &"stomp": "DẬM ĐẦU!"}
## How each touch reads in a goal line: "Bạn ghi bàn bằng cú vô-lê!".
const STYLE_NAMES := {&"bicycle": "cú móc bóng", &"volley": "cú vô-lê", &"chip": "cú hất bổng", &"super": "siêu sút", &"head": "cú đánh đầu",
		&"down": "cú sút cắm", &"drive": "cú sút căng", &"body": "người"}
const CALLOUT_TICKS := 60
const TRAIL := 8
const TRAIL_SPEED := 260.0
const GOLD := Color("ffda82")
## A ball step longer than this is a cut (kick-off, a reset): the view does not slide across it.
const SNAP_DISTANCE := 40.0
## Hitstop (the view holds while the match runs on) only for the big moments, and the shake after a touch.
const HOLD_KINDS: Array[StringName] = [&"goal", &"save"]
const HOLD_TICKS := 2
const BIG_SHAKE := 5
const TOUCH_SHAKE := 3
## Ticks the net scored in ripples, and the times it does for a last-second goal.
const RIPPLE_TICKS := 18
const LATE_RIPPLES := 2
## How deep in the goal a scored ball comes to rest (its centre, from the edge of the screen).
const NET_DEPTH := 11.0
## The ring that says "you can shoot now": how long it shows, and how long no shot must have been there before it.
const READY_TICKS := 12
const READY_GAP := 15
const READY_TINT := Color("8ee1ff")
var athletes: Array[FootballAthlete] = []
## Draw-only shift of each athlete from where the match has it: an online correction fading out.
var athlete_offsets: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var sim: FootballMatch
var wow: bool
var reduced_motion: bool
var shown_ball: Vector2
var ticks: int
var hold: int
var shake: int
var clash: int
var pulse: int
## The final whistle waits while set (the last goal is still being celebrated).
var full_time_held: bool = false
## Ticks left of the "you can shoot now" ring round the ball, and since when no shot was there.
var ready_ticks: int = 0
var _no_shot_ticks: int = READY_GAP
## How fast a scored ball drops in the net (the view's own; the match keeps the ball where it crossed the line).
var _net_fall: float = 0.0
var _whistled: bool = false
var flash_ticks: int
var flash_at: Vector2
var net_seat: int
var spin: float
var paths: Array[FootballMatch.KickPreview] = [null, null]
var ball_node: Node2D
## The front of both goals, over the ball and the athletes.
var goal_node: Node2D
## Ticks left of the crossbar's shudder, and which goal's bar it is.
var bar_ticks: int = 0
var bar_seat: int = 0
## Words and other effects drawn above everything else.
var fx_node: Node2D
## The cues, the crowd and the music (VersusAudio with the football sound set).
var audio: VersusAudio
## Whether the pitch draws its words itself (the playtest scene). The campus match leaves them to its HUD.
var draw_words: bool = true
var callout: String = ""
var callout_at: Vector2
var callout_age: int = CALLOUT_TICKS
var callout_color := Color.WHITE
var trail := PackedVector2Array()
var _super_trail: int = 0
var _last_count: int = 0
var _last_phase: int = -1
## The ball on the previous tick and now (exact), and the physics frame the view last advanced on: between ticks the
## ball and the athletes are drawn part of the way along (_process), but only right after a tick the view took.
var _ball_from: Vector2
var _ball_to: Vector2
var _advanced_on: int = -1


## A backdrop only (the menus behind their cards): the sky, campus, pitch and goals, no athletes, ball or sound.
@export var standalone: bool = false


func _ready() -> void:
	if standalone:
		return
	_setup_players()
	goal_node = Node2D.new()
	fx_node = Node2D.new()
	add_child(goal_node)
	goal_node.draw.connect(_draw_goal_fronts)
	add_child(fx_node)
	fx_node.draw.connect(_draw_fx)
	audio = VersusAudio.new()
	add_child(audio)
	audio.setup(SOUNDS, 1)


func _setup_players() -> void:
	var art := VersusArt.new()
	for seat in 2:
		var athlete := FootballAthlete.new()
		var look := AvatarLook.new()
		if seat == 1:
			look.set_id(&"hair_style", &"ponytail")
			look.set_id(&"skin", &"skin_medium")
		athlete.setup(art, seat, look)
		athletes.append(athlete)
		add_child(athlete)
	ball_node = Node2D.new()
	add_child(ball_node)
	ball_node.draw.connect(_draw_ball)


## A still matchup on the menu backdrop. No match clock, effects or sound.
func show_preview() -> void:
	_setup_players()
	for seat in 2:
		var player := athletes[seat]
		player.show_runner(Vector2(196 + seat * 248, 310), 1 - 2 * seat, false, 5 if seat == 0 else 0, false)
		player.scale *= 4
	shown_ball = Vector2(320, 216)
	ball_node.position = -shown_ball
	ball_node.scale = Vector2(2, 2)


## Dresses a seat's athlete in `look` (the campus match gives the player's own look to seat 0).
func set_look(seat: int, look: AvatarLook) -> void:
	var old := athletes[seat]
	var athlete := FootballAthlete.new()
	athlete.setup(VersusArt.new(), seat, look)
	add_child(athlete)
	move_child(athlete, old.get_index())
	remove_child(old)
	old.queue_free()
	athletes[seat] = athlete


func bind(model: FootballMatch, effects: bool, reduced: bool) -> void:
	if sim != null:
		sim.contact.disconnect(_on_contact)
		sim.touched.disconnect(_on_touched)
	sim = model
	sim.contact.connect(_on_contact)
	sim.touched.connect(_on_touched)
	wow = effects
	reduced_motion = reduced
	ticks = 0
	hold = 0
	shake = 0
	clash = 0
	pulse = 0
	bar_ticks = 0
	spin = 0
	flash_ticks = 0
	callout = ""
	callout_age = CALLOUT_TICKS
	trail.clear()
	_last_count = 0
	_last_phase = -1
	_whistled = false
	full_time_held = false
	_net_fall = 0.0
	ready_ticks = 0
	_no_shot_ticks = READY_GAP
	if wow:
		audio.start_loops()
	else:
		audio.stop_loops()
	position = Vector2.ZERO
	athlete_offsets.fill(Vector2.ZERO)
	for athlete in athletes:
		athlete.snap()
	_ball_from = sim.ball
	_ball_to = sim.ball
	clear_aim()
	advance()


func set_aim(left: FootballMatch.KickPreview, right: FootballMatch.KickPreview) -> void:
	if left == null:
		_no_shot_ticks += 1
		ready_ticks = 0
	else:
		if _no_shot_ticks >= READY_GAP:
			ready_ticks = READY_TICKS
		_no_shot_ticks = 0
	paths[0] = left
	paths[1] = right
	ball_node.queue_redraw()


func clear_aim() -> void:
	set_aim(null, null)


func advance() -> void:
	if hold > 0:
		hold -= 1
		return
	ticks += 1
	shake = maxi(shake - 1, 0)
	position.x = (1 if shake % 2 == 0 else -1) if shake > 0 else 0
	flash_ticks = maxi(flash_ticks - 1, 0)
	clash = maxi(clash - 1, 0)
	ready_ticks = maxi(ready_ticks - 1, 0)
	pulse = maxi(pulse - 1, 0)
	if pulse == RIPPLE_TICKS:
		_play(&"cheer")
	bar_ticks = maxi(bar_ticks - 1, 0)
	spin += sim.spin * FootballMatch.DT
	var ball := _ball_now()
	_ball_from = _ball_to if _ball_to.distance_to(ball) <= SNAP_DISTANCE else ball
	_ball_to = ball
	_advanced_on = Engine.get_physics_frames()
	shown_ball = ball.round()
	callout_age = mini(callout_age + 1, CALLOUT_TICKS)
	_super_trail = maxi(_super_trail - 1, 0)
	if wow and not reduced_motion and sim.velocity.length() > TRAIL_SPEED and sim.phase == FootballMatch.Phase.LIVE:
		trail.append(shown_ball)
		if trail.size() > TRAIL:
			trail.remove_at(0)
	elif not trail.is_empty():
		trail.remove_at(0)
	_mark_flow()
	for i in athletes.size():
		var reaction: StringName = &""
		if wow and sim.goal_ticks > 0 and sim.scorer >= 0:
			if sim.scorer == i:
				reaction = &"celebrate"
			elif sim.own_goal:
				reaction = &"stun"
		elif clash > 0 or sim.players[i].off_balance():
			reaction = &"stun"
		athletes[i].present(sim.players[i], ticks, reaction, sim.ball, athlete_offsets[i])
		if sim.players[i].charged and sim.players[i].swing == 26:
			_play(&"charge")
	ball_node.queue_redraw()
	goal_node.queue_redraw()
	fx_node.queue_redraw()
	queue_redraw()


## Where the ball is drawn this tick: the match's ball, or, once it is in, one that sinks into the net.
func _ball_now() -> Vector2:
	if sim.goal_ticks <= 0 or sim.phase not in [FootballMatch.Phase.GOAL, FootballMatch.Phase.FINISHED]:
		_net_fall = 0.0
		return sim.ball
	var from := sim.ball if _net_fall == 0.0 else _ball_to
	_net_fall += sim.params.ball_gravity * FootballMatch.DT
	var rest := NET_DEPTH if sim.ball.x < FootballMatch.WIDTH * 0.5 else FootballMatch.WIDTH - NET_DEPTH
	return Vector2(move_toward(from.x, rest, 1.0), minf(from.y + _net_fall * FootballMatch.DT, FootballMatch.FLOOR - FootballMatch.BALL))


## A last-second goal that ties or takes the lead: the net ripples again and the crowd cheers twice.
func celebrate_late_goal() -> void:
	pulse = RIPPLE_TICKS * LATE_RIPPLES


## Between two ticks: the athletes and the ball part of the way from the last tick to this one, so the motion stays
## smooth on screens faster than 60 Hz. A frame the view did not advance on (paused, hitstop, slow motion) shows the
## tick as it is.
func _process(_delta: float) -> void:
	if sim == null or standalone:
		return
	var fraction := Engine.get_physics_interpolation_fraction() if _advanced_on == Engine.get_physics_frames() else 1.0
	for athlete in athletes:
		athlete.interpolate(fraction)
	var ball := _ball_from.lerp(_ball_to, fraction).round()
	if ball != shown_ball:
		shown_ball = ball
		ball_node.queue_redraw()
	queue_redraw()


## Sounds of the match's flow: a beep per count of the 3-2-1, the whistle at kick-off and full time, the crowd louder
## near the end.
func _mark_flow() -> void:
	if sim.phase == FootballMatch.Phase.KICKOFF:
		var count := ceili(sim.kickoff_ticks / 30.0)
		if count != _last_count:
			_last_count = count
			_play(&"beep")
	elif _last_phase == FootballMatch.Phase.KICKOFF and sim.phase == FootballMatch.Phase.LIVE:
		_play(&"whistle")
	if sim.phase == FootballMatch.Phase.FINISHED and not _whistled and not full_time_held:
		_whistled = true
		_play(&"whistle")
		audio.stop_loops()
	# The crowd grows tense over the last seconds of a close match.
	audio.tense = (sim.ticks_left <= SOUNDS.tense_seconds * 60
			and absi(sim.score[0] - sim.score[1]) <= SOUNDS.tense_margin)
	audio.advance()
	_last_phase = sim.phase


## Pauses or resumes the crowd and the music with the match.
func set_paused(paused: bool) -> void:
	audio.set_paused(paused)


## Shouts `text` over the pitch at `at` (kept on screen).
func shout(text: String, at: Vector2, color: Color = Color.WHITE) -> void:
	shouted.emit(text, at, color)
	if not draw_words:
		return
	callout = text
	callout_at = Vector2(clampf(at.x, 70, FootballMatch.WIDTH - 70), clampf(at.y - 26, 60, 230))
	callout_age = 0
	callout_color = color


func _play(kind: StringName) -> void:
	audio.play(kind)


## A header or body touch, once while the ball stays with that player.
func _on_touched(kind: StringName, _seat: int) -> void:
	if not wow:
		return
	audio.on_event(kind)
	if kind == &"head":
		_flash()


func _flash() -> void:
	if not reduced_motion:
		flash_ticks = 7
		flash_at = sim.ball.round()


func _on_contact(kind: StringName, seat: int) -> void:
	if kind in [&"head", &"body"]:
		return  # every collision step; _on_touched counts them
	if kind == &"goal" or kind == &"kick" or wow:
		audio.on_event(kind)
	if not wow:
		return
	if kind in [&"kick", &"bar"]:
		_flash()
	if kind == &"bar" and not reduced_motion:
		bar_ticks = BAR_TICKS
		bar_seat = 0 if sim.ball.x < FootballMatch.WIDTH * 0.5 else 1
	if kind == &"clash":
		clash = 9
	if kind == &"goal":
		pulse = RIPPLE_TICKS
		net_seat = 1 - seat
		_play(&"cheer")
		var word: String = "PHẢN LƯỚI!" if sim.own_goal else GOAL_WORDS.get(sim.goal_style, "VÀO!")
		shout(word, Vector2(90 if net_seat == 0 else FootballMatch.WIDTH - 90, 150), GOLD)
	elif kind == &"kick" and KICK_WORDS.has(sim.last_kick_style):
		shout(KICK_WORDS[sim.last_kick_style], sim.ball, GOLD if sim.last_kick_style == &"super" else Color.WHITE)
		if sim.last_kick_style == &"super":
			_super_trail = 40
	elif MOMENT_WORDS.has(kind):
		shout(MOMENT_WORDS[kind], sim.ball)
		if kind == &"bar":
			# The event cue is the frame's clang; the crowd's "ooh" goes with it (a save's is its event cue).
			_play(&"ooh")
	if reduced_motion:
		return
	var big := kind in HOLD_KINDS or (kind == &"kick" and sim.last_kick_style == &"super")
	if big:
		hold = HOLD_TICKS
		shake = BIG_SHAKE
	elif kind in [&"bar", &"kick", &"scramble"]:
		shake = maxi(shake, TOUCH_SHAKE)


func _draw() -> void:
	draw_texture(SKY, Vector2.ZERO)
	draw_texture(CAMPUS, Vector2(0, 92))
	draw_texture_rect_region(TREES, Rect2(0, 58, 640, 136), Rect2(0, 0, 640, 136))
	draw_rect(Rect2(0, 264, 640, 86), Color("527a49"))
	for i in range(0, 10, 2):
		draw_rect(Rect2(i * 64, 264, 64, 86), Color("597f4f"))
	draw_rect(Rect2(0, 273, 640, 2), CHALK)
	draw_rect(Rect2(0, 341, 640, 2), CHALK)
	draw_rect(Rect2(319, 274, 2, 68), CHALK)
	draw_set_transform(Vector2(320, 309), 0, Vector2(1, 0.45))
	draw_arc(Vector2.ZERO, 34, 0, TAU, 36, CHALK, 2)
	draw_set_transform(Vector2.ZERO)
	draw_texture(PAVEMENT, Vector2(0, 350))
	for seat in 2:
		_draw_goal(seat)
	if sim != null:
		for athlete in athletes:
			draw_rect(Rect2(athlete.position.x - 14, FootballMatch.FLOOR, 28, 3), Color("365b3d"))
		draw_rect(Rect2(shown_ball.x - 5, FootballMatch.FLOOR, 10, 2), Color("365b3d"))


func _draw_goal(seat: int) -> void:
	_mirror(self, seat)
	draw_texture(GOAL_BACK, GOAL_ORIGIN)
	if standalone:
		draw_texture_rect_region(GOAL_FRONT, Rect2(GOAL_ORIGIN, GOAL_CELL), Rect2(Vector2.ZERO, GOAL_CELL))
	draw_set_transform(Vector2.ZERO)


## The fronts of both goals: the net that was scored in ripples back, a crossbar that was hit shudders.
func _draw_goal_fronts() -> void:
	for seat in 2:
		var frame := goal_frame(seat)
		var nudge := Vector2(0, (1 if bar_ticks % 2 == 0 else -1) if bar_ticks > 0 and seat == bar_seat else 0)
		_mirror(goal_node, seat)
		goal_node.draw_texture_rect_region(GOAL_FRONT, Rect2(GOAL_ORIGIN + nudge, GOAL_CELL),
				Rect2(Vector2(GOAL_CELL.x * frame, 0), GOAL_CELL))
	goal_node.draw_set_transform(Vector2.ZERO)


## The front frame of seat `seat`'s goal now: 0 at rest, then 1, 2, 3 as the net settles after a goal.
func goal_frame(seat: int) -> int:
	if pulse <= 0 or seat != net_seat or reduced_motion:
		return 0
	return clampi(GOAL_RIPPLE_FRAMES - ((pulse - 1) % RIPPLE_TICKS) * GOAL_RIPPLE_FRAMES / RIPPLE_TICKS, 1, GOAL_RIPPLE_FRAMES)


## Draws on `canvas` as the left goal (seat 0) or mirrored onto the right one.
static func _mirror(canvas: CanvasItem, seat: int) -> void:
	canvas.draw_set_transform(Vector2(0 if seat == 0 else FootballMatch.WIDTH, 0), 0, Vector2(1 if seat == 0 else -1, 1))


func _draw_fx() -> void:
	if callout.is_empty() or callout_age >= CALLOUT_TICKS:
		return
	var font := ThemeDB.fallback_font
	var theme := ThemeDB.get_project_theme()
	if theme != null and theme.default_font != null:
		font = theme.default_font
	# Pops in over six ticks, holds, then fades.
	# The pixel font is drawn at its own size and scaled up twice, so it stays crisp.
	var grow := 2.0 if reduced_motion else lerpf(1.2, 2.0, minf(callout_age / 6.0, 1.0))
	var fade := clampf((CALLOUT_TICKS - callout_age) / 15.0, 0.0, 1.0)
	var size := 16
	var width := font.get_string_size(callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	fx_node.draw_set_transform(callout_at.round(), 0, Vector2(grow, grow))
	var origin := Vector2(-width * 0.5, 0).round()
	fx_node.draw_string_outline(font, origin, callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(INK, fade))
	fx_node.draw_string(font, origin, callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(callout_color, fade))
	fx_node.draw_set_transform(Vector2.ZERO)


func _draw_ball() -> void:
	for i in trail.size():
		var strength := float(i + 1) / trail.size()
		var tint := GOLD if _super_trail > 0 else CHALK
		ball_node.draw_circle(trail[i], FootballMatch.BALL * (0.4 + 0.5 * strength), Color(tint, 0.35 * strength))
	for seat in paths.size():
		if paths[seat] != null:
			_draw_aim(paths[seat], seat)
	if ready_ticks > 0:
		var ring := 12.0 if reduced_motion else 11.0 + ready_ticks / 3
		ball_node.draw_arc(shown_ball, ring, 0, TAU, 24, INK, 4)
		ball_node.draw_arc(shown_ball, ring, 0, TAU, 24, READY_TINT, 2)
	if flash_ticks > 0:
		var radius := 18 - flash_ticks
		for direction: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var tip := flash_at + direction * radius
			ball_node.draw_line(tip - direction * 3, tip, CHALK, 2)
	ball_node.draw_circle(shown_ball, FootballMatch.BALL, INK)
	ball_node.draw_circle(shown_ball, FootballMatch.BALL - 1, CHALK)
	var patch := Vector2(roundf(2.0 * sin(spin)), -1)
	ball_node.draw_rect(Rect2(shown_ball + Vector2(-3, -6), Vector2(3, 2)), INK)
	ball_node.draw_rect(Rect2(shown_ball + Vector2(4, 2), Vector2(2, 3)), INK)
	ball_node.draw_rect(Rect2(shown_ball + patch - Vector2(2, 2), Vector2(5, 4)), INK)
	ball_node.draw_rect(Rect2(shown_ball + Vector2(-5, 3), Vector2(3, 2)), Color("35566b"))

func _draw_aim(guide: FootballMatch.KickPreview, seat: int) -> void:
	var tint := READY_TINT if seat == 0 else Color("ffda82")
	var perpendicular := guide.direction.orthogonal()
	var offset := perpendicular * (3 if seat == 0 else -3) if paths[1 - seat] != null else Vector2.ZERO
	var base := shown_ball + offset + guide.direction * (FootballMatch.BALL + 3)
	var tip := (base + guide.direction * 10).round()
	ball_node.draw_line(base.round(), tip, INK, 5)
	ball_node.draw_line(base.round(), tip, tint, 2)
	for wing: float in [-1.0, 1.0]:
		var tail := (tip - guide.direction * 5 + perpendicular * (wing * 3)).round()
		ball_node.draw_line(tip, tail, INK, 4)
		ball_node.draw_line(tip, tail, tint, 2)
	if seat == 0:
		ball_node.draw_circle(base.round(), 2, tint)
	else:
		ball_node.draw_rect(Rect2(base.round() - Vector2(2, 2), Vector2(4, 4)), tint)

	# Nearby impacts need only the direction cue. Dots start at the real contact.
	if guide.impact != FootballMatch.Impact.NONE and guide.origin.distance_to(guide.end) <= 20:
		return
	for sample in guide.points:
		if sample.distance_to(shown_ball) > 24:
			ball_node.draw_circle(sample.round(), 3, INK)
			ball_node.draw_circle(sample.round(), 2, tint)
	var end := guide.end.round()
	match guide.impact:
		FootballMatch.Impact.GRASS:
			var ground := end + Vector2(0, FootballMatch.BALL)
			ball_node.draw_line(ground - Vector2(6, 0), ground + Vector2(6, 0), INK, 5)
			ball_node.draw_line(ground - Vector2(5, 0), ground + Vector2(5, 0), tint, 2)
		FootballMatch.Impact.FRAME:
			ball_node.draw_colored_polygon(PackedVector2Array([
				end + Vector2(0, -6), end + Vector2(6, 0), end + Vector2(0, 6), end + Vector2(-6, 0)
			]), INK)
			ball_node.draw_colored_polygon(PackedVector2Array([
				end + Vector2(0, -3), end + Vector2(3, 0), end + Vector2(0, 3), end + Vector2(-3, 0)
			]), tint)
		FootballMatch.Impact.PLAYER, FootballMatch.Impact.GOAL:
			ball_node.draw_circle(end, 3, INK)
			ball_node.draw_circle(end, 2, tint)
