class_name Toast
extends PanelContainer
## Short notices in the top-right corner (the quest card owns the top-left): "Nhận: Thẻ sinh viên", the map becoming
## available, why the map does not open yet. Messages queue and each shows `seconds`; the timer stops while the
## tree is paused. No alpha (UI_STYLE §1): a notice simply appears and disappears.

const ITEM_FORMAT := "Nhận: %s"
const MAP_UNLOCKED := "Đã có bản đồ: nhấn M"
const MAP_LOCKED := "Nhận bản đồ ở bàn phát thẻ"
const PHOTO_SAVED := "Album: %s"
const PHOTO_AGAIN := "Đã có trong Album"
const SAVE_UNREADABLE := "Không đọc được bản lưu"
const SAVE_NOT_PERSISTENT := "Không lưu được lâu dài"
## One row of 25 px VT323 inside the frame (10 px per character).
const MAX_CHARS := 28

@export var seconds: float = 2.5

var _queue: PackedStringArray = PackedStringArray()
var _left: float = 0.0

@onready var _label: Label = %Message


func _ready() -> void:
	hide()


## Queues `text`; it shows at once when nothing else is showing.
func show_message(text: String) -> void:
	_queue.append(text)
	if not visible:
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
	_left = seconds
	# Anchored top-right and growing to the left: collapse to the content width for each message.
	offset_left = offset_right
	offset_bottom = offset_top
	show()
