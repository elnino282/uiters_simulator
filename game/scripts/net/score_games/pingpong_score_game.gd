class_name PingpongScoreGame
extends NpcMatchScoreGame
## A table-tennis match against the computer for ServerScores (PD-104), kept like the other NPC matches
## (NpcMatchScoreGame: balance from real players' results, nothing earned, no leaderboard shown). As pool's, the tables
## stand inside a shared level, so the place is checked with the level the player is in. As badminton's, the game has
## no clock: a round is at least MIN_SECONDS long (eleven points cannot be played faster), and the final score must be
## one play can end on: it decides the match, and the score a point before did not.

const GAME := "pingpong_npc"
## Eleven points, each a serve, a flight and the pause after it, take longer than this.
const MIN_SECONDS := 18
const PLACES: PianoPlaces = preload("res://data/minigames/pingpong/pingpong_places.tres")
const RULES: PingpongParams = preload("res://data/minigames/pingpong/match.tres")


func _init() -> void:
	super(GAME, PLACES, MIN_SECONDS + EARLY_SECONDS)


func is_at(node: RemotePlayer, place: String) -> bool:
	return PLACES.is_at_level(StringName(place), node.level_id, node.net_position)


## As for any NPC match, and the score is a finished table-tennis score with the winner it names.
func is_possible(summary: Variant, variant: String) -> bool:
	if not super(summary, variant):
		return false
	var winner := int(summary.winner)
	if winner < 0:
		return false
	var won := int(summary.score[winner])
	var lost := int(summary.score[1 - winner])
	return won > lost and RULES.decides(won, lost) and not RULES.decides(won - 1, lost)
