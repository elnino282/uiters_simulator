extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_core_test.gd
## C2 (PD-067): the classroom core without nodes. ClassRules scores the three rounds, the golden question, the roll
## call and the grade book by the table of CLASSROOM.md §6; ClassSchedule gives the subject of a Vietnam weekday and how
## a lesson is drawn; QuestionBank reads the question files, refuses bad ones, prefers unseen questions and shuffles
## answers; ClassBot plays its persona from a seed.

const PARAMS: ClassParams = preload("res://data/minigames/classroom/classroom.tres")
const SCHEDULE: ClassSchedule = preload("res://data/minigames/classroom/class_schedule.tres")
## 2026-11-23 00:00 in Vietnam, a Monday (17:00 UTC the day before).
const MONDAY_VN := 1795366800


func run_tests() -> void:
	_test_rules()
	_test_round_totals()
	_test_schedule()
	_test_bank()
	_test_bad_files()
	_test_draw()
	_test_lesson()
	_test_bots()


func _test_rules() -> void:
	check_eq(ClassRules.round1_points(true, 0, false, PARAMS), 1000, "Round 1: an instant right answer is 600 + 400")
	check_eq(ClassRules.round1_points(true, 5000, false, PARAMS), 800, "half the time left keeps half the speed points")
	check_eq(ClassRules.round1_points(true, 10000, false, PARAMS), 600, "the last moment keeps the 600")
	check_eq(ClassRules.round1_points(true, 99999, false, PARAMS), 600, "and later is clamped")
	check_eq(ClassRules.round1_points(false, 0, false, PARAMS), 0, "a wrong answer scores 0")
	check_eq(ClassRules.round1_points(true, 0, true, PARAMS), 3000, "a golden question triples it")
	check_eq(ClassRules.round1_points(false, 0, true, PARAMS), -500, "and costs 500 when wrong")
	var bonuses: Array[int] = []
	for streak in range(0, 7):
		bonuses.append(ClassRules.streak_bonus(streak, PARAMS))
	check_eq(bonuses, [0, 0, 100, 200, 300, 300, 300] as Array[int], "The streak adds 100 per earlier right answer, up to 300")
	check_eq(ClassRules.round2_points(1, true, false, PARAMS), 1000, "Round 2: the first hand right is 1000")
	check_eq(ClassRules.round2_points(1, false, false, PARAMS), -300, "wrong is -300")
	check_eq(ClassRules.round2_points(2, true, false, PARAMS), 700, "the second hand right is 700")
	check_eq(ClassRules.round2_points(2, false, false, PARAMS), 0, "and wrong is 0")
	check_eq(ClassRules.round2_points(2, true, true, PARAMS), 2100, "a golden question triples it")
	check_eq(ClassRules.round2_points(1, false, true, PARAMS), -500, "and costs 500 when wrong")
	check(ClassRules.guess_points(true, PARAMS) == 100 and ClassRules.guess_points(false, PARAMS) == 0, "A right guess is +100")
	check(ClassRules.round3_points(true, PARAMS) == 1000 and ClassRules.round3_points(false, PARAMS) == 0, "Round 3: surviving is 1000")
	check_eq(ClassRules.last_standing_bonus(PARAMS), 500, "the last standing get +500")
	check(ClassRules.roll_call_points(true, PARAMS) == 0 and ClassRules.roll_call_points(false, PARAMS) == -200, "A missed roll call is -200")
	check(ClassRules.lesson_passed(8, 15, PARAMS) and not ClassRules.lesson_passed(7, 15, PARAMS), "A lesson passes from half its questions right")
	check(ClassRules.lesson_passed(5, 10, PARAMS) and not ClassRules.lesson_passed(0, 0, PARAMS), "exactly half passes; an empty lesson does not")
	check(ClassRules.subject_passed(5, PARAMS) and not ClassRules.subject_passed(4, PARAMS), "Five passed lessons pass the subject")


## The totals CLASSROOM.md §6 argues with: round 1 about 5900, round 2 5000, round 3 5500.
func _test_round_totals() -> void:
	var count := PARAMS.questions_per_round
	var round1 := 0
	for streak in range(1, count + 1):
		round1 += ClassRules.round1_points(true, 0, false, PARAMS) + ClassRules.streak_bonus(streak, PARAMS)
	check_eq(round1, 5900, "Round 1 at best: five instant right answers in a row")
	check_eq(count * ClassRules.round2_points(1, true, false, PARAMS), 5000, "Round 2 at best")
	check_eq(count * ClassRules.round3_points(true, PARAMS) + ClassRules.last_standing_bonus(PARAMS), 5500, "Round 3 at best")
	check_eq(PARAMS.rounds * count, 15, "Three rounds of five questions")
	check_eq(PARAMS.min_class, 12, "NPCs make the class up to 12")


func _test_schedule() -> void:
	check_eq(SCHEDULE.day_subjects.size(), 7, "A subject for each weekday")
	var week: Array[StringName] = []
	for day in 7:
		week.append(SCHEDULE.subject_on(MONDAY_VN + day * 86400))
	check_eq(week, [&"prog", &"dsa", &"net", &"db", &"os", &"ai", &"review"] as Array[StringName], "Monday to Sunday in Vietnam")
	check_eq(SCHEDULE.subject_on(MONDAY_VN - 1), &"review", "Sunday 23:59:59 in Vietnam is still the review day")
	check_eq(ClassSchedule.vn_weekday(MONDAY_VN + 16 * 3600 + 59 * 60), 1, "Monday 16:59 in Vietnam (09:59 UTC) is Monday")
	check_eq(SCHEDULE.taught_subjects(), [&"prog", &"dsa", &"net", &"db", &"os", &"ai"] as Array[StringName], "Six taught subjects")
	check_eq(SCHEDULE.bank_subjects().size(), 7, "and UIT life have question files")
	var named := true
	for id: StringName in SCHEDULE.bank_subjects() + [SCHEDULE.review_subject]:
		named = named and SCHEDULE.subject(id) != null and not SCHEDULE.subject(id).display_name.is_empty()
	check(named, "Every subject has a name")
	check_eq(SCHEDULE.subject(&"net").display_name, "Mạng máy tính", "Wednesday is Mạng máy tính")
	check_eq(SCHEDULE.pools(&"net", 15), [[[&"net"], 10], [[&"uit"], 5]], "A lesson is 10 of the subject and 5 of UIT life")
	var review := SCHEDULE.pools(&"review", 15)
	check(review[0][0] == SCHEDULE.taught_subjects() and review[0][1] == 8 and review[1][1] == 7, "The review mixes the six subjects, 8 + 7 UIT")


func _test_bank() -> void:
	var bank := QuestionBank.load_bank(SCHEDULE.bank_subjects())
	check(bank != null, "The question bank loads")
	if bank == null:
		return
	var total := 0
	var ok := true
	for subject in SCHEDULE.bank_subjects():
		var questions := bank.questions(subject)
		total += questions.size()
		ok = ok and questions.size() == (6 if subject == &"uit" else 10)
		for question in questions:
			ok = ok and question.subject == subject and question.kind == &"text" and question.choices.size() == 4 \
					and question.answer >= 0 and question.answer < 4
	check_eq(total, 66, "66 sample questions: 10 for each taught subject and 6 about UIT life")
	check(ok, "10 per subject and 6 of UIT life, each with four answers and a right one")
	var net := bank.questions(&"net")[0]
	check(net.id == &"q_net_001" and net.choices[net.answer] == "443", "q_net_001: HTTPS uses port 443")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var moved := false
	for i in 20:
		var copy := net.shuffled(rng)
		check(copy.choices[copy.answer] == "443" and Array(copy.choices).duplicate().all(func(c: String) -> bool: return net.choices.has(c)),
				"A shuffled copy keeps the same answers and the right one (%d)" % i)
		moved = moved or copy.answer != net.answer
	check(moved and net.choices[net.answer] == "443", "Shuffling moves the right answer and leaves the original alone")


func _good_entry() -> Dictionary:
	return {"id": "q_net_001", "kind": "text", "text": "HTTPS mặc định dùng cổng nào?", "choices": ["21", "80", "443", "8080"], "answer": 2}


func _file(questions: Array, format: int = 1, subject: String = "net") -> String:
	return JSON.stringify({"format": format, "subject": subject, "questions": questions})


func _test_bad_files() -> void:
	check_eq(QuestionBank.parse(_file([_good_entry()]), &"net").size(), 1, "A good file parses")
	check(QuestionBank.parse("{", &"net").is_empty(), "Not JSON is refused")
	check(QuestionBank.parse(_file([_good_entry()], 2), &"net").is_empty(), "Another format is refused")
	check(QuestionBank.parse(_file([_good_entry()], 1, "db"), &"net").is_empty(), "Another subject is refused")
	check(QuestionBank.parse(_file([]), &"net").is_empty(), "A file without questions is refused")
	check(QuestionBank.parse(_file([_good_entry(), _good_entry()]), &"net").is_empty(), "A repeated ID is refused")
	var broken := {
		"id": {"id": "q_db_001"},
		"kind": {"kind": "clip"},
		"text": {"text": " "},
		"long text": {"text": "x".repeat(QuestionBank.MAX_TEXT + 1)},
		"three answers": {"choices": ["a", "b", "c"]},
		"same answers": {"choices": ["a", "a", "b", "c"]},
		"long answer": {"choices": ["a", "b", "c", "x".repeat(QuestionBank.MAX_CHOICE + 1)]},
		"answer 4": {"answer": 4},
		"answer 1.5": {"answer": 1.5},
		"answer text": {"answer": "2"},
	}
	for name: String in broken:
		var entry := _good_entry()
		entry.merge(broken[name], true)
		check(QuestionBank.parse(_file([entry]), &"net").is_empty(), "A question with a bad %s is refused" % name)


func _test_draw() -> void:
	var bank := QuestionBank.load_bank(SCHEDULE.bank_subjects())
	if bank == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var net: Array[StringName] = [&"net"]
	var seen := {&"q_net_001": true, &"q_net_002": true}
	var fresh := bank.draw(net, 2, rng, seen, {})
	check(fresh.size() == 2 and fresh.all(func(q: ClassQuestion) -> bool: return not seen.has(q.id)), "Unseen questions come first")
	var taken := {}
	var all := bank.draw(net, 20, rng, seen, taken)
	check_eq(all.size(), 10, "A short pool gives what it has, never a question twice")
	check_eq(taken.size(), 10, "and marks what it gave as taken")
	check(bank.draw(net, 1, rng, {}, taken).is_empty(), "Taken questions are not drawn again")


func _ids(questions: Array[ClassQuestion]) -> Array[StringName]:
	var result: Array[StringName] = []
	for question in questions:
		result.append(question.id)
	return result


func _test_lesson() -> void:
	var bank := QuestionBank.load_bank(SCHEDULE.bank_subjects())
	if bank == null:
		return
	var size := PARAMS.rounds * PARAMS.questions_per_round
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var lesson := bank.lesson(SCHEDULE, &"net", size, rng, {})
	var ids := _ids(lesson)
	var subjects := {}
	for question in lesson:
		subjects[question.subject] = int(subjects.get(question.subject, 0)) + 1
	check_eq(lesson.size(), 15, "A lesson has 15 questions")
	check_eq(ids.duplicate().filter(func(id: StringName) -> bool: return ids.count(id) == 1).size(), 15, "none twice")
	check(subjects.get(&"net", 0) == 10 and subjects.get(&"uit", 0) == 5, "10 of the day's subject and 5 of UIT life, none borrowed from another subject (%s)" % [subjects])
	rng.seed = 42
	check_eq(_ids(bank.lesson(SCHEDULE, &"net", size, rng, {})), ids, "The same seed draws the same lesson")
	rng.seed = 42
	var review := bank.lesson(SCHEDULE, &"review", size, rng, {})
	var uit := review.filter(func(q: ClassQuestion) -> bool: return q.subject == &"uit").size()
	check(review.size() == 15 and uit == 6, "The review lesson takes all 6 UIT questions it can and fills up from the subjects")


func _test_bots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var mix := ClassBot.personas(12, rng)
	var counts := [0, 0, 0, 0]
	for persona in mix:
		counts[persona] += 1
	check_eq(counts, [3, 3, 3, 3], "Twelve NPCs are three of each persona")
	var question := ClassQuestion.new()
	question.choices = PackedStringArray(["a", "b", "c", "d"])
	question.answer = 2
	var rates: Array[float] = []
	for persona in ClassBot.PERSONAS:
		var bot := ClassBot.new(persona, PARAMS, 100 + persona)
		var right := 0
		var in_range := true
		for i in 2000:
			var choice := bot.choose(question)
			right += 1 if choice == 2 else 0
			in_range = in_range and choice >= 0 and choice < 4
			var delay := bot.answer_delay_ms()
			in_range = in_range and delay >= PARAMS.bot_answer_min_ms[persona] and delay <= PARAMS.bot_answer_max_ms[persona]
			var hand := bot.hand_delay_ms()
			in_range = in_range and (hand == -1 or (hand >= PARAMS.bot_hand_min_ms[persona] and hand <= PARAMS.bot_hand_max_ms[persona]))
		rates.append(right / 2000.0)
		check(in_range, "Persona %d: answers 0..3, delays and hands in its ranges" % persona)
		check(absf(rates[-1] - PARAMS.bot_accuracy[persona]) < 0.04, "Persona %d is right about %d%% of the time" % [persona, roundi(PARAMS.bot_accuracy[persona] * 100)])
	check(rates[ClassBot.Persona.NERD] > rates[ClassBot.Persona.FOLLOWER] and rates[ClassBot.Persona.SLEEPY] < rates[ClassBot.Persona.EAGER], "The nerd knows most, the sleeper least")
	var first := ClassBot.new(ClassBot.Persona.NERD, PARAMS, 9)
	var again := ClassBot.new(ClassBot.Persona.NERD, PARAMS, 9)
	var same := true
	for i in 50:
		same = same and first.choose(question) == again.choose(question) and first.answer_delay_ms() == again.answer_delay_ms()
	check(same, "A bot replays the same from the same seed")
	var follower := ClassBot.new(ClassBot.Persona.FOLLOWER, PARAMS, 5)
	check(follower.pick_mat(0, PackedInt32Array([1, 0, 6, 2])) == 2, "A follower goes to the most crowded mat")
	var picks := {}
	for i in 200:
		picks[follower.pick_mat(1, PackedInt32Array([0, 0, 0, 0]))] = true
	check(picks.size() > 1 and picks.has(1), "with nobody on a mat it goes by what it knows")
	var nerd := ClassBot.new(ClassBot.Persona.NERD, PARAMS, 6)
	var on_right := 0
	for i in 500:
		on_right += 1 if nerd.pick_mat(3, PackedInt32Array([9, 0, 0, 0])) == 3 else 0
	check(on_right > 300, "Other personas ignore the crowd")
	var misses := 0
	for i in 500:
		misses += 1 if ClassBot.new(ClassBot.Persona.NERD, PARAMS, i).misses_roll_call() else 0
	check_eq(misses, 0, "A nerd never misses the roll call")
