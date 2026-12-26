extends SceneTreeTest
## The accounts database when the disk or another program is against it (AccountStore, ServerLogin): a file that is
## damaged, cut short, read-only or locked is refused loudly, a full disk loses no half of a write, and a player who logs
## in over a real server while another connection holds the file never ends up on someone else's account.
##   godot --headless --path game --fixed-fps 60 --script res://tests/account_faults_test.gd
## The locks are held by a second connection of this process: SQLite treats it as the backup or the moderation CLI that
## holds them on the server.

const AccountDb := preload("res://tests/support/account_db.gd")
const AccountServer := preload("res://tests/support/account_server.gd")
const NAMES := ["Nguyễn Một", "Trần Hai", "Lê Ba", "Phạm Bốn", "Võ Năm"]

var _dir: String


func run_tests() -> void:
	_dir = OS.get_user_data_dir().path_join("account_faults_test")
	DirAccess.make_dir_recursive_absolute(_dir)
	for error: String in ["Can't open database", "file is not a database", "database disk image is malformed",
			"attempt to write a readonly database", "database is locked", "database or disk is full"]:
		expect_error(error)
	expect_error("cannot rollback - no transaction is active")  # SQLite itself rolls back when the disk is full
	_test_unusable_files()
	_test_full_disk()
	await _test_server_on_a_damaged_file()
	await _test_new_player_while_locked()
	await _test_returning_player_while_locked()
	await _test_session_while_locked()
	for file in DirAccess.get_files_at(_dir):
		var full_path := _dir.path_join(file)
		if OS.get_name() == "Windows":
			FileAccess.set_read_only_attribute(full_path, false)
		AccountDb.remove(full_path)
	DirAccess.remove_absolute(_dir)


func _test_unusable_files() -> void:
	var missing := AccountStore.new()
	check(not missing.open(_dir.path_join("no_such_folder/x.db")) and not missing.is_open(), "A file in a folder that is not there does not open")
	var healthy := AccountStore.new()
	check(healthy.open(_players_file("healthy.db")) and healthy.count() == NAMES.size(), "A sound file opens")
	check(healthy.meta_get("_open_probe").is_empty(), "The open() write probe leaves no _open_probe row in meta")
	healthy.close()

	var path := _players_file("text.db")
	_overwrite(path, 0, "this is not a database ".repeat(2000).to_utf8_buffer())
	_check_refused(path, "a file that is not a database")

	path = _players_file("cut.db")
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	file.resize(file.get_length() / 2)
	file.close()
	_check_refused(path, "a file cut in half")

	# The first page (the schema) is whole, every row is gone: what a bad disk block leaves.
	path = _players_file("rows.db")
	file = FileAccess.open(path, FileAccess.READ)
	var noise := PackedByteArray()
	noise.resize(int(file.get_length()) - 4096)
	noise.fill(0xA5)
	file.close()
	_overwrite(path, 4096, noise)
	_check_refused(path, "a file whose pages after the first are damaged")

	path = _players_file("read_only.db")
	FileAccess.set_unix_permissions(path, FileAccess.UNIX_READ_OWNER)
	if OS.get_name() == "Windows":
		FileAccess.set_read_only_attribute(path, true)
	check(FileAccess.open(path, FileAccess.READ_WRITE) == null, "The read-only file cannot be written (this suite does not run as root)")
	_check_refused(path, "a read-only file")
	if OS.get_name() == "Windows":
		FileAccess.set_read_only_attribute(path, false)

	path = _players_file("locked.db")
	var holder := _hold(path, "BEGIN EXCLUSIVE")
	_check_refused(path, "a file another program has locked")
	_release(holder)
	var after := AccountStore.new()
	check(after.open(path) and after.count() == NAMES.size(), "Once the lock is gone the file opens with every account")
	after.close()


## A database nobody can use must not look open: the server would say it listens and save nothing.
func _check_refused(path: String, what: String) -> void:
	var before := FileAccess.get_md5(path)
	var store := AccountStore.new()
	var opened := store.open(path)
	check(not opened and not store.is_open(), "open() refuses %s and closes cleanly" % what)
	store.close()
	check_eq(FileAccess.get_md5(path), before, "Trying does not change %s" % what)


## SQLITE_FULL, from SQLite itself: the file may not grow by a page.
func _test_full_disk() -> void:
	var path := _players_file("full.db")
	var store := AccountStore.new()
	store.open(path)
	store._exec("PRAGMA max_page_count = %d" % int(store._select("PRAGMA page_count")[0].page_count))
	var refused := {"score": 0, "match": 0, "award": 0}
	for i in 400:
		if store.add_score(1, "piano", i, 1.0, "{}", i) == 0:
			refused.score += 1
		if _record_match(store, i) == 0:
			refused.match += 1
		if not store.add_drl_event(1, "minigame", str(i), 10, 1, i):
			refused.award += 1
	check(refused.values().all(func(count: int) -> bool: return count > 0 and count < 400), "The disk fills up while rounds, matches and awards are saved (%s)" % refused)
	check_eq(store.match_count(), 400 - int(refused.match), "Every match said to be saved is there, no other")
	check_eq(store._select("SELECT match_id FROM match_players GROUP BY match_id HAVING COUNT(*) != 2"), [], "No match is saved with half of its players")
	check(store.drl_total(1) == store.drl_sum(1) and store.drl_sum(1) == 10 * (400 - int(refused.award)), "The ĐRL total still is the ledger's sum")
	var strangers: Array = []
	var failed_creates := 0
	for i in 200:
		var sub := "dev:nguoi moi %d" % i
		var account := store.find_or_create(sub, "Người mới %d" % i)
		if account.is_empty():
			failed_creates += 1
		elif str(store.player(int(account.id)).get("google_sub", "")) != sub:
			strangers.append([sub, account.id, store.player(int(account.id)).get("name", "no such account")])
	check(failed_creates > 0, "On a full disk failed inserts return {} (%d of 200 refused)" % failed_creates)
	check(strangers.is_empty(), "On a full disk no new player gets another player's account (%s)" % [strangers.slice(0, 1)])
	store.close()
	var db := AccountDb.connect_to(path)
	check_eq(AccountDb.damage(db), [], "The file is sound afterwards")
	db.call(&"close_db")


## Two players on a server whose database is damaged: neither may get in, least of all both on one account.
func _test_server_on_a_damaged_file() -> void:
	expect_error("NetServer: cannot open the accounts database")
	var path := _players_file("server.db")
	_overwrite(path, 0, "this is not a database ".repeat(2000).to_utf8_buffer())
	var server := AccountServer.start(self, path)
	server.cleanup.run(int(Time.get_unix_time_from_system()) + ServerCleanup.INTERVAL_SECONDS)
	var clients: Array = []
	var got: Array = []
	for name: String in ["Ngoc Anh", "Minh Khoa"]:
		var client := await AccountServer.connect_client(self, NetTestSupport.url(server), "Client%d" % clients.size())
		clients.append(client)
		var net := client.net as NetClient
		var answer := await AccountServer.answer(self, net, net.login_dev.bind(name))
		got.append([name, "refused %d" % answer.refusal if not answer.in else "in", server.login.account_of(net.api.get_unique_id())])
	var refused := "refused %d" % LoginRules.Refusal.NO_DATABASE
	check(got.all(func(each: Array) -> bool: return each[1] == refused and int(each[2]) == 0),
			"A server on a damaged database refuses every player with NO_DATABASE: %s" % [got])
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


## A first login while a writer (the moderation CLI), a reader (a backup) holds the file longer than the server waits.
func _test_new_player_while_locked() -> void:
	for lock: Array in [["a writer", "BEGIN IMMEDIATE", ""], ["a backup reading", "BEGIN", "SELECT COUNT(*) FROM players"]]:
		var path := _players_file("new_player.db")
		var server := AccountServer.start(self, path)
		# The last row the server inserted is a round with the ID of an account: 2.
		server.accounts.add_score(5, "piano", 1, 1.0, "{}", 1)
		server.accounts.add_score(5, "piano", 2, 1.0, "{}", 2)
		var before := _others(server.accounts)
		var client := await AccountServer.connect_client(self, NetTestSupport.url(server), "New")
		var net := client.net as NetClient
		var holder := _hold(path, lock[1], lock[2])
		var answer := await AccountServer.answer(self, net, net.login_dev.bind("Ke La"))
		_release(holder)
		var peer := net.api.get_unique_id()
		var account := server.login.account_of(peer)
		var owner := str(server.accounts.player(account).get("google_sub", "nobody"))
		var joined := record(net.room_joined)
		var refused := record(net.join_refused)
		net.join("Ke La", RoomRules.PUBLIC_CODE)
		check(await NetTestSupport.wait_until(self, func() -> bool: return joined.size() + refused.size() > 0), "The server answers the join (%s)" % lock[0])
		check(not answer.in and answer.refusal == LoginRules.Refusal.NO_DATABASE and account == 0 and _others(server.accounts) == before,
				"A new player logging in while %s holds the database is refused with NO_DATABASE and touches no other account (got %s, account %d)" % [lock[0], answer, account])
		# A second consecutive attempt while still locked must also refuse with NO_DATABASE.
		var retry_client := await AccountServer.connect_client(self, NetTestSupport.url(server), "NewRetry")
		var retry_holder := _hold(path, lock[1], lock[2])
		var retry_ans := await AccountServer.answer(self, retry_client.net, (retry_client.net as NetClient).login_dev.bind("Ke La 2"))
		_release(retry_holder)
		check(not retry_ans.in and retry_ans.refusal == LoginRules.Refusal.NO_DATABASE,
				"A consecutive login while %s holds the database also returns NO_DATABASE" % lock[0])
		AccountServer.drop(retry_client)
		var second := await AccountServer.connect_client(self, NetTestSupport.url(server), "Again")
		await AccountServer.answer(self, second.net, (second.net as NetClient).login_dev.bind("Moi Den"))
		var id := server.login.account_of((second.net as NetClient).api.get_unique_id())
		check_eq(server.accounts.player(id).get("google_sub"), "dev:moi den", "Once %s is gone a new player gets an account of their own" % lock[0])
		NetTestSupport.cleanup(server, [client, second])
		await ticks(2)


## The database cannot even be read (another program writes a large change): a player who has an account.
func _test_returning_player_while_locked() -> void:
	var path := _players_file("returning.db")
	var server := AccountServer.start(self, path)
	server.accounts.add_score(5, "piano", 1, 1.0, "{}", 1)
	var client := await AccountServer.connect_client(self, NetTestSupport.url(server), "Back")
	var net := client.net as NetClient
	var holder := _hold(path, "BEGIN EXCLUSIVE")
	var answer := await AccountServer.answer(self, net, net.login_dev.bind(NAMES[2]))
	_release(holder)
	var account := server.login.account_of(net.api.get_unique_id())
	check(not answer.in and answer.refusal == LoginRules.Refusal.NO_DATABASE and account == 0,
			"\"%s\" (account 3) logging in while the database is exclusively locked is refused with NO_DATABASE (got %s, account %d)" % [NAMES[2], answer, account])
	var back_again := await AccountServer.answer(self, net, net.login_dev.bind(NAMES[2]))
	check(back_again.in and server.login.account_of(net.api.get_unique_id()) == 3,
			"Once the lock is gone \"%s\" logs back into account 3" % NAMES[2])
	NetTestSupport.cleanup(server, [client])
	await ticks(2)


## A remembered login (PD-088) meets the same locks: the token must not be lost with them.
func _test_session_while_locked() -> void:
	var path := _players_file("session.db")
	var server := AccountServer.start(self, path)
	var first := await AccountServer.connect_client(self, NetTestSupport.url(server), "First")
	var net := first.net as NetClient
	var token := str((await AccountServer.answer(self, net, net.login_dev.bind(NAMES[1]))).token)
	check(token.length() == 64, "A login gives a session token")
	AccountServer.drop(first)
	await NetTestSupport.wait_until(self, func() -> bool: return server.login.logged_in_peers().is_empty())

	var second := await AccountServer.connect_client(self, NetTestSupport.url(server), "Second")
	net = second.net
	var holder := _hold(path, "BEGIN EXCLUSIVE")
	var answer := await AccountServer.answer(self, net, net.login_session.bind(token))
	_release(holder)
	check(not answer.in, "A database that cannot be read logs nobody in")
	check_eq(answer.refusal, LoginRules.Refusal.NO_DATABASE,
			"A remembered login while the database is locked gets NO_DATABASE, not SESSION_EXPIRED")
	AccountServer.drop(second)

	var third := await AccountServer.connect_client(self, NetTestSupport.url(server), "Third")
	net = third.net
	holder = _hold(path, "BEGIN IMMEDIATE")
	answer = await AccountServer.answer(self, net, net.login_session.bind(token))
	_release(holder)
	check(not answer.in or server.login.account_of(net.api.get_unique_id()) == 2, "While a writer holds it the session leads to its own account or to none (%s)" % [answer])
	AccountServer.drop(third)
	await NetTestSupport.wait_until(self, func() -> bool: return server.login.logged_in_peers().is_empty())

	var fourth := await AccountServer.connect_client(self, NetTestSupport.url(server), "Fourth")
	net = fourth.net
	answer = await AccountServer.answer(self, net, net.login_session.bind(answer.token if answer.token != "" else token))
	check(answer.in and server.login.account_of(net.api.get_unique_id()) == 2 and answer.name == NAMES[1], "Afterwards the player still gets in with the last token they hold (%s)" % [answer])
	# Verify genuinely unknown/revoked session token still refuses with SESSION_EXPIRED.
	var fifth := await AccountServer.connect_client(self, NetTestSupport.url(server), "Fifth")
	var bad_ans := await AccountServer.answer(self, fifth.net, (fifth.net as NetClient).login_session.bind("0".repeat(64)))
	check(not bad_ans.in and bad_ans.refusal == LoginRules.Refusal.SESSION_EXPIRED,
			"An unknown or revoked session token still refuses with SESSION_EXPIRED")
	AccountServer.drop(fifth)
	NetTestSupport.cleanup(server, [fourth])
	await ticks(2)


# --- helpers ---

## A database with the accounts NAMES, IDs 1 to 5, as dev logins make them.
func _players_file(name: String) -> String:
	var path := _dir.path_join(name)
	AccountDb.remove(path)
	var store := AccountStore.new()
	store.open(path)
	for name_of: String in NAMES:
		store.find_or_create("dev:" + name_of.to_lower(), name_of)
	store.close()
	return path


func _others(store: AccountStore) -> Array:
	return store._select("SELECT id, google_sub, name FROM players WHERE id <= ? ORDER BY id", [NAMES.size()])


func _hold(path: String, begin: String, read: String = "") -> Object:
	var db := AccountDb.connect_to(path)
	check(db.call(&"query", begin) and (read.is_empty() or db.call(&"query", read)), "Another connection holds the database (%s)" % begin)
	return db


func _release(db: Object) -> void:
	db.call(&"query", "COMMIT")
	db.call(&"close_db")


func _overwrite(path: String, at: int, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	file.seek(at)
	file.store_buffer(bytes)
	file.close()


func _record_match(store: AccountStore, at: int) -> int:
	return store.record_match({"game": "pool", "mode": "1v1", "room": "UIT", "court": "c", "score_a": 1, "score_b": 0, "winner": 0,
			"rated": true, "started_at": at, "ended_at": at + 1},
			[{"player_id": 1, "team": 0, "seat": 0, "left": false, "rating_before": 1200, "rating_after": 1200 + at, "won": true},
			{"player_id": 2, "team": 1, "seat": 1, "left": false, "rating_before": 1200, "rating_after": 1200 - at, "won": false}] as Array[Dictionary])
