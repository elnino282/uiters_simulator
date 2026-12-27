class_name BadmintonLessonMenu
extends Control
## Lesson picker opened from Tập trả cầu on both badminton courts. Lets players choose any of the three offline
## practice lessons in any order, or go back to the court's mode menu.

signal lesson_chosen(lesson_id: int)
signal back_requested

const LESSON_BUTTONS: Array[NodePath] = [^"%Lesson1", ^"%Lesson2", ^"%Lesson3"]
const LESSON_3_DESC_PC := "Giữ hướng rồi bấm Shift để cứu cầu thấp"
const LESSON_3_DESC_TOUCH := "Giữ hướng rồi bấm Trượt để cứu cầu thấp"


func _ready() -> void:
	(%Back as Button).pressed.connect(back_requested.emit)
	for i in LESSON_BUTTONS.size():
		(get_node(LESSON_BUTTONS[i]) as Button).pressed.connect(lesson_chosen.emit.bind(i))


func set_touch_enabled(on: bool) -> void:
	TouchUi.apply_back_panel(get_node_or_null("BackPanel") as Control,
			get_node_or_null("BackPanel/Row/EscKey") as Control,
			get_node_or_null("BackPanel/Row/BackLabel") as Label, on)
	($Cards as Control).theme_type_variation = &"UiVStackTight" if on else &"UiVStackLoose"
	for path: NodePath in LESSON_BUTTONS:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)
	var line3 := get_node_or_null("Cards/Lesson3Card/Row/Text/Line1") as Label
	if line3 != null:
		line3.text = LESSON_3_DESC_TOUCH if on else LESSON_3_DESC_PC


func focus_default() -> void:
	(%Lesson1 as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
