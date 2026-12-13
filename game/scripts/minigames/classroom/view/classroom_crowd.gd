class_name ClassroomCrowd
extends Node2D
## The NPC classmates seated in the classroom (PD-067): a Y-sorted child of the classroom's World, named by its
## LevelFacade. ClassroomWiring hands it the NPCs of the room's state; each is a Paperdoll sitting at its seat facing
## the board (drawn SIT_RAISE above its seat), with the look its seed gives (AvatarLook.random), so every client
## draws the same class. The crowd celebrates the jackpot. Presentation only.

const PAPERDOLL := preload("res://scenes/characters/paperdoll.tscn")

@export var places: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
## Where the lecturer's lines show in the room (C6): the labels over the lecturer NPC of the level, if it has one.
@export var teacher_talk: OverheadLabels

## seat index → its doll.
var _dolls: Dictionary[int, Paperdoll] = {}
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


func celebrate(active: bool) -> void:
	for doll: Paperdoll in _dolls.values():
		doll.raising_hand = active


func bot_count() -> int:
	return _dolls.size()


func doll_at(seat: int) -> Paperdoll:
	return _dolls.get(seat)
