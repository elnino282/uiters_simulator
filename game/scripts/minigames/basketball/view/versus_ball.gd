class_name VersusBall
extends Node2D
## The ball of the versus match on screen (G8): this node sits on the ball's spot on the court (for the Y-sort), the
## shadow is drawn there and the ball `z` pixels above it. From the court set's sheet when there is one, else an
## orange disc.

const INK := Color("222034")
const ORANGE := Color("c46c56")
const SHADOW := Color(0.133, 0.125, 0.204, 0.35)
const RADIUS := 6.0

var art: VersusArt
var z: float = 0.0
## Pixels the ball has travelled (it rolls one frame every few pixels).
var travelled: float = 0.0


func place(at: Vector3) -> void:
	var ground := Vector2(at.x, at.y).round()
	travelled += position.distance_to(ground)
	position = ground
	z = at.z
	queue_redraw()


func _draw() -> void:
	var shadow := art.court_texture("versus_shadow_v01.png") if art != null else null
	if shadow != null:
		draw_texture(shadow, -shadow.get_size() / 2.0)
	else:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, RADIUS, SHADOW)
		draw_set_transform(Vector2.ZERO)
	var centre := Vector2(0, -roundf(z))
	var sheet := art.court_texture("versus_ball_v01.png") if art != null else null
	if sheet != null:
		var frame := float(sheet.get_height())
		var count := maxi(int(sheet.get_width() / frame), 1)
		draw_texture_rect_region(sheet, Rect2(centre - Vector2(frame, frame) / 2.0, Vector2(frame, frame)),
				Rect2(posmod(int(travelled / 6.0), count) * frame, 0, frame, frame))
	else:
		draw_circle(centre, RADIUS, INK)
		draw_circle(centre, RADIUS - 1.0, ORANGE)
