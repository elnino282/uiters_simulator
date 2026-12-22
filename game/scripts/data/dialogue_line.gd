class_name DialogueLine
extends Resource
## One line of authored dialogue. Content is fictional unless verified.

@export var speaker: String
## May hold {day}, {game}, {opponent} or {year} (DialogueFacts.words): the line is left out while one is not known.
@export_multiline var text: String
## Portrait expression shown on DialogueBox when the speaker has portraits (`default`, `happy`, `thinking`; PD-080).
@export var expression: StringName = &"default"
## Shown only if every listed GameState flag is true (GameState.ITEM_FLAGS). Empty = always.
@export var requires_flags: Array[StringName] = []
## Hidden if any listed GameState flag is true. Empty = never hidden.
@export var blocks_flags: Array[StringName] = []
## What must be true of the player for the line to be said (PX-32). Null = always.
@export var condition: DialogueCondition
## Answers offered once this line has been read (DialogueChoice). Empty = the line just advances.
@export var choices: Array[DialogueChoice] = []
