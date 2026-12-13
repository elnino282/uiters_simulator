class_name ClassroomScoreGame
extends ScoreGame
## The hot seat's personal bests (PD-111). Lessons saved under the old subjects stay in the database, unread.


func game_id() -> String:
	return ClassRules.GAME_ID


func has_variant(variant: String) -> bool:
	return variant == ClassRules.VARIANT


## The title `player_id` holds in the week starting at `week`: "Thủ khoa Ghế nóng" for last week's first place with a
## score above zero; "" for none.
func champion_title(accounts: AccountStore, player_id: int, week: int) -> String:
	var last := accounts.hotseat_board(player_id, week - ServerScores.WEEK_SECONDS, week, 1)
	return "Thủ khoa Ghế nóng" if last.own.rank == 1 and last.own.score > 0 else ""
