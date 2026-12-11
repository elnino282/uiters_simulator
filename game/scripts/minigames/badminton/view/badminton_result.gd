class_name BadmintonResult
extends VersusResult
## The result of a badminton match (PD-074): the shared one (VersusResult, with its line about the saving) and the line
## for an online match, which the server ran and saved itself (PD-101).

const UNSAVED_MATCH := "Máy chủ chưa lưu được trận này"


## An online match (PD-101): the server ran it and says whether it kept the result.
func show_match_saved(saved: bool) -> void:
	_show_saving(Saving.SAVED if saved else Saving.REFUSED)
	if not saved:
		(%Saving as Label).text = UNSAVED_MATCH
