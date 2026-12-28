class_name NetClient
extends Node
## The client side of the network (PD-047). Not an autoload: it lives in the persistent shell (PD-018) and gets the
## level's player and NetLobby from the LevelFacade (bind_level), or by injection in tests. With a server URL it
## connects over WebSocketMultiplayerPeer; after `connected` the server sends how to log in (`auth_info`, G3), the
## login screen logs in (Google ID token, or a name on a development server), then the room screen asks to join a room
## (G2b), and once
## joined it sends the local player's position at most SEND_RATE times a second: only when it moved more than
## SEND_THRESHOLD, and once every POSITION_KEEPALIVE while it stands (NET-11; the server sends it on only when it
## changes). Other players of the same room appear in the
## room's Players through its spawner. Without a URL (tests, the shell run directly) it does nothing and the game
## stays single-player. The title screen sets the URL. Chat (G2c): send_chat() goes to the joined room; the server
## sends every accepted message back to the room, so the player's own messages arrive through chat_received too.
## Progress (G5): report_quest_event() sends an event that moved a quest on (after a level change, only once the first
## position there has gone out); the server answers progress_received.
## Scores (G6b): open_round(), finish_round() and request_board() for minigames; the server answers round_result and
## board_received (parsed JSON, ServerScores).
## Away (G5): inside an interior (a level without a NetLobby) the client stops sending its position and the others
## stop drawing its player; the campus NetLobby, cached in the tree, keeps the room (PD-049).
## Shared interiors (G7, PD-050): the client tells the room which level it is in; in a level listed in SharedLevels it
## keeps sending its position, in that level's coordinates, and the level's LevelPresence draws the other members.

## A short line for the HUD notice (Toast).
signal notice(text: String)
signal bench_answered(request: int, error: String)
signal bench_reset
## A ping was answered after `ms` milliseconds.
signal pinged(ms: int)
signal connected
signal disconnected
## The server could not be reached (the shell's ConnectionScreen says so), or an open connection dropped.
signal connect_failed
signal connection_lost
## Web: the tab was hidden, or shown again.
signal tab_hidden(hidden: bool)
## Login protocol (G3, relayed from the NetLobby).
signal auth_info(dev_login: bool, client_id: String, nonce: String)
signal logged_in(display_name: String, major: String, is_new: bool, avatar_json: String)
signal profile_saved(display_name: String, major: String, avatar_json: String)
signal profile_refused(reason: LoginRules.Refusal)
## The account's progress (GameState JSON) and look, after login and after each reported quest event (G5).
signal progress_received(progress_json: String, avatar_json: String)
signal login_refused(reason: LoginRules.Refusal)
## The account is locked (AccountLock): the login was refused for it, or the lock ended the running game. The connection
## is closed by now (`disconnected` came first, connection_lost does not) and there is no session left to pick up.
signal account_locked(lock: AccountLock)
## A session token to log in with next time (PD-088); the shell's SessionWiring keeps it.
signal session_received(token: String)
## Join protocol (relayed from the NetLobby).
signal room_info(count: int, names: PackedStringArray)
signal room_joined(code: String)
signal join_refused(reason: RoomRules.Refusal)
signal member_count_changed(count: int)
## Chat of the joined room (relayed from its NetRoom).
signal chat_received(sender_id: int, display_name: String, text: String)
## The server took the player's message `id` (PD-097; the line itself follows in chat_received), or refused it.
signal chat_confirmed(id: int)
signal chat_refused(id: int, reason: String)
signal system_message(text: String)
## Piano (G7): a member nearby started, continued (`playing`) or stopped a play of `song_key` at song time `at_ms`;
## and the notes it sounds, [t_ms, midi, …].
signal piano_session_received(peer_id: int, playing: bool, at_ms: int, song_key: String)
signal piano_notes_received(peer_id: int, notes: PackedInt32Array)
## A member nearby finished a song, and a member (maybe this one) claps for a pianist (maybe this one; PD-094).
signal piano_finished_received(pianist_id: int)
signal piano_clap_received(pianist_id: int, clapper_id: int)
## Song tấu (PD-095): what the server tells (PianoDuet.Tell).
signal piano_duet_received(what: int, other_id: int, other_name: String, song_key: String)
## This client went into another level (set_level): the plays heard in the old one are out of earshot.
signal level_changed(level: StringName)
## A minigame round's answer: {saved, score, best, new_record, rank_week, items} or {saved: false, reason}.
signal round_result(result: Dictionary)
## A leaderboard: {week: {top, own}, all: {top, own}, best, watching}.
signal board_received(board: Dictionary)
## The player's daily challenges (ServerDaily.state, PD-070): sent on entering a room and after each saved round.
signal daily_received(state: Dictionary)
## The player's ĐRL (ServerDrl.state, G12a): on entering a room and after each award; `gained` is what was just added.
signal drl_received(state: Dictionary)
## Another room member's mini card (G12c).
signal profile_received(profile: Dictionary)
## A line for every player (someone graduated, G12b; a deploy's notice, OPS-03); `celebrate` when a graduation happened
## in this room.
signal announcement(text: String, celebrate: bool)
## The page to approve a Discord link on, and that link's op id (PD-105).
signal discord_link_url(url: String, op: int)
## The player's own Discord link (ServerDiscord.status_of): on login and after each change.
signal discord_status(status: Dictionary)

const SEND_RATE := 20.0
## set_away(true) without a level: some private interior.
const PRIVATE_LEVEL := &"private"
## Confirmed chat messages remembered, so that a message sent again shows once (PD-097).
const CONFIRMED_KEPT := 50
const CONNECTED_TEXT := "Đã kết nối máy chủ"
const FAILED_TEXT := "Không kết nối được máy chủ"
const LOST_TEXT := "Mất kết nối máy chủ"
## The server speaks another protocol version (PD-082): this page is an old build.
const OUTDATED_TEXT := "Game vừa có bản mới"
## The account logged in somewhere else, which took this session over (NET-07).
const TAKEN_OVER_TEXT := "Tài khoản vừa vào ở nơi khác"
## Seconds the WebSocket handshake and the protocol hello (PD-082) may take; longer than Godot's 3 s default, for slow
## (mobile) networks. The server keeps its defaults.
const CONNECT_TIMEOUT := 10.0
## The same for the second way to the server (`_use_fast`): the server's own address is still to be tried after it.
const FAST_CONNECT_TIMEOUT := 5.0
## A connection by the second way that dropped this soon (seconds) counts against it: from then on this client goes by
## the server's own address.
const FAST_TRIAL_SECONDS := 30.0
## Room for what the server sends while the game loop stands still (audit NET-01): a hidden Web tab stops the loop, but
## the browser keeps handing the room's messages to the connection's buffer. Godot's 64 KiB filled in 8-20 s, after
## which every message, chat and players coming or going included, was dropped. 4 MiB and 65536 messages hold a full
## room for longer than HIDDEN_DROP_SECONDS.
const INBOUND_BUFFER_SIZE := 1 << 22
const MAX_QUEUED_PACKETS := 65536
## Web: a tab hidden this long closes its connection (NET-01); shown again, ConnectionWiring picks the session up.
const HIDDEN_DROP_SECONDS := 60.0
## With a table waiting for a friend (`hold_hidden`, PX-26) it keeps the connection this long instead, and takes in what
## the server sent every HIDDEN_POLL_SECONDS (a browser may stretch that to a minute): the buffer never fills, and the
## page's title can say that the friend came.
const HIDDEN_HOLD_SECONDS := 600.0
const HIDDEN_POLL_SECONDS := 5.0
## A connection that brought no keepalive for this long while the game loop runs is dead (NET-13: a changed network or
## a stuck Wi-Fi closes nothing, and the browser may notice only minutes later): it is closed, and ConnectionWiring
## picks the session up. The server sends one every NetServer.KEEPALIVE_SECONDS.
const SILENCE_SECONDS := 15.0
## A position goes to the server only when it is this far (px) from the last one sent (NET-11)...
const SEND_THRESHOLD := 0.5
## ...or this many seconds after it, so that a player standing still is sent again now and then.
const POSITION_KEEPALIVE := 1.0
## Seconds between two pings while in a room; one that was not answered yet is waited for.
const PING_SECONDS := 2.0
## A pause of the game loop longer than this (seconds: a hidden tab, a loading level) spoils the ping under way.
const PING_LOOP_GAP := 0.5

@export var player: Node2D
@export var lobby: NetLobby
## Empty: stay offline. Set it before the level is bound, or call connect_to().
@export var server_url: String = ""

var api: SceneMultiplayer
## PD-126: the public server has a second address with a better route from some networks (NetConfig.fast_url).
## Unless the server's own address answered first at the start (NetConfig.own_address_first), connect_to() tries it
## first and goes on to `server_url` when it does not open. `server_url` stays the server's own
## address either way (links to the game are made from it). False after a connection by it dropped at once.
var _use_fast: bool = true
## This connection (or attempt) goes by the second address; since when it is open or being opened (`clock`).
var _on_fast: bool = false
var _fast_since: float = 0.0
## True after the player chose offline exploration; cleared only by an explicit connect_to().
var offline: bool = false
## True after a connection the server answered with another protocol version (PD-082); a new connect_to() clears it.
var outdated: bool = false
## True after the server said a login somewhere else took this session over (NET-07): the lost connection that follows
## is not picked up by itself (ConnectionWiring) and no level connects again; a new connect_to() clears it.
var taken_over: bool = false
## What the server said about the account's lock, null when nothing: with it no level connects again by itself; a new
## connect_to() clears it.
var lock: AccountLock
## The lobby's friends channel (G10).
var friends: NetFriends:
	get:
		return lobby.get_node("Friends") as NetFriends if lobby != null else null
var _bench_request: int = 0
## The joined room (null before joining).
var room: NetRoom
var room_code: String = ""
## The level the player is in; "" is the campus.
var level_id: StringName = &""
## True while the player is inside an interior.
var away: bool:
	get:
		return level_id != &""
var shared_levels: SharedLevels = preload("res://data/net/shared_levels.tres")
## The server completed the version handshake of this connection.
var _accepted: bool = false
## Logout was sent (PD-088): the server closes the connection, which is then not a lost connection.
var _logging_out: bool = false
## What this session logged in with, [kind, value], and the room it joined last, [display name, code]: kept in memory
## so that a lost connection can be picked up (ConnectionWiring). After a Google login it holds the session token
## instead of the ID token, which expires after an hour (PD-088). SessionWiring alone may write the token to disk.
var _last_login: Array = []
var _last_room: Array = []
## The display name of the last join or create request.
var _join_name: String = ""
var _since_send: float = 0.0
## The last position sent, in the coordinates it was sent in (INF: send the next one), and the seconds since (NET-11).
var _sent_position: Vector2 = Vector2.INF
var _since_position: float = 0.0
## A level change since the last position sent: quest events wait in _held_quest_events ([kind, id]) for the next one,
## and so does the round of a game started on arrival (_held_round, open_round's arguments).
var _awaiting_position: bool = false
var _held_quest_events: Array = []
var _held_round: Array = []
var _confirmed: Array[int] = []
## The piano notes sounded since the last play started (a round or a Song tấu), [t_ms, midi, t_ms, midi, …], and how many of these numbers
## were sent on this connection. A new one gets them all again: what the client sent into a dead link never arrived, and
## the server counts a note that comes twice once (PianoRules.matched_notes).
var _piano_notes: PackedInt32Array = PackedInt32Array()
var _piano_sent: int = 0
var _since_piano: float = 0.0
## Positions inside an interior are relative to its root.
var _level_root: Node2D
## Web: hears the page being left (kept, or the browser's side of it is freed).
var _web_hide: JavaScriptObject
## Web (NET-01): hears the tab being hidden or shown, and the timer set when it was hidden.
var _web_visibility: JavaScriptObject
var _web_hidden_timer: JavaScriptObject
## The browser's id of that timer, and when the tab was hidden (Time.get_ticks_msec(); -1 while it is shown).
var _hidden_timer_id: Variant = null
var _hidden_since_ms: int = -1
## A friend is expected or waiting at this player's table (MatchLobbyWiring): a hidden tab stays connected.
var hold_hidden: bool = false
## Seconds (tests replace it), and when the login or the last keepalive arrived; -1 before the login, so a connection
## that has not logged in yet (which gets no keepalive) is never judged.
var clock: Callable = RemotePlayer.now
var _heard_at: float = -1.0
## The last ping (milliseconds): to the server and back, with the wait for a frame at both ends, as the game feels it.
## -1: not known (not in a room, or no answer yet).
var ping_ms: int = -1
## When the last ping went out and whether its answer is still to come; and when _process last ran.
var _pinged_at: float = -INF
var _ping_open: bool = false
var _looped_at: float = -INF


func _ready() -> void:
	if OS.has_feature("web"):
		_web_hide = JavaScriptBridge.create_callback(func(_args: Array) -> void: drop())
		JavaScriptBridge.get_interface("window").addEventListener("pagehide", _web_hide)
		_web_visibility = JavaScriptBridge.create_callback(func(_args: Array) -> void: _on_web_visibility())
		_web_hidden_timer = JavaScriptBridge.create_callback(func(_args: Array) -> void: _on_web_hidden_timer())
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _web_visibility)
	if not offline and not server_url.is_empty() and lobby != null:
		connect_to(server_url)


## Takes the player of a newly loaded level, and its lobby if it has one (an interior keeps the cached campus's
## lobby and connection), and connects if a server URL was given.
func bind_level(level: LevelFacade) -> void:
	player = level.player
	_level_root = level.get_parent() as Node2D
	if level.net_lobby != null:
		lobby = level.net_lobby
	if level.presence != null:
		level.presence.bind(self, level.level_id)
	if not offline and not taken_over and lock == null and not server_url.is_empty() and lobby != null and api == null:
		connect_to(server_url)


func connect_to(url: String) -> Error:
	offline = false
	var fast := NetConfig.fast_url(url) if _use_fast and not NetConfig.own_address_first else ""
	if not fast.is_empty() and _open(fast, url, true) == OK:
		return OK
	return _open(url, url, false)


## Starts a connection to `address`, one of the addresses of the server `url`.
func _open(address: String, url: String, fast: bool) -> Error:
	disconnect_from_server()
	var peer := WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = FAST_CONNECT_TIMEOUT if fast else CONNECT_TIMEOUT
	peer.inbound_buffer_size = INBOUND_BUFFER_SIZE
	peer.max_queued_packets = MAX_QUEUED_PACKETS
	var error := peer.create_client(address)
	if error != OK:
		if not fast:
			connect_failed.emit()
		return error
	server_url = url
	_on_fast = fast
	_fast_since = float(clock.call())
	api = SceneMultiplayer.new()
	api.auth_timeout = peer.handshake_timeout
	get_tree().set_multiplayer(api, lobby.get_path())
	api.multiplayer_peer = peer
	outdated = false
	taken_over = false
	lock = null
	_accepted = false
	_logging_out = false
	api.auth_callback = _on_auth
	api.peer_authenticating.connect(func(id: int) -> void: api.send_auth(id, NetProtocol.hello()))
	api.connected_to_server.connect(_on_connected)
	api.connection_failed.connect(_on_failed)
	api.server_disconnected.connect(_on_lost)
	for pair: Array in [[lobby.auth_info_received, auth_info.emit], [lobby.logged_in, logged_in.emit],
			[lobby.logged_in, _on_logged_in], [lobby.login_refused, _on_login_refused], [lobby.profile_saved, profile_saved.emit],
			[lobby.profile_refused, profile_refused.emit], [lobby.progress_received, progress_received.emit],
			[lobby.room_info_received, _on_room_info], [lobby.joined, _on_joined],
			[lobby.refused, _on_refused], [lobby.member_count_changed, _on_member_count],
			[lobby.round_result_received, _on_round_result], [lobby.board_received, _on_board],
			[lobby.daily_received, _on_daily], [lobby.drl_received, _on_drl],
			[lobby.announcement_received, announcement.emit], [lobby.profile_received, _on_profile],
			[lobby.session_received, _on_session], [lobby.discord_link_url_received, discord_link_url.emit],
			[lobby.discord_status_received, _on_discord_status], [lobby.keepalive_received, _on_keepalive],
			[lobby.pong_received, _on_pong], [lobby.taken_over_received, _on_taken_over],
			[friends.event_received, _on_friends_event]]:
		if not (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).connect(pair[1])
	return OK


## True once the connection is open and both sides agreed on the protocol version (PD-082): RPCs may be sent.
func is_online() -> bool:
	return api != null and _accepted and api.multiplayer_peer != null \
		and api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Logs in with a Google ID token (Web).
func login_google(token: String) -> void:
	_last_login = [NetLobby.LOGIN_GOOGLE, token]
	if is_online():
		lobby.request_login(NetLobby.LOGIN_GOOGLE, token)


## Logs in with a bare name; only a server started with --dev-login accepts it.
func login_dev(display_name: String) -> void:
	_last_login = [NetLobby.LOGIN_DEV, display_name]
	if is_online():
		lobby.request_login(NetLobby.LOGIN_DEV, display_name)


## Logs in with a session token from an earlier login (PD-088).
func login_session(token: String) -> void:
	_last_login = [NetLobby.LOGIN_SESSION, token]
	if is_online():
		lobby.request_login(NetLobby.LOGIN_SESSION, token)


## Logs out for good (PD-088): the server deletes the session and closes the connection. Nothing is picked up later.
func logout() -> void:
	if is_online():
		_logging_out = true
		lobby.request_logout()
	forget_session()


## Đăng xuất mọi nơi (SEC-L2): the server ends every session of the account, then as a logout.
func logout_everywhere() -> void:
	if is_online():
		_logging_out = true
		lobby.request_logout_everywhere()
	forget_session()


## Deletes the account (PD-100): the server erases it and closes the connection, as a logout does.
func delete_account() -> void:
	if is_online():
		_logging_out = true
		lobby.request_account_deletion()
	forget_session()


## Whether a lost connection can be picked up where it was: this session logged in and was in a room.
func can_resume() -> bool:
	return _last_login.size() == 2 and _last_room.size() == 2


## Logs in again with what this session logged in with (kept in memory only). False without a login to repeat.
func resume_login() -> bool:
	if _last_login.size() != 2 or not is_online():
		return false
	lobby.request_login(str(_last_login[0]), str(_last_login[1]))
	return true


## Joins the room this session was in last: the same private code, or the shared room (the server picks which one).
func resume_room() -> bool:
	if _last_room.size() != 2 or not is_online():
		return false
	lobby.request_join(str(_last_room[0]), str(_last_room[1]))
	return true


## The player chose to go on without the server: nothing is picked up later.
func forget_session() -> void:
	_last_login = []
	_last_room = []


## Switches to deliberate offline exploration so level transitions do not auto-reconnect to `server_url`.
func go_offline() -> void:
	offline = true
	forget_session()
	disconnect_from_server()


## Saves the character creator's result to the account (G4).
func save_profile(display_name: String, major: StringName, avatar_json: String) -> void:
	if is_online():
		lobby.request_save_profile(display_name, String(major), avatar_json)


## Sends a quest event that moved a quest on (GameplayRoot.quest_event); the server replays it on its copy. After a
## level change, while no position has been sent in the new level, the event waits for it (_flush_quest_events): the
## server judges an event by where it has the player (ServerProgress.is_there), and before that first position it has
## the player at the level's entry (Đi nhanh to the piano lands in the piano's trigger, far from the entry).
func report_quest_event(kind: StringName, id: StringName) -> void:
	if not is_online():
		return
	if _awaiting_position and _sends_position():
		_held_quest_events.append([kind, id])
		return
	lobby.report_quest_event(String(kind), String(id))


## Đi nhanh to `target` on the campus the player already walks on (PX-17): the server moves its copy there.
func travel(target: StringName) -> void:
	if is_online():
		lobby.report_quest_event(NetLobby.TRAVEL, String(target))


## Tells the server what it cannot see itself for its anonymous measurements (MeasureWiring, PX-49); before the login too.
func send_measure(values: Dictionary) -> void:
	if is_online():
		lobby.report_quest_event(NetLobby.MEASURE, JSON.stringify(values))


## What waited for the first position in a new level goes out, in order (just after that position).
func _flush_quest_events() -> void:
	_awaiting_position = false
	var held := _held_quest_events
	_held_quest_events = []
	for event: Array in held:
		report_quest_event(event[0], event[1])
	if not _held_round.is_empty():
		var opening := _held_round
		_held_round = []
		open_round(opening[0], opening[1], opening[2])


## Whether this client sends its position where it is: on the campus and in a shared level, not in a private interior.
func _sends_position() -> bool:
	return not (away and not shared_levels.is_shared(level_id))


## Opens a minigame round of `game` at `court` (the server notes when and where it starts); `variant` is the piano's
## song and difficulty.
func open_round(game: String, court: StringName, variant: String = "") -> void:
	forget_piano_notes()
	if is_online() and _awaiting_position and _sends_position():
		_held_round = [game, court, variant]
	elif is_online():
		lobby.open_round(game, String(court), variant)


## Sends the summary of the open round; the server answers round_result.
func finish_round(game: String, summary: Dictionary) -> void:
	if is_online():
		# The server checks a piano play's hits against the notes sent (SEC-02): those not sent yet go first.
		while _piano_sent < _piano_notes.size() and room != null:
			_send_piano_batch()
		lobby.finish_round(game, JSON.stringify(summary))


func request_board(game: String, court: StringName, variant: String = "") -> void:
	if is_online():
		lobby.request_board(game, String(court), variant)


## Piano (G7): tells the people nearby that a play of `song_key` started or continues at song time `at_ms`
## (`playing`), or paused or ended.
func send_piano_session(playing: bool, at_ms: int, song_key: String) -> void:
	if room != null and is_online():
		room.send_piano_session(playing, at_ms, song_key)


## Piano (G7): the player sounded `midi` at song time `at_ms`; sent in small batches (NetRoom.PIANO_SEND_RATE), after a
## lost connection once the room is joined again.
func send_piano_note(at_ms: int, midi: int) -> void:
	_piano_notes.append(at_ms)
	_piano_notes.append(midi)


## A new play starts: the notes of the last one are not sent again.
func forget_piano_notes() -> void:
	_piano_notes.clear()
	_piano_sent = 0


func _send_piano_batch() -> void:
	var upto := mini(_piano_sent + NetRoom.PIANO_BATCH_NOTES * 2, _piano_notes.size())
	room.send_piano_notes(_piano_notes.slice(_piano_sent, upto))
	_piano_sent = upto


## Claps for the pianist who just finished (PD-094).
func send_piano_clap(pianist_id: int) -> void:
	if room != null and is_online():
		room.send_piano_clap(pianist_id)


## Song tấu (PD-095): asks the server (PianoDuet.Ask).
func send_piano_duet(what: int, song_key: String = "") -> void:
	if room != null and is_online():
		room.send_piano_duet(what, song_key)


## Tells the room whether the player is inside an interior (hidden for the others, no positions sent).
func set_away(on: bool) -> void:
	set_level(PRIVATE_LEVEL if on else &"")


func request_seat(id: String) -> int:
	if room == null or not is_online():
		return 0
	_bench_request += 1
	room.send_bench(id, _bench_request)
	return _bench_request


func release_seat(request: int) -> void:
	if room != null and is_online():
		room.send_bench("", request)


## Tells the room which level the player is in ("" is the campus). On campus the others draw the player; in a
## shared interior the members inside see each other; in any other level the player is hidden and sends nothing.
func set_level(level: StringName) -> void:
	if level_id == level:
		return
	level_id = level
	_since_send = 0.0
	_sent_position = Vector2.INF
	_awaiting_position = true
	if room != null and is_online():
		room.send_level(level)
	level_changed.emit(level)


## How many other people are in the room (0 outside one).
func others_in_room() -> int:
	return maxi(room.players.get_child_count() - 1, 0) if room != null else 0


func request_rooms() -> void:
	if is_online():
		lobby.request_rooms()


## Joins the shared room (code "UIT") or a private room by its code.
func join(display_name: String, code: String) -> void:
	_join_name = display_name
	if is_online():
		lobby.request_join(display_name, code)


## Sends a chat message to the joined room; the server checks it (ChatRules). `id` numbers it for the confirmation
## (PD-097; ChatOutbox); 0 for a message nobody follows, whose refusal arrives as a system line.
func send_chat(text: String, id: int = 0) -> void:
	if room != null and is_online():
		room.send_chat(text, id)


## True for this client's own peer id.
func is_me(peer_id: int) -> bool:
	return api != null and api.get_unique_id() == peer_id


## Creates a private room and joins it; `listed` is "Công khai".
func create_room(display_name: String, listed: bool) -> void:
	_join_name = display_name
	if is_online():
		lobby.request_create(display_name, listed)


## A deliberate departure ends online play without asking ConnectionWiring to reconnect.
func disconnect_from_server() -> void:
	var was_online := is_online()
	_close_connection()
	if was_online:
		disconnected.emit()


## Transport cleanup only. A lost link or account lock has its own notification path.
func _close_connection() -> void:
	_heard_at = -1.0
	_forget_ping()
	if api == null:
		return
	# SceneTree can still poll the old API after Back removes the shell. Its deliberate close is not a lost link.
	api.server_disconnected.disconnect(_on_lost)
	if api.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		drop()  # tells the server that it is on purpose; close() alone looks like a lost connection there
		api.multiplayer_peer.close()
	api = null
	room = null
	bench_reset.emit()
	room_code = ""
	_awaiting_position = false
	_held_quest_events = []
	_held_round = []


## The player leaves the page, or hid it for HIDDEN_DROP_SECONDS (Web): the connection closes now. The browser may keep
## the page, and a connection with it, for when the player comes back (bfcache), and meanwhile the account would count
## as in the game. A page that does come back finds its connection lost and picks it up (ConnectionWiring).
func drop() -> void:
	var peer := api.multiplayer_peer as WebSocketMultiplayerPeer if api != null else null
	var socket := peer.get_peer(MultiplayerPeer.TARGET_PEER_SERVER) if peer != null else null
	if socket != null:
		socket.close()


## True when a tab hidden for `seconds` should have closed its connection (NET-01).
static func hidden_too_long(seconds: float, held: bool = false) -> bool:
	return seconds >= (HIDDEN_HOLD_SECONDS if held else HIDDEN_DROP_SECONDS)


## True when a connection that brought nothing for `seconds` is dead (NET-13).
static func silent_too_long(seconds: float) -> bool:
	return seconds > SILENCE_SECONDS


## Web (NET-01): the tab was hidden or shown. A hidden tab stops the game loop (requestAnimationFrame), so the drop is
## timed by the browser: JavaScriptBridge callbacks, the timer's included, run on the page's thread straight from the
## browser's event, loop or not, and drop() closes the WebSocket there and then. A page the browser froze instead (a
## phone) runs no timer: shown again, it drops if it was hidden too long.
func _on_web_visibility() -> void:
	var window := JavaScriptBridge.get_interface("window")
	var now := Time.get_ticks_msec()
	if JavaScriptBridge.get_interface("document").hidden:
		if _hidden_since_ms < 0:
			_hidden_since_ms = now
			_time_hidden_tab()
			tab_hidden.emit(true)
		return
	if _hidden_since_ms < 0:
		return
	window.clearTimeout(_hidden_timer_id)
	if hidden_too_long((now - _hidden_since_ms) / 1000.0, hold_hidden):
		drop()
	elif _heard_at >= 0.0:
		# The loop stood still while the tab was hidden: the silence counts from now (NET-13).
		_heard_at = float(clock.call())
	_hidden_since_ms = -1
	tab_hidden.emit(false)


func _time_hidden_tab() -> void:
	_hidden_timer_id = JavaScriptBridge.get_interface("window").setTimeout(_web_hidden_timer,
			(HIDDEN_POLL_SECONDS if hold_hidden else HIDDEN_DROP_SECONDS) * 1000.0)


## Web (NET-01): the hidden tab's time is up, or (`hold_hidden`) it is time to take in what came; shown again first, the
## timer was cleared.
func _on_web_hidden_timer() -> void:
	if _hidden_since_ms < 0:
		return
	# Half a second for the browser's rounding of the timer.
	if hidden_too_long((Time.get_ticks_msec() - _hidden_since_ms) / 1000.0 + 0.5, hold_hidden) or not is_online():
		drop()
		return
	api.poll()
	_time_hidden_tab()


func _exit_tree() -> void:
	_close_connection()


func _process(delta: float) -> void:
	if _heard_at >= 0.0 and silent_too_long(float(clock.call()) - _heard_at):
		close_silent()
	elif _opening_stuck():
		_close_now()
	_ping_tick(float(clock.call()))
	_since_piano += delta
	if _piano_sent < _piano_notes.size() and _since_piano >= 1.0 / NetRoom.PIANO_SEND_RATE and room != null and is_online():
		_since_piano = 0.0
		_send_piano_batch()
	if room == null or not is_online() or not _sends_position():
		if _awaiting_position:
			_flush_quest_events()  # no position will come here: nothing to wait for
		return
	var where := _level_position() if away else room.to_local(player.global_position)
	if _position_due(delta, where):
		room.send_position(where, RemotePlayer.now())
		if _awaiting_position:
			_flush_quest_events()


## Advances the send clock by `delta`: true when a position is due. The time past the interval is kept (at most one
## interval), so the client sends SEND_RATE times a second whatever the frame time (audit NET-03).
func _send_due(delta: float) -> bool:
	_since_send += delta
	if _since_send < 1.0 / SEND_RATE:
		return false
	_since_send = minf(_since_send - 1.0 / SEND_RATE, 1.0 / SEND_RATE)
	return true


## Advances the clocks by `delta`: true when `where` is to be sent now (NET-11): at a send time (_send_due), when it
## is more than SEND_THRESHOLD from the last position sent or POSITION_KEEPALIVE went by since. Then it counts as sent.
func _position_due(delta: float, where: Vector2) -> bool:
	_since_position += delta
	if not _send_due(delta):
		return false
	# Written so that a position that is not a number is sent as well (the server ignores it).
	if where.distance_to(_sent_position) <= SEND_THRESHOLD and _since_position < POSITION_KEEPALIVE:
		return false
	_sent_position = where
	_since_position = 0.0
	return true


## The player's position in the coordinates of the interior it is in.
func _level_position() -> Vector2:
	return _level_root.to_local(player.global_position) if _level_root != null else player.global_position


## In a room: a ping every PING_SECONDS, never two at once.
func _ping_tick(now: float) -> void:
	if now - _looped_at > PING_LOOP_GAP:
		_ping_open = false
	_looped_at = now
	if room_code.is_empty() or not is_online():
		_forget_ping()
	elif not _ping_open and now - _pinged_at >= PING_SECONDS:
		_pinged_at = now
		_ping_open = true
		lobby.send_ping()


## An answer that waited for a stopped game loop says nothing about the network: it is not counted.
func _on_pong() -> void:
	var now := float(clock.call())
	if not _ping_open or now - _looped_at > PING_LOOP_GAP:
		return
	_ping_open = false
	ping_ms = roundi((now - _pinged_at) * 1000.0)
	pinged.emit(ping_ms)


func _forget_ping() -> void:
	ping_ms = -1
	_ping_open = false


func _on_keepalive() -> void:
	_heard_at = float(clock.call())


## Keepalives come from here on: a link that dies before the first one is heard as silent too.
func _on_logged_in(_name: String, _major: String, _is_new: bool, _avatar_json: String) -> void:
	_on_keepalive()


## A login somewhere else took this session over (NET-07): the connection closes, after this message is handled.
func _on_taken_over() -> void:
	taken_over = true
	_close_now.call_deferred()


## The server tells of a lock (AccountLock) just before it refuses the login, which is waited for, or while the player is
## in the game, which ends here.
func _on_friends_event(kind: String, text: String) -> void:
	if kind != AccountLock.EVENT:
		return
	lock = AccountLock.parse(text)
	if _heard_at >= 0.0:
		_leave_locked.call_deferred(api)


## A server older than the notice refuses without one: the lock is shown without its end and reason.
func _on_login_refused(reason: LoginRules.Refusal) -> void:
	if reason == LoginRules.Refusal.BANNED:
		if lock == null:
			lock = AccountLock.parse("")
		_leave_locked.call_deferred(api)
	else:
		lock = null
	login_refused.emit(reason)


## Trying again could only be refused again: the connection closes and the login is forgotten, after this message is
## handled, unless something else happened to that connection meanwhile.
func _leave_locked(locked_api: SceneMultiplayer) -> void:
	if api != locked_api or api == null or lock == null:
		return
	forget_session()
	_close_connection()
	disconnected.emit()
	account_locked.emit(lock)


## SILENCE_SECONDS without a keepalive (NET-13), or without an answer while ConnectionWiring picks the session up: drop()
## says goodbye, but a dead link never answers it, so the connection is closed here as well. The next poll hears it as
## lost (_on_lost), and ConnectionWiring takes over.
func close_silent() -> void:
	_heard_at = -1.0
	_close_now()


## The link died before both sides agreed on the protocol version: Godot's timeouts miss one that dies between the opened
## WebSocket and the server's first message, and end the hello with a goodbye that a dead link never answers.
func _opening_stuck() -> bool:
	if api == null or _accepted:
		return false
	var steps := 1 if api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING else 2
	return float(clock.call()) - _fast_since > steps * api.auth_timeout + 1.0


## Closes the connection at once, whether the server answers the goodbye or not; it is then heard as lost.
func _close_now() -> void:
	drop()
	if api != null and api.multiplayer_peer != null:
		api.multiplayer_peer.close()


func _on_connected() -> void:
	_accepted = true
	notice.emit(CONNECTED_TEXT)
	connected.emit()


func _disconnect_if_same(target_api: SceneMultiplayer) -> void:
	if api == target_api:
		_close_connection()


## The server's hello (PD-082): the same version completes the connection; another one marks this build as outdated
## and the connection is dropped, which the shell hears as connect_failed.
func _on_auth(id: int, data: PackedByteArray) -> void:
	if NetProtocol.matches(data):
		api.complete_auth(id)
	else:
		outdated = true
		_on_failed()


func _on_failed() -> void:
	if _on_fast and not outdated:
		_open_own_address.call_deferred(api)
		return
	_disconnect_if_same.call_deferred(api)
	connect_failed.emit()


## The second address did not open: the server's own one, unless something else happened to that attempt meanwhile.
func _open_own_address(failed_api: SceneMultiplayer) -> void:
	if api == failed_api and api != null:
		_open(server_url, server_url, false)


func _on_lost() -> void:
	if lock != null:  # not lost: the server closed it after the notice, or this client did
		_leave_locked.call_deferred(api)
		return
	if _on_fast and not _logging_out and not taken_over and float(clock.call()) - _fast_since < FAST_TRIAL_SECONDS:
		_use_fast = false
	_disconnect_if_same.call_deferred(api)
	disconnected.emit()
	if not _logging_out:
		connection_lost.emit()


func _on_room_info(count: int, names: PackedStringArray) -> void:
	room_info.emit(count, names)


func _on_joined(code: String, joined_room: NetRoom) -> void:
	room = null  # The old room may have been despawned already.
	bench_reset.emit()
	room = joined_room
	room_code = code
	_sent_position = Vector2.INF
	_piano_sent = 0
	_last_room = [_join_name, RoomRules.PUBLIC_CODE if RoomRules.is_public(code) else code]
	if away:
		room.send_level(level_id)
	if not room.chat_received.is_connected(_on_room_chat):
		room.bench_answered.connect(bench_answered.emit)
		room.chat_received.connect(_on_room_chat)
		room.chat_refused.connect(_on_room_chat_refused)
		room.system_received.connect(system_message.emit)
		room.piano_session_received.connect(piano_session_received.emit)
		room.piano_notes_received.connect(piano_notes_received.emit)
		room.piano_finished_received.connect(piano_finished_received.emit)
		room.piano_clap_received.connect(piano_clap_received.emit)
		room.piano_duet_received.connect(piano_duet_received.emit)
	room_joined.emit(code)


## The player's own line confirms its message. A message sent again may be confirmed twice: its line shows once.
func _on_room_chat(sender_id: int, display_name: String, text: String, id: int) -> void:
	if id != 0:
		if _confirmed.has(id):
			return
		_confirmed.append(id)
		if _confirmed.size() > CONFIRMED_KEPT:
			_confirmed.remove_at(0)
		chat_confirmed.emit(id)
	chat_received.emit(sender_id, display_name, text)


func _on_room_chat_refused(id: int, reason: String) -> void:
	if id != 0:
		chat_refused.emit(id, reason)
	elif not reason.is_empty():
		system_message.emit(reason)


func _on_refused(reason: RoomRules.Refusal) -> void:
	join_refused.emit(reason)


func _on_round_result(result_json: String) -> void:
	var result: Variant = JSON.parse_string(result_json)
	if result is Dictionary:
		round_result.emit(result)


func _on_daily(state_json: String) -> void:
	var state: Variant = JSON.parse_string(state_json)
	if state is Dictionary:
		daily_received.emit(state)


## A Google login is picked up later with the session token, and a session login with the token that replaced it
## (SEC-L2); a dev login keeps its name, which never expires.
func _on_session(token: String) -> void:
	if _last_login.size() == 2 and str(_last_login[0]) in [NetLobby.LOGIN_GOOGLE, NetLobby.LOGIN_SESSION]:
		_last_login = [NetLobby.LOGIN_SESSION, token]
	session_received.emit(token)


func _on_profile(profile_json: String) -> void:
	var profile: Variant = JSON.parse_string(profile_json)
	if profile is Dictionary:
		profile_received.emit(profile)


## The student card was swiped at the gate (G12c): the server counts the day's check-in.
func report_checkin() -> void:
	if is_online() and room != null:
		lobby.report_checkin()


## Discord linking (PD-105): asks for the authorize URL, gives up the link that waits, or removes the link.
func request_discord_link() -> bool:
	if is_online():
		lobby.request_discord_link()
	return is_online()


func request_discord_cancel() -> void:
	if is_online():
		lobby.request_discord_cancel()


func request_discord_unlink() -> bool:
	if is_online():
		lobby.request_discord_unlink()
	return is_online()


## Thẻ SV's Hiện/Ẩn: whether friends see the linked Discord account (PD-105).
func request_discord_visibility(visible: bool) -> bool:
	if is_online():
		lobby.request_discord_visibility(visible)
	return is_online()


func _on_discord_status(status_json: String) -> void:
	var status: Variant = JSON.parse_string(status_json)
	if status is Dictionary:
		discord_status.emit(status)


## Asks for another member's mini card (G12c).
func request_profile(other_peer: int) -> void:
	if is_online() and room != null:
		lobby.request_profile(other_peer)


func _on_drl(state_json: String) -> void:
	var state: Variant = JSON.parse_string(state_json)
	if state is Dictionary:
		drl_received.emit(state)


func _on_board(board_json: String) -> void:
	var board: Variant = JSON.parse_string(board_json)
	if board is Dictionary:
		board_received.emit(board)


func _on_member_count(count: int) -> void:
	member_count_changed.emit(count)
