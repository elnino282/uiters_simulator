class_name RemotePlayer
extends Node2D
## Another player as seen over the network (PD-047). The server spawns one per connected peer under NetRoom/Players
## (MultiplayerSpawner) and owns `net_position`; a MultiplayerSynchronizer sends it to the clients when it changes, at
## most 20 times a second (NET-11: nothing while the player stands), together with `net_stamp`, when the player was
## there (PositionStamp). On a client the sprite shows where the player was a moment ago (render_time(): Playout measures
## how unevenly this player's positions arrive), interpolated between the snapshots by their stamps, so movement looks
## smooth also when the network delivers them in bursts. The local player's own node is
## hidden: the local Player draws that player. Presentation only; no input, no collision. Since G2c the server also sets
## `display_name` (sent once with the spawn), shown on a tag above the head, and `say()` shows a chat bubble there. G4
## adds `avatar_json`, also sent with the spawn: the node draws that look on its Paperdoll. G5: the look is sent again
## when it changes (the lanyard and polo from the first quest), and `away` hides the player while it is inside an
## interior. G7 (PD-050): `level_id` says which level the player is in ("" is the campus); in a shared interior the
## position is in that level's coordinates and a LevelPresence draws a proxy there. This node itself is only drawn on
## campus.

## A chat bubble was shown (a proxy in a shared interior repeats it).
signal said(text: String, scale: float)
signal clapped

## A player stands (the walk cycle stops) only once its position has not changed for this long (seconds); a new
## position after a pause this long counts as a start from standing (push_snapshot).
const STAND_SECONDS := 0.15
## On such a start the standing position is put back this long before the new one (one send interval, seconds).
const RESTART_LEAD := 0.05
## Farther than a player walks between two snapshots, even over a slow link: Đi nhanh on the campus (PX-17). The player
## stands there at once instead of sliding across the map.
const JUMP_DISTANCE := 256.0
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
## The seat identifies both the furniture and the slot. Only the server needs
## the corresponding request number to ignore stale releases.
var bench_request: int = 0
var on_bench: bool:
	get:
		return not bench_id.is_empty()
@export var bench_id: String = "":
	set(value):
		bench_id = value
		_snapshots.clear()
		if is_node_ready():
			_apply_bench()
## Client side only (not replicated): this player is playing the piano now (PianoListener); its proxy sits.
var playing_piano: bool = false
## Client side only (not replicated): this player sits in the classroom (ClassroomWiring, PD-067); its proxy sits.
var seated: bool = false
## When the player was at `net_position` (seconds, PositionStamp). Replicated before it, and set with it, so both come in
## one message.
@export var net_stamp: float = 0.0
## The server's accepted position; replicated to the clients.
@export var net_position: Vector2 = Vector2.ZERO:
	set(value):
		net_position = value
		_on_net_position(value)

## [time_seconds, position] pairs, oldest first (clients only).
var _snapshots: Array = []
var _walk := WalkHold.new()
var _playout := Playout.new()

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
	said.emit(text, scale)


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
	# Also without snapshots: a level change clears them, and a player who stands sends no new one (NET-11).
	if _is_server():
		return
	present(render_time(now()), delta)


## The time on the snapshots' clock to draw at `at_now` on this machine's. PlayerProxy draws by the same one.
func render_time(at_now: float) -> float:
	return _playout.render_time(at_now, float(_snapshots[-1][0]) if not _snapshots.is_empty() else -INF)


## Client side: `where` came in at `at_now` on this machine's clock, with the server's `stamp`.
func receive(at_now: float, stamp: float, where: Vector2) -> void:
	push_snapshot(_playout.receive(at_now, stamp), where)


## Server side: moves the player to `where`, where it was at `stamp`. Nothing is sent when it is there already (NET-11).
func place(where: Vector2, stamp: float) -> void:
	if where == net_position:
		return
	net_stamp = stamp
	net_position = where


## Draws the player where it was at time `at`; `delta` is the frame time.
func present(at: float, delta: float) -> void:
	var before := position
	position = sample(at)
	if on_bench:
		return
	var step := _walk.step(position - before, delta)
	_sprite.update_motion(step, step / maxf(delta, 0.001))


## Server side: replicates this player (spawn and position) to `peer_id`, or stops. Rooms use it to show players only
## to the members of their room (PD-047).
func set_visible_to(peer_id: int, on: bool) -> void:
	($Synchronizer as MultiplayerSynchronizer).set_visibility_for(peer_id, on)


## Adds a snapshot of time `at` (seconds, on the stamps' clock). The server sends the position only when it changed (NET-11); a
## repeat is not stored all the same (two equal snapshots would make the player stand between them). A new position
## after a longer pause puts the standing one back RESTART_LEAD earlier, so the player starts walking then and does not
## slide over the whole pause.
func push_snapshot(at: float, where: Vector2) -> void:
	if not _snapshots.is_empty() and (_snapshots[-1][1] as Vector2).distance_to(where) > JUMP_DISTANCE:
		_snapshots.clear()
	if not _snapshots.is_empty():
		var last: Array = _snapshots[-1]
		if last[1] == where:
			return
		if at - float(last[0]) > STAND_SECONDS:
			_snapshots.append([at - RESTART_LEAD, last[1]])
	_snapshots.append([at, where])
	while _snapshots.size() > MAX_SNAPSHOTS:
		_snapshots.pop_front()


## The interpolated position at time `at`: the first snapshot before them all, the last one after them all. Nothing
## runs on past the last one: since only changes are sent (NET-11), no newer snapshot means the player stopped there
## as often as it means a late one, and running on would carry a player who stopped past where it stands.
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
	return _snapshots[-1][1]


static func now() -> float:
	return Time.get_ticks_usec() / 1_000_000.0


func _on_net_position(value: Vector2) -> void:
	if not is_inside_tree() or _is_server():
		position = value
		return
	receive(now(), net_stamp, value)


func _update_visibility() -> void:
	if is_inside_tree() and multiplayer.has_multiplayer_peer() and not _is_server():
		visible = peer_id != multiplayer.get_unique_id() and not away


func _is_server() -> bool:
	return is_inside_tree() and multiplayer.has_multiplayer_peer() and multiplayer.is_server()


## When to draw one player's snapshots. Their stamps are on another clock, and each arrives a little differently late: the
## earliest of the last SAMPLES says how far the clocks (and the network) are apart, and the lateness of the others
## against it says how long to wait, so that nearly every snapshot is there when its turn comes: the 95th percentile
## plus one send interval, from MIN_DELAY to MAX_DELAY. The wait grows quickly and shrinks slowly, always by so little per
## second that nobody is seen to walk faster or slower; while the player stands it changes at once.
class Playout extends RefCounted:
	const MIN_DELAY := 0.075
	const MAX_DELAY := 0.25
	## Until ENOUGH snapshots have come.
	const START_DELAY := 0.15
	const ENOUGH := 20
	const SAMPLES := 100
	const PERCENTILE := 0.95
	const SEND_INTERVAL := 0.05
	## Seconds the wait may change per second.
	const GROW := 0.12
	const SHRINK := 0.03
	## The wait is off by more than this (seconds): another clock, not another network. It is right at once.
	const RESET := 0.5

	## The wait after the earliest arrival (seconds), as measured.
	var delay := START_DELAY
	## Arrival minus stamp of the last SAMPLES snapshots, a ring.
	var _lags := PackedFloat64Array()
	var _next: int = 0
	var _apart: float = 0.0
	var _stamp: float = -INF
	## This machine's clock minus the time drawn, now; and when it last changed.
	var _behind: float = NAN
	var _at: float = 0.0

	## Takes in a snapshot and returns its time on the stamps' clock. One without a new stamp gets the time it came.
	func receive(at_now: float, stamp: float) -> float:
		if stamp <= _stamp or not is_finite(stamp):
			_stamp = maxf(at_now - _apart, _stamp + PositionStamp.MIN_STEP) if is_finite(_stamp) else at_now - _apart
			return _stamp
		_stamp = stamp
		if _lags.size() < SAMPLES:
			_lags.append(at_now - stamp)
		else:
			_lags[_next] = at_now - stamp
			_next = (_next + 1) % SAMPLES
		var sorted := _lags.duplicate()
		sorted.sort()
		_apart = sorted[0]
		if sorted.size() >= ENOUGH:
			var late: float = sorted[int(PERCENTILE * (sorted.size() - 1))] - _apart
			delay = clampf(late + SEND_INTERVAL, MIN_DELAY, MAX_DELAY)
		return stamp

	## The time to draw at `at_now`; `newest` is the time of the newest snapshot.
	func render_time(at_now: float, newest: float) -> float:
		var target := _apart + delay
		var passed := maxf(at_now - _at, 0.0)
		_at = maxf(at_now, _at)
		if is_nan(_behind) or absf(target - _behind) > RESET or at_now - maxf(target, _behind) > newest + STAND_SECONDS:
			_behind = target
		else:
			_behind = clampf(target, _behind - SHRINK * passed, _behind + GROW * passed)
		return at_now - _behind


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
