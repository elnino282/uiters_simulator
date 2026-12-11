extends Camera2D
## Follow after the body's physics step, on the same whole-pixel grid as the art. Physics interpolation (GF-02) draws
## the camera between its last two ticks, as it draws the body, so the view scrolls smoothly above 60 Hz.
## Configure native Zoom and Limit properties in player.tscn / world instances.

@onready var target: Node2D = get_parent() as Node2D


func _ready() -> void:
    # Detach the camera transform so fractional body movement cannot leak into it.
    top_level = true
    _follow_target()


func _physics_process(_delta: float) -> void:
    _follow_target()


## Jumps onto the target now, without the interpolation from where the camera was (GF-04): LevelHost calls it when the
## player arrives through a door, so no frame shows the old place.
func snap_to_target() -> void:
    global_position = target.global_position.round()
    reset_physics_interpolation()
    reset_smoothing()
    force_update_scroll()


func _follow_target() -> void:
    global_position = target.global_position.round()
    force_update_scroll()
