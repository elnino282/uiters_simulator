class_name JournalSlot
extends HBoxContainer
## One entry of a Sổ tay page. Starts undiscovered ("???"); renders what it is given, owns no progress.
## Album slots are focusable (JournalScreen turns that on): the focused slot gets the highlight colour with ink text
## (UI_STYLE §2) and the album card shows it.

const HIGHLIGHT := Color("e5ac69")

var _done: bool = false

@onready var _check: UiCheckMark = %Check
@onready var _title: Label = %Title


func _ready() -> void:
	focus_entered.connect(_restyle)
	focus_exited.connect(_restyle)
	mouse_entered.connect(func() -> void:
		if focus_mode != FOCUS_NONE:
			grab_focus())


func show_entry(title: String, done: bool) -> void:
	_title.text = title
	_done = done
	_check.checked = done
	_restyle()


func _restyle() -> void:
	if has_focus():
		_title.theme_type_variation = &"UiInkLabel"
	else:
		_title.theme_type_variation = &"" if _done or _title.text != "???" else &"UiMetaLabel"
	queue_redraw()


func _draw() -> void:
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size), HIGHLIGHT)
