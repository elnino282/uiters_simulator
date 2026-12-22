class_name PoolModeMenu
extends VersusModeMenu
## Vào trận at the pool table (PD-102): the shared menu with Luyện tập (the player alone at the table,
## `mode_chosen(&"practice")`) in its last row.

const PRACTICE_MODE := &"practice"


func _ready() -> void:
	super()
	(%Practice as Button).pressed.connect(mode_chosen.emit.bind(PRACTICE_MODE))
