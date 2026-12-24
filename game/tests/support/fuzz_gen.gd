class_name FuzzGen
extends RefCounted
## The random inputs of fuzz_rules_test.gd. One seed gives one case: every value comes from `rng`, and what the case
## fed in is kept in `input`, so that a failure can be printed with the text that reproduces it.

const INTS: Array[int] = [0, 0, 1, -1, 2, 3, 7, 8, 9, 127, 128, 255, 256, 600, 601, 4096, 0x7FFFFFFF, 0x80000000, -0x80000000,
		1 << 53, 0x7FFFFFFFFFFFFFFF, -0x7FFFFFFFFFFFFFFF - 1]
const FLOATS: Array[float] = [0.0, -0.0, 0.5, -0.5, 1.0, 1e-300, 1e18, 1e300, INF, -INF, NAN]
const WORDS: Array[String] = ["", " ", "null", "true", "0", "-1", "1e999", "UIT", "UIT2", "UIT99999999999999999999", "Hệ thống",
		"easy", "normal", "hard", "practice", "loc_library", "q_ai_001", "song_x", "..", "/", "%s", "%d%d", "\\", "\"", "{}", "[]"]
## Code points that parsers and name rules treat apart: controls, marks, hidden and wide characters, look-alikes, emoji.
const CODES: Array[int] = [0x09, 0x0A, 0x0D, 0x1B, 0x20, 0x22, 0x25, 0x26, 0x2B, 0x2E, 0x3A, 0x3D, 0x5C, 0x7F, 0x85, 0xA0, 0xAD,
		0x300, 0x301, 0x309, 0x323, 0x363, 0x3BF, 0x41D, 0x43E, 0x1EC7, 0x200B, 0x200D, 0x202E, 0x2066, 0x2028, 0x3000, 0x3164, 0xFE0F, 0x20E3,
		0xFEFF, 0xFF21, 0x1D400, 0x1F1FB, 0x1F1F3, 0x1F3FB, 0x1F600, 0xE0041, 0x10FFFF]

var rng := RandomNumberGenerator.new()
var input: Variant


func restart(case_seed: int) -> void:
	rng.seed = case_seed
	input = null


func chance(share: float) -> bool:
	return rng.randf() < share


func pick(from: Variant) -> Variant:
	return from[rng.randi_range(0, from.size() - 1)]


func below(count: int) -> int:
	return rng.randi_range(0, count - 1)


## A whole number: mostly a small one, else one at the edge of a type or a limit.
func whole() -> int:
	return rng.randi_range(-3, 40) if chance(0.5) else int(pick(INTS)) + (rng.randi_range(-1, 1) if chance(0.3) else 0)


func number() -> float:
	return rng.randf_range(-1000.0, 1000.0) if chance(0.5) else float(pick(FLOATS))


func point() -> Vector2:
	return Vector2(number(), number())


func ints(most: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for index in rng.randi_range(0, most):
		out.append(whole())
	return out


func text(most: int = 24) -> String:
	if chance(0.15):
		return str(pick(WORDS))
	var out := ""
	for index in rng.randi_range(0, most):
		var kind := rng.randf()
		if kind < 0.6:
			out += String.chr(rng.randi_range(0x20, 0x7E))
		elif kind < 0.9:
			out += String.chr(pick(CODES))
		else:
			out += String.chr(rng.randi_range(0xC0, 0x24F))
	return out


## `valid` with a few characters lost, doubled, moved or put in.
func damaged(valid: String, most: int = 4) -> String:
	var out := valid
	for index in rng.randi_range(0, most):
		var at := rng.randi_range(0, out.length())
		var size := rng.randi_range(1, 4)
		match below(5):
			0:
				out = out.erase(at, size) if at < out.length() else out
			1:
				out = out.insert(at, out.substr(at, size))
			2:
				out = out.insert(at, text(3))
			3:
				out = out.left(at)
			4:
				out = out.substr(at) + out.left(at)
	return out


## Any value JSON text can hold, as JSON.parse gives it (every number a float, every key a String).
func json_value(depth: int = 2) -> Variant:
	match below(12 if depth > 0 else 8):
		0:
			return null
		1:
			return chance(0.5)
		2, 3:
			return float(whole())
		4:
			return pick([0.5, -0.0, 1e300, -1e300, INF, -INF])
		5, 6:
			return text(12)
		7:
			return str(whole())
		8, 9:
			var list: Array = []
			for index in rng.randi_range(0, 4):
				list.append(json_value(depth - 1))
			return list
	var map := {}
	for index in rng.randi_range(0, 3):
		map[text(6)] = json_value(depth - 1)
	return map


## `valid` as it comes back from JSON text: every number a float, every key and name a String.
static func as_json(valid: Variant) -> Variant:
	match typeof(valid):
		TYPE_INT:
			return float(valid)
		TYPE_STRING_NAME:
			return String(valid)
		TYPE_DICTIONARY:
			var map := {}
			for key: Variant in valid:
				map[str(key)] = as_json(valid[key])
			return map
		TYPE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return Array(valid).map(as_json)
	return valid


## A copy of the JSON value `valid` with up to `most` changes anywhere inside it: an entry lost, replaced, doubled or
## added. `kinds` false keeps every type as it was and changes only what is there and how large it is.
func mutated(valid: Variant, most: int = 3, kinds: bool = true) -> Variant:
	var out: Variant = as_json(valid)
	for index in rng.randi_range(0, most):
		out = _changed(out, kinds)
	return out


func _changed(value: Variant, kinds: bool) -> Variant:
	if value is Dictionary and not value.is_empty():
		var key: Variant = pick(value.keys())
		match below(8):
			0:
				value.erase(key)
			1:
				value[text(8)] = json_value(1)
			_:
				value[key] = _changed(value[key], kinds)
		return value
	if value is Array and not value.is_empty():
		var at := below(value.size())
		match below(8):
			0:
				value.remove_at(at)
			1:
				value.append(value[at])
			_:
				value[at] = _changed(value[at], kinds)
		return value
	if kinds and chance(0.6):
		return json_value(2)
	match typeof(value):
		TYPE_FLOAT:
			return pick([float(whole()), value + 1.0, value - 1.0, -value, value + 0.5, INF if kinds else 0.0])
		TYPE_STRING:
			return damaged(value)
		TYPE_BOOL:
			return not value
	return json_value(1) if kinds else value


## JSON text of a mutated `valid`; `broken` now and then damages the text itself. An infinity is now and then written as
## the number that reads back as one (the engine warns of each), else as a huge number.
func json_text(valid: Variant, most: int = 3, broken: float = 0.0) -> String:
	var out := JSON.stringify(mutated(valid, most))
	if not chance(0.05):
		out = out.replace("1e99999", "1e300")
	return damaged(out) if chance(broken) else out


## Counts the script errors of a case: GDScript goes on after one, so without this a fuzz case would pass by breaking.
class Watcher:
	extends Logger

	var errors := PackedStringArray()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		var where := "%s:%d" % [file.get_file(), line]
		for trace in script_backtraces:
			for frame in mini(trace.get_frame_count(), 3):
				where += " [%s:%d]" % [trace.get_frame_file(frame).get_file(), trace.get_frame_line(frame)]
		errors.append("%s (%s)" % [rationale if not rationale.is_empty() else code, where])
