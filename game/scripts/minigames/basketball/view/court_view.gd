class_name CourtView
extends Control
## The court of Ném bóng seen through the ShotCamera (G6, after the owner's photos of the court behind Tòa C): the
## green ground with sunlit patches, the concrete walk (light grey, poured in big slabs: stains, leaf shade, joints,
## hairline cracks, a few dry leaves), the CourtBackdrop picture (building, trees, hedge, kerb), the white lines
## (baseline, key with hash marks, free-throw and restricted arcs, three-point line), the white lattice stand on its
## frame base, the backboard with its target square, the rim and the net. Two nodes share this script: the GROUND part
## (everything on the ground and behind) and the HOOP part (stand, board, net, rim), so the screen can draw a ball that
## passes behind the board between them. The rim shakes 1 px when a ball touches it and the net swings after a make
## (longer after a Hoàn hảo). draw_front() draws the net and the rim's front half over a ball that drops through.

const GROUND := Color("365b3d")
const SUNLIT := Color("527a49")
const CONCRETE := Color("c7c7b3")
const CONCRETE_SHADE := Color("9b9c91")
const CONCRETE_JOINT := Color("696a6a")
const DRY_LEAVES := [Color("ad7560"), Color("d7a17d")]
## The walk's details come from this seed, so they look the same every time.
const WALK_SEED := 316
const LINE := Color("eee5cf")
const STAND_SHADE := Color("9b9c91")
const BOARD_EDGE := Color("3f3f55")
const INK := Color("222034")
const RIM := Color("c46c56")
const RIM_LOCKED := Color("e5ac69")
const RIM_SHAKE_SECONDS := 0.2
const BOARD_FLASH_SECONDS := 0.18
const NET_SECONDS := 0.4
const NET_STRONG_SECONDS := 0.6
## Court lines are cut into pieces this long, so they bend with the perspective and clip at the eye.
const PIECE := 6.0
## Sunlit patches on the ground: centre x, y and radius (court units).
const PATCHES := [Vector3(-120, 40, 22), Vector3(60, 90, 18), Vector3(150, 10, 20), Vector3(-40, -20, 14),
		Vector3(-210, 120, 20), Vector3(220, 100, 18)]
## How far the ground lines (baseline, walk) run to each side.
const REACH := 800.0

enum Part { GROUND, HOOP }

@export var part: Part = Part.GROUND

var params: ShootoutParams
var camera: ShotCamera
var aim_locked: bool = false:
	set(value):
		if aim_locked != value:
			aim_locked = value
			queue_redraw()
## How far the hoop has slid to the side (court units): the whole HOOP part moves, its stand included.
var hoop_x: float = 0.0:
	set(value):
		if hoop_x != value:
			hoop_x = value
			queue_redraw()
var _backdrop: Texture2D
## The walk's leaf shade (x, y, radius), hairline cracks (court polylines) and dry leaves (court points).
var _shade: Array[Vector3] = []
var _cracks: Array = []
var _leaves: Array[Vector3] = []
var _rim_left: float = 0.0
var _board_flash_left: float = 0.0
var _net_left: float = 0.0
var _net_total: float = NET_SECONDS


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if part == Part.GROUND:
		_backdrop = ImageTexture.create_from_image(CourtBackdrop.build())


func rim_hit() -> void:
	_rim_left = RIM_SHAKE_SECONDS
	queue_redraw()


func board_hit() -> void:
	_board_flash_left = BOARD_FLASH_SECONDS
	queue_redraw()


## The net swings after a make; `strong` (Hoàn hảo) swings longer.
func swish(strong: bool) -> void:
	_net_total = NET_STRONG_SECONDS if strong else NET_SECONDS
	_net_left = _net_total


func _process(delta: float) -> void:
	if _rim_left > 0.0 or _board_flash_left > 0.0 or _net_left > 0.0:
		_rim_left = maxf(_rim_left - delta, 0.0)
		_board_flash_left = maxf(_board_flash_left - delta, 0.0)
		_net_left = maxf(_net_left - delta, 0.0)
		queue_redraw()


## Pixels the rim is shaken sideways now (alternating ±1 while shaking).
func rim_offset() -> int:
	if _rim_left <= 0.0:
		return 0
	return 1 if int(_rim_left * 40.0) % 2 == 0 else -1


## Where the backdrop's top-left corner goes now (whole pixels).
func backdrop_origin() -> Vector2:
	var ground := camera.project(Vector3(0, params.backdrop_y, 0))
	return (ground - Vector2(CourtBackdrop.WIDTH / 2.0, CourtBackdrop.HEIGHT)).round()


func _p(point: Vector3) -> Vector2:
	return camera.project(point + Vector3(hoop_x, 0, 0)).round()


## A court polyline cut into short pieces; pieces behind the eye are dropped.
func _line(canvas: CanvasItem, points: Array[Vector3], colour: Color, width: float = 2.0) -> void:
	for i in points.size() - 1:
		var pieces := maxi(1, ceili(points[i].distance_to(points[i + 1]) / PIECE))
		for k in pieces:
			var a := points[i].lerp(points[i + 1], float(k) / pieces)
			var b := points[i].lerp(points[i + 1], float(k + 1) / pieces)
			if camera.is_visible(a) and camera.is_visible(b):
				canvas.draw_line(_p(a), _p(b), colour, width)


func _arc(centre: Vector2, radius: float, from: float, to: float, z: float = 0.0, count: int = 32) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i in count + 1:
		var angle := lerpf(from, to, float(i) / count)
		points.append(Vector3(centre.x + cos(angle) * radius, centre.y + sin(angle) * radius, z))
	return points


## A filled court polygon, clipped at the eye.
func _quad(canvas: CanvasItem, corners: Array[Vector3], colour: Color) -> void:
	var points := PackedVector2Array()
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var depth_a := camera.depth(a) - params.near
		var depth_b := camera.depth(b) - params.near
		if depth_a > 0.0:
			_add_point(points, _p(a))
		if (depth_a > 0.0) != (depth_b > 0.0):
			_add_point(points, _p(a.lerp(b, depth_a / (depth_a - depth_b))))
	if points.size() >= 3 and points[0] == points[points.size() - 1]:
		points.remove_at(points.size() - 1)
	# Far, tiny shapes round to too few pixels (or fold over themselves): skip them.
	if points.size() >= 3 and absf(_area(points)) >= 2.0 and not Geometry2D.triangulate_polygon(points).is_empty():
		canvas.draw_colored_polygon(points, colour)


func _add_point(points: PackedVector2Array, point: Vector2) -> void:
	if points.is_empty() or points[points.size() - 1] != point:
		points.append(point)


func _area(points: PackedVector2Array) -> float:
	var twice := 0.0
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		twice += a.x * b.y - b.x * a.y
	return twice / 2.0


func _draw() -> void:
	if part == Part.HOOP:
		_draw_stand()
		_draw_board()
		_draw_net(self)
		var rim_ring := _shake_all(_arc(Vector2.ZERO, params.rim_radius, 0.0, TAU, params.rim_z, 24))
		if aim_locked:
			_line(self, rim_ring, RIM_LOCKED, 3.0)
		_line(self, rim_ring, RIM)
		return
	var p := params
	draw_rect(Rect2(0, p.horizon_y, size.x, size.y - p.horizon_y), GROUND)
	for patch: Vector3 in PATCHES:
		var blob := _arc(Vector2(patch.x, patch.y), patch.z, 0.0, TAU, 0.0, 20)
		if blob.all(func(point: Vector3) -> bool: return camera.is_visible(point)):
			draw_colored_polygon(PackedVector2Array(blob.map(_p)), SUNLIT)
	_draw_concrete()
	draw_texture(_backdrop, backdrop_origin())
	_draw_lines()


## Seeded details of the concrete walk (made on the first draw, once params are set).
func _scatter_walk() -> void:
	var p := params
	var rng := RandomNumberGenerator.new()
	rng.seed = WALK_SEED
	var near_edge := p.baseline_y - 6.0
	for i in 40:
		_shade.append(Vector3(rng.randf_range(-REACH, REACH), rng.randf_range(p.backdrop_y + 6.0, near_edge - 4.0), rng.randf_range(6.0, 16.0)))
	for i in 9:
		var crack: Array[Vector3] = []
		var at := Vector2(rng.randf_range(-400, 400), rng.randf_range(p.backdrop_y + 10.0, near_edge - 10.0))
		for k in 5:
			crack.append(Vector3(at.x, at.y, 0))
			at += Vector2(rng.randf_range(4, 9), rng.randf_range(-4, 4))
		_cracks.append(crack)
	for i in 60:
		_leaves.append(Vector3(rng.randf_range(-REACH, REACH), rng.randf_range(p.backdrop_y, near_edge), 0))


## The walk between the baseline and the kerb: poured concrete in big slabs, not paving.
func _draw_concrete() -> void:
	if _shade.is_empty():
		_scatter_walk()
	var p := params
	var near_edge := p.baseline_y - 6.0
	_quad(self, [Vector3(-REACH, p.backdrop_y, 0), Vector3(REACH, p.backdrop_y, 0), Vector3(REACH, near_edge, 0),
			Vector3(-REACH, near_edge, 0)], CONCRETE)
	for blob in _shade:
		_quad(self, _arc(Vector2(blob.x, blob.y), blob.z, 0.0, TAU, 0.0, 10), CONCRETE_SHADE)
	var row := p.backdrop_y + p.slab_depth
	while row < near_edge:
		_line(self, [Vector3(-REACH, row, 0), Vector3(REACH, row, 0)], CONCRETE_JOINT, 1.0)
		row += p.slab_depth
	var column := -floorf(REACH / p.slab_width) * p.slab_width
	while column <= REACH:
		_line(self, [Vector3(column, p.backdrop_y, 0), Vector3(column, near_edge, 0)], CONCRETE_JOINT, 1.0)
		column += p.slab_width
	for crack: Array[Vector3] in _cracks:
		_line(self, crack, CONCRETE_JOINT, 1.0)
	for i in _leaves.size():
		if camera.is_visible(_leaves[i]):
			draw_rect(Rect2(_p(_leaves[i]), Vector2(2, 1)), DRY_LEAVES[i % DRY_LEAVES.size()])


func _draw_lines() -> void:
	var p := params
	var base := p.baseline_y
	var key_end := base + p.key_length
	var three := p.three_point_radius
	_line(self, [Vector3(-REACH, base, 0), Vector3(REACH, base, 0)], LINE)
	_line(self, [Vector3(-p.key_half_width, base, 0), Vector3(-p.key_half_width, key_end, 0),
			Vector3(p.key_half_width, key_end, 0), Vector3(p.key_half_width, base, 0)], LINE)
	for mark: float in [28.0, 52.0, 76.0, 100.0]:
		for side: float in [-1.0, 1.0]:
			var x := side * p.key_half_width
			_line(self, [Vector3(x, base + mark, 0), Vector3(x + side * 8.0, base + mark, 0)], LINE)
	_line(self, _arc(Vector2(0, key_end), p.free_throw_radius, 0.0, PI), LINE)
	_line(self, _arc(Vector2.ZERO, p.restricted_radius, 0.0, PI, 0.0, 16), LINE)
	var arc: Array[Vector3] = [Vector3(three, base, 0)]
	arc.append_array(_arc(Vector2.ZERO, three, 0.0, PI, 0.0, 64))
	arc.append(Vector3(-three, base, 0))
	_line(self, arc, LINE)


## The white lattice stand: two rails and rungs up to the backboard, on a rectangular frame base.
func _draw_stand() -> void:
	var p := params
	var y := p.stand_y
	var back := y - p.base_depth
	_line(self, [Vector3(-p.base_half_width, y, 0), Vector3(p.base_half_width, y, 0), Vector3(p.base_half_width, back, 0),
			Vector3(-p.base_half_width, back, 0), Vector3(-p.base_half_width, y, 0)], LINE, 3.0)
	_line(self, [Vector3(0, y, 0), Vector3(0, back, 0)], STAND_SHADE, 2.0)
	var top := p.board_z_min + 6.0
	for side: float in [-1.0, 1.0]:
		_line(self, [Vector3(side * p.stand_half_width, y, 0), Vector3(side * p.stand_half_width, y, top)], LINE, 3.0)
	var rung := 6.0
	while rung < top:
		_line(self, [Vector3(-p.stand_half_width, y, rung), Vector3(p.stand_half_width, y, rung)], LINE, 2.0)
		rung += 7.0
	_line(self, [Vector3(0, y, top), Vector3(0, p.board_y, top)], LINE, 3.0)


func _draw_board() -> void:
	var p := params
	var w := p.board_half_width
	var board: Array[Vector3] = [Vector3(-w, p.board_y, p.board_z_max), Vector3(w, p.board_y, p.board_z_max),
			Vector3(w, p.board_y, p.board_z_min), Vector3(-w, p.board_y, p.board_z_min)]
	_quad(self, board, LINE)
	board.append(board[0])
	_line(self, board, BOARD_EDGE)
	var square: Array[Vector3] = [Vector3(-12, p.board_y, p.rim_z + 22.0), Vector3(12, p.board_y, p.rim_z + 22.0),
			Vector3(12, p.board_y, p.rim_z + 4.0), Vector3(-12, p.board_y, p.rim_z + 4.0), Vector3(-12, p.board_y, p.rim_z + 22.0)]
	_line(self, square, RIM_LOCKED if _board_flash_left > 0.0 else INK, 2.5 if _board_flash_left > 0.0 else 2.0)
	_line(self, [Vector3(0, p.board_y, p.rim_z), Vector3(0, -p.rim_radius, p.rim_z)], RIM)


func _shaken(point: Vector3) -> Vector3:
	return point + Vector3(rim_offset() / maxf(camera.scale_at(point), 0.01), 0, 0)


func _shake_all(points: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for point in points:
		out.append(_shaken(point))
	return out


## The net: strings from the rim to a smaller ring below, stretching and swinging after a make.
func _draw_net(canvas: CanvasItem) -> void:
	var p := params
	var swing := 0.0
	var stretch := 0.0
	if _net_left > 0.0:
		var t := 1.0 - _net_left / _net_total
		swing = sin(t * TAU * 2.0) * 2.0 * (1.0 - t)
		stretch = 5.0 * (1.0 - t)
	for i in 8:
		var angle := TAU * i / 8.0
		var top := Vector3(cos(angle) * p.rim_radius, sin(angle) * p.rim_radius, p.rim_z)
		var bottom := Vector3(cos(angle) * p.rim_radius * 0.6 + swing, sin(angle) * p.rim_radius * 0.6, p.rim_z - 16.0 - stretch)
		_line(canvas, [_shaken(top), bottom], LINE, 1.0)
	_line(canvas, _arc(Vector2(swing, 0), p.rim_radius * 0.6, 0.0, TAU, p.rim_z - 16.0 - stretch, 16), LINE, 1.0)


## The net and the rim's front half, drawn on `canvas` over a ball that drops through.
func draw_front(canvas: CanvasItem) -> void:
	_draw_net(canvas)
	_line(canvas, _shake_all(_arc(Vector2.ZERO, params.rim_radius, 0.0, PI, params.rim_z, 12)), RIM)
