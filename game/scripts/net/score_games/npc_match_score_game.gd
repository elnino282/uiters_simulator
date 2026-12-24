class_name NpcMatchScoreGame
extends ScoreGame
## A match against the computer for ServerScores (audit Sprint 4): the basketball versus match and the head football
## match against an NPC. They are saved so that the levels can be balanced from real players' results
## (tools/playtest_report.py) and so that the daily challenges can count them (PD-070). One instance per game
## ID; the variant is the level (easy, normal, hard). A round is at least the match's length (minus a little): a tie
## only makes it longer. The summary is the client's word, as for Ném bóng. Nothing is earned and no leaderboard in
## the game shows these rows.

const BASKETBALL := "versus_npc"
const FOOTBALL := "football_npc"
const LEVELS: PackedStringArray = ["easy", "normal", "hard"]
## A round may end this much sooner than the match's length (network and frame timing).
const EARLY_SECONDS := 2
## No side ends a match with more than this (a guard against nonsense, not a rule of the games).
const MAX_SCORE := 200
## The most statistics kept from one side.
const MAX_STATS := 16
## A statistic's name: a short snake_case word (the games' own are "shots", "best_run", …; SEC-M3).
const STAT_KEY_LENGTH := 24

var _id: String
var _places: CourtAreas
var _seconds: int


func _init(id: String, places: CourtAreas, match_seconds: int) -> void:
	_id = id
	_places = places
	_seconds = match_seconds


static func basketball() -> NpcMatchScoreGame:
	return NpcMatchScoreGame.new(BASKETBALL, preload("res://data/minigames/basketball/courts.tres"),
			(preload("res://data/minigames/basketball/match.tres") as MatchParams).match_seconds)


static func football() -> NpcMatchScoreGame:
	return NpcMatchScoreGame.new(FOOTBALL, preload("res://data/minigames/head_football/pitch.tres"),
			(preload("res://data/minigames/head_football/match.tres") as FootballParams).match_seconds)


func game_id() -> String:
	return _id


func has_variant(variant: String) -> bool:
	return variant in LEVELS


func is_at(node: RemotePlayer, place: String) -> bool:
	return not node.away and _places.is_at(StringName(place), node.net_position)


func min_seconds(_variant: String) -> int:
	return _seconds - EARLY_SECONDS


## Two whole scores in range, the player's side, the winner the score names (winner_fits) and the level the round was
## opened for.
func is_possible(summary: Variant, variant: String) -> bool:
	if not summary is Dictionary:
		return false
	var score: Variant = summary.get("score")
	if not score is Array or score.size() != 2:
		return false
	for side: Variant in score:
		if not (side is float or side is int) or side < 0 or side > MAX_SCORE or side != floorf(side):
			return false
	var team: Variant = summary.get("my_team")
	var winner: Variant = summary.get("winner")
	return (team is float or team is int) and int(team) in [0, 1] and (winner is float or winner is int) \
			and int(winner) in [-1, 0, 1] and winner_fits(summary) and str(summary.get("difficulty", "")) == variant


## Whether the summary's winner is the one its whole, in-range score names (SEC-M3): the side with more points or
## goals, -1 on a tie. A basketball match against the computer never ends tied (a tie plays overtime, MatchRules) and a
## head football one may (FootballVersusScreen.summary); neither ends by a forfeit. Pool overrides it: a foul on the 8
## loses with fewer balls down.
func winner_fits(summary: Dictionary) -> bool:
	return int(summary.winner) == winner_of(summary.score)


## The side a final score names the winner: the higher one, -1 on a tie.
static func winner_of(score: Array) -> int:
	if int(score[0]) == int(score[1]):
		return -1
	return 0 if int(score[0]) > int(score[1]) else 1


## The player's own points or goals.
func score(summary: Dictionary) -> int:
	return int(summary.score[int(summary.my_team)])


## 1 for a win, 0 otherwise (the leaderboard column has no other use here).
func accuracy(summary: Dictionary) -> float:
	return 1.0 if int(summary.winner) == int(summary.my_team) else 0.0


## `seconds` is the client's word and nothing checked it: 0 when it is no number, at most as long as a round may be open.
func detail(summary: Dictionary) -> Dictionary:
	var seconds: Variant = summary.get("seconds", 0)
	return {"against": int(summary.score[1 - int(summary.my_team)]), "won": int(accuracy(summary)),
			"seconds": int(clampf(seconds, 0.0, ServerScores.MAX_ROUND_SECONDS)) if seconds is int or seconds is float else 0,
			"stats": _numbers(summary.get("stats")),
			"opponent_stats": _numbers(summary.get("opponent_stats"))}


## The whole-number entries of a statistics dictionary, at most MAX_STATS of them, whose names are stat keys
## (is_stat_key).
static func _numbers(stats: Variant) -> Dictionary:
	var kept := {}
	if stats is Dictionary:
		for key: Variant in stats:
			var value: Variant = stats[key]
			if kept.size() < MAX_STATS and key is String and is_stat_key(key) and (value is float or value is int):
				kept[key] = int(value)
	return kept


## Whether `key` can name a statistic: 1 to STAT_KEY_LENGTH characters of a-z, 0-9 and _ (SEC-M3: a client's word is
## stored in detail_json).
static func is_stat_key(key: String) -> bool:
	if key.is_empty() or key.length() > STAT_KEY_LENGTH:
		return false
	for index in key.length():
		var code := key.unicode_at(index)
		if not ((code >= 97 and code <= 122) or (code >= 48 and code <= 57) or code == 95):
			return false
	return true
