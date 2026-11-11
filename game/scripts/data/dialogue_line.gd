class_name DialogueLine
extends Resource
## One line of authored dialogue. Content is fictional unless verified.

@export var speaker: String
@export_multiline var text: String
## Shown only if every listed GameState flag is true (GameState.ITEM_FLAGS). Empty = always.
@export var requires_flags: Array[StringName] = []
## Hidden if any listed GameState flag is true. Empty = never hidden.
@export var blocks_flags: Array[StringName] = []
## Answers offered once this line has been read (DialogueChoice). Empty = the line just advances.
@export var choices: Array[DialogueChoice] = []
