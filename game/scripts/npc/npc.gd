class_name NPC
extends CharacterBody2D
## Data-driven NPC (identity from NPCDefinition) with a small enum state machine (PD-006).
## Presentation reuses player_animation.gd, or a Paperdoll for a student with an `avatar_json` (G4, the same 16x32
## character as the players); dialogue progress and quest rules live elsewhere.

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
const PAPERDOLL := preload("res://scenes/characters/paperdoll.tscn")
const OVERHEAD := preload("res://scenes/ui/overhead_labels.tscn")

## The bubble over the head; made for the first line said (say).
var _overhead: OverheadLabels
## The drawing that turns: the AnimatedSprite2D, or the Paperdoll that replaces it.
@onready var _sprite: Node2D = $AnimatedSprite2D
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
	if not definition.avatar_json.is_empty():
		_use_paperdoll()
	elif definition.sprite_frames != null:
		var frames := $AnimatedSprite2D as PlayerAnimation
		frames.sprite_frames = definition.sprite_frames
		frames.position = Vector2(0, -8)
		interactable.marker_height = Paperdoll.HEAD_TOP + 4.0
	else:
		var frames := $AnimatedSprite2D as PlayerAnimation
		frames.modulate = definition.tint
	face(definition.facing)


func _use_paperdoll() -> void:
	var doll := get_node_or_null(^"Paperdoll") as Paperdoll
	if doll == null:
		doll = PAPERDOLL.instantiate() as Paperdoll
		doll.name = "Paperdoll"
		add_child(doll)
		move_child(doll, ($AnimatedSprite2D as Node).get_index())
	doll.apply(AvatarLook.from_json(definition.avatar_json, doll.catalog))
	($AnimatedSprite2D as CanvasItem).hide()
	interactable.marker_height = Paperdoll.HEAD_TOP + 4.0
	_sprite = doll


## Turns to a direction without walking.
func face(direction: Vector2) -> void:
	if not direction.is_zero_approx():
		_sprite.call(&"update_motion", direction, Vector2.ZERO)


## Says `text` in a bubble, turned to the point `toward` until the bubble goes. No conversation starts.
func say(text: String, toward: Vector2) -> void:
	if _overhead == null:
		_overhead = OVERHEAD.instantiate() as OverheadLabels
		_overhead.position.y = -interactable.marker_height
		add_child(_overhead)
	_overhead.say(text)
	face(toward - global_position)
	get_tree().create_timer(_overhead.bubble_time(text)).timeout.connect(_turn_back)


func _turn_back() -> void:
	if mode == Mode.IDLE and definition != null:
		face(definition.facing)


## The line said last, while its bubble shows.
func saying() -> String:
	return _overhead.bubble_text() if _overhead != null else ""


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
