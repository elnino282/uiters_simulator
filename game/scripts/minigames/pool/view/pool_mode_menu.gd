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


func set_online_enabled(on: bool) -> void:
	super(on)
	($Friend1v1Card/Rows/Head/Chip as Control).visible = on
	if not on:
		(%Friend1v1 as Button).tooltip_text = (%Friend1v1Soon/SoonLabel as Label).text


func enable_matches(basketball: bool) -> void:
	super(basketball)
	var matches := get_node("Matches") as Button
	var row := ($PracticeCard as Control).get_rect().merge(($TutorialCard as Control).get_rect())
	matches.custom_minimum_size.x = row.size.x
	matches.reset_size()
	var gap := row.position.y - ($Npc1v1Card as Control).get_rect().end.y
	matches.position = Vector2(row.position.x, row.end.y + gap)
