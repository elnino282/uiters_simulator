class_name GameState
extends RefCounted
## All mutable gameplay state, as plain typed data (no node references). There is no local save (PD-048): online,
## the server keeps the progress part (items, flags, quest steps) per account as JSON (to_progress_json, G5).
## Owned by GameplayRoot and passed by injection; not an autoload (PD-009 deferred).

enum QuestStatus { NOT_STARTED, ACTIVE, COMPLETED }

## Item flags that data (dialogue conditions) may refer to by name. Each one is a bool property below.
const ITEM_FLAGS: Array[StringName] = [&"has_admission_letter", &"has_student_card"]
## Story flags that quest rewards may set (PD-032) and data may read. Stored in `flags`.
const STORY_FLAGS: Array[StringName] = [&"map_unlocked", &"letter_processed"]
const ADMISSION_LETTER: StringName = &"item_admission_letter"
const STUDENT_CARD: StringName = &"item_student_card"

## Owned key items by id (PD-034). A new student starts with the admission letter only (CHAPTER_1 §5).
var items: Array[StringName] = [ADMISSION_LETTER]
## The wearable item the player has on; empty for the starting clothes.
var outfit: StringName = &""
## Story flags that are set, by name (only STORY_FLAGS).
var flags: Dictionary[StringName, bool] = {}
## Places the player has been to (G10): the exploration share on the HUD and in the notebook.
var visited: Array[StringName] = []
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


## The part the server keeps per account (G5): items, story flags and quest status and step. Event counts are not kept.
## Notes a first visit to `location_id`. True if it was not visited before.
func mark_visited(location_id: StringName) -> bool:
	if visited.has(location_id):
		return false
	visited.append(location_id)
	return true


func to_progress_json() -> String:
	var statuses := {}
	for quest_id in quest_status:
		statuses[String(quest_id)] = int(quest_status[quest_id])
	var steps := {}
	for quest_id in quest_step:
		steps[String(quest_id)] = quest_step[quest_id]
	var set_flags: Array[String] = []
	for flag in flags:
		if flags[flag]:
			set_flags.append(String(flag))
	set_flags.sort()
	return JSON.stringify({"items": items.map(func(id: StringName) -> String: return String(id)), "flags": set_flags,
			"quest_status": statuses, "quest_step": steps,
			"visited": visited.map(func(id: StringName) -> String: return String(id))}, "", true)


## Replaces the progress part with `json` (to_progress_json); unknown flags and bad entries are dropped. False for
## text that is not a progress object (the state is then unchanged).
func apply_progress_json(json: String) -> bool:
	var data: Variant = JSON.parse_string(json) if not json.is_empty() else null
	if not data is Dictionary:
		return false
	items.clear()
	for id: Variant in _list(data.get("items")):
		if not items.has(StringName(str(id))):
			items.append(StringName(str(id)))
	flags.clear()
	for flag: Variant in _list(data.get("flags")):
		if STORY_FLAGS.has(StringName(str(flag))):
			flags[StringName(str(flag))] = true
	visited.clear()
	for id: Variant in _list(data.get("visited")):
		mark_visited(StringName(str(id)))
	quest_status.clear()
	quest_step.clear()
	var statuses: Variant = data.get("quest_status", {})
	var steps: Variant = data.get("quest_step", {})
	if statuses is Dictionary:
		for quest_id: Variant in statuses:
			if statuses[quest_id] is int or statuses[quest_id] is float:
				quest_status[StringName(str(quest_id))] = clampi(int(statuses[quest_id]), 0, QuestStatus.COMPLETED) as QuestStatus
	if steps is Dictionary:
		for quest_id: Variant in steps:
			if steps[quest_id] is int or steps[quest_id] is float:
				quest_step[StringName(str(quest_id))] = maxi(int(steps[quest_id]), 0)
	return true


static func _list(value: Variant) -> Array:
	return value if value is Array else []


func _set_owned(item_id: StringName, owned: bool) -> void:
	if owned and not items.has(item_id):
		items.append(item_id)
	elif not owned:
		items.erase(item_id)
