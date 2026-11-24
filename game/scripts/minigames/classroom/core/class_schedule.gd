class_name ClassSchedule
extends Resource
## The subject of each weekday (PD-067, CLASSROOM.md §2), read-only at runtime:
## data/minigames/classroom/class_schedule.tres. The day turns over at midnight Vietnam time (UTC+7, no daylight
## saving). A lesson mixes the day's subject with UIT life questions; on the review day it mixes every taught subject.

const VN_OFFSET_S := 7 * 3600

@export var subjects: Array[ClassSubject] = []
## The subject of each weekday in Godot's order: 0 is Sunday, 6 is Saturday.
@export var day_subjects: Array[StringName] = []
## The day that mixes every taught subject.
@export var review_subject: StringName = &"review"
@export var uit_subject: StringName = &"uit"
## UIT life questions in a lesson, and in a review lesson.
@export var uit_questions: int = 3
@export var review_uit_questions: int = 5


## The weekday (0 Sunday … 6 Saturday) in Vietnam at Unix time `unix_s`.
static func vn_weekday(unix_s: int) -> int:
	return Time.get_datetime_dict_from_unix_time(unix_s + VN_OFFSET_S).weekday


## The subject taught in Vietnam at Unix time `unix_s`.
func subject_on(unix_s: int) -> StringName:
	return day_subjects[vn_weekday(unix_s)]


func subject(id: StringName) -> ClassSubject:
	for entry in subjects:
		if entry.subject_id == id:
			return entry
	return null


## The subjects with a weekday of their own, in week order from Monday.
func taught_subjects() -> Array[StringName]:
	var result: Array[StringName] = []
	for day in range(1, 8):
		var id := day_subjects[day % 7]
		if id != review_subject and not result.has(id):
			result.append(id)
	return result


## Every subject that has a questions file: the taught ones and UIT life.
func bank_subjects() -> Array[StringName]:
	var result := taught_subjects()
	result.append(uit_subject)
	return result


## How a lesson of `size` questions on `id` is drawn: [subjects pooled together, how many], subject questions first.
func pools(id: StringName, size: int) -> Array:
	var uit := review_uit_questions if id == review_subject else uit_questions
	var main: Array[StringName] = [id]
	if id == review_subject:
		main = taught_subjects()
	var uit_pool: Array[StringName] = [uit_subject]
	return [[main, size - uit], [uit_pool, uit]]
