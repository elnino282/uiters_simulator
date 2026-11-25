class_name CanopyFade
extends Area2D
## Fades a roof layer while the player stands under it (PD-027): the roof is drawn above the player (z_index 1), so it
## would hide them; when a body on the player layer enters this area the roof's alpha tweens to `faded_alpha`, and it
## tweens back to 1 when the last one leaves. The area's shape is the roof's footprint on the ground.

signal faded_changed(faded: bool)

const PLAYER_LAYER: int = 1

@export var roof: CanvasItem
@export_range(0.0, 1.0) var faded_alpha: float = 0.35
@export var duration: float = 0.2

var _inside: int = 0
var _tween: Tween


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_LAYER
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func is_faded() -> bool:
	return _inside > 0


func _on_body_entered(_body: Node2D) -> void:
	# Only the player occupies physics layer 1.
	_inside += 1
	if _inside == 1:
		_fade_to(faded_alpha)
		faded_changed.emit(true)


func _on_body_exited(_body: Node2D) -> void:
	_inside = maxi(_inside - 1, 0)
	if _inside == 0:
		_fade_to(1.0)
		faded_changed.emit(false)


func _fade_to(alpha: float) -> void:
	if roof == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(roof, "modulate:a", alpha, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
