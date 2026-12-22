class_name DialogueRunner
extends RefCounted
## Pure dialogue progress: one conversation at a time. No nodes, no input, no UI.
## Lines with flag conditions (DialogueLine.requires_flags / blocks_flags) are filtered against the
## injected GameState when a conversation starts, and lines with a DialogueCondition against what NpcMemory knows of the
## player; lines without conditions always play. A DialogueData with `one_at_a_time` plays a single one of them.
## Observers (DialogueBox, GameplayRoot) react to its signals (PD-001).
## A line with `choices` waits for choose(): advance() does nothing until one is picked, and the chosen reply lines
## are inserted right after it (one level deep), so `index`/`count` refer to the list including the reply.

signal started(subject_id: StringName)
signal line_started(line: DialogueLine, index: int, count: int)
signal finished(subject_id: StringName)
signal choices_offered(choices: Array[DialogueChoice])
signal choice_made(index: int, choice: DialogueChoice)

## Read-only source of flag values. Null = every flag reads as false.
var state: GameState
## What the NPCs know and remember of the player. On its own it lasts for the session; the shell feeds it and keeps it.
var memory := NpcMemory.new()
var _lines: Array[DialogueLine] = []
var _index: int = -1
var _subject_id: StringName = &""
## True once the current line's choice has been made (or it has none).
var _chosen: bool = false


func _init(game_state: GameState = null) -> void:
	state = game_state


func is_active() -> bool:
	return not _lines.is_empty()


func subject_id() -> StringName:
	return _subject_id


func current_line() -> DialogueLine:
	return _lines[_index] if is_active() else null


## The answers the current line is waiting for, or empty.
func current_choices() -> Array[DialogueChoice]:
	var line := current_line()
	if line == null or _chosen:
		return [] as Array[DialogueChoice]
	return line.choices


## Picks answer `index` of the current line: its reply plays next. Returns false (and changes nothing) when the
## line has no pending choices or the index is out of range.
func choose(index: int) -> bool:
	var choices := current_choices()
	if index < 0 or index >= choices.size():
		return false
	var choice := choices[index]
	_chosen = true
	var speaker := current_line().speaker
	for offset in choice.reply.size():
		var line := DialogueLine.new()
		line.speaker = speaker
		line.text = choice.reply[offset]
		_lines.insert(_index + 1 + offset, line)
	choice_made.emit(index, choice)
	advance()
	return true


## The lines of `data` whose conditions hold right now for a talk with `subject`, in authored order. `data` is not changed.
func available_lines(data: DialogueData, subject: StringName = &"") -> Array[DialogueLine]:
	return _fitting(data, memory.facts_for(subject))


func _fitting(data: DialogueData, facts: DialogueFacts) -> Array[DialogueLine]:
	var result: Array[DialogueLine] = []
	if data == null:
		return result
	for line in data.lines:
		if line != null and _passes(line, facts):
			result.append(line)
	return result


## Starts a conversation. Returns false (and changes nothing) if one is running or no line applies.
func start(data: DialogueData, subject: StringName) -> bool:
	if is_active():
		return false
	var facts := memory.facts_for(subject)
	var lines := _fitting(data, facts)
	if lines.is_empty():
		return false
	var heard: Array[int] = []
	if data.one_at_a_time:
		var keys: Array[int] = []
		for line in lines:
			keys.append(facts.key(line.text))
		var next := memory.pick(subject, keys)
		lines = [lines[next]]
		heard = [keys[next]]
	memory.note_talk(subject, heard)
	for i in lines.size():
		lines[i] = facts.spoken(lines[i])
	_lines = lines
	_subject_id = subject
	_index = 0
	started.emit(subject)
	_begin_line()
	return true


## Shows the next line, or finishes after the last one. Waits while the current line's choice is pending.
func advance() -> void:
	if not is_active() or not current_choices().is_empty():
		return
	_index += 1
	if _index < _lines.size():
		_begin_line()
		return
	var subject := _subject_id
	_lines = []
	_index = -1
	_subject_id = &""
	finished.emit(subject)


func _begin_line() -> void:
	_chosen = current_line().choices.is_empty()
	line_started.emit(current_line(), _index, _lines.size())
	if not _chosen:
		choices_offered.emit(current_line().choices)


func _passes(line: DialogueLine, facts: DialogueFacts) -> bool:
	if line.condition != null and not line.condition.fits(facts):
		return false
	if facts.fill(line.text).is_empty() and not line.text.is_empty():
		return false
	for flag in line.requires_flags:
		if not _flag(flag):
			return false
	for flag in line.blocks_flags:
		if _flag(flag):
			return false
	return true


func _flag(flag: StringName) -> bool:
	return state.has_flag(flag) if state != null else false
