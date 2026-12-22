class_name QuestHud
extends PanelContainer
## The quest tracker in the top-left corner. Observes QuestTracker; owns no quest state.
##
## Three views (progressive disclosure):
## - CARD: "<period> · <quest>" and the current step. It shows by itself when a quest starts, a step changes or a
##   quest completes, then folds back after `peek_seconds` (4 s). Tab (`toggle_quest`) pins it open or folds it.
## - CHIP: a line as thin as the room's with the current step, "Trình giấy báo ở cổng A · Tab" ("· chạm để mở" on
##   touch), while a quest is active and the card is folded; a step too long for CHIP_TEXT_WIDTH ends in "…".
## - HIDDEN: no active quest and no daily challenges.
## Daily challenges (PD-070, show_daily): with no quest left to do, the card lists the day's challenges with their
## progress and the chip reads "Hôm nay 1/3 · Tab". It opens by itself when they arrive and when one is finished.
## A new player's quest card stays open until they have walked a few steps (hold_open; ShellHudWiring says when).
## While another overlay holds the controls (dialogue, sign, map, see ModeController) it hides completely.
## `text` sets the card rows directly (previews): three lines are period, quest and step; two lines are a header
## and the step; one line is a single headline.

## The view changed (the shell gives the open card the room panel's place).
signal view_changed

enum View { HIDDEN, CHIP, CARD }

const META_FORMAT := "%s · Nhiệm vụ"
const HEADER_FORMAT := "%s · %s"
## Appended to a step that needs several landmarks (CHAPTER_1 step 4).
const PROGRESS_FORMAT := "%s (%d/%d)"
const CARD_WIDTH := 320.0
## With Cài đặt › Cỡ chữ at Lớn, for the same step on one line.
const CARD_WIDTH_LARGE := 384.0
const CARD_HEIGHT := 32.0
## The widest quest step on the chip: with its key hint the chip stays clear of the clock on the right.
const CHIP_TEXT_WIDTH := 190.0
const CUT := "…"
const DAILY_CHIP := "Hôm nay %d/%d"
## How the folded chip opens, after its text (HUD-01): Tab on a keyboard, a tap on a touch screen.
const CHIP_KEY_HINT := "%s · Tab"
const CHIP_TOUCH_HINT := "%s · chạm để mở"
## The padding of the rows: the open card, and the folded chip.
const CARD_ROWS := &"HudCardRows"
const CHIP_ROWS := &"HudFoldRows"
## The daily card: its first row, and its headline with how many are done.
const DAILY_META := "%s · Thử thách hôm nay"
const DAILY_TITLE := "Đã xong %d/%d"
const DAILY_ROW := "%s (%d/%d)"
const DAILY_DONE_ROW := "%s · Xong"
## One short beat. The step row swaps palette colors instead of fading (no alpha, UI_STYLE §1).
const FLASH_SECONDS := 0.25
## Ink text for the step row while it flashes: text on #e5ac69 is #222034 (UI_STYLE §2).
const FLASH_LABEL := &"UiInkLabel"
## The tracker answers a click (Tab does the same).
const CLICK_TOOLTIP := "Bấm hoặc nhấn Tab để mở/gấp"

## The period of the day in the card's first row. In the shell the clock sets it (set_period); alone it keeps this.
@export var period: String = "Sáng":
	set(value):
		period = value
		if _quest != null and _tracker != null and _tracker.current_objective(_quest) != null:
			_show_objective(_quest)
		elif _showing_daily:
			_show_daily_text()
		elif _lines.size() >= 3:
			_lines[0] = META_FORMAT % period
			_show_lines()
## How long the card stays open by itself after a quest change.
@export var peek_seconds: float = 4.0
## The visible card rows, joined by newlines.
@export_multiline var text: String:
	get:
		return "\n".join(_lines)
	set(value):
		_lines = value.split("\n")
		_show_lines()

var view: View = View.HIDDEN:
	set(value):
		view = value
		_show_lines()
		view_changed.emit()
var _tracker: QuestTracker
var _quest: QuestDefinition = null
var _lines: PackedStringArray = PackedStringArray([""])
var _pinned: bool = false
## The day's challenges ({text, progress, target, done}); empty for none.
var _daily: Array = []
## True while the card's rows are the daily challenges.
var _showing_daily: bool = false
var _suppressed: bool = false
## An open quest card does not fold by itself (hold_open).
var _held_open: bool = false
var _touch_enabled: bool = false
var _flash_tween: Tween = null
var _peek_tween: Tween = null

@onready var _frame: PanelContainer = $Frame
@onready var _meta: Label = %Meta
@onready var _title: Label = %Title
@onready var _step: Label = %Step
@onready var _flash: ColorRect = %Flash
@onready var _chip: Control = %Chip
@onready var _chip_label: Label = %Chip.get_node(^"Label")


func _ready() -> void:
	hide()
	gui_input.connect(_on_hud_gui_input)
	_chip.gui_input.connect(_on_hud_gui_input)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = CLICK_TOOLTIP
	_show_lines()


## The text at the size chosen in Cài đặt (UiTextSize), now and after it changes.
func fit_text() -> void:
	UiTextSize.fit(self)
	_show_lines()


## Touch mode: the chip says to tap it instead of Tab (a tap pins or folds the card everywhere, Figma A28).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	_show_lines()


## A tap, or a click on the desktop too (UX audit 2026-12-02), folds or opens the card.
func _on_hud_gui_input(event: InputEvent) -> void:
	if view == View.HIDDEN or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var tapped := event is InputEventScreenTouch and event.is_pressed()
	var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
	if (tapped or clicked) and toggle():
		accept_event()


## The compact chip keeps its visual size and accepts touches below it as well.
func _has_point(point: Vector2) -> bool:
	var hit_size := size
	if _touch_enabled and view == View.CHIP:
		hit_size.y = maxf(hit_size.y, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)
	return Rect2(Vector2.ZERO, hit_size).has_point(point)


func bind(tracker: QuestTracker) -> void:
	_tracker = tracker
	_tracker.quest_started.connect(_on_started)
	_tracker.quest_updated.connect(_on_updated)
	_tracker.quest_completed.connect(_on_completed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_quest") and toggle():
		get_viewport().set_input_as_handled()


## Shows the current quest at once, as when it starts (after loading a save, when no quest signal fires). With no
## quest left to do (the loaded progress finished them), the card of the quest that started by itself goes away; the
## "Hoàn thành" line of a quest just finished here keeps its time, however fast the server's progress arrives.
func show_current() -> void:
	for quest in _tracker.quests():
		if _tracker.current_objective(quest) != null:
			_on_started(quest)
			return
	if _completion_shown():
		return
	_stop_peek()
	_set_flash(false)
	_quest = null
	_pinned = false
	if _daily.is_empty():
		view = View.HIDDEN
	else:
		_show_daily_text()
		view = View.CHIP


## The day's challenges (ServerDaily.state's `challenges`): they fill the card while no quest is left to do. The card
## opens for a moment when they first arrive and when one more is finished; an empty list takes them away.
func show_daily(challenges: Array) -> void:
	var first := _daily.is_empty()
	var more_done := _count_done(challenges) > _count_done(_daily)
	_daily = challenges
	if has_active_quest() or _completion_shown():
		return  # a quest, or its "Hoàn thành" line, has the card; the challenges follow it
	if _daily.is_empty():
		_stop_peek()
		_showing_daily = false
		_pinned = false
		view = View.HIDDEN
		return
	_show_daily_text()
	if first or more_done:
		_peek()
	elif view == View.HIDDEN:
		view = View.CHIP
	if more_done and not first:
		_set_flash(true)
		_flash_tween = create_tween()
		_flash_tween.tween_interval(FLASH_SECONDS)
		_flash_tween.tween_callback(_set_flash.bind(false))


func _show_daily_text() -> void:
	_showing_daily = true
	var rows := PackedStringArray()
	for challenge: Dictionary in _daily:
		rows.append(DAILY_DONE_ROW % str(challenge.text) if bool(challenge.done)
				else DAILY_ROW % [str(challenge.text), int(challenge.progress), int(challenge.target)])
	text = "%s\n%s\n%s" % [DAILY_META % period, DAILY_TITLE % [_count_done(_daily), _daily.size()], "\n".join(rows)]


static func _count_done(challenges: Array) -> int:
	return challenges.filter(func(challenge: Dictionary) -> bool: return bool(challenge.done)).size()


## The period of the day for the card's first row; the shell's clock sends it (ClockPanel.period_changed).
func set_period(value: String) -> void:
	period = value


## A new player's first steps: while on, the quest card stays open instead of folding after `peek_seconds`; turned off,
## an open card folds after its usual time.
func hold_open(on: bool) -> void:
	if on == _held_open:
		return
	_held_open = on
	if not on and view == View.CARD and not _pinned and _peek_tween == null:
		_peek()


## The "Hoàn thành" line is on the card and its time is not over.
func _completion_shown() -> bool:
	return _quest == null and _peek_tween != null and not _showing_daily


## Tab: pins the card open, or folds it to the chip. Returns false when there is nothing to show.
func toggle() -> bool:
	if _suppressed or not (has_active_quest() or _showing_daily):
		return false
	_stop_peek()
	_pinned = view != View.CARD
	view = View.CARD if _pinned else View.CHIP
	return true


## Hides the whole tracker while another overlay holds the controls; the view is kept for later.
func set_suppressed(on: bool) -> void:
	_suppressed = on
	_show_lines()


func has_active_quest() -> bool:
	if _tracker == null:
		return false
	for quest in _tracker.quests():
		if _tracker.current_objective(quest) != null:
			return true
	return false


func _on_started(quest: QuestDefinition) -> void:
	_show_objective(quest)
	_peek()


func _on_updated(quest: QuestDefinition, _step_index: int) -> void:
	_show_objective(quest)
	_peek()
	_set_flash(true)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(FLASH_SECONDS)
	_flash_tween.tween_callback(_set_flash.bind(false))


func _on_completed(quest: QuestDefinition) -> void:
	_set_flash(false)
	_quest = null
	_pinned = false
	_showing_daily = false
	text = "Hoàn thành: %s" % quest.title
	_peek()


func _show_objective(quest: QuestDefinition) -> void:
	_quest = quest
	_showing_daily = false
	var objective := _tracker.current_objective(quest)
	text = "%s\n%s" % [HEADER_FORMAT % [period, quest.title], step_text(objective) if objective else ""]


## The step row: the description, with the progress when the step needs several landmarks.
func step_text(objective: QuestObjective) -> String:
	if objective.required_count <= 1:
		return objective.description
	return PROGRESS_FORMAT % [objective.description, _tracker.progress(objective), objective.required_count]


## Opens the card for `peek_seconds`, then folds it to the chip (or hides it when no quest is left).
func _peek() -> void:
	_stop_peek()
	view = View.CARD
	if _pinned or (_held_open and has_active_quest()):
		return
	_peek_tween = create_tween()
	_peek_tween.tween_interval(peek_seconds)
	_peek_tween.tween_callback(_end_peek)


func _end_peek() -> void:
	_peek_tween = null
	if has_active_quest():
		view = View.CHIP
	elif _daily.is_empty():
		view = View.HIDDEN
	else:
		# The quests are done (or their "Hoàn thành" line has shown): the day's challenges take the card.
		_show_daily_text()
		view = View.CHIP


func _stop_peek() -> void:
	if _peek_tween != null:
		_peek_tween.kill()
		_peek_tween = null


## The folded chip: the current step, or the day's challenges done, then how to open it in the current input mode.
func chip_text() -> String:
	var what := DAILY_CHIP % [_count_done(_daily), _daily.size()] if _showing_daily else _cut(_lines[-1])
	return (CHIP_TOUCH_HINT if _touch_enabled else CHIP_KEY_HINT) % what


## `line`, cut with "…" when it is wider than CHIP_TEXT_WIDTH in the chip's font.
func _cut(line: String) -> String:
	var font := _chip_label.get_theme_font(&"font")
	var font_size := _chip_label.get_theme_font_size(&"font_size")
	if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= CHIP_TEXT_WIDTH:
		return line
	var kept := line
	while not kept.is_empty() and font.get_string_size(kept + CUT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > CHIP_TEXT_WIDTH:
		kept = kept.left(-1)
	return kept.strip_edges() + CUT


func _show_lines() -> void:
	if not is_node_ready():
		return
	var chip := view == View.CHIP
	_chip.visible = chip
	_frame.theme_type_variation = CHIP_ROWS if chip else CARD_ROWS
	_chip_label.text = chip_text()
	var tap_filter := Control.MOUSE_FILTER_STOP if view != View.HIDDEN else Control.MOUSE_FILTER_IGNORE
	mouse_filter = tap_filter
	_chip.mouse_filter = tap_filter
	var count := _lines.size()
	_meta.visible = not chip and count >= 2
	_meta.text = _lines[0] if count >= 2 else ""
	_title.visible = not chip and count != 2
	_title.text = _lines[1] if count >= 3 else (_lines[0] if count == 1 else "")
	_step.visible = not chip and count >= 2
	_step.text = "\n".join(_lines.slice(2 if count >= 3 else 1)) if count >= 2 else ""
	# The card keeps its width (and grows downward with its rows); the chip shrinks to its content.
	offset_right = offset_left + (0.0 if chip else CARD_WIDTH_LARGE if UiTextSize.large else CARD_WIDTH)
	offset_bottom = offset_top + (0.0 if chip else CARD_HEIGHT)
	# Previews set `text` and call show() themselves; only a tracker-driven HUD manages its own visibility.
	if _tracker != null:
		visible = view != View.HIDDEN and not _suppressed


func _set_flash(on: bool) -> void:
	if _flash_tween != null:
		_flash_tween.kill()
		_flash_tween = null
	_flash.visible = on
	_step.theme_type_variation = FLASH_LABEL if on else &""
