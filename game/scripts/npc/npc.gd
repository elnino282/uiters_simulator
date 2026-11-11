class_name NPC
extends CharacterBody2D
## Data-driven NPC (identity from NPCDefinition) with a small enum state machine (PD-006).
## Presentation reuses player_animation.gd; dialogue progress and quest rules live elsewhere.

enum Mode { IDLE, TALKING }

signal state_changed(from: Mode, to: Mode)

@export var definition: NPCDefinition:
	set(value):
		definition = value
		if is_node_ready():
			_apply_definition()

## False for a figure that only stands there (the gate guard: the gate check is its own Interactable). It keeps
## its body and Y-sort but cannot be focused, talked to or hinted.
@export var interactive: bool = true

var mode: Mode = Mode.IDLE
@onready var _sprite: PlayerAnimation = $AnimatedSprite2D
@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	interactable.interaction_finished.connect(_on_interaction_finished)
	if not interactive:
		interactable.collision_layer = 0
		interactable.monitorable = false
	_apply_definition()


func npc_id() -> StringName:
	return definition.npc_id if definition != null else &""


func _apply_definition() -> void:
	if definition == null:
		push_warning("NPC %s has no NPCDefinition" % name)
		return
	interactable.subject_id = definition.npc_id
	interactable.prompt = "Nói chuyện với %s" % definition.display_name
	interactable.dialogue = definition.dialogue
	interactable.hint = Interactable.Hint.TALK
	interactable.marker_height = 20.0
	if definition.sprite_frames != null:
		_sprite.sprite_frames = definition.sprite_frames
	_sprite.modulate = definition.tint
	face(definition.facing)


## Turns to a direction without walking.
func face(direction: Vector2) -> void:
	if not direction.is_zero_approx():
		_sprite.update_motion(direction, Vector2.ZERO)


func _on_interacted(actor: Node2D) -> void:
	face(actor.global_position - global_position)
	_transition_to(Mode.TALKING)


func _on_interaction_finished() -> void:
	_transition_to(Mode.IDLE)
	if definition != null:
		face(definition.facing)


func _transition_to(next: Mode) -> void:
	if next == mode:
		return
	var previous := mode
	mode = next
	state_changed.emit(previous, next)
