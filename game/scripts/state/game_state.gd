class_name GameState
extends RefCounted
## All mutable gameplay state, as plain typed data (PD-008: snapshot-ready, no node references).
## Owned by GameplayRoot and passed by injection; not an autoload (PD-009 deferred).

enum QuestStatus { NOT_STARTED, ACTIVE, COMPLETED }

## Item flags that data (dialogue conditions) may refer to by name. Each one is a bool var below.
const ITEM_FLAGS: Array[StringName] = [&"has_admission_letter", &"has_student_card"]

## A new student starts with the admission letter and no student card (MVP_CAMPUS_TOUR §4).
var has_admission_letter: bool = true
var has_student_card: bool = false
var quest_status: Dictionary[StringName, QuestStatus] = {}
var quest_step: Dictionary[StringName, int] = {}
## How often each subject/location was talked to or visited, keyed by event kind then id.
var event_counts: Dictionary[StringName, Dictionary] = {}


func status_of(quest_id: StringName) -> QuestStatus:
	return quest_status.get(quest_id, QuestStatus.NOT_STARTED)


func step_of(quest_id: StringName) -> int:
	return quest_step.get(quest_id, 0)


## Reads an item flag by name. Unknown names are an authoring error and read as false.
func has_flag(flag: StringName) -> bool:
	if not ITEM_FLAGS.has(flag):
		push_error("GameState: unknown flag '%s'" % flag)
		return false
	return bool(get(flag))


func record(kind: StringName, id: StringName) -> void:
	var counts: Dictionary = event_counts.get_or_add(kind, {})
	counts[id] = int(counts.get(id, 0)) + 1


func count_of(kind: StringName, id: StringName) -> int:
	return int((event_counts.get(kind, {}) as Dictionary).get(id, 0))
