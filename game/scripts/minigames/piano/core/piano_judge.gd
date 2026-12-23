class_name PianoJudge
extends RefCounted
## Judges one play of a chart (G7, PD-051). The caller gives the song time of every key press and of every frame;
## nothing here reads a clock. A press takes the nearest note of its lane that is still open: Perfect within
## `perfect_ms`, Good within `good_ms`. A note nobody hit `good_ms` after its time is a Miss. A press with no note
## in reach (a stray) breaks the combo, takes `stray_points` off the score and counts against the accuracy, so
## pressing every key all the time does not play the song. A stray tells whether it came too early or too late for the
## note it was nearest to (PX-03), so that the player reads what to change. Pure data, no nodes.

## A note was judged: PERFECT or GOOD by a press, MISS by time.
signal judged(index: int, grade: Grade)

enum Grade { PERFECT, GOOD, MISS, NONE }
## A stray press against the nearest note nobody hit; UNKNOWN when there is none near, or it is another lane's.
enum Timing { UNKNOWN, EARLY, LATE }

## How far a stray press looks for its note, in Good windows.
const TIMING_REACH := 3

var params: PianoParams
var perfect: int = 0
var good: int = 0
var miss: int = 0
## Presses that found no note.
var stray: int = 0
## Of the last stray press.
var stray_timing: Timing = Timing.UNKNOWN
var combo: int = 0
var max_combo: int = 0
var score: int = 0
var _notes: Array[Vector3i]
var _grades: PackedByteArray
## The first note not yet judged by time.
var _cursor: int = 0
## The notes whose key was pressed too early: index → true.
var _early: Dictionary[int, bool] = {}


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
		stray_timing = _timing(lane, at_ms)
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


## Whether the key of note `index` was pressed, but too early to hit it.
func was_early(index: int) -> bool:
	return _early.has(index)


## How a press of `lane` at `at_ms` that hit nothing stands to the nearest note nobody hit.
func _timing(lane: int, at_ms: int) -> Timing:
	var reach := params.good_ms * TIMING_REACH
	var from := _cursor
	while from > 0 and _notes[from - 1].x >= at_ms - reach:
		from -= 1
	var nearest := -1
	var nearest_error := reach + 1
	for index in range(from, _notes.size()):
		var note := _notes[index]
		if note.x - at_ms > reach:
			break
		var error := absi(note.x - at_ms)
		if _grades[index] == Grade.PERFECT or _grades[index] == Grade.GOOD \
				or error > nearest_error or (error == nearest_error and note.y != lane):
			continue
		nearest = index
		nearest_error = error
	if nearest < 0 or _notes[nearest].y != lane:
		return Timing.UNKNOWN
	if _notes[nearest].x < at_ms:
		return Timing.LATE
	_early[nearest] = true
	return Timing.EARLY


func accuracy() -> float:
	return PianoRules.accuracy(perfect, good, _notes.size(), stray, params)


## The play as a dictionary for the result screen and the server.
func summary() -> Dictionary:
	return {"total": _notes.size(), "perfect": perfect, "good": good, "miss": miss, "stray": stray, "max_combo": max_combo,
			"score": score, "accuracy": accuracy()}
