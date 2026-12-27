extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_race_session_test.gd
const A := ClassRules.Action
var bank := QuestionBank.load_bank(QuestionBank.SUBJECTS)
var states := {}
var game: ClassSession


func run_tests() -> void:
	_local_only()
	_eligibility()
	_cap()
	_no_aids()
	_tags()
	_relay()
	_all_wrong()
	_parallel()
	_held()
	_maintenance()
	_drop()
	_quit()
	_demo()
	_no_rewards()
	_paused_offer()


func _receive(peer: int, kind: StringName, data: Dictionary) -> void:
	if kind == &"state":
		states[peer] = data


func _room(count: int, online: bool = true) -> void:
	states.clear()
	game = ClassSession.new(ClassParams.new(), bank, _receive, func() -> Array: return range(1, 8), 75)
	if online:
		game.race = ClassRace.new(ClassParams.new(), game.run_id)
	for peer in range(1, 7):
		game.sit(peer, "SV %d" % peer, peer + 5, 0)
	for peer in range(1, count + 1):
		_send(peer, A.RACE_JOIN)


func _send(peer: int, action: int, value: int = -1, now: int = 0) -> void:
	game.act(peer, game.race.run, game.race.number, action, value, now)


func _start(count: int = 3) -> void:
	_room(count)
	_send(1, A.RACE_START)
	game.tick(game.race.deadline)


func _local_only() -> void:
	_room(0, false)
	check(not states[1].has("race_run"), "Practice offers only the hot seat")
	game.act(1, -game.run_id, 0, A.RACE_JOIN, -1, 0)
	check(game.race == null, "An action cannot enable a local race")


func _eligibility() -> void:
	_room(1)
	check_eq(states[2].race_count, 1, "Available group advertised")
	check(not states[7].has("race_run"), "Standing player has no invitation")
	_send(7, A.RACE_JOIN)
	check_eq(game.race.players, [6], "Standing player cannot join")


func _cap() -> void:
	_room(5)
	check_eq(states[5].race_count, 4, "Fifth sees a full group")
	_send(1, A.RACE_START)
	_send(1, A.RACE_LEAVE)
	_send(5, A.RACE_JOIN)
	check(not states[5].has("race") and states[5].race_count == -1, "Withdrawals do not reopen an active game")


func _no_aids() -> void:
	_start()
	for action in [A.HALF, A.POLL, A.FRIEND, A.HINT, A.VOTE, A.STOP, A.LOCK]:
		_send(1, action, 0, game.race.deadline - 20)
	game.act(1, game.run_id, 0, A.JOIN, -1, game.race.deadline - 10)
	check_eq(game.host, 0, "Cannot also take the hot seat")
	check(game.race.can_answer(6) and states[1].race.choices.size() == 4, "All four choices remain")
	check(not states[1].race.has("advice") and not states[1].race.has("friends"), "No help options")


func _tags() -> void:
	_start()
	var at := game.race.deadline - 1
	var pick := game.race.current_question().answer
	game.act(1, game.race.run - 1, 1, A.RACE_ANSWER, pick, at)
	game.act(1, game.race.run, 0, A.RACE_ANSWER, pick, at)
	_send(6, A.RACE_ANSWER, pick, at)
	check(game.race.can_answer(6) and game.race.scorer < 0, "No stale or foreign score")
	check(not states[6].has("race"), "No content for a nonparticipant")


func _relay() -> void:
	_start()
	var now := game.race.deadline - 5
	var right := game.race.current_question().answer
	check_eq(states[1].race.choices, states[3].race.choices, "Same shuffle for the entire group")
	_send(1, A.RACE_ANSWER, (right + 1) % 4, now)
	game.send_state_to(2)
	check_eq(states[2].race.choice, -1, "Cannot read a rival’s guess on refresh")
	_send(3, A.RACE_ANSWER, right, now + 1)
	check_eq(states[1].race.scorer, "SV 3", "Group sees scorer")
	check_eq(states[2].race.answer, right, "Group sees answer")


func _all_wrong() -> void:
	_start(4)
	var now := game.race.deadline - 8000
	var right := game.race.current_question().answer
	for peer in range(1, 4):
		_send(peer, A.RACE_ANSWER, (right + 1) % 4, now)
	check(states[4].race.can_answer and not states[4].race.has("answer"), "No early solution")
	_send(4, A.RACE_ANSWER, (right + 2) % 4, now)
	for peer in range(1, 5):
		var view: Dictionary = states[peer].race
		check(view.phase == "reveal" and view.answer == right and view.scorer == "",
				"Peer %d sees the solution on the last miss without a clock tick" % peer)


func _parallel() -> void:
	_start()
	game.friends = func(_a: int, _b: int) -> bool: return true
	game.act(4, game.run_id, 0, A.JOIN, -1, 1800)
	game.act(5, game.run_id, 0, A.JOIN, -1, 1800)
	_send(4, A.RACE_JOIN, -1, 1800)
	game.tick(game.deadline)
	check_eq(states[4].friends, [[5, "SV 5"], [6, "SV 6"]], "Only classmates outside the match can help")
	game.act(4, game.run_id, 1, A.POLL, -1, 3601)
	check(not states[1].poll and states[5].poll, "Poll cannot interrupt the contest")
	check_eq(states[1].race.number, 1, "Questions advance independently")


func _held() -> void:
	_start()
	_send(1, A.RACE_ANSWER, game.race.current_question().answer, 1900)
	game.tick(game.race.deadline)
	var at := game.race.deadline - 500
	var answer := game.race.current_question().answer
	_send(1, A.RACE_ANSWER, (answer + 1) % 4, at)
	check(game.hold(1), "Drop during a race")
	_send(1, A.RACE_LEAVE, -1, at + 10)
	check(game.take_back(1, 7, at + 100), "Restore by seat")
	check_eq(states[7].race.ms, 400, "Clock runs during drop")
	check_eq(states[7].race.rows[0].score, 1, "Score kept")
	check(not states[7].race.can_answer, "Cannot retry after reconnect")


func _maintenance() -> void:
	_room(2)
	game.paused = true
	_send(1, A.RACE_START)
	check_eq(game.race.phase, ClassRace.Phase.WAITING, "No new games during maintenance")
	game.paused = false
	_send(1, A.RACE_START)
	game.paused = true
	game.tick(game.race.deadline)
	_send(2, A.RACE_ANSWER, game.race.current_question().answer, 1901)
	check_eq(game.race.scorer, 7, "Already playing groups can finish")


func _drop() -> void:
	_start()
	game.stand(1, 2000)
	check_eq(game.seat_of(1), -1, "Seat freed")
	game.sit(7, "Replacement", 6, 2001)
	check(not states[7].has("race"), "Replacement cannot inherit the match")
	check_eq(states[2].race.rows.size(), 2, "Two left to play")


func _quit() -> void:
	_start(2)
	_send(1, A.RACE_ANSWER, game.race.current_question().answer, 2000)
	game.act(1, game.race.run, 1, A.RACE_LEAVE, -1, game.race.deadline + 1)
	check_eq(states[2].race.winner, "SV 2", "Last contestant wins")
	check_eq(game.seat_of(1), 6, "Still in the classroom")
	check(not states[1].has("race"), "Returns to the normal screen")


func _demo() -> void:
	_room(3)
	game.fixed_lesson = bank.demo_lesson()
	_send(1, A.RACE_START)
	game.set_bank(QuestionBank.load_bank([&"practice"]))
	game.tick(game.race.deadline)
	for question in game.fixed_lesson:
		check_eq(game.race.current_question().id, question.id, "The prepared deck stays intact")
		game.tick(game.race.deadline)
		game.tick(game.race.deadline)
	check_eq(game.fixed_lesson.size(), 15, "No reserves appended to the shared demo")
	check_eq(game.race.number, 16, "Playoff follows the demo")


func _no_rewards() -> void:
	var saved := []
	_start(2)
	game.on_result = func(peer: int, _result: Dictionary) -> Dictionary:
		saved.append(peer)
		return {}
	for i in 15:
		_send(1, A.RACE_ANSWER, game.race.current_question().answer, game.race.deadline - 1)
		game.tick(game.race.deadline)
	check_eq(states[2].race.winner, "SV 1", "Result broadcast")
	check(saved.is_empty(), "No personal best or reward")
	game.tick(game.race.deadline)
	check_eq(states[2].race_count, 0, "Classroom available again")


func _paused_offer() -> void:
	_room(1)
	game.paused = true
	game.send_state_to(2)
	check(not states[2].has("race_run"), "No new invitation while draining")
	_send(2, A.RACE_JOIN)
	check_eq(game.race.players.size(), 1, "Stale invitation refused")
