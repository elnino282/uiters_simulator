class_name BoardRival
extends RefCounted
## The line a leaderboard shows about the friend just ahead (ServerScores.board: `rival`). A friend who is not playing
## now still gives the player something to chase.

const FORMAT := "Còn %d điểm để vượt %s"


## The line for a board payload, or "" when no friend is ahead.
static func text(board: Dictionary) -> String:
	var rival: Dictionary = board.get("rival", {})
	if rival.is_empty():
		return ""
	return FORMAT % [int(rival.get("score", 0)) - maxi(int(board.get("best", 0)), 0), str(rival.get("name", ""))]
