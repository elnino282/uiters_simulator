extends Camera2D
## Follow after the body's physics step, on the same whole-pixel grid as the art.
## Configure native Zoom and Limit properties in player.tscn / world instances.

@onready var target: Node2D = get_parent() as Node2D


func _ready() -> void:
    # Detach the camera transform so fractional body movement cannot leak into it.
    top_level = true
    _follow_target()


func _physics_process(_delta: float) -> void:
    _follow_target()


func _follow_target() -> void:
    global_position = target.global_position.round()
    force_update_scroll()
