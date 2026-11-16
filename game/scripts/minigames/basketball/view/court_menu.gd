class_name CourtMenu
extends Control
## 11 · Chọn trò ở sân (G6, Figma 61:49, half scale): the two basketball games of a court. Ném bóng plays an Arcade
## round of 60 seconds or a free Luyện tập session; Đối kháng is shown but locked ("Sắp có") until G8. Esc (or Quay lại) goes back to the campus. A view only:
## BasketballWiring listens to its signals.

## Ném bóng was chosen: Arcade, or Luyện tập when `practice`.
signal shootout_chosen(practice: bool)
signal back_requested

const SOON := "Sắp có"
const RECORD_FORMAT := "Kỷ lục: %d quả"
const NO_RECORD := "Kỷ lục: —"


func _ready() -> void:
	(%PlayShootout as Button).pressed.connect(shootout_chosen.emit.bind(false))
	(%PlayPractice as Button).pressed.connect(shootout_chosen.emit.bind(true))
	(%Back as Button).pressed.connect(back_requested.emit)
	var versus := %PlayVersus as Button
	versus.disabled = true
	versus.tooltip_text = SOON
	(%VersusChip as Label).text = SOON


## Keyboard focus on Arcade (the wiring calls it when the menu opens in the game).
func focus_default() -> void:
	(%PlayShootout as Button).grab_focus()


## The player's best Ném bóng round (fewer than 0: none yet).
func show_record(best_makes: int) -> void:
	(%RecordChip as Label).text = RECORD_FORMAT % best_makes if best_makes >= 0 else NO_RECORD


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
