class_name ServerLogin
extends RefCounted
## The server's side of login (G3, PD-048), kept out of NetServer: checks a Google ID token (GoogleIdToken with
## GoogleKeys) or, on a development server, a bare name; loads or creates the account (AccountStore) and remembers
## which account each connected peer is. One peer per account at a time.

var lobby: NetLobby
var accounts: AccountStore
var keys: GoogleKeys
var dev_login: bool
var client_id: String
## peer → account id, for logged-in peers.
var _account_of: Dictionary[int, int] = {}


func _init(login_lobby: NetLobby, store: AccountStore, google_keys: GoogleKeys, allow_dev: bool, oauth_client_id: String) -> void:
	lobby = login_lobby
	accounts = store
	keys = google_keys
	dev_login = allow_dev
	client_id = oauth_client_id


## Tells a new peer how it may log in.
func greet(peer_id: int) -> void:
	lobby.send_auth_info(peer_id, dev_login, client_id)


func is_logged_in(peer_id: int) -> bool:
	return _account_of.has(peer_id)


func account_of(peer_id: int) -> int:
	return _account_of.get(peer_id, 0)


## Checks a login request and answers the peer. `is_connected` tells whether the peer is still there after the
## (possibly asynchronous) key fetch.
func login(peer_id: int, kind: String, value: String, is_connected: Callable) -> LoginRules.Refusal:
	if is_logged_in(peer_id):
		return LoginRules.Refusal.NONE
	var sub := ""
	var name := ""
	if kind == NetLobby.LOGIN_DEV:
		if not dev_login:
			return _refuse(peer_id, LoginRules.Refusal.DEV_LOGIN_OFF)
		name = RoomRules.clean_name(value)
		if not RoomRules.is_valid_name(name):
			return _refuse(peer_id, LoginRules.Refusal.BAD_NAME)
		sub = "dev:" + name.to_lower()
	else:
		var known: Dictionary = await keys.keys_for(GoogleIdToken.key_id(value))
		var check := GoogleIdToken.verify(value, known, client_id, Time.get_unix_time_from_system())
		var reason := LoginRules.from_token(check.reason)
		if reason != LoginRules.Refusal.NONE:
			return _refuse(peer_id, reason)
		sub = "google:" + str(check.claims.get("sub", ""))
		name = LoginRules.default_name(str(check.claims.get("name", "")))
	if not is_connected.call():
		return LoginRules.Refusal.NONE
	if not accounts.is_open():
		return _refuse(peer_id, LoginRules.Refusal.NO_DATABASE)
	var account := accounts.find_or_create(sub, name)
	if _account_of.values().has(account.id):
		return _refuse(peer_id, LoginRules.Refusal.ALREADY_ONLINE)
	_account_of[peer_id] = account.id
	lobby.send_logged_in(peer_id, account.name, account.major, account.is_new)
	return LoginRules.Refusal.NONE


## Saves the display name a logged-in peer joined a room with.
func remember_name(peer_id: int, name: String) -> void:
	if is_logged_in(peer_id):
		accounts.set_name(account_of(peer_id), name)


func forget(peer_id: int) -> void:
	_account_of.erase(peer_id)


func _refuse(peer_id: int, reason: LoginRules.Refusal) -> LoginRules.Refusal:
	lobby.send_login_refused(peer_id, reason)
	return reason
