class_name FivesServerMatch
extends RefCounted
## Room-local football. The shared table owns identities and court access.
const GRACE := 30 * 60
const INTERVAL := 3

var game: FivesMatch
var round_id := 0
var clock := 0
var peers: Array[int]
var names: Array[String]
var _send: Callable
var _budget: Array[int] = [GRACE, GRACE, GRACE, GRACE]
var away := 0
var _seq: Array[int] = [0, 0, 0, 0]
var _keys: Array[int] = [0, 0, 0, 0]
var _at: Array[int] = [0, 0, 0, 0]


func _init(sender: Callable, members: Array[int], players: Array[String], level: StringName = &"") -> void:
	game = FivesMatch.new(FivesRules.SEATS if level.is_empty() else 2, level)
	_send = sender
	peers = members
	names = players


func start(id: int) -> void:
	round_id = id
	for seat in peers.size():
		_begin(seat, false)


func _begin(seat: int, resumed: bool) -> void:
	var info := _info(seat)
	info.merge({"round_id": round_id, "tick": clock, "resumed": resumed})
	_send.call(peers[seat], &"started", [info, FivesSnapshot.pack(game, away)])


func _info(seat: int) -> Dictionary:
	var info := {"mode": FivesRules.MODE, "seat": seat, "names": names}
	if not game.difficulty.is_empty():
		info.difficulty = game.difficulty
	return info


## A seat is held, or the kick-off counts down: no keys are played now.
func is_still() -> bool:
	return peers.has(0) or game.countdown > 0


func input(peer: int, seq: int, tick_no: int, packed: PackedInt32Array) -> void:
	var seat := peers.find(peer)
	if round_id == 0 or seat < 0 or peer == 0 or packed.size() != 2 or packed[0] != round_id \
			or packed[1] < 0 or packed[1] > FivesRules.MASK or tick_no > clock or tick_no < clock - 120 \
			or seq <= _seq[seat] or seq > clock + 600:
		return
	_seq[seat] = seq
	_at[seat] = clock
	# Keep one-tick actions through a burst of movement packets.
	_keys[seat] = packed[1] | (_keys[seat] & FivesRules.PRESSES)


func tick() -> bool:
	clock += 1
	for seat in peers.size():
		if clock - _at[seat] > 12:
			_keys[seat] = 0
	away = 0
	for seat in peers.size():
		if peers[seat] == 0:
			_budget[seat] -= 1
			if _budget[seat] <= 0:
				return true
			away = mini(away, _budget[seat]) if away > 0 else _budget[seat]
	if away == 0:
		game.step(_keys)
	else:
		_keys.fill(0)
	for seat in peers.size():
		_keys[seat] &= ~FivesRules.PRESSES
	if clock % INTERVAL == 0:
		var bytes := FivesSnapshot.pack(game, away)
		for seat in peers.size():
			if peers[seat] != 0:
				_send.call(peers[seat], &"snapshot", [_seq[seat], clock, bytes])
	return game.ticks_left == 0


func resume(seat: int) -> void:
	_seq[seat] = 0
	_keys.fill(0)
	if not peers.has(0):
		away = 0
		game.countdown = maxi(120, game.countdown)
	_begin(seat, true)


func finish(reason: String) -> void:
	for seat in peers.size():
		if peers[seat] != 0:
			_send.call(peers[seat], &"ended", [{"mode": FivesRules.MODE, "round_id": round_id,
					"score": game.score, "winner": game.winner(), "reason": reason, "my_team": seat >> 1}])


func lobby(ready: Array[bool], seconds: int) -> void:
	for seat in peers.size():
		var info := _info(seat)
		info.merge({"ready": ready, "seconds": seconds})
		_send.call(peers[seat], &"lobby", [info])
