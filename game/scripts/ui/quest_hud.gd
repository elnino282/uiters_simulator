class_name QuestHud
extends PanelContainer
## Shows the current quest objective. Observes QuestTracker; owns no quest state.
## Three lines are "period · Nhiệm vụ", quest and step; two are quest and step; one is a single headline.

const META_FORMAT := "%s · Nhiệm vụ"
## 7 px between Labels keeps the 32 px line pitch across rows (UI_STYLE §5).
const ROW_GAP := 7
## One short beat. The step row swaps palette colors instead of fading (no alpha, UI_STYLE §1).
const FLASH_SECONDS := 0.25

## Temporary until a TimeSystem exists and drives the period of the day.
@export var period: String = "Sáng":
	set(value):
		period = value
		if _lines.size() >= 3:
			_lines[0] = META_FORMAT % period
			_show_lines()
## The visible lines, joined by newlines.
@export_multiline var text: String:
	get:
		return "\n".join(_lines)
	set(value):
		_lines = value.split("\n")
		_show_lines()
## Ink text for the step row while it flashes: text on #e5ac69 is #222034 (UI_STYLE §2).
@export var flash_label_settings: LabelSettings

var _tracker: QuestTracker
var _lines: PackedStringArray = PackedStringArray([""])
var _flash_tween: Tween = null

@onready var _rows: VBoxContainer = %Rows
@onready var _meta: Label = %Meta
@onready var _title: Label = %Title
@onready var _step: Label = %Step
@onready var _flash: ColorRect = %Flash


func _ready() -> void:
	hide()
	_rows.add_theme_constant_override(&"separation", ROW_GAP)
	_show_lines()


func bind(tracker: QuestTracker) -> void:
	_tracker = tracker
	_tracker.quest_started.connect(_show_objective)
	_tracker.quest_updated.connect(_on_updated)
	_tracker.quest_completed.connect(_on_completed)


func _on_updated(quest: QuestDefinition, _step_index: int) -> void:
	_show_objective(quest)
	_set_flash(true)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(FLASH_SECONDS)
	_flash_tween.tween_callback(_set_flash.bind(false))


func _on_completed(quest: QuestDefinition) -> void:
	_set_flash(false)
	text = "Hoàn thành: %s" % quest.title
	show()


func _show_objective(quest: QuestDefinition) -> void:
	var objective := _tracker.current_objective(quest)
	text = "%s\n%s\n%s" % [META_FORMAT % period, quest.title, objective.description if objective else ""]
	show()


func _show_lines() -> void:
	if not is_node_ready():
		return
	var has_meta := _lines.size() >= 3
	var body := _lines.slice(1 if has_meta else 0)
	_meta.visible = has_meta
	_meta.text = _lines[0] if has_meta else ""
	_title.text = body[0]
	_step.visible = body.size() > 1
	_step.text = "\n".join(body.slice(1))


func _set_flash(on: bool) -> void:
	if _flash_tween != null:
		_flash_tween.kill()
		_flash_tween = null
	_flash.visible = on
	_step.label_settings = flash_label_settings if on else null
