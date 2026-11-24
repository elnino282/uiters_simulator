class_name RoomPanel
extends Control
## Top-left HUD panel for the joined room (Figma 57:76, G2b): "Phòng K7F2Q" with the member count and "Sao chép mã",
## or "Phòng UIT chung" without a code to copy. Hidden while not in a room.

signal code_copied(code: String)

const TITLE_FORMAT := "Phòng %s"
const PUBLIC_TITLE := "Phòng UIT chung"
const COUNT_FORMAT := "%d/%d người"
const COPIED_TEXT := "Đã chép mã phòng"
const OFFLINE_TITLE := "Ngoại tuyến"
const OFFLINE_NOTE := "Không lưu tiến độ"

var room_code: String = ""

@onready var _title: Label = %RoomTitle
@onready var _count: Label = %RoomCount
@onready var _copy: Button = %CopyCode


func _ready() -> void:
	hide()
	_copy.pressed.connect(_on_copy)


func show_room(code: String, count: int = 1) -> void:
	room_code = code
	var shared := code == RoomRules.PUBLIC_CODE
	_title.text = PUBLIC_TITLE if shared else TITLE_FORMAT % code
	_copy.visible = not shared
	set_count(count)
	show()


## Without a server (the player chose to look around, ConnectionScreen): says so where the room would show.
func show_offline() -> void:
	room_code = ""
	_title.text = OFFLINE_TITLE
	_count.text = OFFLINE_NOTE
	_copy.hide()
	show()


func set_count(count: int) -> void:
	_count.text = COUNT_FORMAT % [count, RoomRules.MAX_PLAYERS]


func clear() -> void:
	room_code = ""
	hide()


func _on_copy() -> void:
	DisplayServer.clipboard_set(room_code)
	code_copied.emit(room_code)
