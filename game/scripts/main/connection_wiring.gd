class_name ConnectionWiring
extends RefCounted
## What happens when the server cannot be reached or the connection drops (audit 2026-11-24), created by the shell:
## the ConnectionScreen holds the controls (MENU) until the player connects again (Thử lại) or chooses to walk the
## campus without a server (Xem thử trường). Before this the game went on silently after a short notice.
## A connection lost by a player who was logged in and in a room is picked up without asking: the screen says so
## while this connects again (RETRY_DELAYS), logs in with what the session logged in with and joins the same room.
## When any of that fails the player gets the ordinary screens: the connection screen, the login screen, the room
## screen.

## The player chose to go on without a server: nothing is saved.
signal offline_started
## Picking a lost connection up stopped after connecting: the shell opens the login screen (`at_login`) or the room
## screen itself, with `refusal` when the server refused the room.
signal resume_stopped(at_login: bool, refusal: RoomRules.Refusal)

## Seconds before each attempt to connect again.
const RETRY_DELAYS: Array[float] = [1.0, 2.0, 4.0, 8.0]
## The server may still hold the old connection as logged in for a moment: the login is tried again this often.
const LOGIN_TRIES := 5
const LOGIN_DELAY := 2.0

var net: NetClient
var screen: ConnectionScreen
var modes: ModeController
## True while this screen, not the login or room screen, is what holds MENU.
var _holds_menu: bool = false
## True from a lost connection until the room is joined again or the attempt is given up.
var _resuming: bool = false
var _attempt: int = 0
var _login_tries: int = 0


func _init(client: NetClient, connection_screen: ConnectionScreen, mode_controller: ModeController) -> void:
	net = client
	screen = connection_screen
	modes = mode_controller
	net.connect_failed.connect(_on_failed)
	net.connection_lost.connect(_on_lost)
	net.connected.connect(_on_connected)
	net.login_refused.connect(_on_login_refused)
	net.join_refused.connect(_on_join_refused)
	net.room_joined.connect(_on_room_joined)
	screen.retry_requested.connect(_on_retry)
	screen.offline_requested.connect(_on_offline)


## True while a lost connection is being picked up: the shell then skips the login and room screens.
func is_resuming() -> bool:
	return _resuming


func _open(title: String) -> void:
	# Another overlay may hold the controls (a minigame, a dialogue): the screen still shows above it.
	_holds_menu = modes.request(ModeController.Mode.MENU) or _holds_menu
	screen.open(title, true, net.outdated)


func _on_lost() -> void:
	if net.offline:
		return
	_open(NetClient.LOST_TEXT)
	if net.can_resume():
		_resuming = true
		_attempt = 0
		_login_tries = 0
		_connect_again()


## An old build (PD-082) is told to load the page again; anything else may try again.
func _on_failed() -> void:
	if net.offline:
		return
	if _resuming and not net.outdated and _attempt < RETRY_DELAYS.size():
		_connect_again()
		return
	_resuming = false
	_open(NetClient.OUTDATED_TEXT if net.outdated else NetClient.FAILED_TEXT)


func _connect_again() -> void:
	var delay := RETRY_DELAYS[_attempt]
	_attempt += 1
	screen.set_reconnecting(ConnectionScreen.RECONNECTING % [_attempt, RETRY_DELAYS.size()])
	_later(delay, func() -> void: net.connect_to(net.server_url))


## Calls `action` after `seconds`, unless picking the connection up was given up meanwhile.
func _later(seconds: float, action: Callable) -> void:
	screen.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if _resuming:
			action.call())


## Thử lại connects again; for an old build on the Web it loads the page again, which brings the new build.
func _on_retry() -> void:
	if net.outdated and OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.reload()")
		return
	net.connect_to(net.server_url)


## Connected: the shell opens the login screen, which holds MENU from here on. While a lost connection is picked up
## the screen stays: the shell calls resume_login() instead of opening the login screen.
func _on_connected() -> void:
	if _resuming:
		screen.set_reconnecting(ConnectionScreen.REJOINING)
		return
	_holds_menu = false
	screen.close()


## The shell's turn at auth_info and logged_in while resuming: log in again, then join the room again. False when
## there is nothing to repeat (the shell then shows its own screen).
func resume_login() -> bool:
	if _resuming and net.resume_login():
		return true
	_stop(true)
	return false


func resume_room() -> bool:
	if _resuming and net.resume_room():
		return true
	_stop(false)
	return false


func _on_login_refused(reason: LoginRules.Refusal) -> void:
	if not _resuming:
		return
	_login_tries += 1
	if reason == LoginRules.Refusal.ALREADY_ONLINE and _login_tries < LOGIN_TRIES:
		_later(LOGIN_DELAY, func() -> void: net.resume_login())
		return
	_stop(true)


func _on_join_refused(reason: RoomRules.Refusal) -> void:
	if _resuming:
		_stop(false, reason)


func _on_room_joined(_code: String) -> void:
	if not _resuming:
		return
	_resuming = false
	_holds_menu = false
	screen.close()


## Gives up picking the connection up after it connected: the player goes on from the login or the room screen, which
## holds MENU from here on.
func _stop(at_login: bool, refusal: RoomRules.Refusal = RoomRules.Refusal.NONE) -> void:
	if not _resuming:
		return
	_resuming = false
	_holds_menu = false
	screen.close()
	resume_stopped.emit(at_login, refusal)


## A saved session logs in (PD-088): the screen says so while the server answers (UI-02), and holds the controls so that
## Xem thử trường gives them back. Not while a lost connection is picked up, which has the screen already.
func show_waiting(title: String) -> void:
	if _resuming:
		return
	_open(title)
	screen.set_busy(true)


## The saved session got no answer in time: Thử lại connects again, Xem thử trường goes on without a server.
func show_no_answer(text: String) -> void:
	if not _resuming and screen.visible:
		screen.show_no_answer(text)


## The saved session was answered: the login or the room screen takes over the controls.
func close_waiting() -> void:
	if _resuming or not screen.visible:
		return
	_holds_menu = false
	screen.close()


## The shell found that the session cannot go straight back into its room (an account without a character): its
## own screen takes over.
func give_up() -> void:
	if _resuming:
		_resuming = false
		_holds_menu = false
		screen.close()


func _on_offline() -> void:
	_resuming = false
	net.go_offline()
	screen.close()
	if _holds_menu:
		_holds_menu = false
		modes.release(ModeController.Mode.MENU)
	offline_started.emit()
