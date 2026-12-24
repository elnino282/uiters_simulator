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
	away = remaining
	tick = at
	quiet = 0
