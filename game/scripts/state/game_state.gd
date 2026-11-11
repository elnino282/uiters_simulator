class_name GameState
extends RefCounted
## All mutable gameplay state, as plain typed data (PD-008: snapshot-ready, no node references).
## Owned by GameplayRoot and passed by injection; not an autoload (PD-009 deferred).

enum QuestStatus { NOT_STARTED, ACTIVE, COMPLETED }

## Save format version (PD-019). Bump it and add a migration in restore() when the snapshot changes.
const SCHEMA_VERSION := 1
## The only level so far (PD-018 shell not built yet).
const LEVEL_CAMPUS := "campus"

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
## Where the player stands; copied from the Player node just before a save (PD-019).
var player_position: Vector2 = Vector2.ZERO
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


## A plain-JSON copy of the state (PD-019): strings, numbers, arrays and dictionaries only.
func to_snapshot() -> Dictionary:
	var statuses := {}
	for id in quest_status:
		statuses[String(id)] = QuestStatus.keys()[quest_status[id]]
	var steps := {}
	for id in quest_step:
		steps[String(id)] = quest_step[id]
	var events := {}
	for kind in event_counts:
		var counts := {}
		for id in event_counts[kind]:
			counts[String(id)] = event_counts[kind][id]
		events[String(kind)] = counts
	var set_flags: Array[String] = []
	for flag in flags:
		if flags[flag]:
			set_flags.append(String(flag))
	return {
		"schema_version": SCHEMA_VERSION,
		"level_id": LEVEL_CAMPUS,
		"items": Array(items).map(func(id: StringName) -> String: return String(id)),
		"flags": set_flags,
		"outfit": String(outfit),
		"play_seconds": play_seconds,
		"quest_status": statuses,
		"quest_step": steps,
		"event_counts": events,
		"player_position": [player_position.x, player_position.y],
	}


## True for a snapshot of the current version with every field of the expected JSON type.
static func is_valid_snapshot(snapshot: Dictionary) -> bool:
	if int(snapshot.get("schema_version", -1)) != SCHEMA_VERSION or snapshot.get("level_id") != LEVEL_CAMPUS:
		return false
	for key in ["items", "flags"]:
		if not snapshot.get(key) is Array:
			return false
	for key in ["quest_status", "quest_step", "event_counts"]:
		if not snapshot.get(key) is Dictionary:
			return false
	var position: Variant = snapshot.get("player_position")
	return position is Array and (position as Array).size() == 2 and snapshot.get("outfit") is String \
		and (snapshot.get("play_seconds") is float or snapshot.get("play_seconds") is int)


## Loads a snapshot made by to_snapshot() (possibly after a JSON round trip, which turns ints into floats).
## Returns false and changes nothing when the snapshot is not a known version or is malformed. Unknown flags and
## quest statuses are dropped.
func restore(snapshot: Dictionary) -> bool:
	if not is_valid_snapshot(snapshot):
		return false
	var restored_items: Array[StringName] = []
	for id in snapshot["items"]:
		if not restored_items.has(StringName(str(id))):
			restored_items.append(StringName(str(id)))
	items = restored_items
	flags.clear()
	for flag in snapshot["flags"]:
		if STORY_FLAGS.has(StringName(str(flag))):
			flags[StringName(str(flag))] = true
	outfit = StringName(snapshot["outfit"])
	play_seconds = float(snapshot["play_seconds"])
	quest_status.clear()
	for id in snapshot["quest_status"]:
		var status := QuestStatus.keys().find(str(snapshot["quest_status"][id]))
		if status != -1:
			quest_status[StringName(id)] = status
	quest_step.clear()
	for id in snapshot["quest_step"]:
		quest_step[StringName(id)] = int(snapshot["quest_step"][id])
	event_counts.clear()
	for kind in snapshot["event_counts"]:
		var counts := {}
		var source: Variant = snapshot["event_counts"][kind]
		if source is Dictionary:
			for id in source:
				counts[StringName(id)] = int(source[id])
		event_counts[StringName(kind)] = counts
	var position: Array = snapshot["player_position"]
	player_position = Vector2(float(position[0]), float(position[1]))
	return true
