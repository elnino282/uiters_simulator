class_name QuestionBank
extends RefCounted
## The questions of the classroom minigame (PD-067): one JSON file per subject,
## data/minigames/classroom/questions/<subject>.json, format 1, checked in CI by tools/check_questions.py with the
## same rules as `parse`. Draws the questions of a lesson, preferring ones the class has not seen, with each
## question's answers in a new order. Read-only data, no nodes.
##
## { "format": 1, "subject": "net", "questions": [ { "id": "q_net_001", "kind": "text", "text": "…",
##   "choices": ["…", "…", "…", "…"], "answer": 2, "why": "…", "note": "…" } ] }

const FORMAT := 1
const DIR := "res://data/minigames/classroom/questions/"
## What fits the projector frame of the HUD (characters).
const MAX_TEXT := 140
const MAX_CHOICE := 48
const MAX_WHY := 80
## The demo lesson (--class-demo): { "format": 1, "questions": ["q_uit_004", …] }, the IDs in order.
const DEMO_PATH := "res://data/minigames/classroom/demo_lesson.json"
## A clip question also has "clip" (ProjectorClip), and its right answer is the one the clip gives.
const CLIP := &"clip"
const KINDS: Array[StringName] = [&"text", CLIP]

## Subject → its questions, in file order.
var _questions: Dictionary[StringName, Array] = {}


## The questions of `subject` in `text`, or an empty array when the text breaks any rule: format 1, the subject
## named, at least one question, IDs q_<subject>_NNN without repeats, a known kind, a text and four different
## answers within the HUD's limits, and an answer index 0..3.
static func parse(text: String, subject: StringName) -> Array[ClassQuestion]:
	var result: Array[ClassQuestion] = []
	var json := JSON.new()  # JSON.parse_string logs an engine error for text that is not JSON
	if json.parse(text) != OK:
		return result
	var data: Variant = json.data
	if not data is Dictionary or int(data.get("format", 0)) != FORMAT or str(data.get("subject", "")) != String(subject) \
			or not data.get("questions") is Array or (data.questions as Array).is_empty():
		return result
	var id_pattern := RegEx.create_from_string("^q_%s_[0-9]{3}$" % subject)
	var ids := {}
	for entry: Variant in data.questions:
		var question := _question(entry, subject, id_pattern)
		if question == null or ids.has(question.id):
			result.clear()
			return result
		ids[question.id] = true
		result.append(question)
	return result


## The bank of `subjects`, or null when a file is missing or breaks a rule.
static func load_bank(subjects: Array[StringName]) -> QuestionBank:
	var bank := QuestionBank.new()
	for subject in subjects:
		var path := DIR + String(subject) + ".json"
		if not FileAccess.file_exists(path):
			return null
		var questions := parse(FileAccess.get_file_as_string(path), subject)
		if questions.is_empty():
			return null
		bank._questions[subject] = questions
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
	if not data is Dictionary or int(data.get("format", 0)) != FORMAT or not data.get("questions") is Array:
		return result
	for id: Variant in data.questions:
		if not by_id.has(str(id)):
			result.clear()
			return result
		result.append(by_id[str(id)])
	return result


## Up to `count` questions from the pooled `subjects`, none from `taken` (ID → true, filled in as they are drawn):
## first ones not in `seen` (ID → true), then seen ones, each pick random and each question's answers reordered.
func draw(subjects: Array[StringName], count: int, rng: RandomNumberGenerator, seen: Dictionary, taken: Dictionary) -> Array[ClassQuestion]:
	var fresh: Array[ClassQuestion] = []
	var stale: Array[ClassQuestion] = []
	for subject in subjects:
		for question: ClassQuestion in _questions.get(subject, []):
			if not taken.has(question.id):
				(stale if seen.has(question.id) else fresh).append(question)
	var result: Array[ClassQuestion] = []
	for pool in [fresh, stale]:
		while result.size() < count and not pool.is_empty():
			var question: ClassQuestion = pool.pop_at(rng.randi_range(0, pool.size() - 1))
			taken[question.id] = true
			result.append(question.shuffled(rng))
	return result


## The `size` questions of a lesson on `subject` (ClassSchedule.pools), in a random order. A pool short of questions
## is made up from the other taught subjects, then from UIT life, so a lesson is short only when the whole bank is.
func lesson(schedule: ClassSchedule, subject: StringName, size: int, rng: RandomNumberGenerator, seen: Dictionary) -> Array[ClassQuestion]:
	var taken := {}
	var result: Array[ClassQuestion] = []
	for pool: Array in schedule.pools(subject, size):
		result.append_array(draw(pool[0], pool[1], rng, seen, taken))
	var everything: Array[StringName] = []
	everything.assign(_questions.keys())
	for pool: Array[StringName] in [schedule.taught_subjects(), everything]:
		result.append_array(draw(pool, size - result.size(), rng, seen, taken))
	for i in range(result.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := result[i]
		result[i] = result[j]
		result[j] = swap
	return result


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
