class_name RoomPanel
extends Control
## Top-left HUD line for the joined room (G2b; one thin line since 2026-11-28): "Phòng K7F2Q · 8/20" with
## "Sao chép mã", or "Phòng UIT chung · 8/20" without a code to copy. Hidden while not in a room.

signal code_copied(code: String)

const TITLE_FORMAT := "Phòng %s"
const PUBLIC_TITLE := "Phòng UIT chung"
const COUNT_FORMAT := "· %d/%d"
const COPIED_TEXT := "Đã chép mã phòng"
const OFFLINE_TITLE := "Ngoại tuyến"
const OFFLINE_NOTE := "· Không lưu tiến độ"

var room_code: String = ""

@onready var _title: Label = %RoomTitle
@onready var _count: Label = %RoomCount
@onready var _copy: Button = %CopyCode


func _ready() -> void:
	hide()
	_copy.pressed.connect(_on_copy)


func show_room(code: String, count: int = 1) -> void:
	room_code = code
	var shared := RoomRules.is_public(code)
	# An overflow room says its number: "Phòng UIT chung 2".
	_title.text = (PUBLIC_TITLE if code == RoomRules.PUBLIC_CODE else "%s %d" % [PUBLIC_TITLE, RoomRules.public_number(code)]) if shared \
			else TITLE_FORMAT % code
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


## Where the line ends on the screen now, also right after its text changed (the shell puts the quest chip under it).
func bottom() -> float:
	return offset_top + get_combined_minimum_size().y


func _on_copy() -> void:
	DisplayServer.clipboard_set(room_code)
	code_copied.emit(room_code)
