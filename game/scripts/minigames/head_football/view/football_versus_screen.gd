class_name FootballVersusScreen
extends Control
## Đấu máy 1v1 (PD-066), laid out like the basketball versus match (VersusScreen): the pitch in %World (only it
## shakes), the HUD over it (FootballHud: the wood scoreboard with both heads, the Siêu sút panels, the key strip and
## Esc, the words, the 3-2-1 and the banners), the shared pause (VersusPause: Tiếp tục, Cách chơi, Cài đặt, Rời trận)
## and the football controls page. It owns the FootballMatch (rules B with the feedback and the one Super of C) and
## steps it once per physics frame with the player's keys (hf_p1_*, short taps kept between ticks) and the computer's
## mask, counts each side's statistics for the result, and after the final whistle plays the shared end (GameFeel.finish,
## at most END_TICKS) and reports through `match_finished`, once. A goal's words stay GOAL_TICKS: a match that ends
## meanwhile says "Hết giờ!" after them. A goal
## in the last second that ties or takes the lead has its own line ("SÁT GIỜ · VÔ-LÊ GỠ HÒA") and a bigger show.
## A decisive shot bound for the computer's goal plays at half speed on screen (the match itself is unchanged): one that
## would tie or win in the last ten seconds, or a Siêu sút. Never one the player is defending, nor with "Bóng đá: giảm
## chuyển động" of Cài đặt. Leaving the window opens the pause.
## Học chơi (FootballTutorial) drives the same screen: `start_lesson()` stages a drill, `demo` replaces the player's
## keys while the computer shows how, the opponent may stand still, and `stepped` fires after every step.

## The match ended: {winner, my_team, score, mode, difficulty, level_name, opponent, seconds, stats, opponent_stats,
## rated}.
signal match_finished(summary: Dictionary)
signal leave_requested
## Cài đặt in the pause: the wiring passes it on and the shell opens the page over the match (MENU-02).
signal settings_requested
## After every step of the match (the lessons judge it).
signal stepped

const AI_PATH := "res://data/minigames/head_football/ai_%s.tres"
const FEEL: VersusFeel = preload("res://data/minigames/head_football/football_feel.tres")
const PAUSE_SCENE := "res://scenes/minigames/basketball/versus_pause.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/head_football/football_how_to.tscn"
const ACTIONS: Array[StringName] = [&"left", &"right", &"jump", &"kick", &"super"]
## Fictional students on the computer's seat.
const NPC_NAMES: PackedStringArray = ["Gia Huy", "Minh Anh", "Lan Chi", "Quốc Bảo"]
## Ticks the finished match stays on screen before the result: the end's sequence (GameFeel.hold_frames()).
const END_TICKS := 84
## A goal's words are on show at least this long before "Hết giờ!", the final whistle and END_TICKS.
const GOAL_TICKS := 72
## A goal with at most this much left on the clock is a last-second one.
const LAST_SECOND_TICKS := 60
const LATE_FORMAT := "SÁT GIỜ · %s"
const LATE_TIE := "GỠ HÒA"
const LATE_LEAD := "VƯỢT LÊN"
const LATE_WIN := "THẮNG TRẬN"
## While a shot is about to go in, the screen steps the match every other frame, for at most this many frames.
const SLOW_FRAMES := 40
const SLOW_LOOKAHEAD := 20
## Slow motion is kept for the last ten seconds (a shot that ties or wins) and for a Siêu sút.
const SLOW_CLOCK_TICKS := 600
const YOU := "Bạn"
## The player left the window or the tab. A browser only reports the window's own.
const LEFT_NOTICES: Array[int] = [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_WM_WINDOW_FOCUS_OUT]
## own_goals: balls this side put into its own goal (the other side's goal, though nobody there shot on target).
const STAT_KEYS: PackedStringArray = ["shots", "on_target", "headers", "volleys", "supers", "saves", "traps", "own_goals"]

@onready var pitch: FootballPitchView = %Pitch
@onready var hud: FootballHud = %Hud
@onready var _touch_hud: FootballTouchHud = %TouchHud
## The shared end of a match, under the HUD.
var feel: GameFeel
var sim: FootballMatch
var settings: LocalSettings
## Set false by FootballTutorial during the demo: the playing buttons hide, Pause stays.
var touch_allowed: bool = true
## The computer on seat 1, or null (a lesson's still defender).
var ai: FootballAI
var difficulty: StringName = &"normal"
var level_name: String = ""
var opponent: String = ""
## The player's look (FootballWiring sets it before start), or null for the default athlete.
var my_look: AvatarLook
## Each side's look as the pitch and the scoreboard show it ([player, computer]), for the result's faces.
var team_looks: Array[AvatarLook] = [null, null]
var paused: bool = false
## Học chơi: no Esc pause of its own and no end of match.
var tutorial: bool = false
## While set (a lesson's demo), it gives seat 0's keys for the next step instead of the player.
var demo: Callable
## Each side's statistics this match (keys STAT_KEYS).
var stats: Array[Dictionary] = []
## Physics frames on which the match was not stepped (slow motion).
var skipped_frames: int = 0
## Seat 0's keys on the last step (the lessons light their key caps from it).
var last_keys: int = 0
var _pause: Control
var _how_to: Control
var _pressed_between_ticks: int = 0
## Ticks until the finished match is reported (-1: still playing, 0: reported).
var _end_left: int = -1
## Ticks the last goal's words must still stay on show.
var _goal_left: int = 0
var _slow_frames: int = 0
var _skip_frame: bool = false
var _moves: Array[StringName] = [&"", &""]
## Per seat: its last kick was not counted as on target (a goal from it corrects that).
var _kick_missed: Array[bool] = [false, false]


func _ready() -> void:
	for scene: Array in [[PAUSE_SCENE, &"_pause"], [HOW_TO_SCENE, &"_how_to"]]:
		var node := (load(scene[0]) as PackedScene).instantiate() as Control
		node.hide()
		add_child(node)
		set(scene[1], node)
	_pause.connect(&"resume_requested", resume)
	_pause.connect(&"leave_requested", leave_requested.emit)
	_pause.connect(&"how_to_requested", _open_how_to)
	_pause.connect(&"settings_requested", settings_requested.emit)
	_how_to.connect(&"back_requested", _close_how_to)
	feel = GameFeel.new()
	feel.name = "Feel"
	add_child(feel)
	move_child(feel, hud.get_index())
	feel.hud_bottom = VersusHudBase.BANNER_TOP
	feel.bind(%World as Node2D)
	pitch.draw_words = false
	pitch.shouted.connect(func(text: String, at: Vector2, colour: Color) -> void:
		hud.call_out(text, at, colour if colour != Color.WHITE else FootballHud.HIGHLIGHT))


## A match against the computer at `level` ("easy", "normal", "hard").
func start(level: StringName, rng_seed: int) -> void:
	difficulty = level
	var params := load(AI_PATH % level) as FootballAIParams
	level_name = params.display_name
	opponent = NPC_NAMES[absi(rng_seed) % NPC_NAMES.size()]
	hud.practice_label = ""
	_begin(FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true,
			FootballMatch.PARAMS, true), FootballAI.new(params, 1, rng_seed), level_name)


## Học chơi: `staged` is a match the lesson has set up (or null to keep the current one), `defender` the computer
## or null for a player who stands still.
func start_lesson(staged: FootballMatch, defender: FootballAI) -> void:
	tutorial = true
	opponent = "Máy"
	level_name = ""
	hud.practice_label = "Học chơi"
	_begin(staged, defender, "")


func _begin(model: FootballMatch, computer: FootballAI, level_label: String) -> void:
	sim = model
	ai = computer
	stats = [_new_stats(), _new_stats()]
	_moves = [&"", &""]
	_kick_missed = [false, false]
	# One look per seat for the pitch and the scoreboard heads alike (the computer's from its name).
	var looks: Array[AvatarLook] = [my_look if my_look != null else VersusArt.look_for("seat0"),
			VersusArt.look_for("football:%s" % opponent)]
	if my_look != null:
		pitch.set_look(0, my_look)
	pitch.set_look(1, looks[1])
	feel.stop()
	feel.follow(settings)
	var reduced := feel.reduced_motion
	pitch.bind(sim, true, reduced)
	hud.reduced_motion = reduced
	sim.contact.connect(_on_contact)
	sim.touched.connect(_on_touched)
	team_looks = looks
	hud.setup(VersusArt.new(), FEEL, looks, level_label)
	(hud.get_node("%RedChip") as Label).text = "XANH"
	(hud.get_node("%GreenChip") as Label).text = "TRẮNG"
	_end_left = -1
	_goal_left = 0
	skipped_frames = 0
	paused = false
	resume()
	_refresh()


func is_over() -> bool:
	return sim != null and sim.phase == FootballMatch.Phase.FINISHED


func pause() -> void:
	if paused or sim == null or is_over() or tutorial:
		return
	paused = true
	pitch.clear_aim()
	pitch.set_paused(true)
	_pause.call(&"open", false)
	_refresh_touch_hud()


func resume() -> void:
	var was_paused := paused
	paused = false
	pitch.set_paused(false)
	_pause.call(&"close")
	_how_to.hide()
	# Keys held through the pause (or the menus) do not fire on the first tick back.
	_pressed_between_ticks = 0
	if sim != null:
		sim.players[0].previous = _buttons()
	if was_paused:
		get_viewport().gui_release_focus()
	_refresh_touch_hud()


func _open_how_to() -> void:
	_pause.call(&"close")
	_how_to.call(&"setup", false)
	_how_to.call(&"set_touch_enabled", TouchSettings.is_enabled(settings))
	_how_to.show()
	_refresh_touch_hud()
	_how_to.call(&"focus_default")


func _close_how_to() -> void:
	_how_to.hide()
	_refresh_touch_hud()
	_pause.call(&"open", false)


func _buttons() -> int:
	var mask := 0
	for i in ACTIONS.size():
		if Input.is_action_pressed(StringName("hf_p1_%s" % ACTIONS[i])):
			mask |= 1 << i
	return mask


func _physics_process(_delta: float) -> void:
	if sim == null or paused:
		return
	if _end_left >= 0:
		_advance_end()
		return
	if _slow_motion():
		hud.advance()
		return
	_goal_left = maxi(_goal_left - 1, 0)
	var was_kickoff := sim.phase == FootballMatch.Phase.KICKOFF
	var mine := (demo.call() as int) if demo.is_valid() else _buttons() | _pressed_between_ticks
	var computer := ai.decide(sim) if ai != null else 0
	last_keys = mine
	# Let go and pressed again between two ticks is a new press, though the key looks held on both.
	sim.players[0].previous &= ~_pressed_between_ticks
	sim.step(mine, computer)
	_pressed_between_ticks = 0
	if was_kickoff and sim.phase == FootballMatch.Phase.LIVE:
		hud.show_banner(FootballHud.START)
	_watch_moves()
	pitch.full_time_held = _goal_left > 0
	pitch.advance()
	pitch.set_aim(sim.preview_kick(0, _buttons(), 0) if not demo.is_valid() else null, null)
	if is_over() and not tutorial:
		_end_left = END_TICKS + _goal_left
		pitch.clear_aim()
		if _goal_left == 0:
			_full_time()
	_refresh()
	stepped.emit()


## One frame after the match ended: the last goal's words first, then "Hết giờ!", the whistle and the shared end, then
## the report (at once when the player skips the end).
func _advance_end() -> void:
	if _end_left == 0:
		return
	_end_left -= 1
	var whistle := _goal_left > 0 and _end_left == END_TICKS
	if whistle:
		_goal_left = 0
		pitch.full_time_held = false
	pitch.advance()
	hud.advance()
	if whistle:
		_full_time()
	if _end_left == 0 or (_goal_left == 0 and not feel.holds_result()):
		_end_left = 0
		match_finished.emit(summary())


## The whistle has gone: "Hết giờ!" and the shared end. The pitch's drawing stands still for its hit-stop.
func _full_time() -> void:
	hud.show_banner(FootballHud.TIME_UP)
	var lead := sim.score[0] - sim.score[1]
	if lead == 0:
		pitch.hold = feel.finish(GameFeel.Outcome.EVEN, {"word": GameFeel.DRAW_WORD})
	else:
		pitch.hold = feel.finish(GameFeel.Outcome.WIN if lead > 0 else GameFeel.Outcome.LOSS,
				{"line": GameFeel.CLOSE_LINE if absi(lead) == 1 else ""})


func _refresh() -> void:
	hud.show_match(sim, 0, sim.players[0].super_available or sim.players[1].super_available or not tutorial)
	hud.advance()
	_refresh_touch_hud()


func _refresh_touch_hud() -> void:
	var touch := TouchSettings.is_enabled(settings)
	if _pause is VersusPause:
		(_pause as VersusPause).set_touch_enabled(touch)
	if _touch_hud == null:
		return
	hud.touch_enabled = touch
	var active := touch and sim != null and not paused and not is_over() and (_how_to == null or not _how_to.visible)
	_touch_hud.set_active(active)
	_touch_hud.set_play_controls(touch_allowed)
	if active:
		_touch_hud.set_super_ready(sim.players[0].super_available)
	(hud.get_node("%Hints") as Control).visible = not touch
	var pause_hint := hud.get_node_or_null("PauseHint") as Control
	if pause_hint != null:
		pause_hint.visible = not touch


## True on a frame the slowed screen leaves out: a decisive shot bound for the computer's goal plays at half speed
## (SLOW_FRAMES at most). A shot at the player's own goal never does: it would throw off the save.
func _slow_motion() -> bool:
	if (tutorial or pitch.reduced_motion or sim.phase != FootballMatch.Phase.LIVE or not _decisive()
			or sim.goal_ahead(SLOW_LOOKAHEAD) < 0 or sim._ahead_defender != 1):
		_slow_frames = 0
		_skip_frame = false
		return false
	if _slow_frames >= SLOW_FRAMES:
		return false
	_slow_frames += 1
	_skip_frame = not _skip_frame
	if _skip_frame:
		skipped_frames += 1
	return _skip_frame


## Whether a goal now would matter enough to slow down: a Siêu sút, or the last ten seconds with the shooter level or
## one behind. (Checked before the costlier look ahead; who would score is read from the last touch.)
func _decisive() -> bool:
	if sim.touch_style == &"super":
		return true
	if sim.ticks_left > SLOW_CLOCK_TICKS or sim.last_touch < 0:
		return false
	var behind := sim.score[1 - sim.last_touch] - sim.score[sim.last_touch]
	return behind == 0 or behind == 1


## Counts chest and thigh traps (a move the match shows rather than reports).
func _watch_moves() -> void:
	for seat in 2:
		var move := sim.players[seat].move
		if move != _moves[seat] and String(move).begins_with("trap"):
			stats[seat].traps += 1
		_moves[seat] = move


func _on_contact(kind: StringName, seat: int) -> void:
	match kind:
		&"kick":
			if seat < 0:
				return
			stats[seat].shots += 1
			if sim.last_kick_style in [&"volley", &"bicycle"]:
				stats[seat].volleys += 1
			if sim.last_kick_style == &"super":
				stats[seat].supers += 1
			_kick_missed[seat] = not (sim.goal_ahead(120) >= 0 and sim._ahead_defender == 1 - seat)
			if not _kick_missed[seat]:
				stats[seat].on_target += 1
		&"save":
			if seat >= 0:
				stats[seat].saves += 1
		&"goal":
			# A kick that scores was on target, whatever the look-ahead said when it left the foot (a bounce off the
			# ground or the bar, a goal later than the look-ahead reaches). `goal_style` is the scorer's own touch, also
			# when the defender only deflected the shot.
			if sim.goal_style == sim.last_kick_style and _kick_missed[seat]:
				_kick_missed[seat] = false
				stats[seat].on_target += 1
			if sim.own_goal:
				stats[1 - seat].own_goals += 1
			_goal_left = GOAL_TICKS
			hud.flash_score(seat)
			var late := late_line()
			hud.show_banner(goal_line() if late.is_empty() else late)
			if not late.is_empty():
				pitch.celebrate_late_goal()


func _on_touched(kind: StringName, seat: int) -> void:
	if kind == &"head" and seat >= 0:
		stats[seat].headers += 1


func goal_line() -> String:
	var names := [YOU, opponent]
	if sim.own_goal:
		return "%s phản lưới!" % names[1 - sim.scorer]
	var how := ""
	if FootballPitchView.STYLE_NAMES.has(sim.goal_style) and sim.goal_style != &"body":
		how = " bằng " + String(FootballPitchView.STYLE_NAMES[sim.goal_style])
	return "%s ghi bàn%s!" % [names[sim.scorer], how]


## The line of a last-second goal that ties the match or takes the lead ("" for any other goal): how the player scored
## it, or the computer's name.
func late_line() -> String:
	if tutorial or sim.scorer < 0 or sim.own_goal or sim.ticks_left > LAST_SECOND_TICKS:
		return ""
	var lead := sim.score[sim.scorer] - sim.score[1 - sim.scorer]
	if lead != 0 and lead != 1:
		return ""
	var outcome := LATE_TIE if lead == 0 else (LATE_WIN if sim.ticks_left <= 1 else LATE_LEAD)
	var who := opponent if sim.scorer == 1 else ""
	if sim.scorer == 0 and FootballPitchView.STYLE_NAMES.has(sim.goal_style) and sim.goal_style != &"body":
		who = String(FootballPitchView.STYLE_NAMES[sim.goal_style]).trim_prefix("cú ")
	return LATE_FORMAT % ("%s %s" % [who.to_upper(), outcome]).strip_edges()


func summary() -> Dictionary:
	var winner := -1
	if sim.score[0] != sim.score[1]:
		winner = 0 if sim.score[0] > sim.score[1] else 1
	return {"winner": winner, "my_team": 0, "score": [sim.score[0], sim.score[1]], "mode": "npc_1v1",
			"difficulty": String(difficulty), "level_name": level_name, "opponent": opponent,
			"seconds": sim.params.match_seconds, "stats": stats[0].duplicate(), "opponent_stats": stats[1].duplicate(),
			"rated": false}


static func _new_stats() -> Dictionary:
	var counts := {}
	for key in STAT_KEYS:
		counts[key] = 0
	return counts


## The player left the window or the tab: nothing stays held and the match waits.
func _notification(what: int) -> void:
	if what in LEFT_NOTICES and sim != null:
		for slot in ACTIONS:
			Input.action_release(StringName("hf_p1_%s" % slot))
		_touch_hud.release_all()
		_pressed_between_ticks = 0
		pause()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		_refresh_touch_hud()
	if sim == null or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"pause") and not event.is_echo() and not tutorial:
		if _how_to.visible:
			return  # the controls page goes back to the pause by itself
		get_viewport().set_input_as_handled()
		if paused:
			resume()
		else:
			pause()
		return
	if paused or not event.is_pressed() or event.is_echo():
		return
	for i in range(2, ACTIONS.size()):
		if event.is_action_pressed(StringName("hf_p1_%s" % ACTIONS[i])):
			_pressed_between_ticks |= 1 << i
