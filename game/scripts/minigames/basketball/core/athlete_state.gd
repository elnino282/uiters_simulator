class_name AthleteState
extends RefCounted
## One athlete of a versus match (G8, PD-045; side view G8R, PD-059): plain numbers only, so MatchSim can copy it into
## a snapshot and the view can draw it without knowing the rules. Timers are ticks. The athlete stands at (pos.x, 0)
## with its feet z above the floor; facing is (±1, 0).
##
## Actions: FREE (standing, running or dribbling on the floor), JUMP_SHOT (holding J in the shot's jump, the meter
## runs), SHOOT (the ball is gone, coming down), FAKE (a pump fake), DUNK, STEAL (the lunge), JUMP (a plain jump: a
## block without the ball), DASH, STUN (after a missed lunge or losing the ball), CELEBRATE (the scorer during the
## inbound), SUPER (the jump of a super shot).

enum Action { FREE, JUMP_SHOT, FAKE, DUNK, STEAL, JUMP, DASH, STUN, CELEBRATE, SHOOT, SUPER }

## Seat 0 … 2·team_size − 1; the first half is team 0.
var seat: int = 0
var team: int = 0
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
## Height of the feet above the court, and its speed.
var z: float = 0.0
var vz: float = 0.0
## Unit vector the athlete looks along.
var facing: Vector2 = Vector2.RIGHT
var action: Action = Action.FREE
## Ticks since the action began.
var action_tick: int = 0
var steal_cd: int = 0
var dash_cd: int = 0
## 0 to MatchParams.energy_max; full allows a super shot.
var energy: float = 0.0
## Buttons held on the last tick (to find presses and releases).
var prev_buttons: int = 0
## The last Intent applied (G9).
var last_seq: int = 0
## The tick its player was looking at when it sent this tick's Intent; -1 for the current one. Not in snapshots.
var view_tick: int = -1


func write(buffer: StreamPeerBuffer) -> void:
	buffer.put_u8(seat)
	buffer.put_u8(team)
	for value: float in [pos.x, pos.y, vel.x, vel.y, z, vz, facing.x, facing.y, energy]:
		buffer.put_float(value)
	buffer.put_u8(action)
	buffer.put_u16(action_tick)
	buffer.put_u16(steal_cd)
	buffer.put_u16(dash_cd)
	buffer.put_u8(prev_buttons)
	buffer.put_u32(last_seq)


func read(buffer: StreamPeerBuffer) -> void:
	seat = buffer.get_u8()
	team = buffer.get_u8()
	pos = Vector2(buffer.get_float(), buffer.get_float())
	vel = Vector2(buffer.get_float(), buffer.get_float())
	z = buffer.get_float()
	vz = buffer.get_float()
	facing = Vector2(buffer.get_float(), buffer.get_float())
	energy = buffer.get_float()
	action = buffer.get_u8() as Action
	action_tick = buffer.get_u16()
	steal_cd = buffer.get_u16()
	dash_cd = buffer.get_u16()
	prev_buttons = buffer.get_u8()
	last_seq = buffer.get_u32()
