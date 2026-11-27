class_name BadmintonScoreGame
extends NpcMatchScoreGame
## A badminton match against the computer for ServerScores (PD-074 part b), kept like the other NPC matches
## (NpcMatchScoreGame: balance from real players' results, nothing earned, no leaderboard shown). Badminton has no
## clock, so two things differ: a round is at least MIN_SECONDS long (seven points cannot be played faster), and the
## final score must be one the rules allow: the winner at the cap, or at points_to_win or more with the lead.

const GAME := "badminton_npc"
## Seven points, each a serve, a flight and the pause after it, take longer than this.
const MIN_SECONDS := 15
const RULES: BadmintonParams = preload("res://data/minigames/badminton/match.tres")


func _init() -> void:
	super(GAME, preload("res://data/minigames/badminton/courts.tres"), MIN_SECONDS + EARLY_SECONDS)


## As for any NPC match, and the score is a finished badminton score with the winner it names.
func is_possible(summary: Variant, variant: String) -> bool:
	if not super(summary, variant):
		return false
	var winner := int(summary.winner)
	if winner < 0:
		return false
	var won := int(summary.score[winner])
	var lost := int(summary.score[1 - winner])
	if won <= lost or won > RULES.points_cap:
		return false
	return won == RULES.points_cap or (won >= RULES.points_to_win and won - lost >= RULES.win_by)
