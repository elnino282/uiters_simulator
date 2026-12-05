class_name InteractionDetector
extends Area2D
## Player component: tracks overlapping Interactables, focuses the nearest one and requests an
## interaction when the `interact` action is pressed. It decides nothing about what happens next.

signal focus_changed(target: Interactable)
signal interaction_requested(target: Interactable)

## False while the player is busy (dialogue, menus): no focus, no requests.
var enabled: bool = true:
	set(value):
		enabled = value
		_refresh_focus()
var focus: Interactable = null
var _nearby: Array[Interactable] = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = Interactable.INTERACTION_LAYER
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)


func _physics_process(_delta: float) -> void:
	_refresh_focus()


func _unhandled_input(event: InputEvent) -> void:
	if focus == null or not enabled:
		return
	var action := focus.interact_action if not focus.interact_action.is_empty() else &"interact"
	if event.is_action_pressed(action) and request_interaction():
		get_viewport().set_input_as_handled()


## Emits interaction_requested for the focused target. Returns true when a request was made.
func request_interaction() -> bool:
	_refresh_focus()
	if not enabled or focus == null:
		return false
	interaction_requested.emit(focus)
	return true


func _on_area_entered(area: Area2D) -> void:
	if area is Interactable and not _nearby.has(area):
		_nearby.append(area as Interactable)


func _on_area_exited(area: Area2D) -> void:
	if area is Interactable:
		_nearby.erase(area as Interactable)


func _refresh_focus() -> void:
	var best: Interactable = null
	if enabled:
		var best_distance := INF
		for candidate in _nearby:
			if not is_instance_valid(candidate) or not candidate.is_inside_tree():
				continue
			var distance := global_position.distance_squared_to(candidate.global_position)
			if distance < best_distance:
				best_distance = distance
				best = candidate
	if best != focus:
		focus = best
		focus_changed.emit(focus)
