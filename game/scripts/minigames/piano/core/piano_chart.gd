class_name PianoChart
extends RefCounted
## One song of the piano minigame (G7, PD-051): a beatmap written by tools/midi_to_beatmap.py
## (data/minigames/piano/songs/<song_id>.json, format 1). Times are milliseconds from the start of the music. Some
## charts also say how long their notes sound (the others ring out). Some
## charts also have their phrases (the musical sentences Tập câu and Song tấu work on) and the length of
## their beat. Read-only data, no nodes.

const FORMAT := 1
const LANES := 4
const DIFFICULTIES: Array[StringName] = [&"easy", &"normal", &"hard"]
const SONG_DIR := "res://data/minigames/piano/songs/"
## The songs of the game, in menu order: the first classics, UIT's own, then the ones tools/piano_song.py added (it edits
## this line).
## Ode is v2 since it was arranged by hand: a new id, so its leaderboards start apart from the old chart's.
const SONG_IDS: Array[StringName] = [&"song_ode_to_joy_v2", &"song_canon_in_d", &"song_fur_elise", &"song_khat_vong", &"song_happy_birthday", &"song_jingle_bells", &"song_we_wish_you", &"song_trong_com", &"song_twinkle", &"song_frere_jacques", &"song_bac_kim_thang", &"song_turkish_march", &"song_auld_lang_syne", &"song_silent_night", &"song_london_bridge", &"song_old_macdonald", &"song_co_la", &"song_ly_cay_bong", &"song_qua_cau_gio_bay", &"song_can_can", &"song_swan_lake", &"song_sakura", &"song_mo_li_hua", &"song_shchedryk", &"song_beethoven_fifth", &"song_mountain_king", &"song_bumblebee", &"song_the_entertainer", &"song_nocturne_op9_no2", &"song_moonlight_sonata"]
## The beat of a chart that does not say (milliseconds).
const DEFAULT_BEAT_MS := 500

var song_id: StringName
var title: String
var composer: String
var source: String
var license: String
## Where the song is from, one short line for the player.
var credit: String
var lead_in_ms: int
var duration_ms: int
## Where Nghe thử starts (milliseconds).
var preview_ms: int = 0
var beat_ms: int = DEFAULT_BEAT_MS
## The phrases, in order: (start_ms, end_ms), each starting where the one before ended or later. Empty when the chart
## has none.
var phrases: Array[Vector2i] = []
## (t_ms, midi) → how long that note sounds (milliseconds). Empty when the chart lets its notes ring out.
var _lengths: Dictionary[Vector2i, int] = {}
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
	if not data is Dictionary or not data.get("difficulties") is Dictionary:
		return null
	for key: String in ["format", "lead_in_ms", "duration_ms", "preview_ms", "beat_ms"]:
		if typeof(data.get(key, 0)) not in [TYPE_INT, TYPE_FLOAT]:
			return null
	if int(data.get("format", 0)) != FORMAT:
		return null
	var chart := PianoChart.new()
	chart.song_id = StringName(str(data.get("song_id", "")))
	chart.title = str(data.get("title", ""))
	chart.composer = str(data.get("composer", ""))
	chart.source = str(data.get("source", ""))
	chart.license = str(data.get("license", ""))
	chart.credit = str(data.get("credit", ""))
	chart.lead_in_ms = int(data.get("lead_in_ms", 0))
	chart.duration_ms = int(data.get("duration_ms", 0))
	chart.preview_ms = int(data.get("preview_ms", 0))
	chart.beat_ms = int(data.get("beat_ms", DEFAULT_BEAT_MS))
	if chart.song_id.is_empty() or chart.duration_ms <= 0 or chart.beat_ms <= 0 or chart.preview_ms < 0 or chart.preview_ms >= chart.duration_ms:
		return null
	var phrases: Variant = data.get("phrases", [])
	if not phrases is Array:
		return null
	var last_end := 0
	for row: Variant in phrases:
		if not _is_row(row, 2):
			return null
		var phrase := Vector2i(int(row[0]), int(row[1]))
		if phrase.x < last_end or phrase.y <= phrase.x or phrase.y > chart.duration_ms:
			return null
		last_end = phrase.y
		chart.phrases.append(phrase)
	var lengths: Variant = data.get("lengths", [])
	if not lengths is Array:
		return null
	for row: Variant in lengths:
		if not _is_row(row, 3) or int(row[2]) <= 0:
			return null
		chart._lengths[Vector2i(int(row[0]), int(row[1]))] = int(row[2])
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


## How long the note `midi` of song time `t_ms` sounds (milliseconds), or 0: it rings out.
func length_ms(t_ms: int, midi: int) -> int:
	return _lengths.get(Vector2i(t_ms, midi), 0)


func note_count(difficulty: StringName) -> int:
	return (_notes.get(difficulty, []) as Array).size()


## The index of the phrase holding song time `at_ms`, or -1 (no phrases, or between two).
func phrase_of(at_ms: int) -> int:
	for index in phrases.size():
		if at_ms >= phrases[index].x and at_ms < phrases[index].y:
			return index
	return -1


## The song's key on the server and in leaderboards: one board per song and difficulty.
static func board_key(id: StringName, difficulty: StringName) -> String:
	return "%s:%s" % [id, difficulty]


static func _is_row(row: Variant, size: int) -> bool:
	if not row is Array or row.size() != size:
		return false
	# A plain loop: every song is read at start, about 29,000 rows.
	for number: Variant in row:
		if typeof(number) != TYPE_FLOAT and typeof(number) != TYPE_INT:
			return false
	return true


## A list of [a, b, c] integer rows as Vector3i, in time order; an empty Array for a bad list.
static func _triples(rows: Variant) -> Array:
	var result: Array = []
	if not rows is Array:
		return result
	var last := -1
	for row: Variant in rows:
		if not _is_row(row, 3):
			return []
		var triple := Vector3i(int(row[0]), int(row[1]), int(row[2]))
		if triple.x < last:
			return []
		last = triple.x
		result.append(triple)
	return result
