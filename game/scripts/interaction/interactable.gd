class_name Interactable
extends Area2D
## Component for anything the player can press `interact` on (NPC, sign, door).
## Owns no behaviour: it reports the interaction to observers (PD-001) and never blocks movement.

signal interacted(actor: Node2D)
signal interaction_finished

## Physics layer 3 "interaction" (bit value 4). Detectors scan it; bodies never collide with it.
const INTERACTION_LAYER: int = 4

## Stable id of the subject (e.g. &"npc_guide_an"). Quests and dialogue refer to it.
@export var subject_id: StringName
@export var prompt: String = "Tương tác"
## Default lines when no quest overrides them. May be null.
@export var dialogue: DialogueData


func _ready() -> void:
	collision_layer = INTERACTION_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true


## The lines to play when no quest overrides them; null = an instant interaction with no dialogue.
## Subtypes (GateCheckpoint) override this to choose from their own state.
func current_dialogue() -> DialogueData:
	return dialogue


func interact(actor: Node2D) -> void:
	interacted.emit(actor)


func finish_interaction() -> void:
	interaction_finished.emit()
