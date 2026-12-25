extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/admin_content_test.gd
## What the admin page publishes (PD-125). Questions: the draft, the checks (limits, duplicates, an empty slot), publishing
## to the lessons at once while a lesson under way keeps its questions, hiding a whole subject, going back, and a start
## that finds a broken revision. Daily challenges: in force from the next Vietnam day, fixed fields, rewards paid by the
## ledger and shown to the client, the preview, and a start with the admin page off.

const DB := "user://test_admin_content.db"
## 10:00 in Vietnam on a day without a seasonal event.
const NOON := 1_799_982_000

var server: NetServer
var admin: ServerAdmin
var _now := NOON


func run_tests() -> void:
	var path := ProjectSettings.globalize_path(DB)
	DirAccess.remove_absolute(path)
	_test_rules()
	_start()
	_test_question_editing()
	_test_reverting()
	_test_publishing()
	_test_lesson_under_way()
	_test_daily_saving()
	_test_rewards()
	_restart()
	_test_after_restart()
	server.stop()
	server.free()
	DirAccess.remove_absolute(path)


func _start() -> void:
	server = (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.dev_login = true
	server.db_path = DB
	root.add_child(server)
	check_eq(NetTestSupport.start_on_free_port(server), OK, "A server with a database file starts")
	check(server.admin == null and server.content != null, "The admin page is off, the content is loaded anyway")
	var clock := func() -> int: return _now
	server.content.clock = clock
	server.daily.clock = clock
	server.drl.clock = clock
	server.content.load_published()
	admin = ServerAdmin.new(server.accounts, server.google_keys, NetConfig.admin_config({}, PackedStringArray(["--admin-dev"]), false),
			server.content, server.login)
	admin.clock = clock


func _restart() -> void:
	server.stop()
	server.free()
	_start()


func _do(path: String, body: Dictionary = {}) -> Dictionary:
	# As it comes over HTTP: every number a float.
	return (admin._routes[path] as Callable).call(JSON.parse_string(JSON.stringify(body)), "test")


func _test_rules() -> void:
	check(AdminRules.whole(5.0) and AdminRules.whole(5) and not AdminRules.whole(5.5) and not AdminRules.whole("5") and not AdminRules.whole(NAN)
			and not AdminRules.whole(null) and not AdminRules.whole(INF), "Whole numbers are told from the rest")
	check_eq(JSON.stringify(AdminRules.tidy({"a": [1.0, 2.5], "b": {"c": 3.0}})), "{\"a\":[1,2.5],\"b\":{\"c\":3}}", "and written without .0")
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var list: DailyChallengeList = load("res://data/daily/daily_challenges.tres")
	var rows := list.challenges.map(AdminRules.challenge_row)
	check_eq(AdminRules.pool_errors(rows), PackedStringArray(), "The packaged challenges pass the page's checks")
	check(rows.all(func(row: Dictionary) -> bool: return AdminRules.challenge_warnings(row).is_empty()), "without a warning")
	check(list.challenges.all(func(one: DailyChallenge) -> bool: return one.reward == DrlRules.POINTS[DrlRules.DAILY]), "and give the usual ĐRL")
	for bad: Array in [["target", 0], ["target", 61], ["target", 2.5], ["reward", 0], ["reward", 11], ["text", " "], ["text", "x".repeat(53)],
			["metric", "nothing"], ["min_accuracy", 50], ["enabled", null]]:
		var row: Dictionary = rows[1].duplicate()
		row[bad[0]] = bad[1]
		check(AdminRules.challenge_errors(row).size() == 1, "A challenge with %s %s is refused" % bad)
	var once: Dictionary = rows[9].duplicate()
	once.target = 2
	check(not AdminRules.challenge_errors(once).is_empty(), "A target one round can never reach is refused")
	once.total = true
	check(AdminRules.challenge_errors(once).is_empty(), "unless the day's rounds add up")
	var warned: Dictionary = rows[1].duplicate()
	warned.target = 8
	check_eq(AdminRules.challenge_warnings(warned).size(), 1, "A text that names another number than the target is warned about")
	store.close()


func _test_question_editing() -> void:
	var shown := _do("questions")
	check(shown.rows.size() == 225 and not shown.draft and shown.active == 0, "The editor starts with the packaged questions")
	check(shown.slots.values().all(func(n: int) -> bool: return n == 3), "three in every slot")
	var entry := {"id": "q_db_001", "text": "  Khóa chính dùng\nđể làm gì? ", "choices": ["Định danh", "Trang trí", "Nén", "Mã hóa"], "answer": 0, "why": "Mỗi dòng một khóa.",
			"category": "tech", "difficulty": 4, "note": ""}
	var bad := entry.duplicate()
	bad.merge({"text": "x".repeat(141), "choices": ["a", "a", "", "b"], "answer": 4, "why": "", "difficulty": 16, "category": "nope"}, true)
	var refused := _do("question_save", bad)
	check(refused.status == 422 and refused.errors.size() == 7, "Every error of a question is told at once (%s)" % [refused.get("errors")])
	check(server.accounts.draft("questions").is_empty(), "and nothing is saved")
	check_eq(_do("question_save", entry).get("id"), "q_db_001", "A good one is saved")
	check(server.content.question("q_db_001").text == "Khóa chính dùng để làm gì?" and typeof(server.content.question("q_db_001").answer) == TYPE_INT,
			"on one line, with whole numbers")
	check_eq(_do("question_save", {"id": "q_dsa_011"}).status, 422, "The question with a clip cannot be edited")
	check_eq(_do("question_save", {"id": "q_db_999"}).status, 404, "nor one that does not exist")
	entry.erase("id")
	entry.subject = "nope"
	check_eq(_do("question_save", entry).status, 422, "A new question needs a subject of the game")
	entry.subject = "db"
	entry.text = "Câu mới?"
	var first := str(_do("question_save", entry).id)
	check(first.begins_with("q_db_") and server.content.question(first).text == "Câu mới?", "A new one gets the next ID (%s)" % first)
	_do("questions_discard")
	check(server.content.question(first).is_empty() and not _do("questions").draft, "Dropping the draft drops it")
	var second := str(_do("question_save", entry).id)
	check(int(second.right(3)) == int(first.right(3)) + 1, "and its ID is not given again")
	_do("questions_discard")


## The draft holds what differs from the bank in use, and nothing else.
func _test_reverting() -> void:
	var store := server.accounts
	var used := server.content.question("q_db_001").duplicate(true)
	var same := {"id": "q_db_001", "text": used.text, "choices": used.choices, "answer": used.answer, "why": used.why, "category": used.category,
			"difficulty": used.difficulty, "note": used.get("note", "")}
	var rows := store.audit().size()
	check(_do("question_save", same).get("unchanged") == true and store.audit().size() == rows and store.has_draft("questions") == false,
			"Saving a question as it is changes nothing and is not in the audit")
	_do("question_hide", {"id": "q_db_001", "hidden": false})
	check(store.audit().size() == rows and store.has_draft("questions") == false, "nor does showing one that is shown")
	check_eq(_do("question_revert", {"id": "q_db_001"}).status, 409, "Without a draft there is nothing to revert")
	_do("question_hide", {"id": "q_db_001", "hidden": true})
	check(store.has_draft("questions") == true, "Hiding makes a draft")
	_do("question_hide", {"id": "q_db_001", "hidden": false})
	check(store.has_draft("questions") == false, "and showing it again leaves none")
	# Edited and hidden: one question, two kinds.
	var edited := same.duplicate()
	edited.text = "Câu khác?"
	_do("question_save", edited)
	_do("question_hide", {"id": "q_db_001", "hidden": true})
	edited.erase("id")
	edited.merge({"subject": "db", "text": "Câu thêm?"}, true)
	var added := str(_do("question_save", edited).id)
	var state := _do("questions")
	check(state.differences.size() == 2 and state.differences[0].kinds == ["hidden", "changed"] and state.differences[0].before == used
			and state.changes == {"added": 1, "changed": 1, "hidden": 1, "shown": 0, "removed": 0}, "A question both edited and hidden is one difference of two kinds")
	check(_do("question_revert", {"id": added}).exists == false and server.content.question(added).is_empty(), "Reverting a new question drops it")
	check(_do("question_revert", {"id": "q_db_001"}).exists == true and server.content.question("q_db_001") == used and store.has_draft("questions") == false,
			"Reverting the last difference gives the question back and ends the draft")
	# A draft older than the packaged bank lacks one of its questions.
	var older := server.content.packaged().duplicate(true)
	(older.dsa.questions as Array).assign((older.dsa.questions as Array).filter(func(q: Dictionary) -> bool: return q.id != "q_dsa_011"))
	store.add_revision("questions", JSON.stringify(older), "", "t", _now, 0)
	check_eq(_do("questions_check").differences.map(func(row: Dictionary) -> Array: return [row.id, row.kinds, row.after]), [["q_dsa_011", ["removed"], {}]],
			"A question the draft lacks is a difference")
	check(_do("question_revert", {"id": "q_dsa_011"}).exists == true and store.has_draft("questions") == false, "and comes back, clip and all")
	check_eq(_do("question_revert", {"id": "q_db_999"}).status, 404, "An unknown question is a 404")


func _test_publishing() -> void:
	check_eq(_do("questions_publish").status, 409, "Without a draft there is nothing to publish")
	var packaged := server.content.packaged()
	# A slot left empty, then a duplicate.
	var slot: Array = AdminRules.shown_questions(packaged).filter(func(q: Dictionary) -> bool: return q.difficulty == 4 and q.category == "tech")
	for q: Dictionary in slot:
		_do("question_hide", {"id": q.id, "hidden": true})
	var checked := _do("questions_check")
	check(checked.errors.size() == 1 and str(checked.errors[0]).contains("Độ khó 4") and checked.changes.hidden == 3, "An empty slot keeps the draft back")
	check(_do("questions_publish").status == 422 and server.content.bank_id == 0, "and is not published")
	_do("question_hide", {"id": slot[0].id, "hidden": false})
	checked = _do("questions_check")
	check(checked.errors.is_empty() and checked.warnings.size() == 1, "One question in a slot is only a warning")
	_do("question_save", {"id": slot[0].id, "text": slot[0].text.to_upper() + " ", "choices": slot[0].choices, "answer": slot[0].answer, "why": slot[0].why,
			"category": "tech", "difficulty": 4})
	check(_do("questions_check").errors.is_empty(), "A question is not a duplicate of itself")
	_do("question_save", {"subject": "db", "text": slot[0].text, "choices": slot[0].choices, "answer": 0, "why": "x", "category": "tech", "difficulty": 4})
	check(str(_do("questions_check").errors).contains("trùng"), "the same prompt twice is")
	_do("questions_discard")
	var practice := QuestionBank.parse(FileAccess.get_file_as_string(QuestionBank.PRACTICE + "practice.json"), &"practice")[0]
	_do("question_save", {"subject": "db", "text": practice.text, "choices": slot[0].choices, "answer": 0, "why": "x", "category": "tech", "difficulty": 4})
	check(str(_do("questions_check").errors).contains("luyện tập"), "So is a prompt of the practice bank, whose answers every client has")
	_do("questions_discard")
	_do("question_save", {"id": slot[0].id, "text": "Câu đã sửa?", "choices": slot[0].choices, "answer": slot[0].answer, "why": slot[0].why, "category": "tech", "difficulty": 4})
	check(_texts().find("Câu đã sửa?") < 0, "A draft does not reach the lessons")
	# The database refuses the write: the lessons keep their bank.
	expect_error("SQL error: test")
	server.accounts._exec("CREATE TRIGGER busy BEFORE INSERT ON content_revisions BEGIN SELECT RAISE(ABORT, 'test'); END")
	check(_do("questions_publish").status == 503 and server.content.bank_id == 0 and _do("questions").draft, "A publish that cannot be saved changes nothing")
	server.accounts._exec("DROP TRIGGER busy")
	var published := _do("questions_publish", {"note": "sửa một câu"})
	check(published.changes.changed == 1 and server.content.bank_id == published.id and _texts().has("Câu đã sửa?"), "Publishing puts it in the lessons at once")
	check(not _do("questions").draft and _do("audit").rows[0].reason == "sửa một câu", "ends the draft and is in the audit")


func _test_lesson_under_way() -> void:
	var bank := server.classroom._bank
	var session := ClassSession.new(ServerClassroom.PARAMS, bank, func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: pass,
			func() -> Array: return [], 7)
	server.classroom._sessions["TEST"] = session
	session.sit(1, "An", 0, 0)
	session.act(1, session.run_id, 0, ClassRules.Action.JOIN, 0, 0)
	var asked := session._questions.duplicate()
	# Every question of one subject hidden, the slots filled by the others.
	var subjects := server.content.packaged()
	var alone := {}
	for q: Dictionary in subjects.dsa.questions:
		alone["%d/%s" % [q.difficulty, q.category]] = int(alone.get("%d/%s" % [q.difficulty, q.category], 0)) + 1
	for q: Dictionary in subjects.dsa.questions:
		_do("question_hide", {"id": q.id, "hidden": true})
		if alone["%d/%s" % [q.difficulty, q.category]] == 3:
			_do("question_save", {"subject": "prog", "text": "Bù %s?" % q.id, "choices": ["a", "b", "c", "d"], "answer": 0, "why": "x", "category": q.category, "difficulty": q.difficulty})
	var published := _do("questions_publish")
	check(published.get("id", 0) > 0 and server.classroom._bank.questions(&"dsa").is_empty(), "A whole subject can be hidden (%s)" % [published.get("errors")])
	check(asked.size() == 15 and session._questions == asked and session._bank == server.classroom._bank, "A lesson under way keeps its questions, the next one draws from the new bank")
	server.classroom._sessions.erase("TEST")
	server.classroom.demo = true
	server.classroom.set_bank(bank)
	check(server.classroom._bank != bank, "The class demo keeps the packaged bank")
	server.classroom.demo = false


func _test_daily_saving() -> void:
	var state := _do("daily")
	var today := DailyRules.day_of(_now)
	check(state.metrics.basketball_shootout.rounds == [5, 5] and state.metrics.classroom.completed == [1, 5] and state.metrics.piano.accuracy == [100, 300],
			"The page is told the highest target, of one round and of a whole day")
	check(state.id == 0 and state.rows.size() == 17 and state.preview.size() == 14 and state.preview[0].day == today + 1, "The challenges start as the packaged ones, with 14 days ahead")
	var before := server.daily.picked(today, null)
	var same := true
	for i in range(1, 15):
		var day := today + i
		var shown: Array = (state.preview[i - 1].challenges as Array).map(func(c: Dictionary) -> String: return str(c.id))
		var given: Array = []
		for challenge in server.daily.picked(day, server.daily.active_event(DailyRules.day_start(day))):
			given.append(String(challenge.challenge_id))
		same = same and shown == given
	check(same, "The preview is what the players will get")
	var rows: Array = state.rows
	for row: Dictionary in rows:
		row.reward = 7
	rows[1].target = 8
	rows[1].text = "Ném bóng: vào 8 quả trong một lượt"
	rows[1].game = "piano"  # fixed once made
	rows.append({"text": "Bida: đấu 2 trận với máy", "game": "pool_npc", "metric": "rounds", "target": 2, "total": false, "min_accuracy": 0, "reward": 9, "enabled": true})
	check(_do("daily_check", {"rows": rows}).errors.is_empty(), "The changed list passes")
	check_eq(_do("daily_save", {"rows": rows, "base": 55}).status, 409, "A page that started from another version may not save")
	var saved := _do("daily_save", {"rows": rows, "base": 0, "note": "thử"})
	check(saved.get("starts") == today + 1, "Saved, from tomorrow on")
	check_eq(server.daily.picked(today, null), before, "Today's three stay")
	check(server.daily.pool_of(today).size() == 17 and server.daily.pool_of(today + 1).size() == 18, "The new list counts from tomorrow")
	var after := _do("daily").rows as Array
	check(after[1].game == "basketball_shootout" and after[1].target == 8 and after[17].id == "daily_custom_001", "A challenge keeps its game; a new one gets an ID")
	after[17].enabled = false
	_do("daily_save", {"rows": after, "base": saved.id})
	check(server.daily.pool_of(today + 1).size() == 17 and server.daily.published.size() == 1, "Saved again the same day, the later one counts")
	for row: Dictionary in after:
		row.enabled = row.game == "piano"
	check_eq(_do("daily_save", {"rows": after, "base": _do("daily").id}).status, 422, "Fewer than three games are refused")
	check_eq(_do("daily_revision", {"id": 0}).rows.size(), 17, "The packaged list can be copied back")
	check_eq(_do("daily_revision", {"id": saved.id}).rows.size(), 18, "and an older revision")


func _test_rewards() -> void:
	server.drl.room_of = func(_peer: int) -> String: return "UIT"
	var player := int(server.accounts.find_or_create("t:an", "An").id)
	server.login._account_of[1] = player
	for turn in 2:
		var day := DailyRules.day_of(_now)
		for challenge in server.daily.picked(day, server.daily.active_event(_now)):
			for i in challenge.target if challenge.metric == &"rounds" else 1:
				server.accounts.add_score(player, challenge.game, challenge.target, maxf(challenge.target if challenge.metric == &"accuracy" else 100, 60) / 100.0,
						JSON.stringify({String(challenge.metric): challenge.target}), _now)
		var open := server.drl._daily_points(player)
		server.drl._award_daily(1)
		var each := 5 if turn == 0 else 7
		check_eq(server.accounts.drl_on_day(player, day, [DrlRules.DAILY]), 3 * each, "Day %d: each challenge gives %d ĐRL" % [turn + 1, each])
		check(open.daily_rewards == [each, each, each] and open.daily_left == 3 * each + 5 and server.drl._daily_points(player).daily_left == 0, "and the client is told what is left")
		var table := DrlTable.rows(open)
		check(str(table[2][1]).begins_with("+%d mỗi cái" % each), "The table of ways to earn says so")
		_now = DailyRules.day_start(day + 1) + 3600
	check(str(DrlTable.rows({})[2][1]).begins_with("+5 mỗi cái"), "With an older server it says +5")
	check(str(DrlTable.rows({"daily_rewards": [5, 9, 5], "daily_left": 24})[2][1]).begins_with("+5/+9/+5 mỗi cái"), "Different rewards are listed")
	server.login._account_of.erase(1)
	_now = NOON + DailyRules.DAY


func _test_after_restart() -> void:
	check(server.content.bank_id > 0 and server.classroom._bank.questions(&"dsa").is_empty(), "After a restart, with the page off, the lessons keep the published questions")
	check(server.daily.published.size() == 1 and server.daily.pool_of(DailyRules.day_of(_now)).any(func(one: DailyChallenge) -> bool: return one.target == 8), "and the challenges")
	var good := server.content.bank_id
	expect_error("does not load; trying the one before")
	expect_error("does not load; skipped")
	server.accounts.add_revision("questions", "{\"dsa\": 5}", "", "t", _now, _now)
	server.accounts.add_revision("daily", "{\"challenges\": [{}]}", "", "t", _now, _now, 1)
	server.content.load_published()
	check(server.content.bank_id == good and server.daily.published.size() == 1, "A broken revision is passed over for the one before")
	var restored := _do("questions_restore", {"id": 0})
	check(server.content.bank_id == 0 and restored.id > good and server.classroom._bank.questions(&"dsa").size() > 0, "Back to the packaged questions")
	server.content.load_published()
	check_eq(server.content.bank_id, 0, "which stays so at the next start")
	var fewer := server.content.packaged().duplicate(true)
	(fewer.db.questions as Array).pop_back()
	var counted := server.content.changes(fewer)
	check(counted.removed == 1 and counted.changed + counted.added + counted.hidden == 0, "A question missing from another bank is counted as gone")
	check(_do("questions_restore", {"id": good}).id > restored.id and server.classroom._bank.questions(&"dsa").is_empty(), "An older revision can be published again")
	check_eq(_do("questions_restore", {"id": 12345}).status, 404, "but not one that does not exist")


func _texts() -> Array:
	var out: Array = []
	for subject in QuestionBank.SUBJECTS:
		out.append_array(server.classroom._bank.questions(subject).map(func(q: ClassQuestion) -> String: return q.text))
	return out
