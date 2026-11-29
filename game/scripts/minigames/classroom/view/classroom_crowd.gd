class_name ClassroomCrowd
extends Node2D
## The NPC classmates seated in the classroom (PD-067): a Y-sorted child of the classroom's World, named by its
## LevelFacade. ClassroomWiring hands it the NPCs of the room's state; each is a Paperdoll sitting at its seat facing
## the board (drawn SIT_RAISE above its seat), with the look its seed gives (AvatarLook.random), so every client
## draws the same class. No name tags: the names are on the board. In round 2 (C4) a raised hand is a mark beside
## the head. Presentation only.

const PAPERDOLL := preload("res://scenes/characters/paperdoll.tscn")

@export var places: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
## Where the lecturer's lines show in the room (C6): the labels over the lecturer NPC of the level, if it has one.
@export var teacher_talk: OverheadLabels

## Where a raised hand's mark sits from a seat (and from a proxy's feet): beside the head.
const HAND_AT := Vector2(-14, -34)
const INK := Color("222034")
const HAND_UP := Color("e5ac69")
const HAND_ANSWERING := Color("c46c56")

## seat index → its doll.
var _dolls: Dictionary[int, Paperdoll] = {}
## Round 2 (C4): the seats whose hand is up (seat → true) and the seat of the one answering (-1 none).
var _hands: Dictionary = {}
var _answering: int = -1
## Draws the marks above every doll (a child, so the dolls of the rows in front do not cover them).
var _marks: Node2D


## Shows the NPCs of `seats` (the state's [seat, peer, name, is_bot, look_seed] rows) and removes the others.
func show_seats(seats: Array) -> void:
	var wanted := {}
	for row: Array in seats:
		if bool(row[3]) and int(row[0]) >= 0 and int(row[0]) < places.seats.size():
			wanted[int(row[0])] = int(row[4])
	for seat: int in _dolls.keys():
		if not wanted.has(seat) or int(_dolls[seat].get_meta(&"look_seed")) != wanted[seat]:
			_dolls[seat].get_parent().queue_free()
			_dolls.erase(seat)
	for seat: int in wanted:
		if _dolls.has(seat):
			continue
		var body := Node2D.new()
		body.name = "Bot%02d" % seat
		body.position = places.seats[seat]
		var doll := PAPERDOLL.instantiate() as Paperdoll
		doll.position = Vector2(0, -ClassroomPlaces.SIT_RAISE)
		doll.set_meta(&"look_seed", wanted[seat])
		var rng := RandomNumberGenerator.new()
		rng.seed = wanted[seat]
		doll.look = AvatarLook.random(doll.catalog, rng)
		doll.sitting = true
		doll.facing = &"up"
		body.add_child(doll)
		add_child(body)
		_dolls[seat] = doll


## The lecturer says `text` in a bubble over its head (nothing in a level without a lecturer).
func teacher_say(text: String) -> void:
	if teacher_talk != null and not text.is_empty():
		teacher_talk.say(text)


## Round 2: raises the real Paperdoll right arm of NPCs whose hand is up, and highlights the one answering.
func show_hands(up: Dictionary, answering: int) -> void:
	_hands = up
	_answering = answering
	for seat: int in _dolls:
		# The raise pose is a standing one: the student stands up beside the chair instead of floating above it.
		_dolls[seat].raising_hand = _hands.has(seat)
		_dolls[seat].position.y = 0.0 if _hands.has(seat) else -ClassroomPlaces.SIT_RAISE
	if _marks == null:
		_marks = Node2D.new()
		_marks.name = "HandMarks"
		_marks.z_index = 50
		_marks.draw.connect(_draw_marks)
		add_child(_marks)
	_marks.queue_redraw()


## How many NPCs show a raised hand now.
func hand_count() -> int:
	return _hands.keys().filter(func(seat: int) -> bool: return _dolls.has(seat)).size()


func _draw_marks() -> void:
	for seat: int in _hands:
		if _dolls.has(seat):
			draw_hand(_marks, places.seats[seat] + HAND_AT + Vector2(0, ClassroomPlaces.SIT_RAISE), seat == _answering)


## Small golden/coral badge beside a raised arm so the teacher and back rows spot who is answering immediately.
static func draw_hand(canvas: CanvasItem, at: Vector2, answering: bool) -> void:
	if not answering:
		return
	for block: Array in [[Rect2(1, 2, 5, 5), INK], [Rect2(2, 3, 3, 3), HAND_ANSWERING]]:
		canvas.draw_rect(Rect2(at + (block[0] as Rect2).position, (block[0] as Rect2).size), block[1])


func bot_count() -> int:
	return _dolls.size()


func doll_at(seat: int) -> Paperdoll:
	return _dolls.get(seat)
