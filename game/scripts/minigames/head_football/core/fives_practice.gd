class_name FivesPractice
extends RefCounted
## Local four-step drill. Each step waits for an outcome in the match simulation.
enum Stage { DRIBBLE, PASS, SWITCH, SHOOT }
const K = FivesRules.Key
const SUCCESS_TICKS := 40
const ALLOWED := [K.LEFT | K.RIGHT | K.UP | K.DOWN | K.SPRINT, K.PASS, K.SWITCH, K.SHOOT]

var stage := Stage.DRIBBLE
var success_ticks := 0
var complete := false
var _game: FivesMatch
var _start: Vector2
var _player: int


func _init(game: FivesMatch) -> void:
	_game = game
	_prepare()


func _prepare() -> void:
	_game.kickoff(1 if stage == Stage.SWITCH else 0)
	_game.countdown = 0
	_player = _game.controlled[0]
	if stage == Stage.PASS:
		_game.positions[_game.controlled[1]] = FivesRules.MID + Vector2(24, 67)
	elif stage == Stage.SHOOT:
		_game.positions[_player] = FivesRules.MID + Vector2(182, 0)
		_game.positions[FivesRules.PER_TEAM] = Vector2(FivesRules.SIZE.x - 15, 62)
	_start = _game.positions[_player]
	_game.ball = _game.positions[_game.owner] + (Vector2.LEFT if stage == Stage.SWITCH else Vector2.RIGHT) * 8.0


func advance(mask: int) -> void:
	if complete:
		return
	if success_ticks > 0:
		success_ticks -= 1
		if success_ticks == 0:
			if stage == Stage.SHOOT:
				complete = true
			else:
				stage = (stage + 1) as Stage
				_prepare()
		return
	_game.step_practice(mask & int(ALLOWED[stage]))
	var passed := false
	match stage:
		Stage.DRIBBLE:
			passed = _game.positions[_player].distance_to(_start) >= 36.0
		Stage.PASS:
			passed = _game.owner >= 0 and _game.owner != _player and _game.controlled[0] == _game.owner
		Stage.SWITCH:
			passed = _game.controlled[0] != _player
		Stage.SHOOT:
			passed = _game.score[0] > 0
	if passed:
		success_ticks = SUCCESS_TICKS
