extends SceneTreeTest
## kill -9 while the accounts database is written: a process that only writes, and the real server while players log in,
## save profiles and check in. After each kill the file must open, be sound, hold every write somebody was told about, and
## hold no half of one (two players per match, the ĐRL total equal to its ledger, a deletion whole or not at all).
##   godot --headless --path game --fixed-fps 60 --script res://tests/account_crash_test.gd [-- --seed=N --kills=N]
## The seed chooses the writes and after how many of them each kill comes; the exact moment is the system's.

const AccountDb := preload("res://tests/support/account_db.gd")
const AccountServer := preload("res://tests/support/account_server.gd")
const Writer := preload("res://tests/support/account_writer.gd")
const LOOK := '{"skin":"skin_tan","hair_style":"bun","hair_colour":"hair_black","top":"hoodie","bottom":"kaki","lanyard":false}'
## Statements in the middle of the store's transactions (a match, an award, a session swap, a deletion): the writer is
## killed just before each.
const STATEMENTS := ["INSERT INTO match_players", "INSERT INTO ratings", "UPDATE players SET drl_total", "COMMIT",
		"INSERT INTO sessions (token_hash", "DELETE FROM drl_events", "UPDATE players SET google_sub"]
const SERVER_ROUNDS := 3
const SERVER_PLAYERS := 5

var _dir: String
var _rng := RandomNumberGenerator.new()
var _pids: Array[int] = []
## True once the server of the round is killed: the players stop.
var _killed: bool = false


func run_tests() -> void:
	var options := {"--seed": 20261225, "--kills": 5}
	for argument in OS.get_cmdline_user_args():
		options[argument.get_slice("=", 0)] = int(argument.get_slice("=", 1))
	_rng.seed = options["--seed"]
	_dir = OS.get_user_data_dir().path_join("account_crash_test")
	_remove_tree(_dir)
	DirAccess.make_dir_recursive_absolute(_dir)
	await _test_writer(options["--kills"])
	await _test_server()
	for pid in _pids.duplicate():
		_kill(pid)
	_remove_tree(_dir)


## The writer dies just before each kind of statement that comes in the middle of a transaction, then at moments nobody
## chose (inside SQLite, while the system writes).
func _test_writer(kills: int) -> void:
	var path := _dir.path_join("writer.db")
	var acks_path := _dir.path_join("acks.txt")
	var journals := 0
	var told_in_all := 0
	for i in STATEMENTS.size() + kills:
		var statement: String = STATEMENTS[i] if i < STATEMENTS.size() else ""
		var label := "Kill %d%s" % [i + 1, " (before %s)" % statement if not statement.is_empty() else ""]
		if FileAccess.file_exists(acks_path):
			DirAccess.remove_absolute(acks_path)
		var arguments := ["--script", "res://tests/support/account_writer.gd", "--", "--db=" + path, "--acks=" + acks_path, "--seed=%d" % (i + 1)]
		if not statement.is_empty():
			# An even number: the second player of a match, the second rating.
			arguments.append_array(["--kill-before=" + statement, "--kill-at=%d" % (2 * _rng.randi_range(2, 8))])
			var pid := _spawn(arguments)
			check(await NetTestSupport.wait_until(self, func() -> bool: return not OS.is_process_running(pid), 60.0), "%s: the writer is gone" % label)
			check(str(_lines(acks_path)).contains("killed"), "%s: it died there" % label)
		else:
			var writes := _rng.randi_range(5, 150)
			var pid := _spawn(arguments)
			check(await NetTestSupport.wait_until(self, func() -> bool: return _lines(acks_path).size() >= writes, 60.0), "%s: the writer made %d writes" % [label, writes])
			check(_kill(pid), "%s: it was still writing and is gone" % label)
		journals += int(FileAccess.file_exists(path + "-journal"))
		var told := _lines(acks_path)
		told_in_all += told.size()
		var store := AccountStore.new()
		check(store.open(path), "%s: the file opens" % label)
		_check_whole(store, path, label)
		check_eq(_missing(store, told), [], "%s: every write that was told is there (%d)" % [label, told.size()])
		store.close()
	check(journals >= STATEMENTS.size() - 1, "Kills left a transaction half written (%d journals)" % journals)
	print("account_crash_test: %d kills, %d of them inside a write (a journal was left), %d writes told" % [STATEMENTS.size() + kills, journals, told_in_all])


## What the acks file says was saved and the database does not hold.
func _missing(store: AccountStore, lines: PackedStringArray) -> Array:
	var out: Array = []
	var session := ""
	for line in lines:
		var told: Variant = JSON.parse_string(line)
		if not told is Dictionary:
			continue  # the kill cut the last line
		if told.has("match") and store._select("SELECT id FROM matches WHERE id = ?", [int(told.match)]).is_empty():
			out.append(told)
		if told.has("award") and not store.drl_has(int(told.award[0]), "minigame", str(told.award[1])):
			out.append(told)
		if told.has("score") and store._select("SELECT id FROM scores WHERE id = ?", [int(told.score)]).is_empty():
			out.append(told)
		if told.has("deleted") and not store.is_deleted(int(told.deleted)):
			out.append(told)
		session = str(told.get("session", session))
	# The token told last still logs in, even when the next swap was saved and never told.
	if not session.is_empty() and store.session_player(session, Writer.AT) != 1:
		out.append({"session": session})
	return out


## Nothing in the database is half of something.
func _check_whole(store: AccountStore, path: String, label: String) -> void:
	var db := AccountDb.connect_to(path)
	check_eq(AccountDb.damage(db), [], "%s: the file is sound, no row points at a missing one" % label)
	db.call(&"close_db")
	check_eq(store._select("SELECT id FROM matches WHERE (SELECT COUNT(*) FROM match_players WHERE match_id = id) != 2"), [], "%s: every match has its two players" % label)
	check_eq(store._select("""SELECT p.id AS id, p.drl_total AS total FROM players p
			WHERE p.drl_total != (SELECT COALESCE(SUM(amount), 0) FROM drl_events WHERE player_id = p.id)"""), [], "%s: every ĐRL total is its ledger's sum" % label)
	var games: Dictionary = store._select("""SELECT (SELECT COUNT(*) FROM matches WHERE rated = 1) AS matches,
			(SELECT COALESCE(SUM(wins), 0) FROM ratings) AS wins, (SELECT COALESCE(SUM(losses), 0) FROM ratings) AS losses""")[0]
	check(games.wins == games.matches and games.losses == games.matches, "%s: the ratings count every rated match once (%s)" % [label, games])
	check_eq(store._select("""SELECT id FROM players WHERE google_sub LIKE 'deleted:%' AND (id IN (SELECT player_id FROM scores)
			OR id IN (SELECT player_id FROM drl_events) OR id IN (SELECT player_id FROM sessions) OR name != ?)""", [AccountStore.DELETED_NAME]), [],
			"%s: a deleted account has nothing left" % label)


# --- the real server ---

func _test_server() -> void:
	var path := _dir.path_join("server/uiters.db")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var players: Array[Visitor] = []
	var journals := 0
	for i in SERVER_ROUNDS:
		var label := "Server kill %d" % (i + 1)
		var port := NetTestSupport.free_port()
		var url := "ws://127.0.0.1:%d" % port
		var pid := _spawn(["--script", "res://tests/support/probe_server.gd", "--", "--port", str(port), "--db", path, "--dev-login"])
		check(await _listens(url), "%s: the server listens" % label)
		_killed = false
		var playing: Array[Visitor] = []
		for n in SERVER_PLAYERS:
			var player := Visitor.new()
			player.name = "Minh %s%s" % [char(65 + i), char(97 + n)]
			player.client = NetTestSupport.make_client(self, "Visitor%d_%d" % [i, n])
			playing.append(player)
			_play(player, url)
		var writes := _rng.randi_range(SERVER_PLAYERS * 2, SERVER_PLAYERS * 8)
		# Every player, also the slowest, has a token by then: _check_players logs each of them in with it.
		check(await NetTestSupport.wait_until(self, func() -> bool:
			return _told(playing) >= writes and playing.all(func(player: Visitor) -> bool: return player.token != ""), 30.0),
				"%s: the players were told of %d writes, a token each among them" % [label, writes])
		check(_kill(pid), "%s: the server was running and is gone" % label)
		journals += int(FileAccess.file_exists(path + "-journal"))
		_killed = true
		check(await NetTestSupport.wait_until(self, func() -> bool: return playing.all(func(player: Visitor) -> bool: return player.done)), "%s: the players stopped" % label)
		for player in playing:
			AccountServer.drop(player.client)
		players.append_array(playing)
		await _check_players(path, players, label)
	check(players.any(func(player: Visitor) -> bool: return player.saved_name != player.name) and players.any(func(player: Visitor) -> bool: return player.drl > 0),
			"Profiles and check-ins were among the writes")
	print("account_crash_test: %d kills of the server, %d of them inside a write" % [SERVER_ROUNDS, journals])


func _told(players: Array[Visitor]) -> int:
	return players.reduce(func(sum: int, player: Visitor) -> int: return sum + player.told, 0)


## One player until the server dies: logs in, joins, checks in at the gate, then saves one profile after the other.
func _play(player: Visitor, url: String) -> void:
	var net := player.client.net as NetClient
	net.session_received.connect(func(token: String) -> void:
		player.token = token
		player.told += 1)
	net.profile_saved.connect(func(name: String, _major: String, _look: String) -> void:
		player.saved_name = name
		player.told += 1)
	net.drl_received.connect(func(state: Dictionary) -> void:
		player.told += int(int(state.drl) > player.drl)
		player.drl = int(state.drl))
	net.connect_to(url)
	if await _until(net.is_online):
		net.login_dev(player.name)
		if await _until(func() -> bool: return player.token != ""):
			net.join(player.name, RoomRules.PUBLIC_CODE)
			if await _until(func() -> bool: return net.room_code == RoomRules.PUBLIC_CODE):
				net.report_checkin()
				await _until(func() -> bool: return player.drl > 0)
			for i in 1000:
				player.sent_name = "%s %d" % [player.name, i]
				net.save_profile(player.sent_name, &"major_se", LOOK)
				if not await _until(func() -> bool: return player.saved_name == player.sent_name):
					break
	player.done = true


## Waits for `condition`; false when the server was killed first.
func _until(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, func() -> bool: return _killed or condition.call(), 30.0) and not _killed


## Starts a server on the file the killed one left and logs every player of the rounds so far in with the token they hold.
func _check_players(path: String, players: Array[Visitor], label: String) -> void:
	var server := AccountServer.start(self, path)
	_check_whole(server.accounts, path, label)
	var returned := 0
	for player in players:
		check(player.token != "", "%s: %s holds a token" % [label, player.name])
		var client := await AccountServer.connect_client(self, NetTestSupport.url(server), "Back")
		var net := client.net as NetClient
		var answer := await AccountServer.answer(self, net, net.login_session.bind(player.token), NetTestSupport.TIMEOUT)
		var account := server.login.account_of(net.api.get_unique_id())
		var row := server.accounts.player(account)
		check(answer.in and str(row.get("google_sub", "")) == "dev:" + player.name.to_lower(), "%s: %s logs in with the token they were given (%s)" % [label, player.name, answer])
		# The save in flight when the server died may have been written.
		check(answer.name in [player.name if player.saved_name.is_empty() else player.saved_name, player.sent_name], "%s: %s keeps the profile saved last: \"%s\", now \"%s\"" % [
				label, player.name, player.saved_name, answer.name])
		check(int(row.get("drl_total", -1)) >= player.drl, "%s: %s keeps the %d ĐRL they were told of (%s)" % [label, player.name, player.drl, row.get("drl_total")])
		player.token = answer.token
		player.sent_name = answer.name
		player.saved_name = answer.name
		player.drl = int(row.get("drl_total", 0))
		returned += int(answer.in)
		AccountServer.drop(client)
		await NetTestSupport.wait_until(self, func() -> bool: return server.login.logged_in_peers().is_empty())
	check(returned >= SERVER_PLAYERS, "%s: players came back (%d)" % [label, returned])
	NetTestSupport.cleanup(server, [])
	await ticks(2)


# --- processes and files ---

func _spawn(arguments: Array) -> int:
	var pid := OS.create_process(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://")] + arguments))
	_pids.append(pid)
	return pid


## Kills a process (SIGKILL: it gets no chance to finish) and waits until it is gone, as OS.kill does; false when it had
## ended by itself.
func _kill(pid: int) -> bool:
	_pids.erase(pid)
	return OS.is_process_running(pid) and OS.kill(pid) == OK


## Waits until the server at `url` takes players, asked with a real connection: the system's word on a bare TCP connection
## came too early on macOS.
func _listens(url: String) -> bool:
	var deadline := Time.get_ticks_msec() + 30000  # --fixed-fps runs a timer faster than the clock
	while Time.get_ticks_msec() < deadline:
		var client := NetTestSupport.make_client(self, "Probe")
		var net := client.net as NetClient
		var failed := record(net.connect_failed)
		net.connect_to(url)
		var online: bool = await NetTestSupport.wait_until(self, func() -> bool: return net.is_online() or not failed.is_empty()) and net.is_online()
		AccountServer.drop(client)
		if online:
			return true
		OS.delay_msec(50)
	return false


func _lines(path: String) -> PackedStringArray:
	return FileAccess.get_file_as_string(path).split("\n", false) if FileAccess.file_exists(path) else PackedStringArray()


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for folder in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(folder))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


## A player of the real server: what they sent last and what the server told them.
class Visitor extends RefCounted:
	var name: String
	var client: Dictionary
	var token: String = ""
	var sent_name: String = ""
	var saved_name: String = ""
	var drl: int = 0
	var told: int = 0
	var done: bool = false
