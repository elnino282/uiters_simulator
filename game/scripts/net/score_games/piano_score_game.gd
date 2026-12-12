class_name PianoScoreGame
extends ScoreGame
## The piano for ServerScores (G7, PD-051/056): a play of one song and difficulty (the variant "<song>:<difficulty>")
## at the piano inside Tòa A, at least the song's length (minus a little), a summary PianoRules.is_possible() accepts
## for that chart that counts (PianoRules.counts, its accuracy taken from its own numbers: a song left to run is
## refused, MG-piano-01) and whose hits are notes the client sent during the round (fits_play), and the headphones for
## a play graded A or better.

const EARLY_SECONDS := 2
## Slack on the note window of fits_play() (milliseconds): frame and rounding.
const NOTE_SLACK_MS := 20
## How far a note's song time may run ahead of the time the round has been open (milliseconds, notes_on_time): the
## network's jitter between the round's opening and the note's batch.
const NOTE_LEAD_MS := 1500

var params: PianoParams = preload("res://data/minigames/piano/piano.tres")
## Dễ is judged with wider windows (PianoScreen.EASY_PARAMS).
var easy_params: PianoParams = preload("res://data/minigames/piano/piano_easy.tres")
var places: PianoPlaces = preload("res://data/minigames/piano/piano_places.tres")
## Variant → [note count, duration in seconds, the notes (t_ms, lane, midi), Good window in milliseconds].
var _songs: Dictionary[String, Array] = {}


func _init() -> void:
	for id in PianoChart.SONG_IDS:
		var chart := PianoChart.load_song(id)
		if chart == null:
			continue
		for difficulty in PianoChart.DIFFICULTIES:
			var good_ms := (easy_params if difficulty == &"easy" else params).good_ms
			_songs[PianoChart.board_key(id, difficulty)] = [chart.note_count(difficulty), chart.duration_ms / 1000,
					chart.notes(difficulty), good_ms]


func game_id() -> String:
	return PianoRules.GAME_ID


func has_variant(variant: String) -> bool:
	return _songs.has(variant)


func is_at(node: RemotePlayer, place: String) -> bool:
	return places.is_at_level(StringName(place), node.level_id, node.net_position)


func min_seconds(variant: String) -> int:
	return int(_songs[variant][1]) - EARLY_SECONDS


func is_possible(summary: Variant, variant: String) -> bool:
	var total := int(_songs[variant][0])
	return summary is Dictionary and PianoRules.is_possible(summary, total, params) and PianoRules.counts(
			PianoRules.accuracy(int(summary.perfect), int(summary.good), total, int(summary.stray), params), params)


## Every hit (Perfect or Good) is a note the client sent during the round, on that key and near that note's time
## (PianoRules.matched_notes; SEC-02). An online ranked play always sends them (PianoWiring: note_played).
func fits_play(summary: Dictionary, variant: String, played: Dictionary) -> bool:
	var song: Array = _songs[variant]
	var window := int(song[3]) + params.max_offset_ms + NOTE_SLACK_MS
	var sent: PackedInt32Array = played.get("notes", PackedInt32Array())
	return int(summary.perfect) + int(summary.good) <= PianoRules.matched_notes(sent, song[2], window)


## The notes of `batch` ([t_ms, midi, …] in song time) a client can have played when the round has been open
## `elapsed` whole seconds by the server's clock (SEC-H2): none whose song time is more than NOTE_LEAD_MS past that,
## plus the second a clock in whole seconds can hide. The song clock starts at the lead-in or count-in, below 0, just
## after the round opens (PianoWiring opens it, then PianoScreen.start), and stands still while the play is paused, so
## an honest note is never ahead of the round's time; the lead-in is left as more headroom.
static func notes_on_time(batch: PackedInt32Array, elapsed: int) -> PackedInt32Array:
	var latest := (elapsed + 1) * 1000 + NOTE_LEAD_MS
	var kept := PackedInt32Array()
	for index in range(0, batch.size() - 1, 2):
		if batch[index] <= latest:
			kept.append(batch[index])
			kept.append(batch[index + 1])
	return kept


func score(summary: Dictionary) -> int:
	return int(summary.score)


func accuracy(summary: Dictionary) -> float:
	return float(summary.accuracy)


func detail(summary: Dictionary) -> Dictionary:
	return {"perfect": int(summary.perfect), "good": int(summary.good), "miss": int(summary.miss),
			"stray": int(summary.stray), "max_combo": int(summary.max_combo)}


## `accuracies`: the player's best play of every song and difficulty, for the letters of the whole song list.
func board_extra(accounts: AccountStore, player_id: int, _variant: String, _week: int) -> Dictionary:
	return {"accuracies": accounts.best_accuracies(player_id, game_id())}


func rewards(summary: Dictionary) -> Array[StringName]:
	var items: Array[StringName] = []
	if PianoRules.unlocks_headphones(float(summary.accuracy), params):
		items.append(PianoRules.HEADPHONES_ITEM)
	return items
