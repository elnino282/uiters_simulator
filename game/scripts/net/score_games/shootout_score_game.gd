class_name ShootoutScoreGame
extends ScoreGame
## Ném bóng for ServerScores (G6b): an Arcade round on a campus court, at least the round's length (minus a little),
## a summary ShootoutRules.is_possible() accepts for the clock the server measured, and the headband for 20 makes.

## A round may end this much sooner than its length (network and frame timing).
const EARLY_SECONDS := 2

var params: ShootoutParams = preload("res://data/minigames/basketball/shootout.tres")
var courts: CourtAreas = preload("res://data/minigames/basketball/courts.tres")


func game_id() -> String:
	return ShootoutRules.GAME_ID


func is_at(node: RemotePlayer, place: String) -> bool:
	return not node.away and courts.is_at(StringName(place), node.net_position)


func min_seconds(_variant: String) -> int:
	return int(params.duration) - EARLY_SECONDS


func is_possible(summary: Variant, _variant: String) -> bool:
	return summary is Dictionary and ShootoutRules.is_possible(summary, params)


## The throws fit the clock the server measured (plus EARLY_SECONDS, at most the round's duration).
func fits_play(summary: Dictionary, _variant: String, played: Dictionary) -> bool:
	return ShootoutRules.is_possible(summary, params, float(played.get("seconds", 0)) + EARLY_SECONDS)


func score(summary: Dictionary) -> int:
	return int(summary.points)


func accuracy(summary: Dictionary) -> float:
	return float(summary.accuracy)


func detail(summary: Dictionary) -> Dictionary:
	return {"makes": int(summary.makes), "attempts": int(summary.attempts), "best_streak": int(summary.best_streak),
			"clean": int(summary.clean_makes), "perfect": int(summary.perfect_makes)}


func rewards(summary: Dictionary) -> Array[StringName]:
	var items: Array[StringName] = []
	if int(summary.makes) >= ShootoutRules.HEADBAND_MAKES:
		items.append(ShootoutRules.HEADBAND_ITEM)
	return items
