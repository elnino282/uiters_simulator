class_name FivesScreen
extends Control

signal leave_requested
signal settings_requested
signal practice_choice(repeat: bool)

const Buttons = FivesRules.Key
const MOVES := {&"move_left": Buttons.LEFT, &"move_right": Buttons.RIGHT, &"move_up": Buttons.UP,
		&"move_down": Buttons.DOWN, &"fives_sprint": Buttons.SPRINT}
const ACTIONS := {&"fives_pass": Buttons.PASS, &"fives_shoot": Buttons.SHOOT, &"fives_switch": Buttons.SWITCH}

var client: FivesClient
var settings: LocalSettings
var finished := false
var _presses := 0
var _touch := false
@onready var pitch: FivesPitch = $Pitch
@onready var hud: FivesHud = $Hud
@onready var menu: VersusPause = $Pause
@onready var guide: VersusHowTo = $HowTo


func _ready() -> void:
	$Touch.visible = _touch
	$PauseButton.pressed.connect(pause)
	menu.resume_requested.connect(resume)
	menu.leave_requested.connect(leave_requested.emit)
	menu.settings_requested.connect(settings_requested.emit)
	menu.how_to_requested.connect(_show_guide)
	guide.back_requested.connect(_back_to_pause)
	MobilePlatform.bind_viewport_safe_area(self, _apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	MobilePlatform.apply_anchored_safe_area($PauseButton, MobilePlatform.viewport_safe_insets(self), -1, 1)


func _show_guide() -> void:
	if finished and client.practice != null:
		practice_choice.emit(true)
		return
	menu.hide()
	guide.show()


func _back_to_pause() -> void:
	guide.hide()
	menu.show()
	(menu.get_node("%HowTo") as Button).grab_focus()


func start(session: FivesClient) -> void:
	client = session
	hud.client = client
	hud.ball_center = pitch.present(client)
	hud.queue_redraw()


func _physics_process(_delta: float) -> void:
	var paused := menu.visible or guide.visible
	if client == null or finished or (client.game.humans == 1 and paused):
		return
	var mask := _presses
	_presses = 0
	for action: StringName in MOVES:
		if Input.is_action_pressed(action):
			mask |= int(MOVES[action])
	client.advance(0 if paused else mask)
	if _touch:
		var can_pass := client.game.owner == client.game.controlled[client.seat]
		var action := $Touch/Pass as TouchActionButton
		var held := client.game.keeper_holding()
		var caption := "Chờ" if held else "Chuyền" if can_pass else "Cướp"
		if action.label_text != caption:
			action.label_text = caption
			for button: TouchActionButton in [action, $Touch/Shoot]:
				if held:
					button.release_all()
				button.set_process_input(not held)
				button.modulate.a = 0.55 if held else 1.0
	hud.ball_center = pitch.present(client)
	if client.practice != null and client.practice.complete:
		finished = true
		hud.ended = true
		$Touch.hide()
		$PauseButton.hide()
		menu.open_done("Hoàn thành Sân 5!", "Bạn đã dẫn bóng, chuyền,\nđổi cầu thủ và ghi bàn.")
		(menu.get_node("%Resume") as Button).text = "Đấu máy · " + MatchEntry.LEVEL_NAMES[client.game.difficulty]
	elif client.game.humans == 1 and client.game.ticks_left == 0:
		finish({"winner": client.game.winner(), "my_team": 0, "score": client.game.score.duplicate()})
	hud.queue_redraw()


func _input(event: InputEvent) -> void:
	if client == null or not is_visible_in_tree() or event.is_echo():
		return
	if event is InputEventScreenTouch:
		TouchSettings.note_touch_event(event)
		if not _touch and TouchSettings.is_enabled(settings):
			set_touch_enabled(true)
	if guide.visible:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if finished:
			leave_requested.emit()
		elif menu.visible:
			resume()
		else:
			pause()
		return
	if menu.visible:
		return
	for action: StringName in ACTIONS:
		if event.is_action_pressed(action):
			_presses |= int(ACTIONS[action])


func set_touch_enabled(on: bool) -> void:
	_touch = on
	$Touch.visible = on and not $Pause.visible and not $HowTo.visible and not finished
	($HowTo as VersusHowTo).set_touch_enabled(on)
	($Pause as VersusPause).set_touch_enabled(on)
	($Hud as FivesHud).touch = on
	$Hud.queue_redraw()


func pause() -> void:
	if finished or menu.visible or guide.visible:
		return
	_presses = 0
	$Touch.hide()
	$PauseButton.hide()
	var online := client.game.humans > 1
	menu.open(online)
	if online:
		(menu.get_node("%Leave") as Button).text = "Rời trận"
		(menu.get_node("%OnlineNote") as Label).text = "Trận online vẫn đang chạy.\nRời trận sẽ hủy trận cho cả nhóm."


func resume() -> void:
	if finished and client.practice != null:
		practice_choice.emit(false)
		return
	menu.close()
	$Touch.visible = _touch
	$PauseButton.show()
	get_viewport().gui_release_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and client != null:
		pause()


func finish(result: Dictionary) -> void:
	finished = true
	guide.hide()
	hud.ended = true
	hud.queue_redraw()
	client.send_input = Callable()
	$Touch.hide()
	$PauseButton.hide()
	var reason := str(result.get("reason", ""))
	if not reason.is_empty():
		menu.open_ended(reason)
		return
	var winner := int(result.winner)
	var outcome := "Hòa!" if winner == -1 else "Thắng!" if winner == int(result.my_team) else "Thua"
	client.game.score.assign(result.score)
	client.game.countdown = 0
	client.game.ticks_left = 0
	menu.open_ended("Đỏ   %d  –  %d   Trắng" % client.game.score)
	(menu.get_node("Center/Card/Rows/Title") as Label).text = outcome
	if client.game.humans == 1:
		(menu.get_node("%Leave") as Button).text = "Về chọn trận"
