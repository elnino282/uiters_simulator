extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_fives_test.gd
const R = preload("res://scripts/minigames/head_football/core/fives_rules.gd")


func run_tests() -> void:
	_practice()
	_local_session()
	_cpu_opponents()
	_solo_receive()
	_full_match()
	_one_touch()
	_prediction()
	_disconnect()
	_commands()
	_snapshots()
	_finish()
	_defending()
	_combination()
	_goals()
	_shape()
	_delivery()
	_seats()
	_directions()
	_pitch()
	_squads()


func _squads() -> void:
	check_eq(R.NAMES.size(), 10, "Ten footballers")
	for i in R.NAMES.size():
		check_eq(R.NAMES.find(R.NAMES[i]), i, "Unique name")
	for side in 2:
		var roles: Array[String] = []
		for i in 5:
			var player := 5 * side + i
			check_eq(R.team(player), side, "Five per side")
			check_eq(R.keeper(player), i == 0, "Only the first wears gloves")
			roles.append(R.role(player))
		check_eq(roles.count("Hậu vệ"), 2, "Two defenders")
		check_eq(roles.count("Tiền đạo"), 2, "Two forwards")


func _pitch() -> void:
	for i in 5:
		var left := R.home(i)
		check_eq(R.home(i + 5), R.oriented(left, 1), "Opposite sides line up")
		check_eq(R.in_play(left), left, "Starting spot in bounds")
	check_eq(R.in_play(Vector2(-10, 500)), Vector2(6, 238), "Keep feet on the pitch")


func _directions() -> void:
	check_eq(R.direction(R.Key.LEFT | R.Key.RIGHT), Vector2.ZERO, "Opposites cancel")
	check(is_equal_approx(R.direction(R.Key.UP | R.Key.RIGHT).length(), 1.0), "Diagonal has unit speed")
	check_eq(R.direction(R.PRESSES), Vector2.ZERO, "Actions do not steer")


func _seats() -> void:
	var game := FivesMatch.new()
	check_eq(game.owner, 3, "Red starts")
	game.switch_player(0)
	check_eq(game.controlled[0], 3, "Carrier keeps control")
	game.switch_player(1)
	check(game.controlled[1] in [1, 2], "Partner can take a defender")
	game.receive(4, 0)
	check_eq(game.controlled[0], 4, "Passer follows an unoccupied receiver")
	game.receive(4, 1)
	check_eq(game.controlled[0], 4, "Cannot take partner's receiver")
	game.receive(5)
	check(5 not in game.controlled, "Keeper stays automatic")
	game.kickoff(1)
	check_eq(game.controlled, [3, 4, 8, 9], "Kickoff restores the shape")
	check_eq(game.owner, 8, "White restart")


func _delivery() -> void:
	var game := FivesMatch.new()
	check_eq(R.receiver(game.positions, 3, 4, Vector2.ZERO), 4, "No aim finds teammate")
	check_eq(R.receiver(game.positions, 3, 4, Vector2(-1, -0.4)), 1, "Can pass back to a defender")
	game.pass_to(4, Vector2.RIGHT * 110)
	check(game.velocity.x < 0 and game.velocity.y > 0, "Pass travels down and left")
	check(game.velocity.x > -225, "Lead the moving teammate")
	for side in 2:
		game.kickoff(side)
		game.shoot(Vector2.UP)
		check(game.velocity.y < 0 and (game.velocity.x > 0) == (side == 0), "Aim at far top corner")
		check_eq(game.owner, -1, "Shot is loose")


func _shape() -> void:
	var game := FivesMatch.new()
	var post := FivesAI.keeper_target(0, Vector2(60, 0))
	check_eq(FivesAI.keeper_target(1, Vector2(492, 0)), R.oriented(post, 1), "Same keeper reach")
	check(post.y > R.MID.y - R.MOUTH, "Inside the posts")
	check(FivesAI.support(3, R.MID, true).x > R.MID.x, "Forward pushes up")
	check(FivesAI.support(2, R.MID, false).x < R.home(2).x, "Defender drops")
	check_eq(FivesAI.presser(0, game.positions, game.controlled, R.home(1)), 1, "Nearest bot presses")
	game.positions[8] = game.positions[4]
	check_eq(FivesAI.outlet(0, game.positions, game.controlled), 3, "Avoid marked player")


func _goals() -> void:
	var game := FivesMatch.new()
	var keys: Array[int] = [R.Key.SHOOT, 0, 0, 0]
	game.step(keys)
	check_eq(game.ticks_left, FivesMatch.DURATION, "Intro costs no time")
	check_eq(game.owner, 3, "No early shots")
	game.countdown = 0
	game.owner = -1
	game.ball = Vector2(1, 60)
	game.velocity = Vector2(-410, 0)
	game.step(keys)
	check(game.velocity.x > 0 and game.winner() == -1, "Wide shot rebounds")
	game.ticks_left = 1
	game.ball = Vector2(1, R.MID.y)
	game.velocity = Vector2(-410, 0)
	game.last_kicker = 1
	game.step(keys)
	check_eq(game.score, [0, 1], "Own goal counts on the last tick")
	check_eq(game.winner(), 1, "White wins")
	check_eq(game.owner, 3, "Red would restart")
	game.step(keys)
	check_eq(game.ticks_left, 0, "Final state is stable")


func _combination() -> void:
	var game := FivesMatch.new()
	var keys: Array[int] = [R.Key.PASS, 0, 0, 0]
	game.countdown = 0
	game.step(keys)
	keys[0] = 0
	for tick in 30:
		game.step(keys)
		if game.owner >= 0:
			break
	check_eq(game.owner, 4, "Partner receives the ball")
	keys[1] = R.Key.PASS | R.Key.LEFT
	game.step(keys)
	keys[1] = 0
	for tick in 50:
		game.step(keys)
		if game.owner >= 0:
			break
	check_eq(game.owner, 2, "Aimed pass to the defender")
	check_eq(game.controlled[1], 2, "The passer takes over the defender")
	check_eq(game.controlled[0], 3, "Other human is unaffected")


func _defending() -> void:
	var game := FivesMatch.new()
	var keys: Array[int] = [0, 0, R.Key.PASS, 0]
	game.countdown = 0
	game.positions[8] = game.ball + Vector2(12, 0)
	game.step(keys)
	check_eq(game.owner, 3, "Protected touch")
	game.hold_ticks = 14
	keys[2] = R.Key.LEFT
	game.step(keys)
	check_eq(game.owner, 3, "Running alone does not tackle")
	keys[2] = R.Key.PASS
	game.step(keys)
	check_eq(game.owner, 8, "Tackle wins possession")
	check(game.recovery[3] > 0, "No immediate steal back")
	game.kickoff(0)
	game.countdown = 0
	keys[2] = 0
	game.positions[3] = Vector2(487, 122)
	game.shoot(Vector2.ZERO)
	for tick in 14:
		game.step(keys)
	check_eq(game.owner, 5, "Goalkeeper saves centrally")
	for tick in 35:
		game.step(keys)
	check(game.owner != 5 and game.last_kicker == 5, "Keeper releases on time")


func _finish() -> void:
	var keys: Array[int] = [0, 0, 0, 0]
	for side in 2:
		var game := FivesMatch.new()
		game.kickoff(side)
		game.countdown = 0
		game.positions[game.owner] = R.oriented(Vector2(486, 94), side)
		game.shoot(Vector2.UP)
		for tick in 16:
			game.step(keys)
		check_eq(game.winner(), side, "Corner finish scores")
		check_eq(game.owner, 8 if side == 0 else 3, "Conceding side kicks off")


func _snapshots() -> void:
	var game := FivesMatch.new()
	game.switch_player(1)
	game.positions[3] += Vector2(1.12, 0.9)
	game.score[1] = 2
	game.shoot(Vector2.DOWN)
	var bytes := FivesSnapshot.pack(game, 42)
	var view := FivesMatch.new()
	check_eq(FivesSnapshot.unpack(bytes, view), 42, "Reconnect timer")
	check_eq(view.controlled, game.controlled, "Selections")
	check_eq(view.score, game.score, "Both scores")
	check_eq(view.owner, -1, "Loose ball")
	check(view.positions[3].distance_to(game.positions[3]) < 0.18, "Quarter pixel accuracy")
	check_eq(FivesSnapshot.unpack(bytes.slice(1), view), -1, "Malformed packet")
	bytes.encode_s32(10 * 4, 3)
	check_eq(FivesSnapshot.unpack(bytes, view), -1, "Reject duplicates")


func _commands() -> void:
	var sent: Array = []
	var server := FivesServerMatch.new(func(peer: int, kind: StringName, payload: Array) -> void:
		sent.append([peer, kind, payload]), [10, 20, 30, 40], ["An", "Bảo", "Chi", "Duy"])
	server.start(7)
	check_eq(sent.size(), 4, "Four starts")
	server.game.countdown = 0
	server.input(90, 1, 0, PackedInt32Array([7, R.Key.SHOOT]))
	server.input(10, 1, 0, PackedInt32Array([6, R.Key.SHOOT]))
	server.input(10, 1, 1, PackedInt32Array([7, R.Key.SHOOT]))
	server.input(10, 2, 0, PackedInt32Array([7, 256]))
	server.tick()
	check_eq(server.game.owner, 3, "Wrong peer, round, tick or mask rejected")
	server.input(10, 3, 1, PackedInt32Array([7, R.Key.PASS]))
	server.input(10, 4, 1, PackedInt32Array([7, 0]))
	server.input(10, 3, 1, PackedInt32Array([7, R.Key.SHOOT]))
	server.tick()
	check_eq(server.game.receiver, 4, "Movement burst preserves pass and ignores stale shot")
	server.tick()
	check_eq(sent.size(), 8, "Snapshots after three ticks")
	check_eq(sent[4][2][0], 4, "Ack goes to its own seat")
	check_eq(sent[5][2][0], 0, "No other input acknowledged")


func _disconnect() -> void:
	var server := FivesServerMatch.new(func(_peer: int, _kind: StringName, _data: Array) -> void:
		pass, [10, 20, 30, 40], ["An", "Bảo", "Chi", "Duy"])
	server.start(2)
	server.game.countdown = 0
	server.peers[1] = 0
	for tick in 60:
		server.tick()
	check_eq(server.game.ticks_left, FivesMatch.DURATION, "Frozen during drop")
	check_eq(server.away, 1740, "One second of grace used")
	server.peers[1] = 50
	server.resume(1)
	check_eq(server.game.countdown, 120, "Countdown before resuming")
	server.peers[1] = 0
	for tick in 1739:
		server.tick()
	check_eq(server.away, 1, "Reconnect does not replenish grace")
	check(server.tick(), "Expired match stops")


func _prediction() -> void:
	var match_state := FivesMatch.new()
	match_state.countdown = 0
	var client := FivesClient.new({"round_id": 8, "seat": 0, "tick": 10}, FivesSnapshot.pack(match_state))
	var inputs: Array = []
	client.send_input = func(seq: int, at: int, mask: PackedInt32Array) -> void:
		inputs.append([seq, at, mask])
	var start := match_state.positions[3]
	client.advance(R.Key.RIGHT)
	check(client.feet[3].x > start.x, "Move before the next snapshot")
	check_eq(client.ball, client.feet[3] + Vector2(8, 0), "Dribble tracks local prediction")
	check_eq(inputs[0], [1, 10, PackedInt32Array([8, R.Key.RIGHT])], "Round and sequence sent")
	for i in 60:
		client.advance(R.Key.RIGHT)
	check(client.feet[3].x - start.x < 24, "Prediction is bounded")
	client.snapshot(61, 18, FivesSnapshot.pack(match_state, 30))
	client.snapshot(61, 12, FivesSnapshot.pack(match_state))
	check_eq(client.away, 30, "Stale update cannot cancel reconnect")
	for i in 24:
		client.advance(0)
	check(client.feet[3].distance_to(start) < 0.01, "Reconciles after stopping")


func _one_touch() -> void:
	var game := FivesMatch.new()
	game.positions[4] = game.positions[3] + Vector2(0, 16)
	game.pass_to(4, Vector2.ZERO)
	game._roll()
	game._roll()
	check_eq(game.owner, 4, "Short pass was collected")
	check_eq(game.release_ticks, 0, "No lingering kick after an early receipt")


func _full_match() -> void:
	var game := FivesMatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	var keys: Array[int] = [0, 0, 0, 0]
	var live := 0
	var valid := true
	for tick in 14000:
		if game.ticks_left == 0:
			break
		if tick % 15 == 0:
			for seat in R.SEATS:
				keys[seat] = rng.randi_range(0, R.MASK)
		if game.countdown == 0:
			live += 1
		game.step(keys)
		for seat in R.SEATS:
			var player := game.controlled[seat]
			valid = valid and R.team(player) == (seat >> 1) and not R.keeper(player)
			valid = valid and game.controlled[seat ^ 1] != player
			keys[seat] &= ~R.PRESSES
		valid = valid and game.ball.is_finite() and game.ball == game.ball.clamp(Vector2.ZERO, R.SIZE)
		for point in game.positions:
			valid = valid and point.is_finite() and point == R.in_play(point)
	check(valid, "All positions and assignments remain valid")
	check_eq(live, 5400, "Exactly ninety seconds of live play")
	check_eq(game.ticks_left, 0, "Mixed game ends")


func _solo_receive() -> void:
	var game := FivesMatch.new(1, &"normal")
	game.countdown = 0
	var keys: Array[int] = [R.Key.PASS]
	game.step(keys)
	keys[0] = 0
	for tick in 30:
		game.step(keys)
		if game.owner >= 0:
			break
	check_eq(game.owner, 4, "The solo helper meets a kickoff pass")
	check_eq(game.controlled, [4, 3, 8, 9], "Take over the supporting forward")
	game.receive(2)
	check_eq(game.controlled, [2, 3, 8, 9], "Take over an intercepting defender")
	game.receive(0)
	check_eq(game.controlled[0], 2, "Keeper stays autonomous")
	var pair := FivesMatch.new(2, &"hard")
	pair.receive(4)
	check_eq(pair.controlled[0], 3, "Keep both human assignments in co-op")


func _cpu_opponents() -> void:
	for humans in [1, 2]:
		var previous := 10000
		for level: StringName in R.COOP.values():
			var game := FivesMatch.new(humans, level)
			var idle: Array[int] = [0, 0, R.Key.SWITCH, R.Key.SHOOT]
			var first := -1
			for tick in 3000:
				game.step(idle)
				if first < 0 and game.owner >= R.PER_TEAM:
					first = tick
				if game.score[1] > 0:
					break
			check(first > 0 and first < previous, "Higher levels win an idle kickoff sooner")
			check(game.score[1] > 0, "CPU can finish against %d idle humans on %s" % [humans, level])
			check_eq(idle, [0, 0, R.Key.SWITCH, R.Key.SHOOT], "No writes into the caller's input buffer")
			previous = first
	var team := FivesMatch.new(2, &"normal")
	team.receive(8)
	team.positions[8] = Vector2(360, 66)
	team.positions[9] = Vector2(260, 66)
	team.hold_ticks = 20
	check_eq(FivesAI.command(team, 2, &"normal"), R.Key.PASS, "Combine when a forward is open")
	team.positions[3] = Vector2(310, 66)
	check(not (FivesAI.command(team, 2, &"normal") & R.Key.PASS), "Avoid an intercepted pass")


func _local_session() -> void:
	var client := FivesClient.new({"mode": R.SOLO, "difficulty": &"hard"})
	client.game.countdown = 0
	client.advance(R.Key.RIGHT)
	check_eq(client.game.humans, 1, "One local input")
	check(client.feet[3].x > R.MID.x - 8, "Immediate movement")
	check_eq(client.ball, client.game.ball, "No snapshot lag")
	client.game.kickoff(1)
	client.advance(0)
	check_eq(client.feet, client.game.positions, "Track restart positions")
	check_eq(client.quiet, 0, "No network timeout")
	check_eq(client.sequence, 0, "No network commands")


func _practice() -> void:
	var solo := FivesClient.new({"mode": R.SOLO, "difficulty": &"easy"})
	solo.start_practice()
	var lesson := solo.practice
	var game := solo.game
	for i in 180:
		solo.advance(R.Key.SHOOT)
	check_eq(lesson.stage, FivesPractice.Stage.DRIBBLE, "Shooting cannot skip dribbling")
	check_eq(game.ticks_left, FivesMatch.DURATION, "Practice is untimed")
	for i in 90:
		solo.advance(R.Key.RIGHT | R.Key.SPRINT)
	check_eq(lesson.stage, FivesPractice.Stage.PASS, "Steady movement with the ball")
	solo.advance(R.Key.PASS)
	check(game.owner == -1 and lesson.stage == FivesPractice.Stage.PASS, "Wait for a completed pass")
	for i in 90:
		solo.advance(0)
	check_eq(lesson.stage, FivesPractice.Stage.SWITCH, "Pass reached the supporting player")
	var previous := game.controlled[0]
	solo.advance(R.Key.SWITCH)
	check(game.controlled[0] != previous, "Switched to a different defender")
	for i in 60:
		solo.advance(0)
	check_eq(lesson.stage, FivesPractice.Stage.SHOOT, "Final shot")
	solo.advance(R.Key.SHOOT)
	check(not lesson.complete and game.owner == -1, "A shot still needs to cross the line")
	for i in 90:
		solo.advance(0)
	check(lesson.complete and game.score[0] == 1, "Scoring completes the practice")
