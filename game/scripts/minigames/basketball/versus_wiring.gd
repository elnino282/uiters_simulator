class_name VersusWiring
extends RefCounted
## The versus flow of the basketball minigame (G8, PD-045), owned by BasketballWiring, which opens it from the court
## menu's Đối kháng and still holds the MINIGAME mode. Kiểu đấu (Figma 61:150) → độ khó (61:292) → cách chơi (62:200)
## → the match (63:75) → the result (64:161), which offers a rematch or leaving. Esc goes one screen back. Matches
## against the computer are not rated. The screens live in the shell's MinigameHost; this object only switches them.
## Online (G9, bind_net; PD-055): Bạn bè 1v1 opens the court's lobby on the server (62:58: teams, Sẵn
## sàng, Bắt đầu for the host, Mời for room members). The server starts the match and runs it; this side gives the
## screen a MatchClient fed with the server's snapshots and events and sends the player's Intents. When a match is
## already running at the court the player watches it. The result shows the Elo change of a rated match and the
## rating leaderboard. A player who dropped out and comes back within 30 seconds is put back into the match; one who
## comes back too late gets a card with Về sân, and Rời trận while disconnected is done on the way back in (P0 05).
## Học chơi (G8T-5, PD-065): the Kiểu đấu card and the Cách chơi button open the chapter screen, then the lessons of a
## chapter (VersusTutorial); a finished chapter offers the next one, a match (độ khó) or the chapter screen, and Thoát
## comes back to Kiểu đấu. The first time Kiểu đấu opens it asks once whether to learn first. Both the question asked and
## the chapters finished are kept on this device (`settings`, LocalSettings; PD-048); without settings (tests) the
## question is not asked and the chapters are kept for the session.

## Back from the first screen: the court menu shows again.
signal back_requested
## Rời sân: the whole basketball flow closes.
signal leave_requested
## A match ended (the screen's summary).
signal match_finished(court_id: StringName, summary: Dictionary)
## A short line for the player (a refusal).
signal notice(text: String)
## A room member in a lobby asks the player to come and play (PD-083): `text` says who and what.
signal invited(from: int, text: String, court: StringName, match_mode: StringName)
## An online match started or ended (the shell shows the room chat during one).
signal online_changed
## The player's versus rating arrived (the court menu shows it).
signal rating_received(rating: int)

const SCENE_DIR := "res://scenes/minigames/basketball/"
const MODE_MENU := SCENE_DIR + "versus_mode_menu.tscn"
const DIFFICULTY := SCENE_DIR + "versus_difficulty.tscn"
const HOW_TO := SCENE_DIR + "versus_how_to.tscn"
const MATCH := SCENE_DIR + "versus.tscn"
const RESULT := SCENE_DIR + "versus_result.tscn"
const LOBBY := SCENE_DIR + "versus_lobby.tscn"
const TUTORIAL_MENU := SCENE_DIR + "versus_tutorial_menu.tscn"
const TUTORIAL := SCENE_DIR + "versus_tutorial.tscn"
## Where Học chơi is kept in LocalSettings.
const SETTINGS_SECTION := "basketball"
const OFFERED_KEY := "tutorial_offered"
const CHAPTERS_KEY := "tutorial_chapters"
## Since the side view (G8R, PD-059) only 1v1 is played: Đấu NPC 1v1 offline and Bạn bè 1v1 online.
const ONLINE_MODES: Array[StringName] = [&"friend_1v1"]
const MODE_NAMES := {"friend_1v1": "1v1"}
## Seconds after joining the room again until a match that was not given back counts as over.
const RETURN_SECONDS := 3.0
## Seconds an online match that ended stays on screen before its result.
const RESULT_SECONDS := 1.5
const RETURNED := "Đã vào lại trận"
const LOBBY_GONE := "Mất kết nối nên bạn đã rời phòng chờ"
const CANCELLED := "Trận bị hủy vì cả hai mất kết nối · không tính Elo"
const INVITED_FORMAT := "%s mời bạn đấu %s ở sân bóng rổ"
const REFUSED := {ServerMatches.Refusal.NOT_LOGGED_IN: "Chưa vào phòng nên chưa đấu online được",
		ServerMatches.Refusal.NOT_AT_COURT: "Bạn không đứng ở sân", ServerMatches.Refusal.FULL: "Phòng chờ đã đủ người",
		ServerMatches.Refusal.BUSY: "Sân đang có trận · bạn vào xem", ServerMatches.Refusal.UNKNOWN_MODE: "Kiểu đấu không hợp lệ"}

## Shows a screen in the host (BasketballWiring._swap).
var swap: Callable
var court_id: StringName = &""
var mode: StringName = &"npc_1v1"
var difficulty: StringName = &"normal"
## The seed of the next match (tests set it); 0 takes the clock.
var next_seed: int = 0
## Opens the basketball flow at a court when it is not open (a player put back into a match): (court) -> bool.
var ensure_open: Callable
## The peers of the player's friends in the room (FriendsWiring, G10): the lobby lists them first.
var friend_peers: Array[int] = []
## The player's look now (the shell's player paperdoll): () -> AvatarLook. The player's athlete wears it (G8R).
var player_look: Callable
## This device's settings (the shell gives them), or null.
var settings: LocalSettings
## The chapters of Học chơi finished, when there are no settings.
var _chapters_done: Array = []
var lobbies: MatchLobbyWiring
var _net: NetClient
## The joined room's match RPCs, or null.
var _match: NetMatch
var _client: MatchClient
## The screen on show (set by _show).
var _screen: Control
## The player came by invitation and does not stand at the court (PD-083).
var _guest: bool = false
## The player asked for a lobby and has not left it: a lobby state that arrives otherwise is stale.
var _in_lobby: bool = false
## Rời trận was chosen while disconnected: the seat is given up once the server gives it back.
var _leave_on_return: bool = false
## Matches against the computer sent to the server and not answered yet: only the answer to the last one is shown.
var _unanswered: int = 0


func _init(swap_screen: Callable) -> void:
	swap = swap_screen


## Online matches go through `net`'s room.
func bind_net(net: NetClient) -> void:
	_net = net
	net.room_joined.connect(_on_room_joined)
	net.disconnected.connect(_on_disconnected)
	if not net.round_result.is_connected(_on_round_result):
		net.round_result.connect(_on_round_result)
		net.connected.connect(_forget_unanswered)


func is_online() -> bool:
	return _net != null and _net.is_online() and _match != null and is_instance_valid(_match)


## True while an online match is on screen (played or watched).
func is_online_match() -> bool:
	return _client != null and _screen is VersusScreen and is_instance_valid(_screen)


## Asks the server for the player's rating (answered through rating_received).
func request_rating() -> void:
	if is_online():
		_match.request_rating()


## The flow was closed from outside: an online lobby or match is left.
func closed() -> void:
	_leave()
	_end_online()
	_screen = null
	_guest = false


## The player goes on without a server (ConnectionScreen's Xem thử trường): an online match or lobby on show is over.
func went_offline() -> void:
	_match = null
	_leave_on_return = false
	if is_online_match():
		_show_gone()
	elif _in_lobby:
		leave_requested.emit()


## The match on show is over for this player.
func _show_gone() -> void:
	var screen := _screen as VersusScreen
	_end_online()
	screen.show_gone()


## Leaves the online lobby or match on show. While disconnected the server cannot hear it: it is told when it puts the
## player back into the match.
func _leave() -> void:
	if is_online() and (_client != null or _in_lobby):
		_match.leave()
	elif _client != null:
		_leave_on_return = true
	_in_lobby = false


## Asks the server for the lobby of the court; without a connection it says so and returns false.
func _ask_for_lobby() -> bool:
	if not is_online():
		notice.emit(REFUSED[ServerMatches.Refusal.NOT_LOGGED_IN])
		return false
	_in_lobby = true
	_match.open(court_id, mode)
	return true


## The connection is gone. The screens stay (the connection screen covers them) until the room is joined again.
func _on_disconnected() -> void:
	_match = null
	if _client != null:
		_client.send_input = Callable()


## Takes an invitation (PD-083): opens the basketball flow from wherever the player stands and asks the server for
## the lobby the player was invited to. False when the flow cannot open now (the player is busy, or offline).
func accept_invite(court: StringName, match_mode: StringName) -> bool:
	if not is_online() or not ensure_open.is_valid() or not ensure_open.call(court):
		return false
	court_id = court
	mode = match_mode
	_guest = true
	_lobby_screen()  # a screen at once: the flow holds the controls from here, and Quay lại leaves it
	return _ask_for_lobby()


## Opens the first screen: the kind of match.
func open(court: StringName) -> void:
	court_id = court
	_guest = false
	var menu := _show(MODE_MENU)
	menu.call(&"set_online_enabled", is_online())
	if is_online() and lobbies != null:
		(menu as VersusModeMenu).enable_matches(true)
		(menu as VersusModeMenu).matches_requested.connect(func() -> void:
			leave_requested.emit()
			lobbies.open(NetMatchLobby.BASKETBALL, court_id))
	menu.connect(&"mode_chosen", _on_mode_chosen)
	menu.connect(&"back_requested", back_requested.emit)
	menu.connect(&"tutorial_chosen", open_tutorial)
	menu.connect(&"quick_chosen", open_quick)
	menu.call(&"enable_quick")
	menu.call(&"focus_default")
	if settings != null and not bool(settings.value(SETTINGS_SECTION, OFFERED_KEY, false)):
		settings.set_value(SETTINGS_SECTION, OFFERED_KEY, true)
		menu.call(&"show_offer")


func _on_mode_chosen(chosen: StringName) -> void:
	mode = chosen
	if chosen in ONLINE_MODES:
		_ask_for_lobby()  # the server answers with the lobby's state, or a refusal
		return
	var screen := _show(DIFFICULTY)
	screen.call(&"setup", chosen)
	screen.connect(&"difficulty_chosen", _on_difficulty_chosen)
	screen.connect(&"back_requested", open.bind(court_id))
	screen.call(&"focus_default")


func _on_difficulty_chosen(level: StringName) -> void:
	difficulty = level
	var screen := _show(HOW_TO)
	screen.call(&"setup", true)
	screen.connect(&"start_requested", _start_match)
	screen.connect(&"back_requested", _on_mode_chosen.bind(mode))
	screen.connect(&"tutorial_requested", open_tutorial)
	screen.call(&"focus_default")


func _start_match() -> void:
	var screen := _show(MATCH) as VersusScreen
	screen.match_finished.connect(_show_result)
	screen.leave_requested.connect(leave_requested.emit)
	var rng_seed := _new_seed()
	next_seed = 0
	screen.settings = settings
	screen.my_look = _player_look()
	screen.start(mode, difficulty, rng_seed)
	# The server notes the match (ServerScores, NpcMatchScoreGame); offline nothing is sent.
	if _net != null:
		_net.open_round(NpcMatchScoreGame.BASKETBALL, court_id, String(difficulty))


## Học chơi: the chapter screen.
func open_tutorial() -> void:
	var menu := _show(TUTORIAL_MENU)
	menu.call(&"setup", chapters_done())
	menu.connect(&"chapter_chosen", _start_tutorial)
	menu.connect(&"back_requested", open.bind(court_id))
	menu.call(&"focus_default")


## The chapters of Học chơi finished on this device.
func chapters_done() -> Array:
	if settings == null:
		return _chapters_done.duplicate()
	return Array(settings.value(SETTINGS_SECTION, CHAPTERS_KEY, []))


func _start_tutorial(chapter: int) -> void:
	var screen := _tutorial_screen()
	screen.match_requested.connect(_on_mode_chosen.bind(&"npc_1v1"))
	screen.start(chapter, _new_seed())


## Thử 30 giây: one shot and one stance, then a match against Dễ at once.
func open_quick() -> void:
	var screen := _tutorial_screen()
	screen.match_requested.connect(func() -> void:
		mode = &"npc_1v1"
		difficulty = &"easy"
		_start_match())
	screen.start_quick(_new_seed())


func _tutorial_screen() -> VersusTutorial:
	var screen := _show(TUTORIAL) as VersusTutorial
	screen.chapter_completed.connect(_on_chapter_completed)
	screen.chapters_requested.connect(open_tutorial)
	screen.exit_requested.connect(open.bind(court_id))
	screen.screen.settings = settings
	screen.screen.my_look = _player_look()
	return screen


func _new_seed() -> int:
	return next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1


func _on_chapter_completed(chapter: int) -> void:
	var done := chapters_done()
	if chapter in done:
		return
	done.append(chapter)
	done.sort()
	if settings == null:
		_chapters_done = done
	else:
		settings.set_value(SETTINGS_SECTION, CHAPTERS_KEY, done)


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	var online := _net != null and _net.is_online()
	if online:
		_unanswered += 1
		_net.finish_round(NpcMatchScoreGame.BASKETBALL, summary)
	var looks: Array = (_screen as VersusScreen).team_looks if _screen is VersusScreen else []
	var result := _show(RESULT)
	result.call(&"show_result", summary)
	result.call(&"show_sent", online)
	result.call(&"show_faces", looks)
	result.connect(&"rematch_requested", _start_match)
	result.connect(&"leave_requested", leave_requested.emit)
	result.call(&"focus_default")


## A new connection: answers to matches sent before it will not come.
func _forget_unanswered() -> void:
	_unanswered = 0


## The server's answer to a match against the computer (UI-06). Another minigame's, an earlier match's, or one that
## comes once the result is closed is not shown.
func _on_round_result(answer: Dictionary) -> void:
	if str(answer.get("game", "")) != NpcMatchScoreGame.BASKETBALL \
			or int(answer.get("reason", -1)) in ServerScores.OPENING_REFUSALS:
		return
	_unanswered = maxi(_unanswered - 1, 0)
	if _unanswered == 0 and is_instance_valid(_screen) and _screen is VersusResult:
		(_screen as VersusResult).show_saved(answer)


# --- online ---

## The one-way delay (ticks) asked for with `-- --net-lag-ms <total milliseconds>`: a development option to feel a
## slow connection in a playtest. A release build ignores it.
static func simulated_lag_ticks(args: PackedStringArray) -> int:
	var at := args.find("--net-lag-ms")
	if at < 0 or at + 1 >= args.size() or OS.has_feature("template_release"):
		return 0
	return clampi(roundi(float(args[at + 1]) / 2.0 * 60.0 / 1000.0), 0, 30)


func _on_room_joined(_code: String) -> void:
	_match = _net.room.match
	_pick_up()
	if _match.lobby_received.is_connected(_on_lobby):
		return
	_match.lobby_received.connect(_on_lobby)
	_match.started.connect(_on_started)
	_match.snapshot_received.connect(func(ack_seq: int, tick: int, bytes: PackedByteArray) -> void:
		if _client != null:
			_client.on_snapshot(ack_seq, tick, bytes))
	_match.event_received.connect(func(tick: int, kind: StringName, a: int, b: int) -> void:
		if _client != null:
			_client.on_event(tick, kind, a, b))
	_match.ended.connect(_on_ended)
	_match.refused.connect(_on_refused)
	_match.invited.connect(func(from: int, from_name: String, court: String, match_mode: String) -> void:
		invited.emit(from, INVITED_FORMAT % [from_name, MODE_NAMES.get(match_mode, match_mode)], StringName(court), StringName(match_mode)))
	_match.rating_received.connect(func(rating: Dictionary) -> void: rating_received.emit(int(rating.get("rating", -1))))


## The room is joined (again). The server gives a match still running back at once; one it does not give back is over.
## The seat in a lobby was lost with the connection.
func _pick_up() -> void:
	if is_online_match():
		var lost := _client
		(_screen as VersusScreen).get_tree().create_timer(RETURN_SECONDS).timeout.connect(func() -> void:
			if _client == lost and is_online_match():
				_show_gone())
	elif _in_lobby:
		_in_lobby = false
		notice.emit(LOBBY_GONE)
		if _guest:
			leave_requested.emit()
		else:
			open.call_deferred(court_id)
	elif _leave_on_return and _net.is_inside_tree():
		_net.get_tree().create_timer(RETURN_SECONDS).timeout.connect(func() -> void: _leave_on_return = false)


func _on_lobby(state: Dictionary) -> void:
	if _client != null or not _in_lobby:
		return
	var lobby := _lobby_screen()
	lobby.friend_peers = friend_peers
	lobby.show_state(state)


## The lobby screen, shown and connected if it is not on show yet.
func _lobby_screen() -> VersusLobby:
	var lobby := _screen as VersusLobby
	if lobby == null or not is_instance_valid(lobby):
		lobby = _show(LOBBY) as VersusLobby
		lobby.my_peer = _net.api.get_unique_id()
		# The room's NetMatch changes when the connection was lost and picked up again: always the one of now.
		lobby.team_requested.connect(func(team: int) -> void: _tell(&"choose_team", [team]))
		lobby.ready_toggled.connect(func(on: bool) -> void: _tell(&"set_ready", [on]))
		lobby.start_requested.connect(func() -> void: _tell(&"start"))
		lobby.invite_requested.connect(func(peer: int) -> void: _tell(&"invite", [peer]))
		lobby.back_requested.connect(func() -> void:
			_leave()
			# A guest is not at the court: there is no Kiểu đấu screen to go back to.
			if _guest:
				leave_requested.emit()
			else:
				open(court_id))
		lobby.focus_default()
	return lobby


## Sends `what` to the server's match, when there is a connection.
func _tell(what: StringName, args: Array = []) -> void:
	if is_online():
		_match.callv(what, args)


## The server started the match (or put the player back into it, or lets it watch).
func _on_started(info: Dictionary, snapshot: PackedByteArray) -> void:
	if info.get("paired", false) and not lobbies.accept_start(info):
		return
	_in_lobby = false
	var back := bool(info.get("resumed", false))
	if _leave_on_return:
		_leave_on_return = false
		if back:
			_match.leave()
			return
	court_id = StringName(str(info.get("court", court_id)))
	if _screen == null or not is_instance_valid(_screen):
		if not ensure_open.is_valid() or not ensure_open.call(court_id):
			_match.leave()
			return
	mode = StringName(str(info.mode))
	_client = MatchClient.new(VersusScreen.PARAMS, int(info.team_size), int(info.seat), int(info.tick), snapshot)
	_client.send_input = _match.send_input
	_client.lag_ticks = simulated_lag_ticks(OS.get_cmdline_user_args())
	var screen := _show(MATCH) as VersusScreen
	screen.leave_requested.connect(func() -> void:
		_leave()
		_end_online()
		leave_requested.emit())
	var names := PackedStringArray()
	for seat_name: Variant in info.get("names", []):
		names.append(str(seat_name))
	screen.settings = settings
	var looks := PackedStringArray()
	for seat_look: Variant in info.get("looks", []):
		looks.append(str(seat_look))
	screen.my_look = _player_look()
	screen.start_online(_client, mode, names, looks)
	online_changed.emit()
	if back:
		notice.emit(RETURNED)


func _on_ended(result: Dictionary) -> void:
	if result.get("paired", false):
		lobbies.ended(result)
	if _client == null:
		return  # already left
	if bool(result.get("cancelled", false)):
		_end_online()
		notice.emit(CANCELLED)
		leave_requested.emit()
		return
	if is_online_match():
		# The last play first: the view is a moment behind, and so are its events.
		var finished := _client
		_screen.get_tree().create_timer(RESULT_SECONDS).timeout.connect(func() -> void:
			if _client == finished and is_online_match():
				_show_online_result(result))
	else:
		_show_online_result(result)


func _show_online_result(result: Dictionary) -> void:
	var screen := _screen as VersusScreen if _screen is VersusScreen and is_instance_valid(_screen) else null
	var me := maxi(int(result.get("my_team", -1)), 0)
	# The server saw the whole match; this screen may not have (an older server sends no statistics).
	var stats: Array = result.get("stats", screen.stats.teams if screen != null else [{}, {}])
	var opponent := screen.opponent_name() if screen != null else ""
	var looks: Array = screen.team_looks if screen != null else []
	_end_online()
	if _screen == null or not is_instance_valid(_screen):
		return
	var summary := {"winner": int(result.winner), "my_team": int(result.get("my_team", -1)), "score": result.score,
			"mode": str(result.mode), "difficulty": "", "seconds": int(result.get("seconds", 0)), "stats": stats[me],
			"opponent_stats": stats[1 - me], "opponent": opponent, "rated": bool(result.rated)}
	match_finished.emit(court_id, summary)
	var view := _show(RESULT)
	view.call(&"show_result", summary)
	view.call(&"show_faces", looks)
	if result.get("paired", false):
		lobbies.result(view as VersusResult, result)
		view.connect(&"leave_requested", leave_requested.emit)
		return
	if bool(result.rated) and result.has("elo_after"):
		view.call(&"show_elo", int(result.elo_before), int(result.elo_after), result.get("board", {}))
	elif bool(result.rated) and not bool(result.get("saved", true)) and int(summary.my_team) >= 0:
		view.call(&"show_unsaved")
	# A rematch is asked for in the lobby: whoever comes first waits there for the other. Someone who only watched chooses.
	view.connect(&"rematch_requested", _rematch if int(summary.my_team) >= 0 or _guest else open.bind(court_id))
	view.connect(&"leave_requested", leave_requested.emit)
	view.call(&"focus_default")


## Đấu lại: the court's lobby, asked for once however often the button is pressed.
func _rematch() -> void:
	if not _in_lobby:
		_ask_for_lobby()


func _on_refused(reason: int) -> void:
	_in_lobby = false
	notice.emit(REFUSED.get(reason, REFUSED[ServerMatches.Refusal.UNKNOWN_MODE]))
	if _guest:
		# The lobby is gone, full or already playing: a guest has no screen at the court to fall back to.
		leave_requested.emit()
		return
	if reason == ServerMatches.Refusal.BUSY and is_online():
		_match.spectate(court_id, true)


func _player_look() -> AvatarLook:
	return player_look.call() as AvatarLook if player_look.is_valid() else null


func _end_online() -> void:
	if _client != null:
		_client = null
		online_changed.emit()


## Instantiates the screen at `path` and puts it in the host. The menu screens are addressed by signal and method
## name: they are plain views with no types this flow depends on.
func _show(path: String) -> Control:
	var screen := (load(path) as PackedScene).instantiate() as Control
	if screen.has_method(&"set_touch_enabled"):
		screen.call(&"set_touch_enabled", TouchSettings.is_enabled(settings))
	swap.call(screen)
	_screen = screen
	return screen
