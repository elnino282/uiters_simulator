class_name AccountStore
extends RefCounted
## Player accounts on the server (G3, PD-048): the only class that talks to SQLite (godot-sqlite). One row per Google
## account in `players(id, google_sub, name, major, avatar_json, created_at, progress_json)`; `meta` holds the schema
## version. Schema 2 (G5) adds `progress_json` (GameState.to_progress_json: first-quest steps and items); schema 3
## (G6b) adds `scores(id, player_id, game, song_id, score, accuracy, detail_json, created_at)` (one row per accepted
## minigame round, `created_at` in Unix seconds) for records and leaderboards; open() migrates older files in place.
## Schema 4 (G9, PD-056) adds versus ratings and match history: `ratings(player_id, game, rating, wins, losses,
## updated_at)`, `matches(id, game, mode, room, court, score_a, score_b, winner, rated, started_at, ended_at)` and
## `match_players(match_id, player_id, team, seat, left, rating_before, rating_after)`; and `friendships(user_a,
## user_b, status, created_at)` for G10 (user_a asked; status 0 pending, 1 accepted; one row per pair). Writes that
## touch several rows go through transaction().
## Schema 5 (G12, PD-075) adds the ĐRL ledger `drl_events(id, player_id, source, ref, amount, day, created_at)` (one row
## per award, unique per (player_id, source, ref), `day` the Vietnam day number of DailyRules) and three player columns:
## `mssv` (the student number from the UIT email, or a made-up one, PD-100), `drl_total` (a cache of the ledger's sum) and `last_login` (Unix
## seconds of the previous login, for the return bonus).
## Schema 6 (PD-084) adds `blocks(blocker, blocked, created_at)` (one row per player who blocked another),
## `reports(id, reporter, target, reason, room, context_json, created_at, handled)` (the reporter's room chat at the time)
## and two player columns, `chat_muted_until` and `banned_until` (Unix seconds; 0 for none), set by the moderation CLI.
## Schema 7 (PD-088) adds `sessions(token_hash, player_id, expires_at, created_at)`: the SHA-256 of each login session
## token the server handed out (never the token itself) and when it stops being accepted.
## Schema 8 (PD-096) adds `piano_letters(id, from_account, to_account, notes_json, reply_to, created_at, heard)`: the short
## melodies friends send each other, as numbers (PianoLetter), dropped after two weeks.
## Schema 9 (PD-105) adds `discord_links(player_id, discord_user_id, discord_username, discord_display_name,
## discord_linked_at, discord_visible)`: the Discord account a player linked (OAuth2 scope identify), one per player and
## one player per Discord account (UNIQUE). No Discord token is stored; `discord_visible` is 0 (hidden) until the player
## shows it.
## Schema 10 (PD-107) adds `discord_role_sync(player_id, refresh_sealed, key_id, enabled_at, last_push_at, checked_at,
## last_values_json, failures)`: the players who turned on Huy hiệu Discord, with their Discord refresh token sealed by
## DiscordTokenVault (never in clear) and what was last sent to Discord.
## Schema 11 (SEC-L2) adds `sessions.replaced_by`: a session login swaps its token for a new one (rotate_session); the old
## row names its successor and stays valid for a short grace, for one more login only. `created_at` is the time of the
## Google or dev login the chain of tokens started from: every new token keeps it, so the chain has an absolute lifetime.
## Schema 12 (PD-125) adds `admin_audit(id, at, actor, action, target, reason, detail_json)`: one row per change made on
## the admin page or with the moderation CLI (`target` with its kind, "player:12"), and `content_revisions(id, kind,
## body_json, note, actor, created_at, published_at, effective_day)`: the classroom questions and daily challenges the
## owner published (ServerContent; `published_at` 0 is the draft).
## Schema 13 (PD-128) adds `player_days(player_id, day, visits, minutes, last_at)`: one row for each Vietnam day an
## account was online (ServerActivity writes it), for the admin page's active players and retention. The days before it
## are filled in from the rounds, matches, ĐRL and creation dates, with `last_at` 0; `meta.activity_since` is the first
## day the server recorded itself.
## Only the server opens it; the database file lives beside the server (default `user://uiters.db`, `-- --db <path>`), and
## tests use ":memory:". Swapping the database later means replacing this class only.

const SCHEMA_VERSION := 13
## friendships.status.
const FRIEND_PENDING := 0
const FRIEND_ACCEPTED := 1
## players.google_sub of a deleted account starts with it (PD-100).
const DELETED := "deleted:"
const DELETED_NAME := "Đã xóa"
const DEFAULT_PATH := "user://uiters.db"
## `meta`: the first Vietnam day ServerActivity recorded (schema 13).
const META_ACTIVITY := "activity_since"
const MEMORY := ":memory:"
## How long a query waits for a lock another connection holds (the moderation CLI, a backup) before it fails (DATA-05).
const BUSY_TIMEOUT_MS := 200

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
	_exec("PRAGMA busy_timeout = %d" % BUSY_TIMEOUT_MS)
	if not _exec("CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)"):
		close()
		return false
	# DATA-04: deleted rows (a deleted account, an old letter or session) are overwritten with zeros in the file.
	_exec("PRAGMA secure_delete = ON")
	_exec("""CREATE TABLE IF NOT EXISTS players (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		google_sub TEXT NOT NULL UNIQUE,
		name TEXT NOT NULL DEFAULT '',
		major TEXT NOT NULL DEFAULT '',
		avatar_json TEXT NOT NULL DEFAULT '',
		created_at TEXT NOT NULL,
		progress_json TEXT NOT NULL DEFAULT '',
		mssv TEXT NOT NULL DEFAULT '',
		drl_total INTEGER NOT NULL DEFAULT 0,
		last_login INTEGER NOT NULL DEFAULT 0,
		chat_muted_until INTEGER NOT NULL DEFAULT 0,
		banned_until INTEGER NOT NULL DEFAULT 0)""")
	_exec("INSERT OR IGNORE INTO meta (key, value) VALUES ('schema_version', ?)", [str(SCHEMA_VERSION)])
	var before := schema_version()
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
	_exec("""CREATE TABLE IF NOT EXISTS ratings (
		player_id INTEGER NOT NULL REFERENCES players(id),
		game TEXT NOT NULL,
		rating INTEGER NOT NULL,
		wins INTEGER NOT NULL DEFAULT 0,
		losses INTEGER NOT NULL DEFAULT 0,
		updated_at INTEGER NOT NULL,
		PRIMARY KEY (player_id, game))""")
	_exec("""CREATE TABLE IF NOT EXISTS matches (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		game TEXT NOT NULL,
		mode TEXT NOT NULL,
		room TEXT NOT NULL DEFAULT '',
		court TEXT NOT NULL DEFAULT '',
		score_a INTEGER NOT NULL,
		score_b INTEGER NOT NULL,
		winner INTEGER NOT NULL,
		rated INTEGER NOT NULL,
		started_at INTEGER NOT NULL,
		ended_at INTEGER NOT NULL)""")
	_exec("""CREATE TABLE IF NOT EXISTS match_players (
		match_id INTEGER NOT NULL REFERENCES matches(id),
		player_id INTEGER NOT NULL REFERENCES players(id),
		team INTEGER NOT NULL,
		seat INTEGER NOT NULL,
		left INTEGER NOT NULL DEFAULT 0,
		rating_before INTEGER NOT NULL,
		rating_after INTEGER NOT NULL,
		PRIMARY KEY (match_id, player_id))""")
	_exec("""CREATE TABLE IF NOT EXISTS friendships (
		user_a INTEGER NOT NULL REFERENCES players(id),
		user_b INTEGER NOT NULL REFERENCES players(id),
		status INTEGER NOT NULL,
		created_at INTEGER NOT NULL)""")
	_exec("CREATE UNIQUE INDEX IF NOT EXISTS friendships_pair ON friendships (min(user_a, user_b), max(user_a, user_b))")
	_exec("""CREATE TABLE IF NOT EXISTS drl_events (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		player_id INTEGER NOT NULL REFERENCES players(id),
		source TEXT NOT NULL,
		ref TEXT NOT NULL,
		amount INTEGER NOT NULL,
		day INTEGER NOT NULL,
		created_at INTEGER NOT NULL,
		UNIQUE (player_id, source, ref))""")
	_exec("CREATE INDEX IF NOT EXISTS drl_by_day ON drl_events (player_id, day)")
	_exec("""CREATE TABLE IF NOT EXISTS blocks (
		blocker INTEGER NOT NULL REFERENCES players(id),
		blocked INTEGER NOT NULL REFERENCES players(id),
		created_at INTEGER NOT NULL,
		PRIMARY KEY (blocker, blocked))""")
	_exec("""CREATE TABLE IF NOT EXISTS reports (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		reporter INTEGER NOT NULL REFERENCES players(id),
		target INTEGER NOT NULL REFERENCES players(id),
		reason INTEGER NOT NULL,
		room TEXT NOT NULL,
		context_json TEXT NOT NULL,
		created_at INTEGER NOT NULL,
		handled INTEGER NOT NULL DEFAULT 0)""")
	_exec("""CREATE TABLE IF NOT EXISTS sessions (
		token_hash TEXT PRIMARY KEY,
		player_id INTEGER NOT NULL REFERENCES players(id),
		expires_at INTEGER NOT NULL,
		created_at INTEGER NOT NULL,
		replaced_by TEXT NOT NULL DEFAULT '')""")
	_exec("""CREATE TABLE IF NOT EXISTS piano_letters (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		from_account INTEGER NOT NULL REFERENCES players(id),
		to_account INTEGER NOT NULL REFERENCES players(id),
		notes_json TEXT NOT NULL,
		reply_to INTEGER NOT NULL DEFAULT 0,
		created_at INTEGER NOT NULL,
		heard INTEGER NOT NULL DEFAULT 0)""")
	_exec("CREATE INDEX IF NOT EXISTS piano_letters_to ON piano_letters (to_account, created_at)")
	_exec("""CREATE TABLE IF NOT EXISTS discord_links (
		player_id INTEGER PRIMARY KEY REFERENCES players(id),
		discord_user_id TEXT NOT NULL UNIQUE,
		discord_username TEXT NOT NULL,
		discord_display_name TEXT NOT NULL DEFAULT '',
		discord_linked_at INTEGER NOT NULL,
		discord_visible INTEGER NOT NULL DEFAULT 0)""")
	_exec("""CREATE TABLE IF NOT EXISTS discord_role_sync (
		player_id INTEGER PRIMARY KEY REFERENCES players(id),
		refresh_sealed TEXT NOT NULL,
		key_id TEXT NOT NULL,
		enabled_at INTEGER NOT NULL,
		last_push_at INTEGER NOT NULL DEFAULT 0,
		checked_at INTEGER NOT NULL DEFAULT 0,
		last_values_json TEXT NOT NULL DEFAULT '',
		failures INTEGER NOT NULL DEFAULT 0)""")
	# A server older than schema 9 or 10 (a rollback) deletes accounts and unlinks without these tables: drop what it
	# left behind.
	_exec("DELETE FROM discord_links WHERE player_id IN (SELECT id FROM players WHERE google_sub LIKE ?)", [DELETED + "%"])
	_exec("DELETE FROM discord_role_sync WHERE player_id NOT IN (SELECT player_id FROM discord_links)")
	_exec("""CREATE TABLE IF NOT EXISTS admin_audit (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		at INTEGER NOT NULL,
		actor TEXT NOT NULL,
		action TEXT NOT NULL,
		target TEXT NOT NULL DEFAULT '',
		reason TEXT NOT NULL DEFAULT '',
		detail_json TEXT NOT NULL DEFAULT '')""")
	_exec("CREATE INDEX IF NOT EXISTS admin_audit_by_target ON admin_audit (target, id)")
	_exec("""CREATE TABLE IF NOT EXISTS content_revisions (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		kind TEXT NOT NULL,
		body_json TEXT NOT NULL,
		note TEXT NOT NULL DEFAULT '',
		actor TEXT NOT NULL,
		created_at INTEGER NOT NULL,
		published_at INTEGER NOT NULL DEFAULT 0,
		effective_day INTEGER NOT NULL DEFAULT 0)""")
	_exec("CREATE INDEX IF NOT EXISTS content_revisions_by_kind ON content_revisions (kind, id)")
	# The same for the words an admin wrote about an account that was deleted meanwhile (schema 12).
	_exec("""UPDATE admin_audit SET reason = '', detail_json = '' WHERE (reason != '' OR detail_json != '')
			AND target IN (SELECT 'player:' || id FROM players WHERE google_sub LIKE ?)""", [DELETED + "%"])
	_exec("""CREATE TABLE IF NOT EXISTS player_days (
		player_id INTEGER NOT NULL REFERENCES players(id),
		day INTEGER NOT NULL,
		visits INTEGER NOT NULL DEFAULT 0,
		minutes INTEGER NOT NULL DEFAULT 0,
		last_at INTEGER NOT NULL DEFAULT 0,
		PRIMARY KEY (player_id, day)) WITHOUT ROWID""")
	_exec("CREATE INDEX IF NOT EXISTS player_days_by_day ON player_days (day)")
	_create_lookup_indexes()
	if before < 13:
		_fill_days()
	# The first whole day this server records: after an upgrade, tomorrow.
	_exec("INSERT OR IGNORE INTO meta (key, value) VALUES (?, ?)",
			[META_ACTIVITY, str(DailyRules.day_of(int(Time.get_unix_time_from_system())) + int(before < 13))])
	# And the date an account deleted by an older server was created.
	_exec("UPDATE players SET created_at = '' WHERE created_at != '' AND google_sub LIKE ?", [DELETED + "%"])
	# The same for the days of an account a server older than schema 13 deleted.
	_exec("DELETE FROM player_days WHERE player_id IN (SELECT id FROM players WHERE google_sub LIKE ?)", [DELETED + "%"])
	if not _verify_usable():
		close()
		return false
	return true


## Confirms the opened database can read its schema version and players table and can write without leaving rows or
## consuming account IDs (TB-02). Any pending transaction from the probe is always rolled back.
func _verify_usable() -> bool:
	var ver: Variant = read("SELECT value FROM meta WHERE key = 'schema_version'")
	if ver == null or (ver as Array).is_empty() or int((ver as Array)[0].value) != SCHEMA_VERSION:
		return false
	if read("SELECT 1 FROM players LIMIT 1") == null:
		return false
	if not _exec("BEGIN IMMEDIATE"):
		return false
	var write_ok := _exec("INSERT OR REPLACE INTO meta (key, value) VALUES ('_open_probe', '1')")
	var rollback_ok := _exec("ROLLBACK")
	return write_ok and rollback_ok


## Schema 13: the days each account is known to have played, from what the tables hold about it. Runs again after a
## rollback to an older server, for the days that one did not record. When it fails (a lock), the next start tries again.
func _fill_days() -> void:
	if not _exec("""INSERT OR IGNORE INTO player_days (player_id, day)
			SELECT id, (CAST(strftime('%%s', created_at) AS INTEGER) + %d) / %d FROM players WHERE strftime('%%s', created_at) IS NOT NULL
			UNION SELECT player_id, (created_at + %d) / %d FROM scores
			UNION SELECT mp.player_id, (m.ended_at + %d) / %d FROM match_players mp JOIN matches m ON m.id = mp.match_id
			UNION SELECT player_id, day FROM drl_events""" % [DailyRules.TIME_ZONE, DailyRules.DAY, DailyRules.TIME_ZONE,
			DailyRules.DAY, DailyRules.TIME_ZONE, DailyRules.DAY]):
		push_warning("AccountStore: the played days were not filled in: %s" % _db.get(&"error_message"))
		_exec("UPDATE meta SET value = '12' WHERE key = 'schema_version'")


## PERF-06: the per-player lookups read one player's rows instead of scanning the table (scores: a player's rounds,
## best score and last details; sessions: rotation and log out everywhere; friendships: either side of a pair;
## match_players: the rated meetings). Only indexes: no table or saved value changes, and an older server opens the
## file as it was.
func _create_lookup_indexes() -> void:
	_exec("CREATE INDEX IF NOT EXISTS scores_by_player ON scores (player_id, game, song_id, created_at)")
	_exec("CREATE INDEX IF NOT EXISTS sessions_by_player ON sessions (player_id)")
	_exec("CREATE INDEX IF NOT EXISTS sessions_by_replaced ON sessions (replaced_by)")
	_exec("CREATE INDEX IF NOT EXISTS friendships_by_a ON friendships (user_a, status)")
	_exec("CREATE INDEX IF NOT EXISTS friendships_by_b ON friendships (user_b, status)")
	_exec("CREATE INDEX IF NOT EXISTS match_players_by_player ON match_players (player_id, match_id)")
	# The admin page's counts over a range of days (PD-128).
	_exec("CREATE INDEX IF NOT EXISTS scores_by_time ON scores (created_at, game, player_id)")
	_exec("CREATE INDEX IF NOT EXISTS matches_by_end ON matches (ended_at)")
	_exec("CREATE INDEX IF NOT EXISTS drl_by_time ON drl_events (day, source, player_id)")


## Schema 1 (G3) → 2 (G5): adds players.progress_json; existing accounts keep their rows and start without progress.
## Schema 2 → 3 (G6b) only adds the scores table and 3 → 4 (G9) the rating, match and friendship tables (created in
## open()). 4 → 5 (G12) adds the players columns mssv, drl_total and last_login; the ledger table is created in open().
## 5 → 6 (PD-084) adds the players columns chat_muted_until and banned_until; blocks and reports are created in open().
## 6 → 7 (PD-088) only adds the sessions table, 7 → 8 (PD-096) the piano_letters table, 8 → 9 (PD-105) the
## discord_links table and 9 → 10 (PD-107) the discord_role_sync table (created in open()). 10 → 11 (SEC-L2) adds the
## sessions column replaced_by; existing sessions keep their rows (none is replaced yet). 11 → 12 (PD-125) only adds the
## admin_audit and content_revisions tables (created in open()). 12 → 13 (PD-128) adds the player_days table, filled in
## by _fill_days().
func _migrate() -> void:
	var columns := _select("PRAGMA table_info(players)").map(func(row: Dictionary) -> String: return str(row.name))
	if schema_version() < 2 and not columns.has("progress_json"):
		_exec("ALTER TABLE players ADD COLUMN progress_json TEXT NOT NULL DEFAULT ''")
	if schema_version() < 5:
		if not columns.has("mssv"):
			_exec("ALTER TABLE players ADD COLUMN mssv TEXT NOT NULL DEFAULT ''")
		if not columns.has("drl_total"):
			_exec("ALTER TABLE players ADD COLUMN drl_total INTEGER NOT NULL DEFAULT 0")
		if not columns.has("last_login"):
			_exec("ALTER TABLE players ADD COLUMN last_login INTEGER NOT NULL DEFAULT 0")
	if schema_version() < 6:
		if not columns.has("chat_muted_until"):
			_exec("ALTER TABLE players ADD COLUMN chat_muted_until INTEGER NOT NULL DEFAULT 0")
		if not columns.has("banned_until"):
			_exec("ALTER TABLE players ADD COLUMN banned_until INTEGER NOT NULL DEFAULT 0")
	if schema_version() < 11:
		# A file older than schema 7 has no sessions table yet: open() creates it with the column.
		var session_columns := _select("PRAGMA table_info(sessions)").map(func(row: Dictionary) -> String: return str(row.name))
		if not session_columns.is_empty() and not session_columns.has("replaced_by"):
			_exec("ALTER TABLE sessions ADD COLUMN replaced_by TEXT NOT NULL DEFAULT ''")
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


## The account of Google subject `sub`, created with `name` if it is new: {id, name, major, avatar_json, is_new},
## or {} when the database could not read or write the account (TB-01).
func find_or_create(sub: String, name: String) -> Dictionary:
	if _db == null:
		return {}
	var rows: Variant = read("SELECT id, name, major, avatar_json FROM players WHERE google_sub = ?", [sub])
	if rows == null:
		return {}
	var found := rows as Array
	if not found.is_empty():
		var row: Dictionary = found[0]
		return {"id": int(row.id), "name": str(row.name), "major": str(row.major),
				"avatar_json": str(row.avatar_json), "is_new": false}
	if not _exec("INSERT INTO players (google_sub, name, created_at) VALUES (?, ?, ?)",
			[sub, name, Time.get_datetime_string_from_system(true)]):
		return {}
	var new_id := int(_db.get(&"last_insert_rowid"))
	if new_id <= 0:
		return {}
	return {"id": new_id, "name": name, "major": "", "avatar_json": "", "is_new": true}


## The character creator's result (G4): display name, major ID and look.
func set_profile(id: int, name: String, major: String, avatar_json: String) -> void:
	_write("set_profile", "UPDATE players SET name = ?, major = ?, avatar_json = ? WHERE id = ?",
			[name, major, avatar_json, id])


## The account's progress (G5): GameState.to_progress_json, or "" for a new player.
func set_progress(id: int, progress_json: String) -> void:
	_write("set_progress", "UPDATE players SET progress_json = ? WHERE id = ?", [progress_json, id])


func set_avatar(id: int, avatar_json: String) -> void:
	_exec("UPDATE players SET avatar_json = ? WHERE id = ?", [avatar_json, id])


func set_name(id: int, name: String) -> bool:
	return _exec("UPDATE players SET name = ? WHERE id = ?", [name, id])


## The row of account `id` (empty if none).
func player(id: int) -> Dictionary:
	var rows := _select("""SELECT id, google_sub, name, major, avatar_json, created_at, progress_json, mssv, drl_total,
		last_login, chat_muted_until, banned_until FROM players WHERE id = ?""", [id])
	return rows[0] if not rows.is_empty() else {}


## Like player(), with what a login reads, but null when the query itself failed (e.g. locked), distinct from {} for an
## unknown account (TB-01, TB-07).
func lookup_player(id: int) -> Variant:
	var rows: Variant = read("SELECT name, major, avatar_json, banned_until FROM players WHERE id = ?", [id])
	if rows == null:
		return null
	var found := rows as Array
	return (found[0] as Dictionary).duplicate(true) if not found.is_empty() else {}


## {chat_muted_until, banned_until} of a player ({} for an unknown one): read for every chat line and in every ban
## check, so without the look and the progress that player() reads.
func restrictions(id: int) -> Dictionary:
	var rows := _select("SELECT chat_muted_until, banned_until FROM players WHERE id = ?", [id])
	return rows[0] if not rows.is_empty() else {}


func count() -> int:
	var rows := _select("SELECT COUNT(*) AS n FROM players")
	return int(rows[0].n) if not rows.is_empty() else 0


## The student number (G12c): the one in a UIT email ("" when it is not 8 digits), made up for a player from outside
## UIT (PD-100).
func set_mssv(id: int, mssv: String) -> void:
	_exec("UPDATE players SET mssv = ? WHERE id = ?", [mssv, id])


func mssv_taken(mssv: String) -> bool:
	return not _select("SELECT 1 AS x FROM players WHERE mssv = ? LIMIT 1", [mssv]).is_empty()


## Records a login at Unix time `at` and returns the previous one (0 for none) (G12a, the return bonus).
func touch_login(id: int, at: int) -> int:
	var rows := _select("SELECT last_login FROM players WHERE id = ?", [id])
	var before := int(rows[0].last_login) if not rows.is_empty() else 0
	_exec("UPDATE players SET last_login = ? WHERE id = ?", [at, id])
	return before


## The player deletes their account (PD-100): everything that is theirs goes. The row stays without a name or an owner, so
## that other players' match history and the reports still read; the next login of that Google account makes a new one.
## While a mute or ban runs at Unix time `now`, the row keeps its owner and the blocks against it: deleting lifts neither.
func delete_account(id: int, now: int) -> bool:
	var row := player(id)
	if row.is_empty():
		return false
	var held := int(row.chat_muted_until) > now or int(row.banned_until) > now
	return transaction(func() -> bool:
		for sql: String in ["DELETE FROM sessions WHERE player_id = ?", "DELETE FROM scores WHERE player_id = ?",
				"DELETE FROM ratings WHERE player_id = ?", "DELETE FROM drl_events WHERE player_id = ?",
				"DELETE FROM player_days WHERE player_id = ?",
				"DELETE FROM friendships WHERE ? IN (user_a, user_b)", "DELETE FROM discord_links WHERE player_id = ?",
				"DELETE FROM discord_role_sync WHERE player_id = ?",
				"DELETE FROM piano_letters WHERE ? IN (from_account, to_account)",
				"DELETE FROM blocks WHERE blocker = ?" if held else "DELETE FROM blocks WHERE ? IN (blocker, blocked)"]:
			if not _exec(sql, [id]):
				return false
		# What an admin wrote about the account goes too, unless it explains a mute or ban that still runs.
		if not held and not _exec("UPDATE admin_audit SET reason = '', detail_json = '' WHERE target = ?", [audit_player(id)]):
			return false
		return _exec("""UPDATE players SET google_sub = ?, name = ?, major = '', avatar_json = '', progress_json = '',
				mssv = '', drl_total = 0, last_login = 0, created_at = ? WHERE id = ?""",
				[str(row.google_sub) if held else DELETED + str(id), DELETED_NAME, str(row.created_at) if held else "", id]))


func is_deleted(id: int) -> bool:
	return str(player(id).get("google_sub", "")).begins_with(DELETED)


# --- ĐRL ledger (G12a, PD-075): append only; one row per (player, source, ref) ---

## Adds `amount` ĐRL to `player_id` for (`source`, `ref`) on Vietnam day `day`, and the cached total with it.
## False if that award exists already (nothing changes) or `amount` is not positive.
func add_drl_event(player_id: int, source: String, ref: String, amount: int, day: int, at: int) -> bool:
	if amount <= 0 or drl_has(player_id, source, ref):
		return false
	return transaction(func() -> bool:
		return _exec("INSERT INTO drl_events (player_id, source, ref, amount, day, created_at) VALUES (?, ?, ?, ?, ?, ?)",
				[player_id, source, ref, amount, day, at]) \
				and _exec("UPDATE players SET drl_total = drl_total + ? WHERE id = ?", [amount, player_id]))


func drl_has(player_id: int, source: String, ref: String) -> bool:
	return not _select("SELECT 1 AS x FROM drl_events WHERE player_id = ? AND source = ? AND ref = ?",
			[player_id, source, ref]).is_empty()


## The cached total of `player_id` (0 if none).
func drl_total(player_id: int) -> int:
	var rows := _select("SELECT drl_total FROM players WHERE id = ?", [player_id])
	return int(rows[0].drl_total) if not rows.is_empty() else 0


## The ledger's own sum for `player_id` (the cache can be rebuilt from it).
func drl_sum(player_id: int) -> int:
	var rows := _select("SELECT COALESCE(SUM(amount), 0) AS n FROM drl_events WHERE player_id = ?", [player_id])
	return int(rows[0].n) if not rows.is_empty() else 0


## ĐRL of `player_id` on Vietnam day `day`, from the sources in `sources` (every source when empty).
func drl_on_day(player_id: int, day: int, sources: Array = []) -> int:
	var sql := "SELECT COALESCE(SUM(amount), 0) AS n FROM drl_events WHERE player_id = ? AND day = ?"
	var bindings: Array = [player_id, day]
	if not sources.is_empty():
		sql += " AND source IN (%s)" % ", ".join(sources.map(func(_s: Variant) -> String: return "?"))
		bindings.append_array(sources)
	var rows := _select(sql, bindings)
	return int(rows[0].n) if not rows.is_empty() else 0


## How many awards of `source` `player_id` has from day `first` to day `last` (inclusive).
func drl_count(player_id: int, source: String, first: int, last: int) -> int:
	var rows := _select("SELECT COUNT(*) AS n FROM drl_events WHERE player_id = ? AND source = ? AND day >= ? AND day <= ?",
			[player_id, source, first, last])
	return int(rows[0].n) if not rows.is_empty() else 0


## The days (Vietnam day numbers) from `first` to `last` on which `player_id` has an award of `source`.
func drl_days(player_id: int, source: String, first: int, last: int) -> Array[int]:
	var out: Array[int] = []
	for row: Dictionary in _select("""SELECT DISTINCT day FROM drl_events WHERE player_id = ? AND source = ?
			AND day >= ? AND day <= ? ORDER BY day""", [player_id, source, first, last]):
		out.append(int(row.day))
	return out


## Saves an accepted round of `game` (G6b): its score, accuracy (0 to 1) and details, at Unix time `at`. `song_id`
## names what was played inside the game (a piano song and difficulty, G7); "" for games without songs.
## Returns the row's ID (G12a: the ĐRL ledger refers to it), 0 if the write failed.
func add_score(player_id: int, game: String, score: int, accuracy: float, detail_json: String, at: int, song_id: String = "") -> int:
	if not _write("add_score", "INSERT INTO scores (player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
			[player_id, game, song_id, score, accuracy, detail_json, at]):
		return 0
	return int(_db.get(&"last_insert_rowid"))


## Every saved round of `player_id` from Unix time `since` up to (not including) `until`, oldest first:
## {game, song_id, score, accuracy, detail} with the details parsed (the daily challenges, PD-070).
func rounds_between(player_id: int, since: int, until: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _select("""SELECT game, song_id, score, accuracy, detail_json FROM scores
			WHERE player_id = ? AND created_at >= ? AND created_at < ? ORDER BY created_at ASC, id ASC""", [player_id, since, until]):
		var detail: Variant = JSON.parse_string(str(row.detail_json))
		out.append({"game": str(row.game), "song_id": str(row.song_id), "score": int(row.score),
				"accuracy": float(row.accuracy), "detail": detail if detail is Dictionary else {}})
	return out


## The rounds `player_id` won in `games` saved after row `after_id`, oldest first: {id, game, song_id, score, detail}
## (accuracy 1 is a win of a match against the computer, NpcMatchScoreGame).
func won_rounds(player_id: int, games: Array, after_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var marks := ", ".join(games.map(func(_game: String) -> String: return "?"))
	for row: Dictionary in _select("""SELECT id, game, song_id, score, detail_json FROM scores WHERE player_id = ?
			AND game IN (%s) AND accuracy >= 1 AND id > ? ORDER BY id ASC""" % marks, [player_id] + games + [after_id]):
		var detail: Variant = JSON.parse_string(str(row.detail_json))
		out.append({"id": int(row.id), "game": str(row.game), "song_id": str(row.song_id), "score": int(row.score),
				"detail": detail if detail is Dictionary else {}})
	return out


## What `player_id` played last: {game, score} of their newest saved round, or {game} of a newer match with another
## player; {} for none.
func last_played(player_id: int) -> Dictionary:
	var rounds := _select("""SELECT game, score, created_at FROM scores WHERE player_id = ?
			ORDER BY created_at DESC, id DESC LIMIT 1""", [player_id])
	var versus := _select("""SELECT m.game, m.ended_at FROM match_players p JOIN matches m ON m.id = p.match_id
			WHERE p.player_id = ? ORDER BY p.match_id DESC LIMIT 1""", [player_id])
	if not versus.is_empty() and (rounds.is_empty() or int(versus[0].ended_at) > int(rounds[0].created_at)):
		return {"game": str(versus[0].game)}
	return {"game": str(rounds[0].game), "score": int(rounds[0].score)} if not rounds.is_empty() else {}


## The details of the last saved round of `player_id` in `game` (and `song_id`), parsed; {} if none (the Ném bóng
## result compares with it).
func last_detail(player_id: int, game: String, song_id: String = "") -> Dictionary:
	var rows := _select("""SELECT detail_json FROM scores WHERE player_id = ? AND game = ? AND song_id = ?
			ORDER BY created_at DESC, id DESC LIMIT 1""", [player_id, game, song_id])
	var detail: Variant = JSON.parse_string(str(rows[0].detail_json)) if not rows.is_empty() else null
	return detail if detail is Dictionary else {}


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


## Song → that accuracy, for every song of `game` the player has played.
func best_accuracies(player_id: int, game: String) -> Dictionary:
	var best := {}
	for row in _select("""SELECT song_id, accuracy FROM scores WHERE player_id = ? AND game = ?
			ORDER BY score DESC, created_at ASC""", [player_id, game]):
		best.get_or_add(str(row.song_id), float(row.accuracy))
	return best


## The leaderboard of `game` (and `song_id`) since `since`: each player's best score, highest first (then the
## earliest to reach it), at most `limit` rows of {player_id, name, score}.
## Two steps (audit 2026-12-11, PERF-01): each player's best in one pass, then the earliest round that reached it. A
## subquery per row had no player index to use and took seconds at a few thousand rounds, on the one server thread.
func board(game: String, since: int, limit: int, song_id: String = "") -> Array[Dictionary]:
	var rows := _select("""WITH best AS (SELECT player_id, MAX(score) AS score FROM scores
			WHERE game = ? AND song_id = ? AND created_at >= ? GROUP BY player_id)
		SELECT b.player_id AS player_id, p.name AS name, b.score AS score, MIN(s.created_at) AS first
		FROM best b JOIN scores s ON s.player_id = b.player_id AND s.game = ? AND s.song_id = ? AND s.created_at >= ?
			AND s.score = b.score
		JOIN players p ON p.id = b.player_id
		GROUP BY b.player_id ORDER BY score DESC, first ASC, b.player_id ASC LIMIT ?""",
			[game, song_id, since, game, song_id, since, limit])
	var out: Array[Dictionary] = []
	for row: Dictionary in rows:
		out.append({"player_id": int(row.player_id), "name": str(row.name), "score": int(row.score)})
	return out


## board() for the rounds from `since` up to (not including) `until`: a week that has ended (ServerDiscordFeed).
func board_between(game: String, since: int, until: int, limit: int, song_id: String = "") -> Array[Dictionary]:
	var rows := _select("""WITH best AS (SELECT player_id, MAX(score) AS score FROM scores
			WHERE game = ? AND song_id = ? AND created_at >= ? AND created_at < ? GROUP BY player_id)
		SELECT b.player_id AS player_id, p.name AS name, b.score AS score, MIN(s.created_at) AS first
		FROM best b JOIN scores s ON s.player_id = b.player_id AND s.game = ? AND s.song_id = ? AND s.created_at >= ?
			AND s.created_at < ? AND s.score = b.score
		JOIN players p ON p.id = b.player_id
		GROUP BY b.player_id ORDER BY score DESC, first ASC, b.player_id ASC LIMIT ?""",
			[game, song_id, since, until, game, song_id, since, until, limit])
	var out: Array[Dictionary] = []
	for row: Dictionary in rows:
		out.append({"player_id": int(row.player_id), "name": str(row.name), "score": int(row.score)})
	return out


## One ordering for both the visible rows and the current player's position.
func hotseat_board(player: int, since: int, until: int, limit: int) -> Dictionary:
	var rows := _select("""WITH candidates AS (
		SELECT player_id, score, created_at, json_extract(detail_json, '$.helps') AS helps,
		ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY score DESC,
			json_extract(detail_json, '$.helps'), created_at, id) AS attempt
		FROM scores WHERE game = ? AND song_id = ? AND created_at >= ? AND (? = 0 OR created_at < ?)
	), ranked AS (
		SELECT *, ROW_NUMBER() OVER (ORDER BY score DESC, helps, created_at, player_id) AS place
		FROM candidates WHERE attempt = 1
	) SELECT player_id, name, score, helps, place FROM ranked JOIN players ON players.id = player_id
	WHERE place <= ? OR player_id = ? ORDER BY place""",
			[ClassRules.GAME_ID, ClassRules.VARIANT, since, until, until, limit, player])
	var top: Array[Dictionary] = []
	var own := {"rank": 0, "score": -1}
	for row: Dictionary in rows:
		var mine := int(row.player_id) == player
		if mine:
			own = {"rank": int(row.place), "score": int(row.score)}
		if int(row.place) <= limit:
			top.append({"rank": int(row.place), "score": int(row.score), "mine": mine,
					"name": str(row.name), "helps": int(row.helps)})
	return {"top": top, "own": own}


## The 1-based rank of `player_id` on the leaderboard of board() (0 if not on it).
func rank_of(player_id: int, game: String, since: int, song_id: String = "") -> int:
	var best := best_score(player_id, game, since, song_id)
	if best < 0:
		return 0
	var rows := _select("""SELECT COUNT(*) AS n FROM (SELECT player_id, MAX(score) AS best FROM scores
		WHERE game = ? AND song_id = ? AND created_at >= ? GROUP BY player_id) WHERE best > ?""", [game, song_id, since, best])
	return int(rows[0].n) + 1 if not rows.is_empty() else 0


## The versus rating of `player_id` in `game`; `start` if it has never played a rated match.
func rating(player_id: int, game: String, start: int) -> int:
	var rows := _select("SELECT rating FROM ratings WHERE player_id = ? AND game = ?", [player_id, game])
	return int(rows[0].rating) if not rows.is_empty() else start


## {rating, wins, losses} of `player_id` in `game` (the start rating and zeros before its first rated match).
func rating_row(player_id: int, game: String, start: int) -> Dictionary:
	var rows := _select("SELECT rating, wins, losses FROM ratings WHERE player_id = ? AND game = ?", [player_id, game])
	if rows.is_empty():
		return {"rating": start, "wins": 0, "losses": 0}
	return {"rating": int(rows[0].rating), "wins": int(rows[0].wins), "losses": int(rows[0].losses)}


## Saves a finished match and, when it is rated, the new ratings, all or nothing. `info`: {game, mode, room, court,
## score_a, score_b, winner, rated, started_at, ended_at}. `players`: [{player_id, team, seat, left, rating_before,
## rating_after, won}]. Returns the match's id, or 0 if nothing was saved.
func record_match(info: Dictionary, players: Array[Dictionary]) -> int:
	var saved := [0]
	var ok := transaction(func() -> bool:
		if not _exec("""INSERT INTO matches (game, mode, room, court, score_a, score_b, winner, rated, started_at, ended_at)
				VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""", [info.game, info.mode, info.room, info.court, info.score_a,
				info.score_b, info.winner, 1 if info.rated else 0, info.started_at, info.ended_at]):
			return false
		saved[0] = int(_db.get(&"last_insert_rowid"))
		for entry in players:
			if not _exec("""INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after)
					VALUES (?, ?, ?, ?, ?, ?, ?)""", [saved[0], entry.player_id, entry.team, entry.seat,
					1 if entry.left else 0, entry.rating_before, entry.rating_after]):
				return false
			if info.rated and not is_deleted(int(entry.player_id)) and not _exec("""INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at)
					VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT(player_id, game) DO UPDATE SET rating = excluded.rating,
					wins = wins + excluded.wins, losses = losses + excluded.losses, updated_at = excluded.updated_at""",
					[entry.player_id, info.game, entry.rating_after, 1 if entry.won else 0, 0 if entry.won or info.winner == -1 else 1, info.ended_at]):
				return false
		return true)
	return saved[0] if ok else 0


## The rating leaderboard of `game`: highest first (then the earliest to reach it), at most `limit` rows of
## {player_id, name, score} (the rating is the score, so the leaderboard views show it like any other).
func rating_board(game: String, limit: int) -> Array[Dictionary]:
	var rows := _select("""SELECT r.player_id AS player_id, p.name AS name, r.rating AS rating FROM ratings r
		JOIN players p ON p.id = r.player_id WHERE r.game = ?
		ORDER BY r.rating DESC, r.updated_at ASC, r.player_id ASC LIMIT ?""", [game, limit])
	var out: Array[Dictionary] = []
	for row: Dictionary in rows:
		out.append({"player_id": int(row.player_id), "name": str(row.name), "score": int(row.rating)})
	return out


## The 1-based rank of `player_id` on that leaderboard (0 before its first rated match).
func rating_rank(player_id: int, game: String) -> int:
	var own := _select("SELECT rating FROM ratings WHERE player_id = ? AND game = ?", [player_id, game])
	if own.is_empty():
		return 0
	var rows := _select("SELECT COUNT(*) AS n FROM ratings WHERE game = ? AND rating > ?", [game, int(own[0].rating)])
	return int(rows[0].n) + 1 if not rows.is_empty() else 0


## How many rated matches of `game` that ended at or after Unix time `since` had `player_id` on the other team from at
## least one of `opponents` (EloRules.repeat_k, SEC-L5).
func rated_meetings(player_id: int, opponents: Array[int], game: String, since: int) -> int:
	if opponents.is_empty():
		return 0
	var marks := ", ".join(PackedStringArray(opponents.map(func(_id: int) -> String: return "?")))
	var rows := _select("""SELECT COUNT(DISTINCT m.id) AS n FROM matches m
		JOIN match_players me ON me.match_id = m.id AND me.player_id = ?
		JOIN match_players them ON them.match_id = m.id AND them.team != me.team AND them.player_id IN (%s)
		WHERE m.game = ? AND m.rated = 1 AND m.ended_at >= ?""" % marks, [player_id] + opponents + [game, since])
	return int(rows[0].n) if not rows.is_empty() else 0


## How many matches are saved (tests).
func match_count() -> int:
	var rows := _select("SELECT COUNT(*) AS n FROM matches")
	return int(rows[0].n) if not rows.is_empty() else 0


# --- friends (G10, PD-058): one row per pair; user_a asked, status 0 pending or 1 accepted ---

## The row between `a` and `b` in either direction: {user_a, user_b, status}, or empty.
func friendship(a: int, b: int) -> Dictionary:
	var rows := _select("""SELECT user_a, user_b, status FROM friendships
		WHERE (user_a = ? AND user_b = ?) OR (user_a = ? AND user_b = ?)""", [a, b, b, a])
	return {"user_a": int(rows[0].user_a), "user_b": int(rows[0].user_b), "status": int(rows[0].status)} if not rows.is_empty() else {}


## `from` asks `to`. False if a row for the pair exists already (the unique index covers both directions).
func add_friend_request(from: int, to: int, at: int) -> bool:
	if from == to or not friendship(from, to).is_empty():
		return false
	return _write("add_friend_request", "INSERT INTO friendships (user_a, user_b, status, created_at) VALUES (?, ?, ?, ?)",
			[from, to, FRIEND_PENDING, at])


## `to` accepts the request `from` sent. False if there is no such pending request.
func accept_friend(from: int, to: int) -> bool:
	var row := friendship(from, to)
	if row.is_empty() or int(row.user_a) != from or int(row.status) != FRIEND_PENDING:
		return false
	return _write("accept_friend", "UPDATE friendships SET status = ? WHERE user_a = ? AND user_b = ?",
			[FRIEND_ACCEPTED, from, to])


## Removes what is between `a` and `b`: a declined or cancelled request, or the friendship. False if there was nothing.
func remove_friendship(a: int, b: int) -> bool:
	if friendship(a, b).is_empty():
		return false
	return _write("remove_friendship", "DELETE FROM friendships WHERE (user_a = ? AND user_b = ?) OR (user_a = ? AND user_b = ?)",
			[a, b, b, a])


## The friends of `id`: [{player_id, name}], by name.
func friends_of(id: int) -> Array[Dictionary]:
	return _people("""SELECT p.id AS player_id, p.name AS name FROM friendships f
		JOIN players p ON p.id = CASE WHEN f.user_a = ? THEN f.user_b ELSE f.user_a END
		WHERE (f.user_a = ? OR f.user_b = ?) AND f.status = 1 ORDER BY p.name, p.id""", [id, id, id])


## The friend of `id` whose best score in `game` (and `song_id`) is the lowest one above `score`: {name, score}, or
## empty when no friend is ahead (the result screens' "N điểm để vượt").
func friend_ahead(id: int, game: String, score: int, song_id: String = "") -> Dictionary:
	var rows := _select("""SELECT p.name AS name, MAX(s.score) AS score FROM friendships f
		JOIN players p ON p.id = CASE WHEN f.user_a = ? THEN f.user_b ELSE f.user_a END
		JOIN scores s ON s.player_id = p.id AND s.game = ? AND s.song_id = ?
		WHERE (f.user_a = ? OR f.user_b = ?) AND f.status = 1
		GROUP BY p.id HAVING MAX(s.score) > ? ORDER BY score ASC, p.id ASC LIMIT 1""", [id, game, song_id, id, id, score])
	return {"name": str(rows[0].name), "score": int(rows[0].score)} if not rows.is_empty() else {}


## Who asked `id` and waits for an answer, oldest first.
func requests_to(id: int) -> Array[Dictionary]:
	return _people("""SELECT p.id AS player_id, p.name AS name FROM friendships f JOIN players p ON p.id = f.user_a
		WHERE f.user_b = ? AND f.status = 0 ORDER BY f.created_at, p.id""", [id])


## Whom `id` asked and who has not answered, oldest first.
func requests_from(id: int) -> Array[Dictionary]:
	return _people("""SELECT p.id AS player_id, p.name AS name FROM friendships f JOIN players p ON p.id = f.user_b
		WHERE f.user_a = ? AND f.status = 0 ORDER BY f.created_at, p.id""", [id])


# --- moderation (PD-084): blocks between players, reports, chat mutes and bans ---

## `blocker` blocks `blocked`; what was between them (a friendship, a request, melodies) goes. False if already blocked.
func block(blocker: int, blocked: int, at: int) -> bool:
	if blocker == blocked or blocks(blocker, blocked):
		return false
	return transaction(func() -> bool:
		_exec("DELETE FROM friendships WHERE (user_a = ? AND user_b = ?) OR (user_a = ? AND user_b = ?)",
				[blocker, blocked, blocked, blocker])
		_exec("DELETE FROM piano_letters WHERE (from_account = ? AND to_account = ?) OR (from_account = ? AND to_account = ?)",
				[blocker, blocked, blocked, blocker])
		return _exec("INSERT INTO blocks (blocker, blocked, created_at) VALUES (?, ?, ?)", [blocker, blocked, at]))


func unblock(blocker: int, blocked: int) -> bool:
	if not blocks(blocker, blocked):
		return false
	return _exec("DELETE FROM blocks WHERE blocker = ? AND blocked = ?", [blocker, blocked])


## Whether `blocker` blocked `blocked` (one direction).
func blocks(blocker: int, blocked: int) -> bool:
	return not _select("SELECT 1 AS x FROM blocks WHERE blocker = ? AND blocked = ?", [blocker, blocked]).is_empty()


## The accounts `id` blocked and those that blocked `id`: what it must not hear from or reach.
func block_ties(id: int) -> Array[int]:
	var out: Array[int] = []
	for row: Dictionary in _select("""SELECT blocked AS other FROM blocks WHERE blocker = ?
			UNION SELECT blocker AS other FROM blocks WHERE blocked = ?""", [id, id]):
		out.append(int(row.other))
	return out


## The accounts `id` blocked: [{player_id, name}], by name.
func blocked_by(id: int) -> Array[Dictionary]:
	return _people("""SELECT p.id AS player_id, p.name AS name FROM blocks b JOIN players p ON p.id = b.blocked
		WHERE b.blocker = ? ORDER BY p.name, p.id""", [id])


## Saves a report and returns its id (0 if it failed).
func add_report(reporter: int, target: int, reason: int, room: String, context_json: String, at: int) -> int:
	if not _write("add_report", "INSERT INTO reports (reporter, target, reason, room, context_json, created_at) VALUES (?, ?, ?, ?, ?, ?)",
			[reporter, target, reason, room, context_json, at]):
		return 0
	var rows := _select("SELECT last_insert_rowid() AS id")
	return int(rows[0].id) if not rows.is_empty() else 0


## Reports, oldest first, with both players' names: [{id, reporter, reporter_name, target, target_name, reason,
## room, context_json, created_at, handled}]. Only the open ones unless `all`; only the handled ones with `handled`;
## only those about account `target` unless 0.
func reports(all: bool = false, handled: bool = false, target: int = 0) -> Array:
	return _select("""SELECT r.id AS id, r.reporter AS reporter, a.name AS reporter_name, r.target AS target,
		t.name AS target_name, r.reason AS reason, r.room AS room, r.context_json AS context_json,
		r.created_at AS created_at, r.handled AS handled
		FROM reports r JOIN players a ON a.id = r.reporter JOIN players t ON t.id = r.target
		WHERE (? OR r.handled = ?) AND (? = 0 OR r.target = ?) ORDER BY r.id""", [1 if all else 0, 1 if handled else 0, target, target])


## The latest open report of `reporter` against `target` made at or after Unix time `since`: {id, context_json}, or
## empty (OPS-02: reports of the same pair close together make one row).
func open_report(reporter: int, target: int, since: int) -> Dictionary:
	var rows := _select("""SELECT id, context_json FROM reports WHERE reporter = ? AND target = ? AND handled = 0
		AND created_at >= ? ORDER BY id DESC LIMIT 1""", [reporter, target, since])
	return rows[0] if not rows.is_empty() else {}


func set_report_context(id: int, context_json: String) -> bool:
	return _exec("UPDATE reports SET context_json = ? WHERE id = ?", [context_json, id])


## The open reports: {count, oldest} (`oldest`: the Unix time of the first one, 0 without any); {} when the database
## could not answer (a lock).
func open_reports() -> Dictionary:
	var rows := _select("SELECT COUNT(*) AS count, COALESCE(MIN(created_at), 0) AS oldest FROM reports WHERE handled = 0")
	return rows[0] if not rows.is_empty() else {}


## How many of the reports `reporter` made are still open.
func open_report_count(reporter: int) -> int:
	var rows := _select("SELECT COUNT(*) AS n FROM reports WHERE reporter = ? AND handled = 0", [reporter])
	return int(rows[0].n) if not rows.is_empty() else 0


## Deletes the handled reports made before Unix time `before` (SEC-L7: ServerCleanup, HANDLED_REPORT_KEEP_SECONDS).
func drop_handled_reports_before(before: int) -> bool:
	return _exec("DELETE FROM reports WHERE handled = 1 AND created_at < ?", [before])


func set_report_handled(id: int) -> bool:
	if _select("SELECT 1 AS x FROM reports WHERE id = ?", [id]).is_empty():
		return false
	return _exec("UPDATE reports SET handled = 1 WHERE id = ?", [id])


## Until when (Unix seconds) the account may not chat; 0 for none.
func set_chat_muted_until(id: int, until: int) -> bool:
	return not player(id).is_empty() and _exec("UPDATE players SET chat_muted_until = ? WHERE id = ?", [until, id])


## Until when (Unix seconds) the account may not log in; 0 for none.
func set_banned_until(id: int, until: int) -> bool:
	return not player(id).is_empty() and _exec("UPDATE players SET banned_until = ? WHERE id = ?", [until, id])


## Removes the saved rounds and the versus rating of `id` in `game` (every game for ""), all or nothing (OPS-02): the
## leaderboards no longer show the account; its match history stays. {scores, ratings}: how many rows went, or empty if
## the database could not write it.
func wipe_scores(id: int, game: String = "") -> Dictionary:
	var removed := {}
	var ok := transaction(func() -> bool:
		removed.merge(remove_scores(id, game))
		return not removed.is_empty())
	return removed if ok else {}


## The work of wipe_scores inside a transaction the caller opened (transaction() cannot be nested); empty when the
## database could not write it.
func remove_scores(id: int, game: String = "") -> Dictionary:
	var removed := {}
	for table: String in ["scores", "ratings"]:
		var where := " WHERE player_id = ? AND (game = ? OR ? = '')"
		var rows := _select("SELECT COUNT(*) AS n FROM " + table + where, [id, game, game])
		if rows.is_empty() or not _exec("DELETE FROM " + table + where, [id, game, game]):
			return {}
		removed[table] = int(rows[0].n)
	return removed


const PLAYER_ROW := "SELECT id, name, last_login, chat_muted_until, banned_until FROM players WHERE google_sub NOT LIKE 'deleted:%'"

## Name → ChatRules.fold of it, so that a search folds each name once.
var _folded: Dictionary[String, String] = {}


## Accounts whose name contains every word of `part`, in any order and whatever its case and diacritics ("dat nguyen"
## finds "Nguyễn Đạt"; SQLite's lower() knows only A–Z), at most `limit`: [{id, name, last_login, chat_muted_until,
## banned_until}], by name.
func find_players(part: String, limit: int = 50) -> Array:
	var wanted := _fold(part).split(" ", false)
	var out: Array = []
	if wanted.is_empty():
		return out
	for row: Dictionary in _select(PLAYER_ROW + " ORDER BY name, id"):
		var name := _fold(str(row.name))
		if Array(wanted).all(func(word: String) -> bool: return name.contains(word)):
			out.append(row)
			if out.size() >= limit:
				break
	return out


## The accounts that logged in last, as find_players gives them.
func recent_players(limit: int = 50) -> Array:
	return _select(PLAYER_ROW + " ORDER BY last_login DESC, id DESC LIMIT ?", [limit])


## The accounts with a mute or a ban running at Unix time `now`, as find_players gives them, the first to end first.
func held_players(now: int) -> Array:
	return _select(PLAYER_ROW + " AND (chat_muted_until > ? OR banned_until > ?) ORDER BY max(chat_muted_until, banned_until), id", [now, now])


func _fold(text: String) -> String:
	if _folded.size() > 20000:
		_folded.clear()
	if not _folded.has(text):
		_folded[text] = ChatRules.fold(text, false, true)
	return _folded[text]


func _people(sql: String, bindings: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _select(sql, bindings):
		out.append({"player_id": int(row.player_id), "name": str(row.name)})
	return out


# --- melodies between friends (PD-096); ServerPianoMail is the only writer ---

func add_letter(from: int, to: int, notes_json: String, reply_to: int, at: int) -> int:
	if not _exec("""INSERT INTO piano_letters (from_account, to_account, notes_json, reply_to, created_at)
			VALUES (?, ?, ?, ?, ?)""", [from, to, notes_json, reply_to, at]):
		return 0
	return int(_db.get(&"last_insert_rowid"))


func letter(id: int) -> Dictionary:
	var rows := _select("SELECT * FROM piano_letters WHERE id = ?", [id])
	return rows[0] if not rows.is_empty() else {}


## The letters to `id` written after `since`, with the sender's `name`, newest first.
func letters_to(id: int, since: int) -> Array:
	return _select("""SELECT l.*, p.name AS name FROM piano_letters l JOIN players p ON p.id = l.from_account
		WHERE l.to_account = ? AND l.created_at > ? ORDER BY l.created_at DESC, l.id DESC LIMIT 50""", [id, since])


func unheard_letters(id: int) -> int:
	var rows := _select("SELECT COUNT(*) AS n FROM piano_letters WHERE to_account = ? AND heard = 0", [id])
	return int(rows[0].n) if not rows.is_empty() else 0


## `to` heard the letter `id`, if it is theirs.
func hear_letter(id: int, to: int) -> void:
	_exec("UPDATE piano_letters SET heard = 1 WHERE id = ? AND to_account = ?", [id, to])


## Drops the letters written at or before `at`.
func drop_letters_before(at: int) -> void:
	_exec("DELETE FROM piano_letters WHERE created_at <= ?", [at])


## Remembers a login session (PD-088) by the SHA-256 of its token; also drops every session that has expired by `now`.
func create_session(player_id: int, token_hash: String, expires_at: int, now: int) -> bool:
	drop_expired_sessions(now)
	return _exec("INSERT OR REPLACE INTO sessions (token_hash, player_id, expires_at, created_at) VALUES (?, ?, ?, ?)",
			[token_hash, player_id, expires_at, now])


## The account of a session that is still valid at `now`; 0 if there is none.
func session_player(token_hash: String, now: int) -> int:
	return int(session(token_hash, now).get("player_id", 0))


## A session still valid at `now` and created after `created_after` (Unix seconds; the absolute lifetime):
## {player_id, created_at, replaced_by}, or {} if there is none. `replaced_by` is not "" for a token already swapped for
## a new one that is still in its grace.
func session(token_hash: String, now: int, created_after: int = 0) -> Dictionary:
	var result: Variant = lookup_session(token_hash, now, created_after)
	return result as Dictionary if result is Dictionary else {}


## Like session(), but returns null when the database query itself failed (e.g. locked), distinct from {} when no
## valid session row exists (TB-07).
func lookup_session(token_hash: String, now: int, created_after: int = 0) -> Variant:
	var rows: Variant = read("""SELECT player_id, created_at, replaced_by FROM sessions
			WHERE token_hash = ? AND expires_at > ? AND created_at > ?""", [token_hash, now, created_after])
	if rows == null:
		return null
	var found := rows as Array
	return (found[0] as Dictionary).duplicate(true) if not found.is_empty() else {}


## Swaps the session `old_hash` for a new token `new_hash` (SEC-L2), in one transaction. The new row keeps the old one's
## account and created_at and expires at `expires_at`. A current token stays valid until `grace_until` (if sooner), for
## one more login only: the reconnect whose new token was lost on the way. Its own earlier token, whose grace was left
## for this one, goes now: the client evidently holds the new token. A token used in its grace is deleted with the
## successor it was swapped for, which nobody received. False if `old_hash` is not a session (expired included).
func rotate_session(old_hash: String, new_hash: String, expires_at: int, grace_until: int, now: int) -> bool:
	var old := session(old_hash, now)
	if old.is_empty():
		return false
	return transaction(func() -> bool:
		var replaced := str(old.replaced_by)
		if replaced.is_empty():
			if not _exec("DELETE FROM sessions WHERE replaced_by = ?", [old_hash]):
				return false
			if not _exec("UPDATE sessions SET replaced_by = ?, expires_at = MIN(expires_at, ?) WHERE token_hash = ?",
					[new_hash, grace_until, old_hash]):
				return false
		elif not _exec("DELETE FROM sessions WHERE token_hash IN (?, ?)", [old_hash, replaced]):
			return false
		return _exec("INSERT INTO sessions (token_hash, player_id, expires_at, created_at) VALUES (?, ?, ?, ?)",
				[new_hash, int(old.player_id), expires_at, int(old.created_at)]))


## Drops every session that has expired by `now`.
func drop_expired_sessions(now: int) -> void:
	_exec("DELETE FROM sessions WHERE expires_at <= ?", [now])


## Ends a session (logout): its token and the earlier token still in its grace.
func delete_session(token_hash: String) -> bool:
	return _exec("DELETE FROM sessions WHERE token_hash = ? OR replaced_by = ?", [token_hash, token_hash])


## Ends every session of the account (Đăng xuất mọi nơi): no device logs in with a token of it any more.
func delete_sessions_of(player_id: int) -> bool:
	return _exec("DELETE FROM sessions WHERE player_id = ?", [player_id])


func session_count() -> int:
	var rows := _select("SELECT COUNT(*) AS n FROM sessions")
	return int(rows[0].n) if not rows.is_empty() else 0


# --- Discord links (PD-105) ---

enum LinkResult { LINKED, TAKEN, FAILED }

## Links Discord account `discord_id` to `player_id`, or refreshes the names of the same link. An UPSERT on player_id,
## never INSERT OR REPLACE (which would delete the row and could drop another account's link through the UNIQUE
## index): TAKEN when another player holds `discord_id`. The visibility a player chose is kept on a refresh.
func discord_link(player_id: int, discord_id: String, username: String, display_name: String, at: int) -> LinkResult:
	var owner := _select("SELECT player_id FROM discord_links WHERE discord_user_id = ?", [discord_id])
	if not owner.is_empty() and int(owner[0].player_id) != player_id:
		return LinkResult.TAKEN
	var ok := _exec("""INSERT INTO discord_links (player_id, discord_user_id, discord_username, discord_display_name,
			discord_linked_at) VALUES (?, ?, ?, ?, ?)
			ON CONFLICT (player_id) DO UPDATE SET
			discord_visible = CASE WHEN discord_user_id = excluded.discord_user_id THEN discord_visible ELSE 0 END,
			discord_user_id = excluded.discord_user_id, discord_username = excluded.discord_username,
			discord_display_name = excluded.discord_display_name, discord_linked_at = excluded.discord_linked_at""",
			[player_id, discord_id, username, display_name, at])
	if ok:
		return LinkResult.LINKED
	# The UNIQUE index refused: another player linked it between the check and the write.
	return LinkResult.TAKEN if discord_owner(discord_id) not in [0, player_id] else LinkResult.FAILED


## The player's link: {discord_user_id, discord_username, discord_display_name, discord_linked_at, discord_visible},
## or empty.
func discord_of(player_id: int) -> Dictionary:
	var rows := _select("""SELECT discord_user_id, discord_username, discord_display_name, discord_linked_at,
			discord_visible FROM discord_links WHERE player_id = ?""", [player_id])
	return rows[0] if not rows.is_empty() else {}


## The player holding Discord account `discord_id`, or 0.
func discord_owner(discord_id: String) -> int:
	var rows := _select("SELECT player_id FROM discord_links WHERE discord_user_id = ?", [discord_id])
	return int(rows[0].player_id) if not rows.is_empty() else 0


func discord_unlink(player_id: int) -> bool:
	return transaction(func() -> bool:
		return _exec("DELETE FROM discord_role_sync WHERE player_id = ?", [player_id]) \
				and _exec("DELETE FROM discord_links WHERE player_id = ?", [player_id]))


## Whether the player's friends see the linked Discord account on the mini card (PD-105). False without a link.
func discord_set_visible(player_id: int, visible: bool) -> bool:
	if discord_of(player_id).is_empty():
		return false
	return _exec("UPDATE discord_links SET discord_visible = ? WHERE player_id = ?", [1 if visible else 0, player_id])


## Runs `work` (a Callable that returns true to keep its writes) inside one transaction: all of it or none. True only
## when the writes were committed; after a COMMIT that failed the transaction is rolled back, so the next one can begin.
func transaction(work: Callable) -> bool:
	if not _exec("BEGIN IMMEDIATE"):
		return false
	var ok: bool = work.call() and _exec("COMMIT")
	if not ok:
		_exec("ROLLBACK")
	return ok


## A value the server keeps between runs in `meta` (ServerDiscordFeed's last posted week and reminder day), "" if none.
## Not for `schema_version`, which only open() and the migrations write.
func meta_get(key: String) -> String:
	var rows := _select("SELECT value FROM meta WHERE key = ?", [key])
	return str(rows[0].value) if not rows.is_empty() else ""


func meta_set(key: String, value: String) -> bool:
	return key != "schema_version" and _write("meta " + key,
			"INSERT INTO meta (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value", [key, value])


func _exec(sql: String, bindings: Array = []) -> bool:
	return _db.call(&"query_with_bindings", sql, bindings)


## A write the player would miss (a round, the profile, progress, friends, a report): when it fails (a lock held longer
## than BUSY_TIMEOUT_MS, a full disk), a warning names it in the server log (docker logs).
func _write(operation: String, sql: String, bindings: Array = []) -> bool:
	if _exec(sql, bindings):
		return true
	push_warning("AccountStore: %s failed: %s" % [operation, _db.get(&"error_message")])
	return false


func _select(sql: String, bindings: Array = []) -> Array:
	if not _exec(sql, bindings):
		return []
	return (_db.get(&"query_result") as Array).duplicate(true)


# --- Huy hiệu Discord (PD-107) ---

## Turns the sync on for a linked player, with its sealed refresh token. Starts with nothing sent, so the first sweep
## pushes. False without a link.
func discord_roles_enable(player_id: int, sealed: String, key_id: String, at: int) -> bool:
	if discord_of(player_id).is_empty():
		return false
	return _exec("""INSERT INTO discord_role_sync (player_id, refresh_sealed, key_id, enabled_at) VALUES (?, ?, ?, ?)
			ON CONFLICT(player_id) DO UPDATE SET refresh_sealed = excluded.refresh_sealed, key_id = excluded.key_id,
			enabled_at = excluded.enabled_at, last_push_at = 0, checked_at = 0, last_values_json = '', failures = 0""",
			[player_id, sealed, key_id, at])


## {refresh_sealed, key_id, enabled_at, last_push_at, checked_at, last_values_json, failures}, or {} when the sync is
## off.
func discord_roles_of(player_id: int) -> Dictionary:
	var rows := _select("""SELECT refresh_sealed, key_id, enabled_at, last_push_at, checked_at, last_values_json, failures
			FROM discord_role_sync WHERE player_id = ?""", [player_id])
	return rows[0] if not rows.is_empty() else {}


## Whether the sync is off for certain: false also when the database could not answer (a lock), where
## `discord_roles_of` is {} as well.
func discord_roles_gone(player_id: int) -> bool:
	return _exec("SELECT 1 FROM discord_role_sync WHERE player_id = ?", [player_id]) \
			and (_db.get(&"query_result") as Array).is_empty()


## Replaces the refresh token Discord rotated. Never creates a row: a sync turned off meanwhile stays off. False when
## the row is gone or the write failed.
func discord_roles_set_token(player_id: int, sealed: String) -> bool:
	return _write("discord_roles_set_token", "UPDATE discord_role_sync SET refresh_sealed = ? WHERE player_id = ?",
			[sealed, player_id]) and not discord_roles_of(player_id).is_empty()


## Records a push Discord accepted (`ok`) or one that failed (tried again after the gap).
func discord_roles_pushed(player_id: int, values_json: String, at: int, ok: bool) -> void:
	if ok:
		_exec("""UPDATE discord_role_sync SET last_values_json = ?, last_push_at = ?, checked_at = ?, failures = 0
				WHERE player_id = ?""", [values_json, at, at, player_id])
	else:
		_exec("UPDATE discord_role_sync SET checked_at = ?, failures = failures + 1 WHERE player_id = ?", [at, player_id])


## The sweep looked at the player's values at `at` and found nothing to send.
func discord_roles_checked(player_id: int, at: int) -> void:
	_exec("UPDATE discord_role_sync SET checked_at = ? WHERE player_id = ?", [at, player_id])


func discord_roles_clear(player_id: int) -> bool:
	return _exec("DELETE FROM discord_role_sync WHERE player_id = ?", [player_id])


## Players last looked at at or before `before`, the longest waiting first, at most `limit`.
func discord_roles_due(before: int, limit: int) -> Array[int]:
	var out: Array[int] = []
	for row: Dictionary in _select("""SELECT player_id FROM discord_role_sync WHERE checked_at <= ?
			ORDER BY checked_at, player_id LIMIT ?""", [before, limit]):
		out.append(int(row.player_id))
	return out


## How many accounts are linked, how many have the badges on and how many of those failed their last push:
## {linked, badges, failing} (the moderation CLI's `discord-status`).
func discord_counts() -> Dictionary:
	var rows := _select("""SELECT (SELECT COUNT(*) FROM discord_links) AS linked,
			(SELECT COUNT(*) FROM discord_role_sync) AS badges,
			(SELECT COUNT(*) FROM discord_role_sync WHERE failures > 0) AS failing""")
	return rows[0] if not rows.is_empty() else {"linked": 0, "badges": 0, "failing": 0}


## The highest versus rating of `player_id` in any game, or 0 before its first rated match.
func best_rating(player_id: int) -> int:
	var rows := _select("SELECT MAX(rating) AS best FROM ratings WHERE player_id = ?", [player_id])
	return int(rows[0].best) if not rows.is_empty() and rows[0].best != null else 0


# --- the admin page (PD-125): audit, published content and counts ---

## The audit's `target` for account `id`.
static func audit_player(id: int) -> String:
	return "player:%d" % id


## Runs `work` (as transaction() does) and writes the audit row of it in the same transaction: a change is never saved
## without its row. `detail` holds IDs and numbers, never a name, a student number or chat.
func audited(actor: String, action: String, target: String, reason: String, detail: Dictionary, at: int, work: Callable) -> bool:
	return transaction(func() -> bool:
		return bool(work.call()) and _exec(
				"INSERT INTO admin_audit (at, actor, action, target, reason, detail_json) VALUES (?, ?, ?, ?, ?, ?)",
				[at, actor, action, target, reason, JSON.stringify(detail) if not detail.is_empty() else ""]))


## The audit, newest first: rows before id `before` (0: from the newest), of one `target` unless "", only about players
## with `players`, at most `limit`. `target_name` is the account's name today (null for another target): it is read, not
## stored, so that a deleted account leaves none here.
func audit(before: int = 0, limit: int = 50, target: String = "", players: bool = false) -> Array:
	return _select("""SELECT a.id AS id, a.at AS at, a.actor AS actor, a.action AS action, a.target AS target,
			a.reason AS reason, a.detail_json AS detail_json, p.name AS target_name FROM admin_audit a
			LEFT JOIN players p ON a.target LIKE 'player:%' AND p.id = CAST(substr(a.target, 8) AS INTEGER)
			WHERE (? = 0 OR a.id < ?) AND (? = '' OR a.target = ?) AND (? = 0 OR a.target LIKE 'player:%')
			ORDER BY a.id DESC LIMIT ?""", [before, before, target, target, 1 if players else 0, limit])


## The reason code the player may read (AccountLock.REASONS) of the ban of account `id` that ends at `until`: the newest
## ban written for it, "" if that one ends at another time, names none or is no longer in the audit.
func ban_code(id: int, until: int) -> String:
	var rows := _select("SELECT detail_json FROM admin_audit WHERE target = ? AND action = 'ban' ORDER BY id DESC LIMIT 1",
			[audit_player(id)])
	var detail: Variant = JSON.parse_string(str(rows[0].detail_json)) if not rows.is_empty() \
			and not str(rows[0].detail_json).is_empty() else null
	if not detail is Dictionary or int(detail.get("until", 0)) != until:
		return ""
	var code := str(detail.get("why", ""))
	return code if AccountLock.REASONS.has(code) else ""


## Deletes the audit rows written before Unix time `before` (ServerCleanup).
func drop_audit_before(before: int) -> bool:
	return _exec("DELETE FROM admin_audit WHERE at < ?", [before])


## Clears what an admin wrote about accounts deleted while a mute or ban ran, once it is over at Unix time `now`
## (ServerCleanup). Such a row keeps its owner (delete_account), so its name and the missing login tell it.
func drop_audit_words_of_deleted(now: int) -> bool:
	return _exec("""UPDATE admin_audit SET reason = '', detail_json = '' WHERE (reason != '' OR detail_json != '')
			AND target IN (SELECT 'player:' || id FROM players WHERE name = ? AND last_login = 0
			AND chat_muted_until <= ? AND banned_until <= ?)""", [DELETED_NAME, now, now])


## How many reports were made against account `id`, handled ones included.
func report_count_against(id: int) -> int:
	var rows := _select("SELECT COUNT(*) AS n FROM reports WHERE target = ?", [id])
	return int(rows[0].n) if not rows.is_empty() else 0


func report(id: int) -> Dictionary:
	var rows := _select("SELECT id, target, handled FROM reports WHERE id = ?", [id])
	return rows[0] if not rows.is_empty() else {}


## What account `id` played: {rounds: [{game, count, best}], ratings: [{game, rating, wins, losses}]}.
func played_by(id: int) -> Dictionary:
	return {"rounds": _select("SELECT game, COUNT(*) AS count, MAX(score) AS best FROM scores WHERE player_id = ? GROUP BY game ORDER BY game", [id]),
			"ratings": _select("SELECT game, rating, wins, losses FROM ratings WHERE player_id = ? ORDER BY game", [id])}


# --- the days an account was online (PD-128) ---

## Adds to the days of some accounts: [{player_id, day, visits, seconds, last_at}]. All of them or none.
func add_player_days(rows: Array) -> bool:
	return transaction(func() -> bool:
		return rows.all(func(row: Dictionary) -> bool:
			return _exec("""INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (?, ?, ?, ?, ?)
					ON CONFLICT(player_id, day) DO UPDATE SET visits = visits + excluded.visits,
					minutes = minutes + excluded.minutes, last_at = max(last_at, excluded.last_at)""",
					[row.player_id, row.day, row.visits, row.minutes, row.last_at])))


## The last Unix time account `id` was seen online on or after day `day` (0: not since, or not known).
func last_online(id: int, day: int) -> int:
	var rows := _select("SELECT MAX(last_at) AS at FROM player_days WHERE player_id = ? AND day >= ?", [id, day])
	return int(rows[0].at) if not rows.is_empty() and rows[0].at != null else 0


## Deletes the online days before day `day` (ServerCleanup).
func drop_days_before(day: int) -> bool:
	return _exec("DELETE FROM player_days WHERE day < ?", [day])


## The rows of a query that only reads, or null when the database could not answer (a lock): AnalyticsStore, whose SQL
## stays out of the client.
func read(sql: String, bindings: Array = []) -> Variant:
	return _db.get(&"query_result") if _db != null and _exec(sql, bindings) else null


## How far the accounts are in quest `quest_id`: [{status, step, count}] (GameState.QuestStatus and the step it is at,
## null for an account without progress). Null when the query failed.
func quest_progress(quest_id: String) -> Variant:
	return read("""SELECT json_extract(progress, '$.quest_status.' || ?) AS status,
			json_extract(progress, '$.quest_step.' || ?) AS step, COUNT(*) AS count
			FROM (SELECT CASE WHEN json_valid(progress_json) THEN progress_json ELSE '{}' END AS progress
				FROM players WHERE google_sub NOT LIKE ?) GROUP BY status, step""", [quest_id, quest_id, DELETED + "%"])


## Saves a revision of `kind` and returns its id (0 if it failed). `published_at` 0 is a draft.
func add_revision(kind: String, body_json: String, note: String, actor: String, at: int, published_at: int,
		effective_day: int = 0) -> int:
	if not _write("add_revision", """INSERT INTO content_revisions (kind, body_json, note, actor, created_at, published_at,
			effective_day) VALUES (?, ?, ?, ?, ?, ?, ?)""", [kind, body_json, note, actor, at, published_at, effective_day]):
		return 0
	return int(_db.get(&"last_insert_rowid"))


func revision(id: int) -> Dictionary:
	var rows := _select("SELECT * FROM content_revisions WHERE id = ?", [id])
	return rows[0] if not rows.is_empty() else {}


## The published revisions of `kind`, newest first, at most `limit`: every column with `body`, else without body_json.
func revisions(kind: String, limit: int, body: bool = false) -> Array:
	return _select("""SELECT id, kind, note, actor, created_at, published_at, effective_day%s FROM content_revisions
			WHERE kind = ? AND published_at > 0 ORDER BY id DESC LIMIT ?""" % (", body_json" if body else ""), [kind, limit])


## The draft of `kind`, or empty.
func draft(kind: String) -> Dictionary:
	var rows := _select("SELECT * FROM content_revisions WHERE kind = ? AND published_at = 0 ORDER BY id DESC LIMIT 1", [kind])
	return rows[0] if not rows.is_empty() else {}


## Whether there is a draft of `kind`, without reading it; null when the database could not answer (a lock).
func has_draft(kind: String) -> Variant:
	if not _exec("SELECT 1 FROM content_revisions WHERE kind = ? AND published_at = 0 LIMIT 1", [kind]):
		return null
	return not (_db.get(&"query_result") as Array).is_empty()


func set_draft(id: int, body_json: String, at: int) -> bool:
	return _write("set_draft", "UPDATE content_revisions SET body_json = ?, created_at = ? WHERE id = ? AND published_at = 0",
			[body_json, at, id])


func drop_draft(kind: String) -> bool:
	return _exec("DELETE FROM content_revisions WHERE kind = ? AND published_at = 0", [kind])
