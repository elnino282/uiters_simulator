class_name AimHint
extends Control
## The hint beside the ball of Ném bóng (G6): a pixel hand, drawn in code on the ball's right, presses and swipes up
## towards the hoop, over and over, leaving a dotted trail, with one short line on the ball's left. It shows on the
## first ball of every Arcade round and Luyện tập session and goes the moment the player presses (nothing is saved:
## PD-048 keeps no local save); a tap without a swipe brings it back for REMIND_SECONDS. The same line, without the hand,
## also says how to fix a repeated miss (show_line) and stays while the player aims.

const TEXT := "Vuốt về phía rổ"
const REMIND_SECONDS := 2.8
const CYCLE := 1.4
const PULL := 56.0
const INK := Color("222034")
const SKIN := Color("eee5cf")
## The hand works beside the ball, not over the shooter.
const SIDE := Vector2(30, -6)
## From the ball's centre to the line's right edge (clear of the power ring).
const LINE_GAP := 42.0

var anchor := Vector2.ZERO
var pull_vector := Vector2(0, -PULL)
## The hand shows (off: only the line).
var _hand_shown: bool = true
## Seconds until a reminder goes (0: it stays).
var _left: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


## Starts the hint at the ball's screen point, pulling along `swipe_hint` (default: straight up), for `seconds` (0: until
## dismissed).
func show_at(ball_at: Vector2, swipe_hint: Vector2 = Vector2(0, -PULL), seconds: float = 0.0) -> void:
	pull_vector = swipe_hint.round() if not swipe_hint.is_zero_approx() else Vector2(0, -PULL)
	_hand_shown = true
	_left = seconds
	_time = 0.0
	_show_text(ball_at, TEXT)


## Shows `text` alone beside the ball's screen point until dismissed.
func show_line(ball_at: Vector2, text: String) -> void:
	_hand_shown = false
	_left = 0.0
	_show_text(ball_at, text)


## The line shown alone now ("" when hidden or with the hand).
func line() -> String:
	return (%HintLabel as OutlineLabel).text if visible and not _hand_shown else ""


## The player pressed: the hand goes, a line alone stays.
func pressed() -> void:
	if _hand_shown:
		hide()


func dismiss() -> void:
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			hide()
	_time = fmod(_time + delta, CYCLE)
	queue_redraw()


func _show_text(ball_at: Vector2, text: String) -> void:
	anchor = ball_at.round()
	var label := %HintLabel as OutlineLabel
	label.text = text
	label.size = label.get_combined_minimum_size()
	label.position = (anchor - Vector2(LINE_GAP + label.size.x, label.size.y / 2.0)).round()
	show()
	queue_redraw()


## The hand's fingertip now: still for a moment beside the ball, then along `pull_vector`, then a pause.
func fingertip() -> Vector2:
	var t := _time / CYCLE
	var pull := clampf((t - 0.15) / 0.55, 0.0, 1.0)
	return anchor + SIDE + (pull_vector * pull).round()


func _draw() -> void:
	if not _hand_shown or _time / CYCLE > 0.85:
		return
	var start := anchor + SIDE + Vector2(0, 8)
	var tip := fingertip()
	var span := tip - start
	var steps := int(span.length() / 5.0)
	for i in range(1, maxi(steps, 1)):
		var dot := (start + span * (float(i) / float(steps))).round()
		if dot.distance_to(tip) > 10.0:
			draw_rect(Rect2(dot, Vector2(2, 2)), INK)
	_hand(tip, INK, 1.0)
	_hand(tip, SKIN, 0.0)


## A pointing hand: a finger up from a palm, `grow` pixels larger for the outline.
func _hand(tip: Vector2, colour: Color, grow: float) -> void:
	var g := Vector2(grow, grow)
	draw_rect(Rect2(tip + Vector2(-1, 0) - g, Vector2(3, 7) + g * 2.0), colour)
	draw_rect(Rect2(tip + Vector2(-4, 6) - g, Vector2(10, 8) + g * 2.0), colour)
	draw_rect(Rect2(tip + Vector2(3, 4) - g, Vector2(2, 3) + g * 2.0), colour)
