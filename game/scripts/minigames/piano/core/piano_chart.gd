class_name PianoChart
extends RefCounted
## One song of the piano minigame (G7, PD-051): a beatmap written by tools/midi_to_beatmap.py
## (data/minigames/piano/songs/<song_id>.json, format 1). Times are milliseconds from the start of the music.
## Read-only data, no nodes.

const FORMAT := 1
const LANES := 7
const DIFFICULTIES: Array[StringName] = [&"easy", &"normal", &"hard"]
const SONG_DIR := "res://data/minigames/piano/songs/"
## The songs of the game, in menu order (short to long).
const SONG_IDS: Array[StringName] = [&"song_ode_to_joy", &"song_canon_in_d", &"song_fur_elise"]

var song_id: StringName
var title: String
var composer: String
var source: String
var license: String
var lead_in_ms: int
var duration_ms: int
## Difficulty → what the player hits: (t_ms, lane, midi), in time order.
var _notes: Dictionary[StringName, Array] = {}
## Difficulty → what the game plays by itself: (t_ms, midi, velocity), in time order.
var _backing: Dictionary[StringName, Array] = {}


## The chart in `text`, or null when it is not a format 1 beatmap.
static func parse(text: String) -> PianoChart:
	var json := JSON.new()  # JSON.parse_string logs an engine error for text that is not JSON
	if json.parse(text) != OK:
		return null
	var data: Variant = json.data
	if not data is Dictionary or int(data.get("format", 0)) != FORMAT or not data.get("difficulties") is Dictionary:
		return null
	var chart := PianoChart.new()
	chart.song_id = StringName(str(data.get("song_id", "")))
	chart.title = str(data.get("title", ""))
	chart.composer = str(data.get("composer", ""))
	chart.source = str(data.get("source", ""))
	chart.license = str(data.get("license", ""))
	chart.lead_in_ms = int(data.get("lead_in_ms", 0))
	chart.duration_ms = int(data.get("duration_ms", 0))
	if chart.song_id.is_empty() or chart.duration_ms <= 0:
		return null
	for difficulty in DIFFICULTIES:
		var entry: Variant = data.difficulties.get(String(difficulty))
		if not entry is Dictionary:
			return null
		var notes := _triples(entry.get("notes"))
		var backing := _triples(entry.get("backing"))
		if notes.is_empty() or backing == null:
			return null
		for note: Vector3i in notes:
			if note.y < 0 or note.y >= LANES or note.x < 0 or note.x > chart.duration_ms:
				return null
		chart._notes[difficulty] = notes
		chart._backing[difficulty] = backing
	return chart


static func load_song(id: StringName) -> PianoChart:
	var path := SONG_DIR + String(id) + ".json"
	return parse(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


func has_difficulty(difficulty: StringName) -> bool:
	return _notes.has(difficulty)


## (t_ms, lane, midi) of every note of `difficulty`.
func notes(difficulty: StringName) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	result.assign(_notes.get(difficulty, []))
	return result


## (t_ms, midi, velocity) of every note the game plays by itself.
func backing(difficulty: StringName) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	result.assign(_backing.get(difficulty, []))
	return result


func note_count(difficulty: StringName) -> int:
	return (_notes.get(difficulty, []) as Array).size()


## The song's key on the server and in leaderboards: one board per song and difficulty.
static func board_key(id: StringName, difficulty: StringName) -> String:
	return "%s:%s" % [id, difficulty]


## A list of [a, b, c] integer rows as Vector3i, in time order; an empty Array for a bad list.
static func _triples(rows: Variant) -> Array:
	var result: Array = []
	if not rows is Array:
		return result
	var last := -1
	for row: Variant in rows:
		if not row is Array or (row as Array).size() != 3:
			return []
		var triple := Vector3i(int(row[0]), int(row[1]), int(row[2]))
		if triple.x < last:
			return []
		last = triple.x
		result.append(triple)
	return result
