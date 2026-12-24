class_name FivesClient
extends RefCounted
## The display follows server snapshots. Only the controlled player's feet predict input.
var game := FivesMatch.new()
var seat: int
var round_id: int
var tick := -1
var away := 0
var sequence := 0
var send_input: Callable
var quiet := 0
var feet: Array[Vector2] = []
var ball := Vector2.ZERO
var _blend := 0


func _init(info: Dictionary, bytes: PackedByteArray) -> void:
	seat = int(info.seat)
	round_id = int(info.round_id)
	snapshot(0, int(info.tick), bytes)


func snapshot(_ack: int, at: int, bytes: PackedByteArray) -> void:
	if at <= tick:
		return
	var remaining := FivesSnapshot.unpack(bytes, game)
	if remaining < 0:
		return
	if tick < 0 or (game.countdown > 0 and game.countdown >= FivesMatch.COUNTDOWN - 3):
		feet = game.positions.duplicate()
		ball = game.ball
	_blend = FivesServerMatch.INTERVAL
	away = remaining
	tick = at
	quiet = 0


func advance(mask: int) -> void:
	quiet += 1
	if _blend > 0:
		for i in feet.size():
			feet[i] = feet[i].lerp(game.positions[i], 1.0 / _blend)
		ball = ball.lerp(game.ball, 1.0 / _blend)
		_blend -= 1
	if not send_input.is_valid() or tick < 0:
		return
	sequence += 1
	send_input.call(sequence, tick, PackedInt32Array([round_id, mask]))
