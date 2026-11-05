class_name PlayerAnimation
extends AnimatedSprite2D
## Four visual directions over eight-direction movement; no input or physics here.

var facing: StringName = &"down"


func _ready() -> void:
    play(&"idle_down")


func update_motion(direction: Vector2, actual_velocity: Vector2) -> void:
    if not direction.is_zero_approx():
        # Horizontal wins diagonal ties, so held diagonals never flicker.
        if absf(direction.x) >= absf(direction.y):
            facing = &"left" if direction.x < 0.0 else &"right"
        else:
            facing = &"up" if direction.y < 0.0 else &"down"

    # Face input even when blocked, but only walk when the body actually moves.
    var is_walking: bool = not direction.is_zero_approx() and actual_velocity.length_squared() > 0.01
    var prefix: String = "walk_" if is_walking else "idle_"
    var next_animation := StringName(prefix + String(facing))
    if animation != next_animation:
        play(next_animation)
