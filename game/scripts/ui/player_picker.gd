class_name PlayerPicker
extends Node
## Finds another player under the pointer (G12c): hovering with a mouse, or tapping on a touch screen, over a room
## member's 16x32 sprite picks it; moving off it (mouse) or tapping elsewhere lets go. In touch mode a tap picks the
## nearest member within TOUCH_RADIUS of its box centre (a finger is wider than the sprite); the mouse stays exact. No physics bodies: the shell
## gives the candidates (each member's peer ID and feet position in the world) and the picker tests their boxes in
## world coordinates. Only a view helper: it emits `picked` / `released`.

signal picked(peer_id: int, screen_position: Vector2)
signal released

## A sprite's box around its feet point.
const BOX := Rect2(-8, -26, 16, 34)
## Touch: how far from a box centre a tap still picks it, in screen pixels (half a 44 px finger target).
const TOUCH_RADIUS := 22.0

## () → Array of [peer_id: int, world position: Vector2]; empty when picking makes no sense (offline, a menu open).
var candidates: Callable
var current: int = 0
var _from_hover := false
var _touch_enabled := false
## The world point of the last tap that got here in touch mode (INF before one).
var _last_tap := Vector2.INF


## The member whose box holds world point `at` (0 for none); the one in front (lowest on screen) wins.
func peer_at(at: Vector2) -> int:
	var best := 0
	var best_y := -INF
	for entry: Array in (candidates.call() if candidates.is_valid() else []):
		var where: Vector2 = entry[1]
		if Rect2(where + BOX.position, BOX.size).has_point(at) and where.y > best_y:
			best = int(entry[0])
			best_y = where.y
	return best


## The member whose box centre is nearest to world point `at`, within `radius` (0 for none).
func nearest_peer(at: Vector2, radius: float) -> int:
	var best := 0
	var best_distance := radius
	for entry: Array in (candidates.call() if candidates.is_valid() else []):
		var distance := ((entry[1] as Vector2) + BOX.get_center()).distance_to(at)
		if distance <= best_distance:
			best = int(entry[0])
			best_distance = distance
	return best


func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	_last_tap = Vector2.INF


## Where the pointer is in the world: the mouse, or in touch mode the last tap that got here (INF before one). On a
## phone the mouse is wherever the last touch landed, often the stick.
func pointer_world() -> Vector2:
	return _last_tap if _touch_enabled else _world(get_viewport().get_mouse_position())


## Where `peer_id` stands on the screen (its head), for placing the card.
func screen_position_of(peer_id: int) -> Vector2:
	for entry: Array in (candidates.call() if candidates.is_valid() else []):
		if int(entry[0]) == peer_id:
			return get_viewport().get_canvas_transform() * (entry[1] as Vector2)
	return Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if _touch_enabled:
		# A tap arrives as a touch and again as an emulated mouse click: in touch mode only the touch counts.
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventScreenTouch and event.pressed:
			_last_tap = _world(event.position)
			var tapped := nearest_peer(_last_tap, TOUCH_RADIUS / get_viewport().get_canvas_transform().get_scale().x)
			if tapped != 0:
				_pick(tapped, false)
			elif current != 0:
				_release()
			return
	if event is InputEventMouseMotion:
		var under := peer_at(_world(event.position))
		if under != 0 and under != current:
			_pick(under, true)
		elif under == 0 and current != 0 and _from_hover:
			_release()
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		var under := peer_at(_world(event.position))
		if under != 0:
			_pick(under, false)
		elif current != 0:
			_release()


## Lets go of the picked member (the card closes).
func clear() -> void:
	if current != 0:
		_release()


## The card was closed with Esc: the member stays picked until the mouse leaves it, so the card does not come straight back
## under a mouse that still rests there.
func hold() -> void:
	_from_hover = true


## Picks a member chosen elsewhere (its name in the chat), as a click on it does.
func pick(peer_id: int, near: Vector2) -> void:
	current = peer_id
	_from_hover = false
	picked.emit(peer_id, near)


func _pick(peer_id: int, hover: bool) -> void:
	current = peer_id
	_from_hover = hover
	picked.emit(peer_id, screen_position_of(peer_id))


func _release() -> void:
	current = 0
	_from_hover = false
	released.emit()


## Input positions and the HUD share the base 640x360 space; the world's camera is the canvas transform.
func _world(screen_position: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_position
