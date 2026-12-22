class_name PoolPowerBar
extends PoolPointer
## The power bar of the pool screen (PD-102): a cue lying in an upright slot. Pulling it down sets the power, letting
## go plays the shot (`shot_asked`); letting go at the very top, or a pointer the system took away, plays nothing.
## With the keys the bar only shows the power they set (`shown`). A view: PoolScreen decides what a shot is.

signal power_changed(power: float)
signal shot_asked(power: float)

const INK := Color("222034")
const SLOT := Color("3f3f55")
const WOOD := Color("dfbf8a")
const GRIP := Color("674c3b")
const TIP := Color("eee5cf")
const LOW := Color("a4bb72")
const HIGH := Color("c46c56")
## A pull shorter than this share of the bar is a change of mind, not a shot.
const DEAD := 0.04
const NUMBER_SIZE := 9
const MARGIN := 6.0

## The power on show (0…1): the pull while held, otherwise what the screen sets.
var shown: float = 0.0:
	set(value):
		shown = clampf(value, 0.0, 1.0)
		queue_redraw()
## Whether a pull is taken at all (the player's turn to shoot).
var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled:
			cancel()
		queue_redraw()
var _start := 0.0


func _accepts(_at: Vector2) -> bool:
	return enabled


func _pressed(at: Vector2) -> void:
	_start = at.y
	shown = 0.0
	power_changed.emit(shown)


func _dragged(at: Vector2) -> void:
	shown = (at.y - _start) / maxf(size.y - MARGIN * 2.0, 1.0)
	power_changed.emit(shown)


func _released(_at: Vector2) -> void:
	var power := shown
	shown = 0.0
	if power >= DEAD:
		shot_asked.emit(power)
	else:
		power_changed.emit(0.0)


func _cancelled() -> void:
	shown = 0.0
	power_changed.emit(0.0)


func _draw() -> void:
	var slot := Rect2(Vector2(size.x * 0.5 - 9.0, 0.0), Vector2(18.0, size.y))
	draw_rect(slot.grow(1.0), INK)
	draw_rect(slot, SLOT if enabled else Color(SLOT, 0.5))
	var run := size.y - MARGIN * 2.0
	var filled := run * shown
	for quarter in range(1, 4):
		var y := roundf(MARGIN + run * quarter * 0.25)
		draw_rect(Rect2(slot.position.x - 5.0, y, 4.0, 1.0), Color(TIP, 0.5))
		draw_rect(Rect2(slot.end.x + 1.0, y, 4.0, 1.0), Color(TIP, 0.5))
	if filled > 0.0:
		# The part of the slot the cue has left fills with the power's colour, step by step from calm to full.
		var bands := ceili(filled / 6.0)
		for band in bands:
			var top_at := MARGIN + band * 6.0
			draw_rect(Rect2(slot.position.x + 1.0, top_at, slot.size.x - 2.0, minf(6.0, MARGIN + filled - top_at)),
					LOW.lerp(HIGH, band * 6.0 / run).darkened(0.12 * (band % 2)))
	# The cue slides down the slot as it is pulled (the bar clips what leaves it).
	var top := MARGIN + filled
	var middle := size.x * 0.5
	var fade := 1.0 if enabled else 0.45
	var shaft := size.y * 0.62
	draw_rect(Rect2(middle - 2.0, top, 5.0, 4.0), Color(TIP, fade))
	draw_rect(Rect2(middle - 2.0, top + 4.0, 5.0, shaft), Color(WOOD, fade))
	draw_rect(Rect2(middle - 2.0, top + 4.0 + shaft, 5.0, size.y), Color(GRIP, fade))
	if shown > 0.0:
		_draw_number("%d%%" % roundi(shown * 100.0), Vector2(middle, minf(top + 18.0, size.y - 9.0)))


## The power in figures on a small plate over the cue, centred at `at`.
func _draw_number(text: String, at: Vector2) -> void:
	var font := get_theme_default_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_SIZE).x
	var plate := Rect2(at - Vector2(wide * 0.5 + 3.0, 7.0), Vector2(wide + 6.0, 14.0))
	draw_rect(plate, INK)
	draw_string(font, Vector2(at.x - wide * 0.5, at.y + NUMBER_SIZE * 0.37), text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_SIZE, TIP)
