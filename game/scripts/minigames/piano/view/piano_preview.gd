class_name PianoPreview
extends Node
## Nghe thử on the song list: ten seconds of a song, from its start or its best known passage, both hands, heard by this
## player only. stop() or the end fades it out. While the list is open its PianoVoices loads the piano's samples in the
## background, for the play chosen next (PERF-03).

## The preview began or ended.
signal changed

const LENGTH_MS := 10000
const BACKING_DB := PianoScreen.BACKING_DB

## The clock (milliseconds); tests give their own.
var now_msec: Callable = Time.get_ticks_msec
## (t_ms, midi, velocity) of what is left to sound; velocity 0 is the tune.
var _notes: Array[Vector3i] = []
var _chart: PianoChart
var _cursor: int = 0
## The clock when the song was at 0.
var _origin_ms: int = 0
var _end_ms: int = 0
var _voices := PianoVoices.new()


func _ready() -> void:
	_voices.warms = true
	add_child(_voices)
	set_process(false)


func is_playing() -> bool:
	return is_processing()


func play(chart: PianoChart) -> void:
	_voices.silence()
	_chart = chart
	_notes.clear()
	_cursor = 0
	var level: StringName = PianoChart.DIFFICULTIES[-1]
	for note in chart.notes(level):
		_notes.append(Vector3i(note.x, note.z, 0))
	_notes.append_array(chart.backing(level))
	_notes.assign(_notes.filter(func(note: Vector3i) -> bool: return note.x >= chart.preview_ms))
	_notes.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.x < b.x)
	var from := _notes[0].x
	_end_ms = from + LENGTH_MS
	while _notes[-1].x >= _end_ms:
		_notes.pop_back()
	for note in _notes:
		PianoVoices.load_sample(note.y)
	_origin_ms = int(now_msec.call()) - from
	set_process(true)
	changed.emit()


func stop() -> void:
	if not is_playing():
		return
	set_process(false)
	_voices.silence()
	changed.emit()


func _process(_delta: float) -> void:
	var at := int(now_msec.call()) - _origin_ms
	while _cursor < _notes.size() and _notes[_cursor].x <= at:
		var note := _notes[_cursor]
		var volume := 0.0 if note.z == 0 else BACKING_DB + linear_to_db(clampf(note.z / 96.0, 0.3, 1.0))
		_voices.play(note.y, volume, _chart.length_ms(note.x, note.y))
		_cursor += 1
	if at >= _end_ms:
		stop()
