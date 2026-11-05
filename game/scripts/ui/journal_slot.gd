class_name JournalSlot
extends HBoxContainer
## One entry of a Sổ tay page. Starts undiscovered ("???"); renders what it is given, owns no progress.

@onready var _check: UiCheckMark = %Check
@onready var _title: Label = %Title


func show_entry(title: String, done: bool) -> void:
	_title.text = title
	_title.theme_type_variation = &""
	_check.checked = done
