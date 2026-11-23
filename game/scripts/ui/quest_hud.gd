class_name QuestHud
extends PanelContainer
## The quest tracker in the top-left corner. Observes QuestTracker; owns no quest state.
##
## Three views (progressive disclosure):
## - CARD: "<period> · <quest>" and the current step. It shows by itself when a quest starts, a step changes or a
##   quest completes, then folds back after `peek_seconds` (4 s). Tab (`toggle_quest`) pins it open or folds it.
## - CHIP: a small "[Tab] Nhiệm vụ" reminder while a quest is active and the card is folded.
## - HIDDEN: no active quest.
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
## One short beat. The step row swaps palette colors instead of fading (no alpha, UI_STYLE §1).
const FLASH_SECONDS := 0.25
## Ink text for the step row while it flashes: text on #e5ac69 is #222034 (UI_STYLE §2).
const FLASH_LABEL := &"UiInkLabel"

## The period of the day in the card's first row. In the shell the clock sets it (set_period); alone it keeps this.
@export var period: String = "Sáng":
	set(value):
		period = value
		if _quest != null and _tracker != null and _tracker.current_objective(_quest) != null:
			_show_objective(_quest)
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
var _suppressed: bool = false
var _flash_tween: Tween = null
var _peek_tween: Tween = null

@onready var _meta: Label = %Meta
@onready var _title: Label = %Title
@onready var _step: Label = %Step
@onready var _flash: ColorRect = %Flash
@onready var _chip: Control = %Chip


func _ready() -> void:
	hide()
	_show_lines()


func bind(tracker: QuestTracker) -> void:
	_tracker = tracker
	_tracker.quest_started.connect(_on_started)
	_tracker.quest_updated.connect(_on_updated)
	_tracker.quest_completed.connect(_on_completed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_quest") and toggle():
		get_viewport().set_input_as_handled()


## Shows the current quest at once, as when it starts (after loading a save, when no quest signal fires). With no
## quest left to do (the loaded progress finished them), the card of the quest that started by itself goes away.
func show_current() -> void:
	for quest in _tracker.quests():
		if _tracker.current_objective(quest) != null:
			_on_started(quest)
			return
	_stop_peek()
	_set_flash(false)
	_quest = null
	_pinned = false
	view = View.HIDDEN


## The period of the day for the card's first row; the shell's clock sends it (ClockPanel.period_changed).
func set_period(value: String) -> void:
	period = value


## Tab: pins the card open, or folds it to the chip. Returns false when there is nothing to show.
func toggle() -> bool:
	if _suppressed or not has_active_quest():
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
	text = "Hoàn thành: %s" % quest.title
	_peek()


func _show_objective(quest: QuestDefinition) -> void:
	_quest = quest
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
	if _pinned:
		return
	_peek_tween = create_tween()
	_peek_tween.tween_interval(peek_seconds)
	_peek_tween.tween_callback(_end_peek)


func _end_peek() -> void:
	_peek_tween = null
	view = View.CHIP if has_active_quest() else View.HIDDEN


func _stop_peek() -> void:
	if _peek_tween != null:
		_peek_tween.kill()
		_peek_tween = null


func _show_lines() -> void:
	if not is_node_ready():
		return
	var chip := view == View.CHIP
	_chip.visible = chip
	var count := _lines.size()
	_meta.visible = not chip and count >= 2
	_meta.text = _lines[0] if count >= 2 else ""
	_title.visible = not chip and count != 2
	_title.text = _lines[1] if count >= 3 else (_lines[0] if count == 1 else "")
	_step.visible = not chip and count >= 2
	_step.text = "\n".join(_lines.slice(2 if count >= 3 else 1)) if count >= 2 else ""
	# The card keeps its 320 px width; the chip shrinks to its content.
	offset_right = offset_left + (0.0 if chip else CARD_WIDTH)
	# Previews set `text` and call show() themselves; only a tracker-driven HUD manages its own visibility.
	if _tracker != null:
		visible = view != View.HIDDEN and not _suppressed


func _set_flash(on: bool) -> void:
	if _flash_tween != null:
		_flash_tween.kill()
		_flash_tween = null
	_flash.visible = on
	_step.theme_type_variation = FLASH_LABEL if on else &""
