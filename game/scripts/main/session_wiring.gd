class_name SessionWiring
extends RefCounted
## The remembered login (PD-088), created by the shell. The server hands out a session token after a Google or dev
## login; the next start logs in with it, without the login screen. The Web build keeps it in LocalSettings (section
## "session") and Android under a Keystore key (AndroidSignIn, PD-100). Desktop builds keep it in memory only
## (NetClient), since development clients on one machine share `user://`. A saved token the server refuses is forgotten
## (refused() names the exceptions), and the login screen opens as usual. Next to the token it keeps the last room joined (ONB-02): a remembered login goes
## back into it without the room screen. It is forgotten with the token.

const SECTION := "session"
const KEY := "token"
## The last room joined (the shared rooms as RoomRules.PUBLIC_CODE), in SECTION.
const ROOM_KEY := "room"
## How long logout waits for the server to close the connection before closing it itself.
const LOGOUT_WAIT := 2.0

var net: NetClient
var settings: LocalSettings
## Keeps the token instead of `settings` on Android; null elsewhere.
var android: AndroidSignIn
## Whether tokens are written to disk.
var persist: bool
## True from trying a saved token until the server answers.
var _trying: bool = false


func _init(client: NetClient, local_settings: LocalSettings, persist_session: bool,
		android_sign_in: AndroidSignIn = null) -> void:
	net = client
	settings = local_settings
	persist = persist_session
	android = android_sign_in
	net.session_received.connect(_on_session)
	net.logged_in.connect(func(_name: String, _major: String, _is_new: bool, _look: String) -> void: _trying = false)


func saved_token() -> String:
	if not persist:
		return ""
	return android.load_session() if android != null else str(settings.value(SECTION, KEY, ""))


## Logs in with the saved token, if there is one. False when there is none: the shell opens the login screen.
func try_saved() -> bool:
	var token := saved_token()
	if token.is_empty() or not net.is_online():
		return false
	_trying = true
	net.login_session(token)
	return true


## True while a saved token waits for the server's answer.
func is_trying() -> bool:
	return _trying


## The server refused the saved token. It is kept when the account is online elsewhere or the database is temporarily
## unavailable (TB-07), so the next start can log in without signing in with Google again.
func refused(reason: LoginRules.Refusal) -> void:
	_trying = false
	if reason not in [LoginRules.Refusal.ALREADY_ONLINE, LoginRules.Refusal.NO_DATABASE]:
		forget()


func forget() -> void:
	_trying = false
	if persist and not saved_token().is_empty():
		_write("")
	if not last_room().is_empty():
		settings.set_value(SECTION, ROOM_KEY, "")


## The room a remembered login goes back into; "" when there is none or tokens are not kept.
func last_room() -> String:
	return str(settings.value(SECTION, ROOM_KEY, "")) if persist else ""


## A room was joined: the next remembered login goes back into it (an overflow shared room as the first one).
func remember_room(code: String) -> void:
	if persist:
		settings.set_value(SECTION, ROOM_KEY, RoomRules.PUBLIC_CODE if RoomRules.is_public(code) else code)


func _on_session(token: String) -> void:
	if persist:
		_write(token)


func _write(token: String) -> void:
	if android != null:
		android.save_session(token)
	else:
		settings.set_value(SECTION, KEY, token)
