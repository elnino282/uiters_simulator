extends SceneTreeTest
## The accounts database over the life of the game (AccountStore, PD-048): files written by the real store of every
## earlier schema version (tests/fixtures/db) open and reach today's schema with every row kept, a migration that is cut
## off or loses one statement is finished by the next start, a newer file keeps its version, and a deleted account leaves
## nothing in any table that nobody decided about (PD-100, web/privacy.html).
##   godot --headless --path game --fixed-fps 60 --script res://tests/account_store_test.gd
## How the fixtures are made, and what to do when SCHEMA_VERSION moves on: tests/support/account_fixture_cli.gd.

const AccountDb := preload("res://tests/support/account_db.gd")
const NOW := 1795300000
const DAY := 86400
## What a deleted account may leave, by table. A table that is not here has no decision yet: decide what deleting an
## account does to it (AccountStore.delete_account), make _fill_everything() write a row of the account into it, then
## add it. `ids`: columns that may still hold the account's ID. `text`: its words may stay as well.
const AFTER_DELETION := {
	"meta": {"ids": []},
	"players": {"ids": ["id"]},  # emptied, kept so that the rows below still resolve
	"scores": {"ids": []},
	"ratings": {"ids": []},
	"matches": {"ids": []},
	"match_players": {"ids": ["player_id"]},  # the other player's history, under "Đã xóa"
	"friendships": {"ids": []},
	"drl_events": {"ids": []},
	"blocks": {"ids": []},
	"reports": {"ids": ["reporter", "target"], "text": true},  # kept for 180 days after they are handled (privacy page §03, §05)
	"sessions": {"ids": []},
	"piano_letters": {"ids": []},
	"discord_links": {"ids": []},
	"discord_role_sync": {"ids": []},
	"admin_audit": {"ids": ["target"]},
	"content_revisions": {"ids": []},
	"player_days": {"ids": []},
}

var _dir: String


func run_tests() -> void:
	_dir = OS.get_user_data_dir().path_join("account_store_test")
	DirAccess.make_dir_recursive_absolute(_dir)
	expect_error("SQL error: no such table: ")  # what follows a statement that was made to fail
	expect_error("SQL error: no such column: replaced_by")
	_test_every_version()
	_test_one_failed_statement()
	_test_migration_cut_off()
	_test_newer_file()
	_test_deletion()
	for file in DirAccess.get_files_at(_dir):
		AccountDb.remove(_dir.path_join(file))
	DirAccess.remove_absolute(_dir)


# --- migrations ---

func _test_every_version() -> void:
	var fresh := _fresh_shape()
	check(fresh.size() > 30 and (fresh["table players"] as Dictionary).size() >= 12, "The new database's schema is read (%d parts)" % fresh.size())
	for version in range(1, AccountStore.SCHEMA_VERSION + 1):
		if not FileAccess.file_exists(AccountDb.fixture(version)):
			check(false, "No fixture of schema %d: make it with tests/support/account_fixture_cli.gd (see its header)" % version)
			continue
		var path := _file("v%02d.db" % version)
		check(AccountDb.build(AccountDb.fixture(version), path), "v%d: the fixture loads" % version)
		var before := _read(path)
		check_eq(_version_of(before), version, "v%d: the fixture is of that schema" % version)
		check((before.rows.players as Array).size() >= 7, "v%d: it holds players" % version)
		var store := AccountStore.new()
		check(store.open(path), "v%d: it opens" % version)
		check_eq(store.schema_version(), AccountStore.SCHEMA_VERSION, "v%d: it reaches today's schema" % version)
		var again := store.find_or_create("google:900000000000000000002", "Someone Else")
		check(int(again.id) == 2 and not again.is_new and str(again.name) == "Trần Đình Phước", "v%d: a player finds the account again" % version)
		check(store.drl_total(2) == store.drl_sum(2), "v%d: the ĐRL total is the ledger's sum" % version)
		store.close()
		var after := _read(path)
		check_eq(_difference(after.shape, fresh), [], "v%d: tables, columns, keys and indexes are those of a new database" % version)
		check_eq(_lost(before.rows, after.rows), [], "v%d: every row is kept" % version)
		check_eq(after.damage, [], "v%d: the file is sound" % version)
		store.open(path)
		store.close()
		var twice := _read(path)
		check(twice.rows == after.rows and twice.shape == after.shape, "v%d: opening it again changes nothing" % version)


## One statement of open() fails, once (a lock held by a backup, a full disk): the next start must finish the work.
## Schema 1 needs every players column and table; schema 10 the sessions column.
func _test_one_failed_statement() -> void:
	var fresh := _fresh_shape()
	var column_steps := PackedStringArray()
	for version: int in [1, 10]:
		var tried := 0
		var statements := _statements_of_open(version)
		check(statements.size() > 40, "v%d: open() runs its statements through _exec (%d)" % [version, statements.size()])
		for i in statements.size():
			var result := _open_with_fault(version, i, false)
			check_eq(result.lost, [], "v%d: no row is lost when this fails: %s" % [version, _short(statements[i])])
			if statements[i].begins_with("ALTER TABLE") or statements[i].begins_with("PRAGMA table_info"):
				tried += 1
				if _difference(result.shape, fresh) != []:
					column_steps.append("v%d %s" % [version, _short(statements[i])])
			else:
				check_eq(_difference(result.shape, fresh), [], "v%d: the next start makes up for: %s" % [version, _short(statements[i])])
		check(tried > 0, "v%d: it adds columns" % version)
	known_bug("TB-03", column_steps.is_empty(),
			"A column step of a migration that fails once is never made up for, the schema version already says it is done: %s" % "; ".join(column_steps))


## The server dies in the middle of open(): nothing after that statement runs. The next start finishes the migration.
func _test_migration_cut_off() -> void:
	var fresh := _fresh_shape()
	for version: int in [1, 10]:
		var statements := _statements_of_open(version)
		for i in statements.size():
			var result := _open_with_fault(version, i, true)
			check(result.lost.is_empty() and _difference(result.shape, fresh).is_empty() and result.version == AccountStore.SCHEMA_VERSION,
					"v%d: cut off before \"%s\", the next start finishes it (lost %s, schema %s)" % [version, _short(statements[i]),
					result.lost, _difference(result.shape, fresh)])


## A rollback puts an older server on a file a newer one migrated: it may refuse the file or work with it, but the file
## must keep saying which schema it has, or the newer server skips its own migrations when it comes back.
func _test_newer_file() -> void:
	var path := _file("newer.db")
	AccountDb.build(AccountDb.fixture(AccountStore.SCHEMA_VERSION), path)
	var newer := AccountStore.SCHEMA_VERSION + 1
	var db := AccountDb.connect_to(path)
	db.call(&"query", "ALTER TABLE players ADD COLUMN of_the_future TEXT NOT NULL DEFAULT 'kept'")
	db.call(&"query", "UPDATE meta SET value = '%d' WHERE key = 'schema_version'" % newer)
	db.call(&"close_db")
	var before := _read(path)
	var store := AccountStore.new()
	store.open(path)
	store.close()
	var after := _read(path)
	check_eq(_lost(before.rows, after.rows), [], "A newer file keeps its rows, the new column's too")
	known_bug("TB-04", _version_of(after) == newer, "A file of schema %d opened by this server says %d afterwards" % [newer, _version_of(after)])


# --- deleting an account ---

func _test_deletion() -> void:
	for held: String in ["", "chat_muted_until", "banned_until"]:
		var label := "a deleted account" + ("" if held.is_empty() else " (%s)" % held)
		var path := _file("delete_%s.db" % held)
		var store := AccountStore.new()
		store.open(path)
		var player := _fill_everything(store)
		if not held.is_empty():
			store._exec("UPDATE players SET %s = ? WHERE id = ?" % held, [NOW + DAY, player.id])
		var filled := _read(path)
		for table: String in filled.rows:
			check(AFTER_DELETION.has(table), "What does deleting an account do to the table \"%s\"? Decide it in AFTER_DELETION" % table)
			var refers: bool = not (filled.shape["keys " + table] as Array).is_empty() or table in ["players", "admin_audit"]
			check(not refers or not _traces(table, filled.rows[table], filled.shape, player).is_empty(),
					"_fill_everything() writes a row of the account into \"%s\"" % table)
		check(store.delete_account(player.id, NOW), "%s: it is deleted" % label)
		_check_traces(_read(path), player, held, label)
		var again := store.find_or_create(str(player.sub), str(player.name))
		check_eq(bool(again.is_new), held.is_empty(), "%s: the next login of that Google account is %s" % [label,
				"a new account" if held.is_empty() else "the held one, so deleting lifts nothing"])
		if not held.is_empty():
			# Once the mute or ban is over nothing needs the owner any more: the hourly upkeep has to let it go.
			ServerCleanup.new(store).run(NOW + 2 * DAY)
			known_bug("TB-06", not str(store.player(player.id).google_sub).contains(str(player.sub)),
					"%s: the Google account ID stays in the file after the %s is over (the privacy page keeps it only while it runs)" % [
					label, "mute" if held == "chat_muted_until" else "ban"])
			check_eq(store.audit(0, 9, AccountStore.audit_player(player.id)).filter(func(row: Dictionary) -> bool:
				return row.reason != "" or row.detail_json != ""), [], "%s: the admin's words go once it is over" % label)
		store.close()


func _check_traces(after: Dictionary, player: Dictionary, held: String, label: String) -> void:
	for table: String in after.rows:
		var allowed: Dictionary = (AFTER_DELETION.get(table, {"ids": []}) as Dictionary).duplicate(true)
		var words: Array = []
		if not held.is_empty():
			# While a mute or ban runs: its owner, the blocks against it and the admin's reason stay.
			if table == "players":
				words = [player.sub]
			elif table == "blocks":
				allowed.ids.append("blocked")
			elif table == "admin_audit":
				words = [player.reason, player.detail]
		var left := _traces(table, after.rows[table], after.shape, player).filter(func(trace: Array) -> bool:
			return not allowed.ids.has(trace[0]) if trace[1] == "ID" else not (allowed.has("text") or words.has(trace[1])))
		check_eq(left, [], "%s: \"%s\" holds nothing of it" % [label, table])


## Everything of `player` in `table`: [column, "ID"] of each cell that holds its ID (columns that point at players, by
## their foreign key, and the audit's target) and [column, word] of each that holds one of its words, wherever it is.
func _traces(table: String, rows: Array, shape: Dictionary, player: Dictionary) -> Array:
	var id_columns: Array = (shape["keys " + table] as Array).filter(func(key: Dictionary) -> bool: return key.table == "players") \
			.map(func(key: Dictionary) -> String: return str(key.from))
	if table == "players":
		id_columns.append("id")
	var out: Array = []
	for row: Dictionary in rows:
		for column: String in row:
			var value: Variant = row[column]
			if (id_columns.has(column) and int(value) == int(player.id)) or (table == "admin_audit" and column == "target" and value == "player:%d" % player.id):
				out.append([column, "ID"])
			for word: String in player.words:
				if str(value).contains(word):
					out.append([column, word])
	return out


## A player with a row in every table, two friends to share them with, and rows of the others that must stay.
func _fill_everything(store: AccountStore) -> Dictionary:
	var player := {"sub": "google:911111111111", "name": "Tôn Nữ Mỹ Hạnh", "mssv": "24997531", "reason": "Lý do riêng tư",
			"detail": '{"until":%d}' % (NOW + DAY)}
	var words := {"look": "hair_mark", "progress": "item_mark", "session": "mark".sha256_text(), "letter": "[[0,61],[77,62]]",
			"discord": "822222222222", "discord_name": "hanh_mark", "discord_shown": "Hạnh Mark", "sealed": "bWFyay10b2tlbg==",
			"chat": "câu chat của Hạnh"}
	var friend := int(store.find_or_create("google:922222222222", "Bạn Một").id)
	player.id = int(store.find_or_create(player.sub, player.name).id)
	var other := int(store.find_or_create("google:933333333333", "Bạn Hai").id)
	var id: int = player.id
	player.words = [player.sub, player.name, player.mssv, player.reason, player.detail, "major_se"] + words.values()
	store.set_profile(id, player.name, "major_se", '{"hair_style":"%s"}' % words.look)
	store.set_progress(id, '{"items":["%s"]}' % words.progress)
	store.set_mssv(id, player.mssv)
	store.touch_login(id, NOW)
	for who: int in [id, friend]:
		store.add_score(who, "piano", 90, 1.0, "{}", NOW)
		store.add_drl_event(who, "checkin", "1", 3, 1, NOW)
	store.record_match({"game": "badminton", "mode": "1v1", "room": "UIT", "court": "c", "score_a": 11, "score_b": 3,
			"winner": 0, "rated": true, "started_at": NOW, "ended_at": NOW + 1},
			[{"player_id": id, "team": 0, "seat": 0, "left": false, "rating_before": 1200, "rating_after": 1216, "won": true},
			{"player_id": friend, "team": 1, "seat": 1, "left": false, "rating_before": 1200, "rating_after": 1184, "won": false}] as Array[Dictionary])
	store.add_friend_request(id, friend, NOW)
	store.accept_friend(id, friend)
	store.block(other, id, NOW)
	store.block(id, int(store.find_or_create("google:944444444444", "Người Lạ").id), NOW)
	store.add_report(id, other, 1, "UIT", '[{"text":"%s"}]' % words.chat, NOW)
	store.add_report(other, id, 1, "UIT", '[{"name":"%s","text":"%s"}]' % [player.name, words.chat], NOW)
	store.create_session(id, words.session, NOW + 5 * DAY, NOW)
	store.add_letter(id, friend, words.letter, 0, NOW)
	store.discord_link(id, words.discord, words.discord_name, words.discord_shown, NOW)
	store.discord_roles_enable(id, words.sealed, "key", NOW)
	store.audited("cli", "ban", AccountStore.audit_player(id), player.reason, {"until": NOW + DAY}, NOW, func() -> bool: return true)
	store.add_revision("daily", "{}", "", "admin", NOW, NOW)
	store.meta_set("discord_feed_week", "1")
	store.add_player_days([{"player_id": id, "day": 20779, "visits": 1, "minutes": 5, "last_at": NOW}])
	return player


# --- helpers ---

## Opens a copy of the fixture of `version` with statement `at` of open() failing (with `on`: that one and every later
## one), then opens it again without a fault: {shape, version, lost}.
func _open_with_fault(version: int, at: int, on: bool) -> Dictionary:
	var path := _file("fault.db")
	DirAccess.copy_absolute(_template(version), path)
	var before := _read(path)
	var faulty := FaultyStore.new()
	faulty.fail_at = at
	faulty.fail_on = on
	faulty.open(path)
	faulty.close()
	var store := AccountStore.new()
	store.open(path)
	store.close()
	var after := _read(path)
	return {"shape": after.shape, "version": _version_of(after), "lost": _lost(before.rows, after.rows)}


func _statements_of_open(version: int) -> Array[String]:
	var path := _file("fault.db")
	DirAccess.copy_absolute(_template(version), path)
	var store := FaultyStore.new()
	store.open(path)
	store.close()
	return store.statements


func _template(version: int) -> String:
	var path := _dir.path_join("template_%d.db" % version)
	if not FileAccess.file_exists(path):
		AccountDb.build(AccountDb.fixture(version), path)
	return path


func _file(name: String) -> String:
	var path := _dir.path_join(name)
	AccountDb.remove(path)
	return path


func _fresh_shape() -> Dictionary:
	var path := _file("fresh.db")
	var store := AccountStore.new()
	store.open(path)
	store.close()
	return _read(path).shape


## {rows, shape, damage} of a file, read without AccountStore.
func _read(path: String) -> Dictionary:
	var db := AccountDb.connect_to(path)
	var out := {"rows": AccountDb.dump(db), "shape": AccountDb.shape(db), "damage": AccountDb.damage(db)}
	db.call(&"close_db")
	return out


func _version_of(file: Dictionary) -> int:
	for row: Dictionary in file.rows.meta:
		if row.key == "schema_version":
			return int(row.value)
	return 0


## The rows of `before` that `after` no longer has with the same values (the schema's version apart). A row may have more
## columns than before. One change is meant: schema 13 empties the creation date of an account an older server deleted.
func _lost(before: Dictionary, after: Dictionary) -> Array:
	var out: Array = []
	for table: String in before:
		for old: Dictionary in before[table]:
			var row := old.duplicate()
			if table == "players" and str(row.google_sub).begins_with(AccountStore.DELETED):
				row.created_at = ""
			if row.get("key") != "schema_version" and not (after.get(table, []) as Array).any(func(now: Dictionary) -> bool:
					return row.keys().all(func(column: String) -> bool: return now.has(column) and now[column] == row[column])):
				out.append([table, row])
	return out


func _difference(shape: Dictionary, wanted: Dictionary) -> Array:
	var out: Array = []
	for part: String in wanted.keys() + shape.keys():
		if shape.get(part) != wanted.get(part) and not out.has(part):
			out.append(part)
	return out


func _short(sql: String) -> String:
	return " ".join(sql.replace("\n", " ").replace("\t", " ").split(" ", false)).left(60)


## A store whose statement `fail_at` fails (as a lock or a full disk makes it), with `fail_on` every later one too.
class FaultyStore extends AccountStore:
	var statements: Array[String] = []
	var fail_at: int = -1
	var fail_on: bool = false

	func _exec(sql: String, bindings: Array = []) -> bool:
		statements.append(sql)
		var at := statements.size() - 1
		return false if fail_at >= 0 and (at == fail_at or fail_on and at > fail_at) else super(sql, bindings)
