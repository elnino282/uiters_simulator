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
	_whole_class_votes()
	_nobody_votes()
	_friend_does_not_answer()


## A session of `peers` (2 is 1's friend) with 1 on the hot seat at question 1, which started at 1800 ms and ends at 11800.
func _started(peers: Array, rng_seed: int) -> ClassSession:
	inbox.clear()
	var s := ClassSession.new(ClassParams.new(), QuestionBank.load_bank([&"practice"]), _receive, func() -> Array: return peers, rng_seed)
	s.friends = func(_a: int, b: int) -> bool: return b == 2
	for peer: int in peers:
		s.sit(peer, str(peer), peer, 0)
	s.act(1, s.run_id, 0, A.JOIN, 0, 0)
	s.tick(s.deadline)
	return s


func _sum(values: Array) -> int:
	var total := 0
	for value: int in values:
		total += value
	return total


func _whole_class_votes() -> void:
	var s := _started([1, 2, 3], 21)
	var right := s.current_question().answer
	s.act(1, s.run_id, 1, A.POLL, 0, 2000)
	s.act(2, s.run_id, 1, A.VOTE, right, 2100)
	check_eq(inbox[1].phase, "help", "The poll waits while someone has not voted")
	s.act(3, s.run_id, 1, A.VOTE, (right + 1) % 4, 2200)
	check(inbox[1].phase == "question" and inbox[1].ms == 9800, "It ends once everyone voted, with the question's time given back")
	check(inbox[1].advice.begins_with("2 SV") and _sum(inbox[1].distribution) == 100, "Two votes, shares of 100%")
	s.act(1, s.run_id, 1, A.HALF, 0, 2300)
	var hidden: Array = inbox[1].hidden
	var shares: Array = inbox[1].distribution
	check(shares.size() == 4 and _sum(shares) == 100 and shares[hidden[0]] == 0 and shares[hidden[1]] == 0 and shares[right] >= 50,
			"50:50 after the poll keeps the shares, over the two answers left %s" % [shares])
	check(inbox[1].advice.begins_with("2 SV") and not inbox[1].advice.contains("ABCD"[hidden[0]] + " "), "and the advice names only those")
	s = _started([1, 2], 22)
	right = s.current_question().answer
	s.act(1, s.run_id, 1, A.FRIEND, 2, 2000)
	s.act(2, s.run_id, 1, A.HINT, right, 2100)
	s.act(1, s.run_id, 1, A.HALF, 0, 2200)
	check_eq(inbox[1].advice, "2 chọn %s" % "ABCD"[right], "50:50 keeps a friend's answer that is still there")


func _nobody_votes() -> void:
	var s := _started([1], 23)
	s.act(1, s.run_id, 1, A.POLL, 0, 11500)
	check_eq(inbox[1].phase, "help", "A poll in the last moments")
	s.tick(s.deadline)
	check(inbox[1].advice.begins_with("11 NPC") and _sum(inbox[1].distribution) == 100, "An empty class: the NPCs vote, shares of 100%")
	check(inbox[1].phase == "question" and inbox[1].ms == ClassParams.new().after_help_ms, "A lifeline leaves at least 5 s to answer")


func _friend_does_not_answer() -> void:
	var s := _started([1, 2], 24)
	s.act(1, s.run_id, 1, A.FRIEND, 2, 2000)
	s.act(2, s.run_id, 1, A.HINT, -1, 2100)
	check(inbox[1].phase == "question" and inbox[1].advice.begins_with("Bạn chưa trả lời · NPC chọn"), "A friend who declines: the NPC answers, and says why")
	s = _started([1, 2], 25)
	s.act(1, s.run_id, 1, A.FRIEND, 2, 2000)
	s.stand(2, 2100)
	check(inbox[1].phase == "question" and inbox[1].advice.begins_with("Bạn chưa trả lời · NPC chọn"), "A friend who gets up: the same")


func _receive(peer: int, kind: StringName, data: Dictionary) -> void:
	if kind == &"state":
		inbox[peer] = data
