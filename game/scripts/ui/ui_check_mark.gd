class_name UiCheckMark
extends Control
## The ✓ of a finished entry (UI_STYLE §6). Keeps its slot when unchecked, so labels stay aligned; `boxed` then shows
## an empty box, for a list of things still to do.

const BOX := Vector2(10, 10)
const BOX_COLOUR := Color("987051")

@export var checked: bool = false:
	set(value):
		checked = value
		queue_redraw()

@export var boxed: bool = false:
	set(value):
		boxed = value
		queue_redraw()


func _draw() -> void:
	if checked:
		UiMarks.draw_check(self, ((size - UiMarks.CHECK_SIZE) / 2.0).floor())
	elif boxed:
		UiMarks.draw_frame(self, Rect2(((size - BOX) / 2.0).floor(), BOX), BOX_COLOUR)
