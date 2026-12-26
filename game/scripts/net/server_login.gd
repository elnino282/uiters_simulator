class_name ServerLogin
extends RefCounted
## The server's side of login (G3, PD-048), kept out of NetServer: checks a Google ID token (GoogleIdToken with
## GoogleKeys) or, on a development server, a bare name; loads or creates the account (AccountStore) and remembers
## which account each connected peer is. One peer per account at a time: a new login of an account that is online
## takes the session over (NET-07, take_over). Profiles (G4): a logged-in peer saves its
## display name, major and look; the server checks them (RoomRules, MajorList, AvatarLook strict) and stores them.
## Progress (G5): after logged_in, ServerProgress loads and sends the account's progress; the look check allows the
## clothes the player owns, and the lanyard follows the student card.
## Sessions (PD-088): a Google or dev login gets a random session token, of which only the SHA-256 is stored; a later
## login with that token (LOGIN_SESSION) skips Google. Rotation (SEC-L2): each session login swaps the token for a new
## one, sent like the first (send_session); the old token stays valid GRACE_SECONDS for one more login, the reconnect
## whose new token was lost on the way (AccountStore.rotate_session). A token expires SESSION_DAYS after its last use
## and every token of a chain SESSION_MAX_DAYS after the Google or dev login it started from. Logout deletes the
## session; logout_everywhere every session of the account.
## Nonce (PD-109): greet() gives each connection a random nonce with auth_info; a Google ID token is accepted only if it
## carries that nonce, and a Google login that succeeds uses it up. A token copied from another player's login carries
## that login's nonce, so it does not log in on any other connection.
## Abuse (SEC-H1, SEC-L2): a login value or a profile field far longer than any real one is refused before any work on
## it; a connection has one login at a time (a second one while the first waits for Google's keys is dropped), and a
## login that finished waiting checks again that the peer is not logged in yet.

## How long a session token is accepted after its last use.
const SESSION_DAYS := 30
## How long the tokens of one session are accepted after the Google or dev login it started from, whatever their use.
const SESSION_MAX_DAYS := 90
## How long a token swapped for a new one is still accepted, once: the length of a reconnect (ConnectionWiring's
## RETRY_DELAYS, about two minutes) whose new token was lost with the connection.
const GRACE_SECONDS := 120
const DAY := 86400
## How many made-up student numbers are tried for a player from outside UIT before giving up (PD-100).
const GUEST_MSSV_TRIES := 50
## Longer login values are refused unread (SEC-H1): a Google ID token is under 2 000 characters, a session token 64.
const VALUE_MAX := 8192
## Longer names are refused before cleaning (SEC-H1): four times the longest valid name.
const NAME_RECEIVED_MAX := RoomRules.NAME_MAX * 4
## Longer looks are refused before parsing (SEC-H1); a real look is a few hundred characters.
const LOOK_MAX := 4096

var lobby: NetLobby
var accounts: AccountStore
var keys: GoogleKeys
var dev_login: bool
var client_id: String
var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
var majors: MajorList = preload("res://data/avatar/majors.tres")
## Set by NetServer once both exist.
var progress: ServerProgress
## Set by NetServer: tells a peer that just logged in whether its Discord account is linked (PD-105).
var discord: ServerDiscord
## Set by NetServer: ends the account's other connection before a new login of it is admitted (NET-07): it is told
## why, cleaned up as a lost connection (its round, seats and room are held for the new one) and closed. Unset, such a
## login is refused with ALREADY_ONLINE.
var take_over: Callable
## Set by NetServer: tells a peer about the lock of its account, (peer, account, until), before the refusal
## (ServerModeration.tell_ban). Unset or not, the login is refused.
var tell_ban: Callable
## peer → account id, for logged-in peers.
var _account_of: Dictionary[int, int] = {}
## The chat's blocked words, which a display name may not contain either (RoomRules.is_allowed_name). Set by NetServer.
var blocked_words := PackedStringArray()
## The student number dev logins get (`--dev-mssv`, G12c).
var dev_mssv: String = ""
## peer → Unix time of the account's login before this one (0: none), for the ĐRL return bonus (G12a).
var _previous_login: Dictionary[int, int] = {}
## peer → the SHA-256 of the session token it holds (PD-088).
var _session_of: Dictionary[int, String] = {}
## Peers whose login is being checked (SEC-L2).
var _pending: Dictionary[int, bool] = {}
## peer → the nonce a Google ID token of its next login must carry (PD-109).
var _nonce_of: Dictionary[int, String] = {}
## Unix seconds now; tests replace it to pass the grace and the lifetimes.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())


func _init(login_lobby: NetLobby, store: AccountStore, google_keys: GoogleKeys, allow_dev: bool, oauth_client_id: String) -> void:
	lobby = login_lobby
	accounts = store
	keys = google_keys
	dev_login = allow_dev
	client_id = oauth_client_id


## Tells a new peer how it may log in, with the nonce its Google sign-in must ask for (PD-109).
func greet(peer_id: int) -> void:
	_nonce_of[peer_id] = Crypto.new().generate_random_bytes(32).hex_encode()
	lobby.send_auth_info(peer_id, dev_login, client_id, _nonce_of[peer_id])


## The nonce the peer's Google login must carry ("" once used up, or for a peer that was never greeted).
func nonce_of(peer_id: int) -> String:
	return _nonce_of.get(peer_id, "")


func is_logged_in(peer_id: int) -> bool:
	return _account_of.has(peer_id)


func account_of(peer_id: int) -> int:
	return _account_of.get(peer_id, 0)


## The peer an account is online with, or 0.
func peer_of(account_id: int) -> int:
	var peer: Variant = _account_of.find_key(account_id)
	return int(peer) if peer != null else 0


## Checks a login request and answers the peer. `is_connected` tells whether the peer is still there after the
## (possibly asynchronous) key fetch. A login while the peer's previous one is still being checked is dropped (NONE,
## nothing sent).
func login(peer_id: int, kind: String, value: String, is_connected: Callable) -> LoginRules.Refusal:
	if is_logged_in(peer_id) or _pending.has(peer_id):
		return LoginRules.Refusal.NONE
	if value.length() > (NAME_RECEIVED_MAX if kind == NetLobby.LOGIN_DEV else VALUE_MAX):
		return _refuse(peer_id, LoginRules.Refusal.BAD_NAME if kind == NetLobby.LOGIN_DEV else LoginRules.Refusal.BAD_TOKEN)
	_pending[peer_id] = true
	var reason: LoginRules.Refusal = await _login(peer_id, kind, value, is_connected)
	_pending.erase(peer_id)
	return reason


func _login(peer_id: int, kind: String, value: String, is_connected: Callable) -> LoginRules.Refusal:
	var now := int(clock.call())
	if kind == NetLobby.LOGIN_SESSION:
		if not accounts.is_open():
			return _refuse(peer_id, LoginRules.Refusal.NO_DATABASE)
		var session_hash := value.sha256_text()
		var session_result: Variant = accounts.lookup_session(session_hash, now, now - SESSION_MAX_DAYS * DAY)
		if session_result == null:
			return _refuse(peer_id, LoginRules.Refusal.NO_DATABASE)
		var session: Dictionary = session_result
		if session.is_empty():
			return _refuse(peer_id, LoginRules.Refusal.SESSION_EXPIRED)
		var id := int(session.player_id)
		var row_result: Variant = accounts.read("SELECT name, major, avatar_json FROM players WHERE id = ?", [id])
		if row_result == null:
			return _refuse(peer_id, LoginRules.Refusal.NO_DATABASE)
		var rows := row_result as Array
		if rows.is_empty():
			return _refuse(peer_id, LoginRules.Refusal.SESSION_EXPIRED)
		var row: Dictionary = rows[0]
		var stored := {"id": id, "name": str(row.get("name", "")), "major": str(row.get("major", "")),
				"avatar_json": str(row.get("avatar_json", "")), "is_new": false}
		return _admit(peer_id, stored, "", session_hash, now, int(session.created_at))
	var sub := ""
	var name := ""
	# Google's own order of the name, the default before 2026-11-28.
	var old_default := ""
	var mssv := ""
	var claims := {}
	if kind == NetLobby.LOGIN_DEV:
		mssv = dev_mssv
		if not dev_login:
			return _refuse(peer_id, LoginRules.Refusal.DEV_LOGIN_OFF)
		name = RoomRules.clean_name(value)
		if not RoomRules.is_valid_name(name):
			return _refuse(peer_id, LoginRules.Refusal.BAD_NAME)
		sub = "dev:" + name.to_lower()
	else:
		var known: Dictionary = await keys.keys_for(GoogleIdToken.key_id(value))
		var check := GoogleIdToken.verify(value, known, client_id, Time.get_unix_time_from_system(), nonce_of(peer_id))
		var reason := LoginRules.from_token(check.reason)
		if reason != LoginRules.Refusal.NONE:
			return _refuse(peer_id, reason)
		claims = check.claims
		sub = "google:" + str(claims.get("sub", ""))
		name = LoginRules.name_from_claims(claims)
		old_default = LoginRules.default_name(str(claims.get("name", "")))
	# The wait for Google's keys may have let something else log this peer in or out.
	if not is_connected.call() or is_logged_in(peer_id):
		return LoginRules.Refusal.NONE
	if not accounts.is_open():
		return _refuse(peer_id, LoginRules.Refusal.NO_DATABASE)
	var account := accounts.find_or_create(sub, name)
	if account.is_empty() or int(account.get("id", 0)) <= 0:
		return _refuse(peer_id, LoginRules.Refusal.NO_DATABASE)
	# An account still carrying the old default (never renamed by the player) gets the family name first.
	if not account.is_new and not name.is_empty() and account.name == old_default and account.name != name:
		accounts.set_name(account.id, name)
		account.name = name
	if not claims.is_empty():
		mssv = _mssv_of(account.id, claims)
	var reason := _admit(peer_id, account, mssv, "", now)
	if reason == LoginRules.Refusal.NONE and not claims.is_empty():
		_nonce_of.erase(peer_id)
	return reason


## The student number of a Google account: the one in a UIT email; a player from outside UIT keeps the number made up at
## the first login (PD-100).
func _mssv_of(account_id: int, claims: Dictionary) -> String:
	if GoogleIdToken.is_uit(claims):
		return LoginRules.mssv_from_email(str(claims.get("email", "")))
	var row := accounts.player(account_id)
	var kept := str(row.get("mssv", ""))
	if LoginRules.is_guest_mssv(kept):
		return kept
	var year := LoginRules.cohort("", str(row.get("created_at", "")))
	for i in GUEST_MSSV_TRIES:
		var made := LoginRules.guest_mssv(year, randi())
		if not accounts.mssv_taken(made):
			return made
	return ""


## The checks every kind of login shares, then logged_in. `mssv` is "" for a session login (it keeps the stored one);
## `session_hash` is the session the peer logged in with (created at `session_created`), swapped for a new token, or ""
## to start a new session.
func _admit(peer_id: int, account: Dictionary, mssv: String, session_hash: String, now: int,
		session_created: int = 0) -> LoginRules.Refusal:
	# A ban set with the moderation CLI (PD-084); fail closed if the account row cannot be read.
	var ban_result: Variant = accounts.read("SELECT banned_until FROM players WHERE id = ?", [account.id])
	if ban_result == null or (ban_result as Array).is_empty():
		return _refuse(peer_id, LoginRules.Refusal.NO_DATABASE)
	var banned_until := int((ban_result as Array)[0].get("banned_until", 0))
	if banned_until > now:
		if tell_ban.is_valid():
			tell_ban.call(peer_id, account.id, banned_until)
		return _refuse(peer_id, LoginRules.Refusal.BANNED)
	var old := peer_of(account.id)
	if old != 0:
		if not take_over.is_valid():
			return _refuse(peer_id, LoginRules.Refusal.ALREADY_ONLINE)
		take_over.call(old)
	_account_of[peer_id] = account.id
	_previous_login[peer_id] = accounts.touch_login(account.id, now)
	if session_hash.is_empty():
		accounts.set_mssv(account.id, mssv)  # read again at every Google login (G12c, PD-100)
	lobby.send_logged_in(peer_id, account.name, account.major, account.is_new, account.avatar_json)
	var token := Crypto.new().generate_random_bytes(32).hex_encode()
	if session_hash.is_empty():
		session_hash = token.sha256_text()
		accounts.create_session(account.id, session_hash, now + SESSION_DAYS * DAY, now)
		lobby.send_session(peer_id, token)
	else:
		var expires := mini(now + SESSION_DAYS * DAY, session_created + SESSION_MAX_DAYS * DAY)
		if accounts.rotate_session(session_hash, token.sha256_text(), expires, now + GRACE_SECONDS, now):
			session_hash = token.sha256_text()
			lobby.send_session(peer_id, token)
	_session_of[peer_id] = session_hash
	if progress != null:
		progress.load_player(peer_id)
	if discord != null:
		discord.send_status(peer_id)
	return LoginRules.Refusal.NONE


## The SHA-256 of the session token the peer logged in with or was given ("" if none).
func session_of(peer_id: int) -> String:
	return _session_of.get(peer_id, "")


## The peer logs out for good: its session token is no longer accepted.
func logout(peer_id: int) -> void:
	if _session_of.has(peer_id):
		accounts.delete_session(_session_of[peer_id])
		_session_of.erase(peer_id)


## Đăng xuất mọi nơi: no token of the peer's account is accepted any more, on any device. The account has no other
## connection to close: one peer per account (NET-07).
func logout_everywhere(peer_id: int) -> void:
	if is_logged_in(peer_id):
		accounts.delete_sessions_of(account_of(peer_id))
	_session_of.erase(peer_id)


## The character creator's result. The lanyard is never taken from the client: it follows the student card.
func save_profile(peer_id: int, display_name: String, major: String, avatar_json: String) -> LoginRules.Refusal:
	if not is_logged_in(peer_id):
		return _refuse_profile(peer_id, LoginRules.Refusal.NOT_LOGGED_IN)
	if display_name.length() > NAME_RECEIVED_MAX:
		return _refuse_profile(peer_id, LoginRules.Refusal.BAD_NAME)
	if avatar_json.length() > LOOK_MAX:
		return _refuse_profile(peer_id, LoginRules.Refusal.BAD_LOOK)
	var name := RoomRules.clean_name(display_name)
	if not RoomRules.is_valid_name(name) or not RoomRules.is_allowed_name(name, blocked_words):
		return _refuse_profile(peer_id, LoginRules.Refusal.BAD_NAME)
	if not majors.has_id(StringName(major)):
		return _refuse_profile(peer_id, LoginRules.Refusal.BAD_MAJOR)
	var owned: Array[StringName] = progress.owned_options(peer_id) if progress != null else []
	var look := AvatarLook.from_json(avatar_json, catalog, true, owned)
	if look == null:
		return _refuse_profile(peer_id, LoginRules.Refusal.BAD_LOOK)
	look.lanyard = progress.has_card(peer_id) if progress != null else AvatarLook.from_json(avatar_of(peer_id), catalog).lanyard
	var stored := look.to_json()
	accounts.set_profile(account_of(peer_id), name, major, stored)
	lobby.send_profile_saved(peer_id, name, major, stored)
	return LoginRules.Refusal.NONE


## The stored look of a logged-in peer ("" before the creator).
func avatar_of(peer_id: int) -> String:
	return str(accounts.player(account_of(peer_id)).get("avatar_json", "")) if is_logged_in(peer_id) else ""


## Saves the display name a logged-in peer joined a room with.
func remember_name(peer_id: int, name: String) -> void:
	if is_logged_in(peer_id):
		accounts.set_name(account_of(peer_id), name)


func forget(peer_id: int) -> void:
	_account_of.erase(peer_id)
	_previous_login.erase(peer_id)
	_session_of.erase(peer_id)
	_pending.erase(peer_id)
	_nonce_of.erase(peer_id)
	if progress != null:
		progress.forget(peer_id)


## Every logged-in peer.
func logged_in_peers() -> Array[int]:
	var out: Array[int] = []
	out.assign(_account_of.keys())
	return out


## Unix time of the login before the peer's current one (0 for none or a peer not logged in).
func previous_login(peer_id: int) -> int:
	return _previous_login.get(peer_id, 0)


func _refuse_profile(peer_id: int, reason: LoginRules.Refusal) -> LoginRules.Refusal:
	lobby.send_profile_refused(peer_id, reason)
	return reason


func _refuse(peer_id: int, reason: LoginRules.Refusal) -> LoginRules.Refusal:
	lobby.send_login_refused(peer_id, reason)
	return reason
