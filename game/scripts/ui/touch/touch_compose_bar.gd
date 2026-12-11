class_name TouchComposeBar
extends Control
## Floating top compose bar shown when a LineEdit gains focus on touch/mobile screens (Figma A06, A07, A12, A15).
## Keeps typing unobstructed above mobile virtual keyboards, mirrors changes live to the bound LineEdit,
## provides a confirm/send button, and closes when tapping outside the bar; that tap then reaches the control under it
## (type a name, tap Vào once).

signal opened(target: LineEdit)
signal closed(target: LineEdit)

const SCRIM_COLOR := Color(0.133333, 0.12549, 0.203922, 0.45)
const VK_CLOSE_FRAMES := 2

var enabled: bool = false:
	set(value):
		enabled = value
		if not enabled and visible:
			dismiss(false)
## Test override (-1 uses DisplayServer.virtual_keyboard_get_height()).
var keyboard_height_override_px: int = -1

var default_top: float = 8.0

var _scrim: ColorRect
var _panel: PanelContainer
var _field: LineEdit
var _action: Button
var _entries: Array[Dictionary] = []
var _active: LineEdit = null
var _active_submit: Callable
var _active_bar_top: float = 8.0
var _syncing: bool = false
var _vk_was_open: bool = false
var _vk_closed_frames: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()

	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.color = SCRIM_COLOR
	_scrim.gui_input.connect(_on_backdrop_input)
	add_child(_scrim)

	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"OnlinePanel"
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.offset_left = 8.0
	_panel.offset_right = -8.0
	_panel.offset_top = default_top
	_panel.offset_bottom = default_top + 46.0
	add_child(_panel)

	var row := HBoxContainer.new()
	row.theme_type_variation = &"UiHStackTight"
	_panel.add_child(row)

	_field = LineEdit.new()
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.custom_minimum_size.y = TouchUi.DEFAULT_TOUCH_MIN_HEIGHT
	_field.context_menu_enabled = false  # its menu is in English
	_field.text_changed.connect(_on_compose_text_changed)
	_field.text_submitted.connect(_on_compose_submitted)
	row.add_child(_field)

	_action = Button.new()
	_action.theme_type_variation = &"OnlinePrimary"
	_action.custom_minimum_size = Vector2(76, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)
	_action.focus_mode = Control.FOCUS_NONE
	_action.text = "Xong"
	_action.pressed.connect(_on_action_pressed)
	row.add_child(_action)


## Registers `target` so focusing or tapping it while `enabled` is true opens the compose bar.
## Options: {action_text: String, on_submit: Callable, bar_top: float, keep_open_on_submit: bool}
func bind_field(target: LineEdit, options: Dictionary = {}) -> void:
	if target == null:
		return
	for entry: Dictionary in _entries:
		if entry.get("target") == target:
			entry["options"] = options
			return
	_entries.append({"target": target, "options": options})
	target.gui_input.connect(_on_target_gui_input.bind(target))
	target.text_changed.connect(_on_target_text_changed.bind(target))


func is_open_for(target: LineEdit) -> bool:
	return visible and _active == target


## Opens the compose bar for a registered field immediately.
func open_for(target: LineEdit) -> void:
	if not enabled or target == null or not target.editable:
		return
	var opts := _options_of(target)
	_active = target
	_active_submit = opts.get("on_submit", Callable())
	_active_bar_top = float(opts.get("bar_top", default_top))
	_syncing = true
	_field.text = target.text
	_field.placeholder_text = target.placeholder_text
	_field.max_length = target.max_length
	_syncing = false
	_action.text = str(opts.get("action_text", "Xong"))
	_vk_was_open = false
	_vk_closed_frames = 0
	var vk_px := _keyboard_height_px()
	if vk_px > 0:
		_vk_was_open = true
	_place_bar(vk_px)
	show()
	_field.grab_focus()
	_field.caret_column = _field.text.length()
	opened.emit(target)


func dismiss(release_target_focus: bool = true) -> void:
	var prev := _active
	_active = null
	_active_submit = Callable()
	_vk_was_open = false
	_vk_closed_frames = 0
	hide()
	if _field != null and _field.has_focus():
		_field.release_focus()
	if release_target_focus and prev != null and is_instance_valid(prev) and prev.has_focus():
		prev.release_focus()
	if prev != null:
		closed.emit(prev)


func _process(_delta: float) -> void:
	if not visible:
		return
	var vk_px := _keyboard_height_px()
	if vk_px > 0:
		_vk_was_open = true
		_vk_closed_frames = 0
		_place_bar(vk_px)
	elif _vk_was_open:
		_vk_closed_frames += 1
		if _vk_closed_frames >= VK_CLOSE_FRAMES:
			dismiss(true)
			return
		_place_bar(0)
	else:
		_place_bar(0)


func _keyboard_height_px() -> int:
	if keyboard_height_override_px >= 0:
		return keyboard_height_override_px
	return MobilePlatform.virtual_keyboard_height_px()


func _place_bar(vk_px: int = -1) -> void:
	if _panel == null:
		return
	var top := _active_bar_top
	var height := ceilf(_panel.get_combined_minimum_size().y)
	var kb_px := vk_px if vk_px >= 0 else _keyboard_height_px()
	if kb_px > 0:
		var win_size := get_viewport().get_visible_rect().size
		var screen_h := float(DisplayServer.window_get_size().y)
		if screen_h > 0.0:
			var vk_game_top := win_size.y - (float(kb_px) * win_size.y / screen_h)
			top = minf(top, maxf(default_top, vk_game_top - height - default_top))
	_panel.offset_top = roundf(top)
	_panel.offset_bottom = _panel.offset_top + height


func _on_target_gui_input(event: InputEvent, target: LineEdit) -> void:
	if not enabled or _syncing or _active == target:
		return
	if not _is_press(event):
		return
	target.accept_event()
	if not _is_emulated(event):
		open_for(target)


func _on_target_text_changed(new_text: String, target: LineEdit) -> void:
	if _syncing or _active != target:
		return
	_syncing = true
	_field.text = new_text
	_field.caret_column = new_text.length()
	_syncing = false


func _on_compose_text_changed(new_text: String) -> void:
	if _syncing or _active == null or not is_instance_valid(_active):
		return
	_syncing = true
	_active.text = new_text
	_active.text_changed.emit(new_text)
	_syncing = false


func _on_compose_submitted(text: String) -> void:
	_commit(text)


func _on_action_pressed() -> void:
	_commit(_field.text)


func _commit(text: String) -> void:
	var target := _active
	if target == null or not is_instance_valid(target):
		dismiss(false)
		return
	var opts := _options_of(target)
	var on_submit: Callable = opts.get("on_submit", Callable())
	if on_submit.is_valid():
		on_submit.call(text)
	else:
		target.text_submitted.emit(text)
	if bool(opts.get("keep_open_on_submit", false)):
		_syncing = true
		_field.text = target.text
		_field.caret_column = _field.text.length()
		_syncing = false
	else:
		dismiss(true)


## A press outside the bar closes it before the GUI routes the press, so the control under it gets the press (RESP-02).
## A tap over the edited field itself is left to the scrim: it only closes the bar, without reopening it.
func _input(event: InputEvent) -> void:
	if not visible or not _is_press(event):
		return
	var pos: Vector2 = event.get("position")
	if _hits(_panel, pos) or (_active != null and is_instance_valid(_active) and _hits(_active, pos)):
		return
	dismiss(true)


func _hits(control: Control, pos: Vector2) -> bool:
	return control.is_visible_in_tree() \
			and Rect2(Vector2.ZERO, control.size).has_point(control.get_global_transform_with_canvas().affine_inverse() * pos)


func _on_backdrop_input(event: InputEvent) -> void:
	if not visible:
		return
	if not _is_press(event):
		return
	accept_event()
	if not _is_emulated(event):
		dismiss(true)


func _is_press(event: InputEvent) -> bool:
	if not event.is_pressed():
		return false
	var click := event as InputEventMouseButton
	return event is InputEventScreenTouch or (click != null and click.button_index == MOUSE_BUTTON_LEFT)


## One tap arrives twice: first as an emulated click, then as the touch itself. Only the touch counts: if the click
## opened the bar, the touch would land on the scrim and close it at once.
func _is_emulated(event: InputEvent) -> bool:
	return event.device == InputEvent.DEVICE_ID_EMULATION


func _options_of(target: LineEdit) -> Dictionary:
	for entry: Dictionary in _entries:
		if entry.get("target") == target:
			return entry.get("options", {})
	return {}
