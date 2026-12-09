class_name PoolModeMenu
extends VersusModeMenu
## Kiểu đấu of the pool table (PD-102): the shared menu's two cards (Đấu máy 1v1, Bạn bè 1v1), and under them
## Luyện tập (the player alone at the table, `mode_chosen(&"practice")`) beside Cách chơi.

const PRACTICE_MODE := &"practice"


func _ready() -> void:
	super()
	(%Practice as Button).pressed.connect(mode_chosen.emit.bind(PRACTICE_MODE))
	_bind_card_tap("PracticeCard", %Practice as Button)


## Enlarges the solo Practice button for touch while preserving card layout.
func set_touch_enabled(on: bool) -> void:
	super(on)
	TouchUi.apply_min_height(get_node_or_null("%Practice") as Control, on)
	var card := get_node_or_null("PracticeCard") as Control
	if card != null:
		card.reset_size()
