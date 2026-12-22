class_name ShootoutHud
extends Control
## The minimal HUD of Ném bóng (G6): the score top left with the record under it and a combo chip while a streak
## runs; the clock top centre (Arcade only; red and blinking in the last 10 seconds); the pause button top right.
## Luyện tập shows makes over attempts instead of the score, no clock, and two arrows at the bottom corners that
## change the spot. Cú ném hôm nay shows makes over throws too, today's twist under them, and the ball's number in the
## clock's place. The score (with its caption) and the clock sit on solid ink plates (theme HudPlate) in outlined
## Be Vietnam Pro Bold (OutlineLabel), so they read over the busy trees and building. The score plate hops 2 px when a
## make's "+N" lands on it (flash_points). Under the score, a small chip with the player's athlete head and name
## (show_player; character sync S7a), drawn here, not a panel. In Luyện tập, from the first make on, the button
## "Thử Arcade 60 giây" under the pause button starts an Arcade round (arcade_pressed). It never takes the focus by
## itself: ↑ or Tab goes to it (ShootoutScreen), Enter starts, ↓ or Tab leaves it, and ←/→ still change the spot.

signal pause_pressed
## Luyện tập: the previous (-1) or next (+1) spot.
signal spot_step(direction: int)
## Luyện tập: "Thử Arcade 60 giây" was pressed.
signal arcade_pressed

const RECORD_FORMAT := "Kỷ lục %d điểm"
const NO_RECORD := "Kỷ lục —"
const PRACTICE_CAPTION := "Luyện tập · vào rổ"
const MAKES_FORMAT := "%d/%d"
const BALL_FORMAT := "Quả %d/%d"
const COMBO_FORMAT := "x%d"
const LAST_SECONDS := 10
const INK := Color("222034")
const TEXT := Color("eee5cf")
const WARN := Color("e5ac69")
const FLASH := Color("a4bb72")
const FLASH_SECONDS := 0.25
## How far (whole pixels) and how long the score plate hops when points land.
const BUMP_PIXELS := 2.0
const BUMP_SECONDS := 0.12
const CHIP_FILL := Color("eee5cf")
## The player chip: its height (the head's), the head's left edge and the name's, the room after the name.
const CHIP_HEIGHT := 20.0
const CHIP_FACE_X := 2.0
const CHIP_NAME_X := 22.0
const CHIP_PAD := 5.0
const ARCADE_TIP := "Chơi một lượt Arcade 60 giây"
const ARCADE_TIP_KEYS := ARCADE_TIP + " (phím ↑ rồi Enter)"

var practice: bool = false
var daily: bool = false
var _flash_left: float = 0.0
## Points of a make still flying to the score: the score shows them when they land (flash_points).
var _pending: int = 0
var _bump_left: float = 0.0
var _score_box_top: float = 0.0
var _blink: float = 0.0
var _warn: bool = false
var _touch_enabled: bool = false
var _pause_highlighted: bool = false
var _chip_face: Texture2D


func _ready() -> void:
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()
	_score_box_top = ($ScoreBox as Control).position.y
	var pause := %PauseButton as Button
	pause.pressed.connect(pause_pressed.emit)
	pause.draw.connect(func() -> void:
		var middle := (pause.size / 2.0).round()
		var bar_h := 14.0 if _touch_enabled else 12.0
		var half_h := bar_h * 0.5
		if _pause_highlighted:
			pause.draw_rect(Rect2(Vector2(2, 2), pause.size - Vector2(4, 4)), WARN)
		pause.draw_rect(Rect2(middle + Vector2(-5, -half_h), Vector2(3, bar_h)), INK)
		pause.draw_rect(Rect2(middle + Vector2(2, -half_h), Vector2(3, bar_h)), INK))
	var arcade := %ArcadeHint as Button
	arcade.pressed.connect(arcade_pressed.emit)
	arcade.gui_input.connect(_on_arcade_input)
	arcade.draw.connect(func() -> void:
		if arcade.has_focus():
			UiMarks.draw_frame(arcade, Rect2(Vector2.ZERO, arcade.size).grow(3.0), INK)
			UiMarks.draw_frame(arcade, Rect2(Vector2.ZERO, arcade.size).grow(2.0), TEXT)
			UiMarks.draw_frame(arcade, Rect2(Vector2.ZERO, arcade.size).grow(1.0), TEXT)
			UiMarks.draw_cursor(arcade, Vector2(4.0, floorf((arcade.size.y - UiMarks.CURSOR_SIZE.y) / 2.0))))
	var chip := %PlayerChip as Control
	chip.draw.connect(func() -> void:
		chip.draw_rect(Rect2(Vector2.ZERO, chip.size), INK)
		chip.draw_rect(Rect2(Vector2.ONE, chip.size - Vector2(2, 2)), CHIP_FILL)
		if _chip_face != null:
			chip.draw_texture(_chip_face, Vector2(CHIP_FACE_X, 0.0)))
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


## The player's chip under the score: `look`'s head (AthleteHead.small, as the versus scoreboards) and the name.
func show_player(look: AvatarLook, display_name: String) -> void:
	var chip := %PlayerChip as Control
	var label := %PlayerName as Label
	_chip_face = AthleteHead.small(VersusArt.new(), look, 0)
	label.text = display_name
	label.position = Vector2(CHIP_NAME_X, roundf((CHIP_HEIGHT - label.get_combined_minimum_size().y) / 2.0))
	chip.custom_minimum_size = Vector2(ceilf(CHIP_NAME_X + label.get_combined_minimum_size().x + CHIP_PAD), CHIP_HEIGHT)
	chip.show()
	chip.queue_redraw()


## Expands the top-right pause button and practice spot arrows to 44x44 px on touch screens while keeping desktop 22x22 / 28x28;
## the Luyện tập "Thử Arcade 60 giây" button under the pause button grows to 44 px high (28 on desktop).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	var pause := get_node_or_null("%PauseButton") as Button
	if pause != null:
		if on:
			pause.offset_left = -52.0
			pause.offset_top = 8.0
			pause.offset_right = -8.0
			pause.offset_bottom = 52.0
			pause.tooltip_text = "Tạm dừng"
		else:
			pause.offset_left = -34.0
			pause.offset_top = 8.0
			pause.offset_right = -12.0
			pause.offset_bottom = 30.0
			pause.tooltip_text = "Tạm dừng (Esc)"
		pause.queue_redraw()
	var prev_spot := get_node_or_null("%PrevSpot") as Button
	if prev_spot != null:
		if on:
			prev_spot.offset_left = 12.0
			prev_spot.offset_top = -56.0
			prev_spot.offset_right = 56.0
			prev_spot.offset_bottom = -12.0
			prev_spot.tooltip_text = "Chạm để lùi góc ném"
		else:
			prev_spot.offset_left = 12.0
			prev_spot.offset_top = -40.0
			prev_spot.offset_right = 40.0
			prev_spot.offset_bottom = -12.0
			prev_spot.tooltip_text = "Vị trí trước (phím trái)"
		prev_spot.queue_redraw()
	var next_spot := get_node_or_null("%NextSpot") as Button
	if next_spot != null:
		if on:
			next_spot.offset_left = -56.0
			next_spot.offset_top = -56.0
			next_spot.offset_right = -12.0
			next_spot.offset_bottom = -12.0
			next_spot.tooltip_text = "Chạm để tiến góc ném"
		else:
			next_spot.offset_left = -40.0
			next_spot.offset_top = -40.0
			next_spot.offset_right = -12.0
			next_spot.offset_bottom = -12.0
			next_spot.tooltip_text = "Vị trí sau (phím phải)"
		next_spot.queue_redraw()
	var arcade := get_node_or_null("%ArcadeHint") as Button
	if arcade != null:
		arcade.offset_right = -8.0 if on else -12.0
		arcade.offset_left = arcade.offset_right
		arcade.offset_top = 60.0 if on else 38.0
		arcade.offset_bottom = 104.0 if on else 66.0
		arcade.tooltip_text = ARCADE_TIP if on else ARCADE_TIP_KEYS


## Keeps the pause button highlighted while the pause card is open (Figma A30).
func set_pause_highlighted(on: bool) -> void:
	_pause_highlighted = on
	var pause := get_node_or_null("%PauseButton") as Button
	if pause != null:
		pause.queue_redraw()


## Arcade with the best score so far (`best_points` below 0: none yet), Luyện tập, or the day's set with its `twist`.
func setup(practice_mode: bool, best_points: int, twist: String = "") -> void:
	practice = practice_mode
	daily = not twist.is_empty()
	_pending = 0
	(%ClockPlate as Control).visible = not practice
	(%PrevSpot as Control).visible = practice
	(%NextSpot as Control).visible = practice
	(%ArcadeHint as Control).visible = false
	(%Caption as OutlineLabel).text = PRACTICE_CAPTION if practice else (RECORD_FORMAT % best_points if best_points >= 0 else NO_RECORD)
	if daily:
		(%Caption as OutlineLabel).text = twist


func show_state(rules: ShootoutRules) -> void:
	(%Score as OutlineLabel).text = MAKES_FORMAT % [rules.makes, rules.attempts] if practice or daily else str(rules.points - _pending)
	(%Combo as Control).visible = rules.streak >= 2
	if practice and rules.makes > 0:
		(%ArcadeHint as Control).visible = true
	(%ComboLabel as Label).text = COMBO_FORMAT % rules.streak
	var seconds := int(ceilf(rules.time_left))
	(%Clock as OutlineLabel).text = "%d:%02d" % [seconds / 60, seconds % 60]
	if daily:
		(%Clock as OutlineLabel).text = BALL_FORMAT % [mini(rules.shots.size() + 1, rules.params.spots.size()), rules.params.spots.size()]
	_warn = not practice and not daily and rules.clock_started and rules.running and seconds <= LAST_SECONDS


## A make's `points` are flying to the score: it shows them when they land.
func hold_points(points: int) -> void:
	_pending += points


## The points landed: the score shows them, flashes green and its plate hops.
func flash_points() -> void:
	_pending = 0
	_flash_left = FLASH_SECONDS
	_bump_left = BUMP_SECONDS


## The score's centre in global (canvas) coordinates: where a make's "+N" flies to.
func score_anchor() -> Vector2:
	return (%Score as Control).get_global_rect().get_center()


func pause_button() -> Button:
	return %PauseButton as Button


## Luyện tập: the "Thử Arcade 60 giây" button (shown from the session's first make on).
func arcade_button() -> Button:
	return %ArcadeHint as Button


## Keys while "Thử Arcade 60 giây" has the focus: nothing else on the court takes it, so the arrows never wander off.
func _on_arcade_input(event: InputEvent) -> void:
	var arcade := %ArcadeHint as Button
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		spot_step.emit(1 if event.is_action_pressed(&"ui_right") else -1)
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev"):
		arcade.release_focus()
	elif not event.is_action_pressed(&"ui_up"):
		return
	arcade.accept_event()


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_full_rect_safe_area(self, insets)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func _process(delta: float) -> void:
	_flash_left = maxf(_flash_left - delta, 0.0)
	_bump_left = maxf(_bump_left - delta, 0.0)
	($ScoreBox as Control).position.y = _score_box_top - (BUMP_PIXELS if _bump_left > 0.0 else 0.0)
	(%Score as OutlineLabel).colour = FLASH if _flash_left > 0.0 else TEXT
	_blink = _blink + delta if _warn else 0.0
	(%Clock as OutlineLabel).colour = WARN if _warn and int(_blink * 4.0) % 2 == 0 else TEXT
