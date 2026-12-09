class_name PoolPointer
extends Control
## An area of the pool screen that one pointer holds at a time: a finger or the left mouse button (PD-102). The table
## (aiming, moving the cue ball), the power bar and the spin picker are each one. It follows that pointer from the
## press to the release, also outside the area, and tells a release from a pointer the system took away (a cancelled
## touch; on the Web the browser's touchcancel, which Godot reports as a plain release): that one ends the hold
## without acting, so a shot is never played by an incoming call or a gesture of the browser.

signal pointer_pressed(at: Vector2)
signal pointer_dragged(at: Vector2)
signal pointer_released(at: Vector2)
signal pointer_cancelled
## The mouse wheel turned over the area: `steps` notches, up positive.
signal wheel_turned(steps: float)

const NONE := -1
const MOUSE := -2

## The pointer that holds the area (a finger's index, MOUSE or NONE).
var holder: int = NONE
## Where the held pointer is, in the area's own units.
var held_at := Vector2.ZERO
var _web_cancel: JavaScriptObject


func _ready() -> void:
	if OS.has_feature("web"):
		_web_cancel = JavaScriptBridge.create_callback(_on_web_touch_cancel)
		JavaScriptBridge.get_interface("window").addEventListener("touchcancel", _web_cancel, true)


func _exit_tree() -> void:
	if _web_cancel != null:
		JavaScriptBridge.get_interface("window").removeEventListener("touchcancel", _web_cancel, true)
		_web_cancel = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		cancel()


func is_held() -> bool:
	return holder != NONE


## Lets the pointer go without acting.
func cancel() -> void:
	if holder == NONE:
		return
	holder = NONE
	_cancelled()
	pointer_cancelled.emit()


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.canceled:
			_cancel_pointer(touch.index)
		elif touch.pressed and holder == NONE:
			_take(touch.index, touch.position)
		elif not touch.pressed and touch.index == holder:
			_let_go(touch.position)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == holder:
			_move(drag.position)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if button.pressed:
				# A trackpad reports small shares of a notch; a wheel never counts for more than one.
				var notches := clampf(button.factor, 0.0, 1.0) if button.factor > 0.0 else 1.0
				accept_event()
				wheel_turned.emit(notches if button.button_index == MOUSE_BUTTON_WHEEL_UP else -notches)
			return
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.canceled:
			_cancel_pointer(MOUSE)
		elif button.pressed and holder == NONE:
			_take(MOUSE, button.position)
		elif not button.pressed and holder == MOUSE:
			_let_go(button.position)
	elif event is InputEventMouseMotion and holder == MOUSE:
		_move((event as InputEventMouseMotion).position)


func _take(pointer: int, at: Vector2) -> void:
	if not _accepts(at):
		return
	holder = pointer
	held_at = at
	accept_event()
	_pressed(at)
	pointer_pressed.emit(at)


func _move(at: Vector2) -> void:
	held_at = at
	accept_event()
	_dragged(at)
	pointer_dragged.emit(at)


func _let_go(at: Vector2) -> void:
	holder = NONE
	held_at = at
	accept_event()
	_released(at)
	pointer_released.emit(at)


func _cancel_pointer(pointer: int) -> void:
	if pointer == holder:
		cancel()


func _on_web_touch_cancel(args: Array) -> void:
	var touches: Variant = args[0].changedTouches
	for index in int(touches.length):
		_cancel_pointer(int(touches.item(index).identifier))


## Whether a press at `at` takes the area. For the kinds of area to override, with the three moments of a hold.
func _accepts(_at: Vector2) -> bool:
	return true


func _pressed(_at: Vector2) -> void:
	pass


func _dragged(_at: Vector2) -> void:
	pass


func _released(_at: Vector2) -> void:
	pass


func _cancelled() -> void:
	pass
