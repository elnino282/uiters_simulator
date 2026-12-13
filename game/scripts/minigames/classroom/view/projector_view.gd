class_name ProjectorView
extends Control
## Draws a ProjectorClip in pixel shapes (PD-067, C8): in the HUD's question panel with its numbers and caption, and on
## the classroom's pull-down screen as blocks (too small for text). It only draws the frame the clip gives for the time
## since the beat began. Nothing to show: it is hidden and the bare screen shows.

const SCREEN := Color("222034")
const PAPER := Color("eee5cf")
const INK := Color("222034")
const OUT_FACE := Color("3f3f55")
const OUT_INK := Color("9b9c91")
const POINTED := Color("e5ac69")
const FOUND := Color("527a49")
const POINTER := Color("c46c56")
## Below this height there is no room for text.
const TEXT_HEIGHT := 40.0

## Shows the last picture of a beat at once (the "giảm chuyển động" setting).
var reduced: bool = false
var _clip: Dictionary = {}
var _board: Dictionary = {}
var _beat: int = 0
var _started_ms: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)
	hide()


## The small in-world screen mirrors the ladder and the four answer lights.
func show_board(data: Dictionary) -> void:
	_board = data
	if data.has("clip"):
		play(data.clip, int(data.beat))
	else:
		stop()
		visible = data.has("step")
		queue_redraw()


## Plays beat `beat` (1 or 2) of `clip`, `age_ms` into it; the same beat again goes on from where it is.
func play(clip: Dictionary, beat: int, age_ms: int = 0) -> void:
	if not ProjectorClip.is_valid(clip) or beat < 1:
		stop()
		return
	if clip == _clip and beat == _beat:
		return
	_clip = clip
	_beat = beat
	_started_ms = Time.get_ticks_msec() - age_ms
	show()
	set_process(true)
	queue_redraw()


func stop() -> void:
	_clip = {}
	_beat = 0
	set_process(false)
	hide()


## The clip's picture now; {} when nothing plays.
func current_frame() -> Dictionary:
	if _clip.is_empty():
		return {}
	return ProjectorClip.frame(_clip, _beat, ProjectorClip.END_MS if reduced else maxi(Time.get_ticks_msec() - _started_ms, 0))


func _process(_delta: float) -> void:
	queue_redraw()
	if reduced or Time.get_ticks_msec() - _started_ms > ProjectorClip.length_ms(_clip, _beat):
		set_process(false)


func _draw() -> void:
	if _clip.is_empty() and _board.has("step"):
		draw_rect(Rect2(Vector2.ZERO, size), SCREEN)
		for i in 15:
			var x := floorf(size.x * i / 15)
			draw_rect(Rect2(x, 2, floorf(size.x / 15) - 1, 4), POINTED if i < _board.step else OUT_FACE)
		for i in 4:
			var lit: Color = POINTED if _board.locked == i else OUT_FACE
			if _board.get("answer", -1) == i:
				lit = FOUND
			draw_rect(Rect2(i * size.x / 4 + 1, 8, size.x / 4 - 2, maxf(2, size.y - 10)), lit)
		return
	var picture := current_frame()
	if picture.is_empty():
		return
	var row := ProjectorClip.numbers(_clip)
	var text := size.y >= TEXT_HEIGHT
	var gap := 4.0 if text else 2.0
	var cell := Vector2(minf(floorf((size.x - 12.0 + gap) / row.size() - gap), 72.0), 26.0 if text else 9.0)
	var top := 22.0 if text else 3.0
	var left := floorf((size.x - (cell.x + gap) * row.size() + gap) / 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), SCREEN)
	if text:
		var font := get_theme_font(&"font", &"OnlineTitle")
		var font_size := get_theme_font_size(&"font_size", &"OnlineTitle")
		draw_string(font, Vector2(0, 15), picture.caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, PAPER)
	for index in row.size():
		var box := Rect2(Vector2(left + index * (cell.x + gap), top), cell)
		if index >= int(picture.shown):
			draw_rect(box, OUT_FACE)
			continue
		var out := index < int(picture.low) or index > int(picture.high)
		var here := index == int(picture.mid)
		var face := OUT_FACE if out and not here else (PAPER if not here else (FOUND if picture.found else POINTED))
		draw_rect(box, face)
		if text:
			var font := get_theme_font(&"font", &"OnlineSubheading")
			var font_size := get_theme_font_size(&"font_size", &"OnlineSubheading")
			var ink := (PAPER if picture.found else INK) if here else (OUT_INK if out else INK)
			var base := box.position.y + (cell.y + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
			draw_string(font, Vector2(box.position.x, roundf(base)), str(row[index]), HORIZONTAL_ALIGNMENT_CENTER, cell.x, font_size, ink)
	if float(picture.at) >= 0.0:
		var tip := Vector2(roundf(left + float(picture.at) * (cell.x + gap) + cell.x / 2.0), top + cell.y + (3.0 if text else 1.0))
		# A stepped pixel arrow pointing up.
		var unit := 2.0 if text else 1.0
		for level in 5:
			draw_rect(Rect2(tip.x - (level + 1) * unit, tip.y + level * unit, (level + 1) * 2.0 * unit, unit), POINTER)
