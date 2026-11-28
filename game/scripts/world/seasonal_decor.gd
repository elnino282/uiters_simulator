class_name SeasonalDecor
extends Node2D
## Decorations of one seasonal event in a hand-owned level (G12e, PD-077): the children (props, display only, no
## collision) show while the server says `event_id` runs. The level lists its decor in LevelFacade.decorations; the
## shell calls show_event() with the event of the daily state.

@export var event_id: StringName


func _ready() -> void:
	visible = false


## Shows the decor when `active` is this node's event; hides it otherwise.
func show_event(active: StringName) -> void:
	visible = not event_id.is_empty() and active == event_id
