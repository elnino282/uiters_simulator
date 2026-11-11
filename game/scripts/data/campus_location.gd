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

@export_group("Album (PD-035)")
## Short verified name for the album slot (UIT 360 scene name). Empty: not in the album yet.
@export var album_title: String
## One line of appearance from docs/campus/APPEARANCE_EVIDENCE.md.
@export var album_appearance: String
## One fictional "ghi chú tân sinh viên" line; the album marks it as fiction.
@export var album_note: String
## Curated picture: an AtlasTexture region of existing art. Runtime screenshots are never saved.
@export var album_image: Texture2D
## The point a photo is about, as an offset from the location anchor.
@export var photo_subject: Vector2
## How close the player must stand to photo_subject. 0: this location cannot be photographed.
@export var photo_radius: float = 0.0
## Where the album facts come from, and whether that source was checked.
@export var fact_source_url: String
@export var fact_verified: bool = false


func is_photographable() -> bool:
	return photo_radius > 0.0
