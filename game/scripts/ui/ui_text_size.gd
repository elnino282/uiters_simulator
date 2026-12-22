class_name UiTextSize
extends RefCounted
## Cài đặt › Cỡ chữ (PX-13): with Lớn, the quest card, the dialogue box and the result cards take their body text from
## ui_theme_large.tres (12 px instead of 10), everything else about them from the project's theme.

const LARGE: Theme = preload("res://assets/ui/ui_theme_large.tres")

## The player's choice, read by SettingsPage.apply_saved() at the start and kept by it on every change.
static var large: bool = false


## Gives `control` and what is in it the size chosen now.
static func fit(control: Control) -> void:
	control.theme = LARGE if large else null


## fit() for a card whose content varies: when `card` grows taller than `room`, `table` goes back to the usual size, and
## when that is not enough, everything does.
static func fit_card(control: Control, card: Control, room: float, table: Control = null) -> void:
	fit(control)
	if large:
		card.minimum_size_changed.connect(func() -> void: _shrink(control, card, room, table))


static func _shrink(control: Control, card: Control, room: float, table: Control) -> void:
	if control.theme == null or card.get_combined_minimum_size().y <= room:
		return
	if table != null and table.theme == null:
		table.theme = ThemeDB.get_project_theme()
	else:
		control.theme = null
