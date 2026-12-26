class_name NetServer
extends Node
## The headless game server (PD-047), root of scenes/net/server_main.tscn:
##   godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080
## Listens with WebSocketMultiplayerPeer and runs every room in this one process (G2b): the shared room "UIT", always
## open, and private rooms with a 6-character code, freed when the last member leaves (when its connection dropped,
## only after empty_room_grace, so that ConnectionWiring can put it back in the room). A client joins with a display
## name (RoomRules); once its room node exists it gets a RemotePlayer at the campus spawn point, visible only to the
## members of that room. The server decides every position (NetMovementRules) after the first one a member reports on
## the campus, which places it near where the server held it (SEC-M2). Chat (G2c) goes through ServerChat:
## checked, filtered and sent to the sender's room only, with system lines when a player joins or leaves a room.
## Accounts (G3): a peer must log in (ServerLogin: Google ID token, or a name with `--dev-login`) before it may join;
## accounts live in SQLite (AccountStore, `--db`), and the name a player joins with is saved to the account. A login of
## an account that is online elsewhere takes the session over (NET-07, _take_over).
## Progress (G5): ServerProgress keeps each player's first-quest progress and items, replaying the quest events the
## clients report. The student's new lanyard is set on the player's node, which sends the look to the room. A player
## inside an interior is `away`: hidden for the others. Shared interiors (G7, PD-050): in a level listed in
## SharedLevels the server keeps accepting positions, inside the level's box, and puts the player back where it left
## the campus when it comes out.
## Scores (G6b): ServerScores opens and checks minigame rounds, saves accepted ones, grants the headband and answers
## leaderboards.
## Daily challenges (PD-070): ServerDaily derives each player's three challenges of the day and their progress from
## the saved rounds; a finished day gives a title on the player's node.
## Friends (G10, PD-058): ServerFriends is the only writer of friendships; a player's friends who are online get
## their lists again when it enters a room or its connection ends.
## Moderation (PD-084): ServerModeration saves blocks and reports; a block keeps two players' chat, friend requests
## and invitations apart, and the mutes and bans the moderation CLI writes are read at each message and login; a ban
## also ends an online player's connection within a minute (OPS-02).
## Discord linking (PD-105): ServerDiscord links a player's Discord account through DiscordOAuth; Discord's redirect
## reaches HttpCallbackServer on `--http-port`, behind Caddy.
## Deploys (OPS-03): ServerMaintenance reads the deploy's notice beside the database every few seconds; while it is on,
## every player is told and no match or lesson starts.
## Abuse limits (SEC-M1, SEC-M6, SEC-L1): the server relays nothing between clients; a connection must log in within
## LOGIN_DEADLINE_SECONDS and has a login rate (LOGIN_RATE, closed after MAX_LOGIN_REFUSALS refusals); an account changes
## room at JOIN_RATE and makes the database requests of may_query at QUERY_RATE. What a limit holds back is dropped.

signal started(port: int)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal room_joined(peer_id: int, code: String)

const BENCHES: BenchPlaces = preload("res://data/net/bench_places.tres")
## main.tscn's SpawnPoint: the local Player starts there too.
const SPAWN := Vector2(-4, 70)
## Seconds between WebSocket pings to each client (G11): proxies such as Cloudflare close a connection that stays
## silent for about 100 s, which happens on the login and room screens and in private interiors.
const HEARTBEAT_INTERVAL := 30.0
## Seconds between two keepalives to each logged-in player (NET-13): the browser answers the pings above itself, so a
## client hears nothing of them; the keepalive tells it the link still works (NetClient.SILENCE_SECONDS).
const KEEPALIVE_SECONDS := 5.0
## Seconds an account whose connection ended in a shared room ("UIT2"…) is sent back to that room when it asks for the
## shared room, while the room has a place for it (NET-12), so that a short drop does not move it to "UIT".
const ROOM_HOLD_SECONDS := 30.0
## Seconds a connection stays open for the notice to arrive when another login took its session over (NET-07, _take_over)
## or its account was banned (OPS-02, _end_banned).
const TAKE_OVER_CLOSE_SECONDS := 2.0
## Seconds a connection may stay without logging in (SEC-L1); checked with each keepalive round. The login screen opens
## only once connected, so this leaves a player time to read it, open the privacy page or pass Google's checks.
const LOGIN_DEADLINE_SECONDS := 300.0
## Logins a connection may try: a burst, then one every two seconds; after MAX_LOGIN_REFUSALS refused ones (or held
## back by the rate) it is closed (SEC-M6).
const LOGIN_RATE := 0.5
const LOGIN_BURST := 5.0
const MAX_LOGIN_REFUSALS := 10
## Close codes of a client that ended the connection itself: NetClient.drop(), and the Web export's own close.
const LEFT_CODES := [1000, 3001]
## Accepted room joins of an account: ten at once, then one every two seconds (SEC-M6). Refused joins cost nothing;
## `_room_ready` does its work once per accepted join, so this bounds it too. The burst is generous because a join held
## back gets no answer: a quick room switch or a few reconnects in a row must never meet it.
const JOIN_RATE := 0.5
const JOIN_BURST := 10.0
## Joins an account may ask for, refused ones included: checking the name costs far more than the rest of a refusal, so
## a flood of bad joins would hold up every player. Nobody types codes this fast; one over it gets no answer.
const JOIN_TRY_RATE := 5.0
const JOIN_TRY_BURST := 30.0
## Database requests of an account through may_query (profile card, friends list, friend request, letters, letter
## sent, letter heard, rating, profile save, block, unblock): twenty at once, then two a second (SEC-M6). Each piano
## screen asks for the letters and the friends list, and a request held back may get no answer, hence the burst.
const QUERY_RATE := 2.0
const QUERY_BURST := 20.0
## Pings answered to a member in a room: a client sends one every NetClient.PING_SECONDS.
const PING_RATE := 1.0
const PING_BURST := 5.0
## Seconds where a player stood is held after it left a room (_position_holds). Its client keeps the player there for as
## long as the page is open, so this outlasts a tab left hidden or a laptop closed overnight.
const POSITION_HOLD_SECONDS := 86400.0
const POSITION_HOLD_FLUSH_SECONDS := 30.0
const POSITION_HOLD_REFRESH_SECONDS := POSITION_HOLD_SECONDS * 0.5

@export var lobby: NetLobby
## 0 reads the port from the command line (NetConfig).
@export var port: int = 0
## Off for tests, which call start() themselves.
@export var start_on_ready: bool = true
## Players per room (tests lower it).
@export var max_players: int = RoomRules.MAX_PLAYERS
## Seconds an emptied private room stays open after its last member's connection ended: the client connects again,
## logs in again and joins the same code (ConnectionWiring, which tries for about two minutes); a friend may come in
## meanwhile too.
@export var empty_room_grace: float = 600.0
## How many shared rooms ("UIT", "UIT2"…) may be open at once.
@export var max_public_rooms: int = RoomRules.MAX_PUBLIC_ROOMS
## Login by bare name (development only). Read from the command line when the server starts on ready.
@export var dev_login: bool = false
## The accounts database; tests keep the in-memory default.
@export var db_path: String = AccountStore.MEMORY
## The OAuth client ID that Google ID tokens must be issued for.
@export var client_id: String = ""
## The port of HttpCallbackServer (Discord's redirect, PD-105); 0 keeps it closed. Tests set it.
@export var http_port: int = 0
## The folder of the deploy's notice and of status.json (ServerMaintenance, OPS-03), and of the open private rooms
## (OpenRooms): the database's folder when the server starts on ready; "" keeps them off (tests set one).
@export var maintenance_dir: String = ""
## The deleted accounts' file (DeletedAccounts, SEC-L6): beside the database file; empty for none (a database in memory).
@export var deleted_accounts_path: String = ""
## The folder of the anonymous measurements (ServerMeasure, PX-49): beside the database file; empty for none (tests set one).
@export var measure_dir: String = ""
## The folder of the server's own health numbers (ServerHealth, PD-128): the same.
@export var health_dir: String = ""
var maintenance: ServerMaintenance
var _maintenance_timer: Timer
## The Discord app (NetConfig.discord_config); tests set it before start().
var discord_config: Dictionary = {}
var discord: ServerDiscord
## The webhooks of the server's own Discord posts (NetConfig.discord_feed_config); tests set it before start().
var discord_feed_config: Dictionary = {}
## Posts the weekly leaderboard and the notice of new reports (PD-116); null when no webhook is configured.
var discord_feed: ServerDiscordFeed
var http: HttpCallbackServer
## The admin page (PD-125): NetConfig.admin_config() and the port of its API (0: closed).
var admin_config: Dictionary = {}
@export var admin_port: int = 0
var admin: ServerAdmin
var admin_http: AdminHttpServer
## The questions and daily challenges the owner published.
var content: ServerContent
## The quest and item data the server replays progress with (the same as the client's Gameplay).
@export var quests: Array[QuestDefinition] = []
@export var item_catalog: ItemCatalog = preload("res://data/items/item_catalog.tres")
@export var items: Array[ItemDefinition] = []

var api: SceneMultiplayer
## The protocol version this server speaks (PD-082; tests set another one to play a newer server).
var protocol_version: int = NetProtocol.VERSION
var chat: ServerChat
var login: ServerLogin
var progress: ServerProgress
var scores: ServerScores
var piano: ServerPiano
var piano_duet: ServerPianoDuet
## The online matches of basketball, badminton, pool and table tennis.
var match_hub: ServerMatchHub
var classroom: ServerClassroom
var friends: ServerFriends
var meets: ServerMeets
var moderation: ServerModeration
var piano_mail: ServerPianoMail
## Drops old letters and expired sessions every hour (DATA-04).
var cleanup: ServerCleanup
var measure: ServerMeasure
## The days each account was online, and how the server is doing (PD-128).
var activity: ServerActivity
var health: ServerHealth
var daily: ServerDaily
var drl: ServerDrl
var accounts := AccountStore.new()
var google_keys: GoogleKeys
## Members only: peer → room code, and peer → display name.
var _room_of: Dictionary[int, String] = {}
var _names: Dictionary[int, String] = {}
## Private rooms: code → listed ("Công khai"). The friends list does not use it: it never tells a private room's code.
var _listed: Dictionary[String, bool] = {}
## Emptied private rooms waiting out empty_room_grace: code → the timer that closes it.
var _closing: Dictionary[String, SceneTreeTimer] = {}
## Server time (seconds) of each member's last accepted position.
var _last_seen: Dictionary[int, float] = {}
## Members spawned that have not reported a campus position yet: the first report says where the player stands (a
## player who joins again after a lost connection is not at the gate), near where the server holds it or the spawn
## point (NetMovementRules.place, SEC-M2).
var _unplaced: Dictionary[int, bool] = {}
## Members who just entered a shared level (PD-090) or came back to the campus from one: the first position they report
## there is taken near one of the level's arrival points, inside the level's box, because a level can have several doors
## (a floor of Tòa C: the entrance, the classroom door, the stairs) and the client stands at the one it used
## (_first_anchors).
var _arriving: Dictionary[int, bool] = {}
## Each member's distance budget (NetMovementRules.refill, SEC-M2), in pixels.
var _move_budget: Dictionary[int, float] = {}
## When each member was at the positions it reports, for the others to draw.
var _stamps: Dictionary[int, PositionStamp] = {}
## Account → {campus, level, at, placed, until: uptime}: where the player stood when it left its room (`campus`: on the
## campus; `at` in `level` when it was in a shared level), POSITION_HOLD_SECONDS long, so that in the next room, and in a
## session picked up again (NET-08) or taken over (NET-07), it starts there and its first positions are placed near it.
## `placed`: the peer whose campus position was already placed (0: none); in another room it just walks on (_on_room_ready).
var _position_holds: Dictionary[int, Dictionary] = {}
var _position_holds_dirty: bool = false
var _position_holds_checked_at: float = 0.0
var _position_holds_saved_at: float = 0.0
var _position_holds_loaded: bool = false
var unix_time: Callable = Time.get_unix_time_from_system
var shared_levels: SharedLevels = preload("res://data/net/shared_levels.tres")
## A seasonal event to run whatever the date (`--event-now`, dev builds only, G12e).
var event_now: StringName = &""
## Every classroom lesson asks the demo set (`--class-demo`).
var class_demo: bool = false
## The student number dev logins get (`--dev-mssv`, G12c).
var dev_mssv: String = ""
## Where each member inside an interior left the campus.
var _campus_position: Dictionary[int, Vector2] = {}
## Peers whose session a new login took over (NET-07) or whose account was banned (OPS-02): already cleaned up while
## their connection closes.
var _taken_over: Dictionary[int, bool] = {}
## Account → {code, until: uptime}: the shared room its connection ended in (ROOM_HOLD_SECONDS).
var _room_holds: Dictionary[int, Dictionary] = {}
## Seconds (tests replace it), and when the last keepalive went out.
var uptime: Callable = RemotePlayer.now
var _keepalive_at := -INF
## Peers not logged in yet → uptime when they connected (LOGIN_DEADLINE_SECONDS).
var _connected_at: Dictionary[int, float] = {}
## Peer → how many of its logins were refused or held back (MAX_LOGIN_REFUSALS).
var _login_refusals: Dictionary[int, int] = {}
var _login_limit := RateLimit.new(LOGIN_RATE, LOGIN_BURST)
var _join_limit := RateLimit.new(JOIN_RATE, JOIN_BURST)
var _join_tries := RateLimit.new(JOIN_TRY_RATE, JOIN_TRY_BURST)
var _query_limit := RateLimit.new(QUERY_RATE, QUERY_BURST)
var _ping_limit := RateLimit.new(PING_RATE, PING_BURST)


func _ready() -> void:
	if start_on_ready:
		var args := OS.get_cmdline_user_args()
		# `-- --mod <command>`: the owner's moderation command (PD-084) on the database, then quit; no server starts.
		if args.has(ModerationCli.MOD_FLAG):
			get_tree().quit(ModerationCli.main(args))
			return
		dev_login = NetConfig.dev_login(args)
		db_path = NetConfig.db_path(args)
		maintenance_dir = db_path.get_base_dir()
		deleted_accounts_path = db_path.get_base_dir().path_join(DeletedAccounts.FILE_NAME)
		measure_dir = db_path.get_base_dir().path_join(ServerMeasure.FOLDER)
		health_dir = db_path.get_base_dir().path_join(ServerHealth.FOLDER)
		client_id = NetConfig.google_client_id(args)
		event_now = NetConfig.event_now(args)
		dev_mssv = NetConfig.dev_mssv(args)
		class_demo = NetConfig.class_demo(args)
		http_port = NetConfig.http_port(args)
		discord_config = NetConfig.discord_config(NetConfig.discord_env())
		discord_feed_config = NetConfig.discord_feed_config(NetConfig.discord_env())
		admin_port = NetConfig.admin_port(args)
		admin_config = NetConfig.admin_config(NetConfig.admin_env(), args)
		# Nothing opens the database again later, so without it every login would be refused for good, even after a lock
		# ended. The server ends before it listens: Docker starts it again, and a deploy sees that it is not healthy.
		if not accounts.open(db_path):
			push_error("NetServer: cannot open the accounts database at %s; the server ends" % db_path)
			get_tree().quit(1)
			return
		start()


func start() -> Error:
	var peer := WebSocketMultiplayerPeer.new()
	var listen_port := port if port > 0 else NetConfig.server_port()
	var error := peer.create_server(listen_port)
	if error != OK:
		push_error("NetServer: cannot listen on port %d (%s)" % [listen_port, error_string(error)])
		return error
	api = SceneMultiplayer.new()
	# SEC-M1: clients only ever talk to the server; no packet or RPC of one client is forwarded to another.
	api.server_relay = false
	get_tree().set_multiplayer(api, lobby.get_path())
	api.multiplayer_peer = peer
	# PD-082: both sides say their protocol version before any RPC. A peer with another version (or an old build that
	# says nothing) is never completed, so SceneMultiplayer drops it after auth_timeout.
	api.auth_callback = func(id: int, data: PackedByteArray) -> void:
		if NetProtocol.matches(data, protocol_version):
			api.complete_auth(id)
	api.peer_authenticating.connect(func(id: int) -> void: api.send_auth(id, NetProtocol.hello(protocol_version)))
	chat = ServerChat.new(lobby, ChatRules.load_words())
	if not accounts.is_open() and not accounts.open(db_path):
		push_error("NetServer: cannot open the accounts database at %s; logins will be refused" % db_path)
	elif accounts.is_open():
		var again := DeletedAccounts.reapply(deleted_accounts_path, accounts, int(Time.get_unix_time_from_system()))
		if again > 0:
			print("NetServer: deleted again %d account(s) a restored backup brought back (SEC-L6)" % again)
	if google_keys == null:
		google_keys = GoogleKeys.new()
		google_keys.name = "GoogleKeys"
		add_child(google_keys)
	login = ServerLogin.new(lobby, accounts, google_keys, dev_login, client_id)
	login.dev_mssv = dev_mssv
	login.blocked_words = chat.words
	login.take_over = _take_over
	var defs: Array[ItemDefinition] = items if not items.is_empty() else (item_catalog.items if item_catalog != null else ([] as Array[ItemDefinition]))
	progress = ServerProgress.new(lobby, accounts, login, quests, defs)
	progress.room_of = room_of
	login.progress = progress
	progress.look_changed.connect(_on_look_changed)
	lobby.quest_event_reported.connect(progress.report)
	lobby.quest_event_reported.connect(_on_travel_reported)
	progress.quest_finished.connect(_on_quest_finished)
	scores = ServerScores.new(lobby, accounts, login, progress, room_of, members)
	lobby.round_open_requested.connect(scores.open_round)
	lobby.round_finish_requested.connect(scores.finish_round)
	lobby.board_requested.connect(scores.board)
	daily = ServerDaily.new(lobby, accounts, login)
	scores.round_saved.connect(_refresh_daily)
	piano = ServerPiano.new(lobby, scores, room_of, members)
	scores.round_recorded.connect(piano.round_recorded)
	piano_duet = ServerPianoDuet.new(lobby, scores, piano, room_of, members, func(peer_id: int) -> String: return _names.get(peer_id, ""))
	match_hub = ServerMatchHub.new(lobby, login, accounts, scores, room_of, members, func(peer_id: int) -> String: return _names.get(peer_id, ""))
	if not get_tree().physics_frame.is_connected(match_hub.tick):
		get_tree().physics_frame.connect(match_hub.tick)
	classroom = ServerClassroom.new(lobby, room_of, members, func(peer_id: int) -> String: return _names.get(peer_id, ""))
	classroom.scores = scores
	classroom.demo = class_demo
	classroom.avatar_of = login.avatar_of
	classroom.account_of = login.account_of
	daily.extra_title = classroom.champion_title
	if not get_tree().physics_frame.is_connected(classroom.tick):
		get_tree().physics_frame.connect(classroom.tick)
	# A saved game may end a quest step (PX-09), before its ĐRL is told.
	scores.round_recorded.connect(func(peer_id: int, _game: String, _info: Dictionary) -> void: progress.played(peer_id))
	match_hub.basketball.match_saved.connect(_on_match_saved)
	match_hub.badminton.match_saved.connect(_on_match_saved)
	match_hub.pool.match_saved.connect(_on_match_saved)
	match_hub.lobbies.match_saved.connect(_on_match_saved)
	classroom.lesson_saved.connect(func(peer_id: int, _row: int, _step: int, _others: Array) -> void: progress.played(peer_id))
	drl = ServerDrl.new(lobby, accounts, login, progress, daily, room_of)
	scores.round_recorded.connect(drl.on_round)
	match_hub.basketball.match_saved.connect(drl.on_match)
	match_hub.badminton.match_saved.connect(drl.on_match.bind(BadmintonScoreGame.GAME))
	match_hub.pool.match_saved.connect(drl.on_match.bind(PoolScoreGame.GAME))
	match_hub.lobbies.match_saved.connect(drl.on_match)
	classroom.lesson_saved.connect(drl.on_lesson)
	progress.progress_changed.connect(drl.on_progress)
	daily.forced_event = event_now
	drl.multiplier = func(game: String) -> float:
		return SeasonRules.multiplier(daily.active_event(int(drl.clock.call())), game)
	drl.state_sent.connect(_on_drl_sent)
	lobby.checkin_reported.connect(func(peer_id: int) -> void:
		# The gate is on the campus: a swipe reported from elsewhere, or far from the gate, is not counted.
		var node := lobby.room(room_of(peer_id)).player_node(peer_id) if not room_of(peer_id).is_empty() else null
		if node != null and node.level_id == &"" and NetMovementRules.is_at_gate(node.net_position):
			drl.on_checkin(peer_id))
	lobby.profile_requested.connect(_on_profile_requested)
	drl.graduated.connect(_on_graduated)
	daily.titles = _titles_of
	friends = ServerFriends.new(lobby.get_node("Friends") as NetFriends, accounts, login, room_of, members,
			func(peer_id: int) -> String: return _names.get(peer_id, ""))
	friends.busy_for_invite = match_hub.lobbies.busy_for_invite
	meets = ServerMeets.new(lobby.get_node("Friends") as NetFriends, login, room_of,
			func(peer_id: int) -> String: return _names.get(peer_id, ""))
	if not get_tree().physics_frame.is_connected(meets.tick):
		get_tree().physics_frame.connect(meets.tick)
	moderation = ServerModeration.new(lobby.get_node("Friends") as NetFriends, accounts, login, chat, room_of,
			func(peer_id: int) -> String: return _names.get(peer_id, ""))
	moderation.list_changed = friends.push
	moderation.whispers_between = friends.whispers_between
	# OPS-02: a ban written while the player is online ends its connection; it cannot log in again (ServerLogin).
	moderation.kick = _end_banned
	login.tell_ban = moderation.tell_ban
	if not get_tree().physics_frame.is_connected(moderation.tick):
		get_tree().physics_frame.connect(moderation.tick)
	friends.banned = moderation.is_banned
	meets.banned = moderation.is_banned
	friends.blocked = moderation.accounts_blocked
	meets.blocked = moderation.accounts_blocked
	moderation.cut = func(a: int, b: int) -> void:
		meets.cut(a, b)
		for pair: Array in [[a, b], [b, a]]:
			match_hub.lobbies.cut(pair[0], pair[1])
			match_hub.basketball.uninvite(pair[0], pair[1])
			meets.revoke_match(pair[0], pair[1])
	friends.screen = chat.screen
	friends.already_sent = chat.already_sent
	friends.can_send = chat.can_send
	friends.may_query = may_query
	moderation.may_query = may_query
	match_hub.may_query = may_query
	# As a lost connection: the match holds the seat, and a client still there hears the close and picks its session up.
	match_hub.silent = func(peer_id: int) -> void: api.multiplayer_peer.disconnect_peer(peer_id)
	chat.account_of = login.account_of
	chat.name_of = func(peer_id: int) -> String: return _names.get(peer_id, "")
	chat.greeted = func(peer_id: int, member: int) -> void:
		(lobby.get_node("Friends") as NetFriends).send_event(member, "greeted", _names.get(peer_id, ""))
	match_hub.lobbies.blocked = moderation.accounts_blocked
	match_hub.lobbies.banned = moderation.is_banned
	match_hub.basketball.blocked = moderation.is_blocked
	match_hub.basketball.banned = moderation.is_banned
	piano.blocked = moderation.is_blocked
	piano.muted_until = moderation.muted_until
	piano_duet.blocked = moderation.is_blocked
	piano_mail = ServerPianoMail.new(lobby.get_node("Friends") as NetFriends, accounts, login,
			func(peer_id: int) -> String: return _names.get(peer_id, ""))
	piano_mail.blocked = moderation.accounts_blocked
	piano_mail.may_query = may_query
	cleanup = ServerCleanup.new(accounts)
	_start_measure()
	if not get_tree().physics_frame.is_connected(cleanup.tick):
		get_tree().physics_frame.connect(cleanup.tick)
	if not get_tree().physics_frame.is_connected(keepalive_tick):
		get_tree().physics_frame.connect(keepalive_tick)
	_start_discord()
	_start_discord_feed()
	_start_health()
	_start_maintenance()
	lobby.ping_received.connect(_on_ping)
	content = ServerContent.new(accounts, classroom, daily)
	if accounts.is_open():
		content.load_published()
	_start_admin()
	lobby.login_requested.connect(_on_login_requested)
	lobby.logout_requested.connect(_on_logout_requested)
	lobby.logout_everywhere_requested.connect(_on_logout_everywhere_requested)
	lobby.account_deletion_requested.connect(_on_account_deletion_requested)
	lobby.profile_save_requested.connect(func(peer_id: int, display_name: String, major: String, avatar_json: String) -> void:
		# A look saved in a room (the wardrobe, G5b) shows on the player's node at once.
		if may_query(peer_id) and login.save_profile(peer_id, display_name, major, avatar_json) == LoginRules.Refusal.NONE:
			_on_look_changed(peer_id, login.avatar_of(peer_id)))
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	lobby.rooms_requested.connect(_on_rooms_requested)
	lobby.join_requested.connect(_on_join_requested)
	lobby.room_ready.connect(_on_room_ready)
	# Without its database the server knows no account: the file is left as it is.
	_position_holds_loaded = accounts.is_open()
	if _position_holds_loaded:
		_load_position_holds()
	var start_now := float(uptime.call())
	_position_holds_checked_at = start_now
	_position_holds_saved_at = start_now
	_open_room(RoomRules.PUBLIC_CODE)
	for code in OpenRooms.read(maintenance_dir):
		_open_room(code)
		_listed[code] = false
		_close_later(code)
	print("NetServer: listening on port %d%s" % [listen_port, " (dev login on)" if dev_login else ""])
	started.emit(listen_port)
	return OK


func stop() -> void:
	if api == null:
		return
	if _position_holds_loaded:
		_save_position_holds()
		_position_holds_loaded = false
	# The branch keeps this API registered (SceneTree has no unregister). An offline peer makes it inert, so freeing
	# the rooms' players afterwards sends nothing on the closed socket.
	api.multiplayer_peer.close()
	api.multiplayer_peer = OfflineMultiplayerPeer.new()
	api = null
	if match_hub != null and get_tree().physics_frame.is_connected(match_hub.tick):
		get_tree().physics_frame.disconnect(match_hub.tick)
	if meets != null and get_tree().physics_frame.is_connected(meets.tick):
		get_tree().physics_frame.disconnect(meets.tick)
	if classroom != null and get_tree().physics_frame.is_connected(classroom.tick):
		get_tree().physics_frame.disconnect(classroom.tick)
	if moderation != null and get_tree().physics_frame.is_connected(moderation.tick):
		get_tree().physics_frame.disconnect(moderation.tick)
	if cleanup != null and get_tree().physics_frame.is_connected(cleanup.tick):
		get_tree().physics_frame.disconnect(cleanup.tick)
	if get_tree().physics_frame.is_connected(keepalive_tick):
		get_tree().physics_frame.disconnect(keepalive_tick)
	if discord != null and get_tree().process_frame.is_connected(discord.tick):
		get_tree().process_frame.disconnect(discord.tick)
	if discord_feed != null:
		if get_tree().physics_frame.is_connected(discord_feed.tick):
			get_tree().physics_frame.disconnect(discord_feed.tick)
		discord_feed.queue_free()
		discord_feed = null
	if http != null:
		http.stop()
	if admin_http != null:
		admin.stopped = true
		admin_http.stop()
	if _maintenance_timer != null:
		_maintenance_timer.stop()
	if measure != null:
		measure.close_all()
	if activity != null:
		if get_tree().physics_frame.is_connected(activity.tick):
			get_tree().physics_frame.disconnect(activity.tick)
		activity.close_all()
	if health != null:
		if get_tree().physics_frame.is_connected(_health_tick):
			get_tree().physics_frame.disconnect(_health_tick)
		health.stop()
	accounts.close()


func _exit_tree() -> void:
	stop()


## Every KEEPALIVE_SECONDS, on `physics_frame`: a keepalive to each logged-in player (NET-13), and the connections
## that did not log in within LOGIN_DEADLINE_SECONDS are closed (SEC-L1).
func keepalive_tick() -> void:
	var now := float(uptime.call())
	if not keepalive_due(now - _keepalive_at):
		return
	_keepalive_at = now
	if _position_holds_loaded and now - _position_holds_checked_at >= POSITION_HOLD_FLUSH_SECONDS:
		_position_holds_checked_at = now
		if now - _position_holds_saved_at >= POSITION_HOLD_REFRESH_SECONDS and not _room_of.is_empty():
			_position_holds_dirty = true
		_drop_expired_holds()  # also while nobody plays: the file keeps no one longer than POSITION_HOLD_SECONDS
		if _position_holds_dirty:
			_save_position_holds()
	for peer in login.logged_in_peers():
		lobby.send_keepalive(peer)
	for peer: int in _connected_at.keys():
		if login.is_logged_in(peer):
			_connected_at.erase(peer)
		elif now - _connected_at[peer] >= LOGIN_DEADLINE_SECONDS:
			_connected_at.erase(peer)
			api.multiplayer_peer.disconnect_peer(peer)


## True, and one request counted, if the peer may make one more database request now (QUERY_RATE per account; a peer
## not logged in counts by its connection).
func may_query(peer_id: int) -> bool:
	var account := login.account_of(peer_id)
	return _query_limit.allow(account if account != 0 else -peer_id, float(uptime.call()))


func _on_ping(peer_id: int) -> void:
	if not room_of(peer_id).is_empty() and _ping_limit.allow(peer_id, float(uptime.call())):
		lobby.send_pong(peer_id)


## True when `seconds` have gone by since the last keepalive.
static func keepalive_due(seconds: float) -> bool:
	return seconds >= KEEPALIVE_SECONDS


## The members of room `code`, in join order.
func members(code: String) -> Array[int]:
	var result: Array[int] = []
	for peer in _room_of:
		if _room_of[peer] == code:
			result.append(peer)
	return result


func room_of(peer_id: int) -> String:
	return _room_of.get(peer_id, "")


func _open_room(code: String) -> NetRoom:
	var room := lobby.ensure_room(code)
	if not room.position_submitted.is_connected(_on_position_submitted):
		room.position_submitted.connect(_on_position_submitted.bind(code))
		room.chat_submitted.connect(_on_chat_submitted.bind(code))
		room.level_submitted.connect(_on_level_submitted.bind(code))
		room.bench_submitted.connect(_on_bench_submitted.bind(code))
		room.piano_session_submitted.connect(piano.session.bind(code))
		room.piano_notes_submitted.connect(piano.notes.bind(code))
		room.piano_clap_submitted.connect(piano.clap.bind(code))
		room.piano_duet_asked.connect(piano_duet.ask.bind(code))
		match_hub.bind_room(room, code)
		room.classroom.sit_requested.connect(classroom.sit.bind(code))
		room.classroom.stand_requested.connect(classroom.stand.bind(code))
		room.classroom.action_requested.connect(classroom.act.bind(code))
		room.classroom.state_requested.connect(classroom.request_state.bind(code))
	return room


func _on_peer_connected(peer_id: int) -> void:
	var ws := api.multiplayer_peer as WebSocketMultiplayerPeer
	var socket := ws.get_peer(peer_id) if ws != null else null
	if socket != null:
		socket.heartbeat_interval = HEARTBEAT_INTERVAL
	_connected_at[peer_id] = float(uptime.call())
	measure.opened(peer_id)
	health.count("opened")
	login.greet(peer_id)
	peer_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	_connected_at.erase(peer_id)
	_login_refusals.erase(peer_id)
	_login_limit.forget(peer_id)
	_ping_limit.forget(peer_id)
	# Before the clean-up: a client that closed the connection itself (a page left, hidden for a while or loaded again)
	# lost nothing. After a lost network there is no code, or another one.
	var socket := (api.multiplayer_peer as WebSocketMultiplayerPeer).get_peer(peer_id)
	activity.closed(peer_id, socket != null and socket.get_close_code() in LEFT_CODES)
	if not _taken_over.erase(peer_id):
		_clean_up(peer_id)


## The account of `old_peer` logged in again on another connection (NET-07): the old client is told, so that it does not
## connect again by itself, and cleaned up as a lost connection, so that the new one gets the round, seats and room held
## for it. The old client closes its connection on the notice; the server closes it TAKE_OVER_CLOSE_SECONDS later (a
## connection closed at once may lose the notice on its way: a client drops what it has not read when it sees the close).
func _take_over(old_peer: int) -> void:
	lobby.send_taken_over(old_peer)
	_end_told(old_peer)


## The account of an online peer was banned (OPS-02): the client is told until when and why, so that it shows the lock
## and not a lost connection, and the peer is out of the game at once. The server closes the connection as above.
func _end_banned(peer_id: int) -> void:
	var account := login.account_of(peer_id)
	if account != 0:
		moderation.tell_ban(peer_id, account, int(accounts.restrictions(account).get("banned_until", 0)))
	_end_told(peer_id)


## Ends the play of a peer that was just told why; the connection closes TAKE_OVER_CLOSE_SECONDS later.
func _end_told(peer_id: int) -> void:
	_clean_up(peer_id)
	_taken_over[peer_id] = true
	var closing := api
	get_tree().create_timer(TAKE_OVER_CLOSE_SECONDS).timeout.connect(func() -> void:
		if api == closing and api.get_peers().has(peer_id):
			api.multiplayer_peer.disconnect_peer(peer_id))


## What a peer whose connection ended leaves behind: its room as a drop, its login and what it waited for.
func _clean_up(peer_id: int) -> void:
	var account := login.account_of(peer_id)
	_leave(peer_id, true)
	_names.erase(peer_id)
	login.forget(peer_id)
	if account != 0:
		friends.presence_changed(account)
	moderation.forget(account)
	piano_mail.forget(peer_id)
	scores.forget(peer_id)
	drl.forget(peer_id)
	measure.closed(peer_id)
	activity.closed(peer_id)
	peer_left.emit(peer_id)


## The server's own Discord posts (PD-116): on only with a webhook URL. The log says which parts, never a URL.
func _start_discord_feed() -> void:
	var feed := ServerDiscordFeed.new(accounts, discord_feed_config)
	if not feed.is_on():
		feed.free()
		return
	discord_feed = feed
	discord_feed.name = "DiscordFeed"
	add_child(discord_feed)
	moderation.report_saved = discord_feed.report_added
	if not get_tree().physics_frame.is_connected(discord_feed.tick):
		get_tree().physics_frame.connect(discord_feed.tick)
	print("discord_feed: on (leaderboard %s, reports %s)" % ["on" if not discord_feed.feed_url.is_empty() else "off",
			"on" if not discord_feed.mod_url.is_empty() else "off"])


## Discord linking (PD-105): the helper, its OAuth client when the configuration is complete, and the HTTP port.
func _start_discord() -> void:
	var oauth: DiscordOAuth = null
	if bool(discord_config.get("enabled", false)):
		oauth = DiscordOAuth.new()
		oauth.name = "DiscordOAuth"
		oauth.client_id = str(discord_config.client_id)
		oauth.client_secret = str(discord_config.client_secret)
		oauth.redirect_uri = str(discord_config.redirect_uri)
		add_child(oauth)
	elif not discord_config.has("reason"):
		discord_config["reason"] = "not configured"
	discord = ServerDiscord.new(lobby, accounts, login, discord_config, oauth)
	login.discord = discord
	lobby.discord_link_requested.connect(discord.request_link)
	lobby.discord_cancel_requested.connect(discord.cancel)
	lobby.discord_unlink_requested.connect(discord.unlink)
	lobby.discord_visibility_requested.connect(discord.set_visible)
	if not get_tree().process_frame.is_connected(discord.tick):
		get_tree().process_frame.connect(discord.tick)
	if http_port > 0:
		http = HttpCallbackServer.new()
		http.name = "HttpCallback"
		http.health = discord.health
		http.error_page = DiscordCallbackPage.for_status
		http.callback_received.connect(discord.handle_callback)
		http.start_received.connect(discord.handle_start)
		add_child(http)
		var error := http.listen(http_port)
		if error != OK:
			push_error("NetServer: cannot open the HTTP callback port %d (%s)" % [http_port, error_string(error)])
	print("NetServer: %s, HTTP callback port %s" % [discord.describe(), str(http_port) if http_port > 0 else "closed"])


## The admin page's API (PD-125), on its own port: nothing listens unless the port and the configuration are set.
func _start_admin() -> void:
	if admin_port <= 0 or not bool(admin_config.get("enabled", false)):
		if admin_port > 0:
			print("NetServer: admin page off (%s)" % str(admin_config.get("reason", "not configured")))
		return
	admin = ServerAdmin.new(accounts, google_keys, admin_config, content, login)
	admin.room_of = room_of
	admin.playing = func() -> Dictionary: return {"matches": match_hub.playing(), "lessons": classroom.lessons()}
	admin.kick = moderation.kick
	admin.log_out = _on_logout_everywhere_requested
	admin.show_numbers(health, get_tree().process_frame, measure_dir)
	admin_http = AdminHttpServer.new()
	admin_http.name = "AdminHttp"
	admin_http.request_received.connect(admin.handle)
	add_child(admin_http)
	var error := admin_http.listen(admin_port, "127.0.0.1" if bool(admin_config.dev) else "*")
	if error != OK:
		push_error("NetServer: cannot open the admin port %d (%s)" % [admin_port, error_string(error)])
		print("NetServer: admin page off (cannot open its port)")
		return
	print("NetServer: admin page on, port %d, %d admin(s)%s" % [admin_port, (admin_config.hashes as PackedStringArray).size(),
			", dev login without Google" if bool(admin_config.dev) else ""])


## Anonymous measurements (PX-49): the server sees every step itself but the loading time, the link and the frame rate.
func _start_measure() -> void:
	measure = ServerMeasure.new(measure_dir)
	cleanup.measure = measure
	lobby.quest_event_reported.connect(measure.report)
	room_joined.connect(func(peer_id: int, _code: String) -> void: measure.in_room(peer_id))
	progress.progress_changed.connect(func(peer_id: int) -> void:
		measure.quest_step(peer_id, progress.state_of(peer_id).step_of(ServerProgress.FIRST_QUEST)))
	scores.round_opened.connect(measure.play_started)
	scores.round_recorded.connect(func(peer_id: int, game: String, _info: Dictionary) -> void: measure.play_finished(peer_id, game))
	classroom.lesson_saved.connect(func(peer_id: int, _row: int, _step: int, _others: Array) -> void:
		measure.played(peer_id, ClassRules.GAME_ID))


## How the server is doing and who was online on which day (PD-128).
func _start_health() -> void:
	activity = ServerActivity.new(accounts)
	health = ServerHealth.new(health_dir)
	cleanup.health = health
	activity.came_back = health.count.bind("back")
	health.look = func() -> Dictionary:
		return {"online": login.logged_in_peers().size(), "matches": match_hub.playing(), "lessons": classroom.lessons()}
	health.clients = measure.live
	health.database_answers = func() -> bool: return accounts.is_open() and accounts.read("SELECT 1 FROM meta LIMIT 1") != null
	if discord_feed != null:
		health.post = discord_feed.alert
	health.start(ServerMaintenance.take_restart(maintenance_dir))
	if not get_tree().physics_frame.is_connected(activity.tick):
		get_tree().physics_frame.connect(activity.tick)
	if not get_tree().physics_frame.is_connected(_health_tick):
		get_tree().physics_frame.connect(_health_tick)


func _health_tick() -> void:
	health.tick(Time.get_ticks_usec())


func _start_maintenance() -> void:
	maintenance = ServerMaintenance.new(maintenance_dir, int(Time.get_unix_time_from_system()))
	if maintenance_dir.is_empty():
		return
	if _maintenance_timer == null:
		_maintenance_timer = Timer.new()
		_maintenance_timer.name = "Maintenance"
		_maintenance_timer.wait_time = ServerMaintenance.CHECK_SECONDS
		_maintenance_timer.timeout.connect(check_maintenance)
		add_child(_maintenance_timer)
	_maintenance_timer.start()
	check_maintenance()


## Every few seconds (OPS-03): while the deploy's notice is on, each logged-in player is told once and no match or
## lesson starts; then status.json says who is online and what is being played.
func check_maintenance() -> void:
	var now := int(Time.get_unix_time_from_system())
	var on := maintenance.read()
	match_hub.paused = on
	classroom.paused = on
	var peers := login.logged_in_peers()
	for peer in maintenance.to_tell(peers):
		lobby.send_announcement(peer, maintenance.message(now), false)
	if on:
		activity.flush()  # the server is about to be stopped without a last word
		if _position_holds_loaded and _position_holds_dirty:
			_save_position_holds()
	maintenance.write_status(now, peers.size(), match_hub.playing(), classroom.lessons())


## A login held back by the rate counts as refused; a connection with MAX_LOGIN_REFUSALS of them is closed (SEC-M6).
func _on_login_requested(peer_id: int, kind: String, value: String) -> void:
	if _taken_over.has(peer_id):
		return  # this connection is being closed (NET-07, OPS-02): nothing would clean up after another login
	if not _login_limit.allow(peer_id, float(uptime.call())):
		_count_login_refusal(peer_id)
		return
	if login.is_logged_in(peer_id):
		return
	measure.login_asked(peer_id)
	var refusal: LoginRules.Refusal = await login.login(peer_id, kind, value,
			func() -> bool: return api != null and api.get_peers().has(peer_id))
	if refusal != LoginRules.Refusal.NONE:
		if not _login_refusals.has(peer_id):
			health.count("refused")  # once for a connection, or one client could raise the alert
		_count_login_refusal(peer_id)
	elif login.is_logged_in(peer_id):
		_connected_at.erase(peer_id)
		measure.logged_in(peer_id, login.account_of(peer_id), progress.state_of(peer_id).step_of(ServerProgress.FIRST_QUEST))
		activity.opened(peer_id, login.account_of(peer_id))
		health.count("logins")
		scores.resume(peer_id)  # a round left open by a lost connection (NET-06)


func _count_login_refusal(peer_id: int) -> void:
	if api == null or not api.get_peers().has(peer_id):
		return
	var count: int = _login_refusals.get(peer_id, 0) + 1
	_login_refusals[peer_id] = count
	if count >= MAX_LOGIN_REFUSALS:
		api.multiplayer_peer.disconnect_peer(peer_id)


## Logout (PD-088): the session is deleted and the player leaves its room as a leave, not a drop (an emptied private
## room closes now); then the connection closes and the usual disconnect clean-up runs.
func _on_logout_requested(peer_id: int) -> void:
	discord.end_account(login.account_of(peer_id))
	activity.closed(peer_id, true)
	login.logout(peer_id)
	_leave(peer_id)
	api.multiplayer_peer.disconnect_peer(peer_id)


## Đăng xuất mọi nơi (SEC-L2): every session of the account is deleted, so that no other device logs in with its token
## (one that is online is this peer: one connection per account, NET-07), then as a logout.
func _on_logout_everywhere_requested(peer_id: int) -> void:
	if login.is_logged_in(peer_id):
		login.logout_everywhere(peer_id)
		_on_logout_requested(peer_id)


## The peer deletes its account (PD-100). It is logged out first, so that nothing it still sends, and no clean-up after it,
## writes to the account again.
func _on_account_deletion_requested(peer_id: int) -> void:
	var account := login.account_of(peer_id)
	if account == 0:
		return
	var others := accounts.friends_of(account) + accounts.requests_to(account) + accounts.requests_from(account)
	var google_sub := str(accounts.player(account).get("google_sub", ""))
	discord.delete_account(account)
	activity.forget(peer_id)
	_leave(peer_id)
	_position_holds.erase(account)
	_position_holds_dirty = true
	_save_position_holds()
	login.forget(peer_id)
	moderation.forget(account)
	var now := int(Time.get_unix_time_from_system())
	if not accounts.delete_account(account, now):
		push_error("NetServer: account %d was not deleted" % account)
	elif not deleted_accounts_path.is_empty() and not DeletedAccounts.record(deleted_accounts_path, account, google_sub, now):
		push_error("NetServer: could not record the deletion of account %d in %s" % [account, deleted_accounts_path])
	for other in others:
		friends.push(int(other.player_id))
	api.multiplayer_peer.disconnect_peer(peer_id)


## Who is in the shared room the peer would join now (the first one with a free place). Only for a logged-in peer
## (SEC-L1): the client asks after its login, and the names are not for anyone who merely connects.
func _on_rooms_requested(peer_id: int) -> void:
	if not login.is_logged_in(peer_id):
		return
	var names := PackedStringArray()
	var code := _shared_room_for(peer_id)
	for member in members(code if not code.is_empty() else RoomRules.PUBLIC_CODE):
		names.append(_names[member])
	lobby.send_room_info(peer_id, names.size(), names)


## The first shared room ("UIT", "UIT2"…) with a place for the peer and, given its `name`, no other member with that
## name (RoomRules.is_taken, SEC-04): a second "Huy" goes on to the next shared room. "" when there is none. The room
## may not exist yet: the caller opens it.
func _public_room_for(peer_id: int, name: String = "") -> String:
	for number in range(1, max_public_rooms + 1):
		var code := RoomRules.public_code(number)
		if _has_place(code, peer_id, name):
			return code
	return ""


## The shared room the peer joins: the one its account's connection ended in less than ROOM_HOLD_SECONDS ago, while it
## has a place (NET-12), or else the first with one (_public_room_for).
func _shared_room_for(peer_id: int, name: String = "") -> String:
	var held: Dictionary = _room_holds.get(login.account_of(peer_id), {})
	if not held.is_empty() and float(uptime.call()) <= float(held.until) and _has_place(str(held.code), peer_id, name):
		return str(held.code)
	return _public_room_for(peer_id, name)


## Room `code` has a place for the peer and, given its `name`, no other member with that name.
func _has_place(code: String, peer_id: int, name: String) -> bool:
	var others := members(code).filter(func(member: int) -> bool: return member != peer_id)
	return others.size() < max_players and (name.is_empty() or not RoomRules.is_taken(name, _names_of(others)))


func _names_of(peers: Array) -> PackedStringArray:
	return PackedStringArray(peers.map(func(member: int) -> String: return _names[member]))


## A name or code far longer than a valid one is refused before any work on it (SEC-H1). Only an accepted join spends
## from the account's JOIN_RATE (SEC-M6); one over it is dropped, and no room is opened for it.
func _on_join_requested(peer_id: int, display_name: String, code: String, create: bool, listed: bool) -> void:
	if not login.is_logged_in(peer_id):
		lobby.send_refused(peer_id, RoomRules.Refusal.NOT_LOGGED_IN)
		return
	if not _join_tries.allow(login.account_of(peer_id), float(uptime.call())):
		return
	if display_name.length() > ServerLogin.NAME_RECEIVED_MAX:
		lobby.send_refused(peer_id, RoomRules.Refusal.BAD_NAME)
		return
	if code.length() > RoomRules.CODE_LENGTH * 4:
		lobby.send_refused(peer_id, RoomRules.Refusal.BAD_CODE)
		return
	var name := RoomRules.clean_name(display_name)
	if not RoomRules.is_allowed_name(name, chat.words):
		lobby.send_refused(peer_id, RoomRules.Refusal.BAD_NAME)
		return
	var target := RoomRules.PUBLIC_CODE
	# A room the join opens (a new private room, or a shared one not open yet): only once the join is accepted.
	var opening := false
	if create:
		if not RoomRules.is_valid_name(name):
			lobby.send_refused(peer_id, RoomRules.Refusal.BAD_NAME)
			return
		var taken := {}
		for child in lobby.get_children():
			taken[String(child.name).trim_prefix(NetLobby.PREFIX)] = true
		target = RoomRules.new_code(taken)
		opening = true
	elif RoomRules.normalize_code(code) != RoomRules.PUBLIC_CODE:
		target = RoomRules.normalize_code(code)
		if RoomRules.is_valid_name(name) and not RoomRules.is_private_code(target):
			lobby.send_refused(peer_id, RoomRules.Refusal.BAD_CODE)
			return
	else:
		# The shared room: "UIT", or the first of its overflow rooms with a free place and the name free (opened when
		# needed).
		var free := _shared_room_for(peer_id, name)
		if RoomRules.is_valid_name(name) and not free.is_empty():
			target = free
			opening = true
	var others := members(target).filter(func(member: int) -> bool: return member != peer_id)
	var reason := RoomRules.check_join(name, opening or lobby.room(target) != null, others.size(), max_players)
	# Two members of a room never share a name (SEC-04): a private room, or every shared room, already has it.
	if reason == RoomRules.Refusal.NONE and RoomRules.is_taken(name, _names_of(others)):
		reason = RoomRules.Refusal.NAME_TAKEN
	if reason != RoomRules.Refusal.NONE:
		lobby.send_refused(peer_id, reason)
		return
	if not _join_limit.allow(login.account_of(peer_id), float(uptime.call())):
		return
	if opening:
		_open_room(target)
		if create:
			_listed[target] = listed
			OpenRooms.write(maintenance_dir, _listed.keys())
	_leave(peer_id, false, target)
	_closing.erase(target)
	_room_holds.erase(login.account_of(peer_id))
	_room_of[peer_id] = target
	_names[peer_id] = name
	login.remember_name(peer_id, name)
	lobby.send_joined(peer_id, target, members(target).size())


## The client has added the room node: spawn its player and show the room's members to each other.
func _on_room_ready(peer_id: int, code: String) -> void:
	if code.is_empty() or room_of(peer_id) != code:
		return
	var room := lobby.room(code)
	# `_room_ready` is any_peer: a repeated call must not spawn a second node (its renamed copy would outlive
	# despawn_player) nor announce the peer and run the arrival hooks again (audit 2026-12-11, NET-02).
	if room == null or room.player_node(peer_id) != null:
		return
	var held := _held_position(login.account_of(peer_id))
	var node := room.spawn_player(peer_id, held.get("campus", SPAWN), _names[peer_id], login.avatar_of(peer_id))
	_last_seen[peer_id] = RemotePlayer.now()
	_stamps[peer_id] = PositionStamp.new()
	if int(held.get("placed", 0)) == peer_id:
		_move_budget[peer_id] = 0.0  # the same connection in another room: changing rooms moves nobody
	else:
		_unplaced[peer_id] = true
	for member in members(code):
		if member == peer_id:
			node.set_visible_to(member, true)
			continue
		# Only members whose room node exists (their own player is spawned): a member that joined but has not sent
		# room_ready yet sees everyone when it does.
		var other := room.player_node(member)
		if other != null:
			node.set_visible_to(member, true)
			other.set_visible_to(peer_id, true)
	_send_count(code)
	chat.announce(code, members(code), ChatRules.JOINED_FORMAT % _names[peer_id])
	room_joined.emit(peer_id, code)
	match_hub.member_ready(peer_id, login.account_of(peer_id), code)
	friends.presence_changed(login.account_of(peer_id))
	_refresh_daily(peer_id)
	drl.on_room_ready(peer_id)
	piano_mail.on_room_ready(peer_id)


## `dropped`: the peer's connection ended (it did not choose another room). Room `keep`, which it joins next, stays open
## though it may be empty now: joining the room it is alone in must not close that room.
func _leave(peer_id: int, dropped: bool = false, keep: String = "") -> void:
	var code := room_of(peer_id)
	if code.is_empty():
		return
	_release_bench(lobby.room(code).player_node(peer_id))
	_hold_position(peer_id, code)
	piano_duet.forget(peer_id)
	_room_of.erase(peer_id)
	_last_seen.erase(peer_id)
	_unplaced.erase(peer_id)
	_arriving.erase(peer_id)
	_move_budget.erase(peer_id)
	_stamps.erase(peer_id)
	_campus_position.erase(peer_id)
	piano.forget(peer_id)
	match_hub.peer_left(peer_id, dropped)
	meets.left(peer_id)
	classroom.peer_left(peer_id, dropped)
	lobby.room(code).despawn_player(peer_id)
	if not dropped:
		# The members it leaves must spawn on its client again if it comes back to this room.
		for member in members(code):
			var other := lobby.room(code).player_node(member)
			if other != null:
				other.set_visible_to(peer_id, false)
	if dropped and RoomRules.is_public(code):
		_hold_room(peer_id, code)
	if dropped and RoomRules.is_private_code(code) and members(code).is_empty():
		_close_later(code)
	elif code != keep and code != RoomRules.PUBLIC_CODE and members(code).is_empty():
		_close_room(code)
	else:
		_send_count(code)
		chat.announce(code, members(code), ChatRules.LEFT_FORMAT % _names[peer_id])


## The peer's connection ended in shared room `code`: its account goes back there for ROOM_HOLD_SECONDS (NET-12).
## Holds that ran out are forgotten.
func _hold_room(peer_id: int, code: String) -> void:
	var now := float(uptime.call())
	for account: int in _room_holds.keys():
		if now > float(_room_holds[account].until):
			_room_holds.erase(account)
	var account := login.account_of(peer_id)
	if account != 0:
		_room_holds[account] = {"code": code, "until": now + ROOM_HOLD_SECONDS}


## Private room `code` is empty: it closes after empty_room_grace unless somebody joins it.
func _close_later(code: String) -> void:
	var timer := get_tree().create_timer(empty_room_grace)
	_closing[code] = timer
	timer.timeout.connect(_on_grace_over.bind(code, timer))


## Nobody came back to the emptied room in time (a later drop starts a timer of its own).
func _on_grace_over(code: String, timer: SceneTreeTimer) -> void:
	if _closing.get(code) == timer:
		_close_room(code)


func _close_room(code: String) -> void:
	_closing.erase(code)
	lobby.remove_room(code)
	if _listed.erase(code):
		OpenRooms.write(maintenance_dir, _listed.keys())
	chat.forget_room(code)


func _send_count(code: String) -> void:
	var list := members(code)
	for member in list:
		lobby.send_member_count(member, list.size())
	measure.counted(list)


func _on_chat_submitted(peer_id: int, text: String, id: int, code: String) -> void:
	if room_of(peer_id) == code:
		chat.submit(code, members(code), peer_id, _names[peer_id], text, RemotePlayer.now(), id)


## The room already owns each member's claim. Inspect and assign it in one
## synchronous turn so two requests for the last slot cannot both succeed.
func _on_bench_submitted(peer_id: int, id: String, request: int, code: String) -> void:
	if room_of(peer_id) != code or request <= 0:
		return
	var room := lobby.room(code)
	var node := room.player_node(peer_id)
	if node == null:
		return
	if id.is_empty():
		if node.bench_request == request:
			_release_bench(node)
		return
	var at := BENCHES.position_of(node.level_id, id)
	if not at.is_finite() or node.net_position.distance_to(at) > BenchPlaces.REACH:
		room.answer_bench(peer_id, request, "Bạn cần đến gần ghế hơn.")
		return
	if node.on_bench:
		room.answer_bench(peer_id, request, "Bạn đang ngồi rồi.")
		return
	for member in room.players.get_children():
		if (member as RemotePlayer).bench_id == id:
			room.answer_bench(peer_id, request, "Chỗ này đã có người ngồi. Bạn chọn chỗ khác nhé.")
			return
	node.bench_request = request
	node.bench_id = id
	_move(node, at)
	room.answer_bench(peer_id, request, "")


## Return the player to the aisle before saving their position for a reconnect or a level change.
func _release_bench(node: RemotePlayer) -> void:
	if node == null or not node.on_bench:
		return
	_move(node, node.net_position + BenchPlaces.stand_offset(node.bench_id))
	node.bench_id = ""
	node.bench_request = 0


## A member changed level. It comes back to the campus where it left it; in a shared level it starts at the level's
## entry until its first position there says which door it came through (`_arriving`).
func _on_level_submitted(peer_id: int, level_id: StringName, code: String) -> void:
	var node := lobby.room(code).player_node(peer_id) if room_of(peer_id) == code else null
	if level_id != &"" and level_id != NetClient.PRIVATE_LEVEL and not shared_levels.is_shared(level_id):
		level_id = NetClient.PRIVATE_LEVEL  # an unknown level is kept as some private interior, never as sent
	if node == null or node.level_id == level_id:
		return
	piano_duet.peer_left(peer_id)  # while it still counts as in the level it leaves
	_release_bench(node)
	if not node.away:
		_campus_position[peer_id] = node.net_position
	node.level_id = level_id
	_position_holds_dirty = true
	_arriving.erase(peer_id)
	if level_id == &"":
		_move(node, _campus_position.get(peer_id, SPAWN))
		_arriving[peer_id] = true
	elif shared_levels.is_shared(level_id):
		_move(node, shared_levels.entry(level_id))
		_arriving[peer_id] = true
	_last_seen[peer_id] = RemotePlayer.now()
	piano.member_arrived(peer_id)
	piano_duet.member_arrived(peer_id)
	classroom.level_changed(peer_id, level_id)


## The peer's daily challenges, on entering a room and after each saved round (PD-070): the peer gets its list, and
## its node carries the title it holds for the room to see (replicated on change).
func _refresh_daily(peer_id: int) -> void:
	var code := room_of(peer_id)
	var node := lobby.room(code).player_node(peer_id) if not code.is_empty() else null
	var title := daily.send(peer_id)
	if node != null:
		node.title = title


## A ĐRL state went to the peer (G12b): its node carries the year badge, and a title item it may just have received.
func _on_drl_sent(peer_id: int, state: Dictionary) -> void:
	var code := room_of(peer_id)
	var node := lobby.room(code).player_node(peer_id) if not code.is_empty() else null
	if node == null:
		return
	node.year = int(state.badge)
	if not (state.items as Array).is_empty():
		node.title = daily.title_of(peer_id)


func _on_match_saved(_match_id: int, players: Array, _game: String = "") -> void:
	for entry: Dictionary in players:
		progress.played(int(entry.peer_id))
		measure.played(int(entry.peer_id), ServerMeasure.ONLINE)


## A member finished the first quest: its room reads it (PX-01).
func _on_quest_finished(peer_id: int, quest_id: StringName) -> void:
	var code := room_of(peer_id)
	if quest_id == ServerProgress.FIRST_QUEST and not code.is_empty():
		chat.announce(code, members(code), ChatRules.UITER_FORMAT % _names.get(peer_id, ""))


## A player graduated (800 ĐRL, G12b): its room sees confetti, every logged-in player reads it in the chat.
func _on_graduated(peer_id: int) -> void:
	var text := ChatRules.GRADUATION_FORMAT % _names.get(peer_id, "")
	var code := room_of(peer_id)
	for peer in login.logged_in_peers():
		lobby.send_announcement(peer, text, room_of(peer) == code and not code.is_empty())


## A member asks for another member's mini card (G12c): only for someone in the same room. The student number stays with
## its owner (PD-100): it is also the UIT email.
func _on_profile_requested(peer_id: int, other_peer: int) -> void:
	var code := room_of(peer_id)
	if code.is_empty() or room_of(other_peer) != code or not login.is_logged_in(other_peer) or peer_id == other_peer:
		return
	if not may_query(peer_id):
		return
	var me := login.account_of(peer_id)
	var other := login.account_of(other_peer)
	var row := accounts.player(other)
	var state := drl.state(other, int(drl.clock.call()))
	var friendship := accounts.friendship(me, other)
	var mine := accounts.player(me)
	# What the two share (PD-085): the mini card's line that helps start a conversation.
	var common := MeetRules.common(str(mine.get("major", "")), str(row.get("major", "")),
			_shared_cohort(drl.card_of(me)), _shared_cohort(state))
	var friend := "none"
	if not friendship.is_empty():
		friend = "friend" if int(friendship.status) == AccountStore.FRIEND_ACCEPTED else "pending"
	var profile := {"peer": other_peer, "name": _names.get(other_peer, str(row.get("name", ""))),
			"major": str(row.get("major", "")), "cohort": state.cohort, "badge": state.badge,
			"title": daily.title_of(other_peer), "drl": state.drl, "avatar_json": str(row.get("avatar_json", "")),
			"friend": friend, "common": Array(common), "greeting": chat.greeting(peer_id, other_peer)}
	# A linked Discord account, only to friends and only when its owner shows it (PD-105).
	if friend == "friend" and discord != null:
		var shown := discord.shown_to_friends(other)
		if not shown.is_empty():
			profile["discord"] = shown
	lobby.send_profile(peer_id, JSON.stringify(profile))


## The intake year of a student card that counts as shared with another's: none for a made-up student number (PD-100).
func _shared_cohort(card: Dictionary) -> int:
	return 0 if LoginRules.is_guest_mssv(str(card.mssv)) else int(card.cohort)


## The title choice and title items of an account (G12b) for ServerDaily's title.
func _titles_of(player_id: int) -> Dictionary:
	var peer_id := login.peer_of(player_id)
	if peer_id == 0:
		return {}
	var look := AvatarLook.from_json(login.avatar_of(peer_id), progress.catalog)
	return {"choice": look.title, "owned": progress.owned_titles(peer_id, drl.milestones.reward_order())}


## The player's node in its room shows the new look to the others (replicated on change).
func _on_look_changed(peer_id: int, avatar_json: String) -> void:
	var code := room_of(peer_id)
	var node := lobby.room(code).player_node(peer_id) if not code.is_empty() else null
	if node != null:
		node.avatar_json = avatar_json
		node.title = daily.title_of(peer_id)  # the title chosen in the wardrobe (G12b)


## A member's position: the first one on the campus (_unplaced) or in a shared level (_arriving) places it near where
## it can stand (_first_anchors); every later one spends the member's distance budget (SEC-M2), by the server's time.
## `sent_at`, the member's own time, only goes into the stamp the others draw by.
func _on_position_submitted(peer_id: int, where: Vector2, sent_at: float, code: String) -> void:
	if room_of(peer_id) != code or not NetMovementRules.is_valid(where):
		return
	var node := lobby.room(code).player_node(peer_id)
	if node == null or node.on_bench:
		return
	if node.away and not shared_levels.is_shared(node.level_id):
		return
	var at := RemotePlayer.now()
	var budget := NetMovementRules.refill(_move_budget.get(peer_id, NetMovementRules.MAX_BUDGET), at - _last_seen.get(peer_id, at))
	var accepted: Vector2
	var first := not node.away and _unplaced.erase(peer_id)
	var arrived := _arriving.erase(peer_id)
	if first or arrived:
		accepted = NetMovementRules.place(where, _first_anchors(peer_id, node, first, arrived),
				NetMovementRules.FIRST_REACH if first else NetMovementRules.ARRIVAL_REACH)
		if _position_holds.erase(login.account_of(peer_id)):
			_position_holds_dirty = true
	else:
		accepted = NetMovementRules.reach(node.net_position, where, budget)
		budget -= node.net_position.distance_to(accepted)
	_move_budget[peer_id] = maxf(budget, 0.0)
	var prev_pos := node.net_position
	var next_pos := shared_levels.clamp_to(node.level_id, accepted) if node.away else NetMovementRules.clamp_to_campus(accepted)
	node.place(next_pos, _stamp_of(peer_id).take(sent_at, at))
	_last_seen[peer_id] = at
	if prev_pos.distance_squared_to(next_pos) > 0.01:
		_position_holds_dirty = true


func _stamp_of(peer_id: int) -> PositionStamp:
	return _stamps.get_or_add(peer_id, PositionStamp.new())


## The server puts a member somewhere itself.
func _move(node: RemotePlayer, where: Vector2) -> void:
	var prev := node.net_position
	node.place(where, _stamp_of(node.peer_id).server_time(RemotePlayer.now()))
	if prev.distance_squared_to(where) > 0.01:
		_position_holds_dirty = true


## Where a member's first position may be: where the server holds it (on the campus where it left the campus or stood
## when it left its last room, in a shared level its entry); on the campus also the spawn point for the `first` one of
## the connection (a new login on another device starts there) and, `arrived` from another level, the courts of Đi
## nhanh (PX-17); in a shared level its arrival points and where it stood in that level when it left its last room.
func _first_anchors(peer_id: int, node: RemotePlayer, first: bool, arrived: bool) -> PackedVector2Array:
	if not node.away:
		var campus := PackedVector2Array([node.net_position])
		if first:
			campus.append(SPAWN)
		if arrived:
			campus.append_array(PackedVector2Array(NetMovementRules.CAMPUS_ARRIVALS.values()))
		return campus
	var held := _held_position(login.account_of(peer_id))
	var anchors := shared_levels.arrivals_of(node.level_id)
	anchors.append(node.net_position)
	if held.get("level", &"") == node.level_id:
		anchors.append(held.at)
	return anchors


## Đi nhanh from the campus to a court on it (NetLobby.TRAVEL, PX-17): the server moves the member there itself, so no
## walking budget is spent. Only once Đi nhanh is open to it (ServerProgress.may_travel), and not from a bench.
func _on_travel_reported(peer_id: int, kind: String, target: String) -> void:
	if kind != NetLobby.TRAVEL or not NetMovementRules.CAMPUS_ARRIVALS.has(StringName(target)) or not progress.may_travel(peer_id):
		return
	var code := room_of(peer_id)
	var node := lobby.room(code).player_node(peer_id) if not code.is_empty() else null
	if node == null or node.away or node.on_bench:
		return
	_move(node, NetMovementRules.CAMPUS_ARRIVALS[StringName(target)])  # a first report still to come lands near it
	_last_seen[peer_id] = RemotePlayer.now()
	_position_holds_dirty = true


## The peer leaves room `code`: where it stood is held for its account (_position_holds).
func _hold_position(peer_id: int, code: String) -> void:
	var now := float(uptime.call())
	_drop_expired_holds()
	var node := lobby.room(code).player_node(peer_id)
	var account := login.account_of(peer_id)
	if node == null or account == 0:
		return
	if _unplaced.has(peer_id) and not node.away and node.net_position.is_equal_approx(SPAWN):
		return
	var now_unix := float(unix_time.call())
	_position_holds[account] = {"campus": _campus_position.get(peer_id, SPAWN) if node.away else node.net_position,
			"level": node.level_id if shared_levels.is_shared(node.level_id) else &"", "at": node.net_position,
			"placed": 0 if _unplaced.has(peer_id) else peer_id,
			"until": now + POSITION_HOLD_SECONDS,
			"until_unix": now_unix + POSITION_HOLD_SECONDS}
	_position_holds_dirty = true


## Where the account's player stood when it last left a room, or {} (none, or longer ago than POSITION_HOLD_SECONDS).
func _held_position(account: int) -> Dictionary:
	var held: Dictionary = _position_holds.get(account, {})
	return held if not held.is_empty() and float(uptime.call()) <= float(held.until) else {}


func _drop_expired_holds() -> void:
	var now := float(uptime.call())
	for account: int in _position_holds.keys():
		if now > float(_position_holds[account].until):
			_position_holds.erase(account)
			_position_holds_dirty = true


func _load_position_holds() -> void:
	if maintenance_dir.is_empty():
		return
	# The next flush writes the file again without the entries that are not taken here (expired, account gone).
	_position_holds_dirty = FileAccess.file_exists(maintenance_dir.path_join(PositionHolds.FILE_NAME))
	var now := float(uptime.call())
	var now_unix := float(unix_time.call())
	var loaded := PositionHolds.read(maintenance_dir, now_unix, POSITION_HOLD_SECONDS, shared_levels)
	for account: int in loaded.keys():
		if accounts.player(account).is_empty():
			continue
		var entry: Dictionary = loaded[account]
		var remaining := clampf(float(entry.until_unix) - now_unix, 0.0, POSITION_HOLD_SECONDS)
		if remaining <= 0.0:
			continue
		_position_holds[account] = {
			"campus": entry.campus,
			"level": entry.level,
			"at": entry.at,
			"placed": 0,
			"until": now + remaining,
			"until_unix": float(entry.until_unix),
		}


func _save_position_holds() -> void:
	if maintenance_dir.is_empty():
		return
	var now := float(uptime.call())
	var now_unix := float(unix_time.call())
	var snapshot: Dictionary = {}
	for account: int in _position_holds.keys():
		var h: Dictionary = _position_holds[account]
		if now > float(h.until):
			_position_holds.erase(account)
			continue
		var until_unix := float(h.get("until_unix", now_unix + maxf(0.0, float(h.until) - now)))
		snapshot[account] = {
			"campus": h.campus,
			"level": h.level,
			"at": h.at,
			"until_unix": minf(until_unix, now_unix + POSITION_HOLD_SECONDS),
			"online": false,
		}
	# Online confirmed positions always win over any stale offline hold.
	for peer_id: int in _room_of.keys():
		var account := login.account_of(peer_id)
		var code := String(_room_of[peer_id])
		var room := lobby.room(code)
		if account == 0 or room == null:
			continue
		var node := room.player_node(peer_id)
		if node == null:
			continue
		if _unplaced.has(peer_id) and not node.away and node.net_position.is_equal_approx(SPAWN):
			continue
		var campus: Vector2 = _campus_position.get(peer_id, SPAWN) if node.away else node.net_position
		var level: StringName = node.level_id if shared_levels.is_shared(node.level_id) else &""
		snapshot[account] = {
			"campus": campus,
			"level": level,
			"at": node.net_position if not level.is_empty() else campus,
			"until_unix": now_unix + POSITION_HOLD_SECONDS,
			"online": true,
		}
	if PositionHolds.write(maintenance_dir, snapshot, now_unix, POSITION_HOLD_SECONDS):
		_position_holds_dirty = false
		_position_holds_saved_at = now
