class_name ServerMeasure
extends RefCounted
## Anonymous measurements (PX-49, PD-122): one line of JSON for each visit (a connection), written when it ends to
## `measure/<day>.jsonl` beside the database, for the funnel of tools/playtest_report.py. The accounts database does not
## hold them, so neither do its backups. A line has no account, name, address, clock time, chat or position: only how
## many seconds into the visit each step came, and a random ID for the person that is forgotten when the day ends (or
## the server restarts), so two days of one person cannot be put together. Files are deleted after KEEP_DAYS.
## The page's privacy.html lists what is kept: change both together.
##
## A line: {p: the day's person ID ("" when nobody logged in), len: seconds the visit lasted, load: ms the page
## took to download and start the game, 0 for an installed one (only on the first connection of an opened page), link: "match" or "room" when it was
## opened with a friend's link, asked / login / campus: seconds to the first login request (a saved session asks by itself), the login and the first room,
## from: steps of the first quest done before the visit, steps: {step number: seconds}, plays: {game: [started,
## finished]}, first_play: seconds, room: people in the room at the end, fps: the client's median}.
## A key is left out when it did not happen. A player who turned the measurements off leaves no line at all.

const FOLDER := "measure"
const KEEP_DAYS := 90
## Online matches of every sport count under one name: the database has them by sport.
const ONLINE := "online"
const LINKS := ["match", "room"]
const REPORT_MAX := 120
const LOAD_MAX_MS := 600000
const FPS_MAX := 240
## Reports a connection may send: a few at once, then one every ten seconds.
const REPORT_RATE := 0.1
const REPORT_BURST := 5.0

## The folder of the files ("": nothing is measured). A folder that cannot be written turns it off until a restart.
var dir: String
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## peer → {at: Unix seconds, day, line}.
var _visits: Dictionary[int, Dictionary] = {}
## Account → today's random ID.
var _people: Dictionary[int, String] = {}
var _people_day := 0
var _limit := RateLimit.new(REPORT_RATE, REPORT_BURST)


func _init(folder: String) -> void:
	dir = folder


func opened(peer_id: int) -> void:
	if not dir.is_empty():
		var now := int(clock.call())
		_visits[peer_id] = {"at": now, "day": DailyRules.day_of(now), "line": {"p": ""}}


## What only the client knows (MeasureWiring): {load, link} on its first connection, {fps} once a minute, or {off}: the
## player does not want to be measured, so what the visit has so far is dropped and nothing of it is written.
func report(peer_id: int, kind: String, json: String) -> void:
	if kind != NetLobby.MEASURE or not _visits.has(peer_id) or json.length() > REPORT_MAX or not _limit.allow(peer_id, float(clock.call())):
		return
	var parser := JSON.new()
	if parser.parse(json) != OK or not parser.data is Dictionary:
		return
	var data: Dictionary = parser.data
	if data.get("off") is bool and data.off:
		_visits.erase(peer_id)
		return
	var line: Dictionary = _visits[peer_id].line
	if _is_number(data.get("load")) and not line.has("load"):
		line.load = clampi(int(data.load), 0, LOAD_MAX_MS)
	if data.get("link") is String and LINKS.has(data.link):
		line.link = data.link
	if _is_number(data.get("fps")):
		line.fps = clampi(int(data.fps), 0, FPS_MAX)


func login_asked(peer_id: int) -> void:
	_mark(peer_id, "asked")


## `quest_step`: the steps of the first quest the account has done already.
func logged_in(peer_id: int, account: int, quest_step: int) -> void:
	if not _visits.has(peer_id):
		return
	var visit: Dictionary = _visits[peer_id]
	_mark(peer_id, "login")
	visit.line.p = _person(account, visit.day)
	visit.line.from = quest_step


func in_room(peer_id: int) -> void:
	_mark(peer_id, "campus")


## `peers` are the members of one room now.
func counted(peers: Array[int]) -> void:
	for peer in peers:
		if _visits.has(peer):
			_visits[peer].line.room = peers.size()


## The account has done `step` steps of the first quest; the ones done in this visit get their time.
func quest_step(peer_id: int, step: int) -> void:
	if not _visits.has(peer_id):
		return
	var line: Dictionary = _visits[peer_id].line
	var steps: Dictionary = line.get("steps", {})
	for number in range(int(line.get("from", 0)) + 1, step + 1):
		if not steps.has(str(number)):
			steps[str(number)] = _seconds(peer_id)
			line.steps = steps


func play_started(peer_id: int, game: String) -> void:
	_mark(peer_id, "first_play")
	_count(peer_id, game, 0)


func play_finished(peer_id: int, game: String) -> void:
	_count(peer_id, game, 1)


## A game the server ran itself is told of once, when it ends (an online match, a lesson).
func played(peer_id: int, game: String) -> void:
	play_started(peer_id, game)
	play_finished(peer_id, game)


## The visit is over: its line is written.
func closed(peer_id: int) -> void:
	_limit.forget(peer_id)
	if not _visits.has(peer_id):
		return
	var visit: Dictionary = _visits[peer_id]
	visit.line.len = _seconds(peer_id)
	_visits.erase(peer_id)
	_write(int(visit.day), visit.line)


## The server stops: every open visit ends now.
func close_all() -> void:
	for peer: int in _visits.keys():
		closed(peer)


## Deletes the files of days KEEP_DAYS or more before `now` and forgets yesterday's people (ServerCleanup, every hour).
func prune(now: int) -> void:
	var today := DailyRules.day_of(now)
	if _people_day != today:
		_people.clear()
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		var date := file.trim_suffix(".jsonl")
		if file.ends_with(".jsonl") and date < date_of(today - KEEP_DAYS + 1):
			DirAccess.remove_absolute(dir.path_join(file))


## Day `day` (DailyRules.day_of) as YYYY-MM-DD.
static func date_of(day: int) -> String:
	return Time.get_date_string_from_unix_time(day * DailyRules.DAY)


func _write(day: int, line: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(date_of(day) + ".jsonl")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		push_warning("ServerMeasure: cannot write %s (%s); measuring is off" % [path, error_string(FileAccess.get_open_error())])
		dir = ""
		_visits.clear()
		return
	file.seek_end()
	file.store_line(JSON.stringify(line))


func _person(account: int, day: int) -> String:
	if _people_day != day:
		_people.clear()
		_people_day = day
	if not _people.has(account):
		_people[account] = Crypto.new().generate_random_bytes(6).hex_encode()
	return _people[account]


func _seconds(peer_id: int) -> int:
	return maxi(int(clock.call()) - int(_visits[peer_id].at), 0)


func _mark(peer_id: int, key: String) -> void:
	if _visits.has(peer_id) and not (_visits[peer_id].line as Dictionary).has(key):
		_visits[peer_id].line[key] = _seconds(peer_id)


func _count(peer_id: int, game: String, at: int) -> void:
	if not _visits.has(peer_id):
		return
	var line: Dictionary = _visits[peer_id].line
	var plays: Dictionary = line.get_or_add("plays", {})
	var counts: Array = plays.get_or_add(game, [0, 0])
	counts[at] += 1


static func _is_number(value: Variant) -> bool:
	return value is int or value is float
