class_name NetClient
extends Node
## The client side of the network (PD-047). Not an autoload: it lives in the persistent shell (PD-018) and gets the
## level's player and NetLobby from the LevelFacade (bind_level), or by injection in tests. With a server URL it
## connects over WebSocketMultiplayerPeer; after `connected` the server sends how to log in (`auth_info`, G3), the
## login screen logs in (Google ID token, or a name on a development server), then the room screen asks to join a room
## (G2b), and once
## joined it sends the local player's position SEND_RATE times a second. Other players of the same room appear in the
## room's Players through its spawner. Without a URL (tests, the shell run directly) it does nothing and the game
## stays single-player. The title screen sets the URL. Chat (G2c): send_chat() goes to the joined room; the server
## sends every accepted message back to the room, so the player's own messages arrive through chat_received too.
## Progress (G5): report_quest_event() sends an event that moved a quest on; the server answers progress_received.
## Scores (G6b): open_round(), finish_round() and request_board() for minigames; the server answers round_result and
## board_received (parsed JSON, ServerScores).
## Away (G5): inside an interior (a level without a NetLobby) the client stops sending its position and the others
## stop drawing its player; the campus NetLobby, cached in the tree, keeps the room (PD-049).

## A short line for the HUD notice (Toast).
signal notice(text: String)
signal connected
signal disconnected
## Login protocol (G3, relayed from the NetLobby).
signal auth_info(dev_login: bool, client_id: String)
signal logged_in(display_name: String, major: String, is_new: bool, avatar_json: String)
signal profile_saved(display_name: String, major: String, avatar_json: String)
signal profile_refused(reason: LoginRules.Refusal)
## The account's progress (GameState JSON) and look, after login and after each reported quest event (G5).
signal progress_received(progress_json: String, avatar_json: String)
signal login_refused(reason: LoginRules.Refusal)
## Join protocol (relayed from the NetLobby).
signal room_info(count: int, names: PackedStringArray)
signal room_joined(code: String)
signal join_refused(reason: RoomRules.Refusal)
signal member_count_changed(count: int)
## Chat of the joined room (relayed from its NetRoom).
signal chat_received(sender_id: int, display_name: String, text: String)
signal system_message(text: String)
## A minigame round's answer: {saved, score, best, new_record, rank_week, items} or {saved: false, reason}.
signal round_result(result: Dictionary)
## A leaderboard: {week: {top, own}, all: {top, own}, best, watching}.
signal board_received(board: Dictionary)

const SEND_RATE := 20.0
const CONNECTED_TEXT := "Đã kết nối máy chủ"
const FAILED_TEXT := "Không kết nối được máy chủ"
const LOST_TEXT := "Mất kết nối máy chủ"

@export var player: Node2D
@export var lobby: NetLobby
## Empty: stay offline. Set it before the level is bound, or call connect_to().
@export var server_url: String = ""

var api: SceneMultiplayer
## The joined room (null before joining).
var room: NetRoom
var room_code: String = ""
## True while the player is inside an interior.
var away: bool = false
var _since_send: float = 0.0


func _ready() -> void:
	if not server_url.is_empty() and lobby != null:
		connect_to(server_url)


## Takes the player of a newly loaded level, and its lobby if it has one (an interior keeps the cached campus's
## lobby and connection), and connects if a server URL was given.
func bind_level(level: LevelFacade) -> void:
	player = level.player
	if level.net_lobby != null:
		lobby = level.net_lobby
	if not server_url.is_empty() and lobby != null and api == null:
		connect_to(server_url)


func connect_to(url: String) -> Error:
	disconnect_from_server()
	var peer := WebSocketMultiplayerPeer.new()
	var error := peer.create_client(url)
	if error != OK:
		notice.emit(FAILED_TEXT)
		return error
	server_url = url
	api = SceneMultiplayer.new()
	get_tree().set_multiplayer(api, lobby.get_path())
	api.multiplayer_peer = peer
	api.connected_to_server.connect(_on_connected)
	api.connection_failed.connect(_on_failed)
	api.server_disconnected.connect(_on_lost)
	for pair: Array in [[lobby.auth_info_received, auth_info.emit], [lobby.logged_in, logged_in.emit],
			[lobby.login_refused, login_refused.emit], [lobby.profile_saved, profile_saved.emit],
			[lobby.profile_refused, profile_refused.emit], [lobby.progress_received, progress_received.emit],
			[lobby.room_info_received, _on_room_info], [lobby.joined, _on_joined],
			[lobby.refused, _on_refused], [lobby.member_count_changed, _on_member_count],
			[lobby.round_result_received, _on_round_result], [lobby.board_received, _on_board]]:
		if not (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).connect(pair[1])
	return OK


func is_online() -> bool:
	return api != null and api.multiplayer_peer != null \
		and api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Logs in with a Google ID token (Web).
func login_google(token: String) -> void:
	if is_online():
		lobby.request_login(NetLobby.LOGIN_GOOGLE, token)


## Logs in with a bare name; only a server started with --dev-login accepts it.
func login_dev(display_name: String) -> void:
	if is_online():
		lobby.request_login(NetLobby.LOGIN_DEV, display_name)


## Saves the character creator's result to the account (G4).
func save_profile(display_name: String, major: StringName, avatar_json: String) -> void:
	if is_online():
		lobby.request_save_profile(display_name, String(major), avatar_json)


## Sends a quest event that moved a quest on (GameplayRoot.quest_event); the server replays it on its copy.
func report_quest_event(kind: StringName, id: StringName) -> void:
	if is_online():
		lobby.report_quest_event(String(kind), String(id))


## Opens a minigame round of `game` at `court` (the server notes when and where it starts).
func open_round(game: String, court: StringName) -> void:
	if is_online():
		lobby.open_round(game, String(court))


## Sends the summary of the open round; the server answers round_result.
func finish_round(game: String, summary: Dictionary) -> void:
	if is_online():
		lobby.finish_round(game, JSON.stringify(summary))


func request_board(game: String, court: StringName) -> void:
	if is_online():
		lobby.request_board(game, String(court))


## Tells the room whether the player is inside an interior (hidden for the others, no positions sent).
func set_away(on: bool) -> void:
	if away == on:
		return
	away = on
	_since_send = 0.0
	if room != null and is_online():
		room.send_away(on)


func request_rooms() -> void:
	if is_online():
		lobby.request_rooms()


## Joins the shared room (code "UIT") or a private room by its code.
func join(display_name: String, code: String) -> void:
	if is_online():
		lobby.request_join(display_name, code)


## Sends a chat message to the joined room; the server checks it (ChatRules).
func send_chat(text: String) -> void:
	if room != null and is_online():
		room.send_chat(text)


## True for this client's own peer id.
func is_me(peer_id: int) -> bool:
	return api != null and api.get_unique_id() == peer_id


## Creates a private room and joins it; `listed` is "Công khai".
func create_room(display_name: String, listed: bool) -> void:
	if is_online():
		lobby.request_create(display_name, listed)


func disconnect_from_server() -> void:
	if api == null:
		return
	# The branch keeps this API registered (SceneTree has no unregister); a closed peer makes it inert, and the next
	# connect_to() replaces it.
	if api.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		api.multiplayer_peer.close()
	api = null
	room = null
	room_code = ""


func _exit_tree() -> void:
	disconnect_from_server()


func _process(delta: float) -> void:
	if room == null or away or not is_online():
		return
	_since_send += delta
	if _since_send >= 1.0 / SEND_RATE:
		_since_send = 0.0
		room.send_position(room.to_local(player.global_position))


func _on_connected() -> void:
	notice.emit(CONNECTED_TEXT)
	connected.emit()


func _on_failed() -> void:
	notice.emit(FAILED_TEXT)
	disconnect_from_server.call_deferred()


func _on_lost() -> void:
	notice.emit(LOST_TEXT)
	disconnect_from_server.call_deferred()
	disconnected.emit()


func _on_room_info(count: int, names: PackedStringArray) -> void:
	room_info.emit(count, names)


func _on_joined(code: String, joined_room: NetRoom) -> void:
	room = joined_room
	room_code = code
	if away:
		room.send_away(true)
	if not room.chat_received.is_connected(chat_received.emit):
		room.chat_received.connect(chat_received.emit)
		room.system_received.connect(system_message.emit)
	room_joined.emit(code)


func _on_refused(reason: RoomRules.Refusal) -> void:
	join_refused.emit(reason)


func _on_round_result(result_json: String) -> void:
	var result: Variant = JSON.parse_string(result_json)
	if result is Dictionary:
		round_result.emit(result)


func _on_board(board_json: String) -> void:
	var board: Variant = JSON.parse_string(board_json)
	if board is Dictionary:
		board_received.emit(board)


func _on_member_count(count: int) -> void:
	member_count_changed.emit(count)
