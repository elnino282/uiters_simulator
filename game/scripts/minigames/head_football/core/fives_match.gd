class_name FivesMatch
extends RefCounted
## Five-a-side friendly. The server or a solo session advances this state at 60 Hz.
const R = preload("res://scripts/minigames/head_football/core/fives_rules.gd")
const K = R.Key
const DURATION := 90 * 60
const COUNTDOWN := 3 * 60
const KEEPER_HOLD := 40
const RELEASE := 6

var humans: int
var difficulty: StringName
var _commands: Array[int] = [0, 0, 0, 0]
var positions: Array[Vector2] = []
var controlled: Array[int] = []
var score: Array[int] = [0, 0]
var ball := R.MID
var velocity := Vector2.ZERO
var owner := -1
var recovery: Array[int] = []
var hold_ticks := 0
var last_kicker := -1
var release_ticks := 0
var receiver := -1
var passer := -1
var last_goal := -1
var ticks_left := DURATION
var countdown := COUNTDOWN


func _init(human_count: int = R.SEATS, level: StringName = &"") -> void:
	humans = human_count
	difficulty = level
	kickoff(0)


func kickoff(side: int) -> void:
	_commands.fill(0)
	hold_ticks = 0
	last_kicker = -1
	release_ticks = 0
	receiver = -1
	passer = -1
	recovery.resize(R.NAMES.size())
	recovery.fill(0)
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


func keeper_holding() -> bool:
	return owner >= 0 and R.keeper(owner)


func attacking(side: int) -> bool:
	var player := owner if owner >= 0 else receiver
	return player >= 0 and R.team(player) == side


func receive(player: int, preferred: int = -1) -> void:
	owner = player
	release_ticks = 0
	hold_ticks = 0
	receiver = -1
	passer = -1
	velocity = Vector2.ZERO
	ball = positions[player]
	if R.keeper(player):
		ball.x += R.THROW_START * (1 - 2 * R.team(player))
		return
	if humans == 1 and R.team(player) == 0:
		# Follow the ball in solo play, including a pass to the supporting runner.
		if controlled[1] == player:
			controlled[1] = controlled[0]
		controlled[0] = player
		_commands[1] = 0
		return
	if player in controlled:
		return
	var first := R.team(player) * 2
	if preferred != first and preferred != first + 1:
		var a := positions[controlled[first]].distance_to(ball)
		var b := positions[controlled[first + 1]].distance_to(ball)
		preferred = first if a <= b else first + 1
	controlled[preferred] = player


func pass_to(target: int, run: Vector2) -> void:
	var distance := positions[target].distance_to(positions[owner])
	var lead := run * minf(distance / 350.0, 0.24)
	var destination := R.in_play(positions[target] + lead)
	_launch(destination, clampf(270.0 + distance * 0.45, 300.0, 450.0))
	receiver = target
	passer = controlled.find(last_kicker)


func _launch(destination: Vector2, speed: float) -> void:
	if not keeper_holding():
		ball = positions[owner]
	velocity = ball.direction_to(destination) * speed
	last_kicker = owner
	owner = -1
	release_ticks = RELEASE
	receiver = -1
	passer = -1


func shoot(aim: Vector2) -> void:
	var target := Vector2(R.SIZE.x, R.MID.y + signf(aim.y) * (R.MOUTH - 6))
	_launch(R.oriented(target, R.team(owner)), 490.0)


func _move(keys: Array[int]) -> void:
	for seat in R.SEATS:
		if keys[seat] & K.SWITCH:
			switch_player(seat)
	var restart := keeper_holding()
	var pressing := [
		-1 if restart or attacking(0) else FivesAI.presser(0, positions, controlled, ball),
		-1 if restart or attacking(1) else FivesAI.presser(1, positions, controlled, ball),
	]
	for i in positions.size():
		if restart and owner == i:
			continue
		var seat := controlled.find(i)
		if seat >= 0:
			positions[i] = R.in_play(positions[i] + R.motion(keys[seat], owner == i) / 60.0)
			continue
		var side := R.team(i)
		var attack := attacking(side)
		var target := FivesAI.support(i, ball, attack)
		var speed := 87.0
		if R.keeper(i):
			target = FivesAI.keeper_target(side, ball)
			speed = 96.0
		elif receiver == i or (i == pressing[side] and (owner < 0 or positions[i].distance_to(ball) < 146.0)):
			target = ball + velocity * 0.07
			speed = 109.0
		if side == 1 and humans < R.SEATS:
			if difficulty == &"easy":
				speed *= 0.75
			elif difficulty == &"hard":
				speed *= 1.12
		positions[i] = R.in_play(positions[i].move_toward(target, speed / 60.0))
	_separate()


func _separate() -> void:
	# Feet at the same x need more depth to keep both shirts visible.
	for i in positions.size():
		if R.keeper(i):
			continue
		for j in i:
			var offset := positions[i] - positions[j]
			if absf(offset.x) >= 18.0 or absf(offset.y) >= 24.0 or R.keeper(j):
				continue
			var distance := Vector2(offset.x, offset.y * 0.75).length()
			if distance >= 18.0:
				continue
			var push := offset * (18.0 / distance - 1.0) * 0.5 if distance > 0.001 else Vector2.RIGHT * 9.0
			positions[i] = R.in_play(positions[i] + push)
			positions[j] = R.in_play(positions[j] - push)
	for i in positions.size():
		if not R.keeper(i):
			positions[i] = R.avoid_keeper(positions[i], positions)


func _roll() -> void:
	var start := ball
	ball += velocity / 60.0
	velocity = velocity.move_toward(Vector2.ZERO, 1.5)
	if ball.x < 0 or ball.x > R.SIZE.x:
		var side := 0 if ball.x < 0 else 1
		var line := R.SIZE.x * side
		var crossing := lerpf(start.y, ball.y, (line - start.x) / (ball.x - start.x))
		if absf(crossing - R.MID.y) < R.MOUTH - 3:
			last_goal = 1 - side
			score[last_goal] += 1
			kickoff(side)
			return
		velocity.x *= -0.72
		ball.x = line * 2 - ball.x
	if ball.y < 0 or ball.y > R.SIZE.y:
		ball.y = -ball.y if ball.y < 0 else R.SIZE.y * 2 - ball.y
		velocity.y *= -0.72
	_collect()


func _collect() -> void:
	# The first part of a keeper's throw travels above tackling height.
	if release_ticks > 1 and R.keeper(last_kicker):
		release_ticks -= 1
		return
	var closest := -1
	var best := INF
	for i in positions.size():
		if release_ticks > 0 and i == last_kicker:
			continue
		var distance := positions[i].distance_to(ball)
		if R.keeper(i):
			if distance <= 14.0:
				closest = i
				break
			continue
		if distance <= 10.0 and distance < best:
			closest = i
			best = distance
	release_ticks = maxi(0, release_ticks - 1)
	if closest >= 0:
		receive(closest, passer if closest == receiver else -1)


func _challenge(keys: Array[int]) -> void:
	if hold_ticks < 12:
		return
	var winner := -1
	var best := INF
	for i in positions.size():
		if R.team(i) == R.team(owner) or recovery[i] > 0:
			continue
		var seat := controlled.find(i)
		if seat >= 0 and (keys[seat] & K.PASS) == 0:
			continue
		var distance := positions[i].distance_to(ball)
		var reach := 24.0 if seat >= 0 else 17.0
		if seat >= 0 or distance <= reach:
			recovery[i] = 32
		if distance <= reach and distance < best:
			winner = i
			best = distance
	if winner >= 0:
		recovery[owner] = 26
		receive(winner)


func _distribute(keys: Array[int]) -> void:
	var target := FivesAI.outlet(owner, positions, controlled)
	if target < 0:
		# Nobody is free. Clear towards the far wing, never back across goal.
		var y := R.SIZE.y - 32.0 if ball.y <= R.MID.y else 32.0
		_launch(Vector2(R.MID.x, y), 420.0)
		return
	var seat := controlled.find(target)
	# CPU runners turn to meet the throw. Only lead a human running upfield.
	var run := R.motion(keys[seat], false) if seat >= 0 and seat < humans else Vector2.ZERO
	if run.x * (1 - 2 * R.team(owner)) < 0:
		run = Vector2.ZERO
	pass_to(target, run)


func _possess(keys: Array[int]) -> void:
	hold_ticks += 1
	if keeper_holding():
		if hold_ticks >= KEEPER_HOLD:
			_distribute(keys)
		return
	var seat := controlled.find(owner)
	var mask := keys[seat] if seat >= 0 else 0
	var aim := R.direction(mask)
	var facing := aim if aim != Vector2.ZERO else Vector2.RIGHT if R.team(owner) == 0 else Vector2.LEFT
	ball = (positions[owner] + facing * 8.0).clamp(Vector2.ONE, R.SIZE - Vector2.ONE)
	if mask & K.SHOOT:
		shoot(aim)
	elif mask & K.PASS:
		var target := R.receiver(positions, owner, controlled[seat ^ 1], aim)
		var teammate := controlled.find(target)
		var run := R.motion(keys[teammate], false) if teammate >= 0 else Vector2.ZERO
		pass_to(target, run)
	else:
		_challenge(keys)


## The lesson holds the other players still and uses the same possession, pass and goal rules.
func step_practice(mask: int) -> void:
	if mask & K.SWITCH:
		switch_player(0)
	if owner < 0:
		_roll()
	elif owner == controlled[0]:
		_commands[0] = mask
		positions[owner] = R.in_play(positions[owner] + R.motion(mask, true) / 60.0)
		_possess(_commands)


func step(keys: Array[int]) -> void:
	if ticks_left <= 0:
		return
	if countdown > 0:
		countdown -= 1
		return
	last_goal = -1
	ticks_left -= 1
	for i in recovery.size():
		recovery[i] = maxi(recovery[i] - 1, 0)
	if humans < R.SEATS:
		for seat in humans:
			_commands[seat] = keys[seat]
		for seat in range(humans, R.SEATS):
			var level := &"normal" if seat == 1 else difficulty
			if ticks_left % int(FivesAI.THINK[level]) == 0:
				_commands[seat] = FivesAI.command(self, seat, level)
			else:
				_commands[seat] &= ~R.PRESSES
		keys = _commands
	_move(keys)
	if owner >= 0:
		_possess(keys)
	else:
		_roll()


func winner() -> int:
	return -1 if score[0] == score[1] else 0 if score[0] > score[1] else 1
