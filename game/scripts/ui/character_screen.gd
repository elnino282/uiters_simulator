class_name CharacterScreen
extends Control
## The character creator (G4, Figma 56:85): three wood panels. Xem trước shows the paperdoll at 4x with turn buttons
## (in the box's lower corners) and, under it, Đi học / Thể thao, which switches it to the side-view athlete at x1 as it
## plays the minigames (AthleteFigure, Đội Đỏ's jersey, character sync S1; no turning there), then Ngẫu nhiên; Tùy biến picks hair style and colour, skin, top and bottom (locked options such as the UIT polo
## are not offered) and lists the locked accessories; Thẻ sinh viên shows the card with an automatic portrait, the
## display name and the major. Only a view: Tiếp tục emits `profile_submitted`; GameShell sends it to the server.

signal profile_submitted(display_name: String, major: StringName, avatar_json: String)

const YEAR_TEXT := "Khóa 2026"
const WAITING := "Đang lưu…"
## ">" turns the figure to show its right side first.
const TURN_ORDER: Array[StringName] = [&"down", &"right", &"up", &"left"]
const PREVIEW_SCALE := 4
const PORTRAIT_SCALE := 3
## The locked accessories the creator lists (Figma 56:85); the G12 hats live in the wardrobe only.
const CREATOR_ACCESSORIES: Array[StringName] = [&"headphones", &"headband", &"freshman_cap"]

@export var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
@export var majors: MajorList = preload("res://data/avatar/majors.tres")

var look := AvatarLook.new()
var major: StringName = &""
var _rng := RandomNumberGenerator.new()
var _turn: int = 0
## The preview shows the minigame athlete instead of the campus paperdoll.
var sport: bool = false
var _swatch_groups: Dictionary = {}
## kind -> the Label that titles its swatch row (its desktop text is kept in the meta "title").
var _swatch_titles: Dictionary = {}
var _touch_enabled: bool = false
var _compose_bar: TouchComposeBar

@onready var _preview: Paperdoll = %Preview
@onready var _portrait: Paperdoll = %Portrait
@onready var _name: LineEdit = %NameInput
@onready var _status: Label = %Status
@onready var _continue: Button = %Continue
@onready var _values: Dictionary = {
	&"hair_style": %HairStyleValue, &"top": %TopValue, &"bottom": %BottomValue,
}


func _ready() -> void:
	hide()
	_rng.randomize()
	_name.max_length = RoomRules.NAME_MAX
	_name.text_changed.connect(func(_text: String) -> void: _refresh_card())
	(%RotateLeft as Button).pressed.connect(_rotate.bind(-1))
	(%RotateRight as Button).pressed.connect(_rotate.bind(1))
	(%Random as Button).pressed.connect(randomize_look)
	var modes := ButtonGroup.new()
	for pair: Array in [[%SchoolMode, false], [%SportMode, true]]:
		var mode_button := pair[0] as Button
		mode_button.button_group = modes
		mode_button.toggled.connect(func(on: bool) -> void:
			if on:
				set_sport(pair[1]))
	for kind: StringName in [&"hair_style", &"top", &"bottom"]:
		(get_node("%" + _pascal(kind) + "Prev") as Button).pressed.connect(cycle.bind(kind, -1))
		(get_node("%" + _pascal(kind) + "Next") as Button).pressed.connect(cycle.bind(kind, 1))
	(%MajorPrev as Button).pressed.connect(cycle_major.bind(-1))
	(%MajorNext as Button).pressed.connect(cycle_major.bind(1))
	_continue.pressed.connect(_submit)
	_build_swatches(&"hair_colour", %HairColourSwatches)
	_build_swatches(&"skin", %SkinSwatches)
	_build_accessories()
	_portrait.set_process(false)
	(%PreviewStage as Control).resized.connect(_place_dolls)
	(%PortraitStage as Control).resized.connect(_place_dolls)
	_compose_bar = TouchUi.ensure_compose_bar(self)
	_compose_bar.bind_field(_name, {"action_text": "Xong", "bar_top": 8.0})
	_refresh()


## Adapts arrows (32x32), colour swatches (28x28), action buttons, and name input compose bar for touch (Figma A06).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if _compose_bar != null:
		_compose_bar.enabled = on
	var arrow_size := Vector2(32, 32) if on else Vector2(22, 22)
	var swatch_size := Vector2(28, 28) if on else Vector2(18, 18)
	var value_size := Vector2(88, 24) if on else Vector2(98, 22)
	# The turn buttons keep their size in the box's corners, clear of the character; a finger gets 44x44 around each.
	for btn: TouchHitButton in [%RotateLeft, %RotateRight]:
		btn.touch_hit_enabled = on
	for path: String in ["%HairStylePrev", "%HairStyleNext", "%TopPrev", "%TopNext", "%BottomPrev", "%BottomNext"]:
		var btn := get_node_or_null(path) as Button
		if btn != null:
			btn.custom_minimum_size = arrow_size
	for path: String in ["%HairStyleValue", "%TopValue", "%BottomValue"]:
		var lbl := get_node_or_null(path) as Label
		var slot := lbl.get_parent() as Control if lbl != null else null
		if slot != null:
			slot.custom_minimum_size = value_size
	for path: String in ["%MajorPrev", "%MajorNext"]:
		var btn := get_node_or_null(path) as Button
		if btn != null:
			btn.custom_minimum_size = Vector2(30, 32) if on else Vector2(22, 22)
	for row_path: String in ["%HairColourSwatches", "%SkinSwatches"]:
		var row := get_node_or_null(row_path) as HBoxContainer
		if row != null:
			row.add_theme_constant_override(&"separation", 2 if on else 4)
			for child in row.get_children():
				if child is Button:
					(child as Button).custom_minimum_size = swatch_size
	var preview_box := (%PreviewStage as Control).get_parent() as Control
	preview_box.custom_minimum_size.y = 136.0 if on else 160.0
	for target: Control in [%SchoolMode, %SportMode, %Random, _name, _continue]:
		TouchUi.apply_min_height(target, on)
	_refresh_swatch_titles()


## Shows the creator with the account's name and major and a starting look (lenient JSON; empty gives defaults).
func open(display_name: String, major_id: StringName = &"", avatar_json: String = "") -> void:
	_name.text = display_name
	major = major_id if majors.has_id(major_id) else majors.ids[0]
	look = AvatarLook.from_json(avatar_json, catalog)
	_turn = 0
	_set_status("")
	_continue.disabled = false
	_refresh()
	show()
	if _touch_enabled:
		if RoomRules.is_valid_name(display_name):
			_continue.grab_focus()
	else:
		(_continue if RoomRules.is_valid_name(display_name) else _name).grab_focus()


## Gives the keyboard back before hiding (an open text field keeps the OS input method on).
func close() -> void:
	if _compose_bar != null:
		_compose_bar.dismiss(false)
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	hide()


func show_refusal(text: String) -> void:
	_continue.disabled = false
	_set_status(text)


## The name as typed, cleaned (RoomRules.clean_name).
func typed_name() -> String:
	return RoomRules.clean_name(_name.text)


## Steps `kind` (hair_style, top, bottom) through the choosable options.
func cycle(kind: StringName, step: int) -> void:
	var options := catalog.choosable(kind)
	var index := options.map(func(o: AvatarOption) -> StringName: return o.id).find(look.get_id(kind))
	look.set_id(kind, options[posmod(index + step, options.size())].id)
	_refresh()


func cycle_major(step: int) -> void:
	major = majors.ids[posmod(majors.ids.find(major) + step, majors.ids.size())]
	_refresh_card()


func pick(kind: StringName, id: StringName) -> void:
	look.set_id(kind, id)
	_refresh()


func randomize_look() -> void:
	look = AvatarLook.random(catalog, _rng)
	_refresh()


## The direction the preview faces.
func facing() -> StringName:
	return TURN_ORDER[_turn]


## Xem trước as the campus paperdoll (false, with the turn buttons) or as the minigame athlete (true).
func set_sport(on: bool) -> void:
	sport = on
	(%SchoolMode as Button).set_pressed_no_signal(not on)
	(%SportMode as Button).set_pressed_no_signal(on)
	_preview.visible = not on
	(%Athlete as Control).visible = on
	(%RotateLeft as Control).visible = not on
	(%RotateRight as Control).visible = not on
	_refresh()


func _rotate(step: int) -> void:
	_turn = posmod(_turn + step, TURN_ORDER.size())
	_preview.set_facing(facing())


func _submit() -> void:
	var display_name := RoomRules.clean_name(_name.text)
	if not RoomRules.is_valid_name(display_name):
		_set_status(RoomRules.refusal_text(RoomRules.Refusal.BAD_NAME))
		return
	_continue.disabled = true
	_set_status(WAITING)
	profile_submitted.emit(display_name, major, look.to_json())


func _refresh() -> void:
	if not is_node_ready():
		return
	_preview.apply(look)
	_preview.set_facing(facing())
	if sport:
		(%Athlete as AthleteFigure).show_look(look, 0)
	_portrait.apply(look)
	for kind: StringName in _values:
		var option := catalog.find(kind, look.get_id(kind))
		(_values[kind] as Label).text = option.display_name if option != null else ""
	for kind: StringName in _swatch_groups:
		for button: Button in (_swatch_groups[kind] as ButtonGroup).get_buttons():
			button.set_pressed_no_signal(button.get_meta(&"option_id") == look.get_id(kind))
	_refresh_swatch_titles()
	_refresh_card()


## A swatch names its colour in a tooltip, which a phone never shows: on touch each colour row's title has the chosen
## colour's name on a second line.
func _refresh_swatch_titles() -> void:
	for kind: StringName in _swatch_titles:
		var label := _swatch_titles[kind] as Label
		var title := str(label.get_meta(&"title"))
		var option := catalog.find(kind, look.get_id(kind))
		label.text = "%s\n%s" % [title, option.display_name] if _touch_enabled and option != null else title


func _refresh_card() -> void:
	var display_name := RoomRules.clean_name(_name.text)
	(%CardName as Label).text = display_name
	(%CardMajor as Label).text = majors.name_of(major)
	(%CardYear as Label).text = YEAR_TEXT
	(%MajorValue as Label).text = majors.short_name_of(major)


func _build_swatches(kind: StringName, row: HBoxContainer) -> void:
	var group := ButtonGroup.new()
	_swatch_groups[kind] = group
	var title := row.get_parent().get_node("Label") as Label
	title.set_meta(&"title", title.text)
	title.add_theme_constant_override(&"line_spacing", 0)
	_swatch_titles[kind] = title
	for option in catalog.choosable(kind):
		var button := Button.new()
		button.name = "Swatch_" + String(option.id)
		button.custom_minimum_size = Vector2(18, 18)
		button.toggle_mode = true
		button.button_group = group
		button.theme_type_variation = &"AvatarSwatch"
		button.tooltip_text = option.display_name
		button.set_meta(&"option_id", option.id)
		var fill := ColorRect.new()
		fill.color = option.swatch()
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.set_anchors_preset(Control.PRESET_FULL_RECT)
		fill.offset_left = 2
		fill.offset_top = 2
		fill.offset_right = -2
		fill.offset_bottom = -2
		button.add_child(fill)
		button.pressed.connect(pick.bind(kind, option.id))
		row.add_child(button)


func _build_accessories() -> void:
	var list := %Accessories as VBoxContainer
	for option in catalog.accessories:
		if not CREATOR_ACCESSORIES.has(option.id):
			continue
		var slot := PanelContainer.new()
		slot.theme_type_variation = &"AvatarSlot"
		var row := HBoxContainer.new()
		var title := Label.new()
		title.text = option.display_name
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hint := Label.new()
		hint.text = option.unlock_hint
		hint.theme_type_variation = &"OnlineMeta"
		row.add_child(title)
		row.add_child(hint)
		slot.add_child(row)
		list.add_child(slot)


## Puts the preview's feet near the bottom of its box and frames the portrait like the student card's photo.
func _place_dolls() -> void:
	var stage := %PreviewStage as Control
	_preview.scale = Vector2.ONE * PREVIEW_SCALE
	_preview.position = Vector2(roundf(stage.size.x / 2.0), stage.size.y - 8.0 * PREVIEW_SCALE - 4.0)
	var portrait_stage := %PortraitStage as Control
	_portrait.scale = Vector2.ONE * PORTRAIT_SCALE
	StudentCard.place_portrait(_portrait, portrait_stage.size, PORTRAIT_SCALE)


func _set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


static func _pascal(kind: StringName) -> String:
	return String(kind).to_pascal_case()
