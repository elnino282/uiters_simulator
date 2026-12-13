class_name BenchSeats
extends Node
## Free seating in a level. Offline play is immediate. Online, wait for the
## matching server receipt and cancel it if the player moves before it arrives.

signal seated_changed(on: bool)
signal release_requested(request: int)
signal refused(message: String)

const RAISE := 4.0
const PROMPT := "Ngồi"
const SEAT_ID := &"bench_seat"
const SEAT_RADIUS := 6.0

@export var benches: Array[Node2D] = []
@export var player: Player
@export var level: StringName
@export var bench_row: PropRow

## Returns a positive request number online, zero when playing offline.
var request_seat: Callable
var _request: int = 0
var _pending: Interactable
var _seated: bool = false
var _stand: Vector2 = Vector2.ZERO
var _ids: Dictionary[Interactable, String] = {}


func _ready() -> void:
	if bench_row != null:
		for item in bench_row.get_children():
			benches.append(item as Node2D)
	for bench in benches:
		if bench == null:
			continue
		var key := BenchPlaces.key(level, bench)
		for slot in BenchPlaces.slots(key).size():
			var seat := Interactable.new()
			seat.name = "Seat%d" % slot
			_ids[seat] = "%s.%d" % [key, slot]
			seat.subject_id = SEAT_ID
			seat.prompt = PROMPT
			seat.show_hint = false
			seat.marker_height = 12.0
			seat.position = BenchPlaces.offset(key, slot)
			var shape := CollisionShape2D.new()
			shape.shape = CircleShape2D.new()
			(shape.shape as CircleShape2D).radius = SEAT_RADIUS
			seat.add_child(shape)
			bench.add_child(seat)
			seat.interacted.connect(_on_seat.bind(seat))


func is_seated() -> bool:
	return _seated


func seats() -> Array[Interactable]:
	return _ids.keys()


func seat_id(seat: Interactable) -> String:
	return _ids.get(seat, "")


func sit(seat: Interactable) -> bool:
	if not _ids.has(seat) or _pending != null or player == null or _seated or player.is_sitting():
		return false
	_pending = seat
	_request = int(request_seat.call(_ids[seat])) if request_seat.is_valid() else 0
	if _request == 0:
		confirm(0, "")
	return true


func confirm(request: int, error: String) -> void:
	if request != _request or _pending == null:
		return
	if not error.is_empty():
		_pending = null
		_request = 0
		refused.emit(error)
		return
	if request != 0 and (not player.controls_enabled or player.is_sitting() \
			or player.global_position.distance_to(_pending.global_position) > BenchPlaces.REACH):
		stand()
		return
	var seat := _pending
	_pending = null
	var id := _ids[seat]
	_stand = seat.global_position + BenchPlaces.stand_offset(id)
	player.sit_at(seat.global_position, RAISE)
	player.paperdoll().set_facing(BenchPlaces.facing(id))
	for target in _ids:
		target.set_deferred(&"monitorable", false)
	_seated = true
	seated_changed.emit(true)


func stand() -> void:
	_pending = null
	if _request != 0:
		release_requested.emit(_request)
		_request = 0
	if _seated:
		for target in _ids:
			target.set_deferred(&"monitorable", true)
		_seated = false
		player.stand_up(_stand)
		seated_changed.emit(false)


func _on_seat(actor: Node2D, seat: Interactable) -> void:
	if actor == player:
		sit(seat)


func _physics_process(_delta: float) -> void:
	if (_seated or _pending != null) and player.controls_enabled \
			and not Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").is_zero_approx():
		stand()
