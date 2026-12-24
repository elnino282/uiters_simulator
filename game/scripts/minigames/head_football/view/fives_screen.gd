class_name FivesScreen
extends Control

signal leave_requested
signal settings_requested

const Buttons = FivesRules.Key
const MOVES := {&"move_left": Buttons.LEFT, &"move_right": Buttons.RIGHT, &"move_up": Buttons.UP,
		&"move_down": Buttons.DOWN, &"fives_sprint": Buttons.SPRINT}
const ACTIONS := {&"fives_pass": Buttons.PASS, &"fives_shoot": Buttons.SHOOT, &"fives_switch": Buttons.SWITCH}

var client: FivesClient
var finished := false
var _presses := 0
var _touch := false
@onready var pitch: FivesPitch = $Pitch
@onready var hud: FivesHud = $Hud


func start(remote: FivesClient) -> void:
	client = remote
	hud.client = client
	pitch.present(client)
	hud.queue_redraw()


func _physics_process(_delta: float) -> void:
	if client == null or finished:
		return
	var mask := _presses
	_presses = 0
	for action: StringName in MOVES:
		if Input.is_action_pressed(action):
			mask |= int(MOVES[action])
	client.advance(mask)
	if _touch:
		var can_pass := client.game.owner == client.game.controlled[client.seat]
		($Touch/Pass as TouchActionButton).label_text = "Chuyền" if can_pass else "Cướp"
	pitch.present(client)
	hud.queue_redraw()


func _input(event: InputEvent) -> void:
	if client == null or not is_visible_in_tree() or event.is_echo():
		return
	if event is InputEventScreenTouch:
		TouchSettings.note_touch_event(event)
	for action: StringName in ACTIONS:
		if event.is_action_pressed(action):
			_presses |= int(ACTIONS[action])


func set_touch_enabled(on: bool) -> void:
	_touch = on
	$Touch.visible = on
	($Hud as FivesHud).touch = on
