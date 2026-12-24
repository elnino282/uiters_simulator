class_name MeasureWiring
extends RefCounted
## Tells the server what only the client can measure, for ServerMeasure's anonymous lines (PX-49): how long the game took
## to open and whether a friend's link opened it, once, on the first connection; and, every minute in a room, the median
## of the frames per second and the median and 95th percentile of the ping (NetClient.pinged). Nothing waits for it: with the server gone or not listening, the game plays on unchanged.

const SAMPLE_SECONDS := 1.0
## Samples between two reports.
const REPORT_EVERY := 60
const FPS_MAX := 240
## Pings (milliseconds) above this count as this.
const PING_MAX := 5000

## Tests replace it.
var frames_per_second: Callable = func() -> int: return int(Engine.get_frames_per_second())
var _net: NetClient
## What the first connection tells; {} once told.
var _opening: Dictionary = {}
## How many samples had each frame rate.
var _counts := PackedInt32Array()
var _samples := 0
## The same for the pings: how many had each length.
var _pings := PackedInt32Array()


## `link` is the kind of friend's link the page was opened with ("match", "room": ServerMeasure.LINKS) or "".
func _init(net: NetClient, link: String = "") -> void:
	_net = net
	_counts.resize(FPS_MAX + 1)
	_pings.resize(PING_MAX + 1)
	_opening = {"load": _load_ms()}
	if not link.is_empty():
		_opening["link"] = link
	net.connected.connect(_on_connected)
	net.pinged.connect(func(ms: int) -> void: _pings[clampi(ms, 0, PING_MAX)] += 1)
	var timer := Timer.new()
	timer.name = "Measure"
	timer.wait_time = SAMPLE_SECONDS
	timer.autostart = true
	timer.timeout.connect(sample)
	net.add_child(timer)


func _on_connected() -> void:
	if not _opening.is_empty():
		_net.send_measure(_opening)
		_opening = {}


## One look at the frame rate; only in a room, where the game is really running.
func sample() -> void:
	if _net.room_code.is_empty():
		return
	_counts[clampi(int(frames_per_second.call()), 0, FPS_MAX)] += 1
	_samples += 1
	if _samples % REPORT_EVERY == 0:
		_net.send_measure(report())


## What a report says of this visit so far; the ping only once one was answered.
func report() -> Dictionary:
	var values := {"fps": percentile(_counts, 0.5)}
	var ping := percentile(_pings, 0.5)
	if ping >= 0:
		values["ping"] = ping
		values["ping95"] = percentile(_pings, 0.95)
	return values


## The smallest value that at least `share` of the samples do not exceed; `counts` has the number of samples of each
## value. -1 without samples.
static func percentile(counts: PackedInt32Array, share: float) -> int:
	var total := 0
	for count in counts:
		total += count
	var seen := 0
	for value in counts.size():
		seen += counts[value]
		if seen > 0 and seen >= share * total:
			return value
	return -1


## Milliseconds from opening the page until the engine started: the download. The time since then is left out, as the
## player may have waited at the title screen. An installed game downloads nothing: 0.
static func _load_ms() -> int:
	if OS.has_feature("web"):
		return maxi(int(JavaScriptBridge.eval("Math.round(performance.now())", true)) - Time.get_ticks_msec(), 1)
	return 0
