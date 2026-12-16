class_name MatchLobbyWiring
extends RefCounted
## PD-115. One code box and invitation inbox for every sport. After seating,
## the selected game's start message takes control from this lobby.
signal invitation(data: Dictionary)
signal revoked(code: String)
signal notice(text: String)
signal back_to_court(game: String, court: StringName)

const A = NetMatchLobby.Action
var screen: MatchLobby
var settings: LocalSettings
var _net: NetClient
var _host: Control
var _modes: ModeController
var _wire: NetMatchLobby
var _game := NetMatchLobby.PP
var _court: StringName
var _busy := false
var _result: VersusResult
var _can_vote := false


func _init(net: NetClient, host: Control, modes: ModeController) -> void:
	_net = net
	_host = host
	_modes = modes
	net.room_joined.connect(_bind)
	net.disconnected.connect(_lost)
	modes.mode_changed.connect(func(_mode: ModeController.Mode) -> void: _report_busy.call_deferred())


func _bind(_code: String) -> void:
	_wire = _net.lobby.get_node("Matches") as NetMatchLobby
	if not _wire.received.is_connected(_receive):
		_wire.received.connect(_receive)
	if not _net.friends.friends_received.is_connected(_friends):
		_net.friends.friends_received.connect(_friends)
	_busy = false
	_report_busy.call_deferred()


func _report_busy() -> void:
	var busy := _modes.current() == ModeController.Mode.MINIGAME and screen == null
	if _wire != null and busy != _busy:
		_busy = busy
		request(A.BUSY, "", int(busy))


func _lost() -> void:
	_wire = null
	_remove()
	_stop_vote()


func request(action: A, value: String = "", target: int = 0) -> void:
	if _wire != null and _net.is_online() and _net.room != null:
		_wire.request(action, value, target, _game)


func decline(code: String) -> void:
	request(A.DECLINE, code)


## The code page; `code` is an accepted invitation's, `link_code` a shared link's. Both take the seat at once; when the
## server refuses, the page stays with the reason, and a link's code is filled in to try again.
func join_from_menu(code: String = "", link_code: String = "") -> void:
	open(NetMatchLobby.PP, &"", link_code)
	if screen == null or (code.is_empty() and link_code.is_empty()):
		return
	screen.message("Đang vào phòng…")
	if code.is_empty():
		request(A.JOIN, link_code)
	else:
		request(A.ACCEPT, code)


func open(game: String, court: StringName, suggested: String = "") -> void:
	if _wire == null or not _net.is_online() or _net.room == null:
		notice.emit("Hãy vào phòng online để chơi")
		return
	if screen != null or not _modes.is_exploring() or not _modes.request(ModeController.Mode.MINIGAME):
		return
	_game = game
	_court = court
	screen = MatchLobby.new()
	screen.game = game
	screen.court = court
	screen.suggested = suggested
	if OS.has_feature("web"):
		screen.share_base = str(JavaScriptBridge.eval("location.origin + location.pathname", true))
	elif _net.server_url.begins_with("wss://") and _net.server_url.ends_with(NetConfig.SAME_ORIGIN_PATH):
		screen.share_base = "https://" + _net.server_url.trim_prefix("wss://").trim_suffix(NetConfig.SAME_ORIGIN_PATH) + "/"
	screen.set_touch_enabled(TouchSettings.is_enabled(settings))
	screen.requested.connect(request)
	screen.back_requested.connect(_back)
	screen.friends_requested.connect(_net.friends.request_list)
	_host.add_child(screen)


func _friends(data: Dictionary) -> void:
	if screen != null:
		screen.show_friends(data)


func _remove() -> void:
	if screen != null:
		_host.remove_child(screen)
		screen.queue_free()
		screen = null
		_modes.release(ModeController.Mode.MINIGAME)


func _back() -> void:
	if not screen.state.is_empty():
		request(A.LEAVE)
	_return()


func _return() -> void:
	_remove()
	if not _court.is_empty():
		back_to_court.emit(_game, _court)


func _receive(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"invite":
			invitation.emit(data)
		&"revoke":
			revoked.emit(data.code)
		&"invite_status":
			if screen != null:
				screen.show_invite_status(data)
		&"board":
			if screen != null:
				screen.show_board(data)
		&"notice":
			if screen != null:
				screen.message(data.text)
			elif is_instance_valid(_result) and _can_vote:
				(_result.get_node("%Unrated") as Label).text = data.text
				(_result.get_node("%Unrated") as Label).show()
			else:
				notice.emit(data.text)
		&"closed":
			_stop_vote()
			if screen != null and not screen.state.is_empty():
				_return()
			notice.emit(data.text)
		&"lobby":
			if screen == null:
				request(A.LEAVE)
				return
			screen.show_lobby(data)
		&"end":
			ended(data)


## A start may cross a leave in transit. Only a held seat can reopen a closed game.
func accept_start(info: Dictionary) -> bool:
	var seated := screen != null and not screen.state.is_empty()
	var rematch := _can_vote and is_instance_valid(_result)
	if not seated and not rematch and not info.get("resumed", false):
		return false
	_result = null
	_can_vote = false
	_remove()
	return true


## The result can appear later than the last snapshot (celebrations).
func ended(data: Dictionary) -> void:
	_can_vote = bool(data.get("rematch", false))


func result(view: VersusResult, data: Dictionary) -> void:
	_result = view
	if data.rated:
		if data.saved:
			view.show_elo(data.elo_before, data.elo_after, data.board)
		else:
			view.show_unsaved()
	else:
		(view.get_node("%Unrated") as Label).text = "Giao hữu · Không tính Elo" if data.saved else "Máy chủ chưa lưu được trận này"
	(view.get_node("%Rematch") as Button).disabled = not _can_vote
	view.rematch_requested.connect(_vote)
	view.tree_exiting.connect(_leave_result.bind(view), CONNECT_ONE_SHOT)
	if _can_vote:
		view.focus_default()
	else:
		(view.get_node("%Leave") as Button).grab_focus()


func _vote() -> void:
	if _can_vote:
		request(A.REMATCH)


func _stop_vote() -> void:
	_can_vote = false
	if is_instance_valid(_result):
		(_result.get_node("%Rematch") as Button).disabled = true
		(_result.get_node("%Leave") as Button).grab_focus()


func _leave_result(view: VersusResult) -> void:
	if _result == view:
		if _can_vote:
			request(A.LEAVE)
		_result = null
		_can_vote = false
