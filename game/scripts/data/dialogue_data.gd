class_name DialogueData
extends Resource
## An ordered, linear conversation. Read-only at runtime; progress lives in DialogueRunner.

@export var dialogue_id: StringName
@export var lines: Array[DialogueLine] = []
