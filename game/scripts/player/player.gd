class_name Player
extends CharacterBody2D
## Owns input and collision. Presentation receives intent and actual movement.

signal motion_updated(direction: Vector2, actual_velocity: Vector2)

@export_range(0.0, 600.0, 1.0) var move_speed: float = 120.0
## Direction the player faces on start. Zero keeps the animation's default.
@export var start_facing: Vector2 = Vector2.ZERO
## False while dialogue or menus own the input; the body then stands still.
var controls_enabled: bool = true


func _ready() -> void:
    if not start_facing.is_zero_approx():
        motion_updated.emit(start_facing, Vector2.ZERO)


func set_controls_enabled(enabled: bool) -> void:
    controls_enabled = enabled


## The layered character drawing (G4): apply_look() changes what the player looks like.
func paperdoll() -> Paperdoll:
    return $Paperdoll as Paperdoll


func apply_look(look: AvatarLook) -> void:
    paperdoll().apply(look)


## Sits on a seat (the classroom, PD-067): the body moves to `at`, faces up and leaves the walls' collision (it
## overlaps the desk in front) until stand_up(). The drawing is raised by `raise` pixels above the body.
func sit_at(at: Vector2, raise: float = 0.0) -> void:
    ($CollisionShape2D as CollisionShape2D).set_deferred(&"disabled", true)
    global_position = at
    paperdoll().position.y = -raise
    paperdoll().sitting = true
    paperdoll().set_facing(&"up")


## Gets up from a seat to `at`, a free spot on the floor.
func stand_up(at: Vector2) -> void:
    global_position = at
    paperdoll().position.y = 0.0
    paperdoll().sitting = false
    ($CollisionShape2D as CollisionShape2D).set_deferred(&"disabled", false)


func is_sitting() -> bool:
    return paperdoll().sitting


## The name tag and chat bubble above the head (G2c); the shell shows "Bạn" while the player is in a room.
func overhead() -> OverheadLabels:
    return $OverheadLabels as OverheadLabels


func _physics_process(_delta: float) -> void:
    var direction: Vector2 = Vector2.ZERO
    if controls_enabled:
        direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
    velocity = direction * move_speed
    move_and_slide()
    motion_updated.emit(direction, get_real_velocity())
