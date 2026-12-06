class_name PianoPracticeEnd
extends Control
## The end of a practice run (docs/PIANO.md): Giữ nhịp says how many notes were on the beat, Tập câu how many were hit
## and how well. Nothing here is a score: it is not saved and has no leaderboard. Buttons: Tập lại, Nghe mẫu (Tập
## câu), Câu tiếp (Giữ nhịp, while a phrase is left), Chơi cả bài (Tập câu), Về chọn bài; Esc is Về chọn bài. A view
## only: PianoWiring listens to its signals.

signal again_requested
signal demo_requested
signal next_requested
signal full_requested
signal songs_requested

const RHYTHM_TITLE := "Giữ nhịp · Câu %d"
const PHRASE_TITLE := "Tập câu %d"
const RHYTHM_LINE := "Đúng nhịp %d/%d"
const STRAY_LINE := " · bấm thừa %d"
const PHRASE_LINE := "Trúng %d/%d · chính xác %.0f%%"
const RHYTHM_NOTE := "Bấm đúng lúc nốt chạm vạch, không bấm dồn."
const PHRASE_NOTE := "Không tính điểm thi."


func _ready() -> void:
	(%Again as Button).pressed.connect(again_requested.emit)
	(%Demo as Button).pressed.connect(demo_requested.emit)
	(%Next as Button).pressed.connect(next_requested.emit)
	(%Full as Button).pressed.connect(full_requested.emit)
	(%Songs as Button).pressed.connect(songs_requested.emit)


## Shows a PianoScreen practice result (`result.kind` a PianoRun.Kind); `has_next` when another phrase follows.
func show_result(result: Dictionary, has_next: bool) -> void:
	var rhythm := int(result.kind) == PianoRun.Kind.RHYTHM
	var hits := int(result.perfect) + int(result.good)
	var phrase := int(result.phrase) + 1
	(%Title as Label).text = (RHYTHM_TITLE if rhythm else PHRASE_TITLE) % phrase
	if rhythm:
		var line := RHYTHM_LINE % [hits, int(result.total)]
		if int(result.stray) > 0:
			line += STRAY_LINE % int(result.stray)
		(%Line as Label).text = line
	else:
		(%Line as Label).text = PHRASE_LINE % [hits, int(result.total), float(result.accuracy) * 100.0]
	(%Note as Label).text = RHYTHM_NOTE if rhythm else PHRASE_NOTE
	(%Demo as Control).visible = not rhythm
	(%Full as Control).visible = not rhythm
	(%Next as Control).visible = rhythm and has_next


func focus_default() -> void:
	(%Again as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		songs_requested.emit()
