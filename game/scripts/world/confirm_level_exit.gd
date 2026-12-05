class_name ConfirmLevelExit
extends LevelExit
## A door, elevator or stair that asks for confirmation via DialogueData choices before emitting exit_requested
## (PD-091). When `dialogue` is null it acts like a plain LevelExit.

@export var confirm_choice_index: int = 0

var _confirmed: bool = false


func interact(actor: Node2D) -> void:
	_confirmed = false
	if current_dialogue() == null:
		super(actor)
		return
	interacted.emit(actor)


func on_dialogue_choice(index: int) -> void:
	_confirmed = index == confirm_choice_index


func finish_interaction() -> void:
	var confirmed := _confirmed
	_confirmed = false
	super()
	if confirmed:
		exit_requested.emit(target_level, target_spawn)
