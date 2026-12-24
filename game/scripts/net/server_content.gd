class_name ServerContent
extends RefCounted
## What the owner publishes without a deploy (PD-125): the classroom questions and the pool of the daily challenges, as
## rows of `content_revisions`. load_published() runs at every server start, whether the admin page is on or not, so that
## switching the page off never takes the players back to older content. The newest revision that passes the game's own
## rules counts; without one the packaged files do. ServerAdmin calls the rest and writes the audit in the same
## transaction (AccountStore.audited).
## Questions: one draft, saved one question at a time, checked and published as a whole; the next lesson uses it. A
## revision with an empty body means the packaged bank. A question is hidden, never deleted, and its ID is never given to
## another one. Daily challenges: saved as a whole, in force from the next Vietnam day, so that today's three (and what
## they already paid) never change under a player.

const QUESTIONS := "questions"
const DAILY := "daily"
## How many revisions the page lists and a start looks back over.
const PUBLISHED_KEPT := 20
const MANY := 1000
## `meta` key of the highest question number given per subject and of the number of challenges made here.
const NUMBERS_KEY := "content_numbers"

var accounts: AccountStore
var classroom: ServerClassroom
var daily: ServerDaily
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## The revision the lessons use (0: the packaged bank).
var bank_id: int = 0
## The questions in use: {subject: {format, subject, questions: [entry]}}.
var _bank: Dictionary = {}
var _packaged: Dictionary = {}


func _init(store: AccountStore, server_classroom: ServerClassroom, server_daily: ServerDaily) -> void:
	accounts = store
	classroom = server_classroom
	daily = server_daily


func load_published() -> void:
	_bank = packaged()
	bank_id = 0
	for row: Dictionary in accounts.revisions(QUESTIONS, PUBLISHED_KEPT, true):
		if str(row.body_json).is_empty():
			break
		var subjects: Variant = read_bank(str(row.body_json))
		var bank := QuestionBank.from_texts(texts(subjects)) if subjects != null else null
		if bank != null:
			_bank = subjects
			bank_id = int(row.id)
			classroom.set_bank(bank)
			break
		push_error("ServerContent: question revision %d does not load; trying the one before" % int(row.id))
	_load_daily()
	print("ServerContent: questions %s, %d published challenge pool(s)" % [
			"packaged" if bank_id == 0 else "revision %d" % bank_id, daily.published.size()])


## The pools from the one in force today on, oldest first.
func _load_daily() -> void:
	var today := DailyRules.day_of(int(clock.call()))
	var found: Array[Dictionary] = []
	for row: Dictionary in accounts.revisions(DAILY, MANY):
		if not found.is_empty() and int(found[0].day) == int(row.effective_day):
			continue  # saved again the same day: the newer one counts
		var rows: Variant = read_rows(str(accounts.revision(int(row.id)).get("body_json", "")))
		if rows == null:
			push_error("ServerContent: challenge revision %d does not load; skipped" % int(row.id))
			continue
		found.push_front({"id": int(row.id), "day": int(row.effective_day), "pool": AdminRules.challenges(rows)})
		if int(row.effective_day) <= today:
			break
	daily.published = found


# --- questions ---

## The bank that ships with the server.
func packaged() -> Dictionary:
	if _packaged.is_empty():
		for subject in QuestionBank.SUBJECTS:
			_packaged[String(subject)] = AdminRules.tidy(JSON.parse_string(
					FileAccess.get_file_as_string(QuestionBank.DIR + String(subject) + ".json")))
	return _packaged


## {subjects, draft: whether it is the draft's} of what the editor shows: the draft, else the bank in use.
func editing() -> Dictionary:
	var draft := accounts.draft(QUESTIONS)
	var subjects: Variant = read_bank(str(draft.body_json)) if not draft.is_empty() else null
	return {"subjects": subjects, "draft": true} if subjects != null else {"subjects": _bank, "draft": false}


func question(id: String) -> Dictionary:
	return _find(editing().subjects, id)


## Work for AccountStore.audited: puts `entry` ({subject, text, choices, answer, why, category, difficulty, note}, already
## checked) in the draft, as a new question when `id` is "". `result.id` is its ID.
func save_question(id: String, entry: Dictionary, actor: String, result: Dictionary) -> bool:
	var subjects: Dictionary = (editing().subjects as Dictionary).duplicate(true)
	var row := _find(subjects, id)
	if id.is_empty():
		var number := _next_number(str(entry.subject), subjects)
		if number > 999:
			return false
		row = {"id": "q_%s_%03d" % [entry.subject, number], "kind": "text"}
		(subjects[entry.subject].questions as Array).append(row)
	if row.is_empty() or str(row.kind) != "text":
		return false
	row.merge(entry_fields(entry), true)
	if str(row.note).is_empty():
		row.erase("note")
	result.id = row.id
	return _write_draft(subjects, actor)


## What save_question() writes of `entry`.
static func entry_fields(entry: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["text", "choices", "answer", "why", "category", "difficulty", "note"]:
		out[key] = entry[key]
	return out


## Work for AccountStore.audited: hides or shows question `id` in the draft.
func hide_question(id: String, hidden: bool, actor: String) -> bool:
	var subjects: Dictionary = (editing().subjects as Dictionary).duplicate(true)
	var row := _find(subjects, id)
	if row.is_empty():
		return false
	row.erase("hidden")
	if hidden:
		row["hidden"] = true
	return _write_draft(subjects, actor)


## Work for AccountStore.audited: makes question `id` in the draft what it is in the bank in use: as it is there, gone when
## it is not there, back when the draft lacks it.
func revert_question(id: String, actor: String) -> bool:
	var subjects: Dictionary = (editing().subjects as Dictionary).duplicate(true)
	var used := in_use(id)
	for subject: String in subjects:
		var list: Array = subjects[subject].questions
		var at := list.find_custom(func(entry: Dictionary) -> bool: return entry.id == id)
		if at >= 0 and used.is_empty():
			list.remove_at(at)
		elif at >= 0:
			list[at] = used.duplicate(true)
		elif not _find({subject: _bank[subject]}, id).is_empty():
			list.append(used.duplicate(true))
	return _write_draft(subjects, actor)


## The question as the lessons have it, or {}.
func in_use(id: String) -> Dictionary:
	return _find(_bank, id)


## What keeps `subjects` from being published, the game's own check last.
func bank_problems(subjects: Dictionary) -> PackedStringArray:
	var practice: Array = []
	for question in QuestionBank.parse(FileAccess.get_file_as_string(QuestionBank.PRACTICE + "practice.json"), &"practice"):
		practice.append(question.text)
	var out := AdminRules.bank_errors(subjects, practice)
	if practice.is_empty():
		out.append("Không đọc được bộ luyện tập để so câu trùng")
	if out.is_empty() and QuestionBank.from_texts(texts(subjects)) == null:
		out.append("Bộ câu hỏi không nạp được vào game")
	return out


## Work for AccountStore.audited: publishes `subjects` ({}: the packaged bank) as a new revision and drops the draft.
## use_bank() puts it in the game once the transaction is saved.
func publish_bank(subjects: Dictionary, note: String, actor: String, result: Dictionary) -> bool:
	var now := int(clock.call())
	result.id = accounts.add_revision(QUESTIONS, JSON.stringify(subjects) if not subjects.is_empty() else "", note, actor, now, now)
	return result.id > 0 and accounts.drop_draft(QUESTIONS)


func use_bank(id: int, subjects: Dictionary) -> void:
	_bank = subjects if not subjects.is_empty() else packaged()
	bank_id = id if not subjects.is_empty() else 0
	classroom.set_bank(QuestionBank.from_texts(texts(_bank)))


## The questions that differ between the bank in use and `subjects`: [{id, kinds, before, after}]. `kinds` holds one or two
## of "added", "changed", "hidden", "shown" and "removed" (in the lessons now and not in `subjects` at all: an older
## revision, or a draft older than the packaged bank); `before` and `after` are the entries, {} where there is none.
func differences(subjects: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used := {}
	for subject: String in _bank:
		for entry: Dictionary in _bank[subject].questions:
			used[entry.id] = entry
	for subject: String in subjects:
		for entry: Dictionary in subjects[subject].questions:
			var old: Dictionary = used.get(entry.id, {})
			used.erase(entry.id)
			var kinds: Array[String] = []
			if old.is_empty():
				kinds.append("added")
			else:
				if (old.get("hidden") == true) != (entry.get("hidden") == true):
					kinds.append("hidden" if entry.get("hidden") == true else "shown")
				var a := old.duplicate()
				var b := entry.duplicate()
				a.erase("hidden")
				b.erase("hidden")
				if a != b:
					kinds.append("changed")
			if not kinds.is_empty():
				out.append({"id": entry.id, "kinds": kinds, "before": old, "after": entry})
	for entry: Dictionary in used.values():
		if entry.get("hidden") != true:
			out.append({"id": entry.id, "kinds": ["removed"], "before": entry, "after": {}})
	return out


## How many questions differ, by kind: {added, changed, hidden, shown, removed}.
func changes(subjects: Dictionary) -> Dictionary:
	var out := {"added": 0, "changed": 0, "hidden": 0, "shown": 0, "removed": 0}
	for row in differences(subjects):
		for kind: String in row.kinds:
			out[kind] += 1
	return out


## The bank of a stored body, or null when it is not one (every subject of the game, each with a list of objects).
static func read_bank(json: String) -> Variant:
	var data: Variant = JSON.parse_string(json) if not json.is_empty() else null
	if not data is Dictionary:
		return null
	var out := {}  # in the game's order; JSON.stringify sorted the keys
	for subject in QuestionBank.SUBJECTS:
		var file: Variant = data.get(String(subject))
		if not file is Dictionary or not file.get("questions") is Array \
				or not (file.questions as Array).all(func(entry: Variant) -> bool: return entry is Dictionary):
			return null
		out[String(subject)] = AdminRules.tidy(file)
	return out


static func texts(subjects: Dictionary) -> Dictionary[StringName, String]:
	var out: Dictionary[StringName, String] = {}
	for subject in QuestionBank.SUBJECTS:
		out[subject] = JSON.stringify(subjects[String(subject)])
	return out


static func _find(subjects: Dictionary, id: String) -> Dictionary:
	for subject: String in subjects:
		for entry: Dictionary in subjects[subject].questions:
			if entry.id == id:
				return entry
	return {}


## Keeps `subjects` as the draft; without a difference from the bank in use there is none.
func _write_draft(subjects: Dictionary, actor: String) -> bool:
	if differences(subjects).is_empty():
		return accounts.drop_draft(QUESTIONS)
	var body := JSON.stringify(subjects)
	var draft := accounts.draft(QUESTIONS)
	var now := int(clock.call())
	if draft.is_empty():
		return accounts.add_revision(QUESTIONS, body, "", actor, now, 0) > 0
	return accounts.set_draft(int(draft.id), body, now)


## The next question number of `subject`, above every one given before, in this bank, the packaged one or a draft since
## dropped.
func _next_number(subject: String, subjects: Dictionary) -> int:
	var highest := 0
	for list: Array in [subjects[subject].questions, packaged()[subject].questions]:
		for entry: Dictionary in list:
			highest = maxi(highest, int(str(entry.id).get_slice("_", 2)))
	return _take_number(subject, highest)


func _take_number(key: String, highest: int) -> int:
	var data: Variant = JSON.parse_string(accounts.meta_get(NUMBERS_KEY)) if not accounts.meta_get(NUMBERS_KEY).is_empty() else null
	var numbers: Dictionary = AdminRules.tidy(data) if data is Dictionary else {}
	var next := maxi(highest, int(numbers.get(key, 0))) + 1
	numbers[key] = next
	return next if accounts.meta_set(NUMBERS_KEY, JSON.stringify(numbers)) else 1000


# --- daily challenges ---

## The newest pool saved: {id (0: packaged), day (when it starts), rows}.
func daily_latest() -> Dictionary:
	for row: Dictionary in accounts.revisions(DAILY, PUBLISHED_KEPT, true):
		var rows: Variant = read_rows(str(row.body_json))
		if rows != null:
			return {"id": int(row.id), "day": int(row.effective_day), "rows": rows}
	return {"id": 0, "day": 0, "rows": packaged_rows()}


func packaged_rows() -> Array:
	return daily.pool.challenges.map(AdminRules.challenge_row)


## `rows` as the page sent them, ready to be checked and saved: what may not change after a challenge was made (game,
## metric, total, min_accuracy) comes from the known row of its ID, and an unknown ID is a new challenge ("new").
func merged_rows(rows: Array) -> Array:
	var known := {}
	for row: Dictionary in packaged_rows() + daily_history():
		known[row.id] = row
	var out: Array = []
	for value: Variant in rows:
		var row: Dictionary = AdminRules.tidy(value) if value is Dictionary else {}
		var clean := {"id": str(row.get("id", "")), "text": AdminRules.line(row.get("text"), 200), "target": row.get("target"),
				"reward": row.get("reward"), "enabled": row.get("enabled")}
		var fixed: Dictionary = known.get(clean.id, {})
		if fixed.is_empty():
			clean.id = "new:%d" % out.size()
			fixed = row
		clean.game = str(fixed.get("game", ""))
		clean.metric = str(fixed.get("metric", ""))
		clean.total = fixed.get("total", false)
		clean.min_accuracy = fixed.get("min_accuracy", 0)
		out.append(clean)
	return out


## Every challenge of the kept revisions, the newest version of each last.
func daily_history() -> Array:
	var out: Array = []
	for row: Dictionary in accounts.revisions(DAILY, PUBLISHED_KEPT, true):
		var rows: Variant = read_rows(str(row.body_json))
		if rows != null:
			out = rows + out
	return out


## Work for AccountStore.audited: saves `rows` (merged and checked) for the next Vietnam day on. use_daily() puts them in
## the game once the transaction is saved.
func save_daily(rows: Array, note: String, actor: String, result: Dictionary) -> bool:
	for row: Dictionary in rows:
		if str(row.id).begins_with("new:"):
			var number := _take_number("daily", 0)
			if number > 999:
				return false
			row.id = "daily_custom_%03d" % number
	var now := int(clock.call())
	result.day = DailyRules.day_of(now) + 1
	result.id = accounts.add_revision(DAILY, JSON.stringify({"challenges": rows}), note, actor, now, now, result.day)
	return result.id > 0


func use_daily() -> void:
	_load_daily()


## The `count` days from `first` on with `rows`: [{day, event, challenges: [{id, text, reward}]}].
func preview(rows: Array, first: int, count: int) -> Array:
	var pool := AdminRules.challenges(rows)
	var out: Array = []
	for day in range(first, first + count):
		var event := daily.active_event(DailyRules.day_start(day))
		out.append({"day": day, "event": event.display_name if event != null else "",
				"challenges": ServerDaily.pick_from(pool, day, event).map(func(challenge: DailyChallenge) -> Dictionary:
					return {"id": String(challenge.challenge_id), "text": challenge.text, "reward": challenge.reward})})
	return out


## The rows of a stored body, or null when they do not pass the checks.
static func read_rows(json: String) -> Variant:
	var data: Variant = JSON.parse_string(json) if not json.is_empty() else null
	if not data is Dictionary or not data.get("challenges") is Array:
		return null
	var rows: Array = AdminRules.tidy(data.challenges)
	return rows if AdminRules.pool_errors(rows).is_empty() else null
