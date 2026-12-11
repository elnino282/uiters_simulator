class_name KeyHints
extends PanelContainer
## The keys of the map and the menu in the bottom-right corner (G2c), with what each does always spelled out (owner,
## 2026-12-07). Each key and its word are also a button: a click does what the key does (the shell), and a tooltip
## names it. A red dot by [Esc] while invitations wait in the menu (PD-098). Until the player first walks in a session
## the row starts with how to move (ONB-01); the shell turns it off.

## [M] or [Esc] was clicked.
signal map_pressed
signal menu_pressed

const MAP_TOOLTIP := "Bản đồ (M)"
const MENU_TOOLTIP := "Menu (Esc)"
const MOVE_TEXT := "WASD / mũi tên: Di chuyển"


func _ready() -> void:
	($Row/MoveLabel as Label).text = MOVE_TEXT
	for entry: Array in [[[$Row/MapKey, $Row/MapLabel], MAP_TOOLTIP, map_pressed],
			[[$Row/MenuKey, $Row/MenuLabel], MENU_TOOLTIP, menu_pressed]]:
		var pressed: Signal = entry[2]
		for part: Control in entry[0]:
			part.mouse_filter = Control.MOUSE_FILTER_STOP
			part.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			part.tooltip_text = entry[1]
			part.gui_input.connect(func(event: InputEvent) -> void:
				var button := event as InputEventMouseButton
				if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
					part.accept_event()
					pressed.emit())


## M opens the map only where the level has one (not indoors).
func set_map_available(on: bool) -> void:
	for part: CanvasItem in [$Row/MapKey, $Row/MapLabel, $Row/Gap]:
		part.visible = on


## Invitations wait in the menu's Bạn bè tab.
func set_waiting(on: bool) -> void:
	($Row/MenuDot as CanvasItem).visible = on


## How to move, before the player has walked (ONB-01).
func set_move_hint(on: bool) -> void:
	for part: CanvasItem in [$Row/MoveLabel, $Row/MoveGap]:
		part.visible = on


func shows_move_hint() -> bool:
	return ($Row/MoveLabel as CanvasItem).visible
