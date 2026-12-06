class_name PianoRun
extends RefCounted
## What one PianoScreen play plays (docs/PIANO.md): the whole song for the score (FULL, the only kind that is ranked,
## saved and relayed), one phrase to practise (PHRASE), the same phrase played by the game itself to listen to (DEMO),
## Giữ nhịp (RHYTHM): the Dễ notes of a phrase in one lane, so only the timing counts, or one part of a Song tấu (DUET,
## PD-095): the whole song, of which only every other phrase is the player's. A practice run counts in for
## `count_in_beats` beats before its phrase and ends with it. Pure data, no nodes.

enum Kind { FULL, PHRASE, DEMO, RHYTHM, DUET }

## Giữ nhịp plays every note in this lane (the middle one).
const RHYTHM_LANE := 3
## Beats counted in before a phrase.
const COUNT_IN_BEATS := 4

var chart: PianoChart
var difficulty: StringName
var kind: Kind = Kind.FULL
## The phrase practised (-1 for the whole song).
var phrase: int = -1
## What the player hits: (t_ms, lane, midi), in time order.
var notes: Array[Vector3i] = []
## What the game plays by itself: (t_ms, midi, velocity), in time order.
var backing: Array[Vector3i] = []
## The song time the music of the run starts at and ends at (milliseconds).
var from_ms: int = 0
var to_ms: int = 0
var count_in_beats: int = 0
## Song tấu: the player's part (PianoDuet.part_of), and the notes of the partner's phrases.
var part: int = 0
var others: Array[Vector3i] = []


## The whole song at `level`: the scored play.
static func full(song: PianoChart, level: StringName) -> PianoRun:
	var run := PianoRun.new()
	run.chart = song
	run.difficulty = level
	run.notes = song.notes(level)
	run.backing = song.backing(level)
	run.from_ms = 0
	run.to_ms = song.duration_ms
	return run


## Phrase `index` at `level`, to practise (or, with `demo`, played by the game for the player to hear).
static func phrase_of(song: PianoChart, level: StringName, index: int, demo: bool = false) -> PianoRun:
	var run := PianoRun.new()
	run.chart = song
	run.difficulty = level
	run.kind = Kind.DEMO if demo else Kind.PHRASE
	run.phrase = index
	run.from_ms = song.phrases[index].x
	run.to_ms = song.phrases[index].y
	run.notes = _inside(song.notes(level), run.from_ms, run.to_ms)
	run.backing = _inside(song.backing(level), run.from_ms, run.to_ms)
	run.count_in_beats = COUNT_IN_BEATS
	return run


## Giữ nhịp on phrase `index`: the Dễ notes, all in RHYTHM_LANE; a hit still sounds the note's own pitch.
static func rhythm(song: PianoChart, index: int) -> PianoRun:
	var run := phrase_of(song, &"easy", index)
	run.kind = Kind.RHYTHM
	var one_lane: Array[Vector3i] = []
	for note in run.notes:
		one_lane.append(Vector3i(note.x, RHYTHM_LANE, note.z))
	run.notes = one_lane
	return run


## Part `duet_part` (0 or 1) of a Song tấu: the player's phrases to hit, the partner's in `others`.
static func duet(song: PianoChart, level: StringName, duet_part: int) -> PianoRun:
	var run := full(song, level)
	run.kind = Kind.DUET
	run.part = duet_part
	run.count_in_beats = PianoDuet.LEAD_BEATS
	run.notes = []
	for note in song.notes(level):
		var index := song.phrase_of(note.x)
		(run.notes if index >= 0 and PianoDuet.part_of(index) == duet_part else run.others).append(note)
	return run


## A new run of the same kind on the same music (Tập lại).
func again() -> PianoRun:
	match kind:
		Kind.FULL:
			return full(chart, difficulty)
		Kind.RHYTHM:
			return rhythm(chart, phrase)
		Kind.DUET:
			return duet(chart, difficulty, part)
		_:
			return phrase_of(chart, difficulty, phrase, kind == Kind.DEMO)


func is_ranked() -> bool:
	return kind == Kind.FULL


func is_practice() -> bool:
	return kind != Kind.FULL


## The song time the clock starts at: the lead-in before the song, or the count-in before the phrase.
func start_ms() -> int:
	return -chart.lead_in_ms if kind == Kind.FULL else from_ms - count_in_beats * chart.beat_ms


## Song tấu: whether the player plays at song time `at_ms`, give or take `slack` milliseconds.
func is_mine(at_ms: int, slack: int = 0) -> bool:
	for index in chart.phrases.size():
		if PianoDuet.part_of(index) == part and at_ms >= chart.phrases[index].x - slack and at_ms < chart.phrases[index].y + slack:
			return true
	return false


static func _inside(rows: Array[Vector3i], from: int, to: int) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for row in rows:
		if row.x >= from and row.x < to:
			result.append(row)
	return result
