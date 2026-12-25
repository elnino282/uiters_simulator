class_name MatchLobbyWiring
extends RefCounted
## PD-115. One code box and invitation inbox for every sport. After seating,
## the selected game's start message takes control from this lobby.
## The seat outlives the page (PX-26): while the other player is away, or nobody has come yet (PX-28), this one may play
## the computer, and a player who dropped gets the seat back with the room. `_seat` is the state then; the page opens again as soon as the
## player is free, and when the other one is back the game against the computer ends for it.
signal invitation(data: Dictionary)
signal revoked(code: String)
signal notice(text: String)
signal back_to_court(game: String, court: StringName)
## This player has a seat at the table of `code`: a link to it has done its work.
signal seated(code: String)
## The other player is away or still to come: a game against the computer at `court` meanwhile; and that game must end now.
signal wait_game_requested(game: String, court: StringName)
signal wait_game_over
## The shared link's table is gone; it was `host_name`'s.
signal host_gone(host_name: String, game: String)

const A = NetMatchLobby.Action
## The hidden tab's title when the other player is there.
const CALL_FORMAT := "● %s đang chờ bạn · UITERS"
const MEANWHILE := "Phòng vẫn mở. Có người vào thì trận với máy dừng lại, không tính thua."
const ARRIVED := "%s đã vào phòng. Trận với máy dừng ở đây, không tính thua."
var screen: MatchLobby
var settings: LocalSettings
var _net: NetClient
var _host: Control
var _modes: ModeController
var _wire: NetMatchLobby
var team := false
var _game := NetMatchLobby.PP
var _court: StringName
var _busy := false
var _result: VersusResult
var _can_vote := false
## The table's state while its page is not on show ({}: no seat, or the page shows it).
var _seat: Dictionary = {}


func _init(net: NetClient, host: Control, modes: ModeController) -> void:
	_net = net
	_host = host
	_modes = modes
	net.room_joined.connect(_bind)
	net.disconnected.connect(_lost)
	net.tab_hidden.connect(_on_tab_hidden)
	modes.mode_changed.connect(func(_mode: ModeController.Mode) -> void:
		_report_busy.call_deferred()
		_show_seat.call_deferred())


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
	_seat = {}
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


func open(game: String, court: StringName, suggested: String = "", local: bool = false, five_a_side: bool = false) -> void:
	if _wire == null or not _net.is_online() or _net.room == null:
		notice.emit("Hãy vào phòng online để chơi")
		return
	if not _seat.is_empty():
		_show_seat()
		return
	if screen != null or not _modes.is_exploring() or not _modes.request(ModeController.Mode.MINIGAME):
		return
	_game = game
	_court = court
	screen = MatchLobby.new()
	team = five_a_side
	screen.team = team
	screen.game = game
	screen.court = court
	screen.opening_local = local
	screen.member_look = _member_look
	screen.suggested = suggested
	screen.share_base = WebShare.page(_net.server_url)
	screen.set_touch_enabled(TouchSettings.is_enabled(settings))
	screen.requested.connect(request)
	screen.back_requested.connect(_back)
	screen.friends_requested.connect(_net.friends.request_list)
	screen.wait_game_requested.connect(_play_meanwhile)
	_host.add_child(screen)
	if local:
		request(A.LOCAL, String(court))


## Same-room opponents already have a replicated look for the campus view.
func _member_look(display_name: String) -> String:
	if _net.room != null:
		for player: RemotePlayer in _net.room.players.get_children():
			if player.display_name == display_name:
				return player.avatar_json
	return ""


func _friends(data: Dictionary) -> void:
	if screen != null:
		screen.show_friends(data)


func _remove() -> void:
	if screen != null:
		_host.remove_child(screen)
		screen.queue_free()
		screen = null
		_net.hold_hidden = false
		_modes.release(ModeController.Mode.MINIGAME)


## The page of the seat this player holds, once nothing else has the controls.
func _show_seat() -> void:
	if _seat.is_empty() or screen != null or not _modes.is_exploring():
		return
	var data := _seat
	_seat = {}
	open(str(data.game), StringName(str(data.court)), "", false, data.ready.size() == 4)
	if screen == null:
		_seat = data
		return
	screen.show_lobby(data)
	if int(data.seat) > 0 and not data.ready[data.seat]:
		request(A.READY, "", 1)


## Chơi với máy trong lúc chờ: the seat stays, not ready, so that the match never starts without this player.
func _play_meanwhile() -> void:
	var data := screen.state
	var game := _game
	if int(data.seat) > 0:
		request(A.READY, "", 0)
	_remove()
	_seat = data
	_keep_tab(data)
	notice.emit(MEANWHILE)
	wait_game_requested.emit(game, StringName(str(data.court)))


## A tab hidden with a seat at a private table tells the server, which keeps the seat (ServerMatchLobbies).
func _on_tab_hidden(hidden: bool) -> void:
	if not hidden:
		WebShare.call_back("")
	if _net.hold_hidden:
		request(A.AWAY, "", int(hidden))


## Whether a hidden tab should stay connected, and what its title says: someone came while it was hidden.
func _keep_tab(data: Dictionary) -> void:
	_net.hold_hidden = not data.is_empty() and not data.local
	if not _net.hold_hidden or data.names.size() < 2:
		return
	var away: Array = data.get("away", [false, false])
	if away[data.seat]:
		for i in data.names.size():
			if not away[i]:
				WebShare.call_back(CALL_FORMAT % data.names[i])
				break


func _back() -> void:
	if not screen.state.is_empty() or screen.opening_local:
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
			_seat = {}
			_net.hold_hidden = false
			if screen != null and not screen.state.is_empty():
				_return()
			notice.emit(data.text)
		&"gone":
			_remove()
			host_gone.emit(data.name, data.game)
		&"lobby":
			_take_seat(data)
		&"end":
			ended(data)


func _take_seat(data: Dictionary) -> void:
	if screen == null and _seat.is_empty() and not data.get("resumed", false):
		request(A.LEAVE)
		return
	team = data.ready.size() == 4
	seated.emit(str(data.code))
	if screen != null:
		screen.show_lobby(data)
	else:
		_seat = data
		if team and data.names.size() == 4 and not true in data.away:
			wait_game_over.emit()
		elif not team and data.names.size() == 2 and not data.away[1 - int(data.seat)]:
			if _modes.current() == ModeController.Mode.MINIGAME:
				notice.emit(ARRIVED % data.names[1 - int(data.seat)])
			wait_game_over.emit()
		_show_seat()
	_keep_tab(data)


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
