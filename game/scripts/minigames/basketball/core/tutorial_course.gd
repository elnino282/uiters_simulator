class_name TutorialCourse
extends Resource
## The lessons of Học chơi (G8T-5, PD-065) in order, in chapters (tutorial_course.tres). Read-only at runtime.

## Per chapter: its name and the line under it on the chapter screen.
@export var chapters: PackedStringArray = PackedStringArray()
@export var blurbs: PackedStringArray = PackedStringArray()
@export var lessons: Array[TutorialLesson] = []


func chapter_count() -> int:
	return chapters.size()


## The lessons of `chapter`, in order.
func lessons_of(chapter: int) -> Array[TutorialLesson]:
	var result: Array[TutorialLesson] = []
	for lesson in lessons:
		if lesson.chapter == chapter:
			result.append(lesson)
	return result
