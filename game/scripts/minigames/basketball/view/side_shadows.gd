class_name SideShadows
extends Node2D
## The floor shadows of the side-view versus match (G8R, art v02): one under each athlete's feet and one under the
## ball, all on the floor row, drawn after the hoops' back halves and before the athletes so no shadow covers a
## player. A shadow shrinks and fades as its athlete rises (VersusFeel).

var art: VersusArt
var feel: VersusFeel
## Per athlete: (x, height of the feet); the ball: (x, height of its centre above the floor), or no ball.
var _athletes: PackedVector2Array = PackedVector2Array()
var _ball := Vector2.ZERO
var _has_ball: bool = false


func setup(versus_art: VersusArt, versus_feel: VersusFeel) -> void:
	art = versus_art
	feel = versus_feel


func place(athletes: PackedVector2Array, ball: Vector2, show_ball: bool) -> void:
	_athletes = athletes
	_ball = ball
	_has_ball = show_ball
	queue_redraw()


## The scale (and alpha) of an athlete's shadow with its feet `height` above the floor.
func shadow_scale(height: float) -> float:
	var t := clampf(height / feel.shadow_fade_height, 0.0, 1.0)
	return lerpf(1.0, feel.shadow_min_scale, t)


func _draw() -> void:
	if art == null:
		return
	var floor_y := art.floor_y()
	var sheet := art.part_texture("athlete_shadow")
	var anchor := VersusArt.vector(art.part("athlete_shadow").get("anchor", [18, 4]))
	if sheet != null:
		for athlete in _athletes:
			var scale := shadow_scale(athlete.y)
			var alpha := lerpf(1.0, feel.shadow_min_alpha, clampf(athlete.y / feel.shadow_fade_height, 0.0, 1.0))
			var size := (sheet.get_size() * Vector2(scale, 1.0)).round()
			var at := Vector2(roundf(athlete.x - size.x / 2.0), floor_y - anchor.y)
			draw_texture_rect(sheet, Rect2(at, size), false, Color(1, 1, 1, alpha))
	var ball := art.part_texture("ball_shadow")
	if ball != null and _has_ball:
		var ball_anchor := VersusArt.vector(art.part("ball_shadow").get("anchor", [7, 2]))
		draw_texture(ball, Vector2(roundf(_ball.x), floor_y) - ball_anchor)
