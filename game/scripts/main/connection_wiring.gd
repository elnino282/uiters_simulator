class_name ConnectionWiring
extends RefCounted
## What happens when the server cannot be reached or the connection drops (audit 2026-11-24), created by the shell:
## the ConnectionScreen holds the controls (MENU) until the player connects again (Thử lại) or chooses to walk the
## campus without a server (Xem thử trường). Before this the game went on silently after a short notice.
## A connection lost by a player who was logged in and in a room is picked up without asking: the screen says so
## while this connects again (RETRY_DELAYS, about two minutes, so that a short outage or a deploy is ridden out; audit
## NET-08), logs in with what the session logged in with and joins the same room. When any of that fails the player
## gets the ordinary screens: the connection screen, the login screen, the room screen. Thử lại after the last attempt
## picks the session up again the same way. A session another login took over (NET-07) is not picked up: the screen
## says so and waits for Thử lại, so that two tabs of one account never take it from each other by themselves.

## The player chose to go on without a server: nothing is saved.
signal offline_started
## Picking a lost connection up stopped after connecting: the shell opens the login screen (`at_login`) or the room
## screen itself, with `refusal` when the server refused the room.
signal resume_stopped(at_login: bool, refusal: RoomRules.Refusal)

## Seconds before each attempt to connect again: 120 in all (the owner's choice, NET-08). On the Web the browser
## coming back online tries at once.
const RETRY_DELAYS: Array[float] = [1.0, 2.0, 4.0, 8.0, 15.0, 30.0, 30.0, 30.0]
## The server may still list the old connection as logged in until it notices it is gone (a connection the client
## closed on its side, NET-01 and NET-13): the login is tried again every LOGIN_DELAY, for as long as RETRY_DELAYS.
const LOGIN_TRIES := 60
const LOGIN_DELAY := 2.0
## Where an installed app gets the newest build: android/publish.sh uploads every release's APK under this name.
const ANDROID_UPDATE_URL := "https://github.com/elnino282/uiters_simulator/releases/latest/download/uiters-simulator.apk"

var net: NetClient
var screen: ConnectionScreen
var modes: ModeController
## RETRY_DELAYS (tests shorten it).
var delays: Array[float] = RETRY_DELAYS.duplicate()
## Set in an installed app (the shell, on Android): the button of a build older than the server (PD-082) opens this
## download instead of connecting again, which could only fail the same way. The Web build loads its page again.
var update_url: String = "":
	set(value):
		update_url = value
		screen.app_update = not value.is_empty()
## Opens `update_url` (tests count the calls instead).
var open_url: Callable = OS.shell_open
## True while this screen, not the login or room screen, is what holds MENU.
var _holds_menu: bool = false
var _starting: bool = false
## True from a lost connection until the room is joined again or the attempt is given up.
var _resuming: bool = false
var _attempt: int = 0
var _login_tries: int = 0
## True while the next attempt waits for its delay; try_now() starts it at once.
var _waiting: bool = false
## Bumped whenever what is planned changes: a timer set before then does nothing (_later).
var _plan: int = 0
## Web: hears the browser come back online (kept, or the browser's side of it is freed).
var _web_online: JavaScriptObject


func _init(client: NetClient, connection_screen: ConnectionScreen, mode_controller: ModeController) -> void:
	net = client
	screen = connection_screen
	modes = mode_controller
	net.connect_failed.connect(_on_failed)
	net.connection_lost.connect(_on_lost)
	net.connected.connect(_on_connected)
	net.auth_info.connect(_on_auth_info)
	net.login_refused.connect(_on_login_refused)
	net.join_refused.connect(_on_join_refused)
	net.room_joined.connect(_on_room_joined)
	screen.retry_requested.connect(_on_retry)
	screen.offline_requested.connect(_on_offline)
	screen.tree_exiting.connect(_on_screen_exiting)
	if OS.has_feature("web"):
		# Deferred: the browser's event may come while the engine is between frames.
		_web_online = JavaScriptBridge.create_callback(func(_args: Array) -> void: try_now.call_deferred())
		JavaScriptBridge.get_interface("window").addEventListener("online", _web_online)


## True while a lost connection is being picked up: the shell then skips the login and room screens.
func is_resuming() -> bool:
	return _resuming


## Called before the starting level loads, so the first frame already covers the campus.
func show_startup() -> void:
	_starting = true
	_holds_menu = modes.request(ModeController.Mode.MENU)
	screen.show_startup()


func _open(title: String, body: String = "") -> void:
	_starting = false
	# Another overlay may hold the controls (a minigame, a dialogue): the screen still shows above it.
	_holds_menu = modes.request(ModeController.Mode.MENU) or _holds_menu
	screen.open(title, true, net.outdated, body)


func _on_lost() -> void:
	if net.offline:
		return
	if net.taken_over:
		_resuming = false
		_waiting = false
		_plan += 1
		_open(NetClient.TAKEN_OVER_TEXT, ConnectionScreen.TAKEN_OVER_BODY)
		return
	_open(NetClient.LOST_TEXT)
	if net.can_resume():
		_begin_resume()
		_connect_again()


func _begin_resume() -> void:
	_resuming = true
	_attempt = 0
	_login_tries = 0
	_waiting = false
	_plan += 1


## Android Back can leave the shell while a SceneTree timer is still counting down.
func _on_screen_exiting() -> void:
	_starting = false
	_resuming = false
	_waiting = false
	_plan += 1
	if _web_online != null:
		JavaScriptBridge.get_interface("window").removeEventListener("online", _web_online)
		_web_online = null


## An old build (PD-082) is told to load the page again; anything else may try again.
func _on_failed() -> void:
	if net.offline:
		return
	if _resuming and not net.outdated and _attempt < delays.size():
		_connect_again()
		return
	_resuming = false
	_waiting = false
	_open(NetClient.OUTDATED_TEXT if net.outdated else NetClient.FAILED_TEXT)


## Waits the next delay, counting the seconds down on the screen, then connects.
func _connect_again() -> void:
	var delay := delays[_attempt]
	_attempt += 1
	_plan += 1
	_waiting = true
	for second in ceili(delay):
		var left := ceili(delay) - second
		var show_left := func() -> void:
			screen.set_reconnecting(ConnectionScreen.RECONNECT_IN % [left, _attempt, delays.size()])
		if second == 0:
			show_left.call()
		else:
			_later(second, show_left)
	_later(delay, _attempt_now)


func _attempt_now() -> void:
	_plan += 1
	_waiting = false
	screen.set_reconnecting(ConnectionScreen.RECONNECTING % [_attempt, delays.size()])
	net.connect_to(net.server_url)


## The next attempt starts now instead of after its delay (Web: the browser came back online). Nothing while no
## attempt waits.
func try_now() -> void:
	if _resuming and _waiting:
		_attempt_now()


## Calls `action` after `seconds`, unless picking the connection up was given up or planned anew meanwhile.
func _later(seconds: float, action: Callable) -> void:
	var plan := _plan
	screen.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if _resuming and plan == _plan:
			action.call())


## Thử lại connects again; for an old build on the Web it loads the page again, which brings the new build, and in an
## installed app it opens the new build's download (`update_url`). A session that can still be picked up is, as after
## a lost connection: the same room, floor and place.
func _on_retry() -> void:
	if net.outdated and OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.reload()")
		return
	if net.outdated and not update_url.is_empty():
		open_url.call(update_url)
		screen.set_busy(false)
		return
	if net.can_resume():
		_begin_resume()
	net.connect_to(net.server_url)


## Connected: the shell opens the login screen, which holds MENU from here on. While a lost connection is picked up
## the screen stays: the shell calls resume_login() instead of opening the login screen.
func _on_connected() -> void:
	if _resuming:
		screen.set_reconnecting(ConnectionScreen.REJOINING)
		_await_answer()
		return
	if _starting:
		# The protocol handshake completed. Keep the cover until the server sends the login options.
		screen.get_tree().create_timer(NetClient.CONNECT_TIMEOUT).timeout.connect(func() -> void:
			if _starting:
				net.disconnect_from_server()
				_on_failed())
		return
	_holds_menu = false
	screen.close()


## OnlineScreensWiring handles the same signal first, opening login or switching to the saved-session screen.
func _on_auth_info(_dev_login: bool, _client_id: String, _nonce: String) -> void:
	if _starting:
		_starting = false
		_holds_menu = false
		screen.close()


## While resuming, a step the server leaves without an answer (the link died again, or a join over the server's rate)
## closes the connection after SILENCE_SECONDS, which starts the next attempt. The next step or an answer calls it off.
func _await_answer() -> void:
	_plan += 1
	_later(NetClient.SILENCE_SECONDS, net.close_silent)


## The shell's turn at auth_info and logged_in while resuming: log in again, then join the room again. False when
## there is nothing to repeat (the shell then shows its own screen).
func resume_login() -> bool:
	if _resuming and net.resume_login():
		_await_answer()
		return true
	_stop(true)
	return false


func resume_room() -> bool:
	if _resuming and net.resume_room():
		_await_answer()
		return true
	_stop(false)
	return false


func _on_login_refused(reason: LoginRules.Refusal) -> void:
	if not _resuming or reason == LoginRules.Refusal.BANNED:  # stand_down() follows
		return
	_login_tries += 1
	if reason == LoginRules.Refusal.ALREADY_ONLINE and _login_tries < LOGIN_TRIES:
		_plan += 1
		screen.set_reconnecting(ConnectionScreen.PREVIOUS_SESSION)
		_later(LOGIN_DELAY, resume_login)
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


## The account is locked: nothing is picked up any more, and LockedScreen takes over from this one.
func stand_down() -> void:
	_starting = false
	_resuming = false
	_waiting = false
	_holds_menu = false
	_plan += 1
	screen.close()


func _on_offline() -> void:
	_resuming = false
	net.go_offline()
	screen.close()
	if _holds_menu:
		_holds_menu = false
		modes.release(ModeController.Mode.MENU)
	offline_started.emit()
