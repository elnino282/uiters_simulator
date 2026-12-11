class_name TouchUi
extends RefCounted
## Shared helpers for adapting desktop views cleanly to touch screens (PD-068, Figma A00–A42)
## while preserving desktop layouts identically when touch mode is off.

const TOUCH_BACK_PREFIX := "‹ "
const DEFAULT_TOUCH_MIN_HEIGHT := 44.0
const CLOSE_LABEL := "Đóng"


## Adapts a `BackPanel` (Wood/OnlineTitlePanel with `EscKey`, `BackLabel`, flat `%Back` button)
## for touch screens (`‹ Quay lại`, >= 44 px tall, no Esc keycap) and restores desktop cleanly.
static func apply_back_panel(panel: Control, esc_key: Control, back_label: Label, touch: bool) -> void:
	if panel == null:
		return
	if not panel.has_meta(&"_touch_saved"):
		panel.set_meta(&"_touch_saved", true)
		panel.set_meta(&"_desktop_min", panel.custom_minimum_size)
		panel.set_meta(&"_desktop_bottom", panel.offset_bottom)
		if back_label != null:
			panel.set_meta(&"_desktop_label", back_label.text)
	if esc_key != null:
		esc_key.visible = not touch
	var base_text := str(panel.get_meta(&"_desktop_label", back_label.text if back_label != null else ""))
	if back_label != null:
		back_label.text = TOUCH_BACK_PREFIX + base_text if touch else base_text
	if touch:
		var old_min := panel.get_meta(&"_desktop_min", Vector2.ZERO) as Vector2
		panel.custom_minimum_size = Vector2(maxf(old_min.x, 96.0), maxf(old_min.y, DEFAULT_TOUCH_MIN_HEIGHT))
		panel.offset_bottom = maxf(float(panel.get_meta(&"_desktop_bottom", panel.offset_bottom)), panel.offset_top + DEFAULT_TOUCH_MIN_HEIGHT)
	else:
		panel.custom_minimum_size = panel.get_meta(&"_desktop_min", Vector2.ZERO) as Vector2
		panel.offset_bottom = float(panel.get_meta(&"_desktop_bottom", panel.offset_bottom))
	panel.reset_size()


## Adapts a top-right desktop `CloseHint` + invisible `%Close` button into a 44x44 visible touch
## "Đóng" button (A13/A14/A15), restoring desktop offsets/flat state when touch is off.
static func apply_close_button(close_hint: Control, close_btn: Button, touch: bool,
		touch_rect: Rect2 = Rect2(571, 4, 44, 44)) -> void:
	if close_btn == null:
		return
	if not close_btn.has_meta(&"_touch_saved"):
		close_btn.set_meta(&"_touch_saved", true)
		close_btn.set_meta(&"_desktop_rect", [
			close_btn.offset_left,
			close_btn.offset_top,
			close_btn.offset_right,
			close_btn.offset_bottom,
			close_btn.flat,
			close_btn.text,
			close_btn.theme_type_variation,
		])
	if close_hint != null:
		close_hint.visible = not touch
	if touch:
		close_btn.flat = false
		close_btn.text = CLOSE_LABEL
		close_btn.theme_type_variation = &"OnlineButton"
		close_btn.offset_left = touch_rect.position.x
		close_btn.offset_top = touch_rect.position.y
		close_btn.offset_right = touch_rect.end.x
		close_btn.offset_bottom = touch_rect.end.y
	else:
		var saved: Array = close_btn.get_meta(&"_desktop_rect", [0.0, 0.0, 0.0, 0.0, true, "", &""])
		close_btn.offset_left = float(saved[0])
		close_btn.offset_top = float(saved[1])
		close_btn.offset_right = float(saved[2])
		close_btn.offset_bottom = float(saved[3])
		close_btn.flat = bool(saved[4])
		close_btn.text = str(saved[5])
		close_btn.theme_type_variation = saved[6] as StringName


## Applies a minimum button height on touch while restoring the desktop minimum size cleanly.
## A square button left of a menu's Đóng (the Discord logo, PD-105): 24 px beside "Esc Đóng", 44 px beside the touch
## Close (571..615).
static func place_header_button(button: Control, touch: bool) -> void:
	if button == null:
		return
	var rect := Rect2(521, 4, 44, 44) if touch else Rect2(516, 26, 24, 24)
	button.offset_left = rect.position.x
	button.offset_top = rect.position.y
	button.offset_right = rect.end.x
	button.offset_bottom = rect.end.y


static func apply_min_height(control: Control, touch: bool, height: float = DEFAULT_TOUCH_MIN_HEIGHT) -> void:
	if control == null:
		return
	if not control.has_meta(&"_touch_min_y_saved"):
		control.set_meta(&"_touch_min_y_saved", control.custom_minimum_size.y)
	var base_y := float(control.get_meta(&"_touch_min_y_saved", 0.0))
	control.custom_minimum_size.y = maxf(base_y, height) if touch else base_y


## Ensures a TouchComposeBar child is attached on `owner` and returns it.
static func ensure_compose_bar(owner: Control) -> TouchComposeBar:
	if owner == null:
		return null
	var existing := owner.get_node_or_null("TouchComposeBar") as TouchComposeBar
	if existing != null:
		return existing
	var bar := TouchComposeBar.new()
	bar.name = "TouchComposeBar"
	owner.add_child(bar)
	return bar

