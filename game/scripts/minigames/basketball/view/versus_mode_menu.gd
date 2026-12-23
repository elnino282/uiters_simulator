class_name VersusModeMenu
extends Control
## 12 · Vào trận (G8, Figma 61:150; one screen for the five match games since PX-12). On top the match against the
## computer: the levels Dễ, Vừa, Khó with the stars held at each and what they ask (PX-36), and Chơi ngay, which has the focus and starts
## at the level played last (Dễ at first). Under it Chơi với người: Đấu tại chỗ (the lobby of this court or table) and,
## where the game has it, the matches by code, link and ranking; the first is lit only while someone else is in the
## room, and both are off outside a room. The last row holds what is read or practised. Esc (or Quay lại) goes back. A
## view only: the game's wiring listens to its signals.

signal mode_chosen(mode: StringName)
signal back_requested
signal matches_requested
signal tutorial_chosen
## Thử 30 giây (basketball only, enable_quick).
signal quick_chosen
## The game's short practice (%Drill, only in badminton's and table tennis' menus).
signal drill_chosen

const SOON := "Sắp có"
const OFFLINE_LINE := "Vào phòng để chơi với người khác"
const ALONE_LINE := "Phòng chưa có ai khác · rủ bạn bằng mã, link"
const ALONE_HERE_LINE := "Phòng chưa có ai khác"
const PEOPLE_LINE := "%d người khác đang ở trong phòng"
const PLAY_FORMAT := "%s · %s"
const RIVAL_FORMAT := "%s (%s)"
const COMPUTER_FORMAT := "máy %s"
const LEVEL_FORMAT := "%s · %s"
## The button of each mode.
const BUTTONS := {&"npc_1v1": ^"%Npc1v1", &"friend_1v1": ^"%Friend1v1"}
const LEVEL_BUTTONS := {&"easy": ^"%Easy", &"normal": ^"%Normal", &"hard": ^"%Hard"}

## How the computer plays at Dễ, Vừa and Khó (an Array: the Web export drops PackedStringArray overrides).
@export var level_lines: Array[String] = []
## The AI parameters of a level (with %s), for the name of who the player meets there; empty: the computer has no name.
@export var ai_path: String = ""
@export var play_word: String = "Chơi ngay"
## False: this game is not played online yet.
@export var has_online: bool = true

var _section: String = ""
var _marks := {}


func _ready() -> void:
	for mode: StringName in BUTTONS:
		(get_node(BUTTONS[mode]) as Button).pressed.connect(mode_chosen.emit.bind(mode))
	(%Back as Button).pressed.connect(back_requested.emit)
	(%Tutorial as Button).pressed.connect(tutorial_chosen.emit)
	(%Quick as Button).pressed.connect(quick_chosen.emit)
	(%Matches as Button).pressed.connect(matches_requested.emit)
	if has_node(^"%Drill"):
		(%Drill as Button).pressed.connect(drill_chosen.emit)
	var group := ButtonGroup.new()
	for id: StringName in LEVEL_BUTTONS:
		var button := get_node(LEVEL_BUTTONS[id]) as Button
		button.button_group = group
		button.toggled.connect(func(on: bool) -> void:
			if on:
				_show_level())
	set_online_enabled(false)
	_show_level()


## Adapts Back button and >= 44 px action buttons on touch screens (Figma A32/A36).
func set_touch_enabled(on: bool) -> void:
	TouchUi.apply_back_panel(get_node_or_null("BackPanel") as Control, get_node_or_null("BackPanel/Row/EscKey") as Control,
			get_node_or_null("BackPanel/Row/BackLabel") as Label, on)
	($Cards as Control).theme_type_variation = &"UiVStackTight" if on else &"UiVStackLoose"
	for path: String in ["%Easy", "%Normal", "%Hard", "%Npc1v1", "%Friend1v1", "%Matches", "%Tutorial", "%Quick", "%Drill",
			"%FirstShot", "%Practice"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)


## The level played last on this device picked, and the stars held at each (MatchEntry, StarRules); above the levels what
## the picked one's three stars ask, ticked when held.
func show_levels(settings: LocalSettings, section: String, report: GameReport = null) -> void:
	_section = section
	for id: StringName in LEVEL_BUTTONS:
		_marks[id] = MatchEntry.marks(settings, section, id, report)
		var level_name: String = MatchEntry.LEVEL_NAMES[id]
		(get_node(LEVEL_BUTTONS[id]) as Button).text = level_name if _marks[id] == 0 \
				else LEVEL_FORMAT % [level_name, StarRules.COUNT_FORMAT % StarRules.count(_marks[id])]
	(get_node(LEVEL_BUTTONS[MatchEntry.last_level(settings, section)]) as Button).button_pressed = true
	_show_level()


## Speaks of the game's short practice on the last card, for a player who has not been through it (MatchEntry).
func suggest_drill(line: String) -> void:
	(get_node("Cards/TutorialCard/Row/Line1") as Label).text = line


## The level picked now: &"easy", &"normal" or &"hard".
func level() -> StringName:
	for id: StringName in LEVEL_BUTTONS:
		if (get_node(LEVEL_BUTTONS[id]) as Button).button_pressed:
			return id
	return &"easy"


func _show_level() -> void:
	var at := MatchEntry.LEVELS.find(level())
	(%Npc1v1 as Button).text = play_text(level())
	if at < level_lines.size():
		(get_node("Cards/Npc1v1Card/Rows/Line1") as Label).text = level_lines[at]
	(%Stars as Control).visible = StarRules.GAMES.has(_section)
	if (%Stars as Control).visible:
		for i in 3:
			(get_node("%%Star%d" % (i + 1)) as UiCheckMark).checked = bool(int(_marks.get(level(), 0)) & (1 << i))
			var ask: String = StarRules.GAMES[_section].asks[i]
			(get_node("%%Ask%d" % (i + 1)) as Label).text = ask[0].to_upper() + ask.substr(1)


## "Chơi ngay · Minh (Dễ)".
func play_text(at_level: StringName) -> String:
	var level_name: String = MatchEntry.LEVEL_NAMES[at_level]
	var rival := str(load(ai_path % at_level).get("rival_name")) if not ai_path.is_empty() else ""
	return PLAY_FORMAT % [play_word, COMPUTER_FORMAT % level_name if rival.is_empty() else RIVAL_FORMAT % [rival, level_name]]


## Shows Thử 30 giây in the last row.
func enable_quick() -> void:
	(%Quick as Control).show()


## Keyboard focus on Chơi ngay (the wiring calls it when the menu opens in the game).
func focus_default() -> void:
	(%Npc1v1 as Button).grab_focus()


## Chơi với người: `on` in a room, with `others` more people in it; `matches` shows the button for matches by code, link
## and ranking.
func set_online_enabled(on: bool, others: int = 0, matches: bool = false) -> void:
	var here := %Friend1v1 as Button
	var by_code := %Matches as Button
	here.disabled = not (on and has_online)
	here.tooltip_text = "" if has_online else SOON
	here.theme_type_variation = &"OnlinePrimary" if not here.disabled and others > 0 else &"OnlineButton"
	by_code.visible = matches and has_online
	by_code.disabled = not on
	if has_online:
		(%Line1 as Label).text = OFFLINE_LINE if not on else PEOPLE_LINE % others if others > 0 \
				else ALONE_LINE if matches else ALONE_HERE_LINE


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
