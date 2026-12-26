class_name ServerDiscord
extends RefCounted
## Discord account linking on the server (PD-105), kept out of NetServer like the other Server* helpers. The only
## writer of `discord_links`.
## A logged-in peer asks to link: the server opens a transaction for its account and login session (a random `state`
## kept only as its SHA-256, a PKCE verifier, the account's link generation, an op id, ten minutes) and sends a start
## URL on this server with a one-time id (SEC-M7). Opening it (HttpCallbackServer, within START_SECONDS) shows a page
## that names the game account being linked, with Tiếp tục; opening it again works while the id is unused. Tiếp tục
## (a same-origin POST, so a link preview or a prefetch cannot use the id up) uses the id, sets a random cookie in that
## browser, keeps only its SHA-256 on the transaction and redirects to Discord's authorize URL (which holds the state,
## so it waits in memory until then). Discord sends the browser back to
## HttpCallbackServer; the callback must bring that cookie, so an authorize URL taken from one browser and opened in
## another links nothing. The state is taken out of the table (single
## use), the code is traded for the profile (DiscordOAuth) and the link is written, but only if, after Discord
## answered, the generation, the session and the account are still the ones the transaction was opened for: a new
## request, a cancel, an unlink, a logout or an account deletion bumps the generation, so an older callback never
## writes. The owner's peer gets `discord_status` on login and after each change; nothing about a player's Discord
## goes to any other peer. Transactions live in memory: a restart ends them and their callbacks read as expired.
## Huy hiệu Discord (PD-107) comes with the link: when ServerDiscordRoles is there (`roles`, null when
## DISCORD_TOKEN_KEY is missing) the authorize URL also asks for role_connections.write, without PKCE (Discord refuses
## the two together), and the refresh token goes to it instead of being revoked. If Discord answers invalid_scope, the
## browser is sent back for `identify` alone. The badges end with the link. Apps from before
## 2026-12-17 still have Bật/Tắt (`request_roles`): their Bật on a linked account (`badges_only`) runs the same
## transaction, whose callback must bring the Discord account already linked. The old `_discord_roles` RPC was removed
## in NetProtocol 35; `request_roles` now serves internal tests only.

## Seconds a link transaction waits for its callback.
const TRANSACTION_SECONDS := DiscordRules.TRANSACTION_SECONDS
## Seconds the start URL of a link can be opened (once).
const START_SECONDS := 120
## The path the game opens to start a link (HttpCallbackServer routes it here).
const START_PATH := "/api/auth/discord/start"
## The cookie that ties a link to the browser that opened its start, and the path it is sent on (start and callback).
const COOKIE_NAME := "uiters_discord"
const COOKIE_PATH := "/api/auth/discord"
## Transactions open at once on the whole server.
const MAX_TRANSACTIONS := 1000
## Code exchanges with Discord running at once; a callback beyond it is asked to retry.
const MAX_EXCHANGES := 4
## Seconds between sweeps of expired transactions and between the counter lines in the log.
const SWEEP_SECONDS := 30.0
const STATS_SECONDS := 600.0
## Page requests (starts and, apart, callbacks) one address may make: a class of 40 behind one address can press Kết nối
## and Tiếp tục together (two requests each), with room to retry.
const IP_PER_SECOND := 0.5
const IP_BURST := 80.0
## The same for the whole server: well above one address, so no single one can use it up.
const GLOBAL_PER_SECOND := 5.0
const GLOBAL_BURST := 300.0

var lobby: NetLobby
var accounts: AccountStore
var login: ServerLogin
## Null when linking is off.
var oauth: DiscordOAuth
var enabled: bool = false
## Huy hiệu Discord: null when linking is off or the token key is missing.
var roles: ServerDiscordRoles
## Why linking is off, for the log ("" when on).
var off_reason: String = ""
## Unix seconds; tests replace it.
var clock: Callable = func() -> float: return Time.get_unix_time_from_system()
## Prints the log lines; tests replace it to read them.
var log_line: Callable = func(line: String) -> void: print(line)

## state hash → {account, session, generation, verifier, op, expires, started, roles (asks for the badges), badges_only,
## start (its id's hash until used), start_expires, authorize (the URL, until the start), cookie (the SHA-256 of the browser's cookie, once set)}.
var _by_state: Dictionary[String, Dictionary] = {}
## start id hash → the state hash of its transaction, until the start is opened.
var _by_start: Dictionary[String, String] = {}
## account → the state hash of its open transaction.
var _state_of: Dictionary[int, String] = {}
## account → its link generation (0 until something happened).
var _generation: Dictionary[int, int] = {}
var _exchanges := 0
var _next_op := 0
## Link requests per account, callbacks per client IP and callbacks on the whole server.
var _request_limit := RateLimit.new(3.0 / 60.0, 3.0)
var _ip_limit := RateLimit.new(IP_PER_SECOND, IP_BURST)
var _global_limit := RateLimit.new(GLOBAL_PER_SECOND, GLOBAL_BURST)
## The same limits for opening start URLs.
var _start_ip_limit := RateLimit.new(IP_PER_SECOND, IP_BURST)
var _start_global_limit := RateLimit.new(GLOBAL_PER_SECOND, GLOBAL_BURST)
## Hiện/Ẩn on Thẻ SV: a few presses at once, then one every two seconds.
var _visibility_limit := RateLimit.new(0.5, 4.0)
var _last_sweep := 0.0
var _last_stats := 0.0
var _stats := {"started": 0, "linked": 0, "failed": {}, "ms": []}


func _init(link_lobby: NetLobby, store: AccountStore, server_login: ServerLogin, config: Dictionary, discord_oauth: DiscordOAuth) -> void:
	lobby = link_lobby
	accounts = store
	login = server_login
	enabled = bool(config.get("enabled", false)) and discord_oauth != null
	off_reason = str(config.get("reason", "")) if not enabled else ""
	oauth = discord_oauth if enabled else null
	var vault := DiscordTokenVault.from_base64(str(config.get("token_key", ""))) if enabled else null
	if vault != null:
		roles = ServerDiscordRoles.new(store, oauth, vault)
		roles.clock = func() -> float: return clock.call()
		roles.log_line = func(line: String) -> void: log_line.call(line)
		roles.turned_off = func(account: int) -> void: _push(account, DiscordRules.EVENT_ROLES, 0)
	_last_sweep = clock.call()
	_last_stats = _last_sweep


## The startup line: whether linking is on, never a value of its configuration.
func describe() -> String:
	if not enabled:
		return "discord_link: off (%s)" % off_reason
	return "discord_link: on, roles: " + ("on" if roles != null else "off (DISCORD_TOKEN_KEY is missing or not 32 bytes)")


func health() -> Dictionary:
	return {"discord": "on" if enabled else "off"}


# --- the game side (RPCs from the owner's peer) ---

## The status of an account, as its owner's peer gets it. `event`, `op` and `refusal` say what just ended.
func status_of(account: int, event: String = "", op: int = 0, refusal: DiscordRules.Refusal = DiscordRules.Refusal.NONE) -> Dictionary:
	var link := accounts.discord_of(account) if account != 0 and accounts.is_open() else {}
	return {"enabled": enabled, "linked": not link.is_empty(), "username": str(link.get("discord_username", "")),
			"display_name": str(link.get("discord_display_name", "")), "visible": int(link.get("discord_visible", 0)) == 1,
			"pending": _state_of.has(account), "event": event, "op": op, "refusal": refusal,
			"roles_available": roles != null and not link.is_empty(), "roles": roles != null and roles.is_on(account)}


## Sends a logged-in peer its status (at login, with no event: nothing for the game to announce).
func send_status(peer_id: int, event: String = "", op: int = 0, refusal: DiscordRules.Refusal = DiscordRules.Refusal.NONE) -> void:
	var account := login.account_of(peer_id)
	if account != 0:
		lobby.send_discord_status(peer_id, JSON.stringify(status_of(account, event, op, refusal)))


## The account's owner asks to link: answers with the start URL, or a status that says why not. With the badges
## available the link asks for them too, so one consent does both.
func request_link(peer_id: int) -> DiscordRules.Refusal:
	return _request(peer_id, false)


## Internal helper (the old `_discord_roles` RPC was removed in NetProtocol 35; kept for tests): turns Huy hiệu Discord on or off.
## Turning off and refusals answer with a status.
func request_roles(peer_id: int, on: bool) -> DiscordRules.Refusal:
	var account := login.account_of(peer_id)
	if account == 0:
		return DiscordRules.Refusal.NOT_LOGGED_IN
	if on:
		return _request(peer_id, true)
	if roles != null:
		roles.disable(account)
	send_status(peer_id, DiscordRules.EVENT_ROLES)
	return DiscordRules.Refusal.NONE


## `badges_only`: an older app's Bật on an account already linked, whose callback must bring that Discord account.
func _request(peer_id: int, badges_only: bool) -> DiscordRules.Refusal:
	var account := login.account_of(peer_id)
	if account == 0:
		return DiscordRules.Refusal.NOT_LOGGED_IN
	var now: float = clock.call()
	var refusal := DiscordRules.Refusal.NONE
	if not enabled or (badges_only and roles == null):
		refusal = DiscordRules.Refusal.DISABLED
	elif badges_only and accounts.discord_of(account).is_empty():
		refusal = DiscordRules.Refusal.NOT_LINKED
	elif not _request_limit.allow(account, now):
		refusal = DiscordRules.Refusal.RATE_LIMITED
	else:
		_end(account)
		if _by_state.size() >= MAX_TRANSACTIONS:
			_sweep(now)
		if _by_state.size() >= MAX_TRANSACTIONS:
			refusal = DiscordRules.Refusal.BUSY
	if refusal != DiscordRules.Refusal.NONE:
		send_status(peer_id, DiscordRules.EVENT_FAILED, 0, refusal)
		return refusal
	var start := DiscordOAuth.base64url(Crypto.new().generate_random_bytes(32))
	_next_op += 1
	var tx := {"account": account, "session": login.session_of(peer_id), "generation": _generation.get(account, 0),
			"op": _next_op, "expires": now + TRANSACTION_SECONDS, "started": now, "roles": roles != null,
			"badges_only": badges_only, "start": start.sha256_text(), "start_expires": now + START_SECONDS, "cookie": ""}
	tx["authorize"] = _open_state(tx)
	_by_start[start.sha256_text()] = _state_of[account]
	_stats.started += 1
	lobby.send_discord_link_url(peer_id, start_url(start), _next_op)
	return DiscordRules.Refusal.NONE


## Files `tx` under a new state, with a PKCE verifier unless it asks for the badges (Discord refuses the two together),
## and returns its authorize URL.
func _open_state(tx: Dictionary) -> String:
	var state := DiscordOAuth.base64url(Crypto.new().generate_random_bytes(32))
	var verifier := "" if bool(tx.roles) else DiscordOAuth.new_verifier()
	tx["verifier"] = verifier
	var hash := state.sha256_text()
	_by_state[hash] = tx
	_state_of[int(tx.account)] = hash
	return oauth.authorize_url(state, "" if verifier.is_empty() else DiscordOAuth.challenge(verifier), bool(tx.roles))


## The absolute URL the game opens to start a link: the start path on the origin of the redirect URI (the callback's
## host, so the cookie it sets comes back with the callback).
func start_url(start_id: String) -> String:
	return origin_of(oauth.redirect_uri) + START_PATH + "?t=" + start_id


## `scheme://host[:port]` of an absolute URL.
static func origin_of(url: String) -> String:
	var scheme_end := url.find("://")
	if scheme_end < 0:
		return ""
	var path_at := url.find("/", scheme_end + 3)
	return url if path_at < 0 else url.substr(0, path_at)


## What the per-IP limits count `ip` as: an IPv6 address by its /64 prefix (one connection usually has a whole /64), an
## IPv4 address, also one mapped into IPv6 (::ffff:a.b.c.d), as itself.
static func ip_key(ip: String) -> String:
	var address := ip.get_slice("%", 0)
	if not address.contains(":") or not address.is_valid_ip_address():
		return ip
	var last := address.get_slice(":", address.get_slice_count(":") - 1)
	if last.contains("."):
		# A dotted tail is the last two groups.
		var bytes := last.split(".")
		address = address.trim_suffix(last) + "%x:%x" % [int(bytes[0]) * 256 + int(bytes[1]), int(bytes[2]) * 256 + int(bytes[3])]
	# "::" stands for the groups of zeros left out.
	var halves := address.split("::")
	var head := halves[0].split(":", false)
	var tail := halves[1].split(":", false) if halves.size() == 2 else PackedStringArray()
	var groups: Array[int] = []
	for group in head:
		groups.append(group.hex_to_int())
	for i in 8 - head.size() - tail.size():
		groups.append(0)
	for group in tail:
		groups.append(group.hex_to_int())
	if groups.slice(0, 6) == [0, 0, 0, 0, 0, 0xffff]:
		return "%d.%d.%d.%d" % [groups[6] >> 8, groups[6] & 0xff, groups[7] >> 8, groups[7] & 0xff]
	return "%x:%x:%x:%x::/64" % groups.slice(0, 4)


## The owner gives up the link it started: its callback will not write.
func cancel(peer_id: int) -> void:
	var account := login.account_of(peer_id)
	if account == 0:
		return
	var op := _op_of(account)
	_end(account)
	send_status(peer_id, DiscordRules.EVENT_CANCELLED, op)


func unlink(peer_id: int) -> void:
	var account := login.account_of(peer_id)
	if account == 0:
		return
	_end(account)
	if roles != null:
		roles.disable(account)
	accounts.discord_unlink(account)
	_log(0, "unlinked", 0.0)
	send_status(peer_id, DiscordRules.EVENT_UNLINKED)


## The owner shows or hides the link to friends (Thẻ SV). Refused without a link, without the feature or too often;
## the answer is always the current status, so the row shows what the server holds.
func set_visible(peer_id: int, visible: bool) -> void:
	var account := login.account_of(peer_id)
	if account == 0:
		return
	if enabled and _visibility_limit.allow(account, float(clock.call())):
		accounts.discord_set_visible(account, visible)
	send_status(peer_id, DiscordRules.EVENT_VISIBILITY)


## What a friend's mini card says about the account's Discord: "@username", or "" when the owner hides it, is not
## linked, or the feature is off. Only for friends (the caller checks the friendship).
func shown_to_friends(account: int) -> String:
	if not enabled or account == 0:
		return ""
	var link := accounts.discord_of(account)
	if link.is_empty() or int(link.discord_visible) != 1:
		return ""
	return "@" + str(link.discord_username)


## Logout or account deletion (by account id, as the peer may be gone): nothing started before may write any more.
func end_account(account: int) -> void:
	if account != 0:
		_end(account)


## The account is being deleted: as end_account, and its Discord values are cleared and its grant revoked (before
## AccountStore.delete_account removes the rows).
func delete_account(account: int) -> void:
	end_account(account)
	if account != 0 and roles != null:
		roles.disable(account)


# --- the browser side (HttpCallbackServer) ---

## A link's start (HttpCallbackServer's `request`): `reply.call(status, html, headers)` answers. GET (the URL the game
## opens) shows the confirmation page; its Tiếp tục POSTs the id back, which sends the browser to Discord with the
## cookie. An unknown, used or cancelled id gets the same page, so it tells nothing.
func handle_start(request: Dictionary, reply: Callable) -> void:
	var outcome := _open_start(request)
	reply.call(int(outcome.status), str(outcome.html), outcome.get("headers", PackedStringArray()))


func _open_start(request: Dictionary) -> Dictionary:
	if not enabled:
		return _page(503, DiscordRules.Refusal.DISABLED)
	var now: float = clock.call()
	# The address first: a request refused for it must not use up the whole server's limit.
	if not _start_ip_limit.allow(ip_key(str(request.get("client_ip", ""))), now) or not _start_global_limit.allow(0, now):
		return _page(429, DiscordRules.Refusal.RATE_LIMITED)
	var start_id := str((request.get("query", {}) as Dictionary).get("t", ""))
	if start_id.is_empty():
		return _page(400, DiscordRules.Refusal.BAD_REQUEST)
	var start_hash := start_id.sha256_text()
	var hash: String = _by_start.get(start_hash, "")
	if hash.is_empty() or not _by_state.has(hash) or str(_by_state[hash].start) != start_hash:
		return _page(400, DiscordRules.Refusal.STATE_INVALID)
	var tx: Dictionary = _by_state[hash]
	if float(tx.start_expires) <= now or float(tx.expires) <= now:
		# Without its cookie this link can never finish: end it, so the game offers Kết nối again.
		_take(hash)
		return _fail(tx, 400, DiscordRules.Refusal.STATE_INVALID)
	if str(request.get("method", "")) != "POST":
		# The page only: the id stays usable (Mở lại trang Discord, a link preview).
		return {"status": 200, "html": DiscordCallbackPage.confirm(str(accounts.player(int(tx.account)).get("name", "")),
				start_id, START_PATH, bool(tx.roles))}
	if not _same_origin(request):
		# A form on another site posting a forwarded id: refused, and the id stays for its owner.
		return _page(403, DiscordRules.Refusal.BAD_REQUEST)
	# Single use from here.
	_by_start.erase(start_hash)
	var nonce := DiscordOAuth.base64url(Crypto.new().generate_random_bytes(32))
	tx.cookie = nonce.sha256_text()
	tx.start = ""
	var authorize := str(tx.authorize)
	tx.erase("authorize")
	var max_age := maxi(1, ceili(float(tx.expires) - now))
	return {"status": 303, "html": "", "headers": PackedStringArray(["Location: " + authorize, cookie_header(nonce, max_age)])}


## Whether Tiếp tục came from the confirmation page itself: Sec-Fetch-Site says same-origin, or, from a browser that
## does not send it, Origin is the callback's origin (the page's referrer policy keeps Origin on its POST).
func _same_origin(request: Dictionary) -> bool:
	var site := str(request.get("fetch_site", ""))
	if not site.is_empty():
		return site == "same-origin"
	return str(request.get("origin", "")) == origin_of(oauth.redirect_uri)


## The Set-Cookie header of the link cookie (an empty value with 0 clears it). HttpOnly and SameSite=Lax (Discord's
## redirect back is a top-level GET, which Lax lets through); Secure when the callback is https (always in a release
## build, NetConfig.discord_config), so a local debug server on http://localhost keeps working.
func cookie_header(value: String, max_age: int) -> String:
	return "Set-Cookie: %s=%s; Path=%s; Max-Age=%d; HttpOnly; SameSite=Lax%s" % [COOKIE_NAME, value, COOKIE_PATH,
			max_age, "; Secure" if oauth.redirect_uri.begins_with("https://") else ""]


## Discord's redirect: `reply.call(status, html, headers)` answers the browser once the outcome is known; the cookie is
## cleared once its transaction has been answered. A link whose badges Discord refused goes back to Discord instead.
func handle_callback(query: Dictionary, client_ip: String, cookies: Dictionary, reply: Callable) -> void:
	var outcome := await _callback(query, client_ip, cookies)
	reply.call(int(outcome.status), outcome.html,
			PackedStringArray([cookie_header("", 0)]) if bool(outcome.get("clear_cookie", false))
			else outcome.get("headers", PackedStringArray()))


func _callback(query: Dictionary, client_ip: String, cookies: Dictionary) -> Dictionary:
	if not enabled:
		return _page(503, DiscordRules.Refusal.DISABLED)
	var now: float = clock.call()
	if not _ip_limit.allow(ip_key(client_ip), now) or not _global_limit.allow(0, now):
		return _page(429, DiscordRules.Refusal.RATE_LIMITED)
	var state := str(query.get("state", ""))
	var has_code := query.has("code") and not str(query.code).is_empty()
	if state.is_empty() or has_code == query.has("error"):
		return _page(400, DiscordRules.Refusal.BAD_REQUEST)
	var hash := state.sha256_text()
	if not _by_state.has(hash):
		return _page(400, DiscordRules.Refusal.STATE_INVALID)
	if has_code and _exchanges >= MAX_EXCHANGES:
		# The transaction stays: the same link works once the server has room.
		return _page(503, DiscordRules.Refusal.BUSY)
	var tx: Dictionary = _by_state[hash]
	_take(hash)
	if float(tx.expires) <= now:
		return _fail(tx, 400, DiscordRules.Refusal.STATE_INVALID)
	# The browser that opened the start brings its cookie; any other browser (a forwarded authorize URL) does not.
	var nonce := str(cookies.get(COOKIE_NAME, ""))
	if nonce.is_empty() or str(tx.cookie).is_empty() \
			or not Crypto.new().constant_time_compare(str(tx.cookie).to_ascii_buffer(), nonce.sha256_text().to_ascii_buffer()):
		return _fail(tx, 400, DiscordRules.Refusal.WRONG_BROWSER)
	var outcome := await _finish(tx, query, has_code)
	outcome["clear_cookie"] = int(outcome.status) != 303
	return outcome


## The rest of a callback whose state and cookie matched: Discord's answer, the checks after it and the write.
func _finish(tx: Dictionary, query: Dictionary, has_code: bool) -> Dictionary:
	if not has_code and str(query.error) == "access_denied":
		return _fail(tx, 400, DiscordRules.Refusal.DENIED)
	if not has_code:
		log_line.call(JSON.stringify({"discord_link": int(tx.op), "discord_error": _error_code(str(query.error))}))
	var still := _still_valid(tx)
	if still != DiscordRules.Refusal.NONE:
		return _fail(tx, 400, still)
	if not has_code:
		if str(query.error) == "invalid_scope" and bool(tx.roles) and not bool(tx.badges_only):
			# Discord refuses the badges: link without them, in the same browser (the cookie stays).
			tx.roles = false
			return {"status": 303, "html": "", "headers": PackedStringArray(["Location: " + _open_state(tx)])}
		return _fail(tx, 502, DiscordRules.Refusal.DISCORD_ERROR)
	_exchanges += 1
	_push(int(tx.account), DiscordRules.EVENT_PROCESSING, int(tx.op))
	var with_roles := bool(tx.roles)
	var profile: Dictionary = await oauth.fetch_profile(str(query.code), str(tx.verifier), with_roles)
	_exchanges -= 1
	if DiscordRules.Refusal.NONE != profile.refusal:
		return _fail(tx, 502, profile.refusal)
	still = _still_valid(tx)
	if still == DiscordRules.Refusal.NONE and bool(tx.badges_only) \
			and str(accounts.discord_of(int(tx.account)).get("discord_user_id", "")) != str(profile.id):
		still = DiscordRules.Refusal.WRONG_ACCOUNT
	if still != DiscordRules.Refusal.NONE:
		if with_roles:
			_drop_grant(profile)
		return _fail(tx, 409, still)
	var result := accounts.discord_link(int(tx.account), str(profile.id), str(profile.username), str(profile.display_name),
			int(clock.call()))
	if result != AccountStore.LinkResult.LINKED:
		if with_roles:
			_drop_grant(profile)
		return _fail(tx, 409, DiscordRules.Refusal.ALREADY_LINKED) if result == AccountStore.LinkResult.TAKEN \
				else _fail(tx, 500, DiscordRules.Refusal.DISCORD_ERROR)
	_stats.linked += 1
	# A link stands even when its badges could not be turned on; the status then shows them off.
	var badges := with_roles and roles.enable(int(tx.account), str(profile.refresh_token))
	if bool(tx.badges_only):
		if not badges:
			return _fail(tx, 500, DiscordRules.Refusal.DISCORD_ERROR)
		_log(int(tx.op), "roles_on", float(clock.call()) - float(tx.started))
		_push(int(tx.account), DiscordRules.EVENT_ROLES, int(tx.op))
		return {"status": 200, "html": _linked_page(tx, profile, true)}
	_log(int(tx.op), "linked", float(clock.call()) - float(tx.started))
	_push(int(tx.account), DiscordRules.EVENT_LINKED, int(tx.op))
	return {"status": 200, "html": _linked_page(tx, profile, badges)}


## Ends the grant of a link that was not made. Not when an account holds badges for that Discord user: Discord may end
## all of the user's tokens for the app with it, and so those badges; the new token is then only forgotten.
func _drop_grant(profile: Dictionary) -> void:
	if not roles.is_on(accounts.discord_owner(str(profile.id))):
		oauth.revoke_refresh(str(profile.refresh_token))


## Discord's OAuth error name for the log: it comes from the browser, so anything but a plain name is dropped.
static func _error_code(value: String) -> String:
	return value if value.length() <= 40 and value.is_valid_ascii_identifier() else "other"


## The success page: the Discord account and the game account it was linked to, so a player who opened someone
## else's link sees whose account it is, and with `badges` how to get the roles.
func _linked_page(tx: Dictionary, profile: Dictionary, badges: bool) -> String:
	return DiscordCallbackPage.linked(str(profile.username), str(profile.display_name),
			str(accounts.player(int(tx.account)).get("name", "")), badges)


## Why a transaction may no longer write: a newer generation (cancel, unlink, a new request, logout, deletion), a
## session that ended, or an account that is gone.
func _still_valid(tx: Dictionary) -> DiscordRules.Refusal:
	var account := int(tx.account)
	if _generation.get(account, 0) != int(tx.generation):
		return DiscordRules.Refusal.CANCELLED
	if not accounts.is_open() or accounts.is_deleted(account) or accounts.player(account).is_empty():
		return DiscordRules.Refusal.STATE_INVALID
	if str(tx.session).is_empty() or accounts.session_player(str(tx.session), int(clock.call())) != account:
		return DiscordRules.Refusal.STATE_INVALID
	return DiscordRules.Refusal.NONE


func _fail(tx: Dictionary, status: int, refusal: DiscordRules.Refusal) -> Dictionary:
	var key := DiscordRules.Refusal.keys()[refusal] as String
	_stats.failed[key] = int(_stats.failed.get(key, 0)) + 1
	_log(int(tx.op), key, float(clock.call()) - float(tx.started))
	# A cancelled transaction was answered when it was cancelled.
	if refusal != DiscordRules.Refusal.CANCELLED:
		_push(int(tx.account), DiscordRules.EVENT_FAILED, int(tx.op), refusal)
	return _page(status, refusal)


func _page(status: int, refusal: DiscordRules.Refusal) -> Dictionary:
	return {"status": status, "html": DiscordCallbackPage.refused(refusal)}


## Tells the account's peer, if it is online, what just ended.
func _push(account: int, event: String, op: int, refusal: DiscordRules.Refusal = DiscordRules.Refusal.NONE) -> void:
	var peer := login.peer_of(account)
	if peer != 0:
		lobby.send_discord_status(peer, JSON.stringify(status_of(account, event, op, refusal)))


## Ends the account's open transaction and every older one still waiting for Discord.
func _end(account: int) -> void:
	_generation[account] = _generation.get(account, 0) + 1
	if _state_of.has(account):
		_take(_state_of[account])


## Removes a transaction, its unused start id and its account's pointer to it.
func _take(hash: String) -> void:
	var tx: Dictionary = _by_state.get(hash, {})
	_by_state.erase(hash)
	if tx.is_empty():
		return
	_by_start.erase(str(tx.start))
	if _state_of.get(tx.account, "") == hash:
		_state_of.erase(tx.account)


func _op_of(account: int) -> int:
	return int(_by_state[_state_of[account]].op) if _state_of.has(account) else 0


## Called every frame by NetServer: drops expired transactions and logs the counters now and then.
func tick() -> void:
	if roles != null:
		roles.tick()
	var now: float = clock.call()
	if now - _last_sweep >= SWEEP_SECONDS:
		_sweep(now)
	if now - _last_stats >= STATS_SECONDS:
		_last_stats = now
		if int(_stats.started) > 0 or int(_stats.linked) > 0 or not (_stats.failed as Dictionary).is_empty():
			log_line.call(JSON.stringify({"discord_link_stats": {"started": _stats.started, "linked": _stats.linked,
					"failed": _stats.failed, "p95_ms": _p95(), "open": _by_state.size()}}))
		_stats = {"started": 0, "linked": 0, "failed": {}, "ms": []}


func _sweep(now: float) -> void:
	_last_sweep = now
	for hash: String in _by_state.keys():
		var tx: Dictionary = _by_state[hash]
		if float(tx.expires) <= now:
			_take(hash)
		elif not str(tx.start).is_empty() and float(tx.start_expires) <= now:
			# Tiếp tục not pressed in time: without its cookie the link can never finish, so the game is told at once.
			_take(hash)
			_fail(tx, 400, DiscordRules.Refusal.STATE_INVALID)


func open_transactions() -> int:
	return _by_state.size()


## One line per finished operation: its op id, the outcome and how long it took. Never a code, state, token, secret
## or Discord ID.
func _log(op: int, result: String, seconds: float) -> void:
	var ms := int(seconds * 1000.0)
	if (_stats.ms as Array).size() < 10000:
		(_stats.ms as Array).append(ms)
	log_line.call(JSON.stringify({"discord_link": op, "result": result, "ms": ms}))


func _p95() -> int:
	var ms: Array = (_stats.ms as Array).duplicate()
	if ms.is_empty():
		return 0
	ms.sort()
	return int(ms[mini(ms.size() - 1, int(ceil(ms.size() * 0.95)) - 1)])
