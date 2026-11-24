class_name ClassroomScoreGame
extends ScoreGame
## The classroom for ServerScores (PD-067 point 7, C7). The server plays and scores a lesson itself (ClassSession), so
## no client opens or finishes a round of this game: `is_at` is never true and a summary never fits. Lessons are saved
## through ServerScores.record_server_round(). The variant is the lesson's subject. The week's leaderboard adds up
## every lesson of the week (its first place is next week's "Thủ khoa"); all time is the best single lesson, so nobody
## leads by playing more. The grade book is counted from the rows' accuracy: a lesson with at least
## ClassParams.pass_ratio right counts, and ClassParams.lessons_to_pass of them pass the subject.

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
	return subjects().has(StringName(variant))


func week_adds_up() -> bool:
	return true


## The grade book and last week's first place, for the board of subject `variant`.
func board_extra(accounts: AccountStore, player_id: int, variant: String, week: int) -> Dictionary:
	var top := accounts.sum_board(game_id(), week - ServerScores.WEEK_SECONDS, week, 1, variant)
	return {"passed": passed_lessons(accounts, player_id, variant), "lessons_to_pass": params.lessons_to_pass,
			"champion": str(top[0].name) if not top.is_empty() else ""}


## Lessons of subject `variant` that count in `player_id`'s grade book.
func passed_lessons(accounts: AccountStore, player_id: int, variant: String) -> int:
	return accounts.passed_count(player_id, game_id(), variant, params.pass_ratio)


## The title `player_id` holds in the week starting at `week`: "Thủ khoa <subject>" for the first subject (in week
## order) whose summed scores it led the week before; "" for none.
func champion_title(accounts: AccountStore, player_id: int, week: int) -> String:
	for subject in subjects():
		var top := accounts.sum_board(game_id(), week - ServerScores.WEEK_SECONDS, week, 1, String(subject))
		if not top.is_empty() and int(top[0].player_id) == player_id:
			var entry := schedule.subject(subject)
			return TITLE_FORMAT % (entry.short_name if not entry.short_name.is_empty() else entry.display_name)
	return ""
