extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/connection_wiring_test.gd
## Audit NET-08: ConnectionWiring picks a lost connection up for about two minutes (RETRY_DELAYS), counting down to the
## next attempt; the browser coming back online tries at once; Thử lại after the last attempt picks the session up
## again; a login refused because the server still lists the old connection (ALREADY_ONLINE) is tried again for as long
## instead of ending at the login screen. A step the server never answers closes the connection. A session another login took over (NET-07) is not picked up: the screen says
## so and only Thử lại connects. A build older than the server (PD-082) opens the new build's download in an installed
## app instead of connecting again. A stand-in NetClient counts what it is asked to do.

const SCREEN := "res://scenes/ui/connection_screen.tscn"


## Connects and logs in nowhere: counts the calls.
class CountingNet extends NetClient:
	var connects: int = 0
	var logins: int = 0
	var joins: int = 0
	var closed: int = 0

	func connect_to(_url: String) -> Error:
		connects += 1
		return OK

	func resume_login() -> bool:
		logins += 1
		return true

	func resume_room() -> bool:
		joins += 1
		return true

	func close_silent() -> void:
		closed += 1


var _net: CountingNet
var _screen: ConnectionScreen
var _wiring: ConnectionWiring


func run_tests() -> void:
	await _test_startup()
	await _test_schedule()
	await _test_countdown()
	await _test_leaving_during_countdown()
	await _test_try_now()
	await _test_previous_session()
	await _test_no_answer()
	await _test_taken_over()
	await _test_outdated()


## A session that logged in and joined a room, and a fresh wiring for it.
func _setup() -> void:
	_net = CountingNet.new()
	_net._last_login = [NetLobby.LOGIN_DEV, "Minh Khoa"]
	_net._last_room = ["Minh Khoa", ""]
	_screen = (load(SCREEN) as PackedScene).instantiate() as ConnectionScreen
	root.add_child(_screen)
	await ticks(1)
	_wiring = ConnectionWiring.new(_net, _screen, ModeController.new())


func _teardown() -> void:
	_wiring.give_up()  # its timers outlive the stand-in
	_wiring = null
	_screen.free()
	_net.free()
	await ticks(1)


func _test_startup() -> void:
	await _setup()
	_wiring.show_startup()
	_net.connected.emit()
	check(_screen.visible and (_screen.get_node("Startup") as Label).visible, "The startup cover outlasts the protocol handshake")
	_net.auth_info.emit(true, "", "")
	check(not _screen.visible and _wiring.modes.current() == ModeController.Mode.MENU, "Login takes over the startup cover and keeps control")
	await _teardown()

	await _setup()
	_wiring.show_startup()
	_net.connected.emit()
	_wiring.show_waiting(LoginScreen.WAITING)
	_net.auth_info.emit(false, "client-id", "nonce")
	check(_screen.visible and _screen.title_text() == LoginScreen.WAITING, "Saved sign-in replaces startup without exposing the campus")
	await _teardown()


func _test_schedule() -> void:
	await _setup()
	var delays := ConnectionWiring.RETRY_DELAYS
	_wiring._on_lost()
	var waited := 0.0
	var attempts := 0
	var counted := true
	while _wiring.is_resuming() and attempts < 20:
		counted = counted and _screen.status_text() == ConnectionScreen.RECONNECT_IN % [ceili(delays[attempts]), attempts + 1, delays.size()]
		waited += delays[attempts]
		attempts += 1
		_wiring._on_failed()
	check(counted, "Each wait shows the seconds to the next attempt and its number")
	check(waited >= 90.0, "Failed attempts go on for at least 90 s of waiting (%.0f s)" % waited)
	check_eq(attempts, 8, "in eight attempts")
	check(_screen.title_text() == NetClient.FAILED_TEXT and not (_screen.get_node("%Retry") as Button).disabled,
			"After the last one the screen says the server cannot be reached and Thử lại is the player's")
	var before := _net.connects
	(_screen.get_node("%Retry") as Button).pressed.emit()
	check(_wiring.is_resuming() and _net.connects == before + 1, "Thử lại connects and picks the session up again")
	_wiring._on_failed()
	check(_wiring.is_resuming() and _screen.status_text() == ConnectionScreen.RECONNECT_IN % [1, 1, delays.size()],
			"and when that fails, the schedule starts over (%s)" % _screen.status_text())
	await _teardown()


func _test_countdown() -> void:
	await _setup()
	_wiring.delays = [2.0]
	_wiring._on_lost()
	check_eq(_screen.status_text(), ConnectionScreen.RECONNECT_IN % [2, 1, 1], "The countdown starts at the delay")
	await ticks(70)
	check_eq(_screen.status_text(), ConnectionScreen.RECONNECT_IN % [1, 1, 1], "and counts down each second")
	check_eq(_net.connects, 0, "Nothing connects before the delay")
	await ticks(70)
	check_eq(_net.connects, 1, "The delay over, it connects")
	check_eq(_screen.status_text(), ConnectionScreen.RECONNECTING % [1, 1], "and says so")
	await _teardown()


func _test_leaving_during_countdown() -> void:
	await _setup()
	_wiring.delays = [0.1]
	_wiring._on_lost()
	check(_wiring.is_resuming(), "Automatic retry is waiting before Back leaves the shell")
	_screen.free()
	_wiring.try_now()
	await ticks(10)
	check(not _wiring.is_resuming() and _net.connects == 0, "Leaving the shell cancels pending reconnect callbacks")
	_wiring = null
	_net.free()


func _test_try_now() -> void:
	await _setup()
	_wiring.try_now()
	check_eq(_net.connects, 0, "Online again with nothing lost: nothing happens")
	_wiring._on_lost()
	_wiring.try_now()
	check_eq(_net.connects, 1, "Online again during a wait: the attempt starts at once")
	check_eq(_screen.status_text(), ConnectionScreen.RECONNECTING % [1, ConnectionWiring.RETRY_DELAYS.size()], "and says so")
	_wiring.try_now()
	check_eq(_net.connects, 1, "An attempt under way is not started twice")
	await ticks(90)
	check(_net.connects == 1 and _screen.status_text() == ConnectionScreen.RECONNECTING % [1, ConnectionWiring.RETRY_DELAYS.size()],
			"The timer of the wait it replaced does nothing (%s)" % _screen.status_text())
	await _teardown()


func _test_previous_session() -> void:
	check(ConnectionWiring.LOGIN_TRIES * ConnectionWiring.LOGIN_DELAY >= 120.0, "The login is tried again for as long as the schedule")
	await _setup()
	var stopped := record(_wiring.resume_stopped)
	_wiring._on_lost()
	_wiring._on_connected()
	check_eq(_screen.status_text(), ConnectionScreen.REJOINING, "Connected again: it goes back into the room")
	for i in int(60.0 / ConnectionWiring.LOGIN_DELAY):
		_wiring._on_login_refused(LoginRules.Refusal.ALREADY_ONLINE)
	check(_wiring.is_resuming() and stopped.is_empty(), "ALREADY_ONLINE for 60 s: still picking the session up")
	check_eq(_screen.status_text(), ConnectionScreen.PREVIOUS_SESSION, "and the screen says the old session is not closed yet")
	check(_screen.visible and text_width(ConnectionScreen.PREVIOUS_SESSION) <= 272.0, "on one row")
	var logins := _net.logins
	await ticks(int(ConnectionWiring.LOGIN_DELAY * 60.0) + 10)
	check_eq(_net.logins, logins + 1, "The login is tried again once, after LOGIN_DELAY")
	for i in ConnectionWiring.LOGIN_TRIES:
		_wiring._on_login_refused(LoginRules.Refusal.ALREADY_ONLINE)
	check(not _wiring.is_resuming() and stopped.size() == 1 and bool(stopped[0][0]), "After LOGIN_TRIES the login screen takes over")
	await _teardown()

	await _setup()
	stopped = record(_wiring.resume_stopped)
	_wiring._on_lost()
	_wiring._on_connected()
	_wiring._on_login_refused(LoginRules.Refusal.NO_DATABASE)
	check(not _wiring.is_resuming() and stopped.size() == 1, "Any other refusal ends at the login screen at once")
	await _teardown()

	# A locked account (OPS-02) has its own screen: no login screen, and nothing goes on underneath.
	await _setup()
	stopped = record(_wiring.resume_stopped)
	_wiring._on_lost()
	_wiring._on_connected()
	_wiring._on_login_refused(LoginRules.Refusal.BANNED)
	_wiring.stand_down()
	check(not _wiring.is_resuming() and stopped.is_empty() and not _wiring.screen.visible, "A lock opens no login screen and leaves nothing to pick up")
	await _teardown()


## The link dies again, or the server drops the join, at any step after the connection opened: the connection is closed,
## which is heard as lost and tried again. Each step has SILENCE_SECONDS of its own.
func _test_no_answer() -> void:
	var steps: Array[Callable] = [func() -> void: _wiring._on_connected(), func() -> void: _wiring.resume_login(),
			func() -> void: _wiring.resume_room()]
	var silence := int(NetClient.SILENCE_SECONDS * 60.0)
	for count in range(1, 4):
		await _setup()
		_wiring._on_lost()
		for step in count:
			await ticks(silence - 60)
			steps[step].call()
		check_eq(_net.closed, 0, "Answered in time, %d step(s) go on" % count)
		await ticks(silence + 10)
		check_eq(_net.closed, 1, "Step %d without an answer: the connection is closed" % count)
		await _teardown()
	await _setup()
	_wiring._on_lost()
	for step in steps:
		step.call()
	_net.room_joined.emit("UIT")
	await ticks(silence + 10)
	check(_net.closed == 0 and not _wiring.is_resuming(), "Back in the room: nothing is closed")
	await _teardown()


## NET-07: the connection of a session another window took over closes: nothing connects by itself, neither the
## schedule nor the browser coming back online; Thử lại picks the session up (and takes it back).
func _test_taken_over() -> void:
	await _setup()
	_wiring.delays = [1.0]
	_net.taken_over = true
	_wiring._on_lost()
	check(not _wiring.is_resuming() and _screen.visible and _screen.title_text() == NetClient.TAKEN_OVER_TEXT,
			"The screen says the account came in elsewhere (%s)" % _screen.title_text())
	check(not (_screen.get_node("%Retry") as Button).disabled and _screen.status_text().is_empty(),
			"and Thử lại is the player's, with no countdown")
	check_eq((_screen.get_node("%Body") as Label).text, ConnectionScreen.TAKEN_OVER_BODY, "It says Thử lại plays here")
	_wiring.try_now()
	await ticks(90)
	check_eq(_net.connects, 0, "Nothing connects by itself, online again or not")
	(_screen.get_node("%Retry") as Button).pressed.emit()
	check(_wiring.is_resuming() and _net.connects == 1, "Thử lại connects and picks the session up")
	await _teardown()

	await _setup()
	_wiring._on_lost()
	_wiring._on_connected()
	_net.taken_over = true
	_wiring._on_lost()
	await ticks(90)
	check(not _wiring.is_resuming() and _net.connects == 0 and _screen.title_text() == NetClient.TAKEN_OVER_TEXT,
			"Taken over while picking the session up: it stops there too")
	await _teardown()



## PD-082: a build older than the server. Without a download (a desktop build; the Web build loads its page again,
## which a headless run cannot do) the button connects again. An installed app (update_url, which the shell sets on
## Android) is told to download the new build, and its button opens the download instead of connecting.
func _test_outdated() -> void:
	await _setup()
	var retry := _screen.get_node("%Retry") as Button
	var body := _screen.get_node("%Body") as Label
	var opened: Array[String] = []
	_wiring.open_url = func(url: String) -> void: opened.append(url)
	_net.outdated = true
	_wiring._on_failed()
	check(_screen.title_text() == NetClient.OUTDATED_TEXT and retry.text == ConnectionScreen.RELOAD
			and body.text == ConnectionScreen.RELOAD_BODY, "An old build is told to load the game again (%s)" % retry.text)
	retry.pressed.emit()
	check(opened.is_empty() and _net.connects == 1, "and without a download its button connects again")

	_wiring.update_url = ConnectionWiring.ANDROID_UPDATE_URL
	_wiring._on_failed()
	check(_screen.title_text() == NetClient.OUTDATED_TEXT and retry.text == ConnectionScreen.UPDATE
			and body.text == ConnectionScreen.UPDATE_BODY, "An installed app is told to download the new build (%s)" % retry.text)
	retry.pressed.emit()
	check(opened.size() == 1 and opened[0] == ConnectionWiring.ANDROID_UPDATE_URL, "Tải bản mới opens the download (%s)" % [opened])
	check_eq(_net.connects, 1, "without connecting again")
	check(not retry.disabled and _screen.status_text().is_empty(), "and the button stays the player's")
	check(ConnectionWiring.ANDROID_UPDATE_URL.begins_with("https://github.com/elnino282/uiters_simulator/releases/latest/download/"),
			"The download is the newest release's APK")

	_net.outdated = false
	_wiring._on_failed()
	check(retry.text == ConnectionScreen.RETRY and body.text == ConnectionScreen.BODY,
			"A server that cannot be reached still offers Thử lại in the app")
	retry.pressed.emit()
	check(opened.size() == 1 and _net.connects == 2, "which connects")
	await _teardown()
