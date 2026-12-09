class_name PoolSpinPicker
extends PoolPointer
## Where the tip meets the cue ball (PD-102): a picture of the cue ball with a red dot. Pressing or dragging on it puts
## the dot there: above the middle the ball follows, below it draws back, to a side it takes side spin. The dot stays
## inside the circle PoolShot allows; a double press puts it back in the middle. A view: PoolScreen reads `spin`.

signal spin_changed(spin: Vector2)

const INK := Color("222034")
const BALL := Color("eee5cf")
const SHADE := Color("c7c7b3")
const DOT := Color("c46c56")
const CROSS := Color(0.13, 0.13, 0.2, 0.25)
## The dot's travel as a share of the picture's radius (the rest is the ball's edge, where a tip would slip).
const TRAVEL := 0.78
const DOUBLE_MSEC := 320

## The tip's offset in a unit circle: x to the right, y up.
var spin := Vector2.ZERO:
	set(value):
		spin = value.limit_length(1.0)
		queue_redraw()
var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled:
			cancel()
		queue_redraw()
var _last_press: int = -DOUBLE_MSEC


func _accepts(_at: Vector2) -> bool:
	return enabled


func _pressed(at: Vector2) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_press < DOUBLE_MSEC:
		_last_press = -DOUBLE_MSEC
		spin = Vector2.ZERO
		spin_changed.emit(spin)
		return
	_last_press = now
	_put(at)


func _dragged(at: Vector2) -> void:
	_put(at)


func _put(at: Vector2) -> void:
	var radius := minf(size.x, size.y) * 0.5 * TRAVEL
	var offset := (at - size * 0.5) / maxf(radius, 1.0)
	spin = Vector2(offset.x, -offset.y)
	spin_changed.emit(spin)


func _draw() -> void:
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 1.0
	var fade := 1.0 if enabled else 0.45
	draw_circle(centre, radius + 1.0, Color(INK, fade))
	draw_circle(centre, radius, Color(SHADE, fade))
	draw_circle(centre - Vector2(1.0, 1.0), radius - 2.0, Color(BALL, fade))
	draw_line(centre - Vector2(radius * 0.5, 0.0), centre + Vector2(radius * 0.5, 0.0), CROSS, 1.0)
	draw_line(centre - Vector2(0.0, radius * 0.5), centre + Vector2(0.0, radius * 0.5), CROSS, 1.0)
	var at := centre + Vector2(spin.x, -spin.y) * (radius + 1.0) * TRAVEL
	draw_circle(at, 4.0, Color(INK, fade))
	draw_circle(at, 3.0, Color(DOT, fade))
