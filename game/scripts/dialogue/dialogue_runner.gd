class_name DialogueRunner
extends RefCounted
## Pure dialogue progress: one conversation at a time. No nodes, no input, no UI.
## Lines with flag conditions (DialogueLine.requires_flags / blocks_flags) are filtered against the
## injected GameState when a conversation starts; lines without conditions always play.
## Observers (DialogueBox, GameplayRoot) react to its signals (PD-001).

signal started(subject_id: StringName)
signal line_started(line: DialogueLine, index: int, count: int)
signal finished(subject_id: StringName)

## Read-only source of flag values. Null = every flag reads as false.
var state: GameState
var _lines: Array[DialogueLine] = []
var _index: int = -1
var _subject_id: StringName = &""


func _init(game_state: GameState = null) -> void:
	state = game_state


func is_active() -> bool:
	return not _lines.is_empty()


func subject_id() -> StringName:
	return _subject_id


func current_line() -> DialogueLine:
	return _lines[_index] if is_active() else null


## The lines of `data` whose conditions hold right now, in authored order. `data` is not changed.
func available_lines(data: DialogueData) -> Array[DialogueLine]:
	var result: Array[DialogueLine] = []
	if data == null:
		return result
	for line in data.lines:
		if line != null and _passes(line):
			result.append(line)
	return result


## Starts a conversation. Returns false (and changes nothing) if one is running or no line applies.
func start(data: DialogueData, subject: StringName) -> bool:
	if is_active():
		return false
	var lines := available_lines(data)
	if lines.is_empty():
		return false
	_lines = lines
	_subject_id = subject
	_index = 0
	started.emit(subject)
	line_started.emit(current_line(), _index, _lines.size())
	return true


## Shows the next line, or finishes after the last one.
func advance() -> void:
	if not is_active():
		return
	_index += 1
	if _index < _lines.size():
		line_started.emit(current_line(), _index, _lines.size())
		return
	var subject := _subject_id
	_lines = []
	_index = -1
	_subject_id = &""
	finished.emit(subject)


func _passes(line: DialogueLine) -> bool:
	for flag in line.requires_flags:
		if not _flag(flag):
			return false
	for flag in line.blocks_flags:
		if _flag(flag):
			return false
	return true


func _flag(flag: StringName) -> bool:
	return state.has_flag(flag) if state != null else false
