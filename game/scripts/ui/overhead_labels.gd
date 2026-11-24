class_name OverheadLabels
extends Node2D
## The name tag, the title over it and the chat bubble above a character's head (G2c, Figma 57:76 "Tên", "Bong bóng chat"). Place it at the
## top of the sprite: the tag sits GAP px above that point, centred, and the bubble GAP px above the tag (or above the
## head when there is no tag). A bubble shows at most BUBBLE_MAX_LINES lines and hides after `bubble_seconds`.
## Presentation only; it draws above the world (z_index) and takes no input.

const GAP := 2.0
const BUBBLE_MAX_WIDTH := 160.0
const BUBBLE_MAX_LINES := 2

@export var bubble_seconds: float = 4.0

var _bubble_left: float = 0.0

@onready var _tag: Label = $Tag
@onready var _title: Label = $Title
@onready var _bubble: Label = $Bubble


func _ready() -> void:
	_tag.visible = not _tag.text.is_empty()
	_bubble.hide()
	set_process(false)
	_layout()


func set_display_name(text: String) -> void:
	_tag.text = text
	_tag.visible = not text.is_empty()
	_layout()


## A title over the name (the daily challenges, PD-069); "" hides it. It shows only with a name.
func set_title(text: String) -> void:
	_title.text = text
	_layout()


func title() -> String:
	return _title.text


func display_name() -> String:
	return _tag.text if _tag.visible else ""


## Shows `text` in the bubble; a new message replaces the old one and restarts the timer.
func say(text: String) -> void:
	_bubble.text = text
	_bubble.show()
	_bubble_left = bubble_seconds
	set_process(true)
	_layout()


## The text in the bubble while it shows, else "".
func bubble_text() -> String:
	return _bubble.text if _bubble.visible else ""


func _process(delta: float) -> void:
	_bubble_left -= delta
	if _bubble_left <= 0.0:
		_bubble.hide()
		set_process(false)


func _layout() -> void:
	if not is_node_ready():
		return
	var top := -GAP
	if _tag.visible:
		_tag.reset_size()
		_tag.size.x = _even(_tag.size.x)
		_tag.position = Vector2(-_tag.size.x / 2.0, top - _tag.size.y)
		top = _tag.position.y - GAP
	_title.visible = _tag.visible and not _title.text.is_empty()
	if _title.visible:
		_title.reset_size()
		_title.size.x = _even(_title.size.x)
		# No gap: the title sits on the name like a ribbon.
		_title.position = Vector2(-_title.size.x / 2.0, _tag.position.y - _title.size.y)
		top = _title.position.y - GAP
	if _bubble.visible:
		var style := _bubble.get_theme_stylebox(&"normal")
		var font_size := _bubble.get_theme_font_size(&"font_size")
		var natural := _bubble.get_theme_font(&"font").get_string_size(_bubble.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x \
				+ style.get_minimum_size().x
		_bubble.autowrap_mode = TextServer.AUTOWRAP_OFF if natural <= BUBBLE_MAX_WIDTH else TextServer.AUTOWRAP_WORD_SMART
		_bubble.custom_minimum_size.x = minf(_even(natural), BUBBLE_MAX_WIDTH)
		_bubble.size = Vector2(_bubble.custom_minimum_size.x, 0)
		_bubble.reset_size()
		_bubble.position = Vector2(-_bubble.size.x / 2.0, top - _bubble.size.y)


## Centred widths stay even so the labels sit on whole pixels.
static func _even(width: float) -> float:
	return ceilf(width / 2.0) * 2.0
