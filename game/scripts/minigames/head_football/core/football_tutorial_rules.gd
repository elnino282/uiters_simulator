class_name FootballTutorialRules
extends RefCounted
## Học chơi of head football (PD-066): stages one lesson's drill on a fresh FootballMatch, plays the demo's keys for
## the player's seat, and judges an attempt from the match's contacts and state. A lesson is a TutorialLesson of
## football_course.tres: `demo` names the drill, `goal` what counts, `goal_shot` the kick or goal style it asks for.
## Goals: &"goal" (seat 0 scores, of `goal_shot` style when set), &"over" (the ball passes the defender without it
## touching it), &"header" (seat 0 heads it forward), &"trap" (a chest or thigh trap), &"kick_style" (a kick of
## `goal_shot` style), &"save" (a save that keeps the goal out). An attempt fails when the ball goes into seat 0's
## goal, when the defender touches a ball it should not, or when time runs out. Kicks that meet no ball are counted in a
## row (`whiffs`) with what to do about the last one (`whiff_tip`). In the first shot (&"fb_first_shot": a ball rolling
## to the feet, the defender behind) and under the bar (&"fb_under_bar": a ball bouncing close to the body, so a kick
## while it is up goes over) a whiff, or a shot that does not go in, fails at once. Pure logic: FootballTutorial shows it.

signal progressed(count: int)
signal passed
signal failed(fails: int)
## A kick met no ball (after `failed`, when that failed the attempt).
signal whiffed(whiffs: int)

const Keys = FootballPlayer.Action
## How long an attempt may run before it counts as a miss (ticks).
const ATTEMPT_TICKS := 300
## The hint shows after this many misses.
const HINT_AFTER := 3
## Where the drills stand the two athletes and the ball.
const PLAYER_X := 300.0
const FIRST_SHOT := &"fb_first_shot"
## The first shot: far enough out that a ball scooped off the toe comes down under the bar; the ball rolls in from
## `FIRST_SHOT_BALL` ahead.
const FIRST_SHOT_X := 250.0
const FIRST_SHOT_BALL := 150.0
const FIRST_SHOT_ROLL := 110.0
## Under the bar: the ball drops from `UNDER_BAR_BALL` beside a player this far up the pitch.
const UNDER_BAR := &"fb_under_bar"
const UNDER_BAR_X := 440.0
const UNDER_BAR_BALL := Vector2(26, -70)
## The drills of one shot each: a whiff fails them at once.
const ONE_SHOT: Array[StringName] = [FIRST_SHOT, UNDER_BAR]
## A first shot that has not gone in this long after the kick is a miss.
const FIRST_SHOT_FLIGHT := 180
## The tip of a whiff shows from this many in a row.
const TIP_AFTER := 2
const TIP_CLOSER := "Tiến gần bóng"
const TIP_WAIT := "Đợi bóng rơi"

var lesson: TutorialLesson
var sim: FootballMatch
var count: int = 0
var fails: int = 0
## The attempt is over (passed or failed); the screen stages it again or moves on.
var decided: bool = false
## Kicks in a row that met no ball, and the tip for the last one ("" in the bicycle lesson, which has its own timing).
var whiffs: int = 0
var whiff_tip: String = ""
var _swing: int = 0
var _swing_open: bool = false
var _flight: int = -1
var _passed: bool = false
var _ticks: int = 0
var _pressed: Dictionary = {}


func _init(for_lesson: TutorialLesson) -> void:
	lesson = for_lesson


## A fresh match set up for the drill (the screen plays it).
func stage() -> FootballMatch:
	var drill := lesson.demo
	var scenario := FootballMatch.Scenario.SAVE if drill == &"fb_save" else FootballMatch.Scenario.MATCH
	sim = FootballMatch.new(FootballMatch.VariantMode.WOW, scenario, false, true)
	sim.contact.connect(_on_contact)
	var me := sim.players[0]
	var other := sim.players[1]
	if drill != &"fb_save":
		me.feet.x = PLAYER_X
		other.feet.x = 60.0
		sim.velocity = Vector2.ZERO
	match drill:
		&"fb_drive":
			sim.ball = me.feet + Vector2(44, -FootballMatch.BALL)
		&"fb_super":
			# Close enough that the rising Super is still under the bar when it reaches the goal.
			me.feet.x = 470.0
			sim.ball = me.feet + Vector2(44, -FootballMatch.BALL)
		&"fb_chip":
			other.feet.x = PLAYER_X + 150.0
			sim.ball = me.feet + Vector2(20, -FootballMatch.BALL)
		&"fb_header":
			me.feet.x = 420.0
			sim.ball = me.head() + Vector2(8, -130)
		&"fb_trap":
			other.feet.x = 600.0
			sim.ball = me.feet + Vector2(140, -38)
			sim.velocity = Vector2(-150, -147)
		&"fb_volley":
			sim.ball = me.feet + Vector2(32, -140)
		&"fb_bicycle":
			sim.ball = me.head() + Vector2(4, -150)
		FIRST_SHOT:
			me.feet.x = FIRST_SHOT_X
			sim.ball = me.feet + Vector2(FIRST_SHOT_BALL, -FootballMatch.BALL)
			sim.velocity = Vector2(-FIRST_SHOT_ROLL, 0)
		UNDER_BAR:
			me.feet.x = UNDER_BAR_X
			sim.ball = me.feet + UNDER_BAR_BALL
	_ticks = 0
	_pressed.clear()
	_swing = 0
	_swing_open = false
	_flight = -1
	decided = false
	return sim


## Forgets the count of a lesson (a demo again, or the player's turn from the start).
func clear() -> void:
	count = 0
	_passed = false
	decided = false
	whiffs = 0


func is_passed() -> bool:
	return _passed


func hint_shown() -> bool:
	return fails >= HINT_AFTER


## The demo's keys for the player's seat this tick: how the computer shows the move.
func demo_keys() -> int:
	var me := sim.players[0]
	match lesson.demo:
		&"fb_drive", &"fb_chip":
			return _once(&"kick", Keys.KICK, _ticks >= 10)
		FIRST_SHOT:
			return _once(&"kick", Keys.KICK, sim.ball.x - me.feet.x <= 46.0)
		UNDER_BAR:
			# Half a step back from the ball coming to rest, then the laces.
			if sim.ball.y < FootballMatch.FLOOR - FootballMatch.BALL - 1.0 or sim.velocity.y < -1.0:
				return 0
			if sim.ball.x - me.feet.x < 36.0:
				return Keys.LEFT
			return _once(&"kick", Keys.KICK, absf(me.velocity.x) < 1.0)
		&"fb_super":
			return _once(&"super", Keys.SUPER, _ticks >= 10)
		&"fb_volley":
			return _once(&"kick", Keys.KICK, sim.ball.y >= me.feet.y - 60.0 and sim.velocity.y > 0)
		&"fb_bicycle":
			var jump := _once(&"jump", Keys.JUMP, sim.ball.y >= me.head().y - 115.0)
			var kick := _once(&"kick", Keys.KICK, me.feet.y < FootballMatch.FLOOR - 8.0
					and me.kick_move(sim.ball, sim.params) == &"bicycle")
			return jump | kick
		&"fb_save":
			return _once(&"jump", Keys.JUMP, _ticks >= 15)
	return 0


## One press of `key` the first tick `ready` holds (held for one tick only).
func _once(key: StringName, bit: int, ready: bool) -> int:
	if not ready or _pressed.has(key):
		return 0
	_pressed[key] = true
	return bit


## After each step: the state-based goals and the time limit.
func watch() -> void:
	if decided or sim == null:
		return
	_ticks += 1
	var me := sim.players[0]
	_watch_kick(me)
	if decided:
		return
	match lesson.goal:
		&"trap":
			if String(me.move).begins_with("trap"):
				_succeed()
				return
		&"over":
			if sim.ball.x > sim.players[1].feet.x + 30.0 and sim.last_touch == 0:
				_succeed()
				return
	if sim.phase == FootballMatch.Phase.GOAL and sim.scorer == 1:
		_fail()
	elif _ticks >= (lesson.attempt_ticks if lesson.attempt_ticks > 0 else ATTEMPT_TICKS):
		_fail()


## Counts the kicks that meet no ball. A kick is judged when its swing ends (or the next one begins); its tip is read
## when it begins: where the ball was at the press.
func _watch_kick(me: FootballPlayer) -> void:
	var began := me.swing > _swing
	if _swing_open:
		if me.hit and not began:
			_swing_open = false
			whiffs = 0
			_flight = 0
		elif began or me.swing == 0:
			_swing_open = false
			whiffs += 1
			if lesson.demo in ONE_SHOT:
				_fail()
			whiffed.emit(whiffs)
	if began and not decided:
		_swing_open = true
		whiff_tip = TIP_WAIT if sim.ball.y < me.head().y - FootballMatch.HEAD else TIP_CLOSER
		if lesson.demo == &"fb_bicycle":
			whiff_tip = ""
	_swing = me.swing
	if _flight >= 0 and not decided:
		_flight += 1
		# Under the bar the ball is set again as soon as it comes back off the frame.
		var back := lesson.demo == UNDER_BAR and sim.velocity.x < 0.0
		if lesson.demo in ONE_SHOT and (_flight >= FIRST_SHOT_FLIGHT or back) and sim.phase == FootballMatch.Phase.LIVE:
			_fail()


func _on_contact(kind: StringName, seat: int) -> void:
	if decided:
		return
	match lesson.goal:
		&"goal":
			if kind == &"goal" and seat == 0 and not sim.own_goal and (lesson.goal_shot.is_empty() or sim.goal_style == lesson.goal_shot):
				_succeed()
		&"over":
			if seat == 1 and kind in [&"head", &"body"]:
				_fail()
		&"header":
			if kind == &"head" and seat == 0:
				# Judged a moment later: the ball must leave the head forward.
				if sim.velocity.x > 0.0:
					_succeed()
		&"kick_style":
			if kind == &"kick" and seat == 0:
				if sim.last_kick_style == lesson.goal_shot:
					_succeed()
				else:
					_fail()
		&"save":
			if kind == &"save" and seat == 0:
				_succeed()


func _succeed() -> void:
	count += 1
	decided = true
	progressed.emit(count)
	if count >= maxi(lesson.goal_count, 1):
		_passed = true
		passed.emit()


func _fail() -> void:
	fails += 1
	decided = true
	failed.emit(fails)


## Lets go of the match (the lesson closes).
func release() -> void:
	if sim != null and sim.contact.is_connected(_on_contact):
		sim.contact.disconnect(_on_contact)
	sim = null
