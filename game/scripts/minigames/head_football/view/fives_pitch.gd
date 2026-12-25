class_name FivesPitch
extends Node2D
## Static pitch markings stay cached when the athletes move.
const ORIGIN := Vector2(44, 58)
const CHALK := Color("eee5cf")
const DARK := Color("365b3d")
const INK := Color("222034")
const CAMPUS := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_campus.png")
const TREES := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_trees.png")


var runners: Array[FootballAthlete] = []


func _ready() -> void:
	var art := VersusArt.new()
	for i in FivesRules.NAMES.size():
		var athlete := FootballAthlete.new()
		var look := AvatarLook.new()
		look.set_id(&"hair_style", [&"side_part", &"short", &"curly", &"short", &"side_part"][i % 5])
		look.set_id(&"hair_colour", [&"hair_black", &"hair_dark_brown", &"hair_brown"][i % 3])
		look.set_id(&"skin", [&"skin_light", &"skin_medium", &"skin_tan"][i % 3])
		var shadow := Sprite2D.new()
		shadow.texture = art.part_texture("athlete_shadow")
		shadow.show_behind_parent = true
		athlete.add_child(shadow)
		add_child(athlete)
		athlete.setup(art, FivesRules.team(i), look)
		_jersey(athlete, i)
		runners.append(athlete)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), DARK)
	draw_texture(CAMPUS, Vector2(0, -86))
	draw_texture(TREES, Vector2(-230, -51))
	draw_rect(Rect2(0, 34, 640, 11), INK)
	draw_rect(Rect2(0, 44, 640, 2), CHALK)
	draw_rect(Rect2(0, 46, 640, 268), DARK)
	draw_rect(Rect2(0, 314, 640, 46), INK)
	draw_rect(Rect2(0, 314, 640, 2), CHALK)
	draw_set_transform(ORIGIN)
	var size := FivesRules.SIZE
	for i in 12:
		var turf := Color("527a49") if i % 2 == 0 else Color("71936b")
		draw_rect(Rect2(i * 46, 0, 46, size.y), turf)
	draw_rect(Rect2(Vector2.ZERO, size), CHALK, false, 2)
	draw_rect(Rect2(275, 0, 2, size.y), CHALK)
	draw_arc(FivesRules.MID, 39, 0, TAU, 80, CHALK, 2)
	draw_circle(FivesRules.MID, 3, CHALK)
	for side in 2:
		draw_set_transform(ORIGIN + Vector2(size.x * side, 0), 0, Vector2(1 - 2 * side, 1))
		_box()
		_goal()


func _box() -> void:
	draw_rect(Rect2(0, 41, 79, 162), CHALK, false, 2)
	draw_rect(Rect2(0, 72, 31, 100), CHALK, false, 2)
	draw_arc(Vector2(61, 122), 36, -PI / 3, PI / 3, 32, CHALK, 2)
	draw_circle(Vector2(61, 122), 2, CHALK)
	draw_arc(Vector2.ZERO, 11, 0, PI / 2, 12, CHALK, 2)
	draw_arc(Vector2(0, 244), 11, -PI / 2, 0, 12, CHALK, 2)


func _goal() -> void:
	var y := FivesRules.MID.y - FivesRules.MOUTH
	var height := 2 * FivesRules.MOUTH
	var goal := Rect2(-26, y, 26, height)
	draw_rect(goal.grow(2), INK)
	draw_rect(goal, DARK)
	for x in range(-24, 0, 4):
		draw_rect(Rect2(x, y, 1, height), Color("9b9c91"))
	for row in range(0, int(height), 4):
		draw_rect(Rect2(-26, y + row, 26, 1), Color("c7c7b3"))
	draw_rect(goal, CHALK, false, 2)
	draw_rect(Rect2(-2, y - 2, 4, 5), Color.WHITE)
	draw_rect(Rect2(-2, y + height - 2, 4, 5), Color.WHITE)


func _jersey(athlete: FootballAthlete, index: int) -> void:
	var ramp := PackedColorArray([Color("914b4b"), Color("c46c56"), Color("ec8a6e"), CHALK])
	if index == 0:
		ramp = PackedColorArray([Color("987051"), Color("e5ac69"), Color("dfbf8a"), CHALK])
	elif index == 5:
		ramp = PackedColorArray([CHALK, Color("0f2c96"), Color("0954d3"), Color("7fa0e6")])
	elif index > 5:
		ramp = PackedColorArray([Color("35566b"), Color("9b9c91"), CHALK, Color.WHITE])
	for layer: Sprite2D in [athlete.sheets[1], athlete.move_sheets[1]]:
		(layer.material as ShaderMaterial).set_shader_parameter(&"skin_to", ramp)


## Return the ball centre for the HUD after placing the athletes.
func present(client: FivesClient) -> Vector2:
	var game := client.game
	for i in runners.size():
		var player := runners[i]
		var point := ORIGIN + client.feet[i]
		var team := FivesRules.team(i)
		if game.countdown > 0 and game.last_kicker < 0:
			player.snap()
		player.show_runner(point, 1 - 2 * team, game.owner == i,
				game.release_ticks if game.last_kicker == i else 0,
				game.last_goal == team and game.countdown > 100, FivesRules.keeper(i))
	if game.keeper_holding():
		var keeper := runners[game.owner]
		var hand := keeper.art.anchor(keeper.stance, &"hand", keeper.frame)
		return (keeper.transform * hand).round()
	var center := ORIGIN + client.ball.round() - Vector2(0, 4)
	if game.release_ticks > 0 and FivesRules.keeper(game.last_kicker):
		# Follow the interpolated ball on remote clients too.
		var distance := client.feet[game.last_kicker].distance_to(client.ball)
		var flight := clampf(inverse_lerp(FivesRules.THROW_START, FivesRules.THROW_LANDING, distance), 0.0, 1.0)
		center.y -= roundf(12.0 * (1.0 - flight * flight))
	return center
