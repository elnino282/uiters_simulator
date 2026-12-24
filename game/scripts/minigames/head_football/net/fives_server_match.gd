class_name FivesServerMatch
extends RefCounted
## Room-local football. The shared table owns identities and court access.
const GRACE := 30 * 60
const INTERVAL := 3

var game := FivesMatch.new()
var round_id := 0
var clock := 0
var peers: Array[int]
var names: Array[String]
var _send: Callable
var _seq: Array[int] = [0, 0, 0, 0]
var _keys: Array[int] = [0, 0, 0, 0]
var _at: Array[int] = [0, 0, 0, 0]


func _init(sender: Callable, members: Array[int], players: Array[String]) -> void:
	_send = sender
	peers = members
	names = players


func start(id: int) -> void:
	round_id = id
	for seat in FivesRules.SEATS:
		_begin(seat, false)


func _begin(seat: int, resumed: bool) -> void:
	_send.call(peers[seat], &"started", [{"mode": FivesRules.MODE, "seat": seat, "names": names,
			"round_id": round_id, "tick": clock, "resumed": resumed}, FivesSnapshot.pack(game)])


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
	for seat in FivesRules.SEATS:
		if clock - _at[seat] > 12:
			_keys[seat] = 0
	game.step(_keys)
	for seat in FivesRules.SEATS:
		_keys[seat] &= ~FivesRules.PRESSES
	if clock % INTERVAL == 0:
		var bytes := FivesSnapshot.pack(game)
		for seat in FivesRules.SEATS:
			if peers[seat] != 0:
				_send.call(peers[seat], &"snapshot", [_seq[seat], clock, bytes])
	return game.ticks_left == 0
