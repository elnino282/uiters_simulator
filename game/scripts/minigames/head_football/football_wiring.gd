class_name FootballWiring
extends RefCounted
## The head-football flow on the campus (PD-066), a Mediator laid out like the basketball versus flow (VersusWiring).
## The shell opens it when the player presses E at the football pitch's MinigameEntry; it holds ModeController's
## MINIGAME mode while open and shows one screen at a time in the shell's MinigameHost: Vào trận (Đá ngay at the level
## picked there; Chơi với người "Sắp có"; Thử một cú sút; Học chơi) → the match → the result (Đấu lại or Rời sân). Esc
## goes one screen back; from Vào trận it leaves. Thử một cú sút (one goal on an empty net, nothing reported) leads into
## a match at Dễ. The chapters finished are kept on this device (LocalSettings section `football`; without settings,
## tests, for the session). Matches against the computer run on this device and are not rated; `match_finished` reports
## each one, and online the server keeps its result (bind_net).

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed
## Cài đặt in a match screen's pause (VersusPause): the shell opens the page over the match (MENU-02).
signal settings_requested

const SCENE_DIR := "res://scenes/minigames/head_football/"
const MODE_MENU := SCENE_DIR + "football_mode_menu.tscn"
const MATCH := SCENE_DIR + "football_versus.tscn"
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
## What the match just played brought, for its result.
var report := GameReport.new(NpcMatchScoreGame.FOOTBALL)


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


## Online, each match against the computer is reported to the server (ServerScores, NpcMatchScoreGame).
func bind_net(net: NetClient) -> void:
	_net = net
	report.bind_net(net)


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
	(menu as VersusModeMenu).show_levels(settings, SETTINGS_SECTION, report)
	menu.connect(&"mode_chosen", _on_mode_chosen)
	menu.connect(&"back_requested", close)
	menu.connect(&"tutorial_chosen", open_tutorial)
	menu.connect(&"first_shot_chosen", _start_first_shot)
	menu.call(&"focus_default")


func _on_mode_chosen(chosen: StringName) -> void:
	if chosen != &"npc_1v1":
		return  # online football is not there yet; its button says "Sắp có"
	_play((screen as VersusModeMenu).level() if screen is VersusModeMenu else MatchEntry.last_level(settings, SETTINGS_SECTION))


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
