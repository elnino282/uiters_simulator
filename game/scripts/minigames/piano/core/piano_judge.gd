class_name PianoJudge
extends RefCounted
## Judges one play of a chart (G7, PD-051). The caller gives the song time of every key press and of every frame;
## nothing here reads a clock. A press takes the nearest note of its lane that is still open: Perfect within
## `perfect_ms`, Good within `good_ms`. A note nobody hit `good_ms` after its time is a Miss. A press with no note
## in reach (a stray) breaks the combo, takes `stray_points` off the score and counts against the accuracy, so
## pressing every key all the time does not play the song. Pure data, no nodes.

## A note was judged: PERFECT or GOOD by a press, MISS by time.
signal judged(index: int, grade: Grade)

enum Grade { PERFECT, GOOD, MISS, NONE }

var params: PianoParams
var perfect: int = 0
var good: int = 0
var miss: int = 0
## Presses that found no note.
var stray: int = 0
var combo: int = 0
var max_combo: int = 0
var score: int = 0
var _notes: Array[Vector3i]
var _grades: PackedByteArray
## The first note not yet judged by time.
var _cursor: int = 0


func _init(notes: Array[Vector3i], piano_params: PianoParams) -> void:
	_notes = notes
	params = piano_params
	_grades.resize(notes.size())
	_grades.fill(Grade.NONE)


func total() -> int:
	return _notes.size()


func grade_of(index: int) -> Grade:
	return _grades[index] as Grade


func is_done() -> bool:
	return perfect + good + miss == _notes.size()


## A key of `lane` went down at song time `at_ms`. Returns the grade of the note it hit, or NONE.
func press(lane: int, at_ms: int) -> Grade:
	var best := -1
	var best_error := params.good_ms + 1
	for index in range(_cursor, _notes.size()):
		var note := _notes[index]
		if note.x - at_ms > params.good_ms:
			break
		if note.y != lane or _grades[index] != Grade.NONE:
			continue
		var error := absi(note.x - at_ms)
		if error < best_error:
			best = index
			best_error = error
	if best < 0:
		stray += 1
		combo = 0
		score = maxi(score - params.stray_points, 0)
		return Grade.NONE
	var grade := Grade.PERFECT if best_error <= params.perfect_ms else Grade.GOOD
	_grades[best] = grade
	combo += 1
	max_combo = maxi(max_combo, combo)
	if grade == Grade.PERFECT:
		perfect += 1
	else:
		good += 1
	score += PianoRules.hit_points(grade, combo, params)
	judged.emit(best, grade)
	return grade


## Song time moved to `at_ms`: notes out of reach become misses.
func advance(at_ms: int) -> void:
	while _cursor < _notes.size() and _notes[_cursor].x + params.good_ms < at_ms:
		if _grades[_cursor] == Grade.NONE:
			_grades[_cursor] = Grade.MISS
			miss += 1
			combo = 0
			judged.emit(_cursor, Grade.MISS)
		_cursor += 1


func accuracy() -> float:
	return PianoRules.accuracy(perfect, good, _notes.size(), stray, params)


## The play as a dictionary for the result screen and the server.
func summary() -> Dictionary:
	return {"total": _notes.size(), "perfect": perfect, "good": good, "miss": miss, "stray": stray, "max_combo": max_combo,
			"score": score, "accuracy": accuracy()}
