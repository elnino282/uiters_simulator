class_name FootballScreen
extends Control
## Standalone playtest entry. This scene owns input and never pauses the SceneTree.

enum Page { SETUP, LIVE, PAUSED, RESULT }
const ACTIONS: Array[StringName] = [&"left", &"right", &"jump", &"kick", &"super"]
const VARIANTS := ["A · Classic", "B · Hybrid Physics", "C · Hybrid + WOW"]
const SCENARIOS := ["Trận 60 giây", "Sút bóng lăn", "Đón bóng bổng", "Cứu bóng sát xà"]
## P2 is a person or the campus computer player (PD-066) at one of its levels.
const OPPONENTS := ["P2: người", "P2: máy Dễ", "P2: máy Vừa", "P2: máy Khó"]
const AI_LEVELS: Array[StringName] = [&"", &"easy", &"normal", &"hard"]

@onready var pitch: FootballPitchView = $Pitch
@onready var mode: OptionButton = %Variant
@onready var drill: OptionButton = %Scenario
@onready var opponent: OptionButton = %Opponent
@onready var reverse: CheckButton = %Mirror
@onready var super_shot: CheckButton = %Super
@onready var reduced: CheckButton = %Reduced
## A/B: an overhead kick comes off the far wall as hard as any other ball (as it did before bicycle_wall_rebound).
@onready var old_wall: CheckButton = %OldWall
var page := Page.SETUP
var sim: FootballMatch
## The computer on seat 1, or null when P2 is a person.
var ai: FootballAI
var pressed_between_ticks := PackedInt32Array([0, 0])
var _slow_frames: int = 0


func _ready() -> void:
	for title: String in VARIANTS:
		mode.add_item(title)
	for title: String in SCENARIOS:
		drill.add_item(title)
	for title: String in OPPONENTS:
		opponent.add_item(title)
	opponent.item_selected.connect(func(_id: int) -> void: _update_hints())
	mode.item_selected.connect(_variant_changed)
	drill.item_selected.connect(func(_id: int) -> void: _update_options())
	super_shot.toggled.connect(func(_on: bool) -> void: _update_hints())
	%Start.pressed.connect(start)
	%Replay.pressed.connect(start)
	%SetupButton.pressed.connect(show_setup)
	%Continue.pressed.connect(_resume)
	%Pause.pressed.connect(_pause)
	%Skip.pressed.connect(_skip_goal)
	pitch.bind(FootballMatch.new(), false, false)
	show_setup()


func show_setup() -> void:
	page = Page.SETUP
	pitch.clear_aim()
	%HUD.hide()
	%Shade.show()
	%Setup.show()
	%Break.hide()
	_update_options()
	%Start.grab_focus()


func _update_options() -> void:
	reverse.disabled = drill.selected == FootballMatch.Scenario.MATCH
	super_shot.disabled = mode.selected != FootballMatch.VariantMode.WOW
	reduced.disabled = super_shot.disabled
	old_wall.disabled = mode.selected == FootballMatch.VariantMode.CLASSIC
	_update_hints()


func _variant_changed(_id: int) -> void:
	if mode.selected != FootballMatch.VariantMode.WOW:
		super_shot.button_pressed = false
	_update_options()


func _action(seat: int, slot: StringName) -> StringName:
	return StringName("hf_p%d_%s" % [seat + 1, slot])


func _key_name(seat: int, slot: StringName) -> String:
	for event in InputMap.action_get_events(_action(seat, slot)):
		if event is InputEventKey:
			return (event as InputEventKey).as_text_physical_keycode()
	return "?"


func _update_hints() -> void:
	var lines := PackedStringArray()
	for i in 2:
		var keys := PackedStringArray()
		for slot in ACTIONS:
			if slot != &"super" or super_shot.button_pressed:
				keys.append(_key_name(i, slot))
		lines.append("P%d   %s" % [i + 1, "máy" if i == 1 and opponent.selected > 0 else " / ".join(keys)])
	%Controls.text = "\n".join(lines)
	%Legend.text = "Trái / phải / nhảy / sút" + (" / siêu sút" if super_shot.button_pressed else "")


func _buttons(seat: int) -> int:
	var mask := 0
	for i in ACTIONS.size():
		if Input.is_action_pressed(_action(seat, ACTIONS[i])):
			mask |= 1 << i
	return mask


func start() -> void:
	var tuning := FootballMatch.PARAMS
	if old_wall.button_pressed:
		tuning = tuning.duplicate() as FootballParams
		tuning.bicycle_wall_rebound = tuning.rebound
	sim = FootballMatch.new(mode.selected as FootballMatch.VariantMode, drill.selected as FootballMatch.Scenario,
			reverse.button_pressed and not reverse.disabled, super_shot.button_pressed, tuning)
	ai = null
	if opponent.selected > 0:
		var level := AI_LEVELS[opponent.selected]
		ai = FootballAI.new(load("res://data/minigames/head_football/ai_%s.tres" % level) as FootballAIParams, 1,
				int(Time.get_ticks_usec() % 1_000_000) + 1)
	pitch.bind(sim, mode.selected == FootballMatch.VariantMode.WOW, reduced.button_pressed)
	%VariantName.text = VARIANTS[mode.selected]
	_resume()


func _resume() -> void:
	page = Page.LIVE
	%Shade.hide()
	%HUD.show()
	get_viewport().gui_release_focus()
	# Held menu keys must not start a kick on the first live tick.
	for i in 2:
		pressed_between_ticks[i] = 0
		sim.players[i].previous = _buttons(i)
	_update_hud()


func _pause() -> void:
	if page == Page.LIVE:
		_show_break(false)


func _show_break(finished: bool) -> void:
	page = Page.RESULT if finished else Page.PAUSED
	pitch.clear_aim()
	%Shade.show()
	%Setup.hide()
	%Break.show()
	%Skip.hide()
	%BreakHeading.text = "Hết giờ" if finished else "Tạm dừng"
	%FinalScore.text = "%d  –  %d" % [sim.score[0], sim.score[1]]
	%LastGoal.text = _goal_line() if sim.scorer >= 0 else "Chưa có bàn thắng"
	%Continue.visible = not finished
	%Replay.text = "Đấu lại" if finished else "Chơi lại từ đầu"
	if finished:
		%Replay.grab_focus()
	else:
		%Continue.grab_focus()


func _goal_line() -> String:
	return "P%d phản lưới" % (2 - sim.scorer) if sim.own_goal else "P%d ghi bàn!" % (sim.scorer + 1)


func _update_hud() -> void:
	var seconds := ceili(sim.ticks_left / 60.0)
	%Clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	%Score.text = "P1   %d  –  %d   P2" % [sim.score[0], sim.score[1]]
	%Banner.visible = sim.phase == FootballMatch.Phase.GOAL
	if %Banner.visible:
		%Banner.text = _goal_line()
	%Skip.visible = %Banner.visible and mode.selected == FootballMatch.VariantMode.WOW
	%SuperState.visible = super_shot.button_pressed
	if %SuperState.visible:
		%SuperState.text = "Siêu sút     P1  %d/1     P2  %d/1" % [int(sim.players[0].super_available), int(sim.players[1].super_available)]


func _skip_goal() -> void:
	if sim.phase == FootballMatch.Phase.GOAL:
		sim.goal_ticks = 1


func _physics_process(_delta: float) -> void:
	if page != Page.LIVE:
		return
	# C without reduced motion: a goal-bound shot plays at half speed (the match is unchanged).
	if pitch.wow and not pitch.reduced_motion and sim.phase == FootballMatch.Phase.LIVE \
			and sim.goal_ahead(FootballVersusScreen.SLOW_LOOKAHEAD) >= 0 and _slow_frames < FootballVersusScreen.SLOW_FRAMES:
		_slow_frames += 1
		if _slow_frames % 2 == 1:
			return
	elif sim.phase != FootballMatch.Phase.LIVE or sim.goal_ahead(FootballVersusScreen.SLOW_LOOKAHEAD) < 0:
		_slow_frames = 0
	var seat_two := ai.decide(sim) if ai != null else _buttons(1) | pressed_between_ticks[1]
	sim.step(_buttons(0) | pressed_between_ticks[0], seat_two)
	pressed_between_ticks.fill(0)
	pitch.advance()
	var left := _buttons(0)
	var right := _buttons(1)
	pitch.set_aim(sim.preview_kick(0, left, right), sim.preview_kick(1, left, right) if ai == null else null)
	_update_hud()
	if sim.phase == FootballMatch.Phase.FINISHED:
		_show_break(true)


func _input(event: InputEvent) -> void:
	if page == Page.LIVE and event.is_pressed() and not event.is_echo():
		for seat in 2:
			for i in range(2, ACTIONS.size()):
				if event.is_action_pressed(_action(seat, ACTIONS[i])):
					pressed_between_ticks[seat] |= 1 << i
	if event.is_action_pressed(&"pause") and page in [Page.LIVE, Page.PAUSED]:
		if page == Page.LIVE:
			_pause()
		else:
			_resume()
		get_viewport().set_input_as_handled()
