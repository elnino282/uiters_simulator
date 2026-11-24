class_name TouchSettings
extends RefCounted
## Touch control mode (PD-068): Auto / On / Off, stored in LocalSettings under `settings/touch_mode`.
## Auto enables touch controls on mobile Web/native platforms or after the first screen touch in this session
## (ignoring `DisplayServer.is_touchscreen_available()` so touch-screen laptops stay on keyboard by default).

enum Mode { AUTO, ON, OFF }

const SECTION := "settings"
const KEY := "touch_mode"
const MODE_NAMES := {Mode.AUTO: "auto", Mode.ON: "on", Mode.OFF: "off"}

static var _touched_in_session: bool = false


static func note_touch_event(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touched_in_session = true


static func reset_session_touch() -> void:
	_touched_in_session = false


static func mode_of(local: LocalSettings) -> Mode:
	if local == null:
		return Mode.AUTO
	var raw := str(local.value(SECTION, KEY, "auto"))
	match raw:
		"on":
			return Mode.ON
		"off":
			return Mode.OFF
		_:
			return Mode.AUTO


static func set_mode(local: LocalSettings, mode: Mode) -> void:
	if local != null:
		local.set_value(SECTION, KEY, MODE_NAMES.get(mode, "auto"))


static func is_enabled(local: LocalSettings) -> bool:
	match mode_of(local):
		Mode.ON:
			return true
		Mode.OFF:
			return false
		_:
			return is_mobile_platform() or _touched_in_session


static func is_mobile_platform() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")

