class_name FootballTutorialRules
extends RefCounted
## Học chơi of head football (PD-066): stages one lesson's drill on a fresh FootballMatch, plays the demo's keys for
## the player's seat, and judges an attempt from the match's contacts and state. A lesson is a TutorialLesson of
## football_course.tres: `demo` names the drill, `goal` what counts, `goal_shot` the kick or goal style it asks for.
## Goals: &"goal" (seat 0 scores, of `goal_shot` style when set), &"over" (the ball passes the defender without it
## touching it), &"header" (seat 0 heads it forward), &"trap" (a chest or thigh trap), &"kick_style" (a kick of
## `goal_shot` style), &"save" (a save that keeps the goal out). An attempt fails when the ball goes into seat 0's
## goal, when the defender touches a ball it should not, or when time runs out. Pure logic: FootballTutorial shows it.

signal progressed(count: int)
signal passed
signal failed(fails: int)

const Keys = FootballPlayer.Action
## How long an attempt may run before it counts as a miss (ticks).
const ATTEMPT_TICKS := 300
## The hint shows after this many misses.
const HINT_AFTER := 3
## Where the drills stand the two athletes and the ball.
const PLAYER_X := 300.0

var lesson: TutorialLesson
var sim: FootballMatch
var count: int = 0
var fails: int = 0
## The attempt is over (passed or failed); the screen stages it again or moves on.
var decided: bool = false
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
	_ticks = 0
	_pressed.clear()
	decided = false
	return sim


## Forgets the count of a lesson (a demo again, or the player's turn from the start).
func clear() -> void:
	count = 0
	_passed = false
	decided = false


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
