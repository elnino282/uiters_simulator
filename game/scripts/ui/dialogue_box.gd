class_name DialogueBox
extends PanelContainer
## Renders a DialogueRunner's lines and turns `interact` / `ui_accept` into advance().
## Observes the runner; owns no dialogue state.

var _runner: DialogueRunner
@onready var _speaker: Label = %Speaker
@onready var _text: Label = %Text
@onready var _hint: Label = %Hint


func _ready() -> void:
	hide()


func bind(runner: DialogueRunner) -> void:
	_runner = runner
	_runner.line_started.connect(_on_line_started)
	_runner.finished.connect(_on_finished)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _runner == null or not _runner.is_active():
		return
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_runner.advance()


func _on_line_started(line: DialogueLine, index: int, count: int) -> void:
	_speaker.text = line.speaker
	_text.text = line.text
	_hint.text = "[E] tiếp (%d/%d)" % [index + 1, count] if index + 1 < count else "[E] đóng"
	show()


func _on_finished(_subject_id: StringName) -> void:
	hide()
