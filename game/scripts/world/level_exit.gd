class_name LevelExit
extends Interactable
## A door to another level (PD-018): pressing E on it asks the shell to put the player at `target_spawn` in
## `target_level`. It names both by ID, so two levels that lead to each other never load each other's scene.
## No dialogue: the interaction is instant.

signal exit_requested(level_id: StringName, spawn_id: StringName)

@export var target_level: StringName
@export var target_spawn: StringName


func interact(actor: Node2D) -> void:
	super(actor)
	exit_requested.emit(target_level, target_spawn)
