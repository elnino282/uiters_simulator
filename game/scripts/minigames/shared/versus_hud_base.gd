class_name VersusHudBase
extends Control
## What the side-view versus HUDs share (basketball G8R, PD-059; head football, PD-066): the words that pop up, hold
## and fall over the field (stacking when they would overlap), the 3-2-1 and the banners drawn in the chunky pixel
## font, the flash round a score that just changed, and the scoreboard chips with each athlete's head. Each match's
## HUD extends it with its own panels and feeds it its match; the node layout (the wood scoreboard, the key strip, the
## Esc hint) lives in that match's scene.

const CLOCK_FORMAT := "%d:%02d"
const COUNTDOWN: PackedStringArray = ["3", "2", "1"]
const START := "Bắt đầu!"
const TIME_UP := "Hết giờ!"
## A score after the clock ran out (the shot was already on its way).
const BUZZER_BEATER := "SÁT GIỜ!"
const INK := Color("222034")
const HIGHLIGHT := Color("e5ac69")
const PANEL := Color("eee5cf")
## The big words are the bold pixel font at its own size drawn at a whole-number scale (OutlineLabel.draw_chunky):
## words over the field ×2, a countdown digit ×4, a banner ×2. The countdown and the banners hang under the panels
## beside the scoreboard; the words never go above them while one is on show.
const WORD_SCALE := 2
const DIGIT_SCALE := 4
const BANNER_SCALE := 2
const BANNER_TOP := 50.0
const WORD_GAP := 4.0
const CHIP_MARGIN := 2.0
## A word that would overlap a word still on show (closer than these along x and y) stacks above it.
const STACK_WIDTH := 72.0
const STACK_GAP := 30.0
const FONT_TYPE := &"MinigamePopup"
## The tutorials' word of the moment (draw_feedback): the tick's pixel scale, the gap under the panel, and the colours
## of a success and of a miss.
const TICK_SCALE := 3
const FEEDBACK_GAP := 6.0
const GOOD := Color("a4bb72")
const BAD := Color("e5ac69")

var feel: VersusFeel
## Words stand still instead of popping up and falling.
var reduced_motion: bool = false
var art: VersusArt
## Live words: [text, colour, screen point, age].
var _words: Array[Array] = []
## The banner on show and its age, or "".
var _banner: String = ""
var _banner_age: int = 0
var _countdown: String = ""
var _ticks: int = 0
var _score_flash: Array[int] = [0, 0]
## Each scoreboard head (AthleteHead.small: 18 x 20, the hat to the chin), kept here so it outlives _draw.
var _faces: Array[ImageTexture] = [null, null]


## One frame of the HUD's own animation (the words, the banner, the flashes).
func advance() -> void:
	_ticks += 1
	for team in 2:
		_score_flash[team] = maxi(_score_flash[team] - 1, 0)
	for word in _words:
		word[3] += 1
	var life := feel.pop_ticks + feel.hold_ticks + feel.fall_ticks
	_words = _words.filter(func(word: Array) -> bool: return int(word[3]) < life)
	if not _banner.is_empty():
		_banner_age += 1
		if _banner_age >= feel.banner_ticks:
			_banner = ""
	queue_redraw()


## A word pops up with its bottom middle on screen point `at`.
## A word that would land on a newer one goes up a line instead.
func call_out(text: String, at: Vector2, colour: Color = HIGHLIGHT) -> void:
	for word in _words:
		var other := word[2] as Vector2
		if int(word[3]) < feel.pop_ticks + feel.hold_ticks and absf(other.x - at.x) < STACK_WIDTH and absf(other.y - at.y) < STACK_GAP:
			at.y = other.y - STACK_GAP
	_words.append([text, colour, at, 0])
	queue_redraw()


## Team `team`'s number on the scoreboard flashes for a moment.
func flash_score(team: int) -> void:
	_score_flash[team] = feel.score_flash_ticks


func score_flashing(team: int) -> bool:
	return _score_flash[team] > 0


func show_banner(text: String) -> void:
	_banner = text
	_banner_age = 0
	queue_redraw()


## The words on show now (newest last), the banner and the countdown digit: what tests read.
func words() -> PackedStringArray:
	var result := PackedStringArray()
	for word in _words:
		result.append(word[0])
	return result


func banner() -> String:
	return _banner


func countdown() -> String:
	return _countdown


## The two score labels the flash goes round (red / left first).
func _score_labels() -> Array[Control]:
	return [get_node("%RedScore") as Control, get_node("%GreenScore") as Control]


## The score flashes, then the countdown or the banner, then the words (drawn last, over everything).
func _draw_overlay(font_size: int) -> void:
	var labels := _score_labels()
	for team in 2:
		if _score_flash[team] > 0 and (_score_flash[team] / 4) % 2 == 0:
			var label := labels[team]
			var rect := Rect2(label.global_position - global_position, label.size).grow(1.0)
			draw_rect(rect, HIGHLIGHT, false, 1.0)
	var big := get_theme_font(&"font", FONT_TYPE)
	var line := _countdown if not _countdown.is_empty() else _banner
	var lowest := BANNER_TOP - WORD_GAP
	if not line.is_empty():
		var scale := DIGIT_SCALE if not _countdown.is_empty() else BANNER_SCALE
		var box := OutlineLabel.chunky_size(big, line, font_size, scale)
		OutlineLabel.draw_chunky(self, big, Vector2(roundf((size.x - box.x) / 2.0), BANNER_TOP), line, font_size, scale, HIGHLIGHT)
		lowest = BANNER_TOP + box.y
	for word in _words:
		_draw_word(word, big, font_size, lowest + WORD_GAP)


## A word rises over pop_ticks, holds, then drops; never above `top` (under the scoreboard or the banner).
func _draw_word(word: Array, font: Font, font_size: int, top: float) -> void:
	var age := int(word[3])
	var lift := feel.pop_rise * clampf(float(age) / maxf(feel.pop_ticks, 1.0), 0.0, 1.0)
	var falling := clampf(float(age - feel.pop_ticks - feel.hold_ticks) / maxf(feel.fall_ticks, 1.0), 0.0, 1.0)
	var drop := feel.fall_distance * falling * falling
	if reduced_motion:
		lift = feel.pop_rise
		drop = 0.0
	var text: String = word[0]
	var box := OutlineLabel.chunky_size(font, text, font_size, WORD_SCALE)
	var corner := (word[2] as Vector2) - Vector2(box.x / 2.0, box.y) + Vector2(0.0, drop - lift)
	corner.x = clampf(corner.x, WORD_GAP, size.x - box.x - WORD_GAP)
	corner.y = maxf(corner.y, top)
	OutlineLabel.draw_chunky(self, font, corner, text, font_size, WORD_SCALE, word[1])


## Draws `looks[team]`'s head (AthleteHead: glasses and hat included, the right one facing left) on the face controls
## of the scoreboard chips.
func _bind_faces(faces: Array[Control], looks: Array[AvatarLook]) -> void:
	for team in 2:
		var face := faces[team]
		_faces[team] = AthleteHead.small(art, looks[team], team)
		face.material = null
		for connection in face.draw.get_connections():
			face.draw.disconnect(connection.callable)
		face.draw.connect(_draw_face.bind(face, team))
		face.queue_redraw()


func _draw_face(face: Control, team: int) -> void:
	if _faces[team] != null:
		face.draw_texture(_faces[team], ((face.size - _faces[team].get_size()) / 2.0).round())


## A team chip (its head and its name) on the team's colour.
func _style_chip(chip: PanelContainer, colour: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_content_margin_all(CHIP_MARGIN)
	chip.add_theme_stylebox_override(&"panel", box)


## A tutorial's word of the moment on `canvas`, centred under `panel`; a success has a tick before it (`tick`: one
## character is one pixel, "#" is filled).
static func draw_feedback(canvas: Control, panel: Control, text: String, good: bool, tick: PackedStringArray) -> void:
	var font := canvas.get_theme_font(&"font", FONT_TYPE)
	var font_size := canvas.get_theme_default_font_size()
	var box := OutlineLabel.chunky_size(font, text, font_size, WORD_SCALE)
	var tick_size := Vector2(tick[0].length(), tick.size()) * TICK_SCALE if good else Vector2.ZERO
	var gap := TICK_SCALE * 3.0 if good else 0.0
	var left := roundf((canvas.size.x - tick_size.x - gap - box.x) / 2.0)
	var top := panel.get_rect().end.y + FEEDBACK_GAP
	if good:
		var corner := Vector2(left, top + roundf((box.y - tick_size.y) / 2.0))
		for pass_index in 2:
			for y in tick.size():
				for x in tick[y].length():
					if tick[y][x] != "#":
						continue
					var pixel := Rect2(corner + Vector2(x, y) * TICK_SCALE, Vector2.ONE * TICK_SCALE)
					canvas.draw_rect(pixel.grow(TICK_SCALE) if pass_index == 0 else pixel, INK if pass_index == 0 else GOOD)
	OutlineLabel.draw_chunky(canvas, font, Vector2(left + tick_size.x + gap, top), text, font_size, WORD_SCALE,
			GOOD if good else BAD)
