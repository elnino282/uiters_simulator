class_name DialogueData
extends Resource
## An ordered, linear conversation, or with `one_at_a_time` a set of lines of which each talk says one. Read-only at
## runtime; progress lives in DialogueRunner.

@export var dialogue_id: StringName
## Each talk says a single line, one the player has not heard while there is one (NpcMemory.pick). Put the lines with the
## narrowest conditions first: among unheard lines the first that fits is said.
@export var one_at_a_time: bool = false
@export var lines: Array[DialogueLine] = []
