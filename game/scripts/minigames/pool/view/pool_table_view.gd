class_name PoolTableView
extends Node2D
## The pool table from above (PD-102), drawn in code: the wooden frame, the cloth, the cushions and the six pockets
## from PoolTable's own numbers, the sixteen balls (PoolBallArt) with their shadows, the balls that drop, the cue and
## the aiming guide (its child). The node stands at the top left corner of the playing surface, so it draws in table
## units. Balls move between two ticks of the match, so they glide at any frame rate. A view only: it reads the
## PoolMatch and never changes it. advance() once after every tick of the match.

const INK := Color("222034")
const WOOD := Color("70483f")
const WOOD_LIGHT := Color("ad7560")
const FELT := Color("0954d3")
const FELT_DARK := Color("0f2c96")
const MARK := Color(0.5, 0.63, 0.9, 0.6)
const HOLE := Color("1b1a2b")
const LINER := Color("3f3f55")
const SIGHT := Color("eee5cf")
const CUE_WOOD := Color("dfbf8a")
const CUE_GRIP := Color("674c3b")
const RING := Color("ffda82")
## The frame around the playing surface and the cushion's depth.
const FRAME := 16.0
const CUSHION := 5.0
## Ticks a potted ball takes to sink.
const DROP_TICKS := 10
## A ball that moved farther than this in one tick was put there (a re-spot, a new rack): it does not glide.
const CUT := 40.0
const STICK := 132.0
## How far the cue stands off the cue ball, and how far full power pulls it back.
const STICK_GAP := 3.0
const STICK_PULL := 30.0
## Where the table stands on the 640 x 360 screen as a backdrop, and the floor around it.
const BACKDROP_AT := Vector2(88.0, 72.0)
const FLOOR := Color("3f3f55")

## A backdrop only (the menus behind their cards): the floor and an untouched table.
@export var standalone: bool = false

## The match on show.
var game: PoolMatch
## Whether the cue and the guide are on show, the direction they point (radians) and the pull of the cue (0…1;
## negative while the stroke goes through).
var stick_shown: bool = false
var aim: float = 0.0
var pull: float = 0.0
## A ring around the cue ball: it may be picked up.
var hand_ring: bool = false
var reduced_motion: bool = false
var guide: PoolAimGuide
var _from := PackedVector2Array()
var _to := PackedVector2Array()
var _was := PackedByteArray()
var _turns: Array[Basis] = []
## Balls on their way down a pocket: {ball, from, to, age}.
var _drops: Array[Dictionary] = []
var _paused: bool = false
var _shake: int = 0
var _home := Vector2.ZERO
var _points := PackedVector2Array()
var _colours := PackedColorArray()
var _indices := PackedInt32Array()


func _ready() -> void:
	_home = position
	guide = PoolAimGuide.new()
	guide.name = "Guide"
	add_child(guide)
	if standalone:
		position = BACKDROP_AT
		_home = position
		bind(PoolMatch.new())
		set_paused(true)


## Shows `played`, as it stands now.
func bind(played: PoolMatch) -> void:
	game = played
	_from = game.sim.pos.duplicate()
	_to = game.sim.pos.duplicate()
	_was = game.sim.potted.duplicate()
	_turns.clear()
	for ball in PoolSim.BALLS:
		_turns.append(Basis.from_euler(Vector3(ball * 1.3, ball * 2.1, ball * 0.7)))
	_drops.clear()
	stick_shown = false
	pull = 0.0
	guide.clear()
	position = _home
	queue_redraw()


func set_paused(paused: bool) -> void:
	_paused = paused


## One tick of the match went by.
func advance() -> void:
	if game == null:
		return
	var sim := game.sim
	var radius := sim.table.ball_radius
	_from = _to
	_to = sim.pos.duplicate()
	for ball in PoolSim.BALLS:
		var potted := sim.potted[ball]
		if potted != 0 and _was[ball] == 0 and potted <= sim.table.pockets.size():
			_drops.append({"ball": ball, "from": _from[ball], "to": sim.table.pockets[potted - 1], "age": 0})
		var step := _to[ball] - _from[ball]
		if potted != 0 or _was[ball] != 0 or step.length_squared() > CUT * CUT:
			_from[ball] = _to[ball]
		elif step != Vector2.ZERO:
			# A rolling ball turns about the level axis across its way; side spin turns it about the upright one.
			var basis := Basis(Vector3(-step.y, step.x, 0.0).normalized(), step.length() / radius) * _turns[ball]
			_turns[ball] = basis.orthonormalized()
		if sim.side[ball] != 0.0 and potted == 0:
			_turns[ball] = Basis(Vector3.BACK, sim.side[ball] * PoolSim.DT / radius) * _turns[ball]
	_was = sim.potted.duplicate()
	for index in range(_drops.size() - 1, -1, -1):
		_drops[index].age += 1
		if _drops[index].age >= DROP_TICKS:
			_drops.remove_at(index)
	if _shake > 0:
		_shake -= 1
		position = _home + (Vector2(_shake % 2 * 2 - 1, (_shake / 2) % 2 * 2 - 1) if _shake > 0 else Vector2.ZERO)


## The table shakes for `ticks` (a hard break); nothing with reduced motion.
func shake(ticks: int) -> void:
	if not reduced_motion:
		_shake = ticks


## Where `ball` is drawn now, between its last two ticks.
func ball_at(ball: int) -> Vector2:
	if _paused:
		return _to[ball]
	return _from[ball].lerp(_to[ball], Engine.get_physics_interpolation_fraction())


## A point of the screen in table units.
func to_table(screen_point: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * screen_point


## The rectangle of the whole table (frame included) on the screen.
func frame_rect() -> Rect2:
	var table := PoolMatch.TABLE if game == null else game.table
	return Rect2(_home - Vector2(FRAME, FRAME) * scale, (Vector2(table.width, table.height) + Vector2(FRAME, FRAME) * 2.0) * scale)


func drops() -> int:
	return _drops.size()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if game == null:
		return
	var table := game.table
	if standalone:
		draw_rect(Rect2(-position, Vector2(640.0, 360.0)), FLOOR)
	_draw_table(table)
	var sim := game.sim
	var radius := table.ball_radius
	for drop in _drops:
		var share := float(drop.age) / DROP_TICKS
		var at: Vector2 = (drop.from as Vector2).lerp(drop.to, share)
		draw_circle(at, radius * (1.0 - share * 0.6), Color(PoolBallArt.body(drop.ball), 1.0 - share * 0.5))
	_points.clear()
	_colours.clear()
	_indices.clear()
	for ball in PoolSim.BALLS:
		if sim.potted[ball] != 0:
			continue
		draw_circle(ball_at(ball) + Vector2(1.5, 2.0), radius, PoolBallArt.SHADOW)
	for ball in PoolSim.BALLS:
		if sim.potted[ball] != 0:
			continue
		var at := ball_at(ball)
		draw_circle(at, radius, PoolBallArt.INK)
		draw_circle(at, radius - 1.0, PoolBallArt.body(ball))
		for cap: Array in PoolBallArt.caps(ball):
			PoolBallArt.add_cap(_points, _colours, _indices, at, radius - 1.0, _turns[ball].z * float(cap[0]), cap[1],
					PoolBallArt.WHITE)
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, _points, _colours)
	if hand_ring and sim.potted[PoolSim.CUE] == 0:
		draw_arc(ball_at(PoolSim.CUE), radius + 3.0, 0.0, TAU, 24, RING, 1.0)
	if stick_shown and sim.potted[PoolSim.CUE] == 0:
		_draw_stick(ball_at(PoolSim.CUE), radius)


func _draw_table(table: PoolTable) -> void:
	var size := Vector2(table.width, table.height)
	var outer := Rect2(-Vector2(FRAME, FRAME), size + Vector2(FRAME, FRAME) * 2.0)
	draw_rect(outer.grow(1.0), INK)
	draw_rect(outer, WOOD)
	draw_rect(Rect2(outer.position, Vector2(outer.size.x, 2.0)), WOOD_LIGHT)
	draw_rect(Rect2(outer.position, Vector2(2.0, outer.size.y)), WOOD_LIGHT)
	draw_rect(Rect2(Vector2.ZERO, size), FELT)
	draw_line(Vector2(table.head_x(), 0.0), Vector2(table.head_x(), table.height), MARK, 1.0)
	draw_circle(table.foot_spot(), 1.5, MARK)
	for rail in table.rail_count:
		var from := table.seg_a[rail]
		var along := table.seg_d[rail]
		var to := from + along * table.seg_len[rail]
		var back := -table.seg_n[rail] * CUSHION
		draw_colored_polygon(PackedVector2Array([from, to, to + back - along * 3.0, from + back + along * 3.0]), FELT_DARK)
	for mark in range(1, 8):
		if mark == 4:
			continue
		var x := table.width * mark / 8.0
		draw_rect(Rect2(x - 1.0, -FRAME * 0.5 - 2.0, 2.0, 2.0), SIGHT)
		draw_rect(Rect2(x - 1.0, table.height + FRAME * 0.5, 2.0, 2.0), SIGHT)
	for mark in range(1, 4):
		var y := table.height * mark / 4.0
		draw_rect(Rect2(-FRAME * 0.5 - 2.0, y - 1.0, 2.0, 2.0), SIGHT)
		draw_rect(Rect2(table.width + FRAME * 0.5, y - 1.0, 2.0, 2.0), SIGHT)
	for pocket in table.pockets.size():
		draw_circle(table.pockets[pocket], table.pocket_radii[pocket] + 4.0, LINER)
		draw_circle(table.pockets[pocket], table.pocket_radii[pocket] + 1.0, HOLE)


func _draw_stick(cue: Vector2, radius: float) -> void:
	var back := -Vector2.from_angle(aim)
	var tip := cue + back * (radius + STICK_GAP + maxf(pull, -0.1) * STICK_PULL)
	var butt := tip + back * STICK
	draw_line(tip + back * 3.0, butt, INK, 4.0)
	draw_line(tip + back * 3.0, tip + back * (STICK * 0.6), CUE_WOOD, 2.0)
	draw_line(tip + back * (STICK * 0.6), butt - back, CUE_GRIP, 2.0)
	draw_line(tip, tip + back * 3.0, SIGHT, 2.0)
