class_name Player
extends CharacterBody2D
## Owns input and collision. Presentation receives intent and actual movement.

signal motion_updated(direction: Vector2, actual_velocity: Vector2)

const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
const JUMP_SECONDS := 0.4
const JUMP_HEIGHT := 14.0
const SPRINT_FACTOR := 1.4

## Shared by the shell's successive level players. After exhaustion recover fully before sprinting again.
class Stamina:
    const RUN_SECONDS := 4.0
    const RECOVERY_SECONDS := 4.0
    var fraction := 1.0
    var exhausted := false

    func step(delta: float, running: bool) -> void:
        if running:
            fraction = move_toward(fraction, 0.0, delta / RUN_SECONDS)
            exhausted = is_zero_approx(fraction)
        else:
            fraction = move_toward(fraction, 1.0, delta / RECOVERY_SECONDS)
            if is_equal_approx(fraction, 1.0):
                fraction = 1.0
                exhausted = false

@export_range(0.0, 600.0, 1.0) var move_speed: float = 120.0
## Direction the player faces on start. Zero keeps the animation's default.
@export var start_facing: Vector2 = Vector2.ZERO
## False while dialogue or menus own the input; the body then stands still.
var controls_enabled: bool = true
var stamina := Stamina.new()
var _jump_time := 0.0


func _ready() -> void:
    if not start_facing.is_zero_approx():
        motion_updated.emit(start_facing, Vector2.ZERO)


## `keep_held_keys` lets a key that is still down walk the player on at once (after a door).
func set_controls_enabled(enabled: bool, keep_held_keys: bool = false) -> void:
    if enabled and not controls_enabled and not keep_held_keys:
        release_move_keys()
    controls_enabled = enabled
    if not enabled and _jump_time > 0.0:
        _land()


## Forgets the held move keys. A key's release can get lost while something else has the keyboard: a Vietnamese IME
## composing in the chat field (Telex uses W, A, S, D) or the window losing focus. The key would stay "pressed" and
## walk the player on its own, so the keys are let go whenever the controls come back or the window loses focus.
## Nothing takes the keyboard during a level transition, so the keys held through a door stay held.
func release_move_keys() -> void:
    for action: StringName in MOVE_ACTIONS:
        Input.action_release(action)
    Input.action_release(&"campus_jump")
    Input.action_release(&"campus_sprint")


## The Web build reports a lost focus as WM_WINDOW_FOCUS_OUT only.
func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
        release_move_keys()


## Turns to look at `at` without moving (the player faces whom they talk to, GF-06).
func face_toward(at: Vector2) -> void:
    var direction := at - global_position
    if not direction.is_zero_approx():
        motion_updated.emit(direction, Vector2.ZERO)


## The layered character drawing (G4): apply_look() changes what the player looks like.
func paperdoll() -> Paperdoll:
    return $Paperdoll as Paperdoll


func apply_look(look: AvatarLook) -> void:
    paperdoll().apply(look)


## Sits on a seat (the classroom, PD-067): the body moves to `at`, faces up and leaves the walls' collision (it
## overlaps the desk in front) until stand_up(). The drawing is raised by `raise` pixels above the body.
func sit_at(at: Vector2, raise: float = 0.0) -> void:
    _land()
    ($CollisionShape2D as CollisionShape2D).set_deferred(&"disabled", true)
    global_position = at
    paperdoll().position.y = -raise
    reset_physics_interpolation()
    paperdoll().sitting = true
    paperdoll().set_facing(&"up")


## Gets up from a seat to `at`, a free spot on the floor.
func stand_up(at: Vector2) -> void:
    global_position = at
    paperdoll().position.y = 0.0
    reset_physics_interpolation()
    paperdoll().sitting = false
    ($CollisionShape2D as CollisionShape2D).set_deferred(&"disabled", false)


func is_sitting() -> bool:
    return paperdoll().sitting


## The name tag and chat bubble above the head (G2c); the shell shows "Bạn" while the player is in a room.
func overhead() -> OverheadLabels:
    return $OverheadLabels as OverheadLabels


func _physics_process(delta: float) -> void:
    # Collision recovery can push a seated body before the deferred shape change is applied.
    if is_sitting():
        velocity = Vector2.ZERO
        _update_stamina(delta, false)
        motion_updated.emit(Vector2.ZERO, Vector2.ZERO)
        return
    var direction: Vector2 = Vector2.ZERO
    if controls_enabled:
        direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
        _update_jump(delta)
    var sprint := not direction.is_zero_approx() and not stamina.exhausted and Input.is_action_pressed(&"campus_sprint")
    velocity = direction * move_speed * (SPRINT_FACTOR if sprint else 1.0)
    move_and_slide()
    _update_stamina(delta, sprint and get_real_velocity().length_squared() > 0.01)
    motion_updated.emit(direction, get_real_velocity())


func _update_stamina(delta: float, running: bool) -> void:
    stamina.step(delta, running)
    var meter := $Stamina as ColorRect
    meter.visible = controls_enabled and not is_sitting() and stamina.fraction < 1.0
    if meter.visible:
        var fill := $Stamina/Fill as ColorRect
        fill.size.x = roundf((meter.size.x - 2.0) * stamina.fraction)
        fill.color = Color("c46c56") if stamina.exhausted else Color("a4bb72")


## Only the drawing rises. The shadow, camera, interaction areas and collision stay on the ground.
func _update_jump(delta: float) -> void:
    if _jump_time == 0.0 and not (Input.is_action_pressed(&"campus_jump") or Input.is_action_just_pressed(&"campus_jump")):
        return
    _jump_time += delta
    if _jump_time >= JUMP_SECONDS or is_equal_approx(_jump_time, JUMP_SECONDS):
        _land()
        return
    var phase := _jump_time / JUMP_SECONDS
    _set_lift(roundf(4.0 * JUMP_HEIGHT * phase * (1.0 - phase)))


func _land() -> void:
    _jump_time = 0.0
    _set_lift(0.0)


func _set_lift(height: float) -> void:
    paperdoll().position.y = -height
    ($PlayerSilhouette as Node2D).position.y = -height
    overhead().position.y = -Paperdoll.HEAD_TOP - height
    ($JumpShadow as Sprite2D).visible = height > 0.0
