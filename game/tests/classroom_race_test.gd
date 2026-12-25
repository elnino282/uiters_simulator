extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_race_test.gd

var bank := QuestionBank.load_bank([&"practice"])
var rng := RandomNumberGenerator.new()


func run_tests() -> void:
	rng.seed = 71
	_reserve()
	_published()
	_capacity()
	_duplicate()
	_minimum()
	_captain()
	_incomplete()
	_first()
	_wrong()
	_invalid()
	_all_miss()
	_deadline()
	_clean_win()
	_two_leaders()
	_late_win()
	_draw()
	_four_way()
	_privacy()
	_departure()
	_withdraw()
	_withdraw_wait()
	_withdraw_final()
	_replay()


func _reserve() -> void:
	for i in 20:
		var deck := bank.draw(rng, {})
		var extra := bank.playoffs(rng, deck.back())
		check_eq(extra.size(), 3, "Three spare questions")
		for q in extra:
			check_eq(q.difficulty, 15, "The playoff uses final difficulty")
			check(not deck.any(func(old: ClassQuestion) -> bool: return old.id == q.id), "No repeat on the smallest bank")
			deck.append(q)


func _published() -> void:
	var live := QuestionBank.load_bank(QuestionBank.SUBJECTS)
	var last: ClassQuestion = live.demo_lesson().back()
	var extra := live.playoffs(rng, last)[0]
	var original := live.questions(extra.subject).filter(func(q: ClassQuestion) -> bool: return q.id == extra.id)
	check_eq(original.size(), 1, "Drawn from the live bank")
	check_eq(extra.choices[extra.answer], original[0].choices[original[0].answer], "Right answer follows the shuffle")


func _capacity() -> void:
	var game := ClassRace.new(ClassParams.new(), 31)
	for seat in 4:
		check(game.join(seat, "An", ""), "An empty slot accepts a player")
	check(not game.join(4, "Bình", ""), "A full group rejects a fifth")
	check_eq(game.players, [0, 1, 2, 3], "The first four stay in order")


func _duplicate() -> void:
	var game := ClassRace.new(ClassParams.new(), 18)
	check(not game.join(-1, "An", ""), "Must sit first")
	game.join(0, "An", "")
	check(not game.join(0, "An", ""), "Repeated request")
	check_eq(game.players.size(), 1, "Only one place taken")


func _deck() -> Array[ClassQuestion]:
	var deck := bank.draw(rng, {})
	deck.append_array(bank.playoffs(rng, deck.back()))
	return deck


func _group(size: int) -> ClassRace:
	var game := ClassRace.new(ClassParams.new(), 19)
	for seat in size:
		game.join(seat, "SV %d" % seat, "")
	return game


func _minimum() -> void:
	var game := _group(1)
	check(not game.start(0, _deck(), 0), "No solo race")
	check_eq(game.phase, ClassRace.Phase.WAITING, "Still taking entries")


func _captain() -> void:
	var game := _group(3)
	check(not game.start(2, _deck(), 0), "Guest cannot start early")
	check(game.start(0, _deck(), 12), "First player starts")
	check(not game.join(3, "Late", ""), "Registration closed")
	check(not game.start(0, _deck(), 20), "Start cannot reset an active round")


func _incomplete() -> void:
	var game := _group(2)
	check(not game.start(0, bank.draw(rng, {}), 0), "All three playoff questions must be ready")
	check(game.can_start(0), "The host can retry")


func _playing(size: int = 3) -> ClassRace:
	var game := _group(size)
	game.start(0, _deck(), 100)
	game.tick(game.deadline, rng)
	return game


func _score(game: ClassRace, seat: int) -> void:
	game.answer(seat, game.current_question().answer, game.deadline - 1)
	game.tick(game.deadline, rng)


func _skip(game: ClassRace) -> void:
	game.tick(game.deadline, rng)
	game.tick(game.deadline, rng)


func _first() -> void:
	var game := _playing(4)
	var at := game.deadline - 500
	var correct := game.current_question().answer
	check(game.answer(2, correct, at), "First correct accepted")
	check(not game.answer(0, correct, at), "Same millisecond cannot split the point")
	check_eq(game.scorer, 2, "First processed wins")
	check_eq(game.snapshot(1, at).rows[2].score, 1, "Exactly one point")


func _wrong() -> void:
	var game := _playing()
	_score(game, 1)
	var right := game.current_question().answer
	var at := game.deadline - 500
	check(game.answer(1, (right + 1) % 4, at), "Wrong answer accepted")
	check(not game.answer(1, right, at + 1), "No second try")
	check(game.answer(0, right, at + 2), "Another player may still win")
	check_eq(game.snapshot(1, at + 2).rows[1].score, 1, "Previous point preserved")


func _invalid() -> void:
	var game := _playing()
	for pick in [-1, 4, 33]:
		check(not game.answer(0, pick, game.deadline - 1), "Bad choice")
	check(not game.answer(3, 0, game.deadline - 1), "Outsider")
	check(game.can_answer(0), "Invalid choices do not use the attempt")


func _all_miss() -> void:
	var game := _playing(2)
	var wrong := (game.current_question().answer + 2) % 4
	game.answer(0, wrong, game.deadline - 500)
	game.answer(1, wrong, game.deadline - 100)
	check_eq(game.phase, ClassRace.Phase.REVEAL, "No more attempts")
	check_eq(game.scorer, -1, "Nobody scored")
	game.tick(game.deadline, rng)
	check_eq(game.number, 2, "Next question")


func _deadline() -> void:
	var game := _playing()
	var end := game.deadline
	check(not game.tick(end - 1, rng), "Question still open")
	check(not game.answer(0, game.current_question().answer, end), "No point at expiry")
	check(game.tick(end, rng), "Expiry reveals the solution")
	check_eq(game.snapshot(0, end).scorer, "", "No timeout winner")


func _clean_win() -> void:
	var game := _playing(4)
	for i in 15:
		check_eq(game.number, i + 1, "Never end early")
		check_eq(game.snapshot(0, game.deadline - 1).total_ms, [10000, 20000, 30000][i / 5], "Difficulty timer")
		_score(game, 3)
	check_eq(game.phase, ClassRace.Phase.RESULT, "No playoff for ties below first")
	check_eq(game.winner, 3, "Highest total wins")
	check_eq(game.snapshot(3, game.deadline - 1).rows[3].score, 15, "All points awarded")


## Two leaders at 6 each, with the third on 3.
func _tied() -> ClassRace:
	var game := _playing()
	for i in 15:
		_score(game, i % 2 if i < 12 else 2)
	return game


func _two_leaders() -> void:
	var game := _tied()
	check_eq(game.number, 16, "First playoff")
	check_eq(game.contenders, [0, 1], "Only the leaders play")
	check(not game.answer(2, game.current_question().answer, game.deadline - 20), "Third place cannot steal it")
	_score(game, 1)
	check_eq(game.winner, 1, "Fastest correct finalist wins")
	check_eq(game.snapshot(2, game.deadline - 1).rows[1].score, 7, "Playoff earns a point")


func _late_win() -> void:
	for misses in [1, 2]:
		var game := _tied()
		for i in misses:
			_skip(game)
		check_eq(game.number, 16 + misses, "Still tied")
		_score(game, 0)
		check(game.phase == ClassRace.Phase.RESULT and not game.drawn and game.winner == 0, "A correct answer beats a draw")


func _draw() -> void:
	var winners := {}
	for i in 20:
		var game := _tied()
		for n in 3:
			check(not game.drawn and game.number == 16 + n, "No premature lottery")
			_skip(game)
		var result := game.snapshot(2, game.deadline - 1)
		check(result.drawn and game.winner in [0, 1], "Only a leader can win the draw")
		check_eq(result.rows[game.winner].score, 6, "No bonus for a draw")
		winners[game.winner] = true
		check_eq(result.winner, game.snapshot(0, game.deadline - 1).winner, "Repeated snapshots agree")
	check_eq(winners.size(), 2, "Both finalists win across seeded runs")


func _four_way() -> void:
	var game := _playing(4)
	for i in 15:
		_skip(game)
	check_eq(game.contenders.size(), 4, "All four still have a chance")
	_score(game, 3)
	check_eq(game.winner, 3, "Fourth seat can decide it")


func _privacy() -> void:
	var game := _playing()
	var at := game.deadline - 300
	var pick := (game.current_question().answer + 1) % 4
	game.answer(1, pick, at)
	var mine := game.snapshot(1, at)
	var theirs := game.snapshot(0, at)
	check(mine.choice == pick and not mine.can_answer, "Server confirms the private lock")
	check(theirs.choice == -1 and theirs.can_answer, "Opponent learns no choice")
	check(not theirs.has("answer") and not theirs.has("why"), "Solution withheld")
	check(game.snapshot(5, at).is_empty(), "No deck for outsiders")


func _departure() -> void:
	var game := _group(3)
	check(game.leave(0, 40) and game.can_start(1), "Captain passes to next player")
	check(game.join(0, "New", ""), "Vacated seat may join at the back")
	check_eq(game.snapshot(0, 50).rows[2].name, "New", "No stale name")


func _withdraw() -> void:
	var game := _group(2)
	game.start(0, _deck(), 20)
	game.leave(1, 21)
	check_eq(game.winner, 0, "Last standing contestant wins")
	check_eq(game.phase, ClassRace.Phase.RESULT, "No unanswerable next question")


func _withdraw_wait() -> void:
	var game := _playing()
	var wrong := (game.current_question().answer + 1) % 4
	var at := game.deadline - 30
	game.answer(1, wrong, at)
	game.answer(2, wrong, at)
	game.leave(0, at)
	check_eq(game.phase, ClassRace.Phase.REVEAL, "No idle wait")
	game.tick(game.deadline, rng)
	check_eq(game.contenders, [1, 2], "Remaining two continue playing")


func _withdraw_final() -> void:
	var game := _tied()
	game.leave(2, game.deadline - 20)
	check_eq(game.phase, ClassRace.Phase.QUESTION, "Spectator does not decide the playoff")
	game.leave(1, game.deadline - 10)
	check_eq(game.winner, 0, "A finalist withdrawing decides the playoff")
	game.leave(0, game.deadline - 5)
	check_eq(game.phase, ClassRace.Phase.WAITING, "Empty group opens again")


func _replay() -> void:
	var game := _tied()
	var old := game.run
	_score(game, 1)
	game.leave(1, game.deadline - 20)
	check_eq(game.snapshot(0, game.deadline - 15).winner, "SV 1", "Winner remains visible after leaving")
	game.tick(game.deadline, rng)
	check(game.run != old and game.players.is_empty(), "Old run expired")
	game.join(1, "New", "")
	var state := game.snapshot(1, game.deadline)
	check_eq(state.rows[0].score, 0, "Starts from zero")
	check_eq(state.number, 0, "No old question")
