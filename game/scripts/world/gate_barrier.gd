class_name GateBarrier
extends StaticBody2D
## A gate barrier on the world layer: closed it blocks bodies and shows the closed leaves, open it
## lets them pass and shows the leaves folded against the pillars.

signal opened
signal closed

const WORLD_LAYER: int = 2

@export var starts_open: bool = false

var _open: bool = false
@onready var _shape: CollisionShape2D = $Shape
@onready var _closed_art: Node2D = $ClosedArt
@onready var _open_art: Node2D = $OpenArt


func _ready() -> void:
	collision_layer = WORLD_LAYER
	collision_mask = 0
	_apply(starts_open)


func is_open() -> bool:
	return _open


func open() -> void:
	if not _open:
		_apply(true)
		opened.emit()


func close() -> void:
	if _open:
		_apply(false)
		closed.emit()


func _apply(value: bool) -> void:
	_open = value
	_shape.set_deferred(&"disabled", value)
	_closed_art.visible = not value
	_open_art.visible = value
