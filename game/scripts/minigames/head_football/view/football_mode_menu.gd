class_name FootballModeMenu
extends VersusModeMenu
## Each format has its own level selector. Online availability never locks solo play.

signal first_shot_chosen

const CPU_LINES := {
	&"easy": "Máy áp sát chậm, thường sút gần",
	&"normal": "Máy tăng tốc khi đuổi bóng, biết chọn góc sút",
	&"hard": "Máy áp sát nhanh, sút xa và phòng ngự chặt",
}
const CPU_BUTTONS := {&"easy": ^"%FivesEasy", &"normal": ^"%FivesNormal", &"hard": ^"%FivesHard"}

var fives_level := &"easy"


func _ready() -> void:
	# Bring the inherited online actions beside their 1v1 levels, and the room status into the footer.
	var actions := $Cards/Npc1v1Card/Rows/Levels as HBoxContainer
	actions.get_parent().move_child(actions, -1)
	for button: Button in [%Npc1v1, %Friend1v1, %Matches]:
		button.reparent(actions, false)
	var status := $Cards/Friend1v1Card/Row as HBoxContainer
	var footer := $Cards/TutorialCard/Row as HBoxContainer
	$Cards/TutorialCard/Row/Line1.reparent($Cards/TutorialCard/Row/PracticeInfo, false)
	status.reparent(footer, false)
	footer.move_child(status, 0)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	super()
	%FirstShot.pressed.connect(first_shot_chosen.emit)
	%Fives.pressed.connect(mode_chosen.emit.bind(FivesRules.MODE))
	%Solo.pressed.connect(mode_chosen.emit.bind(FivesRules.SOLO))
	%Coop.pressed.connect(func() -> void: mode_chosen.emit(FivesRules.COOP.find_key(fives_level)))
	var group := ButtonGroup.new()
	for level_id: StringName in CPU_BUTTONS:
		var button := get_node(CPU_BUTTONS[level_id]) as Button
		button.button_group = group
		button.pressed.connect(pick_fives_level.bind(level_id))
	pick_fives_level(fives_level)


func pick_fives_level(level_id: StringName) -> void:
	fives_level = level_id
	(get_node(CPU_BUTTONS[level_id]) as Button).button_pressed = true
	%CpuHint.text = CPU_LINES[level_id]


func set_online_enabled(on: bool, others: int = 0, matches: bool = false) -> void:
	super(on, others, matches)
	%Matches.visible = true
	%Matches.disabled = not on or not matches
	%Fives.disabled = not on
	%Coop.disabled = not on
	if on and matches and others == 0:
		%Line1.text = "Phòng vắng · Rủ bạn bằng mã"


func set_touch_enabled(on: bool) -> void:
	super(on)
	for button: Button in [%Fives, %Solo, %Coop, %FivesEasy, %FivesNormal, %FivesHard]:
		TouchUi.apply_min_height(button, on)
