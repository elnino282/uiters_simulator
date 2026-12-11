class_name PoolResult
extends BadmintonResult
## The result of a pool match (PD-102): the shared result with the line that says what is known of its saving (and
## badminton's line for an online match, which this extends for that alone), each side's chip naming its group, and a
## line for how the game ended. A view only: PoolWiring listens to its signals.

const CHIPS := {PoolRules.Group.NONE: "BÀN MỞ", PoolRules.Group.SOLIDS: "BI TRƠN", PoolRules.Group.STRIPES: "BI SỌC"}
const CHIP_PATH := "Center/Card/Columns/Left/ScoreRow/%s"
const WHY := {PoolRules.Ending.EIGHT: "Bi 8 vào lỗ hợp lệ", PoolRules.Ending.EIGHT_EARLY: "Bi 8 rơi khi nhóm chưa hết",
		PoolRules.Ending.EIGHT_FOUL: "Bi 8 rơi trong cú phạm lỗi", PoolRules.Ending.FORFEIT: "Một bên bỏ cuộc"}


## As VersusResult.show_result, with "groups" (each seat's PoolRules.Group) and "ending" (PoolRules.Ending).
func show_result(summary: Dictionary) -> void:
	super(summary)
	var groups: Array = summary.get("groups", [])
	for seat in 2:
		var group := int(groups[seat]) if seat < groups.size() else PoolRules.Group.NONE
		(get_node(CHIP_PATH % ("RedChip" if seat == 0 else "GreenChip")) as Label).text = CHIPS.get(group, CHIPS[PoolRules.Group.NONE])
	(%Why as Label).text = WHY.get(int(summary.get("ending", PoolRules.Ending.NONE)), "")
	(%Why as Label).visible = not (%Why as Label).text.is_empty()
