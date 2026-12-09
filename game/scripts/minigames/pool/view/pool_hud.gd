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
const BANNER_TICKS := 80

var game: PoolMatch
## The seat shown on the left (the player's own).
var left_seat: int = 0
var _banner_left: int = 0
## Drawn over the strip: the trays and the bar of the player at the table.
var _trays: Control
@onready var _names: Array[Label] = [%NameLeft, %NameRight]
@onready var _faces: Array[TextureRect] = [%FaceLeft, %FaceRight]


func _ready() -> void:
	_trays = Control.new()
	_trays.name = "Trays"
	_trays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trays.draw.connect(_draw_trays)
	add_child(_trays)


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
		var start := TRAY_LEFT if side == 0 else TRAY_RIGHT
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
			_trays.draw_rect(Rect2(label.position.x, TURN_BAR_Y, label.size.x, 2.0), GOLD)
