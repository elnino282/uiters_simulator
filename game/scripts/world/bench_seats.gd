class_name BenchSeats
extends Node
## Seats on the campus benches (chat audit P2-3): two per bench, each an Interactable "Ngồi" (no hint icon, the [E]
## prompt shows). Pressing it sits the player on the bench, facing the camera; any move key gets the player up in
## front of the bench. A seat someone else sits on (`occupied`, set by the shell from the room's members) is left alone.
## The level's LevelFacade exposes it; the shell sends `seated_changed` to the server so the others see the player sit.

signal seated_changed(on: bool)

## Seats from a bench's origin (its footprint's centre line), and where the player stands up.
const SEAT_OFFSETS: Array[Vector2] = [Vector2(-6, -2), Vector2(6, -2)]
const STAND_OFFSET := Vector2(0, 10)
## The drawing sits this much above the body (on the bench's seat).
const RAISE := 4.0
const PROMPT := "Ngồi"
const SEAT_ID := &"bench_seat"
const SEAT_RADIUS := 6.0

@export var benches: Array[Node2D] = []
@export var player: Player
## Whether another player sits at a seat's position (Callable(Vector2) -> bool).
var occupied: Callable = func(_at: Vector2) -> bool: return false
var _seated: bool = false
var _stand: Vector2 = Vector2.ZERO


func _ready() -> void:
	for bench in benches:
		if bench == null:
			continue
		for offset in SEAT_OFFSETS:
			var seat := Interactable.new()
			seat.name = "Seat%d" % SEAT_OFFSETS.find(offset)
			seat.subject_id = SEAT_ID
			seat.prompt = PROMPT
			seat.show_hint = false
			seat.marker_height = 12.0
			seat.position = offset
			var shape := CollisionShape2D.new()
			shape.shape = CircleShape2D.new()
			(shape.shape as CircleShape2D).radius = SEAT_RADIUS
			seat.add_child(shape)
			bench.add_child(seat)
			seat.interacted.connect(_on_seat.bind(seat))


func is_seated() -> bool:
	return _seated


## The seats made on the benches (tests, the shell).
func seats() -> Array[Interactable]:
	var out: Array[Interactable] = []
	for bench in benches:
		if bench != null:
			for child in bench.get_children():
				if child is Interactable and (child as Interactable).subject_id == SEAT_ID:
					out.append(child)
	return out


## Sits the player on `seat` (what pressing [E] there does).
func sit(seat: Interactable) -> bool:
	if player == null or _seated or player.is_sitting() or bool(occupied.call(seat.global_position)):
		return false
	_stand = seat.global_position + STAND_OFFSET
	player.sit_at(seat.global_position, RAISE)
	player.paperdoll().set_facing(&"down")
	_seated = true
	seated_changed.emit(true)
	return true


## Gets the player up in front of the bench.
func stand() -> void:
	if not _seated:
		return
	_seated = false
	player.stand_up(_stand)
	seated_changed.emit(false)


func _on_seat(actor: Node2D, seat: Interactable) -> void:
	if actor == player:
		sit(seat)


func _physics_process(_delta: float) -> void:
	if _seated and player.controls_enabled \
			and not Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").is_zero_approx():
		stand()
