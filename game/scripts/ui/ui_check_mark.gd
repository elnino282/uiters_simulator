class_name UiCheckMark
extends Control
## The ✓ of a finished entry (UI_STYLE §6). Keeps its slot when unchecked, so labels stay aligned.

@export var checked: bool = false:
	set(value):
		checked = value
		queue_redraw()


func _draw() -> void:
	if checked:
		UiMarks.draw_check(self, ((size - UiMarks.CHECK_SIZE) / 2.0).floor())
