class_name OnlineScreensWiring
extends RefCounted
## The online screens before and between rooms (G3, PD-088), created by the shell. Once the client connects the login
## screen holds the controls (MENU), unless a saved session or a lost connection being picked up logs in by itself;
## the room screen follows until a room is joined. Đăng xuất (room screen, Cài đặt) ends the session and goes to the
## title screen; Đổi phòng (Cài đặt) opens the room screen over the game, with Quay lại. The shell keeps the account's
## look and the character creator, and goes on through enter() or enter_first_room().
## Fewer presses into the game (ONB-02, owner 2026-12-11): a new account goes from the character creator straight into
## the shared room, and a remembered login straight back into its last room (SessionWiring.last_room); a refused join
## opens the room screen with the reason, and so does one with no answer within ANSWER_SECONDS (UI-02), so the player
## can try again. Any other login opens the room screen.

## How long a join without the room screen waits for the server's answer before the room screen opens.
const ANSWER_SECONDS := 15.0
const NO_ANSWER := "Máy chủ chưa trả lời. Thử lại?"

var net: NetClient
var session: SessionWiring
var login_screen: LoginScreen
var room_screen: RoomScreen
var modes: ModeController
var settings_path: String
## Closes the Esc menu (MenuWiring, set by the shell once it exists).
var menu: MenuWiring
## Picks a lost connection up (set by the shell through bind_connection()).
var connection: ConnectionWiring
## Whether the player is in a room: () -> bool.
var in_room: Callable
## Updates the bottom HUD after the room screen opens or closes over the game: () -> void.
var refresh_hud: Callable
## Where Đăng xuất goes; tests clear it to stay in the shell.
var logout_scene: String = PauseMenu.TITLE_SCENE
## The account's display name: the room screen opens with it and a join or a new room sends it.
var display_name: String = ""
## ANSWER_SECONDS; tests shorten it.
var answer_seconds: float = ANSWER_SECONDS
## The server's last auth_info, [dev_login, client_id]: the login screen opens with it when a resume stops.
var _auth_info: Array = []
## Off: every login opens the room screen (tests that choose their rooms).
var quick_join := true
## True while the room screen is open over a room the player is still in (Đổi phòng).
var _switching_room := false
## True from a join without the room screen until the server answers it.
var _quick_joining := false
## Counts joins without the room screen, so a stale timer does nothing.
var _quick_join_id: int = 0
## Why the server refused the login while a lost connection was picked up (a ban that ended the session, OPS-02): the
## login screen says it when it takes over.
var _resume_refusal := LoginRules.Refusal.NONE


func _init(client: NetClient, session_wiring: SessionWiring, login: LoginScreen, rooms: RoomScreen,
		mode_controller: ModeController, local_settings_path: String) -> void:
	net = client
	session = session_wiring
	login_screen = login
	room_screen = rooms
	modes = mode_controller
	settings_path = local_settings_path
	net.auth_info.connect(_on_auth_info)
	net.login_refused.connect(_on_login_refused)
	login_screen.dev_login_requested.connect(net.login_dev)
	login_screen.token_received.connect(net.login_google)
	net.room_info.connect(room_screen.set_room_info)
	net.join_refused.connect(room_screen.show_refusal)
	net.join_refused.connect(_on_join_refused)
	net.room_joined.connect(func(code: String) -> void:
		_switching_room = false
		_quick_joining = false
		_resume_refusal = LoginRules.Refusal.NONE
		session.remember_room(code))
	net.disconnected.connect(func() -> void:
		_switching_room = false
		_quick_joining = false)
	room_screen.join_requested.connect(_on_join_requested)
	room_screen.create_requested.connect(_on_create_requested)
	room_screen.logout_requested.connect(logout)
	room_screen.back_requested.connect(close_room_switch)


func bind_connection(wiring: ConnectionWiring) -> void:
	connection = wiring
	connection.resume_stopped.connect(_on_resume_stopped)


func open_rooms(name: String) -> void:
	room_screen.open(name)
	net.request_rooms()


## After a login of an account that has its look: back into the remembered login's last room, else the room screen.
func enter(name: String) -> void:
	var code := session.last_room() if quick_join else ""
	if code.is_empty():
		open_rooms(name)
	else:
		_join_now(name, code)


## After the character creator of a new account: the shared room, without the room screen.
func enter_first_room(name: String) -> void:
	if quick_join:
		_join_now(name, RoomRules.PUBLIC_CODE)
	else:
		open_rooms(name)


func _join_now(name: String, code: String) -> void:
	_quick_joining = true
	_quick_join_id += 1
	var id := _quick_join_id
	room_screen.get_tree().create_timer(answer_seconds).timeout.connect(func() -> void:
		if id == _quick_join_id and _quick_joining:
			_on_quick_join_no_answer())
	_on_join_requested(name, code)


## A join without the room screen got no answer in time: the room screen opens with the message and its buttons, so
## the player is never left without one. An answer that comes later still counts (the shell closes the screen).
func _on_quick_join_no_answer() -> void:
	_quick_joining = false
	open_rooms(display_name)
	room_screen.show_no_answer(NO_ANSWER)


## A join without the room screen was refused (a private room closed meanwhile, a full room): the room screen says why.
func _on_join_refused(reason: RoomRules.Refusal) -> void:
	if not _quick_joining:
		return
	_quick_joining = false
	open_rooms(display_name)
	room_screen.show_refusal(reason)


## Đăng xuất (Cài đặt or the room screen): the session ends on the server and on this device (PD-088), then the title
## screen (there is no local save, PD-048). The server closes the connection; after LOGOUT_WAIT this closes it anyway.
func logout() -> void:
	await _leave_for_good(net.logout)


## Xóa tài khoản (Cài đặt, PD-100): the server erases the account, then as a logout.
func delete_account() -> void:
	await _leave_for_good(net.delete_account)


func _leave_for_good(ask_server: Callable) -> void:
	menu.close()
	session.forget()
	GoogleSignInWeb.sign_out()
	if session.android != null:
		session.android.sign_out()
	ask_server.call()
	var tree := room_screen.get_tree()
	var deadline := Time.get_ticks_msec() + int(SessionWiring.LOGOUT_WAIT * 1000.0)
	while net.is_online() and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	net.disconnect_from_server()
	if not logout_scene.is_empty():
		tree.change_scene_to_file(logout_scene)


## Đổi phòng in Cài đặt: the room screen over the game; the player stays in its room until it joins another one.
func switch_room() -> void:
	menu.close()
	if not in_room.call() or not modes.request(ModeController.Mode.MENU):
		return
	_switching_room = true
	room_screen.open(display_name, true)
	net.request_rooms()
	refresh_hud.call()


func is_switching_room() -> bool:
	return _switching_room


## Quay lại on the room screen opened by Đổi phòng (the button, or Android's Back). Not while a join is waiting for the
## server's answer: the player stays on the screen until the new room or the refusal comes.
func close_room_switch() -> void:
	if not _switching_room or room_screen.is_busy():
		return
	_switching_room = false
	room_screen.close()
	modes.release(ModeController.Mode.MENU)
	refresh_hud.call()


func _on_auth_info(dev_login: bool, client_id: String) -> void:
	_auth_info = [dev_login, client_id]
	# A lost connection being picked up logs in by itself (ConnectionWiring); so does a saved session (PD-088).
	if connection != null and connection.is_resuming() and connection.resume_login():
		return
	if session.try_saved():
		return
	login_screen.open(dev_login, client_id, LocalSettings.new(settings_path).display_name())


## A refused saved session is forgotten and the login screen opens; only a reason worth telling is shown there.
func _on_login_refused(reason: LoginRules.Refusal) -> void:
	if session.is_trying():
		session.refused(reason)
		if _auth_info.size() == 2:
			login_screen.open(_auth_info[0], _auth_info[1], LocalSettings.new(settings_path).display_name())
		if reason != LoginRules.Refusal.SESSION_EXPIRED:
			login_screen.show_refusal(reason)
		return
	if connection != null and connection.is_resuming():
		_resume_refusal = reason
	login_screen.show_refusal(reason)


## Picking a lost connection up stopped: the player goes on from the login screen or the room screen.
func _on_resume_stopped(at_login: bool, refusal: RoomRules.Refusal) -> void:
	var login_refusal := _resume_refusal
	_resume_refusal = LoginRules.Refusal.NONE
	if at_login and _auth_info.size() == 2:
		login_screen.open(_auth_info[0], _auth_info[1], LocalSettings.new(settings_path).display_name())
		# Opening clears the line: say why the server refused the login (as for a saved session).
		if login_refusal not in [LoginRules.Refusal.NONE, LoginRules.Refusal.SESSION_EXPIRED]:
			login_screen.show_refusal(login_refusal)
	elif not at_login:
		open_rooms(display_name)
		# Opening clears the line: say again why the room was refused.
		if refusal != RoomRules.Refusal.NONE:
			room_screen.show_refusal(refusal)


func _on_join_requested(name: String, code: String) -> void:
	LocalSettings.new(settings_path).set_display_name(name)
	display_name = name
	net.join(name, code)


func _on_create_requested(name: String, listed: bool) -> void:
	LocalSettings.new(settings_path).set_display_name(name)
	display_name = name
	net.create_room(name, listed)
