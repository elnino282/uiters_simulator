class_name ChapterCompleteScreen
extends Control
## "Chương 1 hoàn thành" (CHAPTER_1 §2): photos, play time and a line about Chapter 2. One button ("Tiếp tục khám
## phá") or Esc closes it and the player keeps walking the campus. Only a view: open() is given the numbers.
## The button takes focus only after ARM_SECONDS, so the key press that finished the chapter cannot also close it.

signal closed

const PHOTOS_FORMAT := "Ảnh: %d/%d"
const TIME_FORMAT := "Thời gian: %s"
const ARM_SECONDS := 0.4

@onready var _photos: Label = %Photos
@onready var _time: Label = %Time
@onready var _continue: UiMenuButton = %Continue


func _ready() -> void:
	hide()
	_continue.pressed.connect(close)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


func open(photos: int, total: int, seconds: float) -> void:
	_photos.text = PHOTOS_FORMAT % [photos, total]
	_time.text = TIME_FORMAT % format_time(seconds)
	show()
	get_tree().create_timer(ARM_SECONDS).timeout.connect(_arm)


func close() -> void:
	hide()
	closed.emit()


## Minutes and seconds, "m:ss".
static func format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


func _arm() -> void:
	if visible:
		_continue.grab_focus()
