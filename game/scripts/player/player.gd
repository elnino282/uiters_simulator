extends CharacterBody2D
## Owns input and collision. Presentation receives intent and actual movement.

signal motion_updated(direction: Vector2, actual_velocity: Vector2)

@export_range(0.0, 600.0, 1.0) var move_speed: float = 120.0

func _physics_process(_delta: float) -> void:
    var direction: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
    velocity = direction * move_speed
    move_and_slide()
    motion_updated.emit(direction, get_real_velocity())
