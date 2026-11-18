class_name FootballPlayer
extends RefCounted

enum Action { LEFT = 1, RIGHT = 2, JUMP = 4, KICK = 8, SUPER = 16 }

var feet: Vector2
var velocity: Vector2
var side: int
var facing: int
var movement_facing: int
var swing: int = 0
var charged: bool = false
var super_available: bool
var hit: bool = false
var previous: int = 0
var jump_buffer: int = 0


func _init(direction: int, super_enabled: bool) -> void:
	side = direction
	facing = side
	movement_facing = side
	super_available = super_enabled


func reset(at: Vector2) -> void:
	feet = at
	facing = side
	movement_facing = side
	velocity = Vector2.ZERO
	swing = 0
	charged = false
	hit = false
	jump_buffer = 0


func head() -> Vector2:
	return feet + Vector2(0, -65)


func boot() -> Vector2:
	return feet + Vector2(facing * 22, -11)


## Centre of the kick reach.
func hip() -> Vector2:
	return feet + Vector2(0, -26)


## Hybrid shots leave along the line from this point to the ball.
func kick_origin() -> Vector2:
	# Just below the grass, so a ball resting on it already leaves rising (closer = steeper).
	return feet + Vector2(-facing * 2, 10)


func can_strike() -> bool:
	return not hit and swing >= 5 and swing <= 8


func step(keys: int, hybrid: bool, params: FootballParams, ball_x: float) -> void:
	var pressed := keys & ~previous
	previous = keys
	var axis := int(bool(keys & Action.RIGHT)) - int(bool(keys & Action.LEFT))
	if axis != 0:
		movement_facing = axis
	velocity.x = move_toward(velocity.x, axis * params.run_speed, 42.0)
	if pressed & Action.JUMP:
		jump_buffer = 6 if hybrid else 1
	if jump_buffer > 0:
		jump_buffer -= 1
		if feet.y >= FootballMatch.FLOOR:
			velocity.y = -params.jump_speed
			jump_buffer = 0
	swing = maxi(0, swing - 1)
	if swing == 0:
		facing = movement_facing
		charged = false
		if super_available and pressed & Action.SUPER:
			super_available = false
			charged = true
			swing = 26
			_begin_strike(ball_x)
		elif pressed & Action.KICK:
			swing = 11 if hybrid else 8
			_begin_strike(ball_x)
	velocity.y += params.player_gravity / 60.0
	feet += velocity / 60.0
	feet.x = clampf(feet.x, 38.0, FootballMatch.WIDTH - 38.0)
	if feet.y >= FootballMatch.FLOOR:
		feet.y = FootballMatch.FLOOR
		velocity.y = 0.0
	feet = FootballMatch.snap_position(feet)


func _begin_strike(ball_x: float) -> void:
	var offset := ball_x - feet.x
	facing = side if absf(offset) <= 5.0 else int(signf(offset))
	hit = false


func copy_state_from(source: FootballPlayer) -> void:
	feet = source.feet
	velocity = source.velocity
	facing = source.facing
	movement_facing = source.movement_facing
	swing = source.swing
	charged = source.charged
	super_available = source.super_available
	hit = source.hit
	previous = source.previous
	jump_buffer = source.jump_buffer
