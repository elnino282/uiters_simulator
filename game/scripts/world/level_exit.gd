class_name LevelExit
extends Interactable
## A door to another level (PD-018): pressing E on it asks the shell to put the player at `target_spawn` in
## `target_level`. It names both by ID, so two levels that lead to each other never load each other's scene.
## No dialogue: the interaction is instant, unless the door is `closed`.

signal exit_requested(level_id: StringName, spawn_id: StringName)

@export var target_level: StringName
@export var target_spawn: StringName
## Levels reached through `target_level` (PD-090): the campus door of Tòa C leads to its floors and the classroom.
## LevelFacade.exit_to() uses it to point at this door from afar.
@export var leads_to: Array[StringName] = []
## Plays the shell's stepped shutter curtain across this transition (PD-091). On for every door of the game; false cuts.
@export var transition: bool = true
## True keeps the door shut: E plays `dialogue` (a "closed" line) and the player stays where they are.
@export var closed: bool = false
## The UiAudio cue the shell plays when the player goes through (AUD-02): a door thumps; a stair or a lift sets "".
@export var sound: StringName = &"door"
## Hand-placed waypoints that lead a quest's arrow here (ObjectivePointer.route, MAP-01): the Node2D children of this
## node, in order. None by default; placing them: campus/FULL_CAMPUS_PIXEL.md, "Guidance waypoints".
@export var guide_route: Node2D


func interact(actor: Node2D) -> void:
	super(actor)
	if closed:
		return
	exit_requested.emit(target_level, target_spawn)
