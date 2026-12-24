class_name MinigameEntry
extends Interactable
## Where a minigame starts (G6, PD-044): pressing E on it asks the shell to open the minigame `game_id` at court or
## place `court_id`. No dialogue: the interaction is instant.

signal minigame_requested(game_id: StringName, court_id: StringName)

@export var game_id: StringName
@export var court_id: StringName
## Local footprint of a table or instrument. An empty rectangle keeps the default round reach at the entry.
@export var reach_rect: Rect2


func _ready() -> void:
	super()
	if reach_rect.has_area():
		var reach := $Reach as CollisionShape2D
		var shape := RectangleShape2D.new()
		shape.size = reach_rect.size
		reach.position = reach_rect.get_center()
		reach.shape = shape


func interaction_point(from: Vector2) -> Vector2:
	if not reach_rect.has_area():
		return super(from)
	return to_global(to_local(from).clamp(reach_rect.position, reach_rect.end))


func interact(actor: Node2D) -> void:
	super(actor)
	minigame_requested.emit(game_id, court_id)
