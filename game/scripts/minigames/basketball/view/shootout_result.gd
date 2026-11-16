class_name ShootoutResult
extends Control
## 08 · Kết quả bóng rổ (G6, Figma 59:146, half scale): one card under "Hết giờ!" with the points, "Kỷ lục mới!" when
## the round beat the session's best, makes over attempts, accuracy, the longest streak, the streak bonus, Bóng sạch and
## Hoàn hảo, the progress towards the Băng đô (20 makes in one round), Chơi lại and Rời sân. The leaderboard comes
## with G6b.

signal replay_requested
signal leave_requested

## Makes in one round that unlock the headband (catalog hint "Khóa · 20 quả bóng rổ").
const HEADBAND_MAKES := 20
const MAKES_FORMAT := "%d / %d quả"
const POINTS_FORMAT := "%d điểm"
const PERCENT_FORMAT := "%d%%"
const STREAK_FORMAT := "%d quả"
const BONUS_FORMAT := "+%d điểm"
const HEADBAND_FORMAT := "Mở khóa Băng đô · %d/%d quả"


func _ready() -> void:
	(%Replay as Button).pressed.connect(replay_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	var icon := %BallIcon as Control
	icon.draw.connect(func() -> void:
		var centre := icon.size / 2.0
		var radius := minf(icon.size.x, icon.size.y) / 2.0
		icon.draw_circle(centre, radius, Color("222034"))
		icon.draw_circle(centre, radius - 2.0, Color("c46c56")))


## Keyboard focus on Chơi lại (the wiring calls it when the result opens in the game).
func focus_default() -> void:
	(%Replay as Button).grab_focus()


## Shows a ShootoutRules.summary(); `new_record` when the round beat the session's best.
func show_summary(summary: Dictionary, new_record: bool = false) -> void:
	var makes := int(summary.makes)
	(%MakesValue as Label).text = MAKES_FORMAT % [makes, int(summary.attempts)]
	(%PointsLabel as Label).text = POINTS_FORMAT % int(summary.points)
	(%AccuracyValue as Label).text = PERCENT_FORMAT % roundi(float(summary.accuracy) * 100.0)
	(%StreakValue as Label).text = STREAK_FORMAT % int(summary.best_streak)
	(%BonusValue as Label).text = BONUS_FORMAT % int(summary.bonus_points)
	(%CleanValue as Label).text = str(int(summary.clean_makes))
	(%PerfectValue as Label).text = str(int(summary.get("perfect_makes", 0)))
	(%NewRecord as Control).visible = new_record
	(%HeadbandLabel as Label).text = HEADBAND_FORMAT % [mini(makes, HEADBAND_MAKES), HEADBAND_MAKES]
	var bar := %HeadbandBar as ProgressBar
	bar.max_value = HEADBAND_MAKES
	bar.value = mini(makes, HEADBAND_MAKES)
