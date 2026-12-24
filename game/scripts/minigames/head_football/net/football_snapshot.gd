class_name FootballSnapshot
extends RefCounted
## Server → the two players only. The client runs the local player's movement, never decides goals.
## Include the player's buffers and recovery so replaying a tap after a correction has the same effect.

static func encode(sim: FootballMatch, away: int, resume: int, events: Array, ahead: Array[int]) -> PackedByteArray:
	return var_to_bytes([sim.phase, sim.ticks_left, sim.kickoff_ticks, sim.goal_ticks, sim.score,
			sim.ball, sim.velocity, sim.spin, sim.scorer, sim.own_goal, sim.goal_style, sim.last_kick_style,
			_player(sim.players[0]), _player(sim.players[1]), away, resume, events, ahead])


static func _player(p: FootballPlayer) -> Array:
	return [p.feet, p.velocity, p.facing, p.movement_facing, p.swing, p.charged, p.super_available,
			p.hit, p.stun, p.buffered, p.buffer_ticks, p.whiffs, p.idle_ticks, p.ground_ticks, p.hops,
			p.stomped, p.previous, p.jump_buffer, p.move, p.move_age]


## Only called for the authority's NetMatch snapshots. Returns [away ticks left, resume ticks, contacts,
## each seat's ticks played on held keys since the mask acknowledged].
static func apply(sim: FootballMatch, bytes: PackedByteArray) -> Array:
	var data: Array = bytes_to_var(bytes)
	sim.phase = data[0]
	sim.ticks_left = data[1]
	sim.kickoff_ticks = data[2]
	sim.goal_ticks = data[3]
	sim.score = data[4]
	sim.ball = data[5]
	sim.velocity = data[6]
	sim.spin = data[7]
	sim.scorer = data[8]
	sim.own_goal = data[9]
	sim.goal_style = data[10]
	sim.last_kick_style = data[11]
	for seat in 2:
		_apply_player(sim.players[seat], data[12 + seat])
	return data.slice(14)


static func _apply_player(p: FootballPlayer, data: Array) -> void:
	p.feet = data[0]
	p.velocity = data[1]
	p.facing = data[2]
	p.movement_facing = data[3]
	p.swing = data[4]
	p.charged = data[5]
	p.super_available = data[6]
	p.hit = data[7]
	p.stun = data[8]
	p.buffered = data[9]
	p.buffer_ticks = data[10]
	p.whiffs = data[11]
	p.idle_ticks = data[12]
	p.ground_ticks = data[13]
	p.hops = data[14]
	p.stomped = data[15]
	p.previous = data[16]
	p.jump_buffer = data[17]
	p.move = data[18]
	p.move_age = data[19]
