class_name AimHint
extends Control
## The first-ball hint of Ném bóng (G6): a pixel hand, drawn in code beside the ball, presses and swipes up towards
## the hoop, over and over, leaving a dotted trail, with one short line at the bottom. It shows on the first ball of every Arcade
## round and Luyện tập session and goes the moment the player presses (nothing is saved: PD-048 keeps no local save).

const TEXT := "Kéo lên phía rổ · thả để ném"
const CYCLE := 1.4
const PULL := 56.0
const INK := Color("222034")
const SKIN := Color("eee5cf")
## The hand works beside the ball, not over the shooter.
const SIDE := Vector2(30, -6)

var anchor := Vector2.ZERO
var pull_vector := Vector2(0, -PULL)
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	(%HintLabel as OutlineLabel).text = TEXT
	hide()


## Starts the hint at the ball's screen point, pulling along `swipe_hint` (default: straight up).
func show_at(ball_at: Vector2, swipe_hint: Vector2 = Vector2(0, -PULL)) -> void:
	anchor = ball_at.round()
	pull_vector = swipe_hint.round() if not swipe_hint.is_zero_approx() else Vector2(0, -PULL)
	_time = 0.0
	show()
	queue_redraw()


func dismiss() -> void:
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_time = fmod(_time + delta, CYCLE)
	queue_redraw()


## The hand's fingertip now: still for a moment beside the ball, then along `pull_vector`, then a pause.
func fingertip() -> Vector2:
	var t := _time / CYCLE
	var pull := clampf((t - 0.15) / 0.55, 0.0, 1.0)
	return anchor + SIDE + (pull_vector * pull).round()


func _draw() -> void:
	if _time / CYCLE > 0.85:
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
