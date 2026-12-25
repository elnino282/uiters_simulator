class_name MinigamesWiring
extends RefCounted
## The shell's minigames (PD-102): the Mediator of each game (basketball, the piano, head football, badminton, the
## classroom, pool, table tennis), made here with what it needs from the shell, so that GameShell asks for a game by the ID its
## MinigameEntry carries and never names the games one by one. The shell still reaches a flow it works with directly
## (the versus match for chat and invites, the piano for its audience) through the fields below.
## A game that covers the whole screen covers the level too (PERF-02): LevelHost hides and stops it while the game is
## open. Not the piano, whose room stays on show, nor the classroom, whose HUD sits over the room.
## A lost connection (audit NET-06) pauses the round or match against the clock or the computer on show, as leaving the
## window does, so that the clock stands and the computer does not score under the connection screen; the server keeps
## the open round for the account meanwhile (ServerScores.RESUME_SECONDS).

signal items_received(item_ids: Array[StringName])
signal notice(text: String)
## Cài đặt in a match's pause (basketball, head football, badminton, pool, table tennis): the shell opens the page.
signal settings_requested

## A game was played to its end outside a server, which counts the others itself (PX-09).
signal played_offline

var lobbies: MatchLobbyWiring
var basketball: BasketballWiring
var piano: PianoWiring
var football: FootballWiring
var badminton: BadmintonWiring
var classroom: ClassroomWiring
var pool: PoolWiring
var pingpong: PingpongWiring
## The shell's LevelHost (unset: the level is never covered).
var level_host: LevelHost
## Shown beside the stage while a game covers the screen: the view may be wider or taller than the stage (PD-069).
var backdrop: Control


## `has_item`: (StringName) -> bool; `player`: () -> Player; `player_name`: () -> String.
func _init(modes: ModeController, host: Control, net: NetClient, settings_path: String, has_item: Callable,
		player: Callable, player_name: Callable) -> void:
	var look := func() -> AvatarLook: return (player.call() as Player).paperdoll().look
	lobbies = MatchLobbyWiring.new(net, host, modes)
	lobbies.notice.connect(notice.emit)
	lobbies.back_to_court.connect(_back_to_court)
	lobbies.wait_game_requested.connect(func(game: String, court: StringName) -> void:
		if lobbies.team:
			football.play_first(court, true)
		else:
			play_first(StringName(game), court))
	lobbies.wait_game_over.connect(_close_wait_game)
	basketball = BasketballWiring.new(modes, host)
	basketball.bind_net(net)
	basketball.has_item = has_item
	basketball.items_received.connect(items_received.emit)
	basketball.versus.notice.connect(notice.emit)
	basketball.versus.player_look = look
	basketball.player_look = look
	basketball.player_name = player_name
	piano = PianoWiring.new(modes, host)
	piano.bind_net(net)
	piano.has_item = has_item
	piano.items_received.connect(items_received.emit)
	piano.player_look = look
	piano.player_name = player_name
	piano.notice.connect(notice.emit)
	football = FootballWiring.new(modes, host)
	football.player_look = look
	football.lobbies = lobbies
	football.bind_net(net)
	badminton = BadmintonWiring.new(modes, host)
	badminton.player_look = look
	badminton.settings_path = settings_path
	badminton.bind_net(net)
	badminton.notice.connect(notice.emit)
	classroom = ClassroomWiring.new(modes, host)
	classroom.bind_net(net)
	classroom.player = player
	classroom.notice.connect(notice.emit)
	pool = PoolWiring.new(modes, host)
	pool.player_look = look
	pool.settings_path = settings_path
	pool.bind_net(net)
	pool.notice.connect(notice.emit)
	pingpong = PingpongWiring.new(modes, host)
	pingpong.player_look = look
	pingpong.lobbies = lobbies
	pool.lobbies = lobbies
	badminton.lobbies = lobbies
	basketball.versus.lobbies = lobbies
	pingpong.bind_net(net)
	pingpong.notice.connect(notice.emit)
	for request: Signal in [basketball.settings_requested, football.settings_requested, badminton.settings_requested,
			pool.settings_requested, pingpong.settings_requested]:
		request.connect(settings_requested.emit)
	for finished: Signal in [basketball.round_finished, basketball.match_finished, piano.round_finished, football.match_finished,
			badminton.match_finished, pool.match_finished, pingpong.match_finished]:
		finished.connect(func(_place: StringName, _summary: Dictionary) -> void:
			if not net.is_online():
				played_offline.emit())
	apply_settings(LocalSettings.new(settings_path))
	modes.mode_changed.connect(_on_mode_changed)
	net.connection_lost.connect(pause_for_lost_connection)


func _back_to_court(game: String, court: StringName) -> void:
	if game == NetMatchLobby.BASKETBALL:
		if basketball.open(court):
			basketball.versus.open(court)
	elif game == NetMatchLobby.FOOTBALL:
		football.open(court, FootballModeMenu.Page.TEAM if lobbies.team else FootballModeMenu.Page.DUEL)
	else:
		open(StringName(game), court)


## The other player is back at the table (MatchLobbyWiring): the game against the computer played meanwhile ends.
func _close_wait_game() -> void:
	for flow: Variant in [basketball, football, badminton, pool, pingpong]:
		if flow.is_open():
			flow.close()


## Opens the game a MinigameEntry asks for at its court or place. False for an unknown game or when it cannot open.
func open(game_id: StringName, court_id: StringName) -> bool:
	match game_id:
		&"basketball":
			return basketball.open(court_id)
		&"piano":
			return piano.open(court_id)
		&"football":
			return football.open(court_id)
		&"badminton":
			return badminton.open(court_id)
		&"classroom":
			return classroom.open(court_id)
		&"pool":
			return pool.open(court_id)
		&"pingpong":
			return pingpong.open(court_id)
	return false


## The stars held in each game against the computer, of nine: [[its name, how many]] (Sổ tay, PX-36).
func stars() -> Array:
	var reports := {"basketball": basketball.versus.report, "football": football.report, "badminton": badminton.report,
			"pool": pool.report, "pingpong": pingpong.report}
	var out := []
	for section: String in StarRules.GAMES:
		var held := 0
		for level in MatchEntry.LEVELS:
			held += StarRules.count(MatchEntry.marks(football.settings, section, level, reports[section]))
		out.append([StarRules.GAMES[section].name, held])
	return out


## The first play offer's choice (PX-09): the game starts at once at `court_id`, at its easiest and with nothing to choose.
func play_first(game_id: StringName, court_id: StringName) -> bool:
	match game_id:
		&"football":
			return football.play_first(court_id)
		&"pool":
			return pool.play_first(court_id)
		&"pingpong":
			return pingpong.play_first(court_id)
		&"basketball":
			return basketball.play_first(court_id)
	return open(game_id, court_id)


## This device's settings as they are now (the shell reads them again when they may have changed).
func apply_settings(settings: LocalSettings) -> void:
	lobbies.settings = settings
	basketball.settings = settings
	basketball.versus.settings = settings
	piano.settings = settings
	football.settings = settings
	badminton.settings = settings
	classroom.settings = settings
	pool.settings = settings
	pingpong.settings = settings


## The level on show (the classroom finds its room in it).
func bind_level(facade: LevelFacade) -> void:
	classroom.bind_level(facade)


## Whether a game that covers the whole screen is open.
func covers_screen() -> bool:
	if lobbies.screen != null:
		return true
	for flow: Variant in [basketball, football, badminton, pool, pingpong]:
		if flow.is_open():
			return true
	return false


## Whether the result of a game just played tells the ĐRL that comes now (GameReport), so no notice has to (PX-21).
func tells_gains() -> bool:
	if basketball.is_open() and basketball.versus.report.tells_gains():
		return true
	for flow: Variant in [basketball, piano, football, badminton, classroom, pool, pingpong]:
		if flow.is_open() and flow.report.tells_gains():
			return true
	return false


## The connection was lost: the screen on show pauses as when the player leaves the window (each screen's LEFT_NOTICES:
## held keys are let go, a live round or match against the clock or the computer pauses). An online match is the
## server's and plays on (VersusScreen leaves its own alone).
func pause_for_lost_connection() -> void:
	for flow: Variant in [basketball, piano, football, badminton, pool, pingpong]:
		var screen: Control = flow.screen
		if screen != null and is_instance_valid(screen) and not (flow in [football, badminton, pool, pingpong] and flow.is_online_match()):
			screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)


## A game takes the controls before it shows its first screen: the level is covered at the end of the frame.
func _on_mode_changed(mode: ModeController.Mode) -> void:
	if mode == ModeController.Mode.MINIGAME:
		_cover_level.call_deferred()
	else:
		_set_covered(false)


func _cover_level() -> void:
	_set_covered(covers_screen())


func _set_covered(on: bool) -> void:
	if level_host != null:
		level_host.cover(on)
	if backdrop != null:
		backdrop.visible = on
