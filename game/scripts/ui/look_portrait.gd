class_name LookPortrait
extends Control
## A look's campus paperdoll as a small photo: head and shoulders, `zoom` times its size, clipped to this control and
## placed like the student card's portrait (StudentCard.place_portrait), on a tan ground in a 1 px brown frame (the
## avatar slots' colours). The shootout and piano results and the piano's player row show the player this way
## (character sync S7b/S8). Presentation only.

const PAPERDOLL := preload("res://scenes/characters/paperdoll.tscn")
const GROUND := Color("dfbf8a")
const EDGE := Color("674c3b")

## The paperdoll's scale.
@export var zoom: float = 2.0
## Draws the ground and the frame.
@export var framed: bool = true

var _doll: Paperdoll = PAPERDOLL.instantiate() as Paperdoll


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doll.name = "Paperdoll"
	add_child(_doll)


func _ready() -> void:
	_doll.set_process(false)
	_doll.scale = Vector2.ONE * zoom
	if framed:
		var frame := Control.new()
		frame.name = "Frame"
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.draw.connect(func() -> void: frame.draw_rect(Rect2(Vector2(0.5, 0.5), frame.size - Vector2.ONE), EDGE, false, 1.0))
		add_child(frame)
	resized.connect(_place)
	_place()


func show_look(look: AvatarLook) -> void:
	_doll.apply(look)


func paperdoll() -> Paperdoll:
	return _doll


func _draw() -> void:
	if framed:
		draw_rect(Rect2(Vector2.ZERO, size), GROUND)


func _place() -> void:
	StudentCard.place_portrait(_doll, size, zoom)
