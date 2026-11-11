class_name GameState
extends RefCounted
## All mutable gameplay state, as plain typed data (PD-008: snapshot-ready, no node references).
## Owned by GameplayRoot and passed by injection; not an autoload (PD-009 deferred).

enum QuestStatus { NOT_STARTED, ACTIVE, COMPLETED }

## Item flags that data (dialogue conditions) may refer to by name. Each one is a bool property below.
const ITEM_FLAGS: Array[StringName] = [&"has_admission_letter", &"has_student_card"]
## Story flags that quest rewards may set (PD-032) and data may read. Stored in `flags`.
const STORY_FLAGS: Array[StringName] = [&"map_unlocked", &"letter_processed", &"chapter_1_completed"]
const ADMISSION_LETTER: StringName = &"item_admission_letter"
const STUDENT_CARD: StringName = &"item_student_card"

## Owned key items by id (PD-034). A new student starts with the admission letter only (CHAPTER_1 §5).
var items: Array[StringName] = [ADMISSION_LETTER]
## The wearable item the player has on; empty for the starting clothes.
var outfit: StringName = &""
## Time played in this game, in seconds (paused time does not count).
var play_seconds: float = 0.0
## Story flags that are set, by name (only STORY_FLAGS).
var flags: Dictionary[StringName, bool] = {}
## Derived from `items`; kept so the gate rule and dialogue conditions read them unchanged.
var has_admission_letter: bool:
	get:
		return items.has(ADMISSION_LETTER)
	set(value):
		_set_owned(ADMISSION_LETTER, value)
var has_student_card: bool:
	get:
		return items.has(STUDENT_CARD)
	set(value):
		_set_owned(STUDENT_CARD, value)
var quest_status: Dictionary[StringName, QuestStatus] = {}
var quest_step: Dictionary[StringName, int] = {}
## How often each subject/location was talked to or visited, keyed by event kind then id.
var event_counts: Dictionary[StringName, Dictionary] = {}


func status_of(quest_id: StringName) -> QuestStatus:
	return quest_status.get(quest_id, QuestStatus.NOT_STARTED)


func step_of(quest_id: StringName) -> int:
	return quest_step.get(quest_id, 0)


static func is_known_flag(flag: StringName) -> bool:
	return ITEM_FLAGS.has(flag) or STORY_FLAGS.has(flag)


## Reads an item or story flag by name. Unknown names are an authoring error and read as false.
func has_flag(flag: StringName) -> bool:
	if ITEM_FLAGS.has(flag):
		return bool(get(flag))
	if STORY_FLAGS.has(flag):
		return flags.get(flag, false)
	push_error("GameState: unknown flag '%s'" % flag)
	return false


## Sets a story flag. Item flags change through items, so they are rejected here.
func set_flag(flag: StringName, value: bool = true) -> void:
	if not STORY_FLAGS.has(flag):
		push_error("GameState: unknown story flag '%s'" % flag)
		return
	flags[flag] = value


func record(kind: StringName, id: StringName) -> void:
	var counts: Dictionary = event_counts.get_or_add(kind, {})
	counts[id] = int(counts.get(id, 0)) + 1


func count_of(kind: StringName, id: StringName) -> int:
	return int((event_counts.get(kind, {}) as Dictionary).get(id, 0))


func _set_owned(item_id: StringName, owned: bool) -> void:
	if owned and not items.has(item_id):
		items.append(item_id)
	elif not owned:
		items.erase(item_id)
