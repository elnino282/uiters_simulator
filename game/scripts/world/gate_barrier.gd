class_name GateBarrier
extends StaticBody2D
## A gate barrier on the world layer: closed it blocks bodies and shows the closed leaves, open it
## lets them pass and shows the leaves folded against the pillars. Opening frees the way at once; the leaves slide
## aside on whole pixels, quickly, or as slowly as slide() is asked to (PX-44).

signal opened
signal closed

const WORLD_LAYER: int = 2
## How long the leaves slide on an ordinary pass.
const QUICK_SECONDS := 0.25
## How far each leaf slides, in pixels: what still shows of it is then as wide as its folded stack.
const TRAVEL := 72

@export var starts_open: bool = false

var _open: bool = false
var _tween: Tween
@onready var _shape: CollisionShape2D = $Shape
@onready var _closed_art: Node2D = $ClosedArt
@onready var _open_art: Node2D = $OpenArt
@onready var _leaf_left: Sprite2D = $ClosedArt/LeafLeft
@onready var _leaf_right: Sprite2D = $ClosedArt/LeafRight


func _ready() -> void:
	collision_layer = WORLD_LAYER
	collision_mask = 0
	_apply(starts_open)


func is_open() -> bool:
	return _open


func open() -> void:
	if not _open:
		_apply(true)
		slide(QUICK_SECONDS)
		opened.emit()


func close() -> void:
	if _open:
		_apply(false)
		closed.emit()


## Slides the leaves of the open gate aside from closed, over `seconds`. The way stays free meanwhile.
func slide(seconds: float) -> void:
	if not _open:
		return
	_stop_sliding()
	_show_leaves(0)
	_tween = create_tween()
	_tween.tween_method(_show_leaves, 0, TRAVEL, seconds)


func _apply(value: bool) -> void:
	_open = value
	_shape.set_deferred(&"disabled", value)
	_stop_sliding()
	_show_leaves(TRAVEL if value else 0)


func _stop_sliding() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


## Draws the leaves `shift` pixels towards their pillars, cut off where the pillar stands; at TRAVEL the folded stacks
## take over.
func _show_leaves(shift: int) -> void:
	_closed_art.visible = shift < TRAVEL
	_open_art.visible = shift >= TRAVEL
	var leaf := _leaf_left.texture.get_size()
	_leaf_left.region_rect = Rect2(shift, 0, leaf.x - shift, leaf.y)
	_leaf_right.region_rect = Rect2(0, 0, leaf.x - shift, leaf.y)
	_leaf_right.position.x = shift
