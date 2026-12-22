class_name PianoLanes
extends Control
## The four lanes of the piano screen: notes fall to the red judge line onto the keys drawn right under it. The left
## hand (D F) and the right hand (J K) have their own colour; a note carries its key's letter (not on touch screens). A
## pressed key lights up and a hit note flashes on the line. A Perfect one also sinks its key a pixel more and throws a
## few light pieces off the line, and the edge of the lanes gets brighter at a combo of 10, 25 and 50 (PX-41); all of
## it, and the screen's grade text, is drawn under the falling notes. With `reduced_motion` nothing sinks or flies.
## A view only: the screen sets the notes, the judge and the song time each frame, and this draws the notes between base
## pixels too, so that they fall evenly.

const BACKGROUND := Color("3f3f55")
const PANEL := Color("eee5cf")
const INK := Color("222034")
## The notes and held keys of the left and the right hand.
const HANDS: Array[Color] = [Color("e5ac69"), Color("a4bb72")]
const KEY_FACE := Color("eee5cf")
const WOOD := Color("674c3b")
const LETTERS: PackedStringArray = ["D", "F", "J", "K"]
const LINE := Color("c46c56")
const MISSED := Color("987051")
## Lane stripe opacity, alternating.
const STRIPES: PackedFloat32Array = [0.12, 0.06]
const LANE_WIDTH := 68.0
const LANE_STEP := 70.0
const NOTE_SIZE := Vector2(60, 18)
## Top of the judge line, and its height.
const LINE_Y := 262.0
const LINE_HEIGHT := 3.0
## How long a hit note stays lit on the line (milliseconds).
const FLASH_MS := 140
## How long a Perfect's key stays down and its pieces fly (milliseconds).
const PERFECT_MS := 320
## The light pieces of a Perfect: where each one lands from the middle of the lane, and how high it flies.
const PIECES: Array[Vector2] = [Vector2(-26, 14), Vector2(-10, 22), Vector2(9, 18), Vector2(27, 12)]
const PIECE_SIZE := Vector2(3, 3)
## The combos at which the edge gets brighter, and its colour from each on (never the paper around the lanes, in which
## it would be lost).
const EDGE_COMBOS: PackedInt32Array = [10, 25, 50]
const EDGE_COLOURS: Array[Color] = [Color("987051"), Color("c49a6c"), Color("e5ac69")]
## Narrower than the gap between the outer lanes' notes and the edge.
const EDGE_WIDTH := 3.0

var notes: Array[Vector3i] = []
## Notes of a Song tấu partner: drawn dim, until they reach the line.
var others: Array[Vector3i] = []
var judge: PianoJudge
## Whether notes and keys show their letters (a keyboard, not a touch screen).
var show_letters: bool = true:
	set(value):
		show_letters = value
		queue_redraw()
var fall_ms: int = 1600
var song_ms: float = 0.0:
	set(value):
		song_ms = value
		queue_redraw()
## Lanes held down now.
var held: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## Hits in a row now, for the edge.
var combo: int = 0
## Less motion (Cài đặt, "Giảm chuyển động"): no sinking key and no pieces; the edge, which does not move, stays.
var reduced_motion: bool = false
## Lane → song time of its last hit (for the flash).
var _hit_at: PackedInt32Array = PackedInt32Array([-99999, -99999, -99999, -99999])
## Lane → song time of its last Perfect.
var _perfect_at: PackedInt32Array = PackedInt32Array([-99999, -99999, -99999, -99999])
## The first note that may still be on screen.
var _first: int = 0


func _ready() -> void:
	# The ground is a node of its own behind the grade text (%Popup), which so lies between it and the falling notes.
	var ground := Control.new()
	ground.name = "Ground"
	ground.show_behind_parent = true
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ground.draw.connect(_draw_ground.bind(ground))
	add_child(ground, false, INTERNAL_MODE_FRONT)


func reset(chart_notes: Array[Vector3i], piano_judge: PianoJudge, fall: int) -> void:
	notes = chart_notes
	others = []
	judge = piano_judge
	fall_ms = fall
	_first = 0
	combo = 0
	_hit_at.fill(-99999)
	_perfect_at.fill(-99999)
	held.fill(0)
	queue_redraw()


func set_held(lane: int, on: bool) -> void:
	held[lane] = 1 if on else 0
	queue_redraw()


func flash(lane: int, perfect: bool = false) -> void:
	_hit_at[lane] = floori(song_ms)
	if perfect:
		_perfect_at[lane] = _hit_at[lane]
	queue_redraw()


## How long before its time a note comes into sight (milliseconds).
func lead_ms() -> int:
	return ceili(fall_ms * (LINE_Y + (LINE_HEIGHT + NOTE_SIZE.y) / 2.0) / LINE_Y)


## The brightness of the edge at the combo now: an index of EDGE_COLOURS, or -1 below the first step.
func edge_step() -> int:
	var step := -1
	for from in EDGE_COMBOS:
		step += 1 if combo >= from else 0
	return step


## Where the light pieces of `lane`'s last Perfect are now (top left corners): none once they are gone.
func pieces(lane: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	if reduced_motion or not _is_lit(_perfect_at[lane], PERFECT_MS):
		return result
	var share := (song_ms - _perfect_at[lane]) / PERFECT_MS
	for piece in PIECES:
		var at := Vector2(lane * LANE_STEP + 1.0 + LANE_WIDTH / 2.0 + piece.x * (0.5 + share / 2.0), LINE_Y - piece.y * 4.0 * share * (1.0 - share))
		result.append((at - PIECE_SIZE / 2.0).round())
	return result


## Whether the key of `lane` is a pixel further down for its last Perfect.
func is_sunk(lane: int) -> bool:
	return not reduced_motion and _is_lit(_perfect_at[lane], PERFECT_MS)


## Whether something of song time `from` that lasts `for_ms` still shows. Not before it: a pause takes the song back.
func _is_lit(from: int, for_ms: int) -> bool:
	return song_ms >= from and song_ms - from <= for_ms


## Top-left of a note of `lane` whose time is `at_ms`, at song time `song_ms`.
func note_position(lane: int, at_ms: float) -> Vector2:
	var y := LINE_Y + LINE_HEIGHT / 2.0 - NOTE_SIZE.y / 2.0 - (at_ms - song_ms) * LINE_Y / fall_ms
	return Vector2(1.0 + lane * LANE_STEP + (LANE_WIDTH - NOTE_SIZE.x) / 2.0, y)


## The left hand's two lanes, then the right hand's.
static func hand_colour(lane: int) -> Color:
	return HANDS[lane * 2 / PianoChart.LANES]


func _draw_ground(ground: Control) -> void:
	ground.draw_rect(Rect2(Vector2.ZERO, ground.size), BACKGROUND)
	for lane in PianoChart.LANES:
		ground.draw_rect(Rect2(1.0 + lane * LANE_STEP, 0, LANE_WIDTH, LINE_Y), Color(PANEL, STRIPES[lane % 2]))


func _draw() -> void:
	for lane in PianoChart.LANES:
		if held[lane] == 1:
			draw_rect(Rect2(1.0 + lane * LANE_STEP, 0, LANE_WIDTH, LINE_Y), Color(hand_colour(lane), 0.15))
		_draw_key(lane)
	draw_rect(Rect2(size.x / 2.0 - 1.0, 0, 2.0, LINE_Y), Color(PANEL, 0.35))  # between the hands
	draw_rect(Rect2(0, LINE_Y, size.x, LINE_HEIGHT), LINE)
	if edge_step() >= 0:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-EDGE_WIDTH / 2.0), EDGE_COLOURS[edge_step()], false, EDGE_WIDTH)
	for lane in PianoChart.LANES:
		for at in pieces(lane):
			draw_rect(Rect2(at, PIECE_SIZE), hand_colour(lane))
	for note in others:
		var at := note_position(note.y, note.x)
		if note.x >= song_ms and at.y >= -NOTE_SIZE.y:
			draw_rect(Rect2(at, NOTE_SIZE), Color(INK, 0.5))
			draw_rect(Rect2(at + Vector2.ONE, NOTE_SIZE - Vector2(2, 2)), Color(hand_colour(note.y), 0.3))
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
			if grade == PianoJudge.Grade.MISS and at.y > LINE_Y:
				continue  # a lost note does not cover the keys
			_draw_note(note.y, at, MISSED if grade == PianoJudge.Grade.MISS else hand_colour(note.y))
	for lane in PianoChart.LANES:
		if _is_lit(_hit_at[lane], FLASH_MS):
			_draw_note(lane, note_position(lane, song_ms), PANEL)


func _draw_key(lane: int) -> void:
	var top := LINE_Y + LINE_HEIGHT
	var key := Rect2(lane * LANE_STEP, top, LANE_STEP, size.y - top)
	draw_rect(key, INK)
	draw_rect(key.grow_individual(-1, 0, -1, -1), WOOD)
	var face := key.grow_individual(-1, 0, -1, -3 if held[lane] == 1 else -6)
	if is_sunk(lane):
		face.position.y += 1.0
	draw_rect(face, hand_colour(lane) if held[lane] == 1 else KEY_FACE)
	draw_rect(Rect2(face.position, Vector2(face.size.x, 4)), hand_colour(lane))
	_draw_letter(lane, face)


func _draw_note(lane: int, at: Vector2, colour: Color) -> void:
	# Moved as one: a letter drawn at `at` itself would be put on a whole base pixel and shake on its note.
	draw_set_transform(at)
	draw_rect(Rect2(Vector2.ZERO, NOTE_SIZE), INK)
	draw_rect(Rect2(Vector2.ONE, NOTE_SIZE - Vector2(2, 2)), colour)
	_draw_letter(lane, Rect2(Vector2.ZERO, NOTE_SIZE))
	draw_set_transform(Vector2.ZERO)


func _draw_letter(lane: int, box: Rect2) -> void:
	if not show_letters:
		return
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var baseline := box.position.y + (box.size.y + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2(box.position.x, baseline).round(), LETTERS[lane], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size, INK)
