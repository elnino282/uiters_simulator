class_name PianoRules
extends RefCounted
## Scoring of the piano minigame (G7, PD-051), shared by the client's judge and the server's check. Static, no state.

## The game's ID in the scores table and on the wire.
const GAME_ID := "piano"
## Seconds the people nearby may clap after a song (PD-094).
const CLAP_SECONDS := 10.0
const LETTERS: PackedStringArray = ["S", "A", "B", "C", "D"]
## The accessory a play graded A or better unlocks (granted by the server).
const HEADPHONES_ITEM: StringName = &"item_headphones"
const HEADPHONES_LETTER := "A"


## Points of one hit that brought the combo to `combo`.
static func hit_points(grade: PianoJudge.Grade, combo: int, params: PianoParams) -> int:
	var base := params.perfect_points if grade == PianoJudge.Grade.PERFECT else params.good_points
	var steps := mini(combo / params.combo_step, params.combo_cap)
	return base * (100 + steps * params.combo_bonus_percent) / 100


## Perfect counts whole, Good half, out of the notes plus `stray_weight` of a note for every stray press.
static func accuracy(perfect: int, good: int, total: int, stray: int = 0, params: PianoParams = null) -> float:
	var out_of := total + (stray * params.stray_weight if params != null else 0.0)
	return (perfect + good * 0.5) / out_of if out_of > 0.0 else 0.0


static func letter(value: float, params: PianoParams) -> String:
	for index in params.grade_floors.size():
		if value >= params.grade_floors[index] - 0.00001:
			return LETTERS[index]
	return LETTERS[params.grade_floors.size()]


## Whether a play of accuracy `value` counts (is saved and may be a record): at least `min_counted_accuracy`.
static func counts(value: float, params: PianoParams) -> bool:
	return value >= params.min_counted_accuracy - 0.00001


static func unlocks_headphones(value: float, params: PianoParams) -> bool:
	return LETTERS.find(letter(value, params)) <= LETTERS.find(HEADPHONES_LETTER)


## The most `perfect` Perfects and `good` Goods can score: one unbroken combo with the Perfects last.
static func best_score(perfect: int, good: int, params: PianoParams) -> int:
	var sum := 0
	for combo in range(1, perfect + good + 1):
		sum += hit_points(PianoJudge.Grade.GOOD if combo <= good else PianoJudge.Grade.PERFECT, combo, params)
	return sum


## Whether a summary (from a client) could come from a real play of a chart with `total` notes: the counts add up,
## the combo fits the hits, and the score lies between no combo bonus (less what its stray presses cost) and the most
## its longest combo allows. It cannot prove the song was played, only that the numbers fit.
static func is_possible(summary: Dictionary, total: int, params: PianoParams) -> bool:
	for key: String in ["total", "perfect", "good", "miss", "stray", "max_combo", "score"]:
		if not summary.has(key) or typeof(summary[key]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(summary[key]) != floorf(float(summary[key])) or float(summary[key]) < 0.0:
			return false
	var shown: Variant = summary.get("accuracy", -1.0)
	if typeof(shown) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var perfect := int(summary.perfect)
	var good := int(summary.good)
	var hits := perfect + good
	var combo := int(summary.max_combo)
	return int(summary.total) == total and hits + int(summary.miss) == total \
			and combo <= hits and combo >= mini(hits, 1) \
			and int(summary.score) >= maxi(perfect * params.perfect_points + good * params.good_points - int(summary.stray) * params.stray_points, 0) \
			and int(summary.score) <= best_score(perfect, good, params) \
			and int(summary.score) <= perfect * hit_points(PianoJudge.Grade.PERFECT, combo, params) \
					+ good * hit_points(PianoJudge.Grade.GOOD, combo, params) \
			and absf(float(shown) - accuracy(perfect, good, total, int(summary.stray), params)) < 0.01


## How many of the notes a client sent during a play ([t_ms, midi, …] in song time, as PianoScreen.note_played gives
## them) can each be one note of `chart` (t_ms, lane, midi): the same key, at most `window_ms` from the note, each chart
## note taken once (SEC-02: a summary's hits are refused beyond this). The client sends a note when the judge grades it
## a hit, at the song time before the player's latency offset is taken off, so the window is the Good window plus the
## largest offset. Earliest free note first: with one window for every note this takes the most.
static func matched_notes(sent: PackedInt32Array, chart: Array[Vector3i], window_ms: int) -> int:
	var times := {}
	for note in chart:
		var list: PackedInt32Array = times.get(note.z, PackedInt32Array())
		list.append(note.x)
		times[note.z] = list
	var pairs: Array[Vector2i] = []
	for index in range(0, sent.size() - 1, 2):
		pairs.append(Vector2i(sent[index], sent[index + 1]))
	pairs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	var next := {}
	var matched := 0
	for pair in pairs:
		if not times.has(pair.y):
			continue
		var list: PackedInt32Array = times[pair.y]
		var at: int = next.get(pair.y, 0)
		while at < list.size() and list[at] < pair.x - window_ms:
			at += 1
		if at < list.size() and list[at] <= pair.x + window_ms:
			matched += 1
			at += 1
		next[pair.y] = at
	return matched


## The latency offset of a calibration run: the median of how late each tap was against its click (milliseconds),
## leaving out the first `warmup` taps, kept inside ± `limit`. 0 without enough taps.
static func calibration_offset(errors: PackedInt32Array, warmup: int, limit: int) -> int:
	var kept: Array[int] = []
	for index in range(warmup, errors.size()):
		kept.append(errors[index])
	if kept.is_empty():
		return 0
	kept.sort()
	var middle := kept.size() / 2
	var median := kept[middle] if kept.size() % 2 == 1 else roundi((kept[middle - 1] + kept[middle]) / 2.0)
	return clampi(median, -limit, limit)


## How late (positive) or early a tap at `at_ms` was against the nearest click of a metronome ticking every
## `interval_ms` from time 0.
static func tap_error(at_ms: int, interval_ms: int) -> int:
	return at_ms - roundi(float(at_ms) / interval_ms) * interval_ms
