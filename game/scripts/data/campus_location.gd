@tool
class_name CampusLocation
extends Resource
## Identity evidence is independent of the provisional scene geometry.

@export var location_id: StringName
@export var display_name: String:
	set(value):
		display_name = value
		emit_changed()
@export var identity_verified: bool = false
@export var placement_verified: bool = false
@export var reference_url: String
@export_multiline var notes: String = "Provisional gameplay placement and entrance; not surveyed."
