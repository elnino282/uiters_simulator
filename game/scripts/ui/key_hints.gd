class_name KeyHints
extends PanelContainer
## The keys of the map and the menu in the bottom-right corner (G2c). The key caps are always there; what each key
## does is spelled out only for the first LABEL_SECONDS the hints are on screen, then the words fold away (owner,
## 2026-11-28: the HUD leaves the screen to the campus). Each key is also a button: a click on [M] or [Esc] does what
## the key does (the shell), a tooltip names it, and pointing at the hints spells the words out again.
## A red dot by [Esc] while invitations wait in the menu (PD-098).

## The [M] or the [Esc] cap was clicked.
signal map_pressed
signal menu_pressed

const LABEL_SECONDS := 10.0
const MAP_TOOLTIP := "Bản đồ (M)"
const MENU_TOOLTIP := "Menu (Esc)"

var _left: float = LABEL_SECONDS
## The pointer is over the hints.
var _hovered: bool = false
var _map_available: bool = true

@onready var _labels: Array[Label] = [$Row/MapLabel, $Row/MenuLabel]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_entered.connect(func() -> void:
		_hovered = true
		_refresh_labels())
	mouse_exited.connect(func() -> void:
		_hovered = false
		_refresh_labels())
	for pair: Array in [[$Row/MapKey, MAP_TOOLTIP, map_pressed], [$Row/MenuKey, MENU_TOOLTIP, menu_pressed]]:
		var cap := pair[0] as Control
		cap.mouse_filter = Control.MOUSE_FILTER_PASS
		cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cap.tooltip_text = pair[1]
		var pressed: Signal = pair[2]
		cap.gui_input.connect(func(event: InputEvent) -> void:
			var button := event as InputEventMouseButton
			if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
				cap.accept_event()
				pressed.emit())


func labels_shown() -> bool:
	return _left > 0.0 or _hovered


## M opens the map only where the level has one (not indoors).
func set_map_available(on: bool) -> void:
	_map_available = on
	($Row/MapKey as CanvasItem).visible = on
	_refresh_labels()


## Invitations wait in the menu's Bạn bè tab.
func set_waiting(on: bool) -> void:
	($Row/MenuDot as CanvasItem).visible = on


func _refresh_labels() -> void:
	_labels[0].visible = _map_available and labels_shown()
	_labels[1].visible = labels_shown()


func _process(delta: float) -> void:
	if _left <= 0.0 or not is_visible_in_tree():
		return
	_left -= delta
	if _left <= 0.0:
		_refresh_labels()
