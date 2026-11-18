class_name FootballPitchView
extends Node2D

const INK := Color("222034")
const CHALK := Color("eee5cf")
const SKY := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_sky.png")
const CAMPUS := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_campus.png")
const TREES := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_trees.png")
const PAVEMENT := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_pavement.png")
const CUES := {
	&"kick": preload("res://assets/audio/basketball/block.wav"),
	&"head": preload("res://assets/audio/basketball/dribble.wav"),
	&"clash": preload("res://assets/audio/basketball/board.wav"),
	&"bar": preload("res://assets/audio/basketball/rim.wav"),
	&"goal": preload("res://assets/audio/basketball/swish.wav"),
	&"charge": preload("res://assets/audio/basketball/super.wav"),
}
var athletes: Array[FootballAthlete] = []
var sim: FootballMatch
var wow: bool
var reduced_motion: bool
var shown_ball: Vector2
var ticks: int
var hold: int
var shake: int
var clash: int
var pulse: int
var flash_ticks: int
var flash_at: Vector2
var net_seat: int
var spin: float
var paths: Array[FootballMatch.KickPreview] = [null, null]
var ball_node := Node2D.new()
var audio := AudioStreamPlayer.new()


func _ready() -> void:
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
	add_child(ball_node)
	ball_node.draw.connect(_draw_ball)
	audio.bus = &"SFX"
	audio.volume_db = -9
	add_child(audio)


func bind(model: FootballMatch, effects: bool, reduced: bool) -> void:
	if sim != null:
		sim.contact.disconnect(_on_contact)
	sim = model
	sim.contact.connect(_on_contact)
	wow = effects
	reduced_motion = reduced
	ticks = 0
	hold = 0
	shake = 0
	clash = 0
	pulse = 0
	spin = 0
	flash_ticks = 0
	audio.stop()
	position = Vector2.ZERO
	clear_aim()
	advance()


func set_aim(left: FootballMatch.KickPreview, right: FootballMatch.KickPreview) -> void:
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
	pulse = maxi(pulse - 1, 0)
	spin += sim.velocity.x * FootballMatch.DT * 0.12
	shown_ball = sim.ball.round()
	for i in athletes.size():
		var reaction: StringName = &""
		if wow and sim.goal_ticks > 0 and sim.scorer >= 0:
			if sim.scorer == i:
				reaction = &"celebrate"
			elif sim.own_goal:
				reaction = &"stun"
		elif clash > 0:
			reaction = &"stun"
		athletes[i].present(sim.players[i], ticks, reaction, sim.ball)
		if sim.players[i].charged and sim.players[i].swing == 26:
			_play(&"charge")
	ball_node.queue_redraw()
	queue_redraw()


func _play(kind: StringName) -> void:
	audio.stream = CUES[kind]
	audio.play()


func _on_contact(kind: StringName, seat: int) -> void:
	if kind == &"goal" or kind == &"kick" or (wow and CUES.has(kind)):
		_play(kind)
	if not wow:
		return
	if kind in [&"kick", &"head", &"bar"] and not reduced_motion:
		flash_ticks = 7
		flash_at = sim.ball.round()
	if kind == &"clash":
		clash = 9
	if kind == &"goal":
		pulse = 18
		net_seat = 1 - seat
	if not reduced_motion and kind in [&"bar", &"kick", &"goal"]:
		hold = 2
		shake = 5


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
	var line := FootballMatch.LINE
	var top := FootballMatch.BAR_Y
	var floor_y := FootballMatch.FLOOR
	var sway := roundf(sin(pulse * 0.6) * pulse / 6.0) if seat == net_seat and not reduced_motion else 0.0
	draw_set_transform(Vector2(0 if seat == 0 else FootballMatch.WIDTH, 0), 0, Vector2(1 if seat == 0 else -1, 1))
	draw_rect(Rect2(0, top, line, floor_y - top), Color("35566ba0"))
	for row in range(8, int(floor_y - top), 8):
		draw_line(Vector2(0, top + row + sway), Vector2(line, top + row), CHALK)
	for col in [5, 13, 21]:
		draw_line(Vector2(col, top), Vector2(col + sway, floor_y), CHALK)
	draw_rect(Rect2(0, top - 3, line + 3, 6), INK)
	draw_rect(Rect2(0, top - 2, line + 2, 3), CHALK)
	draw_set_transform(Vector2.ZERO)


func _draw_ball() -> void:
	for seat in paths.size():
		if paths[seat] != null:
			_draw_aim(paths[seat], seat)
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
	var tint := Color("8ee1ff") if seat == 0 else Color("ffda82")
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
