class_name PoolPrototype
extends Control
## Standalone playtest entry of UIT 8-Ball Pool (PD-102): pick a rival, play a game against the computer on the
## match screen (PoolScreen), see how it ended, play again; or pick Luyện tập and play alone. "Đo thời gian tick" shows how long the screen's ticks
## take (the mean and the worst of the last five seconds), for measuring the Web build by hand (PLAYTEST.md).

const RIVALS := ["Đấu máy · Dễ", "Đấu máy · Vừa", "Đấu máy · Khó", "Luyện tập một mình"]
const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]
## Ticks the readout looks back over.
const WINDOW := 300

## The next match's seed (0: from the clock). Tests set it.
var next_seed: int = 0
var _samples := PackedInt32Array()
@onready var screen: PoolScreen = %Match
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
	if rival.selected >= LEVELS.size():
		screen.begin_practice(next_seed)
	else:
		screen.begin(LEVELS[rival.selected], next_seed)


func _on_finished(summary: Dictionary) -> void:
	var won := int(summary.winner) == int(summary.my_team)
	(%BreakHeading as Label).text = "Thắng!" if won else "Thua"
	(%Reason as Label).text = screen.hud.status()
	var mine: Dictionary = summary.stats
	(%Stats as Label).text = "Số cú %d   ·   Bi vào lỗ %d   ·   Lỗi %d   ·   Chuỗi dài nhất %d\n%d/3 sao   ·   %d giây" % [
			mine.shots, mine.potted, mine.fouls, mine.best_run, int(summary.stars), int(summary.seconds)]
	%Shade.show()
	%Setup.hide()
	%Break.show()
	(%Replay as Button).grab_focus()


func _physics_process(_delta: float) -> void:
	var readout := %Perf as Label
	readout.visible = (%ShowPerf as CheckButton).button_pressed and screen.page == PoolScreen.Page.LIVE
	if screen.page != PoolScreen.Page.LIVE:
		return
	_samples.append(screen.tick_usec)
	if _samples.size() > WINDOW:
		_samples.remove_at(0)
	if not readout.visible:
		return
	var total := 0
	var worst := 0
	for sample in _samples:
		total += sample
		worst = maxi(worst, sample)
	readout.text = "tick %.2f ms · xấu nhất %.2f ms · %d FPS" % [total / 1000.0 / _samples.size(), worst / 1000.0,
			Engine.get_frames_per_second()]
