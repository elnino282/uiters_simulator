class_name FootballVersusScreen
extends Control
## Đấu máy 1v1 (PD-066): one head-football match on the campus, the player against FootballAI. It owns the
## FootballMatch (rules B with the feedback and the one Super of C) and steps it once per physics frame with the
## player's keys (actions hf_p1_*, short taps kept between ticks) and the computer's mask. The match starts with a
## 3-2-1, the player's kick guide shows when a kick would connect, Esc pauses (the match stops; the SceneTree does
## not), and 90 ticks after the final whistle it reports through `match_finished`. FootballWiring listens.

## The match ended: {winner, my_team, score, difficulty, level_name, opponent, seconds}.
signal match_finished(summary: Dictionary)
signal leave_requested

const AI_PATH := "res://data/minigames/head_football/ai_%s.tres"
const ACTIONS: Array[StringName] = [&"left", &"right", &"jump", &"kick", &"super"]
## Fictional students on the computer's seat.
const NPC_NAMES: PackedStringArray = ["Gia Huy", "Minh Anh", "Lan Chi", "Quốc Bảo"]
## Ticks the finished match stays on screen before the result, and the "Bắt đầu!" after the countdown.
const END_TICKS := 90
const GO_TICKS := 40
## While a shot is about to go in, the screen steps the match every other frame (the match itself is unchanged), for
## at most this many frames per shot.
const SLOW_FRAMES := 40
const SLOW_LOOKAHEAD := 20
const YOU := "Bạn"

@onready var pitch: FootballPitchView = $Pitch
var sim: FootballMatch
var ai: FootballAI
var difficulty: StringName = &"normal"
var level_name: String = ""
var opponent: String = ""
## The player's look (FootballWiring sets it before start), or null for the default athlete.
var my_look: AvatarLook
var paused: bool = false
var _pressed_between_ticks: int = 0
var _end_left: int = -1
var _go_left: int = 0
var _slow_frames: int = 0
var _skip_frame: bool = false
## Physics frames on which the match was not stepped (slow motion).
var skipped_frames: int = 0


func _ready() -> void:
	(%Continue as Button).pressed.connect(resume)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	(%Shade as Control).hide()


func start(level: StringName, rng_seed: int) -> void:
	difficulty = level
	var params := load(AI_PATH % level) as FootballAIParams
	level_name = params.display_name
	opponent = NPC_NAMES[absi(rng_seed) % NPC_NAMES.size()]
	sim = FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true,
			FootballMatch.PARAMS, true)
	ai = FootballAI.new(params, 1, rng_seed)
	if my_look != null:
		pitch.set_look(0, my_look)
	pitch.bind(sim, true, false)
	(%Level as Label).text = "Đấu máy · %s" % level_name
	_end_left = -1
	_go_left = 0
	resume()


func pause() -> void:
	if sim == null or paused or sim.phase == FootballMatch.Phase.FINISHED:
		return
	paused = true
	pitch.clear_aim()
	pitch.set_paused(true)
	(%Shade as Control).show()
	(%Continue as Button).grab_focus()


func resume() -> void:
	paused = false
	if pitch != null:
		pitch.set_paused(false)
	(%Shade as Control).hide()
	get_viewport().gui_release_focus()
	# Keys held through the pause (or the menus) do not fire on the first tick back.
	_pressed_between_ticks = 0
	sim.players[0].previous = _buttons()
	_update_hud()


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
		_end_left -= 1
		if _end_left == 0:
			match_finished.emit(summary())
		return
	if _slow_motion():
		return
	var was_kickoff := sim.phase == FootballMatch.Phase.KICKOFF
	var computer := ai.decide(sim)
	sim.step(_buttons() | _pressed_between_ticks, computer)
	_pressed_between_ticks = 0
	if was_kickoff and sim.phase == FootballMatch.Phase.LIVE:
		_go_left = GO_TICKS
	_go_left = maxi(_go_left - 1, 0)
	pitch.advance()
	pitch.set_aim(sim.preview_kick(0, _buttons(), 0), null)
	if sim.phase == FootballMatch.Phase.FINISHED:
		_end_left = END_TICKS
		pitch.clear_aim()
	_update_hud()


## True on a frame the slowed screen leaves out: a goal-bound shot plays at half speed (SLOW_FRAMES at most).
func _slow_motion() -> bool:
	if sim.phase != FootballMatch.Phase.LIVE or sim.goal_ahead(SLOW_LOOKAHEAD) < 0:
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


func _update_hud() -> void:
	var seconds := ceili(sim.ticks_left / 60.0)
	(%Clock as Label).text = "%d:%02d" % [seconds / 60, seconds % 60]
	# The last ten seconds blink red.
	var hurry := sim.ticks_left <= 600 and sim.phase != FootballMatch.Phase.FINISHED and (sim.ticks_left / 15) % 2 == 0
	(%Clock as Label).modulate = Color("ff6b6b") if hurry else Color.WHITE
	(%Score as Label).text = "%s   %d  –  %d   %s" % [YOU, sim.score[0], sim.score[1], opponent]
	var banner := ""
	match sim.phase:
		FootballMatch.Phase.KICKOFF:
			banner = str(ceili(sim.kickoff_ticks / 30.0))
		FootballMatch.Phase.GOAL:
			banner = _goal_line()
		FootballMatch.Phase.FINISHED:
			banner = "Hết giờ!"
		_:
			banner = "Bắt đầu!" if _go_left > 0 else ""
	(%Banner as Label).text = banner
	var super_key := FootballHowTo.key_name(&"super")
	(%Hints as Label).text = "%s/%s chạy · %s nhảy · %s sút · %s siêu sút%s · Esc tạm dừng" % [
			FootballHowTo.key_name(&"left"), FootballHowTo.key_name(&"right"), FootballHowTo.key_name(&"jump"),
			FootballHowTo.key_name(&"kick"), super_key, "" if sim.players[0].super_available else " (đã dùng)"]


func _goal_line() -> String:
	var names := [YOU, opponent]
	if sim.own_goal:
		return "%s phản lưới!" % names[1 - sim.scorer]
	var how := ""
	if FootballPitchView.STYLE_NAMES.has(sim.goal_style) and sim.goal_style != &"body":
		how = " bằng " + String(FootballPitchView.STYLE_NAMES[sim.goal_style])
	return "%s ghi bàn%s!" % [names[sim.scorer], how]


func summary() -> Dictionary:
	var winner := -1
	if sim.score[0] != sim.score[1]:
		winner = 0 if sim.score[0] > sim.score[1] else 1
	return {"winner": winner, "my_team": 0, "score": [sim.score[0], sim.score[1]], "difficulty": String(difficulty),
			"level_name": level_name, "opponent": opponent, "seconds": sim.params.match_seconds}


func _input(event: InputEvent) -> void:
	if sim == null or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"pause") and not event.is_echo():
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
