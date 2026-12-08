class_name TeacherLines
extends Resource
## What the classroom's lecturer says (PD-067, CLASSROOM.md §8.3; C6), read-only at runtime:
## data/minigames/classroom/teacher_lines.tres. The lecturer is a made-up character. One short line is drawn for an
## event of the lesson; a line may hold one "%s" for a player's name (the events that have one: STREAK, ROLL_CALL_MISS).
## Lines are data: they can change without touching code.

const OPEN := &"open"
const STREAK := &"streak"
const ALL_WRONG := &"all_wrong"
const ALL_RIGHT := &"all_right"
const GOLDEN := &"golden"
const NO_HANDS := &"no_hands"
const ROLL_CALL := &"roll_call"
const ROLL_CALL_MISS := &"roll_call_miss"
const CLOSE := &"close"
const CLIP := &"clip"
const EVENTS: Array[StringName] = [OPEN, STREAK, ALL_WRONG, ALL_RIGHT, GOLDEN, NO_HANDS, ROLL_CALL, ROLL_CALL_MISS, CLOSE, CLIP]
## The events whose lines may name a player.
const NAMED: Array[StringName] = [STREAK, ROLL_CALL_MISS]

## The name on the bubble and in the HUD.
@export var speaker: String = "Thầy Toàn"
## A packed array's default must not be an array literal (`= []`): Godot 4.7.2's export then drops the .tres values.
@export var open: PackedStringArray = PackedStringArray()
@export var streak: PackedStringArray = PackedStringArray()
@export var all_wrong: PackedStringArray = PackedStringArray()
@export var all_right: PackedStringArray = PackedStringArray()
@export var golden: PackedStringArray = PackedStringArray()
@export var no_hands: PackedStringArray = PackedStringArray()
@export var roll_call: PackedStringArray = PackedStringArray()
@export var roll_call_miss: PackedStringArray = PackedStringArray()
@export var close: PackedStringArray = PackedStringArray()
## The projector question (C8).
@export var clip: PackedStringArray = PackedStringArray()


## Every line of `event` (empty for an unknown event).
func lines(event: StringName) -> PackedStringArray:
	return get(event) if EVENTS.has(event) else PackedStringArray()


## One line of `event`, with `who` in place of its "%s"; "" when the event has no line.
func pick(event: StringName, rng: RandomNumberGenerator, who: String = "") -> String:
	var options := lines(event)
	if options.is_empty():
		return ""
	var line := options[rng.randi_range(0, options.size() - 1)]
	return line % who if line.contains("%s") else line
