class_name UiTabBar
extends TabBar
## TabBar with the ▸ focus cursor of UI_STYLE §7, drawn in the selected tab's left padding.
## The engine already changes tabs with ui_left / ui_right while focused.

const CURSOR_INSET := 2.0


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	tab_changed.connect(queue_redraw.unbind(1))


func _draw() -> void:
	if not has_focus() or current_tab < 0:
		return
	var tab := get_tab_rect(current_tab)
	var y := floorf((tab.size.y - UiMarks.CURSOR_SIZE.y) / 2.0)
	UiMarks.draw_cursor(self, tab.position + Vector2(CURSOR_INSET, y))
