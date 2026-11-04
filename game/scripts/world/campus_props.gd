@tool
extends Node2D
## Rebuild independently replaceable prop scenes from the compiled layout JSON.

const PROP_ROOT := "res://scenes/world/props/"
const STYLES: Array[String] = ["rear_gate", "parking", "sports_lawn", "sports_court", "service", "tree", "sign"]
@export_file("*.json") var layout_path: String = "res://data/campus/uit_layout.json"


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(layout_path))
	if not parsed is Dictionary or not parsed.has("landmarks"):
		push_error("Invalid campus prop layout: " + layout_path)
		return
	for entry: Dictionary in parsed["landmarks"]:
		if not entry.get("render", false):
			continue
		var style: String = entry.get("style", "")
		if style not in STYLES:
			push_error("Unsupported campus prop style: " + style)
			continue
		var scene := load(PROP_ROOT + style + ".tscn") as PackedScene
		var prop := scene.instantiate() as Node2D
		prop.name = entry["id"]
		prop.configure(entry)
		add_child(prop)


func get_landmark_anchors() -> Dictionary[StringName, Marker2D]:
	var anchors: Dictionary[StringName, Marker2D] = {}
	for prop in get_children():
		if prop.has_node("Approach"):
			anchors[StringName(prop.name)] = prop.get_node("Approach")
	return anchors
