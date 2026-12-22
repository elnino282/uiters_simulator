class_name PoolHud
extends Control
## The pool match's HUD (PD-102): the strip along the top with each player's head, name and the balls of its group
## (the ones already potted faded; the 8 joins once the group is cleared), a bar under the name of the player at the
## table, the shot clock of an online match, the line under the table for what just happened, and the word shouted
## over the table at a foul, when the groups are settled and at the end. On a practice table only the left side
## shows, with all fifteen balls in its tray. A view only: PoolScreen tells it what to show.

const GOLD := Color("ffda82")
const RING := Color(0.93, 0.9, 0.81, 0.4)
const CLOCK_LOW := Color("c46c56")
const CLOCK_CALM := Color("eee5cf")
## The first ball of each tray, the step between two balls and their radius.
const TRAY_LEFT := Vector2(156.0, 12.0)
const TRAY_RIGHT := Vector2(484.0, 12.0)
const TRAY_STEP := 11.0
const ICON := 4.5
## Where the bar of the player at the table lies under its name.
const TURN_BAR_Y := 21.0
## Seconds left from which the clock turns red.
const LOW_SECONDS := 5
## The bar under the clock that runs out with it: its middle, and its size when full.
const CLOCK_BAR := Vector2(320.0, 21.0)
const CLOCK_BAR_SIZE := Vector2(72.0, 2.0)
## Ticks the bar under a name shines when that player's turn begins.
const TURN_TICKS := 45
const BANNER_TICKS := 80
const SAFE_CONTROLS: Array[NodePath] = [
	^"Strip", ^"%FaceLeft", ^"%NameLeft", ^"%Clock", ^"%NameRight", ^"%FaceRight", ^"%Status"
]

var game: PoolMatch
## The seat shown on the left (the player's own).
var left_seat: int = 0
var _banner_left: int = 0
var _turn_seen: int = -1
var _turn_left: int = 0
var _top_in: float = 0.0
var _base_offsets: Dictionary[String, Array] = {}
## Drawn over the strip: the trays and the bar of the player at the table.
var _trays: Control
@onready var _names: Array[Label] = [%NameLeft, %NameRight]
@onready var _faces: Array[TextureRect] = [%FaceLeft, %FaceRight]


func _ready() -> void:
	for path: NodePath in SAFE_CONTROLS:
		var node := get_node_or_null(path) as Control
		if node != null:
			_base_offsets[String(path)] = [node.offset_left, node.offset_top, node.offset_right, node.offset_bottom]
	_trays = Control.new()
	_trays.name = "Trays"
	_trays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trays.draw.connect(_draw_trays)
	add_child(_trays)


## Shifts the HUD strip and footer inside cutout insets without moving the center ball trays or viewport width.
func apply_safe_area(insets: Dictionary) -> void:
	var left_in := maxf(0.0, float(insets.get("left", 0.0)))
	var top_in := maxf(0.0, float(insets.get("top", 0.0)))
	var right_in := maxf(0.0, float(insets.get("right", 0.0)))
	var bottom_in := maxf(0.0, float(insets.get("bottom", 0.0)))
	_top_in = top_in
	_shift_node(^"Strip", 0.0, 0.0, 0.0, top_in)
	_shift_node(^"%FaceLeft", left_in, top_in, left_in, top_in)
	_shift_node(^"%NameLeft", left_in, top_in, 0.0, top_in)
	_shift_node(^"%Clock", 0.0, top_in, 0.0, top_in)
	_shift_node(^"%NameRight", 0.0, top_in, -right_in, top_in)
	_shift_node(^"%FaceRight", -right_in, top_in, -right_in, top_in)
	_shift_node(^"%Status", left_in, -bottom_in, -right_in, -bottom_in)
	if _trays != null:
		_trays.queue_redraw()


func _shift_node(path: NodePath, dl: float, dt: float, dr: float, db: float) -> void:
	var node := get_node_or_null(path) as Control
	var key := String(path)
	if node == null or not _base_offsets.has(key):
		return
	var base: Array = _base_offsets[key]
	node.offset_left = float(base[0]) + dl
	node.offset_top = float(base[1]) + dt
	node.offset_right = float(base[2]) + dr
	node.offset_bottom = float(base[3]) + db


## `names` by seat; `mine` is the seat on the left.
func setup(played: PoolMatch, names: PackedStringArray, mine: int) -> void:
	game = played
	left_seat = mine
	for side in 2:
		var seat := mine if side == 0 else 1 - mine
		_names[side].text = names[seat] if seat < names.size() else ""
		_names[side].visible = side == 0 or not game.practice
		_faces[side].visible = side == 0 or not game.practice
	(%Banner as Label).hide()
	_banner_left = 0
	_turn_seen = game.turn
	_turn_left = 0
	_trays.queue_redraw()


## Each side's head, by seat (a null keeps the place empty).
func show_faces(by_seat: Array[Texture2D]) -> void:
	for side in 2:
		var seat := left_seat if side == 0 else 1 - left_seat
		_faces[side].texture = by_seat[seat] if seat < by_seat.size() else null


## Shouts `text` over the table for a moment.
func shout(text: String) -> void:
	(%Banner as Label).text = text
	(%Banner as Label).show()
	_banner_left = BANNER_TICKS


func set_status(text: String) -> void:
	(%Status as Label).text = text


func status() -> String:
	return (%Status as Label).text


func banner() -> String:
	return (%Banner as Label).text if (%Banner as Label).visible else ""


## One tick: the clock, the banner's time and the trays.
func advance() -> void:
	if game == null:
		return
	if _banner_left > 0:
		_banner_left -= 1
		if _banner_left == 0 and game.phase != PoolMatch.Phase.FINISHED:
			(%Banner as Label).hide()
	var clock := %Clock as Label
	clock.visible = game.timed and game.phase == PoolMatch.Phase.AIM
	if clock.visible:
		var seconds := ceili(game.clock_left / 60.0)
		clock.text = "0:%02d" % seconds
		clock.add_theme_color_override(&"font_color", CLOCK_LOW if seconds <= LOW_SECONDS else CLOCK_CALM)
	_turn_left = maxi(_turn_left - 1, 0)
	if game.turn != _turn_seen:
		_turn_seen = game.turn
		_turn_left = TURN_TICKS
	_trays.queue_redraw()


## The balls of `seat`'s tray: its group's seven, then the 8 once they are gone (none while the table is open).
func tray_of(seat: int) -> PackedInt32Array:
	var list := PackedInt32Array()
	if game != null and game.practice:
		return PackedInt32Array(range(1, PoolSim.BALLS)) if seat == left_seat else list
	if game == null or game.groups[seat] == PoolRules.Group.NONE:
		return list
	var first := 1 if game.groups[seat] == PoolRules.Group.SOLIDS else 9
	for ball in range(first, first + 7):
		list.append(ball)
	if game.cleared(seat):
		list.append(PoolSim.EIGHT)
	return list


func _draw_trays() -> void:
	if game == null:
		return
	for side in (1 if game.practice else 2):
		var seat := left_seat if side == 0 else 1 - left_seat
		var start := (TRAY_LEFT if side == 0 else TRAY_RIGHT) + Vector2(0.0, _top_in)
		var step := TRAY_STEP if side == 0 else -TRAY_STEP
		var balls := tray_of(seat)
		if balls.is_empty():
			for slot in 7:
				_trays.draw_arc(start + Vector2(step * slot, 0.0), ICON - 0.5, 0.0, TAU, 12, RING, 1.0)
		for slot in balls.size():
			var ball := balls[slot]
			PoolBallArt.draw_icon(_trays, start + Vector2(step * slot, 0.0), ICON, ball, not game.sim.on_table(ball))
		if game.turn == seat and game.phase != PoolMatch.Phase.FINISHED and not game.practice:
			var label := _names[side]
			var bar := Rect2(label.position.x, TURN_BAR_Y + _top_in, label.size.x, 2.0)
			if _turn_left > 0:
				# The turn has just come here: a light behind the name that goes out.
				_trays.draw_rect(Rect2(bar.position.x, _top_in, bar.size.x, TURN_BAR_Y), Color(GOLD, 0.35 * _turn_left / TURN_TICKS))
			_trays.draw_rect(bar, GOLD)
	if (%Clock as Label).visible and game.params.shot_clock_ticks > 0:
		var share := clampf(game.clock_left / float(game.params.shot_clock_ticks), 0.0, 1.0)
		var full := Rect2(CLOCK_BAR + Vector2(-CLOCK_BAR_SIZE.x * 0.5, _top_in), CLOCK_BAR_SIZE)
		_trays.draw_rect(full, RING)
		_trays.draw_rect(Rect2(full.position, Vector2(full.size.x * share, full.size.y)),
				CLOCK_LOW if game.clock_left <= LOW_SECONDS * 60 else GOLD)
