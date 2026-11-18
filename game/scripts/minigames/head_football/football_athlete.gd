class_name FootballAthlete
extends Node2D
## Existing layered sports sheets; their origins and head anchors are shared across poses.

var art: VersusArt
var sheets: Array[Sprite2D] = []
var stance: StringName
var foot_extension: int
var leg_angle: float
var card: bool
var head_offset: Vector2
var right_jersey: Texture2D
var left_jersey: Texture2D


func setup(assets: VersusArt, seat: int, look: AvatarLook) -> void:
	art = assets
	scale.x = 1 if seat == 0 else -1
	var textures := art.athlete_layers(seat, look.get_id(&"hair_style"), false)
	right_jersey = textures[1]
	left_jersey = art.athlete_layers(seat, look.get_id(&"hair_style"), true)[1]
	for i in textures.size():
		var layer := Sprite2D.new()
		layer.texture = textures[i]
		layer.region_enabled = true
		layer.centered = false
		layer.show_behind_parent = true
		layer.position = -art.origin()
		layer.material = VersusArt.swap_material(look)
		if i == 1:
			var from := PackedColorArray([Color("914b4b"), Color("c46c56"), Color("ec8a6e"), Color("eee5cf")])
			var to := PackedColorArray([Color("0f2c96"), Color("0954d3"), Color("7fa0e6"), Color("eee5cf")])
			if seat == 1:
				from = PackedColorArray([Color("eee5cf"), Color("365b3d"), Color("527a49"), Color("71936b")])
				to = PackedColorArray([Color("35566b"), Color("558999"), Color("eee5cf"), Color.WHITE])
			layer.material.set_shader_parameter(&"skin_from", from)
			layer.material.set_shader_parameter(&"skin_to", to)
		sheets.append(layer)
		add_child(layer)


func present(p: FootballPlayer, ticks: int, reaction: StringName, ball: Vector2) -> void:
	position = p.feet.round()
	scale.x = p.facing
	sheets[1].texture = right_jersey if p.facing > 0 else left_jersey
	stance = reaction
	if stance.is_empty():
		if p.charged and p.swing > 8:
			stance = &"super"
		elif p.swing > 0:
			stance = &"steal"
		elif p.feet.y < FootballMatch.FLOOR:
			stance = &"jump"
		elif absf(p.velocity.x) > 5:
			stance = &"run"
		else:
			stance = &"idle"
	var count := int(art.anim(stance).get("count", 1))
	var frame := (ticks / 7) % count
	if p.swing > 0 and stance == &"steal":
		frame = clampi((11 - p.swing) / 3, 0, count - 1)
	var region := art.frame_region(stance, frame)
	for sprite in sheets:
		sprite.region_rect = region
	head_offset = art.anchor(stance, &"head", frame)
	foot_extension = 26 if p.swing >= 5 and p.swing <= 8 else 0
	# The swinging leg points from the hip toward the ball, so a volley reads as a raised boot.
	var reach := ball - p.hip()
	leg_angle = clampf(atan2(-reach.y, maxf(absf(reach.x), 1.0)), deg_to_rad(-35), deg_to_rad(70))
	card = reaction == &"celebrate"
	queue_redraw()


func _draw() -> void:
	if foot_extension > 0:
		draw_set_transform(Vector2(2, -24), -leg_angle)
		draw_rect(Rect2(0, -2, foot_extension, 5), Color("222034"))
		draw_rect(Rect2(foot_extension - 11, -3, 11, 3), Color("eee5cf"))
		draw_set_transform(Vector2.ZERO)
	if card:
		draw_rect(Rect2(head_offset + Vector2(14, -19), Vector2(12, 9)), Color("222034"))
		draw_rect(Rect2(head_offset + Vector2(15, -18), Vector2(10, 7)), Color("eee5cf"))
		draw_rect(Rect2(head_offset + Vector2(16, -17), Vector2(3, 4)), Color("0954d3"))
