@tool
class_name FenceRun
extends Node2D
## A fence along a polyline of ground points, drawn from the v02 panel kit at native pixels.
## Three segment shapes exist, because sprites are never rotated (STYLE_GUIDE.md): flat, a 1:10 slope that rises to
## the right, and 1:1 diagonals. Any other shape keeps its collision but has no art, and warns.
## Generated children are transient; only the settings are saved.

const PILLAR: Texture2D = preload("res://assets/campus/uit_gate/uit_gate_pillar_v04.png")
const FLAT: Texture2D = preload("res://assets/campus/fence/uit_fence_panel_flat_v02.png")
const SLOPE: Texture2D = preload("res://assets/campus/fence/uit_fence_panel_slope_v02.png")
const DIAG_UP: Texture2D = preload("res://assets/campus/fence/uit_fence_panel_diag_left_v02.png")
const DIAG_DOWN: Texture2D = preload("res://assets/campus/fence/uit_fence_panel_diag_right_v02.png")
const GENERATED: StringName = &"fence_run_generated"
const WORLD_LAYER: int = 2
## Post pitch on flat and sloped segments: a 7 px pillar plus a 53 px panel.
const BAY: int = 60
const PANEL_GAP: int = 4
const SLOPE_RISE: int = 6
const DIAG_STEP: int = 16
const DIAG_POST_STEP: int = 64
## Pillars on a diagonal sort this far lower, so they stay in front of the panel that starts below them.
const DIAG_PILLAR_SORT: int = 9
const FOOTPRINT_DEPTH: float = 6.0

## Ground points in local pixels, left to right or right to left. Whole numbers keep the art on the grid.
@export var points: PackedVector2Array = PackedVector2Array():
	set(value):
		points = value
		_schedule_rebuild()

## False when the run starts or ends against an existing pillar.
@export var pillar_at_start: bool = true:
	set(value):
		pillar_at_start = value
		_schedule_rebuild()

@export var pillar_at_end: bool = true:
	set(value):
		pillar_at_end = value
		_schedule_rebuild()

var _rebuild_pending: bool = false
var _pillars: Dictionary[Vector2i, int] = {}


func _ready() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rebuild()


func _schedule_rebuild() -> void:
	if not is_node_ready() or _rebuild_pending:
		return
	_rebuild_pending = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_pending = false
	if not is_inside_tree():
		return
	for child in get_children():
		if child.has_meta(GENERATED):
			remove_child(child)
			child.queue_free()
	_pillars.clear()
	for index in points.size() - 1:
		_build_segment(points[index], points[index + 1])
	if points.size() >= 2:
		if not pillar_at_start:
			_pillars.erase(Vector2i(points[0]))
		if not pillar_at_end:
			_pillars.erase(Vector2i(points[-1]))
	for at: Vector2i in _pillars:
		_add_pillar(at, _pillars[at])
	_build_collision()


func _build_segment(a: Vector2, b: Vector2) -> void:
	var left := a if a.x < b.x else b
	var right := b if a.x < b.x else a
	var width := int(right.x - left.x)
	var rise := int(right.y - left.y)
	if width > 0 and rise == 0:
		_build_flat(left, width)
	elif width > 0 and rise * -10 == width:
		_build_slope(left, width)
	elif width > 0 and absi(rise) == width:
		_build_diagonal(left, width, signi(rise))
	else:
		push_warning("FenceRun %s: no art for the segment %s to %s" % [name, a, b])


func _build_flat(left: Vector2, width: int) -> void:
	var x := 0
	while x < width:
		var bay := mini(BAY, width - x)
		var panel := bay - 2 * PANEL_GAP + 1
		var at := left + Vector2(x, 0)
		if panel > 0:
			_add_panel(FLAT, at + Vector2(PANEL_GAP + panel / 2, 0), Vector2(-panel / 2, -13), panel)
		_note_pillar(at, 0)
		x += bay
	_note_pillar(left + Vector2(width, 0), 0)


func _build_slope(left: Vector2, width: int) -> void:
	var x := 0
	while x < width:
		var bay := mini(BAY, width - x)
		var at := left + Vector2(x, -x * SLOPE_RISE / BAY)
		var panel := mini(bay - 2 * PANEL_GAP + 1, SLOPE.get_width())
		if panel > 0:
			_add_panel(SLOPE, at + Vector2(BAY / 2, -SLOPE_RISE / 2), Vector2(PANEL_GAP - BAY / 2, -15), panel)
		_note_pillar(at, 0)
		x += bay
	_note_pillar(left + Vector2(width, -width * SLOPE_RISE / BAY), 0)


## direction: +1 runs down to the right, -1 runs up to the right.
func _build_diagonal(left: Vector2, width: int, direction: int) -> void:
	var texture := DIAG_DOWN if direction > 0 else DIAG_UP
	var x := 0
	while x < width:
		var step := mini(DIAG_STEP, width - x)
		var at := left + Vector2(x, x * direction)
		var offset := Vector2(-8, -21) if direction > 0 else Vector2(-8, -20)
		_add_panel(texture, at + Vector2(8, 8 * direction), offset, step)
		if x % DIAG_POST_STEP == 0:
			_note_pillar(at, DIAG_PILLAR_SORT)
		x += step
	_note_pillar(left + Vector2(width, width * direction), DIAG_PILLAR_SORT)


func _note_pillar(at: Vector2, sort_offset: int) -> void:
	var key := Vector2i(at)
	_pillars[key] = maxi(_pillars.get(key, 0), sort_offset)


func _add_panel(texture: Texture2D, at: Vector2, offset: Vector2, width: int) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "Panel_%03d" % get_child_count()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = offset
	sprite.position = at
	if width < texture.get_width():
		sprite.region_enabled = true
		sprite.region_rect = Rect2(0, 0, width, texture.get_height())
	_add_generated(sprite)


func _add_pillar(at: Vector2i, sort_offset: int) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "Pillar_%03d" % get_child_count()
	sprite.texture = PILLAR
	sprite.centered = false
	sprite.offset = Vector2(-3, -23 - sort_offset)
	sprite.position = Vector2(at) + Vector2(0, sort_offset)
	_add_generated(sprite)


## One body for the whole run. Each shape overlaps its neighbours by a footprint depth, so corners have no gap.
func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Collision"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	for index in points.size() - 1:
		var a := points[index]
		var b := points[index + 1]
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(a.distance_to(b) + FOOTPRINT_DEPTH, FOOTPRINT_DEPTH)
		var shape := CollisionShape2D.new()
		shape.name = "Segment_%03d" % index
		shape.shape = rectangle
		shape.position = (a + b) * 0.5 + Vector2(0, -FOOTPRINT_DEPTH * 0.5)
		shape.rotation = (b - a).angle()
		body.add_child(shape)
	_add_generated(body)


func _add_generated(piece: Node2D) -> void:
	piece.set_meta(GENERATED, true)
	add_child(piece)
	# No owner: generated pieces aren't baked into the saved scene a second time.
