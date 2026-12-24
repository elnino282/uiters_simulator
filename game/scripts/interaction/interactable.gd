class_name Interactable
extends Area2D
## Component for anything the player can press `interact` on (NPC, sign, door).
## Owns no behaviour: it reports the interaction to observers (PD-001) and never blocks movement.

signal interacted(actor: Node2D)
signal interaction_finished

## Physics layer 3 "interaction" (bit value 4). Detectors scan it; bodies never collide with it.
const INTERACTION_LAYER: int = 4

## The icon shown above it while the player is near (InteractHints): a speech bubble or an eye.
enum Hint { TALK, LOOK }

## Stable id of the subject (e.g. &"npc_guide_an"). Quests and dialogue refer to it.
@export var subject_id: StringName
@export var prompt: String = "Tương tác"
## Offset the action label beside a cramped doorway without moving the hint icon or interaction area.
@export var prompt_offset: Vector2 = Vector2.ZERO
## Default lines when no quest overrides them. May be null.
@export var dialogue: DialogueData
@export var hint: Hint = Hint.LOOK
## False hides the hint icon (the classroom's 36 seats would cover the room in icons); the [E] prompt still shows.
@export var show_hint: bool = true
## Height above the origin where hints and guidance markers sit (the top of the sprite).
@export var marker_height: float = 16.0
## InputMap action that triggers this target (default `interact` = E; `interact_alt` = O for the Tòa B stage exit, PD-091).
@export var interact_action: StringName = &"interact"
## Badge letter shown on the prompt; empty uses "E".
@export var key_label: String = ""


func display_key() -> String:
	return key_label if not key_label.is_empty() else "E"


func shows_hint() -> bool:
	return show_hint


## The nearby point the detector scores when comparing this target to others in reach.
func interaction_point(_from: Vector2) -> Vector2:
	return global_position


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
