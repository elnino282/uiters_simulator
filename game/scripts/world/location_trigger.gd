class_name LocationTrigger
extends Area2D
## A named place the player can reach. Doubles as the location's anchor point.
## Placement is provisional game data unless its CampusLocation says otherwise.

signal entered(location_id: StringName)
## The player left the area (ONB-04: the court offer waits for the player to leave the piano).
signal exited(location_id: StringName)

const PLAYER_LAYER: int = 1

@export var location: CampusLocation


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_LAYER
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(func(_body: Node2D) -> void: exited.emit(location_id()))


func location_id() -> StringName:
	return location.location_id if location != null else &""


## True while the player stands in the area (it is the only body on the masked layer). Updated by physics, so a
## teleport shows up one physics frame later.
func contains_player() -> bool:
	return has_overlapping_bodies()


func _on_body_entered(_body: Node2D) -> void:
	# Only the player occupies physics layer 1.
	entered.emit(location_id())
