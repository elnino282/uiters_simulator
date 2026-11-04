class_name QuestDefinition
extends Resource
## A quest started by talking to its giver. Read-only at runtime; progress lives in GameState.

@export var quest_id: StringName
@export var title: String
@export var giver_id: StringName
## Shown by the giver before the quest starts; finishing it starts the quest.
@export var offer_dialogue: DialogueData
## Shown by the giver after completion.
@export var completed_dialogue: DialogueData
@export var objectives: Array[QuestObjective] = []
