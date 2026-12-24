class_name AdminRules
extends RefCounted
## What the admin page may save (PD-125): the checks of a classroom question, of the whole question bank, of a daily
## challenge and of the whole pool. Static and pure. Each check returns every error at once, as sentences the owner
## reads; QuestionBank.from_texts and DailyRules stay the rules of the game itself. ServerContent also checks a saved
## revision with them when the server starts.

const REASON_MAX := 200
const NOTE_MAX := 120
const MAX_HOURS := 24 * 365
## Fewer questions than this in a slot repeat soon.
const SLOT_WISH := 3
const CATEGORY_NAMES := {"tech": "Công nghệ", "student": "Sinh viên", "science": "Khoa học", "viet": "Việt Nam", "world": "Thế giới"}
## The longest text the challenge card is known to hold (the packaged pool's longest).
const CHALLENGE_TEXT_MAX := 52
const MIN_REWARD := 1
const MAX_REWARD := 10
## Fewer games than a day has challenges would repeat one within the day.
const MIN_GAMES := DailyRules.PER_DAY
const MAX_CHALLENGES := 60
## Game → what its rounds can count → the most one round can reach (the games' own limits; goals and points of a timed
## match have none, so theirs are what a good player reaches).
const METRICS := {
	"basketball_shootout": {"rounds": 5, "makes": ShootoutRules.MAX_ATTEMPTS, "best_streak": 30},
	"piano": {"rounds": 5, "accuracy": 100},
	"versus_npc": {"rounds": 5, "score": 30},
	"football_npc": {"rounds": 5, "score": 10},
	"classroom": {"completed": 1, "correct": 15},
	"pool_npc": {"rounds": 5, "score": 8},
	"pingpong_npc": {"rounds": 5, "score": 21},
	"badminton_npc": {"rounds": 5, "score": 15},
}
## The metrics where one round counts 1, so a target above 1 needs several.
const COUNTING := ["rounds", "completed"]


## Whether a value read from JSON is a whole number (JSON has only floats).
static func whole(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or (typeof(value) == TYPE_FLOAT and is_finite(value) and value == floorf(value)
			and absf(value) < 9.0e15)


## `value` with every whole float inside it as an int, so that JSON.stringify writes 5 and not 5.0.
static func tidy(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			return int(value) if whole(value) else value
		TYPE_ARRAY:
			return (value as Array).map(tidy)
		TYPE_DICTIONARY:
			var out := {}
			for key: Variant in value:
				out[key] = tidy(value[key])
			return out
	return value


## One line of what the owner typed: trimmed, without control characters.
static func line(value: Variant, limit: int) -> String:
	return str(value).strip_edges().replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_escapes().left(limit) \
			if value is String else ""


# --- questions ---

## The errors of one question ({text, choices, answer, why, category, difficulty, note}).
static func question_errors(entry: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	_check_text(out, entry.get("text"), "Câu hỏi", QuestionBank.MAX_TEXT)
	var choices: Variant = entry.get("choices")
	if not choices is Array or (choices as Array).size() != ClassQuestion.CHOICES:
		out.append("Cần đúng %d đáp án" % ClassQuestion.CHOICES)
	else:
		var seen := {}
		for index in ClassQuestion.CHOICES:
			_check_text(out, choices[index], "Đáp án %s" % "ABCD"[index], QuestionBank.MAX_CHOICE)
			seen[str(choices[index]).strip_edges()] = true
		if seen.size() != ClassQuestion.CHOICES:
			out.append("Bốn đáp án phải khác nhau")
	if not whole(entry.get("answer")) or int(entry.answer) < 0 or int(entry.answer) >= ClassQuestion.CHOICES:
		out.append("Chưa chọn đáp án đúng")
	_check_text(out, entry.get("why"), "Giải thích", QuestionBank.MAX_WHY)
	if not entry.get("category") is String or not QuestionBank.CATEGORIES.has(entry.category):
		out.append("Chưa chọn chủ đề")
	if not whole(entry.get("difficulty")) or int(entry.difficulty) < 1 or int(entry.difficulty) > 15:
		out.append("Độ khó phải từ 1 đến 15")
	return out


## The errors that keep a bank from being published. `subjects` is {subject: {format, subject, questions}};
## `practice` holds the prompts of the offline bank, whose answers every client has.
static func bank_errors(subjects: Dictionary, practice: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var prompts := {}
	for text: String in practice:
		prompts[prompt_key(text)] = "bộ luyện tập"
	for entry in shown_questions(subjects):
		var id := str(entry.get("id"))
		if str(entry.get("kind")) == "text":
			for error in question_errors(entry):
				out.append("%s: %s" % [id, error])
		var key := prompt_key(str(entry.get("text")))
		if prompts.has(key):
			out.append("%s: trùng câu hỏi với %s" % [id, prompts[key]])
		else:
			prompts[key] = id
	var counts := slots(subjects)
	for key: String in counts:
		if counts[key] == 0:
			out.append("%s chưa có câu nào" % slot_name(key))
	return out


## What the owner should know before publishing: slots with fewer than SLOT_WISH questions.
static func bank_warnings(subjects: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var counts := slots(subjects)
	for key: String in counts:
		if counts[key] > 0 and counts[key] < SLOT_WISH:
			out.append("%s chỉ có %d câu" % [slot_name(key), counts[key]])
	return out


## "difficulty/category" → how many questions are shown there, for all 75 slots.
static func slots(subjects: Dictionary) -> Dictionary:
	var out := {}
	for level in range(1, 16):
		for category: String in QuestionBank.CATEGORIES:
			out["%d/%s" % [level, category]] = 0
	for entry in shown_questions(subjects):
		var key := "%d/%s" % [int(entry.get("difficulty", 0)), str(entry.get("category"))]
		if out.has(key):
			out[key] += 1
	return out


static func slot_name(key: String) -> String:
	return "Độ khó %s, chủ đề %s" % [key.get_slice("/", 0), CATEGORY_NAMES.get(key.get_slice("/", 1), "?")]


static func shown_questions(subjects: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for subject: Variant in subjects:
		for entry: Dictionary in subjects[subject].questions:
			if not (entry.get("hidden") is bool and entry.hidden):
				out.append(entry)
	return out


## Two prompts with the same key are the same question (tools/check_questions.py compares them the same way).
static func prompt_key(text: String) -> String:
	return " ".join(text.to_lower().replace("\n", " ").replace("\t", " ").split(" ", false))


# --- daily challenges ---

## The errors of one challenge ({id, text, game, metric, target, total, min_accuracy, reward, enabled}).
static func challenge_errors(row: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	_check_text(out, row.get("text"), "Nội dung", CHALLENGE_TEXT_MAX)
	var most := most_of(str(row.get("game")), str(row.get("metric")), row.get("total") is bool and row.total)
	if most == 0:
		out.append("Trò chơi này không có cách tính đó")
	elif not whole(row.get("target")) or int(row.target) < 1 or int(row.target) > most:
		out.append("Mục tiêu phải từ 1 đến %d" % most)
	var floor_: Variant = row.get("min_accuracy", 0)
	if not whole(floor_) or int(floor_) < 0 or int(floor_) > 100 or (int(floor_) > 0 and str(row.get("game")) != "piano"):
		out.append("Độ chính xác tối thiểu chỉ dùng cho Piano, từ 0 đến 100")
	if not whole(row.get("reward")) or int(row.reward) < MIN_REWARD or int(row.reward) > MAX_REWARD:
		out.append("Điểm thưởng phải từ %d đến %d" % [MIN_REWARD, MAX_REWARD])
	if not row.get("enabled") is bool or not row.get("total") is bool:
		out.append("Thiếu trạng thái bật/tắt")
	return out


## The highest target of `metric` in `game`, 0 when that game does not count it. `total`: the day's rounds add up (`rounds`
## always does).
static func most_of(game: String, metric: String, total: bool) -> int:
	var most: int = (METRICS.get(game, {}) as Dictionary).get(metric, 0)
	if most == 0 or not total:
		return most
	return 5 if COUNTING.has(metric) else most * 3


## Game → metric → [the highest target in one round, the highest when the day's rounds add up].
static func most_table() -> Dictionary:
	var out := {}
	for game: String in METRICS:
		out[game] = {}
		for metric: String in METRICS[game]:
			out[game][metric] = [most_of(game, metric, false), most_of(game, metric, true)]
	return out


static func challenge_warnings(row: Dictionary) -> PackedStringArray:
	var numbers := RegEx.create_from_string("[0-9]+").search_all(str(row.text)).map(
			func(found: RegExMatch) -> int: return int(found.get_string()))
	if (int(row.target) > 1 or not COUNTING.has(row.metric)) and not numbers.has(int(row.target)):
		return PackedStringArray(["Câu chữ không nhắc mục tiêu %d" % int(row.target)])
	return PackedStringArray()


static func pool_errors(rows: Array) -> PackedStringArray:
	var out := PackedStringArray()
	if rows.size() > MAX_CHALLENGES:
		out.append("Tối đa %d thử thách" % MAX_CHALLENGES)
	var games := {}
	var ids := {}
	for row: Variant in rows:
		if not row is Dictionary:
			return PackedStringArray(["Dữ liệu thử thách không đọc được"])
		for error in challenge_errors(row):
			out.append("%s: %s" % [str(row.get("text", row.get("id", "?"))).left(40), error])
		if ids.has(row.get("id")):
			out.append("Mã %s bị lặp" % str(row.get("id")))
		ids[row.get("id")] = true
		if row.get("enabled") is bool and row.enabled:
			games[row.get("game")] = true
	if games.size() < MIN_GAMES:
		out.append("Cần bật thử thách của ít nhất %d trò chơi khác nhau" % MIN_GAMES)
	return out


## The enabled rows as challenges, in order.
static func challenges(rows: Array) -> Array[DailyChallenge]:
	var out: Array[DailyChallenge] = []
	for row: Dictionary in rows:
		if row.enabled != true:
			continue
		var challenge := DailyChallenge.new()
		challenge.challenge_id = StringName(str(row.id))
		challenge.text = str(row.text)
		challenge.game = str(row.game)
		challenge.metric = StringName(str(row.metric))
		challenge.target = int(row.target)
		challenge.total = bool(row.total)
		challenge.min_accuracy = int(row.min_accuracy)
		challenge.reward = int(row.reward)
		out.append(challenge)
	return out


static func challenge_row(challenge: DailyChallenge) -> Dictionary:
	return {"id": String(challenge.challenge_id), "text": challenge.text, "game": challenge.game,
			"metric": String(challenge.metric), "target": challenge.target, "total": challenge.total,
			"min_accuracy": challenge.min_accuracy, "reward": challenge.reward, "enabled": true}


static func _check_text(out: PackedStringArray, value: Variant, name: String, limit: int) -> void:
	var text := str(value).strip_edges() if value is String else ""
	if text.is_empty():
		out.append("%s đang để trống" % name)
	elif text.length() > limit:
		out.append("%s dài %d ký tự, tối đa %d" % [name, text.length(), limit])
	elif text.contains("\n"):
		out.append("%s phải nằm trên một dòng" % name)
