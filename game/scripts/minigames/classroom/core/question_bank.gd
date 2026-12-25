class_name QuestionBank
extends RefCounted
## Each five-question stretch samples every category once.
const FORMAT := 2
const CATEGORIES := ["tech", "student", "science", "viet", "world"]
const PRACTICE := "res://data/minigames/classroom/practice/"
const DIR := "res://data/minigames/classroom/questions/"
## What fits the projector frame of the HUD (characters).
const MAX_TEXT := 140
const MAX_CHOICE := 48
const MAX_WHY := 80
## The demo lesson (--class-demo): { "format": 2, "questions": ["q_uit_004", …] }, the IDs in order.
const DEMO_PATH := "res://data/minigames/classroom/demo_lesson.json"
## A clip question also has "clip" (ProjectorClip), and its right answer is the one the clip gives.
const CLIP := &"clip"
const KINDS: Array[StringName] = [&"text", CLIP]
## The subjects of the competitive bank, each with its file questions/<subject>.json (tools/check_questions.py reads
## this list).
const SUBJECTS: Array[StringName] = [&"prog", &"dsa", &"net", &"db", &"os", &"ai", &"uit", &"student", &"science", &"viet", &"world"]

## Subject → its questions, in file order.
var _slots: Dictionary = {}
var _questions: Dictionary[StringName, Array] = {}


## The questions of `subject` in `text`, or an empty array when the text breaks any rule: format 2, the subject
## named, at least one question, IDs q_<subject>_NNN without repeats, a known kind, a text and four different
## answers within the HUD's limits, and an answer index 0..3.
static func parse(text: String, subject: StringName) -> Array[ClassQuestion]:
	var result: Array[ClassQuestion] = []
	var shown: Variant = _shown(text, subject)
	if shown != null:
		result.assign(shown)
	return result


## parse() that tells a broken text (null) from one whose questions are all hidden (an empty array). A question with
## `hidden` true (the admin page, PD-125) is checked like the others and left out.
static func _shown(text: String, subject: StringName) -> Variant:
	var result: Array[ClassQuestion] = []
	var json := JSON.new()  # JSON.parse_string logs an engine error for text that is not JSON
	if json.parse(text) != OK:
		return null
	var data: Variant = json.data
	if not data is Dictionary or not _is_format(data.get("format")) or str(data.get("subject", "")) != String(subject) \
			or not data.get("questions") is Array or (data.questions as Array).is_empty():
		return null
	var prefix := "[a-z]+" if subject == &"practice" else String(subject)
	var id_pattern := RegEx.create_from_string("^q_%s_[0-9]{3}$" % prefix)
	var ids := {}
	for entry: Variant in data.questions:
		var question := _question(entry, subject, id_pattern)
		if question == null or ids.has(question.id):
			return null
		ids[question.id] = true
		if not (entry.get("hidden") is bool and entry.hidden):
			result.append(question)
	return result


## The bank of `subjects`, or null when a file is missing or breaks a rule.
static func load_bank(subjects: Array[StringName]) -> QuestionBank:
	var texts: Dictionary[StringName, String] = {}
	for subject in subjects:
		var path := (PRACTICE if subject == &"practice" else DIR) + String(subject) + ".json"
		if not FileAccess.file_exists(path):
			return null
		texts[subject] = FileAccess.get_file_as_string(path)
	return from_texts(texts)


## The bank of `texts` (subject → what its file holds), or null when one breaks a rule or a slot (difficulty and
## category) has no question. A subject may have none left when all of its questions are hidden.
static func from_texts(texts: Dictionary[StringName, String]) -> QuestionBank:
	var bank := QuestionBank.new()
	for subject in texts:
		var questions: Variant = _shown(texts[subject], subject)
		if questions == null:
			return null
		bank._questions[subject] = questions
		for question: ClassQuestion in questions:
			var key := "%d/%s" % [question.difficulty, question.category]
			bank._slots.get_or_add(key, []).append(question)
	if bank._slots.size() != 75:
		return null
	return bank


func questions(subject: StringName) -> Array[ClassQuestion]:
	var result: Array[ClassQuestion] = []
	result.assign(_questions.get(subject, []))
	return result


## The demo lesson's questions in order; empty when the file is missing or names a question the bank does not have.
func demo_lesson(path: String = DEMO_PATH) -> Array[ClassQuestion]:
	var result: Array[ClassQuestion] = []
	var by_id := {}
	for list: Array in _questions.values():
		for question: ClassQuestion in list:
			by_id[String(question.id)] = question
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not data is Dictionary or not _is_format(data.get("format")) or not data.get("questions") is Array:
		return result
	for id: Variant in data.questions:
		if not by_id.has(str(id)):
			result.clear()
			return result
		result.append(by_id[str(id)])
	return result


func draw(rng: RandomNumberGenerator, seen: Dictionary) -> Array[ClassQuestion]:
	var result: Array[ClassQuestion] = []
	for stage in 3:
		var categories := CATEGORIES.duplicate()
		for offset in 5:
			var category: String = categories.pop_at(rng.randi_range(0, categories.size() - 1))
			var slot: Array = _slots["%d/%s" % [result.size() + 1, category]]
			var fresh := slot.filter(func(q: ClassQuestion) -> bool: return not seen.has(q.id))
			if fresh.is_empty():
				for q: ClassQuestion in slot:
					seen.erase(q.id)
				fresh = slot
			var pick: ClassQuestion = fresh[rng.randi_range(0, fresh.size() - 1)]
			seen[pick.id] = true
			result.append(pick.shuffled(rng))
	return result


## Three different final categories left after question 15, even in a minimum-size bank.
func playoffs(rng: RandomNumberGenerator, last: ClassQuestion) -> Array[ClassQuestion]:
	var result: Array[ClassQuestion] = []
	var categories := CATEGORIES.duplicate()
	categories.erase(String(last.category))
	for i in ClassRules.PLAYOFF_LIMIT:
		var category: String = categories.pop_at(rng.randi_range(0, categories.size() - 1))
		var slot: Array = _slots["15/%s" % category]
		var pick: ClassQuestion = slot[rng.randi_range(0, slot.size() - 1)]
		result.append(pick.shuffled(rng))
	return result


static func _is_format(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and int(value) == FORMAT


static func _question(entry: Variant, subject: StringName, id_pattern: RegEx) -> ClassQuestion:
	if not entry is Dictionary:
		return null
	var choices: Variant = entry.get("choices")
	var answer: Variant = entry.get("answer")
	if not choices is Array or (choices as Array).size() != ClassQuestion.CHOICES \
			or typeof(answer) not in [TYPE_INT, TYPE_FLOAT] or float(answer) != floorf(float(answer)) \
			or int(answer) < 0 or int(answer) >= ClassQuestion.CHOICES:
		return null
	var question := ClassQuestion.new()
	question.id = StringName(str(entry.get("id", "")))
	question.subject = subject
	question.text = str(entry.get("text", "")).strip_edges()
	question.kind = StringName(str(entry.get("kind", "")))
	question.why = str(entry.get("why", "")).strip_edges()
	question.note = str(entry.get("note", ""))
	var level: Variant = entry.get("difficulty")
	if typeof(level) not in [TYPE_INT, TYPE_FLOAT] or level != int(level) or level < 1 or level > 15:
		return null
	if not CATEGORIES.has(entry.get("category")) or question.why.is_empty() or "\n" in question.why:
		return null
	question.category = StringName(entry.category)
	question.difficulty = int(level)
	question.answer = int(answer)
	for choice: Variant in choices:
		var line := str(choice).strip_edges() if choice is String else ""
		if line.is_empty() or line.length() > MAX_CHOICE or question.choices.has(line):
			return null
		question.choices.append(line)
	if id_pattern.search(String(question.id)) == null or not KINDS.has(question.kind) \
			or question.text.is_empty() or question.text.length() > MAX_TEXT or question.why.length() > MAX_WHY:
		return null
	if question.kind == CLIP:
		var clip: Variant = entry.get("clip")
		if not ProjectorClip.is_valid(clip) or question.choices[question.answer] != ProjectorClip.answer(clip):
			return null
		question.clip = clip
	return question
