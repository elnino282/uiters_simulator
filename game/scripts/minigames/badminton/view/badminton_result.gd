class_name BadmintonResult
extends VersusResult
## The result of a badminton match (PD-074): the shared one with a line that says what is known of its saving. Only the
## server's answer says it was saved; with none after CONFIRM_SECONDS it says so, and an answer that comes later still
## counts. Đấu lại never waits for it, and nothing is sent again.

enum Saving { OFFLINE, WAITING, UNCONFIRMED, SAVED, REFUSED }

const CONFIRM_SECONDS := 6.0
const SAVING_LINES := {Saving.OFFLINE: "Ngoại tuyến · kết quả không lưu", Saving.WAITING: "Đang lưu…",
		Saving.UNCONFIRMED: "Chưa xác nhận lưu", Saving.SAVED: "Máy chủ đã nhận kết quả"}

const UNSAVED_MATCH := "Máy chủ chưa lưu được trận này"

var saving := Saving.OFFLINE


## Whether the match was sent to the server, whose answer is then awaited.
func show_sent(sent: bool) -> void:
	_show_saving(Saving.WAITING if sent else Saving.OFFLINE)
	if sent:
		get_tree().create_timer(CONFIRM_SECONDS).timeout.connect(give_up_waiting)


## The server's answer (ServerScores.finish_round).
func show_saved(answer: Dictionary) -> void:
	_show_saving(Saving.SAVED if bool(answer.get("saved", false)) else Saving.REFUSED)
	if saving == Saving.REFUSED:
		(%Saving as Label).text = ShootoutResult.REFUSED.get(int(answer.get("reason", -1)), ShootoutResult.REFUSED_OTHER)


## An online match (PD-101): the server ran it and says whether it kept the result.
func show_match_saved(saved: bool) -> void:
	_show_saving(Saving.SAVED if saved else Saving.REFUSED)
	if not saved:
		(%Saving as Label).text = UNSAVED_MATCH


func give_up_waiting() -> void:
	if saving == Saving.WAITING:
		_show_saving(Saving.UNCONFIRMED)


func _show_saving(state: Saving) -> void:
	saving = state
	(%Saving as Label).text = SAVING_LINES.get(state, "")
