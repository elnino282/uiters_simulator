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

var mode: Mode = Mode.IDLE
## player_animation.gd has no class_name; kept untyped for its update_motion() member.
@onready var _sprite = $AnimatedSprite2D
@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	interactable.interaction_finished.connect(_on_interaction_finished)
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
