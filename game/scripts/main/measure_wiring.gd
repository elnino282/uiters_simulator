class_name MeasureWiring
extends RefCounted
## Tells the server what only the client can measure, for ServerMeasure's anonymous lines (PX-49): how long the game took
## to open and whether a friend's link opened it, once, on the first connection; and the median of the frames per second
## in a room, every minute. Nothing waits for it: with the server gone or not listening, the game plays on unchanged.
## With Cài đặt › Quyền riêng tư › Số đo ẩn danh off it tells only that, on every connection, and the server keeps no line.

const SAMPLE_SECONDS := 1.0
## Samples between two reports.
const REPORT_EVERY := 60
const FPS_MAX := 240

## Whether the player lets this device be measured (SettingsPage.measures).
var allowed: Callable = func() -> bool: return true
## Tests replace it.
var frames_per_second: Callable = func() -> int: return int(Engine.get_frames_per_second())
var _net: NetClient
## What the first connection tells; {} once told.
var _opening: Dictionary = {}
## How many samples had each frame rate.
var _counts := PackedInt32Array()
var _samples := 0


## `link` is the kind of friend's link the page was opened with ("match", "room": ServerMeasure.LINKS) or "".
func _init(net: NetClient, link: String = "") -> void:
	_net = net
	_counts.resize(FPS_MAX + 1)
	_opening = {"load": _load_ms()}
	if not link.is_empty():
		_opening["link"] = link
	net.connected.connect(_on_connected)
	var timer := Timer.new()
	timer.name = "Measure"
	timer.wait_time = SAMPLE_SECONDS
	timer.autostart = true
	timer.timeout.connect(sample)
	net.add_child(timer)


func _on_connected() -> void:
	if not allowed.call():
		_opening = {}
		_net.send_measure({"off": true})
	elif not _opening.is_empty():
		_net.send_measure(_opening)
		_opening = {}


## The setting changed. Off ends the visit under way for the server; on counts from the next connection.
func setting_changed() -> void:
	if not allowed.call():
		_on_connected()


## One look at the frame rate; only in a room, where the game is really running.
func sample() -> void:
	if _net.room_code.is_empty() or not allowed.call():
		return
	_counts[clampi(int(frames_per_second.call()), 0, FPS_MAX)] += 1
	_samples += 1
	if _samples % REPORT_EVERY == 0:
		_net.send_measure({"fps": median()})


func median() -> int:
	var seen := 0
	for fps in _counts.size():
		seen += _counts[fps]
		if seen * 2 >= _samples and seen > 0:
			return fps
	return 0


## Milliseconds from opening the page until the engine started: the download. The time since then is left out, as the
## player may have waited at the title screen. An installed game downloads nothing: 0.
static func _load_ms() -> int:
	if OS.has_feature("web"):
		return maxi(int(JavaScriptBridge.eval("Math.round(performance.now())", true)) - Time.get_ticks_msec(), 1)
	return 0
