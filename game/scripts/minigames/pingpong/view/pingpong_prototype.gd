class_name PingpongPrototype
extends Control
## Standalone playtest entry of table tennis (PD-104): pick a level, play a match against the computer on the match
## screen (PingpongScreen), see how it ended, play again. "Hiện số đo" shows the numbers of the play that are
## compared with the reference by hand (docs/PINGPONG.md): the ball's speed off the last stroke, the ticks to its
## bounce, the top of its flight, the rally's strokes, and how long the screen's ticks take with the size of the 3D
## layer.

const RIVALS := ["Đấu máy · Dễ", "Đấu máy · Vừa", "Đấu máy · Khó"]
const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]
## Ticks the readout looks back over.
const WINDOW := 300

## The next match's seed (0: from the clock). Tests set it.
var next_seed: int = 0
var _samples := PackedInt32Array()
@onready var screen: PingpongScreen = %Match
@onready var rival: OptionButton = %Rival


func _ready() -> void:
	for title: String in RIVALS:
		rival.add_item(title)
	rival.select(1)
	(%Start as Button).pressed.connect(start)
	(%Replay as Button).pressed.connect(start)
	(%SetupButton as Button).pressed.connect(show_setup)
	screen.match_finished.connect(_on_finished)
	screen.leave_requested.connect(show_setup)
	show_setup()


func show_setup() -> void:
	screen.show_idle()
	%Shade.show()
	%Setup.show()
	%Break.hide()
	(%Start as Button).grab_focus()


func start() -> void:
	%Shade.hide()
	_samples.clear()
	screen.begin(LEVELS[rival.selected], next_seed)


func _on_finished(summary: Dictionary) -> void:
	var won := int(summary.winner) == int(summary.my_team)
	(%BreakHeading as Label).text = "Thắng!" if won else "Thua"
	var mine: Dictionary = summary.stats
	(%Stats as Label).text = "Tỉ số %d : %d\nSố cú đánh %d   ·   Điểm ăn trực tiếp %d   ·   Đánh hỏng %d   ·   Loạt dài nhất %d\n%d giây" % [
			int(summary.score[int(summary.my_team)]), int(summary.score[1 - int(summary.my_team)]), mine.strokes, mine.winners,
			mine.errors, mine.best_rally, int(summary.seconds)]
	%Shade.show()
	%Setup.hide()
	%Break.show()
	(%Replay as Button).grab_focus()


func _physics_process(_delta: float) -> void:
	var label := %Perf as Label
	label.visible = (%ShowPerf as CheckButton).button_pressed and screen.page == PingpongScreen.Page.LIVE
	if screen.page != PingpongScreen.Page.LIVE:
		return
	_samples.append(screen.tick_usec)
	if _samples.size() > WINDOW:
		_samples.remove_at(0)
	if not label.visible:
		return
	var total := 0
	var worst := 0
	for sample in _samples:
		total += sample
		worst = maxi(worst, sample)
	var numbers := screen.readout
	var pixels := screen.stage.viewport.size
	label.text = "cú đánh %.1f m/s · nảy sau %d tick · đỉnh %.2f m · loạt %d\ntick %.2f ms · xấu nhất %.2f ms · %d FPS · 3D %dx%d" % [
			numbers.stroke_speed, numbers.bounce_ticks, numbers.apex, numbers.rally, total / 1000.0 / _samples.size(),
			worst / 1000.0, Engine.get_frames_per_second(), pixels.x, pixels.y]
