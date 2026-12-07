class_name PianoDuetLobby
extends Control
## Waiting for the other pianist of a Song tấu (PD-095): the song, who plays which phrases, and Hủy (Esc). A view only:
## PianoWiring listens.

signal cancel_requested

const SONG_FORMAT := "%s · %s"
const WAITING := "Đang chờ người thứ hai. Bạn của bạn tới đàn này, bấm E rồi chọn Vào song tấu."
const WAITING_TOUCH := "Đang chờ người thứ hai. Bạn của bạn tới đàn này, chạm nút Tương tác rồi chọn Vào song tấu."
const JOINING := "Đang vào song tấu với %s…"
const REFUSED := "Chưa vào song tấu được: phòng đã đóng, có người đang chờ rồi, hoặc bạn chưa đứng ở đàn."
const BACK := "Về chọn bài"

var _touch_enabled: bool = false
var _host_name: String = ""
var _refused: bool = false


func _ready() -> void:
	(%Cancel as Button).pressed.connect(cancel_requested.emit)


func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if not _refused and _host_name.is_empty():
		(%Status as Label).text = WAITING_TOUCH if on else WAITING


## Waits for someone to join (`host_name` "") or to join `host_name`.
func show_song(title: String, difficulty_name: String, host_name: String = "") -> void:
	_host_name = host_name
	_refused = false
	(%Song as Label).text = SONG_FORMAT % [title, difficulty_name]
	(%Status as Label).text = (WAITING_TOUCH if _touch_enabled else WAITING) if host_name.is_empty() else JOINING % host_name


## The server would not open or join the duet.
func show_refused() -> void:
	_refused = true
	(%Status as Label).text = REFUSED
	(%Cancel as Button).text = BACK


func focus_default() -> void:
	(%Cancel as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		cancel_requested.emit()
