class_name ItemDefinition
extends Resource
## One key item the player can own (PD-034). Read-only at runtime; ownership lives in GameState.items.

@export var item_id: StringName
@export var display_name: String
@export_multiline var description: String
## Null until approved item art exists; the bag then shows the name only.
@export var icon: Texture2D
