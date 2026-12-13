class_name ClassSchedule
extends Resource
## Legacy subjects for the read-only grade book.
@export var subjects: Array[ClassSubject] = []
## The subject of each weekday in Godot's order: 0 is Sunday, 6 is Saturday.
@export var day_subjects: Array[StringName] = []
## The day that mixes every taught subject.
@export var review_subject: StringName = &"review"
@export var uit_subject: StringName = &"uit"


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
	result.append_array([&"student", &"science", &"viet", &"world"])
	return result
