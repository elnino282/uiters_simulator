class_name VersusModeMenu
extends Control
## 12 · Chọn kiểu đấu (G8, Figma 61:150, half scale): the two kinds of a Đối kháng match since the side view (G8R,
## PD-059 dropped 2v2). Đấu NPC 1v1 is played offline; Bạn bè 1v1 is shown but locked ("Sắp có") until the player is
## online. Esc (or Quay lại) goes back to the court menu. A view only: VersusWiring listens to its signals.
## G8T-5 (PD-065): the Học chơi card under them opens the lessons; the first time Đối kháng opens, a card asks "Lần đầu
## chơi Đối kháng?" with Học chơi and Để sau (Esc), shown once (VersusWiring remembers it on this device).

signal mode_chosen(mode: StringName)
signal back_requested
signal matches_requested
signal tutorial_chosen
## Thử 30 giây (basketball only, enable_quick).
signal quick_chosen

const SOON := "Sắp có"
const QUICK_OFFER := "Thử nhanh: ném một cú, chặn một cú rồi vào trận. Học chơi đủ 12 bài mất khoảng 5 phút."
## The "Chọn" button of each mode.
const BUTTONS := {&"npc_1v1": ^"%Npc1v1", &"friend_1v1": ^"%Friend1v1"}
const ONLINE_MODES: Array[StringName] = [&"friend_1v1"]


func _ready() -> void:
	for mode: StringName in BUTTONS:
		(get_node(BUTTONS[mode]) as Button).pressed.connect(mode_chosen.emit.bind(mode))
	(%Back as Button).pressed.connect(back_requested.emit)
	(%Tutorial as Button).pressed.connect(tutorial_chosen.emit)
	(%OfferYes as Button).pressed.connect(_accept_offer)
	(%Quick as Button).pressed.connect(quick_chosen.emit)
	(%OfferQuick as Button).pressed.connect(quick_chosen.emit)
	(%OfferNo as Button).pressed.connect(close_offer)
	_bind_card_tap("Npc1v1Card", default_button())
	_bind_card_tap("Friend1v1Card", %Friend1v1 as Button)
	_bind_card_tap("TutorialCard", %Tutorial as Button)
	set_online_enabled(false)


## Adapts Back button, >= 44 px action buttons, and touch-wording copy ("Phím bấm" -> "Nút bấm") on touch screens (Figma A32/A36).
func set_touch_enabled(on: bool) -> void:
	TouchUi.apply_back_panel(get_node_or_null("BackPanel") as Control, get_node_or_null("BackPanel/Row/EscKey") as Control,
			get_node_or_null("BackPanel/Row/BackLabel") as Label, on)
	for path: String in ["%Npc1v1", "%Friend1v1", "%Tutorial", "%Quick", "%OfferNo", "%OfferYes", "%OfferQuick",
			"%Drill", "%PlayNow", "%FirstShot"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)
	for path: String in ["TutorialCard/Row/Text/Line1", "Offer/Center/Card/Rows/Line"]:
		var label := get_node_or_null(path) as Label
		if label == null:
			continue
		if not label.has_meta(&"_desktop_text"):
			label.set_meta(&"_desktop_text", label.text)
		var base := str(label.get_meta(&"_desktop_text", label.text))
		label.text = base.replace("Phím bấm", "Nút bấm").replace("các phím", "các nút") if on else base


func _bind_card_tap(card_name: String, button: Button) -> void:
	var card := get_node_or_null(card_name) as Control
	if card == null or button == null:
		return
	var on_gui := func(event: InputEvent, source: Control) -> void:
		if button.disabled or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var tapped := event is InputEventScreenTouch and event.is_pressed()
		var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
		if tapped or clicked:
			source.accept_event()
			button.pressed.emit()
	card.gui_input.connect(on_gui.bind(card))
	for child in card.find_children("*", "PanelContainer", true, false):
		if child is Control and child != card:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows Thử 30 giây on the Học chơi card and, as its lit button, on the first-time card.
func enable_quick() -> void:
	(%Quick as Control).show()
	(%OfferQuick as Control).show()
	(%OfferYes as Button).theme_type_variation = &"OnlineButton"
	(get_node("Offer/Center/Card/Rows/Line") as Label).text = QUICK_OFFER


## The first-time card: Học chơi or Để sau.
func show_offer() -> void:
	(%Offer as Control).show()
	var lit := %OfferQuick as Button if (%OfferQuick as Control).visible else %OfferYes as Button
	lit.grab_focus()


func close_offer() -> void:
	(%Offer as Control).hide()
	focus_default()


func offer_shown() -> bool:
	return (%Offer as Control).visible


## What the first-time card's lit button does (head football's card offers something else).
func _accept_offer() -> void:
	tutorial_chosen.emit()


## The button of the Đấu NPC 1v1 card: a tap on the card presses it and it has the focus first.
func default_button() -> Button:
	return %Npc1v1 as Button


## Keyboard focus on the Đấu NPC 1v1 card (the wiring calls it when the menu opens in the game).
func focus_default() -> void:
	default_button().grab_focus()


## Unlocks Bạn bè 1v1; locked, its button is disabled and a "Sắp có" chip sits by the name.
func set_online_enabled(on: bool) -> void:
	for mode in ONLINE_MODES:
		var button := get_node(BUTTONS[mode]) as Button
		button.disabled = not on
		button.tooltip_text = "" if on else SOON
	(%Friend1v1Soon as Control).visible = not on


## Keep the original court button. Private and ranked games use the shared lobby.
func enable_matches(basketball: bool) -> void:
	var button := Button.new()
	button.name = "Matches"
	button.text = "Chơi với bạn bè · Mã, link, BXH Elo" if basketball else "Chơi với bạn bè · Mã, link, xếp hạng"
	button.theme_type_variation = &"OnlinePrimary"
	button.position = Vector2(65, 258)
	button.custom_minimum_size = Vector2(510, 44)
	button.pressed.connect(matches_requested.emit)
	add_child(button)
	move_child(button, (%Offer as Control).get_index())
	(get_node("Friend1v1Card/Rows/Head/Title") as Label).text = "Đấu tại sân" if basketball else "Đấu tại chỗ"
	(get_node("Friend1v1Card/Rows/Line1") as Label).text = "Hai người thật · Xếp hạng Elo" if basketball else "Cùng phòng · Không tính Elo"


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if offer_shown():
			close_offer()
		else:
			back_requested.emit()
