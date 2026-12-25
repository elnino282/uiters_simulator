class_name DialogueBox
extends PanelContainer
## Renders a DialogueRunner's lines and turns `interact` / `ui_accept` into advance().
## Observes the runner; owns no dialogue state. Pages, typing and the blinking marker are display state.
## A press finishes the typing, the next one turns the page, and only the last page advances the runner.
## A line with choices (DialogueChoice) opens a menu above the box once its last page is read: the buttons arm after
## CHOICE_QUIET_SECONDS without a press, so a burst of E, clicks or taps cannot pick one unseen; ↑/↓ move, E/Enter or
## a click picks, and the runner plays the chosen reply.

## At most this many lines show at once; a longer line is split into pages (docs/art/UI_STYLE.md).
const MAX_LINES := 3
const PORTRAIT_GAP := 4.0
## The choice menu takes no pick until this long has passed without a press: longer than the pause between two presses of
## someone skimming the lines, shorter than it takes to read the choices.
const CHOICE_QUIET_SECONDS := 0.4
## Choice buttons: one row of the 16 px body text (G2f); 44 px on touch (A10).
const CHOICE_SIZE := Vector2(288, 24)
const CHOICE_SIZE_TOUCH := Vector2(288, 44)
## The rows are this much wider with Cài đặt › Cỡ chữ at Lớn.
const CHOICE_WIDTH_LARGE := 344.0
## How Label wraps with AUTOWRAP_WORD_SMART, so pages break exactly where the text does.
const WRAP_FLAGS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE \
		| TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES

## Typing speed in characters per second; 0 shows each page at once.
@export_range(0.0, 240.0, 1.0) var chars_per_second: float = 40.0
## Presses are ignored this long after a page starts or finishes, so a burst cannot skip unread text.
@export_range(0.0, 1.0, 0.01) var input_lock_seconds: float = 0.15
## Seconds per blink phase of the marker; 0 keeps it steady.
@export_range(0.0, 2.0, 0.05) var cursor_blink_seconds: float = 0.4

var _runner: DialogueRunner
## Character offset where each page starts, then the length of the text.
var _page_bounds := PackedInt32Array()
var _page: int = 0
## The text width the pages were split for.
var _wrap_width: float = 0.0
var _typing: bool = false
var _typed: float = 0.0
var _lock_left: float = 0.0
var _blink_time: float = 0.0
## The choice menu takes presses only once armed (after CHOICE_QUIET_SECONDS); the focused row survives a pause.
var _choices_armed: bool = false
var _choice_focus: int = 0
var _touch_enabled: bool = false
@onready var _frame: PanelContainer = $Frame
@onready var _speaker: Label = %Speaker
@onready var _text: Label = %Text
@onready var _cursor: Control = %Cursor
@onready var _portrait: TextureRect = %Portrait
@onready var _choices: Control = %Choices
@onready var _choice_list: VBoxContainer = %ChoiceList


func _ready() -> void:
	hide()
	_text.max_lines_visible = MAX_LINES
	get_viewport().size_changed.connect(_refit)


## The text at the size chosen in Cài đặt (UiTextSize); the next line is split into pages for it.
func fit_text() -> void:
	UiTextSize.fit(self)


func _choice_size() -> Vector2:
	var row := CHOICE_SIZE_TOUCH if _touch_enabled else CHOICE_SIZE
	return Vector2(CHOICE_WIDTH_LARGE, row.y) if UiTextSize.large else row


func bind(runner: DialogueRunner) -> void:
	_runner = runner
	_runner.line_started.connect(_on_line_started)
	_runner.finished.connect(_on_finished)


## Shows `texture` beside the text, or hides the portrait for null. It stays until changed.
## During a conversation the current line is wrapped again and restarts.
func set_portrait(texture: Texture2D) -> void:
	_portrait.texture = texture
	_portrait.visible = texture != null
	_text.size_flags_horizontal = Control.SIZE_SHRINK_END if _portrait.visible else Control.SIZE_FILL
	if _is_open():
		_start_text()


## A talk starts in the wide campus view, which becomes the 640x360 stage once the dialogue has the controls (PD-069).
func _refit() -> void:
	if _is_open() and not is_equal_approx(_text_width(), _wrap_width):
		_start_text()


func is_typing() -> bool:
	return _typing


func is_input_locked() -> bool:
	return _lock_left > 0.0


func is_choosing() -> bool:
	return _choices.visible


## The choice buttons, in order (for previews and tests).
func choice_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for child in _choice_list.get_children():
		buttons.append(child as Button)
	return buttons


func _notification(what: int) -> void:
	# The pause menu takes focus; coming back re-arms the menu after a fresh lock, so the key that closed the
	# pause menu cannot pick a choice.
	if what == NOTIFICATION_UNPAUSED and is_node_ready() and _choices.visible:
		_disarm_choices()


func _process(delta: float) -> void:
	if not _is_open():
		return
	_lock_left = maxf(_lock_left - delta, 0.0)
	if _choices.visible:
		if not _choices_armed and not is_input_locked():
			_arm_choices()
		return
	if _typing:
		_typed += chars_per_second * delta
		var shown := _page_bounds[_page] + int(_typed)
		if shown >= _page_bounds[_page + 1]:
			_finish_page()
		else:
			_text.visible_characters = shown
	elif cursor_blink_seconds > 0.0:
		_blink_time += delta
		_cursor.visible = int(_blink_time / cursor_blink_seconds) % 2 == 0


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _is_open():
		return
	var tap := (event is InputEventScreenTouch or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)) and event.is_pressed()
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept") or (tap and not _choices_armed):
		get_viewport().set_input_as_handled()
		if _choices.visible and not _choices_armed:
			_lock_left = CHOICE_QUIET_SECONDS
			return
		# A tap arrives as a touch and again as an emulated mouse click: the click is taken, but counts for nothing.
		if is_input_locked() or (tap and event.device == InputEvent.DEVICE_ID_EMULATION):
			return
		if _choices.visible:
			var focused := get_viewport().gui_get_focus_owner()
			if _choices_armed and focused is Button and _choice_list.is_ancestor_of(focused):
				(focused as Button).pressed.emit()
			return
		if _typing:
			_finish_page()
		elif _page + 2 < _page_bounds.size():
			_show_page(_page + 1)
		else:
			_runner.advance()
	elif _choices.visible and not _choices_armed and (event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down")):
		# Moving in the menu shows that the player has seen it.
		get_viewport().set_input_as_handled()
		_choice_focus += 1 if event.is_action_pressed(&"ui_down") else -1
		_arm_choices()


func _is_open() -> bool:
	return _runner != null and _runner.is_active()


func _on_line_started(line: DialogueLine, _index: int, _count: int) -> void:
	_speaker.text = line.speaker
	_text.text = line.text
	show()
	_start_text()


func _on_finished(_subject_id: StringName) -> void:
	_typing = false
	_cursor.hide()
	_close_choices()
	hide()


func _start_text() -> void:
	_wrap_width = _text_width()
	_text.custom_minimum_size.x = _wrap_width if _portrait.visible else 0.0
	_page_bounds = _paginate()
	_show_page(0)


## The whole line stays in %Text, so the wrap never changes while it types: a page is a window of
## lines_skipped / max_lines_visible, and visible_characters counts from the start of the line.
func _show_page(page: int) -> void:
	_page = page
	_text.lines_skipped = page * MAX_LINES
	_text.update_minimum_size()
	_text.visible_characters = _page_bounds[page]
	_cursor.hide()
	_typed = 0.0
	_typing = true
	_lock_left = input_lock_seconds
	if chars_per_second <= 0.0:
		_finish_page()


func _finish_page() -> void:
	_typing = false
	_text.visible_characters = -1
	_lock_left = input_lock_seconds
	_blink_time = 0.0
	var choices := _runner.current_choices() if _runner != null else ([] as Array[DialogueChoice])
	if _page + 2 >= _page_bounds.size() and not choices.is_empty():
		_open_choices(choices)
	else:
		_cursor.show()


## Builds one UiMenuButton per choice. They take no focus and no clicks until _arm_choices().
func _open_choices(choices: Array[DialogueChoice]) -> void:
	_close_choices()
	var choice_size := _choice_size()
	for i in choices.size():
		var button := UiMenuButton.new()
		button.text = choices[i].text
		button.custom_minimum_size = choice_size
		button.pressed.connect(_on_choice_pressed.bind(i))
		button.focus_entered.connect(func() -> void: _choice_focus = i)
		_choice_list.add_child(button)
	_choice_focus = 0
	_cursor.hide()
	_choices.show()
	_disarm_choices()


## Adapts choice button height (44 px on touch vs 24 px desktop, Figma A10).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	var choice_size := _choice_size()
	for button in choice_buttons():
		button.custom_minimum_size = choice_size


func _disarm_choices() -> void:
	_choices_armed = false
	_lock_left = CHOICE_QUIET_SECONDS
	for button in choice_buttons():
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _arm_choices() -> void:
	_choices_armed = true
	_lock_left = 0.0
	var buttons := choice_buttons()
	for button in buttons:
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_filter = Control.MOUSE_FILTER_STOP
	if not buttons.is_empty():
		buttons[clampi(_choice_focus, 0, buttons.size() - 1)].grab_focus()


func _close_choices() -> void:
	_choices_armed = false
	for child in _choice_list.get_children():
		_choice_list.remove_child(child)
		child.queue_free()
	_choices.hide()


func _on_choice_pressed(index: int) -> void:
	if not _choices_armed:
		return
	_close_choices()
	_runner.choose(index)


func _paginate() -> PackedInt32Array:
	var paragraph := TextParagraph.new()
	paragraph.break_flags = WRAP_FLAGS
	paragraph.width = _wrap_width
	paragraph.add_string(_text.text, _text.get_theme_font(&"font"), _text.get_theme_font_size(&"font_size"))
	var bounds := PackedInt32Array()
	for line in range(0, paragraph.get_line_count(), MAX_LINES):
		bounds.append(paragraph.get_line_range(line).x)
	bounds.append(_text.text.length())
	return bounds


## Measured from the box's place in the view: a hidden box has not laid out its children yet, and an open one can still
## be held wider by the text's old minimum width.
func _text_width() -> float:
	var width := get_parent_area_size().x * (anchor_right - anchor_left) + offset_right - offset_left \
			- get_theme_stylebox(&"panel").get_minimum_size().x - _frame.get_theme_stylebox(&"panel").get_minimum_size().x
	return width - _portrait.custom_minimum_size.x - PORTRAIT_GAP if _portrait.visible else width
