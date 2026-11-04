class_name CampusPixelBuilder
extends GateDemoBuilder
## Builds the generated parts of CampusPixelArt.tscn: the WHOLE campus in the Phase 03 pixel-art style.
## Same frame and rules as GatePixelArtDemo (gate_demo_conversion.tres), with the area grown to the full campus.
## On top of GateDemoBuilder (Phase 02 placeholders, ground tiles, FenceRows, lamps, Gate A art set, bounds) it adds:
##   World/BuildingArt   code-drawn building drafts (game/data/campus_3d/building_sprites.json)
##   World/Trees         tree props on the Phase 01 tree positions
## and sets the default visibility of placeholders that have no art yet.

const CAMPUS_SCENE_PATH := "res://scenes/campus/CampusPixelArt.tscn"
const BUILDING_SPRITES := "res://data/campus_3d/building_sprites.json"
const TREE_SCENES: Array[PackedScene] = [
	preload("res://scenes/campus/gate_demo/props/uit_tree_round.tscn"),
	preload("res://scenes/campus/gate_demo/props/uit_tree_tall.tscn"),
]
const AREA_MARGIN := 64.0


func _init(import_result: CampusLayoutImporter.Result, config: CampusConversionConfig) -> void:
	super(import_result, config)
	area = campus_area()


## Bounding rectangle of every converted ground surface and fence, plus a margin, snapped to the 16 px grid.
func campus_area() -> Rect2:
	var r := Rect2()
	var first := true
	for rec in result.records_in(["lawn", "road", "pavement", "walkway", "fence", "building", "court_or_plaza"]):
		for p in _converted_points(rec):
			if first:
				r = Rect2(p, Vector2.ZERO)
				first = false
			else:
				r = r.expand(p)
	r = r.grow(AREA_MARGIN)
	var x0 := floorf(r.position.x / CELL) * CELL
	var y0 := floorf(r.position.y / CELL) * CELL
	var x1 := ceilf(r.end.x / CELL) * CELL
	var y1 := ceilf(r.end.y / CELL) * CELL
	return Rect2(x0, y0, x1 - x0, y1 - y0)


func build(root: Node2D) -> Dictionary:
	var report := super.build(root)
	if not (report.errors as PackedStringArray).is_empty():
		return report
	var phase02 := root.get_node("Phase02") as Node2D
	_buildings(root, report)
	_trees(root, phase02, report)
	_placeholder_visibility(root, phase02)
	return report


func _buildings(root: Node2D, report: Dictionary) -> void:
	var parent := _ensure(root, root.get_node("World"), "BuildingArt", Node2D) as Node2D
	parent.y_sort_enabled = true
	_clear(parent)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BUILDING_SPRITES))
	var placed := PackedStringArray()
	for b in data.buildings:
		var sprite := Sprite2D.new()
		sprite.name = String(b.id)
		sprite.texture = load(b.texture)
		sprite.centered = false
		sprite.position = Vector2(b.pivot[0], b.pivot[1])
		sprite.offset = Vector2(b.offset[0], b.offset[1])
		sprite.set_meta(&"source_record", StringName(b.id))
		sprite.set_meta(&"floors", int(b.floors))
		sprite.set_meta(&"art_status", "draft")
		parent.add_child(sprite)
		sprite.owner = root
		placed.append(String(b.id))
	report["buildings"] = placed


func _trees(root: Node2D, phase02: Node2D, report: Dictionary) -> void:
	var parent := _ensure(root, root.get_node("World"), "Trees", Node2D) as Node2D
	parent.y_sort_enabled = true
	_clear(parent)
	var count := 0
	for rec in result.records_in(["tree"]):
		var pos := conv.position_to_2d(rec.transform.position).round()
		if not area.has_point(pos):
			continue
		var scene := TREE_SCENES[int(String(rec.id).hash() & 0x7fffffff) % TREE_SCENES.size()]
		var tree := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node2D
		tree.name = "Tree_" + rec.id
		tree.position = pos
		tree.set_meta(&"source_record", StringName(rec.id))
		parent.add_child(tree)
		tree.owner = root
		var placeholder := phase02.get_node_or_null("Vegetation/" + rec.id) as CanvasItem
		if placeholder != null:
			placeholder.visible = false
		count += 1
	report["trees"] = count


## Placeholders without art stay visible (courts, markings, shrubs, site furniture, gate B marker);
## replaced ones are hidden; debug layers are off by default (toggle in game).
func _placeholder_visibility(root: Node2D, phase02: Node2D) -> void:
	# Placeholders without art (courts, shrubs, furniture, gate B) must draw above the ground tiles (z -50);
	# Phase02's own layers use relative z -40…-10, and the Y-sorted World stays on top at z 0.
	phase02.z_index = 0
	var ground := phase02.get_node("GroundLayer") as CanvasItem
	ground.visible = true
	for node in ground.get_children():
		var category := String(node.get_meta(&"campus_category", ""))
		(node as CanvasItem).visible = category in ["court_or_plaza", "court_marking"]
	for node in phase02.get_node("Buildings").get_children():
		var generated := node.get_node_or_null("Adjust/Generated") as CanvasItem
		if generated != null:
			generated.visible = false   # replaced by World/BuildingArt; collision stays on the placeholder
	(phase02.get_node("ReviewLayer") as CanvasItem).visible = false
	var missing := root.get_node_or_null("DemoOverlay/MissingFenceArt") as CanvasItem
	if missing != null:
		missing.visible = false
