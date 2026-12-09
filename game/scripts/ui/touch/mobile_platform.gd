class_name MobilePlatform
extends RefCounted
## Android native platform helpers (no autoload per PD-009): Android detection, hardware/gesture
## Back dispatch via InputMap (`pause`), active TouchComposeBar dismissal, and display cutout safe-area insets.


const OS_BACK_DEBOUNCE_MS := 200
static var _last_go_back_msec: int = -1


static func is_android() -> bool:
	return OS.has_feature("android")


## Coalesces duplicate OS NOTIFICATION_WM_GO_BACK_REQUEST dispatches (same press / key down+up) on Android.
static func claim_go_back_request(now_msec: int = -1, window_msec: int = OS_BACK_DEBOUNCE_MS, android: bool = is_android()) -> bool:
	if not android:
		return true
	var tick := Time.get_ticks_msec() if now_msec < 0 else now_msec
	if _last_go_back_msec >= 0 and tick >= _last_go_back_msec and (tick - _last_go_back_msec) < window_msec:
		return false
	_last_go_back_msec = tick
	return true


## Clears the Back debounce state (for deterministic unit tests).
static func reset_back_debounce() -> void:
	_last_go_back_msec = -1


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


## Disables Godot's default quit-on-Back and auto-accept-quit on Android so scene Back handlers run cleanly.
static func configure_back_handling(tree: SceneTree, android: bool = is_android()) -> void:
	if tree == null or not android:
		return
	tree.set_auto_accept_quit(false)
	tree.set_quit_on_go_back(false)


## Sends a synthetic `pause` InputMap action press/release for Android system Back button/gesture.
static func trigger_back() -> void:
	TouchInput.set_action(&"pause", true)
	TouchInput.set_action(&"pause", false)


## Godot Web supports keyboard input but its display server does not report keyboard height.
static func virtual_keyboard_height_px() -> int:
	if OS.has_feature("web"):
		var height: Variant = JavaScriptBridge.eval("""
			(() => {
				const viewport = window.visualViewport;
				const field = document.activeElement;
				if (!viewport || viewport.scale !== 1 || !field || !field.matches('input, textarea')) return 0;
				const covered = window.innerHeight - viewport.height - viewport.offsetTop;
				return Math.round(Math.max(0, covered) * window.devicePixelRatio);
			})()
		""", true)
		return int(height) if height != null else 0
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return DisplayServer.virtual_keyboard_get_height()
	return 0


## Converts `DisplayServer.get_display_safe_area()` insets into 640x360 game viewport margins.
## Returns {left, top, right, bottom} floats clamped >= 0; returns zeros on headless/desktop or empty rect.
static func safe_area_insets(viewport_size: Vector2, window_size: Vector2i) -> Dictionary:
	if DisplayServer.get_name() == "headless":
		return _zero_insets()
	return safe_area_insets_for_rect(viewport_size, window_size, DisplayServer.get_display_safe_area())


## Pure coordinate conversion for any display safe rect (`safe`) within `window_size` mapped to `viewport_size`.
static func safe_area_insets_for_rect(viewport_size: Vector2, window_size: Vector2i, safe: Rect2i) -> Dictionary:
	if window_size.x <= 0 or window_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return _zero_insets()
	var scale := minf(float(window_size.x) / maxf(viewport_size.x, 1.0), float(window_size.y) / maxf(viewport_size.y, 1.0))
	if scale <= 0.0:
		return _zero_insets()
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


static func _zero_insets() -> Dictionary:
	return {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}


static func viewport_safe_insets(node: Node) -> Dictionary:
	if node == null or not node.is_inside_tree():
		return _zero_insets()
	var vp := node.get_viewport()
	var viewport_size := vp.get_visible_rect().size if vp != null else Vector2(640.0, 360.0)
	var window := node.get_window()
	var window_size := window.size if window != null else Vector2i.ZERO
	return safe_area_insets(viewport_size, window_size)


## Connects viewport size_changed to `handler` (no duplicates) and returns the current insets.
static func bind_viewport_safe_area(control: Control, handler: Callable) -> void:
	if control == null:
		return
	var vp := control.get_viewport()
	if vp != null and not vp.size_changed.is_connected(handler):
		vp.size_changed.connect(handler)


## Insets a full-rect Control (`anchors_preset = 15`) relative to its saved original offsets so resizes never accumulate.
static func apply_full_rect_safe_area(control: Control, insets: Dictionary) -> void:
	if control == null:
		return
	var base := _base_offsets(control)
	control.offset_left = float(base[0]) + float(insets.get("left", 0.0))
	control.offset_top = float(base[1]) + float(insets.get("top", 0.0))
	control.offset_right = float(base[2]) - float(insets.get("right", 0.0))
	control.offset_bottom = float(base[3]) - float(insets.get("bottom", 0.0))


## Translates an edge-anchored Control by `insets` without resizing it (`h_sign`: +1 left, -1 right, 0 none;
## `v_sign`: +1 top, -1 bottom, 0 none). The anchored edge is computed from its original scene offset so resizes
## never accumulate; the other edge keeps the Control's current extent, because some chips size themselves (the
## quest card folds to a chip, the clock grows with its status line). An axis with sign 0 is left untouched.
static func apply_anchored_safe_area(control: Control, insets: Dictionary, h_sign: int, v_sign: int) -> void:
	if control == null:
		return
	var base := _base_offsets(control)
	var width := control.offset_right - control.offset_left
	var height := control.offset_bottom - control.offset_top
	if h_sign > 0:
		control.offset_left = float(base[0]) + float(insets.get("left", 0.0))
		control.offset_right = control.offset_left + width
	elif h_sign < 0:
		control.offset_right = float(base[2]) - float(insets.get("right", 0.0))
		control.offset_left = control.offset_right - width
	if v_sign > 0:
		control.offset_top = float(base[1]) + float(insets.get("top", 0.0))
		control.offset_bottom = control.offset_top + height
	elif v_sign < 0:
		control.offset_bottom = float(base[3]) - float(insets.get("bottom", 0.0))
		control.offset_top = control.offset_bottom - height


static func _base_offsets(control: Control) -> Array:
	if not control.has_meta(&"_safe_base_offsets"):
		control.set_meta(&"_safe_base_offsets", [
			control.offset_left,
			control.offset_top,
			control.offset_right,
			control.offset_bottom,
		])
	return control.get_meta(&"_safe_base_offsets")

