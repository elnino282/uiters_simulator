class_name PianoPracticeEnd
extends Control
## The end of a practice run (docs/PIANO.md): Tập câu says how many notes were hit and how well, Song tấu (PD-095) the
## same for the player's own phrases. Nothing here is a score: it is not saved and has no leaderboard. Buttons: Tập lại,
## Nghe mẫu and Chơi cả bài (Tập câu), Về chọn bài; Esc is Về chọn bài. A view only: PianoWiring listens to its signals.

signal again_requested
signal demo_requested
signal full_requested
signal songs_requested

const PHRASE_TITLE := "Tập câu %d"
const PHRASE_LINE := "Trúng %d/%d · chính xác %.0f%%"
const DUET_TITLE := "Đã đàn xong cùng nhau"
const DUET_NOTE := "Bạn và %s đàn xong. Không tính điểm thi."
const DUET_GONE_NOTE := "%s đã rời, đàn tự đỡ phần còn lại."
const DUET_AGAIN := "Chơi cùng tiếp"
const PHRASE_NOTE := "Không tính điểm thi."


func _ready() -> void:
	(%Again as Button).pressed.connect(again_requested.emit)
	(%Demo as Button).pressed.connect(demo_requested.emit)
	(%Full as Button).pressed.connect(full_requested.emit)
	(%Songs as Button).pressed.connect(songs_requested.emit)


func set_touch_enabled(on: bool) -> void:
	for target: Control in [%Again, %Demo, %Full, %Songs]:
		TouchUi.apply_min_height(target, on)


## Shows a PianoScreen practice result (`result.kind` a PianoRun.Kind).
func show_result(result: Dictionary) -> void:
	var duet := int(result.kind) == PianoRun.Kind.DUET
	var hits := int(result.perfect) + int(result.good)
	var phrase := int(result.phrase) + 1
	(%Title as Label).text = PHRASE_TITLE % phrase
	(%Line as Label).text = PHRASE_LINE % [hits, int(result.total), float(result.accuracy) * 100.0]
	(%Note as Label).text = PHRASE_NOTE
	if duet:
		(%Title as Label).text = DUET_TITLE
		(%Note as Label).text = (DUET_GONE_NOTE if bool(result.partner_gone) else DUET_NOTE) % str(result.partner)
		(%Again as Button).text = DUET_AGAIN
	(%Demo as Control).visible = not duet
	(%Full as Control).visible = not duet


func focus_default() -> void:
	(%Again as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		songs_requested.emit()
