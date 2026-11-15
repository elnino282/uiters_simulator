class_name AccountStore
extends RefCounted
## Player accounts on the server (G3, PD-048): the only class that talks to SQLite (godot-sqlite). One row per Google
## account in `players(id, google_sub, name, major, avatar_json, created_at, progress_json)`; `meta` holds the schema
## version. Schema 2 (G5) adds `progress_json` (GameState.to_progress_json: first-quest steps and items); open()
## migrates a schema 1 file in place. Only
## the server opens it; the database file lives beside the server (default `user://uiters.db`, `-- --db <path>`), and
## tests use ":memory:". Swapping the database later means replacing this class only.

const SCHEMA_VERSION := 2
const DEFAULT_PATH := "user://uiters.db"
const MEMORY := ":memory:"

## The godot-sqlite object, untyped so that clients (the Web build has no GDExtension) never need the class.
var _db: Object = null


## Opens (and creates or migrates) the database at `path`. False if SQLite is unavailable or the file cannot open.
func open(path: String = DEFAULT_PATH) -> bool:
	if not ClassDB.class_exists(&"SQLite"):
		push_error("AccountStore: the godot-sqlite extension is not loaded")
		return false
	_db = ClassDB.instantiate(&"SQLite")
	_db.set(&"path", path if path == MEMORY else ProjectSettings.globalize_path(path))
	_db.set(&"verbosity_level", 0)
	if not _db.call(&"open_db"):
		_db = null
		return false
	_exec("CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
	_exec("""CREATE TABLE IF NOT EXISTS players (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		google_sub TEXT NOT NULL UNIQUE,
		name TEXT NOT NULL DEFAULT '',
		major TEXT NOT NULL DEFAULT '',
		avatar_json TEXT NOT NULL DEFAULT '',
		created_at TEXT NOT NULL,
		progress_json TEXT NOT NULL DEFAULT '')""")
	_exec("INSERT OR IGNORE INTO meta (key, value) VALUES ('schema_version', ?)", [str(SCHEMA_VERSION)])
	_migrate()
	return true


## Schema 1 (G3) → 2 (G5): adds players.progress_json; existing accounts keep their rows and start without progress.
func _migrate() -> void:
	if schema_version() < 2:
		var columns := _select("PRAGMA table_info(players)").map(func(row: Dictionary) -> String: return str(row.name))
		if not columns.has("progress_json"):
			_exec("ALTER TABLE players ADD COLUMN progress_json TEXT NOT NULL DEFAULT ''")
	_exec("UPDATE meta SET value = ? WHERE key = 'schema_version'", [str(SCHEMA_VERSION)])


func is_open() -> bool:
	return _db != null


func close() -> void:
	if _db != null:
		_db.call(&"close_db")
		_db = null


func schema_version() -> int:
	var rows := _select("SELECT value FROM meta WHERE key = 'schema_version'")
	return int(rows[0].value) if not rows.is_empty() else 0


## The account of Google subject `sub`, created with `name` if it is new: {id, name, major, avatar_json, is_new}.
func find_or_create(sub: String, name: String) -> Dictionary:
	var rows := _select("SELECT id, name, major, avatar_json FROM players WHERE google_sub = ?", [sub])
	if not rows.is_empty():
		return {"id": int(rows[0].id), "name": str(rows[0].name), "major": str(rows[0].major),
				"avatar_json": str(rows[0].avatar_json), "is_new": false}
	_exec("INSERT INTO players (google_sub, name, created_at) VALUES (?, ?, ?)",
			[sub, name, Time.get_datetime_string_from_system(true)])
	return {"id": int(_db.get(&"last_insert_rowid")), "name": name, "major": "", "avatar_json": "", "is_new": true}


## The character creator's result (G4): display name, major ID and look.
func set_profile(id: int, name: String, major: String, avatar_json: String) -> void:
	_exec("UPDATE players SET name = ?, major = ?, avatar_json = ? WHERE id = ?", [name, major, avatar_json, id])


## The account's progress (G5): GameState.to_progress_json, or "" for a new player.
func set_progress(id: int, progress_json: String) -> void:
	_exec("UPDATE players SET progress_json = ? WHERE id = ?", [progress_json, id])


func set_avatar(id: int, avatar_json: String) -> void:
	_exec("UPDATE players SET avatar_json = ? WHERE id = ?", [avatar_json, id])


func set_name(id: int, name: String) -> void:
	_exec("UPDATE players SET name = ? WHERE id = ?", [name, id])


## The row of account `id` (empty if none).
func player(id: int) -> Dictionary:
	var rows := _select("SELECT id, google_sub, name, major, avatar_json, created_at, progress_json FROM players WHERE id = ?", [id])
	return rows[0] if not rows.is_empty() else {}


func count() -> int:
	var rows := _select("SELECT COUNT(*) AS n FROM players")
	return int(rows[0].n) if not rows.is_empty() else 0


func _exec(sql: String, bindings: Array = []) -> bool:
	return _db.call(&"query_with_bindings", sql, bindings)


func _select(sql: String, bindings: Array = []) -> Array:
	if not _exec(sql, bindings):
		return []
	return (_db.get(&"query_result") as Array).duplicate(true)
