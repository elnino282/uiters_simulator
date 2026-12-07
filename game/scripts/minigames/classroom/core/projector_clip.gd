class_name ProjectorClip
extends RefCounted
## The clip of a projector question (PD-067, C8), in two beats: beat 1 shows a row of numbers and a pointer that stops
## in the middle ("which side next?"), beat 2 plays the rest of the search. Pure: the steps, the right answer and every
## frame come from the question's data alone, so the server, the HUD and the room's screen agree without a video.
## Data ({} for none): { "kind": "binary_search", "numbers": [3, 8, …] rising, "target": 31 }. tools/check_questions.py
## keeps the same rules.

const BINARY_SEARCH := "binary_search"
const LEFT := "Bên trái"
const RIGHT := "Bên phải"
const MIN_NUMBERS := 5
const MAX_NUMBERS := 9
## Steps after the one the question stops at: more would not fit the reveal.
const MAX_MORE_STEPS := 2
const APPEAR_MS := 120
const SLIDE_MS := 700
## One step of beat 2: half of the row goes out, then the pointer moves.
const CUT_MS := 600
const MOVE_MS := 500
const STEP_MS := 1300
## Past the end of any beat (the still picture of reduced motion).
const END_MS := 1 << 30


## Whether `data` is a clip whose search does not end at the first look.
static func is_valid(data: Variant) -> bool:
	if not data is Dictionary or str(data.get("kind", "")) != BINARY_SEARCH or not data.get("numbers") is Array:
		return false
	var row: Array = data.numbers
	if row.size() < MIN_NUMBERS or row.size() > MAX_NUMBERS or not _whole(data.get("target")):
		return false
	for index in row.size():
		if not _whole(row[index]) or (index > 0 and int(row[index]) <= int(row[index - 1])):
			return false
	var looks := steps(data)
	return int(numbers(data)[looks[-1].mid]) == int(data.target) and looks.size() >= 2 and looks.size() <= MAX_MORE_STEPS + 1


static func numbers(data: Dictionary) -> Array[int]:
	var row: Array[int] = []
	for value: Variant in data.get("numbers", []):
		row.append(int(value))
	return row


## The looks of the search, {low, high, mid} each, to the target (or to an empty range).
static func steps(data: Dictionary) -> Array[Dictionary]:
	var row := numbers(data)
	var target := int(data.get("target", 0))
	var looks: Array[Dictionary] = []
	var low := 0
	var high := row.size() - 1
	while low <= high:
		var mid := (low + high) / 2
		looks.append({"low": low, "high": high, "mid": mid})
		if row[mid] == target:
			break
		if row[mid] < target:
			low = mid + 1
		else:
			high = mid - 1
	return looks


## The right answer: where the search goes after its first look.
static func answer(data: Dictionary) -> String:
	return RIGHT if int(data.target) > numbers(data)[steps(data)[0].mid] else LEFT


## How long beat `beat` moves.
static func length_ms(data: Dictionary, beat: int) -> int:
	if beat == 1:
		return numbers(data).size() * APPEAR_MS + SLIDE_MS
	return (steps(data).size() - 1) * STEP_MS


## What shows `t_ms` into beat `beat`: how many numbers are out ("shown"), the range still searched ("low", "high"), the
## pointer ("at", in cells; -1: none yet), the number it stands on ("mid"; -1: it moves), "found", and the "caption".
static func frame(data: Dictionary, beat: int, t_ms: int) -> Dictionary:
	var row := numbers(data)
	var looks := steps(data)
	var target := int(data.target)
	var first: Dictionary = looks[0]
	if beat == 1:
		var slide := clampf(float(t_ms - row.size() * APPEAR_MS) / SLIDE_MS, 0.0, 1.0)
		var out := mini(t_ms / APPEAR_MS + 1, row.size())
		var stopped := slide >= 1.0
		return {"shown": out, "low": 0, "high": row.size() - 1, "at": lerpf(0.0, first.mid, slide) if slide > 0.0 else -1.0,
				"mid": first.mid if stopped else -1, "found": false,
				"caption": "Số %d đứng giữa dãy. Lượt sau tìm về bên nào?" % row[first.mid] if stopped else "Cần tìm số %d" % target}
	var step := mini(t_ms / STEP_MS, looks.size() - 1)
	var look: Dictionary = looks[step]
	if step == looks.size() - 1:
		return {"shown": row.size(), "low": look.low, "high": look.high, "at": float(look.mid), "mid": look.mid, "found": true,
				"caption": "Thấy số %d! Chỉ nhìn %d trong %d số." % [target, looks.size(), row.size()]}
	var next: Dictionary = looks[step + 1]
	var move := clampf(float(t_ms - step * STEP_MS - CUT_MS) / MOVE_MS, 0.0, 1.0)
	var bigger := target > row[look.mid]
	return {"shown": row.size(), "low": next.low, "high": next.high, "at": lerpf(look.mid, next.mid, move),
			"mid": look.mid if move <= 0.0 else (next.mid if move >= 1.0 else -1), "found": false,
			"caption": "%d %s %d: bỏ nửa bên %s" % [target, "lớn hơn" if bigger else "nhỏ hơn", row[look.mid], "trái" if bigger else "phải"]}


static func _whole(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and float(value) == floorf(float(value))
