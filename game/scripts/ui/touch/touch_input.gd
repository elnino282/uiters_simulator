class_name TouchInput
extends RefCounted
## Injects touch widget state into Godot's InputMap via Input.parse_input_event(InputEventAction) so both
## polling (`Input.is_action_pressed` / `get_vector`) and event handlers (`_input` / `_unhandled_input`) receive it.
## It also gives the Web build the cancelled touches Godot leaves out (watch_web_cancel).

## Web: the one listener for the browser's touchcancel, kept for the life of the page.
static var _web_cancel: JavaScriptObject


static func set_action(action: StringName, pressed: bool, strength: float = 1.0) -> void:
	if action == &"":
		return
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength if pressed else 0.0
	Input.parse_input_event(ev)



## Godot's Web build reports the browser's touchcancel (a call, a gesture, an app switch) as an ordinary release,
## which a "hold, then let go to act" control would take for the player's. After this call the page hears it first
## (capture phase) and sends cancel_touch() ahead of that release. Anything that tells a cancelled touch from a
## release calls it when it enters the tree; it does nothing off the Web or when already listening.
static func watch_web_cancel() -> void:
	if _web_cancel != null or not OS.has_feature("web"):
		return
	_web_cancel = JavaScriptBridge.create_callback(_on_web_touch_cancel)
	JavaScriptBridge.get_interface("window").addEventListener("touchcancel", _web_cancel, true)


## Reports finger `index` as taken away by the system: a released InputEventScreenTouch with `canceled` set, the
## event the other platforms send, so every control handles one case.
static func cancel_touch(index: int) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.pressed = false
	ev.canceled = true
	Input.parse_input_event(ev)


static func _on_web_touch_cancel(args: Array) -> void:
	var touches: Variant = args[0].changedTouches
	for i in int(touches.length):
		cancel_touch(int(touches.item(i).identifier))
