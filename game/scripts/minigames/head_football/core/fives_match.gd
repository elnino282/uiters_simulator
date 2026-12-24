class_name FivesMatch
extends RefCounted
## Five-a-side friendly. Only the server advances this state, at 60 Hz.
const R = FivesRules
const K = R.Key
const DURATION := 90 * 60
const COUNTDOWN := 3 * 60

var positions: Array[Vector2] = []
var controlled: Array[int] = []
var score: Array[int] = [0, 0]
var ball := R.MID
var velocity := Vector2.ZERO
var owner := -1
var ticks_left := DURATION
var countdown := COUNTDOWN


func _init() -> void:
	kickoff(0)


func kickoff(side: int) -> void:
	positions.clear()
	for i in R.NAMES.size():
		positions.append(R.home(i))
	controlled = [3, 4, 8, 9]
	owner = controlled[side * 2]
	positions[owner] = R.oriented(R.MID - Vector2(8, 0), side)
	ball = R.MID
	velocity = Vector2.ZERO
	countdown = COUNTDOWN


func switch_player(seat: int) -> void:
	var current := controlled[seat]
	if current == owner:
		return
	var best := INF
	for i in positions.size():
		if R.team(i) != R.team(current) or R.keeper(i) or i == current or i == controlled[seat ^ 1]:
			continue
		var distance := positions[i].distance_squared_to(ball)
		if distance < best:
			best = distance
			controlled[seat] = i
