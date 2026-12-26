class_name BadmintonWiring
extends RefCounted
## The badminton flow on the campus (PD-074 part b), a Mediator laid out like the head-football flow
## (FootballWiring). The shell opens it when the player presses E at a badminton court's MinigameEntry; it holds
## ModeController's MINIGAME mode while open and shows one screen at a time in the shell's MinigameHost: Vào trận
## (Chơi ngay at the level picked there; Chơi với người; Tập trả cầu; Cách chơi) → the match → the result (Đấu lại
## or Rời sân). Esc goes one screen back; from Vào trận it leaves. Matches against the computer run on this device and are not rated; `match_finished` reports each one, and
## online the server keeps its result (bind_net) and the result page shows its answer. Stars and the longest rally stay on the device
## (BadmintonScreen keeps them).
## Bạn bè 1v1 (PD-101) is there when the player is online in a room: the card asks the server for this court's lobby
## over the room's `Badminton` NetMatch, the lobby (the shared VersusLobby, badminton's words) shows who is ready, the
## server starts the match and runs it (BadmintonMatchClient shows it), and its `ended` brings the result, saved or
## not. Đấu lại asks for the lobby again. Leaving any of these screens tells the server; leaving a match loses it. A
## lost connection ends the lobby; a match waits (NET-04): the server holds the seat, and when the room is joined again
## it sends the match as it stands (`started` with `resumed`), also to a player whose game was started anew. With no
## such answer the match is over: the match screen offers Về sân, and says how it ended once the server tells.

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed
## Cài đặt in a match screen's pause (VersusPause): the shell opens the page over the match (MENU-02).
signal settings_requested
signal notice(text: String)

const SCENE_DIR := "res://scenes/minigames/badminton/"
const MODE_MENU := SCENE_DIR + "badminton_mode_menu.tscn"
const HOW_TO := SCENE_DIR + "badminton_how_to.tscn"
const LESSON_MENU := SCENE_DIR + "badminton_lesson_menu.tscn"
const DRILL := SCENE_DIR + "badminton_drill.tscn"
const MATCH := SCENE_DIR + "badminton_versus.tscn"
const RESULT := SCENE_DIR + "badminton_result.tscn"
const LOBBY := SCENE_DIR + "badminton_lobby.tscn"
const ONLINE_MODE := &"friend_1v1"
## The court stays on show this long after the server's result, for the last point to be seen.
const RESULT_SECONDS := 1.5
## Back in the room, the server's match is waited for this long before the match counts as over.
const RESUME_SECONDS := 3.0
const LOBBY_GONE := "Mất kết nối nên bạn đã rời phòng chờ"
const OPPONENT_LEFT := "Đối thủ đã rời trận · bạn thắng"
## What the card of a match that ended while the connection was lost says, once the server told the result.
const MISSED_FORFEIT := "Bạn bị xử thua vì mất kết nối"
const MISSED_OPPONENT_LEFT := "Đối thủ đã rời trận · bạn thắng"
const MISSED_WON := "Bạn đã thắng trận này"
const MISSED_LOST := "Bạn đã thua trận này"
const REFUSED := {ServerMatches.Refusal.NOT_LOGGED_IN: "Chưa vào phòng nên chưa đấu online được",
		ServerMatches.Refusal.NOT_AT_COURT: "Bạn không đứng ở sân", ServerMatches.Refusal.FULL: "Phòng chờ đã đủ người",
		ServerMatches.Refusal.BUSY: "Sân đang có trận · chờ trận xong nhé", ServerMatches.Refusal.UNKNOWN_MODE: "Kiểu đấu không hợp lệ"}
const SETTINGS_SECTION := "badminton"

var modes: ModeController
var host: Control
var screen: Control = null
var court_id: StringName = &""
var mode: StringName = &"npc_1v1"
var difficulty: StringName = &"normal"
## The seed of the next match (tests set it); 0 takes the clock.
var next_seed: int = 0
## The player's look now: () -> AvatarLook. The player's athlete wears it.
var player_look: Callable
## This device's settings (the shell gives them), or null.
var settings: LocalSettings
## Where the match screen keeps stars and records (the shell's settings file; tests use their own).
var settings_path: String = LocalSettings.DEFAULT_PATH
var lobbies: MatchLobbyWiring
var _net: NetClient
## What the match just played brought, for its result.
var report := GameReport.new(BadmintonScoreGame.GAME)
## The room's `Badminton` NetMatch (null out of a room), the online match on show, and whether a lobby was asked for.
var _match: NetMatch
var _client: BadmintonMatchClient
var _in_lobby: bool = false
## A match the server gave back while another screen held the controls: [info, snapshot], shown once they are free.
var _resume: Array = []


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


## Online, each match against the computer is reported to the server (ServerScores, BadmintonScoreGame).
func bind_net(net: NetClient) -> void:
	_net = net
	report.bind_net(net)
	net.room_joined.connect(_on_room_joined)
	net.disconnected.connect(_on_disconnected)
	modes.mode_changed.connect(func(_mode: ModeController.Mode) -> void: _try_resume())


func is_open() -> bool:
	return screen != null


func open(court: StringName) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	_show_modes()
	return true


## Online in a room: Bạn bè 1v1 can be played.
func is_online() -> bool:
	return _net != null and _net.is_online() and _match != null and is_instance_valid(_match)


## An online match is on show.
func is_online_match() -> bool:
	return _client != null and screen is BadmintonVersusScreen


func close() -> void:
	if not is_open():
		return
	_leave()
	_swap(null)
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_modes() -> void:
	var menu := _show(MODE_MENU)
	(menu as VersusModeMenu).show_levels(settings, SETTINGS_SECTION, report)
	(menu as VersusModeMenu).set_online_enabled(is_online(), _net.others_in_room() if _net != null else 0, lobbies != null)
	(menu as VersusModeMenu).matches_requested.connect(func() -> void:
		close()
		lobbies.open(NetMatchLobby.BADMINTON, court_id))
	menu.connect(&"mode_chosen", _on_mode_chosen)
	menu.connect(&"back_requested", close)
	menu.connect(&"tutorial_chosen", _read_how_to)
	menu.connect(&"drill_chosen", _show_lessons)
	menu.call(&"focus_default")


## Lesson picker opened from Tập trả cầu on both courts; back returns to the court's mode menu.
func _show_lessons() -> void:
	var picker := _show(LESSON_MENU) as BadmintonLessonMenu
	picker.lesson_chosen.connect(_start_drill)
	picker.back_requested.connect(_show_modes)
	picker.focus_default()


## Cách chơi from its card: the page to read, with only the way back.
func _read_how_to() -> void:
	var page := _show(HOW_TO)
	page.connect(&"back_requested", _show_modes)


func _on_mode_chosen(chosen: StringName) -> void:
	if chosen == ONLINE_MODE:
		mode = chosen
		_ask_for_lobby()
		return
	if chosen == &"npc_1v1":
		_play((screen as VersusModeMenu).level())


## A match against the computer at `level`, which this device remembers.
func _play(level: StringName) -> void:
	mode = &"npc_1v1"
	difficulty = level
	MatchEntry.remember(settings, SETTINGS_SECTION, level)
	_start_match()


## Offline practice lessons: replay stays on the same lesson, leave returns to the lesson picker, Continue starts Dễ.
func _start_drill(lesson_id: int = BadmintonDrillScreen.Lesson.RETURN) -> void:
	var drill := _open_court(DRILL) as BadmintonDrillScreen
	drill.match_requested.connect(_play.bind(&"easy"))
	drill.leave_requested.connect(_show_lessons)
	drill.begin_drill(lesson_id)


## A match or drill screen on show, with this device's settings and the player's look.
func _open_court(path: String) -> BadmintonVersusScreen:
	var game := (load(path) as PackedScene).instantiate() as BadmintonVersusScreen
	game.settings_path = settings_path
	game.settings = settings
	game.touch_enabled = TouchSettings.is_enabled(settings)
	_swap(game)
	game.my_look = player_look.call() as AvatarLook if player_look.is_valid() else null
	return game


func _start_match() -> void:
	var game := _open_court(MATCH)
	game.match_finished.connect(_show_result)
	game.leave_requested.connect(close)
	var rng_seed := next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	next_seed = 0
	game.begin(difficulty, rng_seed)
	game.coach = MatchEntry.coach(game, settings, SETTINGS_SECTION, [
		["A, D: chạy tới chỗ cầu rơi", "Nút trái, phải: chạy tới chỗ cầu rơi", MatchCoach.pressed([&"bd_left", &"bd_right"])],
		["J: đánh cầu, cũng là giao cầu", "Nút Đánh: đánh cầu, cũng là giao cầu", MatchCoach.pressed([&"bd_swing"])],
		["W: nhảy lên đập cầu", "Mũi tên lên: nhảy lên đập cầu", MatchCoach.pressed([&"bd_jump"])],
	], true)
	report.begin(MatchEntry.marks(settings, SETTINGS_SECTION, difficulty, report))
	if _net != null:
		_net.open_round(BadmintonScoreGame.GAME, court_id, String(difficulty))


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	MatchEntry.keep_marks(settings, SETTINGS_SECTION, summary)
	report.send(summary)
	var looks: Array = (screen as BadmintonVersusScreen).team_looks if screen is BadmintonVersusScreen else []
	var result := _show(RESULT) as VersusResult
	result.show_result(summary)
	result.follow(report)
	result.call(&"show_faces", looks)
	result.connect(&"rematch_requested", _start_match)
	result.connect(&"leave_requested", close)
	MatchEntry.offer_next(result, SETTINGS_SECTION, summary, report, _play, _show_lessons, "Tập trả cầu")
	result.call(&"focus_default")


# --- Bạn bè 1v1 online (PD-101) ---

func _on_room_joined(_code: String) -> void:
	_match = _net.room.badminton
	if is_online_match():
		# The connection was lost during a match. The server holds the seat for a while and sends the match again;
		# with no such answer the match is over.
		var waited := _client
		screen.get_tree().create_timer(RESUME_SECONDS).timeout.connect(func() -> void:
			if _client == waited and is_online_match():
				_client = null
				(screen as BadmintonVersusScreen).show_gone())
	elif _in_lobby:
		_in_lobby = false
		notice.emit(LOBBY_GONE)
		if is_open():
			_show_modes()
	if _match.lobby_received.is_connected(_on_lobby):
		return
	_match.lobby_received.connect(_on_lobby)
	_match.started.connect(_on_started)
	_match.snapshot_received.connect(func(ack_seq: int, tick: int, bytes: PackedByteArray) -> void:
		if _client != null:
			_client.on_snapshot(ack_seq, tick, bytes))
	_match.event_received.connect(func(tick: int, kind: StringName, seat: int, b: int) -> void:
		if _client != null:
			_client.on_event(tick, kind, seat, b))
	_match.ended.connect(_on_ended)
	_match.refused.connect(_on_refused)


## The player goes on without a server (ConnectionScreen's Xem thử trường): no seat comes back, so a match on show is
## over (Về sân only), and a lobby is left for Kiểu đấu with a notice.
func went_offline() -> void:
	_match = null
	_resume.clear()
	if is_online_match():
		_client = null
		(screen as BadmintonVersusScreen).show_gone()
	elif _in_lobby:
		_in_lobby = false
		notice.emit(LOBBY_GONE)
		if is_open():
			_show_modes()


## The connection is gone. The screens stay (the connection screen covers them) until the room is joined again.
func _on_disconnected() -> void:
	_match = null
	_resume.clear()
	if _client != null:
		_client.send_input = Callable()


## Asks the server for this court's lobby; its state brings the lobby screen.
func _ask_for_lobby() -> void:
	if not is_online():
		notice.emit(REFUSED[ServerMatches.Refusal.NOT_LOGGED_IN])
		return
	_in_lobby = true
	_match.open(court_id, ONLINE_MODE)


## Tells the server the player is out of the lobby or the match (a match is lost by it).
func _leave() -> void:
	if is_online() and (_client != null or _in_lobby):
		_match.leave()
	_client = null
	_in_lobby = false


func _tell(what: StringName, args: Array = []) -> void:
	if is_online():
		_match.callv(what, args)


func _on_lobby(state: Dictionary) -> void:
	if _client != null or not _in_lobby or not is_open():
		return
	var lobby := screen as VersusLobby
	if lobby == null:
		lobby = _show(LOBBY) as VersusLobby
		lobby.my_peer = _net.api.get_unique_id()
		lobby.ready_toggled.connect(func(on: bool) -> void: _tell(&"set_ready", [on]))
		lobby.start_requested.connect(func() -> void: _tell(&"start"))
		lobby.back_requested.connect(func() -> void:
			_leave()
			_show_modes())
		lobby.focus_default()
	lobby.show_state(state)


## The server started the match, or gives back the seat of a match the player dropped out of (`resumed`).
func _on_started(info: Dictionary, snapshot: PackedByteArray) -> void:
	if info.get("paired", false) and not lobbies.accept_start(info):
		return
	if bool(info.get("resumed", false)) or bool(info.get("paired", false)):
		_resume = [info, snapshot]
		_try_resume()
		return
	if not _in_lobby or not is_open():
		_match.leave()
		return
	_begin_online(info, snapshot)


## Shows the match the server gave back, as soon as this flow is open or may open.
func _try_resume() -> void:
	if _resume.is_empty():
		return
	if not is_open():
		if not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
			return  # a menu holds the controls: mode_changed tries again
		court_id = StringName(str((_resume[0] as Dictionary).get("court", "")))
	var kept := _resume
	_resume = []
	_begin_online(kept[0], kept[1])


func _begin_online(info: Dictionary, snapshot: PackedByteArray) -> void:
	_in_lobby = false
	mode = ONLINE_MODE
	_client = BadmintonMatchClient.new(BadmintonMatch.PARAMS, int(info.seat), int(info.tick), snapshot)
	_client.send_input = _match.send_input
	if bool(info.get("resumed", false)):
		_client.stand_still(BadmintonServerMatch.RESUME_TICKS, int(info.tick))
	_client.lag_ticks = VersusWiring.simulated_lag_ticks(OS.get_cmdline_user_args())
	report.begin_online()
	var game := _open_court(MATCH)
	game.leave_requested.connect(close)
	var names := PackedStringArray()
	for seat_name: Variant in info.get("names", []):
		names.append(str(seat_name))
	var looks := PackedStringArray()
	for seat_look: Variant in info.get("looks", []):
		looks.append(str(seat_look))
	game.start_online(_client, names, looks)


## The server's result. The court shows the last point first. A result marked "missed" is of the match the connection
## was lost in: it goes on the card of the match that is gone, and nowhere else.
func _on_ended(result: Dictionary) -> void:
	if result.get("paired", false):
		lobbies.ended(result)
	if bool(result.get("missed", false)):
		if screen is BadmintonVersusScreen and ((screen as BadmintonVersusScreen).gone or is_online_match()):
			_client = null
			(screen as BadmintonVersusScreen).show_gone(missed_text(result))
		return
	if not is_online_match():
		return  # already left
	report.ended(bool(result.get("saved", false)))
	var finished := _client
	screen.get_tree().create_timer(RESULT_SECONDS).timeout.connect(func() -> void:
		if _client == finished and is_online_match():
			_show_online_result(result))


## How a match ended for the player who was disconnected: lost by that, or over on points before the server noticed.
static func missed_text(result: Dictionary) -> String:
	var won := int(result.get("winner", -1)) == int(result.get("my_team", 0))
	if bool(result.get("forfeit", false)):
		return MISSED_OPPONENT_LEFT if won else MISSED_FORFEIT
	return MISSED_WON if won else MISSED_LOST


func _show_online_result(result: Dictionary) -> void:
	var game := screen as BadmintonVersusScreen
	var me := clampi(int(result.get("my_team", 0)), 0, 1)
	var stats: Array = result.get("stats", [{}, {}])
	var score: Array = result.score
	var summary := {"winner": int(result.winner), "my_team": me, "score": [int(score[0]), int(score[1])],
			"mode": String(ONLINE_MODE), "difficulty": "", "level_name": "", "opponent": game.opponent_name(),
			"seconds": int(result.get("seconds", 0)), "points": int(score[0]) + int(score[1]), "stars": 0,
			"stats": stats[me], "opponent_stats": stats[1 - me], "rated": bool(result.rated)}
	var looks: Array = game.team_looks
	_client = null
	if bool(result.get("forfeit", false)) and int(result.winner) == me:
		notice.emit(OPPONENT_LEFT)
	var view := _show(RESULT) as VersusResult
	view.show_result(summary)
	view.follow(report)
	view.call(&"show_faces", looks)
	if result.get("paired", false):
		lobbies.result(view, result)
		view.leave_requested.connect(close)
		return
	(view.get_node("%Unrated") as Label).text = "Giao hữu · Không tính Elo"
	# Đấu lại is asked for in the lobby: whoever comes first waits there for the other.
	view.connect(&"rematch_requested", func() -> void:
		if not _in_lobby:
			_ask_for_lobby())
	view.connect(&"leave_requested", close)
	view.call(&"focus_default")


func _on_refused(reason: int) -> void:
	_in_lobby = false
	notice.emit(REFUSED.get(reason, REFUSED[ServerMatches.Refusal.UNKNOWN_MODE]))


func _show(path: String) -> Control:
	var next := (load(path) as PackedScene).instantiate() as Control
	if next.has_method(&"set_touch_enabled"):
		next.call(&"set_touch_enabled", TouchSettings.is_enabled(settings))
	_swap(next)
	return next


func _swap(next: Control) -> void:
	if screen != null:
		host.remove_child(screen)
		screen.queue_free()
	screen = next
	if next != null:
		host.add_child(next)
		if next.has_signal(&"settings_requested"):
			next.connect(&"settings_requested", settings_requested.emit)
