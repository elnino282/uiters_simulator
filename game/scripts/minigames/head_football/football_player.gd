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
## Ticks before a new kick may begin (thrown back from a kick clash).
var stun: int = 0
## A kick or a Super (its key bits) pressed in the last ticks of a recovery is kept and begins as soon as it may.
const STRIKE_BUFFER_TICKS := 6
var buffered: int = 0
var buffer_ticks: int = 0
## Swings in a row that met nothing, and the ticks since the last swing ended.
var whiffs: int = 0
var idle_ticks: int = 0
## Ticks on the grass since the last landing, and the hops in a row begun before `hop_rest` of them.
var ground_ticks: int = 1000
var hops: int = 0
## Already bounced off the other player's head since it left the grass: it slides off instead of riding there.
var stomped: bool = false
var previous: int = 0
var jump_buffer: int = 0
## The football move on show (&"kick_drive", &"kick_chip", &"volley", &"bicycle", &"header", &"trap_chest",
## &"trap_thigh", or empty) and the ticks since it began. Kicks pick theirs when the key is pressed; the match sets
## headers and traps when they happen. The view draws it; the match reads only &"bicycle".
var move: StringName = &""
var move_age: int = 0
## How long a header or a trap stays on show.
const TOUCH_MOVE_TICKS := 12
const KICKS: Array[StringName] = [&"kick_drive", &"kick_chip", &"volley", &"bicycle"]


## Hybrid's longer strike window (set by the match).
var strike_window_long: bool = false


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
	stun = 0
	buffered = 0
	whiffs = 0
	idle_ticks = 0
	ground_ticks = 1000
	hops = 0
	stomped = false
	jump_buffer = 0
	move = &""
	move_age = 0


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


## The boot can meet the ball from three ticks after the press for six ticks (Classic: four, swing 8 down to 5).
func can_strike() -> bool:
	return not hit and swing >= (3 if strike_window_long else 5) and swing <= 8


## A kick under way that has not met the ball and still may.
func kick_pending() -> bool:
	return not hit and swing >= (3 if strike_window_long else 5)


## Ends the kick under way, if any; no other begins for `ticks`.
func throw_back(ticks: int) -> void:
	swing = 0
	hit = true
	charged = false
	buffered = 0
	whiffs = 0
	move = &""
	stun = ticks


## The first ticks of a plain kick, before the boot can meet the ball.
func winding_up() -> bool:
	return not hit and not charged and move in KICKS and swing > 8


func step(keys: int, hybrid: bool, params: FootballParams, ball: Vector2) -> void:
	var pressed := keys & ~previous
	previous = keys
	var axis := int(bool(keys & Action.RIGHT)) - int(bool(keys & Action.LEFT))
	if axis != 0:
		movement_facing = axis
	var pace := params.whiff_pace if hybrid and stun > 0 and whiffs > 0 else 1.0
	pace *= freshness(params)
	velocity.x = move_toward(velocity.x, axis * params.run_speed * pace, 42.0)
	if pressed & Action.JUMP:
		jump_buffer = 6 if hybrid else 1
	if jump_buffer > 0:
		jump_buffer -= 1
		if feet.y >= FootballMatch.FLOOR:
			hops = mini(hops + 1, 3) if hybrid and ground_ticks < params.hop_rest else 0
			ground_ticks = 0
			velocity.y = -params.jump_speed * freshness(params)
			jump_buffer = 0
	stun = maxi(0, stun - 1)
	buffer_ticks -= 1
	if buffer_ticks < 0:
		buffered = 0
	idle_ticks += 1
	if swing > 0:
		swing -= 1
		if swing == 0 and hybrid:
			_end_swing(params)
	if idle_ticks > params.whiff_forget:
		whiffs = 0
	move_age += 1
	if (move in KICKS and swing == 0) or (move_age > TOUCH_MOVE_TICKS and move not in KICKS):
		move = &""
	if swing == 0:
		facing = movement_facing
		charged = false
		var fresh := pressed & (Action.KICK | (Action.SUPER if super_available else 0))
		var strike := fresh | buffered
		if stun > 0:
			if hybrid and fresh:
				buffered = strike
				buffer_ticks = STRIKE_BUFFER_TICKS
		elif strike & Action.SUPER:
			buffered = 0
			super_available = false
			charged = true
			swing = 26
			_begin_strike(ball, params)
		elif strike & Action.KICK:
			buffered = 0
			swing = 11 if hybrid else 8
			_begin_strike(ball, params)
	ground_ticks = ground_ticks + 1 if feet.y >= FootballMatch.FLOOR and velocity.y >= 0.0 else 0
	velocity.y += params.player_gravity / 60.0
	feet += velocity / 60.0
	feet.x = clampf(feet.x, 38.0, FootballMatch.WIDTH - 38.0)
	if feet.y >= FootballMatch.FLOOR:
		feet.y = FootballMatch.FLOOR
		velocity.y = 0.0
		stomped = false
	feet = FootballMatch.snap_position(feet)


## Recovering from the second miss in a row or a later one: slow, and seen to be.
func off_balance() -> bool:
	return stun > 0 and whiffs > 1


## 1 for rested legs, less after hopping again and again (`hop_loss`): the share of its jump, run and header it has.
func freshness(params: FootballParams) -> float:
	return 1.0 - params.hop_loss * hops if ground_ticks < params.hop_rest else 1.0


## The swing is over: a moment before the next, longer after misses.
func _end_swing(params: FootballParams) -> void:
	whiffs = 0 if hit else whiffs + 1
	idle_ticks = 0
	stun = maxi(stun, params.kick_recovery if hit else mini(params.whiff_recovery * whiffs, params.whiff_most))


func _begin_strike(ball: Vector2, params: FootballParams) -> void:
	var offset := ball.x - feet.x
	facing = side if absf(offset) <= 5.0 else int(signf(offset))
	hit = false
	move_age = 0
	move = kick_move(ball, params)
	if move == &"bicycle":
		# Back to the goal it attacks: it falls back and swings the ball over its own head.
		facing = -side


## The kick a press makes of the ball where it is: an overhead (bicycle) kick when up in the air under a ball above
## the head, a volley of a raised ball, a chip of a grass ball at the toe, else a drive.
func kick_move(ball: Vector2, params: FootballParams) -> StringName:
	var top := head().y - FootballMatch.HEAD
	if (feet.y < FootballMatch.FLOOR - 8.0 and ball.y < head().y and ball.distance_to(head()) <= params.bicycle_reach
			and absf(ball.x - feet.x) <= 30.0):
		return &"bicycle"
	var grounded := ball.y >= FootballMatch.FLOOR - FootballMatch.BALL - 4.0
	if ball.y < feet.y - 24.0 or (not grounded and ball.y >= top):
		return &"volley"
	if grounded and absf(ball.x - feet.x) <= FootballMatch.BODY + FootballMatch.BALL + params.chip_reach:
		return &"kick_chip"
	return &"kick_drive"


## Shows a header or a trap (not over a kick in progress).
func show_move(shown: StringName) -> void:
	if swing > 0 and move in KICKS:
		return
	move = shown
	move_age = 0


func copy_state_from(source: FootballPlayer) -> void:
	feet = source.feet
	velocity = source.velocity
	facing = source.facing
	movement_facing = source.movement_facing
	swing = source.swing
	charged = source.charged
	super_available = source.super_available
	hit = source.hit
	stun = source.stun
	buffered = source.buffered
	buffer_ticks = source.buffer_ticks
	whiffs = source.whiffs
	idle_ticks = source.idle_ticks
	ground_ticks = source.ground_ticks
	hops = source.hops
	stomped = source.stomped
	previous = source.previous
	jump_buffer = source.jump_buffer
	move = source.move
	move_age = source.move_age
