class_name RemotePlayer
extends Node2D
## Another player as seen over the network (PD-047). The server spawns one per connected peer under
## NetRoom/Players (MultiplayerSpawner) and owns `net_position`; a MultiplayerSynchronizer sends it to the clients
## about 20 times a second. On a client the sprite shows the position as it was INTERP_DELAY ago, interpolated
## between received snapshots, so movement looks smooth. The local player's own node is hidden: the local Player
## draws that player. Presentation only; no input, no collision. Since G2c the server also sets `display_name` (sent
## once with the spawn), shown on a tag above the head, and `say()` shows a chat bubble there. G4 adds `avatar_json`,
## also sent with the spawn: the node draws that look on its Paperdoll. G5: the look is sent again when it changes
## (the lanyard and polo from the first quest), and `away` hides the player while it is inside an interior.
## G7 (PD-050): `level_id` says which level the player is in ("" is the campus); in a shared interior the position
## is in that level's coordinates and a LevelPresence draws a proxy there. This node itself is only drawn on campus.

## A chat bubble was shown (a proxy in a shared interior repeats it).
signal said(text: String)
signal clapped

## How far behind the newest snapshot the client draws (seconds): three send intervals, so a late or merged
## snapshot still leaves one to interpolate towards (audit NET-03).
const INTERP_DELAY := 0.15
## Past the newest snapshot, sample() runs on at the velocity of the last two for at most this long (seconds).
const MAX_EXTRAPOLATION := 0.1
## A player stands (the walk cycle stops) only once its position has not changed for this long (seconds); a new
## position after a pause this long counts as a start from standing (push_snapshot).
const STAND_SECONDS := 0.15
## On such a start the standing position is put back this long before the new one (one send interval, seconds).
const RESTART_LEAD := 0.05
## Snapshots kept for interpolation.
const MAX_SNAPSHOTS := 16

## The peer this node stands for (set by the server before the spawn).
@export var peer_id: int = 0:
	set(value):
		peer_id = value
		_update_visibility()
## The player's display name (RoomRules), set by the server before the spawn.
@export var display_name: String = "":
	set(value):
		display_name = value
		if is_node_ready():
			_overhead.set_display_name(value)
## The player's look (AvatarLook JSON), set by the server before the spawn.
@export var avatar_json: String = "":
	set(value):
		avatar_json = value
		if is_node_ready():
			_apply_look()
## The title the player holds (the daily challenges, PD-070), set by the server and sent again when it changes; ""
## for none. It shows on the player's card (MiniCard), not over the head.
@export var title: String = ""
## The school-year badge (G12b, PD-076): 1 to 4, 5 once graduated, 0 for none yet; set by the server, shown before
## the name.
@export var year: int = 0:
	set(value):
		year = value
		if is_node_ready():
			_overhead.set_year(value)
## The level the player is in; "" is the campus. Elsewhere this node is not drawn (PD-050).
@export var level_id: StringName = &"":
	set(value):
		if level_id == value:
			return
		level_id = value
		# Positions of another level are in other coordinates: never interpolate across the change.
		_snapshots.clear()
		_update_visibility()
## Inside an interior (G5).
var away: bool:
	get:
		return level_id != &""
## On a campus bench (chat audit P2-3): replicated; the drawing sits facing the camera, raised onto the seat.
@export var on_bench: bool = false:
	set(value):
		on_bench = value
		if is_node_ready():
			_apply_bench()
## Client side only (not replicated): this player is playing the piano now (PianoListener); its proxy sits.
var playing_piano: bool = false
## Client side only (not replicated): this player sits in the classroom (ClassroomWiring, PD-067); its proxy sits.
var seated: bool = false
## Client side only (not replicated): this player's hand in the classroom's round 2 (ClassroomWiring): 0 down, 1 up,
## 2 answering. Its proxy shows the mark.
var hand: int = 0
## The server's accepted position; replicated to the clients.
@export var net_position: Vector2 = Vector2.ZERO:
	set(value):
		net_position = value
		_on_net_position(value)

## [time_seconds, position] pairs, oldest first (clients only).
var _snapshots: Array = []
## A repeat of the newest snapshot came in: the player stands there, so sample() does not run on past it.
var _repeated: bool = false
var _walk := WalkHold.new()

@onready var _sprite: Paperdoll = $Paperdoll
@onready var _overhead: OverheadLabels = $OverheadLabels


func _ready() -> void:
	position = net_position
	if _is_server():
		# Nobody looks at the server's players: their drawing does not animate there.
		_sprite.process_mode = Node.PROCESS_MODE_DISABLED
		_overhead.process_mode = Node.PROCESS_MODE_DISABLED
	_overhead.set_display_name(display_name)
	_overhead.set_year(year)
	_apply_look()
	_apply_bench()
	_update_visibility()


## Shows a chat bubble above the head, `scale` times as long (people seated together, P2-3).
func say(text: String, scale: float = 1.0) -> void:
	_overhead.say(text, scale)
	said.emit(text)


## Claps (PD-094): the hands over the head, and one raised.
func clap() -> void:
	_overhead.clap()
	_sprite.clap(OverheadLabels.CLAP_SECONDS)
	clapped.emit()


func overhead() -> OverheadLabels:
	return _overhead


func paperdoll() -> Paperdoll:
	return _sprite


func _apply_bench() -> void:
	_sprite.sitting = on_bench
	_sprite.position.y = -BenchSeats.RAISE if on_bench else 0.0
	if on_bench:
		_sprite.set_facing(&"down")


func _apply_look() -> void:
	_sprite.apply(AvatarLook.from_json(avatar_json, _sprite.catalog))


func _process(delta: float) -> void:
	if _is_server() or _snapshots.is_empty():
		return
	present(now() - INTERP_DELAY, delta)


## Draws the player where it was at time `at`; `delta` is the frame time.
func present(at: float, delta: float) -> void:
	var before := position
	position = sample(at)
	var step := _walk.step(position - before, delta)
	_sprite.update_motion(step, step / maxf(delta, 0.001))


## Server side: replicates this player (spawn and position) to `peer_id`, or stops. Rooms use it to show players only
## to the members of their room (PD-047).
func set_visible_to(peer_id: int, on: bool) -> void:
	($Synchronizer as MultiplayerSynchronizer).set_visibility_for(peer_id, on)


## Adds a snapshot received at time `at` (seconds). The server sends the position every interval, also when it has
## not changed: a repeat is not stored (two equal snapshots would make the player stand between them). A new position
## after a longer pause puts the standing one back RESTART_LEAD earlier, so the player starts walking then and does not
## slide over the whole pause.
func push_snapshot(at: float, where: Vector2) -> void:
	if not _snapshots.is_empty():
		var last: Array = _snapshots[-1]
		if last[1] == where:
			_repeated = true
			return
		if at - float(last[0]) > STAND_SECONDS:
			_snapshots.append([at - RESTART_LEAD, last[1]])
	_repeated = false
	_snapshots.append([at, where])
	while _snapshots.size() > MAX_SNAPSHOTS:
		_snapshots.pop_front()


## The interpolated position at time `at`: the first snapshot before them all; after them all, the last one moved on
## at the velocity of the last two for at most MAX_EXTRAPOLATION (not once a repeat said the player stands).
func sample(at: float) -> Vector2:
	if _snapshots.is_empty():
		return net_position
	if at <= float(_snapshots[0][0]):
		return _snapshots[0][1]
	for i in range(1, _snapshots.size()):
		var t1 := float(_snapshots[i][0])
		if at <= t1:
			var t0 := float(_snapshots[i - 1][0])
			var weight := 0.0 if is_equal_approx(t1, t0) else (at - t0) / (t1 - t0)
			return (_snapshots[i - 1][1] as Vector2).lerp(_snapshots[i][1], weight)
	var last_at := float(_snapshots[-1][0])
	var last: Vector2 = _snapshots[-1][1]
	if _repeated or _snapshots.size() < 2:
		return last
	var span := last_at - float(_snapshots[-2][0])
	if span <= 0.0:
		return last
	var velocity := (last - (_snapshots[-2][1] as Vector2)) / span
	return last + velocity * minf(at - last_at, MAX_EXTRAPOLATION)


static func now() -> float:
	return Time.get_ticks_usec() / 1_000_000.0


func _on_net_position(value: Vector2) -> void:
	if not is_inside_tree() or _is_server():
		position = value
		return
	push_snapshot(now(), value)


func _update_visibility() -> void:
	if is_inside_tree() and multiplayer.has_multiplayer_peer() and not _is_server():
		visible = peer_id != multiplayer.get_unique_id() and not away


func _is_server() -> bool:
	return is_inside_tree() and multiplayer.has_multiplayer_peer() and multiplayer.is_server()


## Keeps the walk cycle going through the short pauses between snapshots (audit NET-03): Paperdoll.update_motion
## gets the last step again until the position has not changed for STAND_SECONDS. Used by PlayerProxy too.
class WalkHold extends RefCounted:
	var _still_for: float = 0.0
	var _last_step: Vector2 = Vector2.ZERO

	## The step to give Paperdoll.update_motion for a frame of `delta` seconds in which the player moved `moved`.
	func step(moved: Vector2, delta: float) -> Vector2:
		if not moved.is_zero_approx():
			_still_for = 0.0
			_last_step = moved
			return moved
		_still_for += delta
		return _last_step if _still_for <= STAND_SECONDS else Vector2.ZERO
