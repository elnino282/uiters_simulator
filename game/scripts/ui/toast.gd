class_name Toast
extends PanelContainer
## Short notices in the top-right corner (the quest card owns the top-left): "Nhận: Thẻ sinh viên", the map becoming
## available, why the map does not open yet. Messages queue and each shows `seconds`; the timer stops while the
## tree is paused. No alpha (UI_STYLE §1): a notice simply appears and disappears. The same notice again while it shows
## (or as the last one waiting) only keeps it longer; a notice wider than MAX_TEXT_WIDTH wraps onto more rows.
## While held (a dialogue is open, ONB-03) notices wait, the one on screen with them, and show after it closes.

const ITEM_FORMAT := "Nhận: %s"
const MAP_UNLOCKED := "Đã có bản đồ: nhấn M"
const MAP_UNLOCKED_TOUCH := "Đã có bản đồ: chạm nút Bản đồ"
const MAP_LOCKED := "Qua cổng để có bản đồ"
## The Bản đồ tab inside a building (it has no campus map).
const MAP_INDOORS := "Ra ngoài sân trường để xem bản đồ"
const PLAY_SPOTS := "Bản đồ (M) có các điểm chơi"
const PLAY_SPOTS_TOUCH := "Bản đồ có các điểm chơi"
const PHOTO_SAVED := "Album: %s"
const PHOTO_AGAIN := "Đã có trong Album"
## A notice row is at most this wide (measured in the theme font; the toast keeps to the right half); longer ones wrap.
const MAX_TEXT_WIDTH := 280.0

## Space between the toast and the panel above it (UI_STYLE §4).
const GAP := 4.0

## A notice just appeared (the shell's UiAudio rings a bell).
signal message_shown

@export var seconds: float = 2.5
## A panel in the same corner (the shell's clock, G10). While it shows, the toast sits under it, not behind it.
@export var below: Control

var _queue: PackedStringArray = PackedStringArray()
var _left: float = 0.0
## The authored top edge, used while `below` is hidden.
var _top: float = 0.0
var _base_top: float = 0.0
var _held: bool = false

@onready var _label: Label = %Message


func _ready() -> void:
	hide()
	_base_top = offset_top
	_top = _base_top
	if below != null:
		below.visibility_changed.connect(_place)
		below.resized.connect(_place)


## Shifts the top-right anchor away from display cutouts without drifting across resizes.
func apply_safe_area(insets: Dictionary) -> void:
	_top = _base_top + float(insets.get("top", 0.0))
	MobilePlatform.apply_anchored_safe_area(self, insets, -1, 0)
	_place()


## Queues `text`; it shows at once when nothing else is showing.
func show_message(text: String) -> void:
	if text == current():
		_left = seconds
		return
	if not _queue.is_empty() and _queue[-1] == text:
		return
	_queue.append(text)
	if not visible and not _held:
		_next()


## Holds the notices while a dialogue is open: the one showing goes back to the front of the queue; all of them
## show, one after another and each for its full time, once released.
func hold(on: bool) -> void:
	if on == _held:
		return
	_held = on
	if on and visible:
		_queue.insert(0, _label.text)
		hide()
		_label.text = ""
	elif not on and not visible:
		_next()


## The notice on screen, or "" when hidden.
func current() -> String:
	return _label.text if visible else ""


func pending() -> int:
	return _queue.size()


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	if _left <= 0.0:
		_next()


func _next() -> void:
	if _queue.is_empty():
		hide()
		_label.text = ""
		return
	_label.text = _queue[0]
	_queue.remove_at(0)
	var font := _label.get_theme_font(&"font")
	var wide := font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _label.get_theme_font_size(&"font_size")).x > MAX_TEXT_WIDTH
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
	_label.custom_minimum_size.x = MAX_TEXT_WIDTH if wide else 0.0
	_left = seconds
	# Anchored top-right and growing to the left: collapse to the content width for each message.
	offset_left = offset_right
	offset_bottom = offset_top
	_place()
	show()
	message_shown.emit()


## Moves the toast under `below` while that panel shows, and back to its own top edge when it hides.
func _place() -> void:
	var top := _top
	if below != null and below.is_visible_in_tree():
		top = below.position.y + below.size.y + GAP
	offset_bottom += top - offset_top
	offset_top = top
