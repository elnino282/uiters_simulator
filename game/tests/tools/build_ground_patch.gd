extends SceneTree
## Rebuilds scenes/world/entrance/gate_ground_patch.tscn from the generated Ground:
##   godot --headless --path game --script res://tests/tools/build_ground_patch.gd
## The ground rasteriser leaves small asphalt pockets in the pavement along the gate A frontage. This tool turns those
## pockets into pavement on a separate TileMapLayer above Ground, so the generated scene stays untouched.
## Run it again if the campus ground is regenerated.

const CAMPUS := "res://scenes/campus/CampusPixelArt.tscn"
const OUTPUT := "res://scenes/world/entrance/gate_ground_patch.tscn"
const ASPHALT := 0
const PAVEMENT := 1
## A pocket has at most this many grid vertices.
const MAX_POCKET := 7
## Only pockets in this world band belong to the frontage.
const BAND := Rect2(-2304, -32, 3200, 384)
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1),
]


func _initialize() -> void:
	var scene := (load(CAMPUS) as PackedScene).instantiate()
	var ground := scene.get_node("Ground") as TileMapLayer
	var vertices := _vertices(ground)
	var changed := {}
	var pockets := 0
	for pocket: Array in _asphalt_groups(vertices):
		var at := Vector2(pocket[0]) * GateDemoBuilder.CELL + ground.position
		if pocket.size() > MAX_POCKET or not BAND.has_point(at):
			continue
		pockets += 1
		for vertex: Vector2i in pocket:
			vertices[vertex] = PAVEMENT
			for cell: Vector2i in [vertex, vertex - Vector2i(1, 0), vertex - Vector2i(0, 1), vertex - Vector2i(1, 1)]:
				changed[cell] = true
	var layer := TileMapLayer.new()
	layer.name = "GateGroundPatch"
	layer.tile_set = ground.tile_set
	layer.position = ground.position
	layer.z_index = ground.z_index + 1
	layer.set_meta(&"note", "Built by tests/tools/build_ground_patch.gd. Covers asphalt pockets in the frontage pavement.")
	var lookup := GateDemoBuilder.corner_lookup(ground.tile_set)
	var painted := 0
	for cell: Vector2i in changed:
		if ground.get_cell_source_id(cell) < 0:
			continue
		var corners: Array[int] = [vertices[cell], vertices[cell + Vector2i(1, 0)], vertices[cell + Vector2i(0, 1)], vertices[cell + Vector2i(1, 1)]]
		var options: Array = lookup.get("%d,%d,%d,%d" % corners, [])
		if options.is_empty():
			push_error("No tile for corners %s at %s" % [corners, cell])
			continue
		layer.set_cell(cell, 0, options[absi((cell.x * 73856093) ^ (cell.y * 19349663)) % options.size()])
		painted += 1
	var packed := PackedScene.new()
	packed.pack(layer)
	var error := ResourceSaver.save(packed, OUTPUT)
	print("%d pockets, %d cells, save error %d" % [pockets, painted, error])
	layer.free()
	scene.free()
	quit(error)


## Terrain of every grid vertex, read from the tiles around it.
func _vertices(ground: TileMapLayer) -> Dictionary:
	var source := ground.tile_set.get_source(0) as TileSetAtlasSource
	var vertices := {}
	for cell in ground.get_used_cells():
		if ground.get_cell_source_id(cell) != 0:
			continue
		var data := source.get_tile_data(ground.get_cell_atlas_coords(cell), 0)
		vertices[cell] = data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER)
		vertices[cell + Vector2i(1, 0)] = data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER)
		vertices[cell + Vector2i(0, 1)] = data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER)
		vertices[cell + Vector2i(1, 1)] = data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER)
	return vertices


func _asphalt_groups(vertices: Dictionary) -> Array:
	var seen := {}
	var groups := []
	for start: Vector2i in vertices:
		if vertices[start] != ASPHALT or seen.has(start):
			continue
		seen[start] = true
		var stack: Array[Vector2i] = [start]
		var group := []
		while not stack.is_empty():
			var at: Vector2i = stack.pop_back()
			group.append(at)
			for step in NEIGHBOURS:
				var next := at + step
				if vertices.get(next, -1) == ASPHALT and not seen.has(next):
					seen[next] = true
					stack.append(next)
		groups.append(group)
	return groups
