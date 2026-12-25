class_name ServerHealth
extends RefCounted
## How the game server is doing (PD-128): one sample a minute kept in memory for RING minutes, one line every
## LINE_SAMPLES of them in `health/<day>.jsonl` beside the database (KEEP_DAYS), the server's grouped errors
## (ErrorLog, `health/errors.json`) and the alerts (HealthRules). Counts of the whole server only: no account, no name, no
## address, no room.
##
## A sample: {at, online, matches, lessons, opened: connections, logins, refused: logins refused, back: accounts online
## again right after a connection ended (ServerActivity), late: frames more than HealthRules.LATE_USEC after the one
## before, gap: ms of the longest such wait, work: ms of the longest physics step, errors, mem: MB (Linux only), disk:
## MB left, db_down, ping and fps: medians of what the clients report, only from HealthRules.PEOPLE of them on}.
## A line is the same over five minutes: the most online, sums of the counts, the worst gap and step. `{at, alert, on,
## value}` marks an alert, `{at, start, planned}` a start, `{at, posted: alert}` a post to Discord.

const FOLDER := "health"
const ERRORS_FILE := "errors.json"
const KEEP_DAYS := 30
const SAMPLE_SECONDS := 60
const LINE_SAMPLES := 5
const RING := 180
const SUMS := ["opened", "logins", "refused", "back", "late", "errors"]
const MOST := ["online", "matches", "lessons", "gap", "work"]
const LATEST := ["mem", "disk", "ping", "fps"]
## A start this soon after a script's restart is that one.
const PLANNED_SECONDS := 1800
const WARM_USEC := 5_000_000

## The folder of the files ("": only in memory).
var dir: String
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## {online, matches, lessons} now.
var look: Callable = func() -> Dictionary: return {"online": 0, "matches": 0, "lessons": 0}
## {ping, fps} of the clients now (ServerMeasure.live), or {}.
var clients: Callable = func() -> Dictionary: return {}
## Whether the database answers.
var database_answers: Callable = func() -> bool: return true
## Posts a line to the moderators' Discord channel (ServerDiscordFeed.alert).
var post: Callable = func(_text: String) -> void: pass
var errors := ErrorLog.new()
var started_at := 0
var samples: Array[Dictionary] = []
## Alert → {since, value, good} (HealthRules.step).
var alerts: Dictionary = {}
var _counts: Dictionary[String, int] = {}
var _late := 0
var _first_usec := 0
var _gap := 0
var _work := 0.0
var _last_usec := 0
var _next_second := 0
var _next_sample := 0
var _unwritten: Array[Dictionary] = []
## Alert → Unix time of its last post, and the ones whose end is still to be posted.
var _posted: Dictionary[String, int] = {}
var _open_posts: Dictionary[String, bool] = {}


func _init(folder: String) -> void:
	dir = folder


## The server started. `meant_at`: when a script restarted it on purpose (ServerMaintenance), 0 for none.
func start(meant_at: int = 0) -> void:
	var now := int(clock.call())
	started_at = now
	_next_sample = now + SAMPLE_SECONDS
	errors.restore(dir.path_join(ERRORS_FILE))
	OS.add_logger(errors)
	if dir.is_empty():
		return
	var planned := absi(now - meant_at) <= PLANNED_SECONDS or _stopped_well()
	# A server that goes down again and again posts once an hour, not at each start.
	var today := DailyRules.day_of(now)
	for line in DayFiles.read(dir, today - 1, today):
		if line.has("posted"):
			_posted[str(line.posted)] = int(line.at)
	_write({"at": now, "start": true, "planned": planned})
	if not planned:
		_write({"at": now, "alert": "restart", "on": true, "value": 1})
		_post("restart", true, 1, now)


func stop() -> void:
	OS.remove_logger(errors)
	if started_at == 0:
		return
	_flush()
	_write({"at": int(clock.call()), "stop": true})
	started_at = 0


## One more `what` (a key of SUMS).
func count(what: String) -> void:
	_counts[what] = int(_counts.get(what, 0)) + 1


## On `physics_frame`; `usec` is the time of a clock that only goes on.
func tick(usec: int) -> void:
	if _first_usec == 0:
		_first_usec = usec
	# The first seconds of a server load its rooms and pages: they are no lag.
	if usec - _first_usec < WARM_USEC:
		_last_usec = usec
		return
	if _last_usec > 0:
		var gap := usec - _last_usec
		_gap = maxi(_gap, gap)
		if gap > HealthRules.LATE_USEC:
			_late += 1
	_last_usec = usec
	if usec < _next_second:
		return
	_next_second = usec + 1_000_000
	_work = maxf(_work, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	var now := int(clock.call())
	if now >= _next_sample:
		_next_sample = now + SAMPLE_SECONDS
		sample(now)


func sample(now: int) -> void:
	var one := {"at": now, "late": _late, "gap": roundi(_gap / 1000.0), "work": snappedf(_work, 0.1)}
	one.merge(look.call())
	one.merge(clients.call())
	_counts.errors = errors.take_count()
	for key: String in SUMS:
		if key != "late":
			one[key] = int(_counts.get(key, 0))
	if not bool(database_answers.call()):
		one.db_down = true
	var mem := memory_mb()
	if mem > 0:
		one.mem = mem
	var folder := DirAccess.open(dir) if DirAccess.dir_exists_absolute(dir) else null
	if folder != null:
		one.disk = folder.get_space_left() / 1048576
	_counts.clear()
	_late = 0
	_gap = 0
	_work = 0.0
	samples.append(one)
	if samples.size() > RING:
		samples.pop_front()
	_unwritten.append(one)
	for change in HealthRules.step(alerts, HealthRules.bad(samples), now):
		_write({"at": now, "alert": change.key, "on": change.on, "value": change.value})
		if not change.on:
			_post(change.key, false, change.value, now)
	# An alert that began too soon after its last post is posted when the hour is over, if it still runs.
	for key: String in alerts:
		if not _open_posts.has(key):
			_post(key, true, alerts[key].value, now)
	if _unwritten.size() >= LINE_SAMPLES:
		_flush()


## Deletes the files older than KEEP_DAYS (ServerCleanup).
func prune(now: int) -> void:
	DayFiles.drop_before(dir, DailyRules.day_of(now) - KEEP_DAYS + 1)


## Several samples, or lines, as one line.
static func line_of(some: Array[Dictionary]) -> Dictionary:
	var out := {"at": some[-1].at, "minutes": _total(some, "minutes", "", 1), "online_sum": _total(some, "online_sum", "online", 0)}
	for key: String in SUMS:
		out[key] = _total(some, key, "", 0)
	for key: String in MOST:
		out[key] = some.reduce(func(most: float, one: Dictionary) -> float: return maxf(most, float(one.get(key, 0))), 0.0)
	for key: String in LATEST:
		for one in some:
			if one.has(key):
				out[key] = one[key]
	return out


static func _total(some: Array[Dictionary], key: String, other: String, without: int) -> int:
	return some.reduce(func(total: int, one: Dictionary) -> int: return total + int(one.get(key, one.get(other, without))), 0)


## What the page shows of the last `days` days up to day `today`: {lines, at most a few hundred of them, history: the
## alerts and starts}. Static and without shared state: it runs on a worker thread.
static func report(folder: String, days: int, today: int) -> Dictionary:
	var span := 300 if days == 1 else 3600 if days <= 7 else 4 * 3600
	var groups := {}
	var history: Array[Dictionary] = []
	for line in DayFiles.read(folder, today - days + 1, today):
		if line.has("minutes"):
			(groups.get_or_add(int(line.at) / span, [] as Array[Dictionary]) as Array[Dictionary]).append(line)
		elif line.has("alert") or line.has("start"):
			history.append(line)
	return {"lines": groups.values().map(line_of), "history": history.slice(-100)}


## The process's memory in MB; 0 where /proc is not there (macOS, Windows).
static func memory_mb() -> int:
	var file := FileAccess.open("/proc/self/statm", FileAccess.READ) if OS.get_name() == "Linux" else null
	return resident_mb(file.get_line()) if file != null else 0


## /proc/self/statm: sizes in pages of 4 KB, the second one resident.
static func resident_mb(statm: String) -> int:
	var parts := statm.split(" ", false)
	return int(parts[1]) * 4 / 1024 if parts.size() > 1 else 0


func _flush() -> void:
	if not _unwritten.is_empty():
		_write(line_of(_unwritten))
		_unwritten.clear()
	if not dir.is_empty():
		errors.save(dir.path_join(ERRORS_FILE), int(clock.call()))


## Whether the last line of the last run, however long ago, says that it stopped by itself; true for the first run.
func _stopped_well() -> bool:
	var lines: Variant = DayFiles.read_latest(dir)
	return lines == null or (not lines.is_empty() and lines[-1].has("stop"))


func _write(line: Dictionary) -> void:
	if not dir.is_empty() and not DayFiles.append(dir, DailyRules.day_of(int(line.at)), line):
		push_warning("ServerHealth: cannot write in %s; only the last hours are kept, in memory" % dir)
		dir = ""


## The end of an alert is posted only when its beginning was.
func _post(key: String, on: bool, value: int, now: int) -> void:
	if on and now - int(_posted.get(key, -HealthRules.POST_SECONDS)) < HealthRules.POST_SECONDS:
		return
	if not on and not _open_posts.has(key):
		return
	if on:
		_posted[key] = now
		_write({"at": now, "posted": key})
		if key != "restart":
			_open_posts[key] = true
	else:
		_open_posts.erase(key)
	post.call(HealthRules.post_text(key, on, value))
