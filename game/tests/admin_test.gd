extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/admin_test.gd
## The admin page's API (PD-125): the configuration, the store (schema 11 → 12, the audit and what a deleted account
## leaves in it), the HTTP port with real sockets (limits, methods, origin), Google login (a nonce works once even for two
## requests at the same time, strangers get their own hash, sessions run out), reports and players: each change with its
## audit row or not at all, a ban and a log-out on a client that is online, and an admin's account that cannot be banned.

const DB := "user://test_admin_v11.db"
const CLIENT_ID := "admin-client.apps.googleusercontent.com"
const ORIGIN := "http://localhost:8060"
const KID := "admin-kid"
const SUB := "777000111"
const T0 := 1_800_000_000

var server: NetServer
var clients: Array = []
var _private: CryptoKey
var _public: CryptoKey
var _now := T0
var _ip := 0
var token := ""


func run_tests() -> void:
	_test_config()
	_test_migration()
	_test_audit()
	_test_search()
	_test_head()
	_private = Crypto.new().generate_rsa(2048)
	_public = CryptoKey.new()
	_public.load_from_string(_private.save_to_string(true), true)
	await _start()
	await _test_http()
	await _test_login()
	await _test_sessions()
	await _test_reports_and_players()
	await _test_online_players()
	await _test_numbers()
	await _test_stop()


func _test_config() -> void:
	var hash_text := ServerAdmin.hash_of("google:" + SUB)
	var env := {"ADMIN_GOOGLE_CLIENT_ID": CLIENT_ID, "ADMIN_ORIGIN": "https://admin.example.test", "ADMIN_GOOGLE_SUB_HASHES": " %s ,nonsense" % hash_text.to_upper()}
	var none := PackedStringArray()
	var config := NetConfig.admin_config(env, none, true)
	check(config.enabled and config.hashes == PackedStringArray([hash_text]), "The admin page is on with its client and origin; a broken hash is left out")
	check(not NetConfig.admin_config({}, none, true).enabled, "Without the environment it is off")
	env.ADMIN_GOOGLE_SUB_HASHES = ""
	check(NetConfig.admin_config(env, none, true).enabled, "An empty list keeps it on (nobody gets in)")
	for bad: String in ["", "http://admin.example.test", "https://admin.example.test/", "https://admin.example.test/x"]:
		env.ADMIN_ORIGIN = bad
		check(not NetConfig.admin_config(env, none, true).enabled, "The origin '%s' keeps it off" % bad)
	env.ADMIN_ORIGIN = ORIGIN
	check(not NetConfig.admin_config(env, none, true).enabled and NetConfig.admin_config(env, none, false).enabled, "A localhost origin works in debug builds only")
	var dev := PackedStringArray(["--admin-dev"])
	check(NetConfig.admin_config({}, dev, false).dev and not NetConfig.admin_config({}, dev, true).dev, "--admin-dev is ignored by a release build")
	check_eq(NetConfig.admin_port(PackedStringArray(["--admin-port", "9083"])), 9083, "--admin-port is read")
	check_eq(NetConfig.admin_port(none), 0, "and closed without it")


func _test_migration() -> void:
	var path := ProjectSettings.globalize_path(DB)
	DirAccess.remove_absolute(path)
	var store := AccountStore.new()
	store.open(DB)
	var a := int(store.find_or_create("t:a", "An").id)
	store._exec("DROP TABLE admin_audit")
	store._exec("DROP TABLE content_revisions")
	store._exec("UPDATE meta SET value = '11' WHERE key = 'schema_version'")
	store.close()
	check(store.open(DB) and store.schema_version() == AccountStore.SCHEMA_VERSION, "A schema 11 file opens and is migrated")
	check(str(store.player(a).name) == "An" and store.audited("t", "x", "player:1", "", {}, 1, func() -> bool: return true)
			and store.add_revision("daily", "{}", "", "t", 1, 1, 5) > 0, "with its accounts and the two new tables")
	# A server from before schema 12 deletes an account without touching the audit; the next start repairs it.
	store.audited("t", "ban", AccountStore.audit_player(a), "lời lẽ", {"until": 5}, 1, func() -> bool: return true)
	store._exec("UPDATE players SET google_sub = 'deleted:%d' WHERE id = %d" % [a, a])
	store.close()
	store.open(DB)
	var rows := store.audit(0, 10, AccountStore.audit_player(a))
	check(rows.size() == 2 and rows.all(func(row: Dictionary) -> bool: return row.reason == "" and row.detail_json == ""),
			"The words about an account deleted meanwhile go at the next start")
	store.close()
	DirAccess.remove_absolute(path)


func _test_audit() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("t:a", "An").id)
	check(not store.audited("t", "rename", AccountStore.audit_player(a), "", {}, 10, func() -> bool: return store.set_name(a, "X") and false),
			"A change that fails is not saved")
	check(str(store.player(a).name) == "An" and store.audit().is_empty(), "nor is its audit row")
	expect_error("SQL error: test")
	store._exec("CREATE TRIGGER no_audit BEFORE INSERT ON admin_audit BEGIN SELECT RAISE(ABORT, 'test'); END")
	check(not store.audited("t", "rename", AccountStore.audit_player(a), "", {}, 10, store.set_name.bind(a, "X")) and str(store.player(a).name) == "An",
			"and a change whose audit row fails is taken back")
	store._exec("DROP TRIGGER no_audit")
	store.audited("t", "ban", AccountStore.audit_player(a), "chửi bậy", {"until": 500}, 10, store.set_banned_until.bind(a, 500))
	store.delete_account(a, 100)
	check_eq(str(store.audit()[0].reason), "chửi bậy", "Deleting a banned account keeps why it is banned")
	var hourly := ServerCleanup.new(store)
	hourly.run(499)
	check_eq(str(store.audit()[0].reason), "chửi bậy", "also after the hourly upkeep")
	hourly.run(500)
	check(str(store.audit()[0].reason).is_empty() and str(store.audit()[0].detail_json).is_empty(), "until the ban is over")
	# The CLI writes the same audit.
	var b := int(store.find_or_create("t:b", "Binh").id)
	ModerationCli.run(store, PackedStringArray(["mute", str(b), "2"]), 1000)
	ModerationCli.run(store, PackedStringArray(["mute", "999", "2"]), 1000)
	ModerationCli.run(store, PackedStringArray(["wipe-scores", str(b)]), 1000)
	store.add_score(b, "piano", 5, 1.0, "", 1000, "song")
	store._exec("CREATE TRIGGER no_audit BEFORE INSERT ON admin_audit BEGIN SELECT RAISE(ABORT, 'test'); END")
	check(ModerationCli.run(store, PackedStringArray(["wipe-scores", str(b)]), 1000)[0] == 1 and store.best_score(b, "piano", 0, "song") == 5,
			"A wipe that cannot be saved is reported as failed")
	store._exec("DROP TRIGGER no_audit")
	var rows := store.audit(0, 10, "")
	check(rows.size() == 2 and rows[0].actor == ModerationCli.ACTOR and rows[0].action == "mute" and rows[0].target == "player:%d" % b,
			"A CLI command writes its row; one that changed nothing does not")
	var cleanup := ServerCleanup.new(store)
	cleanup.run(10 + ModerationRules.AUDIT_KEEP_SECONDS + 1)
	check_eq(store.audit().size(), 1, "Rows older than 180 days go, newer ones stay")
	store.close()


func _test_search() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var dat := int(store.find_or_create("t:1", "Nguyễn Đạt").id)
	var gone := int(store.find_or_create("t:2", "Đạt Hai").id)
	store.delete_account(gone, 1)
	for text: String in ["đạt", "DAT", "nguyen d", "dat nguyen"]:
		check_eq(store.find_players(text).map(func(row: Dictionary) -> int: return int(row.id)), [dat], "'%s' finds Nguyễn Đạt, not a deleted account" % text)
	check(store.find_players("   ").is_empty() and store.find_players("%").is_empty(), "Nothing to look for finds nothing")
	check(store.find_players("dat hai").is_empty(), "Every word must be in the name")
	check_eq(store.recent_players().size(), 1, "The latest logins leave deleted accounts out")
	store.set_banned_until(dat, 100)
	check(store.held_players(99).size() == 1 and store.held_players(100).is_empty(), "A ban counts as running until its last second")
	store.set_progress(dat, JSON.stringify({"quest_status": {"quest_orientation_day": 1}, "quest_step": {"quest_orientation_day": 2}}))
	store.set_progress(int(store.find_or_create("t:3", "Ba").id), "not json")
	var steps: Array = store.quest_progress("quest_orientation_day")
	check(steps.size() == 2 and steps.any(func(row: Dictionary) -> bool: return row.status == 1 and row.step == 2 and row.count == 1), "The first quest's steps are counted, broken progress as none")
	store.close()


func _test_head() -> void:
	var head := "POST /api/admin/x HTTP/1.1\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: %s%s"
	check_eq(AdminHttpServer.parse_head(head % ["2", ""]).status, 200, "A JSON POST is read")
	check_eq(AdminHttpServer.parse_head(head % ["2", "\r\nX-Real-IP: 1.2.3.4"], "9.9.9.9").client_ip, "1.2.3.4", "with Caddy's address of the client")
	check_eq(AdminHttpServer.parse_head(head % ["65537", ""]).status, 413, "A body over 64 KB is refused")
	for bad: String in ["-1", "x", "", "99999999999999999999"]:
		check_eq(AdminHttpServer.parse_head(head % [bad, ""]).status, 400, "A length of '%s' is refused" % bad)
	check_eq(AdminHttpServer.parse_head(head % ["2", "\r\nContent-Length: 3"]).status, 400, "two lengths too")
	check_eq(AdminHttpServer.parse_head(head % ["2", "\r\nTransfer-Encoding: chunked"]).status, 400, "and a chunked body")
	check_eq(AdminHttpServer.parse_head("GET /api/admin/x HTTP/1.1").status, 405, "GET is refused")
	check_eq(AdminHttpServer.parse_head("POST /api/admin/x HTTP/1.1\r\nContent-Type: text/plain\r\nContent-Length: 2").status, 415, "and a form or plain text")
	check_eq(AdminHttpServer.parse_head("POST /other HTTP/1.1").status, 404, "and another path")


# --- the server ---

func _start() -> void:
	server = (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.dev_login = true
	server.admin_port = NetTestSupport.free_port()
	server.admin_config = NetConfig.admin_config({"ADMIN_GOOGLE_CLIENT_ID": CLIENT_ID, "ADMIN_ORIGIN": ORIGIN,
			"ADMIN_GOOGLE_SUB_HASHES": ServerAdmin.hash_of("google:" + SUB)})
	var keys := GoogleKeys.new()
	keys.fetch_enabled = false
	keys.set_keys({KID: _public})
	server.google_keys = keys
	server.add_child(keys)
	root.add_child(server)
	check(NetTestSupport.start_on_free_port(server) == OK and server.admin_http.is_listening(), "The server opens the admin port")
	server.admin.clock = func() -> int: return _now
	server.activity.clock = server.admin.clock
	# The clock stands still here, so the limit of a session's requests would never fill up again.
	server.admin._limit.burst = 100000.0


func _test_http() -> void:
	check_eq((await _call("overview", {}, "")).status, 401, "Without a session nothing answers")
	check_eq((await _call("nonce", {}, "", "http://localhost:9999")).status, 403, "Another origin is refused")
	check_eq((await _call("nonce", {}, "", "")).status, 403, "and none at all")
	var raw := await _raw("POST /api/admin/nonce HTTP/1.1\r\nOrigin: %s\r\nContent-Type: application/json\r\nContent-Length: 3\r\n\r\n[1]" % ORIGIN)
	check_eq(raw.status, 400, "A body that is not an object is refused")
	raw = await _raw("POST /api/admin/nonce HTTP/1.1\r\nX: %s\r\n\r\n" % "a".repeat(AdminHttpServer.MAX_HEAD))
	check_eq(raw.status, 431, "and a head over 16 KB")
	var statuses: Array = []
	for i in 20:
		statuses.append((await _call("nonce", {}, "", ORIGIN, "7.7.7.7")).status)
	check(statuses[0] == 200 and statuses[-1] == 429, "One address without a session is slowed down")


func _test_login() -> void:
	var nonce := await _nonce()
	var good := _google({"nonce": nonce})
	var both: Array = [await _send(_request("login", {"credential": good, "nonce": nonce})),
			await _send(_request("login", {"credential": good, "nonce": nonce}))]
	var answers: Array = [await _read(both[0]), await _read(both[1])]
	var codes: Array = answers.map(func(answer: Dictionary) -> int: return answer.status)
	codes.sort()
	check_eq(codes, [200, 401], "Two logins with one nonce at the same time: one passes")
	for answer: Dictionary in answers:
		token = str(answer.json.get("token", token))
	check(token.length() == 64 and (await _call("session")).json.get("name") == "Chủ Game", "The session token opens the page")
	check_eq((await _call("session")).json.get("waiting"), {"reports": 0.0, "draft": false, "alerts": 0.0}, "and tells what waits for the owner")
	check(not server.admin._sessions.has(token), "The server keeps only its hash")
	check_eq((await _call("login", {"credential": good, "nonce": nonce}, "")).status, 401, "The nonce is used up")
	check_eq((await _call("login", {"credential": good, "nonce": await _nonce()}, "")).status, 401, "A token with another nonce is refused")
	nonce = await _nonce()
	check_eq((await _call("login", {"credential": _google({"nonce": nonce, "aud": "game-client"}), "nonce": nonce}, "")).status, 401, "and a token of the game's own client")
	nonce = await _nonce()
	_now += ServerAdmin.NONCE_SECONDS
	check_eq((await _call("login", {"credential": _google({"nonce": nonce}), "nonce": nonce}, "")).status, 401, "and a nonce older than five minutes")
	check_eq((await _call("login", {"credential": "x".repeat(9000), "nonce": await _nonce()}, "")).status, 401, "and a token far too long")
	var odd := "%s.%s.AAAA" % [Marshalls.utf8_to_base64('{"alg":1,"kid":"x"}'), Marshalls.utf8_to_base64("{}")]
	check_eq((await _call("login", {"credential": odd.replace("=", ""), "nonce": await _nonce()}, "")).status, 401, "and a token whose header is no text (it is answered, not left waiting)")
	nonce = await _nonce()
	var stranger := await _call("login", {"credential": _google({"nonce": nonce, "sub": "42"}), "nonce": nonce}, "")
	check(stranger.status == 403 and stranger.json.hash == ServerAdmin.hash_of("google:42") and not stranger.json.has("token"),
			"A stranger gets no session, only their own hash")
	check_eq(server.accounts.count(), 0, "An admin login makes no player account")


func _test_sessions() -> void:
	await _call("session")
	_now += ServerAdmin.IDLE_SECONDS - 1
	check_eq((await _call("session")).status, 200, "A session lasts 30 minutes without use")
	_now += ServerAdmin.IDLE_SECONDS
	check_eq((await _call("session")).status, 401, "and no longer")
	await _log_in()
	for i in 17:
		_now += ServerAdmin.IDLE_SECONDS - 60
		await _call("session")
	check_eq((await _call("session")).status, 401, "After eight hours it ends however much it is used")
	await _log_in()
	check((await _call("logout")).status == 200 and (await _call("session")).status == 401, "Logging out ends it")
	await _log_in()
	check_eq((await _call("nothing")).status, 404, "An unknown request is a 404")


func _test_reports_and_players() -> void:
	var store := server.accounts
	var an := int(store.find_or_create("t:an", "An <b>x</b>").id)
	var chi := int(store.find_or_create("t:chi", "Chi").id)
	store.set_mssv(chi, "23521234")
	store.touch_login(chi, _now)
	var report := store.add_report(an, chi, ModerationRules.Reason.SPAM, "UIT", JSON.stringify([{"at": _now, "name": "Chi", "text": "mua acc"}]), _now)
	var listed: Dictionary = (await _call("reports")).json
	check(listed.total == 1 and listed.rows[0].reason == "Spam" and listed.rows[0].times == 1 and listed.rows[0].lines[0].text == "mua acc"
			and listed.rows[0].reporter_name == "An <b>x</b>", "A report comes with its chat and how often the player was reported")
	check_eq((await _call("report_done", {"id": 99})).status, 404, "An unknown report is a 404")
	check_eq(int((await _call("reports")).json.waiting.reports), 1, "Every answer carries how many reports wait")
	var closed := await _call("report_done", {"id": report})
	check(closed.status == 200 and store.reports().is_empty() and int(closed.json.waiting.reports) == 0, "Đã xử lý closes it, and its answer already says so")
	check_eq((await _call("reports", {"all": true})).json.rows.size(), 1, "It stays in the full list")
	check((await _call("reports", {"handled": true})).json.rows.size() == 1 and (await _call("reports")).json.rows.is_empty(), "and in that of the handled ones")
	check_eq((await _call("player", {"id": chi})).json.reports.size(), 1, "and on the player's card")
	var found: Dictionary = (await _call("players", {"text": "chi"})).json
	check(found.rows.size() == 1 and int(found.rows[0].id) == chi, "A player is found by name")
	check_eq(int((await _call("players", {"text": str(an)})).json.rows[0].id), an, "and by number")
	check_eq((await _call("players")).json.rows.size(), 2, "Without a text the latest logins come")
	var shown := await _call("player", {"id": chi})
	check(shown.json.mssv == "23••••••" and not shown.text.contains("23521234") and not shown.text.contains("t:chi"),
			"A player's card masks the student number and has no Google ID")
	check_eq((await _call("player", {"id": 999})).status, 404, "An unknown player is a 404")
	check_eq((await _call("ban", {"id": chi, "hours": 24, "reason": " "})).status, 422, "A ban needs a reason")
	for hours: Variant in [-1, 1.5, "3", 24 * 366, null]:
		check_eq((await _call("mute", {"id": chi, "hours": hours})).status, 422, "A mute of %s hours is refused" % str(hours))
	check((await _call("mute", {"id": chi, "hours": 2})).json.until == _now + 7200 and int(store.player(chi).chat_muted_until) == _now + 7200, "A mute is saved")
	await _call("mute", {"id": chi, "hours": 0})
	check_eq(int(store.player(chi).chat_muted_until), 0, "and lifted")
	store.create_session(an, "hash", _now + 1000, _now)
	check((await _call("rename", {"id": an, "reason": "tên có thẻ"})).status == 200 and str(store.player(an).name) == "Sinh viên %d" % an
			and store.session_count() == 0, "An offensive name is replaced and its sessions end")
	store.add_score(chi, "piano", 900, 0.9, "{}", _now, "song")
	check_eq((await _call("wipe_scores", {"id": chi, "game": "pool", "reason": "x"})).status, 404, "Wiping a game never played says so")
	store._exec("CREATE TRIGGER no_audit BEFORE INSERT ON admin_audit BEGIN SELECT RAISE(ABORT, 'test'); END")
	check_eq((await _call("wipe_scores", {"id": chi, "game": "piano", "reason": "x"})).status, 503, "A wipe that cannot be saved is not 'nothing to remove'")
	store._exec("DROP TRIGGER no_audit")
	check((await _call("wipe_scores", {"id": chi, "game": "piano", "reason": "gian lận"})).json.scores == 1 and store.best_score(chi, "piano", 0, "song") == -1, "Wiping removes the rounds")
	var audit := (await _call("audit")).json.rows as Array
	check(audit[0].target_name == "Chi" and audit[4].detail.reports == [float(report)], "The audit shows today's name of the account, and the reports that were closed")
	check_eq(audit.map(func(row: Dictionary) -> String: return row.action), ["wipe_scores", "rename", "unmute", "mute", "report_done"], "Every change is in the audit, refused ones are not")
	check(audit[0].reason == "gian lận" and audit[0].actor == ServerAdmin.hash_of("google:" + SUB).left(8) and audit[0].target == "player:%d" % chi, "with who, whom and why")
	# An admin's own game account.
	var mine := int(store.find_or_create("google:" + SUB, "Chủ").id)
	check((await _call("ban", {"id": mine, "hours": 24, "reason": "x"})).status == 422 and int(store.player(mine).banned_until) == 0, "An admin's account cannot be banned")
	# The database is locked: nothing is saved and the page says why.
	store._exec("CREATE TRIGGER busy BEFORE UPDATE ON players BEGIN SELECT RAISE(ABORT, 'test'); END")
	check((await _call("ban", {"id": chi, "hours": 24, "reason": "x"})).status == 503 and store.audit().size() == audit.size(), "A change the database refuses is a 503 without an audit row")
	store._exec("DROP TRIGGER busy")
	await _test_hold_with_reports(an, chi)
	var quests: Dictionary = (await _call("quests")).json
	check(quests.steps.size() == 4 and quests.not_started == store.count() and quests.done == 0, "The first quest's four steps are counted")


## One action bans and closes the reports: all of it in one audit row, or nothing.
func _test_hold_with_reports(an: int, chi: int) -> void:
	var store := server.accounts
	var rows := store.audit().size()
	var ids: Array = []
	for target: int in [chi, chi, an]:
		ids.append(store.add_report(an if target == chi else chi, target, 0, "UIT", "[]", _now))
	var ban := {"id": chi, "hours": 24, "reason": "x", "reports": ids}
	check_eq((await _call("ban", ban)).status, 422, "A report about someone else refuses the ban")
	ban.reports = [ids[0], 999]
	check_eq((await _call("ban", ban)).status, 404, "so does one that does not exist")
	check(int(store.player(chi).banned_until) == 0 and store.reports().size() == 3 and store.audit().size() == rows, "and nothing is saved")
	store._exec("CREATE TRIGGER busy BEFORE UPDATE ON reports BEGIN SELECT RAISE(ABORT, 'test'); END")
	ban.reports = ids.slice(0, 2)
	check((await _call("ban", ban)).status == 503 and int(store.player(chi).banned_until) == 0, "Reports that cannot be closed take the ban back")
	store._exec("DROP TRIGGER busy")
	check((await _call("ban", ban)).json.closed == 2 and store.reports().size() == 1, "The ban closes both reports")
	check(store.audit().size() == rows + 1 and store.audit()[0].action == "ban", "with one audit row")
	check((await _call("ban", ban)).status == 200, "Sent again (a lost answer), it is no error")
	# The reason the player reads: a code of the list, never the admins' own words.
	check_eq(store.ban_code(chi, int(store.player(chi).banned_until)), "", "Without a reason for the player there is none")
	for bad: Variant in ["x", "Quấy rối", 3, ["spam"], null]:
		check_eq((await _call("ban", {"id": chi, "hours": 24, "reason": "x", "why": bad})).status, 422, "The reason %s for the player is refused" % str(bad))
	var shown: Dictionary = (await _call("ban", {"id": chi, "hours": 48, "reason": "x", "why": "spam"})).json
	check_eq(store.ban_code(chi, int(shown.until)), "spam", "A code of the list goes with the ban")
	check((await _call("player", {"id": chi})).json.audit[0].detail.why == "spam", "and the player's card shows it to the admins")
	var found: Dictionary = (await _call("players")).json
	check(found.held.size() == 1 and int(found.held[0].id) == chi, "The banned player heads the list")
	check_eq((await _call("report_done", {"ids": ids})).status, 422, "Reports about two players cannot be closed as one")
	rows = store.audit().size()
	check((await _call("report_done", {"ids": ids.slice(0, 2)})).status == 200 and store.audit().size() == rows, "Closing closed ones changes nothing")
	for bad: Variant in [[], "x", [1.5], [null]]:
		check((await _call("report_done", {"ids": bad})).status in [200, 404, 422] and store.reports().size() == 1, "ids %s close nothing" % str(bad))
	await _call("ban", {"id": chi, "hours": 0, "reports": [ids[2]]})
	check(int(store.player(chi).banned_until) == 0 and store.reports().size() == 1, "Lifting a ban leaves reports alone")
	await _call("questions_discard")
	check((await _call("audit", {"players": true})).json.rows.all(func(row: Dictionary) -> bool: return str(row.target).begins_with("player:"))
			and str((await _call("audit")).json.rows[0].target) == "questions", "The audit can show only what was done to players")


func _test_online_players() -> void:
	for name: String in ["Binh", "Dung"]:
		var client := NetTestSupport.make_client(self, "Client" + name)
		clients.append(client)
		(client.net as NetClient).connect_to(NetTestSupport.url(server))
		check(await NetTestSupport.wait_until(self, (client.net as NetClient).is_online) and await NetTestSupport.login(self, client, name), "%s logs in" % name)
		(client.net as NetClient).join(name, RoomRules.PUBLIC_CODE)
	var binh := clients[0].net as NetClient
	var dung := clients[1].net as NetClient
	check(await NetTestSupport.wait_until(self, func() -> bool: return binh.room_code != "" and dung.room_code != ""), "and both join the shared room")
	var binh_id := server.login.account_of(binh.api.get_unique_id())
	var dung_id := server.login.account_of(dung.api.get_unique_id())
	var overview: Dictionary = (await _call("overview")).json
	check(overview.online.size() == 2 and overview.online[0].room == RoomRules.PUBLIC_CODE and overview.today == DailyRules.day_of(_now) and overview.changes == null,
			"The overview shows who is online and where")
	check((await _call("player", {"id": binh_id})).json.online == true, "The player's card says so too")
	check_eq((await _call("ban", {"id": binh_id, "hours": 24, "reason": "quấy rối"})).status, 200, "Binh is banned")
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.login.peer_of(binh_id) == 0, 3.0), "and out at once, not at the next minute's check")
	check_eq((await _call("rename", {"id": dung_id, "reason": "tên xấu"})).status, 200, "Dung gets another name")
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.login.peer_of(dung_id) == 0, 3.0), "and is logged out")
	await ticks(30)
	check_eq(str(server.accounts.player(dung_id).name), "Sinh viên %d" % dung_id, "so that the old name does not come back")


## The numbers (PD-128): what the routes answer and refuse, and the request that does not keep a session alive.
func _test_numbers() -> void:
	var today := DailyRules.day_of(_now)
	var range := {"first": today - 6, "last": today}
	server.activity.flush()
	var growth: Dictionary = (await _call("growth", range)).json
	check(growth.days.size() == 1 and growth.days[0].active == 2.0 and growth.days[0].day == today and growth.week.size() == 35 and growth.week[-1] == 2.0
			and growth.month[-1] == 2.0 and growth.born[-1].count == server.accounts.count(), "The two players who were online today are in the day, the week and the month")
	check(growth.from == today - 34 and growth.today == today and growth.since > 0, "with the days before to compare with, 28 at least")
	for path: String in ["retention", "journey", "games", "community"]:
		var answer := await _call(path, range)
		check(answer.status == 200 and answer.json.first == today - 6, "'%s' answers" % path)
		check(not answer.text.contains("google") and not answer.text.contains("t:chi") and not answer.text.contains("Chi"), "without anybody's name or account")
	check((await _call("game", range.merged({"game": "piano"}))).json.variants is Array, "One game answers too")
	for bad: Dictionary in [{}, {"first": today, "last": today - 1}, {"first": today - 90, "last": today}, {"first": today, "last": today + 1},
			{"first": "1", "last": today}, {"first": today - 1.5, "last": today}, {"first": -5, "last": 1}]:
		check_eq((await _call("growth", bad)).status, 422, "The days %s are refused" % JSON.stringify(bad))
	_now += 60
	# A part that fails is null, and the next request asks again.
	expect_error("SQL error: no such table: player_days")
	server.accounts._exec("ALTER TABLE player_days RENAME TO hidden_days")
	var broken: Dictionary = (await _call("growth", {"first": today - 2, "last": today})).json
	check(broken.days == null and broken.week == null and broken.born is Array, "What the database cannot answer is null, the rest is there")
	server.accounts._exec("ALTER TABLE hidden_days RENAME TO player_days")
	check((await _call("growth", {"first": today - 2, "last": today})).json.days is Array, "and it is not kept")
	# Two at once.
	var both: Array = [await _send(_request("retention", {"first": today - 3, "last": today}, null)), await _send(_request("games", {"first": today - 3, "last": today}, null))]
	check((await _read(both[0])).json.has("kept") and (await _read(both[1])).json.has("rounds"), "Two requests at once each get their own answer")
	var health := await _call("health", {"days": 1})
	check(health.status == 200 and health.json.recorded == false and health.json.lines == [] and health.json.names.has("lag") and health.json.online == 0.0, "The server's health answers without files too")
	check_eq((await _call("health", {"days": 31})).status, 422, "for 30 days at most")
	server.admin._limit = RateLimit.new(ServerAdmin.SESSION_RATE, ServerAdmin.SESSION_BURST)
	var refused := 0
	for i in 60:
		refused += int((await _call("live")).status == 429)
	check(refused > 0, "A session that asks without a pause is slowed down")
	_now += 60
	var live: Dictionary = (await _call("live")).json
	check(live.has("online") and live.alerts == [] and not live.has("waiting"), "The live numbers answer from memory")
	for i in 31:
		_now += 60
		await _call("live")
	check_eq((await _call("session")).status, 401, "and do not keep a session alive that nobody uses")
	await _log_in()


func _test_stop() -> void:
	var nonce := await _nonce()
	var answers: Array = []
	# A login that waits for Google's keys while the server stops.
	server.google_keys.fetch_enabled = true
	server.google_keys.certs_url = "http://127.0.0.1:1/none"
	server.google_keys._expires_at = 0.0
	server.admin.handle({"path": "login", "body": {"credential": _google({"nonce": nonce}), "nonce": nonce}, "token": "", "origin": ORIGIN,
			"client_ip": "8.8.8.8"}, func(status: int, _answer: Dictionary) -> void: answers.append(status))
	var admin := server.admin
	var sessions := admin._sessions.size()
	server.stop()
	check(not server.admin_http.is_listening(), "The admin port closes with the server")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not answers.is_empty()), "A login under way is answered")
	check(answers == [503] and admin._sessions.size() == sessions, "without a session")
	for client: Dictionary in clients:
		(client.net as NetClient).disconnect_from_server()
		(client.holder as Node).free()
	server.free()


# --- helpers ---

func _nonce() -> String:
	return str((await _call("nonce", {}, "")).json.get("nonce", ""))


func _log_in() -> void:
	var nonce := await _nonce()
	token = str((await _call("login", {"credential": _google({"nonce": nonce}), "nonce": nonce}, "")).json.get("token", ""))


func _google(overrides: Dictionary) -> String:
	var claims := {"iss": "https://accounts.google.com", "aud": CLIENT_ID, "sub": SUB, "email": "a@example.test", "email_verified": true,
			"name": "Chủ Game", "exp": _now + 3600}
	claims.merge(overrides, true)
	var text := GoogleIdToken.base64url_encode(JSON.stringify({"alg": "RS256", "kid": KID}).to_utf8_buffer()) + "." \
			+ GoogleIdToken.base64url_encode(JSON.stringify(claims).to_utf8_buffer())
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(text.to_ascii_buffer())
	return text + "." + GoogleIdToken.base64url_encode(Crypto.new().sign(HashingContext.HASH_SHA256, hashing.finish(), _private))


## `with` "" sends no session; null the current one. Each request comes from another address unless `ip` says one.
func _call(path: String, body: Dictionary = {}, with: Variant = null, origin: String = ORIGIN, ip: String = "") -> Dictionary:
	return await _raw(_request(path, body, with, origin, ip))


func _request(path: String, body: Dictionary, with: Variant = "", origin: String = ORIGIN, ip: String = "") -> String:
	_ip += 1
	var text := JSON.stringify(body)
	var session := token if with == null else str(with)
	return "POST /api/admin/%s HTTP/1.1\r\nHost: x\r\nX-Real-IP: %s\r\nContent-Type: application/json\r\nContent-Length: %d\r\n%s%s\r\n%s" % [
			path, ip if not ip.is_empty() else "10.1.%d.%d" % [_ip / 250, _ip % 250], text.to_utf8_buffer().size(),
			"Origin: %s\r\n" % origin if not origin.is_empty() else "", "Authorization: %s\r\n" % session if not session.is_empty() else "", text]


func _raw(request: String) -> Dictionary:
	return await _read(await _send(request))


func _send(request: String) -> StreamPeerTCP:
	return await NetTestSupport.http_send(self, server.admin_port, request)


## {status, text (the body), json (the body read, {} when it is not an object)}.
func _read(peer: StreamPeerTCP) -> Dictionary:
	var text := await NetTestSupport.http_read(self, peer)
	var end := text.find("\r\n\r\n")
	var body := text.substr(end + 4) if end >= 0 else ""
	var json := JSON.new()
	var parsed: Variant = json.data if json.parse(body) == OK else {}
	return {"status": int(text.get_slice(" ", 1)) if end >= 0 else 0, "text": body, "json": parsed if parsed is Dictionary else {}}
