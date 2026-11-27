class_name MobilePlatform
extends RefCounted
## Android native platform helpers (no autoload per PD-009): Android detection, hardware/gesture
## Back dispatch via InputMap (`pause`), active TouchComposeBar dismissal, and display cutout safe-area insets.


static func is_android() -> bool:
	return OS.has_feature("android")


## Dismisses any open TouchComposeBar among `containers` and returns true if one was closed.
static func dismiss_open_compose_bar(containers: Array[Node]) -> bool:
	for node in containers:
		if node == null:
			continue
		var bar := node.get_node_or_null("TouchComposeBar") as TouchComposeBar
		if bar != null and bar.visible:
			bar.dismiss(true)
			return true
	return false


## Sends a synthetic `pause` InputMap action press/release for Android system Back button/gesture.
static func trigger_back() -> void:
	TouchInput.set_action(&"pause", true)
	TouchInput.set_action(&"pause", false)


## Converts `DisplayServer.get_display_safe_area()` insets into 640x360 game viewport margins.
## Returns {left, top, right, bottom} floats clamped >= 0; returns zeros on headless/desktop or empty rect.
static func safe_area_insets(viewport_size: Vector2, window_size: Vector2i) -> Dictionary:
	var zero := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if DisplayServer.get_name() == "headless" or window_size.x <= 0 or window_size.y <= 0:
		return zero
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return zero
	var scale := minf(float(window_size.x) / maxf(viewport_size.x, 1.0), float(window_size.y) / maxf(viewport_size.y, 1.0))
	if scale <= 0.0:
		return zero
	var game_w := viewport_size.x * scale
	var game_h := viewport_size.y * scale
	var letterbox_x := (float(window_size.x) - game_w) * 0.5
	var letterbox_y := (float(window_size.y) - game_h) * 0.5
	return {
		"left": maxf(0.0, (float(safe.position.x) - letterbox_x) / scale),
		"top": maxf(0.0, (float(safe.position.y) - letterbox_y) / scale),
		"right": maxf(0.0, ((float(window_size.x) - letterbox_x) - float(safe.end.x)) / scale),
		"bottom": maxf(0.0, ((float(window_size.y) - letterbox_y) - float(safe.end.y)) / scale),
	}

