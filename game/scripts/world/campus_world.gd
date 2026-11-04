@tool
extends Node2D
## Local world API. No autoload or simulation logic is needed for the blockout.

@export var layout: CampusLayout:
	set(value):
		if layout != null and layout.changed.is_connected(_apply_layout):
			layout.changed.disconnect(_apply_layout)
		layout = value
		if layout != null:
			layout.changed.connect(_apply_layout)
		if is_node_ready():
			_apply_layout()


func _ready() -> void:
	_apply_layout()


func _apply_layout() -> void:
	if layout == null or not is_node_ready():
		return
	# Generated children have no owner: editor saves the resource, not duplicate nodes.
	for child in $Buildings.get_children():
		$Buildings.remove_child(child)
		child.queue_free()
	for placement in layout.buildings:
		if placement == null or placement.scene == null:
			push_error("Campus layout requires a building scene")
			continue
		if not placement.changed.is_connected(_apply_layout):
			placement.changed.connect(_apply_layout)
		if String(placement.node_name).is_empty() or $Buildings.has_node(NodePath(placement.node_name)):
			push_error("Campus building node names must be nonempty and unique")
			continue
		var building := placement.scene.instantiate() as Node2D
		building.name = placement.node_name
		building.position = placement.position
		if placement.footprint_cells.x > 0 and placement.footprint_cells.y > 0:
			building.footprint_cells = placement.footprint_cells
		$Buildings.add_child(building)
	$Terrain.layout = layout.terrain
	$UITEntrance.position = layout.entrance_position
	$Locations/Arrival.position = layout.arrival_position
	$Locations/Plaza.position = layout.plaza_position
	$Locations/Green.position = layout.green_position
	$PlazaLabel.position = layout.plaza_position + Vector2(-128, -48)
	$ArrivalLabel.position = layout.arrival_position + Vector2(-96, 18)


func get_world_rect() -> Rect2:
	var terrain_layout: CampusTerrainLayout = $Terrain.layout
	return Rect2(global_position, Vector2(terrain_layout.size_cells * 16))


func configure_camera(camera: Camera2D) -> void:
	var bounds := get_world_rect()
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)
	camera.reset_smoothing()
	camera.force_update_scroll()


func get_location_anchors() -> Dictionary[StringName, Marker2D]:
	var anchors: Dictionary[StringName, Marker2D] = {}
	for building in $Buildings.get_children():
		anchors[building.location.location_id] = building.get_node("Entrance") as Marker2D
	for anchor in $Locations.get_children():
		anchors[anchor.location.location_id] = anchor as Marker2D
	return anchors
