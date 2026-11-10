extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/gate_b_test.gd
## The gate B art set on the real main scene (F-07): the set sits on the gate_b data anchor, the gate is
## closed between its piers, every piece is a world-layer prop on whole pixels, the Phase 02 placeholder
## fragments it replaces stay hidden, and the player can still reach the gate B anchor.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
## The gate_b record anchor, rounded to whole pixels (CampusPixelArt.tscn Phase02/Gate/gate_b).
const ANCHOR := Vector2(-32, -2741)
## campus_boundary_test reaches the anchor within 3 cells of 16 px; the player must still fit that close.
const REACH_PX := 48.0
const HIDDEN: Array[String] = [
	"Phase02/Gate/gate_structure_804867fd",
	"Phase02/Gate/gate_structure_c037ff82",
	"Phase02/Gate/gate_structure_2e96adff",
	"Phase02/GroundLayer/court_marking_fe5cea6a",
	"Phase02/Details/site_furniture_7f3a8d56",
	"Phase02/Details/site_furniture_b121ddfa",
	"Phase02/Details/site_furniture_ebc0c200",
]
const TEXTURES: Array[String] = [
	"res://assets/campus/uit_gate/uit_gate_b_pillar_v01.png",
	"res://assets/campus/uit_gate/uit_gate_b_leaf_v01.png",
	"res://assets/campus/uit_gate/uit_gate_b_booth_v01.png",
	"res://assets/campus/uit_gate/uit_gate_b_sign_v01.png",
	"res://assets/campus/uit_gate/uit_gate_b_parasol_v01.png",
	"res://assets/campus/uit_gate/uit_gate_b_chair_v01.png",
]

var main: Node2D
var art: Node2D


func run_tests() -> void:
	main = (load(MAIN_SCENE) as PackedScene).instantiate() as Node2D
	root.add_child(main)
	current_scene = main
	await ticks(3)
	art = main.get_node_or_null("World/GateBArtSet") as Node2D
	check(art != null, "World/GateBArtSet exists")
	if art == null:
		return
	_test_placement()
	_test_pieces()
	_test_gate_is_closed()
	_test_textures()
	_test_fragments_hidden()
	_test_anchor_reachable()


func _test_placement() -> void:
	check(art.y_sort_enabled, "The gate B set sorts with the player")
	check_eq(art.position, ANCHOR, "The gate B set sits on the gate_b anchor")
	var anchor_node := main.get_node_or_null("Phase02/Gate/gate_b") as Node2D
	check(anchor_node != null and anchor_node.global_position.distance_to(art.global_position) < 1.0,
		"The set is within a pixel of the gate_b record anchor")
	var apron := main.get_node_or_null("GateBApron") as Node2D
	check(apron != null, "GateBApron is in the scene")
	if apron != null:
		check_eq(apron.z_index, -48, "The apron draws above the ground layers")
		check_eq(apron.position, ANCHOR, "The apron shares the gate B origin")


func _bodies() -> Array[Node]:
	return art.find_children("*", "StaticBody2D", true, false)


func _test_pieces() -> void:
	var fractional := PackedStringArray()
	var wrong_layer := PackedStringArray()
	for body in _bodies():
		var b := body as StaticBody2D
		if b.global_position != b.global_position.round():
			fractional.append(String(b.name))
		if b.collision_layer != WORLD_LAYER or b.collision_mask != 0:
			wrong_layer.append(String(b.name))
	check(_bodies().size() >= 10, "The gate B set has its pieces (%d bodies)" % _bodies().size())
	check(fractional.is_empty(), "Every gate B piece sits on whole pixels (%s)" % [fractional])
	check(wrong_layer.is_empty(), "Every gate B piece is on the world layer only (%s)" % [wrong_layer])


## World-space rectangle a piece's Sprite2D covers, with any mirroring applied.
func _sprite_rect(path: String) -> Rect2:
	var sprite := art.get_node(path + "/Sprite2D") as Sprite2D
	var local := Rect2(sprite.offset, sprite.texture.get_size())
	var t := sprite.global_transform
	var box := Rect2(t * local.position, Vector2.ZERO)
	for corner in [Vector2(local.end.x, local.position.y), Vector2(local.position.x, local.end.y), local.end]:
		box = box.expand(t * corner)
	return box


func _test_gate_is_closed() -> void:
	var left := _sprite_rect("Gate/LeftLeaf")
	var right := _sprite_rect("Gate/RightLeaf")
	check(right.position.x <= left.end.x + 0.01,
		"The two gate leaves meet with no gap (left ends at %.0f, right starts at %.0f)" % [left.end.x, right.position.x])
	check(absf(left.size.x - right.size.x) < 0.01, "Both leaves are the same width")
	var left_pillar := _sprite_rect("Gate/LeftPillar")
	var right_pillar := _sprite_rect("Gate/RightPillar")
	check(left.position.x <= left_pillar.end.x + 0.01, "The left leaf reaches its pier")
	check(right.end.x >= right_pillar.position.x - 0.01, "The right leaf reaches its pier")
	check(left_pillar.end.x < right_pillar.position.x, "The piers stand either side of the opening")


func _test_textures() -> void:
	var used: Array[String] = []
	for sprite in art.find_children("*", "Sprite2D", true, false):
		var path := (sprite as Sprite2D).texture.resource_path
		if path.contains("uit_gate_b_") and not used.has(path):
			used.append(path)
	used.sort()
	var expected := TEXTURES.duplicate()
	expected.sort()
	check_eq(used, expected, "The set uses the six gate B v01 textures")


func _test_fragments_hidden() -> void:
	for path in HIDDEN:
		var node := main.get_node_or_null(path) as CanvasItem
		check(node != null and not node.visible, "%s stays hidden" % path)


func _occupied(at: Vector2) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WORLD_LAYER
	return not main.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _test_anchor_reachable() -> void:
	## campus_boundary_test floods the campus; here we only prove a player-sized box still fits within
	## REACH_PX of the anchor, so the new props cannot push that test over its limit.
	var closest := INF
	for dy in range(0, 49, 4):
		for dx in range(-48, 49, 4):
			var at := ANCHOR + Vector2(dx, dy)
			if not _occupied(at):
				closest = minf(closest, at.distance_to(ANCHOR))
	check(closest <= REACH_PX, "A player-sized space is free within %.0f px of the gate B anchor (closest %.1f)"
		% [REACH_PX, closest])
