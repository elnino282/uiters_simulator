class_name NpcMatchScoreGame
extends ScoreGame
## A match against the computer for ServerScores (audit Sprint 4): the basketball versus match and the head football
## match against an NPC. They are saved so that the levels can be balanced from real players' results
## (tools/playtest/balance_report.py) and so that the daily challenges can count them (PD-069). One instance per game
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


## Two whole scores in range, the player's side, and the level the round was opened for.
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
			and int(winner) in [-1, 0, 1] and str(summary.get("difficulty", "")) == variant


## The player's own points or goals.
func score(summary: Dictionary) -> int:
	return int(summary.score[int(summary.my_team)])


## 1 for a win, 0 otherwise (the leaderboard column has no other use here).
func accuracy(summary: Dictionary) -> float:
	return 1.0 if int(summary.winner) == int(summary.my_team) else 0.0


func detail(summary: Dictionary) -> Dictionary:
	return {"against": int(summary.score[1 - int(summary.my_team)]), "won": int(accuracy(summary)),
			"seconds": int(summary.get("seconds", 0)), "stats": _numbers(summary.get("stats")),
			"opponent_stats": _numbers(summary.get("opponent_stats"))}


## The whole-number entries of a statistics dictionary, at most MAX_STATS of them.
static func _numbers(stats: Variant) -> Dictionary:
	var kept := {}
	if stats is Dictionary:
		for key: Variant in stats:
			var value: Variant = stats[key]
			if kept.size() < MAX_STATS and key is String and (value is float or value is int):
				kept[key] = int(value)
	return kept
