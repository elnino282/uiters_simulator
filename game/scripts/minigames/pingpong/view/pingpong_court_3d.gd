class_name PingpongCourt3D
extends Node3D
## The table-tennis court as a 3D scene (PD-104), drawn on the game's pixel grid: the corner of Tòa A floor 2 where
## the tables stand (cream tiles, the white louvred wall, white columns, a second table, a row of chairs), the
## table, the net, the ball with its shadow and the two paddles, and the Camera3D that PingpongCamera sets.
## No light and no shadow map: every surface is an unshaded colour of upl_core_v1 or a pixel texture
## (game/art_source/pingpong_room_v01), a block's faces take the tones of a light from the upper left
## (STYLE_GUIDE), and the ball, the paddles and the table have the 1 px ink outline of a prop.
## A view only: PingpongScreen tells it where things are and what happened.

const FLOOR_TILE: Texture2D = preload("res://assets/minigames/pingpong/pp_room_floor_v01.png")
const WALL_BAY: Texture2D = preload("res://assets/minigames/pingpong/pp_room_wall_v01.png")
const SUN_STRIP: Texture2D = preload("res://assets/minigames/pingpong/pp_room_sun_v01.png")
const COLUMN_FACE: Texture2D = preload("res://assets/minigames/pingpong/pp_room_column_v01.png")
const TABLE_TOP: Texture2D = preload("res://assets/minigames/pingpong/pp_table_top_v01.png")
const NET_MESH: Texture2D = preload("res://assets/minigames/pingpong/pp_net_v01.png")
const BALL_SKIN: Texture2D = preload("res://assets/minigames/pingpong/pp_ball_v01.png")
const HIT_SPARK: Texture2D = preload("res://assets/minigames/pingpong/pp_hit_v01.png")

const LIFT := 0.003
## The room, in metres: a floor tile, a bay of the wall, the wall's height and where it stands behind the far seat.
const TILE := 0.6
const BAY := 1.6
const WALL_HEIGHT := 3.0
const WALL_Z := -4.6
const ROOM_WIDTH := 19.2
const COLUMN := 0.5
## Ghosts of the ball behind a fast one, and how long a spark lasts (seconds).
const TRAIL := 3
const SPARK_TIME := 0.12

var params: PingpongParams
var view: PingpongViewParams
var camera: Camera3D
var ball: MeshInstance3D
var shadow: MeshInstance3D
var paddles: Array[Node3D] = []
## Sparks shown so far (tests).
var sparks_shown: int = 0
var _ball_edge: MeshInstance3D
var _trail: Array[MeshInstance3D] = []
var _trail_at: Array[Vector3] = []
var _spark: Sprite3D
var _spark_left: float = 0.0
var _shadow_table: StandardMaterial3D
var _shadow_floor: StandardMaterial3D
var _floor_y: float = 0.0
var _table_edge: MeshInstance3D


func build(match_params: PingpongParams, view_params: PingpongViewParams) -> void:
	params = match_params
	view = view_params
	_floor_y = -params.table_height
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = view.wall
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 60.0
	camera.fov = view.fov
	add_child(camera)
	camera.current = true
	_room()
	_table(Vector3.ZERO)
	# The ball, its outline, its shadow and its trail.
	var sphere := SphereMesh.new()
	sphere.radius = params.ball_radius * view.ball_scale
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	for ghost in TRAIL:
		var dot := _mesh(sphere, _flat(view.ball_trail))
		dot.scale = Vector3.ONE * (0.75 - 0.2 * ghost)
		dot.hide()
		_trail.append(dot)
	ball = _mesh(sphere, _textured(BALL_SKIN))
	_ball_edge = _outline(sphere, self)
	var disc := CylinderMesh.new()
	disc.top_radius = params.ball_radius * view.ball_scale * 1.1
	disc.bottom_radius = disc.top_radius
	disc.height = 0.001
	disc.radial_segments = 12
	_shadow_table = _flat(view.shadow)
	_shadow_floor = _flat(view.shadow_floor)
	shadow = _mesh(disc, _shadow_table)
	paddles = [_paddle(view.paddle_mine, view.paddle_mine_rim), _paddle(view.paddle_theirs, view.paddle_theirs_rim)]
	_spark = Sprite3D.new()
	_spark.texture = HIT_SPARK
	_spark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_spark.shaded = false
	_spark.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_spark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_spark.no_depth_test = true
	_spark.hide()
	add_child(_spark)


func _process(delta: float) -> void:
	if _spark_left > 0.0:
		_spark_left -= delta
		if _spark_left <= 0.0:
			_spark.hide()


func set_camera(camera_transform: Transform3D) -> void:
	camera.transform = camera_transform
	_edge_width(_table_edge, Vector3(0.0, 0.0, params.half_length()))


## The ball at `at`, turned to `turned` (its spin so far); its shadow lies under it on the table, or on the floor
## beside the table. A ball faster than the view's `trail_speed` draws its last places (push_trail) behind it.
func set_ball(at: Vector3, turned: Basis = Basis.IDENTITY, speed: float = 0.0) -> void:
	ball.transform = Transform3D(turned, at)
	_ball_edge.position = at
	_edge_width(_ball_edge, at)
	var over_table := absf(at.x) <= params.half_width() and absf(at.z) <= params.half_length() and at.y >= 0.0
	shadow.position = Vector3(at.x, LIFT if over_table else _floor_y + LIFT, at.z)
	shadow.material_override = _shadow_table if over_table else _shadow_floor
	# The shadow shrinks a little as the ball rises.
	var high := clampf((at.y - shadow.position.y) / 0.6, 0.0, 1.0)
	shadow.scale = Vector3.ONE * lerpf(1.0, 0.6, high)
	var fast := speed >= view.trail_speed
	for ghost in TRAIL:
		var index := ghost + 1
		_trail[ghost].visible = fast and index < _trail_at.size()
		if _trail[ghost].visible:
			_trail[ghost].position = _trail_at[index]


## The ball's place at a tick of the match: its trail is its places at the last ticks, whatever the frame rate.
func push_trail(at: Vector3) -> void:
	_trail_at.push_front(at)
	if _trail_at.size() > TRAIL + 1:
		_trail_at.resize(TRAIL + 1)


## Forgets the ball's trail (a new point).
func clear_trail() -> void:
	_trail_at.clear()
	for dot in _trail:
		dot.hide()


## The paddle of `seat` at `at`: it leans outward with its place across the table, and with its `swing` (m/s, the
## table's frame) it leans into a sideways stroke and tips forward into a forward one.
func set_paddle(seat: int, at: Vector3, swing: Vector3 = Vector3.ZERO) -> void:
	var paddle := paddles[seat]
	var turn := 1.0 if seat == 0 else -1.0
	paddle.position = at
	var lean := deg_to_rad(view.lean_degrees) * clampf(at.x * turn / params.reach_x, -1.0, 1.0)
	lean += deg_to_rad(view.swing_lean) * clampf(swing.x * turn / view.swing_full, -1.0, 1.0)
	var tip := deg_to_rad(view.swing_tip) * clampf(-swing.z * turn / view.swing_full, -0.5, 1.0)
	paddle.rotation = Vector3(-tip * turn, 0.0, -lean * turn)
	for edge in paddle.get_meta(&"edges") as Array:
		_edge_width(edge as MeshInstance3D, at)


## A flash where something met the ball at `at` (`strength`: m/s of the meeting).
func spark(at: Vector3, strength: float) -> void:
	sparks_shown += 1
	_spark.position = at
	_spark.pixel_size = lerpf(view.spark_small, view.spark_big, clampf(strength / view.swing_full, 0.0, 1.0))
	_spark.show()
	_spark_left = SPARK_TIME


# --- the room ----------------------------------------------------------------------------------------------------
func _room() -> void:
	# The tiled floor, and daylight through the louvres on it before the wall.
	_quad(Vector2(ROOM_WIDTH, 12.0), Vector3(0.0, _floor_y, -1.0), &"up", _textured(FLOOR_TILE, Vector2(ROOM_WIDTH / TILE, 12.0 / TILE)))
	_quad(Vector2(ROOM_WIDTH, 0.8), Vector3(0.0, _floor_y + LIFT, WALL_Z + 0.4), &"up", _textured(SUN_STRIP, Vector2(ROOM_WIDTH / BAY, 1.0), true))
	# The outer wall behind the far seat.
	_quad(Vector2(ROOM_WIDTH, WALL_HEIGHT), Vector3(0.0, _floor_y + WALL_HEIGHT * 0.5, WALL_Z), &"front", _textured(WALL_BAY, Vector2(ROOM_WIDTH / BAY, 1.0)))
	# Two white columns beside the table's far half, a second table beyond the left one, chairs along the wall.
	for side: float in [-1.0, 1.0]:
		_column(Vector3(side * 2.6, _floor_y, -2.2))
	_table(Vector3(-3.5, 0.0, -2.9), false)
	for chair in 4:
		_chair(Vector3(2.4 + chair * 0.5, _floor_y, WALL_Z + 0.45))


func _column(foot: Vector3) -> void:
	var middle := foot + Vector3(0.0, WALL_HEIGHT * 0.5, 0.0)
	_quad(Vector2(COLUMN, WALL_HEIGHT), middle + Vector3(0.0, 0.0, COLUMN * 0.5), &"front", _textured(COLUMN_FACE))
	_quad(Vector2(COLUMN, WALL_HEIGHT), middle + Vector3(-COLUMN * 0.5, 0.0, 0.0), &"left", _flat(view.column_lit))
	_quad(Vector2(COLUMN, WALL_HEIGHT), middle + Vector3(COLUMN * 0.5, 0.0, 0.0), &"right", _flat(view.column_shade))
	for side: float in [-1.0, 1.0]:
		_quad(Vector2(COLUMN, 0.3), foot + Vector3(side * (COLUMN * 0.5 + LIFT), 0.15, 0.0), &"left" if side < 0.0 else &"right",
				_flat(view.skirting if side < 0.0 else view.skirting_shade))


func _chair(foot: Vector3) -> void:
	_block(Vector3(0.42, 0.05, 0.4), foot + Vector3(0.0, 0.45, 0.0), view.chair_lit, view.chair, view.chair, view.chair_shade)
	_block(Vector3(0.42, 0.4, 0.04), foot + Vector3(0.0, 0.7, -0.2), view.chair_lit, view.chair, view.chair, view.chair_shade)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(0.03, 0.45, 0.03), foot + Vector3(side * 0.18, 0.225, 0.15), view.table_leg, view.table_leg, view.table_leg, view.table_edge)


## A table with its middle at `at` (the top at y = at.y). `mine`: the one played on, with its outline.
func _table(at: Vector3, mine: bool = true) -> void:
	var half_w := params.half_width()
	var half_l := params.half_length()
	var apron := params.table_thickness
	_quad(Vector2(params.table_width, params.table_length), at, &"up", _textured(TABLE_TOP))
	_quad(Vector2(params.table_width, apron), at + Vector3(0.0, -apron * 0.5, half_l), &"front", _flat(view.table_edge))
	_quad(Vector2(params.table_length, apron), at + Vector3(-half_w, -apron * 0.5, 0.0), &"left", _flat(view.table_edge))
	_quad(Vector2(params.table_length, apron), at + Vector3(half_w, -apron * 0.5, 0.0), &"right", _flat(view.ink))
	if mine:
		var slab := BoxMesh.new()
		slab.size = Vector3(params.table_width, apron, params.table_length)
		_table_edge = _outline(slab, self)
		_table_edge.position = at + Vector3(0.0, -apron * 0.5 - 0.004, 0.0)
	# Folding legs on wheels, with a bar between each pair.
	var leg := params.table_height - apron - 0.06
	for end: float in [-1.0, 1.0]:
		var z := end * (half_l - 0.35)
		for side: float in [-1.0, 1.0]:
			var foot := at + Vector3(side * (half_w - 0.22), -params.table_height, z)
			_block(Vector3(0.04, leg, 0.04), foot + Vector3(0.0, 0.06 + leg * 0.5, 0.0), view.table_leg, view.table_leg, view.table_leg_lit, view.table_edge)
			_block(Vector3(0.07, 0.06, 0.07), foot + Vector3(0.0, 0.03, 0.0), view.ink, view.ink, view.ink, view.ink)
		_block(Vector3(params.table_width - 0.44, 0.03, 0.03), at + Vector3(0.0, -params.table_height + 0.2, z), view.table_leg_lit, view.table_leg, view.table_leg, view.table_edge)
	# The net, its tape and its posts.
	var net_width := params.table_width + 2.0 * params.net_overhang
	var mesh_height := params.net_height - 0.015
	_quad(Vector2(net_width, mesh_height), at + Vector3(0.0, mesh_height * 0.5, 0.0), &"front",
			_textured(NET_MESH, Vector2(net_width / 0.1, mesh_height / 0.1), true))
	_block(Vector3(net_width, 0.015, 0.01), at + Vector3(0.0, params.net_height - 0.0075, 0.0), view.net_tape, view.net_tape, view.net_tape, view.net_tape)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(0.02, params.net_height + 0.02, 0.02), at + Vector3(side * net_width * 0.5, params.net_height * 0.5, 0.0),
				view.ink, view.ink, view.ink, view.ink)


func _paddle(face: Color, rim: Color) -> Node3D:
	var paddle := Node3D.new()
	add_child(paddle)
	var blade := CylinderMesh.new()
	blade.top_radius = view.blade_radius
	blade.bottom_radius = view.blade_radius
	blade.height = 0.012
	blade.radial_segments = 20
	var wood := _mesh(blade, _flat(rim), paddle)
	wood.rotation.x = PI * 0.5
	var rubber := CylinderMesh.new()
	rubber.top_radius = view.blade_radius - 0.012
	rubber.bottom_radius = rubber.top_radius
	rubber.height = 0.016
	rubber.radial_segments = 20
	var skin := _mesh(rubber, _flat(face), paddle)
	skin.rotation.x = PI * 0.5
	var handle := BoxMesh.new()
	handle.size = Vector3(0.03, 0.1, 0.02)
	var grip := _mesh(handle, _flat(view.paddle_handle), paddle)
	grip.position.y = -view.blade_radius - 0.04
	var blade_edge := _outline(blade, paddle)
	blade_edge.rotation.x = PI * 0.5
	var grip_edge := _outline(handle, paddle)
	grip_edge.position = grip.position
	paddle.set_meta(&"edges", [blade_edge, grip_edge])
	return paddle


# --- pieces ------------------------------------------------------------------------------------------------------
## A block as the camera sees it: its top and its faces toward the near seat, the left and the right, each in its
## own tone (the light comes from the upper left).
func _block(size: Vector3, at: Vector3, top: Color, front: Color, left: Color, right: Color) -> void:
	_quad(Vector2(size.x, size.z), at + Vector3(0.0, size.y * 0.5, 0.0), &"up", _flat(top))
	_quad(Vector2(size.x, size.y), at + Vector3(0.0, 0.0, size.z * 0.5), &"front", _flat(front))
	_quad(Vector2(size.z, size.y), at + Vector3(-size.x * 0.5, 0.0, 0.0), &"left", _flat(left))
	_quad(Vector2(size.z, size.y), at + Vector3(size.x * 0.5, 0.0, 0.0), &"right", _flat(right))


## A flat rectangle with its middle at `at`, facing up, the near seat ("front"), the left or the right.
func _quad(size: Vector2, at: Vector3, facing: StringName, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	var quad := _mesh(mesh, material)
	quad.position = at
	match facing:
		&"up":
			quad.rotation.x = -PI * 0.5
		&"left":
			quad.rotation.y = -PI * 0.5
		&"right":
			quad.rotation.y = PI * 0.5
	return quad


func _flat(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	return material


## An unshaded pixel texture, repeated `repeat` times across the surface; `cut`: its clear pixels are holes.
func _textured(texture: Texture2D, repeat: Vector2 = Vector2.ONE, cut: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.texture_repeat = true
	material.uv1_scale = Vector3(repeat.x, repeat.y, 1.0)
	if cut:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = 0.5
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## The ink outline of a prop: the same mesh grown outward and seen from inside, behind the prop itself.
func _outline(mesh: Mesh, parent: Node3D) -> MeshInstance3D:
	var material := _flat(view.ink)
	material.cull_mode = BaseMaterial3D.CULL_FRONT
	material.grow = true
	return _mesh(mesh, material, parent)


## Makes the outline `edge` of a prop at `at` one pixel of the canvas wide.
func _edge_width(edge: MeshInstance3D, at: Vector3) -> void:
	var away := maxf(-(camera.transform.affine_inverse() * at).z, 0.1)
	var pixel := away * tan(deg_to_rad(camera.fov) * 0.5) / (view.pixel_rows * 0.5)
	(edge.material_override as StandardMaterial3D).grow_amount = pixel * view.outline_pixels


func _mesh(mesh: Mesh, material: StandardMaterial3D, parent: Node3D = self) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
