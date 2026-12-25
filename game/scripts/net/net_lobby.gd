class_name NetLobby
extends Node2D
## Root of the network branch on the server and on every client (G2b, PD-047): each room is a NetRoom child named
## room_<CODE> ("room_UIT" for the shared room). The server holds every room; a client holds only the room it joined,
## added before the server spawns anyone in it, so replicated paths match. The lobby RPCs below are the join protocol;
## NetServer decides (RoomRules) and NetClient relays the answers. No rules or state of its own.
## Login (G3) comes first: on connect the server sends auth_info; the client logs in with a Google ID token or, on a
## development server, a name; the server answers logged_in or login_refused. Joining a room needs a login.
## Profile (G4): a new account sends save_profile from the character creator; the server answers profile_saved or
## profile_refused.
## Progress (G5): after logged_in the server sends progress (GameState JSON and look); a client reports each quest
## event that moved a quest on (report_quest_event), and the server answers with its own progress.
## Scores (G6b): a client opens a minigame round (open_round), sends its summary when it ends (finish_round) and asks
## for a leaderboard (request_board); the server answers round_result and board (JSON, ServerScores).

## The kind of a report_quest_event that carries measurements instead of a quest event (ServerMeasure, PX-49); a server
## that does not know it drops it.
const MEASURE := "measure"
## The kind that asks for Đi nhanh to a court on the campus (NetServer, PX-17); the ID is the QuickTravel target.
const TRAVEL := "travel"

## Server side.
signal login_requested(peer_id: int, kind: String, value: String)
## Server side: the peer logs out for good (PD-088): forget its session and close the connection.
signal logout_requested(peer_id: int)
## Server side: Đăng xuất mọi nơi (SEC-L2): every session of the peer's account ends, then as a logout.
signal logout_everywhere_requested(peer_id: int)
## Server side: the peer deletes its account (PD-100).
signal account_deletion_requested(peer_id: int)
signal profile_save_requested(peer_id: int, display_name: String, major: String, avatar_json: String)
signal rooms_requested(peer_id: int)
signal join_requested(peer_id: int, display_name: String, code: String, create: bool, listed: bool)
signal room_ready(peer_id: int, code: String)
signal quest_event_reported(peer_id: int, kind: String, id: String)
## Server side: the peer swiped its student card at the gate (G12c, the weekly check-in).
signal checkin_reported(peer_id: int)
## Server side: the peer asks for another room member's mini card (G12c).
signal profile_requested(peer_id: int, other_peer: int)
signal round_open_requested(peer_id: int, game: String, court: String, variant: String)
signal round_finish_requested(peer_id: int, game: String, summary_json: String)
signal board_requested(peer_id: int, game: String, court: String, variant: String)
## Server side: Discord account linking (PD-105). The RPCs carry nothing: the server knows the account by the peer.
signal discord_link_requested(peer_id: int)
signal discord_cancel_requested(peer_id: int)
signal discord_unlink_requested(peer_id: int)
## The owner shows (true) or hides its Discord link from friends (PD-105, PR 2).
signal discord_visibility_requested(peer_id: int, visible: bool)
## The owner turns Huy hiệu Discord on (an authorize URL comes back) or off (PD-107).
signal discord_roles_requested(peer_id: int, on: bool)
## Client side.
signal auth_info_received(dev_login: bool, client_id: String, nonce: String)
signal logged_in(display_name: String, major: String, is_new: bool, avatar_json: String)
signal profile_saved(display_name: String, major: String, avatar_json: String)
signal profile_refused(reason: LoginRules.Refusal)
signal login_refused(reason: LoginRules.Refusal)
## Client side: the session token to log in with next time (PD-088).
signal session_received(token: String)
signal progress_received(progress_json: String, avatar_json: String)
signal room_info_received(count: int, names: PackedStringArray)
signal joined(code: String, room: NetRoom)
signal refused(reason: RoomRules.Refusal)
signal member_count_changed(count: int)
signal round_result_received(result_json: String)
signal board_received(board_json: String)
## Client side: the player's daily challenges (ServerDaily.state as JSON, PD-070).
signal daily_received(state_json: String)
## Client side: the player's ĐRL (ServerDrl.state as JSON, G12a).
signal drl_received(state_json: String)
## Client side: another member's mini card (G12c): {peer, name, major, cohort, badge, title, drl, friend}.
signal profile_received(profile_json: String)
## Client side: the page to approve the Discord link on, and the op id of that link (PD-105).
signal discord_link_url_received(url: String, op: int)
## Client side: the player's own Discord link (ServerDiscord.status_of as JSON).
signal discord_status_received(status_json: String)
## Client side: a line for every player (someone graduated, G12b; a deploy's notice, OPS-03); `celebrate` when a
## graduation happened in this room.
signal announcement_received(text: String, celebrate: bool)
## Client side: the server's keepalive (NET-13), sent to a logged-in player every NetServer.KEEPALIVE_SECONDS.
signal keepalive_received
## Server side: a member in a room asks for an answer, to time the way there and back (NetClient.PING_SECONDS).
signal ping_received(peer_id: int)
## Client side: the answer.
signal pong_received
## Client side: the account logged in on another connection, which took this session over (NET-07); the server closes
## this connection next.
signal taken_over_received

const ROOM_SCENE := preload("res://scenes/net/net_room.tscn")
const PREFIX := "room_"
const LOGIN_GOOGLE := "google"
const LOGIN_DEV := "dev"
## Logs in with a session token the server handed out earlier (PD-088).
const LOGIN_SESSION := "session"


static func room_name(code: String) -> String:
	return PREFIX + code


func room(code: String) -> NetRoom:
	return get_node_or_null(room_name(code)) as NetRoom


## Adds the room node for `code` if it is not there yet.
func ensure_room(code: String) -> NetRoom:
	var existing := room(code)
	if existing != null:
		return existing
	var node := ROOM_SCENE.instantiate() as NetRoom
	node.name = room_name(code)
	add_child(node, true)
	return node


func remove_room(code: String) -> void:
	var node := room(code)
	if node != null:
		remove_child(node)
		node.queue_free()


# --- client → server ---

## `kind` is LOGIN_GOOGLE (value: the ID token), LOGIN_DEV (value: a name; development servers only) or LOGIN_SESSION
## (value: a session token, PD-088).
func request_login(kind: String, value: String) -> void:
	_login.rpc_id(1, kind, value)


@rpc("any_peer", "call_remote", "reliable")
func _login(kind: String, value: String) -> void:
	if multiplayer.is_server():
		login_requested.emit(multiplayer.get_remote_sender_id(), kind, value)


func request_logout() -> void:
	_logout.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _logout() -> void:
	if multiplayer.is_server():
		logout_requested.emit(multiplayer.get_remote_sender_id())


func request_logout_everywhere() -> void:
	_logout_everywhere.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _logout_everywhere() -> void:
	if multiplayer.is_server():
		logout_everywhere_requested.emit(multiplayer.get_remote_sender_id())


func request_account_deletion() -> void:
	_delete_account.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _delete_account() -> void:
	if multiplayer.is_server():
		account_deletion_requested.emit(multiplayer.get_remote_sender_id())


func request_discord_link() -> void:
	_discord_link.rpc_id(1)


func request_discord_cancel() -> void:
	_discord_cancel.rpc_id(1)


func request_discord_unlink() -> void:
	_discord_unlink.rpc_id(1)


func request_discord_visibility(visible: bool) -> void:
	_discord_visibility.rpc_id(1, visible)


## Bật/Tắt of apps from before 2026-12-17; the game no longer sends it (the tests do). Remove it with `_discord_roles`
## at the next NetProtocol.VERSION.
func request_discord_roles(on: bool) -> void:
	_discord_roles.rpc_id(1, on)


@rpc("any_peer", "call_remote", "reliable")
func _discord_link() -> void:
	if multiplayer.is_server():
		discord_link_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _discord_cancel() -> void:
	if multiplayer.is_server():
		discord_cancel_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _discord_unlink() -> void:
	if multiplayer.is_server():
		discord_unlink_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _discord_visibility(visible: bool) -> void:
	if multiplayer.is_server():
		discord_visibility_requested.emit(multiplayer.get_remote_sender_id(), visible == true)


@rpc("any_peer", "call_remote", "reliable")
func _discord_roles(on: bool) -> void:
	if multiplayer.is_server():
		discord_roles_requested.emit(multiplayer.get_remote_sender_id(), on == true)


func request_save_profile(display_name: String, major: String, avatar_json: String) -> void:
	_save_profile.rpc_id(1, display_name, major, avatar_json)


@rpc("any_peer", "call_remote", "reliable")
func _save_profile(display_name: String, major: String, avatar_json: String) -> void:
	if multiplayer.is_server():
		profile_save_requested.emit(multiplayer.get_remote_sender_id(), display_name, major, avatar_json)


func report_quest_event(kind: String, id: String) -> void:
	_report_quest_event.rpc_id(1, kind, id)


@rpc("any_peer", "call_remote", "reliable")
func _report_quest_event(kind: String, id: String) -> void:
	if multiplayer.is_server():
		quest_event_reported.emit(multiplayer.get_remote_sender_id(), kind, id)


func report_checkin() -> void:
	_report_checkin.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _report_checkin() -> void:
	if multiplayer.is_server():
		checkin_reported.emit(multiplayer.get_remote_sender_id())


func request_profile(other_peer: int) -> void:
	_request_profile.rpc_id(1, other_peer)


@rpc("any_peer", "call_remote", "reliable")
func _request_profile(other_peer: int) -> void:
	if multiplayer.is_server():
		profile_requested.emit(multiplayer.get_remote_sender_id(), other_peer)


func send_profile(peer_id: int, profile_json: String) -> void:
	_profile.rpc_id(peer_id, profile_json)


@rpc("authority", "call_remote", "reliable")
func _profile(profile_json: String) -> void:
	profile_received.emit(profile_json)


## `variant` names what is played inside the game (a piano song and difficulty); "" for games without it.
func open_round(game: String, court: String, variant: String = "") -> void:
	_open_round.rpc_id(1, game, court, variant)


func finish_round(game: String, summary_json: String) -> void:
	_finish_round.rpc_id(1, game, summary_json)


func request_board(game: String, court: String, variant: String = "") -> void:
	_request_board.rpc_id(1, game, court, variant)


@rpc("any_peer", "call_remote", "reliable")
func _open_round(game: String, court: String, variant: String) -> void:
	if multiplayer.is_server():
		round_open_requested.emit(multiplayer.get_remote_sender_id(), game, court, variant)


@rpc("any_peer", "call_remote", "reliable")
func _finish_round(game: String, summary_json: String) -> void:
	if multiplayer.is_server():
		round_finish_requested.emit(multiplayer.get_remote_sender_id(), game, summary_json)


@rpc("any_peer", "call_remote", "reliable")
func _request_board(game: String, court: String, variant: String) -> void:
	if multiplayer.is_server():
		board_requested.emit(multiplayer.get_remote_sender_id(), game, court, variant)


func request_rooms() -> void:
	_request_rooms.rpc_id(1)


func request_join(display_name: String, code: String) -> void:
	_join.rpc_id(1, display_name, code, false, false)


func request_create(display_name: String, listed: bool) -> void:
	_join.rpc_id(1, display_name, "", true, listed)


@rpc("any_peer", "call_remote", "reliable")
func _request_rooms() -> void:
	if multiplayer.is_server():
		rooms_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _join(display_name: String, code: String, create: bool, listed: bool) -> void:
	if multiplayer.is_server():
		join_requested.emit(multiplayer.get_remote_sender_id(), display_name, code, create, listed)


@rpc("any_peer", "call_remote", "reliable")
func _room_ready(code: String) -> void:
	if multiplayer.is_server():
		room_ready.emit(multiplayer.get_remote_sender_id(), code)


# --- server → client ---

func send_auth_info(peer_id: int, dev_login: bool, client_id: String, nonce: String) -> void:
	_auth_info.rpc_id(peer_id, dev_login, client_id, nonce)


func send_logged_in(peer_id: int, display_name: String, major: String, is_new: bool, avatar_json: String) -> void:
	_logged_in.rpc_id(peer_id, display_name, major, is_new, avatar_json)


func send_profile_saved(peer_id: int, display_name: String, major: String, avatar_json: String) -> void:
	_profile_saved.rpc_id(peer_id, display_name, major, avatar_json)


func send_profile_refused(peer_id: int, reason: LoginRules.Refusal) -> void:
	_profile_refused.rpc_id(peer_id, reason)


@rpc("authority", "call_remote", "reliable")
func _profile_saved(display_name: String, major: String, avatar_json: String) -> void:
	profile_saved.emit(display_name, major, avatar_json)


@rpc("authority", "call_remote", "reliable")
func _profile_refused(reason: int) -> void:
	profile_refused.emit(reason as LoginRules.Refusal)


func send_progress(peer_id: int, progress_json: String, avatar_json: String) -> void:
	_progress.rpc_id(peer_id, progress_json, avatar_json)


@rpc("authority", "call_remote", "reliable")
func _progress(progress_json: String, avatar_json: String) -> void:
	progress_received.emit(progress_json, avatar_json)


func send_round_result(peer_id: int, result_json: String) -> void:
	_round_result.rpc_id(peer_id, result_json)


func send_board(peer_id: int, board_json: String) -> void:
	_board.rpc_id(peer_id, board_json)


## Server side: sends one peer its daily challenges.
func send_daily(peer_id: int, state_json: String) -> void:
	_daily.rpc_id(peer_id, state_json)


@rpc("authority", "call_remote", "reliable")
func _daily(state_json: String) -> void:
	daily_received.emit(state_json)


## Server side: a line for one peer from the whole server (G12b).
func send_announcement(peer_id: int, text: String, celebrate: bool) -> void:
	_announcement.rpc_id(peer_id, text, celebrate)


@rpc("authority", "call_remote", "reliable")
func _announcement(text: String, celebrate: bool) -> void:
	announcement_received.emit(text, celebrate)


## Server side: the authorize URL of the link the peer asked for (PD-105).
func send_discord_link_url(peer_id: int, url: String, op: int) -> void:
	_discord_link_url.rpc_id(peer_id, url, op)


@rpc("authority", "call_remote", "reliable")
func _discord_link_url(url: String, op: int) -> void:
	discord_link_url_received.emit(url, op)


## Server side: the peer's own Discord link status.
func send_discord_status(peer_id: int, status_json: String) -> void:
	_discord_status.rpc_id(peer_id, status_json)


@rpc("authority", "call_remote", "reliable")
func _discord_status(status_json: String) -> void:
	discord_status_received.emit(status_json)


## Server side: sends one peer its ĐRL (G12a).
func send_drl(peer_id: int, state_json: String) -> void:
	_drl.rpc_id(peer_id, state_json)


@rpc("authority", "call_remote", "reliable")
func _drl(state_json: String) -> void:
	drl_received.emit(state_json)


@rpc("authority", "call_remote", "reliable")
func _round_result(result_json: String) -> void:
	round_result_received.emit(result_json)


@rpc("authority", "call_remote", "reliable")
func _board(board_json: String) -> void:
	board_received.emit(board_json)


func send_login_refused(peer_id: int, reason: LoginRules.Refusal) -> void:
	_login_refused.rpc_id(peer_id, reason)


func send_session(peer_id: int, token: String) -> void:
	_session.rpc_id(peer_id, token)


func send_keepalive(peer_id: int) -> void:
	_keepalive.rpc_id(peer_id)


@rpc("authority", "call_remote", "reliable")
func _keepalive() -> void:
	keepalive_received.emit()


func send_ping() -> void:
	_ping.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _ping() -> void:
	if multiplayer.is_server():
		ping_received.emit(multiplayer.get_remote_sender_id())


func send_pong(peer_id: int) -> void:
	_pong.rpc_id(peer_id)


@rpc("authority", "call_remote", "reliable")
func _pong() -> void:
	pong_received.emit()


func send_taken_over(peer_id: int) -> void:
	_taken_over.rpc_id(peer_id)


@rpc("authority", "call_remote", "reliable")
func _taken_over() -> void:
	taken_over_received.emit()


@rpc("authority", "call_remote", "reliable")
func _session(token: String) -> void:
	session_received.emit(token)


@rpc("authority", "call_remote", "reliable")
func _auth_info(dev_login: bool, client_id: String, nonce: String) -> void:
	auth_info_received.emit(dev_login, client_id, nonce)


@rpc("authority", "call_remote", "reliable")
func _logged_in(display_name: String, major: String, is_new: bool, avatar_json: String) -> void:
	logged_in.emit(display_name, major, is_new, avatar_json)


@rpc("authority", "call_remote", "reliable")
func _login_refused(reason: int) -> void:
	login_refused.emit(reason as LoginRules.Refusal)


func send_room_info(peer_id: int, count: int, names: PackedStringArray) -> void:
	_room_info.rpc_id(peer_id, count, names)


func send_joined(peer_id: int, code: String, count: int) -> void:
	_joined.rpc_id(peer_id, code, count)


func send_refused(peer_id: int, reason: RoomRules.Refusal) -> void:
	_refused.rpc_id(peer_id, reason)


func send_member_count(peer_id: int, count: int) -> void:
	_member_count.rpc_id(peer_id, count)


@rpc("authority", "call_remote", "reliable")
func _room_info(count: int, names: PackedStringArray) -> void:
	room_info_received.emit(count, names)


## The client adds the room first, then tells the server it is ready for spawns.
@rpc("authority", "call_remote", "reliable")
func _joined(code: String, count: int) -> void:
	for child in get_children():
		if child is NetRoom and child.name != room_name(code):
			remove_child(child)
			child.queue_free()
	var node := ensure_room(code)
	_room_ready.rpc_id(1, code)
	joined.emit(code, node)
	member_count_changed.emit(count)


@rpc("authority", "call_remote", "reliable")
func _refused(reason: int) -> void:
	refused.emit(reason as RoomRules.Refusal)


@rpc("authority", "call_remote", "reliable")
func _member_count(count: int) -> void:
	member_count_changed.emit(count)
