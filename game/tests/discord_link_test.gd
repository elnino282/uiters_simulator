extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/discord_link_test.gd
## PD-105: linking a Discord account. Units: the HTTP parser and strict query decoding, the answer headers, the callback
## page's escaping, PKCE (RFC 7636 vector), the authorize URL, Discord's answers, the configuration check, the
## `discord_links` table (UPSERT, UNIQUE, deletion, schema 8 → 9, clean-up) and the Settings row's state machine.
## A real server with its HTTP port and real clients, Discord faked behind DiscordOAuth.transport_override: a link
## end to end; replayed, forged, expired, cancelled and superseded states; unlink; an account deleted or a session
## ended while Discord answers; one Discord account for two players, also at the same moment; RPCs from a peer not
## logged in; nothing reaches another player; Discord's 429, 5xx, timeout and bad JSON; the exchange cap; the
## HTTP door's 404, 405, 431, health and connection cap; logs without secrets; and a load of links at once.
## SEC-M7: the game gets a start URL whose page names the game account; only its Tiếp tục (a same-origin POST) sets a
## cookie and redirects to Discord; a callback without that cookie or with another browser's is refused and links
## nothing; Tiếp tục works once, the page while the id is unused, and the id expires.

const SECRET := "test-secret-value-xyz"
const CLIENT_ID := "1580716894455857164"
const REDIRECT := "http://localhost:9081/api/auth/discord/callback"


## Holds a Discord answer back until the test releases it.
class Gate extends RefCounted:
	signal done(answer: Dictionary)


## A lobby that records what the server sends instead of sending it (the load test has no real peers).
class RecordingLobby extends NetLobby:
	var urls: Array = []
	var statuses: Array = []

	func send_discord_link_url(peer_id: int, url: String, op: int) -> void:
		urls.append([peer_id, url, op])

	func send_discord_status(peer_id: int, status_json: String) -> void:
		statuses.append([peer_id, status_json])


var server: NetServer
var http_port := 0
var clients: Dictionary[String, Dictionary] = {}
## Discord's fake: codes whose answer waits, how many revokes, the token requests' bodies.
var gates: Dictionary[String, Gate] = {}
var revokes := 0
var token_bodies: Array[String] = []
var short_429 := {}
var logs: Array[String] = []
var now := [0.0]
var ip_count := 0
## The cookie the test's "browser" got for each state at its start (what a real browser would send back).
var cookies: Dictionary[String, String] = {}
## What a browser adds to the confirmation page's own POST.
const SAME_ORIGIN := "Sec-Fetch-Site: same-origin\r\nOrigin: http://localhost:9081\r\n"
var last_start_id := ""


func run_tests() -> void:
	_test_parser()
	_test_ip_key()
	_test_page()
	_test_pkce_and_url()
	_test_discord_answers()
	_test_config()
	_test_store()
	_test_migration()
	_test_state_machine()
	_test_profile_row()
	await _test_ui()
	await _start()
	await _test_link()
	await _test_bad_states()
	await _test_browser_binding()
	await _test_cancel_and_supersede()
	await _test_unlink()
	await _test_deletion_and_session()
	await _test_one_discord_two_players()
	await _test_not_logged_in()
	await _test_privacy()
	await _test_visibility()
	await _test_discord_errors()
	await _test_exchange_cap()
	await _test_http_door()
	await _test_disabled()
	await _test_rate_limits()
	_test_logs()
	NetTestSupport.cleanup(server, clients.values())
	await ticks(2)
	await _test_load()
	await _test_shared_address()


# --- units ---

func _test_ip_key() -> void:
	for same: String in ["10.9.9.9", "", "unknown"]:
		check_eq(ServerDiscord.ip_key(same), same, "'%s' is counted as itself" % same)
	for mapped: String in ["::ffff:10.9.9.9", "::FFFF:a09:909", "0:0:0:0:0:ffff:10.9.9.9"]:
		check_eq(ServerDiscord.ip_key(mapped), "10.9.9.9", "%s is counted as its IPv4 address" % mapped)
	for host: String in ["2001:db8:1:2::1", "2001:db8:1:2:aaaa:bbbb:cccc:dddd", "2001:0DB8:0001:0002::", "2001:db8:1:2::1%eth0"]:
		check_eq(ServerDiscord.ip_key(host), "2001:db8:1:2::/64", "%s is counted by its /64" % host)
	check_eq(ServerDiscord.ip_key("2001:db8:1:3::1"), "2001:db8:1:3::/64", "The next /64 is another client")
	check_eq(ServerDiscord.ip_key("2001:db8::1"), "2001:db8:0:0::/64", "Left-out zeros are filled in")
	check_eq(ServerDiscord.ip_key("::1"), "0:0:0:0::/64", "also at the start")


func _test_parser() -> void:
	var ok := HttpCallbackServer.parse_request("GET /api/auth/discord/callback?code=abc&state=x%2By+z HTTP/1.1\r\nHost: a\r\nX-Real-IP: 9.9.9.9", "10.0.0.1")
	check_eq(ok.status, 200, "A good callback request parses")
	check_eq(ok.path, HttpCallbackServer.CALLBACK_PATH, "with its path")
	check_eq(ok.query, {"code": "abc", "state": "x+y z"}, "and its query decoded (%2B is +, + is a space)")
	check_eq(ok.client_ip, "9.9.9.9", "The client IP is Caddy's X-Real-IP")
	check_eq(HttpCallbackServer.parse_request("GET / HTTP/1.1", "10.0.0.1").client_ip, "10.0.0.1", "else the peer's address")
	check_eq(HttpCallbackServer.parse_request("POST /api/auth/discord/callback HTTP/1.1").status, 405, "Only GET is served")
	for bad: String in ["GET /x", "garbage", "GET /x HTTP/2", "GET x HTTP/1.1", "GET /x HTTP/1.1\r\nno colon line"]:
		check_eq(HttpCallbackServer.parse_request(bad).status, 400, "'%s' is a bad request" % bad.c_escape())
	for query: String in ["code=1&code=2", "state=%zz", "state=%4", "state=a%", "foo=1", "state", "=x", "state=%C3%28",
			"state=" + "a".repeat(513), "state=a b"]:
		check(HttpCallbackServer.parse_query(query) == null, "query '%s' is refused" % query.left(40))
	check_eq(HttpCallbackServer.parse_query(""), {}, "An empty query is empty")
	check_eq(HttpCallbackServer.parse_query("code=c&state=s&iss=https%3A%2F%2Fdiscord.com"),
			{"code": "c", "state": "s", "iss": "https://discord.com"}, "Discord's redirect with iss (RFC 9207) parses")
	check_eq(HttpCallbackServer.decode("%C3%A1"), "á", "UTF-8 percent-encoding decodes")
	var start := HttpCallbackServer.parse_request("GET /api/auth/discord/start?t=abc HTTP/1.1\r\nCookie: a=1; uiters_discord=x-y_z\r\nCookie: a=2")
	check(start.status == 200 and start.path == HttpCallbackServer.START_PATH and start.query == {"t": "abc"}, "A start request parses with its one-time id")
	check_eq(start.cookies, {"a": "1", "uiters_discord": "x-y_z"}, "and its cookies, the first value of a name winning")
	check_eq(HttpCallbackServer.parse_request("GET /api/auth/discord/start?state=s HTTP/1.1").status, 400, "A start takes no other parameter")
	check_eq(HttpCallbackServer.parse_request("GET /api/auth/discord/callback?t=s HTTP/1.1").status, 400, "and a callback no start id")
	var form_head := "POST /api/auth/discord/start HTTP/1.1\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: 5"
	var post := HttpCallbackServer.parse_request(form_head + "\r\nOrigin: http://a\r\nSec-Fetch-Site: Same-Origin")
	check(post.status == 200 and post.method == "POST" and post.content_length == 5 and post.origin == "http://a" and post.fetch_site == "same-origin",
			"Tiếp tục's POST parses with its length, Origin and Sec-Fetch-Site")
	check_eq(HttpCallbackServer.with_body(post, "t=abc".to_utf8_buffer()).query, {"t": "abc"}, "and its form body gives the id")
	check_eq(HttpCallbackServer.with_body(post, "x=abc".to_utf8_buffer()).status, 400, "a body without just the id is refused")
	for bad: String in ["POST /api/auth/discord/start?t=a HTTP/1.1\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: 5",
			"POST /api/auth/discord/start HTTP/1.1\r\nContent-Type: application/x-www-form-urlencoded",
			"POST /api/auth/discord/start HTTP/1.1\r\nContent-Type: text/plain\r\nContent-Length: 5",
			form_head + "\r\nTransfer-Encoding: chunked",
			"POST /api/auth/discord/start HTTP/1.1\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: %d" % (HttpCallbackServer.MAX_BODY + 1)]:
		check_eq(HttpCallbackServer.parse_request(bad).status, 400, "a start POST '...%s' is refused" % bad.c_escape().right(45))
	var redirect := HttpCallbackServer.response(303, "", "text/html; charset=utf-8",
			PackedStringArray(["Location: https://discord.com/x", "Set-Cookie: a=b\r\nX-Evil: 1"])).get_string_from_utf8()
	check(redirect.begins_with("HTTP/1.1 303 See Other") and redirect.contains("\r\nLocation: https://discord.com/x\r\n"), "An answer can carry a Location")
	check(not redirect.contains("X-Evil"), "but never a header with a line break")
	var bytes := HttpCallbackServer.response(200, "<p>ok</p>")
	var text := bytes.get_string_from_utf8()
	for header: String in ["Cache-Control: no-store", "Referrer-Policy: no-referrer", "Content-Security-Policy: default-src 'none'",
			"X-Content-Type-Options: nosniff", "Connection: close", "Content-Length: 9"]:
		check(text.contains(header), "Every answer has %s" % header)


func _test_page() -> void:
	var page := DiscordCallbackPage.linked("<script>alert(1)</script>", "A & \"B\"")
	check(not page.contains("<script>alert"), "A Discord name cannot inject HTML into the page")
	check(page.contains("&lt;script&gt;alert(1)&lt;/script&gt;") and page.contains("A &amp; &quot;B&quot;"), "it is escaped")
	check(not page.to_lower().contains("<script"), "The page has no script at all")
	check(not page.contains("src=") and not page.contains("url("), "The page loads nothing else: the logo is inline SVG")
	check(page.contains("<strong>@&lt;script&gt;") and page.contains("<span>A &amp; &quot;B&quot;</span>"),
			"The linked page shows the @username and the display name on the account card")
	var failed := DiscordCallbackPage.refused(DiscordRules.Refusal.DENIED)
	check(failed.contains(DiscordCallbackPage.TITLE_FAILED) and failed.contains(DiscordRules.refusal_text(DiscordRules.Refusal.DENIED))
			and not failed.contains("class=\"account\""), "A refusal names its reason and shows no account card")
	for reason: int in DiscordRules.Refusal.values():
		if reason != DiscordRules.Refusal.NONE:
			check(not DiscordRules.refusal_text(reason).is_empty(), "refusal %s has a Vietnamese text" % DiscordRules.Refusal.keys()[reason])
	check(DiscordCallbackPage.for_status(404).contains("Không tìm thấy"), "404 has its own page")
	var named := DiscordCallbackPage.linked("anh", "", "<b>Hà</b> & \"Lan\"")
	check(named.contains(DiscordCallbackPage.LINKED_TO + " <strong class=\"game\">&lt;b&gt;Hà&lt;/b&gt; &amp; &quot;Lan&quot;</strong>"),
			"The linked page names the game account, escaped")
	check(not named.contains("<b>Hà"), "so an in-game name cannot inject HTML either")
	check(DiscordCallbackPage.linked("anh", "").contains(DiscordCallbackPage.LINKED_TEXT), "Without a name the page keeps its general sentence")
	var confirm := DiscordCallbackPage.confirm("<i>Hà</i> & \"x\"", "id\"><b>", HttpCallbackServer.START_PATH)
	check(confirm.contains("<strong class=\"game\">&lt;i&gt;Hà&lt;/i&gt; &amp; &quot;x&quot;</strong>")
			and confirm.contains("value=\"id&quot;&gt;&lt;b&gt;\"") and not confirm.contains("<i>Hà") and not confirm.contains("<b>"),
			"The start page escapes the in-game name and the id")


func _test_pkce_and_url() -> void:
	check_eq(DiscordOAuth.challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"), "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
			"The S256 challenge matches RFC 7636 appendix B")
	var verifier := DiscordOAuth.new_verifier()
	check(verifier.length() == 43 and not verifier.contains("=") and not verifier.contains("+") and not verifier.contains("/"),
			"A verifier is 43 base64url characters")
	check(DiscordOAuth.new_verifier() != verifier, "and random")
	var oauth := DiscordOAuth.new()
	oauth.client_id = CLIENT_ID
	oauth.client_secret = SECRET
	oauth.redirect_uri = REDIRECT
	var url := oauth.authorize_url("st&ate", "chal")
	var query: Dictionary = _query_of(url)
	check(url.begins_with("https://discord.com/oauth2/authorize?"), "The authorize URL is Discord's")
	check_eq(query.get("scope"), "identify", "It asks for identify only")
	check_eq(query.get("state"), "st&ate", "with the state, encoded")
	check_eq(query.get("code_challenge_method"), "S256", "and S256 PKCE")
	check_eq(query.get("redirect_uri"), REDIRECT, "and the redirect")
	check_eq(query.get("prompt"), "consent", "and always shows which account approves")
	check(not url.contains(SECRET), "The secret is never in the URL")
	oauth.free()


func _test_discord_answers() -> void:
	var success := HTTPRequest.RESULT_SUCCESS
	check_eq(DiscordOAuth.refusal_of({"result": success, "code": 200}, true), DiscordRules.Refusal.NONE, "200 is fine")
	check_eq(DiscordOAuth.refusal_of({"result": success, "code": 429}, false), DiscordRules.Refusal.DISCORD_BUSY, "429 is Discord busy")
	check_eq(DiscordOAuth.refusal_of({"result": success, "code": 503}, false), DiscordRules.Refusal.DISCORD_UNAVAILABLE, "5xx is Discord unavailable")
	check_eq(DiscordOAuth.refusal_of({"result": HTTPRequest.RESULT_TIMEOUT, "code": 0}, false), DiscordRules.Refusal.DISCORD_UNAVAILABLE, "a timeout too")
	check_eq(DiscordOAuth.refusal_of({"result": HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED, "code": 200}, false), DiscordRules.Refusal.DISCORD_ERROR, "an oversized answer is an error")
	check_eq(DiscordOAuth.refusal_of({"result": success, "code": 400}, true), DiscordRules.Refusal.STATE_INVALID, "a refused code reads as an expired link")
	check_eq(DiscordOAuth.retry_after({"code": 429, "body": "{\"retry_after\": 1.5}"}), 1.5, "retry_after is read")
	check_eq(DiscordOAuth.retry_after({"code": 429, "body": "nope"}), -1.0, "and missing without JSON")
	check_eq(DiscordOAuth.profile_of("{\"id\":\"42\",\"username\":\"an\",\"global_name\":null}"),
			{"refusal": DiscordRules.Refusal.NONE, "id": "42", "username": "an", "display_name": ""}, "A profile reads; no global_name is fine")
	for bad: String in ["[]", "{}", "{\"id\":42,\"username\":\"a\"}", "{\"id\":\"-1\",\"username\":\"a\"}", "{\"id\":\"12a\",\"username\":\"a\"}",
			"{\"id\":\"1\",\"username\":\"  \"}", "not json"]:
		check_eq(DiscordOAuth.profile_of(bad).refusal, DiscordRules.Refusal.DISCORD_ERROR, "a bad profile is refused: %s" % bad)


func _test_config() -> void:
	var good := {"DISCORD_LINK_ENABLED": "1", "DISCORD_CLIENT_ID": CLIENT_ID, "DISCORD_CLIENT_SECRET": SECRET,
			"DISCORD_REDIRECT_URI": "https://uiters.example/api/auth/discord/callback"}
	check(NetConfig.discord_config(good, true).enabled, "A complete https configuration is on in a release build")
	var cases := [["DISCORD_LINK_ENABLED", "0"], ["DISCORD_LINK_ENABLED", ""], ["DISCORD_CLIENT_ID", "abc"], ["DISCORD_CLIENT_SECRET", ""],
			["DISCORD_REDIRECT_URI", "http://uiters.example/cb"], ["DISCORD_REDIRECT_URI", "https://u.example/cb?x=1"]]
	for case: Array in cases:
		var env := good.duplicate()
		env[case[0]] = case[1]
		var config := NetConfig.discord_config(env, true)
		check(not config.enabled and not str(config.reason).is_empty(), "%s='%s' turns linking off with a reason" % case)
		check(not str(config.reason).contains(SECRET) and not str(config.reason).contains(CLIENT_ID), "the reason names no value")
	var local := good.duplicate()
	local.DISCORD_REDIRECT_URI = REDIRECT
	check(NetConfig.discord_config(local, false).enabled, "http://localhost is accepted in a debug build")
	check(not NetConfig.discord_config(local, true).enabled, "but never in a release build")
	check_eq(NetConfig.http_port(PackedStringArray(["--http-port", "9081"])), 9081, "--http-port is read")
	check_eq(NetConfig.http_port(PackedStringArray(["--http-port=70000"])), 0, "and a port out of range keeps it closed")
	check_eq(NetConfig.discord_invite_url(), "https://discord.gg/MAzgd4v8MP", "The community invite is a project setting")


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "a store in memory opens")
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	check_eq(store.discord_link(a, "111", "an", "An", 10), AccountStore.LinkResult.LINKED, "A Discord account links")
	check_eq(store.discord_of(a).discord_visible, 0, "hidden by default")
	check_eq(store.discord_link(b, "111", "an", "An", 11), AccountStore.LinkResult.TAKEN, "Another player cannot take it")
	check_eq(store.discord_owner("111"), a, "and the first link stays")
	store._exec("UPDATE discord_links SET discord_visible = 1 WHERE player_id = ?", [a])
	check_eq(store.discord_link(a, "111", "an2", "An 2", 12), AccountStore.LinkResult.LINKED, "Linking the same account again refreshes it")
	check_eq([store.discord_of(a).discord_username, store.discord_of(a).discord_visible], ["an2", 1], "names change, the choice to show stays")
	check_eq(store.discord_link(a, "222", "other", "", 13), AccountStore.LinkResult.LINKED, "A different Discord account replaces the link")
	check_eq([store.discord_of(a).discord_user_id, store.discord_of(a).discord_visible], ["222", 0], "and starts hidden again")
	check_eq(store._select("SELECT COUNT(*) AS n FROM discord_links")[0].n, 1, "one row per player")
	# The constraint holds without the check in discord_link: a raw insert of a taken ID fails.
	check(not store._exec("INSERT INTO discord_links (player_id, discord_user_id, discord_username, discord_linked_at) VALUES (?, '222', 'x', 1)", [b]),
			"The table refuses a Discord ID that is taken (UNIQUE)")
	check_eq(store.discord_owner("222"), a, "and the owner keeps it")
	check(store.discord_unlink(a) and store.discord_of(a).is_empty(), "Unlinking removes the row")
	store.discord_link(b, "333", "binh", "", 20)
	check(store.delete_account(b, 100), "An account is deleted")
	check(store.discord_of(b).is_empty() and store.discord_owner("333") == 0, "and its Discord link with it")
	store.close()


func _test_migration() -> void:
	var path := "user://discord_link_test.db"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var store := AccountStore.new()
	check(store.open(path), "a file database opens")
	var a := int(store.find_or_create("t:old", "Cu").id)
	var gone := int(store.find_or_create("t:gone", "Mat").id)
	store._exec("DROP TABLE discord_links")
	store._exec("UPDATE meta SET value = '8' WHERE key = 'schema_version'")
	store.close()
	check(store.open(path), "A schema-8 file opens with this build")
	check_eq(store.schema_version(), AccountStore.SCHEMA_VERSION, "and is the current schema")
	check_eq(store.player(a).name, "Cu", "existing players are kept")
	check_eq(store.discord_link(a, "444", "cu", "", 1), AccountStore.LinkResult.LINKED, "the new table works")
	# An older server (a rollback) deleted an account without touching discord_links.
	store.discord_link(gone, "555", "mat", "", 1)
	store._exec("UPDATE players SET google_sub = ? WHERE id = ?", [AccountStore.DELETED + str(gone), gone])
	store.close()
	check(store.open(path), "it opens again")
	check(store.discord_of(gone).is_empty() and not store.discord_of(a).is_empty(), "A deleted account's leftover link is removed at open, the others stay")
	store.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_state_machine() -> void:
	var link := DiscordLinkState.new()
	check_eq(link.state, DiscordLinkState.State.OFFLINE, "The row starts offline")
	check_eq(link.press(DiscordLinkState.ACTION_CONNECT), "", "and sends nothing offline")
	check(not link.view().action_enabled, "with the button off")
	link.on_status({"enabled": false})
	check_eq(link.state, DiscordLinkState.State.DISABLED, "A server with linking off disables the row")
	link.on_status(_status(false))
	check_eq(link.state, DiscordLinkState.State.UNLINKED, "A login status without a link: Chưa kết nối")
	check_eq(link.press(DiscordLinkState.ACTION_CONNECT), DiscordLinkState.SEND_LINK, "Kết nối asks the server")
	check_eq(link.press(DiscordLinkState.ACTION_CONNECT), "", "and a second press sends nothing")
	check(not link.view().action_enabled and link.view().cancel_visible, "the button waits, Hủy shows")
	check(link.on_url(7) and link.state == DiscordLinkState.State.WAITING, "The URL arrives: waiting for Discord")
	check(link.view().action == DiscordLinkState.ACTION_REOPEN and link.view().action_enabled, "with Mở lại trang Discord")
	check(not link.on_url(8), "a second URL is ignored")
	check_eq(link.on_status(_status(false, "failed", 99, "", true)), "", "An older link's failure makes no notice")
	check_eq(link.state, DiscordLinkState.State.WAITING, "and the newer link keeps waiting")
	link.on_status(_status(false, "processing", 7))
	check_eq(link.state, DiscordLinkState.State.PROCESSING, "Discord sent the player back: processing")
	check_eq(link.on_status(_status(true, "linked", 7, "an")), DiscordLinkState.LINKED_TOAST % "an", "The own link ends with one notice")
	check_eq(link.state, DiscordLinkState.State.LINKED, "and the row is linked")
	check_eq(link.view().status, "@an (An)", "showing the Discord account")
	link.display_name = "an"
	check_eq(link.view().status, "@an", "without a display name that repeats the username")
	link.display_name = "An"
	check_eq(link.on_status(_status(true, "", 0, "an")), "", "A later login says nothing")
	check_eq(link.press(DiscordLinkState.ACTION_UNLINK), DiscordLinkState.SEND_UNLINK, "Ngắt kết nối asks the server")
	check_eq(link.on_status(_status(false, "unlinked")), DiscordLinkState.UNLINKED_TOAST, "and the answer is announced")
	check_eq(link.state, DiscordLinkState.State.UNLINKED, "back to Chưa kết nối")
	link.press(DiscordLinkState.ACTION_CONNECT)
	link.on_status({"enabled": true, "linked": false, "event": "failed", "op": 0, "refusal": DiscordRules.Refusal.RATE_LIMITED})
	check_eq(link.state, DiscordLinkState.State.FAILED, "A refused request fails")
	check_eq(link.hint, DiscordRules.refusal_text(DiscordRules.Refusal.RATE_LIMITED), "with the reason")
	check_eq(link.view().action_text, DiscordLinkState.RETRY, "and Thử lại")
	link.press(DiscordLinkState.ACTION_CONNECT)
	link.on_url(9)
	check(link.expire(9) and link.state == DiscordLinkState.State.EXPIRED, "Ten minutes without an answer: expired")
	link.press(DiscordLinkState.ACTION_CONNECT)
	link.on_url(10)
	check_eq(link.press(DiscordLinkState.ACTION_CANCEL), DiscordLinkState.SEND_CANCEL, "Hủy asks the server")
	check_eq(link.state, DiscordLinkState.State.UNLINKED, "and the row is back at once")
	link.press(DiscordLinkState.ACTION_CONNECT)
	link.on_url(11)
	link.on_status(_status(false, "", 0, "", false))
	check_eq(link.state, DiscordLinkState.State.EXPIRED, "After a reconnect the server no longer has the link (a restart): expired")
	link.press(DiscordLinkState.ACTION_CONNECT)
	link.on_url(12)
	link.on_status(_status(false, "", 0, "", true))
	check_eq(link.state, DiscordLinkState.State.WAITING, "A reconnect while the server still waits keeps waiting")
	link.set_offline()
	check_eq(link.state, DiscordLinkState.State.OFFLINE, "A lost connection: offline")
	link.press(DiscordLinkState.ACTION_CONNECT)
	link.on_status(_status(false))
	check(link.press(DiscordLinkState.ACTION_CONNECT) == DiscordLinkState.SEND_LINK and link.timed_out(), "No answer in time")
	check_eq(link.state, DiscordLinkState.State.FAILED, "fails with a hint")


func _status(linked: bool, event: String = "", op: int = 0, username: String = "", pending: bool = false) -> Dictionary:
	return {"enabled": true, "linked": linked, "username": username, "display_name": "An" if linked else "",
			"visible": false, "pending": pending, "event": event, "op": op, "refusal": 0}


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
			"DISCORD_CLIENT_SECRET": SECRET, "DISCORD_REDIRECT_URI": REDIRECT}, false)
	root.add_child(server)
	server.start()
	check(server.discord.enabled, "The server starts with linking on")
	check(server.http != null and server.http.is_listening(), "and its HTTP port open")
	server.discord.oauth.transport_override = _transport
	server.discord.log_line = func(line: String) -> void: logs.append(line)
	server.discord.clock = func() -> float: return now[0]
	# Sessions are checked against the wall clock in the database: keep the test clock near it.
	now[0] = Time.get_unix_time_from_system()
	# The per-account, per-IP and global limits are checked on their own in _test_rate_limits.
	server.discord._request_limit = RateLimit.new(100.0, 100.0)
	server.discord._ip_limit = RateLimit.new(100.0, 100.0)
	server.discord._global_limit = RateLimit.new(100.0, 100.0)
	server.discord._start_ip_limit = RateLimit.new(100.0, 100.0)
	server.discord._start_global_limit = RateLimit.new(100.0, 100.0)
	for key: String in ["A", "B", "C", "D", "E", "F", "H"]:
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
	var net := clients[key].net as NetClient
	return server.login.account_of(net.api.get_unique_id())


## Asks for a link as `key`, opens its start URL like the player's browser and returns the authorize URL's query
## ({} when none came) with `op` and the browser's `cookie` (also kept for the callback).
func _request(key: String) -> Dictionary:
	var start := await _request_start(key)
	if start.is_empty():
		return {}
	var opened := await _open_start(str(start.url))
	var query := _query_of(str(opened.location))
	query["op"] = int(start.op)
	query["cookie"] = str(opened.cookie)
	if not str(query.get("state", "")).is_empty():
		cookies[str(query.state)] = str(opened.cookie)
	return query


## Asks for a link as `key` and returns the URL the game would open: {url, op} ({} when none came).
func _request_start(key: String) -> Dictionary:
	var urls: Array = clients[key].urls
	var before := urls.size()
	(clients[key].net as NetClient).request_discord_link()
	if not await NetTestSupport.wait_until(self, func() -> bool: return urls.size() > before):
		return {}
	last_start_id = str(urls[-1][0]).get_slice("?t=", 1)
	return {"url": str(urls[-1][0]), "op": int(urls[-1][1])}


## Opens a start URL (or its path) like a browser, then presses Tiếp tục when the page came: the last answer, with
## location, set_cookie (the header's value) and cookie (the value it sets).
func _open_start(url: String) -> Dictionary:
	var page := await _get_start(url)
	if page.status != 200:
		return page
	return await _post_start(url.get_slice("?t=", 1), SAME_ORIGIN)


## GETs a start URL (or its path): the confirmation page, or a refusal.
func _get_start(url: String) -> Dictionary:
	ip_count += 1
	var path := url.substr(maxi(url.find(HttpCallbackServer.START_PATH), 0))
	return _decorate(await _raw("GET %s HTTP/1.1\r\nHost: localhost\r\nX-Real-IP: 10.2.%d.%d\r\n\r\n" % [
			path, ip_count / 250, ip_count % 250]))


## Tiếp tục: POSTs `start_id` as the page's form does, with `headers` (lines ending in CRLF); `split` sends the body
## a few frames after the head.
func _post_start(start_id: String, headers: String, split: bool = false) -> Dictionary:
	ip_count += 1
	var body := "t=" + start_id.uri_encode()
	var head := "POST %s HTTP/1.1\r\nHost: localhost\r\nX-Real-IP: 10.3.%d.%d\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: %d\r\n%s\r\n" % [
			HttpCallbackServer.START_PATH, ip_count / 250, ip_count % 250, body.length(), headers]
	if not split:
		return _decorate(await _raw(head + body))
	var peer := await _send(head)
	await ticks(5)
	peer.put_data(body.to_utf8_buffer())
	return _decorate(await _read(peer))


## Adds the Location, the Set-Cookie value and the cookie it sets to an answer.
func _decorate(answer: Dictionary) -> Dictionary:
	answer["location"] = _header(str(answer.headers), "Location")
	answer["set_cookie"] = _header(str(answer.headers), "Set-Cookie")
	var pair := str(answer.set_cookie).get_slice(";", 0)
	answer["cookie"] = pair.trim_prefix(ServerDiscord.COOKIE_NAME + "=") if pair.begins_with(ServerDiscord.COOKIE_NAME + "=") else ""
	return answer


## The value of a header in an answer's head ("" when absent).
func _header(head: String, name: String) -> String:
	for line in head.split("\r\n"):
		if line.to_lower().begins_with(name.to_lower() + ":"):
			return line.substr(name.length() + 1).strip_edges()
	return ""


func _last_status(key: String) -> Dictionary:
	var statuses: Array = clients[key].statuses
	return statuses[-1][0] if not statuses.is_empty() else {}


func _wait_event(key: String, event: String, count_before: int) -> bool:
	var statuses: Array = clients[key].statuses
	return await NetTestSupport.wait_until(self, func() -> bool:
		for i in range(count_before, statuses.size()):
			if str(statuses[i][0].get("event", "")) == event:
				return true
		return false)


func _test_link() -> void:
	var statuses_a: Array = clients.A.statuses
	check(not statuses_a.is_empty() and statuses_a[-1][0].event == "" and not statuses_a[-1][0].linked, "Login brings the status, unlinked, without an event")
	var query := await _request("A")
	check(not query.is_empty(), "A gets an authorize URL")
	check_eq(query.get("scope"), "identify", "for identify only")
	check(str(query.get("state", "")).length() >= 43, "with a long random state")
	var count := statuses_a.size()
	var answer := await _callback("code=ok:111:anh&state=" + str(query.state).uri_encode())
	check_eq(answer.status, 200, "Discord's callback links the account")
	check(answer.body.contains("@anh") and answer.body.contains(DiscordCallbackPage.TITLE_OK), "and the page names the Discord account")
	check(await _wait_event("A", "linked", count), "A is told it is linked")
	var linked := _last_status("A")
	check(linked.linked and linked.username == "anh" and int(linked.op) == int(query.op), "with the name and its own op")
	check_eq(server.accounts.discord_owner("111"), _account("A"), "The link is saved for A")
	check_eq(server.accounts.discord_of(_account("A")).discord_visible, 0, "hidden from others")
	var body: String = token_bodies[-1]
	var form := _query_of("?" + body)
	check_eq(DiscordOAuth.challenge(str(form.get("code_verifier", ""))), query.code_challenge, "The token request proves the PKCE verifier")
	check(form.get("client_secret") == SECRET and form.get("redirect_uri") == REDIRECT, "with the secret and the redirect, on the server only")
	check(await NetTestSupport.wait_until(self, func() -> bool: return revokes >= 1), "The token is revoked at once")
	check_eq(server.discord.open_transactions(), 0, "No transaction is left open")


func _test_bad_states() -> void:
	var query := await _request("B")
	var state := str(query.state).uri_encode()
	check_eq((await _callback("code=ok:201:b&state=" + state + "x")).status, 400, "A forged state is refused")
	check_eq((await _callback("code=ok:201:b&state=" + state)).status, 200, "The real one links")
	var replay := await _callback("code=ok:201:b&state=" + state)
	check(replay.status == 400 and replay.body.contains("hết hạn hoặc đã được dùng"), "The same state again is refused (no replay)")
	server.accounts.discord_unlink(_account("B"))
	query = await _request("B")
	now[0] += DiscordRules.TRANSACTION_SECONDS + 1
	check_eq((await _callback("code=ok:201:b&state=" + str(query.state).uri_encode())).status, 400, "An expired state is refused")
	check_eq(server.discord.open_transactions(), 0, "and no transaction stays open")
	check(server.accounts.discord_of(_account("B")).is_empty(), "nothing is linked")
	now[0] = Time.get_unix_time_from_system()
	query = await _request("B")
	var count: int = clients.B.statuses.size()
	var denied := await _callback("error=access_denied&state=" + str(query.state).uri_encode())
	check(denied.status == 400 and denied.body.contains("chưa đồng ý"), "Pressing Cancel on Discord says so")
	check(await _wait_event("B", "failed", count) and int(_last_status("B").refusal) == DiscordRules.Refusal.DENIED, "and B hears why")
	query = await _request("B")
	check_eq((await _callback("code=x&error=y&state=" + str(query.state).uri_encode())).status, 400, "A code and an error at once is a bad request")
	check_eq((await _callback("code=ok:1:x")).status, 400, "A callback without a state is refused")


func _test_browser_binding() -> void:
	var account := _account("B")
	var start := await _request_start("B")
	check(str(start.get("url", "")).begins_with(ServerDiscord.origin_of(REDIRECT) + HttpCallbackServer.START_PATH + "?t="),
			"The game gets a start URL on the callback's own origin, not Discord's authorize URL")
	check(str(start.get("url", "")).get_slice("?t=", 1).length() >= 43, "with a long random one-time id")
	var start_id := str(start.url).get_slice("?t=", 1)
	var page := await _get_start(str(start.url))
	check_eq(page.status, 200, "Opening it shows a page")
	check(page.body.contains(DiscordCallbackPage.LINKED_TO + " <strong class=\"game\">Nguoi B</strong>")
			and page.body.contains(DiscordCallbackPage.NOT_YOURS), "that names the game account and says to close it if it is not yours")
	check(page.body.contains("<form method=\"post\" action=\"%s\">" % HttpCallbackServer.START_PATH)
			and page.body.contains("name=\"t\" value=\"%s\"" % start_id) and page.body.contains(">Tiếp tục</button>"),
			"with a Tiếp tục button that posts the id back")
	check(str(page.set_cookie).is_empty() and str(page.location).is_empty(), "No cookie and no redirect before Tiếp tục")
	check(str(page.headers).contains("Content-Security-Policy: default-src 'none'") and str(page.headers).contains("Referrer-Policy: no-referrer")
			and page.body.contains("<meta name=\"referrer\" content=\"origin\">") and not page.body.to_lower().contains("<script"),
			"with the callback page's headers, no script, and Origin kept on its POST")
	var reopened := await _get_start(str(start.url))
	check(reopened.status == 200 and reopened.body == page.body, "Opening it again (Mở lại trang Discord, a link preview) still works")
	for headers: String in ["", "Sec-Fetch-Site: cross-site\r\n", "Origin: https://evil.example\r\n", "Origin: null\r\n",
			"Sec-Fetch-Site: same-site\r\nOrigin: http://localhost:9081\r\n"]:
		var foreign := await _post_start(start_id, headers)
		check(foreign.status == 403 and str(foreign.set_cookie).is_empty() and str(foreign.location).is_empty(),
				"Tiếp tục posted from another site (%s) is refused" % headers.strip_edges().c_escape())
	check_eq((await _get_start(str(start.url))).status, 200, "and does not use the id up")
	# A browser without Sec-Fetch-Site: Origin alone; the body arrives after the head.
	var opened := await _post_start(start_id, "Origin: http://localhost:9081\r\n", true)
	check_eq(opened.status, 303, "Tiếp tục redirects")
	check(str(opened.location).begins_with(DiscordOAuth.AUTHORIZE_URL + "?"), "to Discord's authorize URL")
	var query := _query_of(str(opened.location))
	check(str(query.get("state", "")).length() >= 43 and query.get("code_challenge_method") == "S256" and query.get("scope") == "identify",
			"with the state and PKCE as before")
	var set_cookie := str(opened.set_cookie)
	check(set_cookie.begins_with(ServerDiscord.COOKIE_NAME + "=") and str(opened.cookie).length() >= 43, "and sets a random cookie")
	for attribute: String in ["Path=/api/auth/discord", "HttpOnly", "SameSite=Lax", "Max-Age=%d" % DiscordRules.TRANSACTION_SECONDS]:
		check(set_cookie.contains(attribute), "with " + attribute)
	check(not set_cookie.contains("Secure"), "not Secure for an http://localhost callback (a debug server)")
	server.discord.oauth.redirect_uri = "https://uiters.example/api/auth/discord/callback"
	check(server.discord.cookie_header("v", 5).ends_with("; Secure"), "but Secure when the callback is https")
	check_eq(server.discord.start_url("id"), "https://uiters.example/api/auth/discord/start?t=id", "and the start URL follows the callback's host")
	server.discord.oauth.redirect_uri = REDIRECT
	# Tiếp tục works once, and an unknown id says nothing more than a used one.
	var again := await _post_start(start_id, SAME_ORIGIN)
	check(again.status == 400 and str(again.location).is_empty() and str(again.set_cookie).is_empty(), "Tiếp tục again is refused")
	var gone := await _get_start(str(start.url))
	check(gone.status == 400 and gone.body == again.body, "and the page is gone after it")
	var unknown := await _get_start(HttpCallbackServer.START_PATH + "?t=" + "x".repeat(43))
	check(unknown.status == 400 and unknown.body == again.body, "An unknown id gets the same page")
	# Discord's authorize URL taken from that browser and opened in another one (no cookie): nothing is linked.
	var statuses: Array = clients.B.statuses
	var count := statuses.size()
	var bare := await _callback("code=ok:211:b&state=" + str(query.state).uri_encode(), "")
	check(bare.status == 400 and bare.body.contains(DiscordRules.refusal_text(DiscordRules.Refusal.WRONG_BROWSER).left(30)),
			"A callback without the start's cookie is refused")
	check(server.accounts.discord_of(account).is_empty() and server.accounts.discord_owner("211") == 0, "and links nothing")
	check(await _wait_event("B", "failed", count) and int(_last_status("B").refusal) == DiscordRules.Refusal.WRONG_BROWSER, "B hears why")
	check(_header(str(bare.headers), "Set-Cookie").is_empty(), "and that browser's cookies are left alone")
	check_eq((await _callback("code=ok:211:b&state=" + str(query.state).uri_encode())).status, 400, "The state is used up: the cookie cannot bring it back")
	# Another browser's cookie (another player's start) or a forged one: refused too.
	var mine := await _request("B")
	var theirs := await _request("E")
	var swapped := await _callback("code=ok:212:b&state=" + str(mine.state).uri_encode(), "%s=%s" % [ServerDiscord.COOKIE_NAME, theirs.cookie])
	check(swapped.status == 400 and server.accounts.discord_owner("212") == 0, "A callback with another browser's cookie is refused and links nothing")
	(clients.E.net as NetClient).request_discord_cancel()
	mine = await _request("B")
	var forged := await _callback("code=ok:212:b&state=" + str(mine.state).uri_encode(), "%s=%sx" % [ServerDiscord.COOKIE_NAME, mine.cookie])
	check(forged.status == 400 and server.accounts.discord_of(account).is_empty(), "and so is a changed cookie")
	# The honest flow: the browser that opened the start links, the page names the game account and the cookie goes.
	var honest := await _request("B")
	count = statuses.size()
	var linked := await _callback("code=ok:213:b&state=" + str(honest.state).uri_encode())
	check_eq(linked.status, 200, "The browser that opened the start links")
	check(await _wait_event("B", "linked", count) and server.accounts.discord_owner("213") == account, "B is linked")
	check(linked.body.contains(DiscordCallbackPage.LINKED_TO + " <strong class=\"game\">Nguoi B</strong>"), "The page names the game account linked")
	check(_header(str(linked.headers), "Set-Cookie").begins_with(ServerDiscord.COOKIE_NAME + "=; Path=/api/auth/discord; Max-Age=0"),
			"and clears the cookie")
	server.accounts.discord_unlink(account)
	# A start URL opened too late is refused, and the game is told so it offers Kết nối again.
	var late := await _request_start("B")
	count = statuses.size()
	now[0] += ServerDiscord.START_SECONDS + 1
	var expired := await _open_start(str(late.url))
	check(expired.status == 400 and str(expired.location).is_empty(), "A start URL opened after %d s is refused" % ServerDiscord.START_SECONDS)
	check(await _wait_event("B", "failed", count) and int(_last_status("B").refusal) == DiscordRules.Refusal.STATE_INVALID,
			"and B hears the link expired")
	check(not server.discord._state_of.has(account) and server.discord._by_start.is_empty(), "No transaction or start id is left")
	now[0] = Time.get_unix_time_from_system()


func _test_cancel_and_supersede() -> void:
	var query := await _request("C")
	(clients.C.net as NetClient).request_discord_cancel()
	await ticks(10)
	check_eq((await _callback("code=ok:301:c&state=" + str(query.state).uri_encode())).status, 400, "A cancelled link's callback is refused")
	check(server.accounts.discord_of(_account("C")).is_empty(), "and links nothing")
	# Cancelled while Discord answers.
	query = await _request("C")
	var pending := await _send_callback("code=slow:302:c&state=" + str(query.state).uri_encode())
	check(await NetTestSupport.wait_until(self, func() -> bool: return gates.has("slow:302:c")), "The exchange with Discord starts")
	(clients.C.net as NetClient).request_discord_cancel()
	await ticks(10)
	gates["slow:302:c"].done.emit(_token_ok("302", "c"))
	var answer := await _read(pending)
	check(answer.status == 409 and answer.body.contains("đã hủy"), "A link cancelled while Discord answered does not write")
	check(server.accounts.discord_of(_account("C")).is_empty(), "C stays unlinked")
	# A newer request makes the older callback stale.
	var old := await _request("C")
	var fresh := await _request("C")
	check_eq((await _callback("code=ok:303:c&state=" + str(old.state).uri_encode())).status, 400, "An older request's callback is refused")
	pending = await _send_callback("code=slow:304:c&state=" + str(fresh.state).uri_encode())
	await NetTestSupport.wait_until(self, func() -> bool: return gates.has("slow:304:c"))
	var newest := await _request("C")
	gates["slow:304:c"].done.emit(_token_ok("304", "c"))
	check_eq((await _read(pending)).status, 409, "A request made while Discord answered supersedes the older link")
	check(server.accounts.discord_of(_account("C")).is_empty(), "nothing was written")
	check_eq((await _callback("code=ok:305:c&state=" + str(newest.state).uri_encode())).status, 200, "The newest request links")
	check_eq(server.accounts.discord_of(_account("C")).discord_user_id, "305", "with its own Discord account")


func _test_unlink() -> void:
	var count: int = clients.C.statuses.size()
	(clients.C.net as NetClient).request_discord_unlink()
	check(await _wait_event("C", "unlinked", count), "C unlinks")
	check(server.accounts.discord_of(_account("C")).is_empty() and server.accounts.discord_owner("305") == 0, "and the row is gone")
	count = clients.C.statuses.size()
	(clients.C.net as NetClient).request_discord_unlink()
	check(await _wait_event("C", "unlinked", count), "Unlinking twice is harmless")


func _test_deletion_and_session() -> void:
	var query := await _request("D")
	var pending := await _send_callback("code=slow:401:d&state=" + str(query.state).uri_encode())
	await NetTestSupport.wait_until(self, func() -> bool: return gates.has("slow:401:d"))
	var account := _account("D")
	(clients.D.net as NetClient).delete_account()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.accounts.is_deleted(account)), "D deletes its account while Discord answers")
	gates["slow:401:d"].done.emit(_token_ok("401", "d"))
	check(int((await _read(pending)).status) >= 400, "The late callback is refused")
	check(server.accounts.discord_of(account).is_empty() and server.accounts.discord_owner("401") == 0, "and cannot bring a link back")
	# A session that ended (logged out elsewhere) before the callback.
	query = await _request("H")
	server.accounts.delete_session(server.login.session_of((clients.H.net as NetClient).api.get_unique_id()))
	check_eq((await _callback("code=ok:402:h&state=" + str(query.state).uri_encode())).status, 400, "A link whose login session ended is refused")
	check(server.accounts.discord_of(_account("H")).is_empty(), "and links nothing")


func _test_one_discord_two_players() -> void:
	var count: int = clients.E.statuses.size()
	var query := await _request("E")
	var taken := await _callback("code=ok:111:anh&state=" + str(query.state).uri_encode())
	check(taken.status == 409 and taken.body.contains("đã liên kết với một tài khoản UITERS khác"), "A Discord account linked to A cannot link to E")
	check(await _wait_event("E", "failed", count) and int(_last_status("E").refusal) == DiscordRules.Refusal.ALREADY_LINKED, "E hears why")
	check_eq(server.accounts.discord_owner("111"), _account("A"), "A keeps it")
	# Two players finish with the same new Discord account at the same moment.
	var qe := await _request("E")
	var qf := await _request("F")
	var pe := await _send_callback("code=slow:555:e&state=" + str(qe.state).uri_encode())
	var pf := await _send_callback("code=slow:555:f&state=" + str(qf.state).uri_encode())
	await NetTestSupport.wait_until(self, func() -> bool: return gates.has("slow:555:e") and gates.has("slow:555:f"))
	gates["slow:555:e"].done.emit(_token_ok("555", "same"))
	gates["slow:555:f"].done.emit(_token_ok("555", "same"))
	var codes := [int((await _read(pe)).status), int((await _read(pf)).status)]
	codes.sort()
	check_eq(codes, [200, 409], "Exactly one of the two links wins")
	check(server.accounts.discord_owner("555") in [_account("E"), _account("F")], "and the Discord account has one owner")


func _test_not_logged_in() -> void:
	var client: Dictionary = NetTestSupport.make_client(self, "G%d" % Time.get_ticks_usec())
	clients["G"] = client
	var net := client.net as NetClient
	var urls := record(net.discord_link_url)
	var statuses := record(net.discord_status)
	net.connect_to(NetTestSupport.url(server))
	await NetTestSupport.wait_until(self, func() -> bool: return net.is_online())
	var open := server.discord.open_transactions()
	net.lobby.request_discord_link()
	net.lobby.request_discord_cancel()
	net.lobby.request_discord_unlink()
	await ticks(20)
	check(urls.is_empty() and statuses.is_empty(), "A peer that has not logged in gets nothing")
	check_eq(server.discord.open_transactions(), open, "and opens no transaction")
	check_eq(server.discord.request_link(net.api.get_unique_id()), DiscordRules.Refusal.NOT_LOGGED_IN, "The server refuses it as not logged in")


func _test_privacy() -> void:
	var b_count: int = clients.B.statuses.size()
	var query := await _request("F")
	await _callback("code=ok:601:f&state=" + str(query.state).uri_encode())
	await ticks(10)
	check_eq(clients.B.statuses.size(), b_count, "Another player hears nothing about F's Discord")
	# The mini card of another member carries no Discord field.
	for key: String in ["A", "B"]:
		var net := clients[key].net as NetClient
		net.join("Nguoi " + key, RoomRules.PUBLIC_CODE)
		await NetTestSupport.wait_until(self, func() -> bool: return net.room != null)
	var net_b := clients.B.net as NetClient
	var profiles := record(net_b.profile_received)
	net_b.request_profile((clients.A.net as NetClient).api.get_unique_id())
	check(await NetTestSupport.wait_until(self, func() -> bool: return not profiles.is_empty()), "B gets A's mini card")
	if not profiles.is_empty():
		var card := JSON.stringify(profiles[0][0])
		check(not card.to_lower().contains("discord") and not card.contains("anh"), "and it says nothing about A's Discord")


func _test_discord_errors() -> void:
	var cases := [["s429", 502, DiscordRules.Refusal.DISCORD_BUSY], ["s500", 502, DiscordRules.Refusal.DISCORD_UNAVAILABLE],
			["timeout", 502, DiscordRules.Refusal.DISCORD_UNAVAILABLE], ["badjson", 502, DiscordRules.Refusal.DISCORD_ERROR],
			["s400", 502, DiscordRules.Refusal.STATE_INVALID], ["mebad", 502, DiscordRules.Refusal.DISCORD_ERROR]]
	for case: Array in cases:
		var count: int = clients.B.statuses.size()
		var query := await _request("B")
		var answer := await _callback("code=%s&state=%s" % [case[0], str(query.state).uri_encode()])
		check_eq(answer.status, case[1], "Discord '%s' gives %d" % [case[0], case[1]])
		check(answer.body.contains(DiscordRules.refusal_text(case[2]).left(20)), "with its Vietnamese text")
		check(await _wait_event("B", "failed", count) and int(_last_status("B").refusal) == case[2], "and B hears the same reason")
	var query := await _request("B")
	check_eq((await _callback("code=short429:701:b&state=" + str(query.state).uri_encode())).status, 200, "A short 429 is waited out and tried once more")
	server.accounts.discord_unlink(_account("B"))


func _test_exchange_cap() -> void:
	var pending: Array = []
	var keys := ["A", "B", "C", "E"]
	for i in ServerDiscord.MAX_EXCHANGES:
		var query := await _request(keys[i])
		pending.append(await _send_callback("code=slow:80%d:x&state=%s" % [i, str(query.state).uri_encode()]))
	await NetTestSupport.wait_until(self, func() -> bool: return server.discord._exchanges == ServerDiscord.MAX_EXCHANGES)
	check_eq(server.discord._exchanges, ServerDiscord.MAX_EXCHANGES, "Four exchanges run at once")
	var extra := await _request("F")
	var busy := await _callback("code=ok:899:f&state=" + str(extra.state).uri_encode())
	check(busy.status == 503 and busy.body.contains("bận"), "a fifth callback is asked to retry")
	for i in ServerDiscord.MAX_EXCHANGES:
		gates["slow:80%d:x" % i].done.emit({"result": HTTPRequest.RESULT_SUCCESS, "code": 500, "body": ""})
		await _read(pending[i])
	check_eq((await _callback("code=ok:899:f&state=" + str(extra.state).uri_encode())).status, 200, "and its link still works once there is room")


func _test_http_door() -> void:
	check_eq((await _raw("GET /nope HTTP/1.1\r\nHost: x\r\n\r\n")).status, 404, "An unknown path is 404")
	check_eq((await _raw("POST /api/auth/discord/callback HTTP/1.1\r\nHost: x\r\n\r\n")).status, 405, "POST is 405")
	check_eq((await _raw("GET /api/auth/discord/callback?state=a&state=b HTTP/1.1\r\nHost: x\r\n\r\n")).status, 400, "A repeated parameter is 400")
	var big := "GET /x HTTP/1.1\r\nX-Big: "
	big += "a".repeat(HttpCallbackServer.MAX_HEAD + 1 - big.length())
	check_eq((await _raw(big)).status, 431, "A head over %d bytes is 431" % HttpCallbackServer.MAX_HEAD)
	var health := await _raw("GET /internal/health HTTP/1.1\r\n\r\n")
	check(health.status == 200 and health.body.contains("\"discord\":\"on\"") and health.body.contains("\"http\":\"ok\""), "The health check says both are up")
	check_eq((await _raw("HEAD /internal/health HTTP/1.1\r\n\r\n")).status, 405, "to a GET only")
	# Connections that never send a head are closed when the cap is reached and after the head timeout.
	var idle: Array[StreamPeerTCP] = []
	for i in HttpCallbackServer.MAX_CONNECTIONS + 5:
		var peer := StreamPeerTCP.new()
		peer.connect_to_host("127.0.0.1", http_port)
		idle.append(peer)
	await ticks(20)
	check(server.http.connection_count() <= HttpCallbackServer.MAX_CONNECTIONS, "Open connections never pass the cap")
	for peer in idle:
		peer.disconnect_from_host()
	await ticks(10)


func _test_disabled() -> void:
	server.discord.enabled = false
	var count: int = clients.A.statuses.size()
	(clients.A.net as NetClient).request_discord_link()
	check(await _wait_event("A", "failed", count), "With linking off, a request fails at once")
	check(not bool(_last_status("A").enabled) and int(_last_status("A").refusal) == DiscordRules.Refusal.DISABLED, "and says linking is off")
	check_eq((await _callback("code=ok:1:x&state=abc")).status, 503, "and the callback page says so too")
	check_eq((await _open_start(HttpCallbackServer.START_PATH + "?t=abc")).status, 503, "and the start page")
	server.discord.enabled = true


func _test_rate_limits() -> void:
	server.discord._request_limit = RateLimit.new(3.0 / 60.0, 3.0)
	for i in 3:
		check(not (await _request("H")).is_empty(), "Link request %d of 3 in a minute is answered" % (i + 1))
	var count: int = clients.H.statuses.size()
	(clients.H.net as NetClient).request_discord_link()
	check(await _wait_event("H", "failed", count) and int(_last_status("H").refusal) == DiscordRules.Refusal.RATE_LIMITED, "the fourth is refused as too many")
	server.discord._ip_limit = RateLimit.new(10.0 / 60.0, 10.0)
	var codes: Array[int] = []
	for i in 11:
		codes.append(int((await _raw("GET %s?state=nope%d HTTP/1.1\r\nX-Real-IP: 10.9.9.9\r\n\r\n" % [HttpCallbackServer.CALLBACK_PATH, i])).status))
	check(codes.slice(0, 10).all(func(code: int) -> bool: return code == 400) and codes[10] == 429, "The eleventh callback from one IP in a minute is 429")
	check(not (await _callback("state=other")).status == 429, "another IP is still served")
	codes.clear()
	for i in 11:
		codes.append(int((await _raw("GET %s?state=six%d HTTP/1.1\r\nX-Real-IP: 2001:db8:1:2::%x\r\n\r\n" % [HttpCallbackServer.CALLBACK_PATH, i, i + 1])).status))
	check_eq(codes[10], 429, "Changing the address inside one IPv6 /64 does not get round the limit")
	server.discord._global_limit = RateLimit.new(1.0, 2.0)
	server.discord._ip_limit = RateLimit.new(100.0, 100.0)
	codes.clear()
	for i in 3:
		codes.append(int((await _callback("state=g%d" % i)).status))
	check_eq(codes[2], 429, "Past the global limit every callback is 429")
	server.discord._global_limit = RateLimit.new(100.0, 100.0)
	server.discord._start_ip_limit = RateLimit.new(10.0 / 60.0, 10.0)
	codes.clear()
	for i in 11:
		codes.append(int((await _raw("GET %s?t=nope%d HTTP/1.1\r\nX-Real-IP: 10.8.8.8\r\n\r\n" % [HttpCallbackServer.START_PATH, i])).status))
	check(codes.slice(0, 10).all(func(code: int) -> bool: return code == 400) and codes[10] == 429, "The eleventh start from one IP in a minute is 429")
	server.discord._start_ip_limit = RateLimit.new(100.0, 100.0)
	server.discord._start_global_limit = RateLimit.new(1.0, 2.0)
	codes.clear()
	for i in 3:
		codes.append(int((await _open_start(HttpCallbackServer.START_PATH + "?t=g%d" % i)).status))
	check_eq(codes[2], 429, "Past the global limit every start is 429")
	server.discord._start_global_limit = RateLimit.new(100.0, 100.0)


func _test_logs() -> void:
	check(not logs.is_empty(), "Each operation logs one line")
	var joined := "\n".join(logs)
	for secret: String in [SECRET, "ok:111", "slow:", "tok:", "\"111\"", "anh", last_start_id]:
		check(not joined.contains(secret), "The log never holds '%s'" % secret)
	var sample: Variant = JSON.parse_string(logs[0])
	check(sample is Dictionary and sample.has("discord_link") and sample.has("result") and sample.has("ms"), "Lines are JSON with op, result and time")


## Many players at once on a server helper with no network: the transaction cap, the exchange cap and the time a frame
## spends on Discord.
func _test_load() -> void:
	var lobby := RecordingLobby.new()
	root.add_child(lobby)
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var login := ServerLogin.new(lobby, store, null, true, "")
	var oauth := DiscordOAuth.new()
	root.add_child(oauth)
	oauth.client_id = CLIENT_ID
	oauth.redirect_uri = REDIRECT
	oauth.transport_override = _transport
	var discord := ServerDiscord.new(lobby, store, login, {"enabled": true}, oauth)
	discord.log_line = func(_line: String) -> void: pass
	discord._request_limit = RateLimit.new(1000.0, 1000.0)
	discord._global_limit = RateLimit.new(1000.0, 1000.0)
	discord._start_global_limit = RateLimit.new(1000.0, 1000.0)
	var wall := Time.get_unix_time_from_system()
	for i in 200:
		var id := int(store.find_or_create("load:%d" % i, "P%d" % i).id)
		store.create_session(id, "s%d" % i, int(wall) + 3600, int(wall))
		login._account_of[1000 + i] = id
		login._session_of[1000 + i] = "s%d" % i
	var started := Time.get_ticks_usec()
	for i in 200:
		discord.request_link(1000 + i)
	var request_ms := (Time.get_ticks_usec() - started) / 1000.0
	check_eq(lobby.urls.size(), 200, "200 players open links")
	check(request_ms < 500.0, "in %.1f ms" % request_ms)
	var answers: Array = []
	for i in 50:
		var opened: Array = []
		discord.handle_start({"method": "POST", "query": _query_of(str(lobby.urls[i][1])), "client_ip": "10.1.%d.1" % i,
				"origin": "", "fetch_site": "same-origin"},
				func(status: int, _html: String, headers: PackedStringArray) -> void: opened.append_array([status, "\r\n".join(headers)]))
		var query := _query_of(_header(str(opened[1]), "Location"))
		var nonce := _header(str(opened[1]), "Set-Cookie").get_slice(";", 0).trim_prefix(ServerDiscord.COOKIE_NAME + "=")
		var reply := func(status: int, _html: String, _headers: PackedStringArray) -> void: answers.append(status)
		discord.handle_callback({"code": "slow:9%03d:l" % i, "state": query.state}, "10.1.%d.1" % i, {ServerDiscord.COOKIE_NAME: nonce}, reply)
	check_eq(discord._exchanges, ServerDiscord.MAX_EXCHANGES, "50 callbacks at once run four exchanges")
	check_eq(answers.count(503), 50 - ServerDiscord.MAX_EXCHANGES, "and ask the rest to retry")
	var tick_started := Time.get_ticks_usec()
	discord.tick()
	check((Time.get_ticks_usec() - tick_started) / 1000.0 < 5.0, "A frame's Discord tick stays under 5 ms")
	for i in ServerDiscord.MAX_EXCHANGES:
		gates["slow:9%03d:l" % i].done.emit(_token_ok("9%03d" % i, "l%d" % i))
	await ticks(2)
	check_eq(answers.count(200), ServerDiscord.MAX_EXCHANGES, "The four exchanges link")
	check_eq(store._select("SELECT COUNT(*) AS n FROM discord_links")[0].n, ServerDiscord.MAX_EXCHANGES, "one row each")
	login._account_of[5000] = int(store.find_or_create("load:x", "X").id)
	for i in ServerDiscord.MAX_TRANSACTIONS:
		login._account_of[6000 + i] = int(store.find_or_create("cap:%d" % i, "C").id)
		discord.request_link(6000 + i)
	check(discord.open_transactions() <= ServerDiscord.MAX_TRANSACTIONS, "Open transactions never pass %d" % ServerDiscord.MAX_TRANSACTIONS)
	check_eq(discord.request_link(5000), DiscordRules.Refusal.BUSY, "and one more is refused as busy")
	oauth.queue_free()
	lobby.queue_free()
	store.close()
	await ticks(2)


## With the real limits: a class of 40 behind one address links in the same moment, and an address that floods the pages
## for ten minutes stops only itself.
func _test_shared_address() -> void:
	var lobby := RecordingLobby.new()
	root.add_child(lobby)
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var login := ServerLogin.new(lobby, store, null, true, "")
	var oauth := DiscordOAuth.new()
	root.add_child(oauth)
	oauth.client_id = CLIENT_ID
	oauth.redirect_uri = REDIRECT
	oauth.transport_override = _transport
	var discord := ServerDiscord.new(lobby, store, login, {"enabled": true}, oauth)
	discord.log_line = func(_line: String) -> void: pass
	var at := [Time.get_unix_time_from_system()]
	discord.clock = func() -> float: return at[0]
	var statuses: Array[int] = []
	var opened: Array[String] = []
	var start := func(method: String, url: String, ip: String) -> void:
		discord.handle_start({"method": method, "query": _query_of(url), "client_ip": ip, "origin": "", "fetch_site": "same-origin"},
				func(status: int, _html: String, headers: PackedStringArray) -> void:
					statuses.append(status)
					opened.append("\r\n".join(headers)))
	for i in 40:
		var id := int(store.find_or_create("class:%d" % i, "L%d" % i).id)
		store.create_session(id, "c%d" % i, int(at[0]) + 3600, int(at[0]))
		login._account_of[100 + i] = id
		login._session_of[100 + i] = "c%d" % i
		discord.request_link(100 + i)
	for i in 40:
		start.call("GET", str(lobby.urls[i][1]), "10.4.4.4")
	check_eq(statuses.count(200), 40, "40 players behind one address open their start page together")
	opened.clear()
	for i in 40:
		start.call("POST", str(lobby.urls[i][1]), "10.4.4.4")
	check_eq(statuses.count(303), 40, "and press Tiếp tục")
	statuses.clear()
	for i in 40:
		var state := str(_query_of(_header(opened[i], "Location")).state)
		var nonce := _header(opened[i], "Set-Cookie").get_slice(";", 0).trim_prefix(ServerDiscord.COOKIE_NAME + "=")
		discord.handle_callback({"code": "ok:7%03d:l" % i, "state": state}, "10.4.4.4", {ServerDiscord.COOKIE_NAME: nonce},
				func(status: int, _html: String, _headers: PackedStringArray) -> void: statuses.append(status))
	check_eq(statuses.count(200), 40, "and all 40 link")
	statuses.clear()
	var callbacks: Array[int] = []
	var count := func(status: int, _html: String, _headers: PackedStringArray) -> void: callbacks.append(status)
	for i in 6000:
		at[0] += 0.1
		start.call("GET", "?t=junk", "10.5.5.5")
		discord.handle_callback({"state": "junk", "code": "x"}, "10.5.5.5", {}, count)
	check(statuses.count(429) > 5000 and callbacks.count(429) > 5000, "An address that floods the pages is refused")
	statuses.clear()
	callbacks.clear()
	start.call("GET", "?t=junk", "10.6.6.6")
	discord.handle_callback({"state": "junk", "code": "x"}, "10.6.6.6", {}, count)
	check(statuses == [400] and callbacks == [400], "and another address is still served, on both pages")
	oauth.queue_free()
	lobby.queue_free()
	store.close()
	await ticks(2)


# --- Discord's fake and HTTP helpers ---

func _transport(_method: int, url: String, headers: PackedStringArray, body: String) -> Variant:
	if url.ends_with("/oauth2/token/revoke"):
		revokes += 1
		return {"result": HTTPRequest.RESULT_SUCCESS, "code": 200, "body": ""}
	if url.ends_with("/oauth2/token"):
		token_bodies.append(body)
		var code := str(_query_of("?" + body).get("code", ""))
		if code.begins_with("slow:"):
			var gate := Gate.new()
			gates[code] = gate
			return gate.done
		if code.begins_with("short429:"):
			short_429[code] = int(short_429.get(code, 0)) + 1
			if short_429[code] == 1:
				return {"result": HTTPRequest.RESULT_SUCCESS, "code": 429, "body": "{\"retry_after\": 0.1}"}
			var parts := code.split(":")
			return _token_ok(parts[1], parts[2])
		match code:
			"s429":
				return {"result": HTTPRequest.RESULT_SUCCESS, "code": 429, "body": "{\"retry_after\": 30}"}
			"s500":
				return {"result": HTTPRequest.RESULT_SUCCESS, "code": 500, "body": ""}
			"timeout":
				return {"result": HTTPRequest.RESULT_TIMEOUT, "code": 0, "body": ""}
			"badjson":
				return {"result": HTTPRequest.RESULT_SUCCESS, "code": 200, "body": "<html>"}
			"s400":
				return {"result": HTTPRequest.RESULT_SUCCESS, "code": 400, "body": "{\"error\":\"invalid_grant\"}"}
			"mebad":
				return _token_ok("bad", "x")
		var ok := code.split(":")
		return _token_ok(ok[1], ok[2]) if ok.size() == 3 else {"result": HTTPRequest.RESULT_SUCCESS, "code": 400, "body": ""}
	if url.ends_with("/users/@me"):
		var token := headers[0].trim_prefix("Authorization: Bearer ").split(":")
		if token.size() != 3 or token[1] == "bad":
			return {"result": HTTPRequest.RESULT_SUCCESS, "code": 200, "body": "{\"id\": \"not-a-number\", \"username\": \"x\"}"}
		return {"result": HTTPRequest.RESULT_SUCCESS, "code": 200,
				"body": JSON.stringify({"id": token[1], "username": token[2], "global_name": "G " + token[2], "avatar": "abc"})}
	return {"result": HTTPRequest.RESULT_CANT_CONNECT, "code": 0, "body": ""}


func _token_ok(id: String, username: String) -> Dictionary:
	return {"result": HTTPRequest.RESULT_SUCCESS, "code": 200,
			"body": JSON.stringify({"access_token": "tok:%s:%s" % [id, username], "token_type": "Bearer", "scope": "identify"})}


## A callback with `cookie` as its Cookie header: by default the cookie the start gave for the query's state (the same
## browser), "" for none.
func _callback(query: String, cookie: Variant = null) -> Dictionary:
	return await _read(await _send_callback(query, cookie))


func _send_callback(query: String, cookie: Variant = null) -> StreamPeerTCP:
	ip_count += 1
	var jar := str(cookie) if cookie != null else ""
	if cookie == null and cookies.has(str(_query_of("?" + query).get("state", ""))):
		jar = "%s=%s" % [ServerDiscord.COOKIE_NAME, cookies[str(_query_of("?" + query).state)]]
	return await _send("GET %s?%s HTTP/1.1\r\nHost: localhost\r\nX-Real-IP: 10.0.%d.%d\r\n%s\r\n" % [
			HttpCallbackServer.CALLBACK_PATH, query, ip_count / 250, ip_count % 250, "" if jar.is_empty() else "Cookie: %s\r\n" % jar])


func _raw(request: String) -> Dictionary:
	return await _read(await _send(request))


func _send(request: String) -> StreamPeerTCP:
	var peer := StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1", http_port)
	await NetTestSupport.wait_until(self, func() -> bool:
		peer.poll()
		return peer.get_status() != StreamPeerTCP.STATUS_CONNECTING)
	peer.put_data(request.to_utf8_buffer())
	return peer


## Reads the answer until the server closes: {status, body, headers (the head)}.
func _read(peer: StreamPeerTCP) -> Dictionary:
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
	var head_end := text.find("\r\n\r\n")
	var first := text.get_slice("\r\n", 0).split(" ")
	return {"status": int(first[1]) if first.size() > 1 else 0, "body": text.substr(head_end + 4) if head_end >= 0 else "",
			"headers": text.substr(0, head_end) if head_end >= 0 else text}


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


# --- PR 2: who sees the link, and the community buttons ---

func _test_profile_row() -> void:
	var link := DiscordLinkState.new()
	check(not link.profile_view().shown, "Thẻ SV has no Discord row offline")
	check_eq(link.press_visibility(), null, "and Bật sends nothing")
	link.on_status(_status(false))
	var view := link.profile_view()
	check(view.shown and not view.linked and not view.enabled, "Not linked: the row offers Liên kết, no Bật/Tắt")
	link.on_status(_status(true, "", 0, "an"))
	view = link.profile_view()
	check(view.linked and view.username == "an" and not view.visible and view.enabled, "Linked: @an, Tắt by default, ready")
	check_eq(link.hint, DiscordLinkState.LINKED_HINT, "and Cài đặt says it is hidden")
	check_eq(link.press_visibility(), true, "Bật asks to show")
	check_eq(link.press_visibility(), null, "a second press waits for the answer")
	check(not link.profile_view().enabled, "with Bật/Tắt off meanwhile")
	var shown := _status(true, DiscordRules.EVENT_VISIBILITY, 0, "an")
	shown.visible = true
	check_eq(link.on_status(shown), "", "The answer makes no notice")
	view = link.profile_view()
	check(view.visible and view.enabled, "The row shows Bật, ready again")
	check_eq(link.hint, DiscordLinkState.SHOWN_HINT, "and Cài đặt says friends see it")
	link.on_status({"enabled": false})
	check(not link.profile_view().shown, "With linking off the row is gone")


func _test_ui() -> void:
	# The mini card: the friendship is a tag on the identity line; a friend who shows the link has a Discord strip.
	var card := (load("res://scenes/ui/mini_card.tscn") as PackedScene).instantiate() as MiniCard
	root.add_child(card)
	await ticks(1)
	var line := card.find_child("Discord", true, false) as Control
	card.show_profile({"peer": 5, "name": "An", "friend": "none"}, Vector2(100, 100))
	check(not (card.find_child("FriendTag", true, false) as Control).visible, "A stranger's card has no friendship tag")
	check((card.find_child("CloseHint", true, false) as Control).visible, "and says how to close it")
	card.show_profile({"peer": 5, "name": "An", "friend": "friend"}, Vector2(100, 100))
	var tag := card.find_child("FriendTag", true, false) as Control
	check(tag.visible and tag.get_parent().name == "Info", "A friend's card tags Đã là bạn on the identity line")
	check(not line.visible, "A card without a Discord name has no Discord line")
	card.show_profile({"peer": 5, "name": "An", "friend": "friend", "discord": "@an.uit"}, Vector2(100, 100))
	await ticks(1)
	check(line.visible and (card.find_child("DiscordName", true, false) as Label).text == "@an.uit", "A friend's card shows @name")
	var whisper := (card.find_child("Whisper", true, false) as Control).get_rect()
	var meet := (card.find_child("Meet", true, false) as Control).get_rect()
	check(absf(whisper.size.x - meet.size.x) <= 1.0, "Nhắn riêng and Rủ chơi share the row in equal columns")
	(card.find_child("More", true, false) as Button).pressed.emit()
	await ticks(1)
	var safety := (card.find_child("Safety", true, false) as Control).get_children().map(func(b: Node) -> float: return (b as Control).size.x)
	check(safety.max() - safety.min() <= 1.0, "so do Ẩn tin, Chặn and Báo cáo")
	var copied := record(card.discord_copied)
	(card.find_child("DiscordCopy", true, false) as Button).pressed.emit()
	check_eq(copied, [["@an.uit"]], "Chép copies the name and says so")
	check(card.get_rect().end.y <= MiniCard.SAFE.end.y + 0.5 and card.size.y <= MiniCard.SAFE.size.y, "and the card still fits the screen")
	card.free()
	# Thẻ SV: Bạn bè thấy Bật/Tắt as in Cài đặt, or Liên kết; wired to the server and to Cài đặt › Liên kết.
	var menu := (load("res://scenes/ui/game_menu.tscn") as PackedScene).instantiate() as GameMenu
	root.add_child(menu)
	var wardrobe := (load("res://scenes/ui/wardrobe_screen.tscn") as PackedScene).instantiate() as WardrobeScreen
	wardrobe.settings_path = "user://discord_link_test_wardrobe.cfg"
	root.add_child(wardrobe)
	await ticks(1)
	check(menu.get_node_or_null("%Community") == null and wardrobe.get_node_or_null("%Community") == null,
			"No Discord logo in the headers of the Esc menu or Thẻ SV")
	var row := wardrobe.find_child("DiscordLine", true, false) as Control
	check(row != null and not row.visible, "Thẻ SV's Discord row waits hidden")
	var on := wardrobe.find_child("DiscordOn", true, false) as Button
	var off := wardrobe.find_child("DiscordOff", true, false) as Button
	var link_button := wardrobe.find_child("DiscordLink", true, false) as Button
	var pressed := record(wardrobe.discord_visibility_pressed)
	wardrobe.show_discord({"shown": true, "linked": true, "username": "an", "visible": false, "enabled": true})
	var pair := wardrobe.find_child("DiscordVisibility", true, false) as Control
	check(row.visible and pair.visible and not link_button.visible, "Linked: Bật/Tắt, no Liên kết")
	check_eq((wardrobe.find_child("DiscordText", true, false) as Label).text, "@an", "with @an")
	check(off.button_pressed and not on.button_pressed, "Tắt is the pressed one while hidden")
	off.pressed.emit()
	check(pressed.is_empty(), "Pressing the pressed one sends nothing")
	on.pressed.emit()
	check_eq(pressed.size(), 1, "Bật asks the wiring")
	wardrobe.show_discord({"shown": true, "linked": true, "username": "an", "visible": true, "enabled": false})
	check(on.button_pressed and on.disabled and off.disabled, "Waiting: both off until the server answers")
	wardrobe.show_discord({"shown": true, "linked": false, "username": "", "visible": false, "enabled": false})
	check(link_button.visible and not pair.visible, "Not linked: Liên kết in place of Bật/Tắt")
	var settings := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	var offline_net := NetClient.new()
	var wiring := DiscordWiring.new(offline_net, settings, null, menu, wardrobe)
	var tabs := record(wardrobe.tab_requested)
	link_button.pressed.emit()
	check(tabs == [[int(GameMenu.Tab.SETTINGS)]] and (settings.find_child("LinkedInfo", true, false) as Control).visible,
			"Liên kết opens Cài đặt › Liên kết")
	wiring = null
	offline_net.free()
	wardrobe.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://discord_link_test_wardrobe.cfg"))
	# The title screen: Discord is the row's third button, with the word, and opens the invite.
	var title := (load("res://scenes/ui/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	title.animate = false
	var opened: Array[String] = []
	title.open_url = func(url: String) -> void: opened.append(url)
	root.add_child(title)
	await ticks(1)
	var discord := title.get_node("%Discord") as UiMenuButton
	check(discord.get_parent() == title.get_node("%Start").get_parent() and discord.get_index() == 2 and discord.text == "Discord",
			"The title's Discord is the third button of the row, labelled")
	check((title.get_node("%Start") as Control).has_focus(), "Bắt đầu keeps the first focus")
	var requested := record(title.community_requested)
	discord.pressed.emit()
	check(requested.size() == 1 and opened == [NetConfig.discord_invite_url()], "It opens the community invite")
	var mark := discord.mark_rect()
	check(discord.mark != null and mark.size == UiMenuButton.MARK_SIZE, "with the official mark at 16 px")
	check(discord.cursor_origin().x + UiMarks.CURSOR_SIZE.x <= mark.position.x and discord.cursor_origin().x >= 2.0,
			"The focus cursor sits left of the mark, inside the button frame")
	title.set_touch_enabled(true)
	await ticks(1)
	check_eq(discord.size.y, (title.get_node("%Start") as Control).size.y, "It grows with the row for touch")
	title.free()
	# The Bạn bè tab's Mở Discord.
	var friends := record((menu.page(GameMenu.Tab.FRIENDS) as FriendsPage).community_requested)
	(menu.get_node("%InviteDiscord") as Button).pressed.emit()
	check_eq(friends.size(), 1, "Bạn bè's Mở Discord asks for the community")
	menu.free()


func _test_visibility() -> void:
	var net_a := clients.A.net as NetClient
	var net_b := clients.B.net as NetClient
	var peer_a := net_a.api.get_unique_id()
	var a := _account("A")
	var b := _account("B")
	var count: int = clients.A.statuses.size()
	net_a.request_discord_visibility(true)
	check(await _wait_event("A", DiscordRules.EVENT_VISIBILITY, count) and bool(_last_status("A").visible), "A shows its link")
	check_eq(server.accounts.discord_of(a).discord_visible, 1, "and the server saves it")
	var profiles := record(net_b.profile_received)
	net_b.request_profile(peer_a)
	await NetTestSupport.wait_until(self, func() -> bool: return not profiles.is_empty())
	check(not profiles.is_empty() and not profiles[-1][0].has("discord"), "B, not a friend, still sees no Discord on A's card")
	server.accounts.add_friend_request(a, b, 1)
	server.accounts.accept_friend(a, b)
	net_b.request_profile(peer_a)
	await NetTestSupport.wait_until(self, func() -> bool: return profiles.size() >= 2)
	check(profiles.size() >= 2 and profiles[-1][0].get("discord") == "@anh", "B, a friend, sees @anh on A's card")
	count = clients.A.statuses.size()
	net_a.request_discord_visibility(false)
	check(await _wait_event("A", DiscordRules.EVENT_VISIBILITY, count) and not bool(_last_status("A").visible), "A hides it again")
	net_b.request_profile(peer_a)
	await NetTestSupport.wait_until(self, func() -> bool: return profiles.size() >= 3)
	check(profiles.size() >= 3 and not profiles[-1][0].has("discord"), "and its friend B no longer sees it")
	server.accounts.discord_set_visible(a, true)
	server.discord.enabled = false
	check_eq(server.discord.shown_to_friends(a), "", "With linking off nobody sees it, even shown")
	server.discord.enabled = true
	check_eq(server.discord.shown_to_friends(a), "@anh", "and it comes back with linking on")
	server.accounts.discord_set_visible(a, false)
	# Not linked: nothing to show, and the answer says so.
	server.accounts.discord_unlink(b)
	count = clients.B.statuses.size()
	net_b.request_discord_visibility(true)
	check(await _wait_event("B", DiscordRules.EVENT_VISIBILITY, count) and not bool(_last_status("B").visible), "B, not linked, cannot show anything")
	check(not server.accounts.discord_set_visible(b, true), "The store refuses visibility without a link")
	# Pressed too often: the server answers every press but stops writing.
	server.discord._visibility_limit = RateLimit.new(0.001, 1.0)
	count = clients.A.statuses.size()
	for i in 4:
		net_a.request_discord_visibility(i != 0)
	check(await NetTestSupport.wait_until(self, func() -> bool: return clients.A.statuses.size() >= count + 4), "Every press gets an answer")
	check_eq(server.accounts.discord_of(a).discord_visible, 0, "Past the limit the last presses change nothing")
	server.discord._visibility_limit = RateLimit.new(100.0, 100.0)
	server.accounts.remove_friendship(a, b)
	# A peer not logged in cannot change anything.
	var stranger := (clients.G.net as NetClient)
	stranger.lobby.request_discord_visibility(true)
	await ticks(10)
	check_eq(server.accounts.discord_of(a).discord_visible, 0, "A peer that is not logged in changes nothing")
