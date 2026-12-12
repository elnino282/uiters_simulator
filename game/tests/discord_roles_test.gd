extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/discord_roles_test.gd
## PD-107: Huy hiệu Discord. Units: DiscordTokenVault (round trip, fresh IV, tampering, another key, bad keys), the role
## values and when they are due, the `discord_role_sync` table (enable, rotate, due, unlink, deletion, schema 9 → 10,
## clean-up), the configuration and the Settings row's state machine. A real server with its HTTP port and real clients,
## Discord faked behind DiscordOAuth.transport_override: turning the badges on (scope, a sealed and rotated token, the
## first push), pushes after a year and after ĐRL alone, a grant for another Discord account, a grant without the scope,
## turning it off, Discord revoking the grant, unlink, account deletion, a server without the key, and logs without a
## token or Discord ID.

const SECRET := "test-secret-value-xyz"
const CLIENT_ID := "1580716894455857164"
const REDIRECT := "http://localhost:9081/api/auth/discord/callback"
## 32 bytes, base64: a test key only.
const KEY := "MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY="
const OTHER_KEY := "ZmVkY2JhOTg3NjU0MzIxMGZlZGNiYTk4NzY1NDMyMTA="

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


func run_tests() -> void:
	_test_vault()
	_test_values()
	_test_store()
	_test_migration()
	_test_config()
	_test_state_machine()
	await _start()
	await _test_turn_on()
	await _test_sweep()
	await _test_wrong_account()
	await _test_missing_scope()
	await _test_turn_off()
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


func _test_state_machine() -> void:
	var link := DiscordLinkState.new()
	link.on_status(_status(true, "", 0, false, false))
	check(not link.view().roles_shown, "No badges row when the server does not offer them")
	link.on_status(_status(true, "", 0, true, false))
	var view := link.view()
	check(view.roles_shown and view.roles_action == DiscordLinkState.ACTION_ROLES_ON and view.roles_text == DiscordLinkState.ON,
			"Linked and offered: the row shows Bật")
	check_eq(link.press(DiscordLinkState.ACTION_ROLES_OFF), "", "Tắt does nothing while off")
	check_eq(link.press(DiscordLinkState.ACTION_ROLES_ON), DiscordLinkState.SEND_ROLES_ON, "Bật asks the server")
	check_eq(link.state, DiscordLinkState.State.REQUESTING, "and waits for the URL")
	check(link.view().roles_shown and link.view().cancel_visible and not link.view().roles_enabled, "with Hủy, and Bật disabled")
	check_eq(link.press(DiscordLinkState.ACTION_ROLES_ON), "", "A second press sends nothing")
	check(link.on_url(7) and link.state == DiscordLinkState.State.WAITING, "The URL opens the wait")
	check_eq(link.view().action, DiscordLinkState.ACTION_REOPEN, "with Mở lại trang Discord")
	check_eq(link.press(DiscordLinkState.ACTION_CANCEL), DiscordLinkState.SEND_CANCEL, "Hủy gives up")
	check_eq(link.state, DiscordLinkState.State.LINKED, "and the link stays")
	link.press(DiscordLinkState.ACTION_ROLES_ON)
	link.on_url(8)
	link.on_status(_status(true, DiscordRules.EVENT_PROCESSING, 8, true, false))
	check_eq(link.state, DiscordLinkState.State.PROCESSING, "Discord sent the player back")
	link.on_status(_status(true, DiscordRules.EVENT_VISIBILITY, 0, true, false))
	check_eq(link.state, DiscordLinkState.State.PROCESSING, "another change does not cut the wait")
	check_eq(link.on_status(_status(true, DiscordRules.EVENT_ROLES, 8, true, true)), DiscordLinkState.ROLES_ON_TOAST, "On: a toast")
	view = link.view()
	check(link.state == DiscordLinkState.State.LINKED and view.roles_action == DiscordLinkState.ACTION_ROLES_OFF
			and view.roles_status == DiscordLinkState.ROLES_ON_TEXT, "and the row shows Tắt")
	check_eq(link.press(DiscordLinkState.ACTION_ROLES_OFF), DiscordLinkState.SEND_ROLES_OFF, "Tắt asks the server")
	check(not link.view().roles_enabled, "and waits")
	check_eq(link.on_status(_status(true, DiscordRules.EVENT_ROLES, 0, true, false)), DiscordLinkState.ROLES_OFF_TOAST, "Off: a toast")
	link.on_status(_status(true, DiscordRules.EVENT_ROLES, 0, true, true))
	check(link.roles and link.on_status(_status(true, DiscordRules.EVENT_ROLES, 0, true, false)) == "", "Discord ending it: no toast")
	check_eq(link.hint, DiscordRules.refusal_text(DiscordRules.Refusal.GRANT_REVOKED), "but the row says why")
	link.press(DiscordLinkState.ACTION_ROLES_ON)
	link.on_url(9)
	var failed := _status(true, DiscordRules.EVENT_FAILED, 9, true, false)
	failed["refusal"] = DiscordRules.Refusal.WRONG_ACCOUNT
	link.on_status(failed)
	check(link.state == DiscordLinkState.State.LINKED and link.hint == DiscordRules.refusal_text(DiscordRules.Refusal.WRONG_ACCOUNT),
			"Another Discord account: still linked, and told why")
	link.press(DiscordLinkState.ACTION_ROLES_ON)
	check(link.timed_out() and link.state == DiscordLinkState.State.LINKED, "No answer: back to linked")
	link.press(DiscordLinkState.ACTION_ROLES_ON)
	link.on_url(10)
	check(link.expire(10) and link.state == DiscordLinkState.State.LINKED, "An expired wait goes back to linked")
	link.on_status(_status(true, "", 0, true, true))
	link.press(DiscordLinkState.ACTION_ROLES_OFF)
	check(link.roles_timed_out() and link.view().roles_enabled, "No answer to Tắt: the button works again")
	link.on_status(_status(false, DiscordRules.EVENT_UNLINKED, 0, false, false))
	check(not link.view().roles_shown, "Unlinked: no badges row")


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
		net.request_discord_roles(true)
	else:
		net.request_discord_link()
	if not await NetTestSupport.wait_until(self, func() -> bool: return urls.size() > before):
		return {}
	var body := "t=" + str(urls[-1][0]).get_slice("?t=", 1)
	var head := str((await _http("POST %s HTTP/1.1\r\nHost: localhost\r\nX-Real-IP: %s\r\nSec-Fetch-Site: same-origin\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: %d\r\n\r\n%s" % [
			HttpCallbackServer.START_PATH, _next_ip(), body.length(), body])).head)
	var location := ""
	var cookie := ""
	for line in head.split("\r\n"):
		if line.begins_with("Location: "):
			location = line.trim_prefix("Location: ")
		elif line.begins_with("Set-Cookie: " + ServerDiscord.COOKIE_NAME + "="):
			cookie = line.trim_prefix("Set-Cookie: ").get_slice(";", 0)
	var query := _query_of(location)
	cookies[str(query.get("state", ""))] = cookie
	return query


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


## Links `key` to Discord `id` and turns the badges on; returns the callback's status.
func _link_and_turn_on(key: String, id: String, name: String, roles_code: String = "") -> int:
	var query := await _request(key, false)
	var count: int = (clients[key].statuses as Array).size()
	await _callback("code=ok:%s:%s&state=%s" % [id, name, str(query.state).uri_encode()])
	await _wait_event(key, DiscordRules.EVENT_LINKED, count)
	query = await _request(key, true)
	var answer := await _callback("code=%s&state=%s" % [roles_code if not roles_code.is_empty() else "roles:%s:%s" % [id, name],
			str(query.state).uri_encode()])
	return int(answer.status)


func _test_turn_on() -> void:
	var query := await _request("A", false)
	var count: int = (clients.A.statuses as Array).size()
	await _callback("code=ok:111:anh&state=" + str(query.state).uri_encode())
	check(await _wait_event("A", DiscordRules.EVENT_LINKED, count), "A links first")
	var linked := _last_status("A")
	check(linked.roles_available and not linked.roles, "and is offered the badges, off")
	var before := puts.size()
	query = await _request("A", true)
	check_eq(query.get("scope"), "identify role_connections.write", "Bật asks Discord for role_connections.write")
	count = (clients.A.statuses as Array).size()
	var answer := await _callback("code=roles:111:anh&state=" + str(query.state).uri_encode())
	check_eq(answer.status, 200, "Discord's callback turns them on")
	check(await _wait_event("A", DiscordRules.EVENT_ROLES, count), "A is told")
	check(_last_status("A").roles, "they are on")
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


func _test_wrong_account() -> void:
	var status := await _link_and_turn_on("B", "222", "binh", "roles:999:khac")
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
	(clients.A.net as NetClient).request_discord_roles(false)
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
	check_eq(await _link_and_turn_on("C", "333", "chi"), 200, "C turns the badges on")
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
	check_eq(await _link_and_turn_on("D", "444", "duy"), 200, "D turns the badges on")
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
	check_eq(await _link_and_turn_on("E", "555", "em"), 200, "E turns the badges on")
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
