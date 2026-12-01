class_name LevelDefinition
extends Resource
## One level the shell can load (PD-018): a stable `level_*` ID and its scene. Read-only at runtime; LevelHost lists
## them, and doors (LevelExit) name their target by ID.

@export var level_id: StringName
@export var scene: PackedScene
## The place as players call it ("Tòa A"): the chat log names it beside a speaker who is elsewhere.
@export var display_name: String = ""
## Kept in memory, hidden and not processing, while another level is active (PD-049): the campus, so leaving a
## building does not instance it again and its NetLobby keeps the room. Other levels are freed when left.
@export var keep_loaded: bool = false
