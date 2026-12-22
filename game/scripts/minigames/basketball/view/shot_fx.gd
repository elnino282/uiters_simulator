class_name ShotFx
extends Control
## Feedback after a shot in Ném bóng (G6): the grade's word ("Hoàn hảo!", "Bóng sạch!", "Đập bảng!", "Chạm vành"),
## "+N" for the points and "xN" for a streak rise under the hoop, in outlined Be Vietnam Pro Bold
## (OutlineLabel.draw_outlined); a Hoàn hảo also bursts pixel confetti and shakes the court 2 px. After a miss a
## coaching word says what to fix ("Mạnh quá", "Lệch trái"...: ShootoutRules.coach_word()). With a score point to fly
## to, "+N" rises and then flies into the score, and `points_landed` fires when it gets there. Everything moves by
## whole pixels and never scales, so the pixel grid holds. `shake` is read by the screen every frame. A make's words and
## confetti wait MAKE_DELAY so the net is seen first, and "Nóng tay!" (a streak of 3, 5 or 10) waits HOT_DELAY; they go
## when the player aims again (clear_praise), so nothing covers the aim. With `reduced` nothing shakes or bursts.

## A make's "+N" reached the score.
signal points_landed

const WORDS := {
	ShootoutRules.Grade.PERFECT: "Hoàn hảo!",
	ShootoutRules.Grade.SWISH: "Bóng sạch!",
	ShootoutRules.Grade.BANK: "Đập bảng!",
	ShootoutRules.Grade.RIM_IN: "Vào rổ!",
	ShootoutRules.Grade.RIM_OUT: "Chạm vành",
}
const WORD_COLOURS := {
	ShootoutRules.Grade.PERFECT: Color("e5ac69"),
	ShootoutRules.Grade.SWISH: Color("a4bb72"),
	ShootoutRules.Grade.BANK: Color("eee5cf"),
	ShootoutRules.Grade.RIM_IN: Color("eee5cf"),
	ShootoutRules.Grade.RIM_OUT: Color("dfbf8a"),
}
const POINTS_COLOUR := Color("a4bb72")
const STREAK_COLOUR := Color("e5ac69")
const HOT_COLOUR := Color("c46c56")
const BUZZER_WORD := "Sát giờ!"
## The round's clock ran out with the ball in hand.
const TIME_UP_WORD := "Hết giờ!"
const HOT_WORD := "Nóng tay!"
## The moving hoop's stages start (hoop_moves()).
const MOVING_WORD := "Rổ di động! +%d"
const FASTER_WORD := "Nhanh hơn!"
## Streaks that get HOT_WORD (and the crowd's cheer).
const HOT_STREAKS: Array[int] = [3, 5, 10]
## Seconds after the ball drops through the net before a make's words, and before HOT_WORD and the cheer.
const MAKE_DELAY := 0.12
const HOT_DELAY := 0.25
const COACH_COLOUR := Color("eee5cf")
## Share of a popup's life spent rising before a "+N" flies to the score, and when it arrives.
const FLY_FROM := 0.3
const FLY_TO := 0.7
const CONFETTI := [Color("c46c56"), Color("e5ac69"), Color("eee5cf"), Color("527a49")]
const LIFE := 0.8
const RISE := 16.0
const SHAKE_SECONDS := 0.15
const GRAVITY := 240.0

## The court's offset this frame (whole pixels).
var shake := Vector2.ZERO
## Less motion (the settings' switch): no shake and no confetti; every word still shows.
var reduced: bool = false
var _popups: Array[Dictionary] = []
var _bits: Array[Dictionary] = []
var _shake_left: float = 0.0
var _shake_amp: int = 2
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_rng.seed = 7


## Shows the feedback of a resolved shot under the hoop's screen point `at`. `result` is ShootoutRules.record_result();
## `show_points` is off in Luyện tập. `coach` is the word for a miss ("" for none); `points_to` is where "+N" flies
## (this node's coordinates; Vector2.INF: it stays under the hoop).
func play(grade: ShootoutRules.Grade, result: Dictionary, at: Vector2, show_points: bool, coach: String = "",
		points_to: Vector2 = Vector2.INF) -> void:
	var y := at.y + 30.0
	var buzzer := bool(result.get("buzzer", false))
	var streak := int(result.get("streak", 0))
	var made := ShootoutRules.is_make(grade)
	var delay := MAKE_DELAY if made else 0.0
	if buzzer:
		_pop(BUZZER_WORD, STREAK_COLOUR, Vector2(at.x, y), true, delay)
		y += 28.0
	if WORDS.has(grade):
		var big := not buzzer and grade == ShootoutRules.Grade.PERFECT
		_pop(WORDS[grade], WORD_COLOURS[grade], Vector2(at.x, y), big, delay)
		y += 34.0 if big else 22.0
	if not coach.is_empty() and not made:
		_pop(coach, COACH_COLOUR, Vector2(at.x, y), grade == ShootoutRules.Grade.MISS)
	if show_points and int(result.get("gained", 0)) > 0:
		_pop("+%d" % int(result.gained), POINTS_COLOUR, Vector2(at.x, y), false, delay, points_to)
	if streak >= 2:
		_pop("x%d" % streak, STREAK_COLOUR, Vector2(at.x + 48.0, y), false, delay)
	var hot := streak in HOT_STREAKS
	if hot:
		_pop(HOT_WORD, HOT_COLOUR, Vector2(at.x, y + 22.0), true, HOT_DELAY)
	if reduced:
		return
	if buzzer or hot or grade == ShootoutRules.Grade.PERFECT:
		_burst(at, 14)
		_shake_amp = 2
		_shake_left = SHAKE_SECONDS
	elif grade == ShootoutRules.Grade.SWISH:
		_burst(at, 6)
		_shake_amp = 1
		_shake_left = SHAKE_SECONDS * 0.65


## "Hết giờ!" big under the hoop's screen point `at`: the Arcade clock ran out.
func time_up(at: Vector2) -> void:
	_pop(TIME_UP_WORD, HOT_COLOUR, Vector2(at.x, at.y + 30.0), true)


## The hoop starts to move (`stage` 1) or moves faster: big words centred at `at`, gone when the player aims.
func hoop_moves(stage: int, bonus: int, at: Vector2) -> void:
	_pop(MOVING_WORD % bonus if stage == 1 else FASTER_WORD, STREAK_COLOUR, at, true)
	_popups.back().praise = true


## The texts on screen now (oldest first), without those still waiting.
func texts() -> PackedStringArray:
	var out := PackedStringArray()
	for popup in _popups:
		if float(popup.age) >= 0.0:
			out.append(popup.text)
	return out


## The player aims again: a make's words go. "+N" still flies to the score, and what to fix after a miss stays.
func clear_praise() -> void:
	_popups.assign(_popups.filter(func(popup: Dictionary) -> bool: return popup.has("fly_to") or not popup.praise))
	queue_redraw()


func clear() -> void:
	_popups.clear()
	_bits.clear()
	_shake_left = 0.0
	_shake_amp = 2
	shake = Vector2.ZERO
	queue_redraw()


func _font_size(big: bool) -> int:
	return get_theme_font_size(&"font_size", &"MinigamePopupBig" if big else &"MinigamePopup")


## A popup after `delay` seconds; only a make's words wait, so one that does is praise (clear_praise).
func _pop(text: String, colour: Color, centre: Vector2, big: bool, delay: float = 0.0, fly_to: Vector2 = Vector2.INF) -> void:
	var font := get_theme_font(&"font", &"MinigamePopup")
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(big))
	var start := Vector2(roundf(centre.x - text_size.x / 2.0), roundf(centre.y))
	start.x = clampf(start.x, 9.0, size.x - 9.0 - text_size.x)
	var popup := {"text": text, "colour": colour, "start": start, "big": big, "age": -delay, "rise": 0.0,
			"shown": delay <= 0.0, "praise": delay > 0.0, "at": start}
	if fly_to.is_finite():
		popup["fly_to"] = (fly_to - text_size / 2.0).round()
	_popups.append(popup)


func _burst(at: Vector2, count: int = 14) -> void:
	for i in count:
		var angle := _rng.randf_range(-PI * 0.9, -PI * 0.1)
		var speed := _rng.randf_range(50.0, 110.0)
		_bits.append({"pos": at, "vel": Vector2(cos(angle), sin(angle)) * speed, "age": -MAKE_DELAY,
				"colour": CONFETTI[i % CONFETTI.size()]})


func _process(delta: float) -> void:
	for popup in _popups.duplicate():
		popup.age += delta
		if float(popup.age) < 0.0:
			continue
		var t := float(popup.age) / LIFE
		if t >= 1.0:
			_popups.erase(popup)
			continue
		popup.rise = roundf(RISE * minf(t * 2.0, 1.0))
		popup.shown = t < 0.75 or int(t * 20.0) % 2 == 0
		var risen: Vector2 = popup.start - Vector2(0, popup.rise)
		popup.at = risen
		if popup.has("fly_to"):
			popup.shown = true
			var fly := smoothstep(FLY_FROM, FLY_TO, t)
			popup.at = risen.lerp(popup.fly_to, fly).round()
			if t >= FLY_TO:
				_popups.erase(popup)
				points_landed.emit()
				continue
	for bit in _bits.duplicate():
		bit.age += delta
		if float(bit.age) < 0.0:
			continue
		bit.vel.y += GRAVITY * delta
		bit.pos += bit.vel * delta
		if float(bit.age) >= LIFE:
			_bits.erase(bit)
	_shake_left = maxf(_shake_left - delta, 0.0)
	shake = Vector2((_shake_amp if int(_shake_left * 60.0) % 2 == 0 else -_shake_amp), 0) if _shake_left > 0.0 else Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	for bit in _bits:
		if float(bit.age) >= 0.0:
			draw_rect(Rect2((bit.pos as Vector2).round(), Vector2(2, 2)), bit.colour)
	var font := get_theme_font(&"font", &"MinigamePopup")
	for popup in _popups:
		if not popup.shown:
			continue
		var font_size := _font_size(popup.big)
		var base: Vector2 = popup.at + Vector2(0, font.get_ascent(font_size))
		OutlineLabel.draw_outlined(self, font, base, popup.text, font_size, popup.colour)
