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
## What the page says of the device (-1: not asked yet). An iPad's Safari calls itself a Mac, so the engine's
## `web_ios` is false there; window.uitersScreen tells it apart by its touch screen.
static var _page_mobile: int = -1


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
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile") or page_is_mobile()


## True in a browser whose page found a phone or a tablet (asked once).
static func page_is_mobile() -> bool:
	if _page_mobile < 0:
		_page_mobile = 0
		if OS.has_feature("web"):
			_page_mobile = int(bool(JavaScriptBridge.eval("!!(window.uitersScreen && window.uitersScreen.isMobile())", true)))
	return _page_mobile == 1


## For tests: what the page would say (-1 asks the page again).
static func set_page_mobile(value: int) -> void:
	_page_mobile = value

