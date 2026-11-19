class_name FootballAthlete
extends Node2D
## One athlete on the pitch. Standing, running and jumping use the shared basketball athlete sheets (VersusArt); the
## football moves (FootballPlayer.move) and running with the ball use the football sheets of the same rig
## (FootballArt). Kicks follow the swing: wind-up until the boot can strike, contact while it can, then follow-through
## and recovery. An overhead kick also turns the whole athlete back about the hips. Headers and traps play through.

## Ticks per frame of a header or trap.
const TOUCH_FRAME_TICKS := 4
## How far back an overhead kick turns the athlete, per frame of the move (degrees).
const BICYCLE_TURN := [30.0, 75.0, 60.0, 20.0]
const HIP := Vector2(0, -26)

var art: VersusArt
var moves_art: FootballArt
var sheets: Array[Sprite2D] = []
var move_sheets: Array[Sprite2D] = []
var stance: StringName
var frame: int
var card: bool
var head_offset: Vector2
var right_jersey: Array[Texture2D] = []
var left_jersey: Array[Texture2D] = []


func setup(assets: VersusArt, seat: int, look: AvatarLook) -> void:
	art = assets
	moves_art = FootballArt.new()
	scale.x = 1 if seat == 0 else -1
	for set_art: VersusArt in [art, moves_art]:
		var textures := set_art.athlete_layers(seat, look.get_id(&"hair_style"), false)
		right_jersey.append(textures[1])
		left_jersey.append(set_art.athlete_layers(seat, look.get_id(&"hair_style"), true)[1])
		var layers: Array[Sprite2D] = sheets if set_art == art else move_sheets
		for i in textures.size():
			var layer := Sprite2D.new()
			layer.texture = textures[i]
			layer.region_enabled = true
			layer.centered = false
			layer.show_behind_parent = true
			layer.position = -set_art.origin()
			layer.material = VersusArt.swap_material(look)
			if i == 1:
				var from := PackedColorArray([Color("914b4b"), Color("c46c56"), Color("ec8a6e"), Color("eee5cf")])
				var to := PackedColorArray([Color("0f2c96"), Color("0954d3"), Color("7fa0e6"), Color("eee5cf")])
				if seat == 1:
					from = PackedColorArray([Color("eee5cf"), Color("365b3d"), Color("527a49"), Color("71936b")])
					to = PackedColorArray([Color("35566b"), Color("558999"), Color("eee5cf"), Color.WHITE])
				layer.material.set_shader_parameter(&"skin_from", from)
				layer.material.set_shader_parameter(&"skin_to", to)
			layers.append(layer)
			add_child(layer)


func present(p: FootballPlayer, ticks: int, reaction: StringName, ball: Vector2) -> void:
	scale.x = p.facing
	stance = reaction
	frame = 0
	if stance.is_empty():
		stance = _move_stance(p, ball, ticks)
	if stance.is_empty():
		if p.feet.y < FootballMatch.FLOOR:
			stance = &"jump"
		elif absf(p.velocity.x) > 5:
			stance = &"run"
		else:
			stance = &"idle"
		frame = (ticks / 7) % int(art.anim(stance).get("count", 1))
	var football := moves_art.has_anim(stance)
	var shown: VersusArt = moves_art if football else art
	var region := shown.frame_region(stance, frame)
	for k in sheets.size():
		sheets[k].visible = not football
		move_sheets[k].visible = football
	var layers := move_sheets if football else sheets
	for sprite in layers:
		sprite.region_rect = region
	layers[1].texture = (right_jersey if p.facing > 0 else left_jersey)[1 if football else 0]
	head_offset = shown.anchor(stance, &"head", frame)
	# An overhead kick turns the athlete back about the hips (counter-clockwise when facing right).
	var turn := 0.0
	if stance == &"bicycle":
		turn = -deg_to_rad(BICYCLE_TURN[clampi(frame, 0, BICYCLE_TURN.size() - 1)]) * p.facing
	rotation = turn
	position = (p.feet + HIP - HIP.rotated(turn)).round()
	card = reaction == &"celebrate"
	queue_redraw()


## The football stance and frame for what the player is doing, or empty for the shared poses.
func _move_stance(p: FootballPlayer, ball: Vector2, ticks: int) -> StringName:
	if p.move in FootballPlayer.KICKS and p.swing > 0:
		# Wind-up until the boot can strike, contact while it can, then follow-through and recovery.
		if p.move_age == 0 or p.swing > 8:
			frame = 0
		elif p.swing >= 5 and not p.hit:
			frame = 1
		elif p.swing >= 3:
			frame = 2
		else:
			frame = 3
		return p.move
	if p.move in [&"header", &"trap_chest", &"trap_thigh"]:
		frame = mini(p.move_age / TOUCH_FRAME_TICKS, int(moves_art.anim(p.move).get("count", 1)) - 1)
		return p.move
	var ahead := (ball.x - p.feet.x) * signf(p.velocity.x)
	if (p.feet.y >= FootballMatch.FLOOR and absf(p.velocity.x) > 5 and ball.y >= FootballMatch.FLOOR - FootballMatch.BALL - 2
			and ahead > 0 and ahead < FootballMatch.BODY + FootballMatch.BALL + 30):
		frame = (ticks / 5) % int(moves_art.anim(&"run_ball").get("count", 1))
		return &"run_ball"
	return &""


func _draw() -> void:
	if card:
		draw_rect(Rect2(head_offset + Vector2(14, -19), Vector2(12, 9)), Color("222034"))
		draw_rect(Rect2(head_offset + Vector2(15, -18), Vector2(10, 7)), Color("eee5cf"))
		draw_rect(Rect2(head_offset + Vector2(16, -17), Vector2(3, 4)), Color("0954d3"))
