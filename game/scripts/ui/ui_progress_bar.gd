class_name UiProgressBar
extends Control
## Progress bar of UI_STYLE §8: 1 px frame, track, fill, and a darker bottom pixel row on the fill.

const BORDER := Color("674c3b")
const TRACK := Color("dfbf8a")
const FILL := Color("a4bb72")
const FILL_EDGE := Color("527a49")

@export_range(0, 100) var percent: int = 0:
	set(value):
		percent = clampi(value, 0, 100)
		queue_redraw()


## Width of the filled part in whole pixels, inside the frame.
func fill_width() -> int:
	return roundi((size.x - 2.0) * percent / 100.0)


func _draw() -> void:
	var inner := Rect2(Vector2.ONE, size - Vector2(2, 2))
	draw_rect(Rect2(Vector2.ZERO, size), BORDER)
	draw_rect(inner, TRACK)
	var fill := Rect2(inner.position, Vector2(fill_width(), inner.size.y))
	draw_rect(fill, FILL)
	draw_rect(Rect2(fill.position.x, fill.end.y - 1.0, fill.size.x, 1.0), FILL_EDGE)
