class_name PianoMailbox
extends Control
## The lists of the melody mailbox (PD-096): the letters one received, or the friends to send the melody just recorded to.
## One button per row; Về (Esc) goes back. A view only: PianoWiring listens.

## The id of a letter (show_letters) or of a friend's account (show_friends).
signal chosen(id: int)
signal back_requested

const ROW_HEIGHT := 33.0
const LETTERS_TITLE := "Hộp thư giai điệu"
const FRIENDS_TITLE := "Gửi cho ai?"
const NO_LETTERS := "Chưa có giai điệu nào. Về Đàn tự do, bấm Ghi rồi gửi cho một người bạn."
const NO_FRIENDS := "Bạn chưa có bạn bè nào. Kết bạn ở tab Bạn bè."
const NEW_FORMAT := "Mới · %s"
const LETTER_FORMAT := "%s · %s"
const REPLY_FORMAT := "%s đáp bạn · %s"

## Which list is shown.
var shows_letters: bool = true
var _touch_enabled: bool = false
var _scrolled: bool = false

@onready var _rows: VBoxContainer = %List
@onready var _status: Label = %Status


func _ready() -> void:
	(%Back as Button).pressed.connect(back_requested.emit)
	var scroll := get_node_or_null("Card/Rows/Scroll") as ScrollContainer
	if scroll != null:
		scroll.scroll_started.connect(func() -> void: _scrolled = true)


func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	for child in _rows.get_children():
		TouchUi.apply_min_height(child as Control, on)
	TouchUi.apply_min_height(%Back as Control, on)


## `letters` as PianoMailWiring keeps them.
func show_letters(letters: Array[Dictionary]) -> void:
	shows_letters = true
	(%Heading as Label).text = LETTERS_TITLE
	var rows: Array[Array] = []
	for letter in letters:
		var text: String = (REPLY_FORMAT if letter.reply else LETTER_FORMAT) % [letter.name, PianoLetter.age_text(letter.age)]
		rows.append([int(letter.id), text if letter.heard else NEW_FORMAT % text, not letter.heard])
	_fill(rows, NO_LETTERS)


func show_friends(friends: Array[Dictionary]) -> void:
	shows_letters = false
	(%Heading as Label).text = FRIENDS_TITLE
	var rows: Array[Array] = []
	for friend in friends:
		rows.append([int(friend.id), str(friend.name), false])
	_fill(rows, NO_FRIENDS)


## A line under the list: the answer to a letter sent.
func show_status(text: String) -> void:
	_status.text = text


func focus_default() -> void:
	((_rows.get_child(0) if _rows.get_child_count() > 0 else %Back) as Control).grab_focus()


## `rows`: [id, text, highlighted]. The focused row (by its id) keeps the focus when the list comes again.
func _fill(rows: Array[Array], empty: String) -> void:
	# The focus stays on the row of the same id, wherever it is now; when that row is gone it goes to Quay lại, never
	# to another row (Enter would choose somebody else).
	var focused := 0
	var had_focus := false
	for child in _rows.get_children():
		if (child as Control).has_focus():
			focused = int(child.get_meta(&"row_id", 0))
			had_focus = true
		_rows.remove_child(child)
		child.queue_free()
	var keep: Button = null
	for row in rows:
		var button := Button.new()
		button.set_meta(&"row_id", int(row[0]))
		if had_focus and int(row[0]) == focused:
			keep = button
		button.text = row[1]
		button.clip_text = true
		button.custom_minimum_size = Vector2(0, ROW_HEIGHT)
		button.mouse_filter = MOUSE_FILTER_PASS
		TouchUi.apply_min_height(button, _touch_enabled)
		button.theme_type_variation = &"OnlinePrimary" if row[2] else &"OnlineButton"
		button.button_down.connect(func() -> void: _scrolled = false)
		button.pressed.connect(func() -> void:
			if not _scrolled:
				chosen.emit(int(row[0])))
		_rows.add_child(button)
	(%Empty as Label).text = empty
	(%Empty as Label).visible = rows.is_empty()
	if had_focus:
		var target: Control = keep if keep != null else (%Back as Control)
		target.grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
