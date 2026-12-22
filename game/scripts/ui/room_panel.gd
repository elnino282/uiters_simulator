class_name RoomPanel
extends Control
## Top-left HUD line for the joined room (G2b; one thin line since 2026-11-28): "Phòng K7F2Q · 8/20" with
## "Chép link" (PX-26: the link opens the game in this room; "Sao chép mã" where there is no page to link to), or
## "Phòng UIT chung · 8/20" without a code to copy. Hidden while not in a room.

signal code_copied(code: String)

const TITLE_FORMAT := "Phòng %s"
const PUBLIC_TITLE := "Phòng UIT chung"
const COUNT_FORMAT := "· %d/%d"
const COPIED_TEXT := "Đã chép mã phòng"
const LINK_COPIED_TEXT := "Đã chép link phòng, gửi cho bạn nhé"
const COPY_LINK := "Chép link"
const COPY_CODE := "Sao chép mã"
const OFFLINE_TITLE := "Ngoại tuyến"
const OFFLINE_NOTE := "· Không lưu tiến độ"

var room_code: String = ""
## The game's page (WebShare.page), set by the shell.
var share_base: String = ""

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
	_copy.text = COPY_CODE if link().is_empty() else COPY_LINK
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


## The room's link, "" for a shared room or without a page to link to.
func link() -> String:
	return WebShare.link(share_base, WebShare.ROOM, room_code)


func _on_copy() -> void:
	WebShare.copy(room_code if link().is_empty() else link())
	code_copied.emit(room_code)
