extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_session_test.gd
const A := ClassRules.Action
var snapshots := {}
var saved: Array[Dictionary] = []


func run_tests() -> void:
	var bank := QuestionBank.load_bank([&"practice"])
	check_eq(ServerClassroom.PARAMS.times_ms, ClassParams.new().times_ms, "Online and practice share question timers")
	for fail_at in [1, 5, 6, 10, 11, 15, 16]:
		var s := ClassSession.new(ClassParams.new(), bank, _receive, func() -> Array: return [1, 2], fail_at)
		s.on_result = _save
		s.sit(1, "Lan", 1, 0)
		check_eq(s.sit(2, "Nam", 1, 0), ClassSession.Refusal.TAKEN, "Occupied")
		s.sit(2, "Nam", 2, 0)
		s.act(1, s.run_id, 0, A.JOIN, -1, 0)
		s.act(2, s.run_id, 0, A.JOIN, -1, 0)
		s.tick(s.deadline)
		for i in range(1, mini(fail_at, 15) + 1):
			check_eq(s.number, i, "Next question")
			if fail_at == 16:
				var expected_ms := 10000 if i <= 5 else (20000 if i <= 10 else 30000)
				check_eq(snapshots[1].ms, expected_ms, "Time to lock question %d" % i)
				check_eq(snapshots[2].total_ms, expected_ms, "Spectator countdown for question %d" % i)
			check(not snapshots[2].has("answer") and not snapshots[1].has("why"), "No leak")
			var answer := s.current_question().answer
			s.act(2, s.run_id, i, A.LOCK, answer, s.deadline - 2)
			s.act(1, s.run_id - 1, i, A.LOCK, answer, s.deadline - 2)
			check_eq(s.phase, ClassSession.Phase.QUESTION, "Reject non-host and stale action")
			s.act(1, s.run_id, i, A.LOCK, (answer + int(i == fail_at)) % 4, s.deadline - 1)
			s.act(1, s.run_id, i, A.LOCK, answer, s.deadline - 1)
			check_eq(s.phase, ClassSession.Phase.LOCKED, "Locked")
			s.tick(s.deadline)
			check_eq(snapshots[2].answer, answer, "Reveal")
			s.tick(s.deadline)
		check_eq(s.phase, ClassSession.Phase.RESULT, "Ended")
		var history: Array = snapshots[1].result.history
		check_eq(history.size(), mini(fail_at, 15), "One review page for each question answered")
		check_eq(str(history.back()).contains("· Sai\nĐáp án: "), fail_at <= 15, "The review tells a wrong pick from the answer")
		check(fail_at == 1 or str(history[0]).contains("\nEm chọn: ") and str(history[0]).contains(" · Đúng\n"), "and a right pick")
		check_eq(saved.back().step, {1:0,5:0,6:5,10:5,11:10,15:10,16:15}[fail_at], "Safety floor")
		s.tick(s.deadline)
		s.act(1, s.run_id, 0, A.JOIN, -1, s.deadline - 1)
		check_eq(s.host, 0, "Queue cannot be skipped")
		s.act(2, s.run_id, 0, A.JOIN, -1, s.deadline - 1)
		check_eq(s.host, 2, "Next contestant")
	check_eq(saved.size(), 7, "Exactly once")
	_test_again(bank)


## Chơi lại from the result (PX-20): at once when nobody waits, else a place in the queue.
func _test_again(bank: QuestionBank) -> void:
	for waiting: bool in [false, true]:
		var s := ClassSession.new(ClassParams.new(), bank, _receive, func() -> Array: return [1, 2], 3)
		s.sit(1, "Lan", 1, 0)
		s.sit(2, "Nam", 2, 0)
		s.act(1, s.run_id, 0, A.JOIN, -1, 0)
		if waiting:
			s.act(2, s.run_id, 0, A.JOIN, -1, 0)
		s.tick(s.deadline)
		s.act(1, s.run_id, 1, A.LOCK, (s.current_question().answer + 1) % 4, s.deadline - 1)
		s.tick(s.deadline)
		s.tick(s.deadline)
		check_eq(s.phase, ClassSession.Phase.RESULT, "The run ended")
		var run := s.run_id
		s.act(1, run, s.number, A.JOIN, -1, s.deadline - 1)
		if waiting:
			check(s.phase == ClassSession.Phase.RESULT and s.host == 1 and s._queue == ([2, 1] as Array[int]), "Someone waits: Lan goes behind them (%s)" % [s._queue])
		else:
			check(s.phase == ClassSession.Phase.INTRO and s.host == 1 and s.run_id == run + 1 and s.number == 0, "Nobody waits: Lan's next run starts at once")


func _receive(peer: int, kind: StringName, data: Dictionary) -> void:
	if kind == &"state":
		snapshots[peer] = data


func _save(_peer: int, row: Dictionary) -> Dictionary:
	saved.append(row)
	return {"saved":true}
