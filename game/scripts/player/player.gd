extends CharacterBody2D
## Minimal Day 1 player: 8-direction movement with normalized diagonal speed.

@export var move_speed: float = 120.0

func _physics_process(_delta: float) -> void:
    var direction: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
    velocity = direction * move_speed
    move_and_slide()
