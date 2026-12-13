extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_help_test.gd
const A := ClassRules.Action
var inbox := {}


func run_tests() -> void:
	var s := ClassSession.new(ClassParams.new(), QuestionBank.load_bank([&"practice"]), _receive, func() -> Array: return [1,2,3], 8)
	s.friends = func(_a: int, b: int) -> bool: return b == 2
	for peer in [1,2,3]:
		s.sit(peer, str(peer), peer, 0)
	s.act(1, s.run_id, 0, A.JOIN, 0, 0)
	s.tick(s.deadline)
	var right := s.current_question().answer
	s.act(1, s.run_id, 1, A.HALF, 0, 2000)
	var hidden: Array = inbox[1].hidden
	check(hidden.size() == 2 and not hidden.has(right), "Half")
	s.act(1, s.run_id, 1, A.HALF, 0, 2001)
	s.act(1, s.run_id, 1, A.LOCK, hidden[0], 2002)
	check(inbox[1].hidden == hidden and inbox[1].phase == "question", "Cannot reuse or lock eliminated choice")
	s.act(1, s.run_id, 1, A.POLL, 0, 2100)
	s.act(2, s.run_id, 1, A.VOTE, right, 2200)
	s.act(2, s.run_id, 1, A.VOTE, right, 2201)
	s.tick(s.deadline)
	check(inbox[1].advice.begins_with("1 SV") and inbox[1].advice.contains("100%"), "One vote")
	s.act(1, s.run_id, 1, A.FRIEND, 3, 10200)
	check_eq(inbox[1].phase, "question", "Not friends")
	s.act(1, s.run_id, 1, A.FRIEND, 2, 10300)
	check(inbox[2].hint and not inbox[3].hint, "Private invitation")
	s.act(3, s.run_id, 1, A.HINT, right, 10301)
	check_eq(inbox[1].phase, "help", "Reject unsolicited hint")
	s.act(2, s.run_id, 1, A.HINT, right, 10400)
	check(inbox[1].advice.begins_with("2 chọn") and not inbox[3].has("advice"), "Private reply")
	check_eq(inbox[1].used.size(), 3, "All used")
	s.stand(1, 10500)
	s.act(3, s.run_id, 0, A.JOIN, 0, 10600)
	s.tick(s.deadline)
	s.friends = func(_a: int, _b: int) -> bool: return false
	s.act(3, s.run_id, 1, A.FRIEND, 0, 12500)
	check(not inbox[2].poll and not inbox[2].hint, "NPC fallback never solicits bystanders")
	s.act(2, s.run_id, 1, A.VOTE, 0, 12600)
	s.tick(s.deadline)
	check(inbox[3].advice.begins_with("NPC"), "Only the NPC replies")


func _receive(peer: int, kind: StringName, data: Dictionary) -> void:
	if kind == &"state":
		inbox[peer] = data
