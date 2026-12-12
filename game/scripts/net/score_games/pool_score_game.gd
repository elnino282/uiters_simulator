class_name PoolScoreGame
extends NpcMatchScoreGame
## A pool match against the computer for ServerScores (PD-102), kept like the other NPC matches (NpcMatchScoreGame:
## balance from real players' results, nothing earned, no leaderboard shown). Three things differ. The tables stand
## inside a shared level, so the place is checked with the level the player is in (as the piano's). Pool has no clock:
## a round is at least MIN_SECONDS long (a break and a second shot cannot be played faster). And the score is each
## side's balls: its group's seven and the 8 for the winner who potted it, so the loser never has eight.

const GAME := "pool_npc"
## The seven balls of a group and the 8.
const MAX_BALLS := 8
## A break, the wait for the balls and a second shot take longer than this.
const MIN_SECONDS := 8
const PLACES: PianoPlaces = preload("res://data/minigames/pool/pool_places.tres")


func _init() -> void:
	super(GAME, PLACES, MIN_SECONDS + EARLY_SECONDS)


func is_at(node: RemotePlayer, place: String) -> bool:
	return PLACES.is_at_level(StringName(place), node.level_id, node.net_position)


## Any winner the score allows (is_possible): a side that pots the 8 too soon or fouls on it loses, with more balls down
## or not.
func winner_fits(_summary: Dictionary) -> bool:
	return true


## As for any NPC match, and the score is one a game of 8-ball can end on.
func is_possible(summary: Variant, variant: String) -> bool:
	if not super(summary, variant):
		return false
	var winner := int(summary.winner)
	if winner < 0:
		return false
	return int(summary.score[winner]) <= MAX_BALLS and int(summary.score[1 - winner]) < MAX_BALLS
