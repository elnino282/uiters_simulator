class_name KeyHints
extends PanelContainer
## The keys of the map and the menu in the bottom-right corner (G2c). The key caps are always there; what each key
## does is spelled out only for the first LABEL_SECONDS the hints are on screen, then the words fold away (owner,
## 2026-11-28: the HUD leaves the screen to the campus).

const LABEL_SECONDS := 10.0

var _left: float = LABEL_SECONDS
var _map_available: bool = true

@onready var _labels: Array[Label] = [$Row/MapLabel, $Row/MenuLabel]


func labels_shown() -> bool:
	return _left > 0.0


## M opens the map only where the level has one (not indoors).
func set_map_available(on: bool) -> void:
	_map_available = on
	($Row/MapKey as CanvasItem).visible = on
	_refresh_labels()


func _refresh_labels() -> void:
	_labels[0].visible = _map_available and labels_shown()
	_labels[1].visible = labels_shown()


func _process(delta: float) -> void:
	if _left <= 0.0 or not is_visible_in_tree():
		return
	_left -= delta
	if _left <= 0.0:
		_refresh_labels()
