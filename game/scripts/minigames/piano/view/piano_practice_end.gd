class_name PianoPracticeEnd
extends Control
## The end of a practice run (docs/PIANO.md): Giữ nhịp says how many notes were on the beat, Tập câu how many were hit
## and how well, Song tấu (PD-095) the same for the player's own phrases. Nothing here is a score: it is not saved and has no leaderboard. Buttons: Tập lại, Nghe mẫu (Tập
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
const DUET_TITLE := "Song tấu xong"
const DUET_NOTE := "Bạn và %s đàn xong. Không tính điểm thi."
const DUET_GONE_NOTE := "%s đã rời, đàn tự đỡ phần còn lại."
const DUET_AGAIN := "Song tấu tiếp"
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
	var duet := int(result.kind) == PianoRun.Kind.DUET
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
	if duet:
		(%Title as Label).text = DUET_TITLE
		(%Note as Label).text = (DUET_GONE_NOTE if bool(result.partner_gone) else DUET_NOTE) % str(result.partner)
		(%Again as Button).text = DUET_AGAIN
	(%Demo as Control).visible = not rhythm and not duet
	(%Full as Control).visible = not rhythm and not duet
	(%Next as Control).visible = rhythm and has_next


func focus_default() -> void:
	(%Again as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		songs_requested.emit()
