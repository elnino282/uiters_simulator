class_name SessionWiring
extends RefCounted
## The remembered login (PD-088), created by the shell. The server hands out a session token after a Google or dev
## login; on the Web build it is kept in LocalSettings (section "session") so that Bắt đầu on a later visit logs in
## without the login screen. Desktop builds keep it in memory only (NetClient), since development clients on one
## machine share `user://`. A saved token the server refuses is forgotten, and the login screen opens as usual.

const SECTION := "session"
const KEY := "token"
## How long logout waits for the server to close the connection before closing it itself.
const LOGOUT_WAIT := 2.0

var net: NetClient
var settings: LocalSettings
## Whether tokens are written to disk.
var persist: bool
## True from trying a saved token until the server answers.
var _trying: bool = false


func _init(client: NetClient, local_settings: LocalSettings, persist_session: bool) -> void:
	net = client
	settings = local_settings
	persist = persist_session
	net.session_received.connect(_on_session)
	net.logged_in.connect(func(_name: String, _major: String, _is_new: bool, _look: String) -> void: _trying = false)


func saved_token() -> String:
	return str(settings.value(SECTION, KEY, "")) if persist else ""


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


## The server refused the saved token. It is kept only when the account is merely online elsewhere.
func refused(reason: LoginRules.Refusal) -> void:
	_trying = false
	if reason != LoginRules.Refusal.ALREADY_ONLINE:
		forget()


func forget() -> void:
	if persist and not saved_token().is_empty():
		settings.set_value(SECTION, KEY, "")


func _on_session(token: String) -> void:
	if persist:
		settings.set_value(SECTION, KEY, token)
