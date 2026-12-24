class_name ShootoutScoreGame
extends ScoreGame
## Ném bóng for ServerScores (G6b): an Arcade round on a campus court, at least the round's length (minus a little),
## and the headband for 20 makes. The server scores the round itself (audit 2026-12-12, SEC-H2): it replays the
## throws the client recorded (ShootoutRules.replay) for the clock it measured, and saves that count, not the client's
## numbers. A record no real round makes is refused; a count that differs from the client's is saved and logged.

## A round may end this much sooner than its length (network and frame timing).
const EARLY_SECONDS := 2
## The summary numbers compared with the replay's for the log.
const COMPARED: Array[String] = ["makes", "attempts", "points", "best_streak", "bonus_points", "clean_makes",
		"perfect_makes"]

var params: ShootoutParams = preload("res://data/minigames/basketball/shootout.tres")
var courts: CourtAreas = preload("res://data/minigames/basketball/courts.tres")
## Where a replay that differs from the client's summary is reported (tests replace it).
var log_line: Callable = func(line: String) -> void: print(line)


func game_id() -> String:
	return ShootoutRules.GAME_ID


func is_at(node: RemotePlayer, place: String) -> bool:
	return not node.away and courts.is_at(StringName(place), node.net_position)


func min_seconds(_variant: String) -> int:
	return int(params.duration) - EARLY_SECONDS


## An Arcade summary with its throws: numbers only, at most ShootoutRules.MAX_ATTEMPTS of them.
func is_possible(summary: Variant, _variant: String) -> bool:
	if not summary is Dictionary or str(summary.get("mode", "")) != "arcade" or not summary.get("throws") is Array:
		return false
	var throws: Array = summary.throws
	return throws.size() <= ShootoutRules.MAX_ATTEMPTS * ShootoutRules.THROW_SIZE \
			and throws.all(func(number: Variant) -> bool: return typeof(number) in [TYPE_INT, TYPE_FLOAT])


## The server's own count of the throws, for the clock it measured (plus EARLY_SECONDS, at most the round's duration);
## {} when no real round makes them.
func recount(summary: Dictionary, _variant: String, played: Dictionary) -> Dictionary:
	var counted := ShootoutRules.replay(PackedFloat32Array(summary.throws), params,
			float(played.get("seconds", 0)) + EARLY_SECONDS)
	if counted.is_empty():
		return counted
	var differ := COMPARED.filter(func(key: String) -> bool:
		var said: Variant = summary.get(key, -1)
		return not (said is int or said is float) or float(said) != float(counted[key]))
	if not differ.is_empty() or int(counted.mismatches) > 0:
		log_line.call("ShootoutScoreGame: the replay differs from the client's summary in %d numbers (%s) and %d spot moves; saved %d points, the client said %s"
				% [differ.size(), ", ".join(PackedStringArray(differ)), int(counted.mismatches), int(counted.points),
				str(summary.get("points", "?"))])
	return counted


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
