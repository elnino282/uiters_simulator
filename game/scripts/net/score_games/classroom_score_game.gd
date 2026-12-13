class_name ClassroomScoreGame
extends ScoreGame
## Current best scores and read-only legacy grades (PD-111).
const TITLE_FORMAT := "Thủ khoa %s"

var schedule: ClassSchedule = preload("res://data/minigames/classroom/class_schedule.tres")
var params: ClassParams = preload("res://data/minigames/classroom/classroom.tres")


func game_id() -> String:
	return ClassRules.GAME_ID


## Every subject a lesson can be on: the taught ones and the review day's.
func subjects() -> Array[StringName]:
	var result := schedule.taught_subjects()
	result.append(schedule.review_subject)
	return result


func has_variant(variant: String) -> bool:
	return variant == ClassRules.VARIANT or subjects().has(StringName(variant))


## The grade book and last week's first place, for the board of subject `variant`.
func board_extra(accounts: AccountStore, player_id: int, variant: String, week: int) -> Dictionary:
	if variant == ClassRules.VARIANT:
		var grades: Array[String] = []
		for id in subjects():
			grades.append("%s · %d" % [schedule.subject(id).display_name, passed_lessons(accounts, player_id, id)])
		return {"grades": grades}
	var top := accounts.sum_board(game_id(), week - ServerScores.WEEK_SECONDS, week, 1, variant)
	return {"passed": passed_lessons(accounts, player_id, variant), "lessons_to_pass": params.lessons_to_pass,
			"champion": str(top[0].name) if not top.is_empty() else ""}


## Lessons of subject `variant` that count in `player_id`'s grade book.
func passed_lessons(accounts: AccountStore, player_id: int, variant: String) -> int:
	return accounts.passed_count(player_id, game_id(), variant, params.pass_ratio)


## The title `player_id` holds in the week starting at `week`: "Thủ khoa <subject>" for the first subject (in week
## order) whose summed scores it led the week before; "" for none.
func champion_title(accounts: AccountStore, player_id: int, week: int) -> String:
	var last := accounts.hotseat_board(player_id, week - ServerScores.WEEK_SECONDS, week, 1)
	if last.own.rank == 1 and last.own.score > 0:
		return "Thủ khoa Ghế nóng"
	for subject in subjects():
		var top := accounts.sum_board(game_id(), week - ServerScores.WEEK_SECONDS, week, 1, String(subject))
		if not top.is_empty() and int(top[0].player_id) == player_id:
			var entry := schedule.subject(subject)
			return TITLE_FORMAT % (entry.short_name if not entry.short_name.is_empty() else entry.display_name)
	return ""
