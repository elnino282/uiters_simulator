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
## Portraits: the head of the idle frame, a square this big around the `head` anchor, drawn at 16 x 16.
const FACE_CROP := 32.0
const CHIP_MARGIN := 2.0
## A word that would overlap a word still on show (closer than these along x and y) stacks above it.
const STACK_WIDTH := 72.0
const STACK_GAP := 30.0
const FONT_TYPE := &"MinigamePopup"

var feel: VersusFeel
var art: VersusArt
## Live words: [text, colour, screen point, age].
var _words: Array[Array] = []
## The banner on show and its age, or "".
var _banner: String = ""
var _banner_age: int = 0
var _countdown: String = ""
var _ticks: int = 0
var _score_flash: Array[int] = [0, 0]
## Each scoreboard head's glasses and hat (VersusArt.headgear_entries), kept here so their textures outlive _draw.
var _face_headgear: Array[Array] = [[], []]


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
	var text: String = word[0]
	var box := OutlineLabel.chunky_size(font, text, font_size, WORD_SCALE)
	var corner := (word[2] as Vector2) - Vector2(box.x / 2.0, box.y) + Vector2(0.0, drop - lift)
	corner.x = clampf(corner.x, WORD_GAP, size.x - box.x - WORD_GAP)
	corner.y = maxf(corner.y, top)
	OutlineLabel.draw_chunky(self, font, corner, text, font_size, WORD_SCALE, word[1])


## Draws `looks[team]`'s head, with its glasses and hat, on the face controls of the scoreboard chips (the right one
## mirrored).
func _bind_faces(faces: Array[Control], looks: Array[AvatarLook]) -> void:
	for team in 2:
		var face := faces[team]
		_face_headgear[team] = VersusArt.headgear_entries(looks[team])
		face.material = VersusArt.swap_material(looks[team])
		for connection in face.draw.get_connections():
			face.draw.disconnect(connection.callable)
		face.draw.connect(_draw_face.bind(face, team, looks[team]))
		face.queue_redraw()


## The head of `look`'s athlete in team `team`'s jersey, facing the middle of the scoreboard.
func _draw_face(face: Control, team: int, look: AvatarLook) -> void:
	var region := art.frame_region(&"idle", 0)
	var anchor := art.anchor(&"idle", "head", 0)
	var head := art.origin() + anchor
	var crop := Rect2(region.position + head - Vector2(FACE_CROP, FACE_CROP) / 2.0, Vector2(FACE_CROP, FACE_CROP))
	var mirrored := team == 1
	if mirrored:
		face.draw_set_transform(Vector2(face.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
	for sheet in art.athlete_layers(team, look.get_id(&"hair_style"), mirrored):
		face.draw_texture_rect_region(sheet, Rect2(Vector2.ZERO, face.size), crop)
	# Glasses and hat where AthleteView puts them (VersusArt.draw_headgear), cut to the same square as the head.
	var zoom := face.size / FACE_CROP
	var square := Rect2(Vector2.ZERO, Vector2(FACE_CROP, FACE_CROP))
	for pair: Array in _face_headgear[team]:
		var tex := pair[0] as Texture2D
		if tex == null:
			continue
		var at := (anchor + (pair[1] as Vector2)).round() - anchor + square.size / 2.0
		var shown := square.intersection(Rect2(at, tex.get_size()))
		if shown.has_area():
			face.draw_texture_rect_region(tex, Rect2(shown.position * zoom, shown.size * zoom),
					Rect2(shown.position - at, shown.size))
	face.draw_set_transform(Vector2.ZERO)


## A team chip (its head and its name) on the team's colour.
func _style_chip(chip: PanelContainer, colour: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_content_margin_all(CHIP_MARGIN)
	chip.add_theme_stylebox_override(&"panel", box)
