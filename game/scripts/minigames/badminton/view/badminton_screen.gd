class_name BadmintonScreen
extends Control
## Standalone playtest entry of UIT Badminton (PD-074): pick a rival, play to 11 (win by 2, cap 15), pause, see the
## result, play again.
## This scene owns input and never pauses the SceneTree. Seat 0 is the player; seat 1 is the computer (BadmintonAI),
## or nobody in the practice mode. Stars and the longest rally are kept on this device (LocalSettings).

enum Page { SETUP, LIVE, PAUSED, RESULT }
## In the order of BadmintonPlayer.Action's bits.
const ACTIONS: Array[StringName] = [&"bd_left", &"bd_right", &"bd_jump", &"bd_swing", &"bd_dash"]
const RIVALS := ["Tập đánh · bên kia đứng yên", "Đấu máy · Dễ", "Đấu máy · Vừa", "Đấu máy · Khó"]
const AI_LEVELS: Array[StringName] = [&"", &"easy", &"normal", &"hard"]
const SETTINGS_SECTION := "badminton"
## The player left the window or the tab (a browser only reports the window's own): the match pauses.
const LEFT_NOTICES: Array[int] = [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_WM_WINDOW_FOCUS_OUT]
## Once the match is decided the court moves at half speed for this many frames. Never before: the keys must always
## answer at the same pace.
const SLOW_FRAMES := 40
## Ticks the court stays on show after the last point before the result: on the campus the end's sequence
## (GameFeel.hold_frames()).
const FINISH_TICKS := 84

@onready var court: BadmintonCourtView = $Court
@onready var rival: OptionButton = %Rival
@onready var reduced: CheckButton = %Reduced
@onready var landing: CheckButton = %Landing
@onready var early_assist: CheckButton = %EarlyAssist
## Where stars and records are kept (tests use their own file).
var settings_path := LocalSettings.DEFAULT_PATH
## The next match's seed (0: from the clock). Tests set it.
var next_seed: int = 0
var page := Page.SETUP
var sim: BadmintonMatch
## The computer on seat 1, or null in the practice mode.
var ai: BadmintonAI
var level: BadmintonAIParams
var pressed_between_ticks: int = 0
var stars: int = 0
var _finish_ticks: int = 0


func _ready() -> void:
	PixelSurface.attach(court)
	# Cues and callouts stay at native font resolution above the court.
	court.fx_node.reparent(self, false)
	move_child(court.fx_node, court.get_index() + 1)
	for title: String in RIVALS:
		rival.add_item(title)
	rival.select(2)
	%Start.pressed.connect(start)
	%Replay.pressed.connect(start)
	%SetupButton.pressed.connect(show_setup)
	%Continue.pressed.connect(_resume)
	%Pause.pressed.connect(_pause)
	court.bind(BadmintonMatch.new(), false, false)
	show_setup()


func show_setup() -> void:
	page = Page.SETUP
	court.set_paused(true)
	%HUD.hide()
	%Shade.show()
	%Setup.show()
	%Break.hide()
	%Controls.text = "Chạy %s / %s   ·   Nhảy %s   ·   Đánh %s   ·   Trượt cứu cầu %s" % [_key_name(&"bd_left"),
			_key_name(&"bd_right"), _key_name(&"bd_jump"), _key_name(&"bd_swing"), _key_name(&"bd_dash")]
	%Records.text = _records_line()
	%Start.grab_focus()


func _key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return (event as InputEventKey).as_text_physical_keycode()
	return "?"


func _records_line() -> String:
	var settings := LocalSettings.new(settings_path)
	var parts := PackedStringArray()
	for i in range(1, AI_LEVELS.size()):
		parts.append("%s %s" % [RIVALS[i].get_slice("· ", 1), star_text(int(settings.value(SETTINGS_SECTION, "stars_%s" % AI_LEVELS[i], 0)))])
	return "%s   ·   Rally dài nhất %d" % ["   ".join(parts), int(settings.value(SETTINGS_SECTION, "longest_rally", 0))]


## The project font has no star glyphs, so the stars are told in words.
static func star_text(count: int) -> String:
	return "%d/3 sao" % count


## Stars of a finished match for seat 0: a win, a win by three or more, and a win with three Perfect smashes.
static func stars_for(played: BadmintonMatch) -> int:
	if played.winner != 0:
		return 0
	return 1 + int(played.score[0] - played.score[1] >= 3) + int(int(played.stats[0][&"perfect_smashes"]) >= 3)


func _buttons() -> int:
	var mask := 0
	for i in ACTIONS.size():
		if Input.is_action_pressed(ACTIONS[i]):
			mask |= 1 << i
	return mask


func start() -> void:
	var tuning := BadmintonMatch.PARAMS
	if early_assist.button_pressed:
		tuning = tuning.duplicate() as BadmintonParams
		tuning.early_depth_assist = true
	var match_seed := next_seed if next_seed > 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	ai = null
	level = null
	if rival.selected > 0:
		level = load("res://data/minigames/badminton/ai_%s.tres" % AI_LEVELS[rival.selected]) as BadmintonAIParams
		ai = BadmintonAI.new(level, 1, match_seed)
	# Against the computer the first serve goes by the seed and the match opens with the 3-2-1.
	sim = BadmintonMatch.new(tuning, match_seed % 2 if ai != null else 0, ai != null)
	court.show_landing = landing.button_pressed
	court.bind(sim, true, reduced.button_pressed)
	%Level.text = RIVALS[rival.selected]
	stars = 0
	_finish_ticks = 0
	_resume()


func _resume() -> void:
	page = Page.LIVE
	court.set_paused(false)
	%Shade.hide()
	%HUD.show()
	get_viewport().gui_release_focus()
	# Held menu keys must not swing on the first live tick.
	pressed_between_ticks = 0
	sim.players[0].previous = _buttons()
	_update_hud()


func _pause() -> void:
	if page == Page.LIVE:
		_show_break(false)


func _show_break(finished: bool) -> void:
	page = Page.RESULT if finished else Page.PAUSED
	court.set_paused(true)
	%Shade.show()
	%Setup.hide()
	%Break.show()
	%FinalScore.text = "%d  –  %d" % [sim.score[0], sim.score[1]]
	var mine := sim.stats[0]
	%Stats.text = "Hoàn hảo %d   ·   Đập cầu %d   ·   Cứu cầu %d\nVung hụt %d   ·   Hết hơi %d lần   ·   Rally dài nhất %d" % [
			mine[&"perfects"], mine[&"smashes"], mine[&"saves"], mine[&"whiffs"], mine[&"tired"], sim.longest_rally]
	%Continue.visible = not finished
	%Stars.visible = finished and ai != null
	if finished:
		stars = stars_for(sim)
		%BreakHeading.text = "Thắng!" if sim.winner == 0 else "Thua"
		%Stars.text = star_text(stars)
		%Replay.text = "Đấu lại"
		_save_records()
		%Replay.grab_focus()
	else:
		%BreakHeading.text = "Tạm dừng"
		%Replay.text = "Chơi lại từ đầu"
		%Continue.grab_focus()


## Keeps the best stars against this level and the longest rally on this device.
func _save_records() -> void:
	var settings := LocalSettings.new(settings_path)
	if sim.longest_rally > int(settings.value(SETTINGS_SECTION, "longest_rally", 0)):
		settings.set_value(SETTINGS_SECTION, "longest_rally", sim.longest_rally)
	if level == null:
		return
	var key := "stars_%s" % level.level_id
	if stars > int(settings.value(SETTINGS_SECTION, key, 0)):
		settings.set_value(SETTINGS_SECTION, key, stars)


func _update_hud() -> void:
	%Score.text = "Bạn   %d  –  %d   %s" % [sim.score[0], sim.score[1], level.rival_name if level != null else "Tập"]
	%Rally.visible = sim.rally_hits >= 4 and sim.phase == BadmintonMatch.Phase.RALLY
	%Rally.text = "Rally %d" % sim.rally_hits
	var banner := ""
	var status := ""
	match sim.phase:
		BadmintonMatch.Phase.COUNTDOWN:
			banner = str(ceili(sim.countdown_left / 30.0))
		BadmintonMatch.Phase.SERVE:
			if sim.match_point(0) or sim.match_point(1):
				banner = "ĐIỂM QUYẾT ĐỊNH"
			if sim.server == 0:
				status = _serve_hint_text()
	if status.is_empty() and sim.phase == BadmintonMatch.Phase.RALLY and sim.players[0].tired(sim.params):
		status = "Hết hơi: đừng bấm đánh liên tục, chờ cầu tới rồi mới vung"
	%Banner.text = banner
	%Banner.visible = not banner.is_empty()
	%Status.text = status


func _serve_hint_text() -> String:
	return "%s để giao cầu   ·   giữ %s để giao ngắn" % [_key_name(&"bd_swing"), _key_name(&"bd_right")]


func _notification(what: int) -> void:
	if what in LEFT_NOTICES and page == Page.LIVE:
		# No key's release reaches a window without the focus.
		for action in ACTIONS:
			Input.action_release(action)
		pressed_between_ticks = 0
		_pause()


func _physics_process(_delta: float) -> void:
	if page != Page.LIVE:
		return
	if sim.phase == BadmintonMatch.Phase.FINISHED:
		_finish_ticks += 1
		if court.reduced_motion or _finish_ticks > SLOW_FRAMES or _finish_ticks % 2 == 0:
			court.advance()
		if _finish_ticks >= FINISH_TICKS:
			_show_break(true)
		return
	_tick()


## One tick of the match and of what shows it.
func _tick() -> void:
	# A key let go and pressed again within a tick is a new press.
	sim.players[0].previous &= ~pressed_between_ticks
	sim.step(_buttons() | pressed_between_ticks, ai.decide(sim) if ai != null else 0)
	pressed_between_ticks = 0
	court.advance()
	_update_hud()


func _input(event: InputEvent) -> void:
	if page == Page.LIVE and event.is_pressed() and not event.is_echo():
		# A tap shorter than a tick still counts.
		for i in range(2, ACTIONS.size()):
			if event.is_action_pressed(ACTIONS[i]):
				pressed_between_ticks |= 1 << i
	if event.is_action_pressed(&"pause") and page in [Page.LIVE, Page.PAUSED]:
		if page == Page.LIVE:
			_pause()
		else:
			_resume()
		get_viewport().set_input_as_handled()
