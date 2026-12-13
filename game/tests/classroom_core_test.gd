extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_core_test.gd
const CLIP := {"kind": "binary_search", "numbers": [3, 8, 12, 19, 25, 31, 40], "target": 31}


func run_tests() -> void:
	var schedule: ClassSchedule = load("res://data/minigames/classroom/class_schedule.tres")
	var rng := RandomNumberGenerator.new()
	rng.seed = 45
	for bank: QuestionBank in [QuestionBank.load_bank(schedule.bank_subjects()), QuestionBank.load_bank([&"practice"])]:
		check(bank != null, "Full bank")
		var seen := {}
		for i in 40:
			var deck := bank.draw(rng, seen)
			check_eq(deck.size(), 15, "Full ladder")
			var ids := {}
			var counts := {}
			for j in 15:
				var q: ClassQuestion = deck[j]
				check(q.difficulty == j + 1 and not q.why.is_empty(), "Difficulty and explanation")
				ids[q.id] = true
				counts[q.category] = counts.get(q.category, 0) + 1
				var shuffled := q.shuffled(rng)
				check_eq(shuffled.choices[shuffled.answer], q.choices[q.answer], "Correct choice survives permutation")
			check(ids.size() == 15 and counts.size() == 5 and counts.values().min() == 3, "Balanced")
	check_eq(ClassRules.points(15), "1.000.000", "Jackpot")
	_test_clip()


func _test_clip() -> void:
	check(ProjectorClip.is_valid(CLIP) and ProjectorClip.is_valid(JSON.parse_string(JSON.stringify(CLIP))), "A clip, also from JSON")
	for bad: Variant in [null, {}, {"kind": "sort", "numbers": CLIP.numbers, "target": 31}, CLIP.merged({"target": 19}, true), CLIP.merged({"target": 20}, true),
			CLIP.merged({"target": "31"}, true), CLIP.merged({"numbers": [5, 4, 3, 2, 1], "target": 1}, true), CLIP.merged({"numbers": [1, 2, 3], "target": 1}, true),
			CLIP.merged({"numbers": [1, 2, 3, 4, 5, 6, 7, 8, 9], "target": 9}, true)]:
		check(not ProjectorClip.is_valid(bad), "Not a clip: %s" % [bad])
	check_eq(ProjectorClip.steps(CLIP), [{"low": 0, "high": 6, "mid": 3}, {"low": 4, "high": 6, "mid": 5}], "The search looks at 19, then 31")
	check(ProjectorClip.answer(CLIP) == ProjectorClip.RIGHT and ProjectorClip.answer(CLIP.merged({"target": 8}, true)) == ProjectorClip.LEFT, "Its answer is a side")
	var start := ProjectorClip.frame(CLIP, 1, 0)
	check(start.shown == 1 and start.at < 0.0 and start.mid == -1, "Beat 1 begins with one number and no pointer")
	var stop := ProjectorClip.frame(CLIP, 1, ProjectorClip.length_ms(CLIP, 1))
	check(stop.shown == 7 and stop.mid == 3 and stop.low == 0 and stop.high == 6 and not stop.found, "and stops on the middle, the whole row in play")
	check_eq(ProjectorClip.frame(CLIP, 1, ProjectorClip.END_MS), stop, "where it stays")
	var params := load("res://data/minigames/classroom/classroom.tres") as ClassParams
	check(ProjectorClip.length_ms(CLIP, 1) < params.times_ms[0] and ProjectorClip.length_ms(CLIP, 2) < params.reveal_ms, "Both beats fit their time")
	for t in range(0, ProjectorClip.length_ms(CLIP, 1) + 400, 100):
		var picture := ProjectorClip.frame(CLIP, 1, t)
		check(picture.low == 0 and picture.high == 6 and not picture.found, "Beat 1 never gives the answer away (%d ms)" % t)
	check_eq(ProjectorClip.frame(CLIP, 2, 0).low, 4, "Beat 2 drops the left half")
	var done := ProjectorClip.frame(CLIP, 2, ProjectorClip.END_MS)
	check(done.found and done.mid == 5 and done.caption == "Thấy số 31! Chỉ nhìn 2 trong 7 số.", "and finds the number")
