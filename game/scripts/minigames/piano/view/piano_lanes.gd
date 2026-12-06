class_name PianoLanes
extends Control
## The seven lanes of the piano screen (Figma 16:63, half scale): notes fall to the red judge line, a pressed lane
## lights up under the line and a hit note flashes on it. A view only: the screen sets the notes, the judge and the
## song time each frame, and this draws them on whole pixels.

const BACKGROUND := Color("3f3f55")
const PANEL := Color("eee5cf")
const INK := Color("222034")
const NOTE := Color("e5ac69")
const LINE := Color("c46c56")
const MISSED := Color("987051")
## Lane stripe opacity, alternating (Figma: 12 % and 6 %).
const STRIPES: PackedFloat32Array = [0.12, 0.06]
const LANE_WIDTH := 38.0
const LANE_STEP := 40.0
const NOTE_SIZE := Vector2(32, 10)
## Top of the judge line, and its height.
const LINE_Y := 205.0
const LINE_HEIGHT := 3.0
## How long a hit note stays lit on the line (milliseconds).
const FLASH_MS := 140

var notes: Array[Vector3i] = []
## Notes of a Song tấu partner: drawn dim, until they reach the line.
var others: Array[Vector3i] = []
var judge: PianoJudge
var fall_ms: int = 1600
var song_ms: int = 0:
	set(value):
		song_ms = value
		queue_redraw()
## Lanes held down now.
var held: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0, 0, 0])
## Lane → song time of its last hit (for the flash).
var _hit_at: PackedInt32Array = PackedInt32Array([-99999, -99999, -99999, -99999, -99999, -99999, -99999])
## The first note that may still be on screen.
var _first: int = 0


func reset(chart_notes: Array[Vector3i], piano_judge: PianoJudge, fall: int) -> void:
	notes = chart_notes
	others = []
	judge = piano_judge
	fall_ms = fall
	_first = 0
	_hit_at.fill(-99999)
	held.fill(0)
	queue_redraw()


func set_held(lane: int, on: bool) -> void:
	held[lane] = 1 if on else 0
	queue_redraw()


func flash(lane: int) -> void:
	_hit_at[lane] = song_ms
	queue_redraw()


## Top-left of a note of `lane` whose time is `at_ms`, at song time `song_ms`.
func note_position(lane: int, at_ms: int) -> Vector2:
	var y := LINE_Y + LINE_HEIGHT / 2.0 - NOTE_SIZE.y / 2.0 - float(at_ms - song_ms) * LINE_Y / fall_ms
	return Vector2(1.0 + lane * LANE_STEP + (LANE_WIDTH - NOTE_SIZE.x) / 2.0, roundf(y))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	for lane in PianoChart.LANES:
		draw_rect(Rect2(1.0 + lane * LANE_STEP, 0, LANE_WIDTH, size.y), Color(PANEL, STRIPES[lane % 2]))
		if held[lane] == 1:
			draw_rect(Rect2(1.0 + lane * LANE_STEP, LINE_Y, LANE_WIDTH, size.y - LINE_Y), Color(NOTE, 0.35))
	draw_rect(Rect2(0, LINE_Y, size.x, LINE_HEIGHT), LINE)
	for note in others:
		var at := note_position(note.y, note.x)
		if note.x >= song_ms and at.y >= -NOTE_SIZE.y:
			draw_rect(Rect2(at, NOTE_SIZE), Color(INK, 0.5))
			draw_rect(Rect2(at + Vector2.ONE, NOTE_SIZE - Vector2(2, 2)), Color(NOTE, 0.3))
	if judge != null:
		while _first < notes.size() and note_position(notes[_first].y, notes[_first].x).y > size.y:
			_first += 1
		for index in range(_first, notes.size()):
			var note := notes[index]
			var at := note_position(note.y, note.x)
			if at.y < -NOTE_SIZE.y:
				break
			var grade := judge.grade_of(index)
			if grade == PianoJudge.Grade.PERFECT or grade == PianoJudge.Grade.GOOD:
				continue
			_draw_note(at, MISSED if grade == PianoJudge.Grade.MISS else NOTE)
	for lane in PianoChart.LANES:
		if song_ms - _hit_at[lane] <= FLASH_MS:
			_draw_note(Vector2(1.0 + lane * LANE_STEP + (LANE_WIDTH - NOTE_SIZE.x) / 2.0, LINE_Y + LINE_HEIGHT / 2.0 - NOTE_SIZE.y / 2.0), PANEL)


func _draw_note(at: Vector2, colour: Color) -> void:
	draw_rect(Rect2(at, NOTE_SIZE), INK)
	draw_rect(Rect2(at + Vector2.ONE, NOTE_SIZE - Vector2(2, 2)), colour)
