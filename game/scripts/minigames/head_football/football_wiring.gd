class_name FootballWiring
extends RefCounted
## The head-football flow on the campus (PD-066), a Mediator laid out like the basketball versus flow (VersusWiring).
## The shell opens it when the player presses E at the football pitch's MinigameEntry; it holds ModeController's
## MINIGAME mode while open and shows one screen at a time in the shell's MinigameHost.
## The pitch opens a choice of head football or five-a-side. Esc backs out one page at a time.
## Thử một cú sút (one goal on an empty net, nothing reported) leads into a match at Dễ. The chapters finished are kept on this device (LocalSettings section `football`; without settings,
## tests, for the session). Head football reports each local 1v1 match through `match_finished`.
## Five-a-side friendlies play locally for solo and on the server for co-op and 2v2.

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed
## Cài đặt in a match screen's pause (VersusPause): the shell opens the page over the match (MENU-02).
signal settings_requested

const Page = FootballModeMenu.Page
const SCENE_DIR := "res://scenes/minigames/head_football/"
const MODE_MENU := SCENE_DIR + "football_mode_menu.tscn"
const MATCH := SCENE_DIR + "football_versus.tscn"
const FIVES_LOBBY := SCENE_DIR + "fives_lobby.tscn"
const FIVES_MATCH := SCENE_DIR + "fives.tscn"
const RESULT := SCENE_DIR + "football_result.tscn"
const TUTORIAL_MENU := SCENE_DIR + "football_tutorial_menu.tscn"
const TUTORIAL := SCENE_DIR + "football_tutorial.tscn"
const SETTINGS_SECTION := "football"
const CHAPTERS_KEY := "tutorial_chapters"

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
var _chapters_done: Array = []
var _net: NetClient
var lobbies: MatchLobbyWiring
var _wire: NetMatch
var _client: FootballMatchClient
var _fives: FivesClient
var _fives_level := &"easy"
var _resume: Array = []

## What the match just played brought, for its result.
var report := GameReport.new(NpcMatchScoreGame.FOOTBALL)


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host
	modes.mode_changed.connect(_try_resume.unbind(1))


## Online, each match against the computer is reported to the server (ServerScores, NpcMatchScoreGame).
func bind_net(net: NetClient) -> void:
	if _net == net:
		return
	if is_instance_valid(_net):
		_net.room_joined.disconnect(_on_room_joined)
		_net.join_refused.disconnect(_on_room_refused)
		_net.disconnected.disconnect(_on_disconnected)
		_on_disconnected()
	_net = net
	report.bind_net(net)
	net.room_joined.connect(_on_room_joined)
	net.join_refused.connect(_on_room_refused)
	net.disconnected.connect(_on_disconnected)


func is_open() -> bool:
	return screen != null


func open(court: StringName, page: FootballModeMenu.Page = Page.FORMATS) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	_show_modes(page)
	return true


func close() -> void:
	if not is_open():
		return
	if (_client != null or _fives != null or screen is FivesLobby) and is_instance_valid(_wire):
		_wire.leave()
	_client = null
	_fives = null
	_swap(null)
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_modes(page: FootballModeMenu.Page = Page.DUEL) -> void:
	var menu := _show(MODE_MENU) as FootballModeMenu
	menu.pick_fives_level(_fives_level)
	menu.show_levels(settings, SETTINGS_SECTION, report)
	_refresh_online()
	var rooms := menu.get_node("InviteCard") as FivesRoomPanel
	rooms.create_requested.connect(_change_room)
	rooms.join_requested.connect(_change_room)
	menu.matches_requested.connect(_open_lobby.bind(false))
	menu.mode_chosen.connect(_on_mode_chosen)
	menu.back_requested.connect(_back_from_menu)
	menu.tutorial_chosen.connect(open_tutorial)
	menu.practice_chosen.connect(_open_solo.bind(true))
	menu.first_shot_chosen.connect(_start_first_shot)
	menu.show_page(page)


func _back_from_menu() -> void:
	var menu := screen as FootballModeMenu
	if menu.page == Page.INVITE and not (menu.get_node("InviteCard") as FivesRoomPanel).can_leave():
		return
	if menu.page == Page.FORMATS:
		close()
	elif menu.page == Page.INVITE or menu.page == Page.GUIDE:
		menu.show_page(Page.TEAM)
	else:
		menu.show_page(Page.FORMATS)


func _open_solo(practice: bool) -> void:
	if screen is FootballModeMenu:
		_fives_level = (screen as FootballModeMenu).fives_level
	mode = FivesRules.SOLO
	var field := _show(FIVES_MATCH) as FivesScreen
	field.settings = settings
	field.leave_requested.connect(_show_modes.bind(Page.TEAM))
	field.practice_choice.connect(_open_solo)
	var session := FivesClient.new({"mode": mode, "difficulty": _fives_level})
	if practice:
		session.start_practice()
	field.start(session)


func _on_mode_chosen(chosen: StringName) -> void:
	if chosen == FivesRules.SOLO:
		_open_solo(false)
		return
	if chosen == FivesRules.MODE or FivesRules.COOP.has(chosen):
		_fives_level = (screen as FootballModeMenu).fives_level
		_open_fives(chosen)
		return
	if chosen == &"friend_1v1":
		_open_lobby(true)
		return
	_play((screen as VersusModeMenu).level() if screen is VersusModeMenu else MatchEntry.last_level(settings, SETTINGS_SECTION))


## A game against the computer while a guest is on the way.
func play_first(court: StringName) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	_play(MatchEntry.last_level(settings, SETTINGS_SECTION))
	return true


## A match against the computer at `level`, which this device remembers.
func _play(level: StringName) -> void:
	mode = &"npc_1v1"
	difficulty = level
	MatchEntry.remember(settings, SETTINGS_SECTION, level)
	_start_match()


func _start_match() -> void:
	var game := _show(MATCH) as FootballVersusScreen
	game.match_finished.connect(_show_result)
	game.leave_requested.connect(close)
	var rng_seed := next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	next_seed = 0
	game.settings = settings
	game.my_look = player_look.call() as AvatarLook if player_look.is_valid() else null
	game.start(difficulty, rng_seed)
	MatchEntry.coach(game, settings, SETTINGS_SECTION, [
		["A, D: chạy tới, lùi lại", "Nút trái, phải: chạy tới, lùi lại", MatchCoach.pressed([&"hf_p1_left", &"hf_p1_right"])],
		["J: sút khi bóng tới chân", "Nút Sút: sút khi bóng tới chân", MatchCoach.pressed([&"hf_p1_kick"])],
		["W: nhảy lên đánh đầu", "Mũi tên lên: nhảy lên đánh đầu", MatchCoach.pressed([&"hf_p1_jump"])],
	])
	report.begin(MatchEntry.marks(settings, SETTINGS_SECTION, difficulty, report))
	if _net != null:
		_net.open_round(NpcMatchScoreGame.FOOTBALL, court_id, String(difficulty))


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	MatchEntry.keep_marks(settings, SETTINGS_SECTION, summary)
	report.send(summary)
	var looks: Array = (screen as FootballVersusScreen).team_looks if screen is FootballVersusScreen else []
	var result := _show(RESULT)
	result.call(&"show_result", summary)
	result.call(&"follow", report)
	result.call(&"show_faces", looks)
	result.connect(&"rematch_requested", _start_match)
	result.connect(&"leave_requested", close)
	MatchEntry.offer_next(result as VersusResult, SETTINGS_SECTION, summary, report, _play, _start_first_shot, "Thử một cú sút")
	result.call(&"focus_default")


## Học chơi: the chapter screen.
func open_tutorial() -> void:
	var menu := _show(TUTORIAL_MENU)
	menu.call(&"setup", chapters_done())
	menu.connect(&"chapter_chosen", _start_tutorial)
	menu.connect(&"back_requested", _show_modes)
	menu.call(&"focus_default")


## The chapters of Học chơi finished on this device.
func chapters_done() -> Array:
	if settings == null:
		return _chapters_done.duplicate()
	return Array(settings.value(SETTINGS_SECTION, CHAPTERS_KEY, []))


func _start_tutorial(chapter: int) -> void:
	var lessons := _show_lessons()
	lessons.chapter_completed.connect(_on_chapter_completed)
	lessons.match_requested.connect(_on_mode_chosen.bind(&"npc_1v1"))
	lessons.start(chapter)


func _start_first_shot() -> void:
	var lessons := _show_lessons()
	lessons.match_requested.connect(_play.bind(&"easy"))
	lessons.start_first_shot()


func _show_lessons() -> FootballTutorial:
	var lessons := _show(TUTORIAL) as FootballTutorial
	lessons.chapters_requested.connect(open_tutorial)
	lessons.exit_requested.connect(_show_modes)
	lessons.screen.settings = settings
	lessons.screen.my_look = player_look.call() as AvatarLook if player_look.is_valid() else null
	return lessons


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


# --- Two players through the shared lobby (PD-115) ---

func is_online_match() -> bool:
	return (_client != null and screen is FootballVersusScreen) or _fives != null


func _refresh_online() -> void:
	if screen is FootballModeMenu:
		var online := is_instance_valid(_wire) and lobbies != null and _net.is_online()
		var menu := screen as FootballModeMenu
		menu.set_online_enabled(online, _net.others_in_room() if online else 0, lobbies != null)
		var rooms := menu.get_node("InviteCard") as FivesRoomPanel
		rooms.configure(online, _net.room_code if online else "", WebShare.page(_net.server_url) if online else "")
		if menu.page == Page.INVITE:
			rooms.focus_default()


func _change_room(code: String = "") -> void:
	var rooms := screen.get_node("InviteCard") as FivesRoomPanel
	if not is_instance_valid(_wire) or not _net.is_online():
		rooms.configure(false)
		return
	var player := _net.room.player_node(_net.api.get_unique_id())
	if player == null:
		rooms.show_status("Đang kết nối phòng. Thử lại sau giây lát.")
	elif code.is_empty():
		_net.create_room(player.display_name, false)
	else:
		_net.join(player.display_name, code)


func _on_room_refused(reason: RoomRules.Refusal) -> void:
	if screen is FootballModeMenu and (screen as FootballModeMenu).page == Page.INVITE:
		var rooms := screen.get_node("InviteCard") as FivesRoomPanel
		rooms.show_status(RoomRules.refusal_text(reason))


func _open_lobby(local: bool) -> void:
	if not is_instance_valid(_wire) or lobbies == null or not _net.is_online():
		return
	close()
	lobbies.open(NetMatchLobby.FOOTBALL, court_id, "", local)


func _on_room_joined(_code: String) -> void:
	_wire = _net.room.football
	_refresh_online()
	if not _wire.started.is_connected(_on_started):
		_wire.lobby_received.connect(_team_lobby)
		_wire.refused.connect(_team_refused)
		_wire.started.connect(_on_started)
		_wire.snapshot_received.connect(_snapshot)
		_wire.ended.connect(_ended)
	if _fives != null:
		var waiting := _fives
		screen.get_tree().create_timer(5.0).timeout.connect(func() -> void:
			if _fives == waiting and not waiting.send_input.is_valid():
				_show_gone())
	elif is_online_match():
		var before := _client
		screen.get_tree().create_timer(5.0).timeout.connect(func() -> void:
			if _client != null and _client == before and not before.send_input.is_valid():
				_show_gone())


func _on_disconnected() -> void:
	_wire = null
	_resume.clear()
	if screen is FivesLobby:
		(screen as FivesLobby).closed("Đã mất kết nối, hãy vào lại sân")
	if _fives != null:
		_fives.send_input = Callable()
	if _client != null:
		_client.send_input = Callable()
	_refresh_online()


func went_offline() -> void:
	_on_disconnected()
	if is_online_match():
		_show_gone()


func _show_gone() -> void:
	if _fives != null:
		_fives = null
		(screen as FivesScreen).finish({"reason": "Đã mất kết nối với trận"})
		return
	_client = null
	(screen as FootballVersusScreen).show_gone()


func _on_started(info: Dictionary, bytes: PackedByteArray) -> void:
	if info.get("mode", "") == FivesRules.MODE:
		if not screen is FivesLobby and not info.get("resumed", false):
			_wire.leave()
			return
	elif lobbies == null or not lobbies.accept_start(info):
		_wire.leave()
		return
	_resume = [info, bytes]
	_try_resume()


func _try_resume() -> void:
	if _resume.is_empty():
		return
	if not is_open() and (not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME)):
		return
	var info: Dictionary = _resume[0]
	if info.get("mode", "") == FivesRules.MODE:
		_fives = FivesClient.new(info, _resume[1])
		_resume.clear()
		_fives.send_input = _wire.send_input
		mode = FivesRules.MODE
		var field := _show(FIVES_MATCH) as FivesScreen
		field.settings = settings
		field.leave_requested.connect(close)
		field.start(_fives)
		return
	_client = FootballMatchClient.new(info, _resume[1])
	_resume.clear()
	_client.send_input = _wire.send_input
	court_id = StringName(str(info.court))
	mode = &"friend_1v1"
	report.begin_online()
	var game := _show(MATCH) as FootballVersusScreen
	game.settings = settings
	game.leave_requested.connect(close)
	game.match_finished.connect(_online_result)
	game.start_online(_client, info)


func _snapshot(ack: int, tick: int, bytes: PackedByteArray) -> void:
	if _fives != null:
		_fives.snapshot(ack, tick, bytes)
	elif _client != null:
		_client.on_snapshot(ack, tick, bytes)


func _ended(result: Dictionary) -> void:
	if result.get("mode", "") == FivesRules.MODE:
		if screen is FivesLobby and int(result.round_id) == 0:
			(screen as FivesLobby).closed(result.reason)
		elif _fives != null and int(result.round_id) == _fives.round_id:
			_fives = null
			(screen as FivesScreen).finish(result)
		return
	if _client == null or not is_online_match():
		return
	lobbies.ended(result)
	report.ended(bool(result.saved))
	(screen as FootballVersusScreen).finish_online(result)


func _online_result(result: Dictionary) -> void:
	var game := screen as FootballVersusScreen
	var me := _client.seat
	_client = null
	var summary := result.duplicate()
	summary.stats = result.stats[me]
	summary.opponent_stats = result.stats[1 - me]
	summary.opponent = game.opponent
	var view := _show(RESULT) as VersusResult
	view.show_result(summary)
	view.show_faces(game.team_looks)
	view.follow(report)
	lobbies.result(view, result)
	if not result.rated:
		(view.get_node("%Unrated") as Label).show()
	view.leave_requested.connect(close)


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


func _open_fives(chosen: StringName) -> void:
	if not is_instance_valid(_wire) or not _net.is_online():
		return
	var lobby := _show(FIVES_LOBBY) as FivesLobby
	lobby.ready_requested.connect(_wire.set_ready)
	lobby.back_requested.connect(func() -> void:
		if is_instance_valid(_wire):
			_wire.leave()
		_show_modes(Page.TEAM))
	_wire.open(court_id, chosen)


func _team_lobby(state: Dictionary) -> void:
	if screen is FivesLobby and state.get("mode", "") == FivesRules.MODE:
		_fives_level = state.get("difficulty", _fives_level)
		(screen as FivesLobby).show_seats(state)


func _team_refused(reason: int) -> void:
	if screen is FivesLobby:
		(screen as FivesLobby).refused(reason)
