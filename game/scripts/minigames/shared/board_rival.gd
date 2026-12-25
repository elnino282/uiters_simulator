class_name BoardRival
extends RefCounted
## The line a leaderboard shows about the friend just ahead (ServerScores.board: `rival`). A friend who is not playing
## now still gives the player something to chase. It also builds the leaderboard's lines (rank, name, score).

const FORMAT := "Còn %d điểm để vượt %s"


## The line for a board payload, or "" when no friend is ahead.
static func text(board: Dictionary) -> String:
	var rival: Dictionary = board.get("rival", {})
	if rival.is_empty():
		return ""
	return FORMAT % [int(rival.get("score", 0)) - maxi(int(board.get("best", 0)), 0), str(rival.get("name", ""))]


## One leaderboard line (rank, name, score); the player's own (`mine`) is in the bold font.
static func line(rank: String, rank_width: float, display_name: String, score: String, mine: bool) -> HBoxContainer:
	var out := HBoxContainer.new()
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Array in [[rank, rank_width, false], [display_name, 0.0, true], [score, 0.0, false]]:
		var label := Label.new()
		label.text = part[0]
		label.custom_minimum_size.x = part[1]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if part[2] else Control.SIZE_SHRINK_END
		label.clip_text = part[2]
		label.theme_type_variation = &"OnlineTitle" if mine else &""
		out.add_child(label)
	return out


## A leaderboard line whose own row sits on a lit chip.
static func row(rank: String, rank_width: float, display_name: String, score: String, mine: bool) -> Control:
	var content := line(rank, rank_width, display_name, score, mine)
	if not mine:
		return content
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"ScoreChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(content)
	return chip
