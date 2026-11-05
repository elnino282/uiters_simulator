class_name DialogueBox
extends PanelContainer
## Renders a DialogueRunner's lines and turns `interact` / `ui_accept` into advance().
## Observes the runner; owns no dialogue state. Pages, typing and the blinking marker are display state.
## A press finishes the typing, the next one turns the page, and only the last page advances the runner.

## At most this many lines show at once; a longer line is split into pages (docs/art/UI_STYLE.md).
const MAX_LINES := 3
const PORTRAIT_GAP := 4.0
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
var _typing: bool = false
var _typed: float = 0.0
var _lock_left: float = 0.0
var _blink_time: float = 0.0
@onready var _frame: PanelContainer = $Frame
@onready var _speaker: Label = %Speaker
@onready var _text: Label = %Text
@onready var _cursor: Control = %Cursor
@onready var _portrait: TextureRect = %Portrait


func _ready() -> void:
	hide()
	_text.max_lines_visible = MAX_LINES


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
	_text.custom_minimum_size.x = _text_width() if _portrait.visible else 0.0
	if _is_open():
		_start_text()


func is_typing() -> bool:
	return _typing


func is_input_locked() -> bool:
	return _lock_left > 0.0


func _process(delta: float) -> void:
	if not _is_open():
		return
	_lock_left = maxf(_lock_left - delta, 0.0)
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
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if is_input_locked():
			return
		if _typing:
			_finish_page()
		elif _page + 2 < _page_bounds.size():
			_show_page(_page + 1)
		else:
			_runner.advance()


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
	hide()


func _start_text() -> void:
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
	_cursor.show()


func _paginate() -> PackedInt32Array:
	var paragraph := TextParagraph.new()
	paragraph.break_flags = WRAP_FLAGS
	paragraph.width = _text_width()
	paragraph.add_string(_text.text, _text.get_theme_font(&"font"), _text.get_theme_font_size(&"font_size"))
	var bounds := PackedInt32Array()
	for line in range(0, paragraph.get_line_count(), MAX_LINES):
		bounds.append(paragraph.get_line_range(line).x)
	bounds.append(_text.text.length())
	return bounds


## Measured from the box, not from %Text: a hidden box has not laid out its children yet.
func _text_width() -> float:
	var width := size.x - get_theme_stylebox(&"panel").get_minimum_size().x \
			- _frame.get_theme_stylebox(&"panel").get_minimum_size().x
	return width - _portrait.custom_minimum_size.x - PORTRAIT_GAP if _portrait.visible else width
