class_name BadmintonPlayer
extends RefCounted
## One player of a badminton match (PD-074): running, jumping and the swing's phases. It reads one button mask a
## tick, like FootballPlayer; the match decides what the racket meets.

enum Action { LEFT = 1, RIGHT = 2, JUMP = 4, SWING = 8 }

## The centre of the racket's reach, from the feet.
const CHEST := Vector2(0, -46)
## Where the server holds the shuttle, from the feet, facing right.
const HAND := Vector2(14, -30)
## Ticks the serving pose stays on show.
const SERVE_SHOW_TICKS := 12

var feet: Vector2
var velocity: Vector2
## +1 on the left half (facing right), -1 on the right half.
var side: int
var previous: int = 0
## The buttons that went down this tick.
var pressed: int = 0
var jump_buffer: int = 0
var swing_buffer: int = 0
## 0 when the racket is at rest, else the tick of the swing (1 is the first of the wind-up).
var swing_tick: int = 0
var swing_total: int = 0
## The swing met the shuttle.
var hit: bool = false
## The swing became a lunge (a save): a long, slow recovery.
var lunging: bool = false
## What the swing shows (&"over" or &"under" until contact, then the shot; &"serve"); the view draws it.
var move: StringName = &""


func _init(direction: int) -> void:
	side = direction


func reset(at: Vector2) -> void:
	feet = at
	velocity = Vector2.ZERO
	jump_buffer = 0
	swing_buffer = 0
	swing_tick = 0
	swing_total = 0
	hit = false
	lunging = false
	move = &""


func chest() -> Vector2:
	return feet + CHEST


func hand() -> Vector2:
	return feet + Vector2(HAND.x * side, HAND.y)


func airborne() -> bool:
	return feet.y < BadmintonMatch.FLOOR - 6.0


## The racket can meet the shuttle on this tick.
func can_strike(params: BadmintonParams) -> bool:
	return not hit and swing_tick > params.windup_ticks and swing_tick <= params.windup_ticks + params.active_ticks


## One tick between `low` and `high` along the floor. `may_swing` is false while a serve is waiting.
func step(keys: int, params: BadmintonParams, low: float, high: float, may_swing: bool) -> void:
	pressed = keys & ~previous
	previous = keys
	var axis := int(bool(keys & Action.RIGHT)) - int(bool(keys & Action.LEFT))
	var top := params.run_speed * (params.lunge_run_share if lunging else 1.0)
	velocity.x = move_toward(velocity.x, axis * top, params.run_accel)
	if pressed & Action.JUMP:
		jump_buffer = params.jump_buffer_ticks
	if jump_buffer > 0:
		jump_buffer -= 1
		if feet.y >= BadmintonMatch.FLOOR and not lunging:
			velocity.y = -params.jump_speed
			jump_buffer = 0
	if pressed & Action.SWING:
		swing_buffer = params.swing_buffer_ticks
	if swing_tick > 0:
		swing_tick += 1
		if swing_tick > swing_total:
			swing_tick = 0
			hit = false
			lunging = false
			move = &""
	if swing_tick == 0 and swing_buffer > 0 and may_swing:
		swing_buffer = 0
		swing_tick = 1
		swing_total = params.windup_ticks + params.active_ticks + params.recover_ticks
		move = &"over"
	swing_buffer = maxi(swing_buffer - 1, 0)
	velocity.y += params.player_gravity * BadmintonFlight.DT
	feet = BadmintonFlight.moved(feet, velocity * BadmintonFlight.DT)
	feet.x = clampf(feet.x, low, high)
	if feet.y >= BadmintonMatch.FLOOR:
		feet.y = BadmintonMatch.FLOOR
		velocity.y = 0.0


## The swing met the shuttle with `shot`; a lunge recovers for longer.
func connect_shot(shot: StringName, lunge: bool, params: BadmintonParams) -> void:
	hit = true
	move = shot
	if lunge:
		lunging = true
		swing_total = swing_tick + params.lunge_recover_ticks


## Shows the serving pose for a moment.
func show_serve() -> void:
	hit = true
	move = &"serve"
	swing_tick = 1
	swing_total = SERVE_SHOW_TICKS
	swing_buffer = 0


func copy_state_from(source: BadmintonPlayer) -> void:
	feet = source.feet
	velocity = source.velocity
	previous = source.previous
	pressed = source.pressed
	jump_buffer = source.jump_buffer
	swing_buffer = source.swing_buffer
	swing_tick = source.swing_tick
	swing_total = source.swing_total
	hit = source.hit
	lunging = source.lunging
	move = source.move
