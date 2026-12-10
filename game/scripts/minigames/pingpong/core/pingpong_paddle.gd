class_name PingpongPaddle
extends RefCounted
## One seat's paddle (PD-104): where its input puts it on the paddle's surface, and how fast it is moving. The speed
## is measured over the last `speed_window` inputs, not from one tick to the next, so a device that draws 30 frames
## a second (two ticks to a pointer sample) swings as hard as one that draws 60. How fast follows a rise quickly
## and a fall slowly, so the peak of a swing is still there when the paddle reaches the ball; which way is the way
## it moved over those inputs, and only the speed it had that way is kept, so a swing after a wind-up the other way
## or a move across goes the way of the swing, at the swing's speed.

var seat: int
var params: PingpongParams
## In the table's frame: now, and a tick ago (the contact with the ball sweeps between the two).
var position := Vector3.ZERO
var previous := Vector3.ZERO
var velocity := Vector3.ZERO
## The last places, newest first (at most speed_window + 1).
var _trail: Array[Vector3] = []

## A paddle slower than this (m/s) has no direction of its own: it keeps the one it had.
const STILL := 0.05


func _init(paddle_seat: int, match_params: PingpongParams) -> void:
	seat = paddle_seat
	params = match_params
	reset()


## Back to the middle of its reach, at rest.
func reset() -> void:
	position = params.seat_point(seat, 0.0, params.half_length() + 0.2)
	previous = position
	velocity = Vector3.ZERO
	_trail = [position]


## One tick: the paddle goes where `input` says, inside its reach.
func apply(input: int) -> void:
	var x := clampf(PingpongInput.x_of(input), -params.reach_x, params.reach_x)
	var depth := clampf(PingpongInput.depth_of(input), params.near_depth, params.far_depth)
	var target := params.seat_point(seat, x, depth)
	if PingpongInput.is_fresh(input):
		position = target
		previous = target
		velocity = Vector3.ZERO
		_trail = [target]
		return
	previous = position
	position = target
	_trail.push_front(target)
	if _trail.size() > params.speed_window + 1:
		_trail.resize(params.speed_window + 1)
	var span := _trail.size() - 1
	var measured := (_trail[0] - _trail[span]) / (span * PingpongSim.DT)
	var fast := measured.length()
	if fast > STILL:
		# What the paddle had of speed the way it goes now: none after a wind-up the other way or a move across.
		var way := measured / fast
		var held := maxf(velocity.dot(way), 0.0)
		velocity = way * minf(lerpf(held, fast, params.speed_rise if fast > held else params.speed_fall), params.paddle_speed_cap)
	else:
		velocity = velocity.lerp(Vector3.ZERO, params.speed_fall)


func snapshot() -> Array:
	return [position, previous, velocity, _trail.duplicate()]


func restore(state: Array) -> void:
	position = state[0]
	previous = state[1]
	velocity = state[2]
	_trail.assign(state[3])
