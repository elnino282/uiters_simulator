class_name InteractionHintSensor
extends Area2D
## Player component: tracks the Interactables within hint range (a larger circle than the reach of the
## InteractionDetector), so InteractHints can show what is interactable before the player is close enough to press E.

signal target_entered(target: Interactable)
signal target_exited(target: Interactable)

var _nearby: Array[Interactable] = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = Interactable.INTERACTION_LAYER
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)


func nearby() -> Array[Interactable]:
	var result: Array[Interactable] = []
	for target in _nearby:
		if is_instance_valid(target) and target.is_inside_tree():
			result.append(target)
	return result


func _on_area_entered(area: Area2D) -> void:
	if area is Interactable and not _nearby.has(area):
		_nearby.append(area as Interactable)
		target_entered.emit(area as Interactable)


func _on_area_exited(area: Area2D) -> void:
	if area is Interactable and _nearby.has(area):
		_nearby.erase(area as Interactable)
		target_exited.emit(area as Interactable)
