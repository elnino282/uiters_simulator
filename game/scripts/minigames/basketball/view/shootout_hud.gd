class_name ShootoutHud
extends Control
## The minimal HUD of Ném bóng (G6): the score top left with the record under it and a combo chip while a streak
## runs; the clock top centre (Arcade only; red and blinking in the last 10 seconds); the pause button top right.
## Luyện tập shows makes over attempts instead of the score, no clock, and two arrows at the bottom corners that
## change the spot. No panels: the text sits on the court with an ink outline (OutlineLabel).

signal pause_pressed
## Luyện tập: the previous (-1) or next (+1) spot.
signal spot_step(direction: int)

const RECORD_FORMAT := "Kỷ lục %d điểm"
const NO_RECORD := "Kỷ lục —"
const PRACTICE_CAPTION := "Luyện tập · vào rổ"
const MAKES_FORMAT := "%d/%d"
const COMBO_FORMAT := "x%d"
const LAST_SECONDS := 10
const INK := Color("222034")
const TEXT := Color("eee5cf")
const WARN := Color("e5ac69")
const FLASH := Color("a4bb72")
const FLASH_SECONDS := 0.25

var practice: bool = false
var _flash_left: float = 0.0
var _blink: float = 0.0
var _warn: bool = false


func _ready() -> void:
	var pause := %PauseButton as Button
	pause.pressed.connect(pause_pressed.emit)
	pause.draw.connect(func() -> void:
		var middle := (pause.size / 2.0).round()
		pause.draw_rect(Rect2(middle + Vector2(-5, -6), Vector2(3, 12)), INK)
		pause.draw_rect(Rect2(middle + Vector2(2, -6), Vector2(3, 12)), INK))
	for pair: Array in [[%PrevSpot, -1], [%NextSpot, 1]]:
		var arrow := pair[0] as Button
		var direction: int = pair[1]
		arrow.pressed.connect(spot_step.emit.bind(direction))
		arrow.draw.connect(func() -> void:
			var middle := (arrow.size / 2.0).round()
			for row in 7:
				var reach := 6 - absi(row - 3)
				var x := middle.x - 3.0 if direction > 0 else middle.x + 3.0 - reach
				arrow.draw_rect(Rect2(x, middle.y - 3.0 + row, reach, 1), INK))


## Arcade with the best score so far (`best_points` below 0: none yet), or Luyện tập.
func setup(practice_mode: bool, best_points: int) -> void:
	practice = practice_mode
	(%Clock as Control).visible = not practice
	(%PrevSpot as Control).visible = practice
	(%NextSpot as Control).visible = practice
	(%Caption as OutlineLabel).text = PRACTICE_CAPTION if practice else (RECORD_FORMAT % best_points if best_points >= 0 else NO_RECORD)


func show_state(rules: ShootoutRules) -> void:
	(%Score as OutlineLabel).text = MAKES_FORMAT % [rules.makes, rules.attempts] if practice else str(rules.points)
	(%Combo as Control).visible = rules.streak >= 2
	(%ComboLabel as Label).text = COMBO_FORMAT % rules.streak
	var seconds := int(ceilf(rules.time_left))
	(%Clock as OutlineLabel).text = "%d:%02d" % [seconds / 60, seconds % 60]
	_warn = not practice and rules.clock_started and rules.running and seconds <= LAST_SECONDS


## The score flashes green after a make.
func flash_points() -> void:
	_flash_left = FLASH_SECONDS


func pause_button() -> Button:
	return %PauseButton as Button


func _process(delta: float) -> void:
	_flash_left = maxf(_flash_left - delta, 0.0)
	(%Score as OutlineLabel).colour = FLASH if _flash_left > 0.0 else TEXT
	_blink = _blink + delta if _warn else 0.0
	(%Clock as OutlineLabel).colour = WARN if _warn and int(_blink * 4.0) % 2 == 0 else TEXT
