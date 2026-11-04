class_name DialogueRunner
extends RefCounted
## Pure dialogue progress: one linear conversation at a time. No nodes, no input, no UI.
## Observers (DialogueBox, GameplayRoot) react to its signals (PD-001).

signal started(subject_id: StringName)
signal line_started(line: DialogueLine, index: int, count: int)
signal finished(subject_id: StringName)

var _data: DialogueData = null
var _index: int = -1
var _subject_id: StringName = &""


func is_active() -> bool:
	return _data != null


func subject_id() -> StringName:
	return _subject_id


func current_line() -> DialogueLine:
	return _data.lines[_index] if is_active() else null


## Starts a conversation. Returns false (and changes nothing) if one is running or data is empty.
func start(data: DialogueData, subject: StringName) -> bool:
	if is_active() or data == null or data.lines.is_empty():
		return false
	_data = data
	_subject_id = subject
	_index = 0
	started.emit(subject)
	line_started.emit(current_line(), _index, _data.lines.size())
	return true


## Shows the next line, or finishes after the last one.
func advance() -> void:
	if not is_active():
		return
	_index += 1
	if _index < _data.lines.size():
		line_started.emit(current_line(), _index, _data.lines.size())
		return
	var subject := _subject_id
	_data = null
	_index = -1
	_subject_id = &""
	finished.emit(subject)
