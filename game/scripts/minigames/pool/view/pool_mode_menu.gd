class_name PoolModeMenu
extends VersusModeMenu
## Kiểu đấu of the pool table (PD-102): the shared menu's two cards (Đấu máy 1v1, Bạn bè 1v1), and under them
## Luyện tập (the player alone at the table, `mode_chosen(&"practice")`) beside Cách chơi.

const PRACTICE_MODE := &"practice"


func _ready() -> void:
	super()
	(%Practice as Button).pressed.connect(mode_chosen.emit.bind(PRACTICE_MODE))
	_bind_card_tap("PracticeCard", %Practice as Button)
