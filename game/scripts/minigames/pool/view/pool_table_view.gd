class_name PoolTableView
extends Node2D
## The pool table from above (PD-102), drawn in code: the wooden frame, the cloth, the cushions and the six pockets
## from PoolTable's own numbers, the sixteen balls (PoolBallArt) with their shadows, the balls that drop, the cue and
## the aiming guide (its child). The table itself never changes, so a child under the balls draws it once; what a shot
## stirs up is PoolFx's. The node stands at the top left corner of the playing surface, so it draws in table
## units. Balls move between two ticks of the match, so they glide at any frame rate. A view only: it reads the
## PoolMatch and never changes it. advance() once after every tick of the match.

const INK := Color("222034")
const WOOD := Color("70483f")
const WOOD_LIGHT := Color("ad7560")
const WOOD_DARK := Color("674c3b")
const FELT := Color("0954d3")
const FELT_DARK := Color("0f2c96")
const MARK := Color(0.5, 0.63, 0.9, 0.6)
const HOLE := Color("1b1a2b")
const LINER := Color("3f3f55")
const SIGHT := Color("eee5cf")
const CUE_WOOD := Color("dfbf8a")
const CUE_GRIP := Color("674c3b")
const RING := Color("ffda82")
const BLOCKED := Color("c46c56")
const CHALK := Color("7fa0e6")
## The frame around the playing surface and the cushion's depth.
const FRAME := 16.0
const CUSHION := 5.0
## Ticks a potted ball takes to sink.
const DROP_TICKS := 14
## A ball that moved farther than this for each tick gone by was put there (a re-spot, a new rack): it does not glide.
const CUT := 40.0
## Ticks the cue follows through after a shot, and ticks the balls to play are marked at the start of a turn.
const FOLLOW_TICKS := 18
const MARK_TICKS := 75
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
## A ring around the cue ball: it may be picked up; `hand_blocked`: it cannot lie where the pointer is.
var hand_ring: bool = false
var hand_blocked: bool = false
## A hit-stop holds the drawing (GameFeel): the balls stay where the last advance() put them.
var frozen: bool = false
var guide: PoolAimGuide
var fx: PoolFx
var _surface: Node2D
## The lamp's light on the cloth. Kept: the table is drawn once, and its picture has to outlive that.
var _lamp: Texture2D
## The cue after a shot: where the cue ball lay, its direction and power, and the ticks since (-1: none).
var _follow_at := Vector2.ZERO
var _follow_aim: float = 0.0
var _follow_power: float = 0.0
var _follow_age: int = -1
## The balls marked as the ones to play, and the ticks left.
var _marked := PackedInt32Array()
var _marked_left: int = 0
## The match's tick at the last advance().
var _seen: int = 0
var _from := PackedVector2Array()
var _to := PackedVector2Array()
var _was := PackedByteArray()
var _turns: Array[Basis] = []
## Balls on their way down a pocket: {ball, from, to, age}.
var _drops: Array[Dictionary] = []
var _paused: bool = false
var _home := Vector2.ZERO
var _points := PackedVector2Array()
var _colours := PackedColorArray()
var _indices := PackedInt32Array()


func _ready() -> void:
	_home = position
	# The light on the balls is one small picture, drawn at any size.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_surface = Node2D.new()
	_surface.name = "Surface"
	_surface.show_behind_parent = true
	_surface.draw.connect(_draw_surface)
	add_child(_surface)
	fx = PoolFx.new()
	fx.name = "Fx"
	fx.show_behind_parent = true
	fx.place = ball_at
	add_child(fx)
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
	_seen = game.ticks
	_follow_age = -1
	_marked_left = 0
	hand_blocked = false
	stick_shown = false
	pull = 0.0
	guide.clear()
	fx.clear()
	position = _home
	_surface.queue_redraw()
	queue_redraw()


## Stands the table at `at` with `size` as its scale (the screen fits it between its controls).
func stand(at: Vector2, size: float) -> void:
	position = at
	scale = Vector2(size, size)
	_home = at


## A shot was struck from where the cue ball lies: the cue goes on through and is taken away.
func strike(angle: float, power: float) -> void:
	_follow_at = game.sim.pos[PoolSim.CUE]
	_follow_aim = angle
	_follow_power = power
	_follow_age = 0
	_marked_left = 0
	fx.strike(_follow_at, Vector2.from_angle(angle), power)


## Marks the balls to play for a moment (the start of the player's turn).
func mark(balls: PackedInt32Array) -> void:
	_marked = balls
	_marked_left = MARK_TICKS


## Whether `ball` is drawn on the table (what the last advance() saw, not the match's own state).
func shows(ball: int) -> bool:
	return _was[ball] == 0


func is_following() -> bool:
	return _follow_age >= 0


func marked() -> PackedInt32Array:
	return _marked if _marked_left > 0 else PackedInt32Array()


func set_paused(paused: bool) -> void:
	_paused = paused


## One tick of the match went by.
func advance() -> void:
	if game == null:
		return
	var sim := game.sim
	var radius := sim.table.ball_radius
	var passed := maxi(game.ticks - _seen, 1)
	var reach := CUT * passed
	_seen = game.ticks
	_from = _to
	_to = sim.pos.duplicate()
	for ball in PoolSim.BALLS:
		var potted := sim.potted[ball]
		if potted != 0 and _was[ball] == 0 and potted <= sim.table.pockets.size():
			_drops.append({"ball": ball, "from": _from[ball], "to": sim.table.pockets[potted - 1], "age": 0})
		var step := _to[ball] - _from[ball]
		if potted != 0 or _was[ball] != 0 or step.length_squared() > reach * reach:
			_from[ball] = _to[ball]
		elif step != Vector2.ZERO:
			# A rolling ball turns about the level axis across its way; side spin turns it about the upright one.
			var basis := Basis(Vector3(-step.y, step.x, 0.0).normalized(), step.length() / radius) * _turns[ball]
			_turns[ball] = basis.orthonormalized()
		if sim.side[ball] != 0.0 and potted == 0:
			_turns[ball] = Basis(Vector3.BACK, sim.side[ball] * PoolSim.DT / radius) * _turns[ball]
	_was = sim.potted.duplicate()
	# A cue ball carried by hand leaves no streak.
	fx.advance(_from, _to, _was, passed if game.phase == PoolMatch.Phase.MOVING else 0)
	if _follow_age >= 0:
		_follow_age += 1
		if _follow_age >= FOLLOW_TICKS:
			_follow_age = -1
	_marked_left = maxi(_marked_left - 1, 0)
	for index in range(_drops.size() - 1, -1, -1):
		_drops[index].age += 1
		if _drops[index].age >= DROP_TICKS:
			_drops.remove_at(index)


## Where `ball` is drawn now, between its last two ticks.
func ball_at(ball: int) -> Vector2:
	if _paused or frozen:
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
	fx.refresh()


func _draw() -> void:
	if game == null:
		return
	var radius := game.table.ball_radius
	# What is drawn is the table of the last advance(), also while a hit-stop holds it: _was, not the match's own.
	var on_table: Array[int] = []
	for ball in PoolSim.BALLS:
		if _was[ball] == 0:
			on_table.append(ball)
	for drop in _drops:
		_draw_drop(drop, radius)
	_points.clear()
	_colours.clear()
	_indices.clear()
	for ball in on_table:
		_draw_disc(self, ball_at(ball) + Vector2(1.8, 2.4), radius, PoolBallArt.SHADOW)
	for ball in on_table:
		var at := ball_at(ball)
		_draw_disc(self, at, radius, PoolBallArt.INK)
		_draw_disc(self, at, radius - 0.7, PoolBallArt.body(ball))
		for cap: Array in PoolBallArt.caps(ball):
			PoolBallArt.add_cap(_points, _colours, _indices, at, radius - 0.7, _turns[ball].z * float(cap[0]), cap[1],
					PoolBallArt.WHITE)
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, _points, _colours)
	var light := PoolBallArt.light()
	for ball in on_table:
		draw_texture_rect(light, Rect2(ball_at(ball) - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false)
	_draw_marks(radius)
	if _was[PoolSim.CUE] == 0:
		if hand_ring:
			var beat := 0.5 if fx.reduced else 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
			draw_arc(ball_at(PoolSim.CUE), radius + 3.0 + beat * 1.5, 0.0, TAU, 28,
					BLOCKED if hand_blocked else Color(RING, 0.65 + 0.35 * beat), 1.5)
		if stick_shown:
			var gap := radius + STICK_GAP + maxf(pull, -0.1) * STICK_PULL
			_draw_stick(ball_at(PoolSim.CUE) - Vector2.from_angle(aim) * gap, aim, 1.0)
	if _follow_age >= 0 and not stick_shown:
		_draw_follow(radius)


static func _draw_disc(canvas: CanvasItem, at: Vector2, radius: float, colour: Color) -> void:
	canvas.draw_texture_rect(PoolBallArt.disc(), Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, colour)


## A ball going down: it slides to the pocket's middle, smaller and darker.
func _draw_drop(drop: Dictionary, radius: float) -> void:
	var share := float(drop.age) / DROP_TICKS
	var at: Vector2 = (drop.from as Vector2).lerp(drop.to, minf(share * 2.0, 1.0))
	var size := radius * (1.0 - share * 0.55)
	_draw_disc(self, at, size, Color(PoolBallArt.body(drop.ball).darkened(share * 0.75), 1.0 - share * share))
	draw_texture_rect(PoolBallArt.light(), Rect2(at - Vector2(size, size), Vector2(size, size) * 2.0), false, Color(1.0, 1.0, 1.0, 1.0 - share))


## Rings around the balls to play, going out.
func _draw_marks(radius: float) -> void:
	if _marked_left <= 0:
		return
	var fade := minf(_marked_left / 25.0, 1.0)
	var beat := 0.5 if fx.reduced else 0.5 + 0.5 * sin(_marked_left * 0.21)
	for ball in _marked:
		if _was[ball] == 0:
			draw_arc(ball_at(ball), radius + 2.0 + beat, 0.0, TAU, 24, Color(RING, fade * (0.55 + 0.35 * beat)), 1.2)


## The cue after the shot: a little past where the ball lay, then back and away.
func _draw_follow(radius: float) -> void:
	var share := float(_follow_age) / FOLLOW_TICKS
	var through := (4.0 + 16.0 * _follow_power) * sin(minf(share * 2.4, 1.0) * PI * 0.5)
	var back := maxf(share - 0.42, 0.0) * 34.0
	var along := Vector2.from_angle(_follow_aim)
	_draw_stick(_follow_at + along * (through - back - radius), _follow_aim, 1.0 - smoothstep(0.55, 1.0, share))


## The table, drawn once (it never changes): the frame, the lit cloth, the cushions and the pockets.
func _draw_surface() -> void:
	if game == null:
		return
	var table := game.table
	if standalone:
		_surface.draw_rect(Rect2(-position, Vector2(640.0, 360.0)), FLOOR)
	var size := Vector2(table.width, table.height)
	var outer := Rect2(-Vector2(FRAME, FRAME), size + Vector2(FRAME, FRAME) * 2.0)
	_surface.draw_rect(Rect2(outer.position + Vector2(3.0, 4.0), outer.size), Color(INK, 0.35))
	_surface.draw_rect(outer.grow(1.0), INK)
	_surface.draw_rect(outer, WOOD)
	# The frame's edges: lit from the top left.
	_surface.draw_rect(Rect2(outer.position, Vector2(outer.size.x, 2.0)), WOOD_LIGHT)
	_surface.draw_rect(Rect2(outer.position, Vector2(2.0, outer.size.y)), WOOD_LIGHT)
	_surface.draw_rect(Rect2(outer.position + Vector2(0.0, outer.size.y - 2.0), Vector2(outer.size.x, 2.0)), WOOD_DARK)
	_surface.draw_rect(Rect2(outer.position + Vector2(outer.size.x - 2.0, 0.0), Vector2(2.0, outer.size.y)), WOOD_DARK)
	for grain in 3:
		var inset := 4.5 + grain * 2.5
		_surface.draw_rect(outer.grow(-inset), Color(WOOD_DARK, 0.35), false, 0.5)
	_surface.draw_rect(Rect2(Vector2.ZERO, size).grow(CUSHION + 1.0), FELT_DARK.darkened(0.4))
	_surface.draw_rect(Rect2(Vector2.ZERO, size), FELT)
	# The lamp over the middle of the table: lighter there, darker in the corners.
	if _lamp == null:
		_lamp = _lamp_light()
	_surface.draw_texture_rect(_lamp, Rect2(Vector2.ZERO, size), false)
	_surface.draw_line(Vector2(table.head_x(), 0.0), Vector2(table.head_x(), table.height), MARK, 1.0)
	for spot: Vector2 in [table.foot_spot(), Vector2(table.head_x(), table.height * 0.5)]:
		_draw_disc(_surface, spot, 1.8, MARK)
	# The cushions' shadow on the cloth.
	for band in 3:
		_surface.draw_rect(Rect2(0.0, 0.0, table.width, 2.0 + band * 2.0), Color(INK, 0.09))
		_surface.draw_rect(Rect2(0.0, 0.0, 1.0 + band * 1.5, table.height), Color(INK, 0.09))
	for rail in table.rail_count:
		var from := table.seg_a[rail]
		var along := table.seg_d[rail]
		var to := from + along * table.seg_len[rail]
		var back := -table.seg_n[rail] * CUSHION
		_surface.draw_colored_polygon(PackedVector2Array([from, to, to + back - along * 3.0, from + back + along * 3.0]), FELT_DARK)
		_surface.draw_line(from + back * 0.12, to + back * 0.12, Color(MARK, 0.75), 1.0)
	for mark in range(1, 8):
		if mark != 4:
			_draw_sight(Vector2(table.width * mark / 8.0, -FRAME * 0.62))
			_draw_sight(Vector2(table.width * mark / 8.0, table.height + FRAME * 0.62))
	for mark in range(1, 4):
		_draw_sight(Vector2(-FRAME * 0.62, table.height * mark / 4.0))
		_draw_sight(Vector2(table.width + FRAME * 0.62, table.height * mark / 4.0))
	for pocket in table.pockets.size():
		var at := table.pockets[pocket]
		var hole := table.pocket_radii[pocket]
		_draw_disc(_surface, at, hole + 3.4, INK)
		_draw_disc(_surface, at, hole + 2.7, LINER)
		_surface.draw_arc(at, hole + 2.0, PI * 0.95, PI * 1.75, 20, Color(SIGHT, 0.28), 1.0)
		_draw_disc(_surface, at, hole + 1.0, HOLE)
		_draw_disc(_surface, at + Vector2(1.0, 1.5), hole - 2.0, HOLE.darkened(0.45))


static func _lamp_light() -> Texture2D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 0.56, 1.0])
	ramp.colors = PackedColorArray([Color(SIGHT, 0.17), Color(SIGHT, 0.0), Color(INK, 0.0), Color(INK, 0.34)])
	var lamp := GradientTexture2D.new()
	lamp.gradient = ramp
	lamp.width = 128
	lamp.height = 64
	lamp.fill = GradientTexture2D.FILL_RADIAL
	lamp.fill_from = Vector2(0.5, 0.5)
	lamp.fill_to = Vector2(1.12, 0.5)
	return lamp


func _draw_sight(at: Vector2) -> void:
	_surface.draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -2.0), at + Vector2(2.0, 0.0), at + Vector2(0.0, 2.0),
			at + Vector2(-2.0, 0.0)]), SIGHT)


## The cue with its tip at `tip`, pointing along `angle`: chalked tip, ferrule, a shaft that widens, and the wrapped grip.
func _draw_stick(tip: Vector2, angle: float, fade: float) -> void:
	var back := -Vector2.from_angle(angle)
	var across := back.orthogonal()
	var shadow := Vector2(3.0, 4.0)
	draw_line(tip + shadow, tip + back * STICK + shadow, Color(INK, 0.22 * fade), 3.0)
	_draw_shaft(tip, back, across, 0.0, STICK, 1.7, 3.1, Color(INK, fade))
	_draw_shaft(tip, back, across, 0.8, 2.4, 1.0, 1.0, Color(CHALK, fade))
	_draw_shaft(tip, back, across, 2.4, 6.0, 1.05, 1.1, Color(SIGHT, fade))
	_draw_shaft(tip, back, across, 6.0, STICK * 0.62, 1.1, 1.8, Color(CUE_WOOD, fade))
	_draw_shaft(tip, back, across, STICK * 0.62, STICK - 1.0, 1.8, 2.4, Color(CUE_GRIP, fade))
	for ring: float in [0.62, 0.66, 0.93]:
		_draw_shaft(tip, back, across, STICK * ring, STICK * ring + 1.5, 1.9, 1.9, Color(RING, 0.85 * fade))
	draw_line(tip + back * 7.0 - across * 0.4, tip + back * (STICK - 3.0) - across * 0.9, Color(1.0, 1.0, 1.0, 0.22 * fade), 0.7)


## A part of the cue between two distances from the tip, `thin` and `wide` its half widths there.
func _draw_shaft(tip: Vector2, back: Vector2, across: Vector2, from: float, to: float, thin: float, wide: float, colour: Color) -> void:
	draw_colored_polygon(PackedVector2Array([tip + back * from + across * thin, tip + back * to + across * wide,
			tip + back * to - across * wide, tip + back * from - across * thin]), colour)
