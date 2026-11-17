class_name TutorialRules
extends RefCounted
## Judges one lesson of Học chơi (G8T-5, PD-065) on a MatchSim; no nodes. begin() stages the lesson's drill
## (MatchSim.stage_drill) and starts a try; MatchSim.event and watch(), called after every step, decide it: the goal
## met (progressed, and passed once goal_count is reached) or missed (failed). A try is missed when the other side
## scores, when the player's side scores a basket the goal does not ask for, when the ball goes to the other side or
## lies loose (a miss, a block, a brick), or after the lesson's attempt_ticks. Nothing more is judged until the next
## begin(), unless a lesson goes on after a success (restage false).

signal progressed(count: int)
signal passed
signal failed(fails: int)

## Missed tries after which the lesson's hint shows.
const HINT_AFTER := 3

var lesson: TutorialLesson
var sim: MatchSim
## The player's seat.
var seat: int = 0
## Successes so far, and missed tries.
var count: int = 0
var fails: int = 0
## This try has been decided (a success or a miss) and waits for begin().
var decided: bool = false
var _ticks: int = 0
var _last_holder: int = -1
var _was_dashing: bool = false
## The player's shot under way: &"air" while it shoots from a W jump; and the last one it released (&"", &"air",
## &"super").
var _aiming: StringName = &""
var _last_shot: StringName = &""


func _init(lesson_data: TutorialLesson, match_sim: MatchSim) -> void:
	lesson = lesson_data
	sim = match_sim
	sim.event.connect(_on_event)


## Stops listening to the match (another lesson takes over).
func release() -> void:
	if sim.event.is_connected(_on_event):
		sim.event.disconnect(_on_event)


func hint_shown() -> bool:
	return fails >= HINT_AFTER


func is_passed() -> bool:
	return count >= lesson.goal_count


## Stages the drill again and starts a try.
func begin() -> void:
	var opponent := 1 - seat
	var positions := PackedFloat32Array([0.0, 0.0])
	positions[seat] = lesson.player_x
	positions[opponent] = lesson.opponent_x
	var energy := PackedFloat32Array([0.0, 0.0])
	energy[seat] = lesson.player_energy
	sim.stage_drill(positions, seat if lesson.player_has_ball else opponent, energy)
	decided = false
	_ticks = 0
	_last_holder = sim.holder
	_was_dashing = false
	_aiming = &""
	_last_shot = &""


## Counts nothing that happened so far (after the demo).
func clear() -> void:
	count = 0
	fails = 0


## After each step of the match.
func watch() -> void:
	if decided:
		return
	_ticks += 1
	var me := sim.athletes[seat]
	var dashing := me.action == AthleteState.Action.DASH
	if lesson.goal == &"dash" and dashing and not _was_dashing:
		_succeed()
	_was_dashing = dashing
	if me.action == AthleteState.Action.AIR_SHOT:
		_aiming = &"air"
	elif me.action == AthleteState.Action.JUMP_SHOT:
		_aiming = &""
	if decided:
		return
	var turned := sim.holder >= 0 and sim.holder != _last_holder and sim.team_of(sim.holder) != sim.team_of(seat)
	_last_holder = sim.holder
	if turned or sim.ball_mode == MatchSim.BallMode.LOOSE or (lesson.attempt_ticks > 0 and _ticks >= lesson.attempt_ticks):
		_fail()


func _on_event(_tick: int, kind: StringName, a: int, b: int) -> void:
	if decided:
		return
	match kind:
		&"super":
			if a == seat:
				_last_shot = &"super"
		&"shot":
			if a == seat and _last_shot != &"super":
				_last_shot = _aiming
		&"score":
			if a != sim.team_of(seat):
				_fail()
			elif lesson.goal == &"score" and (lesson.goal_points == 0 or b == lesson.goal_points) \
					and (lesson.goal_shot.is_empty() or lesson.goal_shot == _last_shot):
				_succeed()
			else:
				_fail()
		_:
			if kind == lesson.goal and a == seat:
				_succeed()


func _succeed() -> void:
	count += 1
	decided = lesson.restage or is_passed()
	progressed.emit(count)
	if is_passed():
		passed.emit()


func _fail() -> void:
	fails += 1
	decided = true
	failed.emit(fails)
