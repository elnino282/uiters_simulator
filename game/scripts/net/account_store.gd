class_name AccountStore
extends RefCounted
## Player accounts on the server (G3, PD-048): the only class that talks to SQLite (godot-sqlite). One row per Google
## account in `players(id, google_sub, name, major, avatar_json, created_at, progress_json)`; `meta` holds the schema
## version. Schema 2 (G5) adds `progress_json` (GameState.to_progress_json: first-quest steps and items); schema 3
## (G6b) adds `scores(id, player_id, game, song_id, score, accuracy, detail_json, created_at)` (one row per accepted
## minigame round, `created_at` in Unix seconds) for records and leaderboards; open() migrates older files in place.
## Only
## the server opens it; the database file lives beside the server (default `user://uiters.db`, `-- --db <path>`), and
## tests use ":memory:". Swapping the database later means replacing this class only.

const SCHEMA_VERSION := 3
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
	_exec("""CREATE TABLE IF NOT EXISTS scores (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		player_id INTEGER NOT NULL REFERENCES players(id),
		game TEXT NOT NULL,
		song_id TEXT NOT NULL DEFAULT '',
		score INTEGER NOT NULL,
		accuracy REAL NOT NULL DEFAULT 0,
		detail_json TEXT NOT NULL DEFAULT '',
		created_at INTEGER NOT NULL)""")
	_exec("CREATE INDEX IF NOT EXISTS scores_by_game ON scores (game, created_at)")
	_exec("CREATE INDEX IF NOT EXISTS scores_by_song ON scores (game, song_id, created_at)")
	return true


## Schema 1 (G3) → 2 (G5): adds players.progress_json; existing accounts keep their rows and start without progress.
## Schema 2 → 3 (G6b) only adds the scores table (created in open()).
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


## Saves an accepted round of `game` (G6b): its score, accuracy (0 to 1) and details, at Unix time `at`. `song_id`
## names what was played inside the game (a piano song and difficulty, G7); "" for games without songs.
func add_score(player_id: int, game: String, score: int, accuracy: float, detail_json: String, at: int, song_id: String = "") -> void:
	_exec("INSERT INTO scores (player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
			[player_id, game, song_id, score, accuracy, detail_json, at])


## The best score of `player_id` in `game` (and `song_id`) since Unix time `since` (-1 if none).
func best_score(player_id: int, game: String, since: int = 0, song_id: String = "") -> int:
	var rows := _select("SELECT MAX(score) AS best FROM scores WHERE player_id = ? AND game = ? AND song_id = ? AND created_at >= ?",
			[player_id, game, song_id, since])
	return int(rows[0].best) if not rows.is_empty() and rows[0].best != null else -1


## The accuracy (0 to 1) of that best round (-1 if none).
func best_accuracy(player_id: int, game: String, song_id: String = "") -> float:
	var rows := _select("""SELECT accuracy FROM scores WHERE player_id = ? AND game = ? AND song_id = ?
		ORDER BY score DESC, created_at ASC LIMIT 1""", [player_id, game, song_id])
	return float(rows[0].accuracy) if not rows.is_empty() else -1.0


## The leaderboard of `game` (and `song_id`) since `since`: each player's best score, highest first (then the
## earliest to reach it), at most `limit` rows of {player_id, name, score}.
func board(game: String, since: int, limit: int, song_id: String = "") -> Array[Dictionary]:
	var rows := _select("""SELECT s.player_id AS player_id, p.name AS name, MAX(s.score) AS score, MIN(s.created_at) AS first
		FROM scores s JOIN players p ON p.id = s.player_id
		WHERE s.game = ? AND s.song_id = ? AND s.created_at >= ? AND s.score = (SELECT MAX(score) FROM scores
			WHERE player_id = s.player_id AND game = s.game AND song_id = s.song_id AND created_at >= ?)
		GROUP BY s.player_id ORDER BY score DESC, first ASC, s.player_id ASC LIMIT ?""", [game, song_id, since, since, limit])
	var out: Array[Dictionary] = []
	for row: Dictionary in rows:
		out.append({"player_id": int(row.player_id), "name": str(row.name), "score": int(row.score)})
	return out


## The 1-based rank of `player_id` on that leaderboard (0 if not on it).
func rank_of(player_id: int, game: String, since: int, song_id: String = "") -> int:
	var best := best_score(player_id, game, since, song_id)
	if best < 0:
		return 0
	var rows := _select("""SELECT COUNT(*) AS n FROM (SELECT player_id, MAX(score) AS best FROM scores
		WHERE game = ? AND song_id = ? AND created_at >= ? GROUP BY player_id) WHERE best > ?""", [game, song_id, since, best])
	return int(rows[0].n) + 1 if not rows.is_empty() else 0


func _exec(sql: String, bindings: Array = []) -> bool:
	return _db.call(&"query_with_bindings", sql, bindings)


func _select(sql: String, bindings: Array = []) -> Array:
	if not _exec(sql, bindings):
		return []
	return (_db.get(&"query_result") as Array).duplicate(true)
