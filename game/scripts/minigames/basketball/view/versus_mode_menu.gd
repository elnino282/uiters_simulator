class_name VersusModeMenu
extends Control
## 12 · Chọn kiểu đấu (G8, Figma 61:150, half scale): the two kinds of a Đối kháng match since the side view (G8R,
## PD-059 dropped 2v2). Đấu NPC 1v1 is played offline; Bạn bè 1v1 is shown but locked ("Sắp có") until the player is
## online. Esc (or Quay lại) goes back to the court menu. A view only: VersusWiring listens to its signals.
## G8T-5 (PD-065): the Học chơi card under them opens the lessons; the first time Đối kháng opens, a card asks "Lần đầu
## chơi Đối kháng?" with Học chơi and Để sau (Esc), shown once (VersusWiring remembers it on this device).

signal mode_chosen(mode: StringName)
signal back_requested
signal tutorial_chosen

const SOON := "Sắp có"
## The "Chọn" button of each mode.
const BUTTONS := {&"npc_1v1": ^"%Npc1v1", &"friend_1v1": ^"%Friend1v1"}
const ONLINE_MODES: Array[StringName] = [&"friend_1v1"]


func _ready() -> void:
	for mode: StringName in BUTTONS:
		(get_node(BUTTONS[mode]) as Button).pressed.connect(mode_chosen.emit.bind(mode))
	(%Back as Button).pressed.connect(back_requested.emit)
	(%Tutorial as Button).pressed.connect(tutorial_chosen.emit)
	(%OfferYes as Button).pressed.connect(tutorial_chosen.emit)
	(%OfferNo as Button).pressed.connect(close_offer)
	set_online_enabled(false)


## The first-time card: Học chơi or Để sau.
func show_offer() -> void:
	(%Offer as Control).show()
	(%OfferYes as Button).grab_focus()


func close_offer() -> void:
	(%Offer as Control).hide()
	focus_default()


func offer_shown() -> bool:
	return (%Offer as Control).visible


## Keyboard focus on Đấu NPC 1v1 (the wiring calls it when the menu opens in the game).
func focus_default() -> void:
	(%Npc1v1 as Button).grab_focus()


## Unlocks Bạn bè 1v1; locked, its button is disabled and a "Sắp có" chip sits by the name.
func set_online_enabled(on: bool) -> void:
	for mode in ONLINE_MODES:
		var button := get_node(BUTTONS[mode]) as Button
		button.disabled = not on
		button.tooltip_text = "" if on else SOON
	(%Friend1v1Soon as Control).visible = not on


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if offer_shown():
			close_offer()
		else:
			back_requested.emit()
