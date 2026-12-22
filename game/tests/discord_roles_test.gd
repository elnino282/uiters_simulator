extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/discord_roles_test.gd
## PD-107: Huy hiệu Discord. Units: DiscordTokenVault (round trip, fresh IV, tampering, another key, bad keys), the role
## values and when they are due, the `discord_role_sync` table (enable, rotate, due, unlink, deletion, schema 9 → 10,
## clean-up), the configuration and the Settings row's state machine. A real server with its HTTP port and real clients,
## Discord faked behind DiscordOAuth.transport_override: a link that turns the badges on with one consent (scope without
## PKCE, a sealed and rotated token, the first push), a link Discord refuses the badges for, Bật/Tắt as older apps send them, pushes after a year and after ĐRL alone, a grant for another Discord account, a grant without the scope,
## turning it off, Discord revoking the grant, refusing the app's credentials (rows kept, pushes paused), a rotated token
## stored before the values are written, also when another process locks the database, unlink,
## account deletion, a server without the key, and logs without a token or Discord ID.

const SECRET := "test-secret-value-xyz"
const CLIENT_ID := "1580716894455857164"
const REDIRECT := "http://localhost:9081/api/auth/discord/callback"
## 32 bytes, base64: a test key only.
const KEY := "MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY="
const OTHER_KEY := "ZmVkY2JhOTg3NjU0MzIxMGZlZGNiYTk4NzY1NDMyMTA="
const LOCK_DB := "user://test_discord_roles_lock.db"

var server: NetServer
var http_port := 0
var clients: Dictionary[String, Dictionary] = {}
## Discord's fake: the role-connection PUTs ([access, body]), the revokes ([token, hint]), refresh tokens that are dead.
var puts: Array = []
var revokes: Array = []
var dead: Dictionary = {}
var logs: Array[String] = []
var now := [0.0]
var ip_count := 0
## The cookie each state's start set in the test's "browser" (sent back with its callback, SEC-M7).
var cookies: Dictionary[String, String] = {}
## The last start page shown, and the authorization-code forms Discord's token endpoint got.
var start_page := ""
var token_forms: Array[Dictionary] = []


func run_tests() -> void:
	_test_vault()
	_test_values()
	_test_store()
	_test_migration()
	_test_config()
	_test_state_machine()
	_test_pushes()
	_test_locked_push()
	await _start()
	await _test_turn_on()
	await _test_sweep()
	await _test_refused_scope()
	await _test_taken()
	await _test_wrong_account()
	await _test_missing_scope()
	await _test_turn_off()
	await _test_turn_on_again()
	await _test_revoked()
	await _test_unlink_and_deletion()
	_test_logs()
	NetTestSupport.cleanup(server, clients.values())
	await ticks(2)


# --- units ---

func _test_vault() -> void:
	for bad: String in ["", "   ", "abc", Marshalls.raw_to_base64(PackedByteArray([1, 2, 3]))]:
		check(DiscordTokenVault.from_base64(bad) == null, "A key that is not 32 bytes is refused ('%s')" % bad)
	var vault := DiscordTokenVault.from_base64(KEY)
	check(vault != null and vault.key_id.length() == 16, "A 32-byte key makes a vault with a short key id")
	var token := "refresh-Tôi-" + "x".repeat(40)
	var sealed := vault.seal(token)
	check(not sealed.contains("refresh") and not sealed.contains(token), "The sealed text does not contain the token")
	check_eq(vault.open(sealed), token, "and opens back to it")
	check(vault.seal(token) != sealed, "Each seal uses a fresh IV")
	check_eq(vault.open(vault.seal("")), "", "An empty token round-trips as empty")
	var parts := sealed.split(".")
	var ct := Marshalls.base64_to_raw(parts[1])
	ct[0] = ct[0] ^ 1
	check_eq(vault.open(".".join([parts[0], Marshalls.raw_to_base64(ct), parts[2]])), "", "A changed ciphertext is refused")
	check_eq(vault.open(".".join([parts[0], parts[1], Marshalls.raw_to_base64(PackedByteArray([0]).duplicate())])), "", "A cut MAC is refused")
	check_eq(vault.open(parts[0] + "." + parts[1]), "", "A missing part is refused")
	var other := DiscordTokenVault.from_base64(OTHER_KEY)
	check(other.key_id != vault.key_id, "Another key has another id")
	check_eq(other.open(sealed), "", "and cannot open the token")


func _test_values() -> void:
	var start := DiscordRules.role_values(0, 0, 0)
	check_eq([start.year, start.graduated, start.drl, start.best_elo], ["1", "0", "0", "0"], "A new player: year 1, not graduated")
	check_eq(start.first_played, "1970-01-01T00:00:00Z", "first_played is ISO 8601 UTC")
	var mid := DiscordRules.role_values(450, 1234, 1765497600)
	check_eq([mid.year, mid.graduated, mid.drl, mid.best_elo], ["3", "0", "450", "1234"], "450 ĐRL is year 3")
	check_eq(mid.first_played, "2025-12-12T00:00:00Z", "with the creation date")
	var done := DiscordRules.role_values(900, 0, 0)
	check_eq([done.year, done.graduated], ["4", "1"], "800 ĐRL and more: year 4, graduated")
	check_eq(DiscordRules.role_values(-5, -3, 0).drl, "0", "No negative values reach Discord")
	check(DiscordRules.role_push_due({}, mid, 0, 0), "Never sent: due at once")
	check(not DiscordRules.role_push_due(mid, mid.duplicate(), 0, 999999), "Nothing new: not due")
	var next_year := DiscordRules.role_values(610, 1234, 1765497600)
	check(not DiscordRules.role_push_due(mid, next_year, 1000, 1000 + DiscordRules.ROLE_PUSH_GAP - 1), "A new year waits the gap")
	check(DiscordRules.role_push_due(mid, next_year, 1000, 1000 + DiscordRules.ROLE_PUSH_GAP), "then goes")
	var drl_only := DiscordRules.role_values(460, 1234, 1765497600)
	check(not DiscordRules.role_push_due(mid, drl_only, 0, DiscordRules.ROLE_DRL_GAP - 1), "ĐRL alone waits a day")
	check(DiscordRules.role_push_due(mid, drl_only, 0, DiscordRules.ROLE_DRL_GAP), "then goes")


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "a store in memory opens")
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	check(not store.discord_roles_enable(a, "sealed", "k", 10), "Badges need a linked Discord account")
	store.discord_link(a, "111", "an", "An", 10)
	store.discord_link(b, "222", "binh", "", 10)
	check(store.discord_roles_enable(a, "sealed1", "k", 10) and store.discord_roles_enable(b, "sealed2", "k", 10), "Linked players turn them on")
	check_eq(store.discord_roles_of(a).refresh_sealed, "sealed1", "the sealed token is stored")
	check(store.discord_roles_set_token(a, "sealed1b") and store.discord_roles_of(a).refresh_sealed == "sealed1b", "A rotated token replaces it")
	store.discord_roles_pushed(a, "{\"year\":\"1\"}", 50, true)
	check_eq([store.discord_roles_of(a).last_push_at, store.discord_roles_of(a).checked_at, store.discord_roles_of(a).last_values_json],
			[50, 50, "{\"year\":\"1\"}"], "A push records what was sent and when")
	store.discord_roles_pushed(a, "", 60, false)
	check_eq([store.discord_roles_of(a).last_push_at, store.discord_roles_of(a).failures], [50, 1], "A failed push only counts")
	check_eq(store.discord_roles_due(55, 10), [b], "Due: the players not looked at since the time given")
	store.discord_roles_checked(b, 70)
	check_eq(store.discord_roles_due(100, 10), [a, b], "oldest first")
	check_eq(store.discord_roles_due(100, 1), [a], "at most the limit")
	check(store.discord_roles_enable(a, "sealed1c", "k", 80) and store.discord_roles_of(a).last_values_json == "", "Turning on again starts over")
	check_eq(store.best_rating(a), 0, "No rated match: best rating 0")
	store._exec("INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (?, 'basketball', 1100, 1, 0, 1), (?, 'pool', 1260, 3, 1, 1)", [a, a])
	check_eq(store.best_rating(a), 1260, "The best rating is the highest of any game")
	check(store.discord_roles_clear(a) and store.discord_roles_of(a).is_empty(), "Clearing turns them off")
	check(not store.discord_roles_set_token(a, "late"), "A token rotated after that is not stored")
	check(store.discord_roles_of(a).is_empty(), "and the row stays gone")
	store.discord_roles_enable(a, "s", "k", 90)
	check(store.discord_unlink(a) and store.discord_roles_of(a).is_empty(), "Unlinking removes the badges too")
	check(store.delete_account(b, 100) and store.discord_roles_of(b).is_empty(), "Deleting the account removes them")
	store.close()


func _test_migration() -> void:
	var path := "user://discord_roles_test.db"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var store := AccountStore.new()
	check(store.open(path), "a file database opens")
	var a := int(store.find_or_create("t:old", "Cu").id)
	store.discord_link(a, "444", "cu", "", 1)
	store._exec("DROP TABLE discord_role_sync")
	store._exec("UPDATE meta SET value = '9' WHERE key = 'schema_version'")
	store.close()
	check(store.open(path), "A schema-9 file opens with this build")
	check_eq(store.schema_version(), AccountStore.SCHEMA_VERSION, "and is the current schema")
	check(not store.discord_of(a).is_empty(), "the link is kept")
	check(store.discord_roles_enable(a, "s", "k", 1), "the new table works")
	# An older server (a rollback) unlinked without touching discord_role_sync.
	store._exec("DELETE FROM discord_links WHERE player_id = ?", [a])
	store.close()
	check(store.open(path), "it opens again")
	check(store.discord_roles_of(a).is_empty(), "A badge row without its link is removed at open")
	store.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_config() -> void:
	var env := {"DISCORD_LINK_ENABLED": "1", "DISCORD_CLIENT_ID": CLIENT_ID, "DISCORD_CLIENT_SECRET": SECRET,
			"DISCORD_REDIRECT_URI": REDIRECT}
	check_eq(NetConfig.discord_config(env, false).token_key, "", "Without DISCORD_TOKEN_KEY the key is empty")
	check(NetConfig.discord_config(env, false).enabled, "and linking still works")
	env["DISCORD_TOKEN_KEY"] = " " + KEY + " "
	check_eq(NetConfig.discord_config(env, false).token_key, KEY, "The key is read and trimmed")
	check(NetConfig.DISCORD_ENV.has("DISCORD_TOKEN_KEY"), "and comes from the environment")


## Pushes against Discord's answers, without a server: only `invalid_grant` ends a row.
func _test_pushes() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("t:a", "An").id)
	store.discord_link(a, "111", "an", "An", 10)
	var vault := DiscordTokenVault.from_base64(KEY)
	var oauth := DiscordOAuth.new()
	oauth.client_id = CLIENT_ID
	var at := [100000.0]
	var refresh := [_ok("")]
	var calls := {"refresh": 0, "put": 0, "revoke": 0}
	var stored_at_put: Array[String] = []
	oauth.transport_override = func(_method: int, url: String, _headers: PackedStringArray, _body: String) -> Dictionary:
		if url.ends_with("/oauth2/token"):
			calls.refresh += 1
			return refresh[0]
		if url.ends_with("/role-connection"):
			calls.put += 1
			stored_at_put.append(vault.open(str(store.discord_roles_of(a).refresh_sealed)))
			return _ok("{}")
		calls.revoke += 1
		return _ok("")
	var ended: Array[int] = []
	var make := func() -> ServerDiscordRoles:
		var out := ServerDiscordRoles.new(store, oauth, vault)
		out.clock = func() -> float: return at[0]
		out.log_line = func(_line: String) -> void: pass
		out.turned_off = func(account: int) -> void: ended.append(account)
		return out
	store.discord_roles_enable(a, vault.seal("rt-1"), vault.key_id, 10)
	var http := func(code: int, body: String) -> Dictionary: return {"result": HTTPRequest.RESULT_SUCCESS, "code": code, "body": body}
	for refused: Dictionary in [http.call(401, ""), http.call(401, "{\"error\":\"invalid_client\"}"), http.call(400, "{\"error\":\"invalid_client\"}")]:
		refresh[0] = refused
		var roles: ServerDiscordRoles = make.call()
		calls.refresh = 0
		at[0] += DiscordRules.ROLE_PUSH_GAP
		roles.tick()
		check(calls.refresh == 1 and vault.open(str(store.discord_roles_of(a).refresh_sealed)) == "rt-1" and ended.is_empty(),
				"HTTP %d '%s': the app is refused, the row stays" % [refused.code, refused.body])
		at[0] += ServerDiscordRoles.CREDENTIALS_PAUSE - 1.0
		roles.tick()
		roles.push(a)
		check_eq(calls.refresh, 1, "and nothing is pushed for a while")
		at[0] += 1.0
		roles.tick()
		check_eq(calls.refresh, 2, "then it is tried again")
	var after: ServerDiscordRoles = make.call()
	refresh[0] = http.call(400, "")
	at[0] += DiscordRules.ROLE_PUSH_GAP
	after.tick()
	check(not store.discord_roles_of(a).is_empty() and int(store.discord_counts().failing) == 1, "A 400 without a reason only counts as a failure")
	var token := func(name: String) -> Dictionary: return _ok(JSON.stringify({"access_token": "t",
			"scope": "identify role_connections.write", "refresh_token": name}))
	refresh[0] = token.call("rt-2")
	at[0] += DiscordRules.ROLE_PUSH_GAP
	after.tick()
	check(calls.put == 1 and stored_at_put[-1] == "rt-2", "The rotated token is stored before the values are written")
	check_eq(int(store.discord_counts().failing), 0, "and the push that worked clears the failures")
	store._exec("CREATE TRIGGER no_token BEFORE UPDATE OF refresh_sealed ON discord_role_sync BEGIN SELECT RAISE(ABORT, 'test'); END")
	check(not store.discord_roles_set_token(a, "x"), "A token the database refuses is reported")
	refresh[0] = token.call("rt-3")
	calls.revoke = 0
	after.push(a)
	check(calls.put == 2 and calls.revoke == 0 and not store.discord_roles_of(a).is_empty(), "and the grant is not revoked for it")
	store._exec("DROP TRIGGER no_token")
	refresh[0] = http.call(400, "{\"error\":\"invalid_grant\"}")
	after.push(a)
	check(store.discord_roles_of(a).is_empty() and ended == [a], "invalid_grant ends the row and tells its owner")
	oauth.free()
	store.close()


## Another process locks the database, reads too, while Discord answers a push: the rotated token is not taken for one of
## a sync that was turned off, and is stored once the lock is gone. Turned off while the values are written: revoked.
func _test_locked_push() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK_DB))
	var store := AccountStore.new()
	store.open(LOCK_DB)
	var other := AccountStore.new()
	other.open(LOCK_DB)
	var a := int(store.find_or_create("t:a", "An").id)
	store.discord_link(a, "111", "an", "An", 10)
	var vault := DiscordTokenVault.from_base64(KEY)
	var oauth := DiscordOAuth.new()
	oauth.client_id = CLIENT_ID
	var calls: Array[String] = []
	var turn_off := [false]
	oauth.transport_override = func(_method: int, url: String, _headers: PackedStringArray, body: String) -> Dictionary:
		if url.ends_with("/oauth2/token"):
			calls.append("token")
			check(other._exec("BEGIN EXCLUSIVE"), "Another process locks the database")
			return _ok(JSON.stringify({"access_token": "t", "scope": "identify role_connections.write", "refresh_token": "rt-2"}))
		if url.ends_with("/role-connection"):
			calls.append("put")
			check_eq(JSON.parse_string(body).platform_username, "An", "The player's name was read before the lock")
			check(not store.discord_roles_gone(a), "A locked database does not say the sync is off")
			other._exec("COMMIT")
			if turn_off[0]:
				store.discord_roles_clear(a)
			return _ok("{}")
		calls.append("revoke")
		return _ok("")
	var roles := ServerDiscordRoles.new(store, oauth, vault)
	roles.log_line = func(_line: String) -> void: pass
	store.discord_roles_enable(a, vault.seal("rt-1"), vault.key_id, 10)
	roles.push(a)
	check_eq(calls, ["token", "put"], "The values are written and the grant is not revoked")
	check_eq(vault.open(str(store.discord_roles_of(a).get("refresh_sealed", ""))), "rt-2", "and the rotated token is stored after the lock")
	calls.clear()
	turn_off[0] = true
	roles.push(a)
	check_eq(calls, ["token", "put", "revoke"], "Turned off before the token could be stored: it is revoked")
	check(store.discord_roles_gone(a), "and the row stays gone")
	oauth.free()
	store.close()
	other.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK_DB))


func _test_state_machine() -> void:
	var link := DiscordLinkState.new()
	link.on_status(_status(true, "", 0, true, true))
	check_eq(link.on_status(_status(true, DiscordRules.EVENT_ROLES, 0, true, false)), "", "Discord ending them: no toast")
	check(link.state == DiscordLinkState.State.LINKED and link.hint == DiscordRules.refusal_text(DiscordRules.Refusal.GRANT_REVOKED),
			"but still linked, and the row says why")
	link.on_status(_status(false, DiscordRules.EVENT_UNLINKED, 0, false, false))
	link.press(DiscordLinkState.ACTION_CONNECT)
	link.on_url(12)
	check_eq(link.on_status(_status(true, DiscordRules.EVENT_LINKED, 12, true, true)), DiscordLinkState.LINKED_BADGES_TOAST % "an",
			"A link that brought the badges: one toast for both")


func _status(linked: bool, event: String, op: int, available: bool, roles: bool) -> Dictionary:
	return {"enabled": true, "linked": linked, "username": "an" if linked else "", "display_name": "", "visible": false,
			"pending": false, "event": event, "op": op, "refusal": 0, "roles_available": available, "roles": roles}


# --- a real server ---

func _start() -> void:
	server = (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.port = 20000 + randi() % 20000
	http_port = 40000 + randi() % 20000
	server.http_port = http_port
	server.dev_login = true
	server.discord_config = NetConfig.discord_config({"DISCORD_LINK_ENABLED": "1", "DISCORD_CLIENT_ID": CLIENT_ID,
			"DISCORD_CLIENT_SECRET": SECRET, "DISCORD_REDIRECT_URI": REDIRECT, "DISCORD_TOKEN_KEY": KEY}, false)
	root.add_child(server)
	server.start()
	check(server.discord.roles != null, "The server starts with the badges on")
	check(server.discord.describe().contains("roles: on"), "and says so")
	server.discord.oauth.transport_override = _transport
	server.discord.log_line = func(line: String) -> void: logs.append(line)
	server.discord.clock = func() -> float: return now[0]
	now[0] = Time.get_unix_time_from_system()
	server.discord._request_limit = RateLimit.new(100.0, 100.0)
	server.discord._ip_limit = RateLimit.new(100.0, 100.0)
	server.discord._global_limit = RateLimit.new(100.0, 100.0)
	server.discord._start_ip_limit = RateLimit.new(100.0, 100.0)
	server.discord._start_global_limit = RateLimit.new(100.0, 100.0)
	for key: String in ["A", "B", "C", "D", "E"]:
		check(await _connect(key, "Nguoi " + key), "%s is logged in" % key)


func _connect(key: String, display_name: String) -> bool:
	var client: Dictionary = NetTestSupport.make_client(self, "%s%d" % [key, Time.get_ticks_usec()])
	clients[key] = client
	var net := client.net as NetClient
	client["statuses"] = record(net.discord_status)
	client["urls"] = record(net.discord_link_url)
	net.connect_to(NetTestSupport.url(server))
	if not await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()):
		return false
	return await NetTestSupport.login(self, client, display_name)


func _account(key: String) -> int:
	return server.login.account_of((clients[key].net as NetClient).api.get_unique_id())


## Asks for a link (or, with `roles`, the badges) as `key`, presses Tiếp tục on its start page like the player's
## browser and returns the authorize URL's query ({} when none came).
func _request(key: String, roles: bool) -> Dictionary:
	var urls: Array = clients[key].urls
	var before := urls.size()
	var net := clients[key].net as NetClient
	if roles:
		net.lobby.request_discord_roles(true)
	else:
		net.request_discord_link()
	if not await NetTestSupport.wait_until(self, func() -> bool: return urls.size() > before):
		return {}
	var body := "t=" + str(urls[-1][0]).get_slice("?t=", 1)
	start_page = str((await _http("GET %s?%s HTTP/1.1\r\nHost: localhost\r\nX-Real-IP: %s\r\n\r\n" % [
			HttpCallbackServer.START_PATH, body, _next_ip()])).body)
	var head := str((await _http("POST %s HTTP/1.1\r\nHost: localhost\r\nX-Real-IP: %s\r\nSec-Fetch-Site: same-origin\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: %d\r\n\r\n%s" % [
			HttpCallbackServer.START_PATH, _next_ip(), body.length(), body])).head)
	var location := _location(head)
	var cookie := ""
	for line in head.split("\r\n"):
		if line.begins_with("Set-Cookie: " + ServerDiscord.COOKIE_NAME + "="):
			cookie = line.trim_prefix("Set-Cookie: ").get_slice(";", 0)
	var query := _query_of(location)
	cookies[str(query.get("state", ""))] = cookie
	return query


## The Location header of an answer's head ("" when absent).
func _location(head: String) -> String:
	for line in head.split("\r\n"):
		if line.begins_with("Location: "):
			return line.trim_prefix("Location: ")
	return ""


func _wait_event(key: String, event: String, count_before: int) -> bool:
	var statuses: Array = clients[key].statuses
	return await NetTestSupport.wait_until(self, func() -> bool:
		for i in range(count_before, statuses.size()):
			if str(statuses[i][0].get("event", "")) == event:
				return true
		return false)


func _last_status(key: String) -> Dictionary:
	var statuses: Array = clients[key].statuses
	return statuses[-1][0] if not statuses.is_empty() else {}


## Links `key` to Discord `id` with the badges; returns the callback's status.
func _link(key: String, id: String, name: String) -> int:
	var query := await _request(key, false)
	var answer := await _callback("code=roles:%s:%s&state=%s" % [id, name, str(query.state).uri_encode()])
	return int(answer.status)


func _test_turn_on() -> void:
	var before := puts.size()
	var query := await _request("A", false)
	check_eq(query.get("scope"), "identify role_connections.write", "Kết nối asks Discord for the link and the badges at once")
	check(not query.has("code_challenge") and not query.has("code_challenge_method"), "without PKCE, which Discord refuses with that scope")
	check(start_page.contains(DiscordCallbackPage.BADGES_NOTICE), "and the start page says what Discord will receive")
	var count: int = (clients.A.statuses as Array).size()
	var answer := await _callback("code=roles:111:anh&state=" + str(query.state).uri_encode())
	check_eq(answer.status, 200, "Discord's callback links")
	check(str(answer.body).contains(DiscordCallbackPage.BADGES_ON), "and the page says how to get the roles")
	check(not token_forms[-1].has("code_verifier"), "The token request carries no verifier")
	check(await _wait_event("A", DiscordRules.EVENT_LINKED, count), "A is told")
	check(_last_status("A").linked and _last_status("A").roles, "linked, with the badges on")
	var row := server.accounts.discord_roles_of(_account("A"))
	check(not row.is_empty() and not str(row.refresh_sealed).contains("rt-"), "The refresh token is stored sealed, never in clear")
	check(await NetTestSupport.wait_until(self, func() -> bool: return puts.size() > before), "The values go to Discord at once")
	var body: Dictionary = puts[-1][1]
	check_eq(body.platform_name, "UITERS SIMULATOR", "under the game's name")
	check_eq(body.platform_username, "Nguoi A", "and the in-game name")
	check_eq([body.metadata.year, body.metadata.graduated, body.metadata.drl], ["1", "0", "0"], "with A's year, graduation and ĐRL")
	check(not JSON.stringify(body).contains("@") and not JSON.stringify(body).contains("mssv"), "and nothing else about A")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.discord.roles.vault.open(str(server.accounts.discord_roles_of(_account("A")).refresh_sealed)) == "rt-111-2"),
		"The token Discord rotated to replaces the old one")
	check(revokes.filter(func(r: Array) -> bool: return str(r[0]).begins_with("rt-111")).is_empty(), "and the grant is not revoked")


func _test_sweep() -> void:
	var a := _account("A")
	var before := puts.size()
	now[0] += 61.0
	await ticks(3)
	check_eq(puts.size(), before, "Nothing changed: no push")
	server.accounts._exec("UPDATE players SET drl_total = 450 WHERE id = ?", [a])
	now[0] += DiscordRules.ROLE_PUSH_GAP
	check(await NetTestSupport.wait_until(self, func() -> bool: return puts.size() > before), "A new year is pushed after the gap")
	check_eq(puts[-1][1].metadata.year, "3", "with year 3")
	before = puts.size()
	server.accounts._exec("UPDATE players SET drl_total = 460 WHERE id = ?", [a])
	now[0] += DiscordRules.ROLE_PUSH_GAP + 61.0
	await ticks(5)
	check_eq(puts.size(), before, "ĐRL alone does not go after ten minutes")
	now[0] += DiscordRules.ROLE_DRL_GAP
	check(await NetTestSupport.wait_until(self, func() -> bool: return puts.size() > before), "but does after a day")
	check_eq(puts[-1][1].metadata.drl, "460", "with the new ĐRL")
	# Sessions are checked against the wall clock: bring the test clock back for the next callbacks.
	now[0] = Time.get_unix_time_from_system()


func _test_refused_scope() -> void:
	var query := await _request("B", false)
	var statuses: Array = clients.B.statuses
	var count := statuses.size()
	var answer := await _callback("error=invalid_scope&state=" + str(query.state).uri_encode())
	check_eq(answer.status, 303, "Discord refuses the badges: the browser goes back to Discord")
	check(not str(answer.head).contains("Set-Cookie"), "with its cookie kept")
	var again := _query_of(_location(str(answer.head)))
	check(again.get("scope") == "identify" and again.get("code_challenge_method") == "S256", "for identify alone, with PKCE")
	check(str(again.state) != str(query.state), "under a new state")
	check_eq((await _callback("code=roles:222:binh&state=" + str(query.state).uri_encode())).status, 400, "The first state is used up")
	check_eq(statuses.size(), count, "B's game keeps waiting")
	cookies[str(again.state)] = cookies[str(query.state)]
	answer = await _callback("code=ok:222:binh&state=" + str(again.state).uri_encode())
	check_eq(answer.status, 200, "and the second answer links")
	check(not str(answer.body).contains(DiscordCallbackPage.BADGES_ON), "with no word of badges")
	check(await _wait_event("B", DiscordRules.EVENT_LINKED, count), "B is told")
	check(_last_status("B").linked and _last_status("B").roles_available and not _last_status("B").roles, "linked, and offered the badges, off")
	query = await _request("B", true)
	count = statuses.size()
	check_eq((await _callback("error=invalid_scope&state=" + str(query.state).uri_encode())).status, 502, "Bật has nothing to fall back to")
	check(await _wait_event("B", DiscordRules.EVENT_FAILED, count) and _last_status("B").linked
			and _last_status("B").refusal == DiscordRules.Refusal.DISCORD_ERROR, "B is told, and stays linked")
	check("\n".join(logs).contains("\"discord_error\":\"invalid_scope\""), "The log names Discord's error")
	query = await _request("B", true)
	await _callback("error=%3Cb%3Ebad&state=" + str(query.state).uri_encode())
	check(not "\n".join(logs).contains("<b>bad"), "but never text a browser made up")


func _test_taken() -> void:
	var revoked := revokes.size()
	check_eq(await _link("C", "111", "anh"), 409, "A's Discord account cannot link to C")
	check(server.accounts.discord_of(_account("C")).is_empty() and server.accounts.discord_roles_of(_account("C")).is_empty(), "C gets nothing")
	await ticks(3)
	check(revokes.size() == revoked and server.discord.roles.is_on(_account("A")),
			"and nothing is revoked: Discord could end A's badges with that grant")
	(clients.A.net as NetClient).lobby.request_discord_roles(false)
	check(await NetTestSupport.wait_until(self, func() -> bool: return not server.discord.roles.is_on(_account("A"))), "Once A's badges are off")
	revoked = revokes.size()
	check_eq(await _link("C", "111", "anh"), 409, "C is still refused")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return revokes.slice(revoked).any(func(r: Array) -> bool: return r[0] == "rt-111-1" and r[1] == "refresh_token")), "and that grant is revoked")
	await _test_turn_on_again()


func _test_turn_on_again() -> void:
	var query := await _request("A", true)
	check_eq(query.get("scope"), "identify role_connections.write", "Bật on a linked account asks for the same scopes")
	check(not query.has("code_challenge"), "without PKCE")
	var count: int = (clients.A.statuses as Array).size()
	check_eq((await _callback("code=roles:111:anh&state=" + str(query.state).uri_encode())).status, 200, "and turns the badges on")
	check(await _wait_event("A", DiscordRules.EVENT_ROLES, count) and _last_status("A").roles, "A is told")


func _test_wrong_account() -> void:
	var query := await _request("B", true)
	var status := int((await _callback("code=roles:999:khac&state=" + str(query.state).uri_encode())).status)
	check_eq(status, 409, "A grant from another Discord account is refused")
	await NetTestSupport.wait_until(self, func() -> bool: return _last_status("B").get("event") == DiscordRules.EVENT_FAILED)
	check(_last_status("B").refusal == DiscordRules.Refusal.WRONG_ACCOUNT and not _last_status("B").roles, "B is told why, badges off")
	check(server.accounts.discord_roles_of(_account("B")).is_empty(), "nothing is stored")
	check_eq(server.accounts.discord_of(_account("B")).discord_user_id, "222", "and B's link is untouched")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return revokes.any(func(r: Array) -> bool: return r[0] == "rt-999-1" and r[1] == "refresh_token")), "and that grant is revoked")


func _test_missing_scope() -> void:
	var query := await _request("B", true)
	var answer := await _callback("code=noscope:222:binh&state=" + str(query.state).uri_encode())
	check_eq(answer.status, 502, "A grant without role_connections.write is refused")
	check(server.accounts.discord_roles_of(_account("B")).is_empty(), "and nothing is stored")


func _test_turn_off() -> void:
	var a := _account("A")
	var before := puts.size()
	var count: int = (clients.A.statuses as Array).size()
	(clients.A.net as NetClient).lobby.request_discord_roles(false)
	check(await _wait_event("A", DiscordRules.EVENT_ROLES, count), "Tắt is answered")
	check(not _last_status("A").roles, "the badges are off")
	check(server.accounts.discord_roles_of(a).is_empty(), "and the token is gone")
	check(await NetTestSupport.wait_until(self, func() -> bool: return puts.size() > before), "Discord's values are cleared")
	check_eq(puts[-1][1].metadata, {}, "(an empty role connection)")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return revokes.any(func(r: Array) -> bool: return str(r[0]).begins_with("rt-111") and r[1] == "refresh_token")),
		"and the grant is revoked")
	check(not server.accounts.discord_of(a).is_empty(), "The link itself stays")


func _test_revoked() -> void:
	check_eq(await _link("C", "333", "chi"), 200, "C links with the badges")
	var c := _account("C")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return not str(server.accounts.discord_roles_of(c).get("last_values_json", "")).is_empty()), "and its first push lands")
	dead["333"] = true
	server.accounts._exec("UPDATE players SET drl_total = 210 WHERE id = ?", [c])
	var count: int = (clients.C.statuses as Array).size()
	now[0] += DiscordRules.ROLE_PUSH_GAP + 61.0
	check(await _wait_event("C", DiscordRules.EVENT_ROLES, count), "When Discord refuses the token, C is told")
	check(not _last_status("C").roles and server.accounts.discord_roles_of(c).is_empty(), "and the badges are off")
	now[0] = Time.get_unix_time_from_system()


func _test_unlink_and_deletion() -> void:
	check_eq(await _link("D", "444", "duy"), 200, "D links with the badges")
	var d := _account("D")
	var before := puts.size()
	var count: int = (clients.D.statuses as Array).size()
	(clients.D.net as NetClient).request_discord_unlink()
	check(await _wait_event("D", DiscordRules.EVENT_UNLINKED, count), "D unlinks")
	check(server.accounts.discord_roles_of(d).is_empty() and server.accounts.discord_of(d).is_empty(), "link and badges are gone")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return puts.slice(before).any(func(p: Array) -> bool: return (p[1].metadata as Dictionary).is_empty())), "Discord's values are cleared")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return revokes.any(func(r: Array) -> bool: return str(r[0]).begins_with("rt-444"))), "and the grant revoked")
	check_eq(await _link("E", "555", "em"), 200, "E links with the badges")
	var e := _account("E")
	before = puts.size()
	(clients.E.net as NetClient).delete_account()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.accounts.is_deleted(e)), "E deletes the account")
	check(server.accounts.discord_roles_of(e).is_empty(), "the badges go with it")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return revokes.any(func(r: Array) -> bool: return str(r[0]).begins_with("rt-555"))), "and the grant is revoked")
	# A server without DISCORD_TOKEN_KEY links but offers no badges.
	var plain := ServerDiscord.new(server.lobby, server.accounts, server.login, NetConfig.discord_config({"DISCORD_LINK_ENABLED": "1",
			"DISCORD_CLIENT_ID": CLIENT_ID, "DISCORD_CLIENT_SECRET": SECRET, "DISCORD_REDIRECT_URI": REDIRECT}, false), server.discord.oauth)
	check(plain.enabled and plain.roles == null, "Without the key: linking on, badges off")
	check(plain.describe().contains("roles: off") and not plain.describe().contains(KEY), "the log says so without a value")
	check(not plain.status_of(_account("A")).roles_available, "and no player is offered them")


func _test_logs() -> void:
	var all := "\n".join(logs)
	for secret: String in ["rt-", "tok:", "anh", "binh", KEY, SECRET]:
		check(not all.contains(secret), "No log line contains '%s'" % secret.left(6))
	check(all.contains("\"discord_roles\""), "The badge operations are logged")


# --- Discord's fake ---

func _transport(_method: int, url: String, headers: PackedStringArray, body: String) -> Variant:
	if url.ends_with("/oauth2/token/revoke"):
		var form := _query_of("?" + body)
		revokes.append([str(form.get("token", "")), str(form.get("token_type_hint", ""))])
		return _ok("")
	if url.ends_with("/oauth2/token"):
		var form := _query_of("?" + body)
		if form.get("grant_type") == "refresh_token":
			var parts := str(form.get("refresh_token", "")).split("-")
			if parts.size() != 3 or dead.has(parts[1]):
				return {"result": HTTPRequest.RESULT_SUCCESS, "code": 400, "body": "{\"error\":\"invalid_grant\"}"}
			return _ok(JSON.stringify({"access_token": "tok:%s:x" % parts[1], "token_type": "Bearer",
					"scope": "identify role_connections.write", "refresh_token": "rt-%s-%d" % [parts[1], int(parts[2]) + 1]}))
		token_forms.append(form)
		var code := str(form.get("code", "")).split(":")
		if code.size() != 3:
			return {"result": HTTPRequest.RESULT_SUCCESS, "code": 400, "body": ""}
		match code[0]:
			"ok":
				return _ok(JSON.stringify({"access_token": "tok:%s:%s" % [code[1], code[2]], "scope": "identify"}))
			"roles":
				return _ok(JSON.stringify({"access_token": "tok:%s:%s" % [code[1], code[2]], "scope": "identify role_connections.write",
						"refresh_token": "rt-%s-1" % code[1]}))
			"noscope":
				return _ok(JSON.stringify({"access_token": "tok:%s:%s" % [code[1], code[2]], "scope": "identify",
						"refresh_token": "rt-%s-1" % code[1]}))
	if url.ends_with("/users/@me"):
		var token := headers[0].trim_prefix("Authorization: Bearer ").split(":")
		return _ok(JSON.stringify({"id": token[1], "username": token[2], "global_name": null}))
	if url.ends_with("/applications/%s/role-connection" % CLIENT_ID):
		puts.append([headers[0].trim_prefix("Authorization: Bearer "), JSON.parse_string(body)])
		return _ok(body)
	return {"result": HTTPRequest.RESULT_CANT_CONNECT, "code": 0, "body": ""}


func _ok(body: String) -> Dictionary:
	return {"result": HTTPRequest.RESULT_SUCCESS, "code": 200, "body": body}


## A callback from the browser that opened the state's start (with its cookie).
func _callback(query: String) -> Dictionary:
	var cookie: String = cookies.get(str(_query_of("?" + query).get("state", "")), "")
	return await _http("GET %s?%s HTTP/1.1\r\nHost: localhost\r\nX-Real-IP: %s\r\n%s\r\n" % [HttpCallbackServer.CALLBACK_PATH,
			query, _next_ip(), "" if cookie.is_empty() else "Cookie: %s\r\n" % cookie])


## A fresh client address for the per-IP limits.
func _next_ip() -> String:
	ip_count += 1
	return "10.1.%d.%d" % [ip_count / 250, ip_count % 250]


## Sends a whole request to the test server: {status, body, head}.
func _http(request: String) -> Dictionary:
	var peer := StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1", http_port)
	await NetTestSupport.wait_until(self, func() -> bool:
		peer.poll()
		return peer.get_status() != StreamPeerTCP.STATUS_CONNECTING)
	peer.put_data(request.to_utf8_buffer())
	var data := PackedByteArray()
	await NetTestSupport.wait_until(self, func() -> bool:
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return true
		var available := peer.get_available_bytes()
		if available > 0:
			data.append_array(peer.get_partial_data(available)[1])
		return false)
	var text := data.get_string_from_utf8()
	var first := text.get_slice("\r\n", 0).split(" ")
	return {"status": int(first[1]) if first.size() > 1 else 0, "body": text.substr(text.find("\r\n\r\n") + 4),
			"head": text.substr(0, text.find("\r\n\r\n"))}


## The query of a URL (or of "?" + a form body), decoded.
func _query_of(url: String) -> Dictionary:
	var out := {}
	var at := url.find("?")
	if at < 0:
		return out
	for pair in url.substr(at + 1).split("&"):
		var eq := pair.find("=")
		if eq > 0:
			out[pair.substr(0, eq).uri_decode()] = pair.substr(eq + 1).replace("+", " ").uri_decode()
	return out
