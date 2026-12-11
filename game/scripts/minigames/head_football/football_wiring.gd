class_name FootballWiring
extends RefCounted
## The head-football flow on the campus (PD-066), a Mediator laid out like the basketball versus flow (VersusWiring).
## The shell opens it when the player presses E at the football pitch's MinigameEntry; it holds ModeController's
## MINIGAME mode while open and shows one screen at a time in the shell's MinigameHost: Kiểu đấu (Đấu máy 1v1;
## Bạn bè 1v1 "Sắp có"; Học chơi) → độ khó → cách chơi → the match → the result (Đấu lại or Rời sân). Đá ngay goes
## from Kiểu đấu straight into a match at Dễ. Esc goes one screen back; from Kiểu đấu it leaves. Học chơi opens from its
## card and from the controls page. Thử một cú sút (one goal on an empty net, nothing reported) opens from Kiểu đấu,
## which offers it once the first time; its goal leads into a match at Dễ. The question asked and the chapters finished
## are kept on this device (LocalSettings section `football`; without settings, tests, the question is not asked and
## the chapters are kept for the session). Matches against the computer run on this device and are not rated; `match_finished` reports
## each one, and online the server keeps its result (bind_net).

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed
## Cài đặt in a match screen's pause (VersusPause): the shell opens the page over the match (MENU-02).
signal settings_requested

const SCENE_DIR := "res://scenes/minigames/head_football/"
const MODE_MENU := SCENE_DIR + "football_mode_menu.tscn"
const DIFFICULTY := SCENE_DIR + "football_difficulty.tscn"
const HOW_TO := SCENE_DIR + "football_how_to.tscn"
const MATCH := SCENE_DIR + "football_versus.tscn"
const RESULT := SCENE_DIR + "football_result.tscn"
const TUTORIAL_MENU := SCENE_DIR + "football_tutorial_menu.tscn"
const TUTORIAL := SCENE_DIR + "football_tutorial.tscn"
const SETTINGS_SECTION := "football"
const OFFERED_KEY := "tutorial_offered"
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
## Matches sent to the server and not answered yet: only the answer to the last one is shown (UI-06).
var _unanswered: int = 0


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


## Online, each match against the computer is reported to the server (ServerScores, NpcMatchScoreGame).
func bind_net(net: NetClient) -> void:
	_net = net
	if not net.round_result.is_connected(_on_round_result):
		net.round_result.connect(_on_round_result)
		net.connected.connect(_forget_unanswered)


func is_open() -> bool:
	return screen != null


func open(court: StringName) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	_show_modes()
	return true


func close() -> void:
	if not is_open():
		return
	_swap(null)
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_modes() -> void:
	var menu := _show(MODE_MENU)
	menu.call(&"set_online_enabled", false)
	menu.connect(&"mode_chosen", _on_mode_chosen)
	menu.connect(&"back_requested", close)
	menu.connect(&"tutorial_chosen", open_tutorial)
	menu.connect(&"play_now_chosen", _play_now)
	menu.connect(&"first_shot_chosen", _start_first_shot)
	menu.call(&"focus_default")
	if settings != null and not bool(settings.value(SETTINGS_SECTION, OFFERED_KEY, false)):
		settings.set_value(SETTINGS_SECTION, OFFERED_KEY, true)
		menu.call(&"show_offer")


func _on_mode_chosen(chosen: StringName) -> void:
	if chosen != &"npc_1v1":
		return  # online football is not there yet; its card says "Sắp có"
	mode = chosen
	var page := _show(DIFFICULTY)
	page.connect(&"difficulty_chosen", _on_difficulty_chosen)
	page.connect(&"back_requested", _show_modes)
	page.call(&"focus_default")


## Đá ngay: a match at Dễ without the screens between.
func _play_now() -> void:
	mode = &"npc_1v1"
	difficulty = &"easy"
	_start_match()


func _on_difficulty_chosen(level: StringName) -> void:
	difficulty = level
	var page := _show(HOW_TO)
	page.call(&"setup", true)
	page.connect(&"start_requested", _start_match)
	page.connect(&"back_requested", _on_mode_chosen.bind(mode))
	page.connect(&"tutorial_requested", open_tutorial)
	page.call(&"focus_default")


func _start_match() -> void:
	var game := _show(MATCH) as FootballVersusScreen
	game.match_finished.connect(_show_result)
	game.leave_requested.connect(close)
	var rng_seed := next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	next_seed = 0
	game.settings = settings
	game.my_look = player_look.call() as AvatarLook if player_look.is_valid() else null
	game.start(difficulty, rng_seed)
	if _net != null:
		_net.open_round(NpcMatchScoreGame.FOOTBALL, court_id, String(difficulty))


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	var online := _net != null and _net.is_online()
	if online:
		_unanswered += 1
		_net.finish_round(NpcMatchScoreGame.FOOTBALL, summary)
	var looks: Array = (screen as FootballVersusScreen).team_looks if screen is FootballVersusScreen else []
	var result := _show(RESULT)
	result.call(&"show_result", summary)
	result.call(&"show_sent", online)
	result.call(&"show_faces", looks)
	result.connect(&"rematch_requested", _start_match)
	result.connect(&"leave_requested", close)
	result.call(&"focus_default")


## A new connection: answers to matches sent before it will not come.
func _forget_unanswered() -> void:
	_unanswered = 0


## The server's answer to a match (UI-06). Another minigame's, an earlier match's, or one that comes once the result is
## closed is not shown.
func _on_round_result(answer: Dictionary) -> void:
	if str(answer.get("game", "")) != NpcMatchScoreGame.FOOTBALL \
			or int(answer.get("reason", -1)) in ServerScores.OPENING_REFUSALS:
		return
	_unanswered = maxi(_unanswered - 1, 0)
	if _unanswered == 0 and is_instance_valid(screen) and screen is VersusResult:
		(screen as VersusResult).show_saved(answer)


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
	lessons.match_requested.connect(_play_now)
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
