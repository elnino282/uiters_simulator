class_name ServerMaintenance
extends RefCounted
## A deploy's notice to the players (OPS-03, docs/DEPLOYMENT.md §3). deploy/remote/activate.sh writes
## `maintenance.json` ({"at": <unix>, "text": ...}) beside the database a minute before it recreates the server.
## NetServer reads it every CHECK_SECONDS: while it is there each logged-in player is told once, over the existing
## announcement channel, and no new match or lesson starts (NetServer pauses ServerMatchHub and ServerClassroom).
## Each check also writes `status.json` (players online, matches and lessons being played), which activate.sh waits on
## and `deploy/ctl.sh status` prints. A notice for a time before this server started belongs to the deploy that
## started it, and is ignored.

const CHECK_SECONDS := 5.0
const NOTICE_FILE := "maintenance.json"
const STATUS_FILE := "status.json"
const RESTART_FILE := "restart.txt"
const SOON_FORMAT := "Máy chủ cập nhật sau %d giây."
const NOW_TEXT := "Máy chủ sắp cập nhật."
const MAX_TEXT := 200

## The folder of the two files ("": off).
var dir: String
## Unix time this server started.
var started_at: int
## The Unix time of the update announced (0: none) and the line the notice adds.
var at: int = 0
var text: String = ""
## Peers told about the notice at `at`.
var _told: Dictionary[int, bool] = {}


func _init(folder: String, start_time: int) -> void:
	dir = folder
	started_at = start_time


## Reads the notice file; whether a notice is on.
func read() -> bool:
	var path := dir.path_join(NOTICE_FILE)
	var json := FileAccess.get_file_as_string(path) if not dir.is_empty() and FileAccess.file_exists(path) else ""
	var notice := parse(json, started_at)
	var new_at := int(notice.get("at", 0))
	if new_at != at:
		_told.clear()
	at = new_at
	text = str(notice.get("text", ""))
	return at > 0


## {at, text} of a notice file's JSON; {} for none, a bad file, or a time before `start_time`.
static func parse(json: String, start_time: int) -> Dictionary:
	var data: Variant = JSON.parse_string(json) if not json.is_empty() else null
	if not data is Dictionary or not (typeof(data.get("at")) in [TYPE_INT, TYPE_FLOAT]):
		return {}
	var when := int(data.at)
	if when <= start_time:
		return {}
	return {"at": when, "text": str(data.get("text", "")).strip_edges().left(MAX_TEXT)}


## When a script last restarted the server on purpose (`restart.txt`, written by deploy/remote/common.sh), 0 for never. The
## file is good for one start: a server that then goes down again did not mean to.
static func take_restart(folder: String) -> int:
	var path := folder.path_join(RESTART_FILE)
	if folder.is_empty() or not FileAccess.file_exists(path):
		return 0
	var when := int(FileAccess.get_file_as_string(path))
	DirAccess.remove_absolute(path)
	return when


## Of `peers`, the ones not told about the current notice yet; each is returned once.
func to_tell(peers: Array[int]) -> Array[int]:
	var out: Array[int] = []
	if at <= 0:
		return out
	for peer in peers:
		if not _told.has(peer):
			_told[peer] = true
			out.append(peer)
	return out


## The line the players read at Unix time `now`: the seconds left (whole CHECK_SECONDS steps), then the notice's own text.
func message(now: int) -> String:
	var step := int(CHECK_SECONDS)
	var left := maxi(at - now, 0)
	left -= left % step
	var line := SOON_FORMAT % left if left > 0 else NOW_TEXT
	return line if text.is_empty() else "%s %s" % [line, text]


## Writes status.json for the deploy scripts (atomically: a temporary file, then a rename).
func write_status(now: int, online: int, matches: int, lessons: int) -> void:
	if dir.is_empty():
		return
	var path := dir.path_join(STATUS_FILE)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"at": now, "online": online, "matches": matches, "lessons": lessons}))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)
