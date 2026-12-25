class_name FivesClient
extends RefCounted
## Solo reads live positions. Online only the controlled player's feet predict input.
var game: FivesMatch
var practice: FivesPractice
var _solo_keys: Array[int] = [0]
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
var _pending: Array[Vector2] = []
var _predicted := Vector2.ZERO


func _init(info: Dictionary, bytes: PackedByteArray = PackedByteArray()) -> void:
	var level: StringName = info.get("difficulty", &"")
	if info.get("mode", &"") == FivesRules.SOLO:
		game = FivesMatch.new(1, level)
		feet = game.positions
		ball = game.ball
		tick = 0
		return
	game = FivesMatch.new(FivesRules.SEATS if level.is_empty() else 2, level)
	seat = int(info.seat)
	round_id = int(info.round_id)
	snapshot(0, int(info.tick), bytes)


func snapshot(ack: int, at: int, bytes: PackedByteArray) -> void:
	if at <= tick:
		return
	var previous := game.controlled[seat]
	var remaining := FivesSnapshot.unpack(bytes, game)
	if remaining < 0:
		return
	if tick < 0 or (game.countdown > 0 and game.countdown >= FivesMatch.COUNTDOWN - 3):
		feet = game.positions.duplicate()
		ball = game.ball
	if previous != game.controlled[seat] or remaining > 0 or game.countdown > 0:
		_pending.clear()
	while _pending.size() > maxi(sequence - ack, 0):
		_pending.pop_front()
	_predicted = game.positions[game.controlled[seat]]
	for delta in _pending:
		_predicted = FivesRules.avoid_keeper(FivesRules.in_play(_predicted + delta), game.positions)
	_blend = FivesServerMatch.INTERVAL
	away = remaining
	tick = at
	quiet = 0


func start_practice() -> void:
	assert(game.humans == 1)
	practice = FivesPractice.new(game)
	ball = game.ball


func advance(mask: int) -> void:
	if game.humans == 1:
		if practice != null:
			practice.advance(mask)
		else:
			_solo_keys[0] = mask
			game.step(_solo_keys)
		ball = game.ball
		tick += 1
		return
	quiet += 1
	if _blend > 0:
		for i in feet.size():
			if i == game.controlled[seat]:
				continue
			feet[i] = feet[i].lerp(game.positions[i], 1.0 / _blend)
		ball = ball.lerp(game.ball, 1.0 / _blend)
		_blend -= 1
	if not send_input.is_valid() or tick < 0:
		return
	var player := game.controlled[seat]
	if away == 0 and game.countdown == 0 and _pending.size() < 12:
		var delta := FivesRules.motion(mask, game.owner == player) / 60.0
		_pending.append(delta)
		_predicted = FivesRules.avoid_keeper(FivesRules.in_play(_predicted + delta), game.positions)
		feet[player] += delta
	feet[player] = feet[player].lerp(_predicted, 0.36) if feet[player].distance_to(_predicted) < 32 else _predicted
	feet[player] = FivesRules.avoid_keeper(feet[player], feet)
	if game.owner == player and away == 0 and game.countdown == 0:
		var aim := FivesRules.direction(mask)
		if aim == Vector2.ZERO:
			aim = Vector2.RIGHT if FivesRules.team(player) == 0 else Vector2.LEFT
		ball = (feet[player] + aim * 8).clamp(Vector2.ONE, FivesRules.SIZE - Vector2.ONE)
	sequence += 1
	send_input.call(sequence, tick, PackedInt32Array([round_id, mask]))
